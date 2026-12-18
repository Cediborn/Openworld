class_name Economy
extends Node
## The island's economy (data/economy.json). Every settlement keeps a stock
## of goods (grain, fish, meat, iron, tools, herbs, cloth). Working hours add
## to it (the town's unnamed folk, plus each named worker on the job: Gus in
## his field, the fishers on the water, Bram at the forge burning iron into
## tools), people eat every day, and travelling merchants carry a load of
## whatever one place has too much of to a place that is short of it, on
## foot along the roads (data/roads.json, Travellers makes them real near
## you). Prices follow: scarce goods cost more, plentiful ones less, and a
## road where merchants were attacked makes the places it leads to dearer
## for a few days. Shops read their prices and stock from here; selling to a
## shop adds to its town's stock. Saved in GameState flags["economy"].

static var instance: Economy

var cfg: Dictionary = {}
var stock := {}          ## settlement -> {good -> amount}
var danger := {}         ## settlement -> 0.. (attacks on its roads, fades by the day)
## Merchants on the road: [{"id", "name", "from", "to", "good", "qty", "d" (metres walked), "len", "path": PackedVector2Array, "guards", "state": "travel"/"arrived"/"lost"}]
var journeys: Array = []
var _next_caravan := 2.0  ## game hours until the next merchant sets out
var _last_hour := -1.0
var _serial := 0
var rng := RandomNumberGenerator.new()
var _roads: AStar2D
var _road_pts := PackedVector2Array()
## Emitted when a merchant reaches town (journey) or is lost on the road.
signal journey_ended(j: Dictionary)


func _init() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/economy.json"))
	reset()
	rng.seed = 4242


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Back to the opening stocks (a new game).
func reset() -> void:
	stock.clear()
	danger.clear()
	journeys.clear()
	for s in cfg.settlements:
		stock[s] = (cfg.settlements[s].stock as Dictionary).duplicate()
		danger[s] = 0.0
	_next_caravan = 2.0


# ---------- Time ----------

## Called every frame with the hour of day (0-24) and real seconds: runs whole game hours as they pass, and walks the merchants.
func advance(hour: float, delta: float) -> void:
	if _last_hour < 0.0:
		_last_hour = hour
	var passed := fposmod(hour - _last_hour, 24.0)
	while passed >= 1.0:
		_last_hour = fposmod(_last_hour + 1.0, 24.0)
		passed -= 1.0
		tick_hour(_last_hour)
	for j: Dictionary in journeys:
		if j.state == "travel" and not j.get("held", false):
			j.d = minf(float(j.d) + float(cfg.caravans.speed) * delta, float(j.len))
			if float(j.d) >= float(j.len):
				_arrive(j)
	journeys = journeys.filter(func(j: Dictionary) -> bool: return j.state == "travel")


## One game hour: work, meals, fading danger and new merchants setting out.
func tick_hour(hour: float) -> void:
	var day_part := 1.0 / 24.0
	if hour >= 6.0 and hour < 18.0:
		for s in cfg.town_production:
			if stock.has(s):
				for g in cfg.town_production[s]:
					add(s, g, float(cfg.town_production[s][g]))
	for s in stock:
		_eat(s, float(cfg.settlements[s].people) * float(cfg.food_per_person_day) * day_part)
		danger[s] = maxf(0.0, float(danger[s]) - float(cfg.danger_decay_per_day) * day_part)
	_next_caravan -= 1.0
	if _next_caravan <= 0.0:
		_next_caravan = rng.randf_range(cfg.caravans.every_hours[0], cfg.caravans.every_hours[1])
		send_caravan()


## Food goes from whatever there is most of first.
func _eat(s: String, amount: float) -> void:
	var foods: Array = (cfg.goods.keys() as Array).filter(func(g: String) -> bool: return cfg.goods[g].get("food", false))
	foods.sort_custom(func(a: String, b: String) -> bool: return float(stock[s].get(a, 0.0)) > float(stock[s].get(b, 0.0)))
	for g in foods:
		var take := minf(amount, float(stock[s].get(g, 0.0)))
		stock[s][g] = float(stock[s].get(g, 0.0)) - take
		amount -= take
		if amount <= 0.0:
			return


