#!/bin/sh
# nomm installer / uninstaller for Linux, Android (Termux), macOS and Windows shells.
set -u

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MODE="install"
[ "${1:-}" = "--uninstall" ] && MODE="uninstall"
[ "${1:-}" = "uninstall" ] && MODE="uninstall"
STEP=0

say() { printf '%s\n' "$*"; }
step() { STEP=$((STEP + 1)); say ""; say "[$STEP] $*"; }
have() { command -v "$1" >/dev/null 2>&1; }

is_termux() {
    [ -n "${TERMUX_VERSION:-}" ] || printf '%s' "${PREFIX:-}" | grep -q 'com.termux'
}

run_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif have sudo; then
        sudo "$@"
    elif have doas; then
        doas "$@"
    else
        say "  (no sudo/doas; trying as current user)"
        "$@"
    fi
}

install_pkgs() {
    # $1 = install command prefix (rest are package names); shows progress per package
    prefix=$1; shift
    [ "$#" -eq 0 ] && return 0
    say "  Installing system packages: $*"
    say "  → running: $prefix $* (output below; this may take a few minutes)"
    if run_root $prefix "$@"; then
        say "  ✓ installed: $*"
        return 0
    fi
    say "  Group install failed; trying each package..."
    for pkg in "$@"; do
        say "  → installing $pkg ..."
        if run_root $prefix "$pkg"; then
            say "  ✓ $pkg"
        else
            say "  ! could not install $pkg (continuing)"
        fi
    done
}

find_python() {
    for cand in python3 python py; do
        if have "$cand"; then
            if "$cand" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)' >/dev/null 2>&1; then
                printf '%s\n' "$cand"
                return 0
            fi
        fi
    done
    return 1
}

install_python_deps() {
    py=$(find_python) || { say "  ! Python 3.9+ was not found; install python3/python and rerun"; return 1; }
    say "  Python: $py — $($py --version 2>&1)"
    req="$DIR/requirements.txt"
    if [ -f "$req" ]; then
        say "  → pip install -r requirements.txt"
        if "$py" -m pip install --user -r "$req"; then
            say "  ✓ Python packages installed"
        elif "$py" -m pip install --user --break-system-packages -r "$req"; then
            say "  ✓ Python packages installed (with --break-system-packages)"
        else
            say "  ! pip install failed; run: $py -m pip install --user -r $req"
        fi
    fi
    if "$py" -c 'import requests, bs4' >/dev/null 2>&1; then
        say "  ✓ requests + beautifulsoup4 import OK"
    else
        say "  ! requests/beautifulsoup4 are missing"
    fi
    case "$(uname -s 2>/dev/null || true)" in
        MINGW*|MSYS*|CYGWIN*)
            if "$py" -c 'import curses' >/dev/null 2>&1; then
                say "  ✓ curses import OK"
            else
                say "  ! Windows curses missing: $py -m pip install --user windows-curses"
            fi
            ;;
    esac
}

install_node_bridge() {
    if [ ! -f "$DIR/package.json" ]; then return 0; fi
    if have npm && have node; then
        say "  → npm install --omit=dev (Vega provider bridge: cheerio)"
        if (cd "$DIR" && npm install --omit=dev 2>&1); then
            say "  ✓ Node bridge dependencies installed"
        else
            say "  ! npm install failed; Vega JS providers may be unavailable"
        fi
    else
        say "  ! node/npm not found; Vega JS providers (Zenda-Cross/vega-providers etc.) need Node.js + cheerio"
    fi
}

build_go_bridge() {
    [ "${NOMM_WITH_GOANIME:-0}" = "1" ] || return 0
    if [ ! -f "$DIR/bridge/main.go" ]; then return 0; fi
    if have go; then
        say "  → go build GoAnime bridge (optional; NOMM_WITH_GOANIME=1)"
        if (cd "$DIR/bridge" && go build -o nomm-bridge .); then
            say "  ✓ GoAnime bridge built"
        else
            say "  ! GoAnime bridge build failed; GoAnime provider stays disabled"
        fi
    else
        say "  ! go not found; install Go first to build the optional GoAnime bridge"
    fi
}

