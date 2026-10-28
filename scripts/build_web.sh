#!/usr/bin/env bash
# Build เว็บ (release) -> flutter_app/build/web
source "$(dirname "$0")/_common.sh"
echo ">> flutter build web --release"; flutter build web --release
echo "เสร็จแล้ว: $APP_DIR/build/web  (เปิดด้วย web server ใดก็ได้ เช่น: python3 -m http.server -d \"$APP_DIR/build/web\" 8080)"
