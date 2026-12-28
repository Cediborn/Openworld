"""Act 3, "Pride" (Phase 5): six quests in the desert of Kesargarh, from a golden caravan with a paper tag on every
camel to the question who pays. build_quests.py puts them in with the rest.

Design, voices and the true answers: design/narrative/act-3-pride.md. The people, where they stand and the scenes between
the steps are ActThree's (game/scripts/act_three.gd, data/act_three.json, written by act_three_data.py).
A line that begins with "@id " is that person's. A line that is a dict {id: words} is said by the first of those who is
with you (Story.pick), or by nobody. No line is longer than 120 characters.
"""
import math

import act1_law


def _at(X, Z, r):
    def f(x, z):
        c, s = math.cos(r), math.sin(r)
        return [round(X + x * c + z * s, 2), round(Z - x * s + z * c, 2)]
    return f


fort = _at(635.31, 206.42, 2.82743)            # the palace-fort's own plan (tools/blender/red_fort.py, game metres)
court = _at(600.7, 312.94, 2.82743)            # the Weighing Court's (weighing_court.py), z the other way round
foundry = _at(633.2, 93.2, 5.96902)
jharna = _at(830.0, -165.0, 0.25)
camp = _at(735.0, 78.0, 2.6)

CARAVAN = [724, 298]
CAMP = camp(0.2, 1.6)
GATE = fort(2.2, 88.5)
THRONE = fort(0, -14)
TEA = fort(-40.6, 35)
FOUNTAIN = fort(0, 3.4)
FIRE = foundry(1.6, -1.2)
PRINTS = [735, -127]
RIM = jharna(-21.5, -1.6)
STEP = jharna(-5.0, 0)
SCALES = court(0, 4.6)
HALL = court(0, -24)

QUESTS = {}
Q = QUESTS

Q["eleven_silver"] = {
    "title": "Eleven Silver", "type": "main", "chapter": 3, "region": "The Desert Road", "auto": True, "requires": ["one_line"],
    "description": "A boy with no shoes on asked who was king these days, and took the south road into the desert. He seemed so pleased that it would still be hot there.",
    "steps": [
        {"id": "road", "type": "flag", "flag": "caravan_seen", "text": "Take the desert road, past Kwaeso, towards Kesargarh", "pos": CARAVAN,
         "on_start_lines": ["@elara South, then. After a boy who pays for noodles with a warm stone and laughs until he falls off the bench.",
                            {"kaizen": "We are following a child. ...Good. I was afraid it would be something simple."},
                            "@elara Bring water. No, more than that."]},
        {"id": "tags", "text": "Look at the caravan", "goals": [
            {"type": "inspect", "text": "The camel in front", "place": "The caravan", "pos": [725.3, 294.6], "model": "", "label": "Read the tag", "range": 2.6, "pickup_anim": False, "event": "tag",
             "lines": ["Gold, all the way through, down to the flies in the corner of its eye. A small paper hangs from the halter, on a thread.",
                       "'Camel, female, six years, sound. Four gold, forty silver.' And under it, in the same neat hand: 'Paid.'"]},
            {"type": "inspect", "text": "The driver", "place": "The caravan", "pos": [722.9, 300.4], "model": "", "label": "Read the tag", "range": 2.4, "pickup_anim": False, "event": "tag",
             "lines": ["He had just turned round to say something. You can see that it was going to be funny.",
                       "'Driver, one, honest. Two gold, eleven silver. Paid.'",
                       "@elara That's a person. Somebody has written a receipt for a *person*."]},
            {"type": "inspect", "text": "The dog", "place": "The caravan", "pos": [719.9, 303.0], "model": "", "label": "Read the tag", "range": 2.2, "pickup_anim": False, "event": "tag",
             "lines": ["In the middle of a bark, all four feet off the ground. It has been made to stand on its tail.",
                       "'Dog. Two copper.' That has been crossed out, and next to it: 'Good dog. Five copper. Paid.'",
                       {"kaizen": "...He went back and corrected it.", "elara": "He went back and changed it. Who does this, and then goes back for the dog?"}]}]},
        {"id": "twins", "type": "flag", "flag": "twins_met", "text": "Somebody is behind you", "pos": CARAVAN},
        {"id": "camp", "type": "flag", "flag": "camp_sat", "text": "Go with the twins to their camp by the dry river", "pos": CAMP}],
    "rewards": {"coins": 180, "xp": 900, "items": {"elixir": 1}}}

