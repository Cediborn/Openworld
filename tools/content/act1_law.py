"""The second half of Act 1, "The Law" (Phase 4): six quests, from the maker's mark on the shard to
the question of who wears the crown of the west. build_quests.py puts them in with the rest.

Design, voices and the true answers: design/narrative/act-1-the-law.md. The people, the places they
stand and the scenes between the steps are ActOne's (game/scripts/act_one.gd, data/act_one.json).
A line that begins with "@id " is that person's. No line is longer than 120 characters.

"scholar" is Aldric, the travelling scholar ("aldric" was already the priest, now Father Ambrose).
"""

MUSTER = [-615, -335]
RING = [-790, -320]
GATE = [-700, -112]
REGISTER = [-296.6, 164.4]

QUESTS = {}
Q = QUESTS

Q["the_mark"] = {
    "title": "The Mark", "type": "main", "chapter": 1, "region": "Brickton", "auto": True, "requires": ["stone_hart"],
    "description": "The shard that was driven into the Hart carries Valcourt's mark. Bram knows every smith this side of the mountains. And somebody at his forge knows what the mark on your arm is.",
    "steps": [
        {"id": "bram", "type": "talk", "text": "Show Bram the shard", "npc": "smith", "speaker": "",
         "on_start_lines": ["@elara Bram will know that mark for certain. He can tell a smith by the hammer, the way I can tell a cook by the soup.",
                            "@elara And I'm coming with you. Not to the next hill. All the way. I've packed.",
                            "@elara Don't look at me like that. You pull spikes out of giants with your bare hands. Somebody has to carry bandages."],
         "lines": ["Give it here. ...Crown steel, drawn thin, and cooled in something it didn't like. It's violet right through.",
                   "And that's Valcourt's mark. The old king's crown with a stroke across it.",
                   "Lord Odran had it cut the year he stopped looking for an heir. You'll find it on every tax chest in the west.",
                   "One smith there could have made this. But he'd need telling where to stand, and on what, and when it was asleep.",
                   "@scholar Now that is a very good question. Who told him?"]},
        {"id": "aldric", "type": "talk", "text": "Speak with the stranger by the forge", "npc": "scholar", "set_flag": "met_aldric",
         "lines": ["You should put a glove on that hand. Some people would know what it is, and not all of them would ask politely.",
                   "My name is Aldric. I have spent my life on one question, and you seem to be wearing the answer.",
                   "It's a seal. The one that lay under your barrow. When it broke, it looked for somewhere else to be, and there you stood.",
                   "@elara My grandmother wrote about it. Here. She thought there were five.",
                   "May I? ...She presses hard, your grandmother. One can read it from the back of the page. I never had the pleasure.",
                   "She's quite right. Five, one to each realm. The Law was yours. If it has been taken, I should like to see the lock.",
                   "Would you show me the Hart? I'll go on ahead. I walk slowly, and I enjoy it."]},
        {"id": "ring", "type": "flag", "flag": "hart_turned", "text": "Meet Aldric at the Hart's Ring", "pos": [-771, -315]},
        {"id": "lesson", "type": "flag", "flag": "oathguard_learned", "text": "Learn to hold the oath", "pos": RING},
        {"id": "after", "type": "talk", "text": "Speak with Aldric", "npc": "scholar", "event": "aldric_leaves",
         "lines": ["Oathguard. It was the first one anybody learned. A ploughman thought of it, I believe. It's usually a ploughman.",
                   "Now listen, because I won't be here tomorrow. Whoever has the Law can make an oath that does not end.",
                   "You have met the king's guard. They won't stop for a sword. They swore to a crown, and it never let them go.",
                   "Only the crown's own blood can do that.",
                   "@elara There isn't any. The old king's house died out in the plague winter. Everybody knows that.",
                   "Everybody does. It's a strange thing, everybody. Ask your priest what he wrote down that week. They write it all down.",
                   "I'm taking the long way round. But we'll meet again. I am quite sure of it."]}],
    "rewards": {"coins": 80, "xp": 260, "rep": 4, "items": {"potion": 2}}}

