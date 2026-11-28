# Playing on this PC (RX 6600 8 GB, Ryzen 5 5600, 32 GB)

Double-click one of these in `scripts\`, then press Enter at the start screen. The game continues from your last
save; your saves are copied to `%LOCALAPPDATA%\victory-rdna2\save-backups` before every start (newest 10 kept).

| Launcher | What you get (prison prologue, 1280x720) |
|---|---|
| `play-rx6600-fast.cmd` (recommended) | ~14 fps median (70.7 ms), worst frame ~0.7 s, textures capped at 512 px; close-up faces can rarely show grey |
| `play-rx6600.cmd` | ~6 fps, faces always right |

- The first start after a driver update or rebuild is black and slow for a few minutes while pipelines are built.
  To build them ahead: `scripts\play-rx6600.cmd -Shaders`, then `scripts\play-rx6600.cmd -Warm -All` (about 20 minutes
  the first time; `-Warm` alone only redoes the ~3,000 pipelines earlier runs drew with).
- Sharper picture, slower: add `-Output 1664x936` or `-Output native`.
- If the GPU resets (screen freezes, log shows 0x887A0007): add `-More @{VICTORY_RELAY='0'}` (stable but slow).
- Optional smoothness: AMD Software > Fluid Motion Frames doubles the frames you see, with extra input lag.
- Frees ~1 GB of VRAM: turn off Instant Replay and the in-game overlay in AMD Software.

Measurements and the reasons for each setting are in the comments of `scripts\play-rx6600.ps1`.
