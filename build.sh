#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -f android/gradlew ]]; then
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  flutter create --platforms=android --org com.evgendalf --project-name vpn --no-pub "$tmp"
  cp -R "$tmp/android" .
fi
cp platform/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
cp platform/MainActivity.kt android/app/src/main/kotlin/com/evgendalf/vpn/MainActivity.kt
cp platform/ic_evgendalf.xml android/app/src/main/res/drawable/ic_evgendalf.xml
python3 - <<'PY'
from pathlib import Path
import re
p=Path('android/app/build.gradle.kts'); s=p.read_text(); p.write_text(re.sub(r'minSdk\s*=\s*flutter.minSdkVersion','minSdk = 29',s))
PY
flutter pub get
flutter test
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter build apk --debug --target-platform android-arm64
printf '\nAPK: build/app/outputs/flutter-apk/app-debug.apk\n'