Q["the_falconer"] = {
    "title": "The King's Falconer", "type": "main", "chapter": 1, "region": "Whitecrest Hills", "auto": True, "requires": ["the_mark"],
    "description": "Only the crown's own blood can let the king's guard go, and everybody knows the old king's house is dead. But the priest who wrote it down has had twenty-one years to think about it.",
    "steps": [
        {"id": "ambrose", "type": "talk", "text": "Ask Father Ambrose about the old king's house", "npc": "aldric",
         "lines": ["The royal house? That was the plague winter. I was the youngest here, so I held the candle while my master wrote.",
                   "The king died on a Monday, his son on the Thursday. We buried them at night, so that nobody would stand close together.",
                   "And a little girl, four years old. It's in the register, at the back of the library. The page with wax on it.",
                   "I never liked that page. Go on. You look like somebody who puts things back where they found them."]},
        {"id": "register", "type": "inspect", "text": "Find the page with wax on it", "pos": REGISTER, "model": "", "label": "Open the old register", "range": 2.0,
         "lines": ["Small, quick writing. 'Edmund, king. Aurel, his son.' And under them: 'Maelis, the son's daughter, aged four.'",
                   "The line about the child has been crossed out. One careful stroke, the way you put right a mistake.",
                   "In the margin, a falcon as small as a fingernail, and: 'The falconer took her. Mender forgive me, I wrote dead.'",
                   "@elara The king's falconers had their hides in the hills above Whitecrest. Grandmother used to buy feathers there.",
                   "@elara She'd be twenty-five. Think of it. She'd be older than me."]},
        {"id": "falcon", "type": "flag", "flag": "mews_found", "text": "Look for falcons in the hills above Whitecrest", "pos": [-516, -606]},
        {"id": "riders", "type": "flag", "flag": "riders_beaten", "text": "Stop Lord Odran's soldiers", "pos": [-630, -690]},
        {"id": "perrin", "type": "talk", "text": "Speak with the last of the soldiers", "npc": "perrin", "event": "gauntlet",
         "lines": ["Don't. Please. I'm Perrin. I'm from Brickton, I'm nobody. My mother sells eggs.",
                   "I'd put it down if I could. It won't open. We swore in spring, with his hand on our heads, and it hasn't opened since.",
                   "I sleep with it. I eat with the other one.",
                   "@elara Let me see. ...There's no lock on it. There's nothing holding it. It's only shut.",
                   "@maelis Oh, for pity's sake. Let the boy go."]},
        {"id": "freed", "type": "choose", "text": "Tell Perrin where to go", "npc": "perrin", "flag": "perrin",
         "lines": ["...It opened. How did you do that?",
                   "@maelis I didn't do anything. I only said it.",
                   "@elara You said it, and it let go. Nobody can do that. Nobody but...",
                   "@maelis Don't. I have gone twenty-one years without anybody saying it out loud.",
                   "@perrin What do I do now? I've still got the coat on."],
         "options": [
             {"id": "home", "event": "perrin_goes", "text": "Go home, Perrin.",
              "lines": ["Home. Yes. ...The yellow house, by the well. Is it still yellow?"]},
             {"id": "tell", "event": "perrin_goes", "text": "Go back, and tell the others it can be undone.",
              "lines": ["They won't believe me. ...Some of them will. Dunstan's lot will. All right. All right."]}]},
        {"id": "maelis", "type": "choose", "text": "Speak with the falconer", "npc": "maelis", "flag": "maelis_promise", "event": "met_maelis",
         "lines": ["Sit down. Not there, that's the bird's.",
                   "I was four. I remember a red carpet, and a cold hand, and then a very long time under a cloak with a falcon.",
                   "He called me Mae. When I was twelve he told me the rest. Then he said: now you know it, so now you can forget it.",
                   "I know what you want. Forty men are standing in a field, and I could let them go. And then there'd be something else.",
                   "So before I pick up my coat. Nobody puts a crown on my head unless I say so. Can you promise me that?"],
         "options": [
             {"id": "given", "event": "promise", "text": "Nobody crowns you unless you say so. You have my word.",
              "lines": ["...People don't usually say it as if it weighed anything. All right.",
                        "After dark, then, when they're up. I'll meet you at their camp. Bring the list you took out of the chest."]},
             {"id": "refused", "event": "promise", "text": "I can't promise what other people will do.",
              "lines": ["That's honest. I'd have liked the other answer.",
                        "I'm coming anyway. Not for you. For them. After dark, at their camp. Bring the list you took out of the chest."]},
             {"id": "", "text": "Let me think.", "lines": ["Think. I'll feed him. He gets short with people when he's hungry, and so do I."]}]}],
    "rewards": {"coins": 120, "xp": 340, "rep": 4, "items": {"elixir": 1}}, "on_complete_flags": ["met_maelis"]}

