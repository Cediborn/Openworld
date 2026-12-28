"""Writes game/data/act_four.json: the people of act 4, where they stand at each step, what is said in the scenes between
the steps, and the numbers of its hunt, its supper and its fight. Run from anywhere: python3 tools/content/act_four_data.py"""
import json
import os

d = {}
d["_comment"] = ("Act 4, 'Kinship' (scripts/act_four.gd), written by tools/content/act_four_data.py. Design: design/narrative/act-4-kinship.md. Places: ['yard', x, y, degrees, clip] is Auntie Yaa's yard "
                 "(tools/blender/kin_yard.py: the table at (4.4, 0), the fire at (-4, 0.4); 0 looks at the round hall), ['kw', bearing, radius, degrees, clip] the village's own round plan (0 looks at the hall), "
                 "['old', x, y, degrees, clip] the old town's (0 looks at the great tree); a name is a spot of act_four.gd's. '@id words' is said by that person, '@- words' by nobody, "
                 "{id: words} by the first of those who is with you. {farm}: Farmboy or Farmgirl; {is}: what somebody says who is asked if you are 'hers'.")


def south(g, seed, jacket=None, hair=(0.05, 0.045, 0.045), skin=3, dead=False, **k):
    o = {"model": g, "from": "south", "seed": seed, "skin": skin, "hair": list(hair), "jacket": jacket or [0.5, 0.35, 0.2], "pants": [0.25, 0.2, 0.14], "boots": [0.28, 0.18, 0.1], "accessories": k.pop("acc", [])}
    if dead:
        o["wan"] = 0.8
    o.update(k)
    return o


WHITE = (0.80, 0.80, 0.78)
d["people"] = {
    "kw_yaa": {"name": "Auntie Yaa", "walk_speed": 1.3, "seed": 7501, "lines": ["You're too thin. You were too thin when you came, and you've been here for a day.", "Sit. Not there, that's Nana's."], "outfit": south("female", 7501, [0.62, 0.20, 0.10], (0.22, 0.21, 0.20), 4, acc=["headwrap"])},
    "afia": {"name": "Afia", "walk_speed": 1.3, "seed": 7502, "scale": 0.68, "lines": ["I can count to forty-one. That's all the knots.", "Ato, *wait*."], "outfit": south("female", 7502, [0.80, 0.55, 0.12], child=True, big_head=1.22, age=[0.62, 1.0, 0.0])},
    "nana_asare": {"name": "Nana Asare", "cast": "NANA_ASARE", "wan": 0.62, "walk_speed": 1.2, "seed": 7503, "lines": ["Did I tell you about the bush pig? I didn't? Sit down. It's a long pig.", "Elbow *down*."]},
    "serwaa": {"name": "Serwaa", "cast": "SERWAA", "wan": 0.62, "walk_speed": 1.0, "seed": 7504, "lines": ["He's outside. He's always outside. He'll be a moment."]},
    "boadu": {"name": "Opanyin Boadu", "cast": "BOADU", "walk_speed": 0.9, "seed": 7416, "lines": ["Mind the threshold, it's older than both of us."]},
    "ato": {"name": "Ato", "walk_speed": 1.3, "seed": 7505, "scale": 0.58, "lines": ["Again!", "Do you know any games? I know four."], "outfit": south("male", 7505, [0.35, 0.45, 0.55], dead=True, child=True, big_head=1.26)},
    "d_kwadwo": {"name": "Kwadwo", "walk_speed": 1.0, "seed": 7506, "lines": ["It was a good tree. I still say so.", "Later, later."], "outfit": south("male", 7506, None, WHITE, 4, dead=True, beard=True)},
    "d_akosua": {"name": "Akosua", "walk_speed": 1.1, "seed": 7507, "lines": ["I'm not late, am I? ...No. I'm never late now."], "outfit": south("female", 7514, None, dead=True)},
    "d_ntim": {"name": "Ntim", "walk_speed": 1.0, "seed": 7508, "lines": ["He's got good hands, my Yaw. Did I use to play something?"], "outfit": south("male", 7508, None, WHITE, 3, dead=True)},
    "d_kwaku": {"name": "Kwaku", "walk_speed": 1.1, "seed": 7509, "lines": ["This week. A bush pig. You'll see."], "outfit": south("male", 7509, None, (0.42, 0.41, 0.40), 4, dead=True)},
    "d_kwesi": {"name": "Kwesi", "walk_speed": 1.2, "seed": 7510, "lines": ["I got the basket back. Everybody forgets that. I *got* the basket."], "outfit": south("male", 7517, None, dead=True)},
    "d_rafi": {"name": "The stranger", "walk_speed": 1.0, "seed": 7511, "lines": ["They're very kind here. I don't know whose guest I am. I've asked. Nobody likes to say."],
               "outfit": {"model": "male", "from": "desert", "seed": 7511, "skin": 2, "jacket": [0.42, 0.40, 0.36], "pants": [0.44, 0.40, 0.34], "sash": [0.30, 0.28, 0.24], "hair": [0.10, 0.08, 0.07], "accessories": [], "bareheaded": True, "beard": True, "wan": 0.8}},
    "d_maame": {"name": "Maame Esi", "walk_speed": 1.0, "seed": 7512, "lines": ["Is she eating? She says she's eating. Look at her."], "outfit": south("female", 7512, None, WHITE, 3, dead=True)},
    "d_tawiah": {"name": "Tawiah", "walk_speed": 0.9, "seed": 7513, "lines": ["Ama walks faster than she used to. Or I'm slower. I don't mind. I've got time."], "outfit": south("male", 7513, None, WHITE, 3, dead=True)},
    "man": {"name": "The man in the black coat", "cast": "MAN", "walk_speed": 1.2, "seed": 7401, "lines": ["Do sit."]},
    "scholar": {"name": "Aldric", "cast": "ALDRIC", "staff": True, "talk_side": 1, "walk_speed": 1.1, "lines": ["I'm only looking. It's what I do."]},
}

