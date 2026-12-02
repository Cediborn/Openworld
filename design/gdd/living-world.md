# The Living World

Design notes for the Living World expansion: sword combo trees, sliding,
swimming and diving, Vermilion Lake and the drowned Lantern Grotto, the World
Director's events and memory, Mira Vale, and the clearer drinking contest.
Numbers live in `game/data/` (`game_config.json` "moves", "tree", "styles",
"slide", "swim"; `lake.json`; `world_events.json`; `mira.json`).

## Overview

The island should feel lived in when you are not on a quest. You can slide
down a scree slope into a fight, swim out to a sinking boat, dive for a hall
under the lake, walk into a wedding or a brawl, be recognised by children,
and court the lantern-maker at the festival. Nothing here replaces what was
there: the bay, the keep, the festival, the siege, the older events and
encounters all keep working and are scheduled by the same director.

## Player fantasy

A swordsman whose moves come from what you press and where you are; a body
that slides, swims and climbs; a world that has its own business, remembers
yours, and once in a long while shows you something you'll talk about.

## Detailed rules

**Combos.** Light (L) and heavy (H) inputs build a sequence; the tree maps it
to a move (longest match; an unknown sequence restarts from its last input):
L, LL, LLL light cuts; LLH overhead finisher; LH heavy sweep; LHL spin; H
heavy; HH breaking smash. Context moves override the tree: sprint + L lunge,
airborne + H leap, L within 0.35 s of a roll (or late in it) back-step slash,
L with three foes within 2 m (cooldown 4 s) spin, any attack at a staggered
foe finisher. Two inputs can queue (quick mobile taps). Each move has
animation variants taken in turn and never repeats the previous swing. The
combat state is idle, windup, attacking, recovering, blocking, dodging,
staggered or finishing. Damage still lands only where the blade's swept
path crosses a body. Heavy moves stagger and knock back; a raised guard
(bandits, duellists) reduces the blow and throws blue sparks. Weapon styles
(`items.json` "style"): quick = faster, earlier chaining, thrusts; long =
slower, sweeping, finishers ×1.35.

**Sliding.** Auto on slopes ≥ 34° of snow or scree; deliberate when crouching
or rolling during a downhill sprint on slopes ≥ 12°. Gravity along the slope
minus surface friction and drag; steering costs speed; jump ends it with
momentum; a wall hit above 6.5 m/s stumbles you; a landing on a steep slope
carries into a slide. Monsters in the way are hit once per slide. Never up a
slope, never on a horse, never on cliffs steeper than walkable ground.

**Swimming.** Water deeper than 1.25 m floats you (dry → swim). Breaststroke,
front crawl at a sprint, treading water when still. Swim stamina drains
(2.5/s, 11/s sprinting) and recovers treading (5/s) or on land; at zero you're
exhausted and sink until a third has come back. Dive (roll/C) to go under:
the stick swims where the camera looks, jump swims up, surfacing needs 0.6 s
under first. Breath 28 s, then 7 health a second. Climb out on anything solid
at the waterline 1 m below to 1.7 m above the surface (boats: you get in).
Weapons are sheathed and attacks ignored.

**Vermilion Lake.** Lantern Bay plus three basins dug as bowls (lotus shallows
1.6 m, Willow Lagoon 2 m, the Deep Water ~10 m) under one water surface. The
lake is dressed in `scripts/lake.gd`; skiffs are real Fishing boats. The
drowned grotto (entrance arch north, chimney south up through a ring of rocks)
is a "secret" discovery: never on the map, never in rumours, found only below
y −6.5.

**World Director.** Every 90–200 s × frequency (Low 2.2, Normal 1, High 0.55,
Chaotic 0.22) it may start one event, if you're free (no dialogue, minigame,
boss, siege battle, quest battle, festival game, Pit match). Eligibility: place
(town, bay, road, wild, caldor, anywhere), hours, weather, level, category
toggle, tallies, chain stage, items, horse nearby, fog or night, once, the
in-session cooldown and not twice in a game day (except Chaotic). Choice: a
tier by share (ordinary 70, unusual 20, rare 8, legendary 2) among those that
fit, then an event by weight. Spawn: a dry, level spot 11–18 m ahead (wider if
needed), clear of solid things in a 1.4 m capsule, never within 7 m of you.

**World memory.** `flags.world_memory`: events (count, last day, outcomes),
tallies, chains. Titles from tallies (the Duelist, Friend of the Fishers...),
reactions by role and place, notoriety (bounty hunters), small thank-you gifts
after 4+ helps (12%, once a day).

**Mira Vale.** Stall 7:00–17:30, pier until 20:30, home after; home in storms
and during the Blood Moon or Sky Shadow. Stages: "" → met (lantern head on
Heron Rock; only by boat) → friend → (festival date) → dating ↔ broken (3 days,
then friend). Affection 0–100; gifts and talk count once a day.

## Formulas

- Slide: `v += down · g · sin θ · dt`; `speed -= (μ g cos θ + 0.04 speed²) · dt`;
  turning: `speed *= 1 − 0.22 · |Δheading|`; cap 15 m/s.
- Swim: `y' = clamp((surface − 1.32 − sink − y) · 3, −1.5, 1.5)`.
- Spin yaw: `start + 2π · smoothstep(live₀ − 0.08, live₁, f)`.
- Event interval: `rand(90, 200) · frequency`.
- Title: highest `tally / need` ≥ 1.

## Edge cases

Old saves have no `world_memory` or `mira` flags: both start empty; new
settings take their defaults. An event whose set piece can't find its place
(no brook near for the broken bridge, no hidden place left for the wisps)
doesn't start. Leaving an event 90 m behind ends it (help events count as
ignored). A thief that escapes keeps your coins. Townsfolk whose home is under
water make the shore their home.

## Dependencies

Player, Water, WorldData, Fishing (boats, catches), Festival (date, games),
Siege (wave-off), Reputation, Encounters (bandits), WorldFeatures (creatures,
discoveries, older events), Story/Services (conversations), Journal.

## Tuning knobs

All numbers above are in the data files named at the top.

## Acceptance criteria

Covered by `tests/integration/combo_test.gd`, `movement_water_test.gd`,
`living_world_test.gd` and `activities_test.gd` (drinking contest); evidence
screenshots in `production/qa/evidence/` (`living_world_shots.gd`).
