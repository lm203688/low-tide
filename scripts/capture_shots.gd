extends SceneTree
## Deterministic screenshot lane for README / store-material checks.
## Run: xvfb-run -a godot --path . -s res://scripts/capture_shots.gd -- --capture
## Writes 720x1280 PNGs to $LOWTIDE_SHOT_DIR or res://shots/.

const Layout = preload("res://scripts/world_data.gd")

var main: Node
var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("LOWTIDE_SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_capture.call_deferred()


func _snap(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := out_dir.path_join(file_name)
	var err := img.save_png(path)
	print("SHOT ", path, " ", img.get_size(), " err=", err)


func _capture() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.6).timeout
	await _snap("01-street.png")

	# Mid-game bench: one memory ready, one partially found, one untouched.
	for id in ["ticket", "tide_log", "ferry_note", "bell_rope", "chalk_hand"]:
		main.state.collect(id)
	main.state.save()
	main.refresh_from_state()
	main.open_bench_overlay()
	await create_timer(0.25).timeout
	await _snap("02-bench.png")

	# A recovered memory page.
	main.state.assemble("last_ferry")
	main.state.save()
	main.refresh_hud()
	main.open_memory_overlay("last_ferry")
	await create_timer(0.25).timeout
	await _snap("03-memory.png")

	# Final truth after all three waterfront memories are assembled.
	for f in Layout.fragments_for("waterfront"):
		main.state.collect(f["id"])
	for m in Layout.memories_for("waterfront"):
		main.state.assemble(m["id"])
	main.state.mark_truth_seen()
	main.state.save()
	main.refresh_from_state()
	main.open_truth_overlay()
	await create_timer(0.25).timeout
	await _snap("04-truth.png")
	main._close_overlay()

	# District 2: School Hill after the School Bell opens the school door.
	main._enter_district("school_hill")
	main._show_toast("School Hill. Nine more pages are waiting.", 3.0)
	await create_timer(0.25).timeout
	await _snap("05-school-hill.png")

	# Mid-game on the hill: one hill memory ready, one partially found.
	for id in ["attendance_ledger", "teachers_coat", "ninth_desk", "chalk_map", "fire_drill"]:
		main.state.collect(id)
	main.state.save()
	main.refresh_from_state()
	main.open_bench_overlay()
	await create_timer(0.25).timeout
	await _snap("06-hill-bench.png")

	# Hill truth once all three hill memories are assembled.
	for f in Layout.fragments_for("school_hill"):
		main.state.collect(f["id"])
	for m in Layout.memories_for("school_hill"):
		main.state.assemble(m["id"])
	main.state.mark_truth_seen("school_hill")
	main.state.save()
	main.refresh_from_state()
	main.open_truth_overlay()
	await create_timer(0.25).timeout
	await _snap("07-hill-truth.png")
	main._close_overlay()

	# District 3: The Chapel Vault (lantern-hidden pages in the dark windows).
	main._enter_district("chapel_vault")
	await create_timer(0.3).timeout
	await _snap("08-chapel-vault.png")

	# Lantern light reveals the page by the left dark window.
	main.player.position = Vector2(104, 312)
	main._update_lantern()
	if main.toast_tween != null and main.toast_tween.is_valid():
		main.toast_tween.kill()
	main.toast_label.modulate.a = 0.0
	await create_timer(0.3).timeout
	await _snap("09-chapel-lantern.png")

	# Chapter final truth once all three vault memories are assembled.
	for f in Layout.fragments_for("chapel_vault"):
		main.state.collect(f["id"])
	for m in Layout.memories_for("chapel_vault"):
		main.state.assemble(m["id"])
	main.state.mark_truth_seen("chapel_vault")
	main.state.save()
	main.refresh_from_state()
	main.open_truth_overlay()
	await create_timer(0.25).timeout
	await _snap("10-chapel-truth.png")

	var cap := "user://low_tide_capture_save.json"
	if FileAccess.file_exists(cap):
		var d := DirAccess.open("user://")
		if d != null:
			d.remove("low_tide_capture_save.json")
	print("CAPTURE DONE")
	quit(0)