DEAD = {"d_kwadwo": ["kw", 247.5, 28.8, 200, "Idle"], "d_akosua": ["kw", 22.5, 29.0, 170, "Stand_Clasp"], "d_ntim": ["kw", 112.5, 28.8, 170, "Idle"], "d_kwaku": ["kw", 262, 41, 20, "Hands_Behind"],
        "d_maame": ["kw", 308, 41, -20, "Stand_Clasp"], "d_tawiah": ["kw", 84, 41, 0, "Hands_Behind"], "d_rafi": ["kw", 8, 56, 0, "Idle"], "d_kwesi": "net_side"}
YARD = {"kw_yaa": ["yard", -3.0, 1.0, -70, "Interact"], "afia": ["yard", -2.3, -1.9, 60, "Idle"], "ato": ["yard", -1.4, -2.2, -70, "Idle"]}
OLD = {"boadu": "keeper", "serwaa": ["old", 4.4, -1.2, 110, "Stand_Clasp"]}
# round the ring of light in the end, ten of them and her
EDGE = {"nana_asare": "edge_0", "ato": "edge_1", "d_kwadwo": "edge_2", "d_akosua": "edge_3", "d_ntim": "edge_4", "d_kwaku": "edge_5", "d_kwesi": "edge_6", "d_rafi": "edge_7", "d_maame": "edge_8", "d_tawiah": "edge_9",
        "serwaa": ["old", -0.9, -5.9, 200, "Stand_Clasp"], "boadu": "sits"}
d["posts"] = [
    # 1
    {"quest": "one_place", "steps": ["ride"], "at": dict({"d_kwadwo": "dance_0", "d_akosua": "dance_1", "d_ntim": "dance_2", "d_kwaku": "dance_3", "d_kwesi": "dance_4", "d_maame": "dance_5", "d_tawiah": "dance_6"}, nana_asare="grandfathers", kw_yaa=["yard", -3.0, 1.0, -70, "Interact"], afia=["yard", 1.2, 0.9, 80, "Idle"])},
    {"quest": "one_place", "steps": ["table"], "at": {"nana_asare": "grandfathers", "kw_yaa": ["yard", 2.2, 1.0, 100, "Stand_Clasp"], "afia": ["yard", 1.2, 0.9, 80, "Idle"]}},
    {"quest": "one_place", "steps": ["afia", "chief"], "at": dict(YARD, nana_asare="grandfathers")},
    # 2, 3: the days between; Boadu and his wife over there
    {"quest": "left_behind", "at": dict(YARD, nana_asare="grandfathers", **OLD), "steps": ["healer", "stools", "things", "house", "supper"]},
    {"quest": "only_story", "steps": ["efua", "hunt", "story"], "at": dict(YARD, nana_asare="grandfathers", **OLD)},
    {"quest": "only_story", "steps": ["gun"], "at": dict(YARD, nana_asare="baobab", **OLD)},
    # 4
    {"quest": "visitor", "steps": ["back"], "at": {"man": "his_seat", "nana_asare": "outside_0", "ato": "outside_1", "d_kwadwo": "outside_2", "d_akosua": "outside_3", "d_ntim": "outside_4", "d_kwaku": "outside_5", "kw_yaa": ["yard", 2.3, 1.1, 100, "Stand_Clasp"], "afia": ["yard", 6.75, 0.8, -110, "Idle"]}},
    {"quest": "visitor", "steps": ["out"], "at": {"man": "his_seat", "nana_asare": "outside_0", "ato": "outside_1", "d_kwadwo": "outside_2", "d_akosua": "outside_3"}},
    {"quest": "visitor", "steps": ["nana", "scholar"], "at": dict(YARD, nana_asare=["yard", 0.9, -3.0, 0, "Hands_Behind"], scholar=["kw", 0, 74, 0, "Staff_Idle"])},
    # 5
    {"quest": "stool_house", "steps": ["things"], "at": dict(YARD, nana_asare=["yard", 0.9, -3.0, 0, "Hands_Behind"], scholar=["kw", 0, 74, 0, "Staff_Idle"])},
    {"quest": "stool_house", "steps": ["fight"], "at": {"boadu": "ring_middle", "serwaa": ["old", 0.75, -0.2, 180, "Stand_Clasp"], "kw_yaa": ["yard", -3.0, 1.0, -70, "Interact"], "afia": ["yard", -2.3, -1.9, 60, "Idle"], "scholar": ["kw", 0, 74, 0, "Staff_Idle"]}},
    # 6
    {"quest": "when_they_go", "steps": ["decide"], "at": dict(EDGE, kw_yaa=["yard", -3.0, 1.0, -70, "Interact"], afia=["yard", -2.3, -1.9, 60, "Idle"])},
    {"quest": "when_they_go", "steps": ["morning"], "at": {"kw_yaa": ["yard", 2.2, 1.0, 100, "Stand_Clasp"], "afia": ["yard", 1.4, -1.6, 60, "Idle"], "scholar": ["yard", 0.2, -4.6, 20, "Staff_Idle"]}},
    # (while they are there: with their own, all day)
    {"quest": "one_place", "at": DEAD, "steps": ["table", "afia", "chief"]},
    {"quest": "left_behind", "at": DEAD, "steps": ["healer", "stools", "things", "house", "supper"]},
    {"quest": "only_story", "at": DEAD, "steps": ["efua", "hunt", "story", "gun"]},
    {"quest": "visitor", "at": DEAD, "steps": ["back", "nana", "scholar"]},
    {"quest": "stool_house", "at": DEAD, "steps": ["things"]},
    # afterwards
    {"is": ["kinship", "theirs"], "at": {"d_maame": ["kw", 308, 41, -20, "Stand_Clasp"], "d_tawiah": ["kw", 84, 41, 0, "Hands_Behind"], "boadu": "keeper"}},
    {"is": ["kinship", "now"], "at": {"boadu": "keeper"}},
    {"after": "one_place", "at": {"kw_yaa": ["yard", -3.0, 1.0, -70, "Interact"], "afia": ["yard", -2.3, -1.9, 60, "Idle"]}},
]

