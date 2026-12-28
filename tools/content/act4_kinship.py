"""Act 4, "Kinship" (Phase 5): six quests at Kwaeso, from a supper with one stool too many to the question when they go.
build_quests.py puts them in with the rest.

Design, voices and the true answers: design/narrative/act-4-kinship.md. The people, where they stand and the scenes between
the steps are ActFour's (game/scripts/act_four.gd, data/act_four.json, written by act_four_data.py).
A line that begins with "@id " is that person's. A line that is a dict {id: words} is said by the first of those who is
with you (Story.pick), or by nobody. No line is longer than 120 characters.
"""
import math

import act3_pride
from act3_pride import _at

village = _at(470.23, 470.23, 0.7853982)       # Kwaeso's own plan (scripts/kwaeso.gd): x, z
_old = _at(511.0, 703.0, -2.601)               # the old town's (tools/blender/old_town.py), z the other way round


def kw(phi, r):
    """A place at bearing phi and radius r from the round hall (0: the entrance)."""
    a = math.radians(phi)
    return village(math.sin(a) * r, math.cos(a) * r)


def old(x, y):
    return _old(x, -y)


GATE = kw(0, 52)
HALL = kw(180, 17)
YARD = kw(180, 34)
FORD = [503.5, 635]
NET = [541.5, 599.5]
GRAVE = [556, 455]
BAOBAB = [526.65, 588.31]
HOUSE = old(0, 4.4)
GROUND = old(0, -8)
TREE = old(-6, 11)

QUESTS = {}
Q = QUESTS

Q["one_place"] = {
    "title": "One Place Too Many", "type": "main", "chapter": 4, "region": "Kwaeso", "auto": True, "requires": ["who_pays"],
    "description": "The twins buried their grandfather in the rains. The night before last he sat down at the table and asked where his stool was.",
    "steps": [
        {"id": "ride", "type": "flag", "flag": "home_seen", "text": "Ride to Kwaeso, all of you together", "pos": GATE,
         "on_start_lines": ["@osei We're going now. Not in the morning. Now.",
                            "@asare It's the middle of the night, Osei.",
                            "@osei Then it's the middle of the night there too!",
                            "@elara All of us. Nobody says 'we buried him' and then rides home with only half of you.",
                            {"kaizen": "...I have never met anybody's grandfather who came back. I'd like to be polite."}]},
        {"id": "table", "type": "flag", "flag": "table_sat", "text": "Go to the twins' house, on the far side of the round hall", "pos": YARD},
        {"id": "afia", "type": "talk", "text": "Speak with the little girl by the fire", "npc": "afia",
         "lines": ["It's from Tuesday.",
                   "This bit here is from Tuesday. The rest is from Friday. Adwoa counts them. I'm winning.",
                   {"elara": "Does anything hurt, sweetheart?", "asare": "Does it hurt, Afia?", "osei": "...Does it hurt?", "kaizen": "Are you ill?"},
                   "@afia I'm only tired. My brother wants to play *all* the time. He used to be the one who got tired first.",
                   "That's him. That's Ato. He's five.",
                   "He was five last year as well.",
                   "Don't tell Mama I said I'm tired. She's so happy."]},
        {"id": "chief", "type": "talk", "text": "Speak with Nana Osei, the chief", "npc": "kw_chief",
         "lines": ["Akwaaba, stranger. You find us on a good day. They're all good days now.",
                   "Eleven. In the rains we carried them out, one after the other. And then I woke up, and my brother was coughing outside.",
                   "He beat me at oware last night. He cheats. He always cheated. I'd missed it so much that I let him.",
                   {"asare": "Nana. The children's hair.", "osei": "Nana, Afia's hair is *grey*!", "elara": "The children are going grey, Nana.", "kaizen": "Your children are going grey."},
                   "@kw_chief Children go grey. It was a bad year.",
                   "...I'm not a fool. I know what I'm not looking at. Ask Adwoa, if you have to ask somebody.",
                   "Don't ask me. I've got a brother."]}],
    "rewards": {"coins": 160, "xp": 1000, "rep": 5, "rep_with": "kwaeso", "items": {"elixir": 1}}}

