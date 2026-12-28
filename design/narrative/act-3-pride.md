# Act 3: Pride

Built in Phase 5. The draft the user read is `claude/namaroth-act-3-draft.md` in the project; he answered it on 25 Dec 2026 with the
pictures it asked for. Direction: `claude/namaroth-master-roadmap.md` and `claude/namaroth-story-bible.md`.

**Canon levels.** *Established*: the user's own decisions (Kesargarh, the fragment of Pride and its three powers, the royal treasurer with
his golden curse and his weakness, the boy, Osei's shot and his scar, the twins), and his own pictures of Soneri, the Bearer, Jharna, the
desert, the bazaar and the twins. *Provisional*: the rest of the draft, names of townspeople, single lines, numbers; filled in by Claude.

## What it is about

What are you worth, and who gets to say?

The Law stone makes an oath hold, the Honour stone a name. The Pride stone makes a **price** hold: whatever you say a thing is worth, it is.
This spring somebody showed it to a man who has put a price on everything since he was seven.

## Who is in it, and how they talk

| | | Voice |
|---|---|---|
| **Jagat Soneri**, 58 | The royal treasurer. His father sold him to a caravan in a drought, for eleven silver; he still has the receipt. He tells people what they are worth, and they turn to gold. The stone will raise the price of anything but him. | Warm, attentive, generous. "It's paid for." He can't not see it. |
| **Raja Veer Kesar**, 44 | Laughed, on his birthday, and asked what he was worth. | Says nothing, for five quests. |
| **Ila**, 9 | His daughter, the only one who says it out loud. | Exact. Numbers. "Papa can only do ninety." |
| **Zeenat**, 46 | Casts the kingdom's bells and cannons. Her son stands on the second shelf. Real gold goes soft in a fire; his cracks. | Dry, practical, busy. |
| **Osei** and **Asare**, 24 | Hunters from Kwaeso, three weeks behind a child's bare footprints. | Osei shoots first and says it louder. Asare listens, and finishes his sentences. |
| **The boy** | On the last step of a dry well. Nobody says who he is. Aldric isn't surprised enough. | Delighted, bored, hungry. Never cross. |
| **The guests** | One from the west and one from the isles (*who* depends on acts 1 and 2), a sea captain for somebody who doesn't come ashore, and a tired old man from Kwaeso who offers everything he has. | |

A line may be written for several people (`{"osei": ..., "elara": ...}`): the first of them who is with you says it (`Story.pick`).

## The road through it

1. **Eleven Silver.** Three camels, two drivers and a dog on the road, gold, each with a tag. "Dog. One copper. Paid." The twins, a gun, a question
   you answer (shoot first, ask first, or: who paid for the dog?). Their camp.
2. **Don't Mention the King.** He slept very well. Tea in the west gallery: two copper the cup. Somebody has got hold of your sleeve. A golden sparrow in
   Zeenat's furnace cracks, and flies.
3. **The Barefoot Boy.** All four go, whoever was with you. Prints with nothing alive in them. Jharna. Osei fires, and you see it hit; the boy falls. "That was rude."
   He has the hole in his forehead, and it doesn't trouble him. (The owner's wish, 28 Dec 2026. One small wound and a thin line of blood, no more.)
   He leaves Osei two scars down over the right eye, and that eye is white and blind from then on (the owner's wish). Afterwards, by the fire, it is two at a time again.
4. **The Driver's Seat.** Everybody who climbs up there sits down on the gold one. Then Soneri's men.
5. **The Auction.** He prices the guests, and comes to Aldric: "You've *been* sold. A long time ago. I can't read the date." Then the fight.
6. **Who Pays?** The choice. The king. A letter from Kwaeso: "Your grandfather came back last night." "We buried him in the rains."

## The Paid (`scripts/paid.gd`)

A blow counts 4 % until Golden Touch has made the gold brittle. Then it cracks off, and he has himself back and runs home. That is how the quest teaches
the power: there is no other way through them, and nobody dies.

## The fight with Soneri (`scripts/midas_fight.gd`, `scripts/midas.gd`)

- **Golden Body.** Four pieces: left arm, right arm, legs, chest. Each holds a quarter of him; he can't be beaten further down than what has come off.
  Cold, a blow counts 4 %; hot, all of it, for 7 seconds. Under each piece there is his old coat.
- **Greed's Grasp**, every 10 to 14 seconds. He gets away from you first, spreads his arms, and for 3.6 seconds everything loose comes: coins, you (5 m/s),
  and a fire basket, if one stands within 1.5 m of the line between you. That flies into him instead. Zeenat lights them again.
- **Midas Prison**, once a piece is off. A ring that follows your feet for three quarters of a second and then doesn't. Get out of it, or it is a cage: Golden
  Touch, Oathguard, or four blows from inside, before it closes on you.
- **Kingdom of Gold**, after the second and the third piece. Eleven seconds of patches, always where you stand or are about to.
- At the end an old man on a crate, reading.

## The choice: who pays?

| You say | What you see afterwards | What it costs |
|---|---|---|
| **"Nobody. You can't count them."** | They all wake up. | They *were* the kingdom's money: shops x1.22, robbers in the desert x1.7. |
| **"He does."** | They wake up. He stands by the scales in gold for good; people rub his hand for luck, and you can. Shops x0.85, robbers x0.35. | Elara says nothing until the next day. |
| **"I do."** | They wake up. He digs at the bottom of the well at Jharna. | Your left hand is gold for the rest of the game. Half your coins; 6 % of your health, for good. |

The oath's hidden score: nobody +1, he -1, you +2. In every case what was in the stone goes to your arm (**Avarice**).

## What it leaves open

- Who showed Soneri the stone: a man with a lantern, who didn't ask for anything. (Aldric.)
- Who the boy is. (Vaelith.) He calls Osei Gunslinger now, "so that I'll know you again".
- The old man from Kwaeso goes home without his evening. The house in Kwaeso has one place too many. (Act 4.)

## Not built yet, waiting for the user's pictures

Jackals with gold collars and blighted scorpions round Jharna; and better models of Zeenat, the king and the Paid.

## Where things are

Quests: `tools/content/act3_pride.py`. People, posts, scenes, barks, guests, gossip, numbers: `tools/content/act_three_data.py` writes
`game/data/act_three.json`. The act: `scripts/act_three.gd`; `camp.gd`, `camp_panel.gd`, `osei.gd`, `asare.gd`, `paid.gd`, `midas_fight.gd`, `midas.gd`,
`weighing_court.gd`, `gilded.gd`. The powers: `scripts/oath_powers.gd`, `data/skills.json` ("pride"). Sounds: `tools/audio/synth_pride.py`. Tests:
`tests/integration/act_three_test.gd` (as you would play it, all six), `act_three_ends_test.gd` (who comes along, falling, walking out, loading, the powers,
the other two answers). Pictures of every part as it plays: `tools/act_three_shot.gd`.
