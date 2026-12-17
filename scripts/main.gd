extends Node2D
## Hidden Ones: Low Tide - vertical slice.
## World + UI are assembled in code so the project stays small and CI can
## boot the scene headlessly and capture screenshots without editor steps.

const Layout = preload("res://scripts/world_data.gd")
const Adaptive = preload("res://scripts/adaptive_layout.gd")
const StateScript = preload("res://scripts/game_state.gd")
const TIDE_SHADER = preload("res://shaders/tide.gdshader")

const SPEED := 76.0
const PICKUP_DISTANCE := 14.0
const PICKUP_TAP_RADIUS := 28.0

const C_BG := Color("08151f")
const C_INK := Color("030a0f")
const C_TEAL := Color("7fd3d8")
const C_AMBER := Color("ffcf7a")
const C_PAPER := Color("f6e6c2")
const C_MUTED := Color("b9c7c4")
const C_PANEL := Color(0.035, 0.09, 0.125, 0.97)
const C_BORDER := Color("3f7e8b")

var state
var world_time := 0.0
var walk_time := 0.0
var facing := 1
var target_pos := Vector2.ZERO
var target_active := false
var reduce_motion := false
var reset_armed := false

var layout_info: Dictionary = {}
var backdrop: ColorRect
var world_root: Node2D

var player: Sprite2D
var bg: Sprite2D
var bench_world_label: Label
var gate_world_labels: Array = []
var lantern_glow: Sprite2D
var tide_rect: ColorRect
var tide_mat: ShaderMaterial
var fragment_nodes: Dictionary = {}

var ui_layer: CanvasLayer
var ui_root: Control
var top_panel: Panel
var title_label: Label
var settings_btn: Button
var pages_label: Label
var memories_label: Label
var area_label: Label
var toast_label: Label
var hint_label: Label
var bench_button: Button
var toast_tween: Tween

var overlay_root: Control
var overlay_open := false
var overlay_kind := ""

var wave_player: AudioStreamPlayer
var sfx_collect: AudioStreamPlayer
var sfx_assemble: AudioStreamPlayer


func _ready() -> void:
	state = StateScript.new()
	if OS.get_cmdline_user_args().has("--capture"):
		# Screenshot runs must never read or overwrite a player's real save.
		state.save_path = "user://low_tide_capture_save.json"
		state.reset()
	state.load_save()
	_build_audio()
	_build_world()
	_build_ui()
	_apply_layout()
	_apply_district_visuals()
	refresh_from_state()
	_apply_settings()
	if state.district == "school_hill":
		_show_toast("School Hill. Gather the glowing pages.", 4.0)
	elif state.district == "chapel_vault":
		_show_toast("The Chapel Vault. Walk near the dark windows to find hidden pages.", 4.5)
	else:
		_show_toast("The tide is out. Gather the glowing pages.", 4.0)
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	set_process(true)


# ---------------------------------------------------------------- audio

func _build_audio() -> void:
	wave_player = AudioStreamPlayer.new()
	wave_player.stream = load("res://assets/audio/wave_loop.wav")
	if wave_player.stream is AudioStreamWAV:
		var wav := wave_player.stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	wave_player.volume_db = -10.0
	add_child(wave_player)

	sfx_collect = AudioStreamPlayer.new()
	sfx_collect.stream = load("res://assets/audio/chime_collect.wav")
	sfx_collect.volume_db = -4.0
	add_child(sfx_collect)

	sfx_assemble = AudioStreamPlayer.new()
	sfx_assemble.stream = load("res://assets/audio/chime_assemble.wav")
	sfx_assemble.volume_db = -2.0
	add_child(sfx_assemble)


func _apply_settings() -> void:
	reduce_motion = bool(state.settings.get("reduce_motion", false))
	if tide_mat != null:
		tide_mat.set_shader_parameter("motion", 0.0 if reduce_motion else 1.0)
	var sound_on: bool = bool(state.settings.get("sound", true))
	AudioServer.set_bus_mute(0, not sound_on)
	if sound_on:
		if not wave_player.playing:
			wave_player.play()
	else:
		wave_player.stop()


func _play_sfx(p: AudioStreamPlayer) -> void:
	if not bool(state.settings.get("sound", true)) or p == null:
		return
	p.play()


# ---------------------------------------------------------------- world