## A named worker's hour on the job (Villager): what their trade makes (and uses up) in their town.
func work(occupation: String, settlement: String, hours: float) -> void:
	var o: Dictionary = cfg.occupations.get(occupation, {})
	if not stock.has(settlement):
		return
	var c: Dictionary = o.get("consumes", {})
	for g in c:
		if float(stock[settlement].get(g, 0.0)) < float(c[g]) * hours:
			return   # nothing to work with (the smith is out of iron)
	for g in c:
		add(settlement, g, -float(c[g]) * hours)
	for g in o.get("produces", {}):
		add(settlement, g, float(o.produces[g]) * hours)


func add(settlement: String, good: String, amount: float) -> void:
	if stock.has(settlement):
		stock[settlement][good] = maxf(0.0, float(stock[settlement].get(good, 0.0)) + amount)


func amount(settlement: String, good: String) -> float:
	return float(stock.get(settlement, {}).get(good, 0.0))


# ---------- Prices ----------

## How dear a good is in a settlement now (1 = its usual price).
func price_factor(settlement: String, good: String) -> float:
	if not stock.has(settlement) or not cfg.goods.has(good):
		return 1.0
	var have := maxf(amount(settlement, good), 0.5)
	var f := pow(float(cfg.goods[good].target) / have, float(cfg.elasticity))
	f = clampf(f, float(cfg.price_min), float(cfg.price_max))
	return f * (1.0 + float(cfg.danger_markup) * minf(float(danger[settlement]), 2.0))


## The settlement a shop belongs to ("" for none: its prices don't move).
func shop_settlement(shop_kind: String) -> String:
	return str(cfg.shop_settlement.get(shop_kind, ""))


## Price multiplier for an item at a shop, with the seller's nature (greedy, generous).
func shop_factor(shop_kind: String, item_id: String, seller_traits: Array = []) -> float:
	var f := 1.0
	var good: String = cfg.item_goods.get(item_id, "")
	var s := shop_settlement(shop_kind)
	if good != "" and s != "":
		f = price_factor(s, good)
	for t in seller_traits:
		f *= float(cfg.trait_prices.get(t, 1.0))
	return f


## False when the item's good has run out in the shop's town (it isn't for sale until supplies come).
func in_stock(shop_kind: String, item_id: String) -> bool:
	var good: String = cfg.item_goods.get(item_id, "")
	var s := shop_settlement(shop_kind)
	return good == "" or s == "" or amount(s, good) >= 1.0


## The shop's town gains (sold to it) or loses (bought from it) one item's worth.
func traded(shop_kind: String, item_id: String, sold_to_shop: bool) -> void:
	var good: String = cfg.item_goods.get(item_id, "")
	var s := shop_settlement(shop_kind)
	if good != "" and s != "":
		add(s, good, 1.0 if sold_to_shop else -1.0)


## The settlement a point is in (within its radius), or "".
func settlement_at(p: Vector3) -> String:
	for s in cfg.settlements:
		var c: Array = cfg.settlements[s].at
		if Vector2(p.x - c[0], p.z - c[1]).length() < float(cfg.settlements[s].radius):
			return s
	return ""


## The settlement whose lands a point is in: its own, or the nearest within `reach` m (farms and fishing spots outside the walls).
func settlement_near(p: Vector3, reach := 260.0) -> String:
	var s := settlement_at(p)
	if s != "":
		return s
	var best := reach
	for k in cfg.settlements:
		var c: Array = cfg.settlements[k].at
		var d := Vector2(p.x - c[0], p.z - c[1]).length()
		if d < best:
			best = d
			s = k
	return s


## What's short (the dearest good) and what's plentiful (the cheapest) in a place, for people's talk.
func talk_of(settlement: String) -> Dictionary:
	var dear := ""
	var cheap := ""
	for g in cfg.goods:
		if dear == "" or price_factor(settlement, g) > price_factor(settlement, dear):
			dear = g
		if cheap == "" or price_factor(settlement, g) < price_factor(settlement, cheap):
			cheap = g
	return {"dear": dear, "dear_f": price_factor(settlement, dear), "cheap": cheap, "cheap_f": price_factor(settlement, cheap)}


# ---------- Merchants on the road ----------

## Sends a merchant from the place with the most to spare to the place most short of it (along a known route). Returns the journey or {}.
func send_caravan() -> Dictionary:
	if journeys.size() >= int(cfg.caravans.max):
		return {}
	var best := []
	var best_gap := 0.0
	for r: Array in cfg.routes:
		for dir in 2:
			var a: String = r[dir]
			var b: String = r[1 - dir]
			if not stock.has(a) or not stock.has(b) or journeys.any(func(j: Dictionary) -> bool: return j.from == a and j.to == b):
				continue
			for g in cfg.goods:
				var gap := price_factor(b, g) - price_factor(a, g)
				if gap > best_gap and amount(a, g) > float(cfg.caravans.load[0]):
					best_gap = gap
					best = [a, b, g]
	if best.is_empty() or best_gap < 0.15:
		return {}
	var qty := minf(rng.randf_range(cfg.caravans.load[0], cfg.caravans.load[1]), amount(best[0], best[2]) * 0.5)
	add(best[0], best[2], -qty)
	return start_journey(best[0], best[1], best[2], qty)


