extends RefCounted
## Optional, bounded encounters; never join mission objective or boss wave groups.
const TYPES = ["charger", "broodmother", "wormhole", "spitter", "treasure"]
const WARNING_TIME = 1.6
const CHARGE_WINDUP = 0.85
const CHARGE_RELEASE_DELAY = 0.10
const CHARGE_DURATION = 0.55
const CHARGE_SPEED = 640.0
const SPAWN_CLEARANCE = 220.0
const SPECIAL_RADII = {"charger": 22.0, "broodmother": 32.0, "wormhole": 38.0, "spitter": 20.0, "treasure": 24.0, "hatchling": 12.0}
const BIRTH_INTERVAL = {"broodmother": 4.2, "wormhole": 1.7}
const BROOD_LIMIT = 4
const SPIT_WINDUP = 0.7
const TREASURE_LIFETIME = 14.0
const MAX_SPECIALS = 12
const ENEMY_BUDGET = 120
const WORLD_BUDGET = 320
const MOBILE_KINDS = ["AISwarmingUnit", "AIFollowingUnit", "AIPatrolUnit"]
const LATE_ROTATION = ["spitter", "charger", "broodmother", "wormhole"]
const LATE_HEAT = .55
const LATE_INTERVAL = 22.0
var session: WeakRef
var rng = RandomNumberGenerator.new()
# Introduce the new threats first, then shuffle subsequent rotations.
var bag: Array = ["treasure", "charger", "spitter", "wormhole", "broodmother"]
var previous = ""
var next_in = 18.0
var phase = "quiet"
var event_type = ""
var warning_left = 0.0
var warning_waiting = false
var event_left = 0.0
var markers: Array[Vector2] = []
var births: Array = []
var notice = ""
var notice_left = 0.0
var completed = 0
var enabled = true
var late_index = 0
var late_ready_at = 0.0

func _init(run):
	session = weakref(run)
	rng.seed = 20261015

func current(): return session.get_ref()

func live_specials() -> Array:
	return current().combat.enemies.filter(func(e): return e.get("group", "") == "surprise" and e.hp > 0 and not e.get("despawn", false))

func mobile_count() -> int:
	var count = 0
	for e in current().combat.enemies:
		if e.hp > 0 and not e.get("despawn", false) and e.role != "friendly" and e.kind in MOBILE_KINDS: count += 1
	return count

func has_room(count: int = 1) -> bool:
	# Map rocks, containers and station parts are not additional chasing threats.
	return current().combat.enemies.size() + count <= WORLD_BUDGET and mobile_count() + count <= ENEMY_BUDGET and live_specials().size() + count <= MAX_SPECIALS

func late_kind() -> String:
	var run = current()
	if not enabled or phase == "warning" or run.heat < LATE_HEAT or run.elapsed < late_ready_at or not run.opening_specials_ready() or run.player.parts[0].hp <= run.player.parts[0].max_hp * .35:
		return ""
	var kind: String = LATE_ROTATION[late_index]
	if kind == "wormhole" and live_specials().any(func(e): return e.encounter_type == "wormhole"):
		kind = LATE_ROTATION[(late_index + 1) % LATE_ROTATION.size()]
	return kind

func spawn_late(kind: String, slot: String, at: Vector2) -> bool:
	var e = spawn_special(kind, at)
	if e.is_empty(): return false
	e.encounter_id = -1
	e.ambient_slot = slot
	late_index = (LATE_ROTATION.find(kind) + 1) % LATE_ROTATION.size()
	late_ready_at = current().elapsed + LATE_INTERVAL
	return true

func safe_to_start() -> bool:
	var run = current()
	if run.finished or run.player.parts[0].hp <= run.player.parts[0].max_hp * 0.35 or run.director.boss_pause > 0: return false
	var nearby = 0
	for e in run.combat.enemies:
		if e.hp <= 0 or e.get("despawn", false) or e.role == "friendly": continue
		var distance = Vector2(e.position).distance_to(run.player.head)
		if e.kind == "AIBossUnit" and (e.active or distance < 1500): return false
		if distance < 900 and e.kind in MOBILE_KINDS: nearby += 1
	return nearby < 24 and has_room()

