@echo off
rem Wrapper: เรียก build_windows.ps1 โดยไม่ติด ExecutionPolicy
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_windows.ps1"
exit /b %ERRORLEVEL%
