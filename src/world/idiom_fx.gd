## What the idiom spells look like: chunky faceted solids that take the town's sun and cast its
## shadows, with a little glow of their own. Each spell has one of these (data/spells.json names them);
## `play` puts it on whoever it is for, and it takes itself away when done. (Design approved for
## ENGC-370.)
class_name IdiomFx
extends SpellFx

const SECONDS := 2.2
const FIZZLED := 0.6    # the size of a spell that fizzles
const GLOW_LIGHT := 0.3 # of the light an effect throws, so as not to bleach the ground
## Every animation there is: each has a method of the same name, with a "_" before it.
const ALL: Array[String] = ["fire_burst", "hammer", "lightning", "star_volley", "wave",
	"stone_wall", "bubble", "shield", "vines", "ice_ring",
	"hearts", "healing_rain", "lantern", "sprout", "feathers",
	"smoke", "eye", "chains", "clock", "cards"]

static var _shaders := {}  # source -> Shader, so that a spell is not compiled again each time

var _near := Vector3.BACK  # along the ground towards the camera
var _right := Vector3.RIGHT
var _random := RandomNumberGenerator.new()
var _update := Callable()
var _materials := {}  # material -> how solid it is before it fades
var _lights: Array[OmniLight3D] = []


## Plays `animation` on someone `tall` whose feet are at `at`, cast from `from`. A fizzled spell is a
## small one.
static func play(parent: Node, animation: String, at: Vector3, tall: float, from: Vector3,
		fizzled := false) -> IdiomFx:
	var fx := make(parent, animation, at, tall, from, fizzled)
	var tween := fx.create_tween()
	tween.tween_method(fx.at_time, 0.0, 1.0, SECONDS)
	tween.tween_callback(fx.queue_free)
	return fx


## The effect standing at its first moment, to be run by `at_time`.
static func make(parent: Node, animation: String, at: Vector3, tall: float, from: Vector3,
		fizzled := false) -> IdiomFx:
	var fx := IdiomFx.new()
	fx.position = at
	fx.add_to_group(GROUP)
	parent.add_child(fx)
	fx._build(animation if animation in ALL else ALL[0], tall, from - at)
	if fizzled:
		fx.scale = Vector3.ONE * FIZZLED
	fx.at_time(0.0)
	return fx


func _build(animation: String, tall: float, from: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var back := (camera.global_position - position) * Vector3(1, 0, 1)
		if back.length() > 0.01:
			_near = back.normalized()
			_right = Vector3.UP.cross(_near)
	_random.seed = animation.hash()
	_update = call("_" + animation, tall, from)
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var material := part.material_override
		var standard := material as StandardMaterial3D
		_materials[material] = standard.albedo_color.a if standard else 1.0
	for light: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		_lights.append(light)


## The effect at `t`, from 0 to 1. It fades away at the end.
func at_time(t: float) -> void:
	_update.call(t)
	var solid := 1.0 - _in(t, 0.85, 0.15)
	# The town's renderer ignores GeometryInstance3D.transparency, so the materials themselves fade.
	for material: Material in _materials:
		var standard := material as StandardMaterial3D
		if standard:
			var alpha: float = _materials[material]
			standard.albedo_color.a = alpha * solid
			standard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha * solid < 1.0 \
				else BaseMaterial3D.TRANSPARENCY_DISABLED
		else:
			(material as ShaderMaterial).set_shader_parameter("fade", solid)
	for light in _lights:
		light.light_energy = float(light.get_meta("energy")) * solid * GLOW_LIGHT


# ---------------------------------------------------------------- strike

func _fire_burst(tall: float, _from: Vector3) -> Callable:
	var flames: Array = []
	for one: Array in [[0.46, 8, 0.14, 0.5, Color("e23b1c")], [0.25, 6, 0.17, 0.85, Color("ff7a1a")],
			[0.08, 3, 0.16, 1.15, Color("ffb01f")]]:
		for i in one[1]:
			var angle: float = i * TAU / one[1] + one[0] * 5.0
			var flame := Node3D.new()
			flame.position = Vector3(cos(angle), 0, sin(angle)) * one[0]
			add_child(flame)
			var wide: float = one[2]
			var high: float = one[3] * tall * _random.randf_range(0.75, 1.15)
			_add(flame, _lathe([Vector2(0.0, 0), Vector2(wide * 0.85, high * 0.1), Vector2(wide, high * 0.24),
				Vector2(wide * 0.62, high * 0.48), Vector2(wide * 0.34, high * 0.68), Vector2(wide * 0.15, high * 0.86),
				Vector2(0.0, high)], 7, 1.2, high * 0.2), one[4], 0.8)
			flames.append(flame)
	var core := _add(self, _lathe([Vector2(0, 0.05), Vector2(0.13, 0.2), Vector2(0.08, 0.5), Vector2(0, tall * 0.75)], 5),
		Color("fff0a0"), 1.2)
	core.position = _near * 0.28
	var embers := _bits(22, 0.06, [Color("ffd86b"), Color("ff8a2a")], 1.4)
	var scorch := _disc(0.75, Color(0.18, 0.08, 0.05, 0.55))
	var light := _light(Color("ff8a2a"), 2.4, 3.2, Vector3(0, 0.6, 0))
	return func(t: float) -> void:
		for i in flames.size():
			var grown := _bounce(_in(t, i * 0.012, 0.22))
			var flicker := 1.0 + 0.16 * sin(t * 55.0 + i * 2.1)
			flames[i].scale = Vector3(grown, grown * flicker, grown).max(Vector3.ONE * 0.001)
			flames[i].rotation = Vector3(0.1 * sin(t * 31.0 + i), t * 5.0 + i, 0.1 * cos(t * 27.0 + i))
		core.scale = Vector3.ONE * maxf(_bounce(_in(t, 0.05, 0.2)) * (1.0 + 0.2 * sin(t * 70.0)), 0.001)
		for i in embers.size():
			var up := fposmod(t * 1.5 + i * 0.173, 1.0)
			var angle := i * 2.4 + t * 3.0
			embers[i].position = Vector3(cos(angle) * (0.3 + up * 0.35), up * tall * 1.4, sin(angle) * (0.3 + up * 0.35))
			embers[i].rotation = Vector3(t * 9.0 + i, t * 7.0, i)
			embers[i].scale = Vector3.ONE * maxf((1.0 - up) * _in(t, 0.1, 0.1), 0.001)
		scorch.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.25), 0.001)
		light.set_meta("energy", 2.4 * _in(t, 0.0, 0.15) * (1.0 + 0.2 * sin(t * 45.0)))


func _hammer(tall: float, _from: Vector3) -> Callable:
	var pivot := Node3D.new()
	pivot.position = _right * 0.9 + _near * 0.35 + Vector3(0, tall * 0.5, 0)
	pivot.basis = Basis(_right, Vector3.UP, _near)
	add_child(pivot)
	var swing := Node3D.new()
	pivot.add_child(swing)
	var handle := _add(swing, _lathe([Vector2(0, 0), Vector2(0.09, 0.02), Vector2(0.065, 0.1), Vector2(0.065, 0.95),
		Vector2(0, 0.96)], 8), Color("8a5a2e"), 0.05)
	for y: float in [0.16, 0.25, 0.34]:
		_add(handle, _lathe([Vector2(0.07, 0), Vector2(0.085, 0.03), Vector2(0.07, 0.06)], 8), Color("b8432f"), 0.05)\
			.position.y = y
	var head := Node3D.new()
	head.position.y = 1.08
	swing.add_child(head)
	_add(head, _block(Vector3(0.78, 0.42, 0.44), 0.08), Color("c9c3cf"), 0.08)
	for x: float in [-0.27, 0.27]:
		_add(head, _block(Vector3(0.1, 0.48, 0.5), 0.03), Color("ffc53a"), 0.35).position.x = x
	var gem := _add(head, _lathe([Vector2(0, -0.11), Vector2(0.09, 0), Vector2(0, 0.11)], 6), Color("7fd4ff"), 1.0)
	gem.position.z = 0.25
	var rocks: Array = []
	for i in 12:
		var rock := _add(self, _blob(_random.randf_range(0.07, 0.13), 0.35), Color("b7a58c"), 0.0)
		rocks.append([rock, i * TAU / 12.0, _random.randf_range(0.65, 1.0)])
	var ring := _ring(0.55, 0.05, Color("fff0b0"), 1.0)
	var stars: Array[MeshInstance3D] = []
	for i in 8:
		stars.append(_add(self, _puffy(_star_points(0.13, 5), 0.05, 0.05), [Color("ffd23f"), Color.WHITE][i % 2], 0.9))
	var light := _light(Color("ffe08a"), 3.0, 3.0, Vector3(0, tall * 0.8, 0) + _near * 0.5)
	return func(t: float) -> void:
		var fall := pow(_in(t, 0.16, 0.22), 2.2)
		swing.rotation.z = lerpf(-0.75, 1.2, fall) + 0.07 * sin(_in(t, 0.38, 0.2) * PI * 3.0)
		swing.scale = Vector3.ONE * maxf(_bounce(_in(t, 0.0, 0.14)) * tall * 0.78, 0.001)
		var burst := _in(t, 0.38, 0.4)
		for one: Array in rocks:
			var angle: float = one[1]
			one[0].position = Vector3(cos(angle), 0, sin(angle)) * burst * one[2] \
				+ Vector3(0, sin(burst * PI) * 0.45 * one[2], 0)
			one[0].rotation = Vector3(burst * 5.0 + angle, burst * 3.0, angle)
			one[0].scale = Vector3.ONE * (1.0 if burst > 0.0 else 0.001)
		ring.scale = Vector3.ONE * maxf(burst * 2.0, 0.001)
		for i in stars.size():
			var angle := i * TAU / stars.size()
			stars[i].position = Vector3(0, tall * 0.85, 0) + _near * 0.55 \
				+ (_right * cos(angle) + Vector3.UP * sin(angle)) * (0.2 + burst * 0.65)
			stars[i].basis = Basis(_right, Vector3.UP, _near) * Basis(Vector3.UP, t * 8.0 + i)
			stars[i].scale = Vector3.ONE * maxf(sin(burst * PI), 0.001)
		light.set_meta("energy", 3.5 * sin(burst * PI))


