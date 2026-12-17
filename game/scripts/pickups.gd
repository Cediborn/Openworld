class_name Pickups
extends Node3D
## Things to pick up off the ground (data/pickups.json; models from
## tools/blender/pickups.py): stones, fallen branches, mushrooms, yarrow and
## wildflowers in the meadows, glowcaps (and moonbells after dusk) in Glow
## Hollow, frost shards in the snow, ember shards in the Wastes. The island
## is cut into cells; a cell may hold one, always the same one in the same
## spot, and only on open ground (not roads, water, floors or towns). Only
## those within ~55 m are made. Walk up, use it: the hero stoops, it goes
## into your pack and the ground is bare until it grows back a few days
## later (GameState flags["picked"]: cell -> the day it was picked).

var cfg: Dictionary = {}
var data: WorldData
var player: Player
var state: GameState
var hud: Hud
var sky: SkyCycle
var mobile := false
## cell key (Vector2i) -> Interactable
var live := {}
var _models := {}
var _t := 0.0


func setup(world_data: WorldData, p: Player, gs: GameState, h: Hud, s: SkyCycle, is_mobile: bool) -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/pickups.json"))
	data = world_data
	player = p
	state = gs
	hud = h
	sky = s
	mobile = is_mobile
	var path := "res://assets/props/pickups.glb"
	if ResourceLoader.exists(path):
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_models[str(mi.name)] = mi.mesh
		scene.free()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or player == null:
		return
	_t = 0.75
	refresh(player.global_position)


## Makes the pickups near `p` and drops those left behind.
func refresh(p: Vector3) -> void:
	var cell := float(cfg.cell)
	var r := float(cfg.radius)
	var want := {}
	var limit := int(cfg.max_mobile if mobile else cfg.max)
	var c0 := Vector2i(floori(p.x / cell), floori(p.z / cell))
	var span := int(ceil(r / cell))
	for j in range(-span, span + 1):
		for i in range(-span, span + 1):
			var key := c0 + Vector2i(i, j)
			var spot := spot_in(key)
			if spot.is_empty() or (spot.at as Vector3).distance_to(p) > r:
				continue
			want[key] = spot
	var keys := want.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (want[a].at as Vector3).distance_to(p) < (want[b].at as Vector3).distance_to(p))
	keys = keys.slice(0, limit)
	for key in live.keys():
		if not key in keys:
			if is_instance_valid(live[key]):
				live[key].queue_free()
			live.erase(key)
	for key in keys:
		if not live.has(key):
			live[key] = _make(key, want[key])


## What grows in a cell, if anything: {"kind", "at"} or {}. The same every time (seeded by the cell).
func spot_in(key: Vector2i) -> Dictionary:
	if picked(key):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ 0x51ed
	var cell := float(cfg.cell)
	var at := Vector3((key.x + rng.randf_range(0.15, 0.85)) * cell, 0, (key.y + rng.randf_range(0.15, 0.85)) * cell)
	if absf(at.x) > 1000.0 or absf(at.z) > 1000.0:
		return {}
	var zone := data.dominant_zone(at.x, at.z)
	var roll := rng.randf()
	var night := sky != null and sky.night > 0.5
	for k in cfg.kinds:
		var c: Dictionary = cfg.kinds[k]
		if not c.zones.any(func(z) -> bool: return int(z) == zone):
			continue
		if roll < float(c.chance):
			if c.get("night_only", false) and not night:
				return {}
			if data.is_water(at.x, at.z) or data.on_path(at.x, at.z) > 0.2 or data.in_floor(at.x, at.z) or data.normal(at.x, at.z).y < 0.8:
				return {}
			if Economy.instance and Economy.instance.settlement_at(at) != "":
				return {}
			at.y = data.height(at.x, at.z)
			return {"kind": k, "at": at, "yaw": rng.randf() * TAU}
		roll -= float(c.chance)
	return {}


func picked(key: Vector2i) -> bool:
	var p: Dictionary = state.flags.get("picked", {}) if state else {}
	var k := "%d,%d" % [key.x, key.y]
	if not p.has(k):
		return false
	var today: int = int(sky.day) if sky else 0
	if today - int(p[k]) >= int(cfg.regrow_days):
		p.erase(k)     # grown back
		return false
	return true


func _make(key: Vector2i, spot: Dictionary) -> Interactable:
	var c: Dictionary = cfg.kinds[spot.kind]
	var it := Interactable.new(str(c.label), 1.8, func(n: Interactable) -> void: take(key, n))
	add_child(it)
	it.global_position = spot.at
	it.set_meta("kind", spot.kind)
	var mi := MeshInstance3D.new()
	mi.mesh = _models.get(str(c.model))
	mi.rotation.y = spot.yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(cfg.radius) + 5.0
	it.add_child(mi)
	it.visual = mi
	return it


## Picked: into the pack, gone from the ground until it grows back.
func take(key: Vector2i, n: Interactable) -> void:
	var c: Dictionary = cfg.kinds[str(n.get_meta("kind"))]
	if player and player.body:
		player.body.play_once("PickUp_Table", 0.1, 1.3)
	state.add_item(str(c.item), 1, true)
	hud.toast("Picked up: %s" % state.item_name(str(c.item)), "item")
	if not state.flags.has("picked"):
		state.flags["picked"] = {}
	state.flags.picked["%d,%d" % [key.x, key.y]] = int(sky.day) if sky else 0
	live.erase(key)
	n.queue_free()
