# Contributing

Changes come in as pull requests. Each one is reviewed, built and measured on the reference PC
(RX 6600 8 GB, Ryzen 5 5600, 32 GB, Windows 11) before it is merged. Nothing is merged on a claim alone.

## What gets merged

- **Faster, measured the same way:** same save, same minutes in the world, native frames (no frame generation),
  before and after on the same PC. The baseline here is fast mode at a median of 70.7 ms a frame (14.1 fps), prison
  prologue, 1280x720, Series S profile.
- **More correct:** a rendering fix (faces, skin, hair, trees, water) with a screenshot before and after, and no
  slowdown beyond run-to-run spread.
- **Small and focused:** one change per pull request. A fix taken from another fork keeps its author on the commit.

## What does not

- Game files, keys, firmware, or links to them. Pull requests that contain or point to any are closed.
- Prebuilt executables or download-and-run scripts. Everything is built from source.
- Speed that comes from skipping work the title asked for (dropped shaders, missing hair or faces) without saying so.

## Measuring

Build with `cargo build --locked --profile diag -p victory --features diagnostics`, then run with
`-More @{VICTORY_AB='60'}` to get per-minute medians and p99 in the log. Fill in the pull request form.
