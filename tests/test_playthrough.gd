extends SceneTree
## Integration smoke test: drives the real Main scene through a full slice run.
## Run: godot --headless --fixed-fps 60 --path . -s res://tests/test_playthrough.gd -- --capture

const Layout = preload("res://scripts/world_data.gd")

var main: Node
var failed := 0
var passed := 0


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + label)


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func _walk_to_fragment(id: String) -> bool:
	if main.state.is_collected(id):
		return true
	var f: Dictionary = main.state.fragment_by_id(id)
	# Tap the page, like a player would; then advance real _process frames.
	# Picking up another page en route stops the walk (by design), so re-tap
	# the intended page if the target was interrupted.
	main._handle_tap(f["pos"])
	var taps := 1
	for i in 1500:
		await process_frame
		if main.state.is_collected(id):
			return true
		if not main.target_active and taps < 8:
			main._handle_tap(f["pos"])
			taps += 1
	return false


func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait_frames(3)
	check(main.state.collect_count() == 0, "slice starts empty")
	check(main.fragment_nodes.size() == 9, "nine page nodes in the street")

	for f in Layout.FRAGMENTS:
		var ok: bool = await _walk_to_fragment(f["id"])
		check(ok, "walked to and collected: " + str(f["id"]))
		if not ok:
			break
	check(main.state.collect_count() == 9, "all nine pages collected by walking")
	check(main.fragment_nodes.is_empty(), "no page nodes remain after collecting")

	main.open_bench_overlay()
	check(main.overlay_open and main.overlay_kind == "bench", "bench overlay opens")
	main._on_assemble_pressed("school_bell")
	check(main.state.is_assembled("school_bell"), "school_bell assembled via UI handler")
	check(main.overlay_kind == "memory", "memory page opens after assembly")
	main._on_memory_continue_pressed("school_bell")
	check(main.overlay_kind == "bench", "continue returns to bench")
	main._on_assemble_pressed("last_ferry")
	main._on_memory_continue_pressed("last_ferry")
	main._on_assemble_pressed("chapel_lamp")
	check(main.state.all_memories_assembled(), "three memories assembled")
	main._on_memory_continue_pressed("chapel_lamp")
	check(main.overlay_kind == "truth", "truth overlay opens after third memory")
	check(main.state.truth_seen, "truth flag saved")
	main._on_truth_done_pressed()
	check(not main.overlay_open, "truth done closes overlay")

	main.open_settings_overlay()
	check(main.overlay_open and main.overlay_kind == "settings", "settings overlay opens")
	main._close_overlay()
	check(not main.overlay_open, "close overlay works")

	main._handle_tap(Layout.BENCH_RECT.get_center())
	check(main.overlay_kind == "bench", "tapping the bench opens it")

	var cap := "user://low_tide_capture_save.json"
	if FileAccess.file_exists(cap):
		var d := DirAccess.open("user://")
		if d != null:
			d.remove("low_tide_capture_save.json")
	if failed == 0:
		print("PLAYTHROUGH PASSED (%d checks)" % passed)
		quit(0)
	else:
		printerr("%d FAILED, %d passed" % [failed, passed])
		quit(1)