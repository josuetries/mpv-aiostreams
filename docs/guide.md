# Using the sidebar

Start with [installation and account setup](setup.md). **Ctrl+F** opens a compact search box in the upper right. Search and navigation leave the rest of the frame visible. Selecting a stream starts a new file in this window and replaces the current playlist.

## Keyboard and mouse

| Control | Action |
| --- | --- |
| Ctrl+F | Start a fresh search, including during playback |
| Alt+S | Toggle the sidebar |
| Alt+I | Connect or replace your server and account |
| Alt+R | Reopen the most recent stream list in this session |
| Up / Down or mouse wheel | Move one row |
| Page Up / Page Down | Move one visible page |
| Enter or left click | Choose a row, confirm a field or play a stream |
| Esc or right click | Go back one step or cancel the current request |
| Click outside the panel | Close the sidebar |
| Type in a list | Narrow results using all typed words |
| Ctrl+U / Ctrl+V | Clear the field / paste |
| Home, End, Left, Right | Move the text cursor |
| Backspace on an empty filter | Return to the previous screen |

On macOS, Alt is Option. If a desktop shortcut intercepts a key, remap it below. Keyboard and mouse are the primary controls.

## Search examples

| Input | What happens |
| --- | --- |
| `The General` | Look up movies and shows by title, then select the year you want |
| `Planet Earth` | Select a series, season and episode |
| `tt0017925` | Movie by IMDb ID |
| `tmdb:550` | Movie by TMDB ID |
| `tt0795176:1:1` | Episode by IMDb ID |
| `tmdb:2131:1:3` | Episode by TMDB ID |
| `series tt0795176` | Enter an episode manually, such as `S01E02` or `1:2` |
| `anime kitsu:42:3` | Request an anime ID if your configured sources support it |

For a show with incomplete metadata, select **Enter an episode**. Season 0 refers to specials. A bare IMDb or TMDB ID is treated as a movie.

## Pick a stream

Your AIOStreams instance handles the search pipeline. The sidebar reads the server's formatted name and description, joins heading lines and wraps the description. Individual icons and line wrapping can look different across fonts and players.

Try typing `1080p English` in the results. Filtering checks the displayed text plus technical metadata such as source and codec. Clear the filter with **Ctrl+U**. Local filtering preserves the relative order of matches.

A **play** icon means a direct URL is available. A **dash** means mpv has no direct HTTP or HTTPS link for that entry. If a link expires, go back and search again. **Alt+R** returns to the last list without contacting the server again.

## Optional settings

Create `script-opts/aiostreams.conf` inside your mpv config folder to override these defaults:

```ini
# Automatically open search when mpv starts
open=no
# Show a shortcut hint while mpv is idle
hint=yes
```

To use other keys, add lines like these to `input.conf` and restart mpv. Choose combinations free on your device. The idle hint always displays the default shortcut.

```text
F6 script-binding aiostreams/find
F7 script-binding aiostreams/results
F8 script-binding aiostreams/account
F9 script-binding aiostreams/search
```

The `find` action starts a fresh search. The `search` action toggles the sidebar. Alt+S may take precedence over mpv's screenshot binding. To restore it, add `Alt+s screenshot each-frame` to `input.conf` and use Ctrl+F to search.
