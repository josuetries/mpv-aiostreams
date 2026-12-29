# Installation and setup

## Find the active mpv folder

Close mpv before installing. Use [the release ZIP](https://github.com/josuetries/mpv-aiostreams/releases/latest/download/mpv-aiostreams.zip), which already contains the `scripts` directory. The green GitHub **Code** download contains the whole development project.

- **Windows** — Paste `%APPDATA%\mpv` into the File Explorer address bar. Create the `mpv` folder if necessary. Extract the ZIP here. This works with a regular installation under Program Files without writing into Program Files.
- **Windows portable** — If `portable_config` already exists beside `mpv.exe`, extract there. Creating that folder switches mpv away from its usual user settings. For a writable Windows build that loads scripts beside the executable, you can also merge the ZIP's `scripts` folder there. Keep a single copy.
- **Linux and macOS** — Extract into `~/.config/mpv`. If you use `XDG_CONFIG_HOME`, the normal location is `$XDG_CONFIG_HOME/mpv`. An explicit `MPV_HOME` or `--config-dir` can change where mpv looks. See [mpv's configuration locations](https://mpv.io/manual/stable/#files).

On Linux or macOS, from the folder containing the downloaded ZIP, for a default install:

```sh
mkdir -p ~/.config/mpv
unzip mpv-aiostreams.zip -d ~/.config/mpv
```

Your installation should look like this:

```text
<mpv config>/
└── scripts/
    └── aiostreams/
        ├── main.lua
        ├── catalog.lua
        ├── network.lua
        ├── view.lua
        ├── request.ps1
        ├── request.py
        └── LICENSE
```

Leave both helpers in the folder. The Lua script selects the correct one. Avoid nested paths such as `scripts/scripts/aiostreams`. For a source checkout, copy the entire [aiostreams folder](../scripts/aiostreams) into your mpv scripts folder.

## Platform notes

| Environment | Scope |
| --- | --- |
| Windows desktop | HUD, keyboard input, navigation and search tested with mpv 0.42. Uses the Windows PowerShell executable and curl under System32. |
| Linux desktop | Python helper tested on Ubuntu. CI exercises the Lua plugin in a headless player. Requires `python3` and `curl` on PATH. |
| macOS | Uses the same Python transport as Linux. Automated helper tests cover macOS. Graphical playback has not been verified on a Mac. A GUI app may have a different PATH from Terminal. |
| Linux handhelds | Use a compatible desktop mpv build, a keyboard or mapped keys and the same dependencies as Linux. No dedicated touch or gamepad interface. |
| Flatpak, Snap, app bundles and frontends | Only usable if they actually load these scripts, provide the helpers inside the sandbox, allow subprocesses, storage and network access, and expose mpv's OSD and input. These builds are unverified. |
| Android, iOS, smart TVs and embedded players | No native package. Do not assume a player based on libmpv includes the Lua or external-program support this plugin needs. |

Test your tools from a terminal with `mpv --version`, `python3 --version` (Linux/macOS), and `curl --version`. On Windows, use `mpv.com` and `curl.exe` to see console output. Python needs no third-party packages.

## Connect your profile

1. Open a fresh mpv window. Look for **Search AIOStreams** at the top right when idle. Press **Alt+I**. You can also start a search and choose **Sign in** when requested.
2. Enter only your own trusted server address, for example `https://streams.example.org` or `https://streams.example.org/api/v1/search`. The plugin adds the API path when needed. Subpaths and nonstandard ports are supported. No query strings, fragments, credentials in URLs or manifest links.
3. Paste your profile UUID with **Ctrl+V**, choose **Next**, then enter your password in the masked field and select **Save**. Use your AIOStreams profile credentials. Never paste them into the title search.
4. Search for an ID to check the login. Saving stores the details locally. The next API request verifies them. A sign-in prompted by a failed search retries that search automatically.

Use HTTPS. Plain HTTP is accepted only for a server on `127.0.0.1` on this same device. API redirects are disabled, so enter the final address.

## Update or uninstall

Close mpv, replace the single `scripts/aiostreams` folder with the new release and reopen mpv. No edits to `mpv.conf` or `input.conf` are required. The public build keeps a separate profile from early Windows-only prototypes. Set it up once using **Alt+I**.

To uninstall, remove only `scripts/aiostreams`. Remove any optional key mappings you added. To forget the account as well, delete the [saved profile](../SECURITY.md#local-storage).
