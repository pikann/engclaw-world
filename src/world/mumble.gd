## A Mumble: words no one said, grown into a creature of the forest. A Murmur is the small one, about half
## as tall as the player; a Hush is a thorn deer, half as tall again as the player to its antlers' tips; a
## Grumble is a rock boar on its hind legs, twice as tall as the player to the top of the log it carries.
## They stand about in the Great Hush; in a battle one turns to the player, lunges when it strikes and
## comes apart when it is beaten.
class_name Mumble
extends Node3D

enum Kind { MURMUR, HUSH, GRUMBLE }

const MODELS := {Kind.MURMUR: preload("res://assets/forest/murmur.glb"), Kind.HUSH: preload("res://assets/forest/hush.glb"),
	Kind.GRUMBLE: preload("res://assets/forest/grumble.glb")}
## Round each kind its mist curls: [how far out, from how high, how far it rises, how big].
const CURLS := {Kind.MURMUR: [0.26, 0.04, 0.16, 1.0], Kind.HUSH: [0.4, 0.45, 0.4, 1.5],
	Kind.GRUMBLE: [0.85, 0.4, 0.8, 2.2]}
const MIST := Color(0.82, 0.84, 0.87, 0.75)
const WISPS := 3

var kind: Kind
var _model: Node3D
var _body: Node3D
var _cap: Node3D
var _eyes: Node3D
var _arms: Array[Node3D] = []
var _neck: Node3D
var _chest: Node3D
var _head: Node3D
var _tail: Node3D
var _ears: Array[Node3D] = []
var _wisps: Array[MeshInstance3D] = []
var _time := 0.0
var _blink_in := 0.0


func _init(which: Kind = Kind.MURMUR) -> void:
	kind = which


func _ready() -> void:
	_model = MODELS[kind].instantiate()
	add_child(_model)
	_eyes = _part("Eyes")
	if kind == Kind.MURMUR:
		_body = _part("Body")
		_cap = _part("Cap")
		_arms = [_part("ArmL"), _part("ArmR")]
	elif kind == Kind.GRUMBLE:
		_chest = _part("Chest")
		_head = _part("Head")
		_arms = [_part("ArmL"), _part("ArmR")]
	else:
		_neck = _part("Neck")
		_head = _part("Head")
		_tail = _part("Tail")
		_ears = [_part("EarL"), _part("EarR")]
	var curl := _curl()
	for i in WISPS:
		var wisp := MeshInstance3D.new()
		wisp.mesh = curl
		wisp.material_override = _mist()
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wisp)
		_wisps.append(wisp)
	_time = randf() * 10.0  # no two in step
	_blink_in = randf_range(1.0, 4.0)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	match kind:
		Kind.MURMUR:
			_stir_murmur()
		Kind.HUSH:
			_stir_hush()
		Kind.GRUMBLE:
			_stir_grumble()
	_blink_in -= delta
	if _blink_in < -0.13:
		_blink_in = randf_range(2.0, 5.0)
	_eyes.scale.y = 0.12 if _blink_in < 0.0 else 1.0
	var curls: Array = CURLS[kind]
	for i in _wisps.size():  # each rises round it, fading in and out, and starts again
		var life := fposmod(_time * 0.22 + float(i) / _wisps.size(), 1.0)
		var turn := i * TAU / _wisps.size() + _time * 0.25
		_wisps[i].position = Vector3(sin(turn) * curls[0], curls[1] + curls[2] * life, cos(turn) * curls[0])
		_wisps[i].scale = Vector3.ONE * (0.7 + 0.5 * life) * float(curls[3])
		var material := _wisps[i].material_override as StandardMaterial3D
		material.albedo_color.a = MIST.a * sin(PI * life)  # the town's renderer ignores transparency on the node


## Turns to look at `p`, on the ground.
func face(p: Vector2) -> void:
	var turn := atan2(p.x - position.x, p.y - position.z)
	create_tween().tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, turn), 0.25)


## Throws itself forward and back: its blow.
func lunge() -> void:
	var tween := create_tween()
	tween.tween_property(_model, "position", Vector3(0, 0.18, 0.45), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model, "position", Vector3.ZERO, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Runs at someone standing at `at`, and back.
func charge(at: Vector3) -> void:
	var there := to_local(at) * 0.75
	there.y = 0.0
	var tween := create_tween()
	tween.tween_property(_model, "position", there, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_model, "position", Vector3.ZERO, 0.5).set_trans(Tween.TRANS_SINE)


## Shakes where it stands: something big is coming.
func wind_up() -> void:
	var tween := create_tween()
	for i in 10:
		tween.tween_property(_model, "position", Vector3(0.07 if i % 2 == 0 else -0.07, 0, -0.02 * i), 0.07)
	tween.tween_property(_model, "position", Vector3.ZERO, 0.2)


## Flinches from a spell that hurts it.
func flinch() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.12, 0.86, 1.12), 0.1).set_delay(0.45)
	tween.tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shrinks away to nothing, once the spell that beat it has landed.