## A merchant sets out (also used by tests and events).
func start_journey(from: String, to: String, good: String, qty: float) -> Dictionary:
	var path := road_path(_at(from), _at(to))
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	_serial += 1
	var names: Array = ["Hale's man Corwin", "Tess the Pedlar", "Old Barnaby", "Yori the Salt-trader", "Efua the Trader", "Marek the Drover", "Ines the Cloth-seller", "Dobb the Tinker"]
	var j := {"id": "caravan_%d" % _serial, "name": names[(_serial + rng.randi()) % names.size()], "from": from, "to": to, "good": good,
		"qty": qty, "d": 0.0, "len": length, "path": path, "guards": rng.randf() < 0.35, "state": "travel"}
	journeys.append(j)
	return j


func _arrive(j: Dictionary) -> void:
	j.state = "arrived"
	add(j.to, j.good, float(j.qty))
	journey_ended.emit(j)


## The merchant was killed or robbed on the road: the load is gone, and the towns at both ends get nervous.
func lose(j: Dictionary, robbed := false) -> void:
	if j.state != "travel":
		return
	j.state = "lost"
	report_danger(j.from, 0.6)
	report_danger(j.to, 1.0)
	j["robbed"] = robbed
	journey_ended.emit(j)


func report_danger(settlement: String, amount_added: float) -> void:
	if danger.has(settlement):
		danger[settlement] = float(danger[settlement]) + amount_added


## Where a merchant is on their road now (world x, z) and the way they face.
func journey_pos(j: Dictionary) -> Array:
	var path: PackedVector2Array = j.path
	var left := float(j.d)
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if left <= seg or i == path.size() - 2:
			var t := clampf(left / maxf(seg, 0.001), 0.0, 1.0)
			return [path[i].lerp(path[i + 1], t), (path[i + 1] - path[i]).normalized()]
		left -= seg
	return [path[0] if path.size() else Vector2.ZERO, Vector2.UP]


func _at(s: String) -> Vector2:
	var c: Array = cfg.settlements[s].at
	return Vector2(c[0], c[1])


## The way along the roads from one point to another (x, z), first and last points included.
func road_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if _roads == null:
		_build_roads()
	var a := _roads.get_closest_point(from)
	var b := _roads.get_closest_point(to)
	var out := PackedVector2Array([from])
	var ids := _roads.get_id_path(a, b)
	for k in ids.size():
		if k % 2 == 0 or k == ids.size() - 1:   # every other node is plenty (6 m apart)
			out.append(_road_pts[ids[k]])
	out.append(to)
	return out


func _build_roads() -> void:
	_roads = AStar2D.new()
	var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads.json"))
	_roads.reserve_space(r.nodes.size())
	for i in r.nodes.size():
		var p := Vector2(r.nodes[i][0], r.nodes[i][1])
		_road_pts.append(p)
		_roads.add_point(i, p)
	for e in r.edges:
		_roads.connect_points(int(e[0]), int(e[1]))


# ---------- Saving ----------

func save_state() -> Dictionary:
	var js := []
	for j in journeys:
		var c: Dictionary = j.duplicate()
		c.erase("path")
		js.append(c)
	return {"stock": stock.duplicate(true), "danger": danger.duplicate(), "journeys": js, "next": _next_caravan, "serial": _serial}


func load_state(s: Dictionary) -> void:
	reset()
	if s.is_empty():
		return
	for k in s.get("stock", {}):
		if stock.has(k):
			stock[k].merge(s.stock[k], true)
	for k in s.get("danger", {}):
		if danger.has(k):
			danger[k] = float(s.danger[k])
	_next_caravan = float(s.get("next", 2.0))
	_serial = int(s.get("serial", 0))
	for j: Dictionary in s.get("journeys", []):
		if stock.has(j.get("from", "")) and stock.has(j.get("to", "")):
			var path := road_path(_at(j.from), _at(j.to))
			j["path"] = path
			journeys.append(j)
