import json
d={}
d["_comment"]="Act 2, 'Honour' (scripts/act_two.gd): the people in it, where the quests have them at each step, and every word that isn't in the quests themselves (tools/content/act2_honour.py). Design: design/narrative/act-2-honour.md. Places: ['hk', x, z, degrees, clip] is Hanakawa's own ground plan (z grows from the river towards the keep; 0 degrees looks that way), ['ts', x, z, degrees, clip] the valley's (data/tsukimi.json), a name is a spot of act_two.gd's. '@id words' is said by that person; '@- words' by nobody. hours: only then."
d["people"]={
 "kaizen":{"name":"Kaizen","cast":"KAIZEN","sword":"katana","walk_speed":1.5,"idle_anim":"Idle","lines":["Hm."]},
 "shiori":{"name":"Shiori","cast":"SHIORI","walk_speed":1.3,"idle_anim":"Idle","lines":["I've started asking everybody a second question. It's surprising how few people have been asked one."]},
 "hisato":{"name":"Lord Hisato","cast":"HISATO","walk_speed":0.9,"idle_anim":"Hands_Behind","lines":["Stand in the light, please. Both feet."]},
 "isolde":{"name":"The sweeper","cast":"ISOLDE","walk_speed":1.0,"idle_anim":"Sweep","broom":True,"lines":["Mind the step, dear. I've just done it."]},
 "kage":{"name":"Kage","cast":"KAGE","walk_speed":1.2,"idle_anim":"Kneel_Pray","lines":["Good evening."]},
 "scholar":{"name":"Aldric","cast":"ALDRIC","staff":True,"talk_side":1,"walk_speed":1.1,"idle_anim":"Staff_Idle","lines":["I'm only looking. It's what I do."]},
 "natsu":{"name":"Natsu","walk_speed":1.0,"idle_anim":"Idle","seed":7301,"outfit":{"model":"female","costume":"kimono_f","from":"east","jacket":[0.30,0.27,0.30],"pants":[0.24,0.22,0.25],"sash":[0.42,0.38,0.30],"hair":[0.78,0.77,0.75],"skin":1,"accessories":["apron"],"apron_color":[0.62,0.58,0.50]},"lines":["There's soup."]},
 "goro":{"name":"Goro","walk_speed":1.2,"idle_anim":"Interact","seed":7302,"outfit":{"model":"male","costume":"kimono_m","from":"east","jacket":[0.36,0.27,0.18],"pants":[0.20,0.19,0.19],"sash":[0.18,0.15,0.13],"hair":[0.10,0.09,0.08],"skin":1,"accessories":["beard","apron"]},"lines":["Third roof this year. The first two were practice. She says that. I say it was the wind."]},
 "hana":{"name":"Hana","walk_speed":1.2,"idle_anim":"Idle","seed":7303,"outfit":{"model":"female","costume":"kimono_f","from":"east","jacket":[0.42,0.24,0.16],"pants":[0.24,0.18,0.15],"sash":[0.55,0.47,0.30],"hair":[0.08,0.07,0.06],"scarf_color":[0.55,0.50,0.40],"skin":1,"accessories":["headscarf"]},"lines":["He hammers. I tell him where. It's a marriage."]},
 "riku":{"name":"Riku","walk_speed":1.5,"idle_anim":"Idle","seed":7304,"scale":0.70,"outfit":{"model":"male","costume":"kimono_m","from":"east","jacket":[0.22,0.32,0.38],"pants":[0.20,0.22,0.26],"sash":[0.45,0.35,0.20],"hair":[0.06,0.05,0.05],"skin":1,"accessories":[]},"lines":["Are you a stranger? What's it like?"]},
 "sayo":{"name":"Sayo","walk_speed":1.2,"idle_anim":"Idle","seed":7306,"outfit":{"model":"female","costume":"kimono_f","from":"east","jacket":[0.20,0.30,0.30],"pants":[0.16,0.22,0.23],"sash":[0.30,0.27,0.22],"hair":[0.05,0.045,0.045],"skin":2,"accessories":[]},"lines":["Fourteen lanterns. One for each house. I row round and fill them. It's a long way round."]},
 "pass_guard":{"name":"Guard","walk_speed":1.2,"idle_anim":"Idle","seed":7311,"outfit":{"model":"male","costume":"kimono_m","from":"east","jacket":[0.13,0.24,0.17],"pants":[0.13,0.13,0.14],"sash":[0.09,0.09,0.09],"hair":[0.06,0.05,0.05],"skin":1,"accessories":["kasa","spear"]},"lines":["Road's closed. It doesn't go anywhere."]},
 "tatsuo":{"name":"Tatsuo","walk_speed":1.2,"idle_anim":"Interact","seed":7312,"outfit":{"model":"male","costume":"kimono_m","from":"east","jacket":[0.40,0.36,0.28],"pants":[0.24,0.20,0.17],"sash":[0.30,0.16,0.10],"hair":[0.07,0.06,0.05],"skin":1,"accessories":["apron"]},"lines":["I'd only gone out for water. The kettle's still on. ...Why is everybody looking at me like that?"]},
}
ALL2=["no_such_person","straw_hat","off_the_map","first_and_last","nightfall","one_line"]
d["posts"]=[
 {"is":["ronin","waits"],"at":{"kaizen":["hk",-7.2,-32.6,80,"Arms_Folded"]}},
 # those who live here, whatever happens
 {"at":{"natsu":["ts",-43.0,43.8,150,"Idle"],"goro":["ts",-27.6,48.9,-120,"Interact"],"hana":["ts",-25.4,47.0,-60,"Idle"],"riku":["ts",-53.4,46.2,120,"Idle"],"sayo":["ts",-9.0,31.4,170,"Idle"]},"unless":"natsu_here"},
 {"at":{"goro":["ts",-27.6,48.9,-120,"Interact"],"hana":["ts",-25.4,47.0,-60,"Idle"],"riku":["ts",-53.4,46.2,120,"Idle"],"sayo":["ts",-9.0,31.4,170,"Idle"]},"if":"natsu_here"},
 # 1
 {"quest":"no_such_person","steps":["rhen","sato","pottery","osen","kihei","isolde"],"at":{"isolde":"sweeping"}},
 # 2
 {"quest":"straw_hat","steps":["dusk"],"hours":[17.2,5.0],"at":{"kaizen":["hk",6.7,-4.4,-95,"Arms_Folded"]}},
 {"quest":"straw_hat","steps":["duel"],"at":{"kaizen":["hk",2.4,-3.0,-95,"Arms_Folded"]}},
 {"quest":"straw_hat","steps":["kaizen"],"at":{"kaizen":["hk",2.0,-3.4,-80,"Idle"]}},
 {"quest":"straw_hat","steps":["shiori"],"at":{"shiori":["hk",1.9,50.4,180,"Idle"]}},
 {"quest":"straw_hat","at":{"isolde":"sweeping"},"steps":["dusk","duel","kaizen","shiori"]},
 # 3
 {"quest":"off_the_map","steps":["guard"],"at":{"pass_guard":"road","scholar":"road_aldric"}},
 {"quest":"off_the_map","steps":["monkeys","over"],"at":{"pass_guard":"road_side","scholar":"road_aldric"}},
 {"quest":"off_the_map","at":{"isolde":"sweeping","shiori":["hk",1.9,50.4,180,"Idle"],"pass_guard":"road_side"},"steps":["guard","monkeys","over","natsu","scraps","read"]},
 # 4
 {"quest":"first_and_last","at":{"isolde":"sweeping","shiori":["hk",1.9,50.4,180,"Idle"],"pass_guard":"road_side"},"steps":["stair","lions","hollow","step"]},
 # 5
 {"quest":"nightfall","steps":["shiori"],"at":{"shiori":["hk",1.9,50.4,180,"Idle"]}},
 {"quest":"nightfall","steps":["hisato"],"at":{"shiori":"keep_shiori"}},
 {"quest":"nightfall","steps":["midnight","kage"],"at":{"shiori":["hk",-3.4,-47.4,200,"Idle"]}},
 {"quest":"nightfall","steps":["shiori","hisato"],"at":{"isolde":"sweeping","pass_guard":"road_side","scholar":"square_aldric"}},
 # 6
 {"quest":"one_line","steps":["hear"],"at":{"kage":["hk",2.6,-57.6,-10,"Kneel_Pray"],"shiori":["hk",-1.9,-54.6,130,"Idle"],"natsu":["hk",-3.6,-57.2,80,"Idle"],"isolde":"sweeping"}},
 {"quest":"one_line","steps":["isolde"],"at":{"isolde":"sweeping","shiori":["hk",-1.9,-54.6,130,"Idle"]}},
 {"quest":"one_line","steps":["genta"],"at":{"isolde":["hk",-6.4,-27.4,110,"Idle"],"shiori":["hk",1.9,50.4,180,"Idle"]}},
 # afterwards
 {"after":"one_line","at":{"isolde":["hk",-6.4,-27.4,110,"Idle"],"tatsuo":["hk",-15.6,13.4,90,"Interact"]}},
 {"after":"one_line","is":["honour","terukage"],"at":{"shiori":"keep_top","kage":["ts",-13.2,66.4,40,"Kneel_Pray"]}},
 {"after":"one_line","is":["honour","kaizen"],"at":{"shiori":["hk",1.9,50.4,180,"Idle"],"hisato":"keep_top"}},
 {"after":"one_line","is":["honour","tsukimi"],"at":{"shiori":["hk",1.9,50.4,180,"Idle"],"hisato":"keep_top"}},
 # the old lord, who doesn't come down
 {"unless":"honour","at":{"hisato":"keep_top"}},
]
d["with_elara"]=[["no_such_person",["rhen","sato","pottery","osen","kihei","isolde"],"hanakawa"],["straw_hat",["dusk","duel","kaizen","shiori"],"hanakawa"],["off_the_map",["guard","monkeys","over","natsu"],"road"],["first_and_last",["stair","lions","hollow","step"],"temple"],["nightfall",["shiori","hisato","midnight","kage"],"hanakawa"],["one_line",["hear","isolde","genta"],"hanakawa"]]
d["kaizen_near"]=[["off_the_map",["guard","monkeys","over","natsu","scraps","read"],"road"],["first_and_last",["stair","lions","hollow","step"],"temple"],["nightfall",["shiori","hisato","midnight","kage"],"hanakawa"],["one_line",["hear"],"square"]]
d["scenes"]={
 "elara_comes":["@elara There you are. I know. You said go home. I've been. It's still there.","@elara I'm not missing this. She's my grandmother.","@elara Don't look so surprised. I walk faster than you do."],
 "isolde":["@elara Grandmother.",
  "@isolde Careful, dear, it's wet there. ...Have I done something?",
  "@elara It's me. It's Elara.",
  "@isolde That's a nice name. I'm sure I'd remember it.",
  "@elara Your apron. That knot. Over, under, and once more for luck. You taught me that.",
  "@isolde Did I? My hands do it. I only watch.",
  "@isolde They say I came over the bridge in spring, in the rain, and couldn't tell anybody where I was going. So I sweep.",
  "@isolde You smell of thyme. That's a clean smell, thyme.",
  "@elara ...Yes. It is. ...I'll come and see you again. Tomorrow. Would that be all right?",
  "@isolde I'd like that. I won't know you, mind. You'll have to tell me it's you."],
 "isolde_after":["@elara She doesn't know me. She's standing there with her own two hands, and she doesn't know me.","@elara Somebody did that to her. I think it's the same somebody. ...Dusk, Kihei said. Across from Umeya."],
 "dusk_day":["@- The cloth shop is open. Ume is measuring something blue. There is nobody across the street."],
 "ronin":["@kaizen You've been asking after people. You ask loudly.",
  "@elara You stand outside their houses. The night before. We know you do.",
  "@kaizen I was late. That's all I ever am. ...Show me your hand. The other one.",
  "@kaizen A man came through here in spring with a light like that. The next morning it began.",
  "@elara It isn't the same light. It's an oath, it's...",
  "@kaizen Then it won't mind coming off."],
 "ronin_again":["@kaizen Still here. All right. Again."],
 "kage_comes":["@kage Good evening, Kaizen. Don't get up.",
  "@kaizen ...Master.",
  "@kage There is nobody of that name here. You've found a friend. I'm so glad. You were such a solitary little boy.",
  "@elara He came up out of the ground. He was just a... he was only your shadow, and he stood up.",
  "@kage I shan't be long. It's a short one tonight. 'Ume.' It hardly weighs anything."],
 "kage_goes":["@- Across the street a lamp goes out behind the paper. The shop doesn't look closed. It looks as if it had never been open.",
  "@kage There. ...Good night.",
  "@kaizen Say her name. Quickly, while there's still some light in it. Say it!"],
 "guard_aside":["@pass_guard Mind the monkeys. There's something wrong with them this year."],
 "aldric_road":["A road that isn't on the map. How delightful. No, you go on. It's my knees.","I'll sit here and be old. Somebody ought to be able to say which way you went."],
 "aldric_square":["They tell me tonight's the night. I'd stay, but I'm no use after dark. I never have been.","Four lanterns, she says? Clever girl. I'd have gone about it quite another way."],
 "pass_stone":["@elara Oh.",
  "@elara It's beautiful. Who takes a thing like that off a map?",
  "@kaizen Somebody who can pay for the paper. ...I know this stone. I stood here. You could smell it from here.",
  "@kaizen I haven't been any further than this.",
  "@elara Then come a bit further than this."],
 "scrap":["@- A piece of dark wood, chewed at the corners, with a letter burnt into it. There is still gold in the groove."],
 "scrap_all":["@elara That's all four. T, E, R, U. ...It isn't a word I know.","@kaizen It's old. Natsu will have it."],
 "lions":["@elara They're statues. ...They are statues, aren't they?",
  "@kaizen First, with his mouth open. And Last. We bowed to them every morning. One at a time, face to face, and the other one waits.",
  "@kaizen It's the only thing he ever shouted at me about. If you must hit somebody, let him see you do it."],
 "lions_after":["@elara That wasn't a fight at the end. That was somebody helping his brother home.","@kaizen ...Yes."],
 "phantom":["@- First puts his forehead against your arm, where the mark is. Stone ought to be cold.",
  "@kaizen He's showing you something. I know that step. I saw my teacher go through a closed door with it once.",
  "@kaizen You stop being where they think you are. He used to say it's the opposite of showing off.",
  "@elara Is he going to jump at us? He's going to jump at us."],
 "phantom_done":["@kaizen Hm. It took me a year.","@elara Did you hear that? That was a compliment. I've been counting. That's the first."],
 "midnight_wait":["@- The square is empty. Somebody has raked the sand. It is a long time until midnight."],
 "nightfall":["@shiori I told them all to stay indoors. Nobody asked me why. That's what's wrong with this town.",
  "@elara The lanterns. Up by the keep. They're going out.",
  "@kaizen He's walking down the street. He always did take his time."],
 "nightfall_kage":["@kage Good evening. So many people. ...And the young lady. How you've grown.",
  "@shiori I know what you did. I want to know what you were called.",
  "@kage So do I."],
 "nightfall_again":["@kage You're back. I'd have waited. I've nothing else to do."],
 "thousand":["@kage You've lit all my lanterns. That was kindly meant. Let's see how you do without the moon."],
 "the_name":["@kaizen Master. ...Te. ...Teru...","@kaizen TERUKAGE!","@kaizen Terukage of Tsukimi! You taught me to hold a sword! I was six! You put my elbow in!","@kage ...Who said that?"],
 "kage_down":["@kage Look at that. I've got a shadow. ...Just the one.",
  "@elara It's finished. Put it down.",
  "@kage I'd be glad to. There was never anybody here to pick it up.",
  "@- He opens his hand. There is a stone in it, white, about as big as two fists. The sand round it goes quite still.",
  "@kage He told me it would make me whatever I was called. It's a very obliging stone."],
 "brush":["@- The page is old and thick. Between two names there is a line where the paper is raw. The ink is ready. So is the stone."],
 "write_terukage":["@- You write TERUKAGE. The ink goes in as if the page had been thirsty.",
  "@kage ...Oh. ...Oh, there were so many of them.",
  "@kage I know every door. I know what was on the stove.",
  "@natsu Yes. Well. There are graves to be seen to, and I'm seventy-four. I suppose you can carry water?",
  "@kage ...Yes. I can carry water.",
  "@shiori Grandfather gave me the keys. He didn't say a word. He went out by the kitchen, and he didn't take a lamp."],
 "write_kaizen":["@- You write KAIZEN, and then the rest of it, which you didn't know until your hand did: UMEDA. The house in the plum field.",
  "@kaizen Umeda. ...I'd forgotten what it sounds like with the door open.",
  "@- There is a coat lying on the sand, folded, the way one leaves it for somebody. Nobody remembers putting it there.",
  "@elara Weren't there... wasn't somebody sitting just there?",
  "@shiori It says here that the clan's best sword was always yours. And that we shared our rice. It reads well.",
  "@kaizen It reads very well. ...It isn't true."],
 "write_tsukimi":["@- You write TSUKIMI. All along the street people come out of their doors with nothing on their feet.",
  "@natsu ...That's Ine they're talking about. Over there. Somebody is saying Ine's name, and it isn't me.",
  "@hk_guard My lady? Half the guard's gone. They took off their coats, and folded them, and ran.",
  "@shiori Then they knew. They'd been told not to, and they knew.",
  "@kaizen That's the one. ...I'd have got it wrong.",
  "@kage Nobody, then. Still nobody. It's quite all right. One gets used to the quiet."],
 "isolde_home":["@isolde Elara Fenn. What have you done to your hair?",
  "@elara ...Say that again.",
  "@isolde Your hair. It wants a comb, and you want a hot dinner. Come here. ...Come here, love. There. There.",
  "@elara I looked everywhere. I looked under a HILL.",
  "@isolde I only went to see about a lock. And there was a man who very kindly held the light for me.",
  "@isolde He asked me for something. Only a small thing, he said. I'd hardly miss it. ...I suppose I didn't.",
  "@elara What did he look like?",
  "@isolde That's the odd part. I can see his sleeve. I can see the lantern. And where his face ought to be there's only the light.",
  "@isolde I'd know his voice. ...I do think I'd know his voice.",
  "@elara You're coming home with me.",
  "@isolde In a week or two. Kihei puts the water on too hot. I can't leave him like that."],
}
d["barks"]={
 "duel":["@kaizen You learnt that from a farmer.","@kaizen Elbow in.","@kaizen Again.","@kaizen Better."],
 "roost":["@elara Up there! They're sitting up there like washing!","@kaizen They go for the eyes. Keep moving."],
 "lion_rule":["@kaizen From the front!"],
 "lantern":["@shiori That's one! It's staying lit!","@elara Two! He's got two places left!","@kaizen Three. He'll come from the last one.","@shiori All four! He's nowhere to stand!"],
 "snuffed":["@elara He's put one out!","@shiori The lantern! Light it again!"],
 "dark":["@kaizen Where it's dark. Watch where it's dark!","@elara You're hitting smoke! Get a light on him!"],
 "steps":["@kage Behind you.","@kage I'm sorry. Over here.","@kage You're looking at where I was. People do."],
}
d["gossip"]={
 "before":[["Did you use to buy your cups somewhere else?","I've always had these cups. ...Haven't I?"],["There's a letter come back again.","For whom?","I don't know. Nobody."]],
 "terukage":[["The old lord walked out by the kitchen door.","Without a lamp?","Without a lamp."],["You can hear the sea at night again.","You could always hear it. You just didn't stand outside."]],
 "kaizen":[["Umeda's mother has bought her own house back.","With whose money?","The clan's. They were ever so polite."],["Did we always share our rice?","It says so in the book."]],
 "tsukimi":[["My aunt lived there. In the third house. I'd forgotten I had an aunt.","I hadn't forgotten. I'd just never said."],["Mind the road after dark.","The ones who ran?","They've got to eat."]]}
