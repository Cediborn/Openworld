#!/usr/bin/env python3
"""Writes game/data/world_events.json: the World Director's events (scripts/world_director.gd).

Each event: id, name, tier (ordinary / unusual / rare / legendary), category
(ambient / funny / combat / supernatural / legendary: the settings toggles),
where (town / road / wild / bay / anywhere), kind (talk, flee, critters,
brawl, procession, hostile, creatures, spectacle, feature, encounter), and
what it needs (hours, weather, tallies, chain stages, items). Actors are
people placed round a clear spot near you ("at" = [metres right, metres
ahead] of the spot, facing you), with an outfit preset; "talk" is what the
first actor (or "talk_to") says, with choices whose results ("reward",
"rep", "tally", "chain", "hostile", "follow", "start"...) the director
applies. "timeline" steps happen after so many seconds. "variants" pick one
version of the truth when the event starts (a genuine or a fake beggar).

Run from the repo root: python3 tools/content/build_world_events.py
Author: Claude (Openworld).
"""
import json
import pathlib

OUT = pathlib.Path(__file__).resolve().parents[2] / "game" / "data" / "world_events.json"


def actor(id, name, outfit, at=(0, 0), anim="Idle", **kw):
    a = {"id": id, "name": name, "outfit": outfit, "at": list(at), "anim": anim}
    a.update(kw)
    return a


def choice(text, **kw):
    c = {"text": text}
    c.update(kw)
    return c


E = []

# ------------------------------------------------------------------ town
E.append({"id": "pickpocket", "name": "Pickpocket!", "tier": "ordinary", "category": "ambient", "where": "town", "kind": "flee",
          "actors": [actor("thief", "Quick Tam", "urchin", (1.5, 1.0))],
          "steal": [12, 25], "speed": 5.4, "tire_after": 22, "catch_radius": 1.9, "escape": 60,
          "intro": "Someone bumps into you. Your purse is lighter! A boy is running off through the crowd.",
          "caught": {"lines": ["All right, all right! Here, take it back, every coin. Don't call the guard, please!"], "reward": {"coins_back": True, "xp": 25},
                     "tally": {"thieves_caught": 1, "helped": 1}, "rep": {"brickton": 2}, "outcome": "caught"},
          "escaped": {"toast": "The thief is gone, and your coins with him.", "outcome": "escaped"}})

E.append({"id": "tavern_brawl", "name": "Tavern brawl", "tier": "ordinary", "category": "ambient", "where": "town", "near": "tavern", "hours": [17, 24.5], "kind": "brawl",
          "actors": [actor("a", "Big Hob", "drunk", (-1.0, 0)), actor("b", "Ferris the Tanner", "peasant", (0.6, 0.2)),
                     actor("c", "Lanky Wil", "drunk", (-1.2, 2.2)), actor("d", "Sour Bet", "peasant_f", (0.4, 2.4))],
          "pairs": [["a", "b"], ["c", "d"]], "crowd": 5, "duration": 70, "sound": "crowd_ooh",
          "intro": "A crash of tables and a roar from outside the tavern: a brawl!",
          "talk": {"lines": ["*swings wildly* He said my ale tastes of dishwater! MY ale!"],
                   "choices": [choice("Break it up", reply=["...Fine. FINE. But he started it."], rep={"brickton": 2}, tally={"helped": 1}, outcome="broke_up", end_brawl=True),
                               choice("A coin on Big Hob (5 coins)", cost=5, gamble={"chance": 0.5, "win": 12}, outcome="bet"),
                               choice("Leave them to it", outcome="watched", end=False)]}})

E.append({"id": "runaway_cart", "name": "Runaway cart", "tier": "unusual", "category": "ambient", "where": "town", "kind": "spectacle", "handler": "runaway_cart",
          "actors": [actor("owner", "Farmer Ostin", "peasant", (6.0, -3.0), anim="Idle_Talking")],
          "intro": "Hooves and rattling wheels: an unattended horse is dragging a cart down the street!",
          "duration": 90,
          "stopped": {"lines": ["You stopped her! Bless you. She bolts at anything, that mare. Here, for your trouble."], "reward": {"coins": 20, "xp": 30}, "rep": {"brickton": 2}, "tally": {"helped": 1}, "outcome": "stopped"}})

E.append({"id": "escaped_chickens", "name": "Escaped chickens", "tier": "ordinary", "category": "funny", "where": "town", "kind": "critters",
          "critter": "chicken", "count": 6, "spread": 9.0, "speed": 3.6, "catch_radius": 1.3, "duration": 120,
          "actors": [actor("owner", "Goodwife Pim", "peasant_f", (0, 0), anim="Idle_Talking")],
          "intro": "Clucking everywhere: someone's hens are loose in the street!",
          "talk": {"lines": ["My hens! The coop door blew open. Catch them for me? Just walk up and grab them, they're daft as brushes."]},
          "all_caught": {"lines": ["Every last one! Here, a few eggs' worth of coin, and my thanks."], "reward": {"coins": 15, "xp": 25}, "rep": {"brickton": 2}, "tally": {"helped": 1}, "outcome": "caught"},
          "timeout": {"toast": "The last of the hens wanders off into someone's garden.", "outcome": "partly"}})

E.append({"id": "street_performer", "name": "Street performer", "tier": "ordinary", "category": "ambient", "where": "town", "kind": "talk",
          "actors": [actor("bard", "Liesl the Lutenist", "bard_f", (0, 0), anim="Dance")], "crowd": 4, "sound": "lute", "sound_every": 4.0, "duration": 120,
          "intro": "Music in the square: a lutenist has drawn a little crowd.",
          "talk": {"lines": ["*plays on* Requests cost nothing, but a coin in the hat keeps a lute in strings."],
                   "choices": [choice("Drop a coin in the hat (5)", cost=5, reply=["*a bow without missing a note* You've a good heart, traveller."], rep={"brickton": 1}, tally={"generous": 1}, outcome="tipped", end=False),
                               choice("Play the ballad of the Shattered Isle", reply=["*the tune turns slow and old; the crowd hushes*", "They say the island was one land once, before the Wardens broke it."], lore="The Ballad of the Shattered Isle", end=False),
                               choice("Move on", outcome="listened")]}})

E.append({"id": "wedding_procession", "name": "A wedding procession", "tier": "unusual", "category": "ambient", "where": "town", "hours": [9, 18], "kind": "procession",
          "actors": [actor("groom", "Aldo", "noble", (0, 0)), actor("bride", "Mirela", "bride", (0.8, 0)),
                     actor("g1", "Guest", "peasant_f", (-1.2, -1.6)), actor("g2", "Guest", "peasant", (1.2, -1.6)),
                     actor("g3", "Fiddler", "bard", (-0.5, 1.6), anim="Dance"), actor("g4", "Guest", "peasant", (0.8, -3.0))],
          "walk": 40.0, "speed": 0.9, "crowd": 6, "sound": "lute", "sound_every": 3.5, "duration": 90,
          "intro": "Bells and a fiddle: a wedding party is walking through town!",
          "talk": {"lines": ["We're wed! Married this morning in the church. Will you drink to us tonight?"],
                   "choices": [choice("Give the couple a gift (10 coins)", cost=10, reply=["You're too kind! We'll name a goat after you. Truly."], rep={"brickton": 3}, tally={"generous": 1, "helped": 1}, outcome="gift", end=False),
                               choice("Congratulations!", reply=["Thank you, friend!"], outcome="cheered", end=False)]}})

E.append({"id": "public_execution", "name": "The sentence", "tier": "unusual", "category": "ambient", "where": "town", "hours": [9, 15], "kind": "spectacle", "handler": "execution",
          "actors": [actor("herald", "Herald Cobb", "herald", (0, 0), anim="Idle_Talking"), actor("convict", "Dirk Mallow", "convict", (1.4, -0.6), anim="Kneel_Pray"),
                     actor("guard1", "Guard", "guard", (2.4, 0.2)), actor("guard2", "Guard", "guard", (-1.6, 0.2))],
          "crowd": 7, "duration": 60,
          "intro": "A drum in the square. The town is gathering to hear a sentence carried out.",
          "speech": ["Hear this! Dirk Mallow, of no fixed home, for the murder of the carter Absel on the east road...",
                     "...tried before the council and found guilty, is sentenced to hang by the neck. May the Mended One have mercy on him.",
                     "Has the condemned anything to say?", "Dirk: \"Tell my sister... tell her I'm sorry.\""],
          "talk": {"lines": ["Stand back, traveller. This is the town's grim business, and the law's."]},
          "after": "The drum stops. The crowd is very quiet, and then it isn't, and folk drift back to their day.",
          "tally": {"witnessed": 1}})

