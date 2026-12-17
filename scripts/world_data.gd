extends RefCounted
## Static design data for "Hidden Ones: Low Tide".
## Chapter 1 content: District 1 "Marrow Bay Waterfront" (the 1.0 slice) and
## District 2 "School Hill" (1.1 content update). Engine-node-free so the
## game rules, save migration and tests can all share the same data.

const TITLE := "THE HIDDEN ONES: LOW TIDE"
const BASE_SIZE := Vector2(360, 640)

# ---------------------------------------------------------------- districts

const DISTRICT_ORDER := ["waterfront", "school_hill", "chapel_vault"]

const DISTRICTS := {
	"waterfront": {
		"name": "Marrow Bay Waterfront",
		"short": "Waterfront",
		"kicker": "HARBOR LANE // ASSEMBLY",
		"background": "res://assets/background.png",
		"walk_rect": Rect2(16, 176, 328, 404), # y: 176..580
		"player_start": Vector2(180, 466),
		"bench_rect": Rect2(146, 506, 80, 62),
		"bench_label_pos": Vector2(120, 492),
		"obstacles": [
			Rect2(4, 132, 116, 188),    # school + bell tower
			Rect2(240, 84, 120, 242),   # chapel + steeple
			Rect2(288, 470, 72, 114),   # ferry hut
		],
		"lanes": [
			{"name": "SCHOOL ROAD", "rect": Rect2(0, 0, 178, 342)},
			{"name": "CHAPEL ROW", "rect": Rect2(178, 0, 182, 356)},
		],
		"area_default": "HARBOR LANE",
		"lantern_radius": 0.0,
		"ambient_pitch": 1.0,
		"gates": [
			{
				"rect": Rect2(42, 252, 48, 72),
				"target": "school_hill",
				"requires": "school_bell",
				"label": "SCHOOL HILL",
				"label_pos": Vector2(16, 242),
				"locked_toast": "The school door is shut. Assemble The School Bell first.",
			},
		],
		"complete_toast": "The school door on School Road is open now.",
		"truth_toast": "The school door on School Road is open now.",
		"hint_after_truth": "The truth is recovered. The school door on School Road is open.",
	},
	"school_hill": {
		"name": "School Hill",
		"short": "School Hill",
		"kicker": "SCHOOL HILL // ASSEMBLY",
		"background": "res://assets/background_school_hill.png",
		"walk_rect": Rect2(20, 236, 320, 352), # y: 236..588
		"player_start": Vector2(180, 460),
		"bench_rect": Rect2(144, 512, 76, 60),
		"bench_label_pos": Vector2(126, 498),
		"obstacles": [
			Rect2(24, 236, 104, 84),    # classroom annex (left)
			Rect2(236, 236, 104, 92),   # bell tower base (right)
		],
		"lanes": [
			{"name": "SCHOOLHOUSE YARD", "rect": Rect2(0, 236, 360, 352)},
		],
		"area_default": "SCHOOLHOUSE YARD",
		"lantern_radius": 0.0,
		"ambient_pitch": 0.85,
		"gates": [
			{
				"rect": Rect2(20, 496, 52, 66),
				"target": "waterfront",
				"requires": "",
				"label": "TO WATERFRONT",
				"label_pos": Vector2(2, 482),
				"locked_toast": "",
			},
			{
				"rect": Rect2(150, 190, 60, 56),
				"target": "chapel_vault",
				"requires": "",
				"requires_district": "school_hill",
				"label": "CHAPEL VAULT",
				"label_pos": Vector2(120, 174),
				"locked_toast": "The schoolhouse door is barred. Recover all three memories on the hill first.",
			},
		],
		"complete_toast": "The hill remembers.",
		"truth_toast": "The hill remembers. A door beneath the schoolhouse is unlatched.",
		"hint_after_truth": "The hill's truth is recovered. The schoolhouse door leads down to the Chapel Vault.",
	},
	"chapel_vault": {
		"name": "The Chapel Vault",
		"short": "Chapel Vault",
		"kicker": "CHAPEL VAULT // ASSEMBLY",
		"background": "res://assets/background_chapel_vault.png",
		"walk_rect": Rect2(20, 252, 320, 336), # y: 252..588
		"player_start": Vector2(180, 360),
		"bench_rect": Rect2(144, 518, 76, 58),
		"bench_label_pos": Vector2(126, 504),
		"obstacles": [
			Rect2(24, 430, 72, 56),     # left pew
			Rect2(264, 430, 72, 56),    # right pew
		],
		"lanes": [
			{"name": "THE UNDERCROFT", "rect": Rect2(0, 252, 360, 336)},
		],
		"area_default": "THE UNDERCROFT",
		"lantern_radius": 64.0,
		"ambient_pitch": 0.7,
		"gates": [
			{
				"rect": Rect2(292, 500, 44, 62),
				"target": "school_hill",
				"requires": "",
				"label": "TO SCHOOL HILL",
				"label_pos": Vector2(236, 486),
				"locked_toast": "",
			},
		],
		"complete_toast": "The vault has given up its names.",
		"truth_toast": "The ninth name was always yours.",
		"hint_after_truth": "The chapter's truth is recovered. Tap the Memory Bench to read it again.",
	},
}

