#!/bin/sh
# nomm installer / uninstaller for Linux, Android (Termux), macOS and Windows shells.
set -u

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MODE="install"
[ "${1:-}" = "--uninstall" ] && MODE="uninstall"
[ "${1:-}" = "uninstall" ] && MODE="uninstall"

say() { printf '%s\n' "$*"; }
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
        say "warning: no sudo/doas, trying as current user: $*"
        "$@"
    fi
}

install_pkgs() {
    # $1 = install command prefix (rest are package names); tries the group, then each package
    prefix=$1; shift
    if [ "$#" -eq 0 ]; then return 0; fi
    if run_root $prefix "$@" >/dev/null 2>&1; then
        say "installed: $*"
        return 0
    fi
    say "warning: group install failed, trying packages individually..."
    for pkg in "$@"; do
        if run_root $prefix "$pkg" >/dev/null 2>&1; then
            say "installed: $pkg"
        else
            say "warning: could not install package '$pkg' (continuing)"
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
    py=$(find_python) || { say "warning: Python 3.9+ not found; install python3/python first"; return 1; }
    say "Python: $py ($($py --version 2>&1))"
    req="$DIR/requirements.txt"
    if [ -f "$req" ]; then
        if "$py" -m pip install --user -r "$req" >/dev/null 2>&1; then
            say "installed Python packages from requirements.txt"
        elif "$py" -m pip install --user --break-system-packages -r "$req" >/dev/null 2>&1; then
            say "installed Python packages (with --break-system-packages)"
        else
            say "warning: pip install failed; try: $py -m pip install --user -r $req"
        fi
    fi
    if ! "$py" -c 'import requests, bs4' >/dev/null 2>&1; then
        say "warning: Python modules requests/beautifulsoup4 are still missing. Install pip and run:"
        say "  $py -m pip install --user -r $req"
    fi
    if [ "$(uname -s 2>/dev/null | cut -c1-5)" = "MINGW" ] || [ "$(uname -s 2>/dev/null | cut -c1-5)" = "MSYS_" ] || [ "${OS:-}" = "Windows_NT" ]; then
        "$py" -c 'import curses' 2>/dev/null || say "warning: install windows-curses: $py -m pip install --user windows-curses"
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
        say "added ~/.local/bin to PATH in $rc (restart shell or export PATH)"
    fi
}

link_launcher() {
    chmod +x "$DIR/nomm" 2>/dev/null || true
    if is_termux && [ -n "${PREFIX:-}" ] && [ -w "$PREFIX/bin" ]; then
        ln -sf "$DIR/nomm" "$PREFIX/bin/nomm"
        say "installed: $PREFIX/bin/nomm -> $DIR/nomm"
        return 0
    fi
    if [ -n "${PREFIX:-}" ] && is_termux; then
        mkdir -p "$PREFIX/bin" 2>/dev/null || true
        if ln -sf "$DIR/nomm" "$PREFIX/bin/nomm" 2>/dev/null; then
            say "installed: $PREFIX/bin/nomm -> $DIR/nomm"
            return 0
        fi
    fi
    mkdir -p "$HOME/.local/bin"
    ln -sf "$DIR/nomm" "$HOME/.local/bin/nomm"
    say "installed: $HOME/.local/bin/nomm -> $DIR/nomm"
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

uninstall_nomm() {
    say "Uninstalling nomm launcher(s)..."
    rm -f "$HOME/.local/bin/nomm" 2>/dev/null || true
    if [ -n "${PREFIX:-}" ]; then rm -f "$PREFIX/bin/nomm" 2>/dev/null || true; fi
    rm -f "$HOME/.local/share/nomm/state.json" 2>/dev/null || true
    rmdir "$HOME/.local/share/nomm" 2>/dev/null || true
    say "Removed launcher and state. Your downloaded media and installed packages were left untouched."
    say "Remove downloads manually if wanted: ~/Videos/nomm (Linux), ~/storage/downloads/nomm (Termux), %USERPROFILE%\\Videos (Windows)"
}

if [ "$MODE" = "uninstall" ]; then
    uninstall_nomm
    exit 0
fi

# Windows shells (Git Bash / MSYS2 / Cygwin): delegate to PowerShell installer
OSNAME=$(uname -s 2>/dev/null || echo unknown)
case "$OSNAME" in
    MINGW*|MSYS*|CYGWIN*)
        if have powershell.exe || have powershell || have pwsh; then
            PW=$(have powershell.exe && echo powershell.exe || (have pwsh && echo pwsh || echo powershell))
            say "Detected Windows shell; running install.ps1..."
            "$PW" -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$DIR/install.ps1" 2>/dev/null || echo "$DIR/install.ps1")"
            exit $?
        fi
        ;;
