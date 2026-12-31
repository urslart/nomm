# nomm

A personal terminal media browser written in **Python** (curses TUI). It aggregates Anime, Movies and Series sources, keeps results bound to their provider, shows release sizes/qualities, plays with VLC/mpv, and downloads with progress bars and cancellation.

See **[docs.md](docs.md)** for full documentation, external provider formats and GitHub raw hosting instructions.

## Features

- Separate **Anime** and **Movies / Series** modes.
- Providers:
  - **4KHDHub** (Movies / Series): host failover, movie/series quality lists, exact release selection, size verification, parallel mirrors, parallel ranged downloads.
  - **Miruro** (Anime): current page/search parser, Referer/Origin handling, candidate probing, concurrent HLS segment downloader.
  - **GoAnime** via the Go bridge (`bridge/`), optional.
  - **Stremio** (`NOMM_STREMIO_ADDON`), **M3U** (`NOMM_M3U_URL`), **Internet Archive** (open-licensed videos).
  - **External providers** (Settings → External providers): add Stremio addon manifest URLs or nomm JSON provider manifests from GitHub/local files; manage/toggle/refresh/remove them in-app.
- Boxed TUI with two-line result rows, details panel, scrollbar, size indicators, live download progress bar and `x` cancel.
- Settings menu (`o`): player, stream quality, download quality, audio, subtitles, languages, resume position, downloads folder, parallel downloads, startup mode, 10-color theme, clear history/favorites, reset.
- Separate download folders for `Anime/`, `Movies/`, `Series/`, with automatic skipping of already-downloaded files and cleanup of `.tmp`/`.part` leftovers.
- Cross-platform: Linux (all major distros), Android/Termux, Windows, macOS.

## Built from these repositories

- **GoAnime** — <https://github.com/alvarorichard/GoAnime> (GoAnime provider via `bridge/` using its public Go library)
- **ani-cli** — <https://github.com/pystardust/ani-cli> (Miruro flow and yt-dlp/ffmpeg anime download flags)
- **MovieBox-Tui** — <https://github.com/mesamirh/MovieBox-Tui> (4KHDHub provider logic, download folder layout, Termux/Windows compatibility reference)

## Requirements

- Python 3.9+
- Python packages: `requests`, `beautifulsoup4`; on Windows also `windows-curses`
- CLI tools: `vlc` and/or `mpv`, `yt-dlp`, `ffmpeg` (plus `syncplay` optionally; Go is only needed if you opt into the optional GoAnime bridge)

`install.sh` (Linux / Android / macOS) and `install.ps1` (Windows) install these automatically with step-by-step progress output, per-package messages and a verification summary. On Windows, the installer checks your Python version first: `windows-curses` supports Python 3.9–3.13, so if Python 3.15 (or another unsupported version) is detected it asks for confirmation before installing a supported Python 3.12.

## Optional GoAnime bridge

GoAnime is the only feature that can use Go, and it is **optional**. The core app and all other providers run on Python alone (Node.js is only needed for Vega JS providers). GoAnime is skipped automatically unless a compiled `nomm-bridge` binary exists in `bridge/` or `~/.cache/nomm/`.

To enable GoAnime:

```bash
# install Go manually, then:
cd bridge && go build -o nomm-bridge .
# or rerun the installer with:
NOMM_WITH_GOANIME=1 ./install.sh
```

The Go bridge is never compiled automatically during normal searches or setup.

## Install

### Linux — runs `install.sh` (detects apt, dnf/yum, pacman, zypper, apk, xbps, emerge)

```sh
git clone https://github.com/urslart/nomm.git nomm
cd nomm
./install.sh
nomm
```

It installs Python/pip, ffmpeg, mpv, VLC, yt-dlp, Go (best effort), the Python requirements, and symlinks `nomm` into `~/.local/bin/nomm` (adding `~/.local/bin` to your shell PATH if needed).

### Android / Termux

