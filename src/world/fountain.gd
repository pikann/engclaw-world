## What moves and glows on the town's fountain: the water, six streams from the bowl, the floating crystal
## and the runes on the basin. The stonework is part of the town's model, and the sizes here match it.
class_name Fountain
extends Node3D

const WATER_SHADER := preload("res://src/world/fountain_water.gdshader")
const STREAM_SHADER := preload("res://src/world/fountain_stream.gdshader")
const CRYSTAL_SHADER := preload("res://src/world/fountain_crystal.gdshader")

const CORNER := 2.58  # from the middle to a corner of the eight-sided basin
const POOL := 0.58    # how high the water stands in the basin
const BOWL := 2.02    # and in the bowl
const SPOUT := Vector2(0.1, 2.12)  # where the streams leave: how far from the middle, and how high
const LANDING := 1.85  # how far from the middle they fall into the basin
const ARCH := 1.35    # how far they rise above the straight line between the two
const STREAMS := 6
const FLOATS_AT := 2.98  # the crystal's lower tip

## Strokes of the carved marks, each a pair of points in a square one unit across.
const GLYPHS := [
	[[-0.3, -0.5, -0.3, 0.5], [-0.3, 0.5, 0.3, -0.5], [0.3, -0.5, 0.3, 0.5]],
	[[0.0, -0.5, 0.0, 0.5], [0.0, 0.5, -0.35, 0.15], [0.0, 0.5, 0.35, 0.15]],
	[[-0.3, -0.45, 0.4, 0.0], [0.4, 0.0, -0.3, 0.45], [-0.3, 0.45, -0.3, -0.45]],
	[[0.0, -0.5, 0.0, 0.5], [0.0, 0.1, -0.35, 0.45], [0.0, 0.1, 0.35, 0.45]],
	[[-0.35, -0.5, -0.35, 0.5], [-0.35, 0.5, 0.3, 0.25], [0.3, 0.25, -0.35, 0.0], [-0.35, 0.0, 0.3, -0.5]],
]
const BLUES := [Color("3f9be8"), Color("7fd6f8"), Color("2f72d6"), Color("9fe8fb"), Color("4fb4ef"), Color("2a64c8")]
const DIAMOND := [[0.0, 0.5, 0.5, 0.0], [0.5, 0.0, 0.0, -0.5], [0.0, -0.5, -0.5, 0.0], [-0.5, 0.0, 0.0, 0.5]]

var _crystal := Node3D.new()
var _foam: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _runes := StandardMaterial3D.new()
var _halo := StandardMaterial3D.new()
var _time := 0.0


func _ready() -> void:
	var landings := PackedVector2Array()
	for i in STREAMS:
		var angle := TAU * (i + 0.5) / STREAMS
		landings.append(Vector2(sin(angle), cos(angle)) * LANDING)
	_add_water(0.6, CORNER * cos(PI / 8) - 0.14, POOL, landings)
	_add_water(0.0, 1.0, BOWL, PackedVector2Array([Vector2.ZERO]))
	var stream := _material(STREAM_SHADER)
	for i in STREAMS:
		var toward := Vector3(landings[i].x, 0, landings[i].y).normalized()
		_add(_stream(toward), stream)
		_add_splash(Vector3(landings[i].x, POOL, landings[i].y))
	_add_crystal()
	_add_runes()
	set_dusk(0.0)


## How far into the evening it is, 0 to 1: the crystal and the runes light up as it falls.
func set_dusk(dusk: float) -> void:
	for material in _materials:
		material.set_shader_parameter("dusk", dusk)
	_runes.emission_energy_multiplier = 2.4 * dusk
	_halo.albedo_color.a = lerpf(0.45, 0.85, dusk)


func _process(delta: float) -> void:
	_time += delta
	_crystal.position.y = FLOATS_AT + 0.08 * sin(_time * 1.3)
	_crystal.rotation.y = _time * 0.35
	for i in _foam.size():
		var beat := sin(_time * 9.0 + i * 2.1)
		_foam[i].scale = Vector3(1.0 + 0.08 * beat, 1.0 - 0.2 * beat, 1.0 + 0.08 * beat)


