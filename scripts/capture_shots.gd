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

	# Final truth after all three memories are assembled.
	for f in Layout.FRAGMENTS:
		main.state.collect(f["id"])
	for m in Layout.MEMORIES:
		main.state.assemble(m["id"])
	main.state.truth_seen = true
	main.state.save()
	main.refresh_from_state()
	main.open_truth_overlay()
	await create_timer(0.25).timeout
	await _snap("04-truth.png")

	var cap := "user://low_tide_capture_save.json"
	if FileAccess.file_exists(cap):
		var d := DirAccess.open("user://")
		if d != null:
			d.remove("low_tide_capture_save.json")
	print("CAPTURE DONE")
	quit(0)
