## Stairs, floors and bridges one over another, that a character climbs about on. `walk` is
## {"flights": [{"width", "points": [[x, y, z]]}], "decks": [{"h", "points": [[x, z]]}],
## "walls": [{"h", "rect": [x0, x1, z0, z1]} or {"h", "circle": [x, z, radius]}]}; a deck is convex.
## Positions on the ground are (x, z), heights are y.
class_name Climbing
extends RefCounted

const STEP := 0.45  # how far up or down a foot reaches
const EDGE := 0.15  # how far the middle of a body keeps from the open side of a floor
const ANYWHERE := [-1000.0, 1000.0, -1000.0, 1000.0]

var _flights: Array = []  # [half width, PackedVector3Array]
var _decks: Array = []    # [height, PackedVector2Array, its middle]
var _walls: Array = []


func _init(walk: Dictionary) -> void:
	for flight: Dictionary in walk.flights:
		var line := PackedVector3Array()
		for p: Array in flight.points:
			line.append(Vector3(p[0], p[1], p[2]))
		_flights.append([float(flight.width) / 2.0, line])
	for deck: Dictionary in walk.decks:
		var poly := PackedVector2Array()
		var middle := Vector2.ZERO
		for p: Array in deck.points:
			poly.append(Vector2(p[0], p[1]))
			middle += poly[-1] / deck.points.size()
		_decks.append([float(deck.h), poly, middle])
	_walls = walk.get("walls", [])


## The height of the floor under `p` that is within a step of `y`: the highest of them where floors
## meet, or NAN where there is none. A stair's height is that of its board nearest `p`.
## A body keeps `edge` in from the sides; below zero, it may hang that far over them.
func floor_near(p: Vector2, y: float, edge := 0.0) -> float:
	var best := -INF
	for flight: Array in _flights:
		var line: PackedVector3Array = flight[1]
		var reach: float = flight[0] - edge
		var height := -INF
		for i in line.size() - 1:
			var on := _on_stretch(p, line[i], line[i + 1])
			var away := p.distance_to(Vector2(on.x, on.z))
			if away <= reach and absf(on.y - y) <= STEP:
				reach = away
				height = on.y
		best = maxf(best, height)
	for deck: Array in _decks:
		if absf(deck[0] - y) > STEP or deck[0] <= best or not Geometry2D.is_point_in_polygon(p, deck[1]):
			continue
		if edge <= 0.0 or p.distance_to(_on_outline(p, deck[1])) >= edge - 0.001:
			best = deck[0]
	return NAN if best == -INF else best


## Where a body standing at `from` ends up on heading for `to`. `ground` answers for the ground itself,
## given `to`, when the step is not on to a stair or a floor.
func stepped(from: Vector3, to: Vector2, ground: Callable) -> Vector2:
	var here := Vector2(from.x, from.z)
	if not is_nan(floor_near(to, from.y, EDGE)):
		var clear := _clear_of_walls(to, from.y)
		if not is_nan(floor_near(clear, from.y, EDGE)):
			return clear
	if from.y < STEP:
		return ground.call(to)
	# against an open side: go along it, so a winding stair leads the way up
	var near := _clear_of_walls(_nearest(to, from.y), from.y)
	if near.distance_to(here) > here.distance_to(to) * 1.5 + 0.001 or is_nan(floor_near(near, from.y, EDGE - 0.01)):
		return here
	return near


## The place nearest `p` that can be stood on at about the height `y`.
func _nearest(p: Vector2, y: float) -> Vector2:
	var best := Vector2(INF, INF)
	for flight: Array in _flights:
		var line: PackedVector3Array = flight[1]
		for i in line.size() - 1:
			var on := _on_stretch(p, line[i], line[i + 1])
			if absf(on.y - y) > STEP:
				continue
			var middle := Vector2(on.x, on.z)
			var near := middle + (p - middle).limit_length(flight[0] - EDGE)
			if near.distance_squared_to(p) < best.distance_squared_to(p):
				best = near
	for deck: Array in _decks:
		if absf(deck[0] - y) > STEP:
			continue
		var on := _on_outline(p, deck[1])
		var near: Vector2 = on + (deck[2] - on).normalized() * EDGE * 1.5
		if Geometry2D.is_point_in_polygon(p, deck[1]) and p.distance_to(on) >= EDGE:
			near = p
		if near.distance_squared_to(p) < best.distance_squared_to(p):
			best = near
	return best


## Kept out of what stands on the floors at about the height `y`.
func _clear_of_walls(p: Vector2, y: float) -> Vector2:
	var circles: Array = []
	var rects: Array = []
	for wall: Dictionary in _walls:
		if absf(wall.h - y) > STEP:
			continue
		if wall.has("circle"):
			circles.append(wall.circle)
		else:
			rects.append(wall.rect)
	return Walking.pushed_out(p, circles, rects, ANYWHERE) if p.is_finite() else p


## The point of the stretch from `a` to `b` that is nearest `p` as seen from above.
static func _on_stretch(p: Vector2, a: Vector3, b: Vector3) -> Vector3:
	var along := Vector2(b.x - a.x, b.z - a.z)
	var t := 0.0 if along.is_zero_approx() else clampf((p - Vector2(a.x, a.z)).dot(along) / along.length_squared(), 0.0, 1.0)
	return a.lerp(b, t)


static func _on_outline(p: Vector2, poly: PackedVector2Array) -> Vector2:
	var best := poly[0]
	for i in poly.size():
		var near := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
		if p.distance_squared_to(near) < p.distance_squared_to(best):
			best = near
	return best
