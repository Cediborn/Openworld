class_name HeroPreview
extends SubViewportContainer
## The hero on a stone round, turning slowly or by your finger, wearing whatever you ask for:
## for trying things on at the smithy. Its own small world, gone when it is freed.

var body: ExplorerBody
var _stand: Node3D
var _turn := 0.35
var _held := false
var _idle := 0.0


func _init() -> void:
	stretch = true
	gui_input.connect(_on_input)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	var e := we.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.043, 0.05)
	# Something for the steel to shine with: a dim sky, only seen in the metal.
	e.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.24, 0.3, 0.4)
	sky.sky_horizon_color = Color(0.85, 0.72, 0.55)
	sky.ground_bottom_color = Color(0.05, 0.045, 0.04)
	sky.ground_horizon_color = Color(0.45, 0.32, 0.22)
	e.sky.sky_material = sky
	e.sky.radiance_size = Sky.RADIANCE_SIZE_64
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.46, 0.46, 0.5)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(we)
	for l in [[Vector3(-32, 28, 0), Color(1.0, 0.9, 0.76), 1.1, true], [Vector3(-14, 205, 0), Color(1.0, 0.6, 0.32), 0.9, false]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		d.shadow_enabled = l[3]
		d.directional_shadow_max_distance = 12.0
		view.add_child(d)
	_stand = Node3D.new()
	view.add_child(_stand)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.8
	disc.bottom_radius = 0.88
	disc.height = 0.16
	disc.radial_segments = 40
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = Structures.old_stone()
	mi.position.y = -0.08
	_stand.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 30.0
	view.add_child(cam)
	cam.position = Vector3(0, 1.1, 4.3)
	cam.look_at_from_position(cam.position, Vector3(0, 0.93, 0))
	cam.current = true


## Dresses the hero: what they are wearing now, with `item` tried on (at `level`) if given.
func show_state(state: GameState, item := "", level := -1) -> void:
	var it := state.item(item)
	var weapon: String = item if it.get("kind", "") == "weapon" and not it.get("ranged", false) else state.weapon
	var look: Dictionary = ExplorerBody.HERO_OUTFITS.get(state.outfit, ExplorerBody.EXPLORER)
	if not state.hero.get("legacy", false):
		look = Hero.look(state.hero) if state.outfit == "field_clothes" else Hero.wearing(state.hero, look)
	var pieces := state.armour_pieces(item if it.get("kind", "") == "armor" else "", level)
	var fresh: bool = body == null or body.outfit.get("model", "male") != look.get("model", "male")
	if fresh:
		if body:
			body.queue_free()
		body = ExplorerBody.new()
		body.outfit = look
		body.armour = pieces
		body.sword_model = str(state.item(weapon).get("model", "hero_sword"))
		body.shield_look = Hero.shield(state.hero)
		_stand.add_child(body)
	else:
		if body.outfit != look:
			body.set_outfit(look)
		body.set_armour(pieces)
		body.set_sword_model(str(state.item(weapon).get("model", "hero_sword")))
	var g = state.item(weapon).get("glow", null)
	if g is Array:
		body.set_blade_glow(Color(g[0], g[1], g[2]))
	else:
		body.clear_blade_glow()
	body.hold("bow" if it.get("ranged", false) else "")
	body.set_sword_drawn(it.get("kind", "") == "weapon" and not it.get("ranged", false))


func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		_held = e.pressed
	elif (e is InputEventMouseMotion and _held) or e is InputEventScreenDrag:
		_turn += e.relative.x * 0.008
		_idle = 0.0


func _process(delta: float) -> void:
	_idle += delta
	if _idle > 3.0 and not UiTheme.reduced_motion:
		_turn += delta * 0.25
	_stand.rotation.y = lerp_angle(_stand.rotation.y, wrapf(_turn, -PI, PI), 1.0 - exp(-10.0 * delta))
	if body and body.anim and not body.busy():
		body.play("Sword_Idle" if body.sword_hand and body.sword_hand.visible and body.sword_model != "gauntlets" else "Idle", 0.25)