# Those who live here anyway, where the story wants them for a step (ActFour._keep_living).
d["borrow"] = [
    {"quest": "one_place", "steps": ["ride"], "at": {"kw_kofi": "dance_7", "kw_esi": "dance_8", "kw_yaw": ["kw", 0, 23.4, 180, "Interact"], "kw_chief": ["kw", 9, 21.5, 180, "Stand_Hip"], "kw_abena": ["kw", 350, 21.2, 180, "Dance"], "kw_hunter": ["yard", 3.0, 2.2, 0, "Idle"]}},
    {"quest": "one_place", "steps": ["table"], "at": {"kw_hunter": ["yard", 3.0, 2.2, 0, "Idle"]}},
    {"quest": "one_place", "steps": ["chief"], "at": {"kw_chief": ["kw", 188, 24.5, 180, "Hands_Behind"]}},
    {"quest": "left_behind", "steps": ["healer"], "at": {"kw_healer": ["kw", 139, 41.5, 0, "Stand_Clasp"]}},
    {"quest": "left_behind", "steps": ["stools"], "at": {"kw_storyteller": ["kw", 196, 20.0, 180, "Idle"]}},
    {"quest": "left_behind", "steps": ["things"], "at": {"kw_kofi": ["kw", 268, 41, 0, "Hands_Behind"]}},
    {"quest": "only_story", "steps": ["efua"], "at": {"kw_storyteller": ["kw", 196, 20.0, 180, "Idle"]}},
    {"quest": "visitor", "steps": ["back", "out"], "at": {"kw_hunter": ["yard", 3.0, 2.0, 60, "Idle"], "kw_ama": ["yard", 1.0, 2.2, 80, "Stand_Clasp"], "kw_kofi": ["yard", 7.6, -1.2, -100, "Idle"]}},
]

