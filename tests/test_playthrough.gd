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
	var origin: Vector2 = main.layout_info.get("world_origin", Vector2.ZERO)
	# Tap the page, like a player would; then advance real _process frames.
	# Picking up another page en route stops the walk (by design), so re-tap
	# the intended page if the target was interrupted.
	main._handle_tap(origin + f["pos"])
	var taps := 1
	for i in 1500:
		await process_frame
		if main.state.is_collected(id):
			return true
		if not main.target_active and taps < 8:
			main._handle_tap(origin + f["pos"])
			taps += 1
	return false


func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait_frames(3)
	check(main.state.collect_count() == 0, "slice starts empty")
	check(main.fragment_nodes.size() == 9, "nine page nodes in the street")
	check(main.layout_info.get("mode", "") in ["column", "rail"], "adaptive layout resolved")
	check(main.ui_root.size.x >= 360.0 and main.ui_root.size.y >= 640.0, "UI root covers logical viewport")
	check(main.world_root.position.is_equal_approx(main.layout_info["world_origin"]), "world offset matches layout")
	check(main.state.district == "waterfront", "playthrough starts on waterfront")

	# Gate is locked before The School Bell is assembled.
	var gate_w: Dictionary = Layout.gate_for("waterfront")
	main._handle_tap(main.layout_info["world_origin"] + (gate_w["rect"] as Rect2).get_center())
	check(main.state.district == "waterfront", "locked school gate keeps player on waterfront")

	for f in Layout.fragments_for("waterfront"):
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
	check(main.state.gate_unlocked("school_hill"), "school gate unlocked after school_bell")

	# Enter School Hill through the school door gate.
	main._handle_tap(main.layout_info["world_origin"] + (gate_w["rect"] as Rect2).get_center())
	check(main.state.district == "school_hill", "tapping the school gate enters School Hill")
	check(main.fragment_nodes.size() == 9, "nine page nodes on School Hill")
	check(main.pages_label.text == "PAGES 0 / 9", "hill HUD pages reset to district")
	check(main.memories_label.text == "MEMORIES 0 / 3", "hill HUD memories reset to district")
	check(main.bg.texture.resource_path.ends_with("background_school_hill.png"), "hill background swapped in")
	check(not main.tide_rect.visible, "tide shader hidden on School Hill")
	check(main.area_label.text == "SCHOOLHOUSE YARD", "hill area label shown")

	# The schoolhouse door to the Chapel Vault is locked until all hill memories are done.
	var gate_v: Dictionary = Layout.gates_for("school_hill")[1]
	main._handle_tap(main.layout_info["world_origin"] + (gate_v["rect"] as Rect2).get_center())
	check(main.state.district == "school_hill", "vault door locked before hill completion")

	for f in Layout.fragments_for("school_hill"):
		var ok2: bool = await _walk_to_fragment(f["id"])
		check(ok2, "walked to and collected on hill: " + str(f["id"]))
		if not ok2:
			break
	check(main.state.district_collect_count("school_hill") == 9, "all nine hill pages collected by walking")
	check(main.fragment_nodes.is_empty(), "no hill page nodes remain")
	check(main.state.collect_count() == 18, "eighteen pages collected overall")

	main.open_bench_overlay()
	check(main.overlay_kind == "bench", "hill bench overlay opens")
	main._on_assemble_pressed("the_roll_call")
	check(main.state.is_assembled("the_roll_call"), "hill memory assembled via UI handler")
	main._on_memory_continue_pressed("the_roll_call")
	check(main.overlay_kind == "bench", "hill continue returns to bench")
	main._on_assemble_pressed("the_evacuation")
	main._on_memory_continue_pressed("the_evacuation")
	main._on_assemble_pressed("bell_ringers_name")
	check(main.state.all_memories_assembled(), "three hill memories assembled")
	main._on_memory_continue_pressed("bell_ringers_name")
	check(main.overlay_kind == "truth", "hill truth overlay opens")
	check(main.state.is_truth_seen("school_hill"), "hill truth flag saved")
	check(main.state.is_truth_seen("waterfront"), "waterfront truth flag preserved")
	main._on_truth_done_pressed()
	check(not main.overlay_open, "hill truth done closes overlay")

	# Enter the Chapel Vault through the schoolhouse door once the hill is complete.
	main._handle_tap(main.layout_info["world_origin"] + (gate_v["rect"] as Rect2).get_center())
	check(main.state.district == "chapel_vault", "vault door enters Chapel Vault after hill completion")
	check(main.fragment_nodes.size() == 9, "nine page nodes in the Chapel Vault")
	check(main.pages_label.text == "PAGES 0 / 9", "vault HUD pages reset to district")
	check(main.memories_label.text == "MEMORIES 0 / 3", "vault HUD memories reset to district")
	check(main.bg.texture.resource_path.ends_with("background_chapel_vault.png"), "vault background swapped in")
	check(main.area_label.text == "THE UNDERCROFT", "vault area label shown")
	check(main.lantern_glow.visible, "lantern glow shown in the vault")
	check(not main.tide_rect.visible, "tide shader hidden in the vault")
	check(not main.fragment_nodes["window_name"].visible, "lantern-hidden page starts invisible")
	check(not main.fragment_nodes["window_waterline"].visible, "centre hidden page starts invisible")
	check(not main.fragment_nodes["window_boat"].visible, "right hidden page starts invisible")
	main._handle_tap(main.layout_info["world_origin"] + Vector2(76, 278))
	main.target_active = false
	check(not main.state.is_collected("window_name"), "hidden page is not collected from across the vault")
	check(not main.fragment_nodes["window_name"].visible, "walking target does not reveal a distant page")
	main.player.position = Vector2(76, 320)
	main._update_lantern()
	check(main.fragment_nodes["window_name"].visible, "hidden page appears within lantern radius")
	check(not main.fragment_nodes["window_boat"].visible, "distant hidden page stays dark")

	for f in Layout.fragments_for("chapel_vault"):
		if bool(f.get("hidden", false)):
			main.player.position = (f["pos"] as Vector2) + Vector2(0, 46)
			main.target_active = false
			main._update_lantern()
			check(main.fragment_nodes[f["id"]].visible, "lantern reveals " + str(f["id"]))
		var ok3: bool = await _walk_to_fragment(f["id"])
		check(ok3, "walked to and collected in vault: " + str(f["id"]))
		if not ok3:
			break
	check(main.state.district_collect_count("chapel_vault") == 9, "all nine vault pages collected by walking")
	check(main.fragment_nodes.is_empty(), "no vault page nodes remain")
	check(main.state.collect_count() == 27, "twenty-seven pages collected overall")

	main.open_bench_overlay()
	check(main.overlay_kind == "bench", "vault bench overlay opens")
	main._on_assemble_pressed("chapel_vigil")
	check(main.state.is_assembled("chapel_vigil"), "vault memory assembled via UI handler")
	main._on_memory_continue_pressed("chapel_vigil")
	check(main.overlay_kind == "bench", "vault continue returns to bench")
	main._on_assemble_pressed("water_below")
	main._on_memory_continue_pressed("water_below")
	main._on_assemble_pressed("door_from_below")
	check(main.state.all_memories_assembled(), "three vault memories assembled")
	main._on_memory_continue_pressed("door_from_below")
	check(main.overlay_kind == "truth", "vault truth overlay opens")
	check(main.state.is_truth_seen("chapel_vault"), "vault truth flag saved")
	check(main.state.is_truth_seen("school_hill"), "hill truth flag preserved")
	main._on_truth_done_pressed()
	check(not main.overlay_open, "vault truth done closes overlay")

	# Walk back up to School Hill, then down to the waterfront.
	var vault_back: Dictionary = Layout.gate_for("chapel_vault")
	main._handle_tap(main.layout_info["world_origin"] + (vault_back["rect"] as Rect2).get_center())
	check(main.state.district == "school_hill", "vault stairs return to School Hill")
	check(main.pages_label.text == "PAGES 9 / 9", "hill HUD restored")
	var gate_h: Dictionary = Layout.gate_for("school_hill")
	main._handle_tap(main.layout_info["world_origin"] + (gate_h["rect"] as Rect2).get_center())
	check(main.state.district == "waterfront", "hill steps gate returns to waterfront")
	check(main.fragment_nodes.is_empty(), "collected waterfront pages do not respawn")
	check(main.pages_label.text == "PAGES 9 / 9", "waterfront HUD restored")
	check(main.bg.texture.resource_path.ends_with("background.png"), "waterfront background restored")
	check(main.tide_rect.visible, "tide shader visible again on waterfront")
	check(not main.lantern_glow.visible, "lantern glow hidden back on waterfront")

	main.open_settings_overlay()
	check(main.overlay_open and main.overlay_kind == "settings", "settings overlay opens")
	main._close_overlay()
	check(not main.overlay_open, "close overlay works")

	main._handle_tap(main.layout_info["world_origin"] + Layout.BENCH_RECT.get_center())
	check(main.overlay_kind == "bench", "tapping the bench opens it")
	main._close_overlay()

	# Offset viewport (tall iPhone: world centered at y = 71)
	var saved_origin: Vector2 = main.layout_info["world_origin"]
	main.layout_info["world_origin"] = Vector2(0.0, 71.0)
	main._handle_tap(Vector2(0.0, 71.0) + Layout.BENCH_RECT.get_center())
	check(main.overlay_kind == "bench", "tap maps through world origin on tall screens")
	main._close_overlay()
	main._handle_tap(Vector2(180.0, 300.0 + 71.0))
	check(main.target_active, "street tap maps through world origin")
	check(main.target_pos.is_equal_approx(Vector2(180.0, 300.0)), "street target lands in world coordinates")
	main.layout_info["world_origin"] = saved_origin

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