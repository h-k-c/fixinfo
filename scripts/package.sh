#!/bin/bash
# 打包 FixInfo 并安装到 /Applications
# 关键：固定使用同一张 Developer ID 证书签名。
# 若用 ad-hoc 签名，每次构建的签名都会变，macOS 会认为"不是同一个 App"，
# 之前授予的辅助功能权限随之失效（表现为权限给了但 App 仍提示未授权）。
set -euo pipefail

IDENTITY="${FIXINFO_IDENTITY:-Developer ID Application: Kaicheng Hu (7T73244V8V)}"
TEAM="${FIXINFO_TEAM:-7T73244V8V}"
BUILD_DIR="${TMPDIR:-/tmp}/fixinfo-build"
APP="/Applications/FixInfo.app"

cd "$(dirname "$0")/.."

xcodebuild -project FixInfo.xcodeproj -scheme FixInfo -configuration Release \
  -derivedDataPath "$BUILD_DIR" build \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO > /dev/null

BUILT="$BUILD_DIR/Build/Products/Release/FixInfo.app"

# 构建号 = 提交数；工作区有未提交改动时 +1，保证"build == HEAD"始终成立
BUILD_NO="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
if ! git diff --quiet HEAD 2>/dev/null || [ -n "$(git ls-files --others --exclude-standard)" ]; then
  BUILD_NO=$((BUILD_NO + 1))
fi
VERSION="$(defaults read "$BUILT/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo 1.0)"
plutil -replace CFBundleVersion -string "$BUILD_NO" "$BUILT/Contents/Info.plist"

echo "签名：$IDENTITY"
codesign --force --deep --options runtime --timestamp --sign "$IDENTITY" "$BUILT"

# 记住是否在运行，装完帮你自动拉起来
WAS_RUNNING=0
if pgrep -f "FixInfo.app/Contents/MacOS/FixInfo" > /dev/null; then
  WAS_RUNNING=1
  pkill -f "FixInfo.app/Contents/MacOS/FixInfo" 2>/dev/null || true
  sleep 1
fi

rm -rf "$APP"
cp -R "$BUILT" "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

codesign -dvv "$APP" 2>&1 | grep -E "Authority|TeamIdentifier"
echo "已安装 $VERSION (build $BUILD_NO) → $APP"

if [ "$WAS_RUNNING" = "1" ]; then
  open -a "$APP"
  echo "已重新启动 FixInfo"
fi
