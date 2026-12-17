extends SceneTree
## Headless unit tests: godot --headless --path . -s res://tests/test_state.gd
## Exits 0 when every check passes, 1 otherwise.

const Layout = preload("res://scripts/world_data.gd")
const Adaptive = preload("res://scripts/adaptive_layout.gd")
const StateScript = preload("res://scripts/game_state.gd")
const TEST_SAVE := "user://low_tide_test_save.json"

var failed := 0
var passed := 0


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + label)


func _cleanup() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		var d := DirAccess.open("user://")
		if d != null:
			d.remove("low_tide_test_save.json")


func _feet_blocked(pos: Vector2, district_id: String = "waterfront") -> bool:
	var feet := Rect2(pos.x - 6.0, pos.y - 6.0, 12.0, 8.0)
	for obs in Layout.district_by_id(district_id)["obstacles"]:
		if feet.intersects(obs):
			return true
	return false


func _initialize() -> void:
	_cleanup()
	_test_data_integrity()
	_test_adaptive_layout()
	_test_progression()
	_test_save_load()
	_test_district_gate_and_hill()
	_test_chapel_vault()
	_test_v1_save_migration()
	_test_forged_and_corrupt_saves()
	_test_reset()
	_cleanup()
	if failed == 0:
		print("ALL TESTS PASSED (%d checks)" % passed)
		quit(0)
	else:
		printerr("%d FAILED, %d passed" % [failed, passed])
		quit(1)


func _inside(rect: Rect2, vp: Vector2) -> bool:
	return rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= vp.x + 0.01 and rect.end.y <= vp.y + 0.01


func _test_adaptive_layout() -> void:
	# Classic 9:16 base (desktop preview / old devices)
	var base: Dictionary = Adaptive.compute(Vector2(360, 640))
	check(base["mode"] == "column", "360x640 uses column layout")
	check((base["world_origin"] as Vector2).is_equal_approx(Vector2.ZERO), "base world at origin")
	check(base["bench"] == Rect2(8, 586, 344, 44), "base bench button rect preserved")
	check((base["overlay"] as Rect2).is_equal_approx(Rect2(18, 30, 324, 580)), "base overlay centered")
	check((base["settings"] as Rect2).size.y >= 40.0, "settings touch target >= 40 logical px")

	# Modern tall iPhone (19.5:9 -> 360 x ~782 logical with expand)
	var tall: Dictionary = Adaptive.compute(Vector2(360, 782))
	check(tall["mode"] == "column", "tall phone uses column layout")
	check(is_equal_approx((tall["world_origin"] as Vector2).y, 71.0), "tall phone centers world vertically")
	check(_inside(tall["bench"], Vector2(360, 782)), "tall phone bench button inside viewport")
	check((tall["bench"] as Rect2).size.y >= 44.0, "bench button is at least a 44px target")
	check(_inside(tall["hint"], Vector2(360, 782)), "tall phone hint inside viewport")
	check((tall["hint"] as Rect2).end.y <= (tall["bench"] as Rect2).position.y, "hint sits above bench button")
	check(_inside(tall["overlay"], Vector2(360, 782)), "tall phone overlay inside viewport")
	check(_inside(tall["top"], Vector2(360, 782)), "tall phone HUD panel inside viewport")
	check((tall["toast"] as Rect2).position.y >= (tall["area"] as Rect2).end.y, "toast sits below area label")

	# iPad portrait 4:3 (2064x2752 px -> 480x640 logical with expand)
	var ipad: Dictionary = Adaptive.compute(Vector2(480, 640))
	var ivp := Vector2(480, 640)
	check(ipad["mode"] == "rail", "iPad uses side-rail layout")
	check((ipad["world_origin"] as Vector2).is_equal_approx(Vector2.ZERO), "iPad world stays pixel-exact at left")
	check((ipad["bench"] as Rect2).position.x >= 360.0, "iPad bench button lives in the right rail")
	check(_inside(ipad["bench"], ivp), "iPad bench button inside viewport")
	check(_inside(ipad["top"], ivp), "iPad HUD panel inside viewport")
	check(_inside(ipad["area"], ivp), "iPad area label inside viewport")
	check(_inside(ipad["hint"], ivp), "iPad hint inside viewport")
	check(_inside(ipad["overlay"], ivp), "iPad overlay inside viewport")
	check(is_equal_approx((ipad["overlay"] as Rect2).position.x, 78.0), "iPad overlay centered horizontally")
	check(not (ipad["bench"] as Rect2).intersects(Rect2(0, 0, 360, 640)), "iPad rail controls never cover the world")
	check((ipad["title_text"] as String).contains("\n"), "iPad rail uses stacked title")

	# iPad 11-inch (1668x2388 -> ~447x640 logical): not wide enough for a rail,
	# so it keeps the column layout with the world centered and HUD centered.
	var ipad11: Dictionary = Adaptive.compute(Vector2(447, 640))
	check(ipad11["mode"] == "column", "11-inch iPad uses centered column layout")
	check(is_equal_approx((ipad11["world_origin"] as Vector2).x, 43.5), "11-inch iPad centers world horizontally")
	check(_inside(ipad11["bench"], Vector2(447, 640)), "11-inch iPad bench inside viewport")
	check(_inside(ipad11["top"], Vector2(447, 640)), "11-inch iPad HUD inside viewport")
	check(_inside(ipad11["overlay"], Vector2(447, 640)), "11-inch iPad overlay inside viewport")
	# A hypothetical narrow rail would still be forced to a usable width
	var rail_min: Dictionary = Adaptive.compute(Vector2(470, 640))
	check(rail_min["mode"] == "rail", "470px-wide tablet gets the rail")
	check((rail_min["top"] as Rect2).size.x >= 96.0, "rail keeps a usable minimum width")

	# Small phone fallback: never shrink below the authored 360x640 frame
	var small: Dictionary = Adaptive.compute(Vector2(300, 500))
	check((small["viewport"] as Vector2).is_equal_approx(Vector2(360, 640)), "layout never shrinks below base frame")


