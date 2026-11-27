@echo off
rem Double-click to start the game with this PC's settings (scripts\play-rx6600.ps1).
rem Arguments pass through: play-rx6600.cmd -Shaders, play-rx6600.cmd -Warm
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play-rx6600.ps1" %*
