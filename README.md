![NAMAROTH](docs/brand/banner.jpg)

# NAMAROTH

*The First Oath of the Old World.* Say it NAM-uh-roth.

Five Wardens swore one oath, and bound it in a seal of five stones round a single light. They grew proud; the oath
broke, and the land broke with it. NAMAROTH is a realistic open-world fantasy adventure for PC and phone (landscape),
made with Godot 4.5.

(The game was called Openworld until December 2026. The repository, the Android package id and the save folder keep
the old name so links, updates and saves go on working.)

**Contents:** [Play](#play-the-latest-build) · [At a glance](#at-a-glance) · [The world](#the-world) ·
[People](#people-and-daily-life) · [Controls](#controls) · [Getting around](#getting-around) ·
[Combat](#combat) · [Story and quests](#story-and-quests) · [Things to do](#things-to-do) ·
[A living world](#a-living-world) · [Progress and gear](#progress-money-and-gear) ·
[Wildlife](#wildlife-monsters-and-bosses) · [Menus and settings](#menus-settings-and-saving) ·
[How it's built](#how-its-built) · [Known limits](#known-limits) · [Update history](#update-history) ·
[Credits](#credits)

## Play the latest build

**Direct download:** open the [latest release](https://github.com/Cediborn/Openworld/releases/latest).

- **Android:** tap `NAMAROTH.apk` and open it. Allow "install unknown apps" if asked.
- **Windows:** download `NAMAROTH-Windows.zip`, unzip it and run `NAMAROTH.exe`. It starts on Vulkan and falls back to
  Direct3D 12, then OpenGL. `NAMAROTH.console.exe` shows error text if something goes wrong.

The release is replaced by every successful build (each push to `main`, or one started by hand); its notes say which
commit it was built from. The same
files are also under **Actions** > the newest green **Build game** run > **Artifacts**.

A new build is not pushed to your device automatically: install each new APK the same way. It replaces the old version
in place, Openworld included, and keeps your saves.

## At a glance

| | |
|---|---|
| World | 2 km across: the original island (five zones) inside a ring of outer lands |
| Named places to discover | 42 |
| Major buildings and sites | Brickton, the Church of the Mended Isle, the Vermilion Keep, Swanmere Castle, Valcourt Palace, Hanakawa, Kwaeso, Kesargarh, Whitecrest Castle, Tsukimi, Jharna, the first Kwaeso, your own house |
| Your hero | name, man or woman, five home realms, four classes (Knight, Duelist, Hunter, Brawler), each with twelve skills and at least two techniques |
| Gear | swords, sabres, maces, spears, staffs, fists, a bow and a shotgun; armour for head, chest, hands and legs in three sets; five levels for everything you wear or carry |
| Quests | the opening quest, a six-chapter main story, the First Oath as far as its first guardian (Hollow Farm, the Old Barrow, the Empty Watch, the Stone Hart), a church storyline, the siege of the keep, side and special quests, repeatable contracts |
| People | 96 townsfolk, garrison and travellers, plus 45 residents and staff in the newer towns and castles, and the Holloways and Elara at the farm |
| World events | 92, plus random world events and road encounters |
| Activities | horse racing, a fight club, sparring, fishing, boating, festival games, a drinking contest, treasure, shrines |
| Platforms | Windows and Android (landscape) |

## The world

A full day lasts 16 real minutes (`game/data/game_config.json`). The clock is top-left. Nights are moonlit, dawn and
dusk pass through a blue hour, and the aurora shows at night.

### The island

| Zone | Where | What's there |
|---|---|---|
| Hub Meadow | centre (spawn) | one continuous waving meadow, wildflowers, oaks, a loop trail, the old mill; fireflies at night |
| Frost Peaks | north | snowy pines, a mountain pass, falling snow, frozen tarns you can walk on, aurora |
| Ember Wastes | east | black basalt, lava rivers, rising embers, smoky haze, dead quiver trees |
| Glow Hollow | south | giant fungi with root-flared trunks, several caps, glowing gold gills and hanging spore threads, crystals, periwinkle, blue grass and water that shine at night |
| Brickton | west | the market town |
| Hollow Farm and Brickton Wood | west of Brickton | a working farm, a wood with deer and wolves, the wolves' den, Elara's cottage and the Old Barrow |

### The outer lands

Passes cut through the old mountain wall from the east, south and west trail ends (and a fourth, south-west, to
Hanakawa) lead into rolling meadow with oaks, pines, rocks and flowers, a ring road, and an outer wall of mountains.
Valcourt Palace (west), Hanakawa (south-west), Kwaeso (south-east), Kesargarh (east) and Whitecrest Castle and its
racing track (north-west) stand out there. Between Valcourt and Whitecrest an avenue of small stones leads from the
road to **the Hart's Ring**, nine carved stones round the sleeping guardian of the west, and north of Valcourt lies
**the Last Muster**, the rotting camp of the old king's guard.

**Beside Hanakawa** a hill of rice terraces and tea rises in seven steps to the foot of the mountain, with benches under a
cherry tree on top (`scripts/terraces.gd`).

**Round Kesargarh** the green gives way to a desert: gravel and red sand, dunes, table mountains of layered sandstone, a
river bed that has been dry for nine years, thorn trees, date palms, and marker stones along the ring road for when the
sand covers it. The air is dusty, and it does not rain there (`scripts/desert.gd`; made by
`tools/world_generation/desert.py` from `game/data/desert.json`; the trees by `game/tools/blender/desert_trees.py`).

**Round Kwaeso** lies dry golden grass on red earth, with baobabs, thorn trees and termite hills as high as a man. A slow
brown river, the Old Mother, comes out of the mountains over a fall, runs along the edge of the savanna and ends in a lake
of palms. You can swim in it, or wade it at one ford, where a footpath leads from the ring road into the **forest**:
silk-cotton trees with roots like walls, ferns and broad leaves under them, and level ground in the middle where an old
town stood. The village and the line of the ring road are where they always were (`scripts/savanna.gd`; made by
`tools/world_generation/savanna.py` from `game/data/savanna.json`; the trees by `game/tools/blender/south_trees.py`, the
termite hills by `game/tools/make_termite_hills.gd`). The desert and the savanna share one picture of what their ground is
made of, `data/dry_ground.png`: after `desert.py` run `savanna.py` too.

**The first Kwaeso** lies in that forest, long left to it: the stool house, red clay under a thatched roof, between the
roots of a silk-cotton tree as old as the world, carved panels in its walls and eleven stools in a ring inside; broken
earth walls with ferns on them all round; and golden webs in the boughs. One low bough is broad enough to walk on
(`game/tools/blender/old_town.py`, `old_tree.py`, `game/scripts/old_town.gd`; its earth, straw and wood are drawn by
`tools/materials/kwaeso_earth.py`; the golden thread is `game/scripts/golden_thread.gd`).

**The Bearer** walks its round through that desert, 825 m, without ever lying down: an elephant of red sandstone, 22 m to
the point of the little palace on its back. Every foot is set down on the ground and stays there until it is lifted; the
steps, the porch and the palace can be stood on while it walks (`scripts/bearer.gd`; the elephant is made by
`tools/creatures/bearer/bearer.py`, the palace by `game/tools/blender/howdah.py`). **You climb it as it goes:** take hold of
one of its four chains, on foot or out of the saddle, go up hand over hand to the steps, and on through the porch, the room
and the stairs to the terrace. There are two seats. Sit on the king's, under the gold dome, and it shakes you off; sit on the
driver's, a bit of carpet on its head, and it stops and kneels. (`Player.grab_rope`; `tools/ride_shot.gd` takes pictures.)

**The bazaar of Kesargarh** is one street from an old arch in the desert to the fort's main gate: twenty stalls under dyed
cloth (brass, spices, cloth, carpets, fruit, flowers, clay), eight red houses with shops below and hanging balconies
above, and lamps on ropes over it that are lit at night (`game/tools/blender/bazaar.py`). Eighteen people sell, haggle, talk and
walk there by day and sleep behind the shops at night, in tunics, turbans, wide skirts and veils of their own
(`tools/creatures/refmodel/costumes/kesar.py`, `Wardrobe`). Chandu
sells fruit, bread and tea, Rukmini draughts and spices. The fort itself is as it was, and has people in it now: guards at
its gate, a court, a small girl by the fountain, and a king on his throne.

**The Weighing Court** lies behind the fort's rear gate: cloisters on two sides, a pair of brass scales as high as a house
that move, eight fire baskets, and at the end the **treasury**, cut into a table mountain, with steps along its walls
(`game/tools/blender/weighing_court.py`, `game/scripts/weighing_court.gd`). Some two hundred and fifty people stand on
those steps, all of them gold, each with a small paper tag, until you say who pays for them. **Zeenat's foundry**, across the street from the fort, has a
furnace, a casting pit, a great bell and a cannon (`foundry.py`). Anybody can be turned to gold, from the feet up, and back
(`game/scripts/gilded.gd`, `shaders/spatial_gold.gdshader`); the camels are sculpted by `tools/creatures/camel.py`.

**Jharna**, north-east of Kesargarh, a way off the ring road, is a town of flat-roofed houses round a great stepped well
that went dry in one night. The well is 38 m across and 22 m deep: ten ledges joined by pairs of small flights on three
sides, five storeys of pillared galleries with stairs behind them on the fourth, a hall of pillars and two arcades on
the rim. You can walk all of it, and most of the houses and roofs. Violet light glows in the cracks at the bottom. Nobody
lives there (`game/tools/blender/jharna.py`; the hole is dug by `tools/world_generation/desert.py`).

**The camp by the dry river**, between the ring road and the fort: a fire, an awning, two tents and logs to sit on
(`game/tools/blender/camp.py`, `game/scripts/camp.gd`). It is there once the twins have brought you to it; see
[Who comes along](#who-comes-along).

**Jagat Soneri** is the royal treasurer of Kesargarh. He is made from the owner's three
sheets: the man in his brocade coat, and the same man turned to gold, in armour with fire in its cracks
(`Cast.SONERI`, `Cast.SONERI_GOLD`; `tools/creatures/refmodel/costumes/soneri.py`, `soneri_gold.py`).

**Osei and Asare**, twin hunters from Kwaeso, and **a barefoot boy** in a dark blue coat are the others you meet in act 3.
**A man in a black coat** (`Cast.MAN`), with the same eyes as the boy, is ready for act 4 and not in the world yet.
Osei wears locs, beads and a long gun on his back; Asare a patchwork cloth, a cord of teeth and no shoes. The boy stands
1.2 m high with a child's bigger head (`Cast.OSEI`, `Cast.ASARE`, `Cast.BOY`; `costumes/osei.py`, `asare.py`, `vaelith.py`). From the well at Jharna on Osei has
two furrows down over his right eye, and the eye is white and blind (`Cast` "blind"; `spatial_char_eye.gdshader`), and until he goes the boy has the hole of Osei's bullet in his forehead (both painted by
`tools/creatures/refmodel/heads/scar.py`).

**Behind Hanakawa** (the country there is called the Eastern Isles) a path leaves the ring road into a bamboo forest and
climbs, in long bends, through the outer mountains. No map shows it. Over the saddle lies **Tsukimi's valley**: a still,
dark lake with two islands of golden willows, bamboo and red pines under the snow, wooded slopes and crags, and white
mountains beyond. On its shore stands what is left of the village: houses burnt to the posts with snow on their beams,
one that burnt from one end only, a storehouse without a roof, one new house in pale wood and fresh straw, and the house
with the hearth, where a fire burns in the floor and the windows are lit at night. You can go into all of them. Jetties,
split wood, reed fences, six stone saints by the road. A long stair climbs from a stone gate through the bamboo to a
temple under the crag. The valley has a winter of its own whatever the weather is elsewhere: a pale sky, a few flakes in
the air, steam on the lake at dawn. After dark lights burn at the ends of the willows' strands, and paper lanterns float
on the water, one for every house. (Nobody lives there yet: act 2 is being built.)

Mountains, on the island and on the horizon, have gullies, rock layers and relief. Nobody walks off the edge of the map
any more, however high they climb.

Lands blend into each other over a wide, noise-broken band (ground textures, trees, rocks and plants all thin out by how
much of each land is there), and the grass changes on the way: it dries and scorches brown towards the Ember Wastes
before it gives out, and pales with frost towards the snow (`shaders/grass_common.gdshaderinc`, shared by the blades
and the ground under them).

### Water

- **Vermilion Lake**: Lantern Bay before the keep opens into the lotus shallows, Willow Lagoon (Willow Isle and its
  pavilion, the Willow Bridge) and the Deep Water, with the Moon Bridge over the narrows, willows, reeds, lilies and
  lotus, fish that dart from swimmers, skiffs at a jetty anyone may take, morning mist, and water that dims at night and
  roughens in the rain.
- **Three islands** in the bay: Heron Rock (the rare fishing spot), Smugglers' Islet (an abandoned shack and a hidden
  cache) and the Lantern Grotto (a shrine and a red glass lantern).
- **Ponds, brooks and falls**: Meadow Pond, the Millpond, Glimmer Pool, Glow Hollow Pool, three Frost Peaks tarns,
  Hanakawa's two ponds, the Meadow Brook, Mill Brook, Hana River and the Old Mother with its lake, and three waterfalls.
- **Tsukimi's lake**, 68 m up in the south-western mountains, calm as a mirror.
- A secret: somewhere under the Deep Water lies a drowned hall. Nothing marks it on the map.

### Buildings and towns

Every building listed here can be walked into, and upper floors are open.

- **Brickton**: 41 timber-framed houses with clay tile, slate and thatch roofs, main street, market square with stalls
  and a well, the Brickton Arms inn and tavern, town hall with a bell tower, Tilly's shop, Bram's smithy, workshops, two
  residential streets, a craft quarter and a guarded east gate. Sixteen two-storey buildings have a stair up the back to
  bedrooms, guest rooms, an archive or stores.
- **Your house**: white stone with a garden courtyard. Sleep until morning or evening (it heals and saves), and store
  materials and trophies in the living-room chests.
- **Church of the Mended Isle**: built stone by stone, with traceried stained glass, a rose window, a carved portal,
  buttresses, spires and belfries, a ribbed vault, tiled floor, nave, pews, altar, side rooms, library and churchyard.
- **The Vermilion Keep**: an East Asian temple fortress on three stone terraces above Lantern Bay: a double-eaved main
  hall, gatehouse and pier, corner towers, training yard, pavilion, maples and pines. Inside: the shrine (offer incense
  to heal), the library, the kitchen, the Pit, and your own quarters (unlocked by the siege).
- **Swanmere Castle**: a moated French chateau north of the Sanctuary: Great Hall, Kitchen, Chapel, Armory, Stores,
  Guardroom and Guest Chambers, tower stairs, an upper ring of four rooms, gate guards and staff. You can swim the moat.
- **Valcourt Palace**: Grand Foyer with a double stair, Ballroom, Library, Conservatory, Dining Room, Audience Chamber,
  Kitchen, Servants' Hall, five upper rooms, a fountain forecourt, gardens, a gazebo, guards and staff.
- **Hanakawa**: an Edo-style town: a plank bridge over the Hana River into a sandy square, a broad main street with
  poles and wires running at the snowy mountains, 16 shops, 24 houses, 4 storehouses, 2 fire watchtowers with bells, and
  Kasumi Keep on its hill.
- **Kwaeso**: a palm-forest village: a round timber hall with a courtyard pool, eight pergola stalls, seven thatched
  round houses with fire pits, and 150 palms.
- **Kesargarh**: a red sandstone palace-fort: domed bastions, two gatehouses, a charbagh garden with pool and channels,
  the white-domed Rang Mahal (throne hall, bedchambers, dining room, library, music room, treasury), zenana, guest
  palace, kitchens, armoury and hall of audience.
- **Whitecrest Castle**: three crenellated rings up a hill, a twin-towered gatehouse, parterres, a keep with 12 rooms on
  three floors and roof towers, great hall, chapel, kitchen, barracks and servants' rooms.
- **The old mill** in Hub Meadow, hollow and enterable.

### Indoors

Sit on any chair, bench or pew; lie on a bed (move to get up; private beds are refused). Read books off the shelves
and take them home. Search barrels, crates, jars and pots for small finds (they refill every morning). Draw ale from
tavern kegs. Rooms are lit by warm lamps and window daylight.

### Weather

Clear, cloudy, rain, storms with lightning and thunder, snow and fog, changing every few in-game hours (and saved).
Rain falls as snow in the Frost Peaks and as ash in the Ember Wastes. Rain soaks the ground, roofs and grass and leaves
puddles that dry; snow settles and melts. Roofs keep it off you, and indoors it sounds muffled.

## People and daily life

- **Brickton** keeps a day: people stroll, some pray at the church in the morning, many gather at the tavern in the
  evening, and at night they walk home, open their door and are inside when you look. Shopkeepers, guards and quest
  people keep their posts.
- **Hanakawa** (12), **Kwaeso** (12) and **Lantern Bay** (3) have named residents, shopkeepers and fishers who live in
  real homes and go to them at night. **Swanmere** (8) and **Valcourt** (10) have guards and room staff.
- **The Vermilion Keep** has a garrison: guards, patrols, recruits drilling, a sparring pair, officers, nobles, a
  quartermaster, a bookie and a crowd for the Pit.
- **Looks**: everybody has a head made from photographs, with hair in strands, lashes, teeth and eyes of their own. They
  blink, look about, move their mouths while they talk, wince when they are hit and shut their eyes when they
  sleep (`scripts/face_life.gd`). When you come near they turn their heads to you, and while they talk with you their eyes stay
  on you; whoever stands by looks at the one who speaks. Nobody twists round to what is behind him. Forty-eight heads: the cast, the people of the owner's older sheets, and twenty-five more made by
  leaning one face towards another, with other skin and other hair, so that each country has faces of its own, and old
  people and children. Hair is dyed per person. Townsfolk wear clothes cut like the cast's and dyed in their own colours: shirt,
  vest and trousers, bodice and skirt, a long coat with a scarf, a surcoat over mail for guards, aprons for who wants one.
  `scripts/wardrobe.gd` chooses both from what the data says about somebody. Felt hats, caps, cook's hats, coifs and the watch's
  kettle helmets are modelled in Blender (`tools/blender/hats.py`). People at peace stand with their weight on one leg and
  their hands open, not in a fighter's crouch; a hand closes by itself round whatever is put in it.
- **The cast** have faces and clothes of their own, cut from their character sheets: Rowan, Elara, Aldric, Maelis Caldor,
  Lord Odran and his guard, the two at Valcourt's gate with them, and for act 2 Kaizen, Kage (whose white mask hangs at his belt
  or is on his face), Lord Hisato, his granddaughter Shiori and Isolde Fenn. The people of Hanakawa wear kimonos, each dyed in their own colours, with
  sashes, aprons and straw hats (`tools/creatures/refmodel/costumes/kimono.py`). When you talk to somebody the view goes to their face, moves to whoever speaks next, and
  everything else leaves the screen until you are done.
- **Elara travels with you** once the story has got that far. She walks at your side where there is room and in your
  footsteps where there isn't, rides behind you, and turns up again if you leave her far behind. In a fight she stays
  back and looks after you: *Nature's Mercy* (a green circle where wounds close and blighted beasts burn) when you are
  badly hurt, *Purification* (she takes blight out of a wound), and *Last Breath* (once in a while the blow that would
  kill you doesn't). She finds yarrow by the way and brews a draught from it when you rest, and says what she thinks of
  where you are. Stop and turn to her to talk, or to send her home. (`scripts/companion.gd`, `data/companion.json`)
- <a id="who-comes-along"></a>**Who comes along**: four people can travel with you by the end of act 3, two at a time (all four go to the well at Jharna: nobody can be left behind for that). The others wait at the
  camp by the dry river, each in their own place by the fire; you choose there, or ask one of them to come. (Before the camp is
  known, Elara goes home and Kaizen to the tea house.) By the fire you can also rest until morning, noon or evening.
  (`scripts/camp.gd`, `scripts/camp_panel.gd`)
  - **Kaizen** (`scripts/ronin.gd`): quick cuts, *Wind Blade*, and *Lightning Draw*, after which he is behind them.
  - **Osei** (`scripts/osei.gd`) stays back and shoots; now and then a shot of his own soul goes through everybody in its way.
  - **Asare** (`scripts/asare.gd`) turns into a black wolf when there is a fight: bites, leaps, a howl that makes foes flinch. He
    runs beside your horse.
- **Mira Vale**, the blonde lantern-maker with the red-tied braid, has a stall on Lantern Bay's shore (west of Old Pell's
  pier) and her own cottage. Fetch her lantern head from Heron Rock (by boat), give her things she likes, take her to the
  Lantern Festival and ask her out under the fireworks. There is a kiss, sunsets together that leave you Well Rested,
  visits to the keep, and it can break up. Her journal page shows how fond she is.

- **Walls are walls**: people walk round buildings, fences, stalls and furniture at any distance, not only close to
  you. When something solid stands across their way (a gatehouse across a patrol, a wall between two spots) they plan
  the way round it on a 1 m grid (`scripts/people_nav.gd`, once per waypoint, cached), and only wander to spots they
  can see and stand in. They walk up stairs and ramps and over bridges and decks instead of through them, and their
  feet are planted on the real surface at every distance.

- **Natures**: everyone has two traits (friendly, reserved, aggressive, curious, greedy, generous, cowardly, brave,
  suspicious, ambitious, lazy, hardworking; named people in `data/economy.json`, the rest picked from their id). They
  change what people do: friendly and curious folk greet you as you pass, suspicious ones step back ("Do I know
  you?"), greedy sellers charge about 15% more and pay less, generous ones the reverse, the lazy start their day later
  and work slower, the hardworking earlier and harder. When a bandit or a hunting monster comes near, the cowardly run
  home first (everyone else when it is close), the brave and the aggressive pick up a blade and stand with the guards,
  guards go for bandits within 30 m of their post, and merchants won't trade until it is safe.
- **Trades and days**: people have occupations (farmer, fisher, hunter, smith, miner, herbalist, weaver, merchant,
  baker, guard, priest). Their hours of work add to their town's goods (Gus's field makes grain, Bram turns iron into
  tools), farmers and fishers take the day's work to Brickton's market after hours, and a storm sends strollers home.
- **Making way**: someone standing in your path (a monk in the church aisle) steps to whichever side is clear when you
  walk into them.
- **Neighbours**: two people who meet stop, face each other and talk for a while, about what is dear in town and why,
  attacks on the roads, the weather, each other's trades and old debts; you see what they say over their heads when
  you are near.

On phones only the essential people are spawned in some places, to save memory.

## Controls

| | PC | Phone |
|---|---|---|
| Move | Arrow keys (Ctrl or Alt to walk) | Left stick (push a little to walk) |
| Look | Mouse (click to lock, Esc to free) | Drag on the right side |
| Sprint | W or Shift | Runner button: on / off |
| Jump | Space | Up arrow |
| Admin panel (test builds) | F1 or ` | DEV button, top left |
| Light attack | A, left click or F | Sword (the big button) |
| Heavy attack | X or middle mouse | Broad blade, left of the sword |
| Block | Hold D or right mouse | Hold the shield |
| Dodge roll | Q | Tumbling figure, above the sword |
| Slide (sprinting downhill) | C, or Q | Dodge button |
| Climb | Push into steep rock; arrows move; Space leaps; Q or C lets go | Push the stick into the rock; LEAP, LET GO |
| Dive / swim up | Q or C / Space | DIVE / UP |
| Drink potion or eat | H | Red flask under pause |
| Talk / use / doors | E | Tap the prompt |
| Get on or off a horse | E next to it | Tap the prompt |
| Gallop | W or Shift | GALLOP |
| Whistle for your horse | T | Horse button |
| Technique (once learned) | Z | Its own round button, left of the shield; the ring round it shows how long until you can use it again |
| Oath power (once woken) | O; I changes to the next one | Its own round button above the shield; the small one beside it changes the power |
| Bow and shotgun | G draws, changes and puts away | Bow or shotgun button |
| Shoot / aim | S / hold right mouse | Big button (auto-aims at the crosshair) |
| Bow | hold attack to draw, let go to loose | hold DRAW, let go |
| Load shells | R (or fire when empty) | LOAD |
| Dialogue choices | 1, 2, 3 or click | Tap |
| Journal | J | Book button |
| World map | M; wheel or +/- zoom, drag or arrows pan, Home centres, Enter sets a waypoint | Book > Map; pinch and drag |
| Pause | Esc or P | Pause button |
| In the Pit | A punch, X heavy, C, K or S kick, D guard, Q slip | LIGHT, HEAVY, KICK, BLOCK, DODGE |
| Green Valley test zone (PC) | start the game with `-- --test-zone` | |

A and D put the shotgun away first. Phone buttons change with what you are doing (on foot, shotgun drawn, the Pit,
riding, swimming, climbing, sitting, boats and contests, talking); only the ones on screen answer. Buttons dim when
there is nothing to do and pulse when you need them. Settings > Controls has a picture guide. Design:
`design/ux/controls.md`.

## Getting around

- **Walking and running**: walk, jog and sprint; your feet settle on slopes, steps and rocks.
- **Climbing**: push into rock too steep to walk and you grab it. Climb up, down and sideways, round onto the next face,
  leap, and pull up over ledges. It costs stamina; hold still on a face that isn't sheer to recover a little. Only the
  island's rock can be climbed, not walls or ice.
- **Sliding**: steep snow and the Ember Wastes' cinders slide you; crouch or roll while sprinting downhill to slide
  anywhere steep. Steer, jump out, bowl monsters over, and mind the trees. Walking uphill never slides you back.
- **Swimming and diving**: deep water floats you: breaststroke, front crawl at a sprint, tread water to rest. Dive and
  swim where you look. There are stamina and breath bars; out of breath, you lose health. Climb out on piers, banks or
  into boats. Swords stay sheathed in deep water.
- **Horses**: a white, a black and a brown horse wait at the hitching rail near the start. Walk, trot and gallop, with
  animated mounting and dismounting. Sharp bends slow you. A whistle brings your horse round buildings, cliffs and lava;
  horses caught in lava, deep water or a wall are led out. The save remembers where you left them.
- **Boats**: rent one from Old Pell at the pier, or take a skiff at the Vermilion Lake jetty. Row, pull hard, fish from
  it and step out at a shore.
- **Fast travel**: tap a place on the map you have already visited. Not while hunted, talking, fighting in the Pit, in a boat or
  during the siege. Time passes on the way and your horse comes along.

## Your hero

**New Game** asks who you are, with your hero standing beside the choices (drag to turn). Everything is in
`game/data/classes.json`; the code is `scripts/hero.gd` and `scripts/creation_screen.gd`.

- **Origin** (Western Crowns, Eastern Isles, Kesargarh, Kwaeso, Drowned Coast) sets your face, colours and a keepsake.
- **Class** sets the cut of your clothes, your weapons and what you are good at:

| Class | Starts with | Good at |
|---|---|---|
| Knight | sword and shield, flanged mace | a shield that stops 88% of a blow, extra health |
| Duelist | katana, twin sabres | a longer moment to parry, harder ripostes |
| Hunter | ash spear, extra shells | the longest reach, 25% more shotgun damage |
| Brawler | iron gauntlets, iron-shod staff | punches and kicks, foes reel 40% longer, 5% faster |

Any class can use any weapon; its own kinds hit 10% harder. Adventures from before this keep their old explorer.

## Combat

You have 100 health; it slowly returns after a few seconds without being hit. If you fall, you wake up in the meadow.
The sword only hurts where the blade's real path crosses a body. A dodge roll has a moment of invulnerability, and a
block takes most of a blow.

- **Parry:** raise your guard just before a blow lands (a fifth of a second for most, a third for Duelists). It does no
  harm, throws the attacker off balance, and for a moment your next attack is a **riposte**.
- **Weight:** every blow holds you and what you hit for an instant (hit-stop), longer for heavy ones, with sparks off
  steel, dust off hide, chips off stone and violet light off the corrupted.
- **Foes fight as a pack:** no more than two press in at once. The rest circle towards your back, spring away after a
  blow, and sometimes rush in only to pull out (a feint).

### Sword combos

L = light attack, H = heavy attack.

| Input | Move |
|---|---|
| L, L L, L L L | three light cuts |
| L L H | overhead finisher |
| L H | heavy sweep |
| L H L | spinning slash |
| H | heavy blow |
| H H | breaking smash |
| Sprint + L | running lunge |
| In the air + H | leaping overhead |
| L just after a roll | back-step slash |
| L with three foes close | spin |
| Any attack on a staggered foe | finisher |

There are sparks, blade trails, impact shake and heavier sounds for heavy cuts. Heavy moves stagger and push back, and
a heavy blow staggers you too.

### Weapon families

| Family | How it fights |
|---|---|
| Sword | the balanced set above |
| Katana | fast draw cuts, strong finishers |
| Twin blades | light and quick; every cut lands twice |
| Mace | slow; staggers and knocks back |
| Spear | thrusts and lunges from further away than anything can bite |
| Staff | wide sweeps that push foes back |
| Fists | jabs, crosses, hooks, uppercuts and kicks |

Settings: `styles` in `game/data/game_config.json`. The new weapons are built in `scripts/weapon_models.gd`.

### Skills and techniques

Every level after the first gives a point. Journal > **Skills** shows your class's three branches of four skills; each
opens the next, and *Start again* gives every point back. A **technique** is a move of its own, on its own button, with a
few seconds' wait between uses.

| Class | Branches | Techniques |
|---|---|---|
| Knight | The Wall, The Blade, The Oathkeeper | **Shield Bash** breaks any guard in front of you; **Earthsplitter** leaps and throws down everything where you land |
| Duelist | Quick Hands, The Drawn Moment, Wind | **Crescent** opens everything round you; **Flash Cut** takes you through them, unhurt, to the far side |
| Hunter | The Bow, The Spear, The Wild | **Power Shot** goes through everything in its way; **Snare Trap** holds the first thing to tread in it |
| Brawler | Fists, Iron Body, The Brawl | **Rising Fist** lifts whoever is in front; **Groundbreaker** hits the ground, and the ground hits everyone else |

A fourth branch, **The First Oath**, belongs to every class and sleeps until the story wakes it. Its powers have a button
of their own. Two of them are taught to you by the story and cost no point:

| Oath power | What it does |
|---|---|
| Oathguard | a dome of gold round you and whoever is near: it stops blows and arrows, keeps foes out, and breaks whatever is holding you |
| Binding Law | a ring runs out along the ground and holds what it reaches |
| Edict of the First King | a field you stand in: foes inside it are slower and weaker, and your wounds close |

Act 2 adds a fifth branch, **Honour**. The first two are taught by the story:

| Power of Honour | What it does |
|---|---|
| Phantom Step | six metres in a breath, through whoever stands in the way; no blow finds you meanwhile, and your next one hits half as hard again. With *True Trace* your foes go for what you left behind |
| Perfect Counter | said as the blow comes down: theirs doesn't land, and yours does |
| Heaven's Judgement | lightning on everybody you have marked (by stepping through them, answering their blow, or three blows of your own) |

Act 3 adds a sixth, **Pride**. Again the first two are given to you by the story:

| Power of Pride | What it does |
|---|---|
| Golden Touch | your left hand is gold for a while, and whatever you strike turns brittle: no guard holds, no armour helps, and blows bite half as deep again. *Interest* makes it last longer |
| Avarice | every foe you beat pays you: your wounds close, your blows grow heavier, and it lasts longer |
| King's Dominion | your fist on the ground, and a ring of gold that throws down whoever it reaches and leaves them brittle |

A power you have just learned is on the button at once; hold the button (I on a keyboard) to change it.

All of it is in `game/data/skills.json` (`scripts/skills.gd`, `skills_page.gd`; the moves run in `scripts/player.gd`, the
powers in `scripts/oath_powers.gd`).

**Blight in a wound**: a bite from a blighted beast won't close by itself for a while, and your health bar turns violet.
Elara can take it out.

### Weapons

**The hero's sword** is modelled in Blender (`tools/blender/sword.py`, `assets/weapons/`): a polished steel blade with
ground edges and a fuller filled with crimson enamel, a gilt guard curving towards the blade with garnets, a crimson
leather grip bound in gilt wire, a faceted wheel pommel with garnets, and a crimson scabbard with gilt fittings. When a
weapon glows (Frostbite, Cinder Edge...), only the inlay and the stones light up, never the steel. Guards and bandits
carry a plain arming sword from the same kit. Each weapon in `data/items.json` names its model, rarity (common to
legendary) and where it comes from, and the journal shows both, ready for unique swords later.

| Weapon | Damage | Trait | How you get it |
|---|---|---|---|
| Explorer's Sword | ×1.0 | balanced | from the start |
| Bay Cutlass | ×1.3 | very quick, short | forge |
| Hunter's Falchion | ×1.45 | quick | Brann's blade |
| Heartforged Sword | ×1.6 | heals you on each cut | the three heart-stones |
| Crownsguard Sword | ×1.7 | long; a quarter harder on anything the Breach has touched | the Oathless, or forged from crown steel |
| Keep Longsword | ×1.75 | slow, long, staggers | forge (keep reputation 25) |
| Frostbite | ×1.9 | chills and slows | rare boss Rimeclaw |
| Gloomfang | ×1.9 | quick, heals | rare boss Gloomhorn |
| Cinder Edge | ×1.95 | sets foes burning | rare boss Cinderhulk |
| Kingsblade of Caldor | ×2.15 | long, staggers | the royal chamber |
| Dawnbreaker | ×2.6 | long, staggers, burns | the Ancient Guardian |

Quick blades thrust and chain faster; long blades sweep and hit their finishers harder.

### Armour

Four places to wear it: head, chest, hands and legs. You see every piece on your hero, and it looks better kept with
each level. A full set gives something more:

| Set | How you get it | All four pieces |
|---|---|---|
| Brickton Watch | Bram's forge | a raised guard lets a third less through |
| Wolf Hunter | made from pelts and hides | beasts notice you from half as far, arrows hit a fifth harder |
| Crownsguard | forged from the Oathless's crown steel (the gauntlets come with *The Empty Watch*) | no blow knocks you off balance |

Single coats and cloaks go on the chest: Expedition Furs (cold), Ashwalker Mantle (fire and lava), Hunter's Leathers,
Chitin Vest (light, faster), Pilgrim's Cloak, Caldor Royal Plate and the Warden's Mantle. Gear wears with use and works
worse when worn. Sets: `game/data/armour.json`, modelled in `tools/blender/armour.py`.

### Bow

Hold to draw, let go to loose. A tap is a weak, slow shot; a full draw flies flat. Arrows are real: they drop with
distance, stay where they hit and can be picked up again. A bow is quiet, so only what you hit minds. Hunters start
with one; Bram makes them for everyone else. Shops sell arrows.

### Shotgun

A six-shot pump-action. Each shell throws eight pellets (deadly close, weak far), the pump racks the next, spent hulls
fly out and shells load one at a time. Gunfire startles animals and alerts monsters. Buy shells from Tilly, Hale or
Brann. Old flintlock saves are converted.

### Healing

Healing Draught (45), Glowcap Elixir (90), Vigour Tonic (80), stew, grilled fish, dumplings, skewers, cakes, bread,
fruit, tea and juice. Inns and camp fires let you rest until morning or night.

## Story and quests

- **The First Oath, act 1** (new main story): you start at your own gate, with the lane to **Hollow Farm** in front of you.
  *The Last Quiet Day* walks you there: **Maren Holloway** has chores for an old farmhand, then sends you to **Elara** for
  salve, then home to bed. Wolves are being driven out of Brickton Wood, and that night they break in: a broken fence,
  missing goats, trampled wheat, a trail into the trees. A knock at your door in the morning begins *The Empty Pen*: you
  find the den, meet Elara there, and decide whether the pack dies or is given back its wood. In *Under the Hill* you open the **Old
  Barrow**: shades, a floor that bursts in turns, five stones to wake in the right order, and the Barrow Warden. The
  choice lasts: who lives in the wood afterwards, what happens to the wheat, what people say to you, and a hidden score.
  With the seal cracked, three more follow. *The Empty Watch*: armour with nobody in it stands guard by the western roads
  at night, and Bram has a gauntlet that closes by itself. *Where It Comes Up* (side): two places in the western meadows
  have gone black, each with a crystal heart that feeds on its beasts; break it and the grass comes back while you watch.
  *The Stone Hart*: the first guardian lies in its ring with a shard hammered into its head. You don't kill it: you break
  what is hurting it, and pull out the shard with your own hands. What was in the lock is gone, and the shard has a
  maker's mark.
- **Act 1, the second half: The Law** (six quests; `scripts/act_one.gd`, words and numbers in `data/act_one.json`).
  *The Mark*: Bram knows whose mark it is, and a stranger called **Aldric** knows what the one on your arm is. On the
  Hart's Ring he teaches you the first word of the oath, Oathguard, by throwing light at you. *The King's Falconer*: a
  child crossed out in the church's register, and a falcon with bells that leads you up the hill to the Old Mews and to
  **Maelis Caldor**. *Word from the Crown*: at night she reads out the names of the forty men of the Last Muster, and
  you keep them off her while she reads. *The House of Valcourt*: three ways to leave **Lord Odran** with fewer people
  behind him, one is enough: take the book of oaths from his study at night, past three men with lanterns; stop the
  tax wagon; or get his captain, **Thessaly Marr**, to say what she has been counting. *The Iron Crown*: dusk, at his front gate.
  *Who Wears It*: you say who has the crown of the west: Maelis (ask her, or don't), Lord Odran bound by the Law, or
  nobody, and four towns at one table. It shows afterwards: the banners, who is in the Audience Chamber, what shops ask
  and pay, how safe the roads are and who patrols them, and what neighbours say to each other.
- **Act 2: Honour** (six quests in the Eastern Isles; `scripts/act_two.gd`, words and numbers in `data/act_two.json`, design in
  `design/narrative/act-2-honour.md`). *No Such Person*: Captain Rhen has nineteen letters that came back from Hanakawa, where nobody
  has ever heard of the people they are for; and there is a woman with a broom who smells thyme. *The Man in the Straw Hat*:
  a ronin stands outside each house the night before. You wait for him at dusk, and it is a duel nobody dies of; then his own
  shadow stands up behind him, says good evening, and takes a name. **Kaizen** comes with you. *The Road Off the Map*: a guard
  on a road to nowhere, monkeys with something wrong with them, a pass, and **Tsukimi**, the village that was taken off the map;
  four nests of crow-men have the four pieces of a board with a name on it. *First and Last*: two stone lions with one rule, one at a time,
  face to face. *Nightfall*: midnight on the square, and **Kage**, who is only as solid as the lanterns are lit; then One Thousand
  Shadows without the moon; then his whole name. *One Line*: you say whose name goes in the clan's book. It shows afterwards: who has the
  keep, who carries water at Tsukimi, what Hanakawa's shops ask, how safe the eastern roads are, and whether there are
  forty-eight lanterns on the lake.
- **Act 3: Pride** (six quests in the desert of Kesargarh; `scripts/act_three.gd`, words and numbers in `data/act_three.json`, design
  in `design/narrative/act-3-pride.md`). *Eleven Silver*: a caravan of gold on the road, with a tag on every camel, and behind you two brothers
  with a gun who think you did it. *Don't Mention the King*: a court that bows to a statue, tea with the treasurer who sees
  what everything is worth, and a sparrow in a furnace. *The Barefoot Boy*: footprints in dead sand, a town round a dry well,
  and somebody very small on the last step. *The Driver's Seat*: you climb the Bearer while it walks and find the right seat;
  then Soneri sends his men, each half gold. *The Auction*: noon in the Weighing Court, guests from everywhere (who comes from the west
  and the isles depends on what you chose), and Jagat Soneri in his gold. *Who Pays?*: nobody, he, or you. It shows afterwards: what the
  bazaar asks, how safe the desert is, who stands by the scales, who digs at the bottom of the well, and what your left hand is made of.
  The story stops there for now.

- **The Island's Heart**: Elder Tobin's first request, the three heart-stones.
- **The Shattered Island** (main story): *A Strange Silence*, *The Frozen Expedition*, *Beneath the Ashes*, *The Glowing
  Heart*, *The Five Fragments* and *The Awakening*, ending in the Ancient Sanctuary against the Ancient Guardian.
- **The church**: *The Ancient Scriptures* (main), *The Missing Relic*, *The Pilgrim's Journey*, *Shadows over the
  Church*.
- **Chapter two, The Siege of Vermilion Keep**: investigate the tracks, brace the gate, carry arrows to the archers,
  light the braziers, then hold the gate through the night, fall back when the wall is breached and bring down the
  Gatebreaker. It earns you quarters in the keep.
- **Side quests**: The Lost Merchant, The Blacksmith's Request, A Hunter's Challenge, The Missing Caravan, The
  Herbalist's Collection, The Forgotten Explorer, Trouble at the Gates, The Hidden Treasure, A Strange Crystal, The
  Golem's Secret.
- **Special quests**: The Night of the Beasts, The Last Journal, The Queen Beneath, The Forgotten Kingdom, The Stranger
  at Midnight.
- **Contracts** (repeatable, from Captain Harlan, Brann or the market board): Golem Breaker, Beetle Cull, Rare Prey:
  Ironhide Boar, Clear the Wolf Den, Track the Alpha Troll, Protect Hale's Wagon, Vent Patrol. Pay grows with your level.

A yellow **!** marks anyone or anything with a mission, visible through walls and up to 150 m off; a blue **?** means
report back. The mission marker carries the name of the person to see and how far off they are. Lost someone? Journal >
People > *Show me the way* leads you to anyone you have met. Offers can be **Accepted**, left for **Later**, or **Denied** (take them up again by talking to the giver or in the
journal).

## Things to do

### Exploring

- **37 named places**, some hidden.
- **12 treasures**: chests, buried caches that need their map, a locked cellar and a guarded chamber.
- **6 shrines**, each a different puzzle: Rising Sun (order), Stillness (alignment), Forge (guardian), Light
  (components), Memory (switches), the Hidden Shrine of the Path (route).
- **Shrines, ruins and caves are modelled in Blender** (`tools/blender/ancient_sites.py`, `assets/sites/ancient/`), each
  for its place: the Rising Sun is a stepped limestone platform under a horseshoe of fluted columns, a ring beam, a
  shallow dome and a gilt sun disc; Stillness is massive granite under a steep snow-laden slab roof with a drift at its
  back; the Forge stands among basalt hexagon columns with glowing seams in the floor; Light is a ring of curving ribs
  meeting in a crown, with glow-moss; Memory is a ring of weathered columns, two snapped, their drums in the grass;
  the Hidden Shrine is a sealed carved portal half swallowed by an earth mound. The Frostbound Ruins are a fortification
  of coursed masonry with a gate, a collapsed round tower and fallen merlons; the Golem Forge a basalt hall with its
  chimney broken off; the Ashen Hand hold a collapsed temple. Blocks are chamfered and chipped, tops broken, up-facing
  stone gathers moss, snow or ash. The three caves (the Glacier Vault, the frost cave and the Grotto) are rock
  outcrops with strata, a natural mouth, a winding tunnel and a chamber with a real floor, stalactites and
  stalagmites, ice or glowing crystals and a dark pool, dim past the mouth. Each comes in when you are near and is
  dropped when you are far; puzzles, chests, tablets and quest steps are where they were.
- **Things to pick up** (`scripts/pickups.gd`, `data/pickups.json`, modelled in `tools/blender/pickups.py`): stones,
  fallen branches, mushrooms, yarrow and wildflowers in the meadows, glowcaps in Glow Hollow (and moonbells, only after
  dusk), frost shards in the snow, ember shards in the Wastes. Always the same thing in the same spot, never on roads,
  in water or in town; the hero stoops to take it, and the spot grows back after two days. Yarrow and mushrooms sell
  to the town's stores.
- **Five ancient fragments**, one in each land, for the main story.
- **Books** with the island's lore, keys, maps, coins and Warden sigils.

### Whitecrest Downs horse racing

Read the board, ride into the gate and race two laps of an oval below Whitecrest Castle against 2 to 6 rivals. Rivals
differ in speed, bend grip, starting and finishing form, change lanes and overtake, and never rubber-band. Anything can
happen: a surge, a stumble, a refusal, a barge, a goat on the track, a rider waving to the crowd. Positions, laps and
times show on screen; the top three win a purse.

### The Pit (fight club)

Sign up with Master Gao and fight unarmed: jab, cross, hook, uppercut, front kick, roundhouse, guard and slip. Fighters
use stamina, counter, block, punish misses and can be knocked down; a referee calls each bout. You cannot die in the
ring.

- **The ladder**: Rook the Dockhand, Corporal Varo, Mei Lin the Swift, Haldor the Ox, Old Brannoc, then the champion
  Iron Lotus. Kessa Vane is a rival who improves each time you beat her.
- Bet on yourself, grudge rematches, a three-bout tournament, and exhibition bouts you can bet on.
- Rewards: coins, Pit reputation, the Pit Fighter's Garb, Iron Knuckles, the Champion's Belt and the Tournament Laurel.

### Sparring

Blunted-blade bouts in the training yard with Corporal Wenn, Drill Sergeant Mak and Captain Rhen, unlocked by keep
reputation.

### Fishing

Cast from a shore, pier, river or boat, strike when it bites, then keep the line's tension in the green.

| Fish | Where | When | Rarity |
|---|---|---|---|
| Bay Perch | shore, deep | day, evening | common |
| Silver Bream | shore, deep | day, evening, night | common |
| Mudfish | shore | evening, night | common |
| Brook Trout | rivers | day, evening, night | common |
| Lantern Carp | shore, deep, Heron Rock | evening, night | uncommon |
| Striped Bass | deep, Heron Rock | day, evening | uncommon |
| Night Eel | shore, deep, rivers | night | uncommon |
| Vermilion Koi | deep, Heron Rock | day | rare |
| Moon Trout | deep, Heron Rock, rivers | night | rare |
| Old Whiskers | Heron Rock | evening, night | legendary |

A fine rod bites sooner, forgives more and finds rarer fish; bait helps. Sell to the castle kitchen (best price), the
quartermaster, the boatman or merchants.

### The Lantern Festival

Every fourth day, 16:00 to midnight, the keep's outer court fills with red lanterns, food stalls, dancers, a drummer
and fireworks over the bay. Play **archery** (five arrows), **arm-wrestling** (three opponents) and the **lantern hunt**
(five floating lanterns) for festival tokens, and trade them for a paper lantern, Vigour Tonic, the Golden Koi Charm or
the Red Silk Sash. Pit bets pay triple.

### The tavern

Corwin sells food and drink, tells rumours (which can mark hidden places) and runs a drinking contest: drink only while
the marker is steady, as the room wobbles and blurs, and outlast the regulars.

### Hunting

Hunt deer, boar and wolves for meat, hides and materials.

## A living world

The World Director runs **92 events** that happen without you, one at a time, never during a conversation, boss fight or
the siege. Notices say where each one is and an amber marker leads you there. Some lead on to others, and several change
the world for good (a fence mended in front of you, a hen that chooses its owner, a buckle you return or keep).

<details>
<summary>All the named events (spoilers)</summary>

- **Street life**: Pickpocket!, Tavern brawl, Street performer, An old soldier, Thief!, Children playing at swords, Guard
  inspection, A street preacher, Injured traveller, The runaway horse, A travelling storyteller, A travelling physician,
  The hunt, Timber!, Message in a bottle, Storm coming, Wreckage on the shore, Runaway cart, A wedding procession, The
  sentence, A lost noble, The broken footbridge, A merchant with odd wares, An abandoned camp, On the move, Boat
  sinking!, The old wreck, The fishing contest, A missing fisher, A trader's boat, Otters at play, The beacon's gone
  dark, A celebration on the shore, A wounded soldier.
- **Funny**: Escaped chickens, Two merchants arguing, Goat on the stall, Whose chicken?, Dog with a shoe, A guard asleep,
  A wizard's bargain, Your number one fan, A stubborn donkey, A legendary steed?, Commander?, Arm-wrestling challenge,
  The broken fence, Fish thief!, Thieving gull, A singer up high, A song about you.
- **Fights**: Caravan ambush, A wandering swordsman, A toll on the road, A friendly stranger, Monsters fighting, Wanted:
  Red Arlo, Mercenaries recruiting, A rival, A merchant hires a guard, Hostage!, A matter of honour, After the battle,
  Night raid, Bounty hunters.
- **Supernatural**: Falling stars, A ghostly procession, Whispering trees, Something huge, The waking altar, A haunted
  camp, A moonfox, A spirit follows, Singing on the water, The empty boat, Enormous footprints.
- **Legendary**: The Black Stag, The Wandering Knight, The Blood Moon, The Sky Shadow, The Forgotten Village, The Ghost
  Ship.

Full conditions and choices: `docs/world-event-catalogue.md`.
</details>

- **Other random events**: monster raids, wolves at the crossroads, a travelling merchant, rare creatures, eruptions of
  crystals and lava, calls for help.
- **On the road**: sword-armed bandits who yield and drop their purse, keep patrols, and a carter attacked by wolves.
- **Out beyond the towns** (`scripts/travellers.gd`, `data/travellers.json`): the merchants the economy sends out walk
  the roads for real while you are near where they have got to (sometimes with hired swords), and carry on as numbers
  when you leave. Pilgrims walk to the church, messengers run between towns, keep patrols walk the roads near the keep,
  Brickton and Swanmere, hunters and herb-gatherers work the open country, travellers camp by the road with a fire and
  a tent, and adventurers head for the ruins. Each only where it fits (roads, meadows; nobody ordinary in the lava),
  fewer where it is dangerous, at night or on a phone, a few at a time, gone again once you have left them behind.
- **Bandit factions** (`data/factions.json`): **the Red Wolves** rob the roads; they ask for your purse first (pay
  the toll and they let you go), fight in pairs, run when hurt and set on merchants, worse near their camps. **The
  Ashen Hand**, deserters in an old ruin in the south, keep watch until you come close, then come at you together from
  every side and fight to the end while their Warden stands. Each faction has its own look, armour, fighting style,
  leaders and loot. Their camps (Wolf's Den in the west, East Ridge, the Ashen Ruin) are lived in as you come near: a
  fire, tents, men walking their rounds. They won't follow you far from camp; cleared, a camp stays empty for three
  days. Merchants passing a camp far from you can be robbed too (you hear about it), and guards on the road and in
  town go for bandits.
- **The dead** (`scripts/corpses.gd`): people and animals killed stay where they fell, people after their death
  animation, tilted to the slope, over a dark stain that spreads (blood is restrained: a short spurt as the blow
  lands). Search a body for what it carried. Later flies gather, then only bones are left, then nothing (a few minutes
  each; at most 8 bodies, 5 on phones, the oldest and furthest going first). Wolves, hyenas and dogs smell remains
  within 45 m, come in, feed and go, and back off when you walk up; a merchant killed on the road means his load
  never arrives and both towns grow dearer.
- **The island remembers**: what you do changes greetings and gives you titles (the Duelist, Friend of the Fishers, the
  Beast-slayer, the Good Neighbour, the Tavern Champion, the Light-Fingered, Knight-breaker), can bring thank-you gifts,
  and can send bounty hunters.

**Events fit their place** (`WorldDirector.context_at`): every spot is read for what is around it (the zones within 25 m,
water, a road, farmland, a town, ruins, shrines, caves, camps, people about, danger, night), and each event lists what it
needs and can't have (`requires` / `forbids` in `data/world_events.json`). Farmers argue over a fence only by fields and
never where the ground is turning to ash, a footbridge breaks only where a road crosses water, bay events need water,
town scenes need people, and nothing ordinary happens in or at the edge of the Ember Wastes. Related events rest
together (`family`): after bandits attack a merchant on the road, the director's ambushes and hostage scenes wait ten
minutes.

**Settings > Gameplay** sets event frequency (Low, Normal, High, Chaotic) and switches rare and legendary, combat, and
ambient events on or off.

## Progress, money and gear

**The economy** (`scripts/economy.gd`, `data/economy.json`): Brickton, the keep, Lantern Bay, Hanakawa, Kwaeso,
Swanmere and Valcourt each keep stocks of grain, fish, meat, iron, tools, herbs and cloth. Work adds to them, people
eat every day, and travelling merchants carry a load from where something is plentiful to where it is short, walking
the island's roads (`data/roads.json`, baked from the road map by `tools/world_generation/bake_roads.py`). Shop prices
follow the stock of their town (scarce goods up to 1.8 times dearer, plentiful ones down to 0.7), a shop sells nothing
whose goods have run out until supplies arrive, selling to a shop adds to its town's stock, and attacks on a town's
roads make it dearer for a few days. Sellers tell you what is dear and why. Saved with your game.

- Coins, experience and levels. Everything saves.
- **Shops**: merchants, Tilly, travelling traders (starsteel, rare crystal), the hunter, the tavern, the keep's
  quartermaster and kitchen, the boatman and the festival stalls; in Hanakawa Genta (noodles) and Kihei (tea and draughts), in the
  bazaar of Kesargarh Chandu (fruit, bread) and Rukmini (draughts, spices). Merchants also buy your materials. What you chose at the end of an
  act shows in what its country's shops ask.
- **Bram the blacksmith**: *Improve* takes anything you wear or carry up to level 5 (12% more damage a level for a
  weapon, 15% more of a blow stopped by armour) for coins and materials: iron and hides first, then crown steel, blight
  crystal, oath-gold and starsteel. *Forge* makes weapons, the bow and the armour sets. He also repairs.
- **Outfits**: field clothes, the long white open-front coat with silver trim, and the Pit Fighter's Garb. Change them in
  Journal > Inventory.
- **Reputation**:

| Group | Unlocks |
|---|---|
| Vermilion Keep | sparring (10, 25, 50); quartermaster 15% off and the Keep Longsword (25) |
| Brickton | the drinking contest (10), rumours of hidden places (25), 10% off (50) |
| Lantern Bay | the fine rod (10), free boats (25), better fish prices (50) |
| The Pit | grudge matches (20), the champion (35) |
| Hanakawa | 10% off in its shops (15) |
| Kesargarh | 10% off in its shops (15) |

## Wildlife, monsters and bosses

- **Animals**: deer, boar, wolves, goats, donkeys, dogs, hens, bulls, otters, gulls, cranes, peacocks, guineafowl,
  langurs, snow monkeys, hyenas, crocodiles, cobras and tigers, in the places you'd expect them. Animals walk, graze and
  run; birds peck; many flee, some threaten.
- **Birds** (`scripts/birds.gd`, modelled in `tools/blender/birds.py`, sounds from `tools/audio/synth_birds.py`):
  small flocks of songbirds settle on roofs, walls, trees or the ground around you by day in the green lands, hop and
  peck, take off as one with a flutter when you walk up or a fight starts, fly a bobbing line (bursts of beats, then
  a glide) and land again further on. An eagle with fingered wingtips soars in wide circles high over the mountains
  and high ground, its scream carrying down a minute or two apart (never at night). Carrion birds circle over remains.
  Birdsong (four kinds) comes from the trees around you every few seconds in the green, sparrows chatter in town.
- **The Western Crowns, once the barrow's seal has cracked** (`data/blight.json`, `data/oathless.json`):
  - **Blighted wolves and stags** and the **Thornback boar**, sculpted from reference sheets, with violet crystal growing
    out of them. They keep to the Weeping Field and Thornhollow; the ground's heart hardly feels a blow while they live,
    and sends waves along the ground to jump over. A healed place falls sick again after six days, until the Hart is free.
  - **The Oathless**: empty armour of the old king's guard. They raise their shields (a heavy blow or a bash beats them
    down), bash through a guard, and the visor flares before the blow you must not take. A captain leads them at the Last
    Muster; others stand by the roads alone from half past eight at night until five. Once you have Maelis's word they let you
    come near and give it to them.
  - **Lord Odran's soldiers** (`scripts/soldier.gd`) fight like the old guard, but they are people: hurt enough, they go down
    on their knees with the sword still in their hand, and if you leave them they get up and go home. Strike one then and he
    is dead, and it is counted.
- **Lord Odran Valcourt** (`scripts/iron_crown.gd`, `scripts/odran.gd`): his guard first, who don't give in while his
  *Royal Decree* rings in their ears; then the man himself. While the stone on his arm is lit little can hurt him. His
  *Binding Order* closes a ring round your feet: Oathguard breaks it, and his stone goes dark. Then he calls up those who did not
  live through their oath, and Maelis finds their names. Nobody has to die on those steps.
- **In the Eastern Isles** (act 2): snow monkeys with the blight in them on the pass above Hanakawa; **crow-men**
  (`scripts/crow_man.gd`, `crow_roosts.gd`) in four nests round Tsukimi, who drop on whoever comes near; and **Kaizen**, if you cross
  him, with an edge of wind that flies from his sword.
- **First and Last** (`scripts/stone_lion.gd`, `scripts/lion_gate.gd`), two stone lions before the temple. Keep their rule and First tests you
  fairly; strike the one who waits and they both come. Then Last breaks it himself, and First gets up and fights beside you.
- **Kage** (`scripts/kage.gd`, `scripts/nightfall.gd`): blows go through him like smoke until the four lanterns burn. He steps out of any
  dark place and goes round putting them out again; a blow stops his hand. Then he puts out the moon.
- **The Paid** (`scripts/paid.gd`), Soneri's men, one half of each of them gold. A blade does nothing to them until Golden Touch has made the
  gold brittle; then it cracks off, and he is a man in a red coat who wants to go home.
- **Jagat Soneri** (`scripts/midas.gd`, `scripts/midas_fight.gd`): his gold turns every blade. He reaches for whatever is loose, you too; stand behind one of
  the fire baskets and he pulls that onto himself instead, gets hot, and a piece of his armour cracks off. While he glows he can be
  hurt. He shuts you in a cage (Golden Touch, or four good blows), and later he buys the floor, a patch at a time. Nobody dies of it.
- **The Stone Hart**, the first guardian (`scripts/stone_hart.gd`, `scripts/hart_ring.gd`), nine metres to the tips of
  its antlers: it stamps, sweeps its antlers, kicks what stands behind it and charges. Get it to charge into one of the nine
  stones and it is stunned; break the crystals on its leg, shoulder and neck, and it kneels. Freed, it stays in its ring,
  the stones wake, and once a day a hand laid on it heals you.
- **Monsters**: ice troll and frost spirit (Frost Peaks), lava golem and fire salamander (Ember Wastes), mushroom beetle
  (Glow Hollow). Each has its own attacks with a wind-up you can read and sidestep.
- **Rare bosses**: Cinderhulk, Gloomhorn, Rimeclaw and the Hollow Sentinel, each with trophies or unique loot.
- **Quest bosses**: the Ancient Guardian, the Beetle Queen, Greymane, the Mutated Guardian, the Night Terror, the Frozen
  Sentinel and others in the story.

## Menus, settings and saving

- **Opening**: the five stones of the game's mark come home as the world loads, the light binds them and the name appears
  (any key or tap skips). Before a first adventure it tells how the oath broke. Credits are on the title screen.
- **Title**: Continue, New Game, Load Game, Settings, Credits, Quit, over the live island.
- **Pause**: where you are and the time, Journal, Inventory, Map, Save, Load, Settings, Save and Main Menu.
- **Journal**: Quests, People, Discoveries, Lore, Notes, Inventory (filters, sorting, a portrait of your explorer) and Map.
- **Map**: search for any place, shop or person, filters, zoom levels, a World button for the outer lands, fast travel
  and a waypoint you can follow.
- **HUD**: health, stamina and breath bars, quest tracker, mission and event markers, notifications, ammunition, saving mark.
- **Settings**:
  - Display: fullscreen, window size, VSync, brightness.
  - Graphics: preset (Auto, Low, Medium, High, Custom), quality, shadows, grass density, view distance, and on PC
    anti-aliasing and laptop mode.
  - Audio: master, music, sound effects, environment.
  - Gameplay: camera speed, full HUD, FPS, event frequency and event types.
  - Controls: picture guide. Accessibility: text size, reduced motion.
  - Help: *Copy report* puts a short, impersonal text about this device on the clipboard (memory, graphics, where loading
    stopped, how long each part took) to paste to whoever is helping you.
- **Sound and music**: biome ambience, footsteps by surface, creature calls, weather, water, combat, menu sounds, a calm
  exploration theme that turns to a battle loop.
- **Save slots**: each New Game has its own slot; rename or delete them. The game saves every 30 seconds, at quest steps,
  and when you pause, sleep or quit, and writes crash-safely (a damaged save falls back to the previous one).
  Whatever you are in the middle of (a talk, a scene of the story, a boat, a contest) ends when you load another save or start
  a new game, and nothing of it counts there.

**Performance**: phones render at a resolution that rises and falls to hold the frame rate. Laptop mode (and `--lite` /
`--full` launch flags) trades detail for speed. High adds bounce light and screen-space reflections. Heavy building
detail loads only near you; from afar you see the same building painted onto a few simple shapes. Plants, pebbles and the
modelled trees are drawn only round you, in batches put together again every few steps (`scripts/near_field.gd`); houses with
a hill between you and them are left out (`scripts/hills_between.gd`), and so are the rooms of a castle while you are
outside its walls, and the inside of a house whose door is shut. If a launch is cut off
while loading, the next one loads everything again; only a part that stops the game twice running is left out, and then
the title screen says which and offers *Load it all*.

## How it's built

| Path | What |
|---|---|
| `game/` | the Godot 4.5 project (`scripts/`, `shaders/`, `world/`, `assets/`, `addons/`) |
| `game/data/` | the baked world and all tunable values (JSON) |
| `game/tests/` | unit, integration and performance tests |
| `tools/content/` | scripts that write the quests, world and event data |
| `tools/creatures/` | animal and monster builders |
| `tools/audio/`, `tools/brand/` | synthesized sound, and the logo and loading art |
| `tools/dev/` | makes a bare Linux workspace ready to work on the game (`setup.sh`), and the scripts for tests and pictures there |
| `tools/world_generation/` | water planning and heightmaps |
| `design/`, `docs/` | design notes and technical docs |
| `production/qa/` | screenshots, reference pictures and reports |

**Run it locally** (Godot 4.5.1): fetch the `assets` branch and copy its `polyhaven` folder to `game/assets/vendor/`,
then `godot --headless --path game --import` and `godot --path game`.

**Test**: `godot --headless --path game -s res://tests/integration/<name>_test.gd` (or `tests/unit/`; add `-- --mobile` for phone
settings). Every test is listed in `tools/ci/tests.txt`. On every push to `main`, `.github/workflows/build.yml` runs them in
six groups side by side (`tools/ci/run_tests.sh <group>`), including a full playthrough of the quests, builds Windows and
Android at the same time, and publishes both only if everything passed: about 25 minutes. A test that fails is run once
more; one that only passes the second time shows up as a warning on the run. Phone memory must stay under 620 MB, PC under 740
(`pit_stability_test.gd`; raise it on purpose for a new realm, never past 800 on a phone),
and `phone_load_test.gd` counts what a phone is given to draw at nine places and has a limit for each.
`.github/workflows/phone-test.yml` (push a branch named `phone-test/...`, or start it by hand) installs the real Android
app on an emulator, cuts it off while it loads the farm, starts it again, checks that everything is there and walks it
round the world, Lord Odran's court included, with a picture and a memory reading at each stop; the results go to the
`phone-test-results` branch. The emulator can only run it on OpenGL, not the phone's Vulkan, and draws it through ANGLE
(`-gpu swangle_indirect`: with plain SwiftShader the pictures stay empty).

**Act 1's second half** is `scripts/act_one.gd` (who stands where at each step, and the scenes as coroutines that a death, a load or
walking off cuts short; what has happened is kept in story flags only, so a scene begins again when you come back),
with `roll_call.gd` (the forty: one light figure drawn thirty-nine times, `tools/bake_ranks.gd`), `valcourt_ways.gd`,
`iron_crown.gd`, `odran.gd`, `soldier.gd`, `old_mews.gd`, `falcon.gd` and `scene_camera.gd`. Its quests are
`tools/content/act1_law.py`; the story behind them is `design/narrative/act-1-the-law.md`.

**Light on a phone's memory.** What isn't near you is not loaded, or only as much of it as is needed:

- *Animals and horses* have a body only while you are near. A kind of animal comes off storage as you walk towards where it
  lives and is let go when you leave; where each one stands, and how hurt it is, stays (`Creature.embody`, `wildlife.gd`, `stable.gd`).
- *Walls, floors and trunks* stop you without a node for each: all the solid parts of a place are one body (`solid_parts.gd`).
- *Pictures*: on phones the bumps of walls, roofs and bark, the scanned rocks and plants and the carved stones are read at half
  size, straight from their files (`light_pictures.gd`). Colours stay as they are.
- *The horses' map* is a byte for every 4 m, and the way to you is worked out only when you whistle (`horse_nav.gd`). Where the land
  itself stops a horse comes from a file: run `tools/bake_horse_ground.gd` after changing the land or a floor.
- *People's movements* are packed: run `tools/pack_anims.gd` after `tools/bake_anims.gd`.
- *The title's pictures, the settings and the credits* are there only while they are open.

`tools/weigh.gd` lists every picture, model, sound and shape that is loaded, and what it weighs; `tools/mem_probe.gd` follows the
memory step by step while the world loads.

**Pipelines**

- **World**: `tools/bake_world.gd` bakes the terrain; re-bake the grass mask with `tools/bake_grass_clear.gd` after adding
  any floor. Water is planned from the terrain by `tools/world_generation/plan_water.py`. Physics is Jolt. Terrain3D and
  the heightmap pipeline are in `docs/environment-pipeline.md`.
- **Buildings**: one-off Blender models (`game/tools/blender/`: `swanmere.py`, `valcourt.py`, `church.py`, `red_fort.py`,
  `white_castle.py`, `jharna.py`, `bazaar.py`, `kwaeso_assets.py`, `mira_cottage.py`) and kits of parts laid over plain shapes (`house_kit.py`,
  `east_kit.py`, and `farm_kit.py`: barn, wagon, well, ricks and everything else that stands about a farm or a market).
  `bake_far.py` paints the cut stone of Valcourt, Swanmere and the church onto their distant versions.
- **Woods** (`trees.py`): three oaks and three spruces. Their leaves and needles are modelled one by one and rendered into
  bunches; the crowns are domes of those, each leaf darkened by the crown over it. Phones get a lighter version, and from
  85 m (phones) or 115 m (PC) every tree is one painted square with its own light (`scripts/trees.gd`, `vegetation.gd`).
  `east_trees.py` makes the Eastern ones the same way: red pines, clumps of bamboo, bare winter trees, and Tsukimi's
  willows. Snow lies on what faces up, more on some boughs than on others.
- **Tsukimi's valley** is described in `game/data/tsukimi.json`, in metres from the middle of its lake.
  `game/tools/bake_world.gd` carves the valley, the pass, the lake and the temple's hill into the mountains from it;
  `tools/world_generation/plant_tsukimi.py` then sets every tree, bush and rock by rules into `data/planted.json`. After
  either, run `game/tools/bake_horse_ground.gd` too. The trees of the outer lands are still thrown over the land as it was
  before (`data/before_tsukimi.bin`), so that none of them moved. `game/tools/blender/tsukimi_village.py` models the
  village and the temple on that land (houses, jetties, fences and everything that stands about are placed in the same
  file): every board and panel of plaster is one from the owner's own picture of a half-burnt wall, cut to size by
  `tsukimi_textures.py`, and `burn` says how black each end of a house is. It also writes what is solid, where the floors,
  lights and doors are (`data/sites/tsukimi.json`); a door gets a stepping stone and an unseen slope, since nobody here
  lifts their feet for a step. `scripts/tsukimi.gd` streams it in. After moving a house, plant the trees again.
- **Rocks and plants** are scanned models of up to 100,000 triangles each. `game/tools/make_scatter_models.gd` makes the
  light ones that are drawn, one for phones and one for PCs (`assets/vegetation/scatter/`); run it after changing the list in
  `data/vegetation.json`.
- **Carved stone** (`stonework.py`, `hart_ring.py`, `wild_places.py`, `crowns_places.py`): stones, doors, seals and signs
  are cut as solid shapes, then baked in Blender to light models with a normal map; the alpha of their colour marks the
  carving, so it can wake and glow (`shaders/spatial_rune_stone.gdshader`, `scripts/carved_stone.gd`).
- **Animals**: `tools/creatures/refmodel/` sculpts each one from reference pictures (`species.py` holds measurements,
  `build.py` builds); `tools/creatures/crowns/` makes the blighted beasts and the Stone Hart.
- **People**: one skeleton (`scripts/explorer_body.gd`); animations baked by `tools/bake_anims.gd`. See
  `game/assets/character/ASSETS.md`. Heads and clothes are cut from reference sheets
  (`tools/creatures/refmodel/heads/`, `costumes/`, described in `tools/creatures/refmodel/PEOPLE.md`). A face has about 11,000
  triangles and seven shapes to move; its strands, lashes and teeth are only drawn up close, and only the faces worn lately stay
  in memory (20 on a phone). `tools/portrait.gd` photographs anybody in the game's own light without loading the world.
- **Circles of light** (`tools/materials/oath_seals.py`) and the sounds of the second half of act 1
  (`tools/audio/synth_oath.py`) are drawn and synthesized. Pictures of its scenes: `tools/act_shot.gd`, `tools/oath_shot.gd`.
- **Data**: content is generated from `tools/content/*.py` into `game/data/`. Roads for travellers come from
  `tools/world_generation/bake_roads.py` (`data/roads.json`).
- **Sites, gear, birds and pickups**: `game/tools/blender/ancient_sites.py`, `sword.py`, `weapons.py`, `armour.py`,
  `birds.py`, `pickups.py`;
  bird sounds `tools/audio/synth_birds.py`. Screenshots: `tools/sword_shot.gd`, `tools/site_shot.gd`, `tools/view_shot.gd`,
  `tools/place_shot.gd` (any place in the finished world), `tools/ring_shot.gd`, `tools/kit_shot.gd`.
- **Assets**: `tools/asset_manifest.json` and the **Fetch assets** workflow store downloads on the `assets` branch.
- **AI tooling**: `.claude/`, `CLAUDE.md` and `project.yaml` are the
  [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) template; `.claude/skills/` also has
  [GodotPrompter](https://github.com/jame581/godotprompter).

## Known limits

- The admin panel is switched on in every build for now (`admin_panel` in `data/game_config.json`); switch it off before a public release.
  Its Story tab (`scripts/story_jump.gd`) puts a game at the start of any chapter of act 1's second half or of acts 2 and 3, with
  everything before it done: the quick way to try a scene.

- The December 2026 rebuild (buildings, grass, mountains, creatures) has not yet been tried on a real phone or Windows PC.
- The barn, the wolves' den, the barrow and the Hart's Ring were designed without reference pictures. Heroes from Kesargarh, Kwaeso and (men) the Eastern Isles use painted faces, not photo ones.
- The Stone Hart, the Oathless, the blighted beasts, Lord Odran and his soldiers have been fought by tests, not yet by a
  person: how hard they hit is a first guess. The sounds of act 1's second half were synthesized and measured, never heard.
- The story ends with act 3 for now; what comes next is said in words only. Acts 2 and 3 have been played by tests, start to finish and all
  their endings, not yet by a person: how hard Kaizen, the lions, Kage and Soneri hit is a first guess, and their sounds were never heard.
- Zeenat, the king, his daughter and the half-golden men have no reference pictures yet; they are made from heads and clothes the game has. The
  jackals and scorpions planned for the desert wait for theirs.
- Market stalls, tents and street lamps are still simple shapes.
- Ground birds (hens, peacocks...) hop with both feet when running; only the songbirds, the eagle and carrion birds fly.
- Phone memory is about 640 MB in the headless phone test (560 before act 3's realm, 780 before that; the test's limit is 660, and it may
  never pass 800), and before act 3 the Android app took 603 to 685 MB in the
  emulator, graphics included, at fourteen stops from the title to the Hart's Ring. It has not been measured on a real
  phone (Settings > Help > *Copy report* does it).
- Animals and monsters use a navigation mesh; people still find their way with a local grid plan when blocked; doors are not
  opened by them (they walk through doorways, which are open).
- Bandit camps and road folk use the people's bodies and animations; there is no separate death animation per
  weapon, and no ragdoll.

## Update history

| Date (2026) | Added |
|---|---|
| 22 Nov | first island test, five zones, day and night, explorer, animals, monsters, sound |
| 23-24 Nov | combat, villagers, quests, menus, saving, bigger Brickton, the Shattered Island story, horses, mission markers |
| 25-26 Nov | flintlock, walk-in houses, your house, the church, night lighting, townsfolk routines, new interface, save slots, Jolt, water |
| 27-28 Nov | laptop mode, new keys, Accept/Later/Deny, modelled characters, white coat, pump shotgun, weather, usable interiors |
| 29-30 Nov | Vermilion Keep, the Pit, the siege, your keep quarters, fishing and boats, fast travel, Lantern Festival, gear, reputation, encounters, sparring, drinking contest |
| 2-3 Dec | sword combos, sliding, swimming and diving, Vermilion Lake, world events, Mira Vale, climbing, new world map, stability fixes |
| 5-6 Dec | Swanmere Castle, the 2 km world, Valcourt Palace, open upper floors, Hanakawa, Kwaeso |
| 8-9 Dec | events that physically happen, townsfolk at home, Mira's cottage, new residents, Kesargarh, Whitecrest Castle |
| 12-15 Dec | reference-built horses and creatures, animated mounting, photo faces, horse racing, realism pass, the name NAMAROTH, new controls |
| 16 Dec | stone-by-stone castles, palace and church, timber-framed houses, one waving meadow, new mountains, creatures sculpted whole |
| 17 Dec | this README rewritten to cover the whole game |
| 17 Dec | people no longer walk through walls or sink into stairs and bridges; they plan their way round |
| 17 Dec | people's natures, trades and talk; a working economy with prices that follow supply and danger |
| 17 Dec | merchants, pilgrims, hunters and campers on the roads; the Red Wolves and the Ashen Hand; the dead stay; scavengers |
| 17 Dec | events checked against what is around them; the hero's sword modelled in Blender |
| 17 Dec | shrines, ruins and caves rebuilt in Blender; birds, an eagle and birdsong; things to pick up |
| 18 Dec | grass dries and scorches towards the Ember Wastes and frosts towards the snow |
| 18 Dec | admin panel for testing (F1 / DEV button): travel to every town and site or the map waypoint, spawn any creature or boss, start any world event, set time and weather, god mode, levels, coins and items, live FPS and memory readout. On while `admin_panel` is true in game_config.json; turn it off for a public release |
| 22 Dec | loading no longer freezes: the castle and site models load on background threads from the start (Preloader), the landmarks, the Vermilion Keep, Hanakawa, the villagers, the interiors and the horses' path grid are built a piece per frame with the loading screen naming each, castle colliders are added before their body joins the world (was 2 s per castle), and the camera turns once round behind the loading screen so the shaders are ready before play. Longest freeze on a desktop: 5.7 s before, under 1 s after; test boot_freeze_test.gd |
| 22 Dec | region streaming, first stage (roadmap Phase 1): Kesargarh and Whitecrest Castle load their full models only within 340 m and free them when you ride 120 m further away; meanwhile a far form stands in (simplified to about half the triangles, flat-shaded plain colours, 0.7 MB each instead of 12 MB; made by tools/make_far_site.gd). Colliders, floors and spots stay loaded, so horses, creatures and teleports are unaffected; fast travel waits for the place to load behind the fade. Phone memory in the stress test: 700 to 672 MB. The admin panel shows how many places are loaded; test region_streaming_test.gd |
| 22 Dec | phone memory: the horses' and the shared character body and hair textures import at 1024 px instead of 2048 (no visible change at play distance; see production/qa/evidence/textures_2048_vs_1024_horses_player.png). Stress test on CI textures: 774 to 720 MB |
| 23 Dec | region streaming, stage 2: Hanakawa and the Vermilion Keep (built in code) stream their batched meshes: far away they are written to a per-run cache and freed while a far form stands in (made by tools/make_far_site.gd, which now also builds code-made places); arriving reads them back. Their colliders, doors, rooms, fight club and people stay. Saves about 3 MB and 5 MB (their cost is mostly the many small pieces that must stay); evidence production/qa/evidence/*_full_vs_far_form.png |
| 23 Dec | world architecture finished: townsfolk far from you become light data and get their bodies back as you arrive; animals and monsters find a way round walls and fences; saves split by realm and carry a version |
| 23 Dec | the Brickton slice: character creation (five origins, four classes), weapon families, parry and riposte, hit-stop, packs that take turns, Hollow Farm and its wolves, a choice that lasts, the Old Barrow, Rowan and Elara from their sheets, giant fungi in Glow Hollow |
| 23 Dec, later | creatures no longer slip through walls when they circle you, spring back, lunge or get knocked away: they slide along them |
| 23 Dec, evening | phone fixes. A launch cut off while loading no longer makes the next one leave out the farm, the den, Maren, Elara and the finished stonework of Valcourt and the church (`scripts/boot_guard.gd`); models load one at a time, because two at once could lock up a phone for good; a place that fails to load no longer stops the others. A new opening leads you to Maren, then Elara; markers name people; Journal > People > *Show me the way*; messages take turns. Valcourt, Swanmere and the church look finished from afar, windows lit at night. Settings > Help > *Copy report*. The real Android app is tried in an emulator (tests boot_guard_test.gd, opening_test.gd) |
| 24 Dec | builds take about 25 minutes instead of 75: the tests run in five groups side by side, next to the export. The riding test measures movement against the time really shown, so a stall on the build server no longer fails it |
| 24 Dec | Phase 3, the Western Crowns. **Gear**: armour for head, chest, hands and legs you can see on yourself, three sets, five levels at Bram's forge, a bow with real arrows. **Skills**: three branches of four for each class, eight techniques on their own button. **Enemies**: blighted wolves and stags, the Thornback boar, the Oathless and their captain, two places of sick ground, the Last Muster. **The first guardian**, the Stone Hart, in its ring of nine stones. Three quests. The barn, the wolves' den and the barrow are modelled in Blender, with every cart, well, rick, crate and fire in the towns. The wild trees are oaks and spruces modelled leaf by leaf. Trodden ground runs out into the grass, and no sky shows through the mountains any more. A new sky, the same on phones as on PC. Tests: crowns_test.gd, techniques_test.gd, gear_skills_test.gd |
| 24 Dec, later | Phase 4, the rest of act 1. Six quests, from the maker's mark to who wears the crown of the west: Aldric's lesson, the falcon and the Old Mews, the night the forty are let go, three ways into Valcourt, the fight with Lord Odran, and a choice that changes banners, prices, roads and talk. Soldiers who give up. The cast's own heads and clothes, cut from their sheets. The powers of the First Oath, with a branch and a button of their own. Elara travels with you. A closer view when you talk to people, conversations with more than two in them, and a clean screen while they last. Blight gets into wounds. The green country beyond Brickton is called the Western Crowns. Tests: act_one_test.gd, act_one_ends_test.gd, oath_powers_test.gd, companion_test.gd. The Android app is tried on an emulator that really draws it |
| 24 Dec, evening | **Much lighter on phones**: at the Hart's Ring a phone had 7 million triangles to draw in every picture and now has under 0.8, at Valcourt's gate 2.5 million and 3,400 separate pieces, now under 1 million and 1,000, with the same view. Rocks, ferns and flowers are light versions of the scanned ones, drawn only round you; houses behind hills and rooms nobody can see into are left out; a room's books and boards are joined up. **What people wear holds up close to**: modelled hats, caps, coifs and kettle helmets, spears held upright, a bound book, shoulder bags, no skin showing through a collar. Valcourt's gate guards wear their lord's red, and the people of the house have something new to say once it is settled who has the crown. People who walk with you can be talked to when you look at them, not only when you face them. The admin panel has a **Story** tab that goes straight to a chapter. **Fixed**: whoever the story sends on ahead (Maelis to the Last Muster, or to Valcourt's gate) no longer stays behind for good if you jump over the map straight after talking to them. Tests: near_field_test.gd, hills_between_test.gd, phone_load_test.gd |
| 24 Dec, fixes | **What you are in the middle of no longer follows you.** Load another save or start a new game while somebody is talking, and their words stayed on the screen and your answer counted in the wrong save; the same went for a scene of the story, a boat, a fishing rod or a drinking contest. All of it now ends where you leave it. If you fell in the middle of a scene you could wake at home unable to walk: no more. A chest you opened as you fell still gives you what was in it, and what the Stone Hart is worth can no longer be lost by quitting during its last scene. You can't travel over the map while somebody is talking to you. Test: cut_short_test.gd. The phone test no longer presses ESC (the pause key) when the emulator is slow to say which app is in front |
| 24 Dec, night | **Room on phones for the next realm**: the game takes about 170 to 190 MB less memory everywhere, and looks the same. Animals and horses have a body only while you are near them; walls, floors and trunks no longer have a node each; on phones the bumps of walls and bark, and pebbles and carved stones, use half-size pictures; the horses' map went from 16 MB to a quarter of one; people's movements are packed; the title's pictures, the settings and the credits are there only while open. Less to load at the start as well. Tests: wildlife_bodies_test.gd, solid_parts_test.gd, light_pictures_test.gd, horse_nav_test.gd |
| 24 Dec, late | **Act 2 begins: the land.** A road that is on no map leaves the ring road behind Hanakawa, goes through a bamboo forest and climbs a snow pass to a hidden valley with a lake, islands of golden willows with lights in them at night, bamboo, red pines and bare winter trees. Snow has drifts and a light and a dark side, lies on ledges and on the tops of boughs instead of over whole trees, and paths through it are muddy; the mountains beyond the south-west are white and wooded. The country round Hanakawa is called the Eastern Isles. You can no longer climb off the edge of the map. Test: tsukimi_land_test.gd |
| 24 Dec, midnight | **The village of Tsukimi and its temple** (act 2). Fourteen buildings from the owner's four pictures: burnt, half burnt, being built and lived in, all open to walk into; jetties, a boat, wood stacks, reed fences, stone saints, a stone gate, the long stair and the hall. Lit windows, a hearth fire and smoke, lanterns floating on the lake, steam at dawn, and a winter light of the valley's own in which shade is lit by the snow. Red pines have fingers of needles instead of round pads; snow everywhere lost the dark scratches that showed again every few metres; clouds no longer end in a straight line at short view distances. Test: tsukimi_village_test.gd |
| 25 Dec, night | **The people of act 2** and what nests round their village. Kaizen, Kage, Lord Hisato and Isolde have the faces and clothes of the owner's sheets: Kaizen's straw hat and his family's mark, the holes in Kage's kimono where the crests were, his shoulder plates, his white mask. Hanakawa's townsfolk and its watchman are out of their western clothes and in kimonos of their own colours. The crow-man, on a man's bones with a crow's legs. Black cloth keeps its folds in the shade. Act 1's scenes and act 2's now run on one stage (`scripts/act_stage.gd`) |
| 25 Dec, early | **People look like people.** Everybody in the game has a new head made from photographs, with hair in strands, lashes, teeth and living eyes: they blink, look at you, move their mouths when they speak, wince and sleep. Forty-eight heads, so that each country has faces of its own, and children and old people. Townsfolk everywhere wear clothes cut from the cast's own and dyed in their own colours, with skin that matches their faces, aprons and satchels that lie on what they wear. People at peace stand easily with open hands, women in kimonos with their feet together. Shade is a little lighter, because sunlit ground throws light back. Shiori, from the owner's pictures. The gate guards' kettle hats sit above their eyes |
| 25 Dec, midday | **Eyes that look at you.** In every new head the right eye turned the wrong way, and both turned half as far again as they should, so people looked past you or cross-eyed. Both fixed in all 48 heads; the tools that found it are in `tools/dev/`. |
| 25 Dec, afternoon | **Heads turn.** People turn their heads to you when you come near or talk to them, and to each other; the eyes do the rest and stay on you in a conversation. The white of an eye narrows to a corner at the side instead of ending in a straight edge. The boy of Hanakawa has his eyes open. Six men had smudges of loose hair on their foreheads, and some townsfolk collars in rags: gone. Lips and chin go with the skull when a head turns (`heads/firm.py`). Test: faces_look_test.gd |
| 25 Dec, evening | **Act 2, "Honour", from start to finish.** Its six quests from nineteen letters that came back to whose name goes in the book, Kaizen as the second companion with his Wind Blade and Lightning Draw, the duel with him, Kage and the night on the square, four crow-men's nests, blighted snow monkeys, the two stone lions, the three powers of Honour, 22 sounds. Then everything was played through, and mended where it didn't hold: a power you have just been taught is on the button at once (Binding Law wasn't, in act 1, and Phantom Step couldn't be learned); Kaizen's cuts and his wind land; Kage steps and puts out lanterns also while he fights; a scene can't begin twice; the view in a scene isn't pulled back to your own shoulder; the street empties for the duel, which keeps its hour, and Kage's first entrance is in the middle of the street, with a lamp that goes out over Ume's door. Natsu walks to Hanakawa to hear whose name it is (she never set out). Hanakawa has an opinion of you of its own (at 15 its shops take 10% off). Pictures for the three power buttons. The white under-collars of the kimonos no longer come through the coats, and the hero steps out of the picture when a face is looked at close by. The act can be started at any chapter from the DEV panel's Story tab. Tests: act_two_test.gd, act_two_ends_test.gd (falling and loading in every fight and scene, the other two endings), ronin_test.gd, oath_powers_test.gd |
| 25 Dec, night | **Act 2, looked at picture by picture.** Every power has its own picture on its button (the three of Honour were blank). First springs down to you before he teaches you his step. Kaizen and Elara come up to Lord Hisato's room with you and stand where you can see them, and half of his hundred lamps are on shelves at eye level. When the moon goes out you can still see the edges of the shadows, two lanterns light by themselves as Kaizen calls Terukage's name, he looks at the man he is calling, and Terukage stays by his shadow for his last words instead of being pushed away. It is really dawn when it is over. The view in a talk no longer goes through a floor to somebody on another storey. Thin beams and rafters cost a phone a sixth of what they did; Hanakawa's square and main street are now measured too (`phone_load_test.gd`). |
| 25 Dec, late | **The tea hill over Hanakawa.** The plain behind the town rises in seven terraces to the foot of the mountain: flooded paddies with young rice in rows and banks of earth between them, long clipped tea hedges above, a stair of flat stones, and two benches and a stone lantern under a cherry tree at the top, with the whole town below (a new place to discover). The land itself is stepped (`scripts/terraces.gd`, `data/terraces.json`), so everybody walks on it; what stands on it is worked out in the background when you come near. The water gives back the sky of the hour. Every wild tree elsewhere stands where it stood. Test: terraces_test.gd |
| 25 Dec, night | **The desert of Kesargarh** (Act 3 begins). The empty green plain in the east is now sand and gravel with dunes, eight table mountains, a dry river, 150 thorn acacias, date palms, thorn bushes, rubble and marker stones, under a pale dusty sky; the outer mountains there are red and banded. The palace-fort, the ring road and its ways are where they were. |
| 25 Dec, night | **The Bearer**, the guardian of act 3: a stone elephant as tall as a house, modelled from the owner's picture, with a two-storey palace, a gold dome, a throne, a flight of steps down each side, swinging chains and a bit of old carpet on its neck. It walks its round through the desert, day and night; you hear and feel its steps. (Climbing it is not in yet.) |
| 25 Dec, late | **Jagat Soneri**, the treasurer of act 3, from the owner's three sheets: his face and turban, a cream and gold brocade coat with a red sash and the folded paper in it, slippers with curled toes, three rings to a hand; and his armour of gold, crown to toe, with orange light in the cracks. Clothes can now be painted from a sheet at its full size (`big` in a costume's marks), so chased metal and brocade stay sharp close by. (You can't meet him yet.) |
| 25 Dec, night | **Jharna, the town round the dry well** (act 3), from the owner's two pictures: ledge under ledge of small stairs, five storeys of galleries, a pillared hall and arcades on the rim, twenty-one houses (some fallen in), two towers, sand blown up against the walls and down the first ledges, and violet cracks in the lowest stones. Every storey, stair and most roofs can be walked. |
| 25 Dec, night | **The bazaar before the gate of Kesargarh** (act 3), from the owner's picture: twenty stalls with their goods, eight houses with balconies, an arch at the desert's end, lamps over the street. All its cloth, spices and flowers share one material, so a phone draws them in a few pieces. (Its people come next.) |
| 25 Dec, night | **The people of Kesargarh**: eighteen of them in the bazaar, each with a name, a place, a home and something to say. New clothes for everybody there, dyed in eight colours: a knee-long tunic with a sash, a waistcoat or a shawl, two kinds of turban, a wide skirt with its end over the shoulder, and a veil. |
| 25 Dec, night | **You can climb the Bearer while it walks**: up a chain (on foot or from your horse), the steps, the porch, the room and the terrace; up there you go where it goes. The king's seat throws you off, the driver's makes it kneel. Its steps reach further out and its stairs turn a corner, so that a head passes everywhere. Its fore feet hung on its trunk instead of on its legs, and its knees stuck out: both put right, and so is a black patch phones showed on its ear. |
| 26 Dec, early | **Osei, Asare and the boy** (act 3), from the owner's sheets: three new heads (short locs, a fade with a braid, a child's mop of hair) and their clothes, with Osei's long gun and beads, Asare's patchwork, and the boy's embroidered blue coat over bare feet. Some models had points that didn't know which way they face, which phones showed as black specks: eleven were mended, and `game/tools/fix_normals.py` finds such points. (You can't meet the three yet.) |
| 26 Dec, early | **The Weighing Court, the treasury and the foundry** (act 3). Behind the palace there is now a court with scales as high as a house, and a treasury cut into the mountain; the king's treasurer keeps people in it, turned to gold, with a paper tag on each. Across from the bazaar, the foundry of the woman who casts the kingdom's bells. Also gold itself: a second skin that climbs up anybody and leaves every fold of their clothes to be seen, and three loaded camels in it. (The story comes next.) |
| 26 Dec, morning | **Act 3, "Pride", from start to finish.** Its six quests from the golden caravan to who pays, with three endings. The camp by the dry river, where you choose who comes along: Osei with his long gun and Asare the wolf are companions now, like Elara and Kaizen, two at a time. Soneri's men, half gold; the fight with him among the fires at noon; the powers of Pride (Golden Touch, Avarice, King's Dominion), each with its button. Shops in Hanakawa and Kesargarh, so that what you chose shows in their prices. Eighteen new sounds. And three old faults: people inside buildings with floors over floors no longer turn up on the roof, somebody a scene has hidden can't be talked to, and closed menus stop listening for buttons (each one opened made the game a little slower). |
| 26 Dec, later | **The man in the black coat** (act 4, not in the world yet), from the owner's sheet: his face and grey temples, a long wool coat with embroidered lapels, high collar and cuffs, a figured waistcoat, a silk cravat, gloves and tall boots. Coats can have tailored shoulders now (`padded` in `costumes/vaelith_man.py`): a lowered arm no longer pulls the shoulder in. |
| 28 Dec | **The well at Jharna, after the owner's playtest of act 3.** All four companions go there with you and are there for the scene; before, Osei could be asleep at the camp while the story took him along. Anybody called from far away now really turns up. The view stays on the shot: you see it hit, the boy falls, and he comes back with the wound and a little blood. Osei has two bad scars through his right eye now, and the eye is white and blind, also on his picture at the camp; his gun is no longer on his back and in his hands at once afterwards. The boy is on his step from the first look into the well. While the story shows you something, the health bar and the quest list leave the screen. |
| 28 Dec, morning | **Boadu, who keeps the stool** (act 4, not in the world yet), from the owner's sheets: his face with the short grey hair, and the big mourning cloth wound round him and thrown over his left shoulder, old beads and leather sandals. The cloth is made in `tools/creatures/refmodel/costumes/ntoma.py`, for whoever else in Kwaeso wears one. |
| 28 Dec, morning | **The people of Kwaeso in their own clothes** (act 4), from the owner's sheets. The twelve who live there wear long skirts and tops of kente with a headcloth of the same, or striped smocks and a cloth over one shoulder, everybody in colours of their own; western shirts are gone from the village. Also made, not in the world yet: Serwaa in white and pale blue, the twins' grandfather Nana Asare with his charms, and the Uninvited, whose masks glow violet in the cracks. (`tools/creatures/refmodel/costumes/kwaeso.py` and `uninvited.py`; `Wardrobe._south` hands the clothes out.) |
| 28 Dec, morning | **Act 4's animals**, from the owner's sheets (not in the world yet). The Weaver, a spider as big as a hut with a body beaded like kente, who sets down each of his eight feet himself (`scripts/weaver.gd`, `tools/creatures/weaver`), and his double made of gold thread. The leopard, with its bead collar; coats with a pattern no longer blur along the back. The sasabonsam with iron hooks for feet and burning eyes, whose wings hang round him like a cloak until he throws them open. And hyenas the Breach has got into. `tools/creatures/refmodel/sheet_order.py` takes the owner's newer sheets. |
| 28 Dec, morning | **The country round Kwaeso** (act 4), from the owner's picture: golden grass as high as your knee on red earth, baobabs, termite hills, a slow brown river with palms on its banks, one ford and a waterfall where it leaves the mountains, a lake, and beyond the river a dark forest of silk-cotton trees with level ground for the old town. Kwaeso itself and the ring road have not moved. The crocodiles have moved to the river |
| 28 Dec, morning | **The first Kwaeso and its stool house** (act 4), from the owner's two pictures: a silk-cotton tree 36 m high with roots like walls, the stool house between them with carved clay panels inside and out, a bamboo and straw roof and eleven carved stools, broken walls overgrown with ferns, and golden webs in the boughs. Three new places to discover |
| 28 Dec 2026 | Act 4 can be played from end to end: six quests at Kwaeso (one stool too many, what they left behind, the hunt for the Weaver, supper with the man in the black coat, the fight before the stool house, when they go), three powers of Kinship, Oathpiercer, Asare's leopard, the Uninvited; the old man at the auction of act 3 is Opanyin Boadu now |

## Keeping this README current

Every change to the game updates this file in the same commit: the section it touches, and a line in
[Update history](#update-history).

## Credits

Made by Cediborn.

- Engine: Godot (MIT). Terrain3D by Cory Petkovsek, Roope Palmroos and contributors (MIT).
- Explorer body and animations: Quaternius (Universal Base Characters, Universal Animation Library, CC0), via the
  Quaternius IK Rigged pack by jamesonBradfield.
- Clothes, hairstyles, brows and beards: Quaternius (Modular Character Outfits - Fantasy, CC0).
- Ground, rock and plants: Poly Haven (CC0).
- Lettering: Cinzel and Alegreya (SIL Open Font License).
- Buildings, furniture, animals and the name: made for the game in Blender and code; animals from reference pictures.
- Templates and skills: Claude Code Game Studios (MIT, `LICENSE-claude-code-game-studios`), GodotPrompter (MIT,
  `LICENSE-godotprompter`).

The in-game list is under title screen > Credits.
