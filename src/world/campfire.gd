## A fire that moves: tongues of flame that lick and turn, sparks that climb out of them, smoke that
## drifts off and thins, and the glow it throws on the ground. The stones and wood are the scenery's.
class_name Campfire
extends Node3D

const SPARKS := 14
const PUFFS := 7

var _flames: Array[MeshInstance3D] = []
var _sparks: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _glow: MeshInstance3D
var _time := 0.0


## `smoking` for a fire in the open; a furnace or a fire under a pot has its flames only.
func _init(smoking := true) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	# [how far out, how wide, how tall, colour, how many]
	for ring: Array in [[0.36, 0.3, 1.15, Color("ff6a1f"), 5], [0.18, 0.28, 1.55, Color("ffa62b"), 4], [0.0, 0.25, 1.15, Color("ffe173"), 1]]:
		for i in int(ring[4]):
			var turn := TAU * i / float(ring[4]) + float(ring[0]) * 9.0
			var tongue := MeshInstance3D.new()
			tongue.mesh = _tongue(ring[1], ring[2])
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.albedo_color = ring[3]
			tongue.material_override = paint
			tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tongue.position = Vector3(cos(turn), 0, sin(turn)) * float(ring[0])
			add_child(tongue)
			_flames.append(tongue)
	if not smoking:
		return
	_glow = _soft(Color(1.0, 0.6, 0.2, 0.3), Vector2(7, 6), true, true)
	_glow.position.y = -0.03
	for i in SPARKS:
		_sparks.append(_soft(Color(1.0, 0.75, 0.3, 0.95), Vector2.ONE * random.randf_range(0.09, 0.17), false, true))
	for i in PUFFS:
		_smoke.append(_soft(Color(0.92, 0.91, 0.89, 0.4), Vector2.ONE))


func _ready() -> void:
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	for i in _flames.size():
		var lick := 0.86 + 0.18 * sin(_time * 9.0 + i * 2.3) + 0.09 * sin(_time * 17.0 + i * 5.1)
		_flames[i].scale = Vector3(1.0 - (lick - 0.86) * 0.35, lick, 1.0 - (lick - 0.86) * 0.35)
		_flames[i].rotation = Vector3(0.09 * sin(_time * 6.0 + i), _time * (1.6 if i % 2 else -1.3) + i, 0.09 * cos(_time * 7.3 + i * 1.7))
	for i in _sparks.size():
		var t := fposmod(_time * (0.5 + 0.017 * i) + i * 0.381, 1.0)
		_sparks[i].position = Vector3(sin(i * 2.4 + t * 5.0) * (0.18 + t * 0.45), 0.35 + t * 2.7, cos(i * 1.7 + t * 4.0) * (0.18 + t * 0.4))
		_sparks[i].scale = Vector3.ONE * (1.0 - t)
	for i in _smoke.size():
		var t := fposmod(_time * 0.17 + i / float(_smoke.size()), 1.0)
		_smoke[i].position = Vector3(sin(t * 5.0 + i) * 0.25 + t * 1.3, 1.45 + t * 4.6, -t * 0.5)
		_smoke[i].scale = Vector3.ONE * (0.45 + t * 1.5)
		(_smoke[i].mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 0.42 * sin(PI * minf(t * 1.25, 1.0))
	if _glow:
		(_glow.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 0.28 + 0.05 * sin(_time * 11.0) + 0.03 * sin(_time * 23.0)


## The flames alone, for an area to hide along with the building they burn in.
func flames() -> Array[MeshInstance3D]:
	return _flames


## One flame: round and full low down, drawn out to a point that leans.
static func _tongue(wide: float, tall: float) -> ArrayMesh:
	var rings := [[0.0, 0.5], [0.12, 0.95], [0.28, 1.0], [0.5, 0.7], [0.74, 0.36], [1.0, 0.0]]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		for j in 6:
			var quad: Array[Vector3] = []
			for corner: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var h: float = rings[corner[0]][0]
				var r: float = rings[corner[0]][1] * wide
				var a: float = TAU * corner[1] / 6.0
				quad.append(Vector3(cos(a) * r + h * h * wide * 0.5, h * tall, sin(a) * r))
			for k in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(quad[k])
	return tool.commit()


## A soft round spot: a spark, a puff of smoke, or the glow lying on the ground.
func _soft(colour: Color, size: Vector2, flat := false, add := false) -> MeshInstance3D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = disc
	material.albedo_color = colour
	if add:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if not flat:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = material
	var node := MeshInstance3D.new()
	node.mesh = quad
	if flat:
		node.rotation.x = -PI / 2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