# Backwards-compatible aliases for the 1.0 waterfront screen.
const WALK_RECT := Rect2(16, 176, 328, 404)
const PLAYER_START := Vector2(180, 466)
const BENCH_RECT := Rect2(146, 506, 80, 62)
const OBSTACLES := [
	Rect2(4, 132, 116, 188),
	Rect2(240, 84, 120, 242),
	Rect2(288, 470, 72, 114),
]

# ---------------------------------------------------------------- fragments

const FRAGMENTS := [
	{
		"id": "bell_rope",
		"district": "waterfront",
		"title": "Cut Bell Rope",
		"area": "School Road",
		"pos": Vector2(128, 250),
		"clue": "The rope was sawn clean from below, at the same hour the water entered Harbor Lane.",
	},
	{
		"id": "chalk_hand",
		"district": "waterfront",
		"title": "Chalk Outline",
		"area": "School Road",
		"pos": Vector2(95, 340),
		"clue": "A child's chalk drawing of the school bell, with three small faces standing beneath it.",
	},
	{
		"id": "vigil_note",
		"district": "waterfront",
		"title": "Vigil Note",
		"area": "School Road",
		"pos": Vector2(205, 245),
		"clue": "Nine names are written in a careful column. The last one has been rubbed out.",
	},
	{
		"id": "ticket",
		"district": "waterfront",
		"title": "Torn Ferry Ticket",
		"area": "Harbor Lane",
		"pos": Vector2(70, 370),
		"clue": "One-way passage from Marrow Bay, dated the night of the flood. The passenger line is blank.",
	},
	{
		"id": "tide_log",
		"district": "waterfront",
		"title": "Tidekeeper's Log",
		"area": "Harbor Lane",
		"pos": Vector2(130, 405),
		"clue": "Low tide 03:12. High tide 03:40. The keeper adds: 'It was not the moon that pulled it.'",
	},
	{
		"id": "bell_note",
		"district": "waterfront",
		"title": "Teacher's Slip",
		"area": "Harbor Lane",
		"pos": Vector2(166, 350),
		"clue": "Lecture cancelled tonight. If the bell rings, take the children to the chapel - not the shore.",
	},
	{
		"id": "lamp_key",
		"district": "waterfront",
		"title": "Chapel Lamp Key",
		"area": "Chapel Row",
		"pos": Vector2(280, 350),
		"clue": "A small brass key cut for the bell-tower door. The chapel lamp was never allowed to go out.",
	},
	{
		"id": "hymn_sheet",
		"district": "waterfront",
		"title": "Hymn Sheet",
		"area": "Chapel Row",
		"pos": Vector2(328, 340),
		"clue": "Beside the last verse someone wrote: 'The water is not here to drown us. It is here to keep them below.'",
	},
	{
		"id": "ferry_note",
		"district": "waterfront",
		"title": "Ferryman's Note",
		"area": "Chapel Row",
		"pos": Vector2(240, 400),
		"clue": "A scribbled line: 'I rang the school bell from the pier because no one else would.'",
	},
	# ---------- District 2: School Hill ----------
	{
		"id": "attendance_ledger",
		"district": "school_hill",
		"title": "Attendance Ledger",
		"area": "School Hill",
		"pos": Vector2(58, 352),
		"clue": "Nine names are checked off for the night drill. The ninth line is underlined twice, as if it was read aloud.",
	},
	{
		"id": "rope_end",
		"district": "school_hill",
		"title": "Bell Rope End",
		"area": "School Hill",
		"pos": Vector2(282, 350),
		"clue": "The other end of the bell rope. The cut is clean - made from inside the bell tower, above the bell.",
	},
	{
		"id": "chalk_map",
		"district": "school_hill",
		"title": "Chalk Map",
		"area": "School Hill",
		"pos": Vector2(180, 300),
		"clue": "A child's chalk map of Marrow Bay: the school hill, the chapel, the steps, and an arrow to the upper ferry landing.",
	},
	{
		"id": "teachers_coat",
		"district": "school_hill",
		"title": "Teacher's Coat",
		"area": "School Hill",
		"pos": Vector2(70, 424),
		"clue": "A coat left on its hook. The pocket holds a whistle and a folded note: 'Count them at the door. Nine must remain.'",
	},
	{
		"id": "fire_drill",
		"district": "school_hill",
		"title": "Fire Drill Slip",
		"area": "School Hill",
		"pos": Vector2(296, 424),
		"clue": "Drill record: all classes clear in eleven minutes. At the bottom, a hand has added: 'except the bell tower.'",
	},
	{
		"id": "rooftop_kite",
		"district": "school_hill",
		"title": "Rooftop Kite",
		"area": "School Hill",
		"pos": Vector2(178, 404),
		"clue": "A kite string tied to a shingle, long enough to reach the belfry. It was used to muffle the clapper.",
	},
	{
		"id": "evac_whistle",
		"district": "school_hill",
		"title": "Evacuation Whistle",
		"area": "School Hill",
		"pos": Vector2(150, 470),
		"clue": "The brass whistle that called the school up the hill. A strip of ribbon is still knotted to its ring.",
	},
	{
		"id": "missing_shoe",
		"district": "school_hill",
		"title": "Missing Shoe",
		"area": "School Hill",
		"pos": Vector2(110, 452),
		"clue": "A child's shoe left at the top of the school steps. Too small for an adult; no one came back for it.",
	},
	{
		"id": "ninth_desk",
		"district": "school_hill",
		"title": "The Ninth Desk",
		"area": "School Hill",
		"pos": Vector2(264, 500),
		"clue": "The desk at the back of the schoolroom is smaller than the others. Inside the lid, a name is carved: yours.",
	},
	# ---------- District 3: The Chapel Vault ----------
	{
		"id": "wax_candle",
		"district": "chapel_vault",
		"title": "Votive Candle",
		"area": "The Undercroft",
		"pos": Vector2(60, 360),
		"clue": "A candle burned down to its base before the altar. It was lit at 03:12 and never relit.",
	},
	{
		"id": "hymn_book",
		"district": "chapel_vault",
		"title": "Torn Hymn Book",
		"area": "The Undercroft",
		"pos": Vector2(300, 360),
		"clue": "The page with the last verse is torn out. In the margin: 'Sing it when the water reaches the steps.'",
	},
	{
		"id": "chapel_register",
		"district": "chapel_vault",
		"title": "Chapel Register",
		"area": "The Undercroft",
		"pos": Vector2(180, 330),
		"clue": "Nine names are entered under 'Vigil, Night of the Tide'. The ninth is written in a different hand - yours.",
	},
	{
		"id": "window_name",
		"district": "chapel_vault",
		"title": "Name in the Glass",
		"area": "The Undercroft",
		"pos": Vector2(76, 278),
		"hidden": true,
		"clue": "One pane of the left window carries a name scratched into the glass: the bell ringer's. It only shows by lantern light.",
	},
	{
		"id": "window_waterline",
		"district": "chapel_vault",
		"title": "Waterline Etching",
		"area": "The Undercroft",
		"pos": Vector2(180, 274),
		"hidden": true,
		"clue": "A line etched across the centre window marks how high the water rose inside the chapel. It stops exactly at the altar step.",
	},
	{
		"id": "window_boat",
		"district": "chapel_vault",
		"title": "Glass Boat",
		"area": "The Undercroft",
		"pos": Vector2(284, 278),
		"hidden": true,
		"clue": "The right window shows a ferry among drowned roofs. A tiny figure stands at the stern, looking up the hill.",
	},
	{
		"id": "brass_key",
		"district": "chapel_vault",
		"title": "Undercroft Key",
		"area": "The Undercroft",
		"pos": Vector2(40, 512),
		"clue": "A brass key labelled 'UNDERCROFT'. The door it fits is the one beneath the altar.",
	},
	{
		"id": "ring_box",
		"district": "chapel_vault",
		"title": "Empty Ring Box",
		"area": "The Undercroft",
		"pos": Vector2(180, 430),
		"clue": "A small box on the front pew, velvet worn where a ring used to sit. Inside the lid: 'For the one who stayed.'",
	},
	{
		"id": "tide_chart",
		"district": "chapel_vault",
		"title": "Tide Chart",
		"area": "The Undercroft",
		"pos": Vector2(252, 512),
		"clue": "A hand-drawn chart of Marrow Bay over nine nights. On the ninth night, someone added: 'The door is opening from below.'",
	},
]