E.append({"id": "begging_veteran", "name": "An old soldier", "tier": "ordinary", "category": "ambient", "where": "town", "kind": "talk",
          "actors": [actor("vet", "Old Hennick", "veteran", (0, 0), anim="Sitting_Idle")], "duration": 150,
          "variants": [{"weight": 6, "id": "genuine"}, {"weight": 4, "id": "fake"}],
          "talk": {"lines": ["Spare a coin for an old soldier? Twenty years in the keep's colours, and this is what it comes to."],
                   "choices": [choice("Give him 10 coins", cost=10, by_variant={
                                   "genuine": {"reply": ["*his eyes fill* You don't know what that means. I'll eat tonight. Gods keep you."], "rep": {"brickton": 2}, "tally": {"helped": 1, "generous": 1}, "outcome": "helped"},
                                   "fake": {"reply": ["Bless you, bless you!", "*later, you see him stroll into the tavern, walking a good deal straighter*"], "tally": {"cheated_by": 1}, "outcome": "fooled"}}),
                               choice("Ask about his service", end=False, by_variant={
                                   "genuine": {"reply": ["Held the north gate at Frostmere the winter the trolls came down. Lost three fingers and most of my friends. Captain Harlan was a boy then; ask him, he'll remember Hennick."]},
                                   "fake": {"reply": ["Oh, the... the usual. Battles. With swords. The big one, you know, by the river. Very cold. Or hot. Bad, anyway."]}}),
                               choice("Not today", outcome="refused")]}})

E.append({"id": "stolen_goods", "name": "Thief!", "tier": "ordinary", "category": "ambient", "where": "town", "kind": "talk",
          "actors": [actor("merchant", "Hale's cousin Bertram", "merchant", (0, 0), anim="Idle_Talking"), actor("customer", "A young woman", "peasant_f", (1.6, 0.4), anim="Idle")],
          "variants": [{"weight": 5, "id": "guilty"}, {"weight": 5, "id": "innocent"}], "crowd": 3, "duration": 240, "handler": "buckle", "resolved": ["caught", "cleared"],
          "intro": "Shouting at a stall: \"Thief! She's got my silver buckle!\"",
          "talk": {"lines": ["She took a buckle off my stall, I saw her! Search her, somebody!"],
                   "choices": [choice("Ask her to turn out her pockets", pockets=True, end=False, by_variant={
                                   "guilty": {"reply": ["*she turns out her pockets; something silver drops onto the cobbles* ...I was going to pay.", "Bertram: There! Pick it up, would you? I'm not letting her near it."]},
                                   "innocent": {"reply": ["*nothing but a few coppers and a hair ribbon*", "Bertram: ...Then where is it? It was right THERE."]}}),
                               choice("Pay for the buckle yourself (8 coins)", cost=8, reply=["Bertram: Well... that settles it, I suppose."], tally={"generous": 1}, outcome="paid"),
                               choice("Stay out of it", outcome="ignored")]}})

E.append({"id": "rooftop_singer", "name": "A singer up high", "tier": "unusual", "category": "funny", "where": "town", "kind": "talk",
          "actors": [actor("singer", "Tipsy Garrow", "drunk", (0, 0), anim="Dance", perch=2.4)], "sound": "lute", "sound_every": 6.0, "duration": 80,
          "intro": "Someone is singing, badly and loudly, from the top of a stack of crates.",
          "talk": {"lines": ["*hic* THE LANTERN MAID OF LANTERN BAAAAY... you know this one? Everybody sing!"],
                   "choices": [choice("Come down before you fall", reply=["*climbs down, mostly by falling* ...I meant to do that."], tally={"helped": 1}, outcome="coaxed", leave=["singer"]),
                               choice("Sing along", reply=["*the two of you murder the second verse together; a window slams*"], outcome="sang", end=False)]},
          "timeline": [{"t": 25, "spawn": [actor("guard", "Guard Pollard", "guard", (3, -2))], "say": ["guard", "Garrow! Down. Now. You're scaring the horses."]},
                       {"t": 34, "say": ["singer", "Coming, coming... *hic*"], "leave": ["singer", "guard"], "outcome": "guards"}]})

E.append({"id": "children_playing", "name": "Children playing at swords", "tier": "ordinary", "category": "ambient", "where": "town", "hours": [8, 19], "kind": "talk", "handler": "children",
          "actors": [actor("k1", "Little Pip", "child", (-0.7, 0), anim="Sword_Idle"), actor("k2", "Nell", "child_f", (0.7, 0.2), anim="Sword_Idle"), actor("k3", "Wat", "child", (0.0, 1.4), anim="Cheer")],
          "duration": 90,
          "talk": {"lines": ["*waving a stick* Have at you! I'm the Captain and she's a troll!"],
                   "choices": [choice("Show them a proper cut", reply=["*you draw and make a slow, clean cut; three mouths fall open*", "Again! Again! Do it again!"], show_cut=True, tally={"kids_played": 1}, outcome="played", end=False),
                               choice("Be the troll", reply=["*you roar; they scatter shrieking with delight, then charge you with sticks*"], tally={"kids_played": 1}, outcome="troll"),
                               choice("Off you go", outcome="shooed")]}})

E.append({"id": "merchant_argument", "name": "Two merchants arguing", "tier": "ordinary", "category": "funny", "where": "town", "kind": "brawl", "verbal": True,
          "actors": [actor("a", "Merchant Sorrel", "merchant", (-0.8, 0)), actor("b", "Merchant Dunn", "merchant_f", (0.8, 0))],
          "pairs": [["a", "b"]], "crowd": 3, "duration": 70,
          "intro": "Raised voices at the stalls: two merchants are arguing over a bolt of cloth.",
          "talk": {"lines": ["That's MY bolt, I had it reserved! Tell her!", "Dunn: Reserved? You put a cabbage on it!"],
                   "choices": [choice("Split it down the middle", reply=["Sorrel: ...Half a bolt. Fine. FINE.", "Dunn: Fine!"], rep={"brickton": 1}, tally={"helped": 1}, outcome="split", end_brawl=True),
                               choice("Buy it yourself (12 coins)", cost=12, reward={"items": {"cloth": 1}}, reply=["Both: ...You can't just—", "*you can*"], outcome="bought", end_brawl=True),
                               choice("Leave them to it", outcome="ignored")]}})

E.append({"id": "guard_inspection", "name": "Guard inspection", "tier": "ordinary", "category": "ambient", "where": "town", "kind": "talk",
          "actors": [actor("guard", "Sergeant Brask", "guard", (0, 0), anim="Idle_Talking"), actor("trav", "A traveller", "traveller", (1.6, 0.6), anim="Idle"),
                     actor("guard2", "Guard", "guard", (-1.4, 0.8))],
          "props": [{"type": "cart", "at": [3.2, 1.2]}],
          "variants": [{"weight": 7, "id": "innocent"}, {"weight": 3, "id": "smuggler"}], "duration": 120,
          "intro": "Guards have stopped a traveller's cart and are going through it.",
          "talk": {"lines": ["Routine inspection, traveller. Unless you'd care to help?"],
                   "choices": [choice("Help search the cart", by_variant={
                                   "smuggler": {"reply": ["*under the turnips: a false bottom, and under that, keep-marked arrows*", "Brask: Well, well. Good eye. The garrison owes you."], "reward": {"coins": 20}, "rep": {"keep": 3}, "tally": {"guards_helped": 1, "helped": 1}, "outcome": "smuggler_caught"},
                                   "innocent": {"reply": ["*turnips. Many, many turnips*", "Brask: Clean. On your way, then."], "tally": {"guards_helped": 1}, "outcome": "clean"}}),
                               choice("Vouch for the traveller", by_variant={
                                   "smuggler": {"reply": ["Brask: If you say so. *waves them through; the traveller won't meet your eye*"], "tally": {"cheated": 1}, "outcome": "vouched_smuggler"},
                                   "innocent": {"reply": ["Brask: Hm. Fine. Move along, both of you."], "tally": {"helped": 1}, "outcome": "vouched"}}),
                               choice("Walk on", outcome="ignored")]}})

E.append({"id": "street_preacher", "name": "A street preacher", "tier": "ordinary", "category": "ambient", "where": "town", "kind": "talk",
          "actors": [actor("preacher", "Brother Orrin", "priest", (0, 0), anim="Idle_Talking", perch=0.6), actor("s1", "Follower", "peasant_f", (1.2, 1.6), anim="Pray"),
                     actor("h1", "Heckler", "drunk", (-1.6, 2.0), anim="Taunt")],
          "props": [{"type": "crate", "at": [0, 0]}], "crowd": 3, "duration": 100,
          "barks": [["preacher", "The Mender knits the broken isle! The broken heart! The broken pot!"], ["h1", "Can he mend my roof? It leaks!"],
                    ["preacher", "Repent, and be mended!"], ["s1", "Mended be!"], ["h1", "Mend THIS! *makes a rude gesture*"]],
          "talk": {"lines": ["Friend! Have you considered that you, too, are cracked?"],
                   "choices": [choice("Listen a while", reply=["*he speaks of the Mender who walked the isle after the Shattering, gathering pieces*"], lore="The Mender's Walk", end=False),
                               choice("Put a coin in his bowl (5)", cost=5, reply=["Bless you! Be whole!"], tally={"generous": 1}, outcome="donated", end=False),
                               choice("Leave", outcome="listened")]}})