Q["left_behind"] = {
    "title": "What They Left Behind", "type": "main", "chapter": 4, "region": "Kwaeso", "auto": True, "requires": ["one_place"],
    "description": "Eleven people have come home to Kwaeso. They laugh, they give advice, and they don't eat. And every morning somebody who is alive is a little older.",
    "steps": [
        {"id": "healer", "type": "talk", "text": "Ask Adwoa the healer about the grey hair", "npc": "kw_healer",
         "lines": ["Sit there. I'm not going to treat you, I'm going to count you. ...Four. And you only came yesterday.",
                   "I keep a string for everybody, and I tie a knot for each grey hair. Afia's has forty-one knots. She's seven.",
                   "The dead don't eat. People tell me that as if it were good news. Nobody lives on nothing.",
                   "I think they live on *us*. A day here, a week there. Whoever loves them most goes fastest.",
                   {"elara": "Then it has to stop.", "asare": "Then they can't stay.", "osei": "So what do we do? Shoot my *grandfather*?", "kaizen": "Then it must be stopped."},
                   "@kw_healer Tell that to Esi. She's got her mother back. I've gone over there twice to say it. Both times I said 'good morning'.",
                   "How they came back isn't leaves and bark. That's stools. Ask Efua. She's always walking round the hall."]},
        {"id": "stools", "type": "talk", "text": "Ask Efua the storyteller about the stools", "npc": "kw_storyteller",
         "lines": ["Stools! Good. Nobody ever asks about stools. They always want the one about the spider.",
                   "Your stool is yours. What you are soaks into it, a little every day. And when you get up, you lay it on its side.",
                   "Because if you leave it standing, anybody who comes by could sit down on it. *Anybody*. So you lay it down.",
                   "And when you die we lay it down one last time. It goes to the stool house, and we say 'nante yie'. Go well.",
                   "Opanyin Boadu has kept that house for forty years. He knows the name of everyone who ever died here.",
                   "Somebody has stood eleven of them up again. And called.",
                   {"osei": "Then we go over there and kick them over!", "asare": "Then we lay them down again.", "elara": "Then somebody only has to lay them down again.", "kaizen": "Then we lay them down."},
                   "@kw_storyteller You can't lay down a stool while somebody holds on to it. And somebody is making them hold on.",
                   "But everybody left something behind that they weren't finished with. For *that* you'd let go of a stool.",
                   "Go round the houses. Ask what people kept. We never throw anything away. It isn't tidy, but it's a good rule."]},
        {"id": "things", "text": "Find out what they left behind", "goals": [
            {"type": "talk", "text": "Akua, the spice seller", "npc": "kw_akua", "set_flag": "thing_pipe",
             "lines": ["My father's pipe? It's here. It's been under the pepper since the rains. I can't smoke it, and I can't throw it out.",
                       "Kwadwo, the palm-wine tapper. He fell out of his own tree, at seventy-one. He'd always said it was a good tree.",
                       "I gave it to him the first day he was back. He said, 'later, later'.",
                       "He never in his life said 'later' to that pipe.",
                       "...Take it. Maybe he'll have it from a stranger."]},
            {"type": "talk", "text": "Abena, the weaver", "npc": "kw_abena", "set_flag": "thing_comb",
             "lines": ["Akosua's comb. My sister. Hair down to here, and late for everything. She was late for her own wedding. Twice.",
                       "She was combing it when she went. She said, 'tell them I'm coming.'",
                       "She sits at the loom with me now, all day long. She doesn't comb it any more. It's always done.",
                       "I'd give every cloth on this wall if she'd keep me waiting once. ...Here. You take it."]},
            {"type": "talk", "text": "Yaw, the drum maker", "npc": "kw_yaw", "set_flag": "thing_song",
             "lines": ["My father Ntim made the best drums on this river, and he was writing a song. Nine years. I've got the first half.",
                       "*Dum, da-da dum, da-da...* And there he always stopped, and laughed. 'The rest is for when you're ready!'",
                       "And now he's back, and I asked him. 'Papa, how does it go on?' He smiled at me. 'How does what go on?'",
                       "I'll teach you the first half. It's easy. You'll never get it out of your head again. I'm sorry about that."]},
            {"type": "talk", "text": "Kofi", "npc": "kw_kofi", "set_flag": "thing_snare",
             "lines": ["That? That's a snare. For bush pig. My father Kwaku made it. He was going to catch one that week.",
                       "He was going to catch one that week for forty years. People laughed. *I* laughed. Look at it. It's like new.",
                       "It came to me with the house. So now I'm going to catch one this week. Somebody has to.",
                       "I go out every morning. In the evening I'm back, and I don't know where I've been. I'm so tired, you know?",
                       "...He hasn't asked for it. Not once. You'd think he'd ask."]},
            {"type": "inspect", "text": "The fishing net by the river", "place": "The river", "pos": NET, "model": "", "label": "Look at the net", "look": [2.9, 1.5, 0.95], "range": 3.0, "pickup_anim": False, "set_flag": "thing_net",
             "lines": ["A net hangs between two poles by the water. Half of it is old. The other half is new, and very neat.",
                       "The last knot hasn't been pulled tight. The needle is still in it.",
                       {"osei": "Kwesi's. A crocodile had his basket, so he went in after it. He got the basket back.", "asare": "Kwesi's. He went in after a crocodile that had his basket. He got the basket back.",
                        "elara": "Somebody was going to come back to this in the morning.", "kaizen": "He was going to finish it in the morning."},
                       "You roll it up, needle and all. It's heavier than it looks."]},
            {"type": "inspect", "text": "The stranger's grave by the ring road", "place": "The ring road", "pos": GRAVE, "model": "", "label": "Look at the hat", "look": [2.0, 1.35, 0.15], "range": 3.0, "pickup_anim": False, "set_flag": "thing_hat",
             "lines": ["A small grave with a ring of white stones. The palm wine in the cup is fresh. Somebody has put a hat on it.",
                       {"asare": "A trader. He came through with the fever, and nobody knew his name. We buried him as one of ours.", "osei": "Some trader with the fever. Nobody knew his name. Boadu carved him a stool all the same.",
                        "elara": "Adwoa told me. A trader with the fever. Nobody even knew his name.", "kaizen": "A stranger. Somebody brings him wine."},
                       "You look inside the hat. It's written there in small careful letters, for whoever might find it:",
                       "'Rafi, of Jharna. If lost, please return.'",
                       {"elara": "...He *had* one. All this time.", "osei": "...Rafi. He's called Rafi.", "asare": "Rafi. ...Good evening, Rafi.", "kaizen": "Then he isn't a stranger."}]}]},
        {"id": "house", "type": "flag", "flag": "stools_seen", "text": "Cross the ford to the old town, and find the stool house", "pos": HOUSE,
         "on_start_lines": [{"osei": "That's what we can get. Boadu lives out there with his stools, past the river. As kids we weren't allowed to go.",
                             "asare": "Opanyin Boadu lives out there with his stools, past the river. We should let him tell it himself."}]},
        {"id": "supper", "type": "flag", "flag": "boadu_supper", "text": "Have supper with Opanyin Boadu", "pos": GROUND}],
    "rewards": {"coins": 200, "xp": 1200, "rep": 5, "rep_with": "kwaeso", "items": {"elixir": 2}}}

