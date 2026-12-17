#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
VERSION="1.1.0"
export CLANG_MODULE_CACHE_PATH="$ROOT/.modcache" SWIFT_MODULECACHE_PATH="$ROOT/.modcache" TMPDIR="$ROOT/.tmp" SWIFTPM_CACHE_ROOT="$ROOT/.swiftpm-cache"
mkdir -p .modcache .tmp .swiftpm-cache

echo "▸ Release-сборка…"
swift build -c release --disable-sandbox -debug-info-format none

APP_DIR="$ROOT/build/Dynamic Island.app"
CONTENTS="$APP_DIR/Contents"
rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources" "$CONTENTS/Frameworks"

cp .build/release/DynamicIsland "$CONTENTS/MacOS/Dynamic Island"
cp -R .build/release/DynamicIsland_DynamicIsland.bundle "$CONTENTS/Resources/"

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Dynamic Island</string>
    <key>CFBundleDisplayName</key><string>Dynamic Island</string>
    <key>CFBundleExecutable</key><string>Dynamic Island</string>
    <key>CFBundleIdentifier</key><string>dev.kett.dynamicisland</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>15.6</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>NSSupportsAutomaticTermination</key><false/>
    <key>NSCalendarsFullAccessUsageDescription</key><string>Нужен для показа событий календаря в острове.</string>
    <key>NSCalendarsUsageDescription</key><string>Нужен для показа событий календаря в острове.</string>
    <key>NSCalendarsWriteOnlyAccessUsageDescription</key><string>Нужен для показа событий календаря в острове.</string>
    <key>NSCameraUsageDescription</key><string>Нужен для превью камеры в острове.</string>
    <key>NSBluetoothAlwaysUsageDescription</key><string>Нужен для отображения статуса Bluetooth-устройств (наушники и др.) в острове.</string>
    <key>NSBluetoothPeripheralUsageDescription</key><string>Нужен для отображения статуса Bluetooth-устройств в острове.</string>
    <key>NSLocalNetworkUsageDescription</key><string>Нужен для поиска устройств поблизости (AirDrop и уведомления о подключениях).</string>
    <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
    <key>NSContactsUsageDescription</key><string>Нужен для отображения имён контактов при входящих звонках в острове.</string>
    <key>NSUserNotificationsUsageDescription</key><string>Нужен для показа системных уведомлений.</string>
    <key>NSAppleMusicUsageDescription</key><string>Нужен для отображения информации о медиатеке в плеере.</string>
    <key>NSAppleEventsUsageDescription</key><string>Нужен для управления System Events при работе с окнами и предпросмотром.</string>
    <key>NSSystemAdministrationUsageDescription</key><string>Нужен для управления уровнем громкости и яркости через остров.</string>
</dict>
</plist>
PLIST

MRA_SRC="$ROOT/Sources/Resources/MediaRemoteAdapter"
if [ -d "$MRA_SRC" ]; then
    cp -R "$MRA_SRC/MediaRemoteAdapter.framework" "$CONTENTS/Frameworks/"
    mkdir -p "$CONTENTS/Resources/MediaRemoteAdapter"
    cp "$MRA_SRC/mediaremote-adapter.pl" "$MRA_SRC/LICENSE" "$CONTENTS/Resources/MediaRemoteAdapter/"
    cp "$ROOT/Sources/Resources/Localization/Localizable.xcstrings" "$CONTENTS/Resources/strings.json"
    /usr/bin/env python3 - "$ROOT/Sources/Resources/Localization/Localizable.xcstrings" "$CONTENTS/Resources" <<'PYLOCAL'
import json
import plistlib
import sys
from pathlib import Path

catalog = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
resources = Path(sys.argv[2])
languages = {}
for key, entry in catalog["strings"].items():
    for language, localization in entry.get("localizations", {}).items():
        value = localization.get("stringUnit", {}).get("value")
        if isinstance(value, str):
            languages.setdefault(language, {})[key] = value
for language, translations in languages.items():
    directory = resources / (language + ".lproj")
    directory.mkdir(parents=True, exist_ok=True)
    with (directory / "Localizable.strings").open("wb") as output:
        plistlib.dump(translations, output, fmt=plistlib.FMT_BINARY)
PYLOCAL
    RES="$ROOT/Sources/Resources"
    [ -d "$RES/FaceID" ] && { mkdir -p "$CONTENTS/Resources/FaceID"; cp "$RES/FaceID/"* "$CONTENTS/Resources/FaceID/" 2>/dev/null; }
    [ -d "$RES/LottieImage" ] && { mkdir -p "$CONTENTS/Resources/LottieImage"; cp "$RES/LottieImage/"* "$CONTENTS/Resources/LottieImage/" 2>/dev/null; }
    if [ -d "$RES/Sounds" ]; then
        mkdir -p "$CONTENTS/Resources/Sounds"
        cp "$RES/Sounds/"* "$CONTENTS/Resources/Sounds/" 2>/dev/null
        mv "$CONTENTS/Resources/Sounds/DynamicNotch_lock.caf" "$CONTENTS/Resources/Sounds/island_lock.caf" 2>/dev/null
        mv "$CONTENTS/Resources/Sounds/DynamicNotch_unlock.caf" "$CONTENTS/Resources/Sounds/island_unlock.caf" 2>/dev/null
    fi
    chmod +x "$CONTENTS/Resources/MediaRemoteAdapter/mediaremote-adapter.pl"
fi

ASSETS="$ROOT/Sources/Resources/Assets.xcassets"
cp "$ASSETS/icons/airdrop.white.imageset/icons8-airdrop-96-2.png" "$CONTENTS/Resources/airdrop.white.png"
cp "$ASSETS/background/backgroundDark.imageset/backgrounddark_universal_1x.png" "$CONTENTS/Resources/backgroundDark.png"
cp "$ASSETS/background/backgroundLight.imageset/backgroundlight_universal_1x.png" "$CONTENTS/Resources/backgroundLight.png"

ICON_SRC="$ROOT/Sources/Resources/icon-1024.png"
if [ -f "$ICON_SRC" ]; then
    ICONSET="$(mktemp -d "${TMPDIR%/}/dynamic-island-icon.XXXXXX")/AppIcon.iconset"
    mkdir -p "$ICONSET"
    for sz in 16 32 128 256 512; do
        /usr/bin/sips -z "$sz" "$sz" "$ICON_SRC" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
        double=$((sz * 2))
        /usr/bin/sips -z "$double" "$double" "$ICON_SRC" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/AppIcon.icns"
    rm -rf "$(dirname "$ICONSET")"
fi

SIGNING_IDENTITY="${CODESIGN_IDENTITY:-}"
if [ -z "$SIGNING_IDENTITY" ] && security find-identity -v -p codesigning | /usr/bin/grep -Fq '"Dynamic Island Local Development"'; then
    SIGNING_IDENTITY="Dynamic Island Local Development"
fi
codesign --force --deep --sign "${SIGNING_IDENTITY:--}" "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
echo "✅ Готово: $APP_DIR"
du -sh "$APP_DIR"
