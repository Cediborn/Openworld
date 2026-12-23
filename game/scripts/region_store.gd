class_name RegionStore
extends RefCounted
## What has changed in each realm and stays changed: a den cleared, a fence
## mended, a chest opened, how a farm is doing. Kept apart from the main save,
## one small file per realm (user://saves/<slot>.regions/<realm>.json), written
## only when that realm changed, so saves stay quick as the world grows.
##
##   RegionStore.put("western_crowns", "farm.goats", 6)
##   RegionStore.fetch("western_crowns", "farm.goats", 8)
##
## Every file carries a version; old ones are brought up to date by MIGRATIONS
## when read. A damaged or missing file only loses that realm's changes.

const VERSION := 1
const REALMS := ["western_crowns", "eastern_isles", "kesargarh", "kwaeso", "drowned_coast", "breach"]
## version -> Callable(data: Dictionary) -> Dictionary, applied in order.
static var MIGRATIONS := {}

static var _data := {}      # realm -> {key: value}
## Goes up whenever the whole store is replaced (new game, load): places that
## keep things here look at it to know when to set themselves up again.
static var epoch := 0
static var _dirty := {}     # realm -> true


## The value kept under `key` in a realm, or `default`.
static func fetch(realm: String, key: String, default: Variant = null) -> Variant:
	return _data.get(realm, {}).get(key, default)


## Keeps a value (anything JSON can hold). Unchanged values do not mark the realm.
static func put(realm: String, key: String, value: Variant) -> void:
	assert(realm in REALMS, "unknown realm " + realm)
	var d: Dictionary = _data.get_or_add(realm, {})
	if d.has(key) and typeof(d[key]) == typeof(value) and d[key] == value:
		return
	d[key] = value
	_dirty[realm] = true


## Forgets everything (a new adventure starts from an untouched world).
static func clear() -> void:
	_data.clear()
	_dirty.clear()
	epoch += 1


## Writes the realms that changed since the last save. Returns how many files.
static func save(slot: String) -> int:
	if slot == "" or _dirty.is_empty():
		return 0
	DirAccess.make_dir_recursive_absolute(_dir(slot))
	var n := 0
	for realm: String in _dirty.keys():
		SaveGame.write_file("%s/%s.json" % [_dir(slot), realm], {"version": VERSION, "data": _data.get(realm, {})})
		n += 1
	_dirty.clear()
	return n


## Reads a slot's realms, replacing what is in memory.
static func load_slot(slot: String) -> void:
	clear()
	for realm: String in REALMS:
		var path := "%s/%s.json" % [_dir(slot), realm]
		var d := SaveGame.read_file(path)
		if d.is_empty():
			d = SaveGame.read_file(path + ".bak")
		if d.is_empty():
			continue
		var v := int(d.get("version", 0))
		var data: Dictionary = d.get("data", {})
		while v < VERSION:
			if MIGRATIONS.has(v):
				data = MIGRATIONS[v].call(data)
			v += 1
		_data[realm] = data


## Removes a slot's realm files (its adventure was deleted).
static func delete_slot(slot: String) -> void:
	var dir := DirAccess.open(_dir(slot))
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_dir(slot)))


static func _dir(slot: String) -> String:
	return "%s/%s.regions" % [SaveGame.save_dir, slot]