# funny / town
E.append({"id": "goat_on_stall", "name": "Goat on the stall", "tier": "ordinary", "category": "funny", "where": "town", "kind": "critters", "critter": "goat", "count": 1, "perch": 1.1,
          "flee_on_approach": 3.0, "catch_radius": 0.0, "duration": 70,
          "actors": [actor("owner", "Greengrocer Pell", "merchant", (1.8, 0), anim="Idle_Talking")], "props": [{"type": "stall", "at": [0, 0]}],
          "intro": "A goat has climbed onto a vegetable stall and is eating the stock.",
          "talk": {"lines": ["Get it OFF! It's eaten four cabbages and a hat!"]},
          "shooed": {"lines": ["*the goat leaps off with a cabbage in its mouth and trots away, unrepentant* Thank you... I think."], "reward": {"coins": 8}, "tally": {"helped": 1}, "outcome": "shooed"}})

E.append({"id": "chicken_dispute", "name": "Whose chicken?", "tier": "ordinary", "category": "funny", "where": "town", "kind": "talk",
          "actors": [actor("a", "Farmer Tull", "peasant", (-1.4, 0), anim="Idle_Talking"), actor("b", "Widow Ames", "peasant_f", (1.4, 0), anim="Taunt")], "critters": {"type": "chicken", "count": 1, "at": [0, 2.2], "still": False},
          "duration": 240, "handler": "hen", "resolved": ["hen_chose", "paid"], "zones": ["village", "meadow"],
          "intro": "Two neighbours are squabbling over a hen.",
          "talk": {"lines": ["This hen is MINE. She's got a brown spot on her—", "Ames: They've ALL got a brown spot, Tull!"],
                   "choices": [choice("Let the hen choose", hen_choose=True, end=False, reply=["Tull: Fine! Pick her up, set her down between us, and we'll see who she walks to."]),
                               choice("Give Tull 5 coins for a new hen", cost=5, hen_to="b", reply=["Tull: Well. A man can't argue with coin. Go on then, Ames, take her."], outcome="paid", tally={"generous": 1}),
                               choice("Walk away slowly", outcome="ignored")]}})

E.append({"id": "dog_shoes", "name": "Dog with a shoe", "tier": "ordinary", "category": "funny", "where": "town", "kind": "critters", "critter": "dog", "count": 1, "speed": 4.6, "catch_radius": 1.5, "duration": 90,
          "actors": [actor("owner", "Master Fessel", "noble", (0, 0), anim="Idle_Talking", hop=True)],
          "intro": "A man hops past on one foot, shouting. A dog trots ahead of him with a shoe in its mouth.",
          "talk": {"lines": ["My SHOE! That's a fine Brickton boot, that is! Get it back from that mutt!"]},
          "all_caught": {"lines": ["*the dog drops the shoe at your feet and wags* Ah! Wet, but whole. Thank you!"], "reward": {"coins": 10, "xp": 15}, "tally": {"helped": 1}, "outcome": "caught"},
          "timeout": {"toast": "The dog vanishes down an alley with the shoe. Somewhere, a man sighs.", "outcome": "lost"}})

E.append({"id": "sleeping_guard", "name": "A guard asleep", "tier": "ordinary", "category": "funny", "where": "town", "kind": "talk",
          "actors": [actor("guard", "Guard Pollard", "guard", (0, 0), anim="Sit_Rest", zzz=True)], "duration": 120,
          "talk": {"lines": ["*snores, gently, leaning on his spear*"],
                   "choices": [choice("Wake him before the sergeant comes", reply=["Wha— I was resting my eyes! ...Thanks. I owe you one."], tally={"guards_helped": 1}, rep={"keep": 1}, outcome="woke", leave=["guard"]),
                               choice("Let him sleep", reply=["*he murmurs something about pie*"], outcome="let_sleep"),
                               choice("Tie his bootlaces together", reply=["*it takes a steady hand. Somewhere, later, a man falls over*"], tally={"pranks": 1}, outcome="prank")]}})

E.append({"id": "useless_magic", "name": "A wizard's bargain", "tier": "ordinary", "category": "funny", "where": "town", "kind": "talk",
          "actors": [actor("seller", "Marvo the Magnificent", "wizard", (0, 0), anim="Idle_Talking")], "duration": 150,
          "talk": {"lines": ["The Ring of Invisibility! Worn by kings! Twenty coins only, today only, for you only!"],
                   "choices": [choice("Buy the ring (20 coins)", cost=20, reward={"items": {"ring_of_invisibility": 1}}, reply=["*you put it on. You can still see yourself. So can he.*", "It works on everyone ELSE, see. They just pretend."], tally={"cheated_by": 1}, outcome="bought"),
                               choice("Show me it working", reply=["*he puts it on, says 'ta-da', and stands very still*", "...You'd need to believe, friend."], end=False),
                               choice("No thank you", outcome="refused")]}})

E.append({"id": "bard_song", "name": "A song about you", "tier": "unusual", "category": "funny", "where": "town", "kind": "talk", "needs": {"title": True},
          "actors": [actor("bard", "Wendel the Bard", "bard", (0, 0), anim="Dance")], "sound": "lute", "sound_every": 4.5, "crowd": 3, "duration": 100,
          "talk": {"lines": ["*strums* Oh, {title}, so brave and tall, who never trips and never falls... (it's a work in progress)"],
                   "choices": [choice("Tip him for the effort (5)", cost=5, reply=["A patron! Verse two will rhyme, I promise."], tally={"generous": 1}, outcome="tipped", end=False),
                               choice("Suggest a better rhyme", reply=["*you offer 'wall'; he weeps with gratitude*"], end=False),
                               choice("Please stop", reply=["*he stops. He starts again, quieter*"], outcome="stopped")]}})

E.append({"id": "imitator_falls", "name": "Your number one fan", "tier": "ordinary", "category": "funny", "where": "town", "kind": "talk", "handler": "imitator",
          "actors": [actor("fan", "Young Jory", "peasant", (0, 0), anim="Sword_Idle")], "duration": 60,
          "talk": {"lines": ["Watch, watch! This is how you fight! I've been practising!"],
                   "choices": [choice("Show me", reply=["*he copies your stance almost exactly, then trips on his own feet*"], imitate=True, end=False),
                               choice("Keep at it", reply=["I will! One day I'll be just like you!"], tally={"kids_played": 1}, outcome="encouraged")]}})

E.append({"id": "donkey_refuses", "name": "A stubborn donkey", "tier": "ordinary", "category": "funny", "where": "town", "kind": "critters", "critter": "donkey", "count": 1, "still": True, "catch_radius": 0.0, "duration": 120,
          "actors": [actor("owner", "Merchant Ellery", "merchant", (1.4, 0.2), anim="Idle_Talking")],
          "talk": {"lines": ["She won't move! Not for love nor money! I'm due at the keep by noon!"],
                   "choices": [choice("Offer her an apple (if you have food)", need_kind="food", take_kind="food", reply=["*crunch* *the donkey considers you, sighs, and trots off; the merchant runs after her*", "Ellery (distantly): THANK YOOOU!"], reward={"coins": 12}, tally={"helped": 1}, outcome="moved", leave=["owner"], critters_leave=True),
                               choice("Push", reply=["*you push. The donkey leans back. You both stay exactly where you are*"], end=False),
                               choice("Wish him luck", outcome="ignored")]}})

E.append({"id": "mistaken_horse", "name": "A legendary steed?", "tier": "ordinary", "category": "funny", "where": "anywhere", "kind": "talk", "needs": {"horse_near": 25.0},
          "actors": [actor("fan", "Old Benna", "peasant_f", (0, 0), anim="Idle_Talking")], "duration": 80,
          "talk": {"lines": ["Is that... is that Silvermane? The horse of the old kings? It is! Look at its noble... its noble face!"],
                   "choices": [choice("Yes. Yes it is.", reply=["*she bows to your horse. Your horse eats a dandelion*"], outcome="played_along", tally={"pranks": 1}),
                               choice("It's just a horse", reply=["Just a horse! Ha! That's what they'd want me to think."], outcome="honest")]}})