d["scenes"] = {
    # ---- 1
    "home": ["@- Drums. You can hear them from the road. The whole village is out, and all of it is dancing.",
             "@osei That's the harvest song. It isn't harvest.",
             "@kw_kofi OSEI! Asare! You're late! Everybody's home! *Everybody's* home!",
             "@asare Kofi. Who's everybody?",
             "@kw_kofi My father! Yaw's father! Kwesi! He went into the river in the rains, and he's back, and he still owes me a basket!",
             "@kw_esi Kofi's father says he'll catch a bush pig this week.",
             "@kw_kofi It's so *good*, Osei. You can't think how good it is.",
             "@- They dance past you, arm in arm. Some of them are out of breath. Some of them aren't.",
             "@elara Kaizen. Count the ones who aren't sweating.",
             "@kaizen ...I have."],
    "table": ["@kw_yaa There you are. Both of you. Too thin. Sit down. Sit!",
              "@osei Auntie, your letter said...",
              "@kw_yaa I know what it said. I wrote it on the first night. Sit."],
    "nana": ["@nana_asare Is somebody going to greet me? Or did you both leave your tongues in the desert?",
             "@asare ...Nana.",
             "@nana_asare You've got taller. When was that? I was only gone for the rains.",
             "@nana_asare And you. Show me how you hold it. ...No. *No.* Who taught you that?",
             "@osei You did!",
             "@nana_asare I did not. Elbow down. ...There. You see? It was never the gun.",
             "@- Osei laughs. You haven't heard him do that before. Then the old man sees his face, and stops.",
             "@nana_asare Who did that to your eye?",
             "@osei A boy.",
             "@nana_asare ...What sort of a boy?",
             "@osei I was hoping *you'd* know, Nana."],
    "soup": ["@kw_yaa Not at the table! There's groundnut soup. There's enough for...",
             "@- She counts the stools. Then she counts them again. You can see that she has been doing it for days.",
             "@kw_yaa ...There's enough.",
             "@- He hasn't touched his. It has stopped steaming, and he's still telling the one about the pig.",
             "@elara Auntie Yaa. The little girl. How old is she?",
             "@kw_yaa Afia? Seven."],
    "hair": ["@- Seven. And her hair is grey."],
    # ---- 2
    "stools": ["@- Eleven stools stand in a ring on the clay. Nobody has sat on them today. The seats are warm.",
               {"elara": "They ought to be on their sides. All of them. Efua said so.", "asare": "They should be lying on their sides. All of them.", "osei": "They should be on their SIDES!", "kaizen": "They ought to be lying down."}],
    "stools_up": ["@- You lay one down. It isn't heavy. Then you turn round, and turn back, and it's standing.",
                  {"elara": "...You put that down.", "osei": "You put that DOWN! I saw you!", "asare": "You put that down. I saw it.", "kaizen": "You put that down."}],
    "boadu_in": ["@boadu Leave them, my child. They only get up again.",
                 "@boadu Come out of the dark. You'll stay and eat. She's cooking.",
                 {"osei": "Opanyin Boadu. We told you to go home.", "asare": "Opanyin Boadu. You went home.", "elara": "...You were at the auction.", "kaizen": "The auction."},
                 "@boadu And I did. I went home. I'll tell you about it. But soup doesn't wait."],
    "supper": ["@- It's the best thing you have ever eaten. You have a second bowl, and then a third, and nobody has said a word.",
               "@serwaa You see? He never tells me it's good. Forty-six years. I have to watch his ears. They move.",
               "@boadu They don't move.",
               "@serwaa They're moving now.",
               "@boadu ...There was a stool with a loose leg. I said, I'll only be a moment. She was standing there, at that fire.",
               "@boadu I was more than a moment. And when I came in the soup was burnt, and she...",
               "@serwaa I was lying down.",
               "@boadu You were lying down.",
               {"elara": "Opanyin. The children in the village are going grey.", "asare": "Opanyin. The children are going grey.", "osei": "Afia's hair is GREY! She's SEVEN!", "kaizen": "The children are going grey."},
               "@boadu I know. I gave mine first. I had some years left. They took nine days.",
               "@boadu I've worked it out. If everybody gives a little. It's only a little.",
               "@serwaa He's worked it out.",
               {"osei": "Who showed you how to do this?", "asare": "Who showed you how?", "elara": "Who showed you how?", "kaizen": "Who taught you this?"},
               "@boadu A gentleman walked with me for a while, on the way home. A black coat. He asked such good questions.",
               "@boadu He said: 'You know all their names. Has it never occurred to you to *call* them?' And he put it in my hand."],
    "stone": ["@- He opens his fingers. It's green, and warm, and it's beating.",
              "@- In the dark beside you somebody has taken hold of your hand. Hers is quite cold, and very strong.",
              "@serwaa There's more soup. I'll get it. ...*You* come and help me carry."],
    "aside": ["@serwaa He can't hear us. He's deaf on that side, when it suits him.",
              "@serwaa I know what I am. I knew the first morning. I cut my finger, and it didn't bleed, and I finished the onions.",
              "@serwaa I've laid my own stool down. Four times. He picks it up, and he says 'there you are', and he's so *happy*.",
              "@serwaa Please. He won't hear it from me.",
              "@serwaa Go back to Efua. Ask her who knows how a story ends. ...And take him the big bowl, he's looking."],
    # ---- 3
    "dark_wait": ["@- By day it's only a spider's thread with some dew on it. Efua said that it shines at night."],
    "hunt": ["@- A thread runs from a reed to a branch, as thin as a hair, and gold. It hums.",
             "@asare Don't touch it. He'd...",
             "@osei I've touched it.",
             "@asare ...He knows that we're here."],
    "hunt_see": ["@weaver Oh! *Guests!* Is it that time already? It's been two hundred years, I haven't tidied!",
                 "@weaver Well? What are you standing there for? *Run!*"],
    "two": ["@weaver One of us is me. I always forget which."],
    "caught": ["@weaver CAUGHT! By the *foot*! Two hundred years, and you've got me by the foot!",
               "@weaver Do you know how they did it last time? Honey. *Honey!* I was young.",
               "@weaver Sit. Mind the edge. You've come about the old man and his stools, and you want to know how it ends.",
               "@weaver I've got it here somewhere. But I don't *give*. I'm a businessman. And I've heard everything.",
               "@weaver Nearly everything. There's one I haven't got.",
               "@weaver Yours."],
    "ask_west": ["@weaver So. In the west there's a crown. Who is wearing it, and what did it cost?"],
    "ask_east": ["@weaver In the east there's a book, and it had one empty line. Whose name did you write?"],
    "ask_gold": ["@weaver And in the desert there were three hundred people made of gold. Who paid?"],
    "told_true": ["@weaver Mm. That one's got a splinter in it. Those are the ones that keep.", "@weaver Ha! You could have made that prettier. You stood there, and you thought about it, and you didn't.",
                  "@weaver Ouch. Yes. That's how it goes. I'll put it up here, where I can reach it."],
    "told_pretty": ["@weaver Oh, that's *lovely*. That isn't what happened. I'll take both.", "@weaver Lies are good thread, you know. They shine. They just don't hold anything up.",
                    "@weaver Beautiful. I nearly believed it. *You* nearly believed it."],
    "all_true": ["@weaver Three out of three, and you don't come out of it well in one of them. Do you know how rare that is?", "@weaver That goes on the top shelf."],
    "all_pretty": ["@weaver Three pretty ones! You've got talent. I'd keep an eye on that, if I were you."],
    "some_true": ["@weaver Some of it true, and some of it nice. That's a whole story, that is. That's how everybody tells it."],
    "ending": ["@weaver Now yours. It's short. The endings always are.",
               "@weaver He can only hold on to them while *they* hold on. So give each of them what they left. And while they're looking at it...",
               "@weaver ...you lay the stool down.",
               "@weaver The last one you don't touch. The last one isn't yours."],
    "kit": ["@weaver And because you've made me laugh: somebody has been walking behind you ever since the west. Turn round.",
            "@- A young man in the red and grey of Valcourt, with a drum on his back. You can see the leaves through him.",
            "@- Kit Marrow. You heard his name read out from a list, by torchlight, and he went home.",
            "@weaver He's been home. He's come back. Nobody called him.",
            "@weaver *That's* the difference. You might mention it to the old man."],
    "gun": ["@nana_asare Here. No, left. Under the root. I put it there the year your father was born.",
            "@osei Nana, what is it?",
            "@nana_asare Dig, and you'll see. ...It doesn't hit what you point it at. It hits what you *mean*.",
            "@nana_asare I had it out one night, and I heard something in the grass, and I was frightened. It was a man. He lived.",
            "@nana_asare I came home and I buried it. I never told a soul.",
            "@osei You told us you'd *sold* it! Why didn't you ever say?",
            "@nana_asare You'd have wanted it.",
            "@osei ...Yes."],
    "gun_given": ["@nana_asare And look at you now. One eye, and you've asked me three questions before you've picked it up.",
                  "@- He puts it into Osei's hands. For a moment they both hold it. He doesn't say anything about the grip.",
                  "@nana_asare ...Elbow.",
                  "@- 'Oathpiercer' is scratched into the lock, in a child's letters."],
    # ---- 4
    "outside": ["@asare Nana? Why are you all standing out here?",
                "@nana_asare There's somebody on my stool.",
                "@ato He knew my name before I said it. I don't like him."],
    "guest": ["@man Ah, there they are! Sit, sit. I've kept you some. ...No, that's a lie. I've eaten it.",
              "@man This is *extraordinary*. What is it, groundnut? Madam, I have dined with emperors. They ate worse.",
              "@kw_yaa ...He came in and sat down. He said he was a friend of yours.",
              "@man I am! {farm}! You've caught the sun. Angry samurai. Furry friend, you're moulting.",
              "@man And who's this? ...*Gunslinger!* Come into the light. Let me see."],
    "scar": ["@man Oh, you *kept* it. How sentimental.",
             "@osei ...It's you.",
             "@asare That isn't a boy, Osei.",
             "@osei Look at his EYES!",
             "@man I've grown! It's the food. Everybody says so.",
             "@elara Get away from that child.",
             "@man Sweetheart. I've only been telling her a story.",
             "@man {farm}. Is she yours? How sweet. ...Does she know?"],
    "say_leave": ["@man 'Leave her out of it.' That *is* what one says, isn't it. It's never once worked, and still they say it."],
    "say_want": ["@man Want? Supper. I wanted supper. It's been a very long time since I had an appetite. I'm enjoying it enormously."],
    "say_up": ["@man *His?* He's dead. He's standing out there with grass growing through his feet. I'm keeping it warm for him."],
    "doors": ["@man You've been opening doors. One, and two, and three. I only looked in to say thank you.",
              "@man And somebody has been kind enough to show you where the keys are. Don't you ever wonder how he *knows*?",
              "@kaizen Who are you?",
              "@man Oh, I've had so many names. The old man with the stools would know one. I'd so much rather you didn't ask him.",
              "@osei Nana says it hits what you mean."],
    "caught_it": ["@man ...*Oh.*",
                  "@man Now that one I'd have *felt*. Somebody's been practising. Who gave you this?",
                  "@man I remember that gun. I remember the man who made it. He cried the whole time.",
                  "@man No, no, stay where you are. You've shown me yours."],
    "dreams": ["@- He looks at you the way you'd look at a page. Then he turns it.",
               "@man The iron crown. The man without a name. Eleven silver. You have *terrible* dreams, do you know that?",
               "@man Let's have them out here, where there's room."],
    "shades": ["@elara Two of those aren't even dead!",
               "@man They're not *them*. They're only what you're still afraid of. Go on, get everybody out. I'll count."],
    "leaves": ["@man ...Twenty-nine. Thirty. All of them? Even the one who burns the rice?",
               "@man Do you know what I like about you? You could have stood there and been brave.",
               "@man Well. It's late, and I'm still not quite myself. Thank you for the soup.",
               "@man Do give my regards to your teacher.",
               "@man Actually, don't.",
               "@man He knows."],
    "gone": ["@- There's a stool, and a bowl that's been licked clean. The three of them have folded up like paper.",
             {"elara": "Is everybody... Afia? Where's Afia?", "osei": "Is everybody out? Is EVERYBODY out?"},
             "@kw_yaa She's here. She's here. We're all here.",
             "@osei He caught it. With two fingers. He *caught* it.",
             "@kaizen He was afraid of it. For as long as it takes to blink."],
    # ---- 5
    "ring": ["@boadu I've brought them out. It's close in there, and it's a fine night. Isn't it a fine night?",
             "@boadu You've eaten at my table. So I'll ask you once, and nicely. Go home.",
             "@elara Opanyin, the children...",
             "@boadu The children will be *fine!* They've got their grandmothers! Do you know what I'd have given for...",
             "@boadu No. You'll only do what you do. You take things away from people, and you call it setting them free.",
             "@asare Opanyin. Let them put their stools down.",
             "@boadu Kwadwo. Akosua. Come here to me."],
    "ring_come": ["@- And they come. You can see how much they'd rather not."],
    "again": ["@boadu You came back. ...So did they. Everybody comes back. You'll see that it's better."],
    "forgotten": ["@boadu Then ALL of you! Everybody! Anybody who can hear me! COME!",
                  "@- For a long time nothing happens. Then the whole forest is full of feet.",
                  "@boadu No. ...No, I don't know you. Who are you? I don't know your *name*...",
                  "@serwaa Boadu! What have you *done?*"],
    "last": ["@- One stool is standing. He's in front of it with his arms out, and there's nobody left to call.",
             "@boadu Not this one. Please. Have the house. Have the years back, I'll find them somewhere. Not this one.",
             "@- Nobody hits him. Behind you Kaizen puts his sword away.",
             "@serwaa You've burnt the soup.",
             "@boadu ...What?",
             "@serwaa It's been on since sundown. You said you'd be a moment.",
             "@boadu I was coming. I was coming in. I only had the one leg to glue...",
             "@serwaa I know. I could hear you hammering. I thought, he's nearly done. It was a nice thing to be listening to.",
             "@boadu ...You weren't waiting?",
             "@serwaa I was *listening*, you old goat. I wasn't waiting. Now sit down, before you fall down."],
    "sits": ["@- He sits down on the ground. The stone rolls out of his hand, and lies there, and beats."],
    "drain": ["@- When you touch it, it knows you. It isn't cold any more. It runs up your arm to the mark, and stays."],
    # ---- 6
    "ask": ["@- It lies in your palm, and beats, and everybody has stopped talking. It wants to hear when."],
    "ans_now": ["@- You say it, and the stone stops beating.",
                "@d_akosua Already? ...No, you're right. I'd only make everybody wait.",
                "@nana_asare Look the other way, you two. It isn't anything bad. I'd just like to do it without being watched.",
                "@ato Tell Afia she won."],
    "ans_now_2": ["@serwaa Bring back salt.",
                  "@boadu ...I will.",
                  "@- It's very quiet. A frog starts, and thinks better of it.",
                  "@asare I was going to tell him something.",
                  "@osei Me too. ...I had it ready."],
    "ans_dawn": ["@serwaa One *evening!* He asked the whole world for one evening! What are you all standing about for? Put a pot on!",
                 "@nana_asare Somebody fetch Yaw. And tell Kofi to bring the good palm wine, not the one he says is the good one."],
    "dawn_hall": ["@- The drums go on all night. Ntim plays his song, and this time he gets to the end, and it just stops. *Dum.*",
                  "@d_ntim That was *it!* That was all it was! Nine years!",
                  "@- Akosua dances with everybody, and is late for every one of them. Kwaku and Kofi go out at midnight.",
                  "@- They come back with a bush pig. It's a very small one. Nobody says a word."],
    "dawn_door": ["@- And then the sky is grey over the palms, and one after another they lay down their stools.",
                  "@nana_asare Elbow, Osei. ...Asare. You were always the one I didn't have to worry about. I should have said.",
                  "@boadu I'll only be a moment.",
                  "@- He goes out of the door with her. He's laughing at something. You can see his ears move."],
    "dawn_cost": ["@elara ...Hold still. There's something in your hair.",
                  "@- It isn't something in your hair."],
    "ans_theirs": ["@nana_asare Ask *us?* ...Well. That's new.",
                   "@d_akosua Can I think about it?",
                   "@kw_esi I can't. I'm sorry. I *can't*. Not yet.",
                   "@d_maame Then not yet. I'll be there. Eat something."],
    "ans_theirs_2": ["@nana_asare I'll do mine. Look the other way, both of you.",
                     "@- They look the other way. It takes a while. Then there's one stool lying on its side, and somebody has patted it.",
                     "@boadu I'll keep the house. I'll lay them down when somebody says. And not *before* somebody says. I'll learn.",
                     "@serwaa He won't. But he'll try. Come here, you. Mine now. You do it. ...With both hands."],
    "shell_now": ["@kw_yaa Good morning. There's porridge. ...Nobody's hungry. I made it for one too many. I keep doing that.",
                  "@afia Look! It's gone! It's all gone! Adwoa says she's got to start a new string!",
                  "@kw_yaa They're grateful. They *are*. Give them a few days before you look anybody in the face."],
    "shell_dawn": ["@kw_yaa Look at us. The whole village grey round the ears. We look like a council of owls.",
                   "@afia Yours is only one bit. Mine's only at the sides. Can you do the drum with your teeth?",
                   "@kw_yaa I'd pay it again. Tonight, if somebody asked. ...Kwabena says there were *things* in the forest at dawn. Be careful."],
    "shell_theirs": ["@kw_yaa Some laid them down last night. Some didn't. Esi's mother is telling Esi how to boil water.",
                     "@afia Ato went. I did it. I said 'time to go in', and he said 'all right'. He just said 'all right'.",
                     "@kw_yaa Everybody's left you something. That's Kojo's, those are Akua's, and nobody knows who brought the goat."],
    "shell": ["@kw_yaa ...Now who's been at my table? It's *wet*. What is that?",
              "@- A shell, as long as your hand. There's still water in it. It smells of salt.",
              "@asare The sea's a day from here.",
              "@- You hold it to your ear. You'd expect the sea. It's a bell, a long way down, and somebody is ringing it.",
              "@scholar Ah. ...Yes. That will be the fifth.",
              "@osei You said that as if you were PLEASED!",
              "@scholar Did I? I'm only tired. One gets so tired, at the end of a thing."],
}

