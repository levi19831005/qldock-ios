#!/usr/bin/env bash
# 在 macOS（Xcode 命令行工具）或 GitHub Actions 的 macos runner 上运行。
# 产物：build/QLDock.ipa —— 未签名/adhoc 签名的 arm64 IPA，可直接用 TrollStore 安装。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="QLDock"
BUNDLE_ID="${BUNDLE_ID:-com.qinglongwu.dock.ios.native}"
VERSION="${VERSION:-3.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
MIN_IOS="${MIN_IOS:-15.0}"
OUT_DIR="$ROOT/build"
APP_DIR="$OUT_DIR/Payload/$APP_NAME.app"

rm -rf "$OUT_DIR"
mkdir -p "$APP_DIR"

SWIFT_FILES=$(find "$ROOT/Sources" -name '*.swift' | sort)
echo "==> 编译 Swift (arm64-apple-ios$MIN_IOS)"
echo "$SWIFT_FILES" | sed 's/^/    /'
xcrun --sdk iphoneos swiftc \
  -target "arm64-apple-ios$MIN_IOS" \
  -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" \
  -module-name "$APP_NAME" \
  -swift-version 5 \
  -O -whole-module-optimization \
  -o "$APP_DIR/$APP_NAME" \
  $SWIFT_FILES \
  -framework UIKit -framework SwiftUI

echo "==> 写入 Info.plist"
sed -e "s/__BUNDLE_ID__/$BUNDLE_ID/g" \
    -e "s/__VERSION__/$VERSION/g" \
    -e "s/__BUILD__/$BUILD_NUMBER/g" \
    -e "s/__EXECUTABLE__/$APP_NAME/g" \
    "$ROOT/Resources/Info.plist" > "$APP_DIR/Info.plist"

echo "==> 拷贝 App 图标"
cp "$ROOT"/Resources/AppIcon60x60@2x.png "$APP_DIR/"
cp "$ROOT"/Resources/AppIcon60x60@3x.png "$APP_DIR/"
cp "$ROOT"/Resources/AppIcon76x76@2x.png "$APP_DIR/" 2>/dev/null || true
cp "$ROOT"/Resources/AppIcon83.5x83.5@2x.png "$APP_DIR/" 2>/dev/null || true

echo "==> 拷贝底部标签图标（打平到 .app 根目录，运行时用 UIImage 加载）"
cp "$ROOT"/Resources/icons/*.png "$APP_DIR/"

echo "==> ad-hoc 签名（TrollStore 安装时会用 ldid 重签）"
if command -v codesign >/dev/null 2>&1; then
  codesign --force --sign - --timestamp=none "$APP_DIR" >/dev/null 2>&1 || true
fi

echo "==> 打包 IPA"
(cd "$OUT_DIR" && zip -qry "$APP_NAME.ipa" Payload)

echo "完成: $OUT_DIR/$APP_NAME.ipa"
ls -lh "$OUT_DIR/$APP_NAME.ipa"
