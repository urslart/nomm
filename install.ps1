# nomm installer for Windows (PowerShell).
# Run: powershell -ExecutionPolicy Bypass -File .\install.ps1
$ErrorActionPreference = "Continue"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:Step = 0

function Write-Step($msg) {
    $script:Step += 1
    Write-Host ""
    Write-Host "[$($script:Step)] $msg" -ForegroundColor Cyan
}
function Write-Info($msg) { Write-Host "  $msg" }
function Write-Ok($msg) { Write-Host "  [ok] $msg" -ForegroundColor Green }
function Write-Warn2($msg) { Write-Host "  [warning] $msg" -ForegroundColor Yellow }
function Have-Command($name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

function Test-SupportedPythonVersion($version) {
    try {
        $parts = $version.Split(".")
        $major = [int]$parts[0]; $minor = [int]$parts[1]
        return ($major -eq 3 -and $minor -ge 9 -and $minor -le 13)
    } catch { return $false }
}

function Get-PythonInfo {
    if (Have-Command "py") {
        foreach ($v in @("3.12", "3.13", "3.11", "3.10", "3.9", "3")) {
            $arg = "-$v"
            $out = & py $arg -c "import sys; print('%d.%d.%d' % sys.version_info[:3])" 2>$null
            if ($LASTEXITCODE -eq 0 -and $out) {
                $ver = ($out | Select-Object -First 1).ToString().Trim()
                return @{ Exe = "py"; Prefix = @($arg); Version = $ver }
            }
        }
    }
    foreach ($cand in @("python", "python3")) {
        if (Have-Command $cand) {
            $out = & $cand -c "import sys; print('%d.%d.%d' % sys.version_info[:3])" 2>$null
            if ($LASTEXITCODE -eq 0 -and $out) {
                $ver = ($out | Select-Object -First 1).ToString().Trim()
                return @{ Exe = $cand; Prefix = @(); Version = $ver }
            }
        }
    }
    return $null
}

function Invoke-PyInfo {
    param($Info, [string[]]$PyArgs)
    $all = @()
    if ($Info.Prefix) { $all += $Info.Prefix }
    $all += $PyArgs
    & $Info.Exe @all
}

function Install-SupportedPython {
    Write-Info "Installing Python 3.12 (supported by windows-curses)..."
    if (Have-Command "winget") {
        Write-Info "-> winget install Python.Python.3.12"
        winget install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements
        return $true
    } elseif (Have-Command "choco") {
        Write-Info "-> choco install python312"
        choco install -y python312
        return $true
    } elseif (Have-Command "scoop") {
        Write-Info "-> scoop install python312"
        scoop install python312
        return $true
    }
    Write-Warn2 "No winget/choco/scoop found. Install Python 3.12 from https://www.python.org/downloads/release/python-3120/ and rerun install.ps1."
    return $false
}

Write-Host "=== nomm installer (Windows) ===" -ForegroundColor Cyan

Write-Step "Checking Python version (curses requires Python 3.9-3.13 on Windows)"
$Info = Get-PythonInfo
if (-not $Info) {
    Write-Warn2 "Python was not found."
    $answer = Read-Host "Install a supported Python 3.12 now? [y/N]"
    if ($answer -notmatch "^(y|yes)$") {
        Write-Host "Cancelled. Install Python 3.12 manually and rerun this script."
        exit 1
    }
    if (-not (Install-SupportedPython)) { exit 1 }
    $Info = Get-PythonInfo
    if (-not $Info) {
        Write-Warn2 "Python 3.12 was installed but is not visible in this terminal yet. Close/reopen PowerShell and run install.ps1 again."
        exit 1
    }
}
if (-not (Test-SupportedPythonVersion $Info.Version)) {
    Write-Warn2 "Detected Python $($Info.Version), but windows-curses is not supported on this version (supported: 3.9-3.13)."
    $answer = Read-Host "Download and install Python 3.12 now? [y/N]"
    if ($answer -notmatch "^(y|yes)$") {
        Write-Host "Cancelled. nomm needs Python 3.9-3.13 with windows-curses; install a supported Python and rerun."
        exit 1
    }
    if (-not (Install-SupportedPython)) { exit 1 }
    $Info = Get-PythonInfo
    if (-not $Info -or -not (Test-SupportedPythonVersion $Info.Version)) {
        Write-Warn2 "The new Python is not visible in this terminal yet. Close/reopen PowerShell and run install.ps1 again."
        exit 1
    }
}
Write-Ok "Using Python $($Info.Version) ($($Info.Exe) $($Info.Prefix -join ' '))"

Write-Step "Installing required tools (VLC, mpv, ffmpeg, yt-dlp, Go)"
if (Have-Command "winget") {
    foreach ($id in @("VideoLAN.VLC", "shinchiro.mpv", "yt-dlp.yt-dlp", "Gyan.FFmpeg", "OpenJS.NodeJS.LTS")) {
        Write-Info "-> winget install $id ..."
        winget install -e --id $id --accept-package-agreements --accept-source-agreements
    }
} elseif (Have-Command "choco") {
    foreach ($pkg in @("vlc", "mpv", "ffmpeg", "yt-dlp", "nodejs-lts")) {
        Write-Info "-> choco install $pkg ..."
        choco install -y $pkg
    }
} elseif (Have-Command "scoop") {
    foreach ($pkg in @("vlc", "mpv", "ffmpeg", "yt-dlp", "nodejs-lts")) {
        Write-Info "-> scoop install $pkg ..."
        scoop install $pkg
    }
} else {
    Write-Warn2 "No winget/choco/scoop found. Install VLC or mpv, ffmpeg, yt-dlp (and Go for GoAnime) manually and add them to PATH."
}

Write-Step "Installing Python packages (requests, beautifulsoup4, windows-curses)"
$Req = Join-Path $Here "requirements.txt"
Write-Info "-> pip install --user -r requirements.txt"
Invoke-PyInfo $Info @("-m", "pip", "install", "--user", "-r", $Req)
if ($LASTEXITCODE -ne 0) {
    Write-Warn2 "pip install returned exit code $LASTEXITCODE. Try manually: py -3.12 -m pip install --user -r requirements.txt"
}
Invoke-PyInfo $Info @("-c", "import curses, requests, bs4; print('  [ok] curses, requests, beautifulsoup4 import OK')")

Write-Step "Installing nomm files"
$InstallDir = Join-Path $env:LOCALAPPDATA "nomm"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -Force (Join-Path $Here "nomm") (Join-Path $InstallDir "nomm.py")
if (Test-Path (Join-Path $Here "bridge")) {
    Copy-Item -Recurse -Force (Join-Path $Here "bridge") (Join-Path $InstallDir "bridge")
}
foreach ($extra in @("vega_bridge.js", "dramabox_decrypt.js", "package.json", "package-lock.json")) {
    $srcExtra = Join-Path $Here $extra
    if (Test-Path $srcExtra) { Copy-Item -Force $srcExtra (Join-Path $InstallDir $extra) }
}
Write-Ok "copied to $InstallDir"
if (Have-Command "npm") {
    Write-Info "-> npm install --omit=dev (Vega provider bridge: cheerio)"
    Push-Location $InstallDir
    npm install --omit=dev
    Pop-Location
    Write-Ok "Node bridge dependencies installed"
} else {
    Write-Warn2 "node/npm not found; Vega JS providers need Node.js and cheerio"
}
if ($env:NOMM_WITH_GOANIME -eq "1") {
    if ((Have-Command "go") -and (Test-Path (Join-Path $InstallDir "bridge\main.go"))) {
        Write-Info "-> go build GoAnime bridge (optional)"
        Push-Location (Join-Path $InstallDir "bridge")
        go build -o nomm-bridge.exe .
        $goCode = $LASTEXITCODE
        Pop-Location
        if ($goCode -eq 0) { Write-Ok "GoAnime bridge built" }
        else { Write-Warn2 "GoAnime bridge build failed; GoAnime disabled" }
    } else {
        Write-Warn2 "go not found; install Go to build optional GoAnime bridge"
    }
}

$BinDir = Join-Path $env:USERPROFILE ".local\bin"
New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
$pySrc = $Info.Exe
try {
    $cmdObj = Get-Command $Info.Exe -ErrorAction SilentlyContinue
    if ($cmdObj -and $cmdObj.Source) { $pySrc = $cmdObj.Source }
} catch {}
$prefixLine = ($Info.Prefix | ForEach-Object { " $_" }) -join ""
$launcher = Join-Path $BinDir "nomm.cmd"
$cmdText = "@echo off`r`n`"$pySrc`"$prefixLine `"$InstallDir\nomm.py`" %*`r`n"
Set-Content -Encoding ASCII -Path $launcher -Value $cmdText
Write-Ok "launcher: $launcher"

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (-not $userPath) { $userPath = "" }
if ($userPath -notlike "*$BinDir*") {
    [Environment]::SetEnvironmentVariable("Path", "$BinDir;$userPath", "User")
    Write-Ok "added $BinDir to your user PATH"
}

Write-Step "Verification"
foreach ($tool in @("vlc", "mpv", "yt-dlp", "ffmpeg", "go")) {
    $found = Get-Command $tool -ErrorAction SilentlyContinue
    if ($found) { Write-Ok "$tool -> $($found.Source)" }
    else { Write-Warn2 "$tool not found on PATH (some features may be limited)" }
}
# Common Windows install locations that may not be on PATH yet
foreach ($guess in @(
    (Join-Path $env:ProgramFiles "VideoLAN\VLC\vlc.exe"),
    (Join-Path ${env:ProgramFiles(x86)} "VideoLAN\VLC\vlc.exe"),
    (Join-Path $env:LOCALAPPDATA "Programs\mpv\mpv.exe")
)) {
    if ($guess -and (Test-Path $guess)) { Write-Ok "found: $guess" }
}

Write-Host ""
Write-Host "Done. Restart your terminal and run: nomm" -ForegroundColor Green
Write-Host "Default download folder: $env:USERPROFILE\Videos\nomm (Movies / Series / Anime subfolders)"
Write-Host "Uninstall: remove $InstallDir, $launcher, and the PATH entry; optionally pip uninstall windows-curses requests beautifulsoup4"
