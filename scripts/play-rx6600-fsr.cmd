@echo off
rem Fast mode with AMD FSR 3 frame generation, borderless fullscreen at 720p (scripts\play-rx6600.ps1 -Fsr).
rem Extra arguments pass through.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play-rx6600.ps1" -Overlap -Fullscreen -Fsr %*
