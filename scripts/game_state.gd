extends RefCounted
## Rules + save state for "Hidden Ones: Low Tide".
## Pure data/logic so it can be unit-tested headlessly on CI.
## Chapter 1 (M2): two districts ("waterfront", "school_hill") with a gated
## transition and a v1 -> v2 save migration (old slice saves open at the waterfront).

const Layout = preload("res://scripts/world_data.gd")
const DEFAULT_SAVE_PATH := "user://low_tide_save.json"
const SAVE_VERSION := 3

var save_path := DEFAULT_SAVE_PATH
var collected: Dictionary = {}
var assembled: Dictionary = {}
var truth_seen := false
var hill_truth_seen := false
var chapel_truth_seen := false
var district := "waterfront"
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


func district_fragments(d: String = "") -> Array:
	return Layout.fragments_for(district if d == "" else d)


func district_memories(d: String = "") -> Array:
	return Layout.memories_for(district if d == "" else d)


func district_total_fragments(d: String) -> int:
	return Layout.fragments_for(d).size()


func district_collect_count(d: String) -> int:
	var n := 0
	for f in Layout.fragments_for(d):
		if collected.has(f["id"]):
			n += 1
	return n


func district_total_memories(d: String) -> int:
	return Layout.memories_for(d).size()


func district_assembled_count(d: String) -> int:
	var n := 0
	for m in Layout.memories_for(d):
		if assembled.has(m["id"]):
			n += 1
	return n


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
	return district_assembled_count(district) == district_total_memories(district)


func district_all_assembled(d: String) -> bool:
	return district_assembled_count(d) == district_total_memories(d)


# ---------------------------------------------------------------- districts

func gate_allows(gate: Dictionary) -> bool:
	var rd: String = str(gate.get("requires_district", ""))
	if rd != "" and not district_all_assembled(rd):
		return false
	var req: String = str(gate.get("requires", ""))
	if req != "" and not is_assembled(req):
		return false
	return true


func gate_unlocked(target: String) -> bool:
	# Check the earliest gate (in chapter order) that leads into `target`, so a
	# return gate from a later district cannot make an earlier gated entry look open.
	if target == "waterfront":
		return true
	for did in Layout.DISTRICT_ORDER:
		for g in Layout.gates_for(did):
			if str(g.get("target", "")) == target:
				return gate_allows(g)
	return false


func enter_district(target: String) -> bool:
	if not Layout.DISTRICTS.has(target):
		return false
	if not gate_unlocked(target):
		return false
	district = target
	return true


func is_truth_seen(d: String = "") -> bool:
	var dd: String = district if d == "" else d
	if dd == "school_hill":
		return hill_truth_seen
	if dd == "chapel_vault":
		return chapel_truth_seen
	return truth_seen


func mark_truth_seen(d: String = "") -> void:
	var dd: String = district if d == "" else d
	if dd == "school_hill":
		hill_truth_seen = true
	elif dd == "chapel_vault":
		chapel_truth_seen = true
	else:
		truth_seen = true


func set_setting(key: String, value: Variant) -> void:
	if settings.has(key):
		settings[key] = value


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"district": district,
		"collected": collected.keys(),
		"assembled": assembled.keys(),
		"truth_seen": truth_seen,
		"hill_truth_seen": hill_truth_seen,
		"chapel_truth_seen": chapel_truth_seen,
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
	hill_truth_seen = bool(data.get("hill_truth_seen", false))
	chapel_truth_seen = bool(data.get("chapel_truth_seen", false))
	# v1 saves (the 1.0 slice) have no "district" key -> open at the waterfront.
	var saved_district := str(data.get("district", "waterfront"))
	district = "waterfront"
	if Layout.DISTRICTS.has(saved_district) and gate_unlocked(saved_district):
		district = saved_district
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
	hill_truth_seen = false
	chapel_truth_seen = false
	district = "waterfront"
	settings = {"sound": true, "reduce_motion": false}
	save()