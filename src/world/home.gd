## The inside of the player's home: at first a small attic room, or that of the house they have (see
## Houses). The model and its collision shapes were made together. Its furniture is not part of it: the
## player arranges that (see Furnishings).
class_name HomeArea
extends Area

const SCENE := preload("res://assets/home/home.glb")
const LAYOUT := "res://assets/home/layout.json"
const DOOR := Vector2(0.3, 2.3)  # the open side of the room
## The attic's string lights: [x, y, z, colour, by day, by evening]
const LAMPS := [[-1.4, 2.2, -1.2, "ffc98a", 0.4, 1.0], [1.4, 2.2, -1.2, "ffc98a", 0.4, 1.0], [0.3, 2.0, 1.2, "ffd29a", 0.2, 1.0]]
const DAY := {"angle": Vector3(-0.95, 0.5, 0), "sky": Color("2b2233"), "ambient": Color("cfc6e6"), "ambient_energy": 0.55,
	"white": 1.4, "sun": Color("fff0d6"), "sun_energy": 1.0, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.0}
const EVENING := {"sky": Color("120e22"), "ambient": Color("7d72b4"), "ambient_energy": 0.34, "white": 1.4,
	"sun": Color("8fa2ff"), "sun_energy": 0.2, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.7}


func _ready() -> void:
	var own := Houses.of(house, "home")
	var scene: PackedScene = load(own.model) if own else SCENE
	var room_model := scene.instantiate()
	add_child(room_model)
	add_floors(room_model)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(own.get("layout", LAYOUT)))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	furnish_room = layout.get("furnish_room", [])
	seats = layout.seats
	marks = own.get("marks", {})
	spawn = Houses.point(own, "spawn", Vector2(0.3, 0.6))
	var turn: Array = own.get("turn", [-0.45, 0.6])  # the walls stay behind and to the side
	yaw_limits = Vector2(turn[0], turn[1])
	var view: Array = own.get("view", [0.12, 0.56, 10.6])
	start_view = Vector3(view[0], view[1], view[2])
	var yard := Houses.of(house, "yard")
	doors = [{"at": Houses.point(own, "door", DOOR), "to": "yard", "spawn": Houses.point(yard, "arrive", YardArea.AT_DOOR),
		"facing": 0.0, "label": "go outside"}]
	daylight = Daylight.new(DAY, EVENING)
	for lamp: Array in layout.get("lamps", LAMPS):
		daylight.add_lamp(Vector3(lamp[0], lamp[1], lamp[2]), Color(lamp[3]), 3.0, lamp[4], lamp[5])
	darken_windows_at_night(daylight, room_model)
	add_child(daylight)
	add_storeys(room_model, layout)
