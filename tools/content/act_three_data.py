"""Writes game/data/act_three.json: the people of act 3, where the quests have them at each step, and every word that
isn't in the quests themselves (act3_pride.py).    python3 tools/content/act_three_data.py"""
import json
import os

d = {}
d["_comment"] = "Act 3, 'Pride' (scripts/act_three.gd), written by tools/content/act_three_data.py. Design: design/narrative/act-3-pride.md. Places: ['fort', x, z, degrees, clip] is the palace-fort's own plan (0 degrees looks out of its main gate), ['court', x, y, ...] the Weighing Court's (0 looks at the treasury), ['foundry', x, y, ...], ['jharna', x, z, ...], ['camp', x, y, ...]; a name is a spot of act_three.gd's. '@id words' is said by that person, '@- words' by nobody, {id: words} by the first of those who is with you. {coins}: what is in your purse; {farm}: farmboy or farmgirl."


def desert(g, seed, jacket=None, pants=None, sash=None, turban=None, acc=None, **k):
    o = {"model": g, "from": "desert", "seed": seed}
    for n, v in (("jacket", jacket), ("pants", pants), ("sash", sash), ("turban_color", turban), ("accessories", acc)):
        if v is not None:
            o[n] = v
    o.update(k)
    return o


d["people"] = {
    "osei": {"name": "Osei", "cast": "OSEI", "walk_speed": 1.6, "seed": 7310, "lines": ["What?"]},
    "asare": {"name": "Asare", "cast": "ASARE", "walk_speed": 1.5, "seed": 7320, "lines": ["Listen."]},
    "scholar": {"name": "Aldric", "cast": "ALDRIC", "staff": True, "talk_side": 1, "walk_speed": 1.1, "lines": ["I'm only looking. It's what I do."]},
    "boy": {"name": "The boy", "cast": "BOY", "scale": 0.68, "walk_speed": 1.0, "seed": 7401, "lines": ["You're standing in my light."]},
    "soneri": {"name": "Jagat Soneri", "cast": "SONERI", "walk_speed": 1.0, "seed": 7402, "lines": ["My dear friend. You look well. Two gold better than yesterday."]},
    "veer": {"name": "Raja Veer Kesar", "walk_speed": 1.2, "seed": 7403, "lines": ["..."],
             "outfit": desert("male", 7403, [0.46, 0.05, 0.07], [0.80, 0.74, 0.60], [0.74, 0.50, 0.10], [0.62, 0.05, 0.08], ["safa", "waistcoat"], hair=[0.06, 0.05, 0.05], beard=True)},
    "ila": {"name": "Ila", "walk_speed": 1.5, "seed": 7404, "scale": 0.70, "lines": ["I can stand on one leg for four hundred. Papa can only do ninety."],
            "outfit": desert("female", 7404, [0.72, 0.30, 0.06], None, [0.80, 0.60, 0.16], None, [], bareheaded=True, child=True, big_head=1.22, hair=[0.05, 0.04, 0.04])},
    "zeenat": {"name": "Zeenat", "walk_speed": 1.2, "seed": 7405, "lines": ["Mind the ladle."],
               "outfit": desert("female", 7405, [0.46, 0.16, 0.08], [0.20, 0.15, 0.12], [0.30, 0.20, 0.13], None, ["apron"], bareheaded=True, apron_color=[0.24, 0.16, 0.11], hair=[0.20, 0.19, 0.19])},
    "kg_havildar": {"name": "Havildar Bhim", "walk_speed": 1.2, "seed": 7406, "lines": ["Straight on through both gardens, and up the steps. He slept very well."],
                    "outfit": desert("male", 7406, [0.52, 0.07, 0.07], [0.70, 0.64, 0.52], [0.10, 0.09, 0.09], [0.52, 0.07, 0.07], ["turban"], beard=True)},
    "kg_sentry": {"name": "Guard", "walk_speed": 1.2, "seed": 7407, "lines": ["He slept very well.", "I'm not allowed to look tired."],
                  "outfit": desert("male", 7407, [0.52, 0.07, 0.07], [0.70, 0.64, 0.52], [0.10, 0.09, 0.09], [0.52, 0.07, 0.07], ["turban"])},
    "kg_diwan": {"name": "The chamberlain", "walk_speed": 1.0, "seed": 7408, "lines": ["His Majesty is considering it."],
                 "outfit": desert("male", 7408, [0.16, 0.18, 0.36], [0.78, 0.74, 0.64], [0.74, 0.50, 0.12], [0.80, 0.76, 0.66], ["safa", "shawl"], beard=True)},
    "kg_court1": {"name": "A lady of the court", "walk_speed": 1.0, "seed": 7409, "lines": ["He's never looked better, has he? ...Has he?"], "outfit": desert("female", 7409, [0.40, 0.08, 0.30])},
    "kg_court2": {"name": "A nobleman", "walk_speed": 1.0, "seed": 7411, "lines": ["I asked him for a bridge in April. I take it as a yes."], "outfit": desert("male", 7411, [0.72, 0.52, 0.14], [0.78, 0.74, 0.64], [0.42, 0.06, 0.08], [0.08, 0.30, 0.32], ["safa"])},
    "kg_mali": {"name": "The gardener", "walk_speed": 0.9, "seed": 7412, "lines": ["The roses don't know. I envy them.", "I was here before the treasurer. I water, I don't look up."], "outfit": desert("male", 7412, None, None, None, None, ["turban"])},
    "bid_west": {"name": "The guest from the west", "walk_speed": 1.2, "seed": 7413, "lines": ["I was told there would be shade."], "outfit": {"model": "female", "costume": "folk_f", "jacket": [0.13, 0.22, 0.14], "pants": [0.2, 0.17, 0.13], "hair": [0.36, 0.26, 0.17], "skin": 0, "accessories": []}},
    "bid_east": {"name": "The guest from the isles", "walk_speed": 1.2, "seed": 7414, "lines": ["..."], "outfit": {"model": "male", "costume": "kimono_m", "from": "east", "jacket": [0.12, 0.15, 0.25], "pants": [0.12, 0.12, 0.14], "sash": [0.5, 0.45, 0.35], "hair": [0.06, 0.05, 0.05], "skin": 1, "accessories": []}},
    "bid_sea": {"name": "The sea captain", "walk_speed": 1.2, "seed": 7415, "lines": ["Sea view. Ha."], "outfit": {"model": "female", "costume": "folk_coat", "jacket": [0.07, 0.13, 0.18], "pants": [0.12, 0.10, 0.09], "hair": [0.42, 0.40, 0.38], "skin": 1, "accessories": ["hat"], "hat_color": [0.09, 0.08, 0.08]}},
    "bid_south": {"name": "Opanyin Badu", "walk_speed": 0.9, "seed": 7416, "lines": ["It's a long road, and I walked it."], "outfit": {"model": "male", "from": "south", "costume": "folk_m", "jacket": [0.40, 0.22, 0.10], "pants": [0.22, 0.17, 0.12], "hair": [0.70, 0.69, 0.67], "skin": 3, "beard": True, "accessories": []}},
    "kg_son": {"name": "Farid", "walk_speed": 1.4, "seed": 7417, "lines": ["It was like being very sure of something."], "outfit": desert("male", 7417, [0.55, 0.45, 0.30], None, None, None, [], bareheaded=True, hair=[0.06, 0.05, 0.05])},
}

