extends SceneTree
## Equipment, upgrades and skill trees as plain rules, without the world
## (run: godot --headless --path game -s res://tests/unit/gear_skills_test.gd):
## everything the data names exists, levels and full sets count for what they say, old
## saves keep what the smith once did for them, and points are earned, spent and given back.

var checks := 0
var fails := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + what)


func fresh(s := {}) -> GameState:
	var st := GameState.new()
	root.add_child(st)
	st.load_state(s)
	return st


func _init() -> void:
	await process_frame
	_data()
	_levels()
	_old_saves()
	_forge()
	_skills()
	_buttons()
	print("RESULT: %s" % ("ALL PASSED (%d)" % checks if fails == 0 else "%d FAILED" % fails))
	quit(fails)


func _data() -> void:
	var st := fresh()
	var bad := []
	for r: Dictionary in st.forge:
		if st.item(r.item).is_empty():
			bad.append(r.item)
		for m in r.get("materials", {}):
			if st.item(m).is_empty():
				bad.append(m)
	for kind in ["metal", "hide"]:
		for l: Dictionary in st.upgrade[kind]:
			for m in l.materials:
				if st.item(m).is_empty():
					bad.append(m)
	check(bad.is_empty(), "everything the forge asks for or makes exists %s" % [bad])
	check(st.upgrade.metal.size() == int(st.upgrade.max) and st.upgrade.hide.size() == int(st.upgrade.max), "every level has its price")
	for s in ["watch", "hunt", "crown"]:
		var slots := []
		for id in st.items_cfg:
			if st.items_cfg[id] is Dictionary and st.items_cfg[id].get("set", "") == s and not st.items_cfg[id].has("look"):
				slots.append(st.items_cfg[id].slot)
		var all := Armour.SLOTS.all(func(x: String) -> bool: return x in slots)
		check(all, "the %s set has a piece for head, chest, hands and legs" % s)
		check(not Armour.set_of(s).get("bonus", {}).get("perks", {}).is_empty(), "and gives something for wearing all four")
	var sources := ""
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			sources += FileAccess.get_file_as_string("res://scripts/" + f)
	var dead := {}
	for c in Skills.cfg()["classes"]:
		for b: Dictionary in Skills.cfg()["classes"][c]:
			for sk: Dictionary in b.skills:
				for p in sk.get("perks", {}):
					if not ('perk("%s"' % p) in sources and not ('perks.has("%s"' % p) in sources and not ('get("%s"' % p) in sources:
						dead[p] = sk.id
				var t := str(sk.get("tech", ""))
				if t != "" and Skills.technique(t).is_empty():
					dead[t] = sk.id
	check(dead.is_empty(), "every skill does something in the game %s" % [dead])
	for t in Skills.cfg()["techniques"]:
		var d := Skills.technique(t)
		if not ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % d.get("sound", "none")) or not ResourceLoader.exists("res://assets/ui/touch/%s.svg" % d.icon):
			check(false, "%s has its sound and icon" % t)
	st.queue_free()


func _levels() -> void:
	var st := fresh()
	var w := "iron_sword"
	check(is_equal_approx(st.damage_of(w, 5), st.damage_of(w, 0) * (1.0 + 5.0 * float(st.upgrade.damage))), "a level makes a sword %d%% better" % roundi(float(st.upgrade.damage) * 100.0))
	var before := st.damage_taken("crown_cuirass", 0)
	var after := st.damage_taken("crown_cuirass", 5)
	check(after < before and after > 0.5, "armour lets less through at every level, never nothing (%.2f, then %.2f)" % [before, after])
	for i in 9:
		st.raise_level(w)
	check(st.level_of(w) == int(st.upgrade.max), "nothing goes past the last level (%d)" % st.level_of(w))
	for s in Armour.SLOTS:
		check(st.full_set() == "", "not a full set yet")
		for id in st.items_cfg:
			if st.items_cfg[id] is Dictionary and st.items_cfg[id].get("set", "") == "crown" and st.items_cfg[id].get("slot", "") == s and not st.items_cfg[id].has("look"):
				st.worn[s] = id
				break
	check(st.full_set() == "crown", "four pieces of one kind make a set")
	var bonus: Dictionary = Armour.set_of("crown").bonus.perks
	var with_set := Skills.perks(st)
	st.worn.head = ""
	var without := Skills.perks(st)
	check(bonus.keys().any(func(k: String) -> bool: return with_set.get(k, 1.0) != without.get(k, 1.0)), "and its gift goes when a piece comes off")
	st.queue_free()