```sh
pkg install -y python git
git clone https://github.com/urslart/nomm.git nomm
cd nomm
./install.sh
nomm
```

On Termux, `install.sh` runs `pkg install` for `python`, `ffmpeg`, `mpv`, `yt-dlp`, `termux-api`, `golang`, calls `termux-setup-storage` when needed, installs Python packages, and links `nomm` into `$PREFIX/bin/nomm`. VLC is not packaged on Termux, so mpv / Android external player is used automatically.

### Windows

> **Python version note:** `windows-curses` supports Python **3.9–3.13**. If the installer finds Python 3.15 (or any unsupported version), it will explain the issue and ask for confirmation before installing Python 3.12 automatically.

PowerShell:

```powershell
git clone https://github.com/urslart/nomm.git nomm
cd nomm
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Or from Git Bash / MSYS2 / Cygwin:

```sh
./install.sh
```

The Windows installer uses `winget`, `choco` or `scoop` (best effort) for VLC/mpv/ffmpeg/yt-dlp/Go, installs `requests`, `beautifulsoup4` and `windows-curses`, copies the app to `%LOCALAPPDATA%\nomm`, creates `%USERPROFILE%\.local\bin\nomm.cmd` and adds that folder to your user PATH. Restart the terminal before running `nomm`.

### Manual Python dependency fallback

```sh
python3 -m pip install --user -r requirements.txt
# Debian/Ubuntu PEP 668:
python3 -m pip install --user --break-system-packages -r requirements.txt
```

### macOS

```sh
./install.sh   # uses Homebrew for python, mpv, ffmpeg, yt-dlp, go and VLC cask (best effort)
```

## Default download locations

`Settings → Downloads folder` lets you change this at any time.

- **Linux:** `~/Videos/nomm`
- **Windows:** `%USERPROFILE%\Videos\nomm` (`~\Videos\nomm`)
- **Android / Termux:** `/Downloads/nomm` when that path is available; otherwise `~/storage/downloads/nomm` (`/storage/emulated/0/Downloads/nomm`), then `~/Downloads/nomm`

Inside the download root files are split into:

```text
~/Videos/nomm/
├── Anime/
│   └── <Title>/Season 1/<Title> - S01E01.mkv
├── Movies/
│   └── <Title>/<Title> - 1080p 9.36 GB.mkv
└── Series/
    └── <Title>/Season 5/<Title> - S05E08 - 1080p 15.06 GB.mkv
```

Existing completed files are skipped, release quality/size tags prevent collisions, and `.tmp` / `.part` / `.ytdl` artifacts are cleaned after finish/cancel and on startup.

## Usage

```sh
nomm            # or: ~/Projects/nomm/nomm
```

Keys:

| Key | Action |
| --- | --- |
| `/` | Search |
| `Enter` | Submit search / open title / play / open quality list |
| `Tab` | Switch Anime ↔ Movies / Series |
| `↑/↓` or `j`/`k` | Move selection |
| `p` | Play selected episode/release |
| `d` | Download selected episode/release |
| `a` | Download all listed episodes (parallel) |
| `s` | Open in Syncplay |
| `x` | Cancel all active downloads |
| `f` / `F` | Favorite / open favorites |
| `h` | Watch history |
| `c` | Continue last watched |
| `r` | Repeat last search |
| `o` | Settings menu |
| `l` / `v` / `b` / `t` | Quick toggle player / stream quality / sub-dub / theme (cycles MovieBox-Tui themes) |
| `Esc` | Back / close |
| `q` | Quit |

Examples:

1. **Movie:** press `Tab` until `MOVIES / SERIES` → `/` → type `Daredevil` → `Enter` → choose the title → pick a release (e.g. `9.36 GB`) → `p` to play or `d` to download.
2. **Anime:** press `Tab` until `ANIME` → `/` → type `naruto` → `Enter` → open `Miruro` result → press `Enter` on an episode to choose quality → `p` / `d`.
3. **Batch download:** open a series → on the episode list press `a`; progress is shown as `3/12 episodes` and `x` cancels.
4. **Change downloads folder:** `o` → move to `Downloads folder` → `Enter`/`e` → type path → `Enter`.
5. **Windows:** run `nomm` in Windows Terminal / PowerShell after restarting the shell.
6. **Termux:** run `termux-setup-storage` once, then `nomm`; install `mpv` for streams requiring headers and `termux-api` for external Android player.

## External providers

Open `o` → **External providers** → `a` to add a source; `Enter` toggles enabled, `r` refreshes, `d` removes, `Esc` goes back.

Supported source types:

1. **Vega JS provider repositories** — e.g. `https://github.com/Zenda-Cross/vega-providers` (or its raw `manifest.json`). Vega manifests are top-level arrays with `value`/`version` entries and module folders `dist/<value>/*.js` (`posts.js`, `meta.js`, `stream.js`, `catalog.js`, `episodes.js`, `settings.js`).
   - Providers are added as individual entries. A subset is enabled by default; press `Enter` on any provider to toggle it. Search/meta/stream calls run through the local Node bridge (`vega_bridge.js`) with a `cheerio` dependency; install scripts run `npm install` for you. Requires Node.js/npm.
   - Provider modules are cached in `~/.cache/nomm/vega` for 10 minutes.
