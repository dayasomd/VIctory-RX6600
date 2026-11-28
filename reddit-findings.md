# VIctory on PC: research findings

## Section: sweep from 2026-11-28 12:40 UTC to about 15:55 UTC (research run of 2026-11-28)

Our PC and baseline: RX 6600 8 GB (RDNA 2), Ryzen 5 5600, 32 GB RAM, Windows 11, Series S profile at 1280x720. Prison cell about 14.1 fps in fast mode. Open world about 10 fps. Heavy cutscenes 3-5 fps. Open-world RAM grew from 20 GB to 29 GB in 67 minutes.

### What could and could not be searched

| Source | Result |
|---|---|
| X / Twitter | Not reachable. `x.com` and `twitter.com` are blocked for the search tool. The one mirror tried, `sotwe.com`, did not resolve (`ENOTFOUND`). I have no posts, handles or timelines from X. |
| Reddit | Not reachable. `reddit.com` and `old.reddit.com` are refused by the fetch tool and by the search tool's domain filter. No threads or comments from Reddit are in this file. |
| `portwatchvi.com`, `dev.to`, `framesgames.com` | DNS failed from the sandbox. They appeared in search results, and I could not read them. |
| YouTube, Discord | Nothing found through the tools I have. |
| GitHub | Covered through the search API (repos, commits, issues and PRs), and through public pages read by fetch. Direct reads of other people's repos through the GitHub API were refused. The attach request (`add_repo`) for Marvisak/VIctory was denied, so I did not work around it. |

I did not download or run anything, and I did not touch game files.

Search used commit search per repository, with `committer-date >= 2026-11-28T12:40Z`, across about 100 repos found by repo search and code search. Where I name a commit that is before 12:40 UTC, I say so, because it explains the later work.

How to read the tags:
- **measured**: the author gives numbers from a run, with machine and scene.
- **claim**: the author states a result without a method, or says "not measured in game".
- **anecdote**: a user report with no method.

All times are UTC. GitHub pages show only dates, and I note this where it applies.

Many of these forks are AI-assisted. Their commit messages say "Co-Authored-By: Claude". Treat "tested" as the author's word only.

---

## 1. Memory leaks and long-session slowdown (priority 1)

### 1.1 Root cause found: placed-view shapes keyed on stack garbage. Likely our leak.

The title leaves stack garbage in unused words of the resource description and view description it passes in. The layer used those words as part of the key for a "placed view shape". Nearly every placed view looked new, and every one was kept for the whole run. The table grows without limit, RAM climbs, and frame rate falls as Windows pages it out.

| Item | Detail | Tag |
|---|---|---|
| `esp-n30n/Victory-DarkByte`, commit `684926923`, esp-n30n, 2026-11-27 20:38Z (before the window) | "Fix a memory leak: placed view shapes kept the structures' garbage padding". About 600,000 shapes in four minutes. Heap grew about 40 MB a minute. Frame rate fell from 22 to 17 fps over 25 minutes. "Memory now flat over 40 minutes." Switch `VICTORY_SHAPE_PADDING=0` restores the old behaviour. | measured (author's run) |
| `Aspect12/VIctory-NVIDIA-Aspect`, commit `e98acfa74` (cherry-pick of `ca45cfb8b`, author shown as tuffn3ss), 2026-11-27 19:00Z (before the window) | "Memory leaks fixed: the heap no longer grows during play". Shapes were keyed on resource words 1 and 13, the shader-view padding word, and unused union words. 3.1 million shapes after 15 minutes; with the fix about 48,600 after 7 minutes (795,000 without). Boat scene, 12 minutes: 44.7 ms a frame (53.8 before). Private memory flat at 29.0 GB (31.6 GB at 6 minutes and rising before). Switch `VICTORY_PLACED_FILLER=1` keeps the old key. Also: indirect notes trimmed on list clear, placed raw descriptions capped at 65,536, two idle 64 MB staging blocks kept instead of eight. New diagnostic `VICTORY_HEAP_SAMPLE=<KiB>` logs who holds the heap, by call site, once a minute. | measured |
| `privacydied/VIPRY`, commit `3aa9d6801`, privacydied, 2026-11-28 13:57Z (in the window) | "descriptor: zero the padding words of placed view descriptions". Zeroes resource words 1 and 13, a shader resource view's word 3 and a buffer view's word 9 before the view is recorded. Credits `advantyx/VIctyx` (`unpadded_resource`, `unpadded_view`), which it says measured 1.9 million shapes after 8 minutes, 5,000 new a second. | claim for the port; measured for the VIctyx figures per VIPRY |
| `dankxylese/leotux`, commit `dbced12bd`, Vladyslav Kashtelyanov, 2026-11-28 08:16Z (before the window) | Gates the mask behind `VICTORY_SHAPE_PADDING_MASK` (on by default; `=0` keeps every word). Evidence quoted in the commit: "34.9 million table entries, 16.7 GB, 20 -> 8-10 fps over 70 minutes on Series S". The shape index's own change (`0669afd`, keyed by the shape's hash) stays unconditional. This is the closest match to our own figures: Series S, about an hour, 20 GB to 29 GB. | measured |
| `readmet3xt-lab/foxhound` README (page text, dated 2026-11-28; the tail of the page came back model-summarised) | Before the fix: 25 GB growing to 34 GB in 20 minutes. About 3 GB more every 20 minutes, frame time past 45 ms. After: flat 27 GB committed for 25 minutes, 33-34 ms frames on an RTX 4070 SUPER. | measured, one machine, NVIDIA |
| `advantyx/VIctyx` README (dated 2026-11-28, "no longer maintained") | "Placed-view padding words held stack garbage, so nearly every placed view was taken for a new one. 1.9 million kept after 8 min, +5,000 a second. Now 69,000 and they stop growing." No commit hash given for the fix. | claim (figures given, method not) |
| Merge "PR #58: placed views ignore padding words (views leak, confetti on faces)", `502f54ce8`, trustno1-coder, 2026-11-27 (seen in `StolnaFR/victory-nvidia-16gb` and `MoradGE/Yuyix3D`) | The same fix landed in the VIctory-NVIDIA line. The title says it also removed "confetti on faces". | claim |

**Does our repo have it?** Partly. In `crates/victory-gpu/src/resource.rs` (`texture_at`, about line 3135) we already zero words 1 and 13 of the placed texture's resource description (`VICTORY_PLACED_FILLER=1` keeps them). We do not do it for the view shape. `shape_of` at `crates/victory-gpu/src/descriptor.rs:1185` keys on all 14 resource words and 14 of the 16 description words. `SHAPES` there is `1 << 22` (about 4.2 million), and the shape table plus its index grow until that cap. Past the cap, views fall back to table entries (`Views::entry`), which also keep growing. Our own log line in `crates/victory-gpu/src/copystat.rs:990`, "shapes of placed views kept: N", shows whether this is happening. If N is in the hundreds of thousands or millions, that confirms it.
Caution: the word numbers above are the other forks' numbers in their layout of the description. Check them against our `desc: &[u32; 16]` layout (words 10 and 11 are the address) before copying.