d["barks"] = {
    "road": [{"osei": "Can't this thing go any faster? ...I know it's a horse!"}, {"asare": "He carried us both on his shoulders. At the same time. We were six."}, {"osei": "I dug the grave, you know. *I* dug it."}, {"elara": "Neither of them has slept. Don't say anything clever."}],
    "village": [{"kaizen": "I bowed to an old man. He bowed back. He hasn't got a shadow under his feet, only grass."}, {"osei": "He remembers everything! He remembers the *goat*!"}, {"asare": "Nobody here has said 'good night' to me. They used to."}, {"elara": "I asked one of them if he'd like some water. He said 'later'. They all say 'later'."}],
    "weaver_run": ["@weaver This way! No, that was a lie. *This* way!", "@weaver I knew a snail like you once. It had better knees.", "@weaver Left foot! Right foot! It's easy, I've got eight!", "@weaver Don't look down! There's nothing down there! That's the trouble with it!", "@weaver Is that the hunter with the one eye? He'd be dangerous with two!"],
    "weaver_near": ["@weaver Ooh! Close!", "@weaver That tickled!", "@weaver No no no no no..."],
    "weaver_far": ["@weaver Hello-o? ...I'll wait. I've got a hundred and forty-one stories about people who gave up.", "@weaver Shall I draw you a map?"],
    "weaver_web": ["@weaver Mind the step!", "@weaver I made that this morning! Isn't it nice?"],
    "osei_web": ["@osei DOWN!", "@osei Stand still!", "@osei I've got it, I've GOT it..."],
    "asare_nose": ["@asare Over here. It smells of dust, and honey.", "@asare Not that one. That one doesn't weigh anything."],
    "weaver_fooled": ["@weaver Ha! That was my *good* one! It took me all afternoon!"],
    "weaver_climb": ["@weaver Up here! Or are you a ground sort of person?", "@weaver Everybody stops at the tree. Nobody ever thinks, 'he's got to come down for supper.'"],
    "count": ["@man Two...", "@man Seven! You're getting the hang of it.", "@man Eleven. I like eleven. So did he.", "@man Fifteen. Mind the crockery.", "@man Nineteen. That one's quick, for his age.", "@man Twenty-four..."],
    "yard_push": ["@kw_yaa I'm not leaving my *pot!*", "@kw_yaa ...All right. I'm leaving my pot."],
    "yard_dead": ["@nana_asare Get off my grandson's supper! *Off!*"],
    "called": ["@d_kwadwo I'm so sorry about this. Mind your head!", "@d_akosua I can't stop my arm! I'm so sorry!", "@d_kwesi Get out of the way! I can't steer it!", "@d_ntim I don't *want* to! Boadu, I don't want to!", "@d_kwaku Duck! ...Good! Duck again!", "@d_rafi Please excuse me. Please excuse me.",
               "@d_maame You'll catch your death, standing there!", "@d_tawiah My knees never used to do this."],
    "keeper": ["@boadu It's only a little! Everybody gives a *little!*", "@boadu I know all their names. ALL of them. Do you?", "@boadu You'd do the same! You'd all do the same!", "@boadu Serwaa, don't look."],
    "leech": ["@boadu Lend me a year. You've got so many.", "@boadu It's only a loan..."],
    "hint": [{"asare": "Get away from him! The thread can't stretch that far!"}, {"elara": "Give it to them! What they left behind!"}, {"asare": "The stool! While he's looking at it, the stool!"}],
    "lost": ["@elara Who are they? There's nothing behind the masks...", "@kaizen They want the fire. That is all they want. Keep them from the stools."],
    "gone": ["The kettle's on. I put out two cups. ...One cup."],
}

