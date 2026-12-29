## The town square: eight shops in a ring round a fountain, four gardens and the ways out. The model, its
## collision shapes and the places of its lamps were made together.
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
	start_view = Vector3(0.37, 0.36, 15.0)  # low and far enough to take in the shops' roofs
	look_height = 2.2
	for i in layout.buildings.size():
		var shop: Dictionary = layout.buildings[i]
		var frame := Transform3D(Basis(Vector3.UP, shop.turn), Vector3(shop.at[0], 0, shop.at[1]))
		var boxes: Array = shop.boxes.map(func(b: Array) -> AABB:  # [x0, x1, z0, z1, y0, y1]
			return AABB(Vector3(b[0], b[4], b[2]), Vector3(b[1] - b[0], b[5] - b[4], b[3] - b[2])))
		var meshes := town.find_child("shop_%d" % i, true, false).find_children("*", "MeshInstance3D", true, false)
		buildings.append({"frame": frame, "boxes": boxes, "meshes": meshes, "cut": false})
	doors = [{"at": Vector2(-5.21, -14.43), "to": "cafe", "spawn": Vector2(1.6, 4.0), "facing": PI, "label": "enter the coffee shop"}]
	var daylight := Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(Vector3(at[0], at[1], at[2]), Color("ffb35c"), 4.5, 0.0, 1.6)
	add_child(daylight)
