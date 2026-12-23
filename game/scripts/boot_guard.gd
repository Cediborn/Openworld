class_name BootGuard
extends RefCounted
## Remembers how the last loading ended (user://boot_state.json).
##
## When the game dies while loading a part of the world, that part is simply tried
## again: most often the phone closed the game for memory, or the player did. Only a
## part that stopped the loading TRIES times running is left out, that part alone, and
## the title screen says so with a button that brings it back. Being closed from
## another app (or by the phone while you were in one) never counts.
##
## Before 23 Dec 2026 one death was enough to leave out a whole loading step for good.
## One of those steps held Hollow Farm, the wolves' den, the Old Barrow, Maren and
## Elara: the player walked over bare patches of grass with their names on them.

const FILE := "user://boot_state.json"
## The old safe mode's files: whatever they left out comes back.
const OLD_FILES := ["user://boot_step.txt", "user://skip_steps.json", "user://skip_version.txt"]
const TRIES := 2
const DONE := "done"

## Parts left out of this launch.
var left_out: Array = []
## Where the last launch died while loading ("" if it got through).
var stopped_in := ""
## How the last session ended, if by itself while playing: {"where", "mb", "away"} or {}.
var last_play := {}
## Seconds each part took this launch, in order: [[part, seconds], ...].
var times := []

var file := FILE
var _s := {}
var _t0 := 0


## Reads how the last launch went and settles what this one leaves out.
## version: a new build starts with a clean slate. may_leave_out: the parts the game
## can run without. Runs from the editor's binary (tests, tools) leave nothing out.
func begin(version: String, may_leave_out: Array, enabled := not OS.has_feature("editor")) -> void:
	for f: String in OLD_FILES:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	_s = _read()
	if str(_s.get("version", "")) != version:
		_s = {"version": version, "part": DONE, "away": false, "fails": {}, "out": [], "play": {}}
	var last := str(_s.part)
	if last != DONE and not bool(_s.away):
		stopped_in = last
		_s.fails[last] = int(_s.fails.get(last, 0)) + 1
		if int(_s.fails[last]) >= TRIES and last in may_leave_out and not last in _s.out:
			_s.out.append(last)
	last_play = _s.get("play", {})
	_s.play = {}
	if enabled:
		left_out = (_s.out as Array).duplicate()
	enter("starting")


## This part of the world is about to load.
func enter(part: String) -> void:
	var now := Time.get_ticks_msec()
	if not times.is_empty():
		times[-1][1] = (now - _t0) / 1000.0
	_t0 = now
	times.append([part, 0.0])
	if DeviceCheck.wanted():
		DeviceCheck.say("loading " + part)
	_s["part"] = part
	_s["away"] = false
	_write()


## The part being loaded at this moment (DONE once the world is up).
func part_now() -> String:
	return str(_s.get("part", ""))


## The world is up: nothing that loaded this time counts against anything.
func finish() -> void:
	enter(DONE)
	_s.fails = {}
	_write()


func loading() -> bool:
	return str(_s.get("part", DONE)) != DONE


## The player went to another app (true) or came back (false). A phone may close a
## game it can't see; that is nobody's fault.
func away(on: bool) -> void:
	if loading():
		_s.away = on
	elif not (_s.get("play", {}) as Dictionary).is_empty():
		_s.play["away"] = on
	else:
		return
	_write()


## A note of the play going on (now and then), for the report if it ends by itself.
func playing(where: String, mb: int) -> void:
	_s["play"] = {"where": where, "mb": mb, "away": false}
	_write()


## The game was closed properly.
func closed() -> void:
	_s["play"] = {}
	if loading():
		_s.away = true
	_write()


## Next launch tries everything again.
func bring_back() -> void:
	_s["out"] = []
	_s["fails"] = {}
	_write()


## How many launches running have died in this part.
func fails(part: String) -> int:
	return int((_s.get("fails", {}) as Dictionary).get(part, 0))


func _read() -> Dictionary:
	if FileAccess.file_exists(file):
		var got = JSON.parse_string(FileAccess.get_file_as_string(file))
		if got is Dictionary and got.has("part") and got.get("fails") is Dictionary and got.get("out") is Array:
			return got
	return {}


func _write() -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_s))
		f.close()
