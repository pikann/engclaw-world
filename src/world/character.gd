## A chibi character: one built from the shared model (which clothes it wears and its tint), one of
## the townsfolk with a model of their own, or the player, dressed in a look of their choosing. All
## share a skeleton and its animations.
## Its colours are repainted here to sit with the town; the model keeps its own.
class_name Character
extends Node3D

const MODEL := preload("res://assets/characters/chan.glb")
const LIDS := preload("res://assets/characters/lids.png")
const PLAYER_MODEL := preload("res://assets/characters/player.glb")
const FACE_MASK := preload("res://assets/characters/player_face_mask.png")
const THINGS_MODEL := preload("res://assets/characters/held.glb")  # one mesh for each thing to hold
const SHADER := preload("res://src/world/character.gdshader")
const SCALE := 0.0042
const HIP := 59.0 * SCALE  # hip height of the model
const THIGH := 0.045       # how far the thigh sits above a seat
## Looks are lists of mesh name prefixes.
const PLAYER: Array[String] = ["Base", "Cafe"]
const BARISTA: Array[String] = ["Character"]
const OUTLINE := "191c3b"
const OUTLINE_COLOUR := Color("5a3524")
# never tinted or mottled: the face picture, the pale skin and its blush, then Juno's
const SKIN: Array[String] = ["face", "fff1e8", "ffccbe", "b0714a", "96553f"]
## How tall the townsfolk stand against the barista, where not the same: children, teenagers and the
## old are shorter.
const HEIGHTS := {
	"daisy": 0.82, "finn": 0.82, "pip": 0.92, "nana": 0.92, "moss": 0.92, "gus": 0.92,
	"quill": 1.12, "rowan": 1.12, "bram": 1.12,
}
## The town's warmer colours for the model's flat ones, both by the model's colour name.
const WARM := {
	"fff1e8": "f3cdae", "ffccbe": "ec9d85", "a9735a": "a35f37", "8a5a44": "844a2c", "3f8f74": "a94f35",
	"bfe0d4": "e8c794", "f4f2ee": "f0e0c0", "fffaff": "f2e5ca", "35333f": "5d6b45", "5a3b30": "6b3d28",
	"efc078": "d9a04a", "dfd5e4": "e3d2b4", "d4c8e3": "d9c6a6", "e7ddec": "eaddc0", "d9cedf": "ddcbab",
	"b4abc9": "bba98c", "71aff1": "6f98ad", "63b4f9": "7aa3b4", "358dda": "47748f", "27294c": "34405a",
	"343d73": "445273",
}
const PICTURE_TINT := Color("fbe6d4")  # warms the painted parts

static var _shared := {}  # one material per look and tint
static var _meshes := {}  # the model's meshes, each with its rest shape kept
static var _things := {}  # the meshes of the things to hold, by name

var look := {}  # the player's, see Looks; {} for everyone else

var _model: Node3D
var _hand: HandHold  # made when something is first held
var _anim: AnimationPlayer
var _faces: Array[ShaderMaterial] = []
var _own := {}  # this character's face materials
var _eyes: Texture2D
var _lids: Texture2D = LIDS
var _shut := false
var _blink_in := 0.0


static func make(prefixes: Array[String], tint := Color.WHITE) -> Character:
	var character := Character.new()
	character._build(MODEL, prefixes, tint)
	return character


## One of the townsfolk: assets/characters/<who>.glb, with <who>_lids.png for blinking.
static func named(who: String) -> Character:
	var character := Character.new()
	character._lids = load("res://assets/characters/%s_lids.png" % who)
	var scene: PackedScene = load("res://assets/characters/%s.glb" % who)
	character._build(scene, [], Color.WHITE, HEIGHTS.get(who, 1.0))
	return character


## The player: every hairstyle, beard and outfit is on the model, and those of `wanted` show.
static func dressed(wanted: Dictionary) -> Character:
	var character := Character.new()
	character._start(PLAYER_MODEL, 1.0)
	character.wear(wanted)
	return character


## Changes the player's look, without stopping what they are doing.
func wear(wanted: Dictionary) -> void:
	look = wanted.duplicate()
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() is HandHold:
			continue
		mesh.visible = Looks.shows(look, String(mesh.name))
		if mesh.visible:
			_paint(mesh, Color.WHITE)
	_hold(look.hand)
	var eyes := Looks.entry("eyes", look.eyes)
	var hair := Color(Looks.entry("colour", look.colour).brow)
	for face in _faces:
		face.set_shader_parameter("face_mask", FACE_MASK)
		face.set_shader_parameter("iris", Vector3(eyes.iris[0] / 360.0, eyes.iris[1], eyes.iris[2])
			if eyes.has("iris") else Vector3(-1, 1, 1))
		face.set_shader_parameter("brow", hair)
		face.set_shader_parameter("stubble", Color(hair, 0.9 if look.beard == "stubble" else 0.0))


