## What the Transform spell looks like: stars winding up round the one casting, a light that flies to
## whoever it is cast on, and a puff that covers the change. Each one takes itself away when done.
class_name SpellFx
extends Node3D

const LILAC := Color("b77bff")
const PALE := Color("f1e2ff")
const GOLD := Color("ffd86b")
const WIND_UP := 0.45  # seconds
const FLIGHT := 0.6
const GROUP := "spell_fx"


## Stars that climb round someone `tall`, standing at `at`.
static func swirl(parent: Node, at: Vector3, tall: float) -> SpellFx:
	var fx := _new(parent, at)
	var stars: Array[MeshInstance3D] = []
	for i in 9:
		var star := _star(0.13, [LILAC, GOLD, PALE][i % 3])
		fx.add_child(star)
		stars.append(star)
	var turn := func(t: float) -> void:
		for i in stars.size():
			var up := clampf(t * 1.6 - i * 0.07, 0.0, 1.0)
			var angle := t * TAU * 1.5 + i * TAU / 3.0
			stars[i].position = Vector3(cos(angle) * 0.34, 0.05 + up * tall, sin(angle) * 0.34)
			stars[i].scale = Vector3.ONE * maxf(sin(up * PI), 0.01)
	turn.call(0.0)
	var tween := fx.create_tween()
	tween.tween_method(turn, 0.0, 1.0, WIND_UP)
	tween.tween_callback(fx.queue_free)
	return fx


## A light that flies in an arc from `from` to `to`, leaving stars behind. Await `landed`.
static func bolt(parent: Node, from: Vector3, to: Vector3) -> SpellFx:
	var fx := _new(parent, Vector3.ZERO)
	var light := Node3D.new()
	light.name = "light"
	light.position = from
	fx.add_child(light)
	light.add_child(_ball(0.07, Color.WHITE))
	light.add_child(_ball(0.14, Color(LILAC, 0.45)))
	var trail := _sparks(LILAC, 40, 0.45, 0.1)
	trail.local_coords = false
	trail.initial_velocity_max = 0.25
	light.add_child(trail)
	var arc := 0.35 + from.distance_to(to) * 0.12
	var fly := func(t: float) -> void:
		light.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0)
	var tween := fx.create_tween()
	tween.tween_method(fly, 0.0, 1.0, FLIGHT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		for child in light.get_children():
			if child is MeshInstance3D:
				child.visible = false
		trail.emitting = false
		fx.landed.emit())
	tween.tween_interval(trail.lifetime)  # the last of the trail fades
	tween.tween_callback(fx.queue_free)
	return fx


signal landed


## A cloud and a burst of stars round someone `tall`, standing at `at`.
static func puff(parent: Node, at: Vector3, tall: float) -> SpellFx:
	var fx := _new(parent, at)
	var middle := Vector3(0, tall * 0.45, 0)
	var tween := fx.create_tween().set_parallel()
	for i in 7:
		var cloud := _ball(0.2, Color(PALE, 0.85))
		var way := Vector3.ZERO if i == 0 else Vector3(cos(i * TAU / 6.0), sin(i * 2.4) * 0.7, sin(i * TAU / 6.0))
		cloud.position = middle + way * 0.12
		cloud.scale = Vector3.ONE * 0.6
		fx.add_child(cloud)
		tween.tween_property(cloud, "position", middle + way * 0.42, 0.4).set_ease(Tween.EASE_OUT)
		tween.tween_property(cloud, "scale", Vector3.ONE * 1.3, 0.4)
		tween.tween_property(cloud.mesh.material, "albedo_color:a", 0.0, 0.4).set_ease(Tween.EASE_IN)
	for colour: Color in [LILAC, GOLD]:
		var burst := _sparks(colour, 16, 0.6, 0.09)
		burst.position = middle
		burst.one_shot = true
		burst.explosiveness = 1.0
		burst.initial_velocity_min = 0.7
		burst.initial_velocity_max = 1.5
		burst.gravity = Vector3(0, -1.6, 0)
		fx.add_child(burst)
	tween.chain().tween_interval(0.3)
	tween.chain().tween_callback(fx.queue_free)
	return fx


## A number that rises from `at` and fades: what a spell gave.
static func number(parent: Node, text: String, colour: Color, at: Vector3, size := 1.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = Style.font()
	label.font_size = 96
	label.outline_size = 28
	label.outline_modulate = Style.INK
	label.modulate = colour
	label.pixel_size = 0.004 * size
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 11
	label.outline_render_priority = 10
	label.position = at
	label.add_to_group(GROUP)
	parent.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", at.y + 0.3, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)
	return label


static func _new(parent: Node, at: Vector3) -> SpellFx:
	var fx := SpellFx.new()
	fx.position = at
	fx.add_to_group(GROUP)
	parent.add_child(fx)
	return fx


static func _plain(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	if colour.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


static func _ball(radius: float, colour: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = _plain(colour)
	var ball := MeshInstance3D.new()
	ball.mesh = sphere
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ball


## A diamond that always faces the camera.
static func _diamond(size: float, colour: Color) -> ArrayMesh:
	var half := size / 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, half, 0), Vector3(half * 0.6, 0, 0),
		Vector3(0, -half, 0), Vector3(0, half, 0), Vector3(0, -half, 0), Vector3(-half * 0.6, 0, 0)])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := _plain(colour)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	return mesh


static func _star(size: float, colour: Color) -> MeshInstance3D:
	var star := MeshInstance3D.new()
	star.mesh = _diamond(size, colour)
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return star


static func _sparks(colour: Color, amount: int, lifetime: float, size: float) -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.mesh = _diamond(size, colour)
	sparks.amount = amount
	sparks.lifetime = lifetime
	sparks.spread = 180.0
	sparks.gravity = Vector3.ZERO
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.06
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = fade
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sparks