func _test_data_integrity() -> void:
	check(Layout.DISTRICTS.size() == 3, "three districts defined")
	check(Layout.DISTRICT_ORDER == ["waterfront", "school_hill", "chapel_vault"], "district order is waterfront -> school_hill -> chapel_vault")
	check(Layout.FRAGMENTS.size() == 27, "there are twenty-seven memory pages in chapter 1")
	check(Layout.MEMORIES.size() == 9, "there are nine memories in chapter 1")
	check(Layout.fragments_for("waterfront").size() == 9, "waterfront has nine pages")
	check(Layout.fragments_for("school_hill").size() == 9, "school hill has nine pages")
	check(Layout.fragments_for("chapel_vault").size() == 9, "chapel vault has nine pages")
	check(Layout.memories_for("waterfront").size() == 3, "waterfront has three memories")
	check(Layout.memories_for("school_hill").size() == 3, "school hill has three memories")
	check(Layout.memories_for("chapel_vault").size() == 3, "chapel vault has three memories")
	var hidden_count := 0
	for fh in Layout.fragments_for("chapel_vault"):
		if bool(fh.get("hidden", false)):
			hidden_count += 1
	check(hidden_count == 3, "chapel vault has three lantern-hidden pages")
	check(Layout.lantern_radius("chapel_vault") > 14.0, "lantern radius wider than pickup distance")
	check(Layout.lantern_radius("waterfront") == 0.0, "waterfront has no lantern gating")
	check(Layout.lantern_radius("school_hill") == 0.0, "school hill has no lantern gating")
	var seen := {}
	var seen_by_district := {}
	for f in Layout.FRAGMENTS:
		var id: String = f["id"]
		var did: String = str(f.get("district", "waterfront"))
		check(not seen.has(id), "fragment id unique: " + id)
		seen[id] = true
		seen_by_district[did] = int(seen_by_district.get(did, 0)) + 1
		check(str(f["title"]) != "", "fragment has title: " + id)
		check(str(f["clue"]) != "", "fragment has clue: " + id)
		check(str(f["area"]) != "", "fragment has area: " + id)
		check(Layout.DISTRICTS.has(did), "fragment belongs to a real district: " + id)
		var pos: Vector2 = f["pos"]
		var wr: Rect2 = Layout.district_by_id(did)["walk_rect"]
		check(wr.has_point(pos), "fragment inside its district walk rect: " + id)
		check(not _feet_blocked(pos, did), "fragment not blocked by building: " + id)
		var bench: Rect2 = Layout.district_by_id(did)["bench_rect"]
		check(not bench.has_point(pos), "fragment not inside bench hit area: " + id)
	check(seen_by_district.get("waterfront", 0) == 9, "nine waterfront fragments")
	check(seen_by_district.get("school_hill", 0) == 9, "nine school hill fragments")
	check(seen_by_district.get("chapel_vault", 0) == 9, "nine chapel vault fragments")
	var used := {}
	for m in Layout.MEMORIES:
		var mid: String = m["id"]
		var md: String = str(m.get("district", "waterfront"))
		check(str(m["title"]) != "", "memory title: " + mid)
		check(str(m["text"]).length() > 120, "memory text substantial: " + mid)
		check(m["fragments"].size() == 3, "memory uses three pages: " + mid)
		for fid in m["fragments"]:
			check(seen.has(fid), "memory references real fragment %s -> %s" % [mid, fid])
			check(not used.has(fid), "fragment used by exactly one memory: " + fid)
			used[fid] = true
			check(str(Layout.FRAGMENTS[0].get("district", "waterfront")) != "", "fragment has defaultable district")
			for f2 in Layout.FRAGMENTS:
				if f2["id"] == fid:
					check(str(f2.get("district", "waterfront")) == md, "memory and page share district: %s -> %s" % [mid, fid])
	check(used.size() == Layout.FRAGMENTS.size(), "every fragment belongs to a memory")
	for did in Layout.DISTRICT_ORDER:
		var d: Dictionary = Layout.district_by_id(did)
		check(str(d["name"]) != "", "district has display name: " + did)
		check(str(d["background"]) != "", "district has background: " + did)
		check(ResourceLoader.exists(str(d["background"])), "district background exists: " + did)
		var wr2: Rect2 = d["walk_rect"]
		var start_pos: Vector2 = d["player_start"]
		check(wr2.has_point(start_pos), "player starts inside walk rect: " + did)
		check(not _feet_blocked(start_pos, did), "player start not blocked: " + did)
		check(wr2.has_point(Vector2(180, wr2.end.y - 40)), "bench front is reachable: " + did)
		check(not _feet_blocked(Vector2(180, wr2.end.y - 40), did), "bench front not blocked: " + did)
		var b: Rect2 = d["bench_rect"]
		check(Rect2(0, 0, 360, 640).encloses(b), "bench rect inside scene: " + did)
		var gates: Array = Layout.gates_for(did)
		check(not gates.is_empty(), "district has at least one gate: " + did)
		for gate in gates:
			var gr: Rect2 = gate["rect"]
			check(Rect2(0, 0, 360, 640).intersects(gr), "gate rect inside scene: " + did)
			check(Layout.DISTRICTS.has(str(gate["target"])), "gate target exists: " + did)
			check(str(gate["target"]) != did, "gate does not self-loop: " + did)
			check(str(gate.get("label", "")) != "", "gate has a world label: " + did)
		for fh in Layout.fragments_for(did):
			if bool(fh.get("hidden", false)):
				check(Layout.lantern_radius(did) > 0.0, "hidden fragment only in lantern district: " + str(fh["id"]))
		var truth: Dictionary = Layout.truth_for(did)
		check(str(truth["title"]) != "", "truth has title: " + did)
		check(str(truth["body"]).length() > 250, "truth body substantial: " + did)
	check(not Layout.truth_for("waterfront")["title"] == Layout.truth_for("school_hill")["title"], "each district has its own truth")
	check(not Layout.truth_for("school_hill")["title"] == Layout.truth_for("chapel_vault")["title"], "vault truth differs from hill truth")
	check(not Layout.truth_for("waterfront")["title"] == Layout.truth_for("chapel_vault")["title"], "vault truth differs from waterfront truth")
	check(str(Layout.gate_for("waterfront")["requires"]) == "school_bell", "school hill opens after assembling the school bell")
	check(str(Layout.gate_for("waterfront")["target"]) == "school_hill", "waterfront gate leads to school hill")
	check(str(Layout.gate_for("school_hill")["target"]) == "waterfront", "hill steps return to waterfront")
	check(str(Layout.gate_for("school_hill")["requires"]) == "", "return gate is always open")
	var hill_gates: Array = Layout.gates_for("school_hill")
	check(hill_gates.size() == 2, "school hill has two gates")
	check(str(hill_gates[1]["target"]) == "chapel_vault", "schoolhouse door leads to chapel vault")
	check(str(hill_gates[1].get("requires_district", "")) == "school_hill", "vault gate requires the whole hill")
	check(str(Layout.gate_for("chapel_vault")["target"]) == "school_hill", "vault stairs return to school hill")


