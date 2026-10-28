# ใช้ร่วมกันโดยสคริปต์ .ps1: หาโฟลเดอร์แอป และตรวจว่ามี flutter
$ErrorActionPreference = 'Stop'
$AppDir = Resolve-Path (Join-Path $PSScriptRoot '..\flutter_app')
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  if (Test-Path 'C:\src\flutter\bin\flutter.bat') { $env:Path = "C:\src\flutter\bin;$env:Path" }
}
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'ไม่พบคำสั่ง flutter — ติดตั้ง Flutter SDK (เช่น C:\src\flutter) และเพิ่ม C:\src\flutter\bin ใน PATH'
}
Set-Location $AppDir
function Invoke-Flutter { & flutter @args; if ($LASTEXITCODE -ne 0) { throw "flutter $($args -join ' ') ล้มเหลว (exit $LASTEXITCODE)" } }
Write-Host '>> flutter pub get'; Invoke-Flutter pub get