func _build_world() -> void:
	backdrop = ColorRect.new()
	backdrop.color = C_BG
	backdrop.position = Vector2.ZERO
	backdrop.size = Layout.BASE_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.z_index = -20
	add_child(backdrop)

	world_root = Node2D.new()
	world_root.position = Vector2.ZERO
	add_child(world_root)

	bg = Sprite2D.new()
	bg.texture = load("res://assets/background.png")
	bg.centered = false
	bg.position = Vector2.ZERO
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.z_index = -10
	world_root.add_child(bg)

	tide_rect = ColorRect.new()
	tide_rect.position = Vector2(0, 104)
	tide_rect.size = Vector2(360, 62)
	tide_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tide_mat = ShaderMaterial.new()
	tide_mat.shader = TIDE_SHADER
	tide_rect.material = tide_mat
	tide_rect.z_index = -9
	world_root.add_child(tide_rect)

	bench_world_label = Label.new()
	bench_world_label.text = "MEMORY BENCH"
	bench_world_label.position = Vector2(120, 492)
	bench_world_label.size = Vector2(120, 14)
	bench_world_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bench_world_label.add_theme_font_size_override("font_size", 8)
	bench_world_label.add_theme_color_override("font_color", C_AMBER)
	bench_world_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.95))
	bench_world_label.add_theme_constant_override("outline_size", 2)
	bench_world_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bench_world_label.z_index = 2
	world_root.add_child(bench_world_label)

	lantern_glow = Sprite2D.new()
	lantern_glow.texture = load("res://assets/glow.png")
	lantern_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lmat := CanvasItemMaterial.new()
	lmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lantern_glow.material = lmat
	lantern_glow.modulate = Color(1.0, 0.88, 0.62, 0.5)
	lantern_glow.scale = Vector2(1.7, 1.7)
	lantern_glow.z_index = 3
	lantern_glow.visible = false
	world_root.add_child(lantern_glow)

	player = Sprite2D.new()
	player.texture = load("res://assets/player.png")
	player.hframes = 2
	player.vframes = 1
	player.frame = 0
	player.position = Layout.PLAYER_START
	player.offset = Vector2(0, -14)
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player.z_index = 5
	world_root.add_child(player)


func _apply_district_visuals() -> void:
	var d: Dictionary = Layout.district_by_id(state.district)
	bg.texture = load(str(d["background"]))
	if tide_rect != null:
		tide_rect.visible = state.district == "waterfront"
	if bench_world_label != null:
		var bl: Vector2 = d["bench_label_pos"]
		bench_world_label.position = bl
		bench_world_label.size = Vector2(120, 14)
	for lbl in gate_world_labels:
		if lbl != null and is_instance_valid(lbl):
			lbl.queue_free()
	gate_world_labels.clear()
	for gate in Layout.gates_for(state.district):
		var glbl := Label.new()
		glbl.text = str(gate.get("label", ""))
		glbl.position = gate.get("label_pos", Vector2(120, 14))
		glbl.size = Vector2(120, 14)
		glbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glbl.add_theme_font_size_override("font_size", 8)
		glbl.add_theme_color_override("font_color", C_TEAL)
		glbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.95))
		glbl.add_theme_constant_override("outline_size", 2)
		glbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glbl.z_index = 2
		world_root.add_child(glbl)
		gate_world_labels.append(glbl)
	if lantern_glow != null:
		lantern_glow.visible = Layout.lantern_radius(state.district) > 0.0
	if wave_player != null:
		wave_player.pitch_scale = float(d.get("ambient_pitch", 1.0))
	if player != null:
		player.position = d["player_start"]
		facing = 1
		target_active = false
	if lantern_glow != null and player != null:
		lantern_glow.position = player.position + Vector2(0, -4)