func _lightning(tall: float, _from: Vector3) -> Callable:
	var shape := PackedVector2Array([Vector2(0.4, 1.93), Vector2(-0.15, 0.93), Vector2(0.19, 0.93), Vector2(-0.17, 0.0),
		Vector2(0.7, 1.13), Vector2(0.32, 1.13), Vector2(0.7, 1.93)])
	var bolt := Node3D.new()
	bolt.basis = Basis(_right, Vector3.UP, _near)
	bolt.position = _near * 0.4
	add_child(bolt)
	_add(bolt, _extrude(shape, 0.2), Color("ffd91f"), 0.8)
	var inner := PackedVector2Array()
	for p in shape:
		inner.append((p - Vector2(0.25, 1.0)) * 0.62 + Vector2(0.25, 1.0))
	_add(bolt, _extrude(inner, 0.23), Color("fffbd0"), 1.6)
	var forks: Array = []
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([Vector3(0.1 * side, tall * 0.9, 0), Vector3(0.45 * side, tall * 0.75, 0.1),
			Vector3(0.35 * side, tall * 0.5, -0.05), Vector3(0.7 * side, tall * 0.28, 0.1)])
		var fork := _add(self, _tube(path, [0.05, 0.04, 0.03, 0.0], 4), Color("ffe45c"), 1.3)
		fork.basis = Basis(_right, Vector3.UP, _near)
		forks.append(fork)
	var ring := _ring(0.55, 0.05, Color("fff7b0"), 1.3)
	var sparks := _bits(18, 0.07, [Color("ffe45c"), Color.WHITE], 1.5)
	var scorch := _disc(0.6, Color(0.2, 0.15, 0.08, 0.5))
	var light := _light(Color("fff2a0"), 4.0, 4.0, Vector3(0, tall * 0.7, 0) + _near * 0.6)
	return func(t: float) -> void:
		var struck := _in(t, 0.14, 0.09)
		var flicker := t > 0.23 and t < 0.6 and int(t * 36.0) % 4 == 0
		bolt.position.y = (1.0 - struck) * 2.6
		bolt.scale = Vector3.ONE * (tall * 0.98 if struck > 0.0 else 0.001)
		bolt.visible = not flicker
		for fork: MeshInstance3D in forks:
			fork.visible = t > 0.23 and not flicker and t < 0.7
		var burst := _in(t, 0.22, 0.45)
		ring.scale = Vector3.ONE * maxf(burst * 1.8, 0.001)
		scorch.scale = Vector3.ONE * maxf(_in(t, 0.22, 0.05), 0.001)
		for i in sparks.size():
			var angle := i * 2.4
			sparks[i].position = Vector3(cos(angle), 0, sin(angle)) * burst * 0.8 \
				+ Vector3(0, sin(burst * PI) * (0.25 + 0.04 * (i % 7)), 0)
			sparks[i].rotation = Vector3(t * 11.0 + i, i, t * 8.0)
			sparks[i].scale = Vector3.ONE * maxf(sin(burst * PI), 0.001)
		light.set_meta("energy", 4.5 * sin(_in(t, 0.16, 0.4) * PI))


func _star_volley(tall: float, from: Vector3) -> Callable:
	var start_at := from + Vector3(0, 0.8, 0)
	var stars: Array = []
	var colours := [Color("ffc21f"), Color("ff8a2a"), Color("fff1a8")]
	for i in 11:
		var star := Node3D.new()
		add_child(star)
		_add(star, _puffy(_star_points(0.2, 5), 0.07, 0.07), colours[i % 3], 0.6)
		var trail: Array = []
		for k in 4:
			var spark := _add(self, _lathe([Vector2(0, -0.05), Vector2(0.035, 0), Vector2(0, 0.05)], 4), colours[i % 3], 1.3)
			trail.append(spark)
		var angle := i * 2.4
		var end := _right * cos(angle) * 0.42 + Vector3(0, tall * (0.3 + 0.7 * fposmod(i * 0.37, 1.0)), 0) \
			+ _near * (0.35 + 0.2 * sin(angle))
		stars.append([star, end, angle, trail])
	var light := _light(Color("ffd06b"), 2.0, 3.0, Vector3(0, tall * 0.7, 0) + _near * 0.5)
	var at := func(one: Array, flown: float) -> Vector3:
		return start_at.lerp(one[1], flown) \
			+ (Vector3.UP * 0.6 + _right * sin(one[2]) * 0.7) * sin(flown * PI)
	return func(t: float) -> void:
		for i in stars.size():
			var flown := _in(t, i * 0.03, 0.34)
			var one: Array = stars[i]
			var star: Node3D = one[0]
			var after := _in(t, i * 0.03 + 0.34, 0.25)
			star.position = at.call(one, flown) + (one[1] - Vector3(0, tall * 0.6, 0)) * after * 0.5
			star.basis = Basis(_right, Vector3.UP, _near) * Basis(Vector3.UP, t * 9.0 + i) * Basis(Vector3.BACK, t * 6.0 + i)
			star.scale = Vector3.ONE * maxf(float(flown > 0.0) * (1.0 - 0.6 * after), 0.001)
			for k in one[3].size():
				var behind := maxf(flown - 0.07 * (k + 1), 0.0)
				var spark: MeshInstance3D = one[3][k]
				spark.position = at.call(one, behind)
				spark.scale = Vector3.ONE * maxf((1.0 - k * 0.2) * float(behind > 0.0) * (1.0 - _in(flown, 0.9, 0.1)), 0.001)
		light.set_meta("energy", 2.0 * sin(_in(t, 0.25, 0.5) * PI))


func _wave(tall: float, _from: Vector3) -> Callable:
	# The side of a breaking wave: along the way it goes, and up.
	var side := PackedVector2Array([Vector2(-0.95, 0.0), Vector2(-0.6, 0.28), Vector2(-0.3, 0.72), Vector2(0.05, 1.0),
		Vector2(0.4, 1.02), Vector2(0.64, 0.86), Vector2(0.7, 0.66), Vector2(0.56, 0.72), Vector2(0.4, 0.76),
		Vector2(0.24, 0.66), Vector2(0.22, 0.44), Vector2(0.36, 0.2), Vector2(0.62, 0.06), Vector2(0.8, 0.0)])
	var wave := Node3D.new()
	add_child(wave)
	_add(wave, _swept(side, 11, 0.95), Color("2596d6"), 0.35)
	var lower := PackedVector2Array()
	for p in side:
		lower.append(Vector2(p.x * 1.18 - 0.12, p.y * 0.5))
	_add(wave, _swept(lower, 11, 1.1), Color("6cd0ee"), 0.4)
	var lip := PackedVector3Array()
	var lip_wide: Array = []
	for i in 12:
		var k := i / 11.0 - 0.5
		var tall_here := cos(k * PI * 0.28)
		lip.append(Vector3(k * 0.95, side[6].y * tall_here, side[6].x * (0.6 + 0.4 * tall_here)))
		lip_wide.append(0.035 + 0.035 * tall_here)
	_add(wave, _tube(lip, lip_wide, 6), Color("f4fdff"), 0.5)
	var foam: Array = []
	for i in 26:
		var along := _random.randf_range(-0.5, 0.5)
		var tall_here := cos(along * PI * 0.28)
		var crest: Vector2 = side[4 + _random.randi() % 3]
		var drop := _add(wave, _smooth(_random.randf_range(0.03, 0.065)), Color("f4fdff"), 0.5)
		foam.append([drop, Vector3(along * 0.95, crest.y * tall_here + 0.02, crest.x * (0.6 + 0.4 * tall_here)), i])
	var spray := _bits(20, 0.06, [Color("dff4ff"), Color("7fd0f5")], 0.6)
	var pool := _disc(0.9, Color(0.35, 0.72, 0.9, 0.45))
	return func(t: float) -> void:
		var rolled := _in(t, 0.0, 0.72)
		var high := maxf(sin(_in(t, 0.0, 0.92) * PI), 0.01) * tall * 0.9
		wave.position = _right * lerpf(-1.5, 0.25, rolled) + _near * 0.45
		# The wave faces the way it goes, with its side view towards the camera.
		wave.basis = Basis(-_near, Vector3.UP, _right) * Basis.from_scale(Vector3(1.0, high, high * 0.9).max(Vector3.ONE * 0.001))
		for one: Array in foam:
			var drop: MeshInstance3D = one[0]
			drop.position = one[1] + Vector3(0, 0.06 * sin(t * 40.0 + one[2]), 0)
			drop.scale = Vector3(1.0, 1.0 / maxf(high, 0.3), 1.0 / maxf(high * 0.85, 0.3)) * maxf(_in(t, 0.12, 0.2), 0.001)
		for i in spray.size():
			var up := fposmod(t * 2.0 + i * 0.137, 1.0)
			spray[i].position = wave.position + _right * (0.5 + up * 0.6) + _near * (sin(i * 2.1) * 0.8) \
				+ Vector3(0, high * (0.8 + 0.5 * sin(up * PI) - up * 0.8), 0)
			spray[i].scale = Vector3.ONE * maxf(sin(up * PI) * _in(t, 0.2, 0.2), 0.001)
		pool.scale = Vector3.ONE * maxf(_in(t, 0.1, 0.5), 0.001)


