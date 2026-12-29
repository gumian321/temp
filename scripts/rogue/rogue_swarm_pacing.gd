extends RefCounted

const SAMPLE_INTERVAL := 0.4
const LOW := 35.0
const HIGH := 65.0
const BASE_RATE := 1.0
const SURGE_RATE := 1.3
const RELIEF_RATE := 0.7
const ESCAPE_REACH := 126.0

var rate_scale := BASE_RATE
var score := 0.0
var _next_sample := -INF
var _low_since := INF
var _hits: Array[Dictionary] = []

func record_hit(now: float, uid: int, fraction: float) -> void:
	if fraction > 0.0: _hits.append({"time": now, "uid": uid, "fraction": fraction})

func recent_injury(now: float) -> float:
	while not _hits.is_empty() and now - float(_hits.front().time) >= 4.0:
		_hits.pop_front()
	var totals := {}
	var worst := 0.0
	for hit in _hits:
		totals[hit.uid] = float(totals.get(hit.uid, 0.0)) + hit.fraction
		worst = maxf(worst, totals[hit.uid])
	return minf(1.0, worst / 0.20)

static func pressure_score(threat_points: float, blocked: float, injury: float) -> float:
	return 50.0 * clampf(threat_points / 8.0, 0, 1) + 30.0 * clampf(blocked, 0, 1) + 20.0 * clampf(injury, 0, 1)

func adjust(now: float, value: float, fighting: bool) -> void:
	score = value
	if fighting and score < LOW:
		_low_since = minf(_low_since, now)
	else:
		_low_since = INF
	rate_scale = BASE_RATE
	if not fighting: return
	if score > HIGH: rate_scale = RELIEF_RATE
	elif now - _low_since >= 4.0: rate_scale = SURGE_RATE

func update(run, fighting: bool) -> void:
	if not fighting:
		_low_since = INF
		rate_scale = BASE_RATE
	if run.elapsed < _next_sample: return
	_next_sample = run.elapsed + SAMPLE_INTERVAL
	var head_points := 0.0
	var near_head: Array[Vector2] = []
	var sectors := {}
	for enemy: Dictionary in run.enemies:
		if enemy.hp <= 0 or enemy.get("burrowed", false) or enemy.get("emerging", 0.0) > 0.0: continue
		if enemy.has("drill_flight") or enemy.get("prism_frozen_until", 0.0) > run.elapsed: continue
		if enemy.has("swarm_source") and run.campaign_swarm.is_withdrawing(enemy): continue
		var speed := maxf(1.0, float(enemy.get("speed", 80.0)))
		var reach := 17.0 + float(enemy.radius)
		var radius := (310.0 if enemy.kind == "shooter" else reach) + 3.0 * speed
		var threat := {"pos": enemy.pos, "reach": reach, "speed": speed, "radius": radius,
			"shooter": enemy.kind == "shooter", "uid": enemy.uid}
		var weight := contact(run, run.pos, threat)
		head_points += weight
		if weight > 0 and Vector2(run.pos).distance_to(enemy.pos) <= ESCAPE_REACH + enemy.radius and run.line_clear(run.pos, enemy.pos):
			near_head.append(enemy.pos)
		if head_points >= 8.0: continue
		var low := Vector2i(((Vector2(enemy.pos) - Vector2.ONE * radius) / 256.0).floor())
		var high := Vector2i(((Vector2(enemy.pos) + Vector2.ONE * radius) / 256.0).floor())
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var cell := Vector2i(x, y)
				if not sectors.has(cell): sectors[cell] = []
				sectors[cell].append(threat)
	var threat_points := head_points
	if threat_points < 8.0 and not sectors.is_empty():
		var window: Array[Dictionary] = []
		for index in run.body.body_part_indices():
			var at: Vector2 = run.body.parts[index].position
			var bucket: Array = sectors.get(Vector2i((at / 256.0).floor()), [])
			var contacts := {}
			for enemy: Dictionary in bucket:
				var weight := contact(run, at, enemy)
				if weight > 0.0: contacts[enemy.uid] = weight
			window.append(contacts)
			if window.size() > 4: window.pop_front()
			threat_points = maxf(threat_points, window_points(window))
			if threat_points >= 8.0: break
	var blocked := escape_pressure(run, near_head) if not near_head.is_empty() else 0.0
	adjust(run.elapsed, pressure_score(threat_points, blocked, recent_injury(run.elapsed)), fighting)
	run.pressure = score

static func contact(run, at: Vector2, threat: Dictionary) -> float:
	var goal: Vector2 = threat.pos
	var distance := at.distance_to(goal)
	if distance > threat.radius: return 0.0
	var reach: float = threat.reach
	if run.line_clear(at, goal):
		if threat.shooter: reach = 310.0
	else:
		# Estimate a walk around a nearby rock corner. A separated chamber contributes nothing.
		distance = INF
		var bends := [Vector2(at.x, goal.y), Vector2(goal.x, at.y)]
		for corner: Vector2 in bends:
			var path_length := at.distance_to(corner) + corner.distance_to(goal)
			if path_length > reach + 3.0 * threat.speed: continue
			if run.cave.clear_segment(at, corner, 8.0) and run.cave.clear_segment(corner, goal, 8.0):
				distance = minf(distance, path_length)
	if distance <= reach + threat.speed: return 1.0
	return 0.5 if distance <= reach + 3.0 * threat.speed else 0.0

static func window_points(window: Array[Dictionary]) -> float:
	var threats := {}
	for contacts in window:
		for uid in contacts: threats[uid] = maxf(threats.get(uid, 0.0), contacts[uid])
	var points := 0.0
	for weight: float in threats.values(): points += weight
	return points

static func escape_pressure(run, enemies: Array[Vector2]) -> float:
	var radius: float = run.body.collision_radius(0)
	var best_exits := -1
	var blocked_fraction := 0.0
	# Choose the compass that best follows the cave, including diagonal tunnels.
	for turn in [0.0, PI / 4.0]:
		var exits := 0
		var blocked := 0
		for i in 4:
			var axis := Vector2.from_angle(float(turn) + i * PI / 2.0)
			var end: Vector2 = run.pos + axis * ESCAPE_REACH
			if end.x > run.body.sealed_x or not run.cave.clear_segment(run.pos, end, radius): continue
			exits += 1
			for enemy_pos in enemies:
				if Vector2(run.pos).direction_to(enemy_pos).dot(axis) >= 0.70:
					blocked += 1
					break
		if exits > best_exits:
			best_exits = exits
			blocked_fraction = float(blocked) / exits if exits > 0 else 1.0
	return blocked_fraction
