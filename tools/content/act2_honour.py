"""Act 2, "Honour" (Phase 5): six quests in the Eastern Isles, from nineteen letters that came back to the empty line in
the Kasumi book. build_quests.py puts them in with the rest.

Design, voices and the true answers: design/narrative/act-2-honour.md. The people, the places they stand and the scenes
between the steps are ActTwo's (game/scripts/act_two.gd, data/act_two.json).
A line that begins with "@id " is that person's. No line is longer than 120 characters.
"""
import math

import act1_law


def hk(x, z):
    """Hanakawa's own ground plan, in the world."""
    s = math.sqrt(0.5)
    return [round(-452.55 + s * (x - z), 2), round(452.55 + s * (x + z), 2)]


def ts(x, z):
    """Tsukimi's valley (data/tsukimi.json), in the world."""
    c, s = math.cos(2.35619449), math.sin(2.35619449)
    return [round(-834.39 + x * c + z * s, 2), round(834.39 - x * s + z * c, 2)]


BRIDGE = hk(3, -64.6)
POTTERY = hk(-13.0, 14.6)
TEAHOUSE = hk(-8.6, -29.5)
UMEYA = hk(-7.0, -2.3)
SQUARE = hk(0, -56)
KEEP_STAIR = hk(0, 51.5)
KEEP = hk(0, 74)
ROAD = ts(0, 437)
PASS = ts(8, 256)
SADDLE = ts(-3, 127)
VILLAGE = ts(-20, 48)
TEMPLE = ts(22, -96)
HOLLOW = ts(22, -109.5)

QUESTS = {}
Q = QUESTS

Q["no_such_person"] = {
    "title": "No Such Person", "type": "main", "chapter": 2, "region": "Hanakawa", "auto": True, "requires": ["who_wears_it"],
    "description": "Elara's grandmother went east. On the way there, at the Vermilion Keep, Captain Rhen has a bag of letters that came back from Hanakawa, for people nobody there has ever heard of.",
    "steps": [
        {"id": "rhen", "type": "talk", "text": "Speak with Captain Rhen at the Vermilion Keep", "npc": "keep_captain", "give": {"returned_letters": 1},
         "on_start_lines": ["@elara East. The Vermilion Keep is on the way, and Captain Rhen hears about everybody who uses that road."],
         "lines": ["An old woman with quick hands, and a man with a lantern? In the daytime? No. But sit down. I've something odder.",
                   "Nineteen letters. Every one of them went to Hanakawa this year, and every one came back. 'No such person.'",
                   "This one's from my sister, to her boy. Tatsuo. He makes pots there. Eleven years. I've drunk out of them.",
                   "The carrier says nobody in the town has heard of him. Not his neighbours. Not the man who sold him his clay.",
                   "@elara Nineteen people don't all move away on the quiet.",
                   "@keep_captain And here's what keeps me up. Last week I had to read the envelope to remember his name. My own nephew.",
                   "Take the bag. Ask at the bridge, ask next door. And write down what they say before you sleep on it."]},
        {"id": "sato", "type": "talk", "text": "Ask the watchman on Hanakawa's bridge about the letters", "npc": "hk_guard",
         "lines": ["Letters for whom? Kanta, cooper. Old Mother Ine. Tatsuo, potter. No. No. And no.",
                   "I stand here every night of the year. I know this town by its coughs. There are no such people.",
                   "There's a Takeya Pottery, up the street on the left. It's empty. It has always been empty.",
                   "@elara Who paints a sign for a shop that has always been empty?",
                   "@hk_guard ...It's a good sign, too. You know, nobody has ever asked me that."]},
        {"id": "pottery", "text": "Look round Takeya Pottery", "goals": [
            {"type": "inspect", "text": "The kettle", "place": "Takeya Pottery", "pos": hk(-12.4, 16.2), "model": "", "label": "Touch the kettle", "range": 2.0, "pickup_anim": False, "event": "kettle",
             "lines": ["It hangs over a dead fire, and the iron is still warm. Somebody meant to be back before it boiled.",
                       "@elara One cup. He's put the leaves in already."]},
            {"type": "inspect", "text": "The plates on the shelf", "place": "Takeya Pottery", "pos": hk(-17.6, 13.0), "model": "", "label": "Turn over a plate", "range": 2.2, "event": "plate",
             "lines": ["A row of plates, all made by one hand. Under the foot of each there is a scratch, the sort a careless potter leaves.",
                       "Your arm goes warm. And it isn't a scratch any more. It says TATSUO.",
                       "@elara There's nothing there. It's only a... oh. Oh, how did I not see that?",
                       "@elara It's the mark. You touched it, and then I could read it. Do that again. Do the next one."]}]},
        {"id": "osen", "type": "talk", "text": "Ask his neighbour Osen, in the street", "npc": "hk_osen",
         "lines": ["Takeya? It's been empty as long as I can remember.",
                   "Somebody used to leave plates on my step at New Year. Beautiful plates. I never found out who.",
                   "@elara They're signed. Look. Here.",
                   "@hk_osen Are they? ...Where? ...That's silly. I've got something in my eye. I don't know why I should cry about a plate.",
                   "Ask Kihei, at the tea house. Everybody who comes through here sits down there first."]},
        {"id": "kihei", "type": "talk", "text": "Ask Kihei at the Kikuya Teahouse", "npc": "hk_kihei",
         "lines": ["A man with a lantern. Yes. In spring. He asked for a table by the wall, and he never touched his tea.",
                   "And lately there's a ronin. Straw hat. He's outside a different house every few nights. In the morning that house is...",
                   "Well, it's empty. They're always empty, those houses. It's a funny place for a man to stand.",
                   "Last night he was across from Umeya, the cloth shop. He only comes at dusk. He pays for his tea and says nothing.",
                   "@elara ...Kihei. Who is that? Out there, with the broom?"]},
        {"id": "isolde", "type": "flag", "flag": "isolde_found", "text": "Go with Elara to the woman with the broom", "pos": hk(-6.6, -26.4)}],
    "rewards": {"coins": 150, "xp": 480, "rep": 4, "rep_with": "hanakawa", "items": {"elixir": 1}}}

