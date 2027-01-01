## A chibi character. The player and everyone else are made in the same way: one body, wearing the
## parts their look names (see Looks), with its face, size and colours. All share the animations.
## The model's colours are repainted here to sit with the town.
class_name Character
extends Node3D

const FOLDER := "res://assets/characters/"
const BODY := preload(FOLDER + "body.glb")
const THINGS_MODEL := preload(FOLDER + "held.glb")  # one mesh for each thing to hold
const WEAPONS_MODEL := preload(FOLDER + "weapons.glb")  # and for each weapon
const SHADER := preload("res://src/world/character.gdshader")
const SCALE := 0.0042
const HIP := 59.0 * SCALE  # hip height of the model
const HEIGHT := 1.0  # how tall one of height 1 stands, in metres
const THIGH := 0.045       # how far the thigh sits above a seat
const NECK := Vector3(0, 129, -8)  # what a head is scaled about, in the model's units
const OUTLINE := "191c3b"
const OUTLINE_COLOUR := Color("5a3524")
# never tinted or mottled: the face picture, and the model's skin and its blush, which take the look's tone
const SKIN: Array[String] = ["face", "fff1e8", "ffccbe"]
const NOSE := "eda794"  # a nose of its own, which takes the tone's blush
## The town's warmer colours for the model's flat ones, both by the model's colour name.
const WARM := {
	"fff1e8": "f3cdae", "ffccbe": "ec9d85", "a9735a": "a35f37", "8a5a44": "844a2c", "3f8f74": "a94f35",
	"bfe0d4": "e8c794", "f4f2ee": "f0e0c0", "fffaff": "f2e5ca", "35333f": "5d6b45", "5a3b30": "6b3d28",
	"efc078": "d9a04a", "dfd5e4": "e3d2b4", "d4c8e3": "d9c6a6", "e7ddec": "eaddc0", "d9cedf": "ddcbab",
	"b4abc9": "bba98c", "71aff1": "6f98ad", "63b4f9": "7aa3b4", "358dda": "47748f", "27294c": "34405a",
	"343d73": "445273",
}
const PICTURE_TINT := Color("fbe6d4")  # warms the painted parts

static var _shared := {}  # one material per look
static var _meshes := {}  # the model's meshes, each with its rest shape kept and its head size
static var _parts := {}   # the meshes of each part's file: [[mesh, skin, on the head]]
static var _things := {}  # the meshes of the things to hold, by name

var look := {}  # as it was given, see Looks
var form: Node3D  # what they are seen as instead, while transformed

var _whole := {}  # the same with all it leaves out
var _model: Node3D
var _skeleton: Skeleton3D
var _body: Array[MeshInstance3D] = []
var _put_on := {}  # the parts that have been on, by file: their meshes
var _hand: HandHold  # made when something is first held
var _anim: AnimationPlayer
var _faces: Array[ShaderMaterial] = []
var _own := {}  # this character's face materials
var _eyes: Texture2D  # the face picture with the eyes open
var _lids: Texture2D  # and shut
var _eye_layers: Array[Texture2D] = [null, null]  # open and shut, of a face drawn in layers
var _shut := false
var _pop: Tween
var _blink_in := 0.0


static func of(wanted: Dictionary) -> Character:
	var character := Character.new()
	character._start()
	character.wear(wanted)
	return character


## Changes the look, without stopping what they are doing.
func wear(wanted: Dictionary) -> void:
	look = wanted.duplicate(true)
	_whole = Looks.whole(look)
	_model.scale = Vector3.ONE * SCALE * float(_whole.height)
	var face := Looks.entry("face", _whole.face)
	_eyes = load(FOLDER + "faces/" + str(face.get("picture", "%s.png" % face.id)))
	_lids = load(FOLDER + "faces/%s.png" % face.get("lids", "%s_lids" % face.id))
	_faces.clear()
	var hidden := Looks.hidden(_whole)
	for mesh in _body:
		mesh.visible = String(mesh.name) not in hidden
		if mesh.visible:
			_paint(mesh, "", "")
	var worn := Looks.worn(_whole)
	for file: String in _put_on:
		for mesh: MeshInstance3D in _put_on[file]:
			mesh.visible = file in worn
	for file in worn:
		if not _put_on.has(file):
			_put_on[file] = _add_part(file)
		for mesh: MeshInstance3D in _put_on[file]:
			_paint(mesh, file.get_slice("/", 0), file.get_slice("/", 1))
	_hold(_whole.hand)
	_paint_face(face)


