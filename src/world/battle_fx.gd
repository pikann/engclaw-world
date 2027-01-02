## What a Mumble's skills look like, each its own: faceted things that fly at the player, come up out
## of the ground or close about the Mumble. play() takes the "fx" of a skill in data/battle.json and
## gives back the seconds until it lands. Each takes itself away when done.
class_name BattleFx
extends Node3D

const STONES: Array[Color] = [Color("8d7b68"), Color("a8957c"), Color("6f8f57")]
const WOOD := Color("7a5236")
const BARK := Color("5c3d2a")
const LEAF := Color("6fbf5b")
const VINE := Color("3f7d46")
const WISP := Color("c9a8ff")
const EMBER := Color("f08a3c")

var _random := RandomNumberGenerator.new()


static func play(parent: Node, fx: String, mumble: Mumble, mumble_tall: float, player: Vector3, player_tall: float) -> float:
	var node := BattleFx.new()
	node.add_to_group(SpellFx.GROUP)
	parent.add_child(node)
	node._random.seed = fx.hash()
	var from := mumble.position + Vector3(0, mumble_tall * 0.75, 0)
	match fx:
		"burrs":
			return node._burrs(from, player + Vector3(0, player_tall * 0.6, 0))
		"wisps":
			return node._wisps(player + Vector3(0, player_tall, 0))
		"leaves":
			return node._leaves(mumble.position, mumble_tall)
		"dash":
			return node._dash(mumble, player)
		"thorns":
			return node._thorns(player)
		"vines":
			return node._vines(from, player + Vector3(0, player_tall * 0.5, 0))
		"boulders":
			return node._boulders(from, player + Vector3(0, player_tall * 0.5, 0))
		"shell":
			return node._shell(mumble.position, mumble_tall)
		"rumble":
			return node._rumble(mumble, mumble_tall)
		"log":
			return node._log(player, player_tall)
	node.queue_free()
	return 0.0


# ---------------------------------------------------------------- the skills

## Spiky seed balls lobbed one after another.
func _burrs(from: Vector3, to: Vector3) -> float:
	for i in 6:
		var burr := Node3D.new()
		burr.add_child(_gem(0.09, Color("8a6a3a")))
		for point: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var spike := _cone(0.035, 0.14, Color("d9b45a"))
			spike.position = point * 0.12
			spike.quaternion = Quaternion(Vector3.UP, point)
			burr.add_child(spike)
		_throw(burr, from, to + _scatter(0.3), i * 0.09, 0.42, 0.7)
	return _done(1.3, 0.45)


## Muddled words: rings and motes going round the player's head.
func _wisps(head: Vector3) -> float:
	var crown := Node3D.new()
	crown.position = head
	add_child(crown)
	var motes: Array[Node3D] = []
	for i in 10:
		var mote: Node3D = _ring(0.09, 0.025, WISP) if i % 2 == 0 else _gem(0.06, Color.WHITE if i % 3 == 0 else WISP)
		crown.add_child(mote)
		motes.append(mote)
	var turn := func(t: float) -> void:
		for i in motes.size():
			var angle := t * TAU * 1.6 + i * TAU / motes.size()
			var out := 0.55 - 0.15 * sin(t * PI)
			motes[i].position = Vector3(cos(angle) * out, 0.15 + 0.14 * sin(angle * 3.0), sin(angle) * out)
			motes[i].rotation = Vector3(angle, angle * 0.5, 0)
			motes[i].scale = Vector3.ONE * maxf(sin(t * PI), 0.01) * 1.3
	turn.call(0.0)
	create_tween().tween_method(turn, 0.0, 1.0, 1.7)
	return _done(1.8, 0.4)


## Leaves climbing round a Mumble as it heals.
func _leaves(at: Vector3, tall: float) -> float:
	var leaves: Array[Node3D] = []
	for i in 16:
		var leaf := _gem(0.09, LEAF if i % 3 else Color("b9e58a"))
		leaf.scale = Vector3(1.0, 0.25, 1.8)
		add_child(leaf)
		leaves.append(leaf)
	var out := 0.35 + tall * 0.3
	var turn := func(t: float) -> void:
		for i in leaves.size():
			var up := clampf(t * 1.7 - i * 0.045, 0.0, 1.0)
			var angle := t * TAU * 1.3 + i * 2.4
			leaves[i].position = at + Vector3(cos(angle) * out, up * (tall + 0.4), sin(angle) * out)
			leaves[i].rotation = Vector3(0.4, -angle, 0.3)
			leaves[i].visible = up > 0.0 and up < 1.0
	turn.call(0.0)
	create_tween().tween_method(turn, 0.0, 1.0, 1.4)
	return _done(1.5, 0.6)


