# Living world and visual foundation pass (December 2026)

Branch `overhaul/living-world`, stacked on `feat/edo-town` (PR #5). What was
wrong, why, what changed, how it was checked, and what is still open. Every
"works" below was run in the game (headless tests, plus rendered screenshots
in `production/qa/evidence/`); where something was not checked, it says so.

## 1. Audit: what the events and townsfolk were really doing

The World Director (`scripts/world_director.gd`) runs 92 events from
`data/world_events.json` (written by `tools/content/build_world_events.py`).
The full catalogue, with each event's conditions, people, things, choices and
status, is generated into [`docs/world-event-catalogue.md`](world-event-catalogue.md)
by `tools/content/event_catalogue.py`. At the start of this pass:

| Status | Events | Meaning |
|---|---|---|
| Physical | 49 | Staged in the world by their kind or set piece (chases, critters, foes, creatures, processions, set pieces) |
| Physical, older system | 10 | Raids, merchant, rare creatures, eruptions, road encounters (WorldFeatures / Encounters) |
| Partly physical | 10 | Staged, but some outcomes only narrated (`*an hour of sawing later*`) |
| Dialogue-driven | 13+4 | People stand there; what happens is told in asterisks. The four the player hit are now rebuilt |
| Conversation | 6 | A meeting and a talk; nothing physical claimed |

### Root causes found (shared, not per event)

| # | Symptom | Root cause | Where |
|---|---|---|---|
| 1 | "Help!" notices you can't find | The intro notice was shown **before** the set piece ran, so an event that failed to start (no water near you, say) still announced itself; and no notice said where anything was, with nothing on screen to follow | `WorldEvent.begin` |
| 2 | People and animals blink out | When an event ended, its people were deleted 12 s later wherever they were, and its animals **at once** (`queue_free` on every live creature), in front of you | `WorldEvent.finish` / `leave` |
| 3 | Hunters chase a deer forever, both vanish | The hunters re-pathed to the deer every frame at 3 m/s; the deer runs at 9 m/s; nothing could end the hunt but the timer, which then deleted the deer. A killed deer also sank into the ground after 3 s | `_creatures_update` "hunt", `Creature._dead_update` |
| 4 | Farm quarrels on volcanic ground | Events only knew town / bay / road / wild, not the island's zones; "farmers_fence" was `anywhere` | `WorldDirector.eligible` |
| 5 | The fence, the buckle, the hen "happen" only in words | Those choices just printed a reply (`*an hour of hammering*`, `*a silver buckle clatters*`, `*she walks straight to Widow Ames*`) | event data |
| 6 | Townsfolk vanish at their door; nobody is home | At night a villager walked to a point 0.6 m outside the door and was made **invisible**; nothing was ever inside the house | `Villager._walk` / `_go_indoors` |
| 7 | Mira faces the wall / is never home | Her "cottage" was a **solid box** (`Structures.hut`); her night spot was 0.8 m into it, where she was hidden. There was no door and no inside | `Mira._build_stall`, `_go("home")` |
| 8 | Mira stuck behind her stall | Her walks were a straight line from behind the counter: the solid counter blocked her, and after 3 s the villager gives up the waypoint | `Mira._walk` |
| 9 | (found while testing) Game aborted on quit | A lambda kept in a static (`Villager.door_use`) outlived its script at exit (`corrupted size vs. prev_size`) | fixed before commit |

## 2. Event framework

- **Lifecycle**: every event has a `phase` (initialising, active, resolving,
  completed, failed, cleaned_up) and `report()` (id, phase, variant, outcome,
  anchor, focus, people, props, animals, time, failure reason).
  `WorldDirector.last_fail` says why a start was refused.
- **Validation before anything is announced**: required people must have
  spawned and the set piece must have found its place; otherwise the event is
  `abort()`ed: nothing remembered, no notice, no marker.
- **Where it is**: the notice ends with "(close by, 12 m)" or "(to the
  north-east, 40 m)", and an amber marker (`Hud.event_pos`, same drawing as the
  objective and waypoint markers, with the distance) sits on the event's focus
  (its key person or object) until you get within 7 m or talk to them.