ensure_path_block() {
    rc="$1"
    [ -f "$rc" ] || return 0
    if ! grep -q '# nomm PATH' "$rc" 2>/dev/null; then
        {
            printf '\n# nomm PATH\n'
            printf 'case ":$PATH:" in\n'
            printf '  *":$HOME/.local/bin:"*) ;;\n'
            printf '  *) export PATH="$HOME/.local/bin:$PATH" ;;\n'
            printf 'esac\n'
        } >> "$rc"
        say "  ✓ added ~/.local/bin to PATH in $rc (restart shell or export PATH)"
    fi
}

link_launcher() {
    chmod +x "$DIR/nomm" 2>/dev/null || true
    if is_termux && [ -n "${PREFIX:-}" ]; then
        mkdir -p "$PREFIX/bin" 2>/dev/null || true
        if ln -sf "$DIR/nomm" "$PREFIX/bin/nomm" 2>/dev/null; then
            say "  ✓ $PREFIX/bin/nomm -> $DIR/nomm"
            return 0
        fi
    fi
    mkdir -p "$HOME/.local/bin"
    ln -sf "$DIR/nomm" "$HOME/.local/bin/nomm"
    say "  ✓ $HOME/.local/bin/nomm -> $DIR/nomm"
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *)
            ensure_path_block "$HOME/.profile"
            ensure_path_block "$HOME/.bashrc"
            ensure_path_block "$HOME/.zshrc"
            export PATH="$HOME/.local/bin:$PATH"
            ;;
    esac
}

verify_install() {
    say ""
    say "== Verification =="
    py=$(find_python || true)
    if [ -n "${py:-}" ]; then
        say "  Python: $py — $($py --version 2>&1)"
        if "$py" -c 'import requests, bs4' >/dev/null 2>&1; then say "  requests/bs4: OK"; else say "  requests/bs4: MISSING"; fi
    else
        say "  Python: MISSING"
    fi
    for tool in vlc mpv yt-dlp ffmpeg; do
        if have "$tool"; then say "  $tool: $(command -v "$tool")"; else say "  $tool: not found (optional/feature-limited)"; fi
    done
    if have nomm; then say "  launcher: $(command -v nomm)"; else say "  launcher: run export PATH=\"\$HOME/.local/bin:\$PATH\" or restart shell"; fi
}

uninstall_nomm() {
    say "Uninstalling nomm launcher(s)..."
    rm -f "$HOME/.local/bin/nomm" 2>/dev/null || true
    if [ -n "${PREFIX:-}" ]; then rm -f "$PREFIX/bin/nomm" 2>/dev/null || true; fi
    rm -f "$HOME/.local/share/nomm/state.json" 2>/dev/null || true
    rmdir "$HOME/.local/share/nomm" 2>/dev/null || true
    say "Removed launcher and state. Your downloaded media and installed packages were left untouched."
    say "Remove downloads manually if wanted: ~/Videos/nomm (Linux), ~/storage/downloads/nomm (Termux), %USERPROFILE%\\Videos\\nomm (Windows)"
}

if [ "$MODE" = "uninstall" ]; then
    uninstall_nomm
    exit 0
fi

say "=== nomm installer ==="
OSNAME=$(uname -s 2>/dev/null || echo unknown)
say "Detected: $OSNAME"

# Windows shells (Git Bash / MSYS2 / Cygwin): delegate to PowerShell installer
case "$OSNAME" in
    MINGW*|MSYS*|CYGWIN*)
        if have powershell.exe || have powershell || have pwsh; then
            PW=$(have powershell.exe && echo powershell.exe || (have pwsh && echo pwsh || echo powershell))
            say "Running Windows installer install.ps1..."
            "$PW" -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$DIR/install.ps1" 2>/dev/null || echo "$DIR/install.ps1")"
            exit $?
        fi
        ;;
esac

