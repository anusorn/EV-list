# Build Windows + Web + Android บนเครื่อง Windows
$ErrorActionPreference = 'Stop'
foreach ($s in 'build_windows.ps1','build_web.ps1','build_android.ps1') {
  Write-Host "===== $s ====="
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot $s)
  if ($LASTEXITCODE -ne 0) { throw "$s ล้มเหลว" }
}
Write-Host 'iOS: ต้อง build บน macOS ด้วย scripts/build_ios.sh'
