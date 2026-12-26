extends SceneTree
## People in the game's own light, as a player sees them: sky, sun, shade and picture settings are the game's, but
## no world has to load. godot --path game -s res://tools/portrait.gd -- <out dir> [--mobile] who:kaizen,elara
##   hour=11      time of day          anim=Stand_Easy,...  one each (or one for all)
##   shots=talk,row,full,back,side     what is taken          sun=120  which way they look (degrees from the sun)
##   --sharp      full size, smooth edges                     town:brickton  its townsfolk, instead of who:
##   t=1.2        seconds into the movement                   face=blink:1,open:0.4  what the faces do
##   gap=3        metres between them
##   prop:a.glb,b.glb  things instead of people (res://assets/...); shots=row only, dist=5 metres away, high=1.6, aim=1.0, turn=30
##   gold=1,0.9,half   turned to gold: wholly, up to so many metres, one side of them (one each, or one for all)
const SHOTS := {      # eye off to the side, height, metres in front; look at height; fov
	"talk": [0.35, 1.58, 1.35, 1.50, 42.0], "face": [0.22, 1.60, 0.85, 1.58, 34.0], "row": [0.0, 1.50, 4.4, 1.05, 50.0], "full": [0.5, 1.45, 3.3, 0.98, 50.0], "far": [1.0, 1.9, 9.0, 1.0, 55.0],
	"back": [-0.6, 1.62, -1.9, 1.45, 45.0], "side": [1.5, 1.58, 0.25, 1.52, 40.0], "eyes": [0.10, 1.64, 0.46, 1.63, 24.0]}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var opt := {"hour": "11", "anim": "Stand_Easy", "shots": "row,talk", "sun": "50", "t": "1.2", "wait": "24", "face": "", "gap": "1.0"}
	var who: Array = []
	var props: PackedStringArray = []
	for e: String in a.slice(1):
		if e.begins_with("who:"):
			for id in e.substr(4).split(","):
				who.append(Cast.ALL[id])
		elif e.begins_with("head:"):
			for id in e.substr(5).split(","):
				who.append({"model": Wardrobe.heads()[id].model, "photo_face": id, "seed": who.size() + 3, "jacket": [Color(0.32, 0.22, 0.15), Color(0.24, 0.30, 0.36), Color(0.36, 0.20, 0.17), Color(0.27, 0.31, 0.22)][who.size() % 4], "pants": Color(0.22, 0.20, 0.18)})
		elif e.begins_with("desert:"):    # desert:6  so many people of Kesargarh, desert:6:20 beginning with the 20th
			for i in int(e.get_slice(":", 1)):
				var k := i + (int(e.get_slice(":", 2)) if e.count(":") > 1 else 0)
				who.append({"model": "male" if k % 2 == 0 else "female", "from": "desert", "seed": hash("d%d" % k), "skin": 1 + k % 3 / 2})
		elif e.begins_with("hero:"):      # hero:eastern_isles/duelist/female,...
			for h in e.substr(5).split(","):
				var q: PackedStringArray = h.split("/")
				var h_ := {"origin": q[0], "class": q[1], "sex": q[2]}
				who.append(Hero.look(h_) if q.size() < 4 else Hero.wearing(h_, ExplorerBody.HERO_OUTFITS[q[3]]))      # .../female/white_coat
		elif e.begins_with("npc:"):
			var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs.json")).villagers
			for id in e.substr(4).split(","):
				for p: Dictionary in all:
					if p.id == id:
						var o := {"seed": hash(p.id)}
						for k: String in p.outfit:
							var c = p.outfit[k]
							o[k] = Color(c[0], c[1], c[2]) if c is Array and c.size() == 3 and c[0] is float else c
						who.append(o)
		elif e.begins_with("town:"):
			# (town:kwaeso, or some of them: town:kwaeso:0-5)
			var town := e.substr(5).get_slice(":", 0)
			var folk: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/townsfolk.json"))[town]
			var part := e.substr(5).get_slice(":", 1) if e.count(":") > 1 else "0-99"
			for p: Dictionary in folk.slice(int(part.get_slice("-", 0)), int(part.get_slice("-", 1)) + 1):
				var o := {"seed": hash(p.id)}
				if Townsfolk.FROM.has(town):
					o["from"] = Townsfolk.FROM[town]
				for k: String in p.outfit:
					var c = p.outfit[k]
					o[k] = Color(c[0], c[1], c[2]) if c is Array and c.size() == 3 and c[0] is float else c
				who.append(o)
		elif e.begins_with("prop:"):
			props = e.substr(5).split(",")
		elif "=" in e:
			opt[e.get_slice("=", 0)] = e.substr(e.find("=") + 1)
	var small := "--mobile" in a
	var w := Node3D.new()
	root.add_child(w)
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_config.json"))
	await process_frame
	var q := Quality.new()
	w.add_child(q)
	q.setup(small, cfg)
	q.set_process(false)
	var sky := SkyCycle.new()
	w.add_child(sky)
	sky.setup(small, cfg)
	sky.set_shadow_quality("low" if small else "high")
	sky.time_of_day = float(opt.hour)
	sky.day_minutes = 1.0e6
	if "--sharp" in a:
		root.scaling_3d_scale = 1.0
		if RenderingServer.get_current_rendering_method() != "mobile":      # (in software that loses the sun on the ground)
			root.msaa_3d = Viewport.MSAA_4X
	# A trodden square with a dark timber wall on one side.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.50, 0.42, 0.32)
	gm.roughness = 1.0
	ground.material_override = gm
	w.add_child(ground)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(26, 5, 0.4)
	wall.mesh = bm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.34, 0.27, 0.20)
	wall.material_override = wm
	w.add_child(wall)
	await process_frame
	# They look so many degrees away from the sun.
	var to_sun := sky.sun.global_transform.basis.z
	var yaw := atan2(to_sun.x, to_sun.z) + deg_to_rad(float(opt.sun))
	var line := Node3D.new()
	w.add_child(line)
	line.rotation.y = yaw
	wall.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 2.5, -7.0))
	var anims: PackedStringArray = str(opt.anim).split(",")
	var gap := float(opt.gap)
	var people: Array[ExplorerBody] = []
	for i in who.size():
		var b := ExplorerBody.new()
		b.outfit = who[i]
		line.add_child(b)
		b.position.x = (i - (who.size() - 1) * 0.5) * -gap
		people.append(b)
	for i in props.size():
		var o: Node3D = (load("res://assets/" + props[i]) as PackedScene).instantiate() if props[i].ends_with(".glb") else MeshInstance3D.new()
		if o is MeshInstance3D:
			o.mesh = load("res://assets/" + props[i])
		else:
			Sandstone.dress(o)
			for mi: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
				var bm_ := mi.mesh.surface_get_material(0) as BaseMaterial3D
				if bm_ and bm_.resource_name == "" or bm_ and str(opt.get("gold", "")) != "":
					bm_.vertex_color_use_as_albedo = true
		line.add_child(o)
		o.position.x = (i - (props.size() - 1) * 0.5) * -gap
		o.rotation.y = deg_to_rad(float(opt.get("turn", "0")))
		if opt.has("gold"):
			for mi: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false) + ([o] if o is MeshInstance3D else []):
				mi.material_override = Gilded.material(null, {"painted": 1.0})
	for i in 3:
		await process_frame
	for i in people.size():
		var b := people[i]
		b.play(anims[i % anims.size()], 0.0)
		b.anim.seek(float(opt.t) + 0.9 * i, true)
		b.anim.pause()
		if opt.face != "" and b.has_method("set_face"):
			for f in str(opt.face).split(","):
				b.call("set_face", f.get_slice(":", 0), float(f.get_slice(":", 1)))
		if opt.has("gold"):
			var g: String = str(opt.gold).split(",")[i % str(opt.gold).split(",").size()]
			if g == "half":
				Gilded.half(b)
			elif g == "1":
				Gilded.turn(b)
			elif g != "0":
				Gilded._skin(b, float(g))
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	cam.near = 0.05
	cam.far = 1500.0
	DirAccess.make_dir_recursive_absolute(out)
	for s: String in str(opt.shots).split(","):
		var v: Array = SHOTS[s.get_slice("@", 0)]
		var all := s in ["row", "far"]
		for i in (1 if all else people.size()):
			var x := 0.0 if all else people[i].position.x
			var back := 1.0 if not all else maxf(1.0, who.size() * gap / 5.2)
			cam.fov = v[4]
			cam.global_position = line.global_transform * Vector3(x + v[0], v[1], v[2] * back)
			cam.look_at(line.global_transform * Vector3(x, v[3], 0.0))
			if not props.is_empty():
				cam.global_position = line.global_transform * Vector3(0.0, float(opt.get("high", "1.6")), float(opt.get("dist", "5")))
				cam.look_at(line.global_transform * Vector3(0.0, float(opt.get("aim", "1.0")), 0.0))
			for k in int(opt.wait):
				await process_frame
			var f := out + "/" + s + ("" if all else "_%d" % i) + ".png"
			root.get_viewport().get_texture().get_image().save_png(f)
			print("shot " + f)
	quit()