# ---------------------------------------------------------------- guard

func _stone_wall(tall: float, _from: Vector3) -> Callable:
	var stones: Array = []
	var greys := [Color("b9ac9c"), Color("a89b8d"), Color("c7bcae"), Color("968a80")]
	for i in 12:
		var stone := Node3D.new()
		add_child(stone)
		var high := tall * _random.randf_range(0.34, 0.5)
		var under := _add(stone, _block(Vector3(0.32, high * 0.6, 0.24), 0.07, 0.035), greys[i % 4], 0.0)
		under.position.y = high * 0.3
		var over := _add(stone, _block(Vector3(0.26, high * 0.42, 0.2), 0.06, 0.035), greys[(i + 1) % 4], 0.0)
		over.position.y = high * 0.81
		over.rotation.y = _random.randf_range(-0.25, 0.25)
		var angle := i * TAU / 12.0
		stone.position = Vector3(cos(angle), 0, sin(angle)) * 0.68
		stone.rotation.y = PI / 2.0 - angle
		stones.append(stone)
	var pebbles: Array = []
	for i in 14:
		var pebble := _add(self, _blob(_random.randf_range(0.035, 0.07), 0.3), greys[i % 4], 0.0)
		var angle := i * 2.4
		pebble.position = Vector3(cos(angle), 0, sin(angle)) * _random.randf_range(0.82, 1.0) + Vector3(0, 0.04, 0)
		pebbles.append(pebble)
	var dust := _puffs(10, 0.15, Color(0.86, 0.74, 0.54, 0.55))
	var ring := _ring(0.68, 0.035, Color("ffd9a0"), 0.6)
	return func(t: float) -> void:
		for i in stones.size():
			var risen := _in(t, (i % 4) * 0.035 + i * 0.008, 0.24)
			stones[i].position.y = (_bounce(risen) - 1.0) * tall * 0.55
			stones[i].scale = Vector3.ONE * (1.0 if risen > 0.0 else 0.001)
		for i in pebbles.size():
			pebbles[i].scale = Vector3.ONE * maxf(_bounce(_in(t, 0.12 + i * 0.01, 0.15)), 0.001)
		for i in dust.size():
			var angle := i * TAU / dust.size()
			var out := _in(t, 0.04 + (i % 3) * 0.05, 0.45)
			dust[i].position = Vector3(cos(angle), 0, sin(angle)) * (0.72 + out * 0.4) + Vector3(0, 0.1 + out * 0.2, 0)
			dust[i].scale = Vector3.ONE * maxf(sin(out * PI), 0.001)
		ring.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.2), 0.001)


func _bubble(tall: float, _from: Vector3) -> Callable:
	var radius := tall * 0.66
	var shell := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	var film := ShaderMaterial.new()
	film.shader = _shader("""
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform float fade = 1.0;
void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.8);
	vec3 sheen = 0.5 + 0.5 * cos(6.2831 * (edge * 0.9 + UV.y + TIME * 0.2 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(vec3(0.62, 0.86, 1.0), sheen, 0.35 * edge) + vec3(0.2) * edge;
	ALPHA = (0.08 + 0.82 * edge) * fade;
}
""")
	shell.mesh = sphere
	shell.material_override = film
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	var shine: Array = []
	for one: Array in [[0.1, -0.55, 0.62], [0.055, -0.7, 0.36]]:
		var dot := _add(self, _smooth(one[0]), Color.WHITE, 1.2)
		shine.append([dot, (_near * 0.72 + _right * one[1] + Vector3.UP * one[2]).normalized()])
	var little: Array = []
	for i in 7:
		var bubble := shell.duplicate() as MeshInstance3D
		add_child(bubble)
		little.append(bubble)
	var ring := _ring(radius * 0.9, 0.03, Color("bfe6ff"), 1.0)
	var light := _light(Color("9fd8ff"), 1.2, 2.5, Vector3(0, tall * 0.5, 0) + _near * 0.4)
	return func(t: float) -> void:
		var grown := _bounce(_in(t, 0.0, 0.32))
		var wobble := 0.035 * sin(t * 30.0)
		var middle := Vector3(0, tall * 0.5, 0)
		shell.position = middle
		shell.scale = Vector3(grown * (1.0 + wobble), grown * (1.0 - wobble), grown * (1.0 + wobble)).max(Vector3.ONE * 0.001)
		for one: Array in shine:
			one[0].position = middle + one[1] * radius * grown * 1.01
			one[0].basis = (Basis.looking_at(-one[1]) * Basis(Vector3.BACK, -0.7)).scaled_local(
				Vector3(1.3, 0.55, 0.15) * maxf(grown, 0.001))
		for i in little.size():
			var angle := i * TAU / little.size() + t * 3.0
			var up := fposmod(t * 0.9 + i * 0.31, 1.0)
			little[i].position = Vector3(cos(angle) * (radius + 0.16), up * tall * 1.2, sin(angle) * (radius + 0.16))
			little[i].scale = Vector3.ONE * maxf((0.08 + 0.07 * (i % 3)) * sin(up * PI) * grown, 0.001)
		ring.scale = Vector3.ONE * maxf(grown, 0.001)
		light.set_meta("energy", 1.2 * grown)


func _shield(tall: float, _from: Vector3) -> Callable:
	var outline := PackedVector2Array([Vector2(0, 0.36), Vector2(0.17, 0.32), Vector2(0.31, 0.26), Vector2(0.31, 0.02),
		Vector2(0.27, -0.16), Vector2(0.16, -0.29), Vector2(0, -0.4), Vector2(-0.16, -0.29), Vector2(-0.27, -0.16),
		Vector2(-0.31, 0.02), Vector2(-0.31, 0.26), Vector2(-0.17, 0.32)])
	var face := PackedVector2Array()
	for p in outline:
		face.append(p * 0.8)
	var shields: Array[Node3D] = []
	for i in 3:
		var shield := Node3D.new()
		add_child(shield)
		_add(shield, _puffy(outline, 0.07, 0.03), Color("ffc53a"), 0.3)
		_add(shield, _puffy(face, 0.09, 0.05), Color("2f77e0"), 0.35).position.z = 0.012
		_add(shield, _puffy(_star_points(0.12, 5), 0.04, 0.05), Color("ffe58a"), 0.8).position.z = 0.1
		for y: float in [0.23, -0.27]:
			_add(shield, _blob(0.03, 0.0, 8), Color("fff3c4"), 0.6).position = Vector3(0, y, 0.085)
		shields.append(shield)
	var ring := _ring(0.74, 0.03, Color("9fd8ff"), 1.2)
	var inner := _ring(0.62, 0.015, Color("ffe58a"), 1.2)
	var motes := _bits(14, 0.05, [Color("9fd8ff"), Color("ffe58a")], 1.4)
	var light := _light(Color("8fc4ff"), 1.5, 2.8, Vector3(0, tall * 0.6, 0))
	return func(t: float) -> void:
		var grown := _bounce(_in(t, 0.0, 0.3))
		for i in shields.size():
			var angle := i * TAU / 3.0 + t * 3.6 + atan2(_near.z, _near.x) + 0.9
			var out := Vector3(cos(angle), 0, sin(angle))
			shields[i].position = out * (0.4 + 0.34 * grown) + Vector3(0, tall * 0.48 + 0.05 * sin(t * 14.0 + i * 2.0), 0)
			shields[i].basis = Basis.looking_at(-out).scaled(Vector3.ONE * maxf(grown * tall * 0.95, 0.001))
		ring.scale = Vector3.ONE * maxf(grown, 0.001)
		inner.scale = Vector3.ONE * maxf(_in(t, 0.1, 0.25), 0.001)
		for i in motes.size():
			var up := fposmod(t * 1.3 + i * 0.219, 1.0)
			motes[i].position = Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.7 + Vector3(0, up * tall, 0)
			motes[i].scale = Vector3.ONE * maxf(sin(up * PI) * grown, 0.001)
		light.set_meta("energy", 1.5 * grown)


func _vines(tall: float, _from: Vector3) -> Callable:
	var vines: Array = []
	var leaves: Array = []
	for i in 5:
		var start_angle := i * TAU / 5.0
		var path := PackedVector3Array()
		var radii: Array = []
		var high := tall * _random.randf_range(0.72, 0.98)
		for s in 25:
			var k := s / 24.0
			var angle := start_angle + k * 4.6
			var radius := 0.66 - 0.2 * k + 0.05 * sin(k * 11.0 + i)
			path.append(Vector3(cos(angle) * radius, k * high, sin(angle) * radius))
			radii.append(0.05 * (1.0 - k * 0.8))
		var vine := _add(self, _tube(path, radii, 6), [Color("3f8f3a"), Color("56a83f")][i % 2], 0.08)
		vines.append(vine)
		for s: int in [6, 11, 16, 21, 24]:
			var leaf := Node3D.new()
			leaf.position = path[s]
			add_child(leaf)
			var out := Vector3(path[s].x, 0, path[s].z).normalized()
			var blade := _add(leaf, _puffy(_leaf_points(0.24, 0.13), 0.015, 0.03), [Color("7ccf4a"), Color("98de62")][s % 2], 0.12)
			blade.position.y = 0.1
			leaf.basis = Basis.looking_at(-out) * Basis(Vector3.BACK, _random.randf_range(-1.1, 1.1)) * Basis(Vector3.RIGHT, 0.5)
			leaves.append([leaf, leaf.basis, i * 0.035 + s / 24.0 * 0.35])
		var bud := _add(self, _blob(0.065, 0.1), Color("ff9ec2"), 0.25)
		bud.position = path[18] + Vector3(0, 0.05, 0)
		leaves.append([bud, bud.basis, 0.45 + i * 0.03])
	var soil := _disc(0.74, Color(0.36, 0.25, 0.14, 0.45))
	return func(t: float) -> void:
		for i in vines.size():
			var grown := _in(t, i * 0.035, 0.38)
			# It comes out of the ground, winding as it grows.
			vines[i].scale = Vector3(1.0, maxf(grown, 0.001), 1.0)
			vines[i].rotation.y = (1.0 - grown) * -2.0
		for one: Array in leaves:
			var grown := _bounce(_in(t, 0.08 + one[2], 0.18))
			one[0].basis = (one[1] as Basis).scaled(Vector3.ONE * maxf(grown, 0.001))
		soil.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.2), 0.001)


