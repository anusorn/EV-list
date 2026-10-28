#!/usr/bin/env bash
# Build iOS (macOS เท่านั้น ต้องมี Xcode + CocoaPods + Apple Developer signing) — ยังไม่ได้ทดสอบ (สำหรับ Mac ของ Max)
[ "$(uname)" = "Darwin" ] || { echo "build_ios.sh ต้องรันบน macOS" >&2; exit 1; }
source "$(dirname "$0")/_common.sh"
command -v pod >/dev/null 2>&1 || { echo "ไม่พบ CocoaPods (ติดตั้ง: sudo gem install cocoapods หรือ brew install cocoapods)" >&2; exit 1; }
(cd ios && pod install)
echo ">> flutter build ipa --release"; flutter build ipa --release
echo "เสร็จแล้ว: $APP_DIR/build/ios/ipa/  (archive: $APP_DIR/build/ios/archive/Runner.xcarchive)"