ALL3 = ["eleven_silver", "dont_mention", "barefoot_boy", "drivers_seat", "the_auction", "who_pays"]
PALACE = {"kg_havildar": ["fort", 2.6, 87.4, 8, "Hands_Behind"], "kg_sentry": ["fort", -2.8, 87.0, -6, "Arms_Folded"], "kg_mali": ["fort", 9.5, 47.0, 140, "Interact"]}
COURT = {"kg_diwan": ["fort", -2.9, -25.4, 60, "Hands_Behind"], "kg_court1": ["fort", 2.6, -21.0, 170, "Stand_Clasp"], "kg_court2": ["fort", -2.4, -19.6, 190, "bowing"]}
BEFORE = ["road", "tags", "twins", "camp"]
d["posts"] = [
    # (before act 3 the palace has a gate guard and a gardener already, and nobody lets you in to see why)
    {"at": PALACE},
    # 1
    {"quest": "eleven_silver", "steps": ["twins"], "at": {"osei": "osei_first", "asare": "asare_first"}},
    # 2
    {"quest": "dont_mention", "steps": ["gate", "court"], "at": {"ila": "ila_hiding"}},
    {"quest": "dont_mention", "steps": ["tea"], "at": {"soneri": "tea_soneri", "ila": "ila_hiding"}},
    {"quest": "dont_mention", "steps": ["ila"], "at": {"ila": "ila_sleeve"}},
    {"quest": "dont_mention", "steps": ["zeenat", "sparrow"], "at": {"ila": ["fort", 1.8, 3.2, 20, "Idle"]}},
    # 3
    {"quest": "barefoot_boy", "steps": ["prints", "rim", "boy"], "at": {"boy": "last_step"}},
    {"quest": "barefoot_boy", "steps": ["camp"], "at": {"scholar": ["camp", 2.7, -2.0, 0, "Staff_Idle"]}},
    {"quest": "barefoot_boy", "at": {"ila": ["fort", 1.8, 3.2, 20, "Idle"]}, "steps": ["prints", "rim", "boy", "camp"]},
    # 4
    {"quest": "drivers_seat", "at": {"ila": ["fort", 1.8, 3.2, 20, "Idle"], "scholar": ["camp", 2.7, -2.0, 0, "Staff_Idle"]}, "steps": ["ila", "climb", "seat", "touch", "paid"]},
    # 5
    {"quest": "the_auction", "steps": ["zeenat"], "at": {"scholar": ["camp", 2.7, -2.0, 0, "Staff_Idle"], "ila": ["fort", 1.8, 3.2, 20, "Idle"]}},
    {"quest": "the_auction", "steps": ["guests"], "at": {"soneri": ["court", 0.0, 15.4, 180, "Idle"], "bid_west": ["court", -5.2, 8.6, 20, "Idle"], "bid_east": ["court", 5.0, 9.0, -20, "Arms_Folded"], "bid_sea": ["court", -7.4, 11.2, 40, "Stand_Hip"],
                                                                "bid_south": ["court", 7.6, 11.6, -45, "Idle"], "scholar": ["court", 3.0, 6.4, -12, "Staff_Idle"], "zeenat": ["court", -16.8, 3.0, 70, "Arms_Folded"], "ila": ["court", -17.4, 4.6, 70, "Idle"]}},
    {"quest": "the_auction", "steps": ["fight"], "at": {"soneri": ["court", 0.0, 15.4, 180, "Idle"], "zeenat": ["court", -20.8, 3.0, 90, "Arms_Folded"], "ila": ["court", -21.2, 4.2, 90, "Idle"]}},
    # 6
    {"quest": "who_pays", "steps": ["hall", "decide"], "at": {"soneri": "beaten", "zeenat": ["court", -5.6, 24.4, -110, "Idle"], "ila": ["court", 1.7, 7.8, 200, "Idle"], "scholar": ["court", 5.8, 21.2, 20, "Staff_Idle"]}},
    {"quest": "who_pays", "steps": ["king"], "at": {"veer": ["fort", 0.4, -10.8, 0, "Idle"], "ila": ["fort", 1.6, -10.2, -20, "Idle"]}},
    {"after": "who_pays", "at": {"veer": ["fort", 0.4, -10.8, 0, "Hands_Behind"], "ila": ["fort", 1.8, 3.2, 20, "Idle"]}},
    {"quest": "who_pays", "steps": ["letter"], "at": {"veer": ["fort", 0.4, -10.8, 0, "Hands_Behind"], "ila": ["fort", 1.8, 3.2, 20, "Idle"], "scholar": ["camp", 2.7, -2.0, 0, "Staff_Idle"]}},
    {"is": ["pride", "you"], "at": {"soneri": ["jharna", -4.2, 3.2, 80, "Interact"]}},
    {"if": "pride_done", "at": {"zeenat": "furnace", "kg_son": ["foundry", 2.6, 0.9, 200, "Interact"]}},
    # the rest of the time
    {"at": dict(COURT, veer="throne", zeenat="furnace")},
]

