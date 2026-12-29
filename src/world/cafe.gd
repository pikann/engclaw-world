## The coffee shop. The model and its collision shapes were made together.
class_name CafeArea
extends Area

const SCENE := preload("res://assets/cafe/cafe.glb")
const LAYOUT := "res://assets/cafe/layout.json"
const DOOR := Vector2(1.6, 5.2)  # the open side of the room


func _ready() -> void:
	add_child(SCENE.instantiate())
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	spawn = Vector2(1.6, 4.0)
	yaw_limits = Vector2(-0.3, 1.3)  # the two walls must stay behind
	overview_centre = Vector3(0, 0.3, 0)
	doors = [{"at": DOOR, "to": "town", "spawn": Vector2(-6.05, -11.2), "facing": 0.0, "label": "go outside"}]
	add_light(Vector3(-0.95, 0.55, 0), Color("2b2233"))
	# warm pools of light: the string lights, the counter and the fire
	for spot: Array in [[Vector3(-4.0, 2.2, -4.3), "ffc27a", 0.8], [Vector3(0.8, 2.3, -4.6), "ffc98a", 0.6],
			[Vector3(5.0, 2.3, -4.6), "ffc98a", 0.6], [Vector3(-4.0, 2.0, -1.6), "ffc27a", 0.5],
			[Vector3(-6.0, 0.8, 2.5), "ff8a3a", 1.3], [Vector3(0.6, 2.0, 0.0), "ffd29a", 0.45],
			[Vector3(4.6, 2.0, 0.2), "ffd29a", 0.45]]:
		var lamp := OmniLight3D.new()
		lamp.position = spot[0]
		lamp.light_color = Color(spot[1])
		lamp.light_energy = spot[2]
		lamp.omni_range = 3.4
		add_child(lamp)
	add_character(Character.make(Character.BARISTA), Vector3(-3.7, 0.32, -4.12), 0.2)
	people = [{"at": Vector2(-3.7, -4.12), "name": "Mia", "file": "res://data/npcs/mia.json"}]
	# a few guests, so the room does not feel empty
	for i in [1, 4, 9, 14, 20, 25]:
		if i >= seats.size():
			continue
		var guest := Character.make(Character.PLAYER, Color.from_hsv(fmod(i * 0.17, 1.0), 0.3, 1.0))
		add_child(guest)
		guest.sit_on(seats[i])
		taken[i] = true