- **Zones**: events may list `zones` (meadow, snow, lava, glow, village, from
  the baked zone map); ordinary ambient and funny events never start in the
  Ember Wastes unless they list it; `open_ground` asks for gentle ground in a
  ring round the spot (the hunt needs 18 m). Checked where you stand and where
  the event would be placed.
- **Nothing vanishes in view**: departing people, foes and animals are retired
  by the director only once they're far (45 m), or out of view and past 14 m,
  or after 3 minutes; live animals run off rather than disappear. The event
  node goes once you're away from it.
- **Settled stays settled**: `resolved` outcomes (a mended fence, a hen that
  chose, a buckle returned) keep that event from starting again.
- **Debug and tests**: `WorldDirector.start(id, at)` starts any event on
  demand, `report()` describes it; `tests/integration/world_events_physical_test.gd`
  drives each rebuilt event through its choices.

## 3. The four events the player hit, rebuilt

| Event | Now |
|---|---|
| **The broken fence** | A real post-and-rail fence (three bays) with the middle post snapped and leaning and two rails down in the grass, solid posts. The farmers stand either side of the gap facing each other, arguing (Taunt / talking). "Inspect the broken fence" shows the damage (hoofprints, rotten wood: they're both right). **Mend it**: you and both farmers hammer at it for a few seconds (Interact animations, hammer sounds), the broken fence is replaced by a whole one with paler new wood, they cheer and share a pipe; the fence is saved (`flags.mended_fences`) and rebuilt on every load. **Pay** (6 coins): the money is taken, Ruddock pockets it, the fence stays broken. **Stay out of it**: they keep shouting. Only meadow or village ground, open and fairly level. |
| **The hunt** | A real deer and two hunters. The deer runs from whichever hunter (or you) is nearest, in bursts, and stops to watch once 40 m clear; the hunters track it at a jog and, inside 24 m with a clear line, draw and loose (sound, flight time, a hit chance that falls off with range). Ends when: an arrow fells it (the carcass stays, the hunters walk to it, and tell you so if you ask); you kill it (they share venison); it gets 70 m clear (escaped); or 110 s pass (lost the trail). Nobody chases a dead deer. Meadow or Glow Hollow, on open ground only. |
| **Thief!** | Bertram now has a stall. The silver buckle is an item (`silver_buckle`): in the young woman's pocket (guilty) or lying under his own stall from the start (innocent), with a glint. "Turn out your pockets" makes her do it; if she has it, it drops at her feet. You pick it up (into your bag), and hand it back to Bertram (coins for catching her, an apology to her if it was under his stall), or keep it (that counts as stealing). Paying for it doesn't pretend it was found. |
| **Whose hen?** | The hen is there, pecking. "Let the hen choose": you pick her up ("Pick up the hen"), she stays in your arms as you walk, you set her down ("Set the hen down") between Tull and Ames; after a moment she walks to whichever is nearer (a coin toss if it's close), and **that** decides it: the winner cheers, ownership is remembered (`flags.hen_owner`), she follows her owner home. Paying Tull sends her walking to Ames. Never deleted or doubled. |

## 4. Townsfolk at home, and Miravelle's house

- **Going home**: a townsperson walks the streets to their own door, the door
  swings open, they walk in to a spot inside (spread out by their id), and the
  door shuts behind them. They stay there, visible, all night: walk in and
  they're home. After dawn they open the door, walk out and go on with the day.
  Houses with no room behind the door keep the old behaviour (out of sight at
  the door). Door sounds only within 18 m.
- **Far away**: people beyond the town's simulation range are frozen (as
  before, for phones); when they come back into range they are now **placed
  where their day has them** (home in their room at night, out again by day)
  instead of resuming a stale walk.
- **Mira Vale's cottage** (the user's "Miravelle"): modelled in Blender
  (`game/tools/blender/mira_cottage.py`; editable source
  `tools/blender_source/mira_cottage.blend`): a 6.4 x 5 m half-timbered
  cottage on a stone plinth, oak frame with braces, clay-tile gable roof with
  open rafters and tie beams inside, stone chimney and hearth, four windows
  with frames, mullions, glass and open shutters, a flower box, her sign and a
  lantern by the door. 1,884 triangles, 173 KB; the game gives each material
  slot its shared photo material, so it adds no textures. In the game: solid
  walls with a real doorway, a plank door on a hinge (open/close from inside
  or out), the floor registered so she and you stand on it, stone steps if the
  ground falls away, and a furnished room: her bed, a chest, table and chairs,
  a rug, her workbench with lanterns, a shelf, a log fire in the hearth with
  its light, and her chair by the fire.
