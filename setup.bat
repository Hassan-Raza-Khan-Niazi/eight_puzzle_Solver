@echo off
echo Generating Android / iOS / Web folders for your Flutter version...
call flutter create --org com.suleman --project-name eight_puzzle --platforms=android,ios,web .
call flutter pub get
echo.
echo Done! Connect a phone or start an emulator, then run:  flutter run
pause
