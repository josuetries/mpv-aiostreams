"""AIOStreams Search API transport for Linux and macOS. Python 3.9+, stdlib only."""
import argparse
import base64
import http.client
import os
from pathlib import Path
import re
import stat
import sys
import tempfile
from urllib.parse import urlencode, urlsplit

LIMIT = 16 * 1024 * 1024
PROFILE = Path.home() / ".config" / "mpv-aiostreams" / "profile"
UUID = r"[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}"


def validate(server, pair):
    if not re.fullmatch(r"https?://[A-Za-z0-9.-]+(?::[0-9]+)?(?:/[\w.-]+)*/api/v1/search", server, re.ASCII):
        raise ValueError
    u = urlsplit(server)
    if not u.hostname or u.port == 0 or (u.scheme != "https" and u.hostname != "127.0.0.1"):
        raise ValueError
    if not re.fullmatch(UUID + r":[^\r\n]+", pair):
        raise ValueError
    return u


def save():
    server = os.environ.pop("MPV_AIO_SERVER", "")
    pair = os.environ.pop("MPV_AIO_LOGIN", "")
    validate(server, pair)
    PROFILE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    if PROFILE.parent.stat().st_uid != os.getuid() or PROFILE.parent.is_symlink():
        raise PermissionError
    with tempfile.NamedTemporaryFile(dir=PROFILE.parent, delete=False) as tmp:
        try:
            tmp.write((server + "\n" + pair).encode("utf-8"))
            tmp.close()
            os.replace(tmp.name, PROFILE)
        finally:
            Path(tmp.name).unlink(missing_ok=True)


def read():
    info = PROFILE.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
        raise PermissionError
    server, pair = PROFILE.read_text(encoding="utf-8").split("\n")
    return validate(server, pair), pair


def search(server, pair, kind, media_id):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9:_-]{0,159}", media_id):
        raise ValueError
    connection = http.client.HTTPSConnection if server.scheme == "https" else http.client.HTTPConnection
    client = connection(server.hostname, server.port, timeout=90)
    try:
        query = urlencode(dict(type=kind, id=media_id, format="true"))
        auth = base64.b64encode(pair.encode("utf-8")).decode("ascii")
        # http.client sends a single request, without following redirects.
        client.request("GET", server.path + "?" + query, headers={"Authorization": "Basic " + auth})
        reply = client.getresponse()
        data = reply.read(LIMIT + 1)
        if len(data) > LIMIT:
            raise ValueError
        sys.stdout.buffer.write(str(reply.status).encode("ascii") + b"\n" + data)
    finally:
        client.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("-SaveLogin", action="store_true")
    parser.add_argument("-Type", choices=["movie", "series", "anime"])
    parser.add_argument("-Id")
    args = parser.parse_args()
    try:
        if args.SaveLogin:
            save()
            return 0
        server, pair = read()
    except (ValueError, OSError):
        return 2 if args.SaveLogin else 10
    try:
        search(server, pair, args.Type, args.Id or "")
    except (ValueError, OSError, http.client.HTTPException):
        return 11
    return 0


if __name__ == "__main__":
    sys.exit(main())
