# nomm documentation

`nomm` is a personal terminal media browser written in Python (curses). It searches and plays Anime, Movies and Series from built-in providers, Stremio add-ons, M3U playlists, Internet Archive and user-supplied external providers.

Repository: <https://github.com/urslart/nomm>

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Install and uninstall](#install-and-uninstall)
- [Running and layout](#running-and-layout)
- [Keyboard and mouse controls](#keyboard-and-mouse-controls)
- [Providers and search modes](#providers-and-search-modes)
- [Homepage, focused provider and search scope](#homepage-focused-provider-and-search-scope)
- [Provider filters and priority ranking](#provider-filters-and-priority-ranking)
- [External providers](#external-providers)
- [Standalone local `manifest.json` example](#standalone-local-manifestjson-example)
- [Publishing a provider on GitHub / raw.githubusercontent.com](#publishing-a-provider-on-github--rawgithubusercontentcom)
- [Vega JS provider repositories](#vega-js-provider-repositories)
- [Stremio add-on manifests](#stremio-add-on-manifests)
- [Settings and themes](#settings-and-themes)
- [Downloads](#downloads)
- [State, cache and configuration paths](#state-cache-and-configuration-paths)
- [Troubleshooting](#troubleshooting)
- [Development checks](#development-checks)

## Features

- Separate **Anime** and **Movies / Series** modes.
- Built-in providers:
  - **4KHDHub** (Movies / Series): host failover, movie/series quality lists, release size verification, mirror racing and parallel ranged downloads.
  - **Miruro** (Anime): current search/watch parsing, Referer/Origin handling, stream probing and HLS download fallback.
  - **GoAnime** (optional Go bridge): Anime and some catalogue sources. Disabled unless a compiled bridge exists.
  - **Stremio** built-in search via `NOMM_STREMIO_ADDON`.
  - **M3U** playlists via `NOMM_M3U_URL`.
  - **Internet Archive** open-licensed videos.
- **External providers**:
  - Stremio add-on manifest URLs.
  - nomm JSON provider manifests, local files or HTTP(S) URLs.
  - Vega JS provider repositories (e.g. `Zenda-Cross/vega-providers`) through the local Node bridge.
- Poster metadata and synopsis extraction; Anime posters fall back to **AniList**, then **MAL/Jikan**.
- Media-app style results grid with poster tiles, responsive footer, mouse/touch support and 4-direction grid navigation.
- Live download progress in the footer with cancellation and automatic cleanup.
- Provider inclusion filters and priority ranking 1–5 per mode.
- Cross-platform: Linux, Android/Termux, Windows and macOS.

## Requirements

- Python 3.9+
- Python packages: `requests`, `beautifulsoup4`
- Windows only: `windows-curses` (Python 3.9–3.13)
- Optional CLI tools:
  - `mpv` or `vlc` for playback
  - `ffmpeg` and `yt-dlp` for downloads/media fallback
  - `syncplay` for Syncplay
  - Node.js + `npm install --omit=dev` for Vega JS providers (`vega_bridge.js`)
  - Go only if you explicitly build the optional GoAnime bridge

Install Python dependencies manually if needed:

```sh
python3 -m pip install --user -r requirements.txt
# Debian/Ubuntu with PEP 668:
python3 -m pip install --user --break-system-packages -r requirements.txt
```

## Install and uninstall

### Linux, Android/Termux, macOS

```sh
git clone https://github.com/urslart/nomm.git
cd nomm
./install.sh
nomm
```

The script detects the package manager and installs Python, ffmpeg, mpv/VLC, yt-dlp, Node/npm and Python requirements, installs the Node bridge dependency (`cheerio`), then links the launcher to `~/.local/bin/nomm` (or `$PREFIX/bin/nomm` on Termux). Go is not installed automatically.

Uninstall:

```sh
./install.sh --uninstall
```

### Windows

```powershell
git clone https://github.com/urslart/nomm.git
cd nomm
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

The installer checks the Python version before installing `windows-curses`, copies the app to `%LOCALAPPDATA%\nomm`, creates `%USERPROFILE%\.local\bin\nomm.cmd` and adds it to PATH.

### Optional GoAnime bridge

GoAnime is optional and never compiled automatically during normal searches or setup. To enable it:

```sh
# Install Go manually first, then:
cd bridge && go build -o nomm-bridge .
# or rerun the installer:
NOMM_WITH_GOANIME=1 ./install.sh
```

If no `nomm-bridge` exists, GoAnime is skipped and all other providers continue working.

## Running and layout

```sh
nomm
nomm --help
nomm --version
```

The TUI has:

- **Header**: mode, search box, current player/quality/audio/theme summary.
- **Main area**:
  - Home screen when there are no results.
  - A poster-card grid for search results and saved views.
  - Episode and quality lists where applicable.
  - Settings, External Providers and provider-filter screens.
- **Details panel** on wider terminals: title, provider, size, quality, release info, synopsis and URL.
- **Responsive footer**: download progress bar, status line and contextual hints.

## Keyboard and mouse controls

### Main and search

| Key | Action |
| --- | --- |
| `/` | Start typing a search query |
| `Enter` | Submit search / open selected result / play selected episode |
| `Tab` | Switch between `Anime` and `Movies / Series` |
| `↑/↓` or `k/j` | Move by one row in a grid, or one item in a list |
| `←/→` | Move between cards horizontally in the results grid |
| `Ctrl+P` | Cycle the focused provider for the current mode |
| `Ctrl+A` | Toggle focused-provider search vs all-enabled-provider search |
| `r` | Refetch the current page from the network (search results, episodes, releases) |
| `p` | Play selected episode/release |
| `d` | Download selected episode/release |
| `a` | Download all episodes (episode view) |
| `s` | Open Syncplay |
| `x` | Cancel active downloads |
| `c` | Continue last watch |
| `f` / `F` | Toggle favorite / open favorites |
| `h` | Watch history |
| `o` | Settings |
| `Esc` | Go back; restores the previous full result list |
| `q` | Quit |

Quick toggles: `l` toggles player (VLC/mpv), `v` cycles stream quality, `b` toggles sub/dub, `t` cycles themes, `x` cancels downloads.

### Mouse and touch

- Click/tap a result card to open it.
- Click/tap settings, provider, external-provider rows to activate them.
- Mouse wheel scrolls vertically; horizontal wheel events move left/right in a grid.
- In Termux, terminal touch events are delivered as mouse events when the terminal supports them.

### Provider filter screen

- `Enter` / `Space`: toggle whether a provider is included in that mode.
- `1`–`5`: set priority rank for the selected provider.
- `0`: clear priority.
- `u` / `U`: exclude/include all providers in that mode.
- `j/k` or arrows: move.
- `Esc` or `o`: back.

### External providers screen

- `a`: add a manifest URL or local JSON path.
- `d`: remove the selected source.
- `Enter` / `Space`: toggle the selected source.
- `u` / `U`: disable/enable all external sources.
- `r`: refresh selected source from the network.
- `Esc`: back.

## Providers and search modes

### Anime mode

- Built-in: **Miruro**, optional **GoAnime**.
- External Vega/Stremio/nomm providers assigned to Anime mode.
- Anime posters and synopses are enriched from AniList and fallback Jikan/MAL when missing.

### Movies / Series mode

- Built-in: **4KHDHub**, **Stremio**, **M3U**, **Internet Archive**, optional **GoAnime**.
- External providers assigned to Movies/Series mode.

### Filtering and priority

- A provider must be enabled in its source screen (for external sources) and included in the mode filter to be searched.
- Search results sort ranked providers first (`#1` … `#5`), then unranked included providers.
- Excluded providers are omitted from searches.

## Homepage, focused provider and search scope

On launch, the home screen shows:

- Current focused provider and its position in the enabled-provider list.
- Current search scope (focused or all providers).
- Shortcuts and a Continue/Favorites shelf.

Use:

- `Ctrl+P` to roll to the next enabled provider for the current mode.
- `Ctrl+A` to toggle between focused-provider search and all-enabled-provider search.
- `/` to start a search using the selected scope.

## External providers

External sources are added from **Settings → External providers → a** and may be:

1. A local JSON file path, e.g. `~/manifests/manifest.json` or `/sdcard/providers.json`.
2. An HTTP(S) URL to a JSON file.
3. A Stremio add-on manifest URL.
4. A GitHub repository/tree/blob URL. nomm resolves GitHub URLs to raw content and tries common filenames (`manifest.json`, `nomm.json`, `providers.json`, `providers/index.json`) on `main` and `master`.

New external sources are disabled by default. Enable only the ones you want. All added sources remain listed in the provider filter, marked `(source off)` while their source toggle is disabled.

## Standalone local `manifest.json` example

A standalone local file can be a single provider object or an object containing a `providers` array. A ready-to-use file is included at [`examples/manifest.json`](examples/manifest.json).

```json
{
  "name": "My Local Example Providers",
  "version": 1,
  "providers": [
    {
      "id": "local-archive-example",
      "name": "Archive Example",
      "media": ["movies"],
      "search": {
        "url": "https://archive.org/advancedsearch.php?q=title%3A%28{query}%29+AND+mediatype%3Amovies&fl[]=identifier&fl[]=title&fl[]=year&rows=8&output=json",
        "format": "json",
        "items": "response.docs",
        "title": "title",
        "id": "identifier",
        "subtitle": "year"
      },
      "stream": {
        "url": "https://archive.org/metadata/{id}",
        "format": "json",
        "items": "files",
        "link": "name",
        "title": "format",
        "filter": {
          "path": "name",
          "ends_with": ".mp4"
        },
        "link_template": "https://archive.org/download/{id}/{link}"
      }
    }
  ]
}
```

Save it locally, for example `~/manifests/manifest.json`, then in nomm press **Settings → External providers → `a`** and type that path. Press `Enter` to add it, then enable the source and select it in the provider filter.

### Provider manifest fields

| Field | Purpose |
| --- | --- |
| `name` | Display name of the manifest |
| `providers` | List of provider definitions (or a single provider object) |
| `id` | Unique provider id |
| `name` | Provider display name |
| `media` | `["movies"]`, `["series"]`, `["anime"]`, or `["all"]` |
| `search.url` | URL template; `{query}` is URL-encoded |
| `search.method` | `GET` (default) or `POST` |
| `search.headers` | Extra HTTP headers |
| `search.format` | `json` or `html` |
| `search.items` | JSON path / CSS selector for result rows |
| `search.title` / `id` / `link` / `subtitle` | Field paths or HTML selectors |
| `search.filter` | Require a field to equal/contain/match/starts/ends |
| `search.link_template` | Build a stream URL from result fields |
| `episodes` | Optional episode request configuration, same shape as search/stream |
| `stream` | Stream resolution configuration |
| `stream.link` | Field/selector for stream URL |
| `stream.title` | Field/selector for stream label |
| `stream.referer`, `origin`, `cookie`, `user_agent` | Optional request metadata |
| `image` / `poster` | Optional poster field for search results |
| `synopsis` / `description` | Optional synopsis field |

JSON paths use dot notation (`response.docs`, `data.results`). HTML configs use `item_selector` plus selectors such as `attr:href` and `text`.

## Publishing a provider on GitHub / raw.githubusercontent.com

To share a local `manifest.json` through GitHub:

1. Create a GitHub repository, e.g. `my-nomm-providers`.
2. Put `manifest.json` at the repository root (or `nomm.json`, `providers.json`, or `providers/index.json`).
3. Commit and push to `main` (or `master`).
4. Use the raw URL:
   ```text
   https://raw.githubusercontent.com/<user>/<repo>/main/manifest.json
   ```
5. In nomm: **Settings → External providers → `a`**, paste that raw URL, press Enter.

You can also paste the normal GitHub page URL:

```text
https://github.com/<user>/<repo>
https://github.com/<user>/<repo>/blob/main/manifest.json
```

nomm converts GitHub URLs to raw content and tries common manifest names on `main` then `master`.

Notes:

- Keep the manifest public so `raw.githubusercontent.com` can serve it.
- After editing a published manifest, use `r` in External Providers to refresh it in nomm.
- Use HTTPS URLs only for stream links; avoid localhost/private IPs and archive/executable payloads.

## Vega JS provider repositories

Vega repositories use a top-level JSON array like:

```json
[
  {"type": "source", "name": "Zenda-Cross", "disabled": true},
  {"type": "global", "display_name": "4khdHub", "value": "4khdhub", "version": "2.23"}
]
```

Each entry points to a module folder such as `dist/<value>/` containing `posts.js`, `meta.js`, `stream.js`, `catalog.js`, `episodes.js`, and `settings.js`. nomm adds each provider individually through its Node bridge (`vega_bridge.js` + `cheerio`). New Vega providers are disabled by default; enable only the ones you need.

Example:

```text
https://raw.githubusercontent.com/Zenda-Cross/vega-providers/main/manifest.json
```

or simply add:

```text
https://github.com/Zenda-Cross/vega-providers
```

## Stremio add-on manifests

nomm supports Stremio manifests with `resources` and `types` fields, for example:

```text
https://v3-cinemeta.strem.io/manifest.json
```

The add-on must expose catalogs/search endpoints for search and stream endpoints for playable streams. Stremio sources are also disabled by default after adding.

## Settings and themes

Press `o` in the main view. Settings include:

- Player: VLC / mpv
- Stream quality: best / 1080p / 720p / 480p / 360p
- Download quality
- Audio: dub / sub
- Subtitles toggle
- Audio/subtitle language preferences
- Resume position
- Downloads folder
- Parallel downloads (1–4)
- Startup mode
- Theme
- Clear history / favorites
- Provider filters (Anime / Movies/Series)
- External providers
- Reset settings

Built-in themes: `Mocha`, `Latte`, `Macchiato`, `Frappe`, `Nord`, `TokyoNight`, `Dracula`, `Gruvbox`, `RosePine`, `HighContrast`.

## Downloads

- Default locations:
  - Linux/macOS: `~/Videos/nomm`
  - Windows: `%USERPROFILE%\Videos\nomm`
  - Android/Termux: `/Downloads/nomm`, then `~/storage/downloads/nomm`, `/storage/emulated/0/Downloads/nomm`, `~/Downloads/nomm`
- Output is split into `Anime/`, `Movies/`, and `Series/`.
- Existing files are skipped.
- Partial `.tmp`/`.part` files are cleaned up on startup.
- Download progress appears in the footer; press `x` to cancel.
- External release sizes are probed from the actual host with HEAD/Range requests; HLS sizes sum segment lengths. If the probe fails, the UI shows `file size fetch error`.

## State, cache and configuration paths

- Linux/macOS/Termux state: `~/.local/share/nomm/state.json`
- Windows state: `%APPDATA%\nomm\state.json`
- Node/Vega module cache: `~/.cache/nomm/vega`
- Optional GoAnime binary lookup: `./bridge/nomm-bridge` or `~/.cache/nomm/nomm-bridge`

`state.json` stores favorites, history, last watch, recent searches, settings, external sources and provider filters/ranks.

## Troubleshooting

- **Go CPU usage during setup/search**: GoAnime is optional and no longer compiled by searches. Build it manually only if needed.
- **Esc feels delayed**: nomm sets curses `ESCDELAY` to 25 ms.
- **External providers show but do nothing**: check whether the source is enabled in External Providers and included in the current mode's provider filter.
- **Provider filter is empty**: add/enable a source first, then open the mode filter.
- **No speech/stream**: try changing quality, player, or enable another mirror/provider.
- **File size fetch error**: the host rejected HEAD/Range probes or the link is dead; try another quality or provider.
- **Node bridge missing**: install Node/npm and run `npm install --omit=dev` in the nomm directory.
- **4KHDHub hosts change**: the provider attempts known mirrors automatically; update nomm if all fail.

## Development checks

```sh
python3 -m py_compile nomm
sh -n install.sh
```

Run the app locally with:

```sh
./nomm
```

No push is performed by nomm; changes remain local until you commit/push them yourself.