# ---------------------------------------------------------------- memories

const MEMORIES := [
	{
		"id": "school_bell",
		"district": "waterfront",
		"title": "I. The School Bell",
		"fragments": ["bell_rope", "chalk_hand", "bell_note"],
		"text": "At 03:12 the school bell rang across Marrow Bay. It was not an alarm. The children had been told to gather beneath it, and a chalk hand on the lane pointed toward the chapel. Someone had cut the rope even as it swung. The town had a plan for a night it was not supposed to survive.",
	},
	{
		"id": "last_ferry",
		"district": "waterfront",
		"title": "II. The Last Ferry",
		"fragments": ["ticket", "tide_log", "ferry_note"],
		"text": "The last ferry left the pier at 03:20 with no passenger written on its ticket. The ferryman rang the school bell from the water and turned back for the lame and the late. In the keeper's log the tide has no moon behind it. It rose like a held breath - then the harbor went dark.",
	},
	{
		"id": "chapel_lamp",
		"district": "waterfront",
		"title": "III. The Chapel Lamp",
		"fragments": ["lamp_key", "hymn_sheet", "vigil_note"],
		"text": "The chapel kept one lamp burning after the streets flooded. Its key was cut for the bell-tower door. On the hymn sheet, beside the last verse, someone wrote: 'The water is not here to drown us. It is here to keep the hidden ones below.' The vigil was kept by nine names - yours among them.",
	},
	{
		"id": "the_roll_call",
		"district": "school_hill",
		"title": "IV. The Roll Call",
		"fragments": ["attendance_ledger", "teachers_coat", "ninth_desk"],
		"text": "The attendance ledger lists nine names for the night drill. In the schoolhouse the teacher counted them twice at the door. Her coat pocket held a whistle and one instruction: 'Nine must remain.' At the back of the room, the ninth desk has a name carved inside the lid - yours.",
	},
	{
		"id": "the_evacuation",
		"district": "school_hill",
		"title": "V. The Evacuation",
		"fragments": ["chalk_map", "fire_drill", "evac_whistle"],
		"text": "The children's chalk map marks the hill steps, the chapel and the upper landing where the ferry waited. The drill slip says the school cleared in eleven minutes. The whistle that started the climb is still tied to a ribbon. Every name on the roll reached the hill except one; a single shoe was left at the top of the steps.",
	},
	{
		"id": "bell_ringers_name",
		"district": "school_hill",
		"title": "VI. The Bell Ringer's Name",
		"fragments": ["rope_end", "rooftop_kite", "missing_shoe"],
		"text": "The rope was cut from inside the tower. A kite string ran from the clapper to the belfry rail - a child's trick to muffle the bell. The ferryman's note said he rang it from the pier, but the tower bell is the one the town remembers. The ninth desk, the ninth name, the ninth volunteer: the bell ringer was you.",
	},
	{
		"id": "chapel_vigil",
		"district": "chapel_vault",
		"title": "VII. The Chapel Vigil",
		"fragments": ["wax_candle", "hymn_book", "chapel_register"],
		"text": "The vigil candle was lit at 03:12 and burned until dawn. The torn hymn book keeps the verse the town sang while the water climbed: 'Sing it when the water reaches the steps.' In the chapel register, under 'Vigil, Night of the Tide', nine names are written. The ninth is in a different hand - yours.",
	},
	{
		"id": "water_below",
		"district": "chapel_vault",
		"title": "VIII. The Water Below",
		"fragments": ["window_name", "window_waterline", "window_boat"],
		"text": "By lantern light the stained glass gives up what daylight hides. A name is scratched into the left pane - the bell ringer's. A waterline is etched across the centre pane and stops exactly at the altar step. The right pane shows a ferry among drowned roofs, one small figure at the stern, looking up the hill.",
	},
	{
		"id": "door_from_below",
		"district": "chapel_vault",
		"title": "IX. The Door Below",
		"fragments": ["brass_key", "ring_box", "tide_chart"],
		"text": "The brass key is cut for the undercroft door beneath the altar. On the front pew an empty ring box is inscribed 'For the one who stayed.' The tide chart records nine nights of water, and on the ninth someone added: 'The door is opening from below.' The plaque on the key reads: to open it, the tenth candle must be lit.",
	},
]