func _show_eyes(face: ShaderMaterial) -> void:
	face.set_shader_parameter("picture", _lids if _shut else _eyes)
	face.set_shader_parameter("eyes_layer", _eye_layers[int(_shut)])


func _start() -> void:
	_model = BODY.instantiate()
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", true, false):
		mesh.set_meta("on_head", String(mesh.name).ends_with("_Head"))
		_body.append(mesh)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for name in _anim.get_animation_list():
		_anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	_anim.play("Idle")
	_blink_in = randf_range(1.0, 4.0)


## Puts the meshes of a part's file on the skeleton.
func _add_part(file: String) -> Array[MeshInstance3D]:
	if not _parts.has(file):
		var scene: Node = (load(FOLDER + file + ".glb") as PackedScene).instantiate()
		_parts[file] = scene.find_children("*", "MeshInstance3D", true, false).map(
			func(mesh: MeshInstance3D) -> Array: return [mesh.mesh, mesh.skin, String(mesh.name).ends_with("_Head")])
		scene.free()
	var out: Array[MeshInstance3D] = []
	for one: Array in _parts[file]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = one[0]
		mesh.skin = one[1]
		mesh.set_meta("on_head", one[2])
		_skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
		out.append(mesh)
	return out


## Shows the face picture and, over a face drawn in layers, the chosen features and their colours.
func _paint_face(face: Dictionary) -> void:
	var features := Looks.features(_whole)
	var pictures := {}
	for name: String in features:
		pictures[name] = load(FOLDER + "faces/%s.png" % features[name]) if features[name] != "" else null
	_eye_layers = [pictures.eyes, pictures.shut]
	var mask: Texture2D = load(FOLDER + "faces/%s.png" % face.mask) if face.has("mask") else null
	var eyes := Looks.entry("eyes", _whole.eyes)
	# A face drawn in layers has its skin recoloured here; one in a single picture is painted in its tone.
	var shade := _shade(str(face.base) if face.has("base") else "", PICTURE_TINT)
	var marked: bool = Looks.entry("accessory", _whole.accessory).get("tinted", false)
	var mark_shade := _shade("fff1e8" if marked else "", Color(WARM.fff1e8) / Color("fff1e8"))
	for material in _faces:
		material.set_shader_parameter("layered", features.values().any(func(f: String) -> bool: return f != ""))
		material.set_shader_parameter("face_mask", mask)
		for name: String in ["brows", "mouth", "mark"]:
			material.set_shader_parameter(name + "_layer", pictures[name])
		material.set_shader_parameter("shade", shade)
		material.set_shader_parameter("mark_shade", mark_shade)
		_show_eyes(material)
		if mask == null:
			continue
		var hair := Color(Looks.entry("colour", _whole.colour if _whole.colour != "" else Looks.start().colour).brow)
		material.set_shader_parameter("iris", Vector3(eyes.iris[0] / 360.0, eyes.iris[1], eyes.iris[2])
			if eyes.has("iris") else Vector3(-1, 1, 1))
		# as plain numbers: a Color would be turned linear, and the shader mixes in the picture's own space
		material.set_shader_parameter("brow", Vector4(hair.r, hair.g, hair.b, 1.0))
		material.set_shader_parameter("stubble", Color(hair.darkened(0.25), 0.9 if _whole.beard == "stubble" else 0.0))