### 1.2 Other growth sources named by forks (all small next to 1.1, mostly unmeasured)

| Fork and commit | What was growing | Fix | Tag |
|---|---|---|---|
| `Aspect12/VIctory-NVIDIA-Aspect` `f7e24b388`, 13:37Z | A title list submitted once and never reset kept its host list, command allocators and prelude: about 0.76 MB per list, out of reach of the pool's idle trim. | The next host list is given at the title's reset, not at submit. `VICTORY_LIST_AT_RESET=0` restores. | claim ("not measured in game here") |
| same repo `ae4141d6e`, 13:28Z | Up to 1 GiB of 4 MiB upload chunks kept for the run (`keep_freed`). | Spare chunks past 128 MiB unused for 60 s are let go. `VICTORY_SCRATCH_SPARE_S`; 0 keeps them. Saves "up to about 900 MB". | claim |
| same repo `f1570151a`, 13:28Z | Host lists kept a texture table the size of the largest recording, about 400 KB for 8,000 textures, for up to 512 idle lists. | Shrunk to room for 1,024 entries. "Up to a few hundred MB in the worst case, likely tens." | claim |
| same repo `4b4298cd9`, 13:35Z | Fetch buffers grew in 16 MiB steps and never shrank. | Remade smaller after 10 s of need below a quarter. | claim |
| same repo `c915a7938`, 13:33Z | About 84,000 pipelines each kept a private copy of their graphics state (about 600 bytes). | Shared by BLAKE3 of the description. "Some 50-80 MB less" (an estimate from sizes). | claim |
| same repo `e3c9ea284`, 13:26Z | A new read-back buffer made 16 times a frame (water height maps). | Pooled, at most 32 kept. `VICTORY_TEXBACK_POOL=0` restores. CPU profile: `texback::record` 2.95% to 0.08% of thread samples; closing lists 3.66% to 1.09%. | measured (CPU profile) |
| `MoradGE/Yuyix3D` `9ebfde44c`, 12:45Z (ported from "Project Neptune VI 1.0.2") | Spare upload memory (768 MB kept). On a 32 GB PC the open world left 0.4-1.9 GB free. | `VICTORY_SMALL_HOST`: keeps 128 MB (on by itself at 24 GiB or less). Also `VICTORY_XMEM_SECTION_KB=<least>[-<most>]` for big XMem blocks such as the upscaler's 21 MB one. Run 2026-11-28 12:17Z, Series S, DLSS: title private memory 18.2 GB against 20.5-21 GB the day before. | measured (one run) |
| `MoradGE/Yuyix3D` `99cf9f427`, 13:35Z (from `advantyx/VIctyx` `a40b696`, `residency.rs`) | Process working set while the PC is short of memory. | `VICTORY_TRIM_BELOW_MB` (VIctyx default 8192; Yuyix has it off, and `run_nvidia.ps1` sets 8192): a thread trims committed pages 16 MiB at a time once available memory is under the line, at most every 30 s and after the set grew 2 GiB. `VICTORY_TRIM_GENTLE=0` makes it one `EmptyWorkingSet`. The VIctyx page does not say "6 GB more free"; its own table: least RAM left free 2.5 / 1.4 GB (boat/city) before, 5.8 / 6.9 GB after. | measured (VIctyx, RX 7900 XTX); the commit message's "6 GB" is a claim |
| `skornuta/victory-memory-stack` README (no dates on page; repo pushed 2026-11-27 20:29Z) | 27 patches (`0001`-`0027`), all off by default, `play.ps1` turns them on. Private commit about 26.0 to about 20.3-20.6 GB, VRAM about 12.6 to 8.55 GB, working set 15.1 to about 12.85 GB. FPS about 17 to 16.5 median, so about 3% lower. Switches: `VICTORY_GPU_DETILE=1`, `VICTORY_SLOT_EVICT=1` (evict above 60% of card budget, down to 50%), `VICTORY_BINDLESS_FEEDBACK=1` (evict textures unread for 60 s), `VICTORY_ALLOCATOR_TRIM=1` (replace allocators every 30 s), `VICTORY_PRELUDE_POOL=1` (about 0.85 MB per list), `VICTORY_STAGE_POOL_MB=64`, `VICTORY_CARD_WINDOW_UPLOAD_MB=256`, `VICTORY_BUDGET_PACK=1`, `VICTORY_COMPARE_PIECES=1`. Rig: RTX 5080, Ryzen 7 9800X3D, Series X at 4K, first area, minute 3. | measured (the page does not say how many runs) |
| `dankxylese/leotux` `1821652f2`, 15:19Z | A snapshot decommit/recommit churned about 10 GB per run and doubled refresh time (13 ms to 27.5 ms). | Gated to aggressive/low-memory mode only. A warning for anyone adding aggressive trimming. | measured |
| `computermakemegta6/VIctory-BigCheese` `cfd4e253f`, 13:32Z | A 48 GB PC ended with "memory allocation of 3076541 bytes failed": no commit charge left. | `VICTORY_COMMIT_WATCH` (on) makes the trim and tight watermarks follow commit left (trim below 8 GiB, tight below 4 GiB). `VICTORY_ALLOC_RETRY` (on) retries a refused allocation every 25 ms for up to 4 s. Launchers warn when the page file is under 16 GB. | claim |
| `computermakemegta6/VIctory-BigCheese` `bc2f2bfa7`, 13:10Z | On a 16 GB-RAM PC every session ended in 10-20 minutes (three device removed, two list could not close). The texture room check counted up to 95% of the budget, and the windows the card held moved to PC memory. | `VICTORY_TEXTURES_FIRST_CEILING` 85 (range 60-97); 95 was the old value. The commit says "Not yet shown to hold". | claim |
| Marvisak/VIctory PR #3720, lmouz823-lang, 2026-11-28 11:16Z (before the window) | The 64 KiB pre-write page snapshots in `watch::Saved`. | Reuses them through an exclusive `SavedPage` owner; idle pool at most 64 pages or 4 MiB. 12 alternating A/B process pairs on an i9-14900HX / RTX 4060 laptop. I read the description only, not the result table. | measured (synthetic harness) |
| `crossducking/RAZDA4A-XEN` PR #6 (2026-11-28, times on the page 09:05 and 09:35 in the viewer's zone, so before the window if that is UTC) | The owner lists "long-session commit growth" under "not fixed, on purpose": "these need a log before more code". No fix on `main` or `dev` for it as of this page read. The test that pins the over-budget texture keep is "44 GiB, not 36": 120 GiB on a 100 GiB budget trims to used minus 76% of budget. | statement by the owner |

