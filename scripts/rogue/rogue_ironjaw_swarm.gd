extends RefCounted

const Spacing = preload("res://scripts/rogue/rogue_swarm_spacing.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const TARGET = 242
const OPENING_TARGET = 222
const BOSS_TARGET = 228
const MAX_LOCAL = 276
const MAX_OPENING_SWARM = 242
const STEADY_RATE = 100.0
const REFILL_RATE = 245.0
const MAX_ACTIVE_STREAMS = 5
const SAFE_RADIUS = 252.0
const BODY_RADIUS = 9.0
const IRONJAW_BODY_RADIUS = 13.0
const ROOM_APPROACH = 560.0
const SITE_DEPTHS = [-177.0, -124.0, -71.0, -18.0, 35.0, 88.0, 141.0, 194.0]
const SITE_LANES = [0.0, -20.0, 20.0, -40.0, 40.0, -60.0, 60.0]
const HEALTH_BY_HEAD_STAGE = [19.0, 38.0, 108.0, 330.0]
const FIRST_STAGE_PRESSURE = [
	Vector3(300, 0, 0), Vector3(330, 23, 6), Vector3(360, 48, 12),
	Vector3(420, 96, 22), Vector3(480, 146, 36), Vector3(540, 206, 66),
	Vector3(575, 224, 84), Vector3(620, 225, 88)
]

var legs: Array[Dictionary] = []
var active_legs: Array[Dictionary] = []
var spacing = Spacing.new(31.0)
var spawn_credit = 0.0
var next_selection = 0.0
var next_stream = 0
var pause_until = 0.0
var inside_major_arena = false

func _init(passage_legs: Array[Dictionary], first_stage: bool = false):
	legs = passage_legs
	if first_stage: spacing.gap = 40.0

static func pressure_at(seconds: float) -> Vector2:
	var from: Vector3 = FIRST_STAGE_PRESSURE[0]
	if seconds <= from.x: return Vector2(from.y, from.z)
	for index in range(1, FIRST_STAGE_PRESSURE.size()):
		var to: Vector3 = FIRST_STAGE_PRESSURE[index]
		if seconds <= to.x:
			var amount = inverse_lerp(from.x, to.x, seconds)
			return Vector2(lerpf(from.y, to.y, amount), lerpf(from.z, to.z, amount))
		from = to
	return Vector2(from.y, from.z)

func trim_to_arena(run):
	var retained = 0
	for i in range(run.enemies.size() - 1, -1, -1):
		var enemy: Dictionary = run.enemies[i]
		if not enemy.has("swarm_source"): continue
		var in_arena = run.arena_center.distance_squared_to(enemy.pos) < pow(run.arena_radius + 50.0, 2.0)
		if in_arena and retained < 20: retained += 1
		else: _retire(run, i)

func update(run, dt: float):
	var in_boss_room: bool = not run.boss.is_empty() and not run.major_player_withdrawn()
	var major_arena: bool = in_boss_room and run.boss.has("plates")
	if major_arena and not inside_major_arena: trim_to_arena(run)
	inside_major_arena = major_arena
	var first_stage: bool = run.first_ironjaw_stage()
	if run.stage_cleared:
		for i in range(run.enemies.size() - 1, -1, -1):
			if run.enemies[i].has("swarm_source"): _retire(run, i)
		return
	if dt <= 0.0 or run.elapsed < pause_until: return
	var pressure := Vector2.ZERO
	if first_stage:
		if run.stage_time() <= Ironjaw.SWARM_START: return
		pressure = pressure_at(run.stage_time())
		if pressure.x < 1.0: return
	var player_at: Vector2 = run.pos
	var visible: Rect2 = run.view_rect().grow(-8.0)
	var incoming = visible.grow(105.0)
	var visible_count = 0
	var local_swarm = 0
	var firepower: int = run.head_volley_stage()
	var target = OPENING_TARGET if firepower == 0 else TARGET
	if in_boss_room: target = BOSS_TARGET
	if major_arena and not first_stage: target = 34 + run.stage * 8
	if first_stage:
		var full_hall = run.cave.wide_swarm_room(player_at)
		var local_cap = 225 if full_hall else 116
		target = mini(local_cap, roundi(pressure.x))
		if in_boss_room: target = mini(target, 34 if run.boss.get("ironjaw_role") == "king" else 24)
	if not first_stage:
		var gate_wave: Dictionary = run.stage_waves.get("arena", {})
		if not gate_wave.get("cleared", false) and int(gate_wave.get("alive", 0)) > 0: target -= 12
	for i in range(run.enemies.size() - 1, -1, -1):
		var enemy: Dictionary = run.enemies[i]
		if enemy.hp <= 0.0: continue
		var at: Vector2 = enemy.pos
		if enemy.has("swarm_source"):
			var arena_distance = run.arena_radius + 115.0 if first_stage else 600.0
			if player_at.distance_squared_to(at) > 1530.0 * 1530.0 or (in_boss_room and Vector2(run.arena_center).distance_squared_to(at) > arena_distance * arena_distance):
				_retire(run, i)
				continue
			if incoming.has_point(at): local_swarm += 1
		if visible.has_point(at): visible_count += 1
	if player_at.length_squared() < SAFE_RADIUS * SAFE_RADIUS: return
	if first_stage and in_boss_room and run.boss.emerging > 0.0: return
	if run.elapsed >= next_selection:
		_select_streams(run, in_boss_room)
		next_selection = run.elapsed + .28
	if active_legs.is_empty(): return

	var local_limit = MAX_OPENING_SWARM if firepower == 0 else MAX_LOCAL
	if major_arena and not first_stage: local_limit = target + 16
	if first_stage: local_limit = target + 29
	var open_slots: int = mini(target - visible_count, local_limit - local_swarm)
	open_slots = mini(open_slots, local_limit + 44 - run.enemies.size())
	var rate = STEADY_RATE if visible_count >= target - 22 else REFILL_RATE
	if firepower == 0: rate = minf(rate, 140.0)
	if major_arena and not first_stage: rate = minf(rate, 11.0 + run.stage * 2.0)
	if first_stage:
		rate = pressure.y
		if in_boss_room: rate = minf(rate, 9.0)
	spawn_credit = clampf(spawn_credit + dt * rate,
		0.0, float(clampi(open_slots, 0, 12)))
	var wanted = floori(spawn_credit)
	if wanted == 0: return
	var tier_health: float = HEALTH_BY_HEAD_STAGE[firepower]
	if major_arena and not first_stage: tier_health = minf(tier_health, 88.0 + run.stage * 16.0)
	if first_stage: tier_health = lerpf(32.0, 62.0, smoothstep(360.0, 585.0, run.stage_time()))
	for _attempt in wanted + active_legs.size() * 5:
		var leg: Dictionary = active_legs[next_stream % active_legs.size()]
		next_stream += 1
		var sites: Array = leg.sites
		var index: int = int(leg.cursor) % sites.size()
		leg.cursor += 1
		var at: Vector2 = sites[index]
		var distance: float = run.pos.distance_squared_to(at)
		if distance < 216.0 * 216.0 or not incoming.has_point(at) or at.x > run.body.sealed_x: continue
		var spawn_radius = run.arena_radius + 25.0 if first_stage else 505.0
		if in_boss_room and Vector2(run.arena_center).distance_squared_to(at) > spawn_radius * spawn_radius: continue
		if not run.nearby(at, 5.0, IRONJAW_BODY_RADIUS if first_stage else BODY_RADIUS).is_empty(): continue
		_spawn(run, leg, at, tier_health)
		spawn_credit -= 1.0
		wanted -= 1
		if wanted == 0: break

func _retire(run, index: int):
	var enemy: Dictionary = run.enemies[index]
	enemy.hp = 0.0
	enemy.dead = true
	run.enemies.remove_at(index)

func _select_streams(run, in_boss_room: bool):
	var candidates: Array[Dictionary] = []
	var view: Rect2 = run.view_rect()
	var player_at: Vector2 = run.pos
	var first_stage: bool = run.first_ironjaw_stage()
	var seconds: float = run.stage_time()
	var stream_limit = MAX_ACTIVE_STREAMS
	if first_stage:
		stream_limit = mini(MAX_ACTIVE_STREAMS, 1 + floori((seconds - Ironjaw.SWARM_START) / 60.0))
	for leg in legs:
		if not view.grow(290.0).has_point(leg.center): continue
		var arena_reach: float = run.arena_radius + 90.0 if first_stage else ROOM_APPROACH
		if in_boss_room and Vector2(run.arena_center).distance_squared_to(leg.center) > arena_reach * arena_reach: continue
		if first_stage:
			var shortcut: int = leg.shortcut
			if shortcut >= 0 and not run.cave.open_shortcuts[shortcut]: continue
			if seconds < leg.get("opens_at", 0.0): continue
		if not in_boss_room and float(leg.center.x) > float(run.body.sealed_x): continue
		var distance = player_at.distance_to(leg.center)
		if distance > view.size.length() * .71: continue
		# Leave foreground space open while choosing approaches beyond it.
		var score = absf(distance - 490.0)
		if distance < 280.0: score += 330.0
		if not view.grow(38.0).has_point(leg.center): score += 260.0
		var heading = (Vector2(leg.center) - player_at).normalized()
		candidates.append({"leg": leg, "rank": score, "heading": heading})
	candidates.sort_custom(func(a, b): return a.rank < b.rank)
	active_legs.clear()
	var headings: Array[Vector2] = []
	for candidate in candidates:
		if headings.any(func(heading): return heading.dot(candidate.heading) > .81): continue
		if not _prepare_sites(run, candidate.leg): continue
		active_legs.append(candidate.leg)
		headings.append(candidate.heading)
		if active_legs.size() == stream_limit: break
	# Narrow corridors usually only have one approach ahead and one behind.
	for candidate in candidates:
		if active_legs.size() >= stream_limit: break
		if active_legs.has(candidate.leg) or not _prepare_sites(run, candidate.leg): continue
		active_legs.append(candidate.leg)

func _prepare_sites(run, leg: Dictionary) -> bool:
	if leg.has("sites"): return not leg.sites.is_empty()
	var sites: Array[Vector2] = []
	var center: Vector2 = leg.center
	var along: Vector2 = leg.axis
	var across = along.orthogonal()
	var width: float = leg.width
	var radius = IRONJAW_BODY_RADIUS if run.first_ironjaw_stage() else BODY_RADIUS
	for offset in SITE_DEPTHS:
		if absf(offset) >= leg.half_length + 42.0: continue
		for lane in SITE_LANES:
			if absf(float(lane)) + radius + 12.0 > width: continue
			var at = center + along * offset + across * lane
			if at.length_squared() < SAFE_RADIUS * SAFE_RADIUS: continue
			if not run.cave.clear_segment(at, center, radius): continue
			sites.append(at)
	leg.sites = sites
	leg.cursor = 0
	return not sites.is_empty()

func _spawn(run, leg: Dictionary, at: Vector2, tier_health: float):
	var runner: bool = run.rng.randf() < .15
	var enemy: Dictionary = run.spawn_enemy("runner" if runner else "grunt", false, 0.0, true, at)
	var first_stage: bool = run.first_ironjaw_stage()
	enemy.radius = BODY_RADIUS
	var health: float = (tier_health + run.stage * 9.0) * (.81 if runner else 1.0)
	if first_stage: health = tier_health * (.84 if runner else 1.0)
	enemy.max_hp = health * run.rng.randf_range(.84, 1.16)
	enemy.hp = enemy.max_hp
	enemy.damage = 3.0 + run.stage * .8
	enemy.speed = (138.0 if runner else 85.0) * run.rng.randf_range(.83, 1.23)
	if first_stage:
		enemy.radius = IRONJAW_BODY_RADIUS
		enemy.visual_extent = 49.0 if runner else 50.0
		enemy.damage = 2.6 if runner else 3.2
	enemy.angle = at.angle_to_point(run.pos)
	enemy.swarm_push = Vector2.ZERO
	var across = Vector2(leg.axis).orthogonal()
	var lane = (at - Vector2(leg.center)).dot(across)
	enemy.swarm_entry = Vector2(leg.center) + across * lane * .62
	enemy.swarm_source = leg.id
	enemy.emerging = Spacing.ARRIVAL_FADE
	enemy.swarm_recheck = run.elapsed

func steer(run, enemy: Dictionary, direct: Vector2, distance: float) -> Vector2:
	var at: Vector2 = enemy.pos
	var entry: Vector2 = enemy.swarm_entry
	if entry != Vector2.INF:
		if at.distance_squared_to(entry) < 52.0 * 52.0:
			enemy.swarm_entry = Vector2.INF
		else:
			if run.elapsed >= float(enemy.swarm_recheck):
				enemy.swarm_recheck = run.elapsed + .56 + (int(enemy.uid) % 7) * .019
				if run.cave.clear_segment(at, run.pos, enemy.radius): enemy.swarm_entry = Vector2.INF
			if enemy.swarm_entry != Vector2.INF:
				return (at.direction_to(entry) * 1.40 + Vector2(enemy.swarm_push) * .37).limit_length(1.48)
	return (direct * lerpf(.58, 1.0, smoothstep(12.0, 55.0, distance)) + Vector2(enemy.swarm_push)).limit_length(1.16)