# what each of them says when they have it back, and what it is
d["given"] = {
    "d_kwadwo": {"thing": "pipe", "ask": "Give Kwadwo his pipe", "say": "@d_kwadwo My pipe! Under the *pepper?* That girl. It'll taste of pepper for a year. ...Oh, that's good. That's very good."},
    "d_akosua": {"thing": "comb", "ask": "Give Akosua her comb", "say": "@d_akosua Look at the state of me. Is it late? It's late, isn't it! ...Tell them I'm coming."},
    "d_kwesi": {"thing": "net", "ask": "Give Kwesi his net", "say": "@d_kwesi I never finished it. ...That's a good knot, though. Who else ties a knot like that? *Nobody.*"},
    "d_ntim": {"thing": "song", "ask": "Hum Ntim his song", "say": "@d_ntim Da-da dum... *dum.* That's it! That's all it was! It just STOPS! Tell Yaw it just stops!"},
    "d_kwaku": {"thing": "snare", "ask": "Give Kwaku his snare", "say": "@d_kwaku It's like new! D'you know why? I never *wanted* to catch it. What would I have got up for?"},
    "d_rafi": {"thing": "hat", "ask": "Tell him his name", "say": "@d_rafi ...Rafi. Rafi, of Jharna. That's *me*. I'm not lost. You can write and tell them that I'm not lost."},
    "d_maame": {"thing": "ladle", "ask": "Give her the ladle", "say": "@d_maame Who's been stirring with this? Esi? Does she put the salt in first? ...Good girl."},
    "d_tawiah": {"thing": "stick", "ask": "Give Tawiah his stick", "say": "@d_tawiah She never liked this stick. ...She's kept it oiled. Would you look at that."},
    "ato": {"thing": "goat", "ask": "Give Ato his goat", "say": "@ato *Goat!* ...Is Afia tired? She can have a turn without me. She can have a long one."},
}
d["nana_lets_go"] = ["@osei Nana. I've got it. You can let go. It's got my grip on it now.", "@nana_asare ...Elbow down. Good boy."]

