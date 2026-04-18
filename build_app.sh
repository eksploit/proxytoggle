#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_OUT="/Applications/ProxyToggle.app"
SWIFT_SRC="$SCRIPT_DIR/ProxyToggle.swift"
ICNS="$SCRIPT_DIR/AppIcon.icns"
PLIST_LABEL="ru.ekspl0it.ProxyToggle"
LAUNCH_AGENT="$HOME/Library/LaunchAgents/${PLIST_LABEL}.plist"

echo "==> Проверка Xcode CLT..."
if ! xcode-select -p &>/dev/null; then
    echo "  Установи: xcode-select --install"
    exit 1
fi

# Останавливаем старый экземпляр
killall ProxyToggle 2>/dev/null || true
launchctl unload "$LAUNCH_AGENT" 2>/dev/null || true
sleep 0.5

echo "==> Компиляция ProxyToggle (arm64 + x86_64 universal)..."
TMP_BIN="$(mktemp /tmp/ProxyToggleBin_XXXX)"

swiftc \
    -framework Cocoa \
    -framework UserNotifications \
    -target arm64-apple-macos12.0 \
    -o "${TMP_BIN}_arm64" \
    "$SWIFT_SRC"

swiftc \
    -framework Cocoa \
    -framework UserNotifications \
    -target x86_64-apple-macos12.0 \
    -o "${TMP_BIN}_x86" \
    "$SWIFT_SRC"

lipo -create -output "$TMP_BIN" "${TMP_BIN}_arm64" "${TMP_BIN}_x86"
rm -f "${TMP_BIN}_arm64" "${TMP_BIN}_x86"

echo "==> Создаю .app bundle..."
rm -rf "$APP_OUT"
mkdir -p "$APP_OUT/Contents/MacOS"
mkdir -p "$APP_OUT/Contents/Resources"

cp "$TMP_BIN" "$APP_OUT/Contents/MacOS/ProxyToggle"
chmod +x "$APP_OUT/Contents/MacOS/ProxyToggle"
rm -f "$TMP_BIN"

[[ -f "$ICNS" ]] && cp "$ICNS" "$APP_OUT/Contents/Resources/AppIcon.icns"

cat > "$APP_OUT/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>ProxyToggle</string>
    <key>CFBundleIdentifier</key>
    <string>ru.ekspl0it.ProxyToggle</string>
    <key>CFBundleName</key>
    <string>ProxyToggle</string>
    <key>CFBundleDisplayName</key>
    <string>Proxy Toggle</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>NSUserNotificationAlertStyle</key>
    <string>banner</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>LSMultipleInstancesProhibited</key>
    <true/>
</dict>
</plist>
PLIST

xattr -cr "$APP_OUT" 2>/dev/null || true
codesign --force --deep --sign - "$APP_OUT" 2>/dev/null || true

echo "==> Создаю LaunchAgent (автозапуск + правильный старт)..."
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$LAUNCH_AGENT" << LAPLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${PLIST_LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${APP_OUT}/Contents/MacOS/ProxyToggle</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>StandardOutPath</key>
    <string>/tmp/ProxyToggle.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/ProxyToggle.log</string>
</dict>
</plist>
LAPLIST

launchctl load "$LAUNCH_AGENT"

echo ""
echo "✅  Готово: $APP_OUT"
echo "   Архитектура: $(lipo -info "$APP_OUT/Contents/MacOS/ProxyToggle" 2>/dev/null | grep -o 'arm64.*')"
echo ""
echo "   Приложение запущено и добавлено в автозапуск (LaunchAgent)."
echo "   Иконка появится в меню-баре вверху справа."
echo ""
echo "   Управление:"
echo "   Остановить:   launchctl unload ~/Library/LaunchAgents/${PLIST_LABEL}.plist"
echo "   Запустить:    launchctl load   ~/Library/LaunchAgents/${PLIST_LABEL}.plist"
echo "   Удалить:      launchctl unload ~/Library/LaunchAgents/${PLIST_LABEL}.plist && rm ~/Library/LaunchAgents/${PLIST_LABEL}.plist"