E.append({"id": "drunk_soldier", "name": "Commander?", "tier": "ordinary", "category": "funny", "where": "anywhere", "hours": [17, 26], "kind": "talk",
          "actors": [actor("sol", "Private Nubb", "soldier_drunk", (0, 0), anim="Idle_Talking")], "duration": 80,
          "talk": {"lines": ["*snaps a wobbly salute* Commander! Private Nubb reporting, sir! The... the thing is done, sir!"],
                   "choices": [choice("At ease, soldier. Go home.", reply=["Yes sir! Thank you sir! *marches off in the wrong direction*"], outcome="dismissed", leave=["sol"]),
                               choice("What thing?", reply=["The... *thinks very hard* ...the potatoes, sir. All of them."], end=False),
                               choice("I'm not your commander", reply=["*squints* ...You're not Commander Vell. Commander Vell has a moustache. Where's your moustache, sir?"], end=False)]}})

E.append({"id": "arm_wrestle", "name": "Arm-wrestling challenge", "tier": "ordinary", "category": "funny", "where": "town", "kind": "talk",
          "actors": [actor("champ", "Tanner Gorst", "strongman", (0, 0), anim="Taunt")], "props": [{"type": "table", "at": [0, 1.1]}], "crowd": 3, "duration": 150,
          "talk": {"lines": ["You look strong-ish. Arm-wrestle Gorst! Five coins, winner takes ten."],
                   "choices": [choice("You're on (5 coins)", cost=5, wrestle={"strength": 0.55, "prize": 10}),
                               choice("Not today", outcome="declined")]}})

E.append({"id": "farmers_fence", "name": "The broken fence", "tier": "ordinary", "category": "funny", "where": "wild", "kind": "brawl", "verbal": True,
          "zones": ["meadow", "village"], "open_ground": 6.0, "handler": "fence", "resolved": ["mended"],
          "actors": [actor("a", "Farmer Ruddock", "peasant", (-0.9, 0)), actor("b", "Farmer Hask", "peasant", (0.9, 0))], "pairs": [["a", "b"]], "duration": 150,
          "intro": "Two farmers are shouting over a broken fence.",
          "inspect": ["The middle post has snapped clean off at the knee and two rails lie in the grass.", "Big cloven hoofprints go straight through the gap. And the wood is grey and soft. They're both right."],
          "talk": {"lines": ["His bull did that! His bull!", "Hask: Your fence was rotten! A strong breeze would've done it!"],
                   "choices": [choice("Help them mend it together", mend=["Ruddock: ...Well. That's a better fence than it was.", "Hask: Come on, Ruddock. There's a pipe and a jug at my place."], tally={"helped": 1}, rep={"brickton": 1}),
                               choice("Pay Ruddock for the damage (6 coins)", cost=6, reply=["Ruddock: *pockets it* Fair's fair. I'll mend it myself tomorrow.", "Hask: Not with MY timber you won't."], tally={"generous": 1}, outcome="paid", end_brawl=True),
                               choice("Stay out of it", reply=["*they go straight back to shouting*"], end=False)]}})

# ------------------------------------------------------------------ road
E.append({"id": "caravan_ambush", "name": "Caravan ambush", "tier": "unusual", "category": "combat", "where": "road", "kind": "hostile",
          "actors": [actor("merchant", "Merchant Ivo", "merchant", (3.0, 2.5), anim="Crouch_Idle")], "props": [{"type": "wagon", "at": [2.5, 4.0], "overturned": True}],
          "foes": [{"preset": "bandit", "name": "Road Bandit", "at": [-2, 0]}, {"preset": "bandit", "name": "Road Bandit", "at": [0, 1.5]}, {"preset": "bandit", "name": "Bandit Chief", "at": [-3, 2], "hp": 1.4, "power": 1.2}],
          "intro": "Shouts and the clash of steel ahead: bandits are robbing a merchant's wagon!",
          "won": {"talk_to": "merchant", "lines": ["You saved my life, and my stock! Take this, and know Ivo of the east road owes you."], "reward": {"coins": 60, "xp": 80}, "rep": {"brickton": 3}, "tally": {"helped": 1}, "outcome": "saved"},
          "ignored": {"tally": {"ignored": 1}, "outcome": "ignored"}})

E.append({"id": "injured_traveller", "name": "Injured traveller", "tier": "ordinary", "category": "ambient", "where": "road", "kind": "talk",
          "actors": [actor("trav", "A wounded traveller", "traveller", (0, 0), anim="Sit_Rest")],
          "variants": [{"weight": 8, "id": "genuine"}, {"weight": 2, "id": "ambush"}], "duration": 160, "ignore_tally": True,
          "intro": "Someone is sitting at the roadside, holding their leg, calling for help.",
          "talk": {"lines": ["Please... wolves, on the hill. My leg's torn up. Have you anything?"],
                   "choices": [choice("Give a healing potion", need_item="potion", take_item="potion", by_variant={
                                   "genuine": {"reply": ["*drinks; colour comes back to their face* I can walk. I can WALK. Here, it's not much..."], "reward": {"coins": 30, "xp": 40}, "rep": {"brickton": 2}, "tally": {"helped": 1}, "outcome": "healed"},
                                   "ambush": {"reply": ["*drinks it in one swallow, then stands up, perfectly well* Thanks for the potion. Now the purse.", "*two more step out of the trees*"], "hostile": True, "spawn_foes": 2, "outcome": "ambush"}}),
                               choice("Bandage the wound", by_variant={
                                   "genuine": {"reply": ["*you bind it tight* That'll hold till Brickton. Bless you."], "reward": {"xp": 25}, "tally": {"helped": 1}, "outcome": "bandaged"},
                                   "ambush": {"reply": ["*there's no wound under the cloth* ...Ah. Lads!"], "hostile": True, "spawn_foes": 2, "outcome": "ambush"}}),
                               choice("I can't stop", tally={"ignored": 1}, outcome="ignored")]}})

E.append({"id": "lost_noble", "name": "A lost noble", "tier": "unusual", "category": "ambient", "where": "road", "kind": "talk",
          "actors": [actor("noble", "Lady Ysolde Varn", "noble_f", (0, 0), anim="Idle_Talking")], "duration": 400,
          "talk": {"lines": ["You there! My escort rode off after a deer and never came back. Take me to Brickton, or the keep. I can pay."],
                   "choices": [choice("Follow me", follow={"to": ["brickton", "keep"], "reward": {"coins": 80, "xp": 60}, "rep": {"keep": 3},
                                                           "lines": ["Civilisation! Well done. My father will hear your name, and well."]}, reply=["Lead on. Not too fast."], end=False),
                               choice("Find your own way", tally={"ignored": 1}, outcome="refused")]}})

E.append({"id": "wandering_swordsman", "name": "A wandering swordsman", "tier": "unusual", "category": "combat", "where": "road", "kind": "talk", "weight_tally": {"duels_won": 0.5},
          "actors": [actor("sw", "Kael of the Long Road", "swordsman", (0, 0), anim="Sword_Idle")], "duration": 160,
          "talk": {"lines": ["I walk the roads looking for a good fight. You carry that blade like you know it. Will you cross swords?"],
                   "choices": [choice("Draw your blade", duel={"preset": "swordsman", "hp": 1.6, "power": 1.1, "speed": 1.1, "reward": {"coins": 40, "xp": 90}, "tally": {"duels_won": 1},
                                                            "lines": ["*he lowers his sword, grinning* Good. Very good. Until the next road."]}),
                               choice("Not today", reply=["Another time, then."], outcome="declined")]}})

E.append({"id": "fake_guards", "name": "A toll on the road", "tier": "unusual", "category": "combat", "where": "road", "kind": "talk",
          "actors": [actor("g1", "\"Guard\" Morrow", "fake_guard", (0, 0), anim="Idle_Talking"), actor("g2", "\"Guard\"", "fake_guard", (1.4, 0.8), anim="Sword_Idle")],
          "duration": 160,
          "talk": {"lines": ["Halt! Keep's road toll. Twenty coins, by order of the castellan."],
                   "choices": [choice("Pay the toll (20)", cost=20, reply=["*they let you pass, snickering*"], tally={"cheated_by": 1}, outcome="paid"),
                               choice("The keep charges no tolls. You're no guards.", reply=["...Get 'em!"], hostile=True, outcome="exposed"),
                               choice("Show me the castellan's seal", reply=["The... seal. Yes. It's at home. With the... other seal. Twenty coins!"], end=False)]},
          "won": {"toast": "The fake guards run off, dropping a purse and a stolen keep tabard.", "reward": {"coins": 35, "xp": 50}, "rep": {"keep": 2}, "tally": {"guards_helped": 1}, "outcome": "beaten"}})

E.append({"id": "broken_bridge", "name": "The broken footbridge", "tier": "unusual", "category": "ambient", "where": "road", "kind": "spectacle", "handler": "broken_bridge",
          "actors": [actor("carp", "Carpenter Abe", "peasant", (2.5, 0), anim="Interact")], "duration": 200,
          "talk": {"lines": ["The planks gave way under a cart this morning. I can mend it with a second pair of hands. Or you'll have to go round by the ford."],
                   "choices": [choice("Lend a hand", repair=True, reply=["*an hour of sawing and hammering later*", "There! Good as new. Better. Here, take something for your trouble."], reward={"coins": 20, "xp": 40}, rep={"brickton": 2}, tally={"helped": 1}, outcome="repaired"),
                               choice("I'll go round", outcome="detour")]}})