## What turns a picture's skin, drawn as `base` and shown through `tint`, into the look's tone.
func _shade(base: String, tint: Color) -> Vector3:
	var tone := Looks.entry("skin", _whole.skin)
	if base == "" or not tone.has("skin"):
		return Vector3.ONE
	var shade := Color(tone.skin) / (Color(base) * tint)
	return Vector3(shade.r, shade.g, shade.b)


## Puts the thing of that id in the player's hand or hands, or empties them for "none".
func _hold(id: String) -> void:
	if _hand == null:
		if id == "none":
			return
		_hand = HandHold.new()
		_skeleton.add_child(_hand)
	_hand.active = id != "none"
	_hand.thing.visible = _hand.active
	if not _hand.active:
		return
	_load_things()
	_hand.id = id
	_hand.thing.mesh = _with_rest(_things[id], 1.0)
	for s in _hand.thing.mesh.get_surface_count():
		# no darkening towards the feet: its own places are measured from the hand
		_hand.thing.set_surface_override_material(s,
			_material(_hand.thing.mesh.surface_get_material(s), "hand", id, 0.0))


## Stands as in a picture, not breathing or blinking.
func hold_still() -> void:
	set_process(false)
	_anim.seek(0.0, true)
	_anim.pause()


## Is seen as `shape` instead of as themselves, until `change_back`.
func become(shape: Node3D) -> void:
	change_back()
	form = shape
	_model.visible = false
	add_child(form)


func change_back() -> void:
	if form == null:
		return
	remove_child(form)
	form.queue_free()
	form = null
	_model.visible = true


