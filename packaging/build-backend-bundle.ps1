# ChildFocus - build the portable Windows backend bundle
# Run from PowerShell:   powershell -ExecutionPolicy Bypass -File packaging\build-backend-bundle.ps1
# Output:                dist\ChildFocus-Backend\   (unzip-and-run, no install needed)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'   # makes downloads much faster in Windows PowerShell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Pkg     = $PSScriptRoot
$Repo    = Split-Path $Pkg -Parent
$Backend = Join-Path $Repo 'backend'
$Dbase   = Join-Path $Repo 'database'
$Out     = Join-Path $Repo 'dist\ChildFocus-Backend'
$Tmp     = Join-Path $Repo 'dist\_download'

function Step($msg)  { Write-Host ""; Write-Host "=== $msg ===" -ForegroundColor Cyan }
function Check($what){ if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" } }
function Get-File($url, $dest) {
    Write-Host "Downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing
}

# ---------------------------------------------------------------- 0. checks
Step '0/8  Checking your machine'
$venvPy = Join-Path $Backend 'venv\Scripts\python.exe'
if (-not (Test-Path $venvPy))                          { throw "Missing $venvPy - the backend venv must exist." }
if (-not (Test-Path (Join-Path $Backend 'requirements.txt'))) { throw 'Missing backend\requirements.txt' }
if (-not (Test-Path (Join-Path $Dbase 'schema.sql')))  { throw 'Missing database\schema.sql' }
$pyVer   = ((& $venvPy --version) -replace 'Python ', '').Trim()
$nodeVer = ((& node --version)).Trim().TrimStart('v')
Write-Host "Python $pyVer, Node $nodeVer"

# ---------------------------------------------------------------- 1. clean
Step '1/8  Creating folders'
if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
New-Item -ItemType Directory -Force -Path $Out, $Tmp | Out-Null
$PyDir   = Join-Path $Out 'runtime\python'
$NodeDir = Join-Path $Out 'runtime\node'
$FfDir   = Join-Path $Out 'runtime\ffmpeg\bin'
New-Item -ItemType Directory -Force -Path $PyDir, $NodeDir, $FfDir | Out-Null

# ---------------------------------------------------------------- 2. python
Step '2/8  Portable Python (embeddable)'
$pyZip = Join-Path $Tmp 'python-embed.zip'
Get-File "https://www.python.org/ftp/python/$pyVer/python-$pyVer-embed-amd64.zip" $pyZip
Expand-Archive -Path $pyZip -DestinationPath $PyDir -Force

# Rewrite the ._pth file: enable site-packages and put the backend folder on the path.
$zipBase = (Get-ChildItem $PyDir -Filter 'python3*.zip' | Select-Object -First 1).BaseName
$pthFile = Get-ChildItem $PyDir -Filter 'python3*._pth' | Select-Object -First 1
@(
    "$zipBase.zip",
    '.',
    'Lib\site-packages',
    '..\..\backend',
    'import site'
) | Set-Content -Path $pthFile.FullName -Encoding ASCII

$py = Join-Path $PyDir 'python.exe'
$getPip = Join-Path $Tmp 'get-pip.py'
Get-File 'https://bootstrap.pypa.io/get-pip.py' $getPip
& $py $getPip --no-warn-script-location; Check 'get-pip'

# ---------------------------------------------------------------- 3. packages
Step '3/8  Installing Python packages (this takes a few minutes)'
& $py -m pip install --no-warn-script-location -r (Join-Path $Backend 'requirements.txt'); Check 'pip install -r requirements.txt'
& $py -m pip install --no-warn-script-location waitress; Check 'pip install waitress'
& $py -m pip install --no-warn-script-location -U --pre "yt-dlp[default]"; Check 'pip install yt-dlp'

# ---------------------------------------------------------------- 4. node
Step '4/8  Portable Node.js'
$nodeZip = Join-Path $Tmp 'node.zip'
Get-File "https://nodejs.org/dist/v$nodeVer/node-v$nodeVer-win-x64.zip" $nodeZip
Expand-Archive -Path $nodeZip -DestinationPath (Join-Path $Tmp 'node') -Force
$nodeSrc = Get-ChildItem (Join-Path $Tmp 'node') -Directory | Select-Object -First 1
Copy-Item (Join-Path $nodeSrc.FullName 'node.exe') $NodeDir
if (Test-Path (Join-Path $nodeSrc.FullName 'LICENSE')) { Copy-Item (Join-Path $nodeSrc.FullName 'LICENSE') (Join-Path $NodeDir 'LICENSE.txt') }

# ---------------------------------------------------------------- 5. ffmpeg
Step '5/8  Portable ffmpeg'
$ffZip = Join-Path $Tmp 'ffmpeg.zip'
Get-File 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip' $ffZip
Expand-Archive -Path $ffZip -DestinationPath (Join-Path $Tmp 'ffmpeg') -Force
$ffBin = Get-ChildItem (Join-Path $Tmp 'ffmpeg') -Recurse -Directory -Filter 'bin' | Select-Object -First 1
Copy-Item (Join-Path $ffBin.FullName 'ffmpeg.exe')  $FfDir
Copy-Item (Join-Path $ffBin.FullName 'ffprobe.exe') $FfDir
$ffRoot = $ffBin.Parent.FullName
if (Test-Path (Join-Path $ffRoot 'LICENSE')) { Copy-Item (Join-Path $ffRoot 'LICENSE') (Join-Path $Out 'runtime\ffmpeg\LICENSE.txt') }

# ---------------------------------------------------------------- 6. source
Step '6/8  Copying backend source and schema'
robocopy $Backend (Join-Path $Out 'backend') /E `
    /XD venv logs __pycache__ tests .pytest_cache .idea `
    /XF .env cookies.txt *.pyc requirements_old.txt requirements_old2.txt `
    /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }
$global:LASTEXITCODE = 0

# remove accidental empty junk files (keep __init__.py)
Get-ChildItem (Join-Path $Out 'backend') -Recurse -File |
    Where-Object { $_.Length -eq 0 -and $_.Name -ne '__init__.py' } |
    Remove-Item -Force
New-Item -ItemType Directory -Force -Path (Join-Path $Out 'backend\logs') | Out-Null

New-Item -ItemType Directory -Force -Path (Join-Path $Out 'database') | Out-Null
Copy-Item (Join-Path $Dbase 'schema.sql') (Join-Path $Out 'database')
if (Test-Path (Join-Path $Dbase 'migrations')) { Copy-Item (Join-Path $Dbase 'migrations') (Join-Path $Out 'database') -Recurse }

# ---------------------------------------------------------------- 7. launchers
Step '7/8  Writing launcher files'

@'
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
if HERE not in sys.path:
    sys.path.insert(0, HERE)

try:
    from dotenv import load_dotenv
    load_dotenv(os.path.join(HERE, ".env"))
except Exception as exc:
    print("[serve] could not load .env:", exc)

from waitress import serve
from app import create_app

app = create_app()

if __name__ == "__main__":
    host = os.getenv("CF_HOST", "0.0.0.0")
    port = int(os.getenv("CF_PORT", "5000"))
    print("")
    print("ChildFocus backend is running.")
    print("  This PC : http://127.0.0.1:%d/health" % port)
    print("  Network : http://<this-PC-IP>:%d/health" % port)
    print("Leave this window open. Press Ctrl+C to stop.")
    print("")
    serve(app, host=host, port=port, threads=4)
'@ | Set-Content -Path (Join-Path $Out 'backend\serve.py') -Encoding UTF8

@'
import os
import sqlite3

BACKEND = os.path.dirname(os.path.abspath(__file__))
ROOT    = os.path.dirname(BACKEND)
DB_DIR  = os.path.join(ROOT, "database")
DB_PATH = os.path.join(DB_DIR, "childfocus.db")
SCHEMA  = os.path.join(DB_DIR, "schema.sql")

os.makedirs(DB_DIR, exist_ok=True)
conn = sqlite3.connect(DB_PATH)
try:
    tables = conn.execute("select count(*) from sqlite_master where type='table'").fetchone()[0]
    if tables == 0:
        with open(SCHEMA, encoding="utf-8-sig") as f:
            conn.executescript(f.read())
        conn.commit()
        print("[init_db] database created.")
    else:
        print("[init_db] database already set up.")
finally:
    conn.close()
'@ | Set-Content -Path (Join-Path $Out 'backend\init_db.py') -Encoding UTF8

@'
@echo off
setlocal
title ChildFocus Backend
cd /d "%~dp0"
set "CF_HOME=%~dp0"
set "PATH=%CF_HOME%runtime\python;%CF_HOME%runtime\python\Scripts;%CF_HOME%runtime\node;%CF_HOME%runtime\ffmpeg\bin;%PATH%"

if not exist "backend\.env" call "%CF_HOME%setup-key.bat"
if not exist "backend\.env" (
    echo No API key was saved. Run setup-key.bat and try again.
    pause
    exit /b 1
)

python backend\init_db.py
if errorlevel 1 (
    echo Database setup failed.
    pause
    exit /b 1
)

cd backend
python serve.py
echo.
echo The server has stopped.
pause
'@ | Set-Content -Path (Join-Path $Out 'start.bat') -Encoding ASCII

@'
@echo off
setlocal
title ChildFocus - YouTube API key
cd /d "%~dp0"
echo ============================================================
echo  ChildFocus needs a YouTube Data API v3 key.
echo  Create one free at: https://console.cloud.google.com/apis/credentials
echo  (enable "YouTube Data API v3" for the project first)
echo ============================================================
echo.
set "YTKEY="
set /p YTKEY=Paste your key and press Enter: 
if "%YTKEY%"=="" (
    echo No key entered. Nothing was saved.
    pause
    exit /b 1
)
set "SK=cf-%RANDOM%%RANDOM%%RANDOM%%RANDOM%"
(
    echo SECRET_KEY=%SK%
    echo YOUTUBE_API_KEY=%YTKEY%
    echo DATABASE_URL=sqlite:///childfocus.db
) > "%~dp0backend\.env"
echo.
echo Saved. You can now run start.bat
pause
'@ | Set-Content -Path (Join-Path $Out 'setup-key.bat') -Encoding ASCII

@'
CHILDFOCUS BACKEND - QUICK START
================================

1. Double-click  setup-key.bat  and paste your YouTube Data API v3 key (first time only).
2. Double-click  start.bat . Keep the window open while using the app.
   - If Windows Firewall asks, allow "Private networks".
3. Test in a browser on this PC:   http://127.0.0.1:5000/health
4. Connect the ChildFocus Android app:
   - Same Wi-Fi: put this PC's IP address in the app (find it with  ipconfig ).
   - USB cable : run  adb reverse tcp:5000 tcp:5000  and use 127.0.0.1.

Optional: for age-restricted videos, place a cookies.txt file in the backend folder.

Nothing here is installed system-wide. Delete the folder to remove it.
Included third-party software: Python, Node.js, ffmpeg (see the LICENSE files in runtime\).
'@ | Set-Content -Path (Join-Path $Out 'README.txt') -Encoding ASCII

# ---------------------------------------------------------------- 8. verify
Step '8/8  Verifying the bundle'
$env:PATH = "$PyDir;$NodeDir;$FfDir;$env:PATH"
Push-Location (Join-Path $Out 'backend')
& $py -c "import flask, cv2, librosa, yt_dlp, sklearn, numpy, waitress; from app import create_app; create_app(); print('imports ok')"; Check 'import test'
Pop-Location
& (Join-Path $NodeDir 'node.exe') --version
& (Join-Path $FfDir 'ffmpeg.exe') -version | Select-Object -First 1

Remove-Item $Tmp -Recurse -Force
$size = [math]::Round((Get-ChildItem $Out -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)
Write-Host ""
Write-Host "DONE. Bundle: $Out  ($size MB)" -ForegroundColor Green
Write-Host "Test it by double-clicking start.bat inside that folder."
