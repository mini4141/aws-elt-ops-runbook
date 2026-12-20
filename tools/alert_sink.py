"""Stand-in for the on-call pager: receives Grafana webhooks, keeps them in memory and logs JSON."""
from __future__ import annotations

import json
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

ALERTS: list[dict] = []


class Handler(BaseHTTPRequestHandler):
    def _send(self, code: int, body: object) -> None:
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):  # noqa: N802
        if self.path == "/healthz":
            return self._send(200, {"status": "ok"})
        if self.path == "/alerts":
            return self._send(200, ALERTS)
        self._send(404, {"error": "not found"})

    def do_DELETE(self):  # noqa: N802
        ALERTS.clear()
        self._send(200, {"cleared": True})

    def do_POST(self):  # noqa: N802
        length = int(self.headers.get("Content-Length", 0))
        payload = json.loads(self.rfile.read(length) or b"{}")
        for alert in payload.get("alerts", []):
            entry = {
                "received_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
                "status": alert.get("status"),
                "alertname": alert.get("labels", {}).get("alertname"),
                "task_id": alert.get("labels", {}).get("task_id"),
                "summary": alert.get("annotations", {}).get("summary"),
                "runbook_url": alert.get("annotations", {}).get("runbook_url"),
            }
            ALERTS.append(entry)
            print(json.dumps(entry), flush=True)
        self._send(200, {"received": len(payload.get("alerts", []))})

    def log_message(self, *args):  # silence the default access log
        pass


if __name__ == "__main__":
    HTTPServer(("0.0.0.0", 9000), Handler).serve_forever()
