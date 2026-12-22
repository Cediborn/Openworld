class_name Preloader
extends RefCounted
## Background loading for the big models the boot needs (castles, sites, kits).
## world.gd calls start() before the first boot step; each model then comes off
## storage on a worker thread while the loading screen keeps moving. Builders
## call fetch() instead of load(), and the boot waits frame by frame (wait_for)
## so the screen never freezes on a model that is still loading.
##
## Only models the boot loads anyway are listed, so this costs no extra memory.

## Paths the boot always loads (besides the blender sites from landmarks.json).
const ALWAYS := [
	"res://assets/sites/church_far.glb",
	"res://assets/sites/swanmere_far.glb",
	"res://assets/sites/valcourt_far.glb",
	"res://assets/sites/house_kit.glb",
	"res://assets/sites/east_kit.glb",
	"res://assets/village/roundhall.glb",
	"res://assets/village/pavilion.glb",
	"res://assets/village/roundhouse.glb",
	"res://assets/village/palm.glb",
]

static var _requested: Dictionary = {}   # path -> true while not yet fetched
## Background loading needs the real renderer: the dummy one used by headless runs
## (CI tests) is not safe to create meshes on two threads at once (it corrupted its
## resource ids and crashed later, Dec 2026). Headless, everything loads directly.
static var threaded: bool = DisplayServer.get_name() != "headless"


## Asks the worker threads for every boot model. Safe to call more than once.
static func start() -> void:
	for p: String in ALWAYS:
		request(p)
	# Blender sites with no far form yet are built whole at boot: load those too.
	var lm = JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
	if lm is Dictionary:
		for e: Dictionary in lm.get("landmarks", []):
			if str(e.get("kind", "")) == "blender_site" and not ResourceLoader.exists("res://assets/sites/%s_far.res" % e.site):
				request("res://assets/sites/%s.glb" % e.site)


## Asks a worker thread for one resource (no-op if already asked, missing, or
## headless, where fetch() then simply loads it).
static func request(p: String) -> void:
	if not threaded or _requested.has(p) or not ResourceLoader.exists(p):
		return
	# No sub-threads: they are faster but have crashed the engine (CI, Dec 2026).
	if ResourceLoader.load_threaded_request(p, "", false) == OK:
		_requested[p] = true


## True while a requested model is still coming off storage.
static func loading(path: String) -> bool:
	return _requested.has(path) and \
		ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Waits, a frame at a time, until the model is loaded (the screen keeps drawing).
static func wait_for(tree: SceneTree, path: String) -> void:
	while loading(path):
		await tree.process_frame


## Waits (frame by frame) for every load still in flight and collects it, so no
## background loading overlaps the rest of the boot. Called after the landmarks.
static func finish(tree: SceneTree) -> void:
	for p: String in _requested.keys():
		await wait_for(tree, p)
		fetch(p)


## The model: from the background load if one was asked for, else a plain load().
static func fetch(path: String) -> Resource:
	if _requested.has(path):
		_requested.erase(path)
		var r := ResourceLoader.load_threaded_get(path)
		if r:
			return r
	return load(path)
