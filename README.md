![NAMAROTH](docs/brand/banner.jpg)

# NAMAROTH

*The First Oath of the Old World.* Say it NAM-uh-roth.

Five Wardens swore one oath, and bound it in a seal of five stones round a single light. They grew proud; the oath
broke, and the land broke with it. NAMAROTH is a realistic open-world fantasy adventure for PC and phone (landscape),
made with Godot 4.5.

(The game was called Openworld until December 2026. The repository, the Android package id and the save folder keep
the old name so links, updates and saves go on working.)

## Play the latest build

1. Open the **Actions** tab on GitHub and tap the newest green **Build game** run.
2. Scroll to **Artifacts**:
   - **NAMAROTH-Android-APK**: download, unzip, and open `NAMAROTH.apk` on your phone. Allow "install unknown apps" if asked.
   - **NAMAROTH-Windows**: download, unzip, and run `NAMAROTH.exe`.

A new build is not pushed to your phone automatically: install each new APK the same way.
It replaces the old version in place, Openworld included, and keeps your saves.

## The island

| Zone | Where | What's there |
|---|---|---|
| Hub Meadow | centre (spawn) | grass, wildflowers, oaks, a loop trail; fireflies at night |
| Frost Peaks | north | snowy pines, a mountain pass, falling snow, aurora at night |
| Ember Wastes | east | black basalt, lava rivers, rising embers, smoky haze |
| Glow Hollow | south | giant glowing mushrooms, crystals, blue grass that shines at night |
| Brickton | west | a market town (every house can be entered; your own white-stone house by the south gardens; the Church of the Mended Isle further south): main street, market square with stalls and a well, inn, town hall bell tower, north and south residential streets, craft quarter, guarded east gate; 40+ townsfolk who visit the church in the morning, gather at the tavern in the evening and go home at night |

A full day lasts 16 real minutes (`game/data/game_config.json`). The clock is top-left.

## Controls

| | PC | Phone |
|---|---|---|
| Move | Arrow keys (Ctrl to walk) | Left joystick (push a little to walk) |
| Look | Mouse (click to lock, Esc to free) | Drag on the right side |
| Sprint | W (or Shift) | Runner (bottom right corner): on / off |
| Jump | Space | Up arrow |
| Light attack | A, left click or F | Sword (the big button) |
| Heavy attack | X or middle mouse | Broad blade, left of the sword |
| Slide (sprinting downhill) | C, or Q while sprinting downhill | Dodge button while sprinting downhill |
| Climb a rock face | Push into rock too steep to walk; arrows climb up, down and sideways; Space leaps up; Q or C lets go | Push the stick into the rock; LEAP and LET GO buttons |
| Dive (in deep water) | Q or C | DIVE button |
| Swim up (under water) | Space | UP button |
| Dodge roll | Q | Tumbling figure, above the sword |
| Block (defend) | Hold D | Hold the shield |
| Drink potion | H | Red flask under pause (the number is how many you carry) |
| Talk / use | E | Tap the prompt |
| Get on / off a horse | E next to the horse | Tap the prompt |
| Gallop (on a horse) | W (or Shift) | GALLOP button |
| Dialogue choices | 1, 2, 3 or click | Tap |
| Journal (quests, people, discoveries, lore, notes, inventory, map) | J | Book button (top right) |
| World map (search, filters, waypoint) | M; wheel or +/- zoom, drag or arrows pan, Home centres on you, Enter sets the waypoint | Book button > Map; pinch to zoom, drag to pan |
| Draw the shotgun / sling it on your back | G | Shotgun button (right edge; lit while drawn) |
| Shoot the shotgun (the pump racks the next shell) | S (draws it if slung); hold right mouse to aim | Gun drawn: the big button fires (auto-aim at the crosshair) |
| Load shells, one at a time (firing stops loading) | R (or fire when empty) | LOAD button (while drawn) |
| Whistle for your horse | T | Horse button (right edge) |
| Open / close a door | E at the door | Tap the prompt |
| Fight in the Pit (light, heavy, kick, block, dodge) | A, X, S or K, hold D, Q | LIGHT, HEAVY, KICK, BLOCK, DODGE: the same places as your sword, heavy, jump, shield and dodge |
| Sleep until morning (your house) | E at your bed | Tap the prompt |
| Store / take materials (your house) | E at the living-room chests | Tap the prompt |

