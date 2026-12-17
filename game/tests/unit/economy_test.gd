extends SceneTree
## The economy on its own (run: godot --headless --path game -s res://tests/unit/economy_test.gd).
## Work makes goods, people eat them, scarcity and danger raise prices, the
## seller's nature moves them, empty shelves stop sales, merchants carry
## surplus to shortage along the roads and arrive (or are lost), and it all
## survives a save.

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _init() -> void:
	var e := Economy.new()
	root.add_child(e)

	# Work and meals.
	var g0 := e.amount("brickton", "grain")
	e.tick_hour(10.0)
	check(e.amount("brickton", "grain") > g0 - 0.01, "a working hour in Brickton grows its grain (%.1f -> %.1f)" % [g0, e.amount("brickton", "grain")])
	var night := e.amount("brickton", "grain") + e.amount("brickton", "fish") + e.amount("brickton", "meat")
	e.tick_hour(23.0)
	check(e.amount("brickton", "grain") + e.amount("brickton", "fish") + e.amount("brickton", "meat") < night, "at night nothing is made but people still eat")
	var iron0 := e.amount("keep", "iron")
	var tools0 := e.amount("keep", "tools")
	e.work("smith", "keep", 1.0)
	check(e.amount("keep", "iron") < iron0 and e.amount("keep", "tools") > tools0, "a smith's hour turns iron into tools")
	e.stock.keep.iron = 0.0
	tools0 = e.amount("keep", "tools")
	e.work("smith", "keep", 1.0)
	check(is_equal_approx(e.amount("keep", "tools"), tools0), "a smith with no iron makes nothing")

	# Prices.
	e.stock.brickton.fish = 40.0
	var plenty := e.price_factor("brickton", "fish")
	e.stock.brickton.fish = 3.0
	var scarce := e.price_factor("brickton", "fish")
	check(scarce > plenty * 1.4, "scarce fish costs more than plentiful fish (%.2f vs %.2f)" % [scarce, plenty])
	e.stock.brickton.herbs = 25.0
	var fair := e.shop_factor("merchant", "potion")
	check(e.shop_factor("merchant", "potion", ["greedy"]) > fair and e.shop_factor("merchant", "potion", ["generous"]) < fair, "a greedy seller asks more, a generous one less")
	e.stock.brickton.iron = 0.0
	check(not e.in_stock("merchant", "iron_ore") and e.in_stock("merchant", "potion"), "iron ore is off the shelf when Brickton has none")
	e.traded("merchant", "iron_ore", true)
	check(e.in_stock("merchant", "iron_ore"), "selling iron ore to the shop puts it back on sale")
	var before := e.price_factor("hanakawa", "cloth")
	e.report_danger("hanakawa", 1.0)
	check(e.price_factor("hanakawa", "cloth") > before, "attacks on its roads make Hanakawa dearer")
	for k in 48:
		e.tick_hour(float(k % 24))
	check(float(e.danger.hanakawa) < 0.05, "the fear fades after a couple of days")

	# Merchants.
	e.reset()
	e.stock.brickton.grain = 120.0
	e.stock.hanakawa.grain = 2.0
	e.journeys.clear()
	var j := e.send_caravan()
	check(not j.is_empty() and j.from != "" and float(j.qty) > 0.0, "a merchant sets out with a load (%s: %s -> %s)" % [j.get("good", ""), j.get("from", ""), j.get("to", "")])
	check(e.price_factor(j.to, j.good) > e.price_factor(j.from, j.good), "carried from where it is cheap to where it is dear")
	var path: PackedVector2Array = j.path
	check(path.size() > 10 and float(j.len) > 150.0, "along the roads (%d points, %.0f m)" % [path.size(), float(j.len)])
	var have := e.amount(j.to, j.good)
	var arrived := []
	e.journey_ended.connect(func(x: Dictionary) -> void: arrived.append(x))
	j.d = float(j.len) - 0.5
	e.advance(12.0, 1.0)
	check(arrived.size() == 1 and e.amount(j.to, j.good) > have and e.journeys.is_empty(), "arriving delivers the load")
	var k2 := e.start_journey("keep", "kwaeso", "tools", 10.0)
	var tools := e.amount("kwaeso", "tools")
	e.lose(k2)
	e.advance(12.0, 1.0)
	check(e.amount("kwaeso", "tools") == tools and float(e.danger.kwaeso) > 0.5 and e.journeys.is_empty(), "a merchant lost on the road delivers nothing and Kwaeso grows wary")

	# Saving.
	var k3 := e.start_journey("brickton", "keep", "grain", 9.0)
	k3.d = 40.0
	e.stock.valcourt.cloth = 7.5
	var saved: Dictionary = JSON.parse_string(JSON.stringify(e.save_state()))
	var e2 := Economy.new()
	root.add_child(e2)
	e2.load_state(saved)
	check(is_equal_approx(e2.amount("valcourt", "cloth"), 7.5) and e2.journeys.size() == 1 and is_equal_approx(float(e2.journeys[0].d), 40.0), "stocks and merchants on the road survive a save")
	e2.load_state({})
	check(is_equal_approx(e2.amount("valcourt", "cloth"), float(e.cfg.settlements.valcourt.stock.cloth)), "an old save without an economy starts from the opening stocks")

	print("RESULT: " + ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