E.append({"id": "escaped_horse", "name": "The runaway horse", "tier": "ordinary", "category": "ambient", "where": "road", "kind": "critters", "critter": "horse", "count": 1, "spread": 30.0, "lead": True, "duration": 240,
          "actors": [actor("owner", "Rosalind the Carter", "peasant_f", (0, 0), anim="Idle_Talking")],
          "talk": {"lines": ["My mare slipped her halter and ran off up the road. Bring her back? Just walk up to her; she'll follow anyone with a kind voice."]},
          "all_caught": {"lines": ["Clover! You wretch! *hugs the horse* Thank you, traveller."], "reward": {"coins": 25, "xp": 30}, "tally": {"helped": 1}, "outcome": "returned"},
          "timeout": {"toast": "The horse is nowhere to be found.", "outcome": "lost"}})

E.append({"id": "storyteller", "name": "A travelling storyteller", "tier": "ordinary", "category": "ambient", "where": "road", "kind": "talk",
          "actors": [actor("teller", "Grandmother Wisp", "storyteller", (0, 0), anim="Sit_Rest")], "props": [{"type": "campfire", "at": [0, 1.4]}], "duration": 160,
          "talk": {"lines": ["Sit, sit. A story for a coin, a rumour for two. Or listen for free and be poorer for it."],
                   "choices": [choice("A rumour (2 coins)", cost=2, rumour=True, end=False),
                               choice("A story", reply=["Once, before the Shattering, the lake was a valley with a village in it, and the village had a dam..."], lore="The Village Under the Lake", end=False),
                               choice("Goodbye", outcome="listened")]}})

E.append({"id": "odd_merchant", "name": "A merchant with odd wares", "tier": "unusual", "category": "ambient", "where": "road", "kind": "talk",
          "actors": [actor("seller", "Quill the Peddler", "merchant", (0, 0), anim="Idle_Talking")], "props": [{"type": "cart", "at": [2.2, 0.8]}], "duration": 200,
          "talk": {"lines": ["Rare things, rare prices, rare chances! Today only, then I'm gone."],
                   "choices": [choice("Two elixirs (40 coins)", cost=40, reward={"items": {"elixir": 2}}, reply=["Fresh from Frostmere, or near enough."], end=False),
                               choice("A starsteel ingot (90 coins)", cost=90, reward={"items": {"starsteel": 1}}, reply=["Fell from the sky, they say. Heavy for its size."], end=False),
                               choice("Just looking", outcome="browsed")]}})

E.append({"id": "disguised_bandit", "name": "A friendly stranger", "tier": "unusual", "category": "combat", "where": "road", "kind": "talk",
          "actors": [actor("str", "A smiling stranger", "traveller", (0, 0), anim="Idle_Talking")], "duration": 120,
          "talk": {"lines": ["Lovely day for it! Going far? I could walk with you a while. Safer in pairs, these roads."],
                   "choices": [choice("Walk together", reply=["*a hundred paces on, his smile goes away and his knife comes out*"], hostile=True, spawn_foes=1, outcome="ambushed"),
                               choice("Something's off about you", reply=["*his smile freezes* ...Clever one. Lads!"], hostile=True, spawn_foes=1, outcome="spotted", first_strike=True),
                               choice("I walk alone", reply=["*his smile stays, but his eyes don't*"], outcome="declined")]},
          "won": {"toast": "The stranger and his friends flee into the trees.", "reward": {"coins": 30, "xp": 45}, "outcome": "beaten"}})

E.append({"id": "abandoned_camp", "name": "An abandoned camp", "tier": "unusual", "category": "ambient", "where": "wild", "kind": "spectacle", "handler": "abandoned_camp", "duration": 300,
          "intro": "A camp off the path: a cold fire, a slashed tent. Nobody about."})

E.append({"id": "physician", "name": "A travelling physician", "tier": "ordinary", "category": "ambient", "where": "road", "kind": "talk",
          "actors": [actor("doc", "Doctor Amsel", "physician", (0, 0), anim="Idle_Talking")], "duration": 200,
          "talk": {"lines": ["Physician! Cuts stitched, fevers broken, teeth pulled. Reasonable rates."],
                   "choices": [choice("See to my wounds (12 coins)", cost=12, heal=True, reply=["*clean, quick, competent* There. Try not to do that again."], end=False),
                               choice("Remedies to go (2 potions, 25)", cost=25, reward={"items": {"potion": 2}}, reply=["Shake well."], end=False),
                               choice("Goodbye", outcome="visited")]}})

# ------------------------------------------------------------------ wilderness / supernatural
E.append({"id": "monster_territory", "name": "Monsters fighting", "tier": "unusual", "category": "combat", "where": "wild", "kind": "creatures", "mode": "fight",
          "groups": [["wolf", 2], ["boar", 2]], "duration": 60, "intro": "Snarling and squealing ahead: wolves and boars, fighting over ground."})

E.append({"id": "meteor_shower", "name": "Falling stars", "tier": "rare", "category": "supernatural", "where": "wild", "hours": [21, 28], "not_weather": ["rain", "storm", "fog", "snow"], "kind": "spectacle", "handler": "meteor",
          "duration": 120, "intro": "Streaks of light are crossing the sky... and one is coming down close!"})

E.append({"id": "ghost_procession", "name": "A ghostly procession", "tier": "rare", "category": "supernatural", "where": "wild", "hours": [22, 28], "kind": "procession", "ghost": True,
          "actors": [actor("p1", "A pale figure", "ghost", (0, 0)), actor("p2", "A pale figure", "ghost", (0.6, -1.6)), actor("p3", "A pale figure", "ghost", (-0.6, -3.2)),
                     actor("p4", "A pale figure", "ghost", (0.3, -4.8)), actor("p5", "The last mourner", "ghost", (0, -6.4))],
          "walk": 36.0, "speed": 0.6, "duration": 90, "sound": "spirit_whisper", "sound_every": 7.0, "vanish_radius": 4.0,
          "intro": "Lights in the trees. A line of pale figures is walking slowly through the dark.",
          "talk": {"talk_to": "p5", "lines": ["*a voice like wind in a chimney* We walk to the water. We always walk to the water. Have you seen our boats?"],
                   "choices": [choice("Where are you from?", reply=["The hall under the lake. Before the lake. *the figure is thinning*"], lore="The Pale Procession", outcome="spoke")]}})

E.append({"id": "whispering_trees", "name": "Whispering trees", "tier": "rare", "category": "supernatural", "where": "wild", "kind": "spectacle", "handler": "wisps", "duration": 240,
          "intro": "The leaves are whispering, though there's no wind. Little lights drift between the trunks, as if waiting for you."})

E.append({"id": "giant_beast", "name": "Something huge", "tier": "rare", "category": "supernatural", "where": "wild", "kind": "creatures", "mode": "cross",
          "groups": [["ice_troll", 1]], "elite": {"name": "The Old Wanderer", "scale": 2.3, "health": 4.0, "tint": [0.55, 0.6, 0.65]}, "duration": 120,
          "intro": "The ground shakes. Something enormous is walking across your path..."})

E.append({"id": "hunters_deer", "name": "The hunt", "tier": "ordinary", "category": "ambient", "where": "wild", "kind": "creatures", "mode": "hunt",
          "groups": [["deer", 1]], "actors": [actor("h1", "Huntsman Gil", "hunter", (-3, -4), anim="Bow_Aim"), actor("h2", "Huntress Ada", "hunter_f", (3, -5), anim="Bow_Aim")], "duration": 130, "give_up": 110,
          "zones": ["meadow", "glow"], "open_ground": 18.0,
          "caught_toast": "An arrow finds its mark: the hunters have their deer.", "caught_lines": ["Got her. Clean shot, she didn't suffer.", "Ada: We'll dress her here. There's a haunch in it if you're passing our way."],
          "escaped_toast": "The deer bounds away into the trees and is gone. The hunters curse.", "lost_toast": "The hunters stand about, scanning the ground. They've lost the trail.",
          "intro": "A deer bursts past, two hunters close behind it.",
          "won": {"talk_to": "h1", "lines": ["Clean kill! We'd have lost her in the trees. Take a share."], "reward": {"items": {"venison": 1}, "xp": 25}, "tally": {"helped": 1}, "outcome": "helped"}})

E.append({"id": "fish_thief", "name": "Fish thief!", "tier": "ordinary", "category": "funny", "where": "wild", "kind": "creatures", "mode": "thief", "needs": {"item_kind": "fish"},
          "groups": [["boar", 1]], "elite": {"name": "Snuffler", "tint": [0.5, 0.36, 0.25], "scale": 1.15}, "duration": 90,
          "intro": "A boar barges out of the brush, snatches a fish from your bag and bolts!"})

