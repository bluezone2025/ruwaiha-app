#!/usr/bin/env bash
# Prepares the Ruwaiha app for building (run once from the project folder: bash tool/setup.sh)
set -e
cd "$(dirname "$0")/.."

command -v flutter >/dev/null || { echo "Flutter is not installed: https://docs.flutter.dev/get-started/install"; exit 1; }

# 1) android/, ios/ and web/ folders (lib/ and pubspec.yaml are kept as they are). web/ = the App Studio simulator
if [ ! -d android ] || [ ! -d ios ] || [ ! -d web ]; then
  flutter create --org com.ruwaihakw --project-name ruwaiha --platforms ios,android,web .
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

# 4) fonts with every weight: Jost (English) and Alexandria (Arabic until the Shamel files are added)
fetch_font() { # $1 = Google Fonts family query, $2 = folder under assets/gfonts
  mkdir -p "assets/gfonts/$2"
  touch "assets/gfonts/$2/.keep"
  if ls "assets/gfonts/$2"/*.ttf >/dev/null 2>&1; then return 0; fi
  css=$(curl -fsSL "https://fonts.googleapis.com/css2?family=$1" || true)
  for u in $(echo "$css" | grep -o 'https://fonts.gstatic.com/[^)]*\.ttf' | sort -u); do
    curl -fsSL "$u" -o "assets/gfonts/$2/$(basename "$u")" || true
  done
  echo "Fonts in assets/gfonts/$2: $(ls "assets/gfonts/$2" | grep -c ttf || true)"
}
fetch_font "Jost:wght@300;400;500;600;700" en
fetch_font "Alexandria:wght@300;400;500;600;700" ar

# 5) packages + icons
flutter pub get
dart run flutter_launcher_icons || echo "Icons skipped: add assets/icon/app_icon.png (1024x1024 PNG)"

# 6) the App Store icon (the 1024 "ios-marketing" image in AppIcon). App Store Connect shows this one,
#    not the home screen icons, so write it from the same app_icon.png, without transparency.
ICONSET=ios/Runner/Assets.xcassets/AppIcon.appiconset
STORE_ICON=$(python3 -c "import json;print(next((i['filename'] for i in json.load(open('$ICONSET/Contents.json'))['images'] if i.get('idiom')=='ios-marketing' and i.get('filename')),''))" 2>/dev/null)
if [ -n "$STORE_ICON" ] && [ -f assets/icon/app_icon.png ]; then
  if command -v sips >/dev/null; then
    sips -s format jpeg assets/icon/app_icon.png --out /tmp/bz_store_icon.jpg >/dev/null \
      && sips -s format png -z 1024 1024 /tmp/bz_store_icon.jpg --out "$ICONSET/$STORE_ICON" >/dev/null \
      && echo "App Store icon: $ICONSET/$STORE_ICON"
  else
    python3 -c "from PIL import Image;Image.open('assets/icon/app_icon.png').convert('RGB').resize((1024,1024)).save('$ICONSET/$STORE_ICON')" \
      && echo "App Store icon: $ICONSET/$STORE_ICON" || echo "WARNING: App Store icon not written ($ICONSET/$STORE_ICON)"
  fi
fi

echo
echo "Ready. Try it:   flutter run"
echo "Android build:   flutter build appbundle --release"
echo "iPhone build:    flutter build ipa --release"