## Puts the thing of that id in the player's hand, or empties it for "none".
func _hold(id: String) -> void:
	if _hand == null:
		if id == "none":
			return
		var skeleton: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
		_hand = HandHold.new()
		skeleton.add_child(_hand)
	_hand.active = id != "none"
	_hand.thing.visible = _hand.active
	if not _hand.active:
		return
	if _things.is_empty():
		var scene := THINGS_MODEL.instantiate()
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_things[String(mesh.name)] = mesh.mesh
		scene.free()
	_hand.thing.mesh = _with_rest(_things[id])
	for s in _hand.thing.mesh.get_surface_count():
		# no darkening towards the feet: its own places are measured from the hand
		_hand.thing.set_surface_override_material(s,
			_material(_hand.thing.mesh.surface_get_material(s), Color.WHITE, id, 0.0))


## Stands as in a picture, not breathing or blinking.
func hold_still() -> void:
	set_process(false)
	_anim.seek(0.0, true)
	_anim.pause()


## Wears the meshes named by `prefixes`, or all of them when there are none.
func _build(scene: PackedScene, prefixes: Array[String], tint: Color, height := 1.0) -> void:
	_start(scene, height)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		var worn := prefixes.is_empty() or prefixes.any(func(p: String) -> bool: return part.begins_with(p))
		if not worn or ("Cafe" in prefixes and part.begins_with("Base_Shoe")):
			mesh.free()
			continue
		_paint(mesh, tint)


func _start(scene: PackedScene, height: float) -> void:
	_model = scene.instantiate()
	_model.scale = Vector3.ONE * SCALE * height
	add_child(_model)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for name in _anim.get_animation_list():
		_anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	_anim.play("Idle")
	_blink_in = randf_range(1.0, 4.0)


func _paint(mesh: MeshInstance3D, tint: Color) -> void:
	if not mesh.has_meta("painted"):
		mesh.set_meta("painted", true)
		mesh.mesh = _with_rest(mesh.mesh)
	var outfit := str(look.outfit) if String(mesh.name).begins_with("Wear") else ""
	for s in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(s, _material(mesh.mesh.surface_get_material(s), tint, outfit))


func _ready() -> void:
	_anim.seek(randf() * 4.0, true)


## A copy of the mesh that also carries each vertex's unposed place, for the shader.
static func _with_rest(source: ArrayMesh) -> ArrayMesh:
	if _meshes.has(source):
		return _meshes[source]
	var mesh := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_CUSTOM0] = points.to_byte_array().to_float32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lods(source, s),
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(s, source.surface_get_material(s))
	_meshes[source] = mesh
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


## `dyed` is the outfit or thing to hold the surface is part of, "" for anything else.
func _material(source: StandardMaterial3D, tint: Color, dyed := "", grounding := 0.3) -> ShaderMaterial:
	var base := source.resource_name.get_slice(".", 0)
	var face := base == "face"
	var skin := base in SKIN
	var chosen := ""  # the player's own colour for it: the hair's, or a part of what they wear or hold
	if not look.is_empty():
		chosen = look.colour if base == "hair" else Looks.paint(look, dyed, base) if dyed != "" else ""
	var key := "%d/%s/%s" % [source.get_instance_id(), "" if skin else tint.to_html(), chosen]
	var cache := _own if face else _shared  # its own face, so each character blinks alone
	if not cache.has(key):
		var colour := source.albedo_color
		var picture := source.albedo_texture
		if base == "hair" and chosen != "":
			picture = load("res://assets/characters/player_hair_%s.png" % chosen)
		if chosen != "" and base != "hair" and not picture:
			colour = Color(chosen)
		elif base == OUTLINE:
			colour = OUTLINE_COLOUR
		elif WARM.has(base):
			colour = Color(WARM[base])
		elif source.albedo_texture:
			colour = PICTURE_TINT
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("colour", colour if skin else colour * tint)
		if picture:
			material.set_shader_parameter("picture", picture)
		if chosen != "" and base == "stripes":
			material.set_shader_parameter("dye", Color(chosen))  # the stripes, not the white between
		material.set_shader_parameter("mottle", 0.0 if skin or base == OUTLINE else 0.34)
		material.set_shader_parameter("grounding", 0.0 if base == OUTLINE else grounding)
		material.set_shader_parameter("lift", 0.22 if face else 0.0 if base == OUTLINE else 0.12)
		cache[key] = material
	if face and not cache[key] in _faces:
		_faces.append(cache[key])
		_eyes = source.albedo_texture
	return cache[key]


func play(name: String, blend := 0.2) -> void:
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
		face.set_shader_parameter("picture", _lids if _shut else _eyes)
	_blink_in = 0.13 if _shut else randf_range(2.0, 4.5)