Q["only_story"] = {
    "title": "The Only Story He Hasn't Got", "type": "main", "chapter": 4, "region": "The Forest of Kwaeso", "auto": True, "requires": ["left_behind"],
    "description": "Somebody sits in the top of the great tree who owns every story there is, and knows how each of them ends. He can't be asked. He can only be caught.",
    "steps": [
        {"id": "efua", "type": "talk", "text": "Ask Efua who knows how a story ends", "npc": "kw_storyteller",
         "lines": ["Who knows how a story ends? That's easy. The one who owns them. He bought them all from the sky.",
                   "Some say Ananse. The weavers just say Grandfather. He lives in the great tree, as high up as he likes.",
                   "That's where we learned to weave. Somebody sat under his web for a week, and went home and built a loom.",
                   {"osei": "Right. And how do you catch a spider as big as a house?", "asare": "And how does one ask him?", "elara": "How big is he, exactly?", "kaizen": "How does one catch him?"},
                   "@kw_storyteller Not with a cup. His thread shines at night. Follow it, and *run*. Take the twins, you'll need a nose and an eye.",
                   "He'll cheat. If there are two of him, look at the ground. Thread is light. It doesn't make a step.",
                   "And when you've got him he'll want to be paid. He only takes one thing: something he hasn't heard yet."]},
        {"id": "hunt", "type": "flag", "flag": "weaver_caught", "text": "At night, follow the golden thread from the ford", "pos": FORD,
         "on_start_lines": [{"elara": "You two go with the twins. I'll sit with Afia. Somebody ought to, and it ought to be somebody who sleeps."}]},
        {"id": "story", "type": "flag", "flag": "story_told", "text": "Tell the Weaver a story", "pos": TREE},
        {"id": "gun", "type": "flag", "flag": "pierce_given", "text": "Nana Asare is waiting by the baobab north of the ford", "pos": BAOBAB}],
    "rewards": {"coins": 260, "xp": 1500, "rep": 4, "rep_with": "kwaeso", "items": {"elixir": 1}}}