func draw_type() -> String:
	if bag.is_empty():
		bag = TYPES.duplicate()
		for i in range(bag.size() - 1, 0, -1):
			var j = rng.randi_range(0, i)
			var old = bag[i]; bag[i] = bag[j]; bag[j] = old
		if bag.back() == previous:
			var old = bag[0]; bag[0] = bag[-1]; bag[-1] = old
	previous = str(bag.pop_back())
	return previous

func title(kind: String) -> String:
	var db = current().db
	return {
		"charger": db.ui("LANCER", "冲锋虫"),
		"broodmother": db.ui("BROOD ERUPTION", "裂殖母虫"),
		"wormhole": db.ui("WORMHOLE", "虫洞"),
		"spitter": db.ui("VENOM SPITTER", "毒涎虫"),
		"treasure": db.ui("TREASURE HUNT", "限时补给"),
	}.get(kind, "")

func start_warning(kind: String = ""):
	event_type = draw_type() if kind.is_empty() else kind
	warning_waiting = false
	if event_type == "wormhole" and live_specials().any(func(e): return e.encounter_type == "wormhole"):
		next_in = 5.0
		return
	place_markers()
	if markers.size() != (2 if event_type == "charger" else 1):
		markers.clear(); phase = "quiet"; next_in = 5.0; warning_left = 0
		return
	phase = "warning"
	warning_left = WARNING_TIME
	notice_left = 0

func player_clear_of(at: Vector2) -> bool:
	for part in current().player.parts:
		if part.hp > 0 and Vector2(part.position).distance_to(at) < SPAWN_CLEARANCE: return false
	return true

func reachable_entry(center: Vector2, radius: float, angle: float, distances: Array, occupied: Array) -> Vector2:
	var terrain = current().combat.terrain
	for distance in distances:
		for offset in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
			var at = center + Vector2.from_angle(angle + offset * TAU / 12.0) * float(distance)
			if not player_clear_of(at) or occupied.any(func(other): return at.distance_squared_to(other) < pow(radius * 2.0 + 24.0, 2)): continue
			if terrain.clear_segment(center, at, radius): return at
	return Vector2.INF

func place_markers():
	markers.clear()
	var angle = rng.randf() * TAU
	var head: Vector2 = current().player.head
	var terrain = current().combat.terrain
	var radius: float = SPECIAL_RADII[event_type] + 1.0
	for slot in range(2 if event_type == "charger" else 1):
		if current().combat.cave_enabled():
			var approach = reachable_entry(head, radius, angle + slot * PI * .85, [520.0 + slot * 40.0, 380.0, 270.0], markers)
			if approach.is_finite():
				markers.append(approach)
				continue
		for attempt in range(12):
			var direction = Vector2.from_angle(angle + slot * PI * .85 + attempt * TAU / 12.0)
			var at = head + direction * (520 + slot * 40)
			if terrain != null:
				at = terrain.safe_position(at, radius)
				if terrain.blocked(at, radius): continue
			# Terrain can move a requested point into the player's chamber. Validate
			# the final position BEFORE promising that this is where an enemy arrives.
			if not player_clear_of(at) or head.distance_to(at) > 1400: continue
			if markers.any(func(other): return Vector2(other).distance_to(at) < radius * 2 + 24): continue
			markers.append(at)
			break

func cancel_warning():
	phase = "quiet"; markers.clear(); next_in = 5.0
	warning_left = 0; warning_waiting = false
	notice = current().db.ui("CANCELLED", "已取消")
	notice_left = 2.5