func _test_progression() -> void:
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	check(s.collect("nope") == false, "unknown fragment cannot be collected")
	check(s.collect("ticket") == true, "collect ticket")
	check(s.collect("ticket") == false, "ticket cannot be collected twice")
	check(s.collect_count() == 1, "collect count is one")
	check(s.memory_progress("last_ferry") == 1, "last_ferry progress 1")
	check(s.missing_fragments("last_ferry").size() == 2, "last_ferry missing two")
	check(s.can_assemble("last_ferry") == false, "cannot assemble with one page")
	check(s.assemble("last_ferry") == false, "assemble rejects incomplete memory")
	check(s.collect("tide_log") == true, "collect tide_log")
	check(s.collect("ferry_note") == true, "collect ferry_note")
	check(s.can_assemble("last_ferry") == true, "can assemble with three pages")
	check(s.assemble("last_ferry") == true, "assemble last_ferry")
	check(s.is_assembled("last_ferry") == true, "last_ferry recorded assembled")
	check(s.assemble("last_ferry") == false, "cannot assemble twice")
	check(s.can_assemble("last_ferry") == false, "assembled memory no longer assemblable")
	check(s.assembled_count() == 1, "one memory assembled")
	check(s.all_memories_assembled() == false, "not all memories yet")
	for id in ["bell_rope", "chalk_hand", "bell_note", "lamp_key", "hymn_sheet", "vigil_note"]:
		check(s.collect(id) == true, "collect " + id)
	check(s.collect_count() == 9, "all nine collected")
	check(s.can_assemble("school_bell") == true, "school_bell ready")
	check(s.can_assemble("chapel_lamp") == true, "chapel_lamp ready")
	check(s.assemble("school_bell") == true, "assemble school_bell")
	check(s.all_memories_assembled() == false, "two of three not complete")
	check(s.assemble("chapel_lamp") == true, "assemble chapel_lamp")
	check(s.assembled_count() == 3, "three memories assembled")
	check(s.all_memories_assembled() == true, "all waterfront memories assembled")
	check(s.total_fragments() == 27, "chapter total is twenty-seven pages")
	check(s.total_memories() == 9, "chapter total is nine memories")
	check(s.district_collect_count("waterfront") == 9, "waterfront pages 9")
	check(s.district_assembled_count("waterfront") == 3, "waterfront memories 3")
	check(s.district_collect_count("school_hill") == 0, "hill pages untouched")
	check(s.gate_unlocked("school_hill") == true, "school_bell unlocks school hill")
	s.set_setting("unknown", true)
	check(not s.settings.has("unknown"), "unknown setting ignored")
	check(s.settings.has("sound") and s.settings["sound"] == true, "default sound on")