func _add(mesh: Mesh, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	_materials.append(material)
	return material


## An eight-sided sheet of water from `inner` out to `outer` from the middle to the middle of a side.
func _add_water(inner: float, outer: float, height: float, splashes: PackedVector2Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	var rings := 6
	for side in 8:
		var a := Vector3(cos(TAU * side / 8), 0, sin(TAU * side / 8)) / cos(PI / 8)
		var b := Vector3(cos(TAU * (side + 1) / 8), 0, sin(TAU * (side + 1) / 8)) / cos(PI / 8)
		for ring in rings:
			var near := lerpf(inner, outer, float(ring) / rings)
			var far := lerpf(inner, outer, float(ring + 1) / rings)
			for step in 3:
				var from := a.lerp(b, step / 3.0)
				var to := a.lerp(b, (step + 1) / 3.0)
				for point: Vector3 in [from * near, from * far, to * far, from * near, to * far, to * near]:
					surface.add_vertex(point + Vector3(0, height, 0))
	var material := _material(WATER_SHADER)
	material.set_shader_parameter("splashes", splashes)
	material.set_shader_parameter("splash_count", splashes.size())
	material.set_shader_parameter("radius", outer)
	_add(surface.commit(), material)


## The arc of one stream, thicker where it falls.
func _stream(toward: Vector3) -> Mesh:
	var across := toward.cross(Vector3.UP)
	var at := func(t: float) -> Vector3:
		var out := lerpf(SPOUT.x, LANDING, t)
		return toward * out + Vector3(0, lerpf(SPOUT.y, POOL, t) + ARCH * 4.0 * t * (1.0 - t), 0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := 26
	var sides := 8
	for i in parts + 1:
		var t := float(i) / parts
		var along: Vector3 = (at.call(t + 0.01) - at.call(t - 0.01)).normalized()
		var over := across.cross(along).normalized()
		var thick := lerpf(0.05, 0.12, t * t)
		for j in sides + 1:
			var turn := TAU * j / sides
			var normal := across * cos(turn) + over * sin(turn)
			surface.set_normal(normal)
			surface.set_uv(Vector2(float(j) / sides, t))
			surface.add_vertex(at.call(t) + normal * thick * (1.4 if absf(cos(turn)) > 0.9 else 1.0))
	for i in parts:
		for j in sides:
			var a := i * (sides + 1) + j
			var b := a + sides + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b]:
				surface.add_index(index)
	return surface.commit()


## Foam and thrown drops where a stream lands.
func _add_splash(at: Vector3) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("eefaff")
	white.emission_enabled = true
	white.emission = Color("9fd4e0")
	white.emission_energy_multiplier = 0.25
	var blob := SphereMesh.new()
	blob.radius = 0.09
	blob.height = 0.16
	blob.radial_segments = 7
	blob.rings = 3
	var heap := SurfaceTool.new()
	heap.begin(Mesh.PRIMITIVE_TRIANGLES)
	heap.append_from(blob, 0, Transform3D(Basis.from_scale(Vector3(1.2, 1.1, 1.2)), Vector3.ZERO))
	for i in 6:
		var angle := TAU * i / 6 + at.x
		var size := 0.55 + 0.25 * (i % 3)
		heap.append_from(blob, 0, Transform3D(Basis.from_scale(Vector3.ONE * size),
			Vector3(cos(angle) * 0.15, -0.02, sin(angle) * 0.15)))
	var foam := _add(heap.commit(), white)
	foam.position = at
	_foam.append(foam)
	var drop := SphereMesh.new()
	drop.radius = 0.028
	drop.height = 0.056
	drop.radial_segments = 5
	drop.rings = 2
	drop.material = white
	var drops := CPUParticles3D.new()
	drops.mesh = drop
	drops.position = at + Vector3(0, 0.05, 0)
	drops.amount = 14
	drops.lifetime = 0.55
	drops.preprocess = 0.55
	drops.direction = Vector3.UP
	drops.spread = 42.0
	drops.initial_velocity_min = 0.8
	drops.initial_velocity_max = 1.7
	drops.gravity = Vector3(0, -6.0, 0)
	drops.scale_amount_min = 0.5
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)


## A six-sided crystal standing on its lower tip, 1.55 tall, its facets in the six `colours` (the magic
## crystals the Mumbles drop are this one too, see CrystalDrop).
static func gem(colours: Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)  # flat facets
	# Facets are given going round one way, and turned here so that Godot draws their outer side.
	var face := func(points: Array, colour: Color) -> void:
		for i in range(1, points.size() - 1):
			for point: Vector3 in [points[0], points[i], points[i + 1]]:
				surface.set_color(colour.srgb_to_linear())
				surface.add_vertex(point)
	for i in 6:
		var a := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6)) * 0.44
		var b := Vector3(cos(TAU * (i + 1) / 6), 0, sin(TAU * (i + 1) / 6)) * 0.44
		var low := Vector3(0, 0.42, 0)
		var high := Vector3(0, 1.1, 0)
		face.call([Vector3.ZERO, b + low, a + low], colours[(i + 2) % 6].darkened(0.1))
		face.call([a + low, b + low, b + high, a + high], colours[i])
		face.call([a + high, b + high, Vector3(0, 1.55, 0)], colours[(i + 3) % 6].lightened(0.2))
		# a paler window cut into each side
		var out := (a + b).normalized() * 0.006
		var window: Array = [a.lerp(b, 0.22) + low + Vector3(0, 0.16, 0), a.lerp(b, 0.78) + low + Vector3(0, 0.08, 0),
			a.lerp(b, 0.78) + high - Vector3(0, 0.16, 0), a.lerp(b, 0.22) + high - Vector3(0, 0.08, 0)]
		face.call(window.map(func(p: Vector3) -> Vector3: return p + out), colours[i].lightened(0.3))
	surface.generate_normals()
	return surface.commit()