const TRUTH := {
	"title": "The Night the Water Came",
	"body": "The moon did not pull the tide that night. The people of Marrow Bay called it up themselves, with a bell, a key, and a hymn.\n\nThey had learned that something beneath the harbor was listening - and that it could be held down with water. Nine volunteered to stay below so the rest could leave. The ferry took the children; the chapel kept the lamp; the school bell called them all to higher ground.\n\nBy dawn the streets were empty and the sea was flat. On every map, Marrow Bay became a low-tide rumor.\n\nNow the water is retreating again. The pages you gathered are not a rescue. They are a warning: someone below is remembering the way up.\n\nThe gate below opens in the next tide.",
}

const SCHOOL_TRUTH := {
	"title": "The Ninth Name",
	"body": "The roll was read on the hill while the water climbed Harbor Lane. Nine names answered; eight climbed the steps toward the chapel and the upper landing.\n\nThe ninth stayed to ring the bell. You tied a kite string to the clapper so it would not ring too soon, then cut the rope from inside the tower when the last child was through the gate. The teacher drew a line through your name so no one would come back for you.\n\nAt 03:20 the ferryman looked for you from the pier. You were already below, holding the door the town had sworn to keep shut.\n\nMarrow Bay called the tide to keep the hidden ones down. That night, the hidden one was you.\n\nBut the pages are surfacing again. The ninth name is not a warning. It is an invitation to come up.",
}