## The Mumble runs at the player and back, kicking up dust.
func _dash(mumble: Mumble, player: Vector3) -> float:
	mumble.charge(player)
	for i in 8:
		var dust := _gem(_random.randf_range(0.12, 0.2), Color("cbbfae"))
		dust.position = mumble.position.lerp(player, (i + 1) / 10.0) + _scatter(0.25)
		dust.position.y = mumble.position.y + 0.1
		add_child(dust)
		dust.scale = Vector3.ONE * 0.01
		var tween := dust.create_tween()
		tween.tween_interval(i * 0.03)
		tween.tween_property(dust, "scale", Vector3.ONE, 0.15)
		tween.tween_property(dust, "position:y", dust.position.y + 0.4, 0.4)
		tween.parallel().tween_property(dust, "scale", Vector3.ONE * 0.01, 0.4)
	_burst(player, 0.3)
	return _done(1.4, 0.3)


## Thorns breaking up out of the ground all round the player.
func _thorns(at: Vector3) -> float:
	for i in 14:
		var angle := i * TAU / 14.0
		var tall := 0.75 if i % 2 == 0 else 0.5
		var thorn := _cone(0.1, tall, Color("5b7a3a") if i % 2 else BARK)
		var out := Vector3(cos(angle), 0, sin(angle))
		thorn.quaternion = Quaternion(Vector3.UP, (Vector3.UP * 2.2 - out).normalized())  # leaning in
		thorn.position = at + out * 0.65 - Vector3(0, tall, 0)
		add_child(thorn)
		var tween := thorn.create_tween()
		tween.tween_interval(0.15 + i * 0.012)
		tween.tween_property(thorn, "position:y", at.y + tall * 0.4, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.8)
		tween.tween_property(thorn, "position:y", at.y - tall, 0.25)
	return _done(1.6, 0.35)


## A vine reaching out to the player, and what it takes flowing back along it.
func _vines(from: Vector3, to: Vector3) -> float:
	var side := (to - from).cross(Vector3.UP).normalized()
	var spot := func(t: float) -> Vector3:
		return from.lerp(to, t) + side * sin(t * TAU * 1.5) * 0.25 + Vector3(0, sin(t * PI) * 0.4, 0)
	var links := 18
	for i in links:
		var a: Vector3 = spot.call(float(i) / links)
		var b: Vector3 = spot.call(float(i + 1) / links)
		var link := _cylinder(0.055, a.distance_to(b) * 1.25, VINE)
		link.position = a.lerp(b, 0.5)
		link.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
		link.visible = false
		add_child(link)
		var tween := link.create_tween()
		tween.tween_callback(link.show).set_delay(i * 0.022)
		tween.tween_interval(1.3 - i * 0.022)
		tween.tween_property(link, "scale", Vector3(0.01, 1.0, 0.01), 0.2)
	for i in 6:
		var drop := _gem(0.09, Color("b6ff8a"), true)
		drop.visible = false
		add_child(drop)
		var tween := drop.create_tween()
		tween.tween_interval(0.5 + i * 0.09)
		tween.tween_callback(drop.show)
		tween.tween_method(func(t: float) -> void:
			drop.position = spot.call(1.0 - t) + Vector3(0, 0.12, 0), 0.0, 1.0, 0.5)
		tween.tween_callback(drop.hide)
	return _done(1.8, 0.4)


## Big stones hurled, which break where they land.
func _boulders(from: Vector3, to: Vector3) -> float:
	for i in 3:
		var rock := _gem(0.28 - i * 0.04, STONES[i % STONES.size()])
		_throw(rock, from + Vector3(0, 0.4, 0), to + _scatter(0.35), i * 0.14, 0.46, 1.1)
	_burst(to - Vector3(0, 0.5, 0), 0.5)
	return _done(1.6, 0.5)


## Plates of stone closing about the Mumble.
func _shell(at: Vector3, tall: float) -> float:
	var plates: Array[Node3D] = []
	var count := 18
	for i in count:
		var plate := _gem(0.24, STONES[i % STONES.size()])
		plate.scale = Vector3(1.0, 1.3, 0.35)
		add_child(plate)
		plates.append(plate)
	var turn := func(t: float) -> void:
		var out := lerpf(2.4, 0.9, minf(t * 1.8, 1.0))
		for i in plates.size():
			var angle := i * TAU / 6.0 + (i / 6) * 0.5 + t * 2.0
			var up := tall * (0.2 + 0.35 * (i / 6))
			plates[i].position = at + Vector3(cos(angle) * out, up, sin(angle) * out)
			plates[i].rotation.y = PI / 2.0 - angle
			plates[i].visible = t < 0.95
	turn.call(0.0)
	create_tween().tween_method(turn, 0.0, 1.0, 1.5)
	return _done(1.6, 0.8)


