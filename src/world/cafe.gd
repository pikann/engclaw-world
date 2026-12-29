## The coffee shop. The model and its collision shapes were made together.
class_name CafeArea
extends Area

const SCENE := preload("res://assets/cafe/cafe.glb")
const LAYOUT := "res://assets/cafe/layout.json"
const DOOR := Vector2(1.6, 5.2)  # the open side of the room
const DAY := {"angle": Vector3(-0.95, 0.55, 0), "sky": Color("2b2233"), "ambient": Color("cfc6e6"), "ambient_energy": 0.55,
	"white": 1.4, "sun": Color("fff0d6"), "sun_energy": 1.05, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.0}
const EVENING := {"sky": Color("120e22"), "ambient": Color("7d72b4"), "ambient_energy": 0.34, "white": 1.4,
	"sun": Color("8fa2ff"), "sun_energy": 0.2, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.7}
const NIGHT_SKY := Color("26306b")  # what the windows show after dark


func _ready() -> void:
	var room_model := SCENE.instantiate()
	add_child(room_model)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	spawn = Vector2(1.6, 4.0)
	yaw_limits = Vector2(-0.3, 1.3)  # the two walls must stay behind
	overview_centre = Vector3(0, 0.3, 0)
	doors = [{"at": DOOR, "to": "town", "spawn": Vector2(-4.65, -13.31), "facing": 0.47, "label": "go outside"}]
	var daylight := Daylight.new(DAY, EVENING)
	# warm pools of light: the string lights, the counter and the fire; [where, colour, by day, by evening]
	for spot: Array in [[Vector3(-4.0, 2.2, -4.3), "ffc27a", 0.8, 1.7], [Vector3(0.8, 2.3, -4.6), "ffc98a", 0.6, 1.4],
			[Vector3(5.0, 2.3, -4.6), "ffc98a", 0.6, 1.4], [Vector3(-4.0, 2.0, -1.6), "ffc27a", 0.5, 1.2],
			[Vector3(-6.0, 0.8, 2.5), "ff8a3a", 1.3, 2.4], [Vector3(0.6, 2.0, 0.0), "ffd29a", 0.45, 1.3],
			[Vector3(4.6, 2.0, 0.2), "ffd29a", 0.45, 1.3], [Vector3(0.8, 2.4, 3.6), "ffc98a", 0.0, 1.1]]:  # by the door
		daylight.add_lamp(spot[0], Color(spot[1]), 3.4, spot[2], spot[3])
	daylight.turned.connect(_darken_windows.bind(_windows(room_model)))
	add_child(daylight)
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


## The panes of sky in the windows, given a material of their own so it can change with the hour.
func _windows(model: Node) -> Array[StandardMaterial3D]:
	var panes: Array[StandardMaterial3D] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if material and material.resource_name == "sky":
				var own: StandardMaterial3D = material.duplicate()
				own.set_meta("by_day", [own.albedo_color, own.emission])
				mesh.set_surface_override_material(i, own)
				panes.append(own)
	return panes


func _darken_windows(dusk: float, panes: Array[StandardMaterial3D]) -> void:
	for pane in panes:
		var by_day: Array = pane.get_meta("by_day")
		pane.albedo_color = by_day[0].lerp(NIGHT_SKY, dusk)
		pane.emission = by_day[1].lerp(NIGHT_SKY, dusk)