func _ice_ring(tall: float, _from: Vector3) -> Callable:
	var crystals: Array = []
	var shades := [Color(0.55, 0.85, 1.0, 0.92), Color(0.78, 0.95, 1.0, 0.92), Color(0.42, 0.72, 0.98, 0.92)]
	for i in 11:
		var group := Node3D.new()
		var angle := i * TAU / 11.0
		group.position = Vector3(cos(angle), 0, sin(angle)) * 0.7
		add_child(group)
		var high := tall * (0.46 if i % 2 == 0 else 0.3)
		for k in 3:
			var h := high * (1.0 if k == 0 else 0.55)
			var w := 0.095 if k == 0 else 0.06
			var crystal := _add(group, _lathe([Vector2(w * 0.8, 0), Vector2(w, h * 0.72), Vector2(0, h)], 6), shades[(i + k) % 3], 0.4)
			if k > 0:
				var lean := 0.55 * (1.0 if k == 1 else -1.0)
				crystal.position = Vector3(-sin(angle), 0, cos(angle)) * 0.11 * (1.0 if k == 1 else -1.0)
				crystal.basis = Basis(Vector3(cos(angle), 0, sin(angle)), lean)
		crystals.append(group)
	var shards: Array = []
	for i in 9:
		shards.append(_add(self, _lathe([Vector2(0, -0.11), Vector2(0.055, 0), Vector2(0, 0.11)], 5), shades[i % 3], 0.8))
	var frost := _disc(0.88, Color(0.82, 0.95, 1.0, 0.6))
	var mist := _puffs(9, 0.14, Color(0.85, 0.95, 1.0, 0.35))
	var light := _light(Color("9fe0ff"), 1.6, 2.8, Vector3(0, 0.6, 0))
	return func(t: float) -> void:
		for i in crystals.size():
			var risen := _bounce(_in(t, i * 0.02, 0.22))
			crystals[i].scale = Vector3.ONE * maxf(risen, 0.001)
		for i in shards.size():
			var angle := i * TAU / shards.size() + t * 5.0
			shards[i].position = Vector3(cos(angle) * 0.55, tall * 0.62 + 0.1 * sin(angle * 2.0), sin(angle) * 0.55)
			shards[i].rotation = Vector3(0.4, t * 8.0 + i, 0.3)
			shards[i].scale = Vector3.ONE * maxf(_in(t, 0.2, 0.2), 0.001)
		frost.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.25), 0.001)
		for i in mist.size():
			var angle := i * TAU / mist.size() + t
			mist[i].position = Vector3(cos(angle), 0, sin(angle)) * 0.82 + Vector3(0, 0.07, 0)
			mist[i].scale = Vector3(1.0, 0.5, 1.0) * maxf(_in(t, 0.1, 0.3), 0.001)
		light.set_meta("energy", 1.6 * _in(t, 0.0, 0.25))


# ---------------------------------------------------------------- support

func _hearts(tall: float, _from: Vector3) -> Callable:
	var points := PackedVector2Array()
	for s in 30:
		var a := s * TAU / 30.0
		points.append(Vector2(16.0 * pow(sin(a), 3), 13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a)) * 0.0095)
	var shape := _puffy(points, 0.06, 0.09, Vector2(0, -0.02))
	var hearts: Array = []
	for i in 11:
		var heart := _add(self, shape, [Color("ff4f7d"), Color("ff8fab"), Color("ff6f91")][i % 3], 0.4)
		var angle := i * 2.4
		hearts.append([heart, Vector3(cos(angle), 0, sin(angle)) * _random.randf_range(0.45, 0.68), _random.randf_range(0.65, 1.2)])
	var motes := _bits(16, 0.05, [Color("ffd0dc"), Color.WHITE], 1.3)
	var ring := _ring(0.62, 0.03, Color("ff9ab5"), 1.0)
	var light := _light(Color("ff9ab5"), 1.4, 2.8, Vector3(0, tall * 0.7, 0))
	return func(t: float) -> void:
		for i in hearts.size():
			var up := _in(t, i * 0.045, 0.52)
			var angle := up * 2.5
			var at: Vector3 = (hearts[i][1] as Vector3).rotated(Vector3.UP, angle)
			hearts[i][0].position = at + Vector3(0, tall * (0.15 + up * 1.05), 0)
			hearts[i][0].basis = (Basis(_right, Vector3.UP, _near) * Basis(Vector3.UP, sin(up * 6.0 + i) * 0.7)).scaled(
				Vector3.ONE * maxf(_bounce(minf(up * 3.0, 1.0)) * hearts[i][2] * (1.0 - 0.6 * _in(up, 0.75, 0.25)), 0.001))
		for i in motes.size():
			var up := fposmod(t * 1.1 + i * 0.173, 1.0)
			motes[i].position = Vector3(cos(i * 2.4 + t * 2.0), 0, sin(i * 2.4 + t * 2.0)) * 0.6 + Vector3(0, up * tall * 1.2, 0)
			motes[i].scale = Vector3.ONE * maxf(sin(up * PI), 0.001)
		ring.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.25), 0.001)
		light.set_meta("energy", 1.4 * sin(_in(t, 0.0, 1.0) * PI))


func _healing_rain(tall: float, _from: Vector3) -> Callable:
	var cloud := Node3D.new()
	add_child(cloud)
	for one: Array in [[0.0, 0.06, 0.0, 0.3], [-0.32, 0.0, 0.05, 0.22], [0.33, 0.01, -0.04, 0.23], [0.14, -0.02, 0.24, 0.2],
			[-0.16, -0.03, -0.22, 0.21], [-0.5, -0.05, -0.02, 0.13], [0.52, -0.05, 0.05, 0.13]]:
		var puff := _add(cloud, _smooth(one[3]), Color("fffaf0"), 0.25)
		puff.position = Vector3(one[0], one[1], one[2])
	var drop := _lathe([Vector2(0, -0.075), Vector2(0.045, -0.04), Vector2(0.032, 0.02), Vector2(0, 0.11)], 6)
	var drops: Array = []
	for i in 30:
		var node := _add(self, drop, [Color("ffd23f"), Color("ffe27a"), Color("9ff0b4")][i % 3], 0.9)
		var angle := _random.randf() * TAU
		var out := sqrt(_random.randf()) * 0.66
		drops.append([node, Vector3(cos(angle) * out, 0, sin(angle) * out), _random.randf()])
	var splashes: Array = []
	for i in 7:
		var splash := _ring(0.1, 0.014, Color("ffe27a"), 1.2)
		var angle := i * 2.4
		splash.position = Vector3(cos(angle), 0, sin(angle)) * (0.25 + 0.07 * i) + Vector3(0, 0.03, 0)
		splashes.append(splash)
	var ring := _ring(0.74, 0.035, Color("ffd23f"), 0.9)
	var light := _light(Color("ffe08a"), 1.6, 3.0, Vector3(0, tall, 0) + _near * 0.4)
	return func(t: float) -> void:
		cloud.position = Vector3(0, tall + 0.55 + 0.04 * sin(t * 14.0), 0)
		cloud.scale = Vector3.ONE * maxf(_bounce(_in(t, 0.0, 0.25)), 0.001)
		for one: Array in drops:
			var fallen := fposmod(one[2] + t * 2.4, 1.0)
			one[0].position = one[1] + Vector3(0, (1.0 - fallen) * (tall + 0.42) + 0.05, 0)
			one[0].scale = Vector3.ONE * maxf(_in(t, 0.12 + one[2] * 0.15, 0.08), 0.001)
		for i in splashes.size():
			var wet := fposmod(t * 3.0 + i * 0.29, 1.0)
			splashes[i].scale = Vector3(wet + 0.2, 1.0, wet + 0.2) * maxf((1.0 - wet) * float(t > 0.25), 0.001)
		ring.scale = Vector3.ONE * maxf(_in(t, 0.15, 0.3), 0.001)
		light.set_meta("energy", 1.6 * _in(t, 0.0, 0.25))


