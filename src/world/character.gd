## A chibi character built from the shared model: which clothes it wears, its tint, its animations.
class_name Character
extends Node3D

const MODEL := preload("res://assets/characters/chan.glb")
const LIDS := preload("res://assets/characters/lids.png")
const SCALE := 0.0042
const HIP := 59.0 * SCALE  # hip height of the model
const THIGH := 0.045       # how far the thigh sits above a seat
## Looks are lists of mesh name prefixes.
const PLAYER: Array[String] = ["Base", "Cafe"]
const BARISTA: Array[String] = ["Character"]

static var _shared := {}  # one material per look and tint

var _anim: AnimationPlayer
var _faces: Array[StandardMaterial3D] = []
var _eyes: Texture2D
var _shut := false
var _blink_in := 0.0


static func make(prefixes: Array[String], tint := Color.WHITE) -> Character:
	var character := Character.new()
	character._build(prefixes, tint)
	return character


func _build(prefixes: Array[String], tint: Color) -> void:
	var model: Node3D = MODEL.instantiate()
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		var worn := prefixes.any(func(p: String) -> bool: return part.begins_with(p))
		if not worn or ("Cafe" in prefixes and part.begins_with("Base_Shoe")):
			mesh.free()
			continue
		for s in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(s, _material(mesh.mesh.surface_get_material(s), tint))
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for name in _anim.get_animation_list():
		_anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	_anim.play("Idle")
	_blink_in = randf_range(1.0, 4.0)


func _ready() -> void:
	_anim.seek(randf() * 4.0, true)


func _material(source: StandardMaterial3D, tint: Color) -> StandardMaterial3D:
	var face := source.resource_name.begins_with("face")
	var skin := face or source.resource_name.begins_with("fff1e8") or source.resource_name.begins_with("ffccbe")
	var key := "%d/%s" % [source.get_instance_id(), "" if skin else tint.to_html()]
	if face:
		key += "/%d" % get_instance_id()  # its own, so each character blinks alone
	if not _shared.has(key):
		var material: StandardMaterial3D = source.duplicate()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_BACK
		if not skin:
			material.albedo_color *= tint
		_shared[key] = material
	if face:
		_faces.append(_shared[key])
		_eyes = source.albedo_texture
	return _shared[key]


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
		face.albedo_texture = LIDS if _shut else _eyes
	_blink_in = 0.13 if _shut else randf_range(2.0, 4.5)