2. **Stremio addon manifest URL** — e.g. `https://v3-cinemeta.strem.io/manifest.json` or any addon whose manifest has `resources` + `types` + `catalogs`.
   - Search walks the addon catalogs (`/catalog/<type>/<id>/search=<query>.json`), series metadata uses `/meta/series/<id>.json` to list episodes, and streams come from `/stream/<type>/<id>.json`.
   - `behaviorHints.proxyHeaders.request` headers (`Referer`, `Origin`, `Cookie`, `User-Agent`) are forwarded to the player/downloader.
   - Catalog-only addons (like Cinemeta) work for search; add a stream-capable addon too if it provides the streams.
3. **nomm JSON provider manifest** — any HTTP(S) URL or local `.json` path, e.g. `examples/internet-archive-provider.json`.
   - Top level: `{ "name": "...", "providers": [ ... ] }`.
   - Each provider: `id`, `name`, optional `media` (`anime`/`movies`/`series`/`all`), optional `search`, `episodes`, `stream` blocks.
   - Each block: `url` template (`{query}` URL-encoded, `{id}`, `{parent}`), `method`, `headers`, `format` (`json` or `html`), and extraction fields:
     - JSON: `items` (dot path), `title`, `id`/`link`, `subtitle`, optional `filter` (`path` + `equals`/`contains`/`ends_with`/`starts_with`), optional `link_template`.
     - HTML: `item_selector` (or `items`), `title`, `id`/`link` (e.g. `attr:href` or `a@href`), `subtitle`.
   - Stream blocks may set `referer`, `origin`, `cookie`, `user_agent` for playback/download.
   - Sources can be added by GitHub repo URL, GitHub file URL, raw JSON URL, or local path:
     - Repo URL (`https://github.com/owner/repo`) tries `manifest.json`, `nomm.json`, `providers.json`, `providers/index.json` on `main` then `master`.
     - `github.com/owner/repo/blob/<branch>/<file>.json` is converted to its raw URL; `tree/<branch>/<folder>` checks manifest files inside that folder.
     - Direct `raw.githubusercontent.com/...` JSON URLs work as-is.
     - A JSON file may be `{ "providers": [...] }`, a single provider object `{id, name, search/stream/...}`, or a top-level array of provider objects.

Example:

```sh
# inside nomm: o → External providers → a
/workspace/examples/internet-archive-provider.json
# or after cloning:
~/Projects/nomm/examples/internet-archive-provider.json
# or paste a Stremio addon manifest:
https://v3-cinemeta.strem.io/manifest.json
```

> CloudStream extension repositories (`repo.json` + Kotlin/Java extension JARs) use a separate JVM plugin API and cannot run directly in nomm; only JSON/Stremio/Vega JS sources are supported. Ports of individual CloudStream providers would need to be implemented as nomm JSON or Vega JS providers.

