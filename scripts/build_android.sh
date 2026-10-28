#!/usr/bin/env bash
# Build Android APK (release) -> flutter_app/build/app/outputs/flutter-apk/app-release.apk
source "$(dirname "$0")/_common.sh"
[ -z "${JAVA_HOME:-}" ] && [ -d "$HOME/sdk/jdk" ] && export JAVA_HOME="$HOME/sdk/jdk"
[ -z "${ANDROID_HOME:-}" ] && [ -d "$HOME/sdk/android" ] && export ANDROID_HOME="$HOME/sdk/android"
echo ">> flutter build apk --release"; flutter build apk --release
echo "เสร็จแล้ว: $APP_DIR/build/app/outputs/flutter-apk/app-release.apk"