func _lantern(tall: float, _from: Vector3) -> Callable:
	var lanterns: Array[Node3D] = []
	for i in 6:
		var lantern := Node3D.new()
		add_child(lantern)
		_add(lantern, _lathe([Vector2(0.06, -0.14), Vector2(0.125, -0.09), Vector2(0.145, 0), Vector2(0.125, 0.09),
			Vector2(0.06, 0.14)], 8), [Color("ff9d2e"), Color("ffb938")][i % 2], 1.0)
		for y: float in [-0.165, 0.165]:
			_add(lantern, _lathe([Vector2(0, -0.028), Vector2(0.08, -0.028), Vector2(0.08, 0.028), Vector2(0, 0.028)], 8),
				Color("7a3b24"), 0.0).position.y = y
		for k in 8:
			var rib := _add(lantern, _tube(PackedVector3Array([Vector3(0.062, -0.14, 0), Vector3(0.128, -0.09, 0),
				Vector3(0.149, 0, 0), Vector3(0.128, 0.09, 0), Vector3(0.062, 0.14, 0)]), [0.009, 0.009, 0.009, 0.009, 0.009], 4),
				Color("c2521f"), 0.15)
			rib.rotation.y = k * TAU / 8.0
		_add(lantern, _lathe([Vector2(0, -0.31), Vector2(0.035, -0.28), Vector2(0.012, -0.2), Vector2(0, -0.19)], 6),
			Color("d8372f"), 0.2)
		_add(lantern, _tube(PackedVector3Array([Vector3(0, 0.19, 0), Vector3(0.035, 0.23, 0), Vector3(0, 0.27, 0),
			Vector3(-0.035, 0.23, 0), Vector3(0, 0.19, 0)]), [0.01, 0.01, 0.01, 0.01, 0.01], 4), Color("ffc53a"), 0.4)
		lanterns.append(lantern)
	var motes := _bits(14, 0.04, [Color("ffd86b"), Color("fff0b0")], 1.5)
	var ring := _ring(0.76, 0.02, Color("ffb938"), 1.0)
	var light := _light(Color("ffb14a"), 2.2, 2.6, Vector3(0, tall * 0.6, 0))
	return func(t: float) -> void:
		var out := _bounce(_in(t, 0.0, 0.32))
		for i in lanterns.size():
			var angle := i * TAU / lanterns.size() + t * 3.2
			lanterns[i].position = Vector3(cos(angle) * 0.76 * out,
				tall * (0.3 + 0.45 * _in(t, 0.0, 1.0)) + 0.1 * sin(angle * 2.0 + i), sin(angle) * 0.76 * out)
			lanterns[i].rotation = Vector3(0.12 * sin(t * 17.0 + i), angle, 0.12 * cos(t * 15.0 + i))
			lanterns[i].scale = Vector3.ONE * maxf(out, 0.001)
		for i in motes.size():
			var up := fposmod(t * 1.2 + i * 0.219, 1.0)
			motes[i].position = Vector3(cos(i * 2.4) * 0.7, up * tall * 1.2, sin(i * 2.4) * 0.7)
			motes[i].scale = Vector3.ONE * maxf(sin(up * PI) * out, 0.001)
		ring.scale = Vector3.ONE * maxf(out, 0.001)
		light.set_meta("energy", 2.2 * out)


func _sprout(tall: float, _from: Vector3) -> Callable:
	var petal := _puffy(_leaf_points(0.11, 0.075), 0.015, 0.025)
	var blade := _puffy(_leaf_points(0.3, 0.14), 0.018, 0.035)
	var flowers: Array = []
	var leaves: Array = []
	for i in 13:
		var angle := i * TAU / 13.0
		var at := Vector3(cos(angle), 0, sin(angle)) * (0.52 + 0.24 * (i % 2))
		for k in 2:
			var leaf := _add(self, blade, [Color("69bd45"), Color("8fd75c")][(i + k) % 2], 0.08)
			var turn := angle + (k - 0.5) * 2.2
			var away := Vector3(cos(turn), 0, sin(turn))
			leaf.position = at + away * 0.1 + Vector3(0, 0.07, 0)
			var lie := Basis(away.cross(Vector3.UP).normalized(), away, Vector3.UP)
			leaf.basis = Basis(away.cross(Vector3.UP).normalized(), 0.45) * lie
			leaves.append([leaf, leaf.basis, i * 0.018])
		var flower := Node3D.new()
		add_child(flower)
		var high := _random.randf_range(0.2, 0.46) * tall / 1.1
		var stem := _add(self, _tube(PackedVector3Array([at, at + Vector3(0, high, 0)]), [0.022, 0.018], 5), Color("4f9e37"), 0.05)
		var colour: Color = [Color("ffffff"), Color("ff8fb1"), Color("ffd23f"), Color("b48cff")][i % 4]
		for k in 5:
			var p := _add(flower, petal, colour, 0.25)
			var a := k * TAU / 5.0
			var away := Vector3(cos(a), 0, sin(a))
			p.position = away * 0.085
			p.basis = Basis(away.cross(Vector3.UP).normalized(), 0.35) * Basis(away.cross(Vector3.UP).normalized(), away, Vector3.UP)
		_add(flower, _blob(0.05, 0.08), Color("ff9d2e"), 0.5).position.y = 0.025
		flowers.append([flower, at, high, stem, i * 0.028])
	var motes := _bits(16, 0.045, [Color("c8ff9a"), Color("fff0b0")], 1.4)
	var soil := _disc(0.9, Color(0.4, 0.62, 0.2, 0.35))
	var light := _light(Color("b8f08a"), 1.0, 2.6, Vector3(0, 0.6, 0))
	return func(t: float) -> void:
		for one: Array in leaves:
			one[0].basis = (one[1] as Basis).scaled(Vector3.ONE * maxf(_bounce(_in(t, one[2], 0.2)), 0.001))
		for one: Array in flowers:
			var grown := _in(t, 0.15 + one[4], 0.22)
			one[3].scale = Vector3(1.0, maxf(grown, 0.001), 1.0)
			one[3].position.y = 0.0
			one[0].position = one[1] + Vector3(0, one[2] * grown, 0)
			one[0].rotation = Vector3(0.12 * sin(t * 9.0 + one[4] * 40.0), t * 1.5, 0.12 * cos(t * 7.0))
			one[0].scale = Vector3.ONE * maxf(_bounce(_in(t, 0.28 + one[4], 0.2)), 0.001)
		for i in motes.size():
			var up := fposmod(t * 1.1 + i * 0.173, 1.0)
			motes[i].position = Vector3(cos(i * 2.4) * 0.62, up * tall * 0.9, sin(i * 2.4) * 0.62)
			motes[i].scale = Vector3.ONE * maxf(sin(up * PI) * _in(t, 0.2, 0.2), 0.001)
		soil.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.25), 0.001)
		light.set_meta("energy", 1.0 * _in(t, 0.0, 0.3))


func _feathers(tall: float, _from: Vector3) -> Callable:
	var outline := PackedVector2Array([Vector2(0, -0.17), Vector2(0.045, -0.12), Vector2(0.075, -0.02), Vector2(0.07, 0.09),
		Vector2(0.04, 0.17), Vector2(0, 0.2), Vector2(-0.04, 0.17), Vector2(-0.075, 0.07), Vector2(-0.045, 0.03),
		Vector2(-0.075, -0.01), Vector2(-0.055, -0.11)])
	var vane := _puffy(outline, 0.008, 0.018)
	var quill := _tube(PackedVector3Array([Vector3(0, -0.25, 0.012), Vector3(0.008, -0.05, 0.028), Vector3(0, 0.17, 0.012)]),
		[0.012, 0.01, 0.003], 4)
	var feathers: Array = []
	for i in 15:
		var feather := Node3D.new()
		add_child(feather)
		_add(feather, vane, [Color("ffffff"), Color("eef6ff"), Color("fff6e4")][i % 3], 0.3)
		_add(feather, quill, Color("e9c47c"), 0.3)
		var angle := i * 2.4
		feathers.append([feather, Vector3(cos(angle), 0, sin(angle)) * _random.randf_range(0.6, 0.88),
			_random.randf_range(0.95, 1.55), _random.randf_range(0.8, 1.15)])
	var motes := _bits(18, 0.045, [Color.WHITE, Color("fff0b0")], 1.4)
	var ring := _ring(0.66, 0.022, Color("fff3d0"), 1.0)
	var light := _light(Color("fff6e0"), 1.4, 3.0, Vector3(0, tall, 0) + _near * 0.3)
	return func(t: float) -> void:
		for i in feathers.size():
			var fallen := _in(t, i * 0.022, 0.8)
			var sway := sin(fallen * 9.0 + i)
			var at: Vector3 = (feathers[i][1] as Vector3).rotated(Vector3.UP, fallen * 2.0)
			feathers[i][0].position = at + Vector3(sway * 0.1, tall * feathers[i][2] * (1.0 - fallen * 0.85), 0)
			feathers[i][0].basis = (Basis(Vector3.UP, i + fallen * 3.0) * Basis(Vector3.BACK, 1.1 * sway) * Basis(Vector3.RIGHT, 0.5)).scaled(
				Vector3.ONE * maxf(_in(t, i * 0.022, 0.1) * feathers[i][3] * 1.15, 0.001))
		for i in motes.size():
			var down := fposmod(t * 0.9 + i * 0.173, 1.0)
			motes[i].position = Vector3(cos(i * 2.4) * 0.6, (1.0 - down) * tall * 1.4, sin(i * 2.4) * 0.6)
			motes[i].scale = Vector3.ONE * maxf(sin(down * PI), 0.001)
		ring.scale = Vector3.ONE * maxf(_in(t, 0.1, 0.3), 0.001)
		light.set_meta("energy", 1.4 * sin(t * PI))


# ---------------------------------------------------------------- tactics