d["settled"]={"terukage":["Terukage","He carries water at Tsukimi now."],"kaizen":["Umeda Kaizen","It reads well."],"tsukimi":["Tsukimi","It is on the map again."]}
d["_comment_duel"]="The ronin (kind 'kaizen' in oathless.json): the share of his health at which a shadow gets up behind him."
d["duel"]={"until":0.45,"dusk":18.4,"hours":[17.2,5.0]}
d["_comment_roosts"]="The crow-men's nests (scripts/crow_roosts.gd): where, who sits there and on what (x, z, height over the ground from the nest's middle), the letter in it, coins for the shiny things, and after how many days they come back."
d["roosts"]={"back":4,"list":[
 {"id":"1","letter":"T","at":[24.0,50.4],"who":[["crow",-1.9,0.6,0.0],["crow",1.7,-1.2,0.0]],"coins":45},
 {"id":"2","letter":"E","at":[-66.0,19.0],"who":[["crow",-1.8,-1.0,0.0],["crow",1.9,0.4,0.0],["crow",0.3,2.0,0.0]],"coins":60},
 {"id":"3","letter":"R","at":[58.5,-16.0],"who":[["crow",-1.9,0.8,0.0],["crow",1.2,1.8,0.0],["crow",0.4,-2.1,0.0]],"coins":60},
 {"id":"4","letter":"U","at":[-34.5,-36.0],"who":[["crow_old",0.0,1.7,0.0],["crow",-2.3,-0.6,0.0],["crow",2.2,-0.8,0.0]],"coins":120}]}