Q["word_from_the_crown"] = {
    "title": "Word from the Crown", "type": "main", "chapter": 1, "region": "The Last Muster", "auto": True, "requires": ["the_falconer"],
    "description": "Forty of the old king's guard swore to stand by their fire until word came. No word came. Maelis Caldor has a list of their names, and the only voice that can end it.",
    "steps": [
        {"id": "night", "type": "flag", "flag": "roll_begun", "text": "Meet Maelis at the Last Muster after dark", "pos": MUSTER},
        {"id": "roll", "type": "flag", "flag": "roll_called", "text": "Keep them off Maelis until she has read every name", "pos": MUSTER},
        {"id": "maelis", "type": "talk", "text": "Speak with Maelis", "npc": "maelis", "set_flag": "the_word",
         "lines": ["That's all of them. ...That's all of them.",
                   "He made a mark for every night. The captain. Eleven years of them, in rows of seven, very neat.",
                   "And the oath is on the first page. It's in a Caldor hand. My own family wrote it, and then nobody sent word.",
                   "@elara You aren't him. That was two hundred years ago.",
                   "@maelis No. But there's nobody else left to be ashamed of it, so I'll have to do it properly.",
                   "@maelis If you meet any more of them on the roads, you have my word. I mean that. You have it. Use it."]}],
    "rewards": {"coins": 100, "xp": 420, "rep": 8, "items": {"oath_gold": 2}}}

Q["house_of_valcourt"] = {
    "title": "The House of Valcourt", "type": "main", "chapter": 1, "region": "Valcourt", "auto": True, "requires": ["word_from_the_crown"],
    "description": "Lord Odran is only as strong as the people who stand behind him. There is a book their oaths are written in, a chest of pay they haven't seen, and a captain who has started counting.",
    "steps": [
        {"id": "plan", "type": "talk", "text": "Make a plan with Maelis", "npc": "maelis",
         "lines": ["He'll know by now. Somebody will have told him there's a woman with a bird who opens hands.",
                   "@elara Then we go to him before he comes to us.",
                   "@maelis The three of us. Through the front gate. Past all those people who can't put their swords down.",
                   "@maelis So, fewer people. There's a book. They write their names in it when they swear. It's in his study, upstairs.",
                   "@maelis There's a wagon of tax money on the west road, every day. Half his guard haven't been paid since summer.",
                   "@maelis And there's his captain, Thessaly Marr, at the post on the west road. She counts things. I think she's frightened.",
                   "@maelis Any one of those would help. All three would help more. Come and find me here when you're ready."]},
        {"id": "ways", "text": "Do one of these, or all three", "goals": [
            {"type": "flag", "flag": "valcourt_book", "optional": True, "text": "The Book: the servants' door, at night", "place": "The Book", "pos": [-583, -92]},
            {"type": "flag", "flag": "tax_pay", "optional": True, "text": "The Pay: the wagon on the road, by day", "place": "The Pay", "pos": [-704, -3]},
            {"type": "flag", "flag": "marr_turned", "optional": True, "text": "The Captain: the west road post", "place": "The Captain", "pos": [-715, -210]},
            {"type": "talk", "text": "Tell Maelis you are ready", "npc": "maelis", "needs_any": ["valcourt_book", "tax_pay", "marr_turned"],
             "waiting": ["Not yet. We'd be three people walking into a wall. The book, the money or the captain. Start with one."],
             "lines": ["Is that enough? No, don't answer. You'd say yes, and I'd believe you.",
                       "@elara He has his supper at dusk. He'll hate it.",
                       "@maelis Then dusk. At his front gate, like guests."]}]}],
    "rewards": {"coins": 160, "xp": 420, "rep": 6, "items": {"elixir": 2}}}