External providers appear alongside built-in sources in Movies / Series and Anime searches, with their own badge (e.g. `Stremio · Cinemeta`, `Archive Example · Nomm Example Providers`). Their items work with favorites/history/downloads and quality lists.

### Optional environment variables

- `NOMM_STREMIO_ADDON` — Stremio add-on manifest URL to enable Stremio search/resolve.
- `NOMM_M3U_URL` — local path or URL of an M3U/M3U8 playlist for Live TV search.
- `NOMM_GO_BRIDGE` — path to a prebuilt Go bridge binary (otherwise `bridge/nomm-bridge` or `go run .` is used).

## Settings (`o`)

Navigable with `j/k` or arrows; `Enter`/`Left`/`Right` changes values, `e` edits text, `Esc`/`o` closes:

- Player (VLC/mpv; automatic fallback to whichever is installed)
- Stream quality (`best/1080p/720p/480p/360p`)
- Download quality (`same/best/1080p/720p/480p/360p`)
- Audio (`sub`/`dub`)
- Subtitles on/off
- Preferred languages (mpv audio/subtitle preference list)
- Resume playback position on/off
- Downloads folder (editable path)
- Parallel downloads / range connections (1–4)
- Startup mode (Anime / Movies / Series)
- Theme — 10 MovieBox-Tui-style themes: Mocha, Latte, Macchiato, Frappe, Nord, TokyoNight, Dracula, Gruvbox, RosePine, HighContrast (`t` cycles them)
- Clear watch history / Clear favorites / Reset settings

Settings and state are saved to `~/.local/share/nomm/state.json` (on Windows `%APPDATA%\nomm\state.json`).

## Uninstall

### Linux / macOS / Android / Termux

```sh
./install.sh --uninstall
```

 or manually:
```sh 
rm -f ~/.local/bin/nomm              # Linux/macOS
rm -f "$PREFIX/bin/nomm"             # Termux
rm -rf ~/.local/share/nomm
# optional: remove your media downloads
rm -rf ~/Videos/nomm ~/storage/downloads/nomm
```

Then optionally remove system packages with your package manager (e.g. `sudo apt remove vlc mpv ffmpeg yt-dlp golang-go python3-pip`, `pkg uninstall mpv ffmpeg yt-dlp golang` on Termux). Python packages: `python3 -m pip uninstall requests beautifulsoup4`.

### Windows (PowerShell)

```powershell
Remove-Item -Recurse -Force "$env:LOCALAPPDATA\nomm"
Remove-Item -Force "$env:USERPROFILE\.local\bin\nomm.cmd"
# remove %USERPROFILE%\.local\bin from your user PATH via System Properties if desired
py -3 -m pip uninstall -y windows-curses requests beautifulsoup4
# optional: remove downloaded media
Remove-Item -Recurse -Force "$env:USERPROFILE\Videos\nomm"
```

## Troubleshooting

- **`nomm: command not found`** — restart the shell, or run `export PATH="$HOME/.local/bin:$PATH"` (Termux: the launcher is in `$PREFIX/bin`).
- **No player found** — install `vlc` or `mpv`; `install.sh` does this automatically. On Termux install `mpv` and optionally `termux-api`.
- **Windows curses error** — run `py -3 -m pip install --user -r requirements.txt` to install `windows-curses`.
- **GoAnime missing** — GoAnime is optional and skipped by default. To enable it, install Go manually and run `cd bridge && go build -o nomm-bridge .` (or rerun the installer with `NOMM_WITH_GOANIME=1 ./install.sh`).
- **Old leftover folders** — older versions wrote anime under `Series/`; the app now writes anime under `Anime/`. Leftover `.tmp`/`.part` files are cleaned on startup; completed old files are left untouched.

`syncplay` is optional and only needed for the `s` key.


## License

MIT — see [LICENSE](LICENSE).
