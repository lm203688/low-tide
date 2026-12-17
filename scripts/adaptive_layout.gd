extends RefCounted
## Adaptive layout math for Hidden Ones: Low Tide (M1).
##
## The world is authored in a fixed 360x640 pixel-art frame. With the
## project stretch aspect set to "expand", the logical viewport becomes:
##   * 360 x ~782 on modern 19.5:9 iPhones (extra vertical room), or
##   * ~480 x 640 on 4:3 portrait iPads (extra horizontal room).
## Instead of letterboxing, this module lays out two real compositions:
##   * "column": phone portrait - world centered vertically, HUD top,
##     bench button anchored to the bottom safe margin.
##   * "rail": tablet / wide - world stays pixel-exact on the left, a
##     dedicated control rail on the right carries counters, settings,
##     the area readout, the hint line and the Memory Bench button.
## Pure functions only, so all rects are unit-testable headlessly.

const BASE := Vector2(360.0, 640.0)
const RAIL_ASPECT := 0.72
const OVERLAY_SIZE := Vector2(324.0, 580.0)


static func compute(viewport_size: Vector2) -> Dictionary:
	var vw: float = maxf(viewport_size.x, BASE.x)
	var vh: float = maxf(viewport_size.y, BASE.y)
	var vp := Vector2(vw, vh)
	if vw / vh >= RAIL_ASPECT:
		return _rail(vp)
	return _column(vp)


static func _overlay_rect(vp: Vector2) -> Rect2:
	var max_y: float = maxf(8.0, vp.y - OVERLAY_SIZE.y - 8.0)
	var x: float = (vp.x - OVERLAY_SIZE.x) * 0.5
	var y: float = clampf((vp.y - OVERLAY_SIZE.y) * 0.5, 8.0, max_y)
	return Rect2(x, y, OVERLAY_SIZE.x, OVERLAY_SIZE.y)


static func _column(vp: Vector2) -> Dictionary:
	var world_origin := Vector2((vp.x - BASE.x) * 0.5, (vp.y - BASE.y) * 0.5)
	var col_x: float = (vp.x - 344.0) * 0.5
	return {
		"mode": "column",
		"viewport": vp,
		"world_origin": world_origin,
		"top": Rect2(col_x, 8.0, 344.0, 56.0),
		"title": Rect2(10.0, 5.0, 240.0, 12.0),
		"pages": Rect2(10.0, 24.0, 104.0, 16.0),
		"memories": Rect2(114.0, 24.0, 140.0, 16.0),
		"settings": Rect2(258.0, 8.0, 78.0, 40.0),
		"area": Rect2(world_origin.x + 12.0, world_origin.y + 66.0, 180.0, 12.0),
		"toast": Rect2(world_origin.x + 16.0, world_origin.y + 92.0, 328.0, 30.0),
		"hint": Rect2((vp.x - 340.0) * 0.5, vp.y - 74.0, 340.0, 14.0),
		"bench": Rect2(col_x, vp.y - 54.0, 344.0, 44.0),
		"overlay": _overlay_rect(vp),
		"title_text": "THE HIDDEN ONES // LOW TIDE",
		"bench_text": "MEMORY BENCH",
		"hint_align": HORIZONTAL_ALIGNMENT_CENTER,
		"hint_wrap": false,
	}


static func _rail(vp: Vector2) -> Dictionary:
	var rail_x: float = BASE.x + 6.0
	var rail_w: float = maxf(vp.x - rail_x - 6.0, 96.0)
	var world_origin := Vector2(0.0, (vp.y - BASE.y) * 0.5)
	return {
		"mode": "rail",
		"viewport": vp,
		"world_origin": world_origin,
		"top": Rect2(rail_x, 8.0, rail_w, 120.0),
		"title": Rect2(6.0, 6.0, rail_w - 12.0, 22.0),
		"pages": Rect2(6.0, 30.0, rail_w - 12.0, 16.0),
		"memories": Rect2(6.0, 48.0, rail_w - 12.0, 16.0),
		"settings": Rect2(6.0, 72.0, rail_w - 12.0, 40.0),
		"area": Rect2(rail_x, 136.0, rail_w, 14.0),
		"toast": Rect2(16.0, world_origin.y + 92.0, 328.0, 30.0),
		"hint": Rect2(rail_x, 470.0, rail_w, 76.0),
		"bench": Rect2(rail_x, 556.0, rail_w, 68.0),
		"overlay": _overlay_rect(vp),
		"title_text": "THE HIDDEN ONES\nLOW TIDE",
		"bench_text": "MEMORY BENCH",
		"hint_align": HORIZONTAL_ALIGNMENT_CENTER,
		"hint_wrap": true,
	}