Q["visitor"] = {
    "title": "A Visitor for Supper", "type": "main", "chapter": 4, "region": "Kwaeso", "auto": True, "requires": ["only_story"],
    "description": "Give them what they left behind, and while they look at it, lay the stool down. That is all there is to it. You only want to have supper first.",
    "steps": [
        {"id": "back", "type": "flag", "flag": "guest_met", "text": "Go home to Auntie Yaa's table", "pos": YARD},
        {"id": "out", "type": "flag", "flag": "yard_empty", "text": "You can't win this. Get everybody out of the yard", "pos": YARD},
        {"id": "nana", "type": "talk", "text": "Speak with Nana Asare", "npc": "nana_asare",
         "lines": ["He sat on my stool. I could feel him on it. Like a cold hand on the back of the neck.",
                   "I've met one like that before, across a clearing. I thought it was a leopard. It *smiled*.",
                   {"osei": "Nana, the gun didn't do anything! He *caught* it!", "asare": "Is that who gave Boadu the stone?", "elara": "Is that who gave Boadu the stone?", "kaizen": "He gave the old man the stone."},
                   "@nana_asare A black coat, and good questions. Boadu told us. We thought, how kind of somebody.",
                   "Now listen. I've been telling myself that it's only a little. But I can count. I could always count.",
                   "Tomorrow night you go over there and you lay them down. Mine too.",
                   "...I'd have liked to see one more harvest. But you always would, wouldn't you? That's how it's made."]},
        {"id": "scholar", "type": "talk", "text": "Find Aldric. He is waiting outside, by the road", "npc": "scholar",
         "lines": ["You're all right? All of you? Good. ...Good. I heard the shot.",
                   "I don't come in, you know. I've no people here. They'd only look at me.",
                   {"osei": "He said to give you his regards! And then he said, don't, because you KNOW!", "asare": "He sent you his regards. Then he said not to bother. He said that you know.", "elara": "He sent you his regards, Aldric. And then he said: don't. He knows.", "kaizen": "He says you know."},
                   "@scholar ...Did he? How odd. What do you suppose he meant by that?",
                   {"osei": "That's what we're asking YOU!", "asare": "We hoped you'd tell us.", "elara": "I thought you could tell *me*.", "kaizen": "..."},
                   "@scholar I've read what he was called. One shouldn't say it so near to a table that's still laid.",
                   "How did he look? Was he well? Did he... did he eat?",
                   "...I only ask."]}],
    "rewards": {"coins": 200, "xp": 1500, "rep": 5, "rep_with": "kwaeso", "items": {"elixir": 2}}}

