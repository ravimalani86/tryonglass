#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo 'Install Flutter and the Android SDK first.' >&2; exit 1; }
flutter create --platforms=android --org com.tryonglass --project-name try_on_glass --no-pub .
if [[ ! -f android/gradle/wrapper/gradle-wrapper.jar ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  flutter create --platforms=android --org com.tryonglass --project-name try_on_glass --no-pub "$tmp/try_on_glass"
  for file in gradlew gradlew.bat gradle/wrapper/gradle-wrapper.jar; do
    cp "$tmp/try_on_glass/android/$file" "android/$file"
  done
fi
chmod +x android/gradlew
flutter pub get
echo 'Setup complete. Run flutter analyze, flutter test, then flutter run.'
