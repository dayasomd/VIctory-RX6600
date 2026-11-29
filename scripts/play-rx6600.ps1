# Starts the title on an RX 6600 (8 GB, RDNA 2) with a Ryzen 5 5600 and 32 GB of RAM.
#
# The settings are play.ps1's -Rdna2 block (pull request #620, measured on an RX 6750 XT with 12 GB)
# with what an 8 GB card needs (issue #529, measured on an RTX 5060 with 8 GB):
#   - no fixed texture budget: -Rdna2's 6144 MB is half of a 12 GB card; unset, the copies stay under
#     nine tenths of what Windows gives the process (crates/victory-gpu/src/resource.rs, `room`)
#   - title buffers from 64 KiB on copied to the card, at most 1024 MB of them (what fits in 8 GB)
#   - VICTORY_VIEW_BYTES=0: the largest gain on 8 GB in issue #529 (3.3 to 8.9 fps)
#   - VICTORY_PIPELINE_BOOK=1: runs write their pipelines down, so -Warm can make them ahead
# The Series S profile, as both of those measured.
#
#   scripts\play-rx6600.ps1            start the game
#   scripts\play-rx6600.ps1 -Shaders   translate every shader of the game ahead (minutes; once per translator version)
#   scripts\play-rx6600.ps1 -Warm -All every pipeline the title ever created (about 88,000: 20 minutes here), not
#                                      only those earlier runs drew with
#   scripts\play-rx6600.ps1 -Warm      make the pipelines earlier runs drew with (after a first run; again after a
#                                      driver or translator change)
#   -Output 1664x936|1920x1080|native  the size the title renders to (default 1280x720, see below; native: the
#                                      Series S profile's own 1920x1080 path, VICTORY_OUTPUT unset)
#   -Overlap                           leave VICTORY_LATE_WAIT unset (lists stay running on the card past the title's
#                                      next submission): close-up faces and skin can go missing (see below), but at
#                                      1280x720 a median 87 ms a frame (11.5 fps, p90 305 ms) against 146 ms (6.9 fps,
#                                      p90 234 ms) without it, same save and minutes. scripts\play-rx6600-fast.cmd
#   -More @{VICTORY_X='1'}             other settings on top
#
# VICTORY_LATE_WAIT=0 is set by default. Issue #546 (Ryzen 5 5600): close-up skin and faces missing with it unset,
# drawn with it at 0, because descriptor slots the title rewrites are no longer read by lists still in the air
# (issue #545). Measured here (RX 6600, prison prologue): faces drawn, 4.7-6.8 fps and 50-65 ms of GPU a frame,
# against faces missing, about 3.8 fps and 177 ms of GPU with it unset.
#
# VICTORY_OUTPUT=1280x720 is set by default. Unattended runs from the same save, the same 4 minutes of the prison
# prologue (world frames, median): native 332 ms (3.0 fps, 219 ms of GPU a frame), 1280x720 146 ms (6.9 fps, 48 ms
# of GPU). With 8 GB the smaller targets leave room on the card for what was read over the bus. Measured the same
# way and kept out: VICTORY_LATE_WAIT=1 347 ms, VICTORY_PORT_CONSTANTS=0 350 ms; VICTORY_LANE_CORE,
# VICTORY_PORT_JOURNAL and VICTORY_MAP_THREADS within 4 % either way (VICTORY_AB at the native size).
param(
    [string]$Exe = '',   # default: game_scarlett_master.exe in victory.toml's game_dir
    [switch]$Shaders,
    [switch]$Warm,
    [switch]$All,
    [ValidateSet('1280x720', '1664x936', '1920x1080', 'native')][string]$Output = '1280x720',
    [switch]$Overlap,
    [switch]$SkipMenu,
    [switch]$Fullscreen,
    [switch]$Fsr,
    [hashtable]$More = @{}
)
if (-not $Exe) {
    $toml = Join-Path $PSScriptRoot '..\victory.toml'
    $dir = if (Test-Path -LiteralPath $toml) { Select-String -LiteralPath $toml -Pattern "^\s*game_dir\s*=\s*'([^']+)'" | Select-Object -First 1 } else { $null }
    if (-not $dir) { Write-Host 'No game_dir in victory.toml (copy victory.example.toml), or pass -Exe <path of game_scarlett_master.exe>.'; exit 1 }
    $Exe = Join-Path $dir.Matches[0].Groups[1].Value 'game_scarlett_master.exe'
}
$rx6600 = @{
    # -Rdna2 (play.ps1), as measured, without VICTORY_TEXTURE_BUDGET_MB and VICTORY_CARD_BUFFERS_MIN_MB
    VICTORY_RELAY = '2'; VICTORY_LATE_WAIT_LISTS = '96'; VICTORY_SUBMIT_FRAMES = '2'; VICTORY_SUBMIT_DEPTH = '32'
    VICTORY_IDLE_LISTS = '256'; VICTORY_LIST_CEILING = '1600'; VICTORY_CARD_STEPS_POOL = '8'; VICTORY_BURY_LAG = '16'
    VICTORY_FALLBACK_HEAPS = '1'; VICTORY_RESIDENCY = '1'; VICTORY_CARD_AWAKE = '0'
    VICTORY_UPSCALER = '6'; VICTORY_AMBIENT = '2'; VICTORY_LANE_CORE = '1'
    VICTORY_PORT_CONSTANTS = '1'; VICTORY_PORT_DESCRIPTORS = '1'; VICTORY_PORT_GUARD = '1'
    # 8 GB (issue #529)
    VICTORY_CARD_BUFFERS_MIN_KB = '64'; VICTORY_CARD_BUFFERS_MB = '1024'; VICTORY_VIEW_BYTES = '0'
    VICTORY_PIPELINE_BOOK = '1'
}
if (-not $Overlap) { $rx6600.VICTORY_LATE_WAIT = '0' }
# With lists left running: new texture slots show once the card has run what was sent before them, not once it
# has landed (shorter grey on faces), and card steps of up to 16 MB a submission (fewer refused submissions in
# busy streets). Same save and minutes at 1280x720: 13.7 fps median with both against 14.5 without, within the
# run-to-run spread; new views given up because written again first 1,326 against 2,135.
if ($Overlap) { $rx6600.VICTORY_SHOW_ON_CARD = '1'; $rx6600.VICTORY_CARD_STEPS_MB = '16' }
# And against hitches: a pipeline still being made is waited for at most 24 ms a frame (not 500), and renderer
# port 1 is off (in place it stalled heavy streets in another fork's captures). Same save and minutes:
# slowest frame 562 ms and p99 467 ms with both, against 1,942 and 805 without; median 71 against 74 ms.
if ($Overlap) { $rx6600.VICTORY_PIPELINE_WAIT_MS = '24'; $rx6600.VICTORY_PORT_CONSTANTS = '0' }
# Streamed textures capped at 512 a side from the start (not 1024 until 92 % of the VRAM budget): after the full
# pipeline warm-up, same save and minutes, median 73.5 ms, p99 374 ms, slowest 612 ms, against 75.9 / 978 / 1,664
# without. The 8 GB VRAM-fit trio of crossducking/RAZDA4A-XEN#1 (TEXTURE_ROOM_PERCENT=65, CARD_ROOM_FOR_TARGETS_MB=2048,
# CARD_BUFFERS_MB=768) was slower here: median 82.8 ms.
if ($Overlap) { $rx6600.VICTORY_TEXTURE_MAX = '512' }
# Six list-translation threads, not eight, on this 6-core CPU (crossducking/RAZDA4A-XEN Wave 13's value): from the
# house save, 79.3 / 78.4 ms medians and p99 130 / 100 ms, against 83.7 / 82.7 and 247 / 146 with eight.
if ($Overlap) { $rx6600.VICTORY_THIN_THREADS = '6' }
# 128 lists in flight before the submitting thread waits for the card (-Rdna2's 96): house save, medians 68.1 / 69.2 ms
# and p99 125 / 88 ms, against 79.1 / 81.5 and 82.2 / 81.1 ms (p99 95-144) for two runs at 96 around it; peak VRAM
# 6.66 GB against 6.32; a second run at 128: 66.6 / 67.7 ms. 160 lists 72.2, 192 lists 71.4 ms (7.0 GB VRAM): no better.
# VICTORY_SYNC_FINE=1 in the same series: 79.1 / 81.2 ms, kept out. With 128 lists: VICTORY_INPLACE=1 68.2 / 70.1 ms against
# 72.7 (within the spread; level 2 must not be combined with late wait, so it is not tried here); a fat-LTO, one-unit,
# x86-64-v3 build 70.6 / 68.8 against 69.3 / 69.1: both kept out.
if ($Overlap) { $rx6600.VICTORY_LATE_WAIT_LISTS = '128' }
# A slot written with another texture keeps showing the old one of the same dimension until the new one is up
# (VICTORY_KEEP_SHOWN=2; 1 keeps only one of the same kind, else the slot reads as zeros: black). Against skin going
# black for seconds mid-scene in fast mode. House save: 69.4 against 67.5 ms, same VRAM; slots kept 7,767 against 3,485.
# Taken back out after a play session: open world with it, the card went to 7,151 MB against a 6,712 MB budget,
# about 8 fps with smeared surfaces (the old textures kept for slots cannot be let go).
# if ($Overlap) { $rx6600.VICTORY_KEEP_SHOWN = '2' }
# The ambient stand-in for the title's ray-traced light at twice its estimate (VICTORY_AMBIENT=2, was 1): the house
# save's living room went from nearly black to lit (screenshots of the same TV scene); -More @{VICTORY_AMBIENT='1'}
# brings back the darker look if outdoors comes out too bright.
# Measured the same way with all of the above and kept out (median of the 60 s medians, against 73.9-75.6 ms for the
# default): VICTORY_WIDE_THREADS=4 73.9 and =6 74.8 (the refreshes' summed time grows with the threads, their wall
# time stays at 12-14 ms: they wait on a shared lock, not for threads), VICTORY_GUARD_REST=10000 77.6 and =30000 79.7,
# VICTORY_LAND_THREADS=5 76.6.
# After the shader fixes (70.7 ms): VICTORY_TEXTURE_ROOM_PERCENT=95 72.6 ms, as many textures waiting for room (1,311
# passes against 1,256, all in the first ~70 s while VRAM fills); VICTORY_FILL_TITLE=2 70.0 ms, steady p99 87-90 ms
# against 99-102, within the spread and with a read-before-written risk its notes name: both kept out.
# VIctory-Neo's one-page fault query (on by default, VICTORY_PAGE_ASK=0 turns it off): 69.9 and 71.8 ms against 79.7
# off in the same build, within the spread; kept, less kernel work. VICTORY_STORE_BESIDE=1 71.4 ms; Mandy's 6-core
# bundle (JOIN_PARTS=24, JOIN_LISTS=128, CARD_WINDOWS_MB=256, LAND_SKIP/THREADS=4, ASK_EARLY=2, THIN_THREADS=4, ...)
# 75.9 ms: both kept out.
# Mouse-look with keyboard and mouse, F2 toggles it; -More @{VICTORY_KBM_GTA='0'} turns it off.
$rx6600.VICTORY_KBM_GTA = '1'
# -Fullscreen: a borderless window over the whole screen (needed by AMD Fluid Motion Frames), the picture stretched to it.
# -Fsr: AMD FSR 3 frame generation on the game's own FidelityFX upscaling (from RAZDA4A-XEN): the PC FSR upscaler
# (VICTORY_FSR_PC=1, the game's FidelityFX path, VICTORY_UPSCALER=7) and AMD's frame generation
# (VICTORY_FIDELITYFX_FRAMEGEN=1, HUD kept out of it). AMD's signed DLLs from the FidelityFX SDK v2.4.0 are in
# fidelityfx-pc beside the game (a copy of %LOCALAPPDATA%\victory-rdna2\fidelityfx).
if ($Fsr) {
    # (Beside the game: the game process does not find them under %LOCALAPPDATA%.)
    $rx6600.VICTORY_FIDELITYFX_DIR = Join-Path (Split-Path $Exe) 'fidelityfx-pc'
    $rx6600.VICTORY_FSR_PC = '1'
    $rx6600.VICTORY_UPSCALER = '7'
    $rx6600.VICTORY_FIDELITYFX_FRAMEGEN = '1'
    $rx6600.VICTORY_FRAMEGEN_HUDLESS = '1'
}
if ($Fullscreen) {
    $rx6600.VICTORY_BORDERLESS = '1'
    # The title frames its window again after making it: set from outside for the first 10 minutes.
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'borderless.ps1')
}
# -SkipMenu: Enter is pressed every 4 s from 20 s to 72 s after the start (diagnostics build), through the start
# screen and menus to the save.
if ($SkipMenu) { $rx6600.VICTORY_KEYS = ((20..72 | Where-Object { $_ % 4 -eq 0 } | ForEach-Object { "${_}:Enter" }) -join ',') }
if ($Output -ne 'native') { $rx6600.VICTORY_OUTPUT = $Output }
foreach ($k in $More.Keys) { $rx6600[$k] = $More[$k] }