d["near"] = {"twins": [["barefoot_boy", ["prints", "rim", "boy"], "jharna_road"]]}

d["scenes"] = {
    # ---- 1
    "caravan": ["@elara Why aren't they moving?",
                "@- Three camels, two drivers and a dog stand on the road in the evening light. All of them shine a little too much.",
                {"kaizen": "Don't touch anything yet.", "elara": "...That's not brass."}],
    "twins": ["@osei Hands! Let me see your hands! Which one of you did this?",
              "@asare They've only just got here, Osei. The dust is still moving behind them.",
              "@osei That's what somebody would do who did this!",
              "@elara We're reading the *labels*. You're pointing a gun at a woman who is reading a label.",
              "@osei ...It isn't cocked.",
              "@asare It is.",
              "@osei It is now."],
    "twins_ask": ["@asare I'm Asare. That's my brother. He's quicker than I am. It isn't always an advantage.",
                  "We're from Kwaeso. We've followed a trail for three weeks. A child's feet, bare. Nothing grows in them.",
                  "@osei I want to shoot it. He wants to ask it what it is. What do *you* want?"],
    "twins_1": ["@osei Ha! See? See? I like this one.", "@asare Hm."],
    "twins_2": ["@asare Thank you. That's what I've been saying since the river.", "@osei Two of them. Wonderful."],
    "twins_3": ["@osei Ha! ...That's a good question, actually.", "@asare It is. It's the best one so far."],
    "twins_after": ["@asare This isn't the child's work, though. A child doesn't write receipts.",
                    "@osei We've got a fire going, up by the dry river. There's goat. Bring your labels."],
    "camp": ["@osei Sit, sit. Not there, that's Asare's. Not there, that's mine.",
             "@asare Every trader on this road says the same. They stopped at Kesargarh, and a kind man asked them in for tea.",
             "@elara And they paid with a kind man's coins. Have you looked at these? They're warm. I don't like it.",
             {"kaizen": "Four can watch a camp better than two. And two can walk into a palace better than five."},
             "@osei So we take turns! Whoever's bored goes with you. I'm bored now."],
    # ---- 2
    "court": ["@kg_diwan Visitors, Majesty! From the west. They ask how Your Majesty slept.",
              "@- On the throne sits a man of solid gold, leaning forward a little, with his mouth open. There is a fly on his nose.",
              "@kg_diwan His Majesty slept very well.",
              "@kg_court1 So good to see him up.",
              "@kg_court2 He was a little short with me yesterday. But that's a king for you.",
              {"osei": "He's... Why is nobody...", "elara": "That's a... Nobody's going to say it, are they.", "asare": "They're all afraid. Every one of them. You can smell it.", "kaizen": "Bow."}],
    "soneri_in": ["@soneri There you are! You must be parched. Nobody ever thinks of tea. They come all this way and people show them carpets.",
                  "@soneri Jagat Soneri. I look after the money, such as it is. Come out of the draught. The west gallery, by the roses."],
    "tea": ["@soneri Cardamom, from Jharna. The last of it. No, no, sit, it's paid for. Everything here is paid for.",
            "@soneri You've {coins} coins on you. One of them's clipped. I'm sorry, it's a habit. I can't not see it.",
            {"osei": "And him? What's he worth?", "elara": "And people? Do you see that too?", "asare": "Do you see it with people?", "kaizen": "And people."},
            "@soneri Oh, people most of all! It's the kindest thing you can do for a man. Nobody ever tells them. They lie awake.",
            "@soneri That guard at the gate: three gold, nine silver. He'd be so pleased. The cook, five. She thinks she's worth two.",
            "@soneri And you... how odd. It won't say. It only says 'not finished'. I've never had that before.",
            "@soneri You must come to my auction! Seven... no, a few days from now, at noon. I'm selling something I can't use.",
            "@soneri Do finish your tea. It would be a pity. Two copper the cup."],
    "tea_ila": ["@- Somebody has got hold of your sleeve."],
    "sparrow": ["@- You put it on the coals. For a moment it is only a very small, very expensive bird.",
                "@- Then there is a sound like ice on a river. A crack runs round it, and there is a light in the crack.",
                "@zeenat Gold doesn't do that. Gold has never in its life done that."],
    "sparrow_free": ["@zeenat ...There you go. Third one. I count them out.",
                     "@zeenat So that's his secret. It isn't gold at all. It's only what he *says*. And it can't bear the heat.",
                     "@zeenat I can't put my boy in a furnace, though. Can I. Somebody has to make that man take back a price."],
    # ---- 3
    "rim": ["@osei There. That's a town. Where's everybody?",
            "@asare Gone, or paid. Look at the well. It went dry in one night, they said. I thought that was just talk.",
            "@- A long way down, on the last step, sits a boy in a dark blue coat. He is swinging his feet.",
            "@osei That's him. That's *it*. ...It's humming."],
    "boy": ["@boy You're standing in my light. ...No, stay. I like the shape of it.",
            "@asare Are you here on your own?",
            "@boy There used to be lots of people. They keep leaving. Is there anything to eat? I had nine bowls once.",
            "@osei Asare. Look at the dust round his feet.",
            "@asare I'm looking. He's a child, Osei.",
            "@boy You came all this way after me! Nobody's done that for ages. Shall I show you something? It's under here. It's still warm.",
            "@osei Three weeks. Not a leaf, not a beetle. The well's dead. The *flies* are dead. Get away from it, Asare.",
            "@asare Osei. Don't."],
    "shot": ["@asare ...What have you done.",
             "@osei I... You saw its feet. You saw the...",
             "@asare He was a child. Osei. He was *showing* us something.",
             "@elara Let me through. Let me... No. No, there's nothing I can do for that."],
    "behind": ["@boy That was rude."],
    "bullet": ["@elara His forehead. There's a hole in his... He's *talking*.",
               "@kaizen I was watching him. I didn't see him move.",
               "@boy No, it was! I was going to show you a stone.",
               "@boy Oh, but *look* at this. It isn't even lead. You put a bit of yourself in it. Does everybody do that now?",
               "@boy It almost hurt! Do you know how long it's been since anything almost hurt?",
               "@osei Get away from my brother.",
               "@boy How long did I sleep? No, don't tell me, I'll guess. Is there still a king? Is he any good? They do wear out.",
               "@boy I'll call you Gunslinger. Hold still, Gunslinger. This is so that I'll know you again."],
    "struck": ["@asare OSEI!",
               "@boy And you're the one with fur in him! Wonderful. I'd have brought a stick.",
               "@boy I can't stay, though. I'm still regaining my strength. It's very boring. Everything's so far away with legs like these.",
               "@boy {farm}. You're the one who's picking them all up, aren't you? Don't stop. It's so nice when somebody tidies."],
    "gone": ["@osei ...I can't see. Asare. Is it deep?",
             "@asare It's long. It isn't deep. Hold still. ...It isn't bleeding. Why isn't it bleeding?",
             "@osei I shot a child.",
             "@elara Don't touch it. Any of you. I want a fire, and water that isn't from here.",
             "@asare You heard her. And I don't know what you shot, but it wasn't a child. Come on. Up. Lean on me."],
    "scar": ["@elara Let me see. Sit. No, look at the fire, not at me.",
             "@elara I've washed it, I've sung at it, and I've used words my grandmother didn't teach me. It just stays there. Like ink.",
             "@osei How bad is it?",
             "@elara ...Bad. They won't close. And the eye is gone, Osei. It's white. I can't bring that back.",
             "@osei It's all right. You only need one to shoot.",
             "@asare Osei.",
             "@osei ...I know. Let me say it anyway.",
             "@scholar I came as fast as my knees would let me. A boy, you say. Down there, quite alone. How very... I'm astonished.",
             "@asare You haven't asked what he was.",
             "@scholar Haven't I? ...What was he?",
             "@asare You tell me. You're the scholar.",
             "@scholar Ah. If only one could read everything. Get some sleep, all of you."],
    # ---- 4
    "bearer_first": [{"osei": "The gold one! I'm having the gold one! It's a *throne*!", "elara": "There are two seats. Look. One's got a roof on it, and one's got a rug."}],
    "bearer_thrown": [{"osei": "Ha! Did you see that? Do it again!", "elara": "Are you hurt? No? Then that was quite funny.", "asare": "It didn't like that. Where would you sit, if you wanted to see the road?", "kaizen": "The other seat."}],
    "bearer_kneel": ["@- It stops. No footstep, for the first time since the spring. Under you something as big as a hill lets out its breath.",
                     "@- Then, very carefully, as if there were a full cup on its back, it kneels.",
                     "@- Where your hand lies on its head there is a hollow in the rock, worn by a thousand years of drivers' hands.",
                     "@- You see it for as long as a blink: a stone that glowed like a coal, and people coming to it one by one,",
                     "@- to hear what a goat was worth, or a field. And it told them. And nobody was allowed to keep it.",
                     "@- What it remembers of the gold goes up your arm. It isn't heavy. It's only very sure of itself.",
                     {"asare": "What did it give you?", "elara": "Your arm! It's gone all... Does it hurt?", "osei": "What did you get? What did it give you? Show me!", "kaizen": "Your hand is shining."}],
    "touch": [{"asare": "Men. From the fort. I count five. They smell of metal, on one side.", "osei": "We've got company! They're half... they're half *gold*. Which half do I shoot?", "elara": "There's somebody coming. Oh, what has he done to them? Only half of them is...", "kaizen": "Five. They walk badly. Half of each is too heavy."},
              "@- Golden Touch: what you hit with it turns brittle, whatever it is made of."],
    "paid_done": ["@- The gold comes off them like a plaster cast. Underneath they are only men in red coats, and very surprised.",
                  {"elara": "Go home. Go on. Tell your mothers you're all right.", "osei": "Run! That way! And don't work for people who write on you!", "asare": "Go home. He won't ask where you are. You've been crossed off.", "kaizen": "Go home."}],
    # ---- 5
    "noon_wait": ["@- The guests stand where there is a little shade and look at each other's shoes. It isn't noon yet."],
    "auction": ["@soneri Friends! Welcome. Is everybody comfortable? There's water. It's paid for.",
                "@soneri One lot today. Small enough for a pocket. It'll tell you what anything is worth, and then that's what it's worth.",
                "@soneri I've had it since the spring, and I may say there isn't a fairer kingdom anywhere. So. What am I offered?",
                "@bid_west {west_bid}",
                "@bid_east {east_bid}",
                "@bid_sea A city. Towers, harbour, nine hundred houses.",
                "@soneri Sea view. Yes. I made a note.",
                "@bid_south Everything I have. It isn't much. I'd bring it back in the morning.",
                "@soneri ...Oh, my dear man. That's the best offer of the day. It's far too much. It's always the ones who've got nothing.",
                "@soneri But do you know, now that you're all here together... I haven't *told* you yet. It isn't fair. You came so far."],
    "priced_west": ["@soneri Madam. Forty gold, six silver. More than your sister. I thought you'd like to know."],
    "priced_east": ["@soneri And you, sir. Thirty-one gold, even. A round number! You must be so proud."],
    "aldric": ["@soneri And the gentleman with the stick, who has been smiling at my stone all morning...",
               "@soneri ...",
               "@soneri You're not for sale.",
               "@soneri You've *been* sold. A long time ago. I can't read the date.",
               "@scholar What an interesting trick. Shall we all calm down?",
               "@soneri Who *are* you people? He's not for sale, and that one isn't finished, and I'm... I'm...",
               "@soneri Eleven. It said it again. ELEVEN! In front of my guests!"],
    "armour": ["@soneri Look at it! LOOK at it! Now tell me that's eleven silver!"],
    "again": ["@soneri Back again. You do turn up on time, I'll give you that. Where were we? Eleven."],
    "down": ["@- The last plate rings on the stones and is a brass tray, and then isn't there.",
             "@- An old man in a patched shirt is sitting by the scales. He has a small, worn paper in his hand, and he is reading it.",
             "@soneri It's stamped. See? It's all in order. 'Boy, seven years, sound. Eleven silver. Paid.'",
             "@soneri ...I did think it would be more, by now."],
    # ---- 6
    "hall": ["@- They stand in rows, up the steps, like people at a play. Bakers, soldiers, a woman with a jug. Each has a tag.",
             {"osei": "There must be three hundred of them. That one's *laughing*.", "elara": "They've been dusted. Somebody comes in here and dusts them.", "asare": "They can hear us. I don't know how I know that.", "kaizen": "...He knew every one of their names. Look at the tags."},
             "@zeenat Second shelf. On the left. Hello, love. I've brought your coat.",
             "@scholar The stone's on the scales. It'll undo it, you know. It only wants to be told who pays. They're very exact, these things.",
             "@scholar Do bring it along afterwards, won't you?"],
    "ask": ["@- On one side of the scales lies the stone, warm as a hand. The other side is empty. It is waiting for a name.",
            "@- WHO PAYS?"],
    "ans_nobody": ["@- \"Nobody. You can't count them.\"",
                   "@- The beam swings. It goes on swinging. It has nothing to come to rest on.",
                   "@- Then every tag in the hall lets go of its thread. A sound like rain. Somebody on the second shelf sneezes.",
                   "@zeenat ...Farid? *Farid!*",
                   "@soneri But that's all of it. That's the whole treasury. That's the bread for the *winter*. ...Oh. You meant it."],
    "ans_soneri": ["@- \"He does.\"",
                   "@- The empty pan goes down as if somebody had stepped into it.",
                   "@soneri ...Oh. Yes. That's fair. I'd have said the same.",
                   "@soneri Would you look, for me? What it says now? I can't quite turn my...",
                   "@- It says: three hundred people, and a king. He never hears it. In the hall somebody sneezes, and somebody begins to cry.",
                   {"osei": "Good. That's good. Give me your hand. That was right.", "asare": "...It was fair. I'd like to go outside now.", "elara": "...", "kaizen": "It balances. That's all it does."}],
    "ans_you": ["@- \"I do.\"",
                "@soneri What? No. No, you don't owe... It isn't even *yours*...",
                "@- It takes your left hand first, and then it thinks about it, and then it stops. Half of what is in your purse is gone.",
                "@- It doesn't hurt. It's only very quiet, from the wrist down. And in the hall somebody sneezes.",
                "@soneri Why would you do that? Nobody does that. There isn't a column for that.",
                {"elara": "Show me. Show me! ...Oh, you idiot. You great, lovely idiot.", "osei": "You're mad. You're completely mad. I'd follow you anywhere.", "asare": "I'll remember this. All of us will. It's what we do.", "kaizen": "...I once thought I knew what that word meant. Pay."},
                "@soneri I've a well to dig. There's a town with no water, and I bought their oranges. Has anybody got a spade?"],
    "letter": ["@osei There you are. A trader came through from home. He had this for us.",
               "@asare It's our aunt's hand. 'Come home, both of you. Don't stop for anything.'",
               "@asare 'Your grandfather came back last night. He sat down at the table and asked where his stool was.'",
               "@elara That's lovely. Has he been away?",
               "@osei We buried him in the rains.",
               "@- Nobody says anything for a while. Far out on the sand something as big as a hill lies down, and is quiet.",
               "@scholar ...Kwaeso, then. I've always wanted to see Kwaeso."],
}

