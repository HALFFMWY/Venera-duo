#!/usr/bin/env bash
# 在 macOS + Xcode 上把当前源码编译成可交给签名工具处理的未签名 IPA。
# 用法：bash tool/build_ios_unsigned_ipa.sh
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "错误：iOS 构建必须在 macOS 上运行（需要 Xcode）。" >&2
  exit 1
fi

cd "$(dirname "$0")/.."
ROOT="$(pwd)"

if ! command -v flutter >/dev/null 2>&1; then
  echo "错误：未找到 flutter。请安装 Flutter 3.41.4 并加入 PATH。" >&2
  exit 1
fi

APP_VERSION="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | tr -d '\r\n')"
IOS_VERSION="${APP_VERSION%%+*}"
IOS_BUILD="${APP_VERSION#*+}"
if [[ "$IOS_BUILD" == "$APP_VERSION" ]]; then IOS_BUILD=1; fi
IOS_VERSION="${IOS_VERSION%%-*}"

echo "==> Flutter: $(flutter --version | head -1)"
echo "==> 目标版本: ${IOS_VERSION}+${IOS_BUILD}"

# rhttp 使用 cargokit 编译 Rust；iOS 设备需要 aarch64-apple-ios 目标。
if command -v rustup >/dev/null 2>&1; then
  python3 .github/scripts/prepare_rust_toolchain.py --target aarch64-apple-ios
else
  echo "错误：未找到 rustup。请先安装 Rust：https://rustup.rs" >&2
  exit 1
fi

flutter pub get
flutter build ios --release --no-codesign \
  --build-name "$IOS_VERSION" --build-number "$IOS_BUILD"

APP_BUNDLE="$ROOT/build/ios/iphoneos/Runner.app"
if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "错误：未找到 $APP_BUNDLE" >&2
  exit 1
fi

IPA_DIR="$ROOT/build/ios/iphoneos"
rm -rf "$IPA_DIR/Payload" "$IPA_DIR/VeneraNext-ios.ipa"
mkdir -p "$IPA_DIR/Payload"
cp -R "$APP_BUNDLE" "$IPA_DIR/Payload/Runner.app"
(
  cd "$IPA_DIR"
  # 签名工具需要 Payload/Runner.app 位于 zip 根目录。
  zip -qry VeneraNext-ios.ipa Payload
)

echo
echo "完成：$IPA_DIR/VeneraNext-ios.ipa"
echo "把这个未签名 IPA 导入轻松签 / 全能签等工具，用你的证书重签即可。"