func _smoke(tall: float, _from: Vector3) -> Callable:
	var puffs: Array = []
	var shades := [Color("6d4fa3"), Color("8a68c2"), Color("533a83")]
	for i in 22:
		var puff := Node3D.new()
		add_child(puff)
		var size := _random.randf_range(0.16, 0.26)
		_soft(puff, size, Color(shades[i % 3], 0.85))
		for k in 2:
			var bump := _soft(puff, size * 0.7, Color(shades[(i + k) % 3], 0.75))
			bump.position = Vector3(cos(k * 3.0 + i), 0.5, sin(k * 3.0 + i)) * size * 0.75
		puffs.append([puff, i * TAU / 22.0 * 3.0, i / 22.0])
	var pool := _disc(0.85, Color(0.28, 0.16, 0.45, 0.55))
	var motes := _bits(14, 0.05, [Color("d3b5ff")], 1.4)
	var light := _light(Color("a06bff"), 1.5, 2.8, Vector3(0, tall * 0.4, 0))
	return func(t: float) -> void:
		for i in puffs.size():
			var k: float = puffs[i][2]
			var angle: float = puffs[i][1] + t * 5.0
			var radius := 0.62 - 0.14 * k
			puffs[i][0].position = Vector3(cos(angle) * radius, tall * k * 0.72 + 0.14 + 0.05 * sin(t * 13.0 + i),
				sin(angle) * radius)
			puffs[i][0].rotation.y = t * 4.0 + i
			puffs[i][0].scale = Vector3.ONE * maxf(_bounce(_in(t, k * 0.25, 0.2)) * (1.0 - 0.45 * k)
				* (1.0 + 0.12 * sin(t * 17.0 + i * 2.0)), 0.001)
		pool.scale = Vector3.ONE * maxf(_in(t, 0.0, 0.25), 0.001)
		for i in motes.size():
			var up := fposmod(t * 1.2 + i * 0.219, 1.0)
			motes[i].position = Vector3(cos(i * 2.4) * 0.7, up * tall, sin(i * 2.4) * 0.7)
			motes[i].scale = Vector3.ONE * maxf(sin(up * PI), 0.001)
		light.set_meta("energy", 1.5 * _in(t, 0.0, 0.25))


func _eye(tall: float, _from: Vector3) -> Callable:
	var eye := Node3D.new()
	add_child(eye)
	var ball := Node3D.new()
	eye.add_child(ball)
	_add(ball, _blob(0.27, 0.0, 16), Color("f7efff"), 0.3)
	_add(ball, _blob(0.14, 0.0, 14), Color("8a4fe0"), 0.6).position.z = 0.17
	_add(ball, _blob(0.075, 0.0, 10), Color("2e1750"), 0.1).position.z = 0.27
	_add(ball, _blob(0.03, 0.0, 8), Color.WHITE, 1.2).position = Vector3(0.05, 0.05, 0.33)
	var lids: Array[Node3D] = []
	for up: float in [1.0, -1.0]:
		var lid := Node3D.new()
		eye.add_child(lid)
		_add(lid, _dome(0.3, up), Color("7a4fc4"), 0.2)
		var rim := PackedVector3Array()
		var radii: Array = []
		for s in 17:
			var a := PI * s / 16.0
			rim.append(Vector3(cos(a) * 0.305, 0, sin(a) * 0.305))
			radii.append(0.028)
		_add(lid, _tube(rim, radii, 5), Color("ffc53a"), 0.5)
		lids.append(lid)
	var lashes: Array = []
	for k in 3:
		var lash := _add(lids[0], _lathe([Vector2(0.035, 0), Vector2(0, 0.16)], 5), Color("ffc53a"), 0.5)
		var a := PI * (0.3 + 0.2 * k)
		lash.position = Vector3(0, sin(a) * 0.28, 0.16)
		lash.position.x = cos(a) * 0.24
		lash.basis = Basis(Vector3.BACK, a - PI / 2.0) * Basis(Vector3.RIGHT, 0.5)
	var halo := _add(eye, _tube(_circle_path(0.45), _same(0.018, 33), 5), Color("c99bff"), 1.2)
	halo.rotation.x = PI / 2.0
	var rays: Array = []
	for i in 10:
		rays.append(_add(eye, _lathe([Vector2(0, 0), Vector2(0.035, 0.05), Vector2(0, 0.17)], 4), Color("c99bff"), 1.3))
	var beam := _add(self, _lathe([Vector2(0.55, 0), Vector2(0.06, tall + 0.2)], 16), Color(0.72, 0.52, 1.0, 0.18), 0.8)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := _ring(0.56, 0.025, Color("b77bff"), 1.2)
	var light := _light(Color("b77bff"), 1.8, 3.0, Vector3(0, tall + 0.3, 0) + _near * 0.5)
	return func(t: float) -> void:
		var shown := _bounce(_in(t, 0.0, 0.22))
		var shut := 1.0 - _in(t, 0.12, 0.2) + sin(_in(t, 0.58, 0.14) * PI)
		eye.position = Vector3(0, tall + 0.16 + 0.04 * sin(t * 12.0), 0) + _near * 0.35
		eye.basis = (Basis.looking_at(-_near)).scaled(Vector3.ONE * maxf(shown * 0.82, 0.001))
		for i in lids.size():
			lids[i].rotation.x = -(1.0 - clampf(shut, 0.0, 1.0)) * 0.75 * (1.0 if i == 0 else -1.0)
		ball.rotation.y = 0.35 * sin(t * 8.0)
		for i in rays.size():
			var a := i * TAU / rays.size() + t * 1.6
			rays[i].position = Vector3(cos(a), sin(a), 0) * 0.5
			rays[i].rotation.z = a - PI / 2.0
		beam.scale = Vector3.ONE * maxf(_in(t, 0.3, 0.2), 0.001)
		ring.scale = Vector3.ONE * maxf(_in(t, 0.3, 0.2), 0.001)
		light.set_meta("energy", 1.8 * shown)


func _chains(tall: float, _from: Vector3) -> Callable:
	var link_points := PackedVector3Array()
	for s in 17:
		var a := s * TAU / 16.0
		link_points.append(Vector3(cos(a) * 0.15, sin(a) * 0.09, 0))
	var link := _tube(link_points, _same(0.032, 17), 6)
	var rings: Array = []
	for tilt: float in [0.38, -0.38]:
		var ring := Node3D.new()
		add_child(ring)
		var links: Array = []
		for i in 16:
			links.append(_add(ring, link, [Color("6b48b8"), Color("b99cf5")][i % 2], 0.25))
		rings.append([ring, links, tilt])
	var lock := Node3D.new()
	add_child(lock)
	_add(lock, _block(Vector3(0.24, 0.2, 0.12), 0.04), Color("ffc53a"), 0.35)
	_add(lock, _tube(PackedVector3Array([Vector3(-0.07, 0.09, 0), Vector3(-0.07, 0.19, 0), Vector3(-0.035, 0.23, 0),
		Vector3(0.035, 0.23, 0), Vector3(0.07, 0.19, 0), Vector3(0.07, 0.09, 0)]), _same(0.025, 6), 6), Color("c9c3cf"), 0.15)
	_add(lock, _blob(0.035, 0.0, 8), Color("3a2b52"), 0.0).position.z = 0.065
	var floor_ring := _ring(0.62, 0.02, Color("b77bff"), 1.2)
	var light := _light(Color("b77bff"), 1.4, 2.6, Vector3(0, tall * 0.5, 0) + _near * 0.6)
	return func(t: float) -> void:
		var tight := _bounce(_in(t, 0.0, 0.38))
		var radius := lerpf(1.3, 0.56, tight)
		for one: Array in rings:
			var ring: Node3D = one[0]
			ring.position.y = tall * 0.52
			ring.basis = Basis(_near, one[2] * tight)
			var links: Array = one[1]
			for i in links.size():
				var a: float = i * TAU / links.size() + t * 2.6 * signf(one[2])
				var along := Vector3(-sin(a), 0, cos(a))
				var out := Vector3(cos(a), 0, sin(a))
				var flat := i % 2 == 0
				links[i].position = out * radius
				links[i].basis = Basis(along, out if flat else Vector3.UP, Vector3.UP if flat else -out) \
					.scaled_local(Vector3.ONE * maxf(_in(t, 0.0, 0.15), 0.001))
		lock.position = _near * (radius + 0.08) + Vector3(0, tall * 0.5, 0)
		lock.basis = Basis.looking_at(-_near).scaled(Vector3.ONE * maxf(_bounce(_in(t, 0.38, 0.14)), 0.001))
		floor_ring.scale = Vector3.ONE * maxf(tight, 0.001)
		light.set_meta("energy", 1.4 * tight)