## The Mumble shakes and the ground round it glows and cracks up: it is winding up.
func _rumble(mumble: Mumble, tall: float) -> float:
	mumble.wind_up()
	for i in 16:
		var angle := i * 2.4
		var spike := _cone(0.09, _random.randf_range(0.3, 0.7), EMBER if i % 3 else Color("ffd23f"), true)
		var out := 0.6 + tall * 0.25 + _random.randf_range(0.0, 0.4)
		spike.position = mumble.position + Vector3(cos(angle) * out, 0.15, sin(angle) * out)
		spike.scale = Vector3(1, 0.01, 1)
		add_child(spike)
		var tween := spike.create_tween()
		tween.tween_interval(i * 0.04)
		tween.tween_property(spike, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.5)
		tween.tween_property(spike, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	return _done(1.8, 0.3)


## A log dropping out of the air on the player.
func _log(at: Vector3, tall: float) -> float:
	var trunk := Node3D.new()
	var body := _cylinder(0.3, 1.9, BARK, 7)
	body.rotation.z = PI / 2.0
	trunk.add_child(body)
	for end: float in [-0.96, 0.96]:
		var cut := _cylinder(0.24, 0.05, Color("c89b6a"), 7)
		cut.rotation.z = PI / 2.0
		cut.position.x = end
		trunk.add_child(cut)
	var stub := _cylinder(0.09, 0.4, WOOD, 5)
	stub.position = Vector3(0.35, 0.35, 0)
	stub.rotation.z = -0.5
	trunk.add_child(stub)
	trunk.position = at + Vector3(0, tall + 3.2, 0)
	var camera := get_viewport().get_camera_3d()
	trunk.rotation.y = camera.global_rotation.y + 0.25 if camera else 0.0  # lying across the view
	add_child(trunk)
	var tween := trunk.create_tween()
	tween.tween_property(trunk, "position:y", at.y + tall, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(trunk, "position:y", at.y + tall + 0.35, 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_property(trunk, "position", at + Vector3(0.9, 0.25, 0.2), 0.3).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(trunk, "rotation:z", -0.5, 0.3)
	tween.tween_interval(0.5)
	tween.tween_property(trunk, "scale", Vector3.ONE * 0.01, 0.2)
	_burst(at, 0.45)
	return _done(1.8, 0.45)


# ---------------------------------------------------------------- shapes

## Stones bursting up out of the ground about `at`, after `wait` seconds.
func _burst(at: Vector3, wait: float) -> void:
	var stones: Array = []  # [stone, how high it goes, when it starts]
	for i in 18:
		var stone := _gem(_random.randf_range(0.06, 0.11), STONES[i % STONES.size()])
		var out := Vector2.from_angle(i * 2.4) * (0.25 + 0.55 * sqrt((i + 0.5) / 18.0))
		stone.position = at + Vector3(out.x, -0.3, out.y)
		stone.visible = false
		add_child(stone)
		stones.append([stone, _random.randf_range(0.5, 1.1), i / 18.0 * 0.3])
	var tween := create_tween()
	tween.tween_interval(wait)
	tween.tween_method(func(t: float) -> void:
		for one: Array in stones:
			var up := clampf((t - one[2]) / 0.7, 0.0, 1.0)
			one[0].visible = up > 0.0 and up < 1.0
			one[0].position.y = at.y - 0.3 + sin(up * PI) * one[1]
		, 0.0, 1.0, 0.9)


## Lobs `thing` from one place to another over `seconds`, `high` above the straight line, tumbling.
func _throw(thing: Node3D, from: Vector3, to: Vector3, wait: float, seconds: float, high: float) -> void:
	thing.position = from
	thing.visible = false
	add_child(thing)
	var tween := thing.create_tween()
	tween.tween_interval(wait)
	tween.tween_callback(thing.show)
	tween.tween_method(func(t: float) -> void:
		thing.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * high, 0)
		thing.rotation = Vector3(t * 7.0, t * 5.0, 0), 0.0, 1.0, seconds)
	tween.tween_property(thing, "scale", Vector3.ONE * 0.01, 0.15)


func _scatter(far: float) -> Vector3:
	return Vector3(_random.randf_range(-far, far), _random.randf_range(-far, far) * 0.5, _random.randf_range(-far, far))


## Goes after `seconds`; gives back when it lands.
func _done(seconds: float, lands: float) -> float:
	create_tween().tween_callback(queue_free).set_delay(seconds)
	return lands


## A cut stone: few sides and flat faces.
func _gem(radius: float, colour: Color, glows := false) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.3
	sphere.radial_segments = 5
	sphere.rings = 2
	return _faceted(sphere, colour, glows)


func _cone(radius: float, tall: float, colour: Color, glows := false) -> MeshInstance3D:
	return _cylinder(radius, tall, colour, 5, 0.0, glows)


func _cylinder(radius: float, tall: float, colour: Color, sides := 6, top := -1.0, glows := false) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.bottom_radius = radius
	cylinder.top_radius = radius if top < 0.0 else top
	cylinder.height = tall
	cylinder.radial_segments = sides
	cylinder.rings = 1
	return _faceted(cylinder, colour, glows)


func _ring(radius: float, thick: float, colour: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thick
	torus.outer_radius = radius
	torus.rings = 9
	torus.ring_segments = 4
	return _faceted(torus, colour, true)


func _faceted(shape: PrimitiveMesh, colour: Color, glows: bool) -> MeshInstance3D:
	var facets := SurfaceTool.new()
	facets.create_from(shape, 0)
	facets.deindex()
	facets.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.8
	if glows:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = 0.5
	var mesh := MeshInstance3D.new()
	mesh.mesh = facets.commit()
	mesh.material_override = material
	return mesh
