# ChildFocus - assemble the USB folder for the school
#
# Run from the ChildFocus folder (PowerShell):
#   powershell -ExecutionPolicy Bypass -File packaging\make-usb-folder.ps1 `
#       -Manuscript "C:\path\to\BookBindv2_ChildFocus.docx" `
#       -DemoVideo  "C:\path\to\demo.mp4" `
#       -Dest       "E:\"
#
# All three parameters are optional. Without -Dest the folder is only built in
# dist\USB\ChildFocus-School-Release. With -Dest it is also copied to the USB
# drive and every file is checked against its SHA-256 checksum.
#
# Before running: merge the release-prep pull request, then
#   git checkout main ; git pull
# so the source code zip matches what you are handing over.

param(
    [string]$Manuscript = '',
    [string]$DemoVideo  = '',
    [string]$Dest       = ''
)

$ErrorActionPreference = 'Stop'

$Repo = Split-Path $PSScriptRoot -Parent
$Rel  = Join-Path $Repo 'dist\release'
$Out  = Join-Path $Repo 'dist\USB'
$Root = Join-Path $Out  'ChildFocus-School-Release'

function Step($m) { Write-Host ''; Write-Host "=== $m ===" -ForegroundColor Cyan }

# ------------------------------------------------------------------ 1. checks
Step '1/6  Checking inputs'
$apk = Join-Path $Rel 'ChildFocus-1.0.0.apk'
$exe = Join-Path $Rel 'ChildFocus-Backend-Setup-x64.exe'
$zip = Join-Path $Rel 'ChildFocus-Backend-Portable-x64.zip'
foreach ($f in @($apk, $exe, $zip)) {
    if (-not (Test-Path $f)) { throw "Missing $f - build the release files first (dist\release)." }
}
if ($Manuscript -ne '' -and -not (Test-Path $Manuscript)) { throw "Manuscript not found: $Manuscript" }
if ($DemoVideo  -ne '' -and -not (Test-Path $DemoVideo))  { throw "Demo video not found: $DemoVideo" }

$branch = (git -C $Repo branch --show-current)
Write-Host "Git branch: $branch"
$dirty = git -C $Repo status --porcelain --untracked-files=no
if ($dirty) {
    Write-Host 'WARNING: you have uncommitted changes. The source zip contains only committed files:' -ForegroundColor Yellow
    $dirty | ForEach-Object { Write-Host "   $_" }
}

# ------------------------------------------------------------------ 2. folders
Step '2/6  Creating folders'
if (Test-Path $Root) { Remove-Item $Root -Recurse -Force }
$dBackend = Join-Path $Root '01_Backend'
$dApp     = Join-Path $Root '02_Android_App'
$dSource  = Join-Path $Root '03_Source_Code'
$dDocs    = Join-Path $Root '04_Documentation'
$dDemo    = Join-Path $Root '05_Demo'
New-Item -ItemType Directory -Force -Path $dBackend, $dApp, $dSource, $dDocs, $dDemo | Out-Null

# ------------------------------------------------------------------ 3. copy
Step '3/6  Copying the release files'
Copy-Item $exe $dBackend
Copy-Item $zip $dBackend
Copy-Item $apk $dApp
if ($Manuscript -ne '') { Copy-Item $Manuscript $dDocs }
if ($DemoVideo  -ne '') { Copy-Item $DemoVideo  $dDemo }

# ------------------------------------------------------------------ 4. source
Step '4/6  Building the source code zip (committed files only, no keys)'
$srcZip = Join-Path $dSource 'ChildFocus-source.zip'
git -C $Repo archive --format=zip --prefix=ChildFocus-source/ -o $srcZip HEAD
if ($LASTEXITCODE -ne 0) { throw 'git archive failed' }

# ------------------------------------------------------------------ 5. docs
Step '5/6  Writing the guides'

@'
CHILDFOCUS - SCHOOL RELEASE 1.0.0
=================================

ChildFocus is an AI-assisted content filtering system for children's YouTube
viewing. It scores videos as Educational, Neutral or Overstimulating, blocks
overstimulating content on the child's Android phone and suggests alternative
videos. It also offers screen-time limits and website blocking.

