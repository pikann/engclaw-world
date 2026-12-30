## The outside of the player's home: a wooden cottage on its own small island in the sky, with a fence
## round the edge and a gate to the town square. Homes are kept off the square, where everyone meets.
## The model and its collision shapes were made together.
class_name YardArea
extends Area

const SCENE := preload("res://assets/yard/yard.glb")
const LAYOUT := "res://assets/yard/layout.json"
const DOOR := Vector2(0, -0.45)  # the cottage's front door
const GATE := Vector2(0, 8.8)    # inside the gate, the way to the square
const AT_DOOR := Vector2(0, 0.3)  # where the player stands on arriving from inside, or by the Home button


func _ready() -> void:
	var yard := SCENE.instantiate()
	add_child(yard)
	add_floors(yard)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	rim = PackedVector2Array(layout.rim.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))
	seats = layout.seats
	add_buildings(yard, layout.buildings, "cut_%d")  # the cottage and its trees
	spawn = AT_DOOR
	start_view = Vector3(0.3, 0.42, 13.0)
	look_height = 1.4
	doors = [{"at": DOOR, "to": "home", "spawn": Vector2(0.3, 1.5), "facing": PI, "label": "go inside"},
		{"at": GATE, "to": "town", "spawn": Vector2(0, 8.0), "facing": PI, "label": "go to the square"}]
	var daylight := Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(Vector3(at[0], at[1], at[2]), Color("ffb35c"), 3.8, 0.0, 1.4)
	add_child(daylight)
