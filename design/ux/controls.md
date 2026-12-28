# Controls and buttons

How the phone's buttons and every menu button look and behave. Look:
`design/art/namaroth-identity.md`. Code: `game/scripts/touch_controls.gd`
(phone), `game/scripts/ui_theme.gd` (menus). Test, with real touches in the
running game: `game/tests/integration/touch_controls_test.gd`.

## Rules

1. **Only what is on screen answers.** A button that is not drawn does nothing.
2. **A place keeps its meaning.** The big button strikes, the one above it gets
   you out of the way, its upper left guards. Entering the Pit changes what the
   buttons do, never where your thumb finds them.
3. **The buttons follow the game by themselves**, with a 0.16 s cross-fade (none
   with Reduced motion), and let go of everything held when the situation changes
   or the game pauses.
4. **Nothing overlaps**: not each other, the quest, messages, prompt, health or a
   conversation.

## Modes

| Doing | Big | Left | Upper left | Above | Right | Corner | Edge column |
|---|---|---|---|---|---|---|---|
| On foot | sword | heavy | guard (hold) | dodge | jump | sprint (on/off) | draught, bow or shotgun, horse |
| Bow drawn | draw (hold), arrows left | | | dodge | jump | sprint | draught, bow (lit), horse |
| Shotgun drawn | fire (shells loaded) | load (shells carried) | | dodge | jump | sprint | draught, shotgun (lit), horse |
| The Pit's ring | light | heavy | block (hold) | dodge | kick | | |
| Riding | | | | | jump | gallop | draught |
| Swimming | | | | dive | up | fast | draught |
| Climbing | | | | let go | leap | | draught |
| Sitting, lying | | | | | stand | | |
| Boat, fishing, contests | named by the task | | | named | | row hard (boat) | |
| Talking, defeated, between tournament bouts | | | | | | | |

**Technique**: once one is learned it has a place of its own, further left, on foot and with the bow drawn. Its picture is
the technique's; a ring round it fills until it can be used again.

Pause is always there; the journal everywhere except tasks, the ring and
conversations. New situations go in `TouchControls.MODES`; a boat or contest
names its buttons through `Player.touch_labels` (icons: `TASK_ICONS`).

## Sizes

In units of 1/720 of the screen's height (a phone held sideways is about 68 mm
high, so 1 unit is about 0.09 mm).

| | Seen | Answers to | Was |
|---|---|---|---|
| Big button | 112 (10.6 mm) | 130 | 140 (jump: 150) |
| Round it | 82 (7.7 mm) | 95 | 100-110 |
| Edge column | 60 (5.7 mm) | 70 | 76 |
| Stick | 156 across | the left 40% of the screen | 180 |

The right-hand group covers 55% of the area it did. On its ring the stick
stays put; a thumb that lands elsewhere on the left brings the stick to it.

## States

| State | Looks |
|---|---|
| Ready | cold stone |
| Pressed | lit from within, slightly smaller |
| On (sprint, shotgun drawn) | lit |
| Nothing to do (full health, no shells) | dimmed; still says why when tapped |
| Needed (hurt below 35%, empty shotgun) | the light pulses (steady with Reduced motion) |

## The red button under pause

It is the **healing draught**, added on 23 November 2026 with the combat
overhaul (976df82), and it always worked. But in full health the press was
dropped without a word, and nothing showed what it was or how many you had, so it
looked dead. Now it is a flask with a count, dims when there is nothing to heal,
says so if you tap it anyway (H on a keyboard too), and pulses when you need it.

## Menu buttons

`UiTheme.slab`: a stone slab with two opposite corners cut off straight, like the
mark. Basalt at rest, warm under the pointer, ember and pushed in when pressed,
faded when disabled. At least 58 high in the 1600x900 design space.
Settings > Controls shows every touch button as it looks on screen.

## Keyboard and mouse

Unchanged, except that Space no longer jumps inside the Pit's ring (fists and
feet only, as on the phone).