func _clock(tall: float, _from: Vector3) -> Callable:
	var clock := Node3D.new()
	add_child(clock)
	var case := _add(clock, _lathe([Vector2(0, -0.1), Vector2(0.34, -0.1), Vector2(0.4, -0.05), Vector2(0.4, 0.05),
		Vector2(0.34, 0.1), Vector2(0, 0.1)], 20), Color("7a4fc4"), 0.2)
	case.rotation.x = PI / 2.0
	var face := _add(clock, _lathe([Vector2(0, 0), Vector2(0.31, 0), Vector2(0.31, 0.02), Vector2(0, 0.02)], 20), Color("fbf3e4"), 0.35)
	face.rotation.x = PI / 2.0
	face.position.z = 0.1
	var rim := _add(clock, _tube(_circle_path(0.34), _same(0.045, 33), 6), Color("ffc53a"), 0.35)
	rim.rotation.x = PI / 2.0
	rim.position.z = 0.11
	for i in 12:
		var a := i * TAU / 12.0
		_add(clock, _blob(0.028 if i % 3 == 0 else 0.018, 0.0, 6), Color("3a2b52"), 0.0).position = \
			Vector3(sin(a) * 0.25, cos(a) * 0.25, 0.13)
	var hands: Array[Node3D] = []
	for length: float in [0.23, 0.15]:
		var hand := Node3D.new()
		hand.position.z = 0.15
		clock.add_child(hand)
		_add(hand, _block(Vector3(0.04, length, 0.025), 0.012), Color("3a2b52"), 0.0).position.y = length * 0.45
		hands.append(hand)
	_add(clock, _blob(0.045, 0.0, 8), Color("e4572e"), 0.3).position.z = 0.16
	for side: float in [-1.0, 1.0]:
		var bell := _add(clock, _lathe([Vector2(0.17, 0), Vector2(0.14, 0.09), Vector2(0.06, 0.14), Vector2(0, 0.15)], 10),
			Color("ffc53a"), 0.35)
		bell.position = Vector3(side * 0.27, 0.33, 0)
		bell.rotation.z = -side * 0.65
		_add(clock, _lathe([Vector2(0.05, 0), Vector2(0.025, 0.13), Vector2(0, 0.14)], 6), Color("7a4fc4"), 0.15).position = \
			Vector3(side * 0.25, -0.47, 0)
	_add(clock, _blob(0.055, 0.0, 8), Color("c9c3cf"), 0.2).position.y = 0.48
	var ticks := _bits(12, 0.06, [Color("d3b5ff"), Color.WHITE], 1.4)
	var slow := _ring(0.68, 0.03, Color("b77bff"), 1.2)
	var around: Array = []
	for i in 12:
		around.append(_add(self, _block(Vector3(0.05, 0.02, 0.16), 0.012), Color("d3b5ff"), 1.0))
	var light := _light(Color("b77bff"), 1.5, 3.0, Vector3(0, tall, 0) + _near * 0.6)
	return func(t: float) -> void:
		var grown := _bounce(_in(t, 0.0, 0.28))
		clock.position = Vector3(0, tall + 0.14, 0) + _near * 0.35
		var shake := 0.16 * sin(t * 110.0) * sin(_in(t, 0.45, 0.3) * PI)
		clock.basis = (Basis.looking_at(-_near) * Basis(Vector3.BACK, shake) * Basis(Vector3.UP, 0.25 * sin(t * 6.0))) \
			.scaled(Vector3.ONE * maxf(grown * 0.76, 0.001))
		hands[0].rotation.z = -t * TAU * 2.0
		hands[1].rotation.z = -t * TAU / 3.0 - 2.0
		for i in ticks.size():
			var a := i * TAU / ticks.size() - t * 2.0
			ticks[i].position = clock.position + (_right * cos(a) + Vector3.UP * sin(a)) * 0.54
			ticks[i].scale = Vector3.ONE * maxf(_in(t, 0.2, 0.2), 0.001)
		slow.scale = Vector3.ONE * maxf(grown, 0.001)
		for i in around.size():
			var a := i * TAU / around.size() - t * 1.2
			around[i].position = Vector3(cos(a), 0, sin(a)) * 0.55 + Vector3(0, 0.04, 0)
			around[i].rotation.y = PI / 2.0 - a
			around[i].scale = Vector3.ONE * maxf(grown, 0.001)
		light.set_meta("energy", 1.5 * grown)


func _cards(tall: float, _from: Vector3) -> Callable:
	var shape := _rounded(0.27, 0.38, 0.045)
	var pip := PackedVector2Array([Vector2(0, 0.085), Vector2(0.06, 0), Vector2(0, -0.085), Vector2(-0.06, 0)])
	var cards: Array[Node3D] = []
	for i in 12:
		var card := Node3D.new()
		add_child(card)
		_add(card, _extrude(shape, 0.028), Color("fbf6ec"), 0.25)
		var suit: Color = [Color("e4432e"), Color("3a2b52")][i % 2]
		_add(card, _puffy(pip, 0.01, 0.018), suit, 0.25).position.z = 0.017
		var back := _add(card, _extrude(_rounded(0.22, 0.32, 0.03), 0.006), Color("7a4fc4"), 0.3)
		back.position.z = -0.018
		_add(card, _puffy(_star_points(0.07, 4), 0.006, 0.012), Color("ffc53a"), 0.4).position.z = -0.026
		cards.append(card)
	var motes := _bits(14, 0.045, [Color("d3b5ff"), Color.WHITE], 1.4)
	var ring := _ring(0.68, 0.02, Color("b77bff"), 1.2)
	var light := _light(Color("c99bff"), 1.2, 2.8, Vector3(0, tall * 0.5, 0) + _near * 0.6)
	return func(t: float) -> void:
		var out := _bounce(_in(t, 0.0, 0.35))
		for i in cards.size():
			var k := i / float(cards.size())
			var a := k * TAU * 2.0 + t * 6.0
			var at := Vector3(cos(a) * 0.72 * out, tall * (0.12 + 0.85 * k) + 0.05 * sin(a), sin(a) * 0.72 * out)
			cards[i].position = at
			cards[i].basis = (Basis(Vector3.UP, PI / 2.0 - a) * Basis(Vector3.BACK, sin(t * 9.0 + i) * 0.5)
				* Basis(Vector3.UP, sin(t * 12.0 + i * 1.7) * 0.9)).scaled(Vector3.ONE * maxf(out, 0.001))
		for i in motes.size():
			var up := fposmod(t * 1.2 + i * 0.219, 1.0)
			motes[i].position = Vector3(cos(i * 2.4 + t * 6.0) * 0.6, up * tall * 1.1, sin(i * 2.4 + t * 6.0) * 0.6)
			motes[i].scale = Vector3.ONE * maxf(sin(up * PI) * out, 0.001)
		ring.scale = Vector3.ONE * maxf(out, 0.001)
		light.set_meta("energy", 1.2 * out)


# ---------------------------------------------------------------- the parts they are made of

static func _in(t: float, from: float, length: float) -> float:
	return clampf((t - from) / length, 0.0, 1.0)


static func _bounce(t: float) -> float:
	return t + sin(t * PI) * 0.25