E.append({"id": "mysterious_altar", "name": "The waking altar", "tier": "rare", "category": "supernatural", "where": "wild", "kind": "spectacle", "handler": "altar", "duration": 200,
          "intro": "An old altar you'd taken for a boulder is glowing. Runes are lighting up, one by one."})

E.append({"id": "giant_footprints", "name": "Enormous footprints", "tier": "unusual", "category": "supernatural", "where": "wild", "kind": "spectacle", "handler": "footprints", "duration": 260,
          "intro": "Footprints in the ground, each longer than you are tall, leading away..."})

E.append({"id": "haunted_camp", "name": "A haunted camp", "tier": "rare", "category": "supernatural", "where": "wild", "hours": [21, 29], "kind": "spectacle", "handler": "haunted_camp", "duration": 240,
          "intro": "An empty camp, its fire burning blue. Someone is crying, very quietly, inside the tent."})

E.append({"id": "falling_tree", "name": "Timber!", "tier": "ordinary", "category": "ambient", "where": "road", "kind": "spectacle", "handler": "falling_tree", "duration": 150,
          "actors": [actor("cutter", "Woodcutter Bram", "woodcutter", (-5, 2), anim="Interact")],
          "intro": "A great crack, a groan of wood: a tree is coming down across the road!"})

E.append({"id": "moonfox", "name": "A moonfox", "tier": "rare", "category": "supernatural", "where": "wild", "hours": [19, 30], "kind": "creatures", "mode": "shy",
          "groups": [["deer", 1]], "elite": {"name": "Moonfox", "scale": 0.45, "tint": [0.6, 0.85, 1.0], "health": 0.5}, "approach": 4.0, "duration": 150,
          "intro": "Something small and silver is watching you from the grass. A moonfox: they say it's luck to get close to one.",
          "won": {"toast": "The moonfox sniffs your hand, then is gone. You feel lucky.", "reward": {"xp": 80, "items": {"glow_spore": 2}}, "outcome": "befriended"}})

E.append({"id": "migration", "name": "On the move", "tier": "unusual", "category": "ambient", "where": "wild", "kind": "creatures", "mode": "migrate",
          "groups": [["deer", 5]], "duration": 120, "intro": "A whole herd of deer is crossing the land, heading somewhere only they know."})

E.append({"id": "wandering_spirit", "name": "A spirit follows", "tier": "rare", "category": "supernatural", "where": "wild", "hours": [20, 30], "kind": "spectacle", "handler": "spirit_follow", "duration": 150,
          "intro": "A faint, cold light has started following you, keeping its distance."})

E.append({"id": "black_stag", "name": "The Black Stag", "tier": "legendary", "category": "legendary", "where": "wild", "hours": [21, 29], "kind": "spectacle", "handler": "black_stag", "duration": 300, "weight": 0.5,
          "intro": "", "shrine_reward": {"xp": 250, "items": {"stag_charm": 1}}})

# ------------------------------------------------------------------ Lantern Bay
E.append({"id": "message_bottle", "name": "Message in a bottle", "tier": "ordinary", "category": "ambient", "where": "bay", "kind": "spectacle", "handler": "bottle", "duration": 300})

E.append({"id": "sinking_boat", "name": "Boat sinking!", "tier": "unusual", "category": "ambient", "where": "bay", "kind": "spectacle", "handler": "sinking_boat", "duration": 150, "ignore_tally": True,
          "intro": "Out on the lake a fishing boat is going down, and its rower is shouting for help!",
          "rescued": {"lines": ["*coughing* Thank you... thank you. I'm Jory. My boat's gone, but... listen. Out past the Deep Water I saw an old wreck down there, months back. Never dared go down to it."],
                      "reward": {"coins": 25, "xp": 50}, "rep": {"bay": 3}, "tally": {"sailors_rescued": 1, "helped": 1}, "chain": {"id": "wreck", "stage": 1}, "outcome": "rescued"}})

E.append({"id": "wreck_dive", "name": "The old wreck", "tier": "unusual", "category": "ambient", "where": "bay", "kind": "spectacle", "handler": "wreck", "needs": {"chain": {"wreck": 1}}, "weight": 6, "duration": 900, "once": True,
          "intro": "Jory's words come back to you: an old wreck, down in the Deep Water."})

E.append({"id": "seagull_catch", "name": "Thieving gull", "tier": "ordinary", "category": "funny", "where": "bay", "kind": "spectacle", "handler": "gull", "needs": {"item_kind": "fish"}, "duration": 30})

E.append({"id": "fishing_contest", "name": "The fishing contest", "tier": "unusual", "category": "ambient", "where": "bay", "hours": [7, 18], "kind": "talk", "handler": "fishing_contest",
          "actors": [actor("org", "Harbourmaster Quint", "sailor", (0, 0), anim="Idle_Talking"), actor("rival", "Fisher Tobbe", "sailor", (2.0, 1.0), anim="Fish_Wait")], "duration": 420,
          "talk": {"lines": ["Fishing contest! Five coins to enter, five minutes on the clock, biggest catch wins the pot. Tobbe's already started, mind."],
                   "choices": [choice("Enter (5 coins)", cost=5, contest=True, reply=["Off you go! Biggest fish by the bell."], end=False), choice("Not today", outcome="declined")]}})

E.append({"id": "storm_warning", "name": "Storm coming", "tier": "ordinary", "category": "ambient", "where": "bay", "weather": ["cloudy", "rain", "storm"], "kind": "talk",
          "actors": [actor("f1", "Fisher Wenna", "sailor_f", (0, 0), anim="Interact"), actor("f2", "Fisher Dov", "sailor", (2.2, 0.6), anim="Interact")], "sound": "alarm_bell", "duration": 120,
          "intro": "A bell on the landing: the fishers are hauling their boats in ahead of a storm.",
          "barks": [["f1", "Storm's coming in off the peaks! Get them tied!"], ["f2", "Double knots, Wenna, double!"]],
          "talk": {"lines": ["Grab a rope! If the boats go, we don't eat this winter."],
                   "choices": [choice("Help tie the boats down", reply=["*rope burns, wet hands, a lot of shouting; the boats ride it out*", "We owe you, friend."], reward={"xp": 30}, rep={"bay": 3}, tally={"helped": 1}, outcome="helped", leave=["f1", "f2"]),
                               choice("Find shelter", tally={"ignored": 1}, outcome="ignored")]}})

E.append({"id": "debris_ashore", "name": "Wreckage on the shore", "tier": "ordinary", "category": "ambient", "where": "bay", "kind": "spectacle", "handler": "debris", "duration": 300,
          "intro": "Broken planks and a few crates have washed up on the shore."})

E.append({"id": "missing_sailor", "name": "A missing fisher", "tier": "unusual", "category": "ambient", "where": "bay", "kind": "spectacle", "handler": "missing_sailor", "duration": 600, "ignore_tally": True,
          "actors": [actor("wife", "Marta Fenn", "sailor_f", (0, 0), anim="Idle_Talking"), actor("kid", "Little Fenn", "child", (1.0, 0.4), anim="Idle")],
          "talk": {"lines": ["My husband Arlo took the skiff out at dawn and hasn't come back. Please, if you've a boat... he'd never stay out this long."]},
          "found": {"lines": ["*Arlo, soaked and sheepish, stranded on the rocks* Oar snapped. Been waving at gulls for hours. You're a sight, friend."], "reward": {"coins": 35, "xp": 60}, "rep": {"bay": 4}, "tally": {"sailors_rescued": 1, "helped": 1}, "outcome": "found"}})

E.append({"id": "water_singing", "name": "Singing on the water", "tier": "rare", "category": "supernatural", "where": "bay", "hours": [21, 28], "kind": "spectacle", "handler": "singing", "duration": 180,
          "intro": "From out on the dark water: singing. A woman's voice, wordless and very old."})

E.append({"id": "merchant_boat", "name": "A trader's boat", "tier": "unusual", "category": "ambient", "where": "bay", "hours": [8, 18], "kind": "talk",
          "actors": [actor("trader", "Captain Saffa", "sailor_f", (0, 0), anim="Idle_Talking")], "props": [{"type": "boat", "at": [2.5, 2.0]}], "duration": 300,
          "intro": "A trader's boat has tied up by the landing, low in the water with goods.",
          "talk": {"lines": ["From the far shore, with things you won't find in Brickton. Have a look."],
                   "choices": [choice("Fine rod (35 coins)", cost=35, reward={"items": {"fine_rod": 1}}, reply=["A good rod. Treat her well."], end=False),
                               choice("Bait, a big bundle (8 coins)", cost=8, reward={"items": {"bait_worms": 6}}, end=False),
                               choice("Pearl of the Deep (60 coins)", cost=60, reward={"items": {"lake_pearl": 1}}, reply=["Found in a lake mussel the size of my head."], end=False),
                               choice("Goodbye", outcome="browsed")]}})

