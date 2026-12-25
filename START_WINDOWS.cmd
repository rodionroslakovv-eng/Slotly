@echo off
setlocal EnableExtensions
cd /d "%~dp0" || exit /b 1
if not defined STUDIO_HOME set "STUDIO_HOME=%ProgramFiles%\Android\Android Studio"
if not defined ANDROID_HOME set "ANDROID_HOME=%ANDROID_SDK_ROOT%"
if not defined ANDROID_HOME set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
if exist "%STUDIO_HOME%\jbr\bin\java.exe" set "JAVA_HOME=%STUDIO_HOME%\jbr"
if defined JAVA_HOME set "PATH=%JAVA_HOME%\bin;%PATH%"
where flutter.bat >nul 2>&1 || set "PATH=C:\src\flutter\bin;%PATH%"
where flutter.bat >nul 2>&1 || goto missing
if not exist "%STUDIO_HOME%\bin\studio64.exe" goto missing
if not exist "%ANDROID_HOME%\platform-tools\adb.exe" goto missing
if not exist "pubspec.yaml" goto missing
call flutter.bat pub get
if errorlevel 1 goto failed
call EMULATORS.cmd --check
if errorlevel 2 goto conflict
if not errorlevel 1 goto studio
start "Slotly Firebase" "%ComSpec%" /d /k call EMULATORS.cmd

:studio
rem The existing IDE receives the project directory when it is already open.
start "" "%STUDIO_HOME%\bin\studio64.exe" "%CD%"
"%ANDROID_HOME%\platform-tools\adb.exe" devices | findstr /b /c:"emulator-" >nul
if not errorlevel 1 goto wait
tasklist /fi "imagename eq qemu-system-x86_64.exe" | findstr /i "qemu-system-x86_64" >nul
if not errorlevel 1 goto wait
if not exist "%ANDROID_HOME%\emulator\emulator.exe" goto manual
"%ANDROID_HOME%\emulator\emulator.exe" -list-avds | findstr /x /c:"Medium_Phone" >nul
if errorlevel 1 goto manual
start "" "%ANDROID_HOME%\emulator\emulator.exe" -avd Medium_Phone
goto wait

:manual
echo Start an Android virtual device from Device Manager in Android Studio.
:wait
echo Waiting for Firebase Auth and Firestore. Keep the Firebase terminal open.
for /l %%i in (1,1,100) do (
  call EMULATORS.cmd --check
  if not errorlevel 1 goto ready
  timeout /t 3 /nobreak >nul
)
echo Firebase is not ready. See the Slotly Firebase terminal.
goto failed
:ready
echo Firebase is ready. Select Medium Phone or your Android emulator.
echo Open lib\main.dart in Android Studio and click Run once the device boots.
exit /b 0
:conflict
echo Check ports 8080 and 9099. If demo-slotly is starting, wait and retry.
goto failed
:missing
echo Check Flutter, Android Studio and Android SDK. See README.md.
:failed
pause
exit /b 1