func _old_saves() -> void:
	var st := fresh({"coins": 50, "level": 4, "items": {"keep_longsword": 1, "hunter_leathers": 1, "potion": 2}, "weapon": "keep_longsword", "armor": "hunter_leathers",
		"smith_level": 2, "flags": {"armor_level": 3}})
	check(st.level_of("keep_longsword") == 2 and st.level_of("iron_sword") == 0 or st.level_of("keep_longsword") == 2, "a sword the smith once bettered keeps it (%d)" % st.level_of("keep_longsword"))
	check(st.level_of("hunter_leathers") == 3 and not st.has_flag("armor_level"), "and so does the armour (%d)" % st.level_of("hunter_leathers"))
	check(st.worn.chest == "hunter_leathers" and st.armor == "hunter_leathers", "what was worn is worn on the chest")
	check(st.skills.is_empty() and Skills.left(st) == 3, "levels already earned give their points (%d)" % Skills.left(st))
	var again := fresh(JSON.parse_string(JSON.stringify(st.save_state())))
	check(again.level_of("keep_longsword") == 2 and again.level_of("hunter_leathers") == 3 and again.worn == st.worn, "and it all survives another save")
	again.queue_free()
	st.queue_free()


func _forge() -> void:
	var st := fresh()
	var g := Gear.new()
	g.state = st
	st.coins = 0
	check(g.improve("iron_sword") == "Not enough coins" and st.level_of("iron_sword") == 0, "no coins, no work")
	st.coins = 5000
	var need: Dictionary = g.next_level("iron_sword").materials
	check(g.improve("iron_sword").begins_with("You need more"), "no metal, no work either")
	for m in need:
		st.add_item(m, int(need[m]), true)
	var coins := st.coins
	check(g.improve("iron_sword") == "" and st.level_of("iron_sword") == 1 and st.coins < coins and need.keys().all(func(m: String) -> bool: return st.count(m) == 0), "with both it is done, and both are spent")
	st.levels["iron_sword"] = int(st.upgrade.max)
	check(g.next_level("iron_sword").is_empty() and g.improve("iron_sword") != "", "the last level is the last")
	var made := 0
	for r: Dictionary in st.forge:
		if r.has("rep"):
			continue
		for m in r.get("materials", {}):
			st.add_item(m, int(r.materials[m]), true)
		if st.count(r.item) == 0 and g.forge(r) == "" and st.count(r.item) == 1:
			made += 1
	check(made >= 8, "the forge makes what it says (%d things)" % made)
	check(g.forge(st.forge[0]) == "You have one", "and not twice")
	g.free()
	st.queue_free()


func _skills() -> void:
	for c in ["knight", "duelist", "hunter", "brawler"]:
		var st := fresh({"hero": {"class": c, "origin": "western", "sex": "male", "name": "T"}, "level": 1, "items": {}})
		var trees := Skills.branches(st.hero)
		check(trees.size() == 3 and trees.all(func(b: Dictionary) -> bool: return b.skills.size() == 4), "a %s has three branches of four" % c)
		var first: String = trees[0].skills[0].id
		var second: String = trees[0].skills[1].id
		check(not Skills.learn(st, first), "a beginner has no points")
		st.level = 13
		check(not Skills.learn(st, second) and Skills.learn(st, first) and Skills.learn(st, second), "each skill opens the next")
		check(Skills.left(st) == 10, "and costs a point (%d left)" % Skills.left(st))
		for b: Dictionary in trees:
			for s: Dictionary in b.skills:
				Skills.learn(st, s.id)
		check(st.skills.size() == 12 and Skills.left(st) == 0, "level 13 can learn a class's whole tree")
		check(Skills.techniques(st).size() >= 2 and st.technique in Skills.techniques(st), "with its techniques, the first one ready to use (%s)" % st.technique)
		check(Skills.perks(st) != Skills.perks(fresh({"hero": st.hero, "level": 1})), "and it shows in what the hero can do")
		check(Skills.why_not(st, Skills.branches({"class": "knight" if c != "knight" else "hunter"})[0].skills[0].id) == "Not for you", "but nobody else's")
		Skills.forget_all(st)
		check(st.skills.is_empty() and st.technique == "" and Skills.left(st) == 12, "every point can be taken back")
		st.queue_free()


## Every technique and every power has a picture for its button, and the buttons know it.
func _buttons() -> void:
	var blank := []
	for kind: String in ["techniques", "powers"]:
		for id: String in Skills.cfg()[kind]:
			var pic: String = Skills.cfg()[kind][id].icon
			if not ResourceLoader.exists("res://assets/ui/touch/%s.svg" % pic) or not pic in (TouchControls.TECH_ICONS if kind == "techniques" else TouchControls.OATH_ICONS):
				blank.append(id)
	check(blank.is_empty(), "every technique and power has a picture on its button %s" % [blank])
