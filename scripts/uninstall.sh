#!/bin/bash
# 彻底卸载 FixInfo：删 App、删配置、删偏好、删钥匙串里的旧条目。
# 用法：./scripts/uninstall.sh
set -uo pipefail

APP="/Applications/FixInfo.app"
BUNDLE_ID="com.hkc.FixInfo"
SUPPORT="$HOME/Library/Application Support/FixInfo"

echo "→ 退出 FixInfo"
pkill -f "FixInfo.app/Contents/MacOS/FixInfo" 2>/dev/null || true
killall FixInfo 2>/dev/null || true
sleep 1

echo "→ 删除 $APP"
rm -rf "$APP"

echo "→ 删除配置目录 $SUPPORT"
rm -rf "$SUPPORT"

echo "→ 删除偏好设置 $BUNDLE_ID"
defaults delete "$BUNDLE_ID" 2>/dev/null || true
rm -f "$HOME/Library/Preferences/$BUNDLE_ID.plist"

echo "→ 清理钥匙串旧条目"
for account in apiKey apiKey.OpenAI apiKey.Anthropic apiKey.DeepSeek apiKey.Moonshot \
               apiKey.Zhipu apiKey.Qwen apiKey.MiMo apiKey.Ollama apiKey.LMStudio apiKey.Custom; do
  security delete-generic-password -s "$BUNDLE_ID" -a "$account" >/dev/null 2>&1 || true
done

echo "✓ 完成。系统设置里的权限条目可在「系统与 App 保护覆盖」中手动移除。"
