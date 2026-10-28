# Build เว็บ (release) -> flutter_app\build\web
. (Join-Path $PSScriptRoot '_common.ps1')
Write-Host '>> flutter build web --release'; Invoke-Flutter build web --release
Write-Host "เสร็จแล้ว: $(Join-Path $AppDir 'build\web')"
