extends RefCounted

const SAMPLE_INTERVAL := .055
const CELL_SIZE := 96.0
const NEIGHBOR_RANGE_SQ := 94.0 * 94.0
const MAX_NEIGHBORS := 6
const HORIZON := .40
const OVERLAP_TIME := .14

var sampled_at := -INF
var peers: Dictionary = {}
var cells: Dictionary = {}


func sample(enemies: Array, elapsed: float, player_at := Vector2.INF) -> void:
	if elapsed >= sampled_at and elapsed - sampled_at < SAMPLE_INTERVAL: return
	var previous := peers if elapsed > sampled_at else {}
	var seconds := maxf(SAMPLE_INTERVAL, elapsed - sampled_at)
	sampled_at = elapsed
	peers = {}
	cells.clear()
	for enemy: Dictionary in enemies:
		if enemy.hp <= 0.0 or enemy.get("burrowed", false) or enemy.has("drill_flight"): continue
		var at: Vector2 = enemy.pos
		var last: Dictionary = previous.get(enemy.uid, {})
		var velocity := (at - Vector2(last.get("position", at))) / seconds
		var radius: float = 26.0 if enemy.kind == "boss" else enemy.radius
		var peer := {"id": enemy.uid, "position": at, "velocity": velocity.limit_length(620.0),
			"radius": radius, "fixed": _has_fixed_course(enemy, player_at, elapsed)}
		peers[enemy.uid] = peer
		var key := Vector2i((at / CELL_SIZE).floor())
		if not cells.has(key): cells[key] = []
		cells[key].append(peer)


static func _has_fixed_course(enemy: Dictionary, player_at: Vector2, elapsed: float) -> bool:
	if enemy.kind == "boss" or enemy.has("practice_anchor") or bool(enemy.get("windup", false)): return true
	if enemy.get("room_skill", "") in ["grove_shield_source", "grove_spore", "needle_wing"]: return true
	if float(enemy.get("speed", 1.0)) <= 0.0 or float(enemy.get("charge", 0.0)) > 0.0: return true
	if float(enemy.get("recover", 0.0)) > 0.0 or elapsed < float(enemy.get("prism_frozen_until", -INF)): return true
	if elapsed < float(enemy.get("impact_stop_until", -INF)): return true
	if enemy.get("emerging", 0.0) > 0.0 and not enemy.has("swarm_source"): return true
	if enemy.kind != "shooter" or not player_at.is_finite(): return false
	var distance := player_at.distance_squared_to(enemy.pos)
	return distance >= 220.0 * 220.0 and distance < 310.0 * 310.0


func steer(enemy: Dictionary, preferred: Vector2, elapsed: float) -> Vector2:
	if preferred.length_squared() < 1.0 or enemy.kind == "boss" or not peers.has(enemy.uid): return preferred
	if elapsed < float(enemy.get("avoidance_until", -INF)) \
			and Vector2(enemy.avoidance_intent).distance_squared_to(preferred) < 28.0 * 28.0:
		return enemy.avoidance_velocity
	var result := _solve(enemy, preferred)
	enemy.avoidance_until = elapsed + SAMPLE_INTERVAL + float(int(enemy.uid) % 4) * .004
	enemy.avoidance_intent = preferred
	enemy.avoidance_velocity = result
	return result


func _solve(enemy: Dictionary, preferred: Vector2) -> Vector2:
	var at: Vector2 = enemy.pos
	var velocity: Vector2 = peers[enemy.uid].velocity
	var key := Vector2i((at / CELL_SIZE).floor())
	var nearest: Array[Dictionary] = []
	var distances: Array[float] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var bucket: Vector2i = key + Vector2i(x, y)
			if not cells.has(bucket): continue
			for peer: Dictionary in cells[bucket]:
				if peer.id == enemy.uid: continue
				var distance := at.distance_squared_to(peer.position)
				if distance >= NEIGHBOR_RANGE_SQ: continue
				var index := distances.bsearch(distance, false)
				if index >= MAX_NEIGHBORS: continue
				nearest.insert(index, peer)
				distances.insert(index, distance)
				if nearest.size() > MAX_NEIGHBORS:
					nearest.pop_back()
					distances.pop_back()
	if nearest.is_empty(): return preferred

	var radius: float = enemy.radius
	var speed := preferred.length() * 1.14
	var goal := preferred
	var result := preferred
	var sides: Array[Vector4] = []
	var gave_way := false
	for peer in nearest:
		var offset: Vector2 = Vector2(peer.position) - at
		if offset.length_squared() < .001:
			offset = Vector2.RIGHT * (.05 if int(enemy.uid) < int(peer.id) else -.05)
		var relative: Vector2 = velocity - Vector2(peer.velocity)
		var wall := _half_plane(offset, relative, radius + float(peer.radius), velocity, 1.0 if peer.fixed else .5)
		var point := Vector2(wall.x, wall.y)
		var direction := Vector2(wall.z, wall.w)
		if direction.cross(result - point) < -.001:
			if not gave_way:
				goal = preferred.rotated(.13)
				gave_way = true
			var corrected := _closer_velocity(goal, point, direction, speed, sides)
			# Hold the closest feasible constraints when several bodies overlap.
			if not corrected.is_finite():
				if sides.is_empty(): return Vector2(-direction.y, direction.x) * speed
				continue
			result = corrected
		sides.append(wall)
	return result


# The nearest edge of the velocity obstacle defines the correction each actor shares.
static func _half_plane(offset: Vector2, relative: Vector2, radius: float, velocity: Vector2, share: float) -> Vector4:
	var distance := offset.length_squared()
	var radius_squared := radius * radius
	var overlapping := distance <= radius_squared
	var inverse_time := 1.0 / (OVERLAP_TIME if overlapping else HORIZON)
	var from_center := relative - offset * inverse_time
	var dot := from_center.dot(offset)
	var direction: Vector2
	var correction: Vector2
	if overlapping or (dot < 0.0 and dot * dot > radius_squared * from_center.length_squared()):
		var length := from_center.length()
		var outward := from_center / length if length > .0001 else -offset.normalized()
		direction = Vector2(outward.y, -outward.x)
		correction = outward * (radius * inverse_time - length)
	else:
		var leg := sqrt(distance - radius_squared)
		var across := Vector2(-offset.y, offset.x)
		direction = ((offset * leg if offset.cross(from_center) > 0.0 else -offset * leg) + across * radius) / distance
		correction = direction * relative.dot(direction) - relative
	var point := velocity + correction * share
	return Vector4(point.x, point.y, direction.x, direction.y)


static func _closer_velocity(goal: Vector2, point: Vector2, direction: Vector2, speed: float,
		sides: Array[Vector4]) -> Vector2:
	var projection := point.dot(direction)
	var discriminant := projection * projection + speed * speed - point.length_squared()
	if discriminant < 0.0: return Vector2.INF
	var reach := sqrt(discriminant)
	var lower := -projection - reach
	var upper := -projection + reach
	for line in sides:
		var other_direction := Vector2(line.z, line.w)
		var denominator := direction.cross(other_direction)
		var numerator := other_direction.cross(point - Vector2(line.x, line.y))
		if absf(denominator) < .0001:
			if numerator < 0.0: return Vector2.INF
			continue
		var limit := numerator / denominator
		if denominator > 0.0: upper = minf(upper, limit)
		else: lower = maxf(lower, limit)
		if lower > upper: return Vector2.INF
	return point + direction * clampf(direction.dot(goal - point), lower, upper)
