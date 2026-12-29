extends "res://scripts/rogue/rogue_range.gd"

const Spacing = preload("res://scripts/rogue/rogue_swarm_spacing.gd")
const POPULATION = 480
const VIEW_EXTENT = Vector2(1880.0, 1396.0)
const ROOM_CORE = Vector2(458.0, 278.0)
const ROOM_RADIUS = 204.0
const TUNNEL_RADIUS = 166.0
const STREAMS = [
	[Vector2(-782, -138), Vector2(-420, -138)],
	[Vector2(782, 138), Vector2(420, 138)],
	[Vector2(176, -548), Vector2(176, -252)],
	[Vector2(-176, 548), Vector2(-176, 252)],
]
const LANES_PER_STREAM = 9
const DEPTH_ROWS = 3
const SPAWN_GAP = 25.0
const REFILL_PER_SECOND = 320.0
const HEALTH_MULTIPLIER = 8.0
const ARRIVAL_FADE = Spacing.ARRIVAL_FADE

var spawn_credit = 0.0
var spawn_cursor = 0
var spacing = Spacing.new(39.0)

func original_solid(cell: Vector2i) -> bool:
	var at = (Vector2(cell) + Vector2.ONE * .5) * CELL
	var roughness = float(noise_id(cell, 193) % 13) - 6.0
	if _room_distance_squared(at) <= pow(ROOM_RADIUS + roughness, 2.0): return false
	var tunnel_radius = TUNNEL_RADIUS + roughness
	for stream in STREAMS:
		var nearest = Geometry2D.get_closest_point_to_segment(at, stream[0], stream[1])
		if at.distance_squared_to(nearest) <= tunnel_radius * tunnel_radius: return false
	return true

func move(start: Vector2, desired: Vector2, radius: float) -> Vector2:
	if _open_passage(start, desired, radius): return desired
	return super.move(start, desired, radius)

func wall_hit(start: Vector2, finish: Vector2, radius: float = 0.0) -> Dictionary:
	if _open_passage(start, finish, radius): return {}
	return super.wall_hit(start, finish, radius)

func ray_clear(start: Vector2, finish: Vector2) -> bool:
	return _open_passage(start, finish, 0.0) or super.ray_clear(start, finish)

func _room_distance_squared(at: Vector2) -> float:
	return (at.abs() - ROOM_CORE).max(Vector2.ZERO).length_squared()

func _open_room(start: Vector2, finish: Vector2, radius: float = 0.0) -> bool:
	# The rounded chamber is convex. Inset it for the actor, cell raster and uneven rim.
	var clearance = ROOM_RADIUS - CELL * 1.5 - radius
	return clearance > 0.0 and maxf(_room_distance_squared(start), _room_distance_squared(finish)) < clearance * clearance

func _open_passage(start: Vector2, finish: Vector2, radius: float) -> bool:
	if _open_room(start, finish, radius): return true
	var clearance = TUNNEL_RADIUS - CELL * 1.5 - radius
	if clearance <= 0.0: return false
	for stream in STREAMS:
		var mouth: Vector2 = stream[0]
		var inner: Vector2 = stream[1]
		if start.distance_squared_to(Geometry2D.get_closest_point_to_segment(start, mouth, inner)) >= clearance * clearance: continue
		if finish.distance_squared_to(Geometry2D.get_closest_point_to_segment(finish, mouth, inner)) < clearance * clearance: return true
	return false

func seed_swarm(run):
	spawn_credit = 0.0
	spawn_cursor = 0
	spacing.next_spacing = run.elapsed
	var sites = PackedVector2Array()
	var row = 0
	for y in range(-431, 432, 34):
		for x in range(-628, 629, 37):
			var at = Vector2(x + (row % 2) * 18.5, y)
			at += Vector2(run.rng.randf_range(-8.0, 8.0), run.rng.randf_range(-8.0, 8.0))
			if at.length_squared() > 196.0 * 196.0 and _open_room(at, at, 15.0): sites.append(at)
		row += 1
	for i in mini(POPULATION, sites.size()):
		var pick: int = run.rng.randi_range(i, sites.size() - 1)
		var at = sites[pick]
		sites[pick] = sites[i]
		_spawn_member(run, at)

func reinforce_swarm(run, dt: float):
	var open_slots: int = POPULATION - run.enemies.size()
	spawn_credit = clampf(spawn_credit + dt * REFILL_PER_SECOND, 0.0, maxf(0.0, minf(16.0, open_slots)))
	var wanted = floori(spawn_credit)
	if wanted == 0: return
	var stream_count = STREAMS.size()
	var site_count = stream_count * LANES_PER_STREAM * DEPTH_ROWS
	for _attempt in site_count:
		var stream: Array = STREAMS[spawn_cursor % stream_count]
		var slot = floori(float(spawn_cursor) / stream_count)
		var lane = slot % LANES_PER_STREAM
		var depth = floorf(float(slot) / LANES_PER_STREAM) * 40.0
		spawn_cursor = (spawn_cursor + 1) % site_count
		var source: Vector2 = stream[0]
		var inner: Vector2 = stream[1]
		var axis = source.direction_to(inner)
		var offset = axis.orthogonal() * ((lane - (LANES_PER_STREAM - 1) * .5) * SPAWN_GAP)
		var at = source + offset + axis * (depth + run.rng.randf_range(-7.0, 7.0))
		if run.pos.distance_squared_to(at) < 210.0 * 210.0 or not run.nearby(at, 9.0, 12.0).is_empty(): continue
		_spawn_member(run, at, inner + offset * .67)
		spawn_credit -= 1.0
		wanted -= 1
		if wanted == 0: break

func _spawn_member(run, at: Vector2, entry: Vector2 = Vector2.INF):
	var runner: bool = run.rng.randf() < .18
	var enemy: Dictionary = run.spawn_enemy("runner" if runner else "grunt", false, 0.0, true, at)
	enemy.radius = 10.0 if runner else 12.0
	enemy.max_hp *= HEALTH_MULTIPLIER
	enemy.hp = enemy.max_hp
	enemy.speed *= run.rng.randf_range(1.02, 1.26)
	enemy.angle = at.angle_to_point(run.pos)
	enemy.swarm_push = Vector2.ZERO
	enemy.swarm_entry = entry
	enemy.emerging = 0.0 if entry == Vector2.INF else ARRIVAL_FADE

func update_spacing(enemies: Array, elapsed: float):
	spacing.update(enemies, elapsed)

func steer(enemy: Dictionary, direction: Vector2, distance: float) -> Vector2:
	var goal: Vector2 = enemy.swarm_entry
	if goal != Vector2.INF:
		var at: Vector2 = enemy.pos
		if at.distance_squared_to(goal) <= 58.0 * 58.0 or distance < 116.0:
			enemy.swarm_entry = Vector2.INF
		else:
			return (at.direction_to(goal) * 1.68 + Vector2(enemy.swarm_push) * .44).limit_length(1.72)
	return (direction * smoothstep(32.0, 67.0, distance) + Vector2(enemy.swarm_push)).limit_length(1.10)