- **Her evening**: from the stall she walks round the end of her counter, to
  her door, lets herself in, shuts it, and sits in her chair by the fire.
  In the morning she lets herself out the same way. She is never teleported
  because you come near; if she was out of range she's simply where her day
  has her. Relationship, story flags and saves are untouched (an old save
  that had her "hidden" at the door finds her by the fire).

## 4b. The other towns' people (second batch)

Brickton was the only town with townsfolk who lived anywhere. Now
(`data/townsfolk.json`, placed by `scripts/townsfolk.gd` from each town's own
layout):

- **Hanakawa** (12): five shopkeepers behind their counters (sake, tea,
  kimono cloth, fish, noodles), two pairs of neighbours talking in the main
  street and the square, two people walking the street, a watchman at the
  bridge. The six residents each have a house: at night they walk to it by
  the street, cross street and back lane (the town's own approach paths, not
  through the houses), go in, and are just inside when you look in; out again
  in the morning.
- **Kwaeso** (12): five stall keepers (weaver, potter, drum maker, spice
  seller, smith), Nana Osei the chief and Elder Ama, Esi and Kofi, Adwoa the
  healer, Kwabena the hunter and Efua the storyteller walking the ring path.
  Each of the seven lives in the round house with their name; at night they
  walk out along the path, in through the doorway, and sit by the fire pit.
- **Lantern Bay** (3): Bram and Wren and Old Tam, fishers, mending nets at
  racks beside their own cottages. Two **fishers' cottages** (the same
  Blender cottage as Mira's, furnished for fishers: nets on the wall, rods,
  a salt-fish barrel, floats), whose doors they open and shut; fish crates, a
  barrel, an upturned boat on trestles, and **shore lanterns** lit at dusk
  (the bay's name). All placed on free, dry, level shore ground found at
  start-up (the same spots every time).
- Fix found on the way: a townsperson's home door must be within 80 m of
  where they live (a keep wanderer would have walked to Brickton at night),
  and Brickton's tavern and church are only for people who live near them.
- People far from you are still not simulated; when you come back into range
  they are where their day has them.
- Test: `tests/integration/townsfolk_test.gd` (CI step): every town has its
  people, nobody stands inside a wall or counter, shopkeepers are in their
  shops, the cottages stand apart on dry land, at night every resident of
  each town is home and visible, in the morning they're out, doors shut
  behind them, and no home door is far from its owner.
- Not done: Swanmere and Valcourt are still empty; no new street props in
  Hanakawa or Kwaeso (they already had theirs); Lantern Bay's fishers don't
  go out in boats.

## 5. Visual foundation

- **Material response (PC)**: every photo material now also uses the texture
  set's packed AO/roughness map (`arm.jpg`, already downloaded but unused), so
  stone, timber, tiles and cobbles pick up real surface roughness and crevice
  shading. Phones skip it (one sampler fewer on triplanar materials).
- **Brickton variety**: houses no longer share one stone, one plaster and one
  roof: by style and a hash of where each stands, footings are ashlar or
  brick, walls plaster, limewash or red brick, roofs clay, slate or thatch.
- **Textures researched with Firecrawl** (Poly Haven catalogue via its
  provider; licence page checked: CC0, no attribution required): roof_slates_02,
  thatch_roof_angled, medieval_wall_01, medieval_blocks_03, castle_wall_slates,
  wood_planks, dark_wooden_planks, wood_planks_grey, white_plaster_rough_01,
  cobblestone_floor_08, grassy_cobblestone, medieval_red_brick (all 1k, ~12 MB),
  added to `tools/asset_manifest.json`. **They are not downloaded yet**: this
  workspace can't reach Poly Haven, and the fetch-assets workflow (the
  project's legitimate download route, which commits them to the `assets`
  branch) runs when the manifest change reaches `main`. Until then every new
  material falls back to the textures already installed (`tex_mat_any`), so
  nothing breaks and nothing is missing; the variety switches on by itself.