Q["straw_hat"] = {
    "title": "The Man in the Straw Hat", "type": "main", "chapter": 2, "region": "Hanakawa", "auto": True, "requires": ["no_such_person"],
    "description": "A ronin in a straw hat stands outside a house in Hanakawa, and in the morning nobody has ever lived there. Last night he was across the street from Ume, who sells cloth.",
    "steps": [
        {"id": "dusk", "type": "flag", "flag": "ronin_met", "text": "Wait for the ronin across from Umeya at dusk", "pos": hk(5.6, -4.2)},
        {"id": "duel", "type": "flag", "flag": "ronin_fought", "text": "Hold your own against the ronin", "pos": hk(0, -3)},
        {"id": "kaizen", "type": "choose", "text": "Speak with the ronin", "npc": "kaizen", "flag": "kaizen_asked", "event": "kaizen_joins",
         "lines": ["You can still say her name. ...Say it again.",
                   "@elara Whose? ...There was a woman. She sold me a ribbon this morning. There was a woman, wasn't there?",
                   "@kaizen Ume. By tomorrow it will be an empty shop, and people will say it always was. That's how he does it.",
                   "Kaizen. That's what I'm called. I had more of a name than that. He taught me to hold a sword when I was six.",
                   "Ten years ago the clan gave us both the same order. There was a village, up behind those mountains. I said no.",
                   "They took my house for it, and my name, and my father's grave. He said yes. And in the morning they wrote in the book",
                   "that he had done it by himself, for no reason, and then they cut his name out of it.",
                   "@elara Out of a book. How do you make people forget a man by cutting up a book?",
                   "@kaizen You don't. For ten years he was only a man nobody talked to. This spring somebody gave him a stone.",
                   "What you call a thing, in front of that stone, it is. And they had called him a shadow.",
                   "Now he goes to the people who signed the order. One a night. He takes their names, and there's an empty house.",
                   "I've been late to every one of them. I'd like to be on time once."],
         "options": [
             {"id": "together", "text": "Then don't go alone.",
              "lines": ["I walk by myself.", "@elara So do we. We could do it next to each other.", "@kaizen ...Hm. You talk a lot. All right."]},
             {"id": "useful", "text": "You fight well. That will do.",
              "lines": ["That's what they said the last time.", "@elara We're nicer than they were.", "@kaizen We'll see. All right."]}]},
        {"id": "shiori", "type": "talk", "text": "Speak with the young woman at the foot of Kasumi Keep", "npc": "shiori", "set_flag": "pass_open", "give": {"kasumi_seal": 1}, "event": "shiori_goes",
         "lines": ["You're the ones who go round asking about people. Good. Nobody does. Shiori Kasumi. That's my grandfather's keep.",
                   "He hasn't come down for a month. He has a hundred lamps up there, and he counts them. So I read the book instead.",
                   "This is the clan's register. Everybody who ever served us. Look at this page. It isn't torn. It was cut.",
                   "With a very good knife, along a ruler. You don't do that in a temper. So whose name was it?",
                   "That's the first question. The second one is what he had done, that somebody needed a knife.",
                   "@kaizen ...It's there. Between those two lines. I used to be able to read it.",
                   "@shiori There's a road behind the town that goes nowhere, with a guard on it. He says he's there so nobody gets lost.",
                   "Here's Grandfather's seal. They'll let you by. And come back and tell me. Everybody else tells me about the weather."]}],
    "rewards": {"coins": 180, "xp": 560, "rep": 5, "rep_with": "hanakawa", "items": {"elixir": 1}}}

