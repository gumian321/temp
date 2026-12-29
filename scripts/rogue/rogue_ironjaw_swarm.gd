extends RefCounted

const Spacing = preload("res://scripts/rogue/rogue_swarm_spacing.gd")
const Pacing = preload("res://scripts/rogue/rogue_swarm_pacing.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const TARGET = 242
const OPENING_TARGET = 222
const BOSS_TARGET = 228
const MAX_LOCAL = 276
const MAX_OPENING_SWARM = 242
const SAFE_RADIUS = 252.0
const OUTPOST_OPENING_RADIUS := 1280.0
const CAMPAIGN_OPENING_GRACE := [12.0, 7.0, 6.0, 5.0]
# Nearby enemies including room guards, arrivals per second, and simultaneous approaches.
const EXPLORATION_OPENING := [Vector3(5, .64, 1), Vector3(9, 1.35, 1), Vector3(11, 1.7, 1), Vector3(14, 2.2, 2)]
const EXPLORATION_FULL := [Vector3(13, 1.48, 2), Vector3(34, 4.0, 2), Vector3(42, 5.0, 3), Vector3(52, 6.0, 3)]
const BODY_RADIUS = 9.0
const IRONJAW_BODY_RADIUS = 13.0
const HATCHERY_BODY_RADIUS = 11.0
const ROOM_APPROACH = 560.0
const SWARM_RECYCLE_DISTANCE = 1530.0
const REFUGE_STANDOFF = 285.0
const SITE_DEPTHS = [-177.0, -124.0, -71.0, -18.0, 35.0, 88.0, 141.0, 194.0]
const SITE_LANES = [0.0, -20.0, 20.0, -40.0, 40.0, -60.0, 60.0]
const FIRST_STAGE_ORGANS = 4
const LATER_STAGE_ORGANS = 2
const GUARD_MIN_TARGET = 10
# On-screen target, arrivals per second, and simultaneous approaches.
const ORGAN_PRESSURE = [
	Vector3i(16, 4, 1), Vector3i(34, 8, 1), Vector3i(72, 18, 2),
	Vector3i(132, 35, 3), Vector3i(194, 64, 4), Vector3i(TARGET, 96, 5)
]
const HATCHERY_PRESSURE = [
	Vector3i(25, 5, 1), Vector3i(34, 6, 2), Vector3i(42, 7, 2),
	Vector3i(49, 8, 2), Vector3i(56, 10, 3), Vector3i(62, 11, 3)
]

var legs: Array[Dictionary] = []
var active_legs: Array[Dictionary] = []
var spacing = Spacing.new(31.0)
var pacing := Pacing.new()
var spawn_credit = 0.0
var exploration_time := 0.0
var next_selection = 0.0
var next_stream = 0
var pause_until = 0.0
var inside_major_arena = false
var inside_boss_room := false
var sheltering := false

func _init(passage_legs: Array[Dictionary], first_stage: bool = false):
	legs = passage_legs
	if first_stage: spacing.gap = 40.0

static func gear_threshold(stage: int) -> int:
	return FIRST_STAGE_ORGANS if stage == 0 else LATER_STAGE_ORGANS

static func body_radius(stage: int) -> float:
	if stage == 0: return IRONJAW_BODY_RADIUS
	return HATCHERY_BODY_RADIUS if stage == Ironjaw.HATCHERY_STAGE else BODY_RADIUS

func trim_to_arena(run):
	inside_boss_room = true
	var retained = 0
	var capacity: int = run.scaled_enemy_count(20 * _swarm_multiplier(run))
	for i in range(run.enemies.size() - 1, -1, -1):
		var enemy: Dictionary = run.enemies[i]
		if enemy.hp <= 0.0 or not enemy.has("swarm_source"): continue
		var in_arena = run.arena_center.distance_squared_to(enemy.pos) < pow(run.arena_radius + 50.0, 2.0)
		if in_arena and retained < capacity:
			retained += 1
			enemy.erase("swarm_arena_retreat")
		else:
			enemy.swarm_arena_retreat = true

func _swarm_multiplier(run) -> int:
	return Balance.CAMPAIGN_SWARM_MULTIPLIER * int(run.intensity_rules().multiplier) if run.campaign_armory else 1

func update(run, dt: float):
	var in_boss_room: bool = not run.boss.is_empty() and not run.major_player_withdrawn()
	inside_boss_room = in_boss_room
	var major_arena: bool = in_boss_room and run.boss.has("plates")
	if major_arena and not inside_major_arena: trim_to_arena(run)
	inside_major_arena = major_arena
	var first_stage: bool = run.first_ironjaw_stage()
	var campaign_exploration: bool = run.campaign_armory and not in_boss_room
	var hatchery: bool = run.stage == Ironjaw.HATCHERY_STAGE
	var hatchery_campaign: bool = hatchery and run.cave.hatchery_layout
	var grove: bool = run.stage == Ironjaw.GROVE_STAGE and run.campaign_armory
	var tyrant: bool = run.is_tyrant_stage()
	var short_body: bool = hatchery or grove or tyrant
	if run.stage_cleared:
		sheltering = false
		pacing.update(run, false)
		for i in range(run.enemies.size() - 1, -1, -1):
			var enemy: Dictionary = run.enemies[i]
			if enemy.hp > 0.0 and enemy.has("swarm_source"): _retire(run, i)
		return
	var player_at: Vector2 = run.pos
	var crystal_room: bool = grove and run.cave.grove_layout \
		and player_at.distance_squared_to(Ironjaw.GROVE_ARMOR) < 485.0 * 485.0 \
		and int(run.stage_waves.get("grove_armor", {}).get("alive", 0)) > 0
	var refuge: bool = (hatchery and run.cave.hatchery_refuge(player_at)) or (grove and run.cave.grove_refuge(player_at)) \
		or (tyrant and run.cave.tyrant_refuge(player_at)) or (first_stage and run.cave.first_refuge(player_at)) or crystal_room
	sheltering = refuge and (tyrant or first_stage or hatchery_campaign or grove)
	var at_start := player_at.length_squared() < SAFE_RADIUS * SAFE_RADIUS
	var near_clutch: bool = hatchery_campaign and run.hatchery_clutch_nearby()
	var protected_outpost: bool = first_stage and run.cave.first_layout and not run.encounter_cleared("entrance") \
		and player_at.length_squared() < OUTPOST_OPENING_RADIUS * OUTPOST_OPENING_RADIUS
	var in_opening: bool = campaign_exploration and (run.stage_time() < CAMPAIGN_OPENING_GRACE[run.stage] or protected_outpost)
	var quiet := refuge or at_start or near_clutch or in_opening
	pacing.update(run, run.has_campaign_goal() and not quiet)
	if quiet: spawn_credit = 0.0
	if dt <= 0.0 or run.elapsed < pause_until or run.reinforcements_paused(): return
	var progress := clampi(floori(run.stage_time() / 40.0), 0, ORGAN_PRESSURE.size() - 1)
	var levels = HATCHERY_PRESSURE if short_body else ORGAN_PRESSURE
	var pressure: Vector3i = levels[mini(progress, levels.size() - 1)]
	var budget := Vector3(pressure)
	var broad_hall: bool = (first_stage or short_body) and run.cave.wide_swarm_room(player_at)
	if campaign_exploration:
		if not quiet: exploration_time += dt
		var buildup := smoothstep(20.0, 160.0, exploration_time)
		budget = EXPLORATION_OPENING[run.stage].lerp(EXPLORATION_FULL[run.stage], buildup)
		if first_stage:
			if broad_hall:
				budget.z = 1.0 if pacing.score > Pacing.HIGH else 2.0
			else:
				budget = Vector3(minf(budget.x, 7.0), minf(budget.y, .95), 1.0)
	elif first_stage and in_boss_room and run.campaign_armory:
		budget = Vector3(minf(budget.x, 9.0), minf(budget.y, 1.65), minf(budget.z, 2.0))
	var ward_trial: bool = grove and run.body.sealed_x < INF \
		and player_at.distance_squared_to(Ironjaw.GROVE_WARD_HALL) < 495.0 * 495.0
	var visible: Rect2 = run.view_rect().grow(-8.0)
	var incoming = visible.grow(105.0)
	var visible_count = 0
	var visible_swarm = 0
	var local_swarm = 0
	var local_guards = 0
	var total_swarm = 0
	var opening: bool = run.stage_time() < 40.0
	var target = OPENING_TARGET if opening else TARGET
	if in_boss_room: target = BOSS_TARGET
	if major_arena and not first_stage: target = 34 + run.stage * 8
	if major_arena and short_body: target = mini(12 + progress * 2, 22)
	if major_arena and grove: target = mini(9 + progress * 2, 16)
	if major_arena and tyrant: target = mini(6 + progress, 10)
	if ward_trial: target = mini(12, target)
	if short_body and not broad_hall and not in_boss_room: target = mini(target, 31)
	if first_stage:
		target = 225 if broad_hall else 116
		if in_boss_room:
			target = 16 if run.campaign_armory else (34 if run.boss.get("ironjaw_role") == "king" else 24)
	target = mini(target, roundi(budget.x))
	if not first_stage:
		var gate_wave: Dictionary = run.stage_waves.get("arena", {})
		if not gate_wave.get("cleared", false) and int(gate_wave.get("alive", 0)) > 0:
			target = maxi(mini(target, GUARD_MIN_TARGET), target - 12)
	var swarm_multiplier := _swarm_multiplier(run)
	target = run.scaled_enemy_count(target * swarm_multiplier)
	for i in range(run.enemies.size() - 1, -1, -1):
		var enemy: Dictionary = run.enemies[i]
		if enemy.hp <= 0.0: continue
		var at: Vector2 = enemy.pos
		var swarm_member = enemy.has("swarm_source")
		if swarm_member:
			var arena_distance = run.arena_radius + 115.0 if first_stage else 600.0
			if player_at.distance_squared_to(at) > SWARM_RECYCLE_DISTANCE * SWARM_RECYCLE_DISTANCE \
					and not incoming.has_point(at):
				_retire(run, i)
				continue
			total_swarm += 1
			if in_boss_room and Vector2(run.arena_center).distance_squared_to(at) > arena_distance * arena_distance:
				enemy.swarm_arena_retreat = true
			elif not in_boss_room:
				enemy.erase("swarm_arena_retreat")
			if is_withdrawing(enemy): continue
			if incoming.has_point(at): local_swarm += 1
		elif incoming.has_point(at): local_guards += 1
		if visible.has_point(at):
			visible_count += 1
			if swarm_member: visible_swarm += 1
	if quiet: return
	if (first_stage or short_body) and in_boss_room and run.boss.emerging > 0.0: return
	if run.elapsed >= next_selection:
		_select_streams(run, in_boss_room, roundi(budget.z))
		next_selection = run.elapsed + .28
	if active_legs.is_empty(): return

	var open_slots: int
	if campaign_exploration:
		open_slots = mini(target - local_swarm - local_guards, target + 12 - total_swarm)
	else:
		var local_limit: int = run.scaled_enemy_count(MAX_OPENING_SWARM if opening else MAX_LOCAL)
		if major_arena and not first_stage: local_limit = target + 16
		if short_body: local_limit = target + 14
		if first_stage: local_limit = target + mini(20, pressure.x)
		# Reserve a small stream even while room guards fill the visible population target.
		var visible_slots = maxi(target - visible_count, mini(run.scaled_enemy_count(6), target) - visible_swarm)
		open_slots = mini(visible_slots, local_limit - local_swarm)
		open_slots = mini(open_slots, local_limit + 44 - total_swarm - local_guards)
	# The next room needs space for its scripted guards even when the swarm fills the map.
	var reserved_slots := 24 if run.campaign_armory else 0
	open_slots = mini(open_slots, run.enemy_capacity() - run.enemies.size() - reserved_slots)
	var rate := budget.y
	if first_stage and in_boss_room: rate = minf(rate, 2.8 if run.campaign_armory else 9.0)
	elif ward_trial: rate = minf(rate, 2.8)
	elif major_arena and tyrant: rate = minf(rate, 2.0)
	elif major_arena and short_body: rate = minf(rate, 3.0 + float(progress) * .4)
	elif major_arena: rate = minf(rate, 11.0 + run.stage * 2.0)
	elif short_body and not broad_hall: rate = minf(rate, 6.0)
	if first_stage and campaign_exploration and local_guards > 0: rate *= .72
	rate *= pacing.rate_scale * swarm_multiplier
	# Preserve fractional arrivals across frames. Only bank one if all entrances are blocked.
	var arrivals := dt * rate * float(run.crowd_density)
	var credit_limit := ceili(arrivals) + 1 if campaign_exploration else 12
	spawn_credit = clampf(spawn_credit + arrivals, 0.0, float(clampi(open_slots, 0, credit_limit)))
	var wanted = floori(spawn_credit)
	if wanted == 0: return
	for _attempt in wanted + active_legs.size() * 5:
		var leg: Dictionary = active_legs[next_stream % active_legs.size()]
		next_stream += 1
		var sites: Array = leg.sites
		var index: int = int(leg.cursor) % sites.size()
		leg.cursor += 1
		var at: Vector2 = sites[index]
		var distance: float = run.pos.distance_squared_to(at)
		if distance < 216.0 * 216.0 or not incoming.has_point(at) or at.x > run.body.sealed_x: continue
		if hatchery and run.cave.hatchery_refuge(at): continue
		if grove and run.cave.grove_refuge(at): continue
		if tyrant and run.cave.tyrant_refuge(at): continue
		var spawn_radius = run.arena_radius + 25.0 if first_stage or tyrant else 505.0
		if in_boss_room and Vector2(run.arena_center).distance_squared_to(at) > spawn_radius * spawn_radius: continue
		if not run.nearby(at, 5.0, body_radius(run.stage)).is_empty(): continue
		_spawn(run, leg, at, major_arena)
		spawn_credit -= 1.0
		wanted -= 1
		if wanted == 0: break
	if campaign_exploration and wanted > 0: spawn_credit = minf(spawn_credit, 1.0)

func _retire(run, index: int):
	var enemy: Dictionary = run.enemies[index]
	enemy.hp = 0.0
	enemy.dead = true
	run.enemies.remove_at(index)

func is_withdrawing(enemy: Dictionary) -> bool:
	return enemy.has("swarm_source") and (sheltering or _is_leaving_arena(enemy))

func _is_leaving_arena(enemy: Dictionary) -> bool:
	return inside_boss_room and enemy.get("swarm_arena_retreat", false)

func step_withdrawal(run, enemy: Dictionary, dt: float) -> void:
	var at: Vector2 = enemy.pos
	var away := at - Vector2(run.pos)
	var direction := Vector2.ZERO
	if _is_leaving_arena(enemy) or away.length_squared() < REFUGE_STANDOFF * REFUGE_STANDOFF:
		direction = away.normalized() if not away.is_zero_approx() else Vector2.from_angle(float(enemy.uid))
		var origin: Vector2 = enemy.get("swarm_origin", at)
		var to_origin := at.direction_to(origin)
		if direction.dot(to_origin) > .30: direction = direction.lerp(to_origin, .60).normalized()
		enemy.angle = direction.angle()
	run.move_actor(enemy, direction, enemy.speed, dt)
	enemy.knock = Vector2(enemy.knock).move_toward(Vector2.ZERO, dt * 580.0)

func _select_streams(run, in_boss_room: bool, stream_limit: int):
	var candidates: Array[Dictionary] = []
	var view: Rect2 = run.view_rect()
	var player_at: Vector2 = run.pos
	var first_stage: bool = run.first_ironjaw_stage()
	for leg in legs:
		if not view.grow(290.0).has_point(leg.center): continue
		var arena_reach: float = run.arena_radius + 90.0 if first_stage else ROOM_APPROACH
		if in_boss_room and Vector2(run.arena_center).distance_squared_to(leg.center) > arena_reach * arena_reach: continue
		if first_stage:
			var shortcut: int = leg.shortcut
			if shortcut >= 0 and not run.cave.open_shortcuts[shortcut]: continue
		if not in_boss_room and float(leg.center.x) > float(run.body.sealed_x): continue
		var distance = player_at.distance_to(leg.center)
		if distance > view.size.length() * .71: continue
		# Leave foreground space open while choosing approaches beyond it.
		var score = absf(distance - 490.0)
		if distance < 280.0: score += 330.0
		if not view.grow(38.0).has_point(leg.center): score += 260.0
		if (run.stage in [Ironjaw.HATCHERY_STAGE, Ironjaw.GROVE_STAGE] or run.is_tyrant_stage()) and not run.line_clear(player_at, leg.center): score += 285.0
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
	var radius = body_radius(run.stage)
	for offset in SITE_DEPTHS:
		if absf(offset) >= leg.half_length + 42.0: continue
		for lane in SITE_LANES:
			if absf(float(lane)) + radius + 12.0 > width: continue
			var at = center + along * offset + across * lane
			if at.length_squared() < SAFE_RADIUS * SAFE_RADIUS: continue
			if run.stage == Ironjaw.HATCHERY_STAGE and run.cave.hatchery_refuge(at): continue
			if not run.cave.clear_segment(at, center, radius): continue
			sites.append(at)
	leg.sites = sites
	leg.cursor = 0
	return not sites.is_empty()

func _spawn(run, leg: Dictionary, at: Vector2, major_arena: bool):
	var maturity := smoothstep(20.0, 160.0, exploration_time) if run.campaign_armory else 0.0
	var runner: bool = run.rng.randf() < .15 + maturity * .10
	var enemy: Dictionary = run.spawn_enemy("runner" if runner else "grunt", false, 0.0, true, at)
	var first_stage: bool = run.first_ironjaw_stage()
	enemy.radius = body_radius(run.stage)
	var health = 32.0 if first_stage else 19.0 + run.stage * 12.0
	if run.is_tyrant_stage(): health = 48.0
	if run.campaign_armory:
		health = Balance.SWARM_HEALTH[run.stage] * run.campaign_health_scale() * lerpf(1.0, 1.18, maturity)
	else:
		var ranks: Dictionary = run.campaign_loadout_ranks()
		var growth: float = Balance.campaign_health_growth(ranks)
		health *= growth
		if run.stage > Ironjaw.HATCHERY_STAGE: health *= growth
		if major_arena and not first_stage: health = minf(health, (88.0 + run.stage * 25.0) * lerpf(1.0, growth, .40))
		var progress = ranks.size() - gear_threshold(run.stage)
		health *= lerpf(.75, 1.0, clampf(float(progress) / (ORGAN_PRESSURE.size() - 1), 0.0, 1.0))
	var runner_scale = .84 if first_stage else .81
	enemy.max_hp = health * Balance.CAMPAIGN_ENEMY_DURABILITY * run.intensity_rules().health * (runner_scale if runner else 1.0) * run.rng.randf_range(.84, 1.16)
	enemy.hp = enemy.max_hp
	enemy.damage = 3.0 + run.stage * .8
	enemy.speed = (138.0 if runner else 85.0) * run.rng.randf_range(.83, 1.23)
	if first_stage:
		enemy.visual_extent = 49.0 if runner else 50.0
		enemy.damage = 2.6 if runner else 3.2
	elif run.stage == Ironjaw.HATCHERY_STAGE:
		enemy.damage = 1.15 if runner else 1.35
		enemy.speed *= .95
		enemy.visual_extent = 44.0
	elif run.stage == Ironjaw.GROVE_STAGE and run.campaign_armory:
		enemy.visual_extent = 44.0
	elif run.is_tyrant_stage():
		enemy.visual_extent = 46.0
	if run.campaign_armory:
		enemy.damage = Balance.SWARM_CONTACT_DAMAGE[run.stage] * (.85 if runner else 1.0) * lerpf(1.0, 1.14, maturity)
	enemy.damage *= run.intensity_rules().damage
	enemy.angle = at.angle_to_point(run.pos)
	enemy.swarm_push = Vector2.ZERO
	var across = Vector2(leg.axis).orthogonal()
	var lane = (at - Vector2(leg.center)).dot(across)
	enemy.swarm_entry = Vector2(leg.center) + across * lane * .62
	enemy.swarm_origin = at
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
