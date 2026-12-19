# Void of Exile Launcher

Installs, updates and starts [Void of Exile](https://github.com/huggan360/void_of_exile), and runs a
[Void of Exile server](https://github.com/huggan360/void_of_exile_server) of your own. Built with Godot 4.7
(stock, GL Compatibility) for Linux, Windows and macOS.

**Play**, **Server**, **News** and **Settings** at the top; the big lime button at the bottom plays, installs or
updates the game, or starts and stops your server. Styled like the game's tactical UI: the Ancient Gate behind
graphite glass (a pre-blurred copy of the backdrop, `scripts/glass.gd`), lime, Rajdhani and Barlow Condensed,
buttons that lean over on hover (`scripts/button_motion.gd`). `-- --shots=<dir>` renders every page and quits.

- Sign in, switch between saved accounts (only session tokens are kept, never passwords)
- The developers' alerts in bars under the top bar (blue and yellow close with the x, red stays) and their news posts
  on the News page above the release notes, from `/api/public/notices?for=launcher` every minute (`scripts/notices.gd`;
  `-- --notices-api=http://127.0.0.1:18095` reads a local account service)
- Newest release image, version and notes from `https://void.plainshow.se/launcher/v1/latest`
- Delta updates: a changed file is rebuilt from the chunks already on disk; only new chunks are downloaded and every chunk is SHA-256 checked
- The game only starts on the latest release; the signed-in session is passed to it in `VOID_LAUNCHER_SESSION`

Game files go to the launcher's data folder (`VoidOfExileLauncher/game`); Settings has Open folder and Repair files.

## Server

Signed in only. The Server page installs the server build (`server_build/`, from `/launcher/v1/server`; its files
are the game's under another name, so it shares chunks with the game), and keeps its settings, key and world
saves in `server/`. The page shows the few things a host sets (name, message, players, listing; port, memory
and player contact under More settings), the address friends use, who is on with Kick, and the log folded away. A host can set name, message, players, port, memory, player contact and public listing;
everything else is the official game (release servers are locked). The key comes from the account service
(`POST /api/host/key`) the first time a signed-in account starts it.

While it runs, the page lists players (class, level, where, ping) with Kick, and shows the log. The launcher
talks to its server on the status port (port + 1) with `VRADMIN <token> players|kick <name>|stop`, only on this
computer, with a token it sets in `VOID_ADMIN_TOKEN`. Stop and closing the launcher save every player first.
Linux only for now, like the game.

## Windows

The website's Windows button gives `VoidOfExileSetup.exe` (`installer/setup.nsi`, NSIS): a small online
installer that downloads the newest launcher from void.plainshow.se (the Pi mirrors every launcher release into
`/files/launcher/`), installs per user into `%LOCALAPPDATA%\Programs\Void of Exile\Launcher` (any folder can
be picked; no admin prompt), and adds Start menu and desktop shortcuts and an Apps & features entry with an
uninstaller. The game and the server build go beside it (`Game`, `Server`; Settings > Change folder moves them,
`scripts/paths.gd`). The launcher reads `/files/launcher/latest.json` and updates itself by running the
installer silently (`/S /D=<folder>`).

Signing: set the repo secrets `WINDOWS_CERT_PFX` (a code signing certificate, .pfx in base64) and
`WINDOWS_CERT_PASSWORD`; the workflow then signs the launcher and the installer with osslsigncode. Without
them both ship unsigned and SmartScreen warns the first time.

## Build

```bash
./build.sh /path/to/godot Linux Windows macOS   # zips land in build/
```

Pushing a `v*` tag builds all three on GitHub Actions and attaches `VoidOfExileLauncher-{Linux,Windows,macOS}.zip` to the release. The website's download buttons point at the latest release.

The macOS build is ad-hoc signed and not notarized: open it with right click > Open the first time.

## Layout

| File | |
| --- | --- |
| `scripts/launcher.gd` | Screen: top bar, Play, Server, News, Settings, sign in |
| `scripts/ui.gd` | The game's colours, fonts, glass panels, buttons, fields and switches |
| `scripts/updater.gd` | Install and delta update from the release store (game and server) |
| `scripts/paths.gd` | Install folder (library): game and server build |
| `installer/setup.nsi` | Windows online installer |
| `scripts/server_host.gd` | The hosted server: install, settings, key, start/stop, log, players, kick |
| `scripts/accounts.gd` | Saved sessions |
| `scripts/notices.gd` | Developers' news and alerts: alert bars, news cards, closed alerts in launcher.cfg |
| `scripts/net.gd` | HTTP helpers |
| `scripts/ui.gd` | The game's black stone UI look |
| `scripts/voxel_drift.gd`, `scripts/ink_weapon.gd` | Drifting voxels, the game's ink loader |

Bree Serif is licensed under the SIL Open Font License (`assets/OFL.txt`).