Q["dont_mention"] = {
    "title": "Don't Mention the King", "type": "main", "chapter": 3, "region": "Kesargarh", "auto": True, "requires": ["eleven_silver"],
    "description": "In the bazaar of Kesargarh everybody pays with coins that are a little too new, and if you ask how the king slept, he slept very well. The palace is open to visitors. It is only polite to go and bow.",
    "steps": [
        {"id": "gate", "type": "talk", "text": "Ask at the gate of Kesargarh to see the king", "npc": "kg_havildar",
         "on_start_lines": [{"osei": "I'll say what everybody's thinking. Gold people. One palace full of gold. Shall we knock?", "elara": "Somebody in that palace can count. Let's go and be polite at him."}],
         "lines": ["Visitors! Good. Wipe your feet. Straight on through both gardens, up the steps, and His Majesty is at the end.",
                   "You bow when the others bow. You ask how he slept. He slept very well.",
                   "And you don't mention it.",
                   {"osei": "Mention what?", "asare": "Mention what?", "elara": "Mention what?", "kaizen": "Mention what."},
                   "@kg_havildar ...That's it. Just like that. You'll do very well in there."]},
        {"id": "court", "type": "flag", "flag": "court_seen", "text": "Go to the throne hall in the Rang Mahal, and bow", "pos": THRONE},
        {"id": "tea", "type": "flag", "flag": "tea_had", "text": "Take tea with the royal treasurer, in the garden's west gallery", "pos": TEA},
        {"id": "ila", "type": "talk", "text": "Speak with the girl who has got hold of your sleeve", "npc": "ila", "set_flag": "ila_met",
         "lines": ["Papa is a statue.",
                   "They all say he's thinking. He's had a fly on his nose since Tuesday, and he hasn't done anything about it.",
                   "I'm Ila. I'm nine. He laughed at Uncle Jagat, in the spring. He said, go on then, what am *I* worth?",
                   "And Uncle Jagat looked so pleased that somebody had asked. And he told him. And then Papa was a statue.",
                   {"asare": "Did you tell anybody?", "elara": "Oh, love. Did you tell anybody?", "osei": "Did you tell anybody?", "kaizen": "Who did you tell?"},
                   "@ila Everybody. They say 'yes, Highness', and then they go away quickly. You're the first ones who said 'yes' and stayed.",
                   "Zeenat believes me. She makes the bells. She says things about gold when she thinks nobody's listening."]},
        {"id": "zeenat", "type": "talk", "text": "Speak with Zeenat at the foundry, across from the bazaar", "npc": "zeenat", "pos": FIRE,
         "lines": ["If it's about the bell for the west gate, it's cracked. If it's about anything else, so am I. What.",
                   "...Ila sent you. Sit down. Not there, that's hot. That's also hot.",
                   "I've poured gold for thirty years. Real gold is lazy. You put it in the fire and it sighs and lies down.",
                   "In the summer a sparrow came in, solid gold, a price on its foot. My boy put it in the furnace, to see.",
                   "He ran straight up to the palace to tell them what he'd seen. He's nineteen. He's on the second shelf on the left.",
                   {"elara": "...What did he see?", "asare": "What did he see?", "osei": "What did he see?", "kaizen": "What did he see."},
                   "@zeenat I've got another one here. Third this month. I haven't had the heart. You do it."]},
        {"id": "sparrow", "type": "flag", "flag": "sparrow_free", "text": "Put the golden sparrow into the furnace", "pos": FIRE}],
    "rewards": {"coins": 220, "xp": 1000, "rep": 5, "rep_with": "kesargarh", "items": {"elixir": 1}}}