E.append({"id": "otters", "name": "Otters at play", "tier": "unusual", "category": "ambient", "where": "bay", "kind": "critters", "critter": "otter", "count": 4, "still": False, "swim": True, "catch_radius": 0.0, "duration": 120,
          "intro": "A family of otters is playing in the shallows, rolling and squeaking."})

E.append({"id": "beacon_dark", "name": "The beacon's gone dark", "tier": "unusual", "category": "ambient", "where": "bay", "hours": [19, 28], "kind": "spectacle", "handler": "beacon", "duration": 400,
          "actors": [actor("pell", "Old Pell", "sailor", (0, 0), anim="Idle_Talking")],
          "talk": {"lines": ["The beacon on Heron Rock's gone out! Boats are still out there. Can you row over and see to it? Oil's in the box at its foot."]},
          "fixed": {"lines": ["*the beacon flares; out on the water, someone cheers*"], "reward": {"coins": 30, "xp": 50}, "rep": {"bay": 3}, "tally": {"helped": 1}, "outcome": "relit"}})

E.append({"id": "beach_party", "name": "A celebration on the shore", "tier": "unusual", "category": "ambient", "where": "bay", "hours": [16, 23], "not_weather": ["rain", "storm"], "kind": "talk",
          "actors": [actor("host", "Fisher Tobbe", "sailor", (0, 0), anim="Idle_Talking"), actor("d1", "Dancer", "peasant_f", (1.5, 1.2), anim="Dance"), actor("d2", "Dancer", "sailor", (-1.4, 1.4), anim="Dance"),
                     actor("m", "Piper", "bard", (0, 2.6), anim="Dance")], "props": [{"type": "campfire", "at": [0, 4.0]}], "sound": "lute", "sound_every": 3.5, "crowd": 3, "duration": 180,
          "intro": "Music and woodsmoke on the shore: the fishers are celebrating a good season.",
          "talk": {"lines": ["Best haul in ten years! Eat, drink, dance badly. That's the rules."],
                   "choices": [choice("Have some grilled fish", reward={"items": {"grilled_fish": 1}}, reply=["Mind the bones!"], rep={"bay": 1}, end=False),
                               choice("Dance", reply=["*you dance badly, as is the rule; there's cheering*"], dance=True, rep={"bay": 1}, end=False),
                               choice("Enjoy the music", outcome="joined")]}})

E.append({"id": "unmanned_boat", "name": "The empty boat", "tier": "rare", "category": "supernatural", "where": "bay", "hours": [19, 29], "kind": "spectacle", "handler": "unmanned_boat", "duration": 400,
          "intro": "A small boat is drifting in towards the landing. A lantern burns in its bow. There is nobody aboard."})

# ------------------------------------------------------------------ combat & danger
E.append({"id": "wanted_criminal", "name": "Wanted: Red Arlo", "tier": "unusual", "category": "combat", "where": "road", "kind": "hostile",
          "foes": [{"preset": "bandit", "name": "Red Arlo", "at": [0, 0], "hp": 2.0, "power": 1.3, "outfit": "outlaw"}],
          "intro": "You know that face from the notice board: Red Arlo, wanted for robbery. He's seen you too.",
          "won": {"toast": "Red Arlo yields. The keep pays the bounty when you're next by.", "reward": {"coins": 80, "xp": 100}, "rep": {"keep": 3, "brickton": 2}, "tally": {"bounties": 1}, "outcome": "caught"}})

E.append({"id": "mercenaries", "name": "Mercenaries recruiting", "tier": "unusual", "category": "combat", "where": "road", "kind": "talk",
          "actors": [actor("cap", "Captain Durst", "mercenary", (0, 0), anim="Idle_Talking"), actor("m1", "Mercenary", "mercenary", (1.6, 0.8), anim="Sword_Idle")],
          "duration": 260,
          "talk": {"lines": ["We're clearing a wolf den over the hill. Pay's by the head. Want in?"],
                   "choices": [choice("I'm in", job={"groups": [["wolf", 4]], "allies": ["cap", "m1"], "reward": {"coins": 50, "xp": 70}, "lines": ["Good work. You fight like you mean it. Here's your cut."]}, reply=["Follow us, and stay out of my way."], end=False),
                               choice("Not my kind of work", outcome="declined")]}})

E.append({"id": "rival_warrior", "name": "A rival", "tier": "unusual", "category": "combat", "where": "anywhere", "kind": "talk", "needs": {"tally": {"duels_won": 1}},
          "actors": [actor("riv", "Saskia Thorne", "swordswoman", (0, 0), anim="Taunt")], "duration": 160,
          "talk": {"lines": ["So you're the one who beat Kael. I've been looking for you. Shall we see who's better?"],
                   "choices": [choice("Let's see", duel={"preset": "swordsman", "hp": 2.0, "power": 1.25, "speed": 1.15, "reward": {"coins": 60, "xp": 120}, "tally": {"duels_won": 1},
                                                      "lines": ["*breathing hard* ...Next time, it's mine."]}),
                               choice("I've nothing to prove", reply=["Afraid? Fine. I'll find you again."], outcome="declined")]}})

E.append({"id": "caravan_guard", "name": "A merchant hires a guard", "tier": "unusual", "category": "combat", "where": "road", "kind": "talk",
          "actors": [actor("m", "Merchant Pella", "merchant_f", (0, 0), anim="Idle_Talking")], "props": [{"type": "wagon", "at": [2.4, 0.6]}], "duration": 300,
          "talk": {"lines": ["I've a wagon to get through bandit country. Walk with me as far as the next bend and I'll pay you well."],
                   "choices": [choice("I'll guard you", escort={"ambush_after": 25, "foes": 2, "reward": {"coins": 55, "xp": 70}, "lines": ["We made it! You earned every coin."]}, reply=["Wonderful. Stay close."], end=False),
                               choice("Not today", outcome="declined")]}})

E.append({"id": "hostage", "name": "Hostage!", "tier": "unusual", "category": "combat", "where": "road", "kind": "hostile",
          "actors": [actor("hostage", "Tomas the Miller", "peasant", (2.0, 2.4), anim="Kneel_Pray")],
          "foes": [{"preset": "bandit", "name": "Bandit", "at": [0, 1.0]}, {"preset": "bandit", "name": "Bandit", "at": [3.5, 0.8]}],
          "intro": "\"One step closer and the miller gets it!\" Bandits have a man on his knees at the roadside.",
          "won": {"talk_to": "hostage", "lines": ["I thought I was dead. I thought... thank you. Here, the mill's takings, they can't have them."], "reward": {"coins": 50, "xp": 70}, "rep": {"brickton": 3}, "tally": {"helped": 1}, "outcome": "freed"}})

E.append({"id": "knights_honour", "name": "A matter of honour", "tier": "unusual", "category": "combat", "where": "road", "kind": "brawl", "swords": True,
          "actors": [actor("a", "Sir Corvin", "knight", (-1.2, 0)), actor("b", "Sir Aldous", "knight_b", (1.2, 0))], "pairs": [["a", "b"]], "duration": 90,
          "intro": "Steel rings on the road: two knights are duelling over some point of honour.",
          "talk": {"talk_to": "a", "lines": ["He insulted my lady's horse! Stand aside!", "Aldous: I said it had SPIRIT!"],
                   "choices": [choice("Settle it with words", reply=["*you point out that 'spirited' is a compliment. They consider this. They embrace, a little awkwardly*"], rep={"keep": 2}, tally={"helped": 1}, outcome="peace", end_brawl=True),
                               choice("Second Sir Aldous", duel={"vs": "a", "preset": "knight", "hp": 1.5, "power": 1.1, "reward": {"coins": 30, "xp": 60}, "tally": {"duels_won": 1}, "lines": ["*Sir Corvin yields* Honour is satisfied. Barely."]}),
                               choice("Watch", outcome="watched", end=False)]}})

E.append({"id": "wounded_soldier", "name": "A wounded soldier", "tier": "unusual", "category": "ambient", "where": "road", "kind": "talk",
          "actors": [actor("sol", "Corporal Fenwick", "soldier", (0, 0), anim="Sit_Rest")], "duration": 200, "ignore_tally": True,
          "talk": {"lines": ["Ambushed... the patrol scattered. This letter has to reach Captain Harlan. Please. I can't walk."],
                   "choices": [choice("I'll take it", reward={"items": {"sealed_letter": 1}}, deliver={"to": "captain", "item": "sealed_letter", "reward": {"coins": 45, "xp": 60}, "rep": {"keep": 3},
                                                                                                      "lines": ["*breaks the seal, reads, goes pale* Fenwick's patrol... thank you. I'll send riders at once."]},
                                       reply=["Thank you... tell him the north road, the old mill..."], tally={"helped": 1}, outcome="took_letter"),
                               choice("I can't", tally={"ignored": 1}, outcome="refused")]}})

