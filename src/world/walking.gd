## Keeps a character out of furniture and inside the area. Positions are on the ground (x, z).
class_name Walking
extends RefCounted

const BODY := 0.2  # collision radius of a character


## `circles` are [x, z, radius], `rects` are [x0, x1, z0, z1] and so is `room`.
static func pushed_out(p: Vector2, circles: Array, rects: Array, room: Array) -> Vector2:
	for pass_no in 3:
		for c in circles:
			var away := p - Vector2(c[0], c[1])
			var need: float = c[2] + BODY
			if away.length() < need:
				p = Vector2(c[0], c[1]) + (away.normalized() if away.length() > 0.001 else Vector2.DOWN) * need
		for r in rects:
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
	return Vector2(clampf(p.x, room[0] + BODY, room[1] - BODY), clampf(p.y, room[2] + BODY, room[3] - BODY))