Other measured data on RAM:
- `darksidexc/Dark-Victory-RX6600-I714700KF-VI` README (RX 6600 8 GB, i7-14700KF): "The translation layer remains memory-heavy". Milestone-15 numbers, labelled historical: private memory about 19.5 GiB, resident about 15 GiB, lowest commit headroom during loading about 224 MiB, VRAM headroom about 200 MiB. 24 GB is the measured baseline; 32 GB recommended. Measured.
- `PastiiJay/klbf-lab` issue #139 (ZepRot, 2026-11-27 22:48Z): RX 6700 XT 12 GB, Ryzen 5 5600G, 32 GB. Five-minute run, 2741 frames. `ram_peak_mb` 22,030, `ram_end_mb` 17,571, `vram_peak_mb` 8,583 of a 10,707 budget. Measured. Five minutes is too short to see growth.
- `crbns/victory-tapin` README tail (the page came back model-summarised for that part, so unverified): a 22.8-minute run showed card use rising from 7,034 to 7,583 MB, over budget from about minute 14, 1.17 GB stranded in texture blocks. The author calls it drift, not a leak.
- `dankxylese/leotux` README: "the title eats RAM". Author runs the game under `MemoryMax=58G`. Claim.

### 1.3 Choppy or laggy sound late in a session

`filzstiftlp/Victory-RTX3060`, commit `a8739e74b`, 2026-11-28 13:35Z. Opus decoding of the console's audio unit ran on the title's own audio thread, "busy 96.5 % of the time, 40 % of it in the decoding", and "the sound broke up" (boat mission, i9-12900H held at 2 GHz). Now three of our own threads decode (`VICTORY_APU_THREADS`; 0 restores). After: audio thread busy 70%, output level never zero over 30 s, frame rate unchanged. Measured (one laptop). It is a CPU-starvation fix, so it matters most on a 6-core CPU that is already busy with submit work. I found nothing that links choppy sound specifically to session length.
Also: `crossducking/RAZDA4A-XEN` open PRs #9 (chuppatricky, "render the audio DSP's convolution streams on the host") and #11 (DaveAsp81, `VICTORY_DSP_PASSTHROUGH` for phone/TV audio), both 2026-11-28. Unmerged, no numbers.

---

## 2. VRAM on 8 GB cards (priority 2)

