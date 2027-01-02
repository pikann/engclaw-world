## The knights' barracks on its own island: the keep on its terrace, the training yard, the spell circle
## where idioms are registered with Ivy, the bunkhouse, the forge and the archery range. The ground, the
## collision shapes and the places of the models that stand on it were made together.
class_name BarracksArea
extends IslandArea

const SCENE := preload("res://assets/barracks/barracks.glb")
const LAYOUT := "res://assets/barracks/layout.json"
const FORGE_DOOR := Vector2(11.1, 10.35)  # before the door of the blue-roofed house by the lean-to
const FOREST_GATE := Vector2(-18.9, -1.0)  # before the wooden gate on the west side, the way to Hushwood
const FROM_FOREST := Vector2(-17.5, -1.0)
const CAMPFIRE := Vector3(10.0, 0.08, -4.3)
const POT_FIRE := Vector3(12.1, 0.03, -3.0)
const FURNACE := Vector3(14.7, 0.82, 10.75)
const FORGE := 3  # the forge, among the buildings that give way to the camera
const LAMP_ROOM := 0.9    # how near the camera's line a lamp hides who is there
const CROWN_ROOM := 1.7   # and a full-grown tree


## The town fountain's floating crystal, on its own over the spell circle's pedestal.
class Crystal extends Fountain:
	func _ready() -> void:
		_add_crystal()
		set_dusk(0.0)


var _terrace: PackedVector2Array
var _stair: Array  # up to the terrace: half its width, where its foot is, where its head is
var _height := 0.0  # of the terrace
var _dais: Dictionary  # the spell circle: its middle, its steps and where its crystal floats


func _ready() -> void:
	var barracks := SCENE.instantiate()
	add_child(barracks)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	rim = _line(layout.rim)
	seats = layout.seats
	_terrace = _line(layout.terrace.poly)
	_stair = layout.terrace.stair
	_height = layout.terrace.h
	_dais = layout.dais
	_stand(barracks, layout.models)
	for model: Array in layout.models:  # [name, x, y, z, turn, scale, building]
		if String(model[0]).ends_with("tree") or String(model[0]).ends_with("pine"):
			posts.append(Vector3(model[1], model[3], CROWN_ROOM * float(model[5])))
	add_buildings(barracks, layout.buildings, "cut_%d")
	_strew(layout.strewn)
	_light_the_hearth(_point(layout.smoke), 0)
	_light_the_fires(barracks)
	spawn = Vector2(17.4, 1.0)  # inside the gate, the yard ahead
	start_view = Vector3(1.45, 0.42, 17.0)
	look_height = 2.0
	doors = [{"at": Vector2(20.2, 1.0), "to": "town", "spawn": TownArea.FROM_BARRACKS, "facing": PI / 2,
			"label": "go to the square"},
		{"at": FORGE_DOOR, "to": "forge", "facing": PI, "label": "enter the forge"},
		{"at": FOREST_GATE, "to": "forest", "facing": PI, "label": "go to Hushwood"}]
	daylight = Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(_point(at), Color("ffb35c"), 4.0, 0.0, 1.5)
		posts.append(Vector3(at[0], at[2], LAMP_ROOM))
	_float_crystal()
	add_child(daylight)
	add_townsfolk("barracks")


## The model's still flames give way to moving ones: the campfire, the fire under the pot beside it,
## and the forge's furnace, whose flames go out of sight with the forge.
func _light_the_fires(barracks: Node) -> void:
	for mesh: MeshInstance3D in barracks.find_children("s_fire*", "MeshInstance3D", true, false):
		mesh.queue_free()
		for building: Dictionary in buildings:
			building.meshes.erase(mesh)
	# [where, how big, smoking, which building it is in]
	for one: Array in [[CAMPFIRE, 0.62, true, -1], [POT_FIRE, 0.22, false, -1], [FURNACE, 0.38, false, FORGE]]:
		var fire := Campfire.new(one[2])
		fire.position = one[0]
		fire.scale = Vector3.ONE * float(one[1])
		add_child(fire)
		if one[3] >= 0:
			buildings[one[3]].meshes.append_array(fire.flames())


## Where the player stands on leaving the forge, and which way they look, as TownArea.outside gives it.
static func outside_the_forge() -> Dictionary:
	return {"at": FORGE_DOOR + Vector2(0, 1.0), "facing": 0.0}


## A crystal over the spell circle, brighter as the evening comes, and its light.
func _float_crystal() -> void:
	var at := Vector2(_dais.at[0], _dais.at[1])
	var crystal := Crystal.new()
	crystal.position = Vector3(at.x, float(_dais.crystal) + 0.08 - Fountain.FLOATS_AT, at.y)
	add_child(crystal)
	daylight.turned.connect(crystal.set_dusk)
	daylight.add_lamp(Vector3(at.x, float(_dais.crystal) + 0.9, at.y), Color("63c8ff"), 6.0, 0.35, 2.0)


## The terrace under the keep and the stairs up to it, and the steps of the spell circle.
func floor_height(p: Vector2) -> float:
	var out := p.distance_to(Vector2(_dais.at[0], _dais.at[1]))
	for i in range(_dais.steps.size() - 1, -1, -1):
		if out < float(_dais.steps[i][0]):
			return float(_dais.steps[i][1])
	var foot := float(_stair[1])
	var head := float(_stair[2])
	if absf(p.x) < float(_stair[0]) and p.y <= foot and p.y > head:
		return _height * clampf((foot - p.y) / (foot - head), 0.0, 1.0)
	return _height if Geometry2D.is_point_in_polygon(p, _terrace) else 0.0


func _process(delta: float) -> void:
	_time += delta
	_smoke()