# Before each start the title's saves are copied to <data_dir>\..\save-backups\<time>, so that a crash or a
# forced close in the middle of a write cannot cost the progress; the newest 10 copies are kept.
function Backup-Saves {
    $toml = Join-Path $PSScriptRoot '..\victory.toml'
    if (-not (Test-Path -LiteralPath $toml)) { return }
    $line = Select-String -LiteralPath $toml -Pattern "^\s*data_dir\s*=\s*'([^']+)'" | Select-Object -First 1
    if (-not $line) { return }
    $data = $line.Matches[0].Groups[1].Value
    $saves = Join-Path $data '7952987A\saves'
    if (-not (Test-Path -LiteralPath $saves)) { return }
    $root = Join-Path (Split-Path $data) 'save-backups'
    $dest = Join-Path $root (Get-Date -Format 'yyyyMMdd-HHmmss')
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item -Path (Join-Path $saves '*') -Destination $dest -Recurse -Force
    Get-ChildItem -LiteralPath $root -Directory | Sort-Object Name -Descending | Select-Object -Skip 10 |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force }
    Write-Host "Saves backed up to $dest"
}

# Each play session's log also goes to <data_dir>\..\logs\play-<time>.log (VICTORY_LOG_FILE), so that a session can
# be read afterwards (memory over time, slow moments); the newest 5 are kept.
function Set-LogFile {
    if ($rx6600.ContainsKey('VICTORY_LOG_FILE')) { return }
    $toml = Join-Path $PSScriptRoot '..\victory.toml'
    if (-not (Test-Path -LiteralPath $toml)) { return }
    $line = Select-String -LiteralPath $toml -Pattern "^\s*data_dir\s*=\s*'([^']+)'" | Select-Object -First 1
    if (-not $line) { return }
    $root = Join-Path (Split-Path $line.Matches[0].Groups[1].Value) 'logs'
    New-Item -ItemType Directory -Force $root | Out-Null
    Get-ChildItem -LiteralPath $root -Filter 'play-*.log' | Sort-Object Name -Descending | Select-Object -Skip 4 |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
    $rx6600.VICTORY_LOG_FILE = Join-Path $root "play-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
    Write-Host "Log: $($rx6600.VICTORY_LOG_FILE)"
}