E.append({"id": "battlefield", "name": "After the battle", "tier": "unusual", "category": "combat", "where": "wild", "kind": "spectacle", "handler": "battlefield", "duration": 300,
          "actors": [actor("w1", "A wounded guardsman", "soldier", (0, 0), anim="Sit_Rest"), actor("w2", "A wounded guardswoman", "soldier_f", (3.0, 1.5), anim="Sit_Rest")],
          "intro": "Broken spears, a torn banner, churned ground. There was a fight here, and some are still lying in the grass."})

E.append({"id": "night_raid", "name": "Night raid", "tier": "unusual", "category": "combat", "where": "town", "hours": [22, 28], "kind": "hostile",
          "foes": [{"preset": "bandit", "name": "Raider", "at": [-2, 2]}, {"preset": "bandit", "name": "Raider", "at": [1, 3]}, {"preset": "bandit", "name": "Raider", "at": [3, 1]}],
          "props": [{"type": "sacks", "at": [0, 4]}], "sound": "alarm_bell",
          "intro": "Shouts in the dark and a bell: raiders are carrying off the village's grain!",
          "won": {"toast": "The raiders drop the sacks and run. Brickton won't forget this.", "reward": {"coins": 40, "xp": 80}, "rep": {"brickton": 4}, "tally": {"helped": 1}, "outcome": "repelled"}})

E.append({"id": "bounty_hunters", "name": "Bounty hunters", "tier": "unusual", "category": "combat", "where": "anywhere", "kind": "hostile", "needs": {"notoriety": 3},
          "foes": [{"preset": "bandit", "name": "Bounty Hunter", "at": [-1.5, 0], "hp": 1.4, "outfit": "hunter_bounty"}, {"preset": "bandit", "name": "Bounty Hunter", "at": [1.5, 0.5], "hp": 1.4, "outfit": "hunter_bounty"}],
          "intro": "\"There's a price on your head, friend. Come quietly.\" Two armed hunters block your way.",
          "won": {"toast": "The bounty hunters give up on you. For now.", "reward": {"xp": 70}, "outcome": "fought_off"}})

# ------------------------------------------------------------------ legendary
E.append({"id": "wandering_knight", "name": "The Wandering Knight", "tier": "legendary", "category": "legendary", "where": "road", "kind": "talk", "handler": "wandering_knight", "weight": 1.0, "min_level": 3,
          "actors": [actor("knight", "The Wandering Knight", "black_knight", (0, 0), anim="Sword_Idle")], "duration": 240,
          "talk": {"lines": ["*the voice inside the helm is calm* I have walked this road longer than your keep has stood. Test yourself against me."],
                   "choices": [choice("Draw your sword", duel={"preset": "knight", "hp": 3.0, "power": 1.5, "speed": 1.2, "block": 0.5, "counter": 0.5, "legend": True,
                                                            "reward": {"xp": 300, "coins": 100}, "tally": {"duels_won": 1, "knight_beaten": 1}, "lines": ["*the knight kneels, and as you watch, the armour is empty, and then it is gone*"]}),
                               choice("Bow and walk on", reply=["*the knight bows back, and is gone between one step and the next*"], outcome="declined", vanish=True)]}})

E.append({"id": "blood_moon", "name": "The Blood Moon", "tier": "legendary", "category": "legendary", "where": "anywhere", "hours": [21, 26], "not_weather": ["rain", "storm", "snow"], "kind": "spectacle", "handler": "blood_moon", "weight": 1.0, "min_level": 2,
          "intro": "The moon is rising red. Every animal on the island has gone quiet.", "reward": {"xp": 250, "coins": 80, "items": {"blood_moon_shard": 1}}})

E.append({"id": "sky_shadow", "name": "The Sky Shadow", "tier": "legendary", "category": "legendary", "where": "anywhere", "hours": [8, 18], "kind": "spectacle", "handler": "sky_shadow", "weight": 1.0, "duration": 45,
          "intro": "A shadow slides over the land, wider than the keep. Something is flying overhead."})

E.append({"id": "forgotten_village", "name": "The Forgotten Village", "tier": "legendary", "category": "legendary", "where": "caldor", "hours": [21, 29], "kind": "spectacle", "handler": "forgotten_village", "weight": 1.0,
          "intro": "Lights in the ruins of Caldor. Smoke from chimneys that fell a hundred years ago. There are people in the streets."})

E.append({"id": "ghost_ship", "name": "The Ghost Ship", "tier": "legendary", "category": "legendary", "where": "bay", "kind": "spectacle", "handler": "ghost_ship", "weight": 1.0, "needs": {"fog_or_night": True},
          "intro": "Out of the fog over the Deep Water: masts. A ship, on a lake that's never held anything bigger than a skiff."})

# ------------------------------------------------------------------ the island's older events, now scheduled by the director
for fid, tier, cat, where in [("raid", "unusual", "combat", "anywhere"), ("hub_raid", "unusual", "combat", "anywhere"), ("merchant", "ordinary", "ambient", "anywhere"),
                              ("rare", "rare", "combat", "anywhere"), ("crystal_surge", "unusual", "supernatural", "anywhere"), ("volcanic", "unusual", "supernatural", "anywhere"),
                              ("traveller", "ordinary", "ambient", "anywhere")]:
    E.append({"id": "feature_" + fid, "name": fid, "tier": tier, "category": cat, "where": where, "kind": "feature", "feature": fid})
for eid, tier, cat in [("bandits", "ordinary", "combat"), ("patrol", "ordinary", "ambient"), ("traveller", "ordinary", "ambient")]:
    E.append({"id": "encounter_" + eid, "name": eid, "tier": tier, "category": cat, "where": "road", "kind": "encounter", "encounter": eid})

DATA = {
    "_comment": "World Director (scripts/world_director.gd): every = seconds between chances to start something (scaled by the Event frequency setting); tiers = how often each kind of event comes up among those that fit (70% ordinary, 20% unusual, 10% rare; legendary ones share the rare slot and are much rarer still); cooldown = seconds before the same event can come again (default); max_actors caps the people one event can bring. Events are written by tools/content/build_world_events.py.",
    "every": [90, 200],
    "frequency": {"low": 2.2, "normal": 1.0, "high": 0.55, "chaotic": 0.22},
    "tiers": {"ordinary": 70, "unusual": 20, "rare": 8, "legendary": 2},
    "cooldown": 900,
    "max_actors": 8,
    "spawn_distance": [11, 18],
    "leave_distance": 90,
    "town_radius": 75,
    "bay_radius": 85,
    "memory": {
        "titles": [{"tally": "duels_won", "need": 3, "title": "the Duelist"}, {"tally": "sailors_rescued", "need": 2, "title": "Friend of the Fishers"},
                   {"tally": "monsters", "need": 30, "title": "the Beast-slayer"}, {"tally": "helped", "need": 8, "title": "the Good Neighbour"},
                   {"tally": "contest_wins", "need": 3, "title": "the Tavern Champion"}, {"tally": "stole", "need": 3, "title": "the Light-Fingered"},
                   {"tally": "knight_beaten", "need": 1, "title": "Knight-breaker"}],
        "reactions": {
            "kid_title": ["It's %s! Show us your sword! Please please please!"],
            "title": ["Good day to you, %s."],
            "guard_friend": ["Ho there, friend of the garrison. Quiet watch so far.", "Good to see you. The lads still talk about the help you gave us."],
            "tavern_tease": ["Back for another drinking lesson? Ha!", "Careful, they'll have you under the table again!"],
            "fisher_friend": ["You're the one who pulled Jory out of the lake! Drinks are on the fishers.", "The bay looks after its own, and you're one of ours now."],
            "hunter_respect": ["I've heard the count of what you've put down. You'd make a hunter yet.", "The beasts are thinner on the ground since you came. Good."],
            "merchant_wary": ["*keeps a hand on the till while you're near*", "Just looking, is it? I'll be watching."],
            "ignored": ["Hm. Heard you walked past folk in trouble out on the road.", "Some say you only help when there's coin in it."],
            "helped": ["You're the one who's been helping folk! Good to have you about.", "Word gets round, you know. Good word, about you."]},
        "gift_after_helped": 4, "gift_chance": 0.12,
        "gifts": [["bread", "Here, fresh this morning. For all you've done."], ["potion", "Take this. You'll need it more than me, the way you go about."], ["apple", "An apple! For the hero. Go on."]]},
    "events": E,
}

if __name__ == "__main__":
    OUT.write_text(json.dumps(DATA, indent=1, ensure_ascii=False) + "\n")
    print("wrote", OUT, len(E), "events")
