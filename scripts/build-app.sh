#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="ScrollSplit"
BUNDLE_ID="com.jincy97.ScrollSplit"
VERSION="${VERSION:-1.0.0}"

UNIVERSAL=false
INSTALL=false
PACKAGE=false

for arg in "$@"; do
    case "$arg" in
        --universal) UNIVERSAL=true ;;
        --install) INSTALL=true ;;
        --package) PACKAGE=true ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--universal] [--install] [--package]" >&2
            exit 1
            ;;
    esac
done

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGING_DIR"' EXIT

STAGED_APP="$STAGING_DIR/${APP_NAME}.app"
CONTENTS_DIR="$STAGED_APP/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$STAGING_DIR/${APP_NAME}.iconset"

cd "$ROOT_DIR"
if [[ "$UNIVERSAL" == "true" ]]; then
    echo "==> Building universal release binary (arm64 + x86_64)..."
    swift build -c release --arch arm64 --arch x86_64
    BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/${APP_NAME}"
else
    echo "==> Building native release binary..."
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
fi

if [[ ! -x "$BIN_PATH" ]]; then
    echo "Error: release binary not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> Generating app icon..."
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$DIST_DIR"
swift "$ROOT_DIR/scripts/generate-icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "==> Packaging ${APP_NAME}.app (v${VERSION})..."
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
if [[ -z "$SIGN_IDENTITY" ]]; then
    SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Developer ID Application|Apple Development/ {print $2; exit}' || true)"
fi
if [[ -z "$SIGN_IDENTITY" ]]; then
    SIGN_IDENTITY="-"
fi

echo "==> Code signing ${APP_NAME}.app with identity: ${SIGN_IDENTITY}"
xattr -cr "$STAGED_APP"
codesign --force --deep --sign "$SIGN_IDENTITY" "$STAGED_APP"
codesign --verify --deep --strict "$STAGED_APP"

rm -rf "$APP_BUNDLE"
ditto --norsrc --noextattr "$STAGED_APP" "$APP_BUNDLE"

if [[ "$INSTALL" == "true" ]]; then
    INSTALL_TARGET="/Applications/${APP_NAME}.app"
    echo "==> Installing to ${INSTALL_TARGET}..."
    rm -rf "$INSTALL_TARGET"
    ditto --norsrc --noextattr "$STAGED_APP" "$INSTALL_TARGET"
    codesign --verify --deep --strict "$INSTALL_TARGET"
    echo "==> Installed successfully: $INSTALL_TARGET"
fi

if [[ "$PACKAGE" == "true" ]]; then
    ARCHIVE_BASE="${APP_NAME}-v${VERSION}-macOS"
    ZIP_PATH="$DIST_DIR/${ARCHIVE_BASE}.zip"
    DMG_PATH="$DIST_DIR/${ARCHIVE_BASE}.dmg"
    DMG_STAGE="$STAGING_DIR/dmg"

    echo "==> Creating distributable ZIP and DMG..."
    rm -f "$ZIP_PATH" "$DMG_PATH"
    ditto -c -k --sequesterRsrc --keepParent "$STAGED_APP" "$ZIP_PATH"

    mkdir -p "$DMG_STAGE"
    ditto --norsrc --noextattr "$STAGED_APP" "$DMG_STAGE/${APP_NAME}.app"
    ln -s /Applications "$DMG_STAGE/Applications"
    GUIDE_IMG="$ROOT_DIR/promo-video/out/ScrollSplit-首次打开必看.png"
    if [[ -f "$GUIDE_IMG" ]]; then
        cp "$GUIDE_IMG" "$DMG_STAGE/首次打开必看.png"
    fi
    hdiutil create -volname "${APP_NAME}" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH"

    (cd "$DIST_DIR" && shasum -a 256 "${ARCHIVE_BASE}.zip" "${ARCHIVE_BASE}.dmg" > "${ARCHIVE_BASE}.sha256.txt")
    echo "==> Packaged:"
    echo "    $ZIP_PATH"
    echo "    $DMG_PATH"
fi

echo "==> Built successfully: $APP_BUNDLE"
