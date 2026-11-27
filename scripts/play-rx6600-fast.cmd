@echo off
rem Fast mode: play-rx6600.ps1 -Overlap. The card runs a frame while the CPU prepares the next one
rem (VICTORY_LATE_WAIT unset); faster, but close-up faces and skin can go missing (issues #545, #546).
rem For correct faces, start play-rx6600.cmd instead.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play-rx6600.ps1" -Overlap %*