Q["barefoot_boy"] = {
    "title": "The Barefoot Boy", "type": "main", "chapter": 3, "region": "Jharna", "auto": True, "requires": ["dont_mention"],
    "description": "The twins have followed a child's bare footprints for three weeks. Nothing grows in them. North of the bazaar they leave the ring road and turn off towards Jharna, where the well went dry in one night.",
    "steps": [
        {"id": "prints", "type": "inspect", "text": "Find the footprints north of the crossing, all of you together", "place": "The ring road", "pos": PRINTS, "model": "", "label": "Look at the prints", "range": 3.2, "pickup_anim": False,
         "on_start_lines": ["@osei The treasurer isn't going anywhere, he's got an auction. The prints are getting old. This one's ours. Asare and me.", "@elara All of us. If it did that to a well, nobody is going there with two."],
         "lines": ["Small bare feet, going along as if it were a beach. In each of them the ground has turned black.",
                   "@asare They're a child's. But look how deep. That's not what a child weighs.",
                   "@osei He skipped here. Look. He was *skipping*."]},
        {"id": "rim", "type": "flag", "flag": "rim_seen", "text": "Follow them to Jharna", "pos": RIM},
        {"id": "boy", "type": "flag", "flag": "boy_met", "text": "Go down into the well", "pos": STEP},
        {"id": "camp", "type": "flag", "flag": "scar_told", "text": "Take Osei back to the camp", "pos": CAMP}],
    "rewards": {"coins": 150, "xp": 1100, "items": {"elixir": 2}}}

Q["drivers_seat"] = {
    "title": "The Driver's Seat", "type": "main", "chapter": 3, "region": "The Desert of Kesargarh", "auto": True, "requires": ["barefoot_boy"],
    "description": "The stone that lets Soneri say what things are worth was carried through this desert for a thousand years, on the back of an elephant of red rock. Since somebody took it, the elephant has not lain down once.",
    "steps": [
        {"id": "ila", "type": "talk", "text": "Ask Ila by the palace fountain what she knows about the stone", "npc": "ila",
         "on_start_lines": [{"asare": "He priced a king with that stone. If we go in there with only knives he'll price us too. Who knows about stones?", "elara": "We can't walk into that auction with nothing. Ila reads. Ila reads everything. Let's ask her."}],
         "lines": ["Papa read me that one! It's called the Bearer. It's got a house on its back, for the king to sit in.",
                   "It carried the stone round and round so that nobody could keep it. You can't sell a thing if it won't stand still.",
                   "And everybody who climbs up there sits down in the king's seat, because it's gold, and gets thrown off.",
                   "Papa always stopped there and said: so where would *you* sit, Ila? And I said, where can I see from?",
                   "He laughed so much. ...He's got a very good laugh. You'll see."]},
        {"id": "climb", "type": "flag", "flag": "bearer_top", "text": "Climb the Bearer while it walks", "pos": [800, 100]},
        {"id": "seat", "type": "flag", "flag": "bearer_down", "text": "Find the right seat", "pos": [800, 100]},
        {"id": "touch", "type": "flag", "flag": "touch_learned", "text": "Listen to the Bearer", "pos": [800, 100]},
        {"id": "paid", "type": "flag", "flag": "paid_beaten", "text": "Soneri has sent his men. Use Golden Touch on them", "pos": [800, 100]}],
    "rewards": {"coins": 260, "xp": 1300, "rep": 4, "rep_with": "kesargarh", "items": {"oath_gold": 2}}}

