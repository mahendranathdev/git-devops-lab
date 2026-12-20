# Python and FastAPI for DevOps

[Video by Traversy Media](https://youtu.be/8TMQcRcBnW8) · [Instructor repository](https://github.com/bradtraversy/fastapi-issue-tracker) · [Runnable app](../issue_api.py) · [Tests](../test_issue_api.py) · [Back to the lab](../README.md)

**Goal**  Turn a disk alert into an issue, find it by ID, close it and prove the change survived a restart. You will use the same API from Swagger, Bash and Python.

These notes follow the timed transcript and creator chapters. The code is an independent practice version. The video divides the application into modules. Here the routes, models and storage share one file so you can trace a request without switching files. The lab adds a timestamp, strict input fields, filtering, a lock and automated tests. The sponsor segment is skipped.

[Start the API](#start-the-api) · [Python syntax](#python-syntax) · [Build the tracker](#build-the-tracker) · [Practice in Bash](#practice-in-bash) · [Middleware and deployment](#middleware-and-deployment) · [Review](#review)

## How a request works

[00:00 Introduction](https://youtu.be/8TMQcRcBnW8?t=0) · [02:45 FastAPI](https://youtu.be/8TMQcRcBnW8?t=165) · [08:25 Architecture](https://youtu.be/8TMQcRcBnW8?t=505)

An API is an agreement about requests and responses. A monitoring tool can send an HTTP method, a URL, headers and a JSON body without knowing how the issue is stored. Uvicorn accepts the network request. ASGI is the interface between the server and the Python application. FastAPI uses Starlette for web handling and Pydantic to turn incoming values into validated Python objects.

```mermaid
flowchart TD
    A["curl or Swagger UI"] --> B["Uvicorn"]
    B --> C["FastAPI route"]
    C --> D{"Input valid?"}
    D -->|No| E["422 with field details"]
    D -->|Yes| F["Python handler"]
    F --> G["JSON file"]
    G --> F
    F --> H["Response model"]
    H --> I["HTTP status and JSON"]
```

**Follow one value.** Send priority as the JSON string `"high"`. Pydantic converts it to `Priority.high`. Python code can compare it against the named enum member. Saving in JSON mode turns it back into a string. Sending `"urgent"` fails before the create function runs.

## Start the API

[10:11 Virtual environment](https://youtu.be/8TMQcRcBnW8?t=611) · [11:43 Install and start](https://youtu.be/8TMQcRcBnW8?t=703)

Run from the cloned repository root. Use Python 3.12 for the tested setup. On a Rocky Linux host where the command is `python3.12`, use that for the first line.

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r fastapi-requirements.txt
python -m unittest -v test_issue_api
python -m uvicorn issue_api:app --reload --host 127.0.0.1 --port 8000
```

Windows PowerShell users can create the environment with `py -3.12 -m venv .venv` and activate with `.\.venv\Scripts\Activate.ps1`. The later curl exercises use Bash.

- `-m` runs a module with the selected Python interpreter. Activation puts the environment’s programs first on your PATH.
- `issue_api:app` means import the file issue_api.py and look up its variable app. The instructor uses main.py, so the equivalent there is `main:app`.
- `--reload` restarts development code after edits. Stop with Ctrl+C. Run the lab with one worker and synthetic data only.
- The seven tests create temporary files and leave your lab data alone. A Starlette warning about the HTTPX test adapter may appear with the tested package versions.

### Your first route

[13:32 First route](https://youtu.be/8TMQcRcBnW8?t=812) · [15:09 Swagger UI](https://youtu.be/8TMQcRcBnW8?t=909)

```python
from fastapi import FastAPI

app = FastAPI()

@app.get("/")
def health():
    return {"status": "ok"}
```

Read top to bottom. Import the class, call it to build an object and store the object in app. The decorator registers the function for GET requests at the root path. Python defines the function at import time. FastAPI calls it later when a matching request arrives. The dictionary becomes a JSON response. This endpoint proves the application responds, but it does not check whether storage is writable.

Open [Swagger UI](http://127.0.0.1:8000/docs), expand GET /, choose **Try it out**, then **Execute**. Expect 200 and `{"status":"ok"}`. [OpenAPI JSON](http://127.0.0.1:8000/openapi.json) describes the routes and schemas that power the UI. [ReDoc](http://127.0.0.1:8000/redoc) offers a reading view.

## Python syntax

[16:07 Path and query examples](https://youtu.be/8TMQcRcBnW8?t=967) · [19:00 POST body](https://youtu.be/8TMQcRcBnW8?t=1140)

```python
def select_titles(rows: list[dict], limit: int = 2) -> list[str]:
    return [row["title"] for row in rows[:limit]]

alerts = [{"title": "Disk full"}, {"title": "DNS slow"}]
print(select_titles(alerts, limit=1))  # ['Disk full']
```

| Syntax | Read it in plain English |
|---|---|
| `def select_titles(...):` | Define a function. The colon starts an indented block. |
| `rows: list[dict]` | Expect a list containing dictionaries. Ordinary Python does not enforce this annotation on its own. |
| `limit: int = 2` | The type hint is integer. Omitting the argument gives the default 2. |
| `-> list[str]` | The intended result is a list of strings. |
| `rows[:limit]` | Take entries before the stop index. The original list stays unchanged. |
| `row["title"]` and `issue.title` | Look up a dictionary key or read an object attribute. A parsed model supports attribute access. |
| `[x for x in rows if ...]` | Build a new list containing only matches. |
| `=` and `==` | Assign a value or compare values. |
| `is not None` | Check for absence explicitly. Zero and False can be meaningful values. |
| `class Issue(CreateIssue):` | Inherit the input fields, then add server-managed fields. |
| `**data` | In a call, expand a mapping into named arguments. In a dictionary, merge entries. Later keys win. |
| `f"/issues/{issue_id}"` | Substitute a value into a string. A FastAPI route template instead keeps the braces for the router. |
| `raise HTTPException(...)` | Stop normal execution and let FastAPI build an error response. |
| `with lock:` | Acquire the lock on entry and release it when the block exits, including on exceptions. |

### Where a value comes from

| Request | Python declaration | Interpretation |
|---|---|---|
| GET /api/v1/issues/{issue_id} | `issue_id: UUID` | A path placeholder identifies one record. |
| GET /api/v1/issues?limit=2 | `limit: int = Query(10, ge=1, le=100)` | Convert the query string to an integer and enforce 1 through 100. |
| POST /api/v1/issues | `body: CreateIssue` | Parse the request body against the schema. |

A plain dictionary accepts many shapes. The video first demonstrates this flexibility and then replaces it with a schema. Try submitting a list instead of an object in Swagger. Inspect the error location before reading the message.

## Build the tracker

### Group routes and store records

[20:50 APIRouter](https://youtu.be/8TMQcRcBnW8?t=1250) · [24:00 JSON storage](https://youtu.be/8TMQcRcBnW8?t=1440)

```python
router = APIRouter(prefix="/api/v1/issues", tags=["Issues"])

@router.get("/{issue_id}", response_model=Issue)
def get_issue(issue_id: UUID):
    with lock:
        rows = load()
        return rows[find(rows, issue_id)]

# Register after the route definitions.
app.include_router(router)
```

The prefix and route suffix combine to form the URL. The tag groups endpoints in Swagger. In the video’s multi-file layout the entry point imports the router. The storage module owns reads and writes, and schemas describe the data crossing the API boundary.

The lab stores records at `~/.fastapi-study/issues.json`. A missing file means an empty collection. A malformed file raises an error so a broken file is not mistaken for an empty list. The context manager closes the file even when reading fails.

| Function | Input and result |
|---|---|
| `json.load(stream)` | Read JSON from a file into Python values. |
| `json.loads(text)` | Parse a string of JSON. |
| `json.dump(data, stream, indent=2)` | Write readable JSON to a file. |
| `json.dumps(data)` | Build a JSON string in memory. |
| `row.model_dump(mode="json")` | Convert typed model values such as UUIDs and datetimes into JSON-compatible Python data. |

The lab writes a temporary file and replaces the old file after writing. A lock covers the read, modification and save together. Otherwise two requests could read the same list and the later save could erase the earlier change. The lock only coordinates threads in one process. For multiple workers or replicas use transactional storage.

### Validation without repetitive conditionals

[28:39 Pydantic schemas](https://youtu.be/8TMQcRcBnW8?t=1719)

```python
from enum import Enum
from pydantic import BaseModel, Field

class Priority(str, Enum):
    low = "low"
    medium = "medium"
    high = "high"

class CreateIssue(BaseModel):
    title: str = Field(min_length=3, max_length=100)
    description: str = Field(min_length=5, max_length=1000)
    priority: Priority = Priority.medium
```

This simplified schema shows the rules directly. The full file reuses them through `Annotated`. An enum restricts values to a named set. The server chooses the initial state, so a creation request cannot mark its own issue closed.

```mermaid
flowchart TD
    C["CreateIssue"] -->|Add ID, state and time| I["Stored issue"]
    U["UpdateIssue"] -->|Keep supplied values| M["Merge with existing fields"]
    I --> M
    M --> V["Validate complete issue"]
    V --> S["Save and return"]
    I --> R["Read response"]
```

- **Required and nullable are separate.** In Pydantic v2, `str | None` permits a null value. Adding `= None` also allows omission. The course spelling `Optional[str]` expresses the same union.
- **One factory call per issue.** `Field(default_factory=uuid4)` passes the function. Calling `uuid4()` once in the class definition as a fixed default would reuse that result.
- **Unknown fields.** The video demonstrates silently ignored extra keys. This lab uses `ConfigDict(extra="forbid")` so a typo such as `priorty` produces 422.

### CRUD step by step

| Video | Request | What the handler does | Success |
|---|---|---|---|
| [36:10 Read](https://youtu.be/8TMQcRcBnW8?t=2170) | GET collection or ID | Load, filter or locate a matching UUID. An empty collection is valid. | 200 |
| [37:50 Create](https://youtu.be/8TMQcRcBnW8?t=2270) | POST collection | Validate, generate ID, append and save. | 201 |
| [43:26 Update](https://youtu.be/8TMQcRcBnW8?t=2606) | PUT one ID | Locate, merge supplied values, validate and save. | 200 |
| [45:17 Delete](https://youtu.be/8TMQcRcBnW8?t=2717) | DELETE one ID | Remove the matching element and persist the list. | 204 with an empty body |

**Why enumerate?** In `for index, row in enumerate(rows)`, index is the position and row is the object. The UUID is a stable identifier. A list position changes when earlier rows disappear. The helper returns the position for use with `rows[index]` or `rows.pop(index)`. If the loop ends without a match it raises 404.

**Why merge?** Suppose the stored priority is high and the only incoming field is status. Replacing the record with a model full of defaults could erase the original title and priority.

```python
changes = body.model_dump(exclude_unset=True, exclude_none=True)
updated = Issue.model_validate({**rows[index].model_dump(), **changes})
```

The first line drops omitted and null values. The second starts with the old data and overlays only the changes. In this lab empty updates are rejected and null cannot clear a field. The course uses PUT for partial updates. When designing a new API, PATCH usually communicates that intention more clearly, with PUT reserved for full replacement.

## Practice in Bash

Keep the server running. Open a second Bash terminal in the project and run the blocks in order. They create and delete only a new local example.

```bash
base=http://127.0.0.1:8000/api/v1/issues
payload='{"title":"Disk alert","description":"Disk usage reached 91%","priority":"high"}'
created=$(curl -fsS -H 'Content-Type: application/json' -d "$payload" "$base")
echo "$created" | python3 -m json.tool
id=$(echo "$created" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
echo "$id"
```

Expect a fresh UUID, an open status and a UTC creation time. The shell variable holds the real ID, so you can reuse it in subsequent requests. The `-d` option selects POST here. The single quotes around the JSON protect its double quotes.

```bash
curl -i "$base?status=open&limit=5"
curl -i "$base/$id"
curl -i -X PUT -H 'Content-Type: application/json' -d '{"status":"closed"}' "$base/$id"
curl -i "$base/$id"
```

Confirm the priority stayed high. Stop and restart Uvicorn in the first terminal. Run the last GET again. If the issue is still closed, you have demonstrated persistence across local process restarts.

```bash
curl -i "$base/bad-id"
curl -i -H 'Content-Type: application/json' -d '{"title":"X"}' "$base"
curl -i -X DELETE "$base/$id"
curl -i "$base/$id"
```

Expect 422, 422, 204 and 404 in that order. A malformed ID fails validation. A valid but deleted ID passes validation and fails lookup. A 204 response has nothing to parse, so avoid calling a JSON decoder on it. Trailing commas and single-quoted JSON keys also cause parsing failures.

## Middleware and deployment

[47:00 Request timing](https://youtu.be/8TMQcRcBnW8?t=2820) · [52:50 CORS](https://youtu.be/8TMQcRcBnW8?t=3170) · [54:37 Render](https://youtu.be/8TMQcRcBnW8?t=3277)

```python
@app.middleware("http")
async def timing(request: Request, call_next):
    start = perf_counter()
    response = await call_next(request)
    response.headers["X-Process-Time"] = f"{perf_counter() - start:.6f}"
    return response
```

`async def` creates a coroutine function. `await` suspends this coroutine while downstream work completes, allowing other tasks to run. The elapsed time uses a monotonic performance counter. The formatting expression keeps six decimal places in seconds. This measures time until the response is available, excluding client network delay and potentially later streaming. A blocking disk read inside async code would still block the event loop. The lab therefore uses ordinary def for its file-backed routes.

```mermaid
sequenceDiagram
    participant B as Browser
    participant C as CORS middleware
    participant T as Timing middleware
    participant R as Route
    B->>C: OPTIONS before cross-origin PUT
    C-->>B: Allowed origin and methods
    B->>C: PUT with JSON
    C->>T: Forward request
    T->>R: Await handler
    R-->>T: Updated issue
    T-->>C: Response with elapsed seconds
    C-->>B: Response with CORS headers
```

An origin includes scheme, hostname and port. The lab allows a frontend at `http://localhost:5173` to read responses. JavaScript can read the timing header because the middleware exposes it. A successful curl request alone cannot prove browser CORS works. CORS does not authenticate a client.

```bash
curl -i -X OPTIONS "$base/$id" -H 'Origin: http://localhost:5173' -H 'Access-Control-Request-Method: PUT'
```

Look for the allowed origin in the response. Repeat with port 5174 and compare. Preflight tests the browser policy before the actual handler runs, so this check works even after deletion.

### Reading the deployment commands

The video generates a dependency list with `python -m pip freeze > requirements.txt`, pushes code to GitHub and connects the repository to a web service. A freeze includes everything installed in that environment. This project supplies a separate list of direct dependencies. For this filename and module, use these build and start commands.

```bash
python -m pip install -r fastapi-requirements.txt
python -m uvicorn issue_api:app --host 0.0.0.0 --port "$PORT"
```

The platform supplies PORT. Binding to all interfaces allows the platform to route traffic. Keep the local lab on loopback. A hosted process can lose local files on redeploy. Before exposing a real tracker, move storage to a persistent database and add authentication and per-issue authorization. The course points to JWT as further study. This lab has no login and has not been deployed.

## Review

<details>
<summary>Why does GET return 200 with an empty list, but fetching a missing issue returns 404?</summary>

The collection exists with zero matching members. A single-resource lookup promises a specific record. When no such record exists, 404 tells the caller why no object came back.

</details>

<details>
<summary>Why can the API start successfully yet fail on its first POST?</summary>

Starting imports the code and registers routes. The first write may be the first time the application needs to create a directory or write the data file. Check the runtime user, storage permissions and available space.

</details>

<details>
<summary>How can you turn the exercise into a portfolio improvement?</summary>

Add a GET filter for priority. First write a test creating one low and one high priority issue. Request only high priority and expect exactly one match. Apply both filters before slicing so an early low-priority issue cannot hide a later high-priority one. Rerun the suite and confirm the new query parameter appears in Swagger.

</details>

[FastAPI tutorial](https://fastapi.tiangolo.com/tutorial/) · [Pydantic models](https://docs.pydantic.dev/latest/concepts/models/) · [Python JSON module](https://docs.python.org/3/library/json.html)