Q["the_iron_crown"] = {
    "title": "The Iron Crown", "type": "main", "chapter": 1, "region": "Valcourt", "auto": True, "requires": ["house_of_valcourt"],
    "description": "At dusk, at the front gate, like guests. Lord Odran has the Law on his arm and an iron crown on his head, and he believes that he is the only thing holding the roof up.",
    "steps": [
        {"id": "gate", "type": "flag", "flag": "court_entered", "text": "Walk in at Valcourt's front gate at dusk", "pos": GATE},
        {"id": "fight", "type": "flag", "flag": "odran_beaten", "text": "Defeat Lord Odran", "pos": [-662, -112]},
        {"id": "stone", "type": "flag", "flag": "law_taken", "text": "Take back the Law", "pos": [-645, -112]}],
    "rewards": {"coins": 300, "xp": 700, "rep": 10, "items": {"oath_gold": 3, "elixir": 2}}}

Q["who_wears_it"] = {
    "title": "Who Wears It", "type": "main", "chapter": 1, "region": "Valcourt", "auto": True, "requires": ["the_iron_crown"],
    "description": "The iron crown is lying on the steps of Valcourt, and everybody is looking at you.",
    "steps": [
        {"id": "hear", "text": "Decide who has the crown of the west", "goals": [
            {"type": "talk", "optional": True, "text": "Hear Maelis", "npc": "maelis",
             "lines": ["I've been watching the kitchen windows. Somebody lit a lamp up there, and nobody told them to.",
                       "I don't know what a queen does. I know what a falconer does. You feed them, and you open your hand.",
                       "I read forty names out loud. I'd do a good deal never to have to do that again.",
                       "So ask me. If you want to know, ask me. Don't hand it to me like a plate."]},
            {"type": "talk", "optional": True, "text": "Hear Lord Odran", "npc": "odran", "set_flag": "odran_heard",
             "lines": ["I know every drain in this country, and every debt. She knows birds. I don't say that to be unkind.",
                       "Give me the stone for one moment more. Not on my arm. Under my hand.",
                       "Let me swear on it, in front of all of them. To the Law this time, and not to me.",
                       "Then I could not break it if I wanted to. That is what it's for, isn't it? I had it the wrong way round."]},
            {"type": "talk", "optional": True, "text": "Hear Captain Marr", "npc": "marr",
             "lines": ["You're asking me? I've got nineteen people standing on a lawn, looking at their own fingers.",
                       "It gets decided at four tables anyway. Brickton, Swanmere, Whitecrest, here. They just never sit at the same one.",
                       "Put them in one room. Let them shout. I'd sleep better, listening to people shout."]},
            {"type": "flag", "flag": "crown", "text": "Take up the iron crown, and decide", "pos": [-648.5, -112]}]},
        {"id": "nell", "type": "talk", "text": "Speak with Nell, the maid", "npc": "vc_maid", "event": "act_ends",
         "on_start_lines": ["@elara Wait. That girl by the door has been trying to catch my eye for an hour."],
         "lines": ["It's you, miss. You smell of thyme. There was an old lady here in the autumn, and she smelled just the same.",
                   "@elara What old lady?",
                   "@vc_maid Small. Quick hands. She wanted to warn his lordship about something under a hill. He had her shown out. Politely.",
                   "@vc_maid There was a gentleman waiting for her at the gate, with a lantern. In the middle of the day, miss!",
                   "@vc_maid They took the east road. She didn't look back. I thought: she looks like someone who's being very careful.",
                   "@elara ...East. She's alive. She walked out of that hill, and she's alive, and she went east.",
                   "@elara Who carries a lantern in the middle of the day?"]}],
    "rewards": {"coins": 200, "xp": 600, "rep": 12, "items": {"oath_gold": 2}}, "on_complete_flags": ["act1_done"]}


def check(limit=120):
    """No line longer than a phone can show at a glance."""
    bad = []

    def walk(o, where):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("lines", "waiting", "on_start_lines"):
                    for l in v:
                        t = l.split(" ", 1)[1] if l.startswith("@") else l
                        if len(t) > limit:
                            bad.append((len(t), where, t))
                else:
                    walk(v, where + "/" + str(k))
        elif isinstance(o, list):
            for i, v in enumerate(o):
                walk(v, where + "/%d" % i)
    walk(Q, "")
    return bad


if __name__ == "__main__":
    for b in check():
        print(*b)
