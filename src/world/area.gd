## A place the player can walk in. Subclasses build the scenery and fill in these.
class_name Area
extends Node3D

var circles: Array = []  # [x, z, radius]
var rects: Array = []    # [x0, x1, z0, z1]
var room: Array = [0, 0, 0, 0]
var seats: Array = []    # [x, z, facing, height]
var taken := {}          # seat index -> true
## {"at": Vector2, "to": area name, "spawn": Vector2, "facing": float, "label": String}
var doors: Array[Dictionary] = []
## {"at": Vector2, "name": String, "file": path to the character's data}
var people: Array[Dictionary] = []
var spawn := Vector2.ZERO
var yaw_limits := Vector2(-PI, PI)
var overview_centre := Vector3.ZERO
var overview_distance := 28.0  # how far Tab pulls the camera back
var start_view := Vector3(0.42, 0.6, 9.0)  # the camera's turn, tilt and distance on arriving
## {"boxes": Array of AABB, "meshes": Array of MeshInstance3D (all but the base), "cut": bool}
var buildings: Array[Dictionary] = []


func pushed_out(p: Vector2) -> Vector2:
	return Walking.pushed_out(p, circles, rects, room)


## Cuts a building down to its base while it stands between `from` (the player) and `to` (the camera).
func clear_view(from: Vector3, to: Vector3) -> void:
	for building in buildings:
		var hides: bool = building.boxes.any(func(box: AABB) -> bool:
			return box.has_point(to) or box.intersects_segment(from, to) != null)
		if hides != building.cut:
			building.cut = hides
			for mesh: MeshInstance3D in building.meshes:
				mesh.visible = not hides


func add_character(character: Character, at: Vector3, facing: float) -> void:
	character.position = at
	character.rotation.y = facing
	add_child(character)


func add_light(sun_angle: Vector3, background: Color) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = background
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cfc6e6")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.4
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = sun_angle
	sun.light_color = Color("fff0d6")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