func _test_district_gate_and_hill() -> void:
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	check(s.district == "waterfront", "new game starts on the waterfront")
	check(s.gate_unlocked("school_hill") == false, "school hill locked before school bell")
	check(s.enter_district("school_hill") == false, "cannot enter locked school hill")
	check(s.district == "waterfront", "district unchanged after locked attempt")
	check(s.enter_district("nowhere") == false, "unknown district rejected")
	for id in ["bell_rope", "chalk_hand", "bell_note"]:
		s.collect(id)
	check(s.assemble("school_bell") == true, "assemble school_bell")
	check(s.gate_unlocked("school_hill") == true, "school bell unlocks the hill gate")
	check(s.enter_district("school_hill") == true, "enter school hill")
	check(s.district == "school_hill", "district is school_hill")
	check(s.all_memories_assembled() == false, "hill memories not assembled yet")
	check(s.district_total_fragments("school_hill") == 9, "hill has nine pages")
	check(s.district_total_memories("school_hill") == 3, "hill has three memories")
	for f in Layout.fragments_for("school_hill"):
		check(s.collect(f["id"]) == true, "collect hill page " + str(f["id"]))
	check(s.district_collect_count("school_hill") == 9, "all nine hill pages collected")
	check(s.collect_count() == 12, "global collected count spans districts")
	for m in Layout.memories_for("school_hill"):
		check(s.assemble(m["id"]) == true, "assemble hill memory " + str(m["id"]))
	check(s.all_memories_assembled() == true, "all hill memories assembled")
	check(s.district_all_assembled("waterfront") == false, "hill completion does not mark waterfront complete")
	check(s.is_truth_seen() == false, "hill truth not seen yet")
	s.mark_truth_seen()
	check(s.is_truth_seen("school_hill") == true, "hill truth marked")
	check(s.truth_seen == false, "waterfront truth flag untouched by hill truth")
	check(s.enter_district("waterfront") == true, "return to waterfront")
	check(s.district == "waterfront", "back on waterfront")
	check(s.is_truth_seen() == false, "waterfront truth separate from hill truth")
	check(s.enter_district("school_hill") == true, "re-enter hill")
	_cleanup()


