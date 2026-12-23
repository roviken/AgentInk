#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
  echo '请使用安装了 Xcode 和 Flutter 的 Mac 构建。' >&2
  exit 1
fi
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build macos --release --no-pub
app=build/macos/Build/Products/Release/AgentInk.app
test -x "$app/Contents/MacOS/AgentInk"
plutil -extract NSBluetoothAlwaysUsageDescription raw "$app/Contents/Info.plist"
grep -q UniversalBlePlugin macos/Flutter/GeneratedPluginRegistrant.swift
codesign --verify --deep --strict "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" build/AgentInk-macOS.zip
rm -rf build/dmg_stage
mkdir -p build/dmg_stage
cp -R "$app" build/dmg_stage/
ln -s /Applications build/dmg_stage/Applications
hdiutil create -volname "AgentInk" -srcfolder build/dmg_stage -ov -format UDZO build/AgentInk-macOS.dmg
rm -rf build/dmg_stage
echo "已生成 $PWD/build/AgentInk-macOS.zip 和 $PWD/build/AgentInk-macOS.dmg"