if is_termux; then
    step "Android / Termux detected"
    if have pkg; then
        say "  → updating package index (pkg update)..."
        pkg update -y >/dev/null 2>&1 || true
        if have termux-setup-storage && [ ! -d "$HOME/storage" ]; then
            say "  → requesting Android storage access (termux-setup-storage)..."
            termux-setup-storage >/dev/null 2>&1 || true
        fi
        for p in python ffmpeg mpv yt-dlp termux-api nodejs; do
            say "  → installing $p ..."
            if pkg install -y "$p"; then
                say "  ✓ $p"
            else
                say "  ! pkg install $p failed (continuing)"
            fi
        done
    fi
    step "Installing Python packages"
    install_python_deps
    step "Installing Node bridge (Vega JS providers)"
    install_node_bridge
    if [ "${NOMM_WITH_GOANIME:-0}" = "1" ]; then
        step "Building GoAnime bridge (optional)"
        build_go_bridge
    fi
    step "Installing nomm launcher"
    link_launcher
    verify_install
    say ""
    say "Done on Termux. Run: nomm"
    say "Default downloads: /Downloads/nomm (or ~/storage/downloads/nomm after termux-setup-storage)"
    say "Tip: mpv/ffmpeg power streaming/downloads; termux-api enables Android external player."
    exit 0
fi

if [ "$OSNAME" = "Darwin" ]; then
    step "macOS detected; installing tools with Homebrew"
    if have brew; then
        for p in python mpv ffmpeg yt-dlp; do
            say "  → brew install $p ..."
            brew install "$p" || say "  ! brew install $p failed"
        done
        say "  → brew install --cask vlc ..."
        brew install --cask vlc || true
    else
        say "  ! Homebrew not found; install Python 3, ffmpeg, mpv, yt-dlp and VLC manually (https://brew.sh)"
    fi
    step "Installing Python packages"
    install_python_deps
    step "Installing Node bridge (Vega JS providers)"
    install_node_bridge
    if [ "${NOMM_WITH_GOANIME:-0}" = "1" ]; then
        step "Building GoAnime bridge (optional)"
        build_go_bridge
    fi
    step "Installing nomm launcher"
    link_launcher
    verify_install
    say "Done. Run: nomm"
    exit 0
fi

step "Linux detected; installing system tools"
if have apt-get; then
    say "  → apt-get update ..."
    run_root apt-get update || true
    install_pkgs "apt-get install -y" python3 python3-pip ffmpeg mpv vlc yt-dlp nodejs npm
elif have dnf; then
    install_pkgs "dnf install -y" python3 python3-pip ffmpeg mpv vlc yt-dlp nodejs npm
elif have yum; then
    install_pkgs "yum install -y" python3 python3-pip ffmpeg mpv vlc yt-dlp nodejs npm
elif have pacman; then
    install_pkgs "pacman -S --needed --noconfirm" python python-pip ffmpeg mpv vlc yt-dlp nodejs npm
elif have zypper; then
    install_pkgs "zypper --non-interactive install" python3 python3-pip ffmpeg mpv vlc yt-dlp nodejs npm
elif have apk; then
    install_pkgs "apk add --no-cache" python3 py3-pip ffmpeg mpv yt-dlp nodejs npm
elif have xbps-install; then
    install_pkgs "xbps-install -Sy" python3 python3-pip ffmpeg mpv vlc yt-dlp nodejs
elif have emerge; then
    install_pkgs "emerge -n" dev-lang/python dev-python/pip media-video/ffmpeg media-video/mpv media-video/vlc net-misc/yt-dlp net-libs/nodejs
else
    say "  ! Unknown package manager; install python3, pip, ffmpeg, mpv, yt-dlp manually."
fi

step "Installing Python packages"
install_python_deps

step "Installing Node bridge (Vega JS providers)"
install_node_bridge

if [ "${NOMM_WITH_GOANIME:-0}" = "1" ]; then
    step "Building GoAnime bridge (optional)"
    build_go_bridge
fi

py=$(find_python || true)
if [ -n "${py:-}" ] && ! have yt-dlp; then
    say "  → yt-dlp missing; installing via pip..."
    "$py" -m pip install --user yt-dlp || "$py" -m pip install --user --break-system-packages yt-dlp || say "  ! could not install yt-dlp"
fi

step "Installing nomm launcher"
link_launcher

verify_install
say ""
say "Done. Run: nomm"
say "Default download folder: ~/Videos/nomm (Movies / Series / Anime subfolders)"
say "If the command is not found yet, restart your shell or run: export PATH=\"\$HOME/.local/bin:\$PATH\""