func _test_chapel_vault() -> void:
	_cleanup()
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	for id in ["bell_rope", "chalk_hand", "bell_note"]:
		s.collect(id)
	s.assemble("school_bell")
	check(s.enter_district("school_hill") == true, "chapel test enters school hill")
	for f in Layout.fragments_for("school_hill"):
		s.collect(f["id"])
	check(s.assemble("the_roll_call") == true, "assemble roll call")
	check(s.assemble("the_evacuation") == true, "assemble evacuation")
	check(s.gate_unlocked("chapel_vault") == false, "vault locked until all hill memories are assembled")
	var vault_gate: Dictionary = Layout.gates_for("school_hill")[1]
	check(s.gate_allows(vault_gate) == false, "vault gate not allowed yet")
	check(s.enter_district("chapel_vault") == false, "cannot enter vault early")
	check(s.assemble("bell_ringers_name") == true, "assemble bell ringer's name")
	check(s.gate_unlocked("chapel_vault") == true, "vault unlocks after hill completion")
	check(s.gate_allows(vault_gate) == true, "vault gate allowed")
	check(s.enter_district("chapel_vault") == true, "enter chapel vault")
	check(s.district == "chapel_vault", "district is chapel_vault")
	check(s.district_total_fragments("chapel_vault") == 9, "vault has nine pages")
	check(s.district_total_memories("chapel_vault") == 3, "vault has three memories")
	for f in Layout.fragments_for("chapel_vault"):
		check(s.collect(f["id"]) == true, "collect vault page " + str(f["id"]))
	check(s.district_collect_count("chapel_vault") == 9, "all nine vault pages collected")
	check(s.collect_count() == 21, "collected span hill and vault")
	for m in Layout.memories_for("chapel_vault"):
		check(s.assemble(m["id"]) == true, "assemble vault memory " + str(m["id"]))
	check(s.all_memories_assembled() == true, "all vault memories assembled")
	check(s.is_truth_seen("chapel_vault") == false, "vault truth not seen yet")
	s.mark_truth_seen()
	check(s.is_truth_seen("chapel_vault") == true, "vault truth marked")
	check(s.is_truth_seen("school_hill") == false, "hill truth untouched by vault truth")
	check(s.is_truth_seen("waterfront") == false, "waterfront truth untouched by vault truth")
	check(s.save() == true, "save v3 with vault state")
	var s2 = StateScript.new()
	s2.save_path = TEST_SAVE
	check(s2.load_save() == true, "load v3 vault save")
	check(s2.district == "chapel_vault", "loaded district is chapel_vault")
	check(s2.chapel_truth_seen == true, "loaded vault truth flag")
	check(s2.hill_truth_seen == false, "loaded hill truth stays false")
	check(s2.collect_count() == 21, "loaded full page set")
	check(s2.assembled_count() == 7, "loaded seven assembled memories")
	check(s2.enter_district("school_hill") == true, "return from vault to school hill")
	check(s2.enter_district("waterfront") == true, "return from hill to waterfront")
	check(s2.district == "waterfront", "full loop back to waterfront")
	_cleanup()


func _test_save_load() -> void:
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	s.collect("ticket")
	s.collect("tide_log")
	s.collect("ferry_note")
	s.assemble("last_ferry")
	for id in ["bell_rope", "chalk_hand", "bell_note"]:
		s.collect(id)
	s.assemble("school_bell")
	s.truth_seen = true
	check(s.enter_district("school_hill") == true, "test enters hill before saving")
	s.collect("attendance_ledger")
	s.hill_truth_seen = true
	s.set_setting("sound", false)
	s.set_setting("reduce_motion", true)
	check(s.save() == true, "save writes file")
	var s2 = StateScript.new()
	s2.save_path = TEST_SAVE
	check(s2.load_save() == true, "load reads file")
	check(s2.collect_count() == 7, "loaded collected count")
	check(s2.is_collected("ticket") == true, "loaded ticket")
	check(s2.is_collected("attendance_ledger") == true, "loaded hill page")
	check(s2.assembled_count() == 2, "loaded assembled count")
	check(s2.is_assembled("last_ferry") == true, "loaded assembled memory")
	check(s2.is_assembled("school_bell") == true, "loaded school_bell")
	check(s2.truth_seen == true, "loaded truth flag")
	check(s2.hill_truth_seen == true, "loaded hill truth flag")
	check(s2.district == "school_hill", "loaded current district")
	check(s2.settings["sound"] == false, "loaded sound setting")
	check(s2.settings["reduce_motion"] == true, "loaded motion setting")
	_cleanup()