d["story"] = {
    "west": {"maelis": "Maelis Caldor. She never wanted it.", "odran": "Lord Odran. He's had to learn how.", "council": "Nobody. Four towns, and they argue.", "pretty": "The right one. Everybody was so glad."},
    "east": {"terukage": "Terukage. They'd cut him out.", "kaizen": "Kaizen's. It reads well. It isn't true.", "tsukimi": "Tsukimi's. All forty houses.", "pretty": "There was room for all of them."},
    "gold": {"nobody": "Nobody. They've been poor ever since.", "soneri": "He did. He's still standing there.", "you": "I did. Look at my hand.", "pretty": "In the end there was nothing to pay."},
}
d["gossip"] = {
    "before": [["Your father's up early.", "He's always up.", "Doesn't he sleep?", "...I haven't asked."], ["Is that a grey one?", "Where?", "Never mind."], ["It's so good to have everybody home.", "It is.", "It *is*."]],
    "now": [["I laid out two bowls again.", "I know. So did I."], ["Did you say anything to them? The strangers?", "I said good morning.", "That's something."], ["The children were *running*. Did you see?", "I saw. I had to go inside."]],
    "dawn": [["It suits you.", "It's grey.", "It's distinguished.", "It's one night, that's what it is."], ["Did you hear it, by the river? After dark?", "I heard something with no feet."], ["It was a very small pig.", "It was a *pig*, though."]],
    "theirs": [["Is your mother still...?", "She says one more week.", "That's what she said last week."], ["I laid his down on Tuesday.", "How was it?", "He said thank you. I didn't expect that."], ["You've got grey there.", "I know. She wanted to see the yams planted."]],
}
d["settled"] = {"now": ["Now", "Nobody got to finish their sentence."], "dawn": ["At dawn", "One evening."], "theirs": ["For them to say", "Not before somebody says."]}

