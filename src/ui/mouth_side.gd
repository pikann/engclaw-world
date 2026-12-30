## The side view of the mouth, facing left: Engclaw's tongue diagram (its tongue.tsx and the geometry
## in articulation.ts) in the game's colours. It eases from each pose to the next one asked for.
class_name MouthSide
extends Control

const VIEW := Vector2(200, 160)  # the drawing's own units
const TWEEN_MS := 60.0
const KEYS := ["tx", "ty", "fx", "fy", "bx", "by", "rx", "ry", "jaw", "prot", "lift", "velum", "voice"]
const BLOWN := ["ɕ", "ʂ", "s", "x", "h", "f"]  # sounds whose air is drawn leaving the lips
const SKIN := Color("c9b8a6")
const TONGUE := Color("f4979c")
const TONGUE_LINE := Color("c4515f")
const LIP := Color("f7b3a8")

var phone := ""
var shown := {}   # the pose as drawn
var _target := {}


func _init() -> void:
	custom_minimum_size = Vector2(212, 170)
	_target = Articulation.data().rest
	shown = _target.duplicate()


func aim(pose: Dictionary, sound: String) -> void:
	_target = pose
	phone = sound
	queue_redraw()


func _process(delta: float) -> void:
	var far := KEYS.any(func(k: String) -> bool: return absf(float(shown[k]) - float(_target[k])) > 0.05)
	if not far:
		return
	var step := 1.0 - exp(-delta * 1000.0 / TWEEN_MS)
	for k: String in KEYS:
		shown[k] = lerpf(shown[k], _target[k], step)
	queue_redraw()


func _draw() -> void:
	var back := Style.box(Color("fdf6e3"), 16, Vector3.ZERO)
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	var scale := minf(size.x / VIEW.x, size.y / VIEW.y) * 0.94
	draw_set_transform((size - VIEW * scale) / 2.0, 0.0, Vector2(scale, scale))
	var p := shown
	var low := 80.0 + float(p.jaw) * 18.0  # the top of the lower teeth
	# the face
	_line(_path([Vector2(32, 10), [Vector2(62, 2), Vector2(107, 12)], [Vector2(161, 24), Vector2(173, 64)]]) \
		+ PackedVector2Array([Vector2(175, 137)]), SKIN, 2.5)
	_line(_path([Vector2(32, 10), [Vector2(23, 19), Vector2(23, 28)]]) + _path([Vector2(9, 45), [Vector2(7, 50), Vector2(17, 50)]]) \
		+ PackedVector2Array([Vector2(18, 54)]), SKIN, 2.5)
	_line(_path([Vector2(14, low + 9), [Vector2(10, low + 29), Vector2(42, low + 31)]]) \
		+ PackedVector2Array([Vector2(113, low + 33), Vector2(130, 153)]), SKIN, 2.5)
	# air through the nose, while the soft palate is down
	if float(p.velum) > 0.05:
		var air := _path([Vector2(128, 40), [Vector2(90, 6), Vector2(36, 26)]])
		for i in range(0, air.size() - 1, 2):
			draw_line(air[i], air[i + 1], Color(Style.TEAL, p.velum), 2.5, true)
	# palate, throat and jaw
	_line(PackedVector2Array([Vector2(34, 52), Vector2(36, 44)]) \
		+ _path([Vector2(36, 44), [Vector2(48, 40), Vector2(58, 46)], [Vector2(90, 28), Vector2(118, 42)],
			[Vector2(128 + float(p.velum) * 2, 48 + float(p.velum) * 10), Vector2(130 + float(p.velum) * 4, 62 + float(p.velum) * 24)]]),
		Style.PLUM, 3.5)
	_line(_cubic(Vector2(150, 38), Vector2(156, 80), Vector2(152, 116), Vector2(144, 150)), Style.PLUM, 3.5)
	_line(PackedVector2Array([Vector2(30, low + 14)]) + _path([Vector2(30, low + 28), [Vector2(80, low + 42), Vector2(142, 146)]]),
		Style.PLUM, 3.5)
	var tongue := tongue_outline(p)
	draw_colored_polygon(tongue, TONGUE)
	_line(tongue + PackedVector2Array([tongue[0]]), TONGUE_LINE, 2.5)
	for tooth: Rect2 in [Rect2(26, 52, 8, 18), Rect2(26, low, 8, 14)]:
		draw_rect(tooth, Color.WHITE)
		draw_rect(tooth, Style.PLUM, false, 1.5)
	_lip(Vector2(16 + float(p.prot), 58), Vector2(8, 7))
	_lip(Vector2(18 + float(p.prot), low + 4 - float(p.lift)), Vector2(8, 6))
	if phone in BLOWN:
		_line(_path([Vector2(23, 73), [Vector2(15, 76), Vector2(5, 76)]]), Style.TEAL, 2.5)
		_line(PackedVector2Array([Vector2(10, 72), Vector2(5, 76), Vector2(10, 80)]), Style.TEAL, 2.5)
	if float(p.voice) > 0.05:  # the vocal folds buzz
		_line(PackedVector2Array([Vector2(164, 112), Vector2(169, 117), Vector2(164, 122), Vector2(169, 127)]),
			Color(Style.TEAL, p.voice), 2.5)
	draw_set_transform(Vector2.ZERO)


func _line(points: PackedVector2Array, colour: Color, width: float) -> void:
	draw_polyline(points, colour, width, true)


func _lip(at: Vector2, radius: Vector2) -> void:
	var ring := PackedVector2Array()
	for i in 24:
		ring.append(at + Vector2(cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * radius)
	draw_colored_polygon(ring, LIP)
	ring.append(ring[0])
	_line(ring, TONGUE_LINE, 1.5)


## Points along quadratic curves: a start, then [control, end] pairs.
static func _path(parts: Array) -> PackedVector2Array:
	var out := PackedVector2Array([parts[0]])
	var from: Vector2 = parts[0]
	for part: Array in parts.slice(1):
		for i in range(1, 13):
			var t := i / 12.0
			out.append(from.lerp(part[0], t).lerp((part[0] as Vector2).lerp(part[1], t), t))
		from = part[1]
	return out


static func _cubic(a: Vector2, b: Vector2, c: Vector2, d: Vector2, steps := 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		out.append(a.bezier_interpolate(b, c, d, i / float(steps)))
	return out


## The closed outline of the tongue: a smooth curve through seven points of the pose.
static func tongue_outline(p: Dictionary) -> PackedVector2Array:
	var at: Array[Vector2] = [Vector2(p.tx, p.ty), Vector2(p.fx, p.fy), Vector2(p.bx, p.by), Vector2(p.rx, p.ry),
		Vector2(142, 138), Vector2(92, 130), Vector2(p.tx + 12, maxf(p.ty + 22.0, 106.0))]
	var n := at.size()
	var out := PackedVector2Array()
	for i in n:
		var p0 := at[(i + n - 1) % n]
		var p1 := at[i]
		var p2 := at[(i + 1) % n]
		var p3 := at[(i + 2) % n]
		var curve := _cubic(p1, p1 + (p2 - p0) / 6.0, p2 - (p3 - p1) / 6.0, p2, 10)
		curve.remove_at(curve.size() - 1)  # the next one starts there
		out.append_array(curve)
	return out
