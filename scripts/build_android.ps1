# Build Android APK (release) — ต้องมี Android Studio / Android SDK และยอมรับ licenses (flutter doctor --android-licenses)
. (Join-Path $PSScriptRoot '_common.ps1')
Write-Host '>> flutter build apk --release'; Invoke-Flutter build apk --release
Write-Host "เสร็จแล้ว: $(Join-Path $AppDir 'build\app\outputs\flutter-apk\app-release.apk')"
