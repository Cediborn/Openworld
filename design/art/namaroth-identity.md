# NAMAROTH: identity

The rules for anything that shows the game's name. Made December 2026, when
Openworld was renamed. Story source: `design/gdd/chapter-one.md`.

## The idea

**Cold stone, one warm light.** Namaroth is the first oath of the old world.
Five Wardens swore it, one for each land, and bound it in a seal of five stones
round a single light (the Island's Heart). When in doubt, make it older, plainer
and darker, and let one thing glow.

Never: swords, shields, dragons, crowns, flames or wings round the name; chrome
or gold lettering; a second glowing colour.

## Name

- **NAMAROTH**, in capitals, in titles and interface text. Said **NAM-uh-roth**.
- Its meaning, always in these words: **The First Oath of the Old World**.
- In the game both come from `Brand` (`game/scripts/brand.gd`). Do not type the
  title into a screen by hand.

## Mark

An N raised from **five broken standing stones** round a heart of light: two
halves of each upright and the stone that binds them. One straight cut runs from
the left stone's tip to the right stone; one line of light crosses both uprights
and the heart. It reads the same turned half round: an oath has two sides.

- Geometry, the one source: `tools/brand/shapes.py`.
- Clear space round it: the width of one upright. Smallest size: 16 px (the small
  icons are drawn flat with wider cracks, `make_brand.py` `small_icon`).
- One colour only (wax seal, Android themed icon): five separate stones, the
  heart cut out.

## Lettering

Cut straight, thick and thin, feet spread like chisel strokes. No A has a bar: a
small heart hangs there. The N is the mark, and the H stands as tall, so the word
is held between two pairs of stones. Everything else is set in Cinzel (titles)
and Alegreya (reading).

## Colour

| Name | Hex | Use |
|---|---|---|
| Basalt | `#0D1417` | background, panels and buttons at rest |
| Bone | `#DED3BC` | the stones, text on dark |
| Ember | `#FF9924` | the light: cracks, progress, one accent per screen |
| Old gold | `#C9A35C` | frames, rules and headings (the interface's gold, unchanged) |
| Parchment, ink, wax | unchanged | the journal |

Things at rest are basalt; what you touch warms (hover and pressed states keep
their warm browns). Status is never told by ember alone: prompts keep their icon
and text.

## Where it lives

| Moment | What | File |
|---|---|---|
| Engine splash | the five empty hollows | `project.godot` `boot_splash` |
| Loading | the stones come home with the real loading progress (`World.STEPS`) over the Five Stones | `scripts/opening.gd` |
| Intro | light binds them, the mark becomes the N, the name is cut out of the dark, and it settles into the title screen; a three-line prologue before a first adventure | `scripts/opening.gd` |
| Title, pause, credits, settings | the name in stone, its light breathing; version in settings | `scripts/menu.gd` |
| Every heading | the heart on the ornamental rule | `tools/make_ui_art.py` |
| Touch buttons | eight-sided cut stone, pale for the main one, basalt for the rest, lit when pressed or on | `tools/brand/render_buttons.py`, `design/ux/controls.md` |
| Menu buttons | slabs with two opposite corners cut, like the mark | `UiTheme.slab` |
| Finished quests | the mark pressed in wax | `tools/make_ui_art.py` |
| In the world | a book, *The First Oath* | `data/items.json` `book_oath` |
| Sound | a stone blow, then three horn notes, one a syllable (D, E flat, A) | `tools/audio/synth_namaroth.py` |
| Windows, Android | icons and names | `icons/`, `export_presets.cfg` |

Reduced motion skips the intro and stills the breathing light.

## Never rename

These still say Openworld on purpose: the save folder
(`config/custom_user_dir_name`), the Android package (`com.cediborn.openworld2`)
and the repository. Changing the first hides players' saves; the second installs
a second app beside the old one. `tests/integration/brand_test.gd` guards both.

## Rebuild the art

    python tools/brand/render_logo.py build/brand      # with Blender's bpy module and shapely
    python tools/brand/render_keyart.py build/brand
    python tools/brand/render_buttons.py build/brand
    python3 tools/brand/make_brand.py build/brand      # numpy, opencv, cairocffi, shapely, OpenEXR
    python3 game/tools/make_ui_art.py
    python3 tools/audio/synth_namaroth.py