const VAULT_TRUTH := {
	"title": "The Invitation",
	"body": "Beneath the chapel, under the altar, the undercroft door has been closed for a generation. The nine who stayed below were not prisoners. They were a seal - nine names that remembered how to hold the water down, and one of them was yours.\n\nThe chapel register does not lie. You lit the vigil candle, you sang the last verse, and when the ferry's lamp passed the drowned roofs you stayed behind the door the town had sworn to keep shut. The glass remembers your name even where the paper was rubbed away.\n\nNine nights is how long the seal holds. On the ninth, the door opens from below, and the tide chart shows the water already climbing the altar steps. The town will call it another flood. It is not a flood. It is the door asking to be answered.\n\nThe pages did not wash up to warn you. They were sent up one at a time, by the ones still below, so the last name would come down and open what they could not.\n\nThe lantern is lit and the tenth candle waits. The invitation is not to drown. It is to remember who you were, and to decide whether the door stays shut.",
}

# ---------------------------------------------------------------- helpers

static func district_ids() -> Array:
	return DISTRICT_ORDER


static func district_by_id(id: String) -> Dictionary:
	return DISTRICTS.get(id, DISTRICTS["waterfront"])


static func fragments_for(district_id: String) -> Array:
	var out: Array = []
	for f in FRAGMENTS:
		if str(f.get("district", "waterfront")) == district_id:
			out.append(f)
	return out


static func memories_for(district_id: String) -> Array:
	var out: Array = []
	for m in MEMORIES:
		if str(m.get("district", "waterfront")) == district_id:
			out.append(m)
	return out


static func truth_for(district_id: String) -> Dictionary:
	if district_id == "school_hill":
		return SCHOOL_TRUTH
	if district_id == "chapel_vault":
		return VAULT_TRUTH
	return TRUTH


static func area_name(district_id: String, pos: Vector2) -> String:
	var d: Dictionary = district_by_id(district_id)
	for lane in d["lanes"]:
		if (lane["rect"] as Rect2).has_point(pos):
			return str(lane["name"])
	return str(d["area_default"])


static func gates_for(district_id: String) -> Array:
	return district_by_id(district_id).get("gates", [])


static func gate_for(district_id: String) -> Dictionary:
	var gs: Array = gates_for(district_id)
	if gs.is_empty():
		return {}
	return gs[0]


static func lantern_radius(district_id: String) -> float:
	return float(district_by_id(district_id).get("lantern_radius", 0.0))