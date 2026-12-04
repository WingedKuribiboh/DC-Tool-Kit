@echo off
rem Starts the winget installer GUI (programs\Winget\WingetInstaller.ps1).
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0WingetInstaller.ps1"