| Item | Detail | Tag |
|---|---|---|
| `readmet3xt-lab/foxhound` README, 2026-11-28 | "Textures with no card room are made in PC memory and read over the bus, instead of staying black." Switch `VICTORY_TEXTURES_IN_PC` (`=0` restores). Tested by limiting a 12 GB RTX 4070 SUPER to 6 GB: 19,600 textures waiting before; after, faces kept their colour and median 27.9 fps (Series S, DLSS Quality + frame generation). Auto texture loading now loads every level. The test was a limited 12 GB card, not a real 8 GB card. | measured |
| `Lkxex/LucVIa` README and commit `b819de2f5` (13:15Z), earlier `5defa3c` (2026-11-27 11:34Z): "RX 6600 skin-bake budget" | Settings in its README: `VICTORY_TEXTURES_IN_PC=1`, `VICTORY_RESIDENCY=1`, `VICTORY_RESIDENCY_LIMITED=1`; "places overflow title textures in host-visible L0 memory when local VRAM is tight". 16 GB residency thresholds 128/192/384 MiB. Commits `eafe2e0` and `2790fd4` (2026-11-27) tie sparse tiles to the live VRAM budget. README gives no fps or ms numbers. Source is shipped. | claim |
| `zexulz/zexulz-port` `fe821cddd` and `0e4ee7bfb`, 13:20Z (RTX 4060 8 GB, i5-14400F, 32 GB; docs/8gb-cards.md) | Render-target room 1,536 MiB on Series S (3,072 on Series X), never more than three tenths of the budget (`VICTORY_CARD_ROOM_FOR_TARGETS_MB`). On an RTX 4060 (budget 7,101 MB) a Series S run kept 1,594 MB for targets for 75 minutes and held 823 MB free inside texture blocks. `VICTORY_TEXTURE_POOL` auto: off at a budget of 8 GiB or less. `VICTORY_TEXTURE_SKIP_LEVELS=1`, `VICTORY_TEXTURE_SKIP_MIN=2048`, `VICTORY_TEXTURE_ROOM_PERCENT=82`, `VICTORY_WINDOWS_BAR_MB=1024`, `VICTORY_PLACED_ORDER=1`. Run J (from PR #196 of trustno1-coder/VIctory-NVIDIA): 21.4 fps rendered median, 5.7 GB flat. The commits say "Not measured in the game yet" for the new defaults. | measured for the old run, claim for the new defaults |
| `crbns/victory-tapin` README and `docs/tapin-memory.md` (RTX 3070 8 GB, Ryzen 9 3900X, 32 GB, Series S 1080p output, r24 `1dbb8f85`, 2026-11-27/28) | What filled a 7 GB budget on a busy street: textures 2,285 MB; free space inside texture blocks 250-930 MB; render targets/depth/UAV 1,000-1,400 MB; card copies of title buffers 997 MB; ReBAR mapped buffers 484 MB. The "room test" held back textures needing a new copy for 100-256 frames above 90% of budget, so slots showed the wrong texture (purple/lime roads, grey, chrome cars). Fixes in r21-r24: `VICTORY_TEXTURE_PRESSURE_SKIP=2`, `VICTORY_QUEUE_FRESH_FIRST=1`, `VICTORY_QUEUE_TURNS=1`, `VICTORY_RESIDENCY_PRIORITY=1`, `VICTORY_XMEM_USED=title` (card median 7,452 MB and 155 of 272 s over budget before; 6,629 MB and 0 of 292 s after). Slots showing another texture, per second median: 474 to 84. Late uploads 1.46% to 0.16%. Left off because they starved textures: `VICTORY_CARD_CEILING_PCT` (95%) and `VICTORY_POOL_GATE` (texture rate 8.9 to 5.6 MB a frame). | measured (one PC) |
| `MoonYueya/VIctory-Kira` README (RTX 3080 10 GB, 2026-11-26, before the window) | `VICTORY_TEXTURE_ROOM_PERCENT=97` on NVIDIA; "AMD stays at 90". Card at about 8.9 GB against a 7.6 GB DXGI budget caused late textures. | measured |
| `vix0e0e/VIctory-LITE` README (GTX 1650 4 GB, Ryzen 5 5500, 16 GB) | `VICTORY_TEXTURE_MAX_DIM=512` for BC world textures, `VICTORY_TEXTURE_MAX_DIM_AUX=256` for BC4/BC5 normal and mask maps, `VICTORY_TEXTURE_PRESSURE_CAP=1` (step down at 90% or more of VRAM). No measurements on the page. 4 GB card, so it is the wrong tier for us, but it shows the knobs. | claim |
| `e85442695-beep/anaconda` `dd0540fcc` (14:25Z) "use 97% of VRAM budget" and `0af38a818` (14:35Z) "512 MiB tiled-texture pool" | A 4 GB GTX 1650 build. Its README gives 2.9-3.3 fps to 4.0-5.1 fps (FG off) and settings `VICTORY_TILES_HEAP_MB=16`, `VICTORY_TEXTURE_BUDGET_MB=900`, `VICTORY_TEXTURE_MAX_DIM=256`, `VICTORY_VRAM_MB=3050`, `VICTORY_LEVELS_ON_DEMAND=1`. | measured on a 4 GB card, not our tier |
| `simon0302010/VIctory-8050S` `8698b5def`, 13:50Z | Missing character heads (black or skinless faces). The frame's pipeline wait budget was taken whole by the first waiting thread, so another recording thread dropped its draw at once. 63-174 draws dropped per run at world entry; in about 3 runs of 4 the dropped set included compute `7879df3c`, which the head-skin draws depend on. Waiters now share one wall-clock deadline: "no drops, faces in 6 of 6 runs". It also removes the Linux `VICTORY_SKIP_PIPELINES` default as "a workaround with no reliable effect". | measured (6 runs) |
| `Lkxex/LucVIa`, `Some1sm/clankerVI`, `leotux` | `leotux` README: faces working on a 7800 XT "skin on every run" (measured); `VICTORY_AMBIENT=0.8` is a stand-in for missing ray-traced light. | measured / claim |

For black or grey skin the evidence points two ways: (a) the pipeline-wait drop above (`8698b5def`), and (b) texture room / residency. Fix (a) costs nothing on VRAM. I did not find a named fix for "grey" skin on an 8 GB AMD card beyond these.

The names you asked about (`VICTORY_TEXTURE_MAX`, `TEXTURE_ROOM_PERCENT`, `POOL_GATE`): code search finds `VICTORY_TEXTURE_ROOM_PERCENT` in about 295 files (`resource.rs` in `trustno1-coder/VIctory-NVIDIA` and `fxceless/victory-fork`) and `VICTORY_POOL_GATE` in `ToLIManl/VIctory-Hydra` `pool.rs`/`resource.rs`. Hydra commit `b84194a` (2026-11-27) is titled "fix POOL_GATE fallback ... and pool/memory trims", but I could not read its body. `VICTORY_TEXTURE_MAX` itself only turned up as `_MAX_DIM` variants. Tapin measured `POOL_GATE` as starving textures on a 3070.

---

## 3. Missing trees, foliage, fences, signs (priority 3)

| Item | Detail | Tag |
|---|---|---|
| `singlag/VIctory-Belobug-AMD` (default branch `local-perf`; page says tuned for RX 9070 XT, written on a 7900 XTX) | Fix chain, all 2026-11-27: `d88b85f2` (MasterDomino and claude) reverts "avatarmanz#437 tree fix: off-16-byte raw views lose the device on Windows D3D12". Then `c135ec00` (LloydNicholson with claude, committed by MasterDomino): "Trees and palms no longer drop out: raw twins of buffer views not on 16 bytes begin at the view's own dword", switch `VICTORY_TWIN_EXACT` (on; `=0` as before). Then `02c889ff`: "Raw twins off 16 bytes are moved in the list views' slots too (trees no longer drop out, Windows-safe)". I read the commit titles only, not the diffs. README "known wrong": "Trees, signs and far objects flicker in the distance in some places". Its numbers: Series S city street about 45 ms (about 22 fps); about 30 GB private memory and 10.5 GB VRAM ("64 GB of RAM recommended"). Measured. | claim for the tree fix (titles only); the Windows device-loss risk is documented in the revert |
| `crossducking/RAZDA4A-XEN` `a6a8a33` (Nov 28, binary release only) | "Wave 11 RAZDA4A_XEN.exe (x86-64-v3, raw twin fix for foliage/trees/props, zero VRAM pressure drops)". The source is on the `dev` branch. `main` has 11 commits and a `.exe`. I did not read the diff. | claim |
| `computermakemegta6/VIctory-BigCheese` `1ab75974f`, 14:35Z | "Played: trees, plants and far buildings flicker outdoors with Series S, not with Series X." Launcher and README now say so. No fix. | anecdote (author's own play) |
| klbf-lab issue #142, MMTesterGTAIV, 2026-11-27 | RX 6600 8 GB, i7-12700KF, 32 GB DDR4, driver 26.11.2, build v26.11.3, Series S, FSR 3.1 Ultra Performance. Symptoms: "tree flicker, trees vanishing, a white room, a black car, black squares while driving". PastiiJay: "already on our list". No fix. | anecdote |
| Our repo | `crates/victory-gpu/src/port_cbv.rs` and `descriptor/host.rs` already contain raw-twin code (`off_elements`, `has_raw_twins`, "raw twin of its slot ... A raw view starts on 16 ..."). Search for `TWIN_EXACT` in our tree returns nothing. | local fact |

Note the trees-vs-Series-X clue: BigCheese sees the flicker only on Series S, which is our profile.

---

## 4. CPU submit-thread speedups (priority 4)

Per-switch gains below are from other machines. Order of trust: `zocram4cc` (in-run A/B pairs) first, then the rest.

| Switch / change | Source and time | Result | Tag |
|---|---|---|---|
| `VICTORY_ASK_ONE_WAVE=1` (write watch: ask the submission's two passes in one wave) | `zocram4cc/victory-linux-perf` `4d590bde6`, 15:07Z, from `Some1sm/clankerVI` `802160fdd` (wave 31) | -3.0 ms median (5 pairs, range -6.3 to -0.2, all negative); card idle behind the submit thread 15.1 to 13.6 ms a frame; prep 34.3 to 32.7 ms. Ryzen 7 5800X3D, RX 6900 XT, Linux/Proton, Series S, 8.3-8.7k draws. | measured |
| `VICTORY_SWEEP_ASYNC=1` | `zocram4cc` `afc584092`, 15:07Z, from `RAZDA4A-XEN` `d16ca9a7d` (on by default there) | The periodic sweep (every 1.5 s) stalled the submit thread 9-11 ms. On its own thread: -0.8 ms mean (9 pairs); worst frame per second -9.0 ms (6 pairs). | measured |
| `VICTORY_BUFFER_NO_WAIT=1` | `zocram4cc` `195754956`, 14:03Z, from `eikkapine/victory-amd` `2b88c2e80` | +0.2 ms (no gain). Mapping waits 96/s to 0. p90 64.7 to 62.7 ms. "If a device loss ever appears in play, drop it first." I could not find `2b88c2e80` in `eikkapine/victory-amd` (two commits, neither matches), so treat the provenance as unconfirmed. | measured (no gain on median) |
| Validation stack of the above | `zocram4cc` CURRENTLY_TESTING.md | Frame 50.1/48.3 to 47.1/46.9 ms (-2.2 mean, 2 pairs, 0 device losses). "The median moved; the 100-280 ms hitches did not (they vary 4-19 seconds a run between identical runs)." | measured |
| `refresh_spans` 32 copies per job (wave 24b), `send_copied` overlap filter (24a) | `zocram4cc` `accf864b2`, `995574aea`, 13:33Z, from `clankerVI` `04dc551` | -1.7 ms mean (2 pairs), bit-identical. | measured |
| `VICTORY_PROTECT_COALESCE` and `VICTORY_GUARD_SHARD_MIB=16` (guard faults, write watch) | `dankxylese/leotux` `eb2a60a64`, `2a1aa5fb3`, 13:21Z | A frame made 254 `VirtualProtect` calls for 361 blocks (17.6 ms at 48-69 us each). Joining runs over clean blocks cuts the calls. At 64 MiB regions one walk of the 174 MB constant heap held a shard lock across 56 MB: shard 0 had 25.5 ms blocked at 474 us a wait. At 16 MiB the lock is given back each segment. No after number in the message. Linux/Wine, RX 7800 XT. | measured (before), claim (after) |
| Write faults read the saved bytes without the guard lock | Marvisak/VIctory PR #3754, reallyvibe, 2026-11-28 15:09Z (revives #3035 by liandraraiane, closed 11:13Z) | Four commits from #3035, re-validated on native Windows. I read the description's design and not its result table. Open. | claim until I read the numbers |
| Dynamic descriptor slots in slabs of 128, freed in one batch | `anoyarou/VIctory-RDNA4-linux` `ad1aad3ea`, 14:00Z (from `MTrv0/VIctory-AMD-UM#1`, Zelbrad `84d627cc`) | "Reported on Windows: dynamic slot search about 10 ms to under 1 ms a frame." "Untested" in this fork. | claim |
| Texture read-back buffer pool | `Aspect12` `e3c9ea284`, 13:26Z | See 1.2: 3.0% to 0.08% of thread samples. | measured |
| Hydra "6-core thread balance", "refresh prefilter", "lock-free pending check" | `ToLIManl/VIctory-Hydra` `eb10c24` and `d831214` (2026-11-27; titles read from the commits page, bodies not read) | Titles: `eb10c24` "stage 9 wave 2 (fix forwarding edge cases, lock-free pending check, patch page threshold=8, 6-core thread balance)"; `d831214` "stage 9 wave 1 (placed-copy fill forwarding, dynamic slot slab, async list recycle, refresh prefilter)". No isolated gain stated for either. The Stage 12 to Stage 14 table is in section 5. | claim |
| Mandy `UMA_DRIVER` / `UMA_DIRECT` | `ProjectLeonida/mandy` README and commit pages: neither name appears. `UMA_DIRECT` appears in `MoonYueya/VIctory-Kira` `inplace.rs` and `shadow.rs` (code search), and `UMA_DRIVER` appears nowhere. Mandy's 2026-11-27 measurement is in section 6. | not found |
| kelvaroq | `stellarr-studio/kelvaroq` (pushed 2026-11-27 09:40Z, "Experimental Xbox Series compatibility runtime ... built in Rust"). Nothing new in the window. | no new data |
| RAZDA4A Wave 13 | `crossducking/RAZDA4A-XEN` PR #6 (open, "needs in-game testing", nothing run in a game). Preset 5 `5_Wave13_FPS_Experimental.bat`: balanced 16 GB block plus `VICTORY_HEAP_RECHECK=0`, `VICTORY_PIPELINE_WAIT_MS=16`, `VICTORY_LANE_CORE=1`. Docs say the launcher already sets `VICTORY_COMPUTE_WAIT_MS=5000`. The page says "the three preset switches are unverified as a framerate change". | claim, untested |

Marvisak/VIctory itself: last push 2026-11-25 23:27Z, so nothing merged in the window. 24 PRs were opened after 12:40Z, most from `andrewpozdnakov7-jpg` (shader folds, diagnostics) and written with AI assistance. The ones that touch our priorities: #3754 (above), #3753 (record the DXGI budget at an allocation failure, for issue #3515), #3522 (KainanP: a changed heap slot's view census costs about 25% less of its mirror, for #3425), #3181 (fuzeofficlal: save the early pipeline list without re-serialising the library), #2899 (confirm the host fence before copying results back), #1849 (crashbashash, closed: free memory is not the runtime's to watch, fixes a world-load deadlock under Wine). Issue #3748 reports a Wine/RTX 5080 title quit at 11 minutes of world load. I did not read result tables for these.

---

## 5. Heavy cutscenes and city scenes (priority 5)

The consistent finding is that cost scales with draw count, and the CPU side (preparing and submitting each frame) is the limit. I found no fork that fixes cutscene slowness as a special case.

| Source | Numbers | Tag |
|---|---|---|
| `ToLIManl/VIctory-Hydra` README (RTX 3060 12 GB, **Ryzen 5 5600X**, 32 GB, 1080p at scale 0.667, FG off), 2026-11-28 | Stage 12 / 13 / 14 Max-FPS: median base fps 16.21 / 17.41 / 21.67; mean frame time 64.4 / 57.2 / 46.4 ms; p99 110.8 / 75.3 / 59.3 ms; average world draws 3,409 / 4,069 / 2,369 (-41.8% against Stage 13). Commit `85e7e07d8`, 13:34Z, "Stage 14 Max-FPS preset: 21.67 base FPS (+38.8%, p99 59.3ms)". Much of the Stage 14 gain comes from engine knobs that draw less: `VICTORY_LOD_SCALE=0.35` (382.5 m instead of 525 m), `VICTORY_SMALL_CULL=2.5`, `VICTORY_VEHICLE_LOD_BIAS=0.5`, `VICTORY_LOW_SHADOWS` (1280 px), `VICTORY_LOW_VOLUMETRIC`, `VICTORY_VRS=soft`. Other settings: `VICTORY_ENHANCED_BARRIERS=1`, `VICTORY_SCOPED_PIPELINE_SYNC=1`, `VICTORY_CARD_COMPARE_EVERY=8`. The page contradicts itself in places (draws -34.3% in one place and -41.8% in another; p99 69.3 ms and 59.3 ms; `CARD_COMPARE_EVERY` 30 in the commit `a3f529b` and 8 in the README). The +38.8% is the mean; 21.67 is the median. | measured (one PC, internal inconsistencies) |
| `ProjectLeonida/mandy` README, 2026-11-27, commit `37426fd9f` on a working branch | Ryzen 5 7600X (6 cores), RTX 4060 Ti 16 GB, 32 GB, Series X at 1440p, no generated frames: 12 to 13 fps at the save point; median frame 75-82 ms over three runs of about three minutes at about 7,100 draws; CPU about 5.6 of 6 cores busy, GPU about 95% busy. Main measured about 10 fps earlier that day. | measured |
| `crbns/victory-tapin` (3900X, RTX 3070) | 16.7 fps at 6,000-7,500 draws; 15.5 fps at 7,500-9,000; world average 14.7 fps at 9,296 draws; CPU prep 44.2 ms median; waiting for the card 0.4 ms. | measured |
| `HjkLog88/Idk-This-Game-VI-LINUX` `449a45dbd`, 14:28Z | 1080p scene 19 fps, "the limit is the submit thread (about 50 ms)". Linux, NVIDIA. | measured |
| `HjkLog88` `e2c3ed44f`, 14:23Z (commit text in Russian) | Under Wine the compiler hangs for good on 38 pipelines (`warm-bad.txt`, "hung for 180 s"). Each frame with one of their draws waited the whole 500 ms `VICTORY_PIPELINE_WAIT_MS`. In the prologue camera 7 such pipelines held the frame at 277 ms. New `VICTORY_PIPELINE_HUNG_S` (10 s on Wine, off on Windows) makes frames stop waiting. Same scene: 3.6 to 16-17 fps. | measured, Wine/NVIDIA only |
| `readmet3xt-lab/foxhound` | Opening cutscenes: median 33.4 ms (30 fps cap), 47 of 256 s at 40 ms or more (RTX 4070 SUPER + 7800X3D, DLSS, no FG). Its README says "It is not a stable 30 fps yet." | measured |
| klbf-lab issue #148 (badcookie66, 2026-11-28), Ryzen 5 5500 + RX 7600 8 GB, 32 GB, Profile S, FSR 4 Quality 720p to 1080p | Bench card says 15 fps shown with frame generation on, base 8, 1% low 1.2. Half the five-minute run was a cutscene. PastiiJay asked for a second card in free roam. | measured (bench card), FG-inflated headline |
| Our own cutscene finding (3-5 fps at 6,000-10,000 draws) | Matches the draws-per-ms picture above: Mandy 7,100 draws at about 78 ms, tapin 9,300 draws at about 68 ms, Hydra 3,400 draws at 64 ms. Frame time divided by draws in these runs: Mandy about 11 us, tapin about 7 us, Hydra Stage 12 about 19 us (it also changes shaders and resolution, so this is only a rough scale). | derived by me from the figures above |

---

## 6. RX 6600 / 6650 XT / 6700 / 6700 XT results (priority 6)

| Source | Hardware and settings | Native fps | Tag |
|---|---|---|---|
| klbf-lab #142, MMTesterGTAIV, 2026-11-27 | RX 6600 8 GB, i7-12700KF, 32 GB DDR4, Adrenalin 26.11.2, v26.11.3, Series S, FSR 3.1 Ultra Performance (720p to 1080p), frame generation off, `-advanced` on | Titles of the window caption, by scene: prison cell 10-13, boat 10-13, plane 12-16, shooting range 5-10, city 7-9, cutscenes 10-17. Same author later says "5 fps in a benchmark with background load", "probably around 6-8 fps". Session "~45-60 min, no crash". | anecdote (read off a window title) |
| `darksidexc/Dark-Victory-RX6600-I714700KF-VI` README, 2026-11-28 | RX 6600 8 GB, i7-14700KF (28 logical), 1080p borderless, Ultra Low, FSR 4 Quality, shader warm-up; default profile set by `cb9b15af8`, 14:46Z | "Stable at 20-30 fps with FidelityFX frame generation", native about 10-15 plus about 10-15 generated. Milestone 15 (historical): 9.5-10.7 fps native, CPU prep about 75 ms, refresh checks 8,000-10,000 a frame, worst descriptor stall about 163 ms, read-back/change traffic about 50-53 MiB per frame. Targets: at least 20 native, 95% of frames under 55 ms. | claim (headline), measured (milestone 15) |
| klbf-lab #139, ZepRot, 2026-11-27 22:48Z | RX 6700 XT 12 GB, Ryzen 5 5600G, 32 GB DDR4-3200, Windows 11 25H2, Profile S, 1280x720, FSR 4 Quality, FG off, `texture_trim`, `memory_hooks`, windowed | Average 9.14 fps, median 10.9, 1% low 1.87, max 11.58, 167 freezes over 200 ms, longest frame 1,303 ms, 5-minute run. Roughly the first 68 s at 2-8 fps (pipeline compile), then mostly 10-11. | measured |
| klbf-lab #115, ZepRot, 2026-11-26 | Same PC, beta-2 with `-LowMemory` | 4.0 fps (250 ms): about 126 ms GPU, 71 ms preparing. With `VICTORY_STALE_KEEP_MS=0`: 212-298 ms, corruption only on hair. Owner: "this base hasn't been tested on RX 6000 (RDNA 2) yet." | measured |
| klbf-lab #151, ZutphenAu, 2026-11-28 | RX 6950 XT, i7-13700KF | avg 22.5 fps, 1% low 5.2 (BM-v1 card). I did not open it, so I do not know whether it used an upscaler or frame generation. | measured (bench card), unread |
| klbf-lab #131, MalarkZA, 2026-11-27 | RX 6900 XT, Ryzen 7 5700X | avg 11.9, 1% low 6.8 | measured |
| `zocram4cc/victory-linux-perf` | RX 6900 XT, 5800X3D, Linux/Proton, Series S | about 47-50 ms a frame (about 20-21 fps) | measured |
| `tinygusie2/victory-amd` | RX 9060 XT, Ryzen 5 7500F | "about 3-5 fps in the open world (200-300 ms a frame)" | measured |
| `feinjaneq/victory-amd` (pushed 2026-11-28 11:47Z, before the window), `pharos-off/Victory-amd` (pushed 13:46Z, not read), `Lkxex/LucVIa` | RX 6600 8 GB launchers | feinjaneq: launcher "Optimized" mode 1280x720 Series S plus PC FidelityFX (FSR 4.1.2) plus a generated frame. It says "None of it has been measured on this card". No fps. | claim |
| `gleaf-6/VIctory-7900XTX-` (pushed 2026-11-27), description | RX 7600: "6-8 fps (about 15 shown)" with FSR + AMD frame generation | claim |

**The "Flbk/klbf reworked, 6700 XT, 23-30 fps native" claim: not found.** I could not read X, so I cannot rule out a post there. What the repo itself shows: the 23-30 fps figures in the klbf-lab README are an RX 9070 XT, not a 6700 XT. Beta-amd v12, "BM-v1 16.4 fps avg, 1% low 8.7, 0 freezes, RX 9070 XT, Series X, native". The "Lab 61" table (RX 9070 XT, Series S + FSR 4, "up to" peaks): standing and looking at the sky up to 27, a quiet area by a lake up to 23, in traffic up to 17, driving fast up to 12; session average 14.0, median 14.5, 5% low 1.8, 1% low 0.4. The README's 30.2 fps run is frame-generated (base 16.0, 9800X3D). The only 6700 XT results in klbf-lab are 9.1 fps average (#139) and 4-5 fps (#115). My best guess is that the claim mixes the 9070 XT "up to" peaks with a 6700 XT. That is a guess. Flbk (`flbk/flbk`) has only a profile repo. The klbf-lab README lists RDNA 2/3/4 as supported and "16 GB recommended" for video memory (general, not RDNA 2 specific).

---

## 7. Stutters, freezes, drivers (priority 7)

| Item | Detail | Tag |
|---|---|---|
| AMD Adrenalin 26.11.2 | Appears as the driver in klbf-lab #115 (RX 6700 XT) and #142 (RX 6600). Neither says the driver is the cause. I found no report in the window that names FreeSync power saving or any 26.11.x driver bug. | no finding |
| Hitches during streaming | klbf-lab #139: hitches "only when new content loads", then about 90 ms a frame (ZepRot). PastiiJay notes "a streaming issue on RDNA 2". `zocram4cc`: the 100-280 ms hitches did not move with any of its switches. `leotux`: about 21 ms uploading pages and about 20 ms reading back, of a 68 ms frame, "with the GPU idle for most of it". `HjkLog88`: first-frame waits on hung pipelines (section 5). | measured / anecdote |
| First launch stutter | `RAZDA4A-XEN` README: "The first launch compiles pipelines (about 1-3 minutes of stutter)"; run `warm_shaders.bat` once. Wave 11 SHA-256 `4ab8fcf7e2614cb669ad54069011d8cb0bed74b3eac7b994854c278f2a862622`. `ExCorvus/whibwhi-own` FINDINGS (14:54Z): "37,138 of 37,833 pipelines made, the program lives past 120 s". | claim / measured |
| Freezes when memory fills | klbf-lab README known issue: "Occasional freezes when the card or PC memory fills (try `-LowMemory`)". `BigCheese` `bc2f2bfa7`: on a 16 GB PC sessions ended in 10-20 minutes with device removed. | claim |
| "Not responding" / watchdog | `advantyx/VIctyx`: the old title watchdog ended about 1 start in 13; `VICTORY_TITLE_WATCHDOG=1` restores it. `victory-linux/victory-nvidia` `1b1bff7d4` (13:46Z): "the title's hang watchdog kept from ending a run". Both claims. | claim |
| Crash guards | `leotux` has survival guards for a title null dereference that happens about 1 run in 30: `VICTORY_SKIP_NULL_VTABLE`, `VICTORY_SKIP_NULL_CHAIN`, `VICTORY_SKIP_SMALL_WRITE` (commit `5bb0b9d4e`, 14:58Z) and a `VICTORY_WATCH_RANGE` write journal. | measured frequency |
| Device loss after 30-50 min | `tinygusie2/victory-amd`: card lost "after 30 to 50 minutes of play" (0x887A0005), cause unknown, RX 9060 XT. `leotux`/`vix0e0e` mention a device loss every 15 minutes that stopped after a copy-queue change. | measured / claim |

---

## 8. New forks and releases that target AMD or 8 GB cards (priority 8)

"Source" means source code is in the repo. All are GPL-3.0 unless noted, and none ships game files, per their READMEs.

| Repo | Created, pushed (UTC) | Target | Source | Note |
|---|---|---|---|---|
| `Lkxex/LucVIa` | 2026-11-28 13:15Z, 13:39Z | RX 6600 8 GB RDNA2 | Yes | New in the window. Overlapped pipelining, zero-drain mesh launch, Wave64 fixes (`ds_bpermute_b32` half-wave wrap, `waveActiveBallot` inactive lanes), scene-only RCAS (`VICTORY_UPSCALER=6`, `VICTORY_SHARPEN=0.35`), `VICTORY_LATE_WAIT=2`, `VICTORY_MESH_LAUNCH=1`, `VICTORY_CARD_STEPS=2` with `VICTORY_CARD_STEPS_JOIN=4096` ("about 3.5x fewer copy commands", claim), `VICTORY_TEXTURE_TURNS=1`, `VICTORY_RAW_VIEW_CLAMP=1`, `VICTORY_GPU_RO_SKIP=1`, `VICTORY_WATCH_LARGE_XMEM=1`. No fps numbers. 11 commits, 1 star. The best candidate for an RX 6600 to diff against. |
| `darksidexc/Dark-Victory-RX6600-I714700KF-VI` | 2026-11-26, 14:47Z | RX 6600 8 GB | Yes | See section 6. Texture admission, eviction and streaming bounds: `34ca315` "Avoid repeated texture eviction under ordinary memory pressure" and `a88f34c` "Bound speculative texture uploads" were made at 04:12Z and 03:22Z on Nov 28 (before the window); `5d2b36485` "Track physical aliases and bound open-world streaming work" is 14:07Z. |
| `feinjaneq/victory-amd` | pushed 11:47Z (before the window) | RX 6600 8 GB launcher | Yes | Memory-stack switches off by default (allocator trim, prelude pool, budget pack), unmeasured. |
| `crossducking/RAZDA4A-XEN` | `main` Wave 11 (Nov 28), `dev` has the Rust source | RDNA 2/3/4 | Yes, on `dev`; `main` has a binary `.exe` | 357 stars, 39 forks. Wave 11 README: RX 9060 XT + 7800X3D about 31 native / 62-63 FG; RX 7600 12.7 native / 24.86 FG. "8-12 GB VRAM: Safe Mode" (preset 4, the launcher picks it on 8 GB). Requirements: 16 GB RAM, 24-32 GB pagefile. Open PRs #1 (nathanbzrr, "fit 8GB safe profile to live VRAM budget"), #2 (conongnang, cherry-pick AMD/RDNA fixes from DexNom, fxceless and Hydra), #3, #6, #9, #10 (conongnang: latency ledger, hitch line, profiler counters), #11. |
| `PastiiJay/klbf-lab` | 2026-11-25, 13:59Z | RDNA 2/3/4 | Yes ("check a download and build it yourself", `VERIFY.md`, `82fc9e283`) | Stable v26.11.5 (Nov 28). RDNA 2 "not tested yet" per the owner. |
| `kalinizer/victory-polaris`, `blkph0x` PR #3745 (RX 5700 XT) | 2026-11-28 | Polaris / RDNA 1 | Yes | Not our tier. |
| `rdna2-commons/rdna2-commons` | pushed 08:58Z | RDNA 2 "open hybrid runtime and recompiler" | Yes | No numbers; not read. |
| `Some1sm/clankerVI` | pushed in the window | AMD, Linux | Yes | Wave 33 "36.6 fps Series S, 34.6 Series X @ 1440p": Ryzen 7 9700X, RX 7900 XTX, NixOS, "Starting Area" idle in the prison cell. Peaks, not averages. Waves 28-33 were rolled back for NPC cloth stretching and load crashes. Stable pick: Wave 27 + `VICTORY_LEARNED_ON_CARD=2` at 32.7-33.4 fps Series S (29.9-30.6 ms). | 
| `DesignWithTommy/i95-GTA6-PC-Launcher` | pushed 15:16Z | all runtimes | Yes | Index of about 40 runtimes (Vice-Tay, victory-fork, AnyXboxX, KLBF Lab, VIctory-Belobug-AMD, ...); says "Not confirmed playable yet". Useful for finding more forks. |
| Belobug lineage | `Belobug/VIctory-Belobug-AMD` is gone ("the author's account is gone", per `singlag/VIctory-Belobug-AMD-mirror`). Mirrors: `JIFO0/`, `Dxhiio/`, `GamePanderDC/` (RX 9070 XT, "memory residency, mapped wait coalescing, pool lock reduction"), `singlag/`, `CarlosB456/VIctory-AMD`, `Amdavea/belobug-repost`. | | | `singlag` is the one with a tree fix. |
| Not AMD | `trustno1-coder/VIctory-NVIDIA` (5,739 stars; README says about 26-30 fps on an RTX 5070 at 1440p with DLSS and 2x-6x frame generation), `fxceless/victory-fork` (3,378 stars), `ZSlayerHQ/VIctory-ALFRED`, `readmet3xt-lab/foxhound`, `crbns/victory-tapin`. These are the code sources that AMD forks port from. |

---

## 9. What I could not find

- "Flbk/klbf reworked, 6700 XT, 23-30 fps native": no source (section 6).
- The RAZDA4A "wave 11 raw twins for LIST_VIEWS" source: the binary release is on `main`; I could not read `dev`. `LIST_VIEWS` as a name only showed up in `Some1sm/clankerVI` wave notes ("in-place CBVs cached in ListViews", wave 27; "cross-frame ListViews cache", wave 28) and in `singlag`'s `02c889ff` title ("list views' slots").
- Mandy `UMA_DRIVER` / `UMA_DIRECT`: not in Mandy; `UMA_DIRECT` is in `MoonYueya/VIctory-Kira` code; `UMA_DRIVER` is nowhere.
- Hydra `eb10c24` / `d831214`: titles only.
- FreeSync power saving and Adrenalin 26.11.x driver bugs: nothing.
- Anything on X, Reddit, YouTube or Discord.
- Choppy sound tied to session length: nothing; only the decode-thread fix above.

---

## Summary: what is worth trying on this PC, ranked

The ranking is by expected gain for an RX 6600 8 GB with a Ryzen 5 5600, and by how well the evidence holds up.

1. **Mask the padding words in the placed-view shape key (`descriptor.rs:1185`, `shape_of`).** This is the leak most likely behind 20 GB to 29 GB in 67 minutes and the slow fps decline. At least six forks found and fixed it (DarkByte, Aspect12, VIPRY, leotux, VIctyx, and the VIctory-NVIDIA PR #58 line), and several give run figures: DarkByte (heap flat over 40 minutes, no 22 to 17 fps decline), Aspect12 (private memory flat at 29.0 GB over 12 minutes), foxhound (25 to 34 GB in 20 minutes before, flat after) and leotux (16.7 GB of table entries and 20 to 8-10 fps over 70 minutes on Series S, which is our profile and timescale). All of these are the authors' own runs on other machines. We already do the same trick for placed textures in `resource.rs`. First check our log line "shapes of placed views kept: N" at minute 5 and minute 30. If it keeps climbing, apply the mask and keep an escape switch like `VICTORY_SHAPE_PADDING_MASK=0`. Check the word indices against our description layout first.
2. **Pipeline-wait shared deadline (simon0302010 `8698b5def`).** Cheap, no VRAM cost, and it fixes dropped draws at world entry that remove the head-skin pass: skinless or grey faces. Measured: faces in 6 of 6 runs.
3. **The Aspect12 "RAM pass" commits** (`f7e24b388`, `ae4141d6e`, `f1570151a`, `4b4298cd9`, `c915a7938`) and `VICTORY_SMALL_HOST` (`9ebfde44c`). Each is small, and Aspect12 says its own are unmeasured. Together they may cut some GB from the 29 GB peak. Take them after item 1 so the effect can be measured on its own. Do not take aggressive decommit trimming (leotux `1821652f2`: 10 GB a run of churn and double refresh time).
4. **Submit-thread write-watch work:** `VICTORY_ASK_ONE_WAVE` (-3.0 ms median measured), `VICTORY_SWEEP_ASYNC` (-0.8 ms mean, -9 ms on the worst frame per second), `VICTORY_PROTECT_COALESCE` / `VICTORY_GUARD_SHARD_MIB=16`, and Marvisak PR #3754. Our baseline is 70.7 ms a frame in fast mode, so single-digit milliseconds matter at about 4% each. Measured on a 5800X3D/RX 6900 XT under Linux, so the gain on a 5600 is uncertain. Run each as an A/B pair like zocram4cc does.
5. **Fewer draws in heavy scenes (Hydra Stage 14 knobs).** The only measured big gain on a 6-core CPU of our class (Ryzen 5 5600X): median 16.21 to 21.67 fps, draws -41.8%. Costs picture quality (`VICTORY_LOD_SCALE=0.35`, `VICTORY_SMALL_CULL=2.5`, lower shadows). Worth testing in the 6,000-10,000-draw cutscenes where we sit at 3-5 fps. The README has internal inconsistencies, so measure our own.
6. **Tree fix: `VICTORY_TWIN_EXACT` chain from `singlag` (`c135ec00`, `02c889ff`, with the `d88b85f2` revert).** The author's own revert says the first version lost the device on Windows D3D12. Test with a device-loss watch. Compare against RAZDA4A `dev` (Wave 11 `a6a8a33`) once its source is readable. Series S is the profile where trees flicker, per BigCheese.
7. **Diff `Lkxex/LucVIa` and `Dark-Victory-RX6600` against our tree.** Both target the RX 6600 and ship source, but neither gives fps for the RX 6600 with a native, measured method (Dark-Victory's 10-15 native is the closest). Look for `VICTORY_TEXTURES_IN_PC` / residency limits and the texture-admission commits (`707b79c`, `a88f34c`, `34ca315`, `2c85bab`) as 8 GB-specific work.
8. **Audio decode threads (`VICTORY_APU_THREADS`, `a8739e74b`)** only if sound is choppy. On six cores it competes with the submit threads, so treat it as a trade.
9. **Texture handling on 8 GB:** `VICTORY_TEXTURES_IN_PC` (foxhound, measured on a limited 12 GB card), `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536` (zexulz). Skip `VICTORY_POOL_GATE` and a 95% `CARD_CEILING`; tapin measured both as starving textures.
10. **Not worth it for us:** NVIDIA DLSS/FG presets, the 4 GB texture-clamp forks, Linux/Wine-only fixes (`VICTORY_PIPELINE_HUNG_S`, leotux Wine patch), `VICTORY_BUFFER_NO_WAIT` (no gain on the median), and unverified headline fps figures with frame generation.

Open items for the next sweep, if the user can open the hosts: X (the handles and the "klbf reworked" post), Reddit threads, `portwatchvi.com`, and the `dev` branch of `crossducking/RAZDA4A-XEN`.
