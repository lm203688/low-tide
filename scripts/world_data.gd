extends RefCounted
## Static design data for "Hidden Ones: Low Tide" (vertical slice).
## Everything the game and the tests share lives here; no engine nodes.

const TITLE := "THE HIDDEN ONES: LOW TIDE"
const BASE_SIZE := Vector2(360, 640)
const WALK_RECT := Rect2(16, 176, 328, 404) # y: 176..580
const PLAYER_START := Vector2(180, 466)
const BENCH_RECT := Rect2(146, 506, 80, 62)

# Obstacles are tested against the player's feet, not the full sprite.
const OBSTACLES := [
	Rect2(4, 132, 116, 188),    # school + bell tower
	Rect2(240, 84, 120, 242),   # chapel + steeple
	Rect2(288, 470, 72, 114),   # ferry hut
]

const FRAGMENTS := [
	{
		"id": "bell_rope",
		"title": "Cut Bell Rope",
		"area": "School Road",
		"pos": Vector2(128, 250),
		"clue": "The rope was sawn clean from below, at the same hour the water entered Harbor Lane.",
	},
	{
		"id": "chalk_hand",
		"title": "Chalk Outline",
		"area": "School Road",
		"pos": Vector2(95, 340),
		"clue": "A child's chalk drawing of the school bell, with three small faces standing beneath it.",
	},
	{
		"id": "vigil_note",
		"title": "Vigil Note",
		"area": "School Road",
		"pos": Vector2(205, 245),
		"clue": "Nine names are written in a careful column. The last one has been rubbed out.",
	},
	{
		"id": "ticket",
		"title": "Torn Ferry Ticket",
		"area": "Harbor Lane",
		"pos": Vector2(70, 370),
		"clue": "One-way passage from Marrow Bay, dated the night of the flood. The passenger line is blank.",
	},
	{
		"id": "tide_log",
		"title": "Tidekeeper's Log",
		"area": "Harbor Lane",
		"pos": Vector2(130, 405),
		"clue": "Low tide 03:12. High tide 03:40. The keeper adds: 'It was not the moon that pulled it.'",
	},
	{
		"id": "bell_note",
		"title": "Teacher's Slip",
		"area": "Harbor Lane",
		"pos": Vector2(166, 350),
		"clue": "Lecture cancelled tonight. If the bell rings, take the children to the chapel - not the shore.",
	},
	{
		"id": "lamp_key",
		"title": "Chapel Lamp Key",
		"area": "Chapel Row",
		"pos": Vector2(280, 350),
		"clue": "A small brass key cut for the bell-tower door. The chapel lamp was never allowed to go out.",
	},
	{
		"id": "hymn_sheet",
		"title": "Hymn Sheet",
		"area": "Chapel Row",
		"pos": Vector2(328, 340),
		"clue": "Beside the last verse someone wrote: 'The water is not here to drown us. It is here to keep them below.'",
	},
	{
		"id": "ferry_note",
		"title": "Ferryman's Note",
		"area": "Chapel Row",
		"pos": Vector2(240, 400),
		"clue": "A scribbled line: 'I rang the school bell from the pier because no one else would.'",
	},
]

const MEMORIES := [
	{
		"id": "school_bell",
		"title": "I. The School Bell",
		"fragments": ["bell_rope", "chalk_hand", "bell_note"],
		"text": "At 03:12 the school bell rang across Marrow Bay. It was not an alarm. The children had been told to gather beneath it, and a chalk hand on the lane pointed toward the chapel. Someone had cut the rope even as it swung. The town had a plan for a night it was not supposed to survive.",
	},
	{
		"id": "last_ferry",
		"title": "II. The Last Ferry",
		"fragments": ["ticket", "tide_log", "ferry_note"],
		"text": "The last ferry left the pier at 03:20 with no passenger written on its ticket. The ferryman rang the school bell from the water and turned back for the lame and the late. In the keeper's log the tide has no moon behind it. It rose like a held breath - then the harbor went dark.",
	},
	{
		"id": "chapel_lamp",
		"title": "III. The Chapel Lamp",
		"fragments": ["lamp_key", "hymn_sheet", "vigil_note"],
		"text": "The chapel kept one lamp burning after the streets flooded. Its key was cut for the bell-tower door. On the hymn sheet, beside the last verse, someone wrote: 'The water is not here to drown us. It is here to keep the hidden ones below.' The vigil was kept by nine names - yours among them.",
	},
]

const TRUTH := {
	"title": "The Night the Water Came",
	"body": "The moon did not pull the tide that night. The people of Marrow Bay called it up themselves, with a bell, a key, and a hymn.\n\nThey had learned that something beneath the harbor was listening - and that it could be held down with water. Nine volunteered to stay below so the rest could leave. The ferry took the children; the chapel kept the lamp; the school bell called them all to higher ground.\n\nBy dawn the streets were empty and the sea was flat. On every map, Marrow Bay became a low-tide rumor.\n\nNow the water is retreating again. The pages you gathered are not a rescue. They are a warning: someone below is remembering the way up.\n\nThe gate below opens in the next tide.",
}