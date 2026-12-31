## Sproutsong Farm: Grandpa Moss's farm on its own island, as big as the town square. A stream runs
## from the windmill hill round the ancient tree's islet and off the front. The player learns here and
## plants at home, so its crops are only scenery. The ground, the collision shapes and the places of the
## models that stand on it were made together.
class_name FarmArea
extends IslandArea

const SCENE := preload("res://assets/sproutsong/farm.glb")
const LAYOUT := "res://assets/sproutsong/layout.json"
const HOUSE := 0         # places among the buildings
const TREE := 1
const MILL := 4
const WHEEL_HOUSE := 5

var _chimes: Array[Node3D] = []  # each hung from its own point, to swing
var _notes: Array[Node3D] = []
var _hens: Array[Node3D] = []
var _sheep: Array[Node3D] = []
var _hill: Dictionary  # the windmill's: how high it is, place by place, and its path
var _sails: Node3D
var _wheel: Node3D


func _ready() -> void:
	var farm := SCENE.instantiate()
	add_child(farm)
	add_floors(farm)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	rim = _line(layout.rim)
	holes = layout.holes.map(_line)
	seats = layout.seats
	_hill = layout.hill
	_stand(farm, layout.models)
	add_buildings(farm, layout.buildings, "cut_%d")  # the houses and the trees
	_pour(farm)
	_strew(layout.strewn)
	for i in layout.chimes.size():
		_chimes.append(_hang(farm, "chime%d" % i, _point(layout.chimes[i]), TREE))
	for i in layout.notes.size():
		_notes.append(_hang(farm, "note%d" % i, _point(layout.notes[i]), TREE))
	_sails = _turning("sails", _point(layout.sails), MILL)
	_wheel = _turning("paddles", _point(layout.wheel), WHEEL_HOUSE)  # the water wheel's
	for at: Array in layout.hens:
		_hens.append(_animal("hen", at))
	for at: Array in layout.sheep:
		_sheep.append(_animal("sheep", at))
	_light_the_hearth(_point(layout.smoke), HOUSE)
	spawn = Vector2(layout.arrive[0], layout.arrive[1])
	start_view = Vector3(-1.1, 0.45, 15.0)
	look_height = 1.8
	doors = [{"at": Vector2(layout.gate[0], layout.gate[1]), "to": "town", "spawn": TownArea.FROM_FARM,
		"facing": -PI / 2, "label": "go to the square"}]
	daylight = Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(_point(at), Color("ffb35c"), 3.8, 0.0, 1.4)
	add_child(daylight)
	add_townsfolk("farm")


## The windmill's hill is climbed by its path: its ground is a grid of heights, and walls keep
## everyone to the path and the top.
func floor_height(p: Vector2) -> float:
	var cell: Vector2 = (p - Vector2(_hill.from[0], _hill.from[1])) / float(_hill.step)
	var cols := int(_hill.cols)
	if cell.x < 0.0 or cell.y < 0.0 or cell.x >= cols - 1 or cell.y >= int(_hill.rows) - 1:
		return super(p)
	var at := Vector2i(cell)
	var t := cell - Vector2(at)
	var i := at.y * cols + at.x
	var h: Array = _hill.heights
	var height := lerpf(lerpf(h[i], h[i + 1], t.x), lerpf(h[i + cols], h[i + cols + 1], t.x), t.y)
	return maxf(height, super(p))


## A hen or a sheep at [x, z, facing], on a point of its own to move about.
func _animal(called: String, at: Array) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(at[0], 0, at[1])
	pivot.rotation.y = at[2]
	add_child(pivot)
	pivot.add_child(_model(called))
	return pivot


## Gives a part of the ground's model a point to turn about. The model keeps what is low in it apart
## from the rest, so there may be two pieces. Those of a building are hidden with it.
func _hang(model: Node, part: String, at: Vector3, building := -1) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	add_child(pivot)
	for holder: String in ["cut_", "base_"]:
		var piece: Node3D = model.find_child(holder + part, true, false)
		if not piece:
			continue
		if building >= 0:
			for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
				if mesh not in buildings[building].meshes:
					buildings[building].meshes.append(mesh)
		piece.reparent(pivot)
	return pivot


## The farm is busy: the chimes swing and the notes drift, the sails and the wheel go round, the hens
## peck and the sheep look about.
func _process(delta: float) -> void:
	_time += delta
	_smoke()
	for i in _chimes.size():
		_chimes[i].rotation = Vector3(sin(_time * 1.3 + i * 2.0) * 0.07, 0, sin(_time * 1.1 + i) * 0.07)
	for i in _notes.size():
		_notes[i].position.y += cos(_time * 1.2 + i * 1.7) * 0.22 * delta
		_notes[i].rotation.y += delta * (0.6 if i % 2 else -0.5)
	_sails.rotation.z += delta * 0.45
	_wheel.rotation.x -= delta * 0.7  # its foot goes with the stream, to the front
	for i in _hens.size():
		var busy := maxf(0.0, sin(_time * 0.9 + i * 2.3))  # pecking comes in bouts
		_hens[i].rotation.x = busy * absf(sin(_time * 7.0 + i)) * 0.45
	for i in _sheep.size():  # its head is the model's, so the whole of it looks about
		(_sheep[i].get_child(0) as Node3D).rotation.y = sin(_time * 0.35 + i * 2.1) * 0.16
