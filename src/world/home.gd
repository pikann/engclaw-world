## The player's first home: a small attic room. The model and its collision shapes were made together.
## Its furniture is not part of it: the player arranges that (see Furnishings).
class_name HomeArea
extends Area

const SCENE := preload("res://assets/home/home.glb")
const LAYOUT := "res://assets/home/layout.json"
const DOOR := Vector2(0.3, 2.3)  # the open side of the room
const DAY := {"angle": Vector3(-0.95, 0.5, 0), "sky": Color("2b2233"), "ambient": Color("cfc6e6"), "ambient_energy": 0.55,
	"white": 1.4, "sun": Color("fff0d6"), "sun_energy": 1.0, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.0}
const EVENING := {"sky": Color("120e22"), "ambient": Color("7d72b4"), "ambient_energy": 0.34, "white": 1.4,
	"sun": Color("8fa2ff"), "sun_energy": 0.2, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.7}


func _ready() -> void:
	var room_model := SCENE.instantiate()
	add_child(room_model)
	add_floors(room_model)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	spawn = Vector2(0.3, 0.6)
	yaw_limits = Vector2(-0.45, 0.6)  # the back wall stays behind, the bed's wall to the side
	start_view = Vector3(0.12, 0.56, 10.6)
	doors = [{"at": DOOR, "to": "yard", "spawn": YardArea.AT_DOOR, "facing": 0.0, "label": "go outside"}]
	daylight = Daylight.new(DAY, EVENING)
	# the string lights; [where, colour, by day, by evening]
	for spot: Array in [[Vector3(-1.4, 2.2, -1.2), "ffc98a", 0.4, 1.0],
			[Vector3(1.4, 2.2, -1.2), "ffc98a", 0.4, 1.0], [Vector3(0.3, 2.0, 1.2), "ffd29a", 0.2, 1.0]]:
		daylight.add_lamp(spot[0], Color(spot[1]), 3.0, spot[2], spot[3])
	darken_windows_at_night(daylight, room_model)
	add_child(daylight)
