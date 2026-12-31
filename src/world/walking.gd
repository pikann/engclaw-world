## Keeps a character out of furniture and inside the area. Positions are on the ground (x, z).
class_name Walking
extends RefCounted

const BODY := 0.2  # collision radius of a character


## `circles` are [x, z, radius], `rects` are [x0, x1, z0, z1] and so is `room`. A rect that has turned
## is [x0, x1, z0, z1, x, z, angle]: its sides are measured from (x, z), before turning by `angle`.
## An area that is not a rectangle, like an island, adds `rim`: the line the middle of a body stays within.
## `holes` are closed lines round places nobody can go, such as water: a body is kept outside them.
static func pushed_out(p: Vector2, circles: Array, rects: Array, room: Array, rim := PackedVector2Array(),
		holes: Array = []) -> Vector2:
	for pass_no in 3:
		for c in circles:
			var away := p - Vector2(c[0], c[1])
			var need: float = c[2] + BODY
			if away.length() < need:
				p = Vector2(c[0], c[1]) + (away.normalized() if away.length() > 0.001 else Vector2.DOWN) * need
		for r in rects:
			if r.size() == 4:
				p = _out_of_rect(p, r)
				continue
			var at := Vector2(r[4], r[5])
			var own := (p - at).rotated(r[6])  # where the body is, as the turned thing sees it
			var moved := _out_of_rect(own, r)
			if moved != own:
				p = at + moved.rotated(-r[6])
		if not rim.is_empty() and not Geometry2D.is_point_in_polygon(p, rim):
			p = _on_line(p, rim)
		for hole: PackedVector2Array in holes:
			p = _out_of_hole(p, hole)
	return Vector2(clampf(p.x, room[0] + BODY, room[1] - BODY), clampf(p.y, room[2] + BODY, room[3] - BODY))


## The nearest place to `p` on the closed line `rim`.
static func _on_line(p: Vector2, rim: PackedVector2Array) -> Vector2:
	var best := rim[0]
	for i in rim.size():
		var near := Geometry2D.get_closest_point_to_segment(p, rim[i], rim[(i + 1) % rim.size()])
		if p.distance_squared_to(near) < p.distance_squared_to(best):
			best = near
	return best


static func _out_of_hole(p: Vector2, hole: PackedVector2Array) -> Vector2:
	var near := _on_line(p, hole)
	var within := Geometry2D.is_point_in_polygon(p, hole)
	if not within and p.distance_to(near) >= BODY:
		return p
	var out := near - p if within else p - near
	return near + (out.normalized() if out.length() > 0.001 else Vector2.DOWN) * BODY


static func _out_of_rect(p: Vector2, r: Array) -> Vector2:
	var near := Vector2(clampf(p.x, r[0], r[1]), clampf(p.y, r[2], r[3]))
	var away := p - near
	if away.length() > 0.001 and away.length() < BODY:
		p = near + away.normalized() * BODY
	elif away.length() <= 0.001:  # inside: leave by the nearest side
		var side := [p.x - r[0], r[1] - p.x, p.y - r[2], r[3] - p.y]
		match side.find(side.min()):
			0: p.x = r[0] - BODY
			1: p.x = r[1] + BODY
			2: p.y = r[2] - BODY
			3: p.y = r[3] + BODY
	return p
