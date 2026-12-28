## The town square: the coffee shop, your house, a cobbled road and the fountain. The model and its
## collision shapes were made together.
class_name TownArea
extends Area

const SCENE := preload("res://assets/town/town.glb")
const LAYOUT := "res://assets/town/layout.json"


func _ready() -> void:
	add_child(SCENE.instantiate())
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	spawn = Vector2(0, 1.0)
	yaw_limits = Vector2(-0.9, 0.9)  # the buildings stay at the back
	overview_centre = Vector3(0, 0.3, -1)
	doors = [{"at": Vector2(-4, -3.1), "to": "cafe", "spawn": Vector2(1.6, 4.0), "facing": PI, "label": "enter the coffee shop"}]
	add_light(Vector3(-0.85, 0.55, 0), Color("9fc4e8"))