func step(dt: float):
	var run = current()
	if not enabled or run == null or run.finished or run.player.parts[0].hp <= 0: return
	notice_left = maxf(0, notice_left - dt)
	# Births are dispatched outside Combat's death iteration, never recursively.
	for birth in births:
		emit_hatchlings(Vector2(birth), 45.0, 4, {})
	births.clear()
	var specials = live_specials()
	for e in specials:
		var expired_rotation = e.has("ambient_slot") and e.encounter_type != "wormhole" and e.age >= 28.0
		if expired_rotation or Vector2(e.position).distance_squared_to(run.player.head) > 1900.0 * 1900.0 or (e.encounter_type == "treasure" and e.age >= TREASURE_LIFETIME):
			e.despawn = true
		elif BIRTH_INTERVAL.has(e.encounter_type) and e.birth_left <= 0.0 and e.stun <= 0 and e.warp <= 0:
			var children = specials.filter(func(child): return child.get("brood_owner", 0) == e.uid and not child.get("despawn", false)).size()
			var count = mini(BROOD_LIMIT - children, 2 if e.encounter_type == "broodmother" else 1)
			if count > 0:
				var spawned = emit_hatchlings(e.position, e.radius + 20.0, count, e)
				e.birth_left = BIRTH_INTERVAL[e.encounter_type] if spawned > 0 else .35
	if phase == "active":
		event_left = maxf(0, event_left - dt)
		var ongoing = false
		for e in live_specials():
			if e.encounter_id != completed or e.get("persistent_brood", false): continue
			if event_left > 0: ongoing = true
			elif e.encounter_type != "wormhole": e.despawn = true
		if not ongoing:
			phase = "quiet"
			next_in = rng.randf_range(12, 19)
			completed += 1
		return
	if phase == "warning":
		if not safe_to_start() or not has_room(markers.size()):
			cancel_warning()
			return
		warning_left = maxf(0, warning_left - dt)
		if warning_left > 0: return
		# Published markers stay locked. Keep the safety distance without silently
		# rerolling the entire encounter when the player approaches one of them.
		warning_waiting = markers.any(func(at): return not player_clear_of(at))
		if warning_waiting: return
		for at in markers:
			if run.combat.terrain != null and run.combat.terrain.blocked(at, SPECIAL_RADII[event_type]):
				cancel_warning()
				return
		for at in markers: spawn_special(event_type, at)
		markers.clear()
		phase = "active"; event_left = 24.0
		return
	next_in = maxf(0, next_in - dt)
	if next_in <= 0 and run.opening_specials_ready():
		if safe_to_start(): start_warning()
		else: next_in = 4.0

func emit_hatchlings(at: Vector2, distance: float, count: int, source: Dictionary) -> int:
	var run = current()
	var terrain = run.combat.terrain
	var angle = at.direction_to(run.player.head).angle()
	var spawned = 0
	for i in 8:
		if spawned >= count or not has_room(): break
		var point = at + Vector2.from_angle(angle + i * TAU / 8.0) * distance
		if terrain != null and not terrain.clear_segment(at, point, SPECIAL_RADII.hatchling): continue
		var overlapping = false
		for j in run.player.parts.size():
			var part: Dictionary = run.player.parts[j]
			if part.hp > 0 and point.distance_to(part.position) < SPECIAL_RADII.hatchling + run.player.collision_radius(j) + 12.0:
				overlapping = true
				break
		if overlapping: continue
		var child = spawn_special("hatchling", point)
		if child.is_empty(): continue
		child.brood_owner = source.get("uid", 0)
		child.encounter_id = source.get("encounter_id", completed)
		child.persistent_brood = source.get("encounter_type", "") == "wormhole"
		spawned += 1
	return spawned

func spawn_special(kind: String, at: Vector2) -> Dictionary:
	var run = current()
	if not has_room(): return {}
	var radius: float = SPECIAL_RADII[kind]
	var terrain = run.combat.terrain
	if terrain != null and terrain.blocked(at, radius):
		at = terrain.safe_position(at, radius)
		if terrain.blocked(at, radius): return {}
	var prefab: String = run.db.pool["250"]
	var e: Dictionary = run.combat.spawn_actor(prefab, run.db.entities[prefab][0], at, "", false, true, radius)
	# The source template is a kamikaze. Instance copies deliberately remove its
	# suicide trigger, inherited weapons and global configuration dependencies.
	e.unit = e.unit.duplicate(true)
	e.unit.scrapsCount = 2 if kind == "hatchling" else 5
	e.components = []
	e.guns = []
	e.group = "surprise"
	e.encounter_id = completed
	e.encounter_type = kind
	e.brood_species = {"charger": "mantis", "broodmother": "sac", "wormhole": "sac", "spitter": "moth", "treasure": "beetle", "hatchling": "grub"}[kind]
	e.hp = float({"charger": 110, "broodmother": 165, "wormhole": 150, "spitter": 72, "treasure": 95, "hatchling": 18}[kind]) * run.combat.health_modifier * (1 + minf(run.heat, 1) * 0.6)
	e.max_hp = e.hp
	e.ground_radius = radius
	if kind == "wormhole":
		e.kind = "SpawnerStation"
		e.unit.packsDropCount = 0
		e.mission_controlled = true
	run.combat.move_actor(e,e.position)
	e.angle = at.direction_to(run.player.head).angle()
	e.encounter_phase = "approach"
	e.phase_left = 0.0
	e.charge_direction = Vector2.ZERO
	e.contact_left = 0.6
	e.shot_left = 2.0
	e.birth_left = 2.0 if kind == "broodmother" else 1.0
	e.warp = 0.35
	e.charge_hit = false
	return e