d["barks"] = {
    "walk": [{"osei": "Can you read? It said *dog*. Who pays for a dog?"}, {"asare": "He talks like this when he's frightened. It's all right."}, {"elara": "I like them. I like the quiet one."}, {"osei": "Three weeks he's been like this. 'Listen, Osei.' To what?"}],
    "climb": [{"osei": "You go first! I'll shoot anything that shoots you!"}, {"asare": "Go when the foot is down. It waits a moment, every time."}, {"elara": "One hand at a time. I'm not looking. I'm looking."}, {"kaizen": "Don't look at the ground. It's moving."}],
    "grasp": ["@soneri Come here! Everything comes to me in the end!", "@soneri Loose! It's all *loose*!", "@soneri Mine, please."],
    "burn": ["@soneri No! No, no, hot, hot...", "@soneri That's not... it *can't* crack, it's worth...", "@soneri Who put these here? Who paid for these?"],
    "prison": ["@soneri Stand still, my dear. It won't take a moment.", "@soneri You'd look so well on the third shelf."],
    "kingdom": ["@soneri I'll buy the FLOOR! I'll buy the SKY! What do you want for it?"],
    "fight": ["@soneri Forty gold for this one plate! Forty!", "@soneri Do you know what you're scratching?", "@soneri I paid. I always paid. Ask anybody.", "@soneri Every blow you land is a silver off your price."],
    "zeenat": ["@zeenat Behind the fire! Let him pull it onto himself!", "@zeenat Now! Where it's cracked!", "@zeenat He can't help it. He'll reach. Wait for it."],
}