d["_comment_hunt"] = ("The hunt for the Weaver (scripts/weaver_hunt.gd). way: [x, z] of his road through the forest, run = metres a second he keeps ahead, lead = [least, most] metres in front of you, touch = how near you must get to him "
                      "on the ground for a 'close', webs = after which points of the way he has hung a web across (metres wide), shoot = seconds until Osei has shot it, two = at which point there are two of him.")
d["hunt"] = {"way": [[507, 645], [512, 655], [500, 664], [490, 676], [480, 690], [470, 706], [468, 724], [478, 742], [496, 752], [516, 750], [530, 738], [533, 722], [522, 706]], "run": 7.4, "lead": [9.0, 17.0], "touch": 5.0,
             "webs": [[2, 9.0], [5, 10.0], [9, 9.0]], "shoot": 1.5, "two": 7, "hours": [19.4, 4.6], "lost": 75.0}
d["_comment_yard"] = "The supper (scripts/bad_supper.gd): who has to be got out of the yard, how far the hall is for them, what the three hit with; count = seconds between his numbers."
d["yard"] = {"out": ["afia", "kw_yaa", "kw_hunter", "kw_ama", "kw_kofi"], "reach": 2.3, "count": 7.0, "shades": ["odran", "kage", "soneri"], "leave": 60.0}
d["_comment_fight"] = ("The fight in front of the stool house (scripts/stool_fight.gd). ring = metres from its middle to a stool, waves = who he calls together, look = seconds somebody looks at what you gave them, lay = seconds it takes to lay a stool down; "
                       "leech: every [from, to] seconds, reach metres from him, damage a second, heal; forgotten: how many come in all, how many at once.")
d["fight"] = {"ring": 8.4, "waves": [["d_kwadwo", "d_akosua"], ["d_kwesi", "d_ntim", "d_kwaku"], ["d_rafi", "d_maame", "d_tawiah", "ato"]], "look": 13.0, "lay": 0.9, "leave": 30.0,
              "leech": {"every": [9.0, 13.0], "tell": 0.9, "time": 6.0, "reach": 10.5, "damage": 7.0}, "forgotten": {"all": 9, "all_mobile": 7, "at_once": 4, "at_once_mobile": 3}}
d["_comment_night"] = "What walks in the forest of Kwaeso after dark (ActFour._keep_forest): how many at once while the act runs or after 'at dawn', how far off they come, and how often one of the hanging ones is about."
d["night"] = {"most": 3, "most_mobile": 2, "from": [22.0, 34.0], "every": [9.0, 18.0], "hanging": 0.35, "hours": [20.0, 5.0]}

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "data", "act_four.json")


def words(o):
    if isinstance(o, str):
        yield o
    elif isinstance(o, list):
        for v in o:
            yield from words(v)
    elif isinstance(o, dict):
        for v in o.values():
            yield from words(v)


for part in ("scenes", "barks", "given", "gossip", "nana_lets_go"):
    for w in words(d[part]):
        t = w.split(" ", 1)[1] if w.startswith("@") else w
        if len(t) > 122:
            print(len(t), t)
json.dump(d, open(out, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print("written", os.path.getsize(out))
