# nomm

A personal terminal media browser written in **Python** (curses TUI). It aggregates Anime, Movies and Series sources, keeps results bound to their provider, shows release sizes/qualities, plays with VLC/mpv, and downloads with progress bars and cancellation.

> The old Rust implementation (`src/`, `Cargo.toml`, `Cargo.lock`, `target/`) and internal notes (`info.md`, `codex.md`) are kept locally but ignored by git — they are not part of the Python project.

## Features

- Separate **Anime** and **Movies / Series** modes.
- Providers:
  - **4KHDHub** (Movies / Series): host failover, movie/series quality lists, exact release selection, size verification, parallel mirrors, parallel ranged downloads.
  - **Miruro** (Anime): current page/search parser, Referer/Origin handling, candidate probing, concurrent HLS segment downloader.
  - **GoAnime** via the Go bridge (`bridge/`), optional.
  - **Stremio** (`NOMM_STREMIO_ADDON`), **M3U** (`NOMM_M3U_URL`), **Internet Archive** (open-licensed videos).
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
- CLI tools: `vlc` and/or `mpv`, `yt-dlp`, `ffmpeg` (plus `syncplay` optionally, and Go for GoAnime)

`install.sh` (Linux / Android / macOS) and `install.ps1` (Windows) install these automatically with step-by-step progress output, per-package messages and a verification summary. On Windows, the installer checks your Python version first: `windows-curses` supports Python 3.9–3.13, so if Python 3.15 (or another unsupported version) is detected it asks for confirmation before installing a supported Python 3.12.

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
# or manually:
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
- **GoAnime missing** — install Go and run `cd bridge && go mod download` (or `go run . search ...` once).
- **Old leftover folders** — older versions wrote anime under `Series/`; the app now writes anime under `Anime/`. Leftover `.tmp`/`.part` files are cleaned on startup; completed old files are left untouched.

`syncplay` is optional and only needed for the `s` key.


## License

MIT — see [LICENSE](LICENSE).