d["guests"] = {
    "west": {"maelis": ["Marr. I guard a queen who didn't want to be one. She said: go and look, Thessaly, and tell me if we should be frightened.",
                        "I'm to offer nothing and listen to everybody. She's getting good at this."],
             "odran": ["Marr, of the Valcourt guard. Lord Odran would like to know the price of being trusted.",
                       "He knows it isn't for sale. He sent me all the same. He's that sort of man now."],
             "council": ["Marr. I'm here for four towns. They couldn't agree what to offer, so I've brought four letters.",
                         "Whitecrest offers cheese. It's very good cheese."]},
    "east": {"terukage": ["I'm to say this exactly: Lady Shiori asks what question this stone cannot answer.", "She said the answer would tell us whether we want it."],
             "kaizen": ["The Kasumi clan offers its good name. It reads very well.", "...I only carry the letter."],
             "tsukimi": ["I'm from Tsukimi. We've nothing to offer. We're here because last time nobody came and looked.", "Somebody ought to stand at the back and remember it."]},
    "west_bid": {"maelis": "The Queen of the West offers her attention.", "odran": "Lord Odran offers an apology. In writing.", "council": "Four towns offer a cheese, and a road, if they can agree which."},
    "east_bid": {"terukage": "Lady Shiori offers one very good question.", "kaizen": "The Kasumi clan offers its name.", "tsukimi": "Tsukimi offers to remember this."},
}
d["gossip"] = {
    "before": [["He slept well, I hear.", "Very well.", "I didn't ask."], ["Your brother's still at the palace?", "He's doing so well there. He doesn't move from his post."]],
    "nobody": [["My brother's back! He says he was very sure of something.", "Of what?", "He can't remember. He's eaten four loaves."], ["What do you want for the lamp?", "What have you got?", "A chicken.", "...Is it a good chicken?"]],
    "soneri": [["I rubbed his hand this morning.", "For luck?", "He'd have told me what that's worth."], ["Bread's a copper cheaper.", "I know. I still don't like to walk past him."]],
    "you": [["They say you can hear digging at Jharna.", "He sent back the hat. He said it was too good for him."], ["Did you see that hand?", "I bowed.", "To the hand?", "To what it's attached to."]],
}
d["settled"] = {"nobody": ["Nobody", "You can't count them."], "soneri": ["He does", "Three hundred people, and a king."], "you": ["You do", "There isn't a column for that."]}
d["_comment_paid"] = "Soneri's men who are half gold (oathless.json, kind 'paid'): where they come from round the Bearer when it has knelt, how many."
d["paid"] = {"count": 5, "mobile": 4, "from": 26.0}

