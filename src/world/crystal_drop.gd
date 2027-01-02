## The magic crystal a beaten Mumble leaves: it leaps out as the Mumble comes apart, then hangs turning
## where it stood until the fight is left. By then it is in the bag.
class_name CrystalDrop
extends Node3D

const GROUP := "crystal_drops"
const SHADER := preload("res://src/world/fountain_crystal.gdshader")
const LEAP := 0.9  # seconds from the Mumble to where it hangs
## By item: how tall, and the six facets' colours.
const LOOKS := {
	"crystal_small": [0.42, ["3f9be8", "7fd6f8", "2f72d6", "9fe8fb", "4fb4ef", "2a64c8"]],
	"crystal_medium": [0.56, ["8f62e8", "c3a4ff", "6a46c8", "e0ccff", "a884ff", "5b3aad"]],
	"crystal_large": [0.72, ["f0a022", "ffd35a", "d97a1e", "fff0b8", "ffbe3d", "c4661a"]],
}
const FLOATS_AT := 0.85

var id := ""
var _gem := Node3D.new()
var _time := 0.0


func _init(item: String) -> void:
	id = item


func _ready() -> void:
	add_to_group(GROUP)
	var tall: float = LOOKS[id][0]
	var colours: Array = LOOKS[id][1].map(func(hex: String) -> Color: return Color(hex))
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("dusk", 0.7)
	var shape := MeshInstance3D.new()
	shape.mesh = Fountain.gem(colours)
	shape.material_override = material
	shape.scale = Vector3.ONE * (tall / 1.55)
	shape.position.y = -tall / 2
	_gem.add_child(shape)
	add_child(_gem)

	var shine := Gradient.new()
	shine.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	shine.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
	var round_shine := GradientTexture2D.new()
	round_shine.gradient = shine
	round_shine.fill = GradientTexture2D.FILL_RADIAL
	round_shine.fill_from = Vector2(0.5, 0.5)
	round_shine.fill_to = Vector2(0.5, 0.0)
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.albedo_color = Color(colours[0], 0.7)
	halo.albedo_texture = round_shine
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * tall * 2.4
	quad.mesh = mesh
	quad.material_override = halo
	add_child(quad)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var t := minf(_time / LEAP, 1.0)
	# up out of the Mumble, over the top, and settling
	_gem.position.y = lerpf(-0.5, 0.0, t) + sin(PI * t) * 0.9 + (0.06 * sin((_time - LEAP) * 2.2) if t >= 1.0 else 0.0)
	_gem.rotation.y = _time * 1.6 + (1.0 - t) * 6.0
	_gem.scale = Vector3.ONE * (0.3 + 0.7 * minf(t * 2.5, 1.0))
	for child in get_children():
		if child != _gem:
			child.position.y = _gem.position.y
