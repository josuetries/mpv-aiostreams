"""Build a version-independent drop-in ZIP from an explicit list of public files."""
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
FILES = ("main.lua", "catalog.lua", "view.lua", "network.lua", "request.ps1", "request.py")
DEST = ROOT / "dist" / "mpv-aiostreams.zip"


def build():
    DEST.parent.mkdir(exist_ok=True)
    with ZipFile(DEST, "w") as z:
        for name in FILES + ("LICENSE",):
            path = Path("scripts/aiostreams") / name
            source = ROOT / ("LICENSE" if name == "LICENSE" else path)
            if source.is_symlink():
                raise ValueError("Unexpected link in package")
            info = ZipInfo(path.as_posix())
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            z.writestr(info, source.read_bytes().replace(b"\r\n", b"\n"), compress_type=ZIP_DEFLATED)
    with ZipFile(DEST) as z:
        assert z.testzip() is None
    checksum = sha256(DEST.read_bytes()).hexdigest() + "  " + DEST.name + "\n"
    DEST.with_suffix(".zip.sha256").write_bytes(checksum.encode("ascii"))
    print(checksum, end="")


if __name__ == "__main__":
    build()