Q["the_auction"] = {
    "title": "The Auction", "type": "main", "chapter": 3, "region": "The Weighing Court", "auto": True, "requires": ["drivers_seat"],
    "description": "Behind the palace, at noon, Jagat Soneri will sell the one thing he has never been able to use on himself. Everybody who could possibly want it has come.",
    "steps": [
        {"id": "zeenat", "type": "talk", "text": "Tell Zeenat what you mean to do", "npc": "zeenat",
         "lines": ["So. He turns gold himself when he's angry, does he? All over? I thought he might. A man like that would.",
                   "Then listen. It isn't gold. It's what he says it is. And it's brittle, and it can't bear to be hot.",
                   "I supply the fire baskets for the court. Eight. It's noon in the desert, nobody needs a fire. Nobody has asked me why.",
                   "He can't leave a thing alone if it's loose. He pulls. He always has, he does it with cups. So stand behind a fire.",
                   "And when it cracks, hit it where it's cracked. You'd be surprised how many people hit the shiny part."]},
        {"id": "guests", "text": "Go to the Weighing Court", "goals": [
            {"type": "talk", "optional": True, "text": "The guest from the west", "npc": "bid_west", "lines": ["..."]},
            {"type": "talk", "optional": True, "text": "The guest from the isles", "npc": "bid_east", "lines": ["..."]},
            {"type": "talk", "optional": True, "text": "The sea captain", "npc": "bid_sea",
             "lines": ["Don't stand so close, you'll get salt on you. I'm bidding for somebody who doesn't come ashore.",
                       "What we're offering? A city. It's got towers, a harbour, nine hundred houses. All of it in excellent order.",
                       "It's under forty fathoms of water. I did mention that. He wrote it down as 'sea view'."]},
            {"type": "talk", "optional": True, "text": "The old man from Kwaeso", "npc": "bid_south",
             "lines": ["Good day, my child. Forgive me if I don't get up. It's a long road, and I walked it.",
                       "Boadu. I keep the stools at Kwaeso. I've brought all I have. The house, the tools, my own stool. It's in that cloth.",
                       "I don't want the stone for long. One evening. She was cooking, and I said I'd be a moment. I was more than a moment.",
                       {"osei": "Opanyin Boadu? What are you doing in a... Go home. Please. This isn't a good place.", "asare": "Opanyin Boadu. You taught us everybody's name. It isn't for sale, what you want. You know that.", "elara": "I'm so sorry. What was her name?", "kaizen": "...One evening."},
                       "@bid_south Serwaa. ...You're kind to ask. But I've come all this way. I'd like to hear him say the price."]},
            {"type": "flag", "flag": "auction_begun", "text": "Take your place at noon", "pos": SCALES}]},
        {"id": "fight", "type": "flag", "flag": "soneri_beaten", "text": "Stop Soneri", "pos": SCALES}],
    "rewards": {"coins": 380, "xp": 1700, "rep": 10, "rep_with": "kesargarh", "items": {"oath_gold": 3, "elixir": 2}}}

