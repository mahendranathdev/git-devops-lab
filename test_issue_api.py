"""Run with python -m unittest -v test_issue_api. Uses temporary storage."""
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch
from uuid import UUID, uuid4

from fastapi.testclient import TestClient
import issue_api


class IssueTests(TestCase):
    base = "/api/v1/issues"
    data = {"title": "Disk alert", "description": "Disk usage at 91%"}

    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        override = patch.object(issue_api, "STORE", Path(folder.name) / "issues.json")
        override.start()
        self.addCleanup(override.stop)
        self.c = TestClient(issue_api.app)
        self.addCleanup(self.c.close)

    def create(self):
        response = self.c.post(self.base, json=self.data)
        self.assertEqual(response.status_code, 201)
        return response.json()

    def test_health(self):
        r = self.c.get("/")
        self.assertEqual(r.json(), {"status": "ok"})
        self.assertGreaterEqual(float(r.headers["x-process-time"]), 0)

    def test_defaults(self):
        row = self.create()
        self.assertEqual(UUID(row["id"]).version, 4)
        self.assertEqual((row["status"], row["priority"]), ("open", "medium"))
        self.assertEqual(self.c.get(self.base).json(), [row])

    def test_invalid(self):
        for change in [{"title":"x"}, {"priority":"urgent"}, {"id":"fake"}]:
            self.assertEqual(self.c.post(self.base, json=self.data | change).status_code, 422)
        self.assertEqual(self.c.get(self.base).json(), [])

    def test_update(self):
        row = self.create()
        url = self.base + "/" + row["id"]
        self.assertEqual(self.c.put(url, json={}).status_code, 422)
        self.assertEqual(self.c.put(url, json={"status":"closed"}).json(), row | {"status":"closed"})
        self.assertEqual(self.c.get(url).json()["status"], "closed")
        self.assertEqual(self.c.get(self.base + "?status=open").json(), [])

    def test_delete(self):
        url = self.base + "/" + self.create()["id"]
        result = self.c.delete(url)
        self.assertEqual((result.status_code, result.content), (204, b""))
        self.assertEqual(self.c.get(url).status_code, 404)

    def test_params(self):
        self.assertEqual(self.c.get(self.base + "/bad-id").status_code, 422)
        self.assertEqual(self.c.get(self.base + "/" + str(uuid4())).status_code, 404)
        self.assertEqual(self.c.get(self.base + "?limit=0").status_code, 422)

    def test_cors(self):
        headers = {"Origin":"http://localhost:5173", "Access-Control-Request-Method":"PUT"}
        r = self.c.options(self.base, headers=headers)
        self.assertEqual(r.headers["access-control-allow-origin"], headers["Origin"])
