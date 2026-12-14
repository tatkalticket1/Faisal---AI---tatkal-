#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v flutter >/dev/null || { echo 'Flutter SDK is required. Install Flutter and add it to PATH.'; exit 1; }
flutter create --platforms=android .
flutter pub get
flutter build apk --release
printf '\nAPK: %s\n' "$PWD/build/app/outputs/flutter-apk/app-release.apk"