- Licences: everything used is Poly Haven CC0 (credit lines in the Firecrawl
  results; recorded in this report and the manifest).

## 6. Performance

- No new per-frame work for people far away; townsfolk at home are ordinary
  idle villagers (simulated only in range, as before). Door tweens only when
  someone goes in or out.
- The hunt does one ray cast per shot (every 2.5-4 s), not per frame.
- Mira's cottage: 1,884 triangles in one mesh, 9 surfaces sharing the town's
  cached materials; its furniture uses the existing builders.
- ARM maps on PC only.

## 7. Tests

New: `tests/integration/world_events_physical_test.gd` (in CI): zones, a
refused event leaves no notice/marker/memory, the fence (exists, broken,
inspect, paying leaves it broken, mended in front of you, saved, not again),
two hunts (ends on its own; carcass stays; you kill it, they share; nobody
chases a dead deer), the buckle both ways, the hen carried, set down, walking
to her owner, remembered, a call for help with its marker and direction, and
save/load keeping the mended fence, the hen's owner and the settled quarrel.
Updated: `routine_test` (in through the door, still there, door opened and
shut, out again in the morning; old behaviour where there's no room),
`living_world_test` (Mira walks home, lets herself in, sits by the fire,
visible, door shut; you can walk in and see her; event people walk off rather
than vanish).

Results are in the PR description (run here with Godot 4.5.1 headless).

## 8. Not done (honest list)

- The other dialogue-driven events (13) and partly physical ones (10) are
  catalogued but not rebuilt; see the catalogue's status column.
- No navigation mesh: townsfolk still walk the street graph and slide along
  walls when close; far away they don't collide (as before).
- Interiors are furnished only for Brickton's houses and Mira's cottage.
- The 12 new textures arrive with the next fetch-assets run on `main`; the
  screenshots here show the fallback textures.
- Directive items not attempted in this pass: Blender rebuilds of other
  buildings, terrain/vegetation work, LODs beyond what exists, a full lighting
  review. These were judged second to the living-world bugs.
- Nothing was tested on a phone.

## Swanmere and Valcourt: refurnished, retextured, staffed

- **Furniture modelled in Blender** (`game/tools/blender/castle_furniture.py` → `game/assets/furniture/*.glb`,
  source `tools/blender_source/castle_furniture.blend`): a carved four-poster with canopy, curtains and
  bolster; a turned high-back chair with a velvet seat and panel; a moulded trestle table with a runner;
  a two-hoop wrought-iron chandelier. Same sizes as the old box furniture, so sitting and lying are unchanged.
  `Furniture.grand` switches to them while a castle furnishes; other towns keep their own furniture.
- **Textures**: Swanmere's walls are coursed ashlar (`medieval_blocks_03`, `castle_wall_slates`) instead of
  cliff rock, slate roofs (`roof_slates_02`), parquet floors (`herringbone_parquet`), dark oak timber.
  Valcourt: fine cream render (`white_plaster_rough_01`), pale ashlar dressings, slate mansards,
  `marble_01` floors, velvet (`velour_velvet`) quilts and cushions. Sets not installed yet fall back to the
  nearest installed one (`Structures.tex_mat_any`) until the fetch-assets workflow runs on main.
- **People** (`data/townsfolk.json` "swanmere" / "valcourt", `Townsfolk._castle`): gate guards, and staff at
  work in their rooms (steward, cook, chaplain, armourer, quartermaster, maid; butler, musician, librarian,
  gardener, footman, herald, cook, maid), placed off the doorway lines. Tested in `townsfolk_test.gd`.
