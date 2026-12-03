# Openworld overhaul (December 2026): stability, performance, climbing, Mira, world map

What was found, why, what changed, how it was checked, and what is still open.
Everything here was measured or run in this session; where something could not
be checked, it says so.

## How it was tested (and what was not)

- **Engine**: Godot 4.5.1 (the version CI uses), Linux.
- **Headless runs** for logic, memory and CPU: every CI test plus four new ones.
- **Rendered runs** on a software GPU (Mesa llvmpipe/lavapipe, Vulkan) with the
  Forward+ renderer (PC) and the Mobile renderer (what Android uses). Draw calls,
  objects, triangles, memory and video memory are real numbers; frame times are
  not meaningful there (a CPU is drawing the pictures).
- **Not done: no physical Android phone and no Windows PC were available.**
  The Android crash could not be reproduced on a device, and Android logcat
  was not available. See "Android crash" below for what the evidence supports.
- Screenshots: `production/qa/evidence/` (map, Mira, climbing, waypoint).

## 1. Confirmed problems and root causes

| # | Problem | Root cause | Where | Fix |
|---|---|---|---|---|
| 1 | Game uses far too much memory; Android closes (most likely killed for memory) | Every person (53 townsfolk + the hero + the Pit's fighters) made a **private copy of all ~70 animations**, about 12 MB each: ~660 MB of duplicate data | `scripts/explorer_body.gd` `_ready` | One shared animation library for everyone (nothing edits the clips at runtime) |
| 2 | Windows slow, Brickton worst | **~9,100 draw calls** in Brickton: every wall, beam, shelf and prop of every house was its own object, drawn (and shadowed) from across the island | `village.gd`, `town.gd`, `expansion.gd` builders | Plain static parts merged per material and 32 m cell; small things get a draw distance; small props no longer cast shadows; lamps fade with distance |
| 3 | Player slides back down mountains while climbing | Since the Living World update, **any slope steeper than 36° counted as "scree"**, and scree slides you on its own from 34°, even while you walk uphill | `scripts/player.gd` `surface_at`, `_slide_check` | Steep hillsides are "rock" (no auto-slide); walking uphill never starts an auto-slide; snow and the Ember Wastes' cinders still slide you if you stop or go down |
| 4 | Two different NPCs share one id | **Mira Vale** (Lantern Bay) and **Mira Vane** (Brickton quest-giver) were both id `"mira"`; the later one overwrote the other in the lookup, so Mira Vane's quest markers and "talk to" steps pointed at Mira Vale | `scripts/mira.gd`, `data/npcs.json` | Mira Vale is now `mira_vale` (her relationship save data, `flags["mira"]`, is unchanged) |
| 5 | Lantern Bay impossible to find on the map | The bay has **no label at all** (only "Lantern Bay Pier", unknown at first); nine places sit within 80 m of it, all labelled at one size, so names piled on top of each other; the map was a small square inside the journal; Mira and Old Pell were not on it. ("Old Pell" is the boatman on the pier, not a place.) | `scripts/journal.gd` map | New map (below) |
| 6 | Distant mountain ring shader fails to compile | `DESATURATE` used but never declared | `shaders/spatial_env_far_mountains.gdshader` | Constant added |
| 8 | After one crash while loading, a phone could skip part of the world on every later launch, even after updating | The loader skips an optional loading step that crashed last time and clears that list when the game's version changes, but **no version was ever set**, so the list never cleared. One of the optional steps wires up the keep's interiors, the Pit and Mira | `scripts/world.gd` `_read_last_boot`, `project.godot` | Version set (0.2.0); CI stamps each build with its commit, so every new build retries everything |
| 7 | Touch buttons can sit under a camera cutout / rounded corner | No safe-area handling | `scripts/touch_controls.gd` | Left/right safe-area insets on phones |

## 2. Android crash (Pit Master)

**What was reproduced:** the exact sequence (save at the bar, load it, walk to
the Pit, talk to Master Gao, open and close the talk, start a fight, leave the
ring, repeat 4 times, back to the title, load again) runs without errors, with
the Mobile renderer on Vulkan as well as headless. No NPC is spawned twice, no
nodes or memory pile up across the loop (`tests/integration/pit_stability_test.gd`).
Nothing in the Pit or the dialogue code leaks or loads anything heavy.

**What the evidence points to:** memory and draw-call load, both peaking at the Pit. With phone settings the game held
**~1,140 MB of RAM plus ~450 MB of video memory** after loading. On Android the
system kills the app with no error message when it uses too much (the "app just
closes" symptom), and phones share RAM between CPU and GPU. Rendered with the phone renderer, the Pit was also the heaviest place in the
game: 5,371 draw calls against ~520 in Brickton (every bench, banner, brazier
and lantern of the keep's hall drawn separately). That fits every
reported symptom: slow loading (copying the animations 55 times), the same crash
at the same place every time, and no change after restarting the phone.

**After the fix:** ~**630 MB** RAM with phone settings (-45%), loading ~35% faster,
1,022 draw calls at the Pit (-81%).
The game now also saves when Android warns that memory is low (so even if a
phone does kill it, progress is kept), and writes a log file on the phone
(`user://logs/`) so a future crash leaves a trace.

**Not verified:** on a real phone. If it still crashes there, the log file and
`adb logcat` from that phone are the next step.

**Screen glitch at start-up:** not reproduced here (no device). Likely the
window resizing as the phone switches to immersive landscape; the UI is
anchored and the touch layout is recomputed every frame, so it settles. Safe-area
insets were added for notched phones.

## 3. Performance: before and after

Same machine, same spots, same build settings. "Before" is the commit this work
started from (5e6619a).

| Measure | Before | After |
|---|---|---|
| RAM after loading, PC (headless) | 1,747 MB | 823 MB |
| RAM after loading, phone settings (headless) | 1,141 MB | 632 MB |
| Load time, PC (headless) | 18.5 s | 12.1 s |
| Load time, phone settings (headless) | 11.0 s | 7.2 s |
| Script time per frame (_process), PC | 1.4-2.2 ms | 1.0-2.1 ms (scripts were never the bottleneck) |

Rendered (software GPU, 1280x720), draw calls / objects in view / RAM:

| Spot | PC Forward+ before | PC Forward+ after | Phone (Mobile renderer) before | Phone after |
|---|---|---|---|---|
| Start meadow | 1,835 / 2,095 | 986 / 1,394 | 627 / 850 | 354 / 575 |
| Brickton | 9,137 / 9,375 | 1,030 / 1,298 | 523 / 746 | 325 / 547 |
| The Pit (keep) | not measured (run stopped) | 3,307 / 3,625 | **5,371 / 5,605** | 1,022 / 1,256 |
| RAM, rendered | 1,606 MB | 609 MB | 978-991 MB | 441-444 MB |
| Scene nodes | 20,299 | 12,885 | 16,010 | 10,613 |

On the phone renderer the Pit was the single worst place in the game: **over
5,000 draw calls** (ten times Brickton) on top of ~1 GB of RAM, exactly where
the crash happens. Both are now cut by four-fifths or more. Triangle counts
(mostly grass and trees) are unchanged: lower the preset or grass density on
weak graphics.

Graphics presets (Settings > Graphics > Preset): Auto, Low, Medium, High,
Custom. They set render quality, shadows, grass density, view distance and (on
PC) the screen-space effects (SSAO, SSIL, volumetric fog), and apply at once.
Auto: High on a PC with its own graphics card, Medium on laptop graphics and
most phones, Low on phones under ~4.5 GB of memory.

## 4. Climbing

Push into rock too steep to walk (steeper than 58°) to grab it. Up, down,
sideways, round onto the next face, leap up (jump), pull up over ledges, let go
(roll/crouch). Stamina drains while climbing, slowly comes back resting still on
a face under 66°, refills on the ground; at zero you hold on 0.9 s then fall.
Only the island's ground can be climbed (not houses, walls or ice). New
animations baked on the explorer's skeleton: `Climb_Idle`, `Climb_Up` (played
backwards to go down), `Climb_Side`, `Climb_PullUp`. Phone: push the stick into
the rock; the dodge button becomes LET GO. Tuning: `data/game_config.json` "climb".
Test: `tests/integration/climb_test.gd` (also proves the slide-back fix: it fails
on the old code, 4 m slid back down a 39° hillside).

## 5. Mira Vale

- **Location verified**: her stall is at (-73, 119.5) from `data/mira.json`, 34 m
  from Lantern Bay's centre (-50, 145, from `data/landmarks.json`), just west of
  Old Pell's pier (-55, 136.5). She was never in the wrong place; she was
  unfindable (no "Lantern Bay" on the map) and shared her id with Mira Vane.
- **Look**: honey-blonde, long hair with a side braid tied in lantern red, a
  rust linen blouse under a dark laced leather bodice, charcoal trousers, tall
  boots and bracers. No apron. Same skeleton, animations and dialogue.

## 6. World map

- Nearly full-screen; filters down the left edge.
- Lantern Bay is a named town; Brickton and the Vermilion Keep are always named.
- **No overlapping names**: marks are reserved first, then names are placed
  biggest-first on the first free side of their mark, or wait for more zoom.
  Landmarks appear from zoom 1, minor places from 2.2, shops and people from 3.6.
- Categories (icons and colours): settlements, landmarks, activities (shrines,
  the Pit), services (shops, inn, tavern, blacksmith, boat hire, Mira's stall,
  the hitching rail), people, quests.
- Search any place, shop or person; results show what and where. Picking one
  centres the map on it; a person shows where they live/work and where they
  are right now.
- Waypoint: set/remove on any place; drawn on the map and on screen in teal with
  its distance; clears on arrival; saved.
- Controls: wheel/buttons/+-/two-finger pinch zoom (to 12x), drag/arrows pan, Me
  (or Home) centres on you, M opens the map, Enter sets the waypoint.
- Built only from the game's own data; the test checks every discovery and
  shrine is at its real position and nothing lies off the island.
- Route drawing: none (the horse navigation grid is not a general path
  finder); a straight dotted line and the on-screen arrow with distance instead.

## 7. Saves

No save format changes. New data lives in existing places (`flags["waypoint"]`).
An existing save made with the previous build loads with position, coins and
Mira's friendship intact (`tests/integration/save_compat_test.gd`, run by hand
with a slot made by the old build).

## 8. Regression results

Every CI test passes headless (36 runs including the new ones and the full
playthrough of every quest, shrine, treasure and event).

## 9. Known remaining issues

- Android crash fix is evidence-based, **not confirmed on a phone**.
- Windows speed: draw calls and memory are much lower, but frame rates on a
  real Windows GPU were not measured here.
- Merging house parts changes nothing visible in tests and screenshots, but a
  part that some code finds by searching a building's children (not by name)
  would no longer be found; none was found in the code.
- Climbing: only the terrain is climbable (the big rock models are not).
- Map: no true route drawing; filter buttons can cover the map's left edge when
  zoomed in.
- The start-up screen glitch was not reproduced.
