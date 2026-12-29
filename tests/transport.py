"""Exercise the current OS helper against an isolated local server, without a real account."""
import base64
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = ROOT / "scripts" / "aiostreams"
WINDOWS = sys.platform == "win32"


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.server.calls.append((self.path, self.headers.get("Authorization")))
        self.send_response(self.server.status)
        if self.server.status == 302:
            self.send_header("Location", "/unexpected")
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(self.server.body, ensure_ascii=False).encode())


def main():
    with TemporaryDirectory() as tmp, HTTPServer(("127.0.0.1", 0), Handler) as server:
        server.calls = []
        server.status = 200
        server.body = {"success": True, "data": {"results": [
            {"name": "🎬 Example", "description": "One\nTwo", "url": "https://example.org/video"}
        ]}}
        Thread(target=server.serve_forever, daemon=True).start()
        endpoint = f"http://127.0.0.1:{server.server_port}/api/v1/search"
        pair = str(uuid4()) + ":" + secrets.token_hex(12) + "é"
        auth = "Basic " + base64.b64encode(pair.encode()).decode()
        env = dict(os.environ, LOCALAPPDATA=tmp, HOME=tmp, NO_PROXY="127.0.0.1")
        if WINDOWS:
            exe = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy",
                   "Bypass", "-File", str(PLUGIN / "request.ps1")]
            profile = Path(tmp) / "mpv-aiostreams/profile-v1.dpapi"
        else:
            exe = [sys.executable, "-I", str(PLUGIN / "request.py")]
            profile = Path(tmp) / ".config/mpv-aiostreams/profile"

        def invoke(*args, status=0, **extra):
            result = subprocess.run(exe + list(args), env=dict(env, **extra), capture_output=True, timeout=15)
            assert result.returncode == status, (args, result.returncode)
            assert pair.encode() not in result.stdout + result.stderr
            assert auth.encode() not in result.stdout + result.stderr
            return result.stdout

        search = ["-Type", "series", "-Id", "tt0795176:1:1"]
        invoke(*search, status=10)
        for bad in ("http://example.org/api/v1/search", "https://a@b/api/v1/search", endpoint + "?invalid=1"):
            invoke("-SaveLogin", MPV_AIO_SERVER=bad, MPV_AIO_LOGIN=pair, status=2)
        invoke("-SaveLogin", MPV_AIO_SERVER=endpoint, MPV_AIO_LOGIN=pair)
        if WINDOWS:
            assert pair.encode() not in profile.read_bytes()
        else:
            assert profile.stat().st_mode & 0o777 == 0o600
        code, data = invoke(*search).split(b"\n", 1)
        assert code.strip() == b"200" and json.loads(data) == server.body
        path, header = server.calls[0]
        assert header == auth and urlsplit(path).path == "/api/v1/search"
        assert parse_qs(urlsplit(path).query) == {"type": ["series"], "id": [search[-1]], "format": ["true"]}
        for status in (401, 429, 302):
            server.status = status
            assert invoke(*search).startswith(str(status).encode())
        assert len(server.calls) == 4
        if not WINDOWS:
            profile.chmod(0o644)
            invoke(*search, status=10)
        server.shutdown()
    print("Transport tests passed on", sys.platform)


if __name__ == "__main__":
    main()
