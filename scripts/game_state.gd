extends RefCounted
## Rules + save state for "Hidden Ones: Low Tide".
## Pure data/logic so it can be unit-tested headlessly on CI.

const Layout = preload("res://scripts/world_data.gd")
const DEFAULT_SAVE_PATH := "user://low_tide_save.json"

var save_path := DEFAULT_SAVE_PATH
var collected: Dictionary = {}
var assembled: Dictionary = {}
var truth_seen := false
var settings := {"sound": true, "reduce_motion": false}


func fragment_by_id(id: String) -> Dictionary:
	for f in Layout.FRAGMENTS:
		if f["id"] == id:
			return f
	return {}


func memory_by_id(id: String) -> Dictionary:
	for m in Layout.MEMORIES:
		if m["id"] == id:
			return m
	return {}


func fragment_ids() -> Array:
	var out: Array = []
	for f in Layout.FRAGMENTS:
		out.append(f["id"])
	return out


func is_collected(id: String) -> bool:
	return collected.has(id)


func collect(id: String) -> bool:
	if fragment_by_id(id).is_empty():
		return false
	if collected.has(id):
		return false
	collected[id] = true
	return true


func collect_count() -> int:
	return collected.size()


func total_fragments() -> int:
	return Layout.FRAGMENTS.size()


func memory_progress(memory_id: String) -> int:
	var m := memory_by_id(memory_id)
	if m.is_empty():
		return 0
	var n := 0
	for fid in m["fragments"]:
		if collected.has(fid):
			n += 1
	return n


func missing_fragments(memory_id: String) -> Array:
	var out: Array = []
	var m := memory_by_id(memory_id)
	if m.is_empty():
		return out
	for fid in m["fragments"]:
		if not collected.has(fid):
			out.append(fid)
	return out


func is_assembled(memory_id: String) -> bool:
	return assembled.has(memory_id)


func can_assemble(memory_id: String) -> bool:
	var m := memory_by_id(memory_id)
	if m.is_empty():
		return false
	if assembled.has(memory_id):
		return false
	return memory_progress(memory_id) == m["fragments"].size()


func assemble(memory_id: String) -> bool:
	if not can_assemble(memory_id):
		return false
	assembled[memory_id] = true
	return true


func assembled_count() -> int:
	return assembled.size()


func total_memories() -> int:
	return Layout.MEMORIES.size()


func all_memories_assembled() -> bool:
	return assembled_count() == total_memories()


func set_setting(key: String, value: Variant) -> void:
	if settings.has(key):
		settings[key] = value


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"collected": collected.keys(),
		"assembled": assembled.keys(),
		"truth_seen": truth_seen,
		"settings": settings.duplicate(),
	}


func save() -> bool:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	f.close()
	return true


func load_save() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	collected = {}
	for fid in data.get("collected", []):
		if not fragment_by_id(str(fid)).is_empty():
			collected[str(fid)] = true
	assembled = {}
	for mid in data.get("assembled", []):
		if not memory_by_id(str(mid)).is_empty():
			# Never trust a hand-edited save: a memory needs all of its pages.
			if memory_progress(str(mid)) == memory_by_id(str(mid))["fragments"].size():
				assembled[str(mid)] = true
	truth_seen = bool(data.get("truth_seen", false))
	var saved_settings: Variant = data.get("settings", {})
	if typeof(saved_settings) == TYPE_DICTIONARY:
		for k in ["sound", "reduce_motion"]:
			if saved_settings.has(k):
				settings[k] = bool(saved_settings[k])
	return true


func reset() -> void:
	collected = {}
	assembled = {}
	truth_seen = false
	settings = {"sound": true, "reduce_motion": false}
	save()