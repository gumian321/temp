extends RefCounted

const MAX_SAMPLES = 32

static func create(at: Vector2, velocity: Vector2, life: float, trail: float, born: float, curved: bool) -> Dictionary:
	return {"pos": at, "previous": at, "origin": at, "velocity": velocity, "life": life, "trail": trail,
		"born": born, "travel": 0.0, "path": PackedVector2Array([at]) if curved else PackedVector2Array()}

static func record(shot: Dictionary, finish: Vector2) -> float:
	var start: Vector2 = shot.pos
	shot.previous = start
	shot.pos = finish
	var distance = start.distance_to(finish)
	shot.travel += distance
	var history: PackedVector2Array = shot.path
	if history.is_empty() or distance < .001: return distance
	if history.size() > 1 and history[-2].direction_to(start).is_equal_approx(start.direction_to(finish)):
		history[-1] = finish
	else:
		history.append(finish)
		if history.size() > MAX_SAMPLES: history.remove_at(0)
	shot.path = history
	return distance

static func trail_points(shot: Dictionary) -> PackedVector2Array:
	var head: Vector2 = shot.pos
	var points = PackedVector2Array([head])
	var history: PackedVector2Array = shot.path
	if history.is_empty():
		var tail = head.move_toward(shot.origin, shot.trail)
		if tail.distance_squared_to(head) > .001: points.append(tail)
		return points
	var remaining: float = shot.trail
	for i in range(history.size() - 1, -1, -1):
		var segment = points[-1].distance_to(history[i])
		if segment < .001: continue
		points.append(points[-1].move_toward(history[i], minf(segment, remaining)))
		remaining -= segment
		if remaining <= .001: break
	return points

static func impact_time(start: Vector2, finish: Vector2, center: Vector2, radius: float) -> float:
	if start.distance_squared_to(finish) < .000001: return -1.0
	var reach = radius * radius
	var start_distance = start.distance_squared_to(center)
	if start_distance <= reach:
		# Point-blank shots still travel inside the target before registering a hit.
		if start_distance == reach and (start - center).dot(finish - start) >= 0.0: return -1.0
		if finish.distance_squared_to(center) <= reach: return 1.0
		var exit_time = Geometry2D.segment_intersects_circle(finish, start, center, radius)
		return maxf(0.0, 1.0 - exit_time) * .5 if exit_time >= 0.0 else -1.0
	return Geometry2D.segment_intersects_circle(start, finish, center, radius)
