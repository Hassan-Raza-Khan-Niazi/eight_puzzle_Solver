#!/usr/bin/env bash
set -e
echo "Generating Android / iOS / Web folders for your Flutter version..."
flutter create --org com.suleman --project-name eight_puzzle --platforms=android,ios,web .
flutter pub get
echo "Done! Connect a phone or start an emulator, then run: flutter run"