Q["who_pays"] = {
    "title": "Who Pays?", "type": "main", "chapter": 3, "region": "The Treasury", "auto": True, "requires": ["the_auction"],
    "description": "Nearly three hundred people stand on the steps of the treasury, and a king sits on his throne with a fly on his nose. The stone will let them all go. It only wants to hear one last price.",
    "steps": [
        {"id": "hall", "type": "flag", "flag": "hall_seen", "text": "Go into the treasury", "pos": HALL},
        {"id": "decide", "text": "Decide who pays", "goals": [
            {"type": "talk", "optional": True, "text": "Hear Soneri", "npc": "soneri", "set_flag": "soneri_heard",
             "lines": ["Eleven silver. There was a drought. My father counted it twice, and then he gave one back, because it was clipped.",
                       "I don't blame him. It was a fair price for a boy of seven that year. I looked it up.",
                       "So I thought: I'll be fair. All my life. Every man paid what he's worth, to the coin, on the day. And I was!",
                       "And this stone will tell me the worth of a king, or a mountain, or a dog. And for me it says eleven silver.",
                       "Every morning. I ask it every morning. ...Would you mind asking it for me? It might be my voice.",
                       {"elara": "Who gave it to you?", "asare": "Who gave you the stone?", "osei": "Who gave it to you?", "kaizen": "Who gave it to you."},
                       "@soneri A pleasant man with a lantern. He didn't ask for anything. That's how I knew it was worth everything."]},
            {"type": "talk", "optional": True, "text": "Hear Ila", "npc": "ila",
             "lines": ["That boy was here. The one with no shoes. He laughed at Papa. Then he said sorry.",
                       "He said it wasn't Papa he was laughing at. He looked at all of them, on the steps, and he said:",
                       "'They always end up putting a price on each other. I never even have to help.'",
                       "...Is it going to cost a lot? I've got four gold and a shell."]},
            {"type": "talk", "optional": True, "text": "Hear Zeenat", "npc": "zeenat",
             "lines": ["That's him. Second shelf, on the left. He's got his hand up. He always had his hand up. 'Mother, look.'",
                       "Don't ask me what's fair. I'd melt the whole palace for him. That's why it shouldn't be me who says it."]},
            {"type": "flag", "flag": "pride", "text": "Step up to the scales, and say who pays", "pos": SCALES}]},
        {"id": "king", "type": "talk", "text": "Speak with the king", "npc": "veer", "when": {"flag": "pride", "is": "nobody"},
         "lines": ["Good morning. I had the longest dream. I was asked how I'd slept four hundred times, and I couldn't get a word in.",
                   "My daughter has told me what I owe you. She has also told me that there is no money. At all. Not a coin.",
                   "It *was* them, you see. We've been buying bread with people. I would like never to have known that.",
                   "@ila He laughed when I told him about the fly.",
                   "@veer I did. ...It'll be a hard year. The shops will be bare, and I can't pay the guard. Mind the road at night.",
                   "But I've been down there and shaken every hand. Two hundred and ninety-four. That's a king's job. I'd forgotten."]},
        {"id": "king", "type": "talk", "text": "Speak with the king", "npc": "veer", "when": {"flag": "pride", "is": "soneri"},
         "lines": ["Good morning. Forgive me, I'm told I've kept the court waiting since spring.",
                   "The treasury's full. Honest gold, this time, he'd saved it for thirty years. The guard is paid. Bread is cheap.",
                   "And he's standing out there by the scales. People rub his hand for luck. I've asked them not to.",
                   "@ila He used to bring me oranges. He peeled them in one piece.",
                   "@veer ...Yes. He was the best treasurer we ever had. He taught me to count.",
                   "You'll have done what you thought was fair. I walk round the other way in the mornings. That's all."]},
        {"id": "king", "type": "talk", "text": "Speak with the king", "npc": "veer", "when": {"flag": "pride", "is": "you"},
         "lines": ["Don't get up. No, I mean it, *I'll* get up. It's a pleasure. My knees are like two bags of coins.",
                   "Show me the hand. ...Does it hurt?",
                   "@ila Can I knock on it?",
                   "@veer Ila. ...Can she knock on it?",
                   "Two hundred and ninety-four people went home to supper yesterday. And you paid, and you don't come from here.",
                   "Jagat has gone to Jharna with a spade. He says he'll dig until there's water. I sent him a hat."]},
        {"id": "letter", "type": "flag", "flag": "act3_letter", "text": "Go back to the camp by the river", "pos": CAMP}],
    "rewards": {"coins": 300, "xp": 1400, "rep": 14, "rep_with": "kesargarh", "items": {"oath_gold": 2, "elixir": 1}}, "on_complete_flags": ["act3_done"]}


def check(limit=120):
    """No line longer than a phone can show at a glance (nor any of the ways to say it)."""
    import copy
    flat = copy.deepcopy(Q)

    def walk(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("lines", "on_start_lines") and isinstance(v, list):
                    o[k] = [w for l in v for w in (list(l.values()) if isinstance(l, dict) else [l])]
                else:
                    walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(flat)
    keep = act1_law.Q
    act1_law.Q = flat
    try:
        return act1_law.check(limit)
    finally:
        act1_law.Q = keep


if __name__ == "__main__":
    for b in check():
        print(*b)