if (-not ($Shaders -or $Warm)) {
    Backup-Saves
    Set-LogFile
    & (Join-Path $PSScriptRoot 'play.ps1') -Exe $Exe -Console series-s -More $rx6600
    exit $LASTEXITCODE
}

$root = Join-Path $PSScriptRoot '..'
$victory = Join-Path $root 'target\diag\victory.exe'
if (-not (Test-Path $victory)) { Write-Host "No $victory. Build it first (README.md)."; exit 1 }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "No $Exe."; exit 1 }
# The same settings as a run (as play.ps1 sets them), so what is made here is what a run asks for.
$paths = 'VICTORY_CONFIG', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR', 'VICTORY_FIDELITYFX_DIR'
Get-ChildItem Env:VICTORY_* | Where-Object { $_.Name -notin $paths } | ForEach-Object { Remove-Item "Env:$($_.Name)" }
foreach ($k in $rx6600.Keys) { Set-Item "Env:$k" $rx6600[$k] }
$code = 0
Push-Location $root   # victory.toml is looked for here
try {
    if ($Shaders) {
        # The title's shaders are in shaders.rpf, its executable and its DLLs (the upscaler's, the BVH builder's).
        $game = Split-Path -LiteralPath (Resolve-Path -LiteralPath $Exe).Path
        $where = @((Join-Path $game 'shaders.rpf'), (Resolve-Path -LiteralPath $Exe).Path)
        $where += @(Get-ChildItem -LiteralPath $game -Filter *.dll | ForEach-Object { $_.FullName })
        & $victory shaders @where
        $code = $LASTEXITCODE
    }
    if ($Warm -and $code -eq 0) {
        if ($All) { & $victory warm } else { & $victory warm --used }
        $code = $LASTEXITCODE
    }
} finally { Pop-Location }
exit $code