## One solid in the town's light, with `glow` of its own.
func _add(parent: Node, mesh: Mesh, colour: Color, glow: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.75
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color(colour, 1.0)
		material.emission_energy_multiplier = glow * 0.55
	if colour.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = material
	parent.add_child(node)
	return node


func _bits(count: int, size: float, colours: Array, glow: float) -> Array[MeshInstance3D]:
	var mesh := _lathe([Vector2(0, -size * 0.7), Vector2(size * 0.5, 0), Vector2(0, size * 0.7)], 4)
	var out: Array[MeshInstance3D] = []
	for i in count:
		var bit := _add(self, mesh, colours[i % colours.size()], glow)
		bit.scale = Vector3.ONE * 0.001
		out.append(bit)
	return out


func _puffs(count: int, size: float, colour: Color) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for i in count:
		out.append(_soft(self, size * _random.randf_range(0.8, 1.35), colour))
	return out


func _ring(radius: float, thick: float, colour: Color, glow: float) -> MeshInstance3D:
	var ring := _add(self, _tube(_circle_path(radius), _same(thick, 33), 6), colour, glow)
	ring.position.y = thick + 0.01
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


func _disc(radius: float, colour: Color) -> MeshInstance3D:
	var disc := _add(self, _lathe([Vector2(radius, 0), Vector2(radius * 0.7, 0.006), Vector2(0, 0.008)], 18), colour, 0.0)
	disc.position.y = 0.012
	return disc


func _light(colour: Color, energy: float, reach: float, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = reach
	light.light_energy = energy
	light.set_meta("energy", energy)
	light.position = at
	add_child(light)
	return light


static func _circle_path(radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in 33:
		out.append(Vector3(cos(s * TAU / 32.0) * radius, 0, sin(s * TAU / 32.0) * radius))
	return out


static func _same(value: float, count: int) -> Array:
	var out: Array = []
	out.resize(count)
	out.fill(value)
	return out


static func _star_points(radius: float, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var r := radius if i % 2 == 0 else radius * 0.5
		out.append(Vector2(sin(i * PI / points), cos(i * PI / points)) * r)
	return out


static func _leaf_points(long: float, wide: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 16:
		var a := i * TAU / 16.0
		var y := cos(a) * long / 2.0
		out.append(Vector2(sin(a) * wide / 2.0 * (1.0 - 0.25 * cos(a)), y))
	return out


static func _rounded(wide: float, high: float, corner: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Array in [[1, 1, 0.0], [-1, 1, 0.5], [-1, -1, 1.0], [1, -1, 1.5]]:
		for s in 4:
			var a: float = (c[2] + s / 6.0) * PI
			out.append(Vector2(c[0] * (wide / 2.0 - corner), c[1] * (high / 2.0 - corner)) + Vector2(cos(a), sin(a)) * corner)
	return out


## Collects triangles that face away from a point inside, each flat shaded.
class Faces:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()

	func add(a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> void:
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-12:
			return
		normal = normal.normalized()
		if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		verts.append_array(PackedVector3Array([a, c, b]))  # the front is clockwise
		normals.append_array(PackedVector3Array([normal, normal, normal]))

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out


## Turns a profile of (radius, height) about the upright, `twist` radians from foot to head.
static func _lathe(profile: Array, sides: int, twist := 0.0, bend := 0.0) -> ArrayMesh:
	var faces := Faces.new()
	var low: float = profile[0].y
	var span := maxf(absf(profile[-1].y - low), 0.001)
	var at := func(p: Vector2, s: int) -> Vector3:
		var a := s * TAU / sides + twist * (p.y - low) / span
		var over := bend * pow((p.y - low) / span, 2.0)
		return Vector3(cos(a) * p.x + over, p.y, sin(a) * p.x)
	var middle := 0.0
	for p: Vector2 in profile:
		middle += p.y / profile.size()
	for i in profile.size() - 1:
		for s in sides:
			var a: Vector3 = at.call(profile[i], s)
			var b: Vector3 = at.call(profile[i], s + 1)
			var c: Vector3 = at.call(profile[i + 1], s + 1)
			var d: Vector3 = at.call(profile[i + 1], s)
			var height := (a.y + c.y) / 2.0
			var inside := Vector3(bend * pow((height - low) / span, 2.0), lerpf(height, middle, 0.35), 0)
			faces.add(a, b, c, inside)
			faces.add(a, c, d, inside)
	return faces.mesh()


static func _smooth(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	return sphere


static func _shader(source: String) -> Shader:
	if not _shaders.has(source):
		var shader := Shader.new()
		shader.code = source
		_shaders[source] = shader
	return _shaders[source]


## A round puff that thins to nothing at its edge: smoke, dust and mist.
func _soft(parent: Node, radius: float, colour: Color) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = _shader("""
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, diffuse_lambert_wrap, specular_disabled;
uniform vec4 colour : source_color;
uniform float fade = 1.0;
void fragment() {
	ALBEDO = colour.rgb;
	EMISSION = colour.rgb * 0.18;
	ROUGHNESS = 1.0;
	ALPHA = colour.a * fade * smoothstep(0.05, 0.75, abs(dot(NORMAL, VIEW)));
}
""")
	material.set_shader_parameter("colour", colour)
	var node := MeshInstance3D.new()
	node.mesh = _smooth(radius)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## A lumpy ball.
func _blob(radius: float, lumpy: float, sides := 8) -> ArrayMesh:
	var rows := maxi(4, sides * 3 / 4)
	var grid: Array = []
	for r in rows + 1:
		var up := PI * r / rows - PI / 2.0
		var row := PackedVector3Array()
		for s in sides:
			var a := s * TAU / sides + (0.5 * TAU / sides if r % 2 else 0.0)
			var far := radius * (1.0 + _random.randf_range(-lumpy, lumpy) * float(r > 0 and r < rows))
			row.append(Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up)) * far)
		grid.append(row)
	var faces := Faces.new()
	for r in rows:
		for s in sides:
			var t := (s + 1) % sides
			faces.add(grid[r][s], grid[r][t], grid[r + 1][t], Vector3.ZERO)
			faces.add(grid[r][s], grid[r + 1][t], grid[r + 1][s], Vector3.ZERO)
	return faces.mesh()


## A box with its edges cut off; `rough` moves its corners about.
func _block(size: Vector3, bevel: float, rough := 0.0) -> ArrayMesh:
	var half := size / 2.0
	var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.8)
	var points := {}
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				var sign := Vector3(x, y, z)
				var jitter := Vector3(_random.randf_range(-rough, rough), _random.randf_range(-rough, rough),
					_random.randf_range(-rough, rough))
				var corner := sign * half + jitter
				# Each corner is three points, one on each of the faces that meet there.
				points[[sign, 0]] = corner - Vector3(0, y * cut, z * cut)
				points[[sign, 1]] = corner - Vector3(x * cut, 0, z * cut)
				points[[sign, 2]] = corner - Vector3(x * cut, y * cut, 0)
	var faces := Faces.new()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		faces.add(a, b, c, Vector3.ZERO)
		faces.add(a, c, d, Vector3.ZERO)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side in [-1, 1]:
			var ring: Array = []
			for uv: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var sign := Vector3.ZERO
				sign[axis] = side
				sign[u] = uv[0]
				sign[v] = uv[1]
				ring.append(points[[sign, axis]])
			quad.call(ring[0], ring[1], ring[2], ring[3])
		# The four cut edges that run along this axis.
		for su in [-1, 1]:
			for sv in [-1, 1]:
				var low := Vector3.ZERO
				low[axis] = -1
				low[u] = su
				low[v] = sv
				var high := low
				high[axis] = 1
				quad.call(points[[low, u]], points[[high, u]], points[[high, v]], points[[low, v]])
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				var sign := Vector3(x, y, z)
				faces.add(points[[sign, 0]], points[[sign, 1]], points[[sign, 2]], Vector3.ZERO)
	return faces.mesh()


## A shape seen from the front, as thick as `depth` at its edge and `bulge` more in the middle.
static func _puffy(outline: PackedVector2Array, depth: float, bulge: float, middle := Vector2.ZERO) -> ArrayMesh:
	var faces := Faces.new()
	var count := outline.size()
	for side: float in [1.0, -1.0]:
		var centre := Vector3(middle.x, middle.y, side * (depth / 2.0 + bulge))
		for i in count:
			var j := (i + 1) % count
			var a := Vector3(outline[i].x, outline[i].y, side * depth / 2.0)
			var b := Vector3(outline[j].x, outline[j].y, side * depth / 2.0)
			var inner_a := a.lerp(centre, 0.4) + Vector3(0, 0, side * bulge * 0.3)
			var inner_b := b.lerp(centre, 0.4) + Vector3(0, 0, side * bulge * 0.3)
			var inside := Vector3(middle.x, middle.y, 0)
			faces.add(a, b, inner_b, inside)
			faces.add(a, inner_b, inner_a, inside)
			faces.add(inner_a, inner_b, centre, inside)
			if side > 0.0:
				var back_a := Vector3(a.x, a.y, -depth / 2.0)
				var back_b := Vector3(b.x, b.y, -depth / 2.0)
				faces.add(a, b, back_b, inside)
				faces.add(a, back_b, back_a, inside)
	return faces.mesh()


## Any flat shape, made `depth` thick.
static func _extrude(outline: PackedVector2Array, depth: float) -> ArrayMesh:
	var faces := Faces.new()
	var corners := Geometry2D.triangulate_polygon(outline)
	for side: float in [1.0, -1.0]:
		for i in range(0, corners.size(), 3):
			var p: Array = []
			for k in 3:
				p.append(Vector3(outline[corners[i + k]].x, outline[corners[i + k]].y, side * depth / 2.0))
			faces.add(p[0], p[1], p[2], (p[0] + p[1] + p[2]) / 3.0 - Vector3(0, 0, side))
	var turning := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	for i in outline.size():
		var j := (i + 1) % outline.size()
		var along := (outline[j] - outline[i]).normalized()
		var out := Vector3(along.y, -along.x, 0) * turning
		var a := Vector3(outline[i].x, outline[i].y, depth / 2.0)
		var b := Vector3(outline[j].x, outline[j].y, depth / 2.0)
		var c := b - Vector3(0, 0, depth)
		var d := a - Vector3(0, 0, depth)
		var inside := (a + c) / 2.0 - out * 0.01
		faces.add(a, b, c, inside)
		faces.add(a, c, d, inside)
	return faces.mesh()


## A round rod along a path, of the given thickness at each point.
static func _tube(path: PackedVector3Array, radii: Array, sides: int) -> ArrayMesh:
	var rings: Array = []
	var up := Vector3.UP
	var closed := path[0].distance_to(path[-1]) < 0.001
	for i in path.size():
		var before := path[i - 1] if i > 0 else (path[-2] if closed else path[i])
		var after := path[i + 1] if i < path.size() - 1 else (path[1] if closed else path[i])
		var ahead := (after - before).normalized()
		if absf(ahead.dot(up)) > 0.95:
			up = Vector3.RIGHT if absf(ahead.x) < 0.9 else Vector3.BACK
		var side := ahead.cross(up).normalized()
		up = side.cross(ahead).normalized()
		var ring := PackedVector3Array()
		for s in sides:
			var a := s * TAU / sides
			ring.append(path[i] + (side * cos(a) + up * sin(a)) * float(radii[i]))
		rings.append(ring)
	var faces := Faces.new()
	for i in path.size() - 1:
		var inside := (path[i] + path[i + 1]) / 2.0
		for s in sides:
			var t := (s + 1) % sides
			faces.add(rings[i][s], rings[i][t], rings[i + 1][t], inside)
			faces.add(rings[i][s], rings[i + 1][t], rings[i + 1][s], inside)
	return faces.mesh()


## Half a hollow ball, the upper (1) or lower (-1): an eyelid.
static func _dome(radius: float, up: float) -> ArrayMesh:
	var faces := Faces.new()
	var at := func(i: int, j: int) -> Vector3:
		var high := i / 6.0 * PI / 2.0
		var a := j / 16.0 * PI
		return Vector3(cos(a) * cos(high), sin(high) * up, sin(a) * cos(high)) * radius
	for i in 6:
		for j in 16:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i, j + 1)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i + 1, j)
			faces.add(a, b, c, Vector3.ZERO)
			faces.add(a, c, d, Vector3.ZERO)
	return faces.mesh()


## A side shape (along, up) swept across `wide`, lower towards both ends: a wave.
static func _swept(side: PackedVector2Array, parts: int, wide: float) -> ArrayMesh:
	var sections: Array = []
	for i in parts + 1:
		var k := i / float(parts) - 0.5
		var tall := cos(k * PI * 0.28)
		var section := PackedVector3Array()
		for p in side:
			section.append(Vector3(k * wide, p.y * tall, p.x * (0.6 + 0.4 * tall)))
		sections.append(section)
	var faces := Faces.new()
	var corners := Geometry2D.triangulate_polygon(side)
	var turning := -1.0 if Geometry2D.is_polygon_clockwise(side) else 1.0
	for i in parts:
		for j in side.size():
			var n := (j + 1) % side.size()
			var along := (side[n] - side[j]).normalized()
			var out := Vector3(0, -along.x, along.y) * turning
			var a: Vector3 = sections[i][j]
			var b: Vector3 = sections[i][n]
			var c: Vector3 = sections[i + 1][n]
			var d: Vector3 = sections[i + 1][j]
			var inside := (a + b + c + d) / 4.0 - out * 0.02
			faces.add(a, b, c, inside)
			faces.add(a, c, d, inside)
	for end: int in [0, parts]:
		var section: PackedVector3Array = sections[end]
		for i in range(0, corners.size(), 3):
			var a := section[corners[i]]
			var b := section[corners[i + 1]]
			var c := section[corners[i + 2]]
			faces.add(a, b, c, (a + b + c) / 3.0 + Vector3(1.0 if end == 0 else -1.0, 0, 0))
	return faces.mesh()
