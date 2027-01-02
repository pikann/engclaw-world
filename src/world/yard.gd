## The outside of the player's home on its own small island in the sky, with a fence round the edge and a
## gate to the town square: at first a wooden cottage, or the house they have (see Houses). Homes are kept
## off the square, where everyone meets. The models and their collision shapes were made together.
class_name YardArea
extends Area

const SCENE := "res://assets/yard/yard.glb"  # the island with the cottage on it
const LAYOUT := "res://assets/yard/layout.json"
const DOOR := Vector2(0, -0.45)  # the cottage's front door
const GATE := Vector2(0, 8.8)    # inside the gate, the way to the square
const GROWN := [0.0, 2.8, 5.6]   # how much further out the fence and gate are on a widened island, see Estate
const AT_DOOR := Vector2(0, 0.3)  # where the player stands on arriving from inside, or by the Home button


func _ready() -> void:
	var own := Houses.of(house, "yard")
	daylight = Daylight.new()
	# a house that is bought stands on the bare island as a model of its own
	var parts: Array = own.get("parts", [[SCENE, LAYOUT]]).duplicate()
	parts[0] = parts[0].map(_widened)  # the first is the island itself
	for part: Array in parts:
		_lay(part[0], part[1])
	marks = own.get("marks", {})
	var door := Houses.point(own, "door", DOOR)
	spawn = Houses.point(own, "arrive", AT_DOOR)
	var view: Array = own.get("view", [0.3, 0.42, 13.0])  # a tall house is seen from further off
	start_view = Vector3(view[0], view[1], view[2])
	look_height = own.get("look_height", 1.4)
	var inside := Houses.of(house, "home")
	var gate := GATE + Vector2(0, GROWN[island])
	doors = [{"at": door, "to": "home", "spawn": Houses.point(inside, "arrive", Vector2(0.3, 1.5)),
			"facing": deg_to_rad(inside.get("arrive_facing", 180.0)), "label": "go inside"},
		{"at": gate, "to": "town", "spawn": Vector2(0, 8.0), "facing": PI, "label": "go to the square"}]
	add_child(daylight)


## The island's model or layout at its present width: "yard.glb" becomes "yard_1.glb".
func _widened(file: String) -> String:
	return file if island == 0 else "%s_%d.%s" % [file.get_basename(), island, file.get_extension()]


## Puts down a model with what its layout says of it.
func _lay(model: String, layout_file: String) -> void:
	var scenery := (load(model) as PackedScene).instantiate()
	add_child(scenery)
	add_floors(scenery)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout_file))
	circles.append_array(layout.get("circles", []))
	rects.append_array(layout.get("rects", []))
	seats.append_array(layout.get("seats", []))
	room = layout.get("room", room)
	if layout.has("rim"):
		rim = PackedVector2Array(layout.rim.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))
	add_buildings(scenery, layout.get("buildings", []), "cut_%d")  # the house and its trees
	for at: Array in layout.get("lamps", []):
		daylight.add_lamp(Vector3(at[0], at[1], at[2]), Color("ffb35c"), 3.8, 0.0, 1.4)