func _make_fragment_node(f: Dictionary) -> Node2D:
	var node := Node2D.new()
	node.position = f["pos"]
	node.z_index = 4

	var glow := Sprite2D.new()
	glow.texture = load("res://assets/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.modulate = Color(1.0, 0.92, 0.75, 0.55)
	node.add_child(glow)

	var page := Sprite2D.new()
	page.texture = load("res://assets/fragment.png")
	page.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	page.position = Vector2(0, -2)
	node.add_child(page)

	world_root.add_child(node)
	return node


func _clear_fragment_nodes() -> void:
	for node in fragment_nodes.values():
		if node != null and is_instance_valid(node):
			node.queue_free()
	fragment_nodes.clear()


func refresh_from_state() -> void:
	_clear_fragment_nodes()
	for f in Layout.fragments_for(state.district):
		if not state.is_collected(f["id"]):
			fragment_nodes[f["id"]] = _make_fragment_node(f)
	_remove_collected_dupes()
	_update_lantern()
	refresh_hud()
	_update_hint()
	_update_area_label()


func _remove_collected_dupes() -> void:
	# Safety net for async pop animations: never keep a node for a collected id.
	for id in fragment_nodes.keys():
		if state.is_collected(id):
			var n: Node = fragment_nodes[id]
			if n != null and is_instance_valid(n):
				n.queue_free()
			fragment_nodes.erase(id)


func refresh_hud() -> void:
	if pages_label == null:
		return
	var d: String = state.district
	pages_label.text = "PAGES %d / %d" % [state.district_collect_count(d), state.district_total_fragments(d)]
	memories_label.text = "MEMORIES %d / %d" % [state.district_assembled_count(d), state.district_total_memories(d)]


func _update_hint() -> void:
	if hint_label == null:
		return
	var d: String = state.district
	var found: int = state.district_collect_count(d)
	var total: int = state.district_total_fragments(d)
	if found == 0:
		if d == "school_hill":
			hint_label.text = "Tap the schoolyard to walk. Glowing pages are waiting on the hill."
		elif d == "chapel_vault":
			hint_label.text = "Tap the chapel floor to walk. Some pages only show by lantern light."
		else:
			hint_label.text = "Tap the street to walk. Glowing pages are waiting."
	elif found < total:
		hint_label.text = "Gather the rest, then tap the Memory Bench."
	elif not state.district_all_assembled(d):
		hint_label.text = "All pages found. Tap the Memory Bench to assemble them."
	elif state.is_truth_seen(d):
		hint_label.text = str(Layout.district_by_id(d)["hint_after_truth"])
	else:
		hint_label.text = "The memories are whole. Tap the Memory Bench to reveal the truth."


func _update_area_label() -> void:
	if area_label == null or player == null:
		return
	var p: Vector2 = player.position
	var area: String = Layout.area_name(state.district, p)
	if area_label.text != area:
		area_label.text = area


func _blocked(pos: Vector2) -> bool:
	var feet := Rect2(pos.x - 6.0, pos.y - 6.0, 12.0, 8.0)
	var d: Dictionary = Layout.district_by_id(state.district)
	for obs in d["obstacles"]:
		if feet.intersects(obs):
			return true
	return false


func _move_player(delta: Vector2) -> void:
	var p: Vector2 = player.position
	var wr: Rect2 = Layout.district_by_id(state.district)["walk_rect"]
	var nx := clampf(p.x + delta.x, wr.position.x, wr.end.x)
	if not _blocked(Vector2(nx, p.y)):
		p.x = nx
	var ny := clampf(p.y + delta.y, wr.position.y, wr.end.y)
	if not _blocked(Vector2(p.x, ny)):
		p.y = ny
	player.position = p


func _process(delta: float) -> void:
	world_time += delta
	_animate_world()
	_update_lantern()
	if overlay_open:
		_update_player_frame(false, delta)
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0

	var is_moving := false
	if dir.length() > 0.01:
		target_active = false
		_move_player(dir.normalized() * SPEED * delta)
		if absf(dir.x) > 0.01:
			facing = 1 if dir.x > 0.0 else -1
		is_moving = true
	elif target_active:
		var to := target_pos - player.position
		if to.length() <= 2.0:
			target_active = false
		else:
			var step: float = minf(to.length(), SPEED * delta)
			_move_player(to.normalized() * step)
			if absf(to.x) > 0.2:
				facing = 1 if to.x > 0.0 else -1
			is_moving = true

	_update_player_frame(is_moving, delta)
	_check_pickup()
	_update_area_label()
	_update_lantern()


func _update_player_frame(is_moving: bool, delta: float) -> void:
	if is_moving and not reduce_motion:
		walk_time += delta
		player.frame = int(walk_time / 0.16) % 2
	else:
		walk_time = 0.0
		player.frame = 0
	player.flip_h = facing < 0


func _animate_world() -> void:
	for id in fragment_nodes.keys():
		var node: Node2D = fragment_nodes[id]
		if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node.get_child_count() < 2:
			continue
		var glow := node.get_child(0) as Sprite2D
		var page := node.get_child(1) as Sprite2D
		if reduce_motion:
			node.scale = Vector2.ONE
			if glow != null:
				glow.modulate.a = 0.55
			if page != null:
				page.position.y = -2.0
		else:
			var phase: float = float(abs(hash(id)) % 1000) * 0.01
			var s: float = 1.0 + 0.06 * sin(world_time * 2.6 + phase)
			node.scale = Vector2(s, s)
			if glow != null:
				glow.modulate.a = 0.42 + 0.22 * (0.5 + 0.5 * sin(world_time * 2.2 + phase))
			if page != null:
				page.position.y = -2.0 + sin(world_time * 1.7 + phase) * 1.2


func _lantern_radius() -> float:
	return Layout.lantern_radius(state.district)


func _update_lantern() -> void:
	if player == null:
		return
	var r: float = _lantern_radius()
	if lantern_glow != null:
		lantern_glow.visible = r > 0.0
		if r > 0.0:
			lantern_glow.position = player.position + Vector2(0, -4)
			var a: float = 0.5
			if not reduce_motion:
				a = 0.46 + 0.06 * sin(world_time * 3.1)
			lantern_glow.modulate = Color(1.0, 0.88, 0.62, a)
	if r <= 0.0:
		return
	for id in fragment_nodes.keys():
		var node: Node2D = fragment_nodes[id]
		if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var f: Dictionary = state.fragment_by_id(id)
		if f.is_empty() or not bool(f.get("hidden", false)):
			continue
		node.visible = player.position.distance_to(f["pos"]) <= r


func _check_pickup() -> void:
	for f in Layout.fragments_for(state.district):
		var id: String = f["id"]
		if state.is_collected(id):
			continue
		if bool(f.get("hidden", false)) and player.position.distance_to(f["pos"]) > _lantern_radius():
			continue
		if player.position.distance_to(f["pos"]) < PICKUP_DISTANCE:
			_collect_fragment(id)


func _collect_fragment(id: String) -> void:
	if not state.collect(id):
		return
	state.save()
	_play_sfx(sfx_collect)
	target_active = false
	var f: Dictionary = state.fragment_by_id(id)
	if fragment_nodes.has(id):
		var node: Node2D = fragment_nodes[id]
		fragment_nodes.erase(id)
		_pop_and_free(node)
	refresh_hud()
	_update_hint()
	var d: String = state.district
	var found: int = state.district_collect_count(d)
	var total: int = state.district_total_fragments(d)
	if found == total:
		if d == "school_hill":
			_show_toast("All nine pages on the hill recovered. Return to the Memory Bench.", 4.0)
		else:
			_show_toast("All nine pages recovered. Return to the Memory Bench.", 4.0)
	else:
		_show_toast("Page recovered: %s (%d / %d)" % [f["title"], found, total], 2.8)


func _pop_and_free(node: Node2D) -> void:
	if node == null or not is_instance_valid(node):
		return
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(1.6, 1.6), 0.22)
	tw.parallel().tween_property(node, "modulate:a", 0.0, 0.22)
	tw.tween_callback(node.queue_free)


