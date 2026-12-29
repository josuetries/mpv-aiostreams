# Contributing

Use a new branch for each change. Describe the behavior you changed, how to reproduce it and the OS and mpv versions you tested. Keep personal profiles, API URLs, credentials, raw logs and real playback links out of commits and issues.

## Development layout

- `scripts/aiostreams/main.lua` handles keyboard input, the account wizard, page state and playback.
- `view.lua` draws the sidebar and its mouse targets.
- `catalog.lua` normalizes IDs, results and playback headers.
- `network.lua` handles public metadata and asynchronous helper processes.
- `request.ps1` and `request.py` implement the same authenticated search contract.

## Tests

From the repository root, with Python 3.9+ and Lua-enabled mpv on PATH:

```sh
python3 tests/transport.py
mpv --no-config --idle --vo=null --script=tests/catalog_spec.lua
python3 tests/player.py
python3 tools/package.py
```

On Windows, use `python` and `mpv.com`. Set `MPV_EXE` to the absolute path of `mpv.exe` if needed. The tests use generated credentials, temporary storage and a loopback server. They require no private account. The optional `python3 tests/player.py --screenshots` refreshes the two example screenshots using a graphical mpv window.

Tests cover URL validation, ID handling, episode ordering, formatting, header handling, login storage, authentication and redirect handling. The player test drives a separate mpv through IPC. For UI changes also check Ctrl+F during playback, narrow windows, filtering and back navigation.

## Packaging

`tools/package.py` creates `dist/mpv-aiostreams.zip` and a SHA-256 file. Only the six named runtime files and MIT license belong in the archive. Inspect the archive, run the tests, update the changelog and publish both assets with the matching version tag.

By submitting a contribution you agree to license it under the project's [MIT license](LICENSE).