func _add_crystal() -> void:
	_crystal.position.y = FLOATS_AT
	add_child(_crystal)
	_add(gem(BLUES), _material(CRYSTAL_SHADER), _crystal).scale = Vector3.ONE * 0.9

	var shine := Gradient.new()
	shine.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	shine.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
	var round_shine := GradientTexture2D.new()
	round_shine.gradient = shine
	round_shine.fill = GradientTexture2D.FILL_RADIAL
	round_shine.fill_from = Vector2(0.5, 0.5)
	round_shine.fill_to = Vector2(0.5, 0.0)
	_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.albedo_color = Color("3fb8ef")
	_halo.albedo_texture = round_shine
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.5)
	_add(quad, _halo, _crystal).position.y = 0.77

	var glint := StandardMaterial3D.new()
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glint.albedo_color = Color("e4fbff")
	var spark := QuadMesh.new()
	spark.size = Vector2(0.032, 0.032)
	spark.material = glint
	var swell := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.5, 1), Vector2(1, 0)]:
		swell.add_point(point)
	var sparks := CPUParticles3D.new()
	sparks.mesh = spark
	sparks.position = Vector3(0, FLOATS_AT + 0.75, 0)
	sparks.amount = 16
	sparks.lifetime = 2.2
	sparks.preprocess = 2.2
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.95
	sparks.gravity = Vector3(0, 0.08, 0)
	sparks.angle_min = 45.0
	sparks.angle_max = 45.0
	sparks.scale_amount_curve = swell
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)


## Three marks on each side of the basin and a diamond on each corner post.
func _add_runes() -> void:
	_runes.albedo_color = Color("7a5a44")
	_runes.roughness = 0.9
	_runes.cull_mode = BaseMaterial3D.CULL_DISABLED
	_runes.emission_enabled = true
	_runes.emission = Color("5fdcff")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# strokes of a mark `size` across, on the flat face around `middle` that looks along `normal`
	var carve := func(strokes: Array, middle: Vector3, right: Vector3, up: Vector3, normal: Vector3, size: float) -> void:
		for stroke: Array in strokes:
			var from: Vector3 = middle + (right * stroke[0] + up * stroke[1]) * size
			var to: Vector3 = middle + (right * stroke[2] + up * stroke[3]) * size
			var side: Vector3 = normal.cross(to - from).normalized() * 0.017
			var end: Vector3 = (to - from).normalized() * 0.014
			for point: Vector3 in [from - end - side, to + end - side, to + end + side,
					from - end - side, to + end + side, from - end + side]:
				surface.set_normal(normal)
				surface.add_vertex(point)
	var apothem := CORNER * cos(PI / 8)
	for i in 8:
		var angle := (i + 0.5) * PI / 4
		var out := Vector3(cos(angle), 0, sin(angle))
		var right := out.cross(Vector3.DOWN)
		var face := out * (apothem + 0.162) + Vector3(0, 0.46, 0)
		carve.call(GLYPHS[i % GLYPHS.size()], face - right * 0.46, right, Vector3.UP, out, 0.2)
		carve.call(DIAMOND, face, right * 1.5, Vector3.UP, out, 0.2)
		carve.call(DIAMOND, face, right, Vector3.UP, out, 0.06)
		carve.call(GLYPHS[(i + 2) % GLYPHS.size()], face + right * 0.46, right, Vector3.UP, out, 0.2)
		var corner := Vector3(cos(i * PI / 4), 0, sin(i * PI / 4))
		var flank := corner.cross(Vector3.DOWN)
		carve.call(DIAMOND, corner * (CORNER + 0.212) + Vector3(0, 0.53, 0), flank, Vector3.UP, corner, 0.2)
		carve.call(DIAMOND, corner * CORNER + Vector3(0, 1.022, 0), flank, -corner, Vector3.UP, 0.22)
	_add(surface.commit(), _runes)
