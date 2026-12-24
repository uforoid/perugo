#!/usr/bin/env bash
# Build the PerUgo iOS app on macOS and package an unsigned .ipa.
#
# Usage:  ./scripts/build_ios.sh
# Output: app/build/perugo-unsigned.ipa
#
# Requirements: macOS with Xcode + command line tools, Flutter SDK (stable).
# The resulting .ipa is UNSIGNED: install it with Sideloadly / AltStore /
# Apple Configurator using your own Apple ID, or sign it in Xcode with your
# team (open app/ios/Runner.xcworkspace, pick your team, Product > Archive).

set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "$(uname)" != "Darwin" ]]; then
  echo "This script needs macOS with Xcode: iOS binaries cannot be compiled on Linux."
  exit 1
fi

cd app
flutter pub get
flutter build ios --release --no-codesign

rm -rf build/ipa
mkdir -p build/ipa/Payload
cp -R build/ios/iphoneos/Runner.app build/ipa/Payload/
cd build/ipa
zip -qr ../perugo-unsigned.ipa Payload

echo "Created: $(pwd)/../perugo-unsigned.ipa"