Q["off_the_map"] = {
    "title": "The Road Off the Map", "type": "main", "chapter": 2, "region": "The Old Pass", "auto": True, "requires": ["straw_hat"],
    "description": "Behind Hanakawa a road goes up into the mountains, and it is on no map. Shiori Kasumi has given you her grandfather's seal, and one more question than you came with.",
    "steps": [
        {"id": "guard", "type": "talk", "text": "Show the seal to the guard on the mountain road", "npc": "pass_guard", "event": "guard_steps_aside",
         "lines": ["Road's closed. It doesn't go anywhere. I'm here so that people don't get lost on it.",
                   "@elara How long have you been standing here?",
                   "@pass_guard Nine winters. ...Is that the lord's seal? Then I didn't see you. That's easy, round here.",
                   "If you find out where it goes, I'd like to know. I've had a lot of time to wonder."]},
        {"id": "monkeys", "type": "flag", "flag": "pass_clear", "text": "Climb the pass", "pos": PASS},
        {"id": "over", "type": "flag", "flag": "tsukimi_seen", "text": "Go on over the pass", "pos": SADDLE},
        {"id": "natsu", "type": "talk", "text": "Speak with the old woman by the hearth", "npc": "natsu", "set_flag": "natsu_met",
         "lines": ["You came over the pass, in all that snow, on foot. You're either lost or you're honest. Sit. There's soup. It's radish.",
                   "Natsu. That's Goro on the roof, and Hana telling him how. Riku is behind the woodpile. He's never seen a stranger.",
                   "And Sayo has the boat. That's the whole of Tsukimi. There used to be a hundred and forty of us.",
                   "@kaizen I know.",
                   "@natsu I know you know. You stood up there by the shrine that evening with your hat in your hands. I saw you.",
                   "You wouldn't do it. And you didn't come down and tell us, either. That's two things, not one. ...Eat something.",
                   "Once a year everybody here set a lantern on the lake and said out loud the worst thing they had done.",
                   "And after that nobody ever spoke of it again. It was a good custom. You'd be surprised what people carry about.",
                   "That year we had starved, with the lord's storehouse full. And he'd written in his book that he shared the rice.",
                   "My husband was going to say so, out there, in front of everybody. The clan got to hear of it.",
                   "@elara They burned a whole village, so that one man wouldn't say one sentence?",
                   "@natsu Yes, dear. That is what they did.",
                   "The one who lit it had learned the sword here, in the temple. His name hung over the door with the others.",
                   "The crow-men had it down the winter after. They like a thing with gold in it. Four pieces, four nests, round the lake."]},
        {"id": "scraps", "text": "Take the four pieces of the name board out of the crow-men's nests", "goals": [
            {"type": "flag", "flag": "scrap_1", "text": "The burnt house by the east path", "place": "A nest", "pos": ts(24, 50)},
            {"type": "flag", "flag": "scrap_2", "text": "The ruin on the west shore", "place": "A nest", "pos": ts(-66, 20)},
            {"type": "flag", "flag": "scrap_3", "text": "Under the willow on the east shore", "place": "A nest", "pos": ts(58, -14)},
            {"type": "flag", "flag": "scrap_4", "text": "The old one, at the far end of the lake", "place": "A nest", "pos": ts(-33, -35)}]},
        {"id": "read", "type": "talk", "text": "Bring the pieces to Natsu", "npc": "natsu", "set_flag": "name_read",
         "lines": ["Let me see. They've chewed that one. ...T. E. R. U. 'Teru.' That's an old word. It means a light.",
                   "And what's left of him calls itself Kage, and that's a shadow. So that was the whole of it. A light, and what it throws.",
                   "What a thing to call a baby. Somebody must have been very happy that day.",
                   "@kaizen Te... ...No. I can hear it. It won't stay in my mouth.",
                   "@natsu It won't stay in anybody's. It was cut out, in front of that stone. It'd have to be put back where he can see it.",
                   "Go up and ask the lions. First and Last. They hear every name that goes up those stairs. And be polite. They mind that."]}],
    "rewards": {"coins": 220, "xp": 760, "rep": 6, "rep_with": "hanakawa", "items": {"elixir": 2}}}

