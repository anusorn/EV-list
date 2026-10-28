#!/usr/bin/env bash
# ใช้ร่วมกันโดยสคริปต์ .sh: หาโฟลเดอร์แอป และตรวจว่ามี flutter
set -euo pipefail
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../flutter_app" && pwd)"
if ! command -v flutter >/dev/null 2>&1; then
  [ -x "$HOME/sdk/flutter/bin/flutter" ] && export PATH="$HOME/sdk/flutter/bin:$PATH"
fi
command -v flutter >/dev/null 2>&1 || { echo "ไม่พบคำสั่ง flutter — ติดตั้ง Flutter SDK และเพิ่ม flutter/bin ใน PATH ก่อน" >&2; exit 1; }
cd "$APP_DIR"
echo ">> flutter pub get"; flutter pub get
