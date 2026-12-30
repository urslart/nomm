# nomm installer for Windows (PowerShell). Run: powershell -ExecutionPolicy Bypass -File .\install.ps1
$ErrorActionPreference = "Continue"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Write-Step($msg) { Write-Host "==> $msg" }
function Have-Command($name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

$PythonExe = $null
$PythonPrefix = @()
if (Have-Command "py") {
    try {
        & py -3 --version *> $null
        if ($LASTEXITCODE -eq 0) { $PythonExe = "py"; $PythonPrefix = @("-3") }
    } catch {}
}
if (-not $PythonExe) {
    foreach ($cand in @("python", "python3")) {
        if (Have-Command $cand) {
            try {
                & $cand --version *> $null
                if ($LASTEXITCODE -eq 0) { $PythonExe = $cand; break }
            } catch {}
        }
    }
}
if (-not $PythonExe) {
    Write-Step "Python was not found. Trying winget/choco/scoop..."
    if (Have-Command "winget") {
        winget install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements
    } elseif (Have-Command "choco") {
        choco install -y python
    } elseif (Have-Command "scoop") {
        scoop install python
    }
    Write-Host "Please install Python 3.9+ from https://www.python.org/downloads/ and run install.ps1 again."
    exit 1
}

function Invoke-Python {
    param([string[]]$PyArgs)
    & $PythonExe @PythonPrefix @PyArgs
}

Write-Step "Installing required tools (best effort via winget/choco/scoop)..."
if (Have-Command "winget") {
    foreach ($id in @("VideoLAN.VLC", "shinchiro.mpv", "yt-dlp.yt-dlp", "Gyan.FFmpeg", "GoLang.Go")) {
        winget install -e --id $id --accept-package-agreements --accept-source-agreements *> $null
    }
} elseif (Have-Command "choco") {
    foreach ($pkg in @("vlc", "mpv", "ffmpeg", "yt-dlp", "golang")) {
        choco install -y $pkg *> $null
    }
} elseif (Have-Command "scoop") {
    foreach ($pkg in @("vlc", "mpv", "ffmpeg", "yt-dlp", "golang")) {
        scoop install $pkg *> $null
    }
} else {
    Write-Host "No winget/choco/scoop found. Install VLC or mpv, ffmpeg and yt-dlp manually and add them to PATH."
}

Write-Step "Installing Python dependencies (requests, beautifulsoup4, windows-curses)..."
$Req = Join-Path $Here "requirements.txt"
Invoke-Python @("-m", "pip", "install", "--user", "-r", $Req)

Write-Step "Installing nomm..."
$InstallDir = Join-Path $env:LOCALAPPDATA "nomm"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -Force (Join-Path $Here "nomm") (Join-Path $InstallDir "nomm.py")
if (Test-Path (Join-Path $Here "bridge")) {
    Copy-Item -Recurse -Force (Join-Path $Here "bridge") (Join-Path $InstallDir "bridge")
}
$BinDir = Join-Path $env:USERPROFILE ".local\bin"
New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
$pySrc = $PythonExe
try {
    $cmdObj = Get-Command $PythonExe -ErrorAction SilentlyContinue
    if ($cmdObj -and $cmdObj.Source) { $pySrc = $cmdObj.Source }
} catch {}
$prefixLine = ($PythonPrefix | ForEach-Object { " $_" }) -join ""
$launcher = Join-Path $BinDir "nomm.cmd"
$cmdText = "@echo off`r`n`"$pySrc`"$prefixLine `"$InstallDir\nomm.py`" %*`r`n"
Set-Content -Encoding ASCII -Path $launcher -Value $cmdText

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (-not $userPath) { $userPath = "" }
if ($userPath -notlike "*$BinDir*") {
    [Environment]::SetEnvironmentVariable("Path", "$BinDir;$userPath", "User")
    Write-Host "Added $BinDir to your user PATH (restart terminal)."
}

Write-Host ""
Write-Host "Done. Restart your terminal and run: nomm"
Write-Host "Default download folder: $env:USERPROFILE\Videos\nomm (Movies / Series / Anime subfolders)"
Write-Host "Uninstall: remove $InstallDir, $launcher, and the PATH entry; optionally pip uninstall windows-curses requests beautifulsoup4"