## Springs up to their size, as out of a puff of smoke.
func pop() -> void:
	if _pop:
		_pop.kill()
	scale = Vector3.ONE * 0.2
	_pop = create_tween()
	_pop.tween_property(self, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A little jump on the spot, taking `seconds`.
func hop(seconds: float) -> void:
	var jump := create_tween()
	jump.tween_property(_model, "position:y", 0.22, seconds * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	jump.tween_property(_model, "position:y", 0.0, seconds * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## The character they are seen as, while transformed into one.
func _other() -> Character:
	return form.get_child(0) as Character if form else null


func height() -> float:
	return _model.scale.y / SCALE * HEIGHT


## A thing to hold on its own, painted as it is in a hand.
static func thing_to_hold(id: String) -> MeshInstance3D:
	var painter := Character.new()
	painter._whole = Looks.whole({})
	_load_things()
	var thing := MeshInstance3D.new()
	thing.mesh = _with_rest(_things[id], 1.0)
	for s in thing.mesh.get_surface_count():
		thing.set_surface_override_material(s,
			painter._material(thing.mesh.surface_get_material(s), "hand", id, 0.0))
	painter.free()
	thing.scale = Vector3.ONE * SCALE
	return thing


static func _load_things() -> void:
	if not _things.is_empty():
		return
	for model: PackedScene in [THINGS_MODEL, WEAPONS_MODEL]:
		var scene := model.instantiate()
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_things[String(mesh.name)] = mesh.mesh
		scene.free()


## `kind` and `id` say which part the mesh is of, "" for the body.
func _paint(mesh: MeshInstance3D, kind: String, id: String) -> void:
	if not mesh.has_meta("source"):
		mesh.set_meta("source", mesh.mesh)
	mesh.mesh = _with_rest(mesh.get_meta("source"), float(_whole.head) if mesh.get_meta("on_head") else 1.0)
	for s in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(s, _material(mesh.mesh.surface_get_material(s), kind, id))


func _ready() -> void:
	_anim.seek(randf() * 4.0, true)


## A copy of the mesh that also carries each vertex's unposed place, for the shader, with a head of
## size `head`.
static func _with_rest(source: ArrayMesh, head: float) -> ArrayMesh:
	var key := [source, head]
	if _meshes.has(key):
		return _meshes[key]
	var mesh := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if head != 1.0:
			for i in points.size():
				points[i] = NECK + (points[i] - NECK) * head
			arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_CUSTOM0] = points.to_byte_array().to_float32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lods(source, s),
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(s, source.surface_get_material(s))
	_meshes[key] = mesh
	return mesh


## The imported lower levels of detail, which `surface_get_arrays` leaves out.
static func _lods(source: ArrayMesh, surface: int) -> Dictionary:
	var info := RenderingServer.mesh_get_surface(source.get_rid(), surface)
	var short: bool = info.vertex_count <= 65536
	var lods := {}
	for lod: Dictionary in info.get("lods", []):
		var data: PackedByteArray = lod.index_data
		var indices := PackedInt32Array()
		if short:
			indices.resize(data.size() / 2)
			for i in indices.size():
				indices[i] = data.decode_u16(i * 2)
		else:
			indices = data.to_int32_array()
		lods[lod.edge_length] = indices
	return lods


## The material for one of the model's surfaces on this character.
func _material(source: StandardMaterial3D, kind: String, id: String, grounding := 0.3) -> ShaderMaterial:
	var base := source.resource_name.get_slice(".", 0)
	var face := base == "face"
	var skin := base in SKIN
	var picture := source.albedo_texture
	var colour := source.albedo_color
	var name := base
	var chosen := ""  # a colour that replaces the model's
	var tone := Looks.entry("skin", _whole.skin)
	var toned: bool = tone.has("skin") and base in ["fff1e8", "ffccbe", NOSE]
	if face:
		picture = _eyes
	elif base == "hair" and _whole.colour != "":
		picture = load(FOLDER + "hair_colours/%s.png" % _whole.colour)
	elif toned:
		name = tone.skin if base == "fff1e8" else tone.blush
		colour = Color(name)
	elif kind in ["outfit", "hand"]:
		chosen = Looks.paint(_whole, id, base)
	elif kind in ["hair", "beard"]:
		chosen = Looks.shade(_whole, kind, id, base)
	var glows := base.begins_with("gem")  # a weapon's runes and crystal
	if chosen != "" and (glows or not picture):
		colour = Color(chosen)
	elif name == OUTLINE:
		colour = OUTLINE_COLOUR
	elif WARM.has(name):
		colour = Color(WARM[name])
	elif picture:
		colour = PICTURE_TINT
	if not skin:
		colour *= Color(str(_whole.tint))
	var key := [source, colour, picture, chosen]
	var cache: Dictionary = _own if face else _shared  # its own face, so each character blinks alone
	if not cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("colour", colour)
		if picture:
			material.set_shader_parameter("picture", picture)
		if chosen != "" and base == "stripes":
			material.set_shader_parameter("dye", Color(chosen))  # the stripes, not the white between
		material.set_shader_parameter("mottle", 0.0 if skin or base == OUTLINE else 0.34)
		material.set_shader_parameter("grounding", 0.0 if base == OUTLINE else grounding)
		if chosen != "" and glows and picture:
			material.set_shader_parameter("pattern", 0.42)  # another colour, with the picture's veins
		material.set_shader_parameter("lift", 0.45 if glows else 0.22 if face else 0.0 if base == OUTLINE else 0.12)
		cache[key] = material
	if face and not cache[key] in _faces:
		_faces.append(cache[key])
	return cache[key]


func play(name: String, blend := 0.2) -> void:
	if _other():
		_other().play(name, blend)
	if _anim.current_animation != name:
		_anim.play(name, blend)


func animation() -> String:
	return _anim.current_animation


## `seat` is [x, z, facing, height].
func sit_on(seat: Array) -> void:
	position = Vector3(seat[0], seat[3] - HIP + THIGH, seat[1])
	rotation.y = seat[2]
	play("Sit", 0.15)


func _process(delta: float) -> void:
	_blink_in -= delta
	if _blink_in > 0.0:
		return
	_shut = not _shut
	for face in _faces:
		_show_eyes(face)
	_blink_in = 0.13 if _shut else randf_range(2.0, 4.5)