esac

if is_termux; then
    say "Detected Android / Termux"
    if have pkg; then
        pkg update -y >/dev/null 2>&1 || true
        if have termux-setup-storage && [ ! -d "$HOME/storage" ]; then
            say "Requesting Android storage access (termux-setup-storage)..."
            termux-setup-storage >/dev/null 2>&1 || true
        fi
        for p in python ffmpeg mpv yt-dlp termux-api golang; do
            if have pkg; then pkg install -y "$p" >/dev/null 2>&1 && say "installed: $p" || say "warning: pkg install $p failed (continuing)"; fi
        done
        # VLC is not packaged on Termux; mpv is used automatically.
    fi
    install_python_deps
    link_launcher
    say ""
    say "Done on Termux. Run: nomm"
    say "Default downloads: /Downloads/nomm (or ~/storage/downloads/nomm after termux-setup-storage)"
    say "Tip: install mpv/ffmpeg for best streaming and downloads; termux-api enables Android external player."
    exit 0
fi

if [ "$OSNAME" = "Darwin" ]; then
    say "Detected macOS"
    if have brew; then
        brew install python mpv ffmpeg yt-dlp go >/dev/null 2>&1 || say "warning: brew install failed partially"
        brew install --cask vlc >/dev/null 2>&1 || true
    else
        say "Homebrew not found; install Python 3, ffmpeg, mpv, yt-dlp, VLC manually or from https://brew.sh"
    fi
    install_python_deps
    link_launcher
    say "Done. Run: nomm"
    exit 0
fi

say "Detected Linux ($OSNAME)"
if have apt-get; then
    run_root apt-get update >/dev/null 2>&1 || true
    install_pkgs "apt-get install -y" python3 python3-pip ffmpeg mpv vlc yt-dlp golang-go
elif have dnf; then
    install_pkgs "dnf install -y" python3 python3-pip ffmpeg mpv vlc yt-dlp golang
elif have yum; then
    install_pkgs "yum install -y" python3 python3-pip ffmpeg mpv vlc yt-dlp golang
elif have pacman; then
    install_pkgs "pacman -S --needed --noconfirm" python python-pip ffmpeg mpv vlc yt-dlp go
elif have zypper; then
    install_pkgs "zypper --non-interactive install" python3 python3-pip ffmpeg mpv vlc yt-dlp go
elif have apk; then
    install_pkgs "apk add --no-cache" python3 py3-pip ffmpeg mpv yt-dlp go
elif have xbps-install; then
    install_pkgs "xbps-install -Sy" python3 python3-pip ffmpeg mpv vlc yt-dlp go
elif have emerge; then
    install_pkgs "emerge -n" dev-lang/python dev-python/pip media-video/ffmpeg media-video/mpv media-video/vlc net-misc/yt-dlp dev-lang/go
else
    say "warning: unknown Linux package manager; install python3, pip, ffmpeg, mpv and yt-dlp manually."
fi

install_python_deps
link_launcher

# fallback pip installs for missing CLI tools if package managers lacked them
py=$(find_python || true)
if [ -n "${py:-}" ]; then
    have yt-dlp || { say "Installing yt-dlp via pip..."; "$py" -m pip install --user yt-dlp >/dev/null 2>&1 || "$py" -m pip install --user --break-system-packages yt-dlp >/dev/null 2>&1 || true; }
fi
for tool in python3 vlc mpv yt-dlp ffmpeg; do
    have "$tool" || say "warning: '$tool' not found on PATH. Some playback/download features may be limited."
done

say ""
say "Done. Run: nomm"
say "Default download folder: ~/Videos/nomm (Movies / Series / Anime subfolders)"
say "If the command is not found yet, restart your shell or run: export PATH=\"\$HOME/.local/bin:\$PATH\""
