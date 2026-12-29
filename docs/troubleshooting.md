# Troubleshooting

| Symptom | Check |
| --- | --- |
| Nothing happens on Ctrl+F | Restart mpv. Verify the active config path, the exact `scripts/aiostreams/main.lua` layout and Lua support. Remove duplicate copies. Check for `--no-config`, `--load-scripts=no` and key conflicts. |
| No title results | Try `tt0017925`. A working ID search isolates the issue to Cinemeta, curl or title matching. Check outbound HTTPS access. |
| No streams | Confirm the same media type, ID, season and episode on your server. Check enabled sources and saved filters. Clear the local filter with Ctrl+U. |
| Missing helper or connection failure | Check [platform requirements](setup.md#platform-notes). On a Mac, launch mpv from the same shell where `python3` and `curl` work. Check server reachability, TLS certificates, the final endpoint and whether the server enables its Search API. |
| Sign-in rejected | Press Alt+I and re-enter the server, UUID and password. Check whether the instance requires additional access or has disabled this API. A manifest URL or a Stremio password will not work. |
| Login keeps disappearing | Check write access to the profile directory. On Unix the file must be owned by your user with no group or other permissions. On Windows, sign in again when changing Windows accounts. |
| Results differ from Stremio | Verify the same server, account, ID and type. The plugin uses the Search API with `format=true`. Sources, cache and timing can change. The sidebar cannot reproduce every client's rendering. |
| A row has a dash | The API returned no direct media URL. Choose another row or configure a source that returns direct links. |
| Playback fails or a short error clip plays | Try another source with Alt+R, then repeat the search to refresh links. Check codec support, provider access and required headers. |
| Missing emoji | Install a font with the needed glyphs. mpv's OSD may render a monochrome version. |

To isolate configuration conflicts, run this from the source checkout. Use `mpv.com` on Windows.

```sh
mpv --no-config --idle=yes --force-window=immediate --script=./scripts/aiostreams
```

Press Ctrl+F. If it works here, check your usual config folder, other scripts and key mappings. [Report a bug](https://github.com/josuetries/mpv-aiostreams/issues/new/choose) with your OS, mpv version, plugin version and steps to reproduce. Never attach raw mpv logs, account files, tokens or signed URLs.