func move_actor(e: Dictionary, dt: float) -> bool:
	if not e.has("encounter_type"): return false
	var run = current()
	var battle = run.combat
	var player = run.player
	var start: Vector2 = e.position
	if e.encounter_type == "wormhole":
		e.birth_left = maxf(0.0, float(e.birth_left) - dt)
		return true
	var distance = start.distance_to(player.head)
	var movement = battle.insect_control_system.movement_factor(e, dt)
	e.contact_left = maxf(0, float(e.contact_left) - dt)
	match str(e.encounter_type):
		"charger":
			match str(e.encounter_phase):
				"approach":
					var toward: Vector2 = battle.ground_direction(e, player.head)
					if not toward.is_zero_approx(): e.angle = toward.angle()
					if not toward.is_zero_approx() and distance <= 390 and (battle.terrain==null or battle.terrain.clear_segment(start,player.head,e.radius)):
						e.encounter_phase = "windup"; e.phase_left = CHARGE_WINDUP
						e.charge_direction = start.direction_to(player.head); e.charge_hit = false
					else: e.position += battle.ground_step(e, toward, 115 * movement * dt)
				"windup":
					e.phase_left -= dt
					# Clear the warning while the lancer is still planted.
					if e.phase_left <= 0: e.encounter_phase = "release"; e.phase_left = CHARGE_RELEASE_DELAY
				"release":
					e.phase_left -= dt
					if e.phase_left <= 0: e.encounter_phase = "dash"; e.phase_left = CHARGE_DURATION
				"dash":
					var travel = minf(dt, maxf(0, e.phase_left))
					battle.move_actor(e,Vector2(e.position)+Vector2(e.charge_direction)*CHARGE_SPEED*movement*travel)
					if not e.charge_hit:
						for i in range(player.parts.size()):
							var part: Dictionary = player.parts[i]
							if part.hp <= 0 or part.get("cloaked", false): continue
							var closest = Geometry2D.get_closest_point_to_segment(part.position, start, e.position)
							if closest.distance_to(part.position) < e.radius + player.collision_radius(i):
								battle.hurt_player(i, 22 * e.damage_modifier, 16 * e.damage_modifier)
								e.charge_hit = true
								break
					e.phase_left -= dt
					if e.phase_left <= 0: e.encounter_phase = "recover"; e.phase_left = 1.4
				"recover":
					e.phase_left -= dt
					if e.phase_left <= 0: e.encounter_phase = "approach"
		"treasure":
			var direction = Vector2.ZERO
			if battle.enemy_sight(e, player.head):
				var threat: Vector2 = player.head
				if distance >= 720.0: threat = start + start.direction_to(threat).orthogonal() * 120.0
				direction = battle.retreat_direction(e, threat)
			else:
				var toward: Vector2 = battle.ground_direction(e, player.head)
				if not toward.is_zero_approx(): direction = battle.retreat_direction(e, start + toward * 120.0)
			e.position += direction * 105 * movement * dt
			if not direction.is_zero_approx(): e.angle = direction.angle()
		"broodmother":
			var visible: bool = distance < 650 and battle.enemy_sight(e, player.head)
			if distance > 230 or not visible:
				var toward: Vector2 = battle.ground_direction(e, player.head)
				if not toward.is_zero_approx(): e.angle = toward.angle()
				e.position += battle.ground_step(e, toward, 65 * movement * dt)
			e.birth_left = maxf(0.0, float(e.get("birth_left", 2.0)) - dt)
			e.shot_left -= dt
			if e.shot_left <= 0 and visible:
				e.shot_left = 2.2
				fire_fan(e, start.direction_to(player.head), [-.2, 0.0, .2], .65)
		"spitter":
			step_spitter(e, player.head, distance, movement, dt)
		"hatchling":
			var toward: Vector2 = battle.ground_direction(e, player.head)
			if not toward.is_zero_approx(): e.angle = toward.angle()
			var desired: Vector2 = start + battle.ground_step(e, toward, 150.0 * movement * dt)
			battle.move_actor(e, desired)
			battle.check_ground_progress(e, start, desired, dt)
			if e.contact_left <= 0:
				for i in range(player.parts.size()):
					if player.parts[i].hp > 0 and not player.parts[i].get("cloaked", false) and Vector2(e.position).distance_to(player.parts[i].position) < e.radius + player.collision_radius(i):
						battle.hurt_player(i, 6 * e.damage_modifier, 4 * e.damage_modifier)
						e.contact_left = 1.0
						break
			return true
	var intended: Vector2 = e.position
	battle.spatial_moved(e)
	if e.encounter_type != "charger" or e.encounter_phase == "approach":
		battle.check_ground_progress(e, start, intended, dt)
	return true