Q["first_and_last"] = {
    "title": "First and Last", "type": "main", "chapter": 2, "region": "Tsukimi", "auto": True, "requires": ["off_the_map"],
    "description": "Two temple lions of old stone sit at the gate above Tsukimi. One has his mouth open, to say the first word. The other keeps his shut, to hold the last. They fight by a rule: one at a time, face to face, and the other waits.",
    "steps": [
        {"id": "stair", "type": "flag", "flag": "lions_greeted", "text": "Climb the stair to the temple", "pos": TEMPLE},
        {"id": "lions", "type": "flag", "flag": "lions_free", "text": "Meet First as the rule asks: one at a time, face to face", "pos": TEMPLE},
        {"id": "hollow", "type": "inspect", "text": "Look inside the temple hall", "place": "The hall", "pos": HOLLOW, "model": "", "label": "Look into the hollow", "range": 2.4, "pickup_anim": False,
         "lines": ["Behind the altar there is a hollow in the rock, the size of two fists. Something lay in it for a very long time.",
                   "On the floor in front of it is a ring of lamp black, quite round. A lantern stood there, burning, for hours.",
                   "@elara He didn't break in. Look, there isn't a scratch. He just stood here with his light and talked to them.",
                   "@kaizen It was the spring festival. Nobody had put a lantern on that lake for ten years. And then one night somebody did.",
                   "@elara A man with a lantern. Again. ...He talked to my grandmother. He talked to your teacher. What does he say to people?"]},
        {"id": "step", "type": "flag", "flag": "phantom_learned", "text": "Go back to First", "pos": TEMPLE}],
    "rewards": {"coins": 200, "xp": 900, "rep": 6, "rep_with": "hanakawa", "items": {"oath_gold": 2}}}

Q["nightfall"] = {
    "title": "Nightfall", "type": "main", "chapter": 2, "region": "Hanakawa", "auto": True, "requires": ["first_and_last"],
    "description": "There are two names left on the order. One is a blank line, where Kaizen wouldn't sign. The other is the old lord's, and he is sitting up there in the keep with a hundred lamps.",
    "steps": [
        {"id": "shiori", "type": "talk", "text": "Tell Shiori what you found", "npc": "shiori",
         "on_start_lines": ["@kaizen That's the bell of the keep. Down in the town. ...Nobody has rung that since I was a boy."],
         "lines": ["You came back. I rang the bell. I didn't know what else to do that was loud.",
                   "@elara There was a village. It's called Tsukimi. A hundred and forty people.",
                   "@shiori ...'Shared with all, the winter rice.' I've read that line so often. I thought: how kind of us.",
                   "He knows somebody is coming. He's started talking to the corners. I think it's tonight.",
                   "Now, my idea. This man only comes where it's dark. And there are four stone lanterns on the square that won't stay lit.",
                   "Since spring. I've tried new wicks. I've tried asking nicely. What do you have that belongs in four places?",
                   "@kaizen ...Four pieces of a name.",
                   "@shiori Then I'm right. I'd rather not be. Will you go up and see him first? He ought to be asked. To his face."]},
        {"id": "hisato", "type": "talk", "text": "Speak with Lord Hisato at the top of the keep", "npc": "hisato", "set_flag": "hisato_heard",
         "lines": ["Stand in the light, please. Both feet. ...Yes. You have one, each of you. Good. One has to look.",
                   "Lamp oil was nine silver the jar in autumn. It's fourteen now. I have burned four hundred jars.",
                   "@shiori Grandfather. They've been to Tsukimi.",
                   "@hisato There is no such place. I took it off the map myself. ...The rice stood at forty that winter. Nobody remembers that.",
                   "I had the good name of a whole clan in one hand, and a hundred and forty people in the other. A lord has to choose.",
                   "@kaizen You had a storehouse.",
                   "@hisato ...Yes. It was full. We sold it in the spring, at sixty.",
                   "He was the best of them. He said: my lord, is this truly your order? And I said yes. And in the morning I said no.",
                   "I have thought about that. It was only two words. He'll come by the corner with the bad lamp. I've moved my bed twice."]},
        {"id": "midnight", "type": "flag", "flag": "nightfall_begun", "text": "Wait on the square until midnight", "pos": SQUARE},
        {"id": "kage", "type": "flag", "flag": "kage_beaten", "text": "Put the four pieces in the four lanterns, and stop Kage", "pos": SQUARE}],
    "rewards": {"coins": 350, "xp": 1200, "rep": 10, "rep_with": "hanakawa", "items": {"oath_gold": 3, "elixir": 2}}}