d["_comment_pass"]="Blighted snow monkeys on the way up (creatures.json, 'snow_monkey'): where they sit in the pass (valley x, z) and how many must be beaten off."
d["pass"]={"species":"blighted_monkey","at":[[-26,228],[-33,214],[27,206],[33,196],[-31,186],[24,170]],"needs":4,"elite":{}}
d["_comment_fight"]="Nightfall (scripts/nightfall.gd): the four stone lanterns on the square (town x, z), how long it takes to set a piece in one, how long one that he has blown out can be lit again in; body: the share of a blow that counts on a shadow with 0 to 4 lanterns burning. moon: the share of his health at which he puts out the moon. morning: when the book is opened."
d["fight"]={"lanterns":[[-12.5,-62.0],[12.5,-62.0],[-12.5,-49.6],[12.5,-49.6]],"set":1.1,"midnight":23.75,"morning":5.15,"hours":[20.0,5.0],"body":[0.10,0.28,0.50,0.75,1.0],"moon":0.42,"copies":[2,3],"copy_health":70,"snuff":[15.0,24.0],"step":[4.5,8.0],"leash":30.0}
d["_comment_gone"]="Whose names he has taken (they come back when it is over)."
d["gone"]=["hk_ume"]
json.dump(d,open('/home/claude/openworld/game/data/act_two.json','w'),indent=1,ensure_ascii=False)
bad=[]
for k,v in list(d["scenes"].items())+list(d["barks"].items()):
    for l in v:
        t=l.split(" ",1)[1] if l.startswith("@") else l
        if len(t)>124: bad.append((len(t),k,t))
print(len(d["scenes"]),"scenes",bad)
