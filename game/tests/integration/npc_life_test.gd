extends SceneTree
## People with natures, trades and neighbours (run: godot --headless --path game -s res://tests/integration/npc_life_test.gd).
## Everyone has two traits and an occupation; a greedy seller charges more
## than a generous one; Gus's day in the field adds grain to Brickton; two
## strollers who meet stop for a word; a cowardly woman runs home from a
## bandit while a brave carpenter stands to fight and the merchant won't
## trade; a storm sends strollers indoors; the farmer takes his work to
## market after hours; and Brickton's stocks survive a save and a load.

var world: Node
var fails := 0
var p: Player


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func wait(s: float) -> void:
	await create_timer(s).timeout


## People far from you doze (simulation LOD); waits until these have noticed you've come.
func awake(people: Array) -> void:
	for i in 50:
		await wait(0.2)
		if i > 0 and people.all(func(v: Villager) -> bool: return v.lod == 0 and v.visible):
			return


func put(at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(at.x, world.data.height(at.x, at.z) + 0.3, at.z)


func _init() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/skip_steps.json")
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	while not world.booted and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	world._new_game()
	await wait(0.3)
	p = world.player
	if world.weather:
		world.weather.set_weather("clear")
	var by: Dictionary = world.story.by_id
	var e: Economy = world.economy
	check(e != null and Economy.instance == e, "the island has an economy")

	# Natures and trades.
	var all: Array = world.story.villagers
	check(all.all(func(v: Villager) -> bool: return v.traits.size() == 2), "everyone has two traits (%d people)" % all.size())
	check(by.gus.occupation == "farmer" and by.smith.occupation == "smith" and "greedy" in by.dorn.traits, "occupations and natures come from the data (Gus farms, Bram forges, Dorn is greedy)")
	var sv: Services = world.services
	sv.shop_kind = "merchant"
	sv.shop_traits = ["greedy"]
	var greedy := sv.buy_price("potion")
	sv.shop_traits = ["generous"]
	var generous := sv.buy_price("potion")
	sv.shop_traits = []
	check(greedy > generous, "a greedy seller asks more for a potion than a generous one (%d vs %d)" % [greedy, generous])

	# Work.
	var gus: Villager = by.gus
	put(gus.home + Vector3(3, 0, 3))
	gus.global_position = Vector3(gus.home.x, world.data.height(gus.home.x, gus.home.z), gus.home.z)
	gus.routine = ""
	var grain := e.amount("brickton", "grain")
	Villager.hour = 10.0
	gus._life_check()
	Villager.hour = 11.0
	gus._life_check()
	check(e.amount("brickton", "grain") > grain + 0.5, "an hour of Gus in his field adds grain to Brickton (%.1f -> %.1f)" % [grain, e.amount("brickton", "grain")])
	Villager.hour = 17.3
	world.sky.time_of_day = 17.3
	gus._shift = 0.0
	check(gus.wanted_routine() == "market", "after work the farmer takes his goods to market")
	Villager.hour = 12.0
	world.sky.time_of_day = 12.0

	# Neighbours.
	var a: Villager = by.tobias
	var b: Villager = by.rosa
	a.traits = ["friendly", "curious"]
	put(a.global_position + Vector3(2, 0, 0))
	# They notice each other on their once-a-second look round, a moment after you
	# arrive (people far from you doze): give them up to five.
	var met := false
	for k in 25:
		b.global_position = a.global_position + Vector3(1.2, 0, 0)
		a._chat_cd = 0.0
		b._chat_cd = 0.0
		a._life_check()
		met = a.look_at_target == b and b.look_at_target == a
		if met:
			break
		if k == 0:
			print("  not at once: ", [a, b].map(func(v: Villager) -> String: return "%s lod %d visible %s mode %s routine '%s' talking %s hiding %s indoors %s" % [v.id, v.lod, v.visible, v.mode, v.routine, v.talking, v.hiding, v.indoors]))
		await wait(0.2)
	check(met and a._say and a._say.visible and a._say.text != "", "two strollers who meet stop for a word (\"%s\")" % (a._say.text if a._say else ""))

	# Danger.
	var nell: Villager = by.nell
	var ivo: Villager = by.ivo
	var dorn: Villager = by.dorn
	put(nell.global_position + Vector3(4, 0, 0))
	ivo.global_position = nell.global_position + Vector3(3, 0, 3)
	await awake([nell, ivo])
	var bandit := Encounters.Bandit.new()
	world.add_child(bandit)
	bandit.setup_bandit(world.expansion.encounters.cfg.bandit, p, 7)
	bandit.global_position = nell.global_position + Vector3(8, 0.2, 0)
	await wait(0.2)
	nell._life_check()
	ivo._life_check()
	check(nell.hiding, "a cowardly woman runs for home when a bandit comes")
	check(ivo.defending and ivo.foe == bandit, "a brave carpenter stands to fight it")
	bandit.global_position = dorn.global_position + Vector3(6, 0.2, 0)
	await wait(0.1)
	var talk: Dictionary = sv.for_villager(dorn)
	check(not talk.get("choices", []).has("Let's trade"), "the fishmonger won't trade with a bandit in the street")
	bandit.queue_free()
	await wait(0.2)
	for k in 14:
		nell._life_check()
	check(not nell.hiding and nell.visible, "once it has gone she comes back out")

	# Weather.
	Villager.bad_weather = true
	world.sky.time_of_day = 12.0
	Villager.hour = 12.0
	var strollers: Array = all.filter(func(v: Villager) -> bool: return v._base_mode == "stroll" and v.role == "villager" and v._home_door_index() >= 0 and not v.cfg.get("keep", false) and not v.marker.visible)
	check(not strollers.is_empty() and strollers.all(func(v: Villager) -> bool: return v.wanted_routine() == "home"), "a storm sends strollers indoors (%d)" % strollers.size())
	Villager.bad_weather = false

	# Saving.
	e.stock.brickton.cloth = 3.25
	world.save_game()
	e.stock.brickton.cloth = 50.0
	world._load_slot(world.current_slot)
	await wait(0.3)
	check(is_equal_approx(world.economy.amount("brickton", "cloth"), 3.25), "Brickton's stocks survive a save and a load")

	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