Q["stool_house"] = {
    "title": "The Stool House", "type": "main", "chapter": 4, "region": "The First Kwaeso", "auto": True, "requires": ["visitor"],
    "description": "Eleven stools, and an old man who knows every name. Nobody wants to do this. Everybody has brought something.",
    "steps": [
        {"id": "things", "type": "talk", "text": "Speak with Auntie Yaa", "npc": "kw_yaa",
         "lines": ["We've talked. All night, in the hall. Nobody shouted. That's how I knew it was serious.",
                   "Esi has brought her mother's ladle. That's Tawiah's stick, from Ama. She's kept it oiled, and she couldn't stand it.",
                   "@afia And that's his goat. It's only got three legs. He'll want it.",
                   "@afia ...I can give it to him. I'm not scared. I just don't want to be the one who says 'time to go in'.",
                   "@kw_yaa You don't have to, my heart. They'll do it.",
                   "Serwaa was here at first light. She'd walked all the way through wet grass, and her feet were dry.",
                   "I asked her what *she'd* left behind. She said, 'he's out there, polishing them.'",
                   "Go tonight. And whatever he does over there: he carried every one of them out of their houses himself. Remember that."]},
        {"id": "fight", "type": "flag", "flag": "boadu_down", "text": "Go to the stool house at night, all of you", "pos": GROUND}],
    "rewards": {"coins": 380, "xp": 1900, "rep": 10, "rep_with": "kwaeso", "items": {"elixir": 2}}}

Q["when_they_go"] = {
    "title": "When Do They Go?", "type": "main", "chapter": 4, "region": "The First Kwaeso", "auto": True, "requires": ["stool_house"],
    "description": "Ten of them stand at the edge of the light, and Serwaa. Nobody is holding on to them any more. The stone only wants to hear when.",
    "steps": [
        {"id": "decide", "text": "Decide when they go", "goals": [
            {"type": "talk", "optional": True, "text": "Hear Nana Asare", "npc": "nana_asare",
             "lines": ["Look at us. It's like the end of a wedding, when nobody wants to be the first to look for his shoes.",
                       "It wants to hear *when*. I've tried to say it. I keep telling it a story instead.",
                       {"osei": "You could stay! You could just... stay.", "asare": "...You could stay a little.", "elara": "Would you stay, if you could?", "kaizen": "You could stay."},
                       "@nana_asare I could. And one day he'd sit at that table as grey as I am, and be twenty-five years old.",
                       "No. I just didn't want to be the one who says it. Nobody ever does. That's how he got the stone in the first place."]},
            {"type": "talk", "optional": True, "text": "Hear Serwaa", "npc": "serwaa",
             "lines": ["Next time I'd like to be asked first. ...There won't be a next time. I know. I was being funny.",
                       "Forty-six years, and we never said goodbye. He'd be in the doorway, and I'd say 'bring back salt'.",
                       "Whatever you tell it, tell it quickly. He's started polishing again."]},
            {"type": "talk", "optional": True, "text": "Hear Boadu", "npc": "boadu",
             "lines": ["Eleven names. I said each of them forty times a day. I never once asked if it was a good moment.",
                       "People came to me when somebody died, and I always knew what to say. I said, 'you'll see, it gets lighter'.",
                       "And then it was me, and I thought: what a stupid thing to tell people."]},
            {"type": "talk", "optional": True, "text": "Hear Ato", "npc": "ato",
             "lines": ["Is Afia asleep? She's always tired now. I wasn't finished.",
                       "Goat's tired too.",
                       "...I'm not. I'm never tired any more. It isn't as good as you'd think."]},
            {"type": "flag", "flag": "kinship", "text": "Pick up the stone, and tell it when", "pos": GROUND}]},
        {"id": "morning", "type": "flag", "flag": "act4_shell", "text": "Go back to Auntie Yaa's table in the morning", "pos": YARD}],
    "rewards": {"coins": 320, "xp": 1600, "rep": 14, "rep_with": "kwaeso", "items": {"elixir": 1}}, "on_complete_flags": ["act4_done"]}


def check(limit=120):
    """No line longer than a phone can show at a glance."""
    was = act3_pride.Q
    act3_pride.Q = Q
    try:
        return act3_pride.check(limit)
    finally:
        act3_pride.Q = was


if __name__ == "__main__":
    for b in check():
        print(*b)
