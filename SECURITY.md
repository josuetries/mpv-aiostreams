# Security and privacy

Report vulnerabilities privately through [GitHub security advisories](https://github.com/josuetries/mpv-aiostreams/security/advisories/new). Do not include real credentials or unredacted network traffic. Security fixes target the latest release.

## Local storage

| Platform | Profile | Protection |
| --- | --- | --- |
| Windows | `%LOCALAPPDATA%\mpv-aiostreams\profile-v1.dpapi` | Encrypted with Windows DPAPI under the current user |
| Linux and macOS | `~/.config/mpv-aiostreams/profile` | Plaintext server and credentials, mode `0600` |

Close mpv and delete that file to forget your login. The profile is shared across mpv configurations for the same OS user. Do not sync it, commit it, or use a shared OS login. On Unix, consider whether your backups include this file.

The masked field hides the password on screen. The save helper receives the login in its process environment, never as command-line arguments. Local processes with sufficient privileges, untrusted mpv scripts, input tracing, crash dumps or verbose debugging can expose private data. Only install scripts you trust. Do not enable an untrusted IPC endpoint.

## Network activity

- Title and episode lookups use `v3-cinemeta.strem.io`. Direct ID requests skip Cinemeta. Enter account details only through the setup flow.
- API requests send HTTP Basic authentication to the server you explicitly configure. HTTPS is required except for the local test address `127.0.0.1`. The helper does not follow API redirects.
- mpv opens selected media URLs with stream-specific headers. These can include provider tokens. The plugin does not append its own AIOStreams login to playback or metadata requests. Only connect to trusted instances and sources.
- The plugin does not send analytics. Your server, metadata service and media providers may keep their own logs.

If you exposed a password or signed link, revoke or rotate it with the service first. Deleting a public post may leave copies behind.