# ---------------------------------------------------------------- UI

func _stylebox(bg: Color, border: Color, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(2)
	return sb


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _style_button(b: Button, font_size: int = 10) -> void:
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", C_PAPER)
	b.add_theme_color_override("font_hover_color", Color("ffffff"))
	b.add_theme_color_override("font_pressed_color", C_AMBER)
	b.add_theme_color_override("font_disabled_color", Color("55707a"))
	b.add_theme_stylebox_override("normal", _stylebox(Color("10303b"), C_BORDER, 1))
	b.add_theme_stylebox_override("hover", _stylebox(Color("174554"), C_TEAL, 1))
	b.add_theme_stylebox_override("pressed", _stylebox(Color("0b232d"), C_AMBER, 1))
	b.add_theme_stylebox_override("disabled", _stylebox(Color("0c1b23"), Color("1d333c"), 1))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.position = Vector2.ZERO
	ui_root.size = Layout.BASE_SIZE
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	var top := Panel.new()
	top_panel = top
	top.add_theme_stylebox_override("panel", _stylebox(Color(0.02, 0.06, 0.09, 0.88), Color("2b5a66"), 1))
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(top)

	title_label = _make_label("THE HIDDEN ONES // LOW TIDE", 8, C_TEAL)
	top.add_child(title_label)

	pages_label = _make_label("PAGES 0 / 9", 10, C_PAPER)
	top.add_child(pages_label)

	memories_label = _make_label("MEMORIES 0 / 3", 10, C_AMBER)
	top.add_child(memories_label)

	settings_btn = Button.new()
	settings_btn.text = "SETTINGS"
	_style_button(settings_btn, 8)
	settings_btn.pressed.connect(open_settings_overlay)
	top.add_child(settings_btn)

	area_label = _make_label("HARBOR LANE", 8, C_AMBER)
	area_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.9))
	area_label.add_theme_constant_override("outline_size", 2)
	ui_root.add_child(area_label)

	toast_label = _make_label("", 10, Color("ffe2a8"))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.95))
	toast_label.add_theme_constant_override("outline_size", 3)
	toast_label.modulate.a = 0.0
	ui_root.add_child(toast_label)

	hint_label = _make_label("", 8, Color(0.73, 0.82, 0.82, 0.85))
	hint_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	hint_label.add_theme_constant_override("outline_size", 2)
	ui_root.add_child(hint_label)

	bench_button = Button.new()
	bench_button.text = "MEMORY BENCH"
	_style_button(bench_button, 12)
	bench_button.pressed.connect(open_bench_overlay)
	ui_root.add_child(bench_button)


