"""Local FastAPI learning project. Use one process and synthetic issues."""
import json
from datetime import datetime, timezone
from enum import Enum
from pathlib import Path
from threading import Lock
from time import perf_counter
from typing import Annotated
from uuid import UUID, uuid4

from fastapi import APIRouter, FastAPI, HTTPException, Query, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, ConfigDict, Field

app = FastAPI(title="Operations issue tracker")
router = APIRouter(prefix="/api/v1/issues", tags=["Issues"])
STORE = Path.home() / ".fastapi-study" / "issues.json"
lock = Lock()


class Priority(str, Enum):
    low = "low"
    medium = "medium"
    high = "high"


class State(str, Enum):
    open = "open"
    in_progress = "in_progress"
    closed = "closed"


Title = Annotated[str, Field(min_length=3, max_length=100)]
Description = Annotated[str, Field(min_length=5, max_length=1000)]


class CreateIssue(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    title: Title
    description: Description
    priority: Priority = Priority.medium


class UpdateIssue(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    title: Title | None = None
    description: Description | None = None
    priority: Priority | None = None
    status: State | None = None


class Issue(CreateIssue):
    id: UUID = Field(default_factory=uuid4)
    status: State = State.open
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))


def load() -> list[Issue]:
    if not STORE.exists():
        return []
    with STORE.open(encoding="utf-8") as stream:
        return [Issue.model_validate(row) for row in json.load(stream)]


def save(rows: list[Issue]) -> None:
    STORE.parent.mkdir(parents=True, exist_ok=True)
    temp = STORE.with_suffix(".tmp")
    with temp.open("w", encoding="utf-8") as stream:
        json.dump([row.model_dump(mode="json") for row in rows], stream, indent=2)
    temp.replace(STORE)


def find(rows: list[Issue], issue_id: UUID) -> int:
    for index, row in enumerate(rows):
        if row.id == issue_id:
            return index
    raise HTTPException(status_code=404, detail="Issue not found")


@app.get("/")
def health():
    return {"status": "ok"}


@router.get("", response_model=list[Issue])
def list_issues(limit: int = Query(10, ge=1, le=100), status: State | None = None):
    with lock:
        rows = load()
    if status is not None:
        rows = [row for row in rows if row.status == status]
    return rows[:limit]


@router.get("/{issue_id}", response_model=Issue)
def get_issue(issue_id: UUID):
    with lock:
        rows = load()
        return rows[find(rows, issue_id)]


@router.post("", response_model=Issue, status_code=201)
def create_issue(body: CreateIssue):
    issue = Issue(**body.model_dump())
    with lock:
        rows = load()
        rows.append(issue)
        save(rows)
    return issue


@router.put("/{issue_id}", response_model=Issue)
def update_issue(issue_id: UUID, body: UpdateIssue):
    """Course-style partial PUT. Omitted fields and null values are ignored."""
    changes = body.model_dump(exclude_unset=True, exclude_none=True)
    if not changes:
        raise HTTPException(422, "Provide at least one non-null field")
    with lock:
        rows = load()
        index = find(rows, issue_id)
        updated = Issue.model_validate({**rows[index].model_dump(), **changes})
        rows[index] = updated
        save(rows)
    return updated


@router.delete("/{issue_id}", status_code=204)
def delete_issue(issue_id: UUID) -> Response:
    with lock:
        rows = load()
        rows.pop(find(rows, issue_id))
        save(rows)
    return Response(status_code=204)


app.include_router(router)


@app.middleware("http")
async def timing(request: Request, call_next):
    start = perf_counter()
    response = await call_next(request)
    response.headers["X-Process-Time"] = f"{perf_counter() - start:.6f}"
    return response


app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173"],
    allow_methods=["GET", "POST", "PUT", "DELETE"],
    allow_headers=["Content-Type"],
    expose_headers=["X-Process-Time"],
)