func _test_v1_save_migration() -> void:
	# A save written by the 1.0 slice has no "district"/"hill_truth_seen" keys.
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"version": 1,
		"collected": ["ticket", "tide_log", "ferry_note", "bell_rope", "chalk_hand", "bell_note"],
		"assembled": ["last_ferry", "school_bell"],
		"truth_seen": false,
		"settings": {"sound": true, "reduce_motion": true},
	}))
	f.close()
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	check(s.load_save() == true, "v1 save loads")
	check(s.district == "waterfront", "v1 save opens on the waterfront")
	check(s.collect_count() == 6, "v1 save keeps pages")
	check(s.assembled_count() == 2, "v1 save keeps memories")
	check(s.is_assembled("school_bell") == true, "v1 save school_bell kept")
	check(s.hill_truth_seen == false, "v1 save defaults hill truth unseen")
	check(s.chapel_truth_seen == false, "v1 save defaults vault truth unseen")
	check(s.gate_unlocked("school_hill") == true, "v1 save with school bell can enter hill")
	check(s.gate_unlocked("chapel_vault") == false, "v1 save cannot enter vault without hill")
	check(s.settings["reduce_motion"] == true, "v1 save settings kept")
	var reparse: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(reparse.get("version", 0)) == 1, "fixture is still v1 on disk")
	s.save()
	reparse = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(reparse.get("version", 0)) == 3, "re-saved as v3")
	check(str(reparse.get("district", "")) == "waterfront", "v3 stores district")
	check(reparse.has("chapel_truth_seen"), "v3 stores vault truth flag")

	# A hand-edited save cannot start in school hill without the school bell memory.
	var f2 := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f2.store_string(JSON.stringify({
		"version": 2,
		"district": "school_hill",
		"collected": [],
		"assembled": [],
		"truth_seen": false,
		"hill_truth_seen": true,
		"settings": {"sound": true, "reduce_motion": false},
	}))
	f2.close()
	var s2 = StateScript.new()
	s2.save_path = TEST_SAVE
	check(s2.load_save() == true, "tampered district save loads")
	check(s2.district == "waterfront", "locked district falls back to waterfront")
	check(s2.hill_truth_seen == true, "saved hill truth flag still read")
	_cleanup()


func _test_forged_and_corrupt_saves() -> void:
	# A forged save cannot claim a memory without its three pages.
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"version": 1,
		"collected": ["ticket"],
		"assembled": ["last_ferry"],
		"truth_seen": true,
		"settings": {"sound": false, "reduce_motion": false},
	}))
	f.close()
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	check(s.load_save() == true, "forged save parses")
	check(s.collect_count() == 1, "forged save keeps valid pages only")
	check(s.assembled_count() == 0, "forged memory is rejected without pages")
	check(s.is_assembled("last_ferry") == false, "forged memory flag rejected")

	var f2 := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f2.store_string("{not valid json")
	f2.close()
	var s2 = StateScript.new()
	s2.save_path = TEST_SAVE
	check(s2.load_save() == false, "corrupt save returns false")
	check(s2.collect_count() == 0, "corrupt save leaves empty state")
	_cleanup()


func _test_reset() -> void:
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	s.collect("ticket")
	s.set_setting("sound", false)
	for id in ["bell_rope", "chalk_hand", "bell_note"]:
		s.collect(id)
	s.assemble("school_bell")
	s.enter_district("school_hill")
	s.hill_truth_seen = true
	s.chapel_truth_seen = true
	s.reset()
	check(s.collect_count() == 0, "reset clears collected")
	check(s.assembled_count() == 0, "reset clears assembled")
	check(s.truth_seen == false, "reset clears truth flag")
	check(s.hill_truth_seen == false, "reset clears hill truth flag")
	check(s.chapel_truth_seen == false, "reset clears vault truth flag")
	check(s.district == "waterfront", "reset returns to waterfront")
	check(s.settings["sound"] == true, "reset restores sound")
	check(s.settings["reduce_motion"] == false, "reset restores motion")
	_cleanup()