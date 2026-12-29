"""Drive the real mpv account wizard and search flow with a local-only profile."""
import argparse
from contextlib import contextmanager
import json
import os
from pathlib import Path
import secrets
import socket
import subprocess
import time
from uuid import uuid4

from transport import ROOT, PLUGIN, WINDOWS, Handler, HTTPServer, Thread, TemporaryDirectory, base64


@contextmanager
def ipc_connection(address):
    for _ in range(120):
        try:
            if WINDOWS:
                pipe = open(address, "r+b", buffering=0)
            else:
                sock = socket.socket(socket.AF_UNIX)
                sock.settimeout(8)
                sock.connect(address)
                pipe = sock.makefile("rwb", buffering=0)
            break
        except OSError:
            if not WINDOWS:
                sock.close()
            time.sleep(.05)
    else:
        raise RuntimeError("mpv IPC unavailable")
    try:
        yield pipe
    finally:
        pipe.close()
        if not WINDOWS:
            sock.close()


def test(tmp, server, screenshots):
    app = os.environ.get("MPV_EXE", "mpv.exe" if WINDOWS else "mpv")
    address = (r"\\.\pipe\aio-test-" + str(os.getpid()) if WINDOWS else str(tmp / "mpv.sock"))
    args = [app, "--no-config", "--idle=yes", "--no-audio", "--no-terminal", "--no-input-vo-keyboard",
            "--input-ipc-server=" + address, "--script=" + str(PLUGIN)]
    if screenshots:
        args += ["--no-border", "--focus-on=never", "--no-show-in-taskbar", "--no-osc",
                 "--geometry=1440x810+4500+220", "--pause", "av://lavfi:color=color=0x203346:size=1440x810"]
    else:
        args += ["--vo=null"]
    env = dict(os.environ, LOCALAPPDATA=str(tmp), HOME=str(tmp), NO_PROXY="127.0.0.1")
    flags = subprocess.CREATE_NO_WINDOW if WINDOWS else 0
    proc = subprocess.Popen(args, env=env, creationflags=flags)
    try:
        with ipc_connection(address) as pipe:
            def command(*args):
                pipe.write(json.dumps({"command": args, "request_id": 1}).encode() + b"\n")
                while True:
                    reply = json.loads(pipe.readline())
                    if reply.get("request_id") == 1:
                        assert reply.get("error") == "success", args[0]
                        return reply.get("data")

            def press(*keys):
                for key in keys:
                    command("keypress", key)
                    time.sleep(.035)

            def snapshot(name):
                if screenshots:
                    time.sleep(.4)
                    command("screenshot-to-file", str(ROOT / "docs/images" / (name + ".png")), "window")

            def active():
                return any("aio-input-" in binding["cmd"] for binding in command("get_property", "input-bindings"))

            time.sleep(.7)
            assert not active()
            username, password = str(uuid4()), secrets.token_hex(12)
            press("Alt+i")
            assert active(), "mpv did not load the plugin"
            press(*f"http://127.0.0.1:{server.server_port}", "ENTER")
            press(*username, "ENTER")
            press(*password, "ENTER")
            time.sleep(1.5)
            press(*"tt0017925", "ENTER")
            for _ in range(120):
                if server.calls:
                    break
                time.sleep(.05)
            assert len(server.calls) == 1, "No search request from mpv"
            expected = base64.b64encode((username + ":" + password).encode()).decode()
            assert server.calls[0][1] == "Basic " + expected, "Account mismatch"
            assert "id=tt0017925" in server.calls[0][0] and "format=true" in server.calls[0][0]
            time.sleep(.5)
            snapshot("streams")
            press("Ctrl+f")
            snapshot("search")
            press("ESC")
            assert not active()
            press("Alt+r", "ESC")
            assert active(), "Expected to return from streams to search"
            press("ESC")
            assert not active()
            command("quit")
    finally:
        try:
            proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            proc.terminate()
            proc.wait(timeout=5)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--screenshots", action="store_true", help="Refresh the example screenshots in docs/images")
    args = parser.parse_args()
    with TemporaryDirectory() as directory, HTTPServer(("127.0.0.1", 0), Handler) as server:
        server.calls, server.status = [], 200
        server.body = {"success": True, "data": {"results": [
            {"name": f"🧿 {quality}  ⚡\nCached • Debrid", "url": "https://example.org/movie",
             "description": f"🎬 The General (1926)\n🔆 {source}\n📦 {size} GB • ⏱ 1h 19m\n🌎 Audio: English\n📝 Subtitles: English"}
            for quality, source, size in (
                ("1080p", "BluRay", "5.07"), ("1080p", "BluRay", "1.63"),
                ("1080p", "WEB-DL", "1.34"), ("720p", "WEB-DL", "0.87"),
            )
        ]}}
        Thread(target=server.serve_forever, daemon=True).start()
        test(Path(directory), server, args.screenshots)
        server.shutdown()
    print("mpv setup, authenticated search, results and navigation passed")
