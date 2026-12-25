@echo off
cd /d "%~dp0"
set /p PROJECT=Firebase project ID:
if "%PROJECT%"=="" exit /b 1
call flutter pub get || goto end
call firebase login || goto end
call dart pub global activate flutterfire_cli || goto end
call dart pub global run flutterfire_cli:flutterfire configure --project=%PROJECT% --platforms=android,web --android-package-name=kz.uib.slotly --out=lib/firebase_options.dart || goto end
echo Check your Firestore rules before publishing. Existing remote rules will be replaced.
choice /M "Publish firestore.rules to this project"
if errorlevel 2 goto end
call firebase deploy --only firestore:rules --project "%PROJECT%"
:end
pause
