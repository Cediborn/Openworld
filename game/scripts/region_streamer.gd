class_name RegionStreamer
extends Node
## Loads the heavy parts of places only while the player is near them, and frees
## them again when the player leaves (Phase 1 of the master roadmap).
##
## A streamed place is any node in the group "streamed" with these methods:
##   stream_center() -> Vector3     where it is
##   stream_radius() -> float       load when the player is closer than this
##   is_streamed_in() -> bool
##   stream_in()                    a coroutine: builds the heavy parts (await it)
##   stream_out()                   frees them (the place keeps its cheap far form)
## Places load one at a time, nearest first; they unload once the player is
## UNLOAD_MARGIN metres beyond their radius (so riding along the edge does not
## load and unload them over and over).

const GROUP := "streamed"
## Metres past a place's load radius before it unloads.
const UNLOAD_MARGIN := 120.0
## Seconds between distance checks.
const CHECK_EVERY := 0.5

static var instance: RegionStreamer

var player: Node3D
var _check := 0.0
var _busy := false
var _since := 0          ## when the place now loading began (ms)
var _loading: Node       ## that place
var _gave_up := {}       ## place -> when to try it again (ms)

## Milliseconds a place may take before the others stop waiting for it.
const TOO_LONG := 40000


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _process(delta: float) -> void:
	_check -= delta
	if _busy and _loading and Time.get_ticks_msec() - _since > TOO_LONG:
		# It has failed part-way (its coroutine will never finish): without this, no
		# other place would ever load again.
		push_warning("%s did not finish loading" % (_loading.name if is_instance_valid(_loading) else "A place"))
		_gave_up[_loading] = Time.get_ticks_msec() + 60000
		_loading = null
		_busy = false
	if _check > 0.0 or _busy or player == null:
		return
	_check = CHECK_EVERY
	update_now()


## One pass: unload what is far, then start loading the nearest place in reach.
func update_now() -> void:
	if _busy or player == null:
		return
	var p := player.global_position
	var nearest: Node = null
	var nearest_d := INF
	for n in get_tree().get_nodes_in_group(GROUP):
		var d := _flat_distance(n.stream_center(), p)
		var r: float = n.stream_radius()
		if n.is_streamed_in():
			if d > r + UNLOAD_MARGIN:
				n.stream_out()
		elif d < r and d < nearest_d and int(_gave_up.get(n, 0)) <= Time.get_ticks_msec():
			nearest = n
			nearest_d = d
	if nearest:
		_busy = true
		_loading = nearest
		_since = Time.get_ticks_msec()
		await nearest.stream_in()
		if _loading == nearest:   # (not if it took so long that the others went ahead)
			_loading = null
			_busy = false


## Loads every place in reach of `at` before returning (await it), e.g. after a
## teleport, so the player never arrives in front of a far-form building.
func load_around(at: Vector3) -> void:
	while _busy:
		await get_tree().process_frame
	_busy = true
	for n in get_tree().get_nodes_in_group(GROUP):
		if not n.is_streamed_in() and _flat_distance(n.stream_center(), at) < n.stream_radius():
			await n.stream_in()
	_busy = false


## How many places are loaded now (for the admin panel and tests).
func loaded_count() -> int:
	var c := 0
	for n in get_tree().get_nodes_in_group(GROUP):
		if n.is_streamed_in():
			c += 1
	return c


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
