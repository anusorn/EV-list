# Build Windows desktop (release) — ต้องมี Visual Studio 2022+ workload "Desktop development with C++"
. (Join-Path $PSScriptRoot '_common.ps1')
Write-Host '>> flutter build windows --release'; Invoke-Flutter build windows --release
$out = Join-Path $AppDir 'build\windows\x64\runner\Release'
$root = Split-Path $AppDir -Parent
Write-Host ">> คัดลอกไฟล์ใน Release (ev_th_map.exe, *.dll, data\) ไปไว้ที่ราก project: $root"
if (Test-Path (Join-Path $root 'data\flutter_assets')) { Remove-Item (Join-Path $root 'data') -Recurse -Force }
Copy-Item (Join-Path $out '*') $root -Recurse -Force
Write-Host "เสร็จแล้ว: $out\ev_th_map.exe"
Write-Host "พร้อมใช้ที่ราก project: $root\ev_th_map.exe  (ต้องมี *.dll และโฟลเดอร์ data\ อยู่ข้างกัน)"