func come_apart() -> void:
	var tween := create_tween()
	tween.tween_interval(0.8)
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(hide)


func _part(part: String) -> Node3D:
	return _model.find_child(part, true, false)


func _stir_murmur() -> void:
	var breath := sin(_time * 2.2)
	_body.scale = Vector3(1.0 - 0.015 * breath, 1.0 + 0.03 * breath, 1.0 - 0.015 * breath)
	_model.rotation.y = 0.22 * sin(_time * 0.37)  # looking about
	_cap.rotation = Vector3(0.03 * sin(_time * 2.2 - 0.9), 0.0, 0.045 * sin(_time * 1.1))
	for i in _arms.size():
		_arms[i].rotation.z = (-1.0 if i == 0 else 1.0) * 0.09 * (0.5 + 0.5 * sin(_time * 2.2 - 0.5))


## It stands very still, then turns its head to listen; now and then it bows it, flicks an ear or its tail.
## Its body stays put, or its hooves would leave the ground.
func _stir_hush() -> void:
	var bow := smoothstep(0.75, 0.98, sin(_time * 0.23))
	_neck.rotation = Vector3(0.018 * sin(_time * 1.6) + 0.5 * bow, 0.2 * sin(_time * 0.31), 0.0)
	_head.rotation = Vector3(0.012 * sin(_time * 1.6 - 0.8) - 0.15 * bow, 0.18 * sin(_time * 0.31 - 0.6),
		0.09 * sin(_time * 0.19))
	for i in _ears.size():
		var flick := pow(maxf(0.0, sin(_time * (0.9 + 0.23 * i) + 2.0 * i)), 24.0)
		_ears[i].rotation.z = (1.0 if i == 0 else -1.0) * (0.3 * flick + 0.04 * sin(_time * 1.3))
	_tail.rotation.y = 0.35 * sin(_time * 7.0) * pow(maxf(0.0, sin(_time * 0.53)), 16.0)


## It breathes deep and slow, and looks about. Now and then it grumbles: its head goes down and shakes, and
## its arms come out from its sides. Its legs stay planted.
func _stir_grumble() -> void:
	var breath := sin(_time * 1.3)
	var grumble := smoothstep(0.8, 0.97, sin(_time * 0.29))
	_chest.scale = Vector3(1.0 + 0.014 * breath, 1.0 + 0.012 * breath, 1.0 + 0.02 * breath)
	_head.rotation = Vector3(0.025 * sin(_time * 1.3 - 0.8) + 0.13 * grumble,
		0.17 * sin(_time * 0.27) * (1.0 - grumble) + 0.08 * grumble * sin(_time * 17.0), 0.0)
	for i in _arms.size():
		var out := 0.03 * (0.5 + 0.5 * sin(_time * 1.3 - 0.4)) + 0.09 * grumble
		_arms[i].rotation = Vector3(0.035 * sin(_time * 1.3 - 0.6 + i * 0.5) - 0.07 * grumble, 0.0, (-1.0 if i == 0 else 1.0) * out)


## A ribbon of mist that ends in a curl, as the drawing has them.
static func _curl() -> ArrayMesh:
	var points: Array[Vector2] = []
	for i in 15:
		var t := i / 14.0
		points.append(Vector2(-0.12 + 0.17 * t, 0.022 * sin(t * PI * 1.7)))
	var centre := points[-1] + Vector2(0.0, 0.032)
	for i in range(1, 17):
		var t := i / 16.0
		points.append(centre + Vector2.from_angle(-PI / 2.0 + t * TAU * 0.9) * 0.032 * (1.0 - 0.6 * t))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var wide := 0.011 * sin(PI * clampf(float(i) / (points.size() - 1), 0.06, 0.94))
		for side: float in [-1.0, 1.0]:
			var at := points[i] + way.orthogonal() * wide * side
			tool.add_vertex(Vector3(at.x, at.y, 0.0))
	return tool.commit()


static func _mist() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_color = MIST
	return material