func _apply_rect(ctrl: Control, rect: Rect2) -> void:
	ctrl.position = rect.position
	ctrl.size = rect.size


func _apply_layout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	layout_info = Adaptive.compute(vp)
	ui_root.size = layout_info["viewport"]
	backdrop.size = layout_info["viewport"]
	world_root.position = layout_info["world_origin"]
	_apply_rect(top_panel, layout_info["top"])
	_apply_rect(title_label, layout_info["title"])
	title_label.text = layout_info["title_text"]
	_apply_rect(pages_label, layout_info["pages"])
	_apply_rect(memories_label, layout_info["memories"])
	_apply_rect(settings_btn, layout_info["settings"])
	_apply_rect(area_label, layout_info["area"])
	_apply_rect(toast_label, layout_info["toast"])
	_apply_rect(hint_label, layout_info["hint"])
	hint_label.horizontal_alignment = layout_info["hint_align"]
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if layout_info["hint_wrap"] else TextServer.AUTOWRAP_OFF
	_apply_rect(bench_button, layout_info["bench"])
	bench_button.text = layout_info["bench_text"]
	bench_button.add_theme_font_size_override("font_size", 10 if layout_info["mode"] == "rail" else 12)
	if overlay_root != null and is_instance_valid(overlay_root):
		_reposition_overlay()


func _reposition_overlay() -> void:
	var rect: Rect2 = layout_info["overlay"]
	for child in overlay_root.get_children():
		if child is ColorRect and child.mouse_filter == Control.MOUSE_FILTER_STOP:
			(child as ColorRect).size = layout_info["viewport"]
		elif child is Panel and child.size.x == Adaptive.OVERLAY_SIZE.x:
			(child as Panel).position = rect.position


func _on_viewport_resized() -> void:
	_apply_layout()