Q["one_line"] = {
    "title": "One Line", "type": "main", "chapter": 2, "region": "Hanakawa", "auto": True, "requires": ["nightfall"],
    "description": "Shiori has brought the clan's book down to the square, and it is open at the empty line. The stone lies next to it. Whatever is written there will have been true.",
    "steps": [
        {"id": "hear", "text": "Decide whose name goes in the book", "goals": [
            {"type": "talk", "optional": True, "text": "Hear Kage", "npc": "kage", "set_flag": "kage_heard",
             "lines": ["Good evening. You've been very patient with me. I'm told I was a difficult guest.",
                       "I asked him if it was truly his order. He said yes. I've gone over it a great many times, and I still find that I went.",
                       "There were lanterns on the lake. We lit the roofs from them. You may as well know that. Somebody ought to.",
                       "And then nobody did. That was the part I couldn't stand. I hadn't even done it. There was no one there who had.",
                       "@elara Who gave you the stone?",
                       "@kage A pleasant man with a lantern. He asked what I would like to be called. Nobody had asked me that in ten years.",
                       "I'll tell you something about him, since you were civil. I know shadows. He hadn't got one."]},
            {"type": "talk", "optional": True, "text": "Hear Kaizen", "npc": "kaizen",
             "lines": ["You want to know if I want it back.",
                       "My mother scrubs floors in another town, under another name. She used to grow plums. ...Yes. I want it back.",
                       "And I keep seeing what that old woman said. Two things, not one. I didn't light it. I went home.",
                       "Don't ask me to choose. I'd choose wrong, and I'd be very sure about it."]},
            {"type": "talk", "optional": True, "text": "Hear Natsu", "npc": "natsu",
             "lines": ["I walked. It's only a pass. I wanted to see what the lights looked like from this side.",
                       "There's no name on that lake I couldn't tell you. A hundred and forty. I say them in the evenings, washing up.",
                       "When I'm gone, that's Riku's job. He's seven. ...I'd like it if it didn't have to be somebody's job.",
                       "@shiori There's only room for one line.",
                       "@natsu There always is, dear."]},
            {"type": "flag", "flag": "honour", "text": "Take up the brush, and write", "pos": hk(0, -55.4)}]},
        {"id": "isolde", "type": "flag", "flag": "isolde_home", "text": "Go with Elara to the tea house", "pos": hk(-6.6, -26.4)},
        {"id": "genta", "type": "talk", "text": "Hear what Genta at the noodle shop wants to tell you", "npc": "hk_genta", "event": "act_two_ends",
         "lines": ["You're the ones who ask about odd people? I've got one. A boy. No shoes on. Nine bowls. I counted.",
                   "He asked who was king these days. I said, which king? And he laughed until he fell off the bench.",
                   "@elara How old was he?",
                   "@hk_genta Ten? But he talked like my grandfather. He said he hadn't had a noodle in two thousand years.",
                   "He paid with this. It isn't money, is it? It's a stone. It's warm.",
                   "@elara ...Where did he go?",
                   "@hk_genta South. The desert road. He asked if it was still hot there. I said, it's a desert. He seemed so pleased."]}],
    "rewards": {"coins": 260, "xp": 900, "rep": 12, "rep_with": "hanakawa", "items": {"oath_gold": 2, "elixir": 1}}, "on_complete_flags": ["act2_done"]}


def check(limit=120):
    """No line longer than a phone can show at a glance."""
    keep = act1_law.Q
    act1_law.Q = Q
    try:
        return act1_law.check(limit)
    finally:
        act1_law.Q = keep


if __name__ == "__main__":
    for b in check():
        print(*b)
