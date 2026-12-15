#!/bin/bash
# 在 macOS 上本地出包（不需要 GitHub、不需要等 CI）。
#
# 用法：
#   ./build.sh            出未签名 ipa，产物在 build/Phineto-unsigned.ipa
#   ./build.sh install    出包后直接装到 Apple TV（需要 Xcode 里已登录 Apple ID）
#
# 前置：macOS 13+，Xcode 15/16（含 tvOS 17+ SDK），Homebrew。
# 首次若提示没有 xcodegen：brew install xcodegen

set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 xcodegen，先执行：brew install xcodegen"
  exit 1
fi

echo "== 1/3 生成工程 =="
xcodegen generate

echo "== 2/3 编译（不签名）=="
rm -rf build/Phineto.xcarchive
set +e
xcodebuild \
  -project Phineto.xcodeproj \
  -scheme Phineto \
  -configuration Release \
  -sdk appletvos \
  -destination 'generic/platform=tvOS' \
  -archivePath build/Phineto.xcarchive \
  archive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  > build.log 2>&1
status=$?
set -e
grep -E 'error:' build.log | head -40 || true
if [ $status -ne 0 ]; then
  echo "---- 编译失败，末尾 40 行 ----"
  tail -40 build.log
  exit 1
fi

echo "== 3/3 打成 ipa =="
rm -rf build/Payload
mkdir -p build/Payload
cp -R build/Phineto.xcarchive/Products/Applications/Phineto.app build/Payload/
( cd build && zip -qry Phineto-unsigned.ipa Payload )
ls -lh build/Phineto-unsigned.ipa

if [ "${1:-}" = "install" ]; then
  echo "== 装到 Apple TV（需先在 Xcode 里登录 Apple ID）=="
  # 用已签名的构建覆盖一次，devicectl 才能推送安装。
  # 电视需和 Mac 在同一网段，且已开启「遥控器与设备」配对。
  xcodebuild \
    -project Phineto.xcodeproj \
    -scheme Phineto \
    -configuration Debug \
    -sdk appletvos \
    -destination 'platform=tvOS,generic/platform=tvOS' \
    build CODE_SIGN_IDENTITY="Apple Development" \
    | tail -5
  echo "如自动安装未成功，改用 atvloadly 重签未签名 ipa。"
fi