func _show_toast(text: String, duration: float = 2.6) -> void:
	if toast_label == null:
		return
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(duration)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if overlay_open:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_tap(mb.position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_handle_tap(st.position)


func _handle_tap(screen_pos: Vector2) -> void:
	# Taps arrive in logical viewport coordinates; the world is authored in
	# 360x640 coordinates and may be inset on tall phones or on the iPad rail.
	var origin: Vector2 = layout_info.get("world_origin", Vector2.ZERO)
	var pos: Vector2 = screen_pos - origin
	var d: Dictionary = Layout.district_by_id(state.district)
	for gate in Layout.gates_for(state.district):
		if (gate["rect"] as Rect2).has_point(pos):
			_try_gate(gate)
			return
	if (d["bench_rect"] as Rect2).has_point(pos):
		open_bench_overlay()
		return
	var frags: Array = Layout.fragments_for(state.district)
	var best_id := ""
	var best_dist := PICKUP_TAP_RADIUS
	for f in frags:
		if state.is_collected(f["id"]):
			continue
		if bool(f.get("hidden", false)) and player.position.distance_to(f["pos"]) > _lantern_radius():
			continue
		var dist: float = pos.distance_to(f["pos"])
		if dist < best_dist:
			best_dist = dist
			best_id = f["id"]
	if best_id != "":
		for f in frags:
			if f["id"] == best_id:
				target_pos = f["pos"]
				target_active = true
				return
	if (d["walk_rect"] as Rect2).grow(-4.0).has_point(pos):
		target_pos = pos
		target_active = true


func _try_gate(gate: Dictionary) -> void:
	if not state.gate_allows(gate):
		_show_toast(str(gate.get("locked_toast", "The way is shut.")), 3.0)
		return
	var target: String = str(gate.get("target", ""))
	_enter_district(target)


func _enter_district(target: String) -> bool:
	if not state.enter_district(target):
		return false
	state.save()
	_apply_district_visuals()
	refresh_from_state()
	if target == "school_hill":
		_show_toast("School Hill.", 3.0)
	elif target == "chapel_vault":
		_show_toast("The Chapel Vault. Walk near the dark windows to find hidden pages.", 3.5)
	else:
		_show_toast("Back on the Marrow Bay waterfront.", 3.0)
	return true


# ---------------------------------------------------------------- overlays

func _begin_overlay() -> Panel:
	_close_overlay()
	overlay_open = true
	overlay_root = Control.new()
	overlay_root.position = Vector2.ZERO
	overlay_root.size = layout_info.get("viewport", Layout.BASE_SIZE)
	ui_layer.add_child(overlay_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.035, 0.055, 0.84)
	dim.position = Vector2.ZERO
	dim.size = layout_info.get("viewport", Layout.BASE_SIZE)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_root.add_child(dim)

	var panel := Panel.new()
	var rect: Rect2 = layout_info.get("overlay", Rect2(18, 30, 324, 580))
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel", _stylebox(C_PANEL, C_BORDER, 1))
	overlay_root.add_child(panel)
	return panel


func _close_overlay() -> void:
	if overlay_root != null and is_instance_valid(overlay_root):
		overlay_root.queue_free()
	overlay_root = null
	overlay_open = false
	overlay_kind = ""


func _panel_title(panel: Panel, kicker: String, title_text: String) -> void:
	var k := _make_label(kicker, 8, C_TEAL)
	k.position = Vector2(0, 14)
	k.size = Vector2(324, 12)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(k)

	var t := _make_label(title_text, 15, C_AMBER)
	t.position = Vector2(12, 30)
	t.size = Vector2(300, 22)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(t)

	var line := ColorRect.new()
	line.color = Color(0.5, 0.83, 0.85, 0.55)
	line.position = Vector2(142, 58)
	line.size = Vector2(40, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)


func open_bench_overlay() -> void:
	var panel := _begin_overlay()
	overlay_kind = "bench"
	var d: String = state.district
	_panel_title(panel, str(Layout.district_by_id(d)["kicker"]), "MEMORY BENCH")

	var sub := _make_label("Three pages make one true memory.", 8, C_MUTED)
	sub.position = Vector2(0, 66)
	sub.size = Vector2(324, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(sub)

	var card_y := 84.0
	for m in Layout.memories_for(d):
		_build_memory_card(panel, m, card_y)
		card_y += 120.0

	var truth_ready: bool = state.district_all_assembled(d) and state.is_truth_seen(d)
	var back_y := 496.0
	if state.district_all_assembled(d):
		var replay := Button.new()
		replay.position = Vector2(12, 456)
		replay.size = Vector2(300, 34)
		replay.text = "REPLAY THE TRUTH" if truth_ready else "REVEAL THE TRUTH"
		_style_button(replay, 9)
		replay.pressed.connect(_on_replay_truth_pressed)
		panel.add_child(replay)
		back_y = 500.0

	var back := Button.new()
	back.position = Vector2(12, back_y)
	back.size = Vector2(300, 36)
	back.text = "BACK TO THE TIDE"
	_style_button(back, 10)
	back.pressed.connect(_close_overlay)
	panel.add_child(back)

	var foot := _make_label("Progress saves automatically.", 8, Color(0.6, 0.72, 0.72, 0.8))
	foot.position = Vector2(0, 542)
	foot.size = Vector2(324, 12)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(foot)


func _build_memory_card(panel: Panel, m: Dictionary, y: float) -> void:
	var mid: String = m["id"]
	var card := Panel.new()
	card.position = Vector2(12, y)
	card.size = Vector2(300, 110)
	card.add_theme_stylebox_override("panel", _stylebox(Color("0b212b"), Color("244c57"), 1))
	panel.add_child(card)

	var title := _make_label(m["title"], 10, C_PAPER)
	title.position = Vector2(10, 6)
	title.size = Vector2(280, 14)
	card.add_child(title)

	var progress: int = state.memory_progress(mid)
	var status_text := "RECOVERED"
	var status_color := C_AMBER
	if not state.is_assembled(mid):
		status_text = "%d / %d pages recovered" % [progress, m["fragments"].size()]
		status_color = C_TEAL if progress == m["fragments"].size() else C_MUTED
	var status := _make_label(status_text, 8, status_color)
	status.position = Vector2(10, 21)
	status.size = Vector2(280, 11)
	card.add_child(status)

	var lines := PackedStringArray()
	for fid in m["fragments"]:
		var f: Dictionary = state.fragment_by_id(fid)
		if state.is_collected(fid):
			lines.append("+ " + str(f["title"]))
		else:
			lines.append("-  ???")
	var list_label := _make_label("\n".join(lines), 8, Color(0.72, 0.79, 0.78))
	list_label.position = Vector2(10, 35)
	list_label.size = Vector2(280, 42)
	list_label.add_theme_constant_override("line_spacing", 1)
	card.add_child(list_label)

	var btn := Button.new()
	btn.position = Vector2(10, 78)
	btn.size = Vector2(280, 25)
	_style_button(btn, 8)
	if state.is_assembled(mid):
		btn.text = "READ AGAIN"
		btn.pressed.connect(_on_memory_read_pressed.bind(mid))
	elif state.can_assemble(mid):
		btn.text = "ASSEMBLE MEMORY"
		btn.pressed.connect(_on_assemble_pressed.bind(mid))
	else:
		var missing: int = m["fragments"].size() - progress
		btn.text = "FIND 1 MORE PAGE" if missing == 1 else "FIND %d MORE PAGES" % missing
		btn.disabled = true
	card.add_child(btn)


func _on_memory_read_pressed(mid: String) -> void:
	open_memory_overlay(mid)


func _on_assemble_pressed(mid: String) -> void:
	if not state.assemble(mid):
		return
	state.save()
	_play_sfx(sfx_assemble)
	refresh_hud()
	open_memory_overlay(mid)


func open_memory_overlay(mid: String) -> void:
	var m: Dictionary = state.memory_by_id(mid)
	if m.is_empty():
		return
	var panel := _begin_overlay()
	overlay_kind = "memory"
	_panel_title(panel, "MEMORY RECOVERED", m["title"])

	var body := _make_label(m["text"], 11, Color("e8e2cf"))
	body.position = Vector2(22, 78)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", 5)
	body.custom_minimum_size = Vector2(280, 0)
	panel.add_child(body)
	body.size = Vector2(280, 360)

	var count_label := _make_label("MEMORY %d OF %d" % [_memory_index(mid) + 1, state.district_total_memories(state.district)], 8, C_MUTED)
	count_label.position = Vector2(0, 452)
	count_label.size = Vector2(324, 12)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(count_label)

	var cont := Button.new()
	cont.position = Vector2(12, 500)
	cont.size = Vector2(300, 38)
	cont.text = "CONTINUE"
	_style_button(cont, 10)
	cont.pressed.connect(_on_memory_continue_pressed.bind(mid))
	panel.add_child(cont)


func _memory_index(mid: String) -> int:
	var mems: Array = Layout.memories_for(state.district)
	for i in range(mems.size()):
		if mems[i]["id"] == mid:
			return i
	return 0


func _on_memory_continue_pressed(_mid: String) -> void:
	if state.all_memories_assembled() and not state.is_truth_seen():
		state.mark_truth_seen()
		state.save()
		open_truth_overlay()
	else:
		open_bench_overlay()


func _on_replay_truth_pressed() -> void:
	if state.all_memories_assembled():
		if not state.is_truth_seen():
			state.mark_truth_seen()
			state.save()
		open_truth_overlay()


func open_truth_overlay() -> void:
	var panel := _begin_overlay()
	overlay_kind = "truth"
	var d: String = state.district
	var truth: Dictionary = Layout.truth_for(d)
	_panel_title(panel, "TRUTH RECOVERED", truth["title"])

	var tlen: int = str(truth["body"]).length()
	var body_size: int = 10
	var body_spacing: int = 4
	if tlen > 1050:
		body_size = 8
		body_spacing = 3
	elif tlen > 880:
		body_size = 9
		body_spacing = 3
	var body := _make_label(truth["body"], body_size, Color("e8e2cf"))
	body.position = Vector2(22, 74)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", body_spacing)
	body.custom_minimum_size = Vector2(280, 0)
	panel.add_child(body)
	body.size = Vector2(280, 360)

	var stats := _make_label("PAGES %d / %d  -  MEMORIES %d / %d" % [
		state.district_collect_count(d), state.district_total_fragments(d),
		state.district_assembled_count(d), state.district_total_memories(d)
	], 8, C_TEAL)
	stats.position = Vector2(0, 452)
	stats.size = Vector2(324, 12)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(stats)

	var done := Button.new()
	done.position = Vector2(12, 500)
	done.size = Vector2(300, 38)
	if d == "waterfront":
		done.text = "SLICE COMPLETE"
	elif d == "school_hill":
		done.text = "HILL COMPLETE"
	else:
		done.text = "CHAPTER COMPLETE"
	_style_button(done, 10)
	done.pressed.connect(_on_truth_done_pressed)
	panel.add_child(done)


func _on_truth_done_pressed() -> void:
	_close_overlay()
	refresh_hud()
	_update_hint()
	var d: String = state.district
	if d == "waterfront" and state.gate_unlocked("school_hill"):
		_show_toast("The school door on School Road is open now.", 3.5)
	else:
		_show_toast(str(Layout.district_by_id(d)["truth_toast"]), 3.5)


func open_settings_overlay() -> void:
	reset_armed = false
	var panel := _begin_overlay()
	overlay_kind = "settings"
	_panel_title(panel, "PAUSED // PROTOTYPE SLICE", "SETTINGS")

	var sound_btn := Button.new()
	sound_btn.position = Vector2(12, 80)
	sound_btn.size = Vector2(300, 40)
	sound_btn.text = _setting_label("SOUND", "sound")
	_style_button(sound_btn, 10)
	panel.add_child(sound_btn)
	sound_btn.pressed.connect(func() -> void:
		state.set_setting("sound", not bool(state.settings.get("sound", true)))
		state.save()
		_apply_settings()
		sound_btn.text = _setting_label("SOUND", "sound")
	)

	var motion_btn := Button.new()
	motion_btn.position = Vector2(12, 128)
	motion_btn.size = Vector2(300, 40)
	motion_btn.text = _setting_label("REDUCE MOTION", "reduce_motion")
	_style_button(motion_btn, 10)
	panel.add_child(motion_btn)
	motion_btn.pressed.connect(func() -> void:
		state.set_setting("reduce_motion", not bool(state.settings.get("reduce_motion", false)))
		state.save()
		_apply_settings()
		motion_btn.text = _setting_label("REDUCE MOTION", "reduce_motion")
	)

	var info := _make_label("Tap the street to walk, or use WASD / arrow keys.\nGather the glowing pages and return to the Memory Bench.\nThree pages make one recovered memory.", 8, C_MUTED)
	info.position = Vector2(14, 192)
	info.size = Vector2(296, 60)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_constant_override("line_spacing", 3)
	panel.add_child(info)

	var reset_btn := Button.new()
	reset_btn.position = Vector2(12, 292)
	reset_btn.size = Vector2(300, 36)
	reset_btn.text = "RESET PROGRESS"
	_style_button(reset_btn, 9)
	panel.add_child(reset_btn)
	reset_btn.pressed.connect(func() -> void:
		if not reset_armed:
			reset_armed = true
			reset_btn.text = "TAP AGAIN TO CONFIRM RESET"
			return
		state.reset()
		_close_overlay()
		get_tree().reload_current_scene()
	)

	var close_btn := Button.new()
	close_btn.position = Vector2(12, 500)
	close_btn.size = Vector2(300, 38)
	close_btn.text = "CLOSE"
	_style_button(close_btn, 10)
	close_btn.pressed.connect(_close_overlay)
	panel.add_child(close_btn)


func _setting_label(name_text: String, key: String) -> String:
	var on: bool = bool(state.settings.get(key, false))
	return "%s: %s" % [name_text, "ON" if on else "OFF"]