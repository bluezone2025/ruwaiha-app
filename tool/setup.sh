#!/usr/bin/env bash
# Prepares the Ruwaiha app for building (run once from the project folder: bash tool/setup.sh)
set -e
cd "$(dirname "$0")/.."

command -v flutter >/dev/null || { echo "Flutter is not installed: https://docs.flutter.dev/get-started/install"; exit 1; }

# 1) android/ and ios/ folders (lib/ and pubspec.yaml are kept as they are)
if [ ! -d android ] || [ ! -d ios ]; then
  flutter create --org com.ruwaihakw --project-name ruwaiha --platforms ios,android .
fi
rm -f test/widget_test.dart

# 2) app name, internet permission, release signing, iOS settings
python3 tool/patch_platforms.py

# 3) app icon: assets/icon/app_icon.png (1024x1024). If missing, use the website icon for now.
mkdir -p assets/icon
if [ ! -f assets/icon/app_icon.png ]; then
  echo "assets/icon/app_icon.png not found: using the website icon for now (replace it with a 1024x1024 PNG before publishing)"
  curl -fsSL "https://ruwaihakw.com/uploads/settings/ruwaiha-icon-180.png?v=2" -o assets/icon/app_icon.png
  if command -v sips >/dev/null; then sips -z 1024 1024 assets/icon/app_icon.png >/dev/null; fi
fi
[ -f assets/icon/app_icon_fg.png ] || cp assets/icon/app_icon.png assets/icon/app_icon_fg.png

# 4) packages + icons
flutter pub get
dart run flutter_launcher_icons || echo "Icons skipped"

echo
echo "Ready. Try it:   flutter run"
echo "Android build:   flutter build appbundle --release"
echo "iPhone build:    flutter build ipa --release"
