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


func _feet_blocked(pos: Vector2) -> bool:
	var feet := Rect2(pos.x - 6.0, pos.y - 6.0, 12.0, 8.0)
	for obs in Layout.OBSTACLES:
		if feet.intersects(obs):
			return true
	return false


func _initialize() -> void:
	_cleanup()
	_test_data_integrity()
	_test_adaptive_layout()
	_test_progression()
	_test_save_load()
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
	check(Layout.FRAGMENTS.size() == 9, "there are nine memory pages")
	check(Layout.MEMORIES.size() == 3, "there are three memories")
	var seen := {}
	for f in Layout.FRAGMENTS:
		var id: String = f["id"]
		check(not seen.has(id), "fragment id unique: " + id)
		seen[id] = true
		check(str(f["title"]) != "", "fragment has title: " + id)
		check(str(f["clue"]) != "", "fragment has clue: " + id)
		check(str(f["area"]) != "", "fragment has area: " + id)
		var pos: Vector2 = f["pos"]
		check(Layout.WALK_RECT.has_point(pos), "fragment inside walk rect: " + id)
		check(not _feet_blocked(pos), "fragment not blocked by building: " + id)
	var used := {}
	for m in Layout.MEMORIES:
		var mid: String = m["id"]
		check(str(m["title"]) != "", "memory title: " + mid)
		check(str(m["text"]).length() > 120, "memory text substantial: " + mid)
		check(m["fragments"].size() == 3, "memory uses three pages: " + mid)
		for fid in m["fragments"]:
			check(seen.has(fid), "memory references real fragment %s -> %s" % [mid, fid])
			check(not used.has(fid), "fragment used by exactly one memory: " + fid)
			used[fid] = true
	check(used.size() == Layout.FRAGMENTS.size(), "every fragment belongs to a memory")
	check(str(Layout.TRUTH["title"]) != "", "truth has title")
	check(str(Layout.TRUTH["body"]).length() > 250, "truth body substantial")
	check(Layout.WALK_RECT.has_point(Layout.PLAYER_START), "player starts inside walk rect")
	check(not _feet_blocked(Layout.PLAYER_START), "player start not blocked")
	check(not _feet_blocked(Vector2(180, 540)), "bench front is reachable")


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
	check(s.all_memories_assembled() == true, "all memories assembled")
	s.set_setting("unknown", true)
	check(not s.settings.has("unknown"), "unknown setting ignored")
	check(s.settings.has("sound") and s.settings["sound"] == true, "default sound on")


func _test_save_load() -> void:
	var s = StateScript.new()
	s.save_path = TEST_SAVE
	s.collect("ticket")
	s.collect("tide_log")
	s.collect("ferry_note")
	s.assemble("last_ferry")
	s.truth_seen = true
	s.set_setting("sound", false)
	s.set_setting("reduce_motion", true)
	check(s.save() == true, "save writes file")
	var s2 = StateScript.new()
	s2.save_path = TEST_SAVE
	check(s2.load_save() == true, "load reads file")
	check(s2.collect_count() == 3, "loaded collected count")
	check(s2.is_collected("ticket") == true, "loaded ticket")
	check(s2.assembled_count() == 1, "loaded assembled count")
	check(s2.is_assembled("last_ferry") == true, "loaded assembled memory")
	check(s2.truth_seen == true, "loaded truth flag")
	check(s2.settings["sound"] == false, "loaded sound setting")
	check(s2.settings["reduce_motion"] == true, "loaded motion setting")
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
	s.reset()
	check(s.collect_count() == 0, "reset clears collected")
	check(s.assembled_count() == 0, "reset clears assembled")
	check(s.truth_seen == false, "reset clears truth flag")
	check(s.settings["sound"] == true, "reset restores sound")
	check(s.settings["reduce_motion"] == false, "reset restores motion")
	_cleanup()