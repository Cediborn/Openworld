# Act 2: Honour

Built in Phase 5. The user approved the story on 24 Dec 2026 ("Yes, build it"); the draft he read is
`claude/namaroth-act-2-draft.md` in the project. Direction: `claude/namaroth-master-roadmap.md` and
`claude/namaroth-story-bible.md`.

**Canon levels.** *Established*: the user's own decisions (the Eastern Isles, the Honour fragment and its three powers,
Kaizen and his past, the disgraced sword master with his shadow powers and his weakness, Elara's grandmother in Hanakawa),
what he approved in the draft, and his own pictures of the people. *Provisional*: names of townspeople, single lines,
numbers; filled in by Claude.

## What it is about

Honour. Is it the name people have written down for you, or what you did when nobody was looking?

The Law stone makes an oath hold. The Honour stone makes a **name** hold: what you are called in front of it, you become.
Ten years ago a clan struck a man's name out of its book and called him a shadow. This spring somebody gave him the stone.

## Who is in it, and how they talk

| | | Voice |
|---|---|---|
| **Kage**, 54 (Terukage) | Once the best sword in the isles, and Kaizen's teacher. He burned a village because he was ordered to; in the morning his clan said he had done it alone, and cut his name out of the book. | Courteous, unhurried, apologetic. Never threatens. "Good evening. Don't get up." |
| **Kaizen**, 31 (Umeda) | Got the same order first, and refused. It cost his family their house and their name. He never told the village, either. "That's two things, not one." | As few words as will do. Dry. Notices elbows. |
| **Lord Hisato Kasumi**, 71 | Gave the order. Hasn't come down from his keep for a month; a hundred lamps burn round him. | Prices, quantities, and now and then a sentence with nothing round it. |
| **Shiori Kasumi**, 19 | His granddaughter. Found the hole in the book. | Always has a second question. |
| **Isolde Fenn**, 68 | Elara's grandmother. Sweeps the front of the Kikuya Teahouse. Her name was the price of the stone. | Kind to strangers; everybody is one. |
| **Aldric** | Sits by the road and is sorry about his knees. After dark he throws no shadow (`ActTwo._no_shadow`). Nobody says so. | Delighted by everything. |
| **Natsu**, 74, **Goro**, **Hana**, **Riku**, 7, **Sayo** | The five who came back to Tsukimi. | Natsu tells it straight, and gives you soup. |

One man gave the order, one obeyed, one refused, and only the one who gave it still has a clean name.

## The village that isn't on the map

**Tsukimi**, in a high valley behind Hanakawa. Once a year everyone there set a lantern on the lake and said out loud the
worst thing they had done, and after that nobody spoke of it again. In a hungry year Lord Hisato kept his storehouses shut
and wrote in the book that he had shared his rice. Natsu's husband was going to say so at the lake. So the village was
burned, and the road taken off the maps.

## The road through it

1. **No Such Person.** Captain Rhen, at the Vermilion Keep, has nineteen letters that came back from Hanakawa. Takeya
   Pottery has a warm kettle and a row of plates; the mark on your arm makes the maker's name readable. A ronin in a straw
   hat was seen at every one of those houses the night before. And there is a woman with a broom.
2. **The Man in the Straw Hat.** Dusk, across from the cloth shop. A duel nobody dies of: the blow that would do it stops at
   your neck, and he lets you up. In the middle of it his shadow stands up behind him, says good evening, and takes a name.
   Ume's shop has always been empty. Kaizen comes with you.
3. **The Road Off the Map.** Lord Hisato's seal, a guard who has stood nine winters on a road to nowhere, blighted snow
   monkeys, the pass, and the lake. Crow-men have the board that hung over the temple door, in four pieces, in four nests:
   T, E, R, U.
4. **First and Last.** Two temple lions with a rule: one at a time, face to face, and the other waits. Then Last, who has the
   blight in him, breaks it, and First gets up and fights beside you to save his brother. The hollow in the rock where the
   stone lay, and a ring of lamp black in front of it. First teaches you **Phantom Step**.
5. **Nightfall.** Shiori has worked it out: he only comes where it is dark, and the four stone lanterns on the square won't
   stay lit. Four pieces, four lanterns. Lord Hisato, among his lamps. Midnight.
6. **One Line.** The choice. Then Isolde. Then Genta, at the noodle shop, about a boy with no shoes on.

## The fight with Kage (`scripts/nightfall.gd`, `scripts/kage.gd`)

The lamps go out one after another down the main street, and he walks down it.

- **In the dark.** Blows go through him like smoke (10 % counts). A piece of his name belongs in each lantern; each one lit
  makes more of a blow count (28, 50, 75, 100 %) and leaves him one place less to step out of. The bar over the fight reads
  `_ _ _ _ KAGE` and fills in. He goes round and closes his hand over them; a blow stops the hand.
- **One Thousand Shadows.** At 42 % he puts the moon out. Every lantern lit burns one of them away.
- **A whole name.** Kaizen has been trying to say it for four quests. After it Kage has one shadow, like anybody else, and it
  is a sword fight. He isn't killed: he sits down, and looks at it.

## The choice: whose name goes in the book?

| You write | What you see afterwards | What it costs |
|---|---|---|
| **Terukage** | He remembers every door. He carries water at Tsukimi and sees to the graves. Shiori has the keep; the old lord went out by the kitchen without a lamp. The eastern roads are quieter at night. | Hanakawa's shops are dearer (x1.12): she holds the town alone at nineteen. |
| **Kaizen** | "Umeda Kaizen". His mother has her house back; shops are cheaper (x0.88), and there are patrols. | Kage was never there. A folded coat, and nobody remembers whose. The lord keeps his keep. "It reads very well. It isn't true." |
| **Tsukimi** | Everybody in the street with nothing on their feet, saying names. The road is on the map, forty-eight lanterns on the lake. | Half the guard folded their coats and ran: more robbers in the east (x1.7). Kage stays nobody. |

The oath's hidden score: Terukage +1, Tsukimi +1, Kaizen -1. In every case what was in the stone goes to your arm
(**Perfect Counter**), Ume and Tatsuo and the others are back, and nobody can say where they have been.

## What it leaves open

- A man with a lantern gave Kage the stone. "I know shadows. He hadn't got one." (Aldric.)
- Isolde remembers his sleeve, his lantern and his voice, and where his face ought to be there is only the light.
- The boy asked who was king these days, laughed until he fell off the bench, and took the desert road. He paid with a warm
  stone. (Vaelith, on his way to Act 3.)

## Where things are

Quests: `tools/content/act2_honour.py`. People, posts, scenes, barks, gossip, numbers: `game/data/act_two.json`. The act:
`scripts/act_two.gd`; `crow_roosts.gd`, `lion_gate.gd`, `ronin_duel.gd`, `nightfall.gd`; Kaizen as a companion: `ronin.gd`,
`data/ronin.json`. The powers: `scripts/oath_powers.gd`, `data/skills.json` ("honour"). The land and the village:
`data/tsukimi.json`, `scripts/tsukimi.gd`. Tests: `tests/integration/act_two_test.gd` (as you would play it, all six),
`act_two_ends_test.gd` (falling, walking off and loading in every fight and scene; the lion who waits; the other two names),
`ronin_test.gd`, `oath_powers_test.gd`. Pictures of every part as it plays: `tools/act_two_shot.gd`.
