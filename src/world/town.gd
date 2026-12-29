## The town square: eight shops round a fountain, four gardens and the ways out. The model and its
## collision shapes were made together.
class_name TownArea
extends Area

const SCENE := preload("res://assets/town/town.glb")
const LAYOUT := "res://assets/town/layout.json"


func _ready() -> void:
	var town := SCENE.instantiate()
	add_child(town)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	spawn = Vector2(0, 8.0)  # south of the fountain
	overview_centre = Vector3(0, 0, 0)
	overview_distance = 80.0
	start_view = Vector3(0.37, 0.5, 12.0)  # high enough to see over the market stalls
	for i in layout.buildings.size():
		var boxes: Array = layout.buildings[i].map(func(b: Array) -> AABB:  # [x0, x1, z0, z1, y0, y1]
			return AABB(Vector3(b[0], b[4], b[2]), Vector3(b[1] - b[0], b[5] - b[4], b[3] - b[2])))
		var meshes := town.find_child("shop_%d" % i, true, false).find_children("*", "MeshInstance3D", true, false)
		buildings.append({"boxes": boxes, "meshes": meshes, "cut": false})
	doors = [{"at": Vector2(-6.05, -12.45), "to": "cafe", "spawn": Vector2(1.6, 4.0), "facing": PI, "label": "enter the coffee shop"}]
	add_light(Vector3(-0.85, 0.55, 0), Color("a9e0e6"))
