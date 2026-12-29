# AIOStreams for mpv

[![Tests](https://github.com/josuetries/mpv-aiostreams/actions/workflows/test.yml/badge.svg)](https://github.com/josuetries/mpv-aiostreams/actions/workflows/test.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-48ac92)](LICENSE) [![Download](https://img.shields.io/github/v/release/josuetries/mpv-aiostreams)](https://github.com/josuetries/mpv-aiostreams/releases/latest)

Search movies and series, pick an episode, and play a stream from your own [AIOStreams](https://aiostreams.org/) profile inside [mpv](https://mpv.io/). Every screen stays in a right-hand sidebar. You can keep watching while you browse.

**[Download the plugin ZIP](https://github.com/josuetries/mpv-aiostreams/releases/latest/download/mpv-aiostreams.zip)** · [Installation and setup](docs/setup.md) · [Controls and examples](docs/guide.md) · [Troubleshooting](docs/troubleshooting.md)

![mpv showing four sample results in the right-hand sidebar](docs/images/streams.png)

*Sample data from the local test server. Your AIOStreams profile determines the results.*

## Quick start

1. Download **mpv-aiostreams.zip** from [Releases](https://github.com/josuetries/mpv-aiostreams/releases/latest). Extract it into the mpv configuration folder below. You should have `scripts/aiostreams/main.lua` inside that folder.
2. Restart mpv. Press **Alt+I** to enter your trusted AIOStreams server URL, profile UUID and password. Use the server base URL or its full `/api/v1/search` endpoint. Never enter a Stremio manifest link.
3. Press **Ctrl+F** and type a title or media ID. Try `tt0017925`. Choose a result with **Enter** or a click. Selecting a stream replaces your current playlist.
4. Press **Alt+R** to try another source. **Esc** backs up one screen.

## Compatibility

Use a desktop mpv build with Lua scripts, OSD, keyboard input and permission to start subprocesses. **mpv 0.42 or newer is recommended.** Each device needs its own profile setup and access to a server with the [Search API](https://aiostreams.org/apis/search/) enabled.

| Platform | Default extraction folder | Requirements |
| --- | --- | --- |
| Windows 10/11 | `%APPDATA%\mpv\` | Windows PowerShell 5.1, system curl |
| Windows portable | Existing `portable_config\` next to `mpv.exe` | Same as Windows |
| Linux desktop | `~/.config/mpv/` | Python 3.9+, curl |
| macOS desktop | `~/.config/mpv/` | Python 3.9+, curl on mpv's PATH |

The plugin contains no compiled binaries. Desktop hardware architecture follows your installed mpv and helpers. Windows is the reference GUI build. See [platform notes](docs/setup.md#platform-notes) for Linux, macOS, sandboxed apps, handhelds and mobile limitations.

## How search works

- **By title** — Cinemeta finds movies, shows, seasons and episodes. These title matches are separate from your stream ranking.
- **By ID** — IMDb, TMDB and supported provider IDs go straight to AIOStreams. For example, `tt0795176:1:1` requests season 1, episode 1.
- **Streams** — The plugin requests `format=true`, preserves the API order and displays your formatted names and descriptions. Type in a list to filter locally. **Ctrl+U** clears the filter.
- **Playback** — Direct HTTP and HTTPS links open in mpv. A dash marks a result without a direct playback link. The plugin does not resolve magnets, torrents or archives.

| Search | Episode picker |
| --- | --- |
| ![Compact search inside mpv](docs/images/search.png) | ![Season and episode navigation](docs/images/episodes.png) |

## Before signing in

There is no bundled server, shared login or content library. Windows stores the profile using DPAPI. Linux and macOS store it in a **plaintext file restricted to your user** (mode `0600`). Read the [privacy and security notes](SECURITY.md) before using a shared machine. Keep private URLs, credentials and logs out of issues.

## Project

[Guide](docs/guide.md) · [Release notes](CHANGELOG.md) · [Contributing and tests](CONTRIBUTING.md) · [Report a bug](https://github.com/josuetries/mpv-aiostreams/issues/new/choose)

Independent community project. No affiliation with mpv, AIOStreams, Stremio or Cinemeta. Use sources you are authorized to access.

[MIT license](LICENSE)