d["_comment_fight"] = ("Soneri in his gold (scripts/midas.gd, midas_fight.gd; oathless.json, kind 'midas'). cold: what a blow is worth on it while it is cold; "
    "open: seconds it can be struck when a fire has come to him; reel: seconds he is out of the fight then. grasp: tell and time in seconds, pull in metres a second, basket: how near the "
    "line between you and him a fire must stand. prison: ring in metres, hold = seconds until it closes on you, blows = how many it takes from inside. kingdom: at which shares of the gold, one patch every so many seconds. fires_again: seconds until Zeenat has lit one again.")
d["fight"] = {"cold": 0.04, "open": 7.0, "reel": 3.0, "leave": 34.0, "fires_again": 24.0,
              "grasp": {"every": [10.0, 14.0], "tell": 1.1, "time": 3.6, "pull": 5.0, "nearest": 3.4, "reach": 22.0, "touch": 2.0, "basket": 1.5},
              "prison": {"every": [17.0, 23.0], "tell": 1.35, "follow": 0.75, "radius": 1.5, "hold": 7.0, "blows": 4, "damage": 34},
              "kingdom": {"after": [2, 3], "time": 11.0, "every": 0.62, "tell": 1.15, "radius": 2.1, "damage": 18, "hold": 0.6}}

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "data", "act_three.json")


def words(o):
    if isinstance(o, str):
        yield o
    elif isinstance(o, list):
        for v in o:
            yield from words(v)
    elif isinstance(o, dict):
        for v in o.values():
            yield from words(v)


for part in ("scenes", "barks", "guests", "gossip"):
    for w in words(d[part]):
        t = w.split(" ", 1)[1] if w.startswith("@") else w
        if len(t) > 122:
            print(len(t), t)
json.dump(d, open(out, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print("written", os.path.getsize(out))