func step_spitter(e: Dictionary, target: Vector2, distance: float, movement: float, dt: float):
	var battle = current().combat
	var at: Vector2 = e.position
	var visible: bool = distance < 510.0 and battle.enemy_sight(e, target)
	if e.encounter_phase == "windup":
		e.phase_left -= dt
		if e.phase_left <= 0.0:
			if visible: fire_fan(e, e.charge_direction, [-.29, -.145, 0.0, .145, .29], .85)
			e.encounter_phase = "approach"
			e.shot_left = 2.3
		return
	e.shot_left -= dt
	if visible and e.shot_left <= 0.0:
		e.charge_direction = at.direction_to(target)
		e.angle = e.charge_direction.angle()
		e.encounter_phase = "windup"
		e.phase_left = SPIT_WINDUP
		return
	if not visible or distance > 360.0:
		var toward: Vector2 = battle.ground_direction(e, target)
		e.position += battle.ground_step(e, toward, 120.0 * movement * dt)
		if not toward.is_zero_approx(): e.angle = toward.angle()
	else:
		e.angle = at.direction_to(target).angle()
		var evade: Vector2 = battle.retreat_direction(e, target) if distance < 210.0 else Vector2.from_angle(e.angle).orthogonal() * (1.0 if int(e.uid) % 2 == 0 else -1.0)
		if battle.terrain != null and not battle.terrain.clear_segment(at, at + evade * 32.0, e.radius):
			evade = battle.retreat_direction(e, target)
		e.position += evade * 78.0 * movement * dt

func fire_fan(e: Dictionary, aim: Vector2, spread: Array, damage: float):
	var run = current()
	var core: Dictionary = run.db.named("Core_Gun_Toxin" if e.encounter_type == "spitter" else "Core_Gun_Gatling")
	for angle in spread:
		run.combat.fire(core, e.position, aim.rotated(angle), false, {}, e.damage_modifier * damage - 1, true, 0, 1.0, "enemy:" + str(e.uid))

func on_death(e: Dictionary):
	if not e.has("encounter_type") or e.get("encounter_resolved", false) or e.get("despawn", false): return
	e.encounter_resolved = true
	var run = current()
	if run.finished or run.player.parts[0].hp <= 0: return
	if e.encounter_type == "broodmother": births.append(Vector2(e.position))
	if e.encounter_type == "treasure" and e.age < TREASURE_LIFETIME and e.get("last_friendly", false):
		run.combat.loot.append({"position": e.position, "value": 0, "pack": true, "rarity": 2})
		run.combat.spawn_scraps(e.position, 35)
		notice = run.db.ui("SUPPLY DROPPED", "补给掉落")
		notice_left = 3.5
		run.combat.audio_events.append({"type": 50, "position": e.position, "pitch": 1.35})