Phone buttons follow what you are doing (on foot, riding, swimming, climbing, in a boat, in the Pit's ring), and only
the ones you can see answer. Settings > Controls shows each with its meaning. Design: `design/ux/controls.md`.

## What there is to do

- **Sword combos** (`data/game_config.json` "moves"/"tree"): light and heavy attacks chain into different moves: L-L-H is a heavy overhead finisher, L-H-L a spinning slash, H-H a breaking smash. Sprint into an attack for a running lunge, attack in the air with heavy for a leaping overhead, attack out of a roll for a back-step slash, get surrounded and a light attack becomes a spin, and any attack at a staggered foe is a finisher. Quick blades (cutlass, falchion, Gloomfang) thrust and chain faster; longswords sweep and hit their finishers harder. Sparks, blade trails, impact shake and a heavier whoosh for heavy cuts; a raised guard rings and throws blue sparks. A heavy blow staggers you too.
- **Climbing**: push into a rock face too steep to walk on and you grab it: climb up, down and sideways, round onto the next face, leap up with jump, and pull yourself up over any ledge you reach. It costs stamina (the bar under your health); hold still on a face that isn't sheer to get a little back, and on the ground it refills. Run out and your grip gives after a moment. Only the island's rock can be climbed, not walls or ice. Tuning: `data/game_config.json` "climb".
- **Sliding**: walking up a steep hillside never slides you back any more; steep snow (and the Ember Wastes' cinders) still slide you if you stop or head down them; crouch (or roll) while sprinting downhill to slide anywhere steep. Steer with the stick, jump out of it, bowl monsters over (once each), and mind the trees.
- **Swimming and diving**: deep water floats you. Breaststroke, front crawl at a sprint, tread water to get your breath back. Dive with the roll button and swim where you look. Swim stamina and breath bars; out of breath, the water takes health a little at a time. Push against a pier, a bank or a boat to climb out. Your swords stay sheathed in deep water. Townsfolk never walk into deep water, and swim to shore if they end up in it.
- **Vermilion Lake**: Lantern Bay before the keep now opens into the lotus shallows, Willow Lagoon (Willow Isle and its pavilion, the Willow Bridge) and the Deep Water, with the Moon Bridge over the narrows, reeds, lilies and lotus, fish that dart from swimmers, skiffs at a jetty anyone may take, morning mist, and water that dims at night and roughens in the rain. Somewhere under the Deep Water lies the drowned hall of the Lantern Grotto; nothing marks it on the map.
- **A living world** (`data/world_events.json`, the World Director): over 80 things that happen without you: pickpockets, tavern brawls, a runaway cart, loose hens, weddings, a sentence read in the square, a lutenist, beggars (some genuine), children playing at swords who know your name, ambushes and duels on the roads, fake guards, a lost noble to escort, wandering storytellers and physicians, monsters fighting, falling stars, a ghostly procession, whispering lights, a sinking boat, a fishing contest, storms, a ghost ship, the Blood Moon, the Sky Shadow, the Forgotten Village, the Wandering Knight and the Black Stag. One at a time, never during a conversation, a boss fight or the siege. Some lead on to others (a rescued fisher's story -> a wreck -> a letter -> a strongbox). The island remembers: what you do changes how people greet you, what they call you, and who comes looking for you. **Settings > Gameplay > Event frequency** (Low, Normal, High, Chaotic) and toggles for rare and legendary, combat, and ambient events.
- **Mira Vale**, the blonde lantern-maker with the red-tied braid, at her stall on Lantern Bay's shore (just west of Old Pell's pier, below the Vermilion Keep); search "Mira" on the map: fetch her lantern head from Heron Rock (by boat), bring her things she likes, take her to the Lantern Festival, and ask her under the fireworks. Her page in the journal shows how fond she is.
- **The drinking contest** explains itself the first time, labels how drunk you are, shows your mug filling and the regular's count, lights the safe window green, wobbles and blurs the room as the mugs go down, and spills when you tap at the wrong moment. Its requirement is shown when you're not a regular yet.

- **Main story, The Shattered Island** (after the Elder's first quest): six chapters across all five regions, ending in the Ancient Sanctuary against the Ancient Guardian.
- **10 side quests and 5 special quests** from townsfolk and travellers, or found in the world (an old map, a hole in the ground, a singing crystal).
- **Monster contracts** from Captain Harlan, Brann the hunter and the board in the market square. New ones keep coming; pay grows with your level.
- **Horses**: a white, a black and a brown horse wait at the hitching rail beside the path, just ahead of where you start. Ride at a walk, trot or gallop (about three times running speed). They stay where you leave them, and the save remembers where.
- **Yellow "!"** floats over anyone (or anything, like the contract board or a found map) with a mission for you, and stays visible through buildings and from far away. A blue "?" means someone to report back to.
- **Exploring**: 22 named places (some hidden), 12 treasures (chests, buried caches that need their map, a locked cellar, guarded hoards), 6 shrines with different puzzles, 4 rare bosses with unique weapons, random world events (raids, a travelling merchant, rare creatures, eruptions, travellers in need).
- **Progress**: coins, experience and levels, Brickton reputation, weapons and armour (frost and fire resistance), blacksmith upgrades. Everything saves.
- **Outfits**: the explorer's field clothes, or a long white open-front coat with silver trim, dark shirt and trousers, a wide sash and high boots. Change in Journal > Inventory > Armour ("Wear"); it's saved.
- **Shotgun**: a six-shot pump-action shotgun. Each shell throws a spread of pellets (deadly up close, weak far away); the pump racks the next shell after every shot and spent hulls fly out; R loads shells one at a time. Buy shells from Tilly, Hale or Brann. Saves from the flintlock days get the shotgun and as many shells as they had shots.
- **Weather**: clear, cloudy, rain, storms with lightning and thunder, snow and fog, changing every few in-game hours (and saved). Rain falls as snow in the Frost Peaks and as ash in the Ember Wastes. Rain soaks the ground, roofs and grass and leaves puddles that dry afterwards; snow settles and melts. Roofs keep it off you, and indoors the rain sounds muffled.
- **Indoors**: sit on any chair, bench or pew, lie down on any bed (move to get up). Browse bookshelves to read the isle's books and take them home; search barrels, crates, jars and pots for small finds (they fill up again every morning); draw a mug of ale from the tavern kegs. Rooms are lit by warm lamps and window daylight so everyone is easy to see.
- **Quest offers**: Accept, Later (it stays on offer) or Deny (no more "!"; talk to them again or use "Reconsider and accept" in the journal).
- **Save slots**: every New Game is its own adventure in its own slot; Continue picks up the one you played last, Load Game lists them all (name, level, region, time played, when saved) and lets you rename or delete them. The game saves itself every 30 seconds, at quest steps, when you pause, sleep or quit, and writes each save crash-safely (a damaged save falls back to the previous one). Saves from before slots existed appear as "Adventure 1"; the old file is left as it was.
- **Opening**: while the world loads, the five stones of the game's mark come home, one for every fifth of the work done; then the light binds them and the name appears (any key, click or tap skips it; Reduced motion goes straight to the menu). Before a first adventure it also tells how the oath broke. **Credits** are on the title screen.
- **Menus**: a medieval look throughout (Cinzel and Alegreya fonts, gold-framed panels, a parchment journal with People, Discoveries, Lore and Notes pages, and a full-page map: towns and big landmarks always named, smaller places, shops and people appearing as you zoom so names never pile up, a search for any place, shop or person, filters, and a waypoint you can follow in the world). Settings > Graphics has a Preset (Auto, Low, Medium, High, Custom: Auto picks by the device) that applies straight away. Settings has Display, Graphics, Audio, Gameplay, Controls and Accessibility pages (text size, reduced motion) with Apply, Cancel and Reset.

Design notes: `design/gdd/chapter-one.md`, `design/gdd/living-world.md`. Content is generated from `tools/content/*.py` into `game/data/` (world events: `tools/content/build_world_events.py`).

## How it's built

- `game/`: the Godot project. `data/` holds the baked island (`tools/bake_world.gd` regenerates it) and tunable values.
- Ground is drawn by the GPU from the baked height map, with less detail far away.
- Grass travels with the player, so phones only draw what is close.
- Ponds, brooks and waterfalls are planned from the real terrain (`tools/world_generation/plan_water.py`); you can wade into them, and Frost Peaks' tarns are walkable ice. Physics is Jolt. Terrain3D and the offline heightmap pipeline are in `docs/environment-pipeline.md` (try the test zone: `godot --path game -- --test-zone`).
- Phones render at a lower resolution that rises or falls to keep the frame rate steady.
- `tools/fetch_vendor.py` + `tools/asset_manifest.json`: the **Fetch assets** workflow downloads the CC0 assets and stores them on the `assets` branch; builds copy them in.
- Combat animations for the explorer are authored on his skeleton by `tools/bake_anims.gd` (swings, guard, block, hit, death, talking); monsters animate procedurally with per-species attack moves (`data/creatures.json`).
- People are assembled from CC0 kits on one skeleton (`scripts/explorer_body.gd`): Quaternius modular outfits dyed per person (`shaders/spatial_char_kit.gdshader`), the base body's head reshaped six ways, six skin tones, hairstyles, brows and beards; the white coat and aprons are skinned cloth made in code. Sources and licences: `game/assets/character/ASSETS.md`.
- The shotgun is modelled in code (`ExplorerBody._shotgun_mesh`); a two-bone IK puts the stock at the shoulder and the left hand on the pump. Gun sounds: `tools/audio/synth_expansion.py`.
- Creatures are built by `tools/creatures/*.py` (signed-distance modelling: soft primitives, rounded boxes, glossy eyes) into skinned `.glb` files.
- The Living World's sounds (sliding, swimming, the heavy whoosh, hens, gulls, the Sky Shadow's wings...) are synthesized by `tools/audio/synth_living_world.py`; its new moves (combos, the surfing crouch, the front crawl, a wave, a kiss) are authored on the explorer's skeleton by `tools/bake_anims.gd`.
- The name, logo, icons, loading art and sound mark: `design/art/namaroth-identity.md` (rendered in Blender by `tools/brand/`; the sound by `tools/audio/synth_namaroth.py`).
- `.github/workflows/build.yml`: runs the world, combat, Living World and full-playthrough tests and builds Windows and Android on every push.
- `.claude/`, `CLAUDE.md`, `project.yaml`: the [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) template (MIT, see `LICENSE-claude-code-game-studios`).
- `.claude/skills/` also holds the Godot skills from [GodotPrompter](https://github.com/jame581/godotprompter) (MIT, see `LICENSE-godotprompter`).

## Credits (all CC0)

- Explorer body and animations: Quaternius (Universal Base Characters, Universal Animation Library), via the Quaternius_IK_Rigged pack by jamesonBradfield.
- Clothes, hairstyles, brows and beards: Quaternius (Modular Character Outfits - Fantasy, Universal Base Characters) [Standard releases]. See `game/assets/character/ASSETS.md`.
- Textures, rocks and plants: Poly Haven (see `tools/asset_manifest.json`).
- The same list, with the engine's and fonts' licences, is in the game: title screen > Credits (`GameMenu.CREDITS`).