It has two parts:
  1. The Android app (runs on the child's phone).
  2. The backend (runs on a Windows PC and analyses videos for the app).


WHAT IS ON THIS USB
-------------------
  01_Backend\        Windows installer (.exe) and a no-install portable version (.zip)
  02_Android_App\    The Android app (.apk) and its install guide
  03_Source_Code\    Full source code (zip), without any passwords or keys
  04_Documentation\  Manuscript, installation guide, cover, troubleshooting, notices
  05_Demo\           Demo video (if included)
  SHA256SUMS.txt     Checksums to check that the files are not damaged


WHAT YOU NEED
-------------
  - A Windows 10 or 11 PC, 64-bit, with at least 2 GB of free disk space
  - An Android phone running Android 10 or newer
  - The PC and the phone on the SAME Wi-Fi network
  - An internet connection (the backend downloads video samples from YouTube)
  - A free YouTube Data API v3 key (step 2 below explains how to get one)


QUICK START (about 15 minutes)
------------------------------
1. INSTALL THE BACKEND ON THE PC
   Run 01_Backend\ChildFocus-Backend-Setup-x64.exe. No administrator rights are
   needed. Windows may show "Windows protected your PC" because the installer is
   not code-signed: click "More info", then "Run anyway".
   (No-install option: unzip ChildFocus-Backend-Portable-x64.zip anywhere and use
   start.bat and setup-key.bat inside it.)

2. GET A FREE YOUTUBE API KEY
   a. Go to https://console.cloud.google.com and create a project.
   b. Enable "YouTube Data API v3" for it.
   c. Open APIs & Services > Credentials > Create credentials > API key.
   d. Restrict the key to "YouTube Data API v3".

3. ENTER THE KEY
   Start menu > ChildFocus > "Set YouTube API key". Paste the key and press Enter.

4. START THE BACKEND
   Start menu > ChildFocus > "Start ChildFocus Backend". Keep that window open
   while the app is being used. If Windows Firewall asks, allow "Private networks".
   Test: open http://127.0.0.1:5000/health in a browser on the PC. The page
   should show "status": "ok".

5. INSTALL THE APP ON THE PHONE
   Follow 02_Android_App\INSTALL-APK.txt.

6. CONNECT THE APP TO THE PC
   In the app: gear icon (top right) > scroll down to "Server Connection".
   Type the PC's IP address and tap Test. It should say "Connected".
   To find the IP address: on the PC open Command Prompt, run  ipconfig  and read
   the "IPv4 Address" line of the Wi-Fi adapter.


CHECKING THE FILES (optional)
-----------------------------
Open Command Prompt and run, for example:
  certutil -hashfile "D:\ChildFocus-School-Release\02_Android_App\ChildFocus-1.0.0.apk" SHA256
(replace D: with the drive letter of the USB) and compare the result with the
matching line in SHA256SUMS.txt.


MORE HELP
---------
  04_Documentation\ChildFocus-Installation-Guide.pdf   full installation guide
  04_Documentation\TROUBLESHOOTING.txt                 common problems
  03_Source_Code\RUN-FROM-SOURCE.txt                   running from source code

CONTACT: (add the team's contact details here)
'@ | Set-Content -Path (Join-Path $Root 'START-HERE.txt') -Encoding ASCII

@'
INSTALLING THE ANDROID APP
==========================
Requires Android 10 or newer.

1. Copy ChildFocus-1.0.0.apk to the phone (USB cable or any file transfer).
2. Open the file on the phone. If asked, allow "Install unknown apps" for the
   app you used to open it.
3. If Google Play Protect warns about an app from an unknown developer, choose
   "Install anyway". The app is not distributed through the Play Store.
4. Open ChildFocus and grant the permissions it needs:
     - Display over other apps  (needed to show the block screen)
     - Accessibility service    (needed to detect the video being watched)
   If you skipped them: gear icon (top right) > tap "Enable" next to each one.
5. Set the server address: gear icon > scroll down to "Server Connection" >
   type the IP address of the PC running the backend > Test.
   It should say "Connected: the server is reachable."
6. Open YouTube and play a video.

WHAT TO EXPECT
  - The first analysis of a new video can take up to about a minute. Videos that
    were analysed before are answered almost instantly.
  - If a video is judged Overstimulating, YouTube is sent to the background and a
    "Content Blocked" screen appears with suggested videos. The screen closes when
    one of the suggestions is chosen.
  - Keep the backend window open on the PC while testing.

UNINSTALL
  Settings > Apps > ChildFocus > Uninstall.
'@ | Set-Content -Path (Join-Path $dApp 'INSTALL-APK.txt') -Encoding ASCII

@'
TROUBLESHOOTING
===============

"Test" in the app says it could not reach the server
  - The phone and the PC must be on the same Wi-Fi network (not a guest network).
  - Check the PC's IP address again with:  ipconfig
  - Make sure the backend window is open. Open http://<PC-IP>:5000/health in the
    phone's browser: if that page does not load, the problem is the network.
  - Windows Firewall: allow "Private networks" for the backend when asked. If you
    missed the prompt, open Windows Security > Firewall & network protection >
    Allow an app through firewall, and allow ChildFocus Backend's python.exe on
    Private networks. Also check that the Wi-Fi is set to a Private network.

The backend window closes right away
  - Start it from Start menu > ChildFocus > "Start ChildFocus Backend" so the
    window stays open and shows the error.
  - If it asks for a key, run "Set YouTube API key" first.

YouTube API errors (for example "API key not valid")
  - Run "Set YouTube API key" again and paste the key carefully.
  - Check that "YouTube Data API v3" is enabled for the key's project in Google
    Cloud Console.

The result says it used a thumbnail only
  - The video could not be downloaded, so the system falls back to analysing the
    thumbnail and the text. This is a designed fallback, not a crash.
  - YouTube changes often. To update the downloader, open Command Prompt and run:
      "%LOCALAPPDATA%\Programs\ChildFocus Backend\runtime\python\python.exe" -m pip install -U yt-dlp
    (for the portable zip, run the same command with the path to its
    runtime\python\python.exe).

No block screen appears
  - In the app: gear icon > both permissions must show green. "Display over other
    apps" is required for the block screen.

Windows says "Windows protected your PC"
  - The installer is not code-signed. Click "More info" > "Run anyway".

Where is the data stored?
  - Results are cached in a small database inside the installation folder
    (database\childfocus.db). Deleting that file only clears the cache.
'@ | Set-Content -Path (Join-Path $dDocs 'TROUBLESHOOTING.txt') -Encoding ASCII

@'
THIRD-PARTY SOFTWARE INCLUDED IN THE BACKEND PACKAGE
====================================================
The backend installer and the portable zip include these open-source programs.
Each is distributed under its own license; see the license files shipped with
each program for the full terms.

  - Python (Python Software Foundation License)
  - Node.js (MIT License)
  - FFmpeg - essentials build from https://www.gyan.dev/ffmpeg/builds/
    This build is distributed under the GNU General Public License. Its license
    text is in the installation folder: runtime\ffmpeg\LICENSE.txt
    Source code: https://ffmpeg.org
  - yt-dlp (The Unlicense)
  - Flask, scikit-learn, NumPy, SciPy, librosa, OpenCV, waitress and their
    dependencies (various permissive licenses; see the "licenses" information
    inside each package under runtime\python\Lib\site-packages)

ChildFocus's own source code is in 03_Source_Code\ChildFocus-source.zip.
'@ | Set-Content -Path (Join-Path $dDocs 'THIRD-PARTY-NOTICES.txt') -Encoding ASCII

$runFromSource = Join-Path $PSScriptRoot 'RUN-FROM-SOURCE.txt'
if (Test-Path $runFromSource) {
    Copy-Item $runFromSource $dSource
} else {
    Write-Host 'WARNING: packaging\RUN-FROM-SOURCE.txt not found - the run-from-source guide was not added.' -ForegroundColor Yellow
}

foreach ($name in 'ChildFocus-Installation-Guide.pdf', 'ChildFocus-Installation-Guide.docx', 'ChildFocus-Cover.pdf', 'ChildFocus-Cover.docx') {
    $docPath = Join-Path $PSScriptRoot $name
    if (Test-Path $docPath) {
        Copy-Item $docPath $dDocs
    } else {
        Write-Host "WARNING: packaging\$name not found - it was not added." -ForegroundColor Yellow
    }
}

if ($DemoVideo -eq '') {
@'
Put the demo video here (for example ChildFocus-demo.mp4).
It should show: starting the backend, connecting the app, playing a video,
and the block screen with suggested videos.
'@ | Set-Content -Path (Join-Path $dDemo 'README.txt') -Encoding ASCII
}

# ------------------------------------------------------------------ 6. sums
Step '6/6  Writing checksums'
$sums = Join-Path $Root 'SHA256SUMS.txt'
Get-ChildItem $Root -Recurse -File | Where-Object { $_.FullName -ne $sums } | ForEach-Object {
    $relPath = $_.FullName.Substring($Root.Length + 1)
    $hash = (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower()
    "$hash  $relPath"
} | Set-Content -Path $sums -Encoding ASCII

Write-Host ''
Get-ChildItem $Root -Recurse -File | Select-Object @{n='File';e={$_.FullName.Substring($Root.Length + 1)}}, @{n='MB';e={[math]::Round($_.Length / 1MB, 1)}} | Format-Table -AutoSize
$total = [math]::Round((Get-ChildItem $Root -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)
Write-Host "Folder ready: $Root  ($total MB)" -ForegroundColor Green

# ------------------------------------------------------------------ copy to USB
if ($Dest -ne '') {
    Step 'Copying to the USB drive and verifying'
    if (-not (Test-Path $Dest)) { throw "Destination not found: $Dest" }
    $Target = Join-Path $Dest 'ChildFocus-School-Release'
    robocopy $Root $Target /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed (exit code $LASTEXITCODE)" }
    $global:LASTEXITCODE = 0

    $bad = 0
    Get-Content $sums | ForEach-Object {
        $parts = $_ -split '  ', 2
        $p = Join-Path $Target $parts[1]
        if (-not (Test-Path $p)) {
            Write-Host "MISSING  $($parts[1])" -ForegroundColor Red; $bad++
        } elseif ((Get-FileHash $p -Algorithm SHA256).Hash.ToLower() -ne $parts[0]) {
            Write-Host "CORRUPT  $($parts[1])" -ForegroundColor Red; $bad++
        }
    }
    $sumsCopy = Join-Path $Target 'SHA256SUMS.txt'
    if (-not (Test-Path $sumsCopy)) { Write-Host 'MISSING  SHA256SUMS.txt' -ForegroundColor Red; $bad++ }

    if ($bad -eq 0) { Write-Host "USB copy verified: every file matches its checksum." -ForegroundColor Green }
    else            { throw "$bad file(s) did not copy correctly. Try again or use another USB drive." }
}
