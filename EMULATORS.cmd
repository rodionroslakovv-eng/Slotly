@echo off
setlocal EnableExtensions
cd /d "%~dp0" || exit /b 1
if /i "%~1"=="--check" goto check
call :check
if errorlevel 2 goto conflict
if not errorlevel 1 (
  echo Firebase demo-slotly is already running.
  exit /b 0
)
if not defined STUDIO_HOME set "STUDIO_HOME=%ProgramFiles%\Android\Android Studio"
if exist "%STUDIO_HOME%\jbr\bin\java.exe" set "JAVA_HOME=%STUDIO_HOME%\jbr"
if defined JAVA_HOME set "PATH=%JAVA_HOME%\bin;%PATH%"
where npx.cmd >nul 2>&1 || goto missing
where java.exe >nul 2>&1 || goto missing
set "IMPORT_ARG="
if exist ".local-data\firebase-export-metadata.json" set "IMPORT_ARG=--import=.local-data"
call npx.cmd --yes firebase-tools@16.0.1 emulators:start --project demo-slotly --only auth,firestore %IMPORT_ARG% --export-on-exit=.local-data
exit /b %errorlevel%

:check
rem 0 = ready, 1 = ports unused, 2 = startup in progress or conflict.
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; try {$ports=[Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port; if(8080 -notin $ports -and 9099 -notin $ports){exit 1}; if(8080 -notin $ports -or 9099 -notin $ports){exit 2}; $meta=Get-Content -Raw -LiteralPath (Join-Path $env:TEMP 'hub-demo-slotly.json') | ConvertFrom-Json; $url=$meta.origins[0]; if($url -notmatch '^http://127\.0\.0\.1:[0-9]+$'){exit 2}; $hub=Invoke-RestMethod ($url+'/emulators') -TimeoutSec 3; if($hub.auth.port -eq 9099 -and $hub.firestore.port -eq 8080){exit 0}} catch {}; exit 2"
exit /b %errorlevel%
:conflict
echo Firebase is still starting or ports 8080 or 9099 are busy. Check README.md.
exit /b 2
:missing
echo Install Node.js 22 or 24 with npm and Java 21 or later. See README.md.
exit /b 1
