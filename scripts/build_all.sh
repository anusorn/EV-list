#!/usr/bin/env bash
# Build ทุกแพลตฟอร์มที่เครื่องนี้ทำได้: web + android (+ ios ถ้าเป็น macOS)
set -euo pipefail
D="$(dirname "$0")"
bash "$D/build_web.sh"
bash "$D/build_android.sh"
[ "$(uname)" = "Darwin" ] && bash "$D/build_ios.sh" || echo "ข้าม iOS (ไม่ใช่ macOS)"
echo "Windows: ใช้ scripts\\build_windows.bat บนเครื่อง Windows"
