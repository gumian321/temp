extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const WaterFlagella := preload("res://scripts/rogue/rogue_water_rope.gd")
const LENGTH = [190.0, 226.0, 268.0, 320.0]
const IDLE_LENGTH = [91.0, 112.0, 139.0, 168.0]
const WIDTH = [7.0, 9.0, 13.0, 18.0]
const DAMAGE = [50.0, 70.0, 96.0, 126.0]
const LINKS = 12
const WINDUP = .105
const FIRST_END = .293
const REVERSE_START = .30
const REVERSE_END = .486
const INK = Color("87eaff")
const WATER_STEP := 1.0 / 120.0
const WATER_HIT_START := .22


static func begin(run, rank: int, dash: bool) -> bool:
	if not dash and run.flagellum.has("attack"): return false
	var origin: Vector2 = run.cast_origin("gel_lash")
	var aim: Vector2 = run.dash_axis if dash else Vector2.ZERO
	var reach: float = LENGTH[rank - 1] * (1.20 if dash else 1.0)
	var target: Dictionary = {}
	if not dash or run.combat_overhaul:
		target = run.attack_target("gel_lash", origin, reach * .92, {}, false, Vector2.ZERO, true)
		if target.is_empty(): target = run.attack_nest_target("gel_lash", origin, reach * .92)
		if target.is_empty(): return false
		aim = run._shot_direction(origin, target.pos)
	var rig: Dictionary = _rig(run, origin, rank)
	var side: float = -float(rig.side)
	rig.side = side
	rig.attack = {"rank": rank, "aim": aim.angle(), "target": target, "side": side,
		"reach": reach, "drive": dash, "age": 0.0, "wind_from": rig.angles.duplicate(), "water_cast": run.convoy_attacks,
		"damage": DAMAGE[rank - 1] * run.organ_damage_scale("gel_lash", rank) * (1.25 if dash else 1.0),
		"hits": [{}, {}], "snapped": [false, false]}
	return true

static func update(run, dt: float):
	var rank: int = run.pattern_rank("gel_lash")
	if rank <= 0:
		run.flagellum.clear()
		return
	var origin: Vector2 = run.cast_origin("gel_lash")
	var rig: Dictionary = _rig(run, origin, rank)
	var attack: Dictionary = rig.get("attack", {})
	rig.rank = rank
	rig.origin = origin
	if attack.get("water_cast", false) or (run.convoy_attacks and attack.is_empty()):
		_update_water_flagella(run, rig, attack, dt)
		return
	rig.erase("water_flagella")
	rig.erase("water_poses")
	var velocity: Vector2 = run.body.velocity
	var dragging = smoothstep(12.0, 230.0, velocity.length())
	var trailing = -velocity.normalized() if dragging > 0.0 else -Vector2(run.facing)
	var trail := lerp_angle((-Vector2(run.facing)).angle(), trailing.angle(), dragging)
	var resting_angle := trail + float(rig.side) * .62
	var swing = not attack.is_empty()
	var age = 0.0
	var finish = .0
	var extension = 0.0
	if swing:
		attack.age += dt
		age = attack.age
		finish = .73 if attack.rank == 4 else .56
		var target: Dictionary = attack.target
		if age <= WINDUP and not target.is_empty() and target.hp > 0.0:
			var aim = origin.direction_to(target.pos)
			if not aim.is_zero_approx(): attack.aim = lerp_angle(attack.aim, aim.angle(), minf(1.0, dt * 20.0))
		extension = smoothstep(.040, .180, age) * (1.0 - smoothstep(finish - .21, finish, age))
	rig.width = WIDTH[rank - 1] * (1.0 + .19 * extension)
	rig.extend = extension
	var angles: PackedFloat32Array = rig.angles
	var length = lerpf(IDLE_LENGTH[rank - 1], float(attack.get("reach", LENGTH[rank - 1])), extension) / LINKS
	var last: PackedVector2Array = rig.path
	var path = PackedVector2Array([origin])
	for i in LINKS:
		var t = float(i) / float(LINKS - 1)
		var rest = resting_angle + sin(run.elapsed * 5.1 - t * 5.3) * lerpf(.20, .09, dragging) + float(rig.side) * t * .34
		var angle = rest
		if swing:
			var swing_age = age - .052 * t
			var turn = _swing_angle(swing_age, attack.rank == 4) * float(attack.side)
			angle = float(attack.aim) + turn
			angle = lerp_angle(attack.wind_from[i], angle, smoothstep(0.0, WINDUP, age))
			angle = lerp_angle(angle, rest, smoothstep(finish - .16, finish, age))
		var rate = lerpf(56.0, 36.0, t) if swing else lerpf(18.0, 6.5, t)
		angles[i] = lerp_angle(angles[i], angle, 1.0 - exp(-dt * rate))
		if path.size() != i + 1: continue
		var next = path[-1] + Vector2.from_angle(angles[i]) * length
		var point: Vector2 = run.clip_to_cave(path[-1], next)
		if point.distance_squared_to(path[-1]) > 1.0: path.append(point)
		if not point.is_equal_approx(next): break
	rig.angles = angles
	rig.path = path
	if not swing: return
	if age >= WINDUP and age - dt <= FIRST_END:
		_sweep(run, rig, attack, path, last, 0)
	elif attack.rank == 4 and age >= REVERSE_START and age - dt <= REVERSE_END:
		_sweep(run, rig, attack, path, last, 1)
	if age >= finish: rig.erase("attack")

static func _update_water_flagella(run, rig: Dictionary, attack: Dictionary, dt: float) -> void:
	var ahead: Vector2 = run.facing
	if run.casting_part.get("id", "") == "gel_lash":
		ahead = run.body.segment_pose(run.casting_part.segment).direction
	var mount := Transform2D(ahead.angle(), rig.origin)
	var feelers: WaterFlagella = rig.get("water_flagella")
	if feelers == null:
		feelers = WaterFlagella.new(mount)
		rig.water_flagella = feelers
	var active := not attack.is_empty()
	if active and not attack.has("water_strikes"):
		_start_water_strikes(attack, mount)

	var poses: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var previous: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var last_poses: Array = rig.get("water_poses", [])
	if active and last_poses.size() == 2:
		for side in 2:
			previous[side] = _ground_path(last_poses[side])
	var start := feelers.mount
	var steps := maxi(1, ceili(dt / WATER_STEP - .00001))
	var delta := dt / steps
	var rest: float = IDLE_LENGTH[int(rig.rank) - 1]
	var reverse: bool = active and attack.rank == 4
	var return_at := WaterFlagella.return_start(reverse)
	var finish := return_at + WaterFlagella.RETURN_TIME + WaterFlagella.SIDE_DELAY
	var grade: int = run.lv("gel_lash")
	var lift := lerpf(17.0, 34.0, (grade - 1.0) / 9.0)
	for i in steps:
		var frame := start.interpolate_with(mount, float(i + 1) / steps)
		var clock: float = run.elapsed - dt + (i + 1) * delta
		if active:
			attack.age += delta
			_aim_water_strikes(attack, frame, delta)
		feelers.step(frame, rest, clock, delta, attack, lift)
		if not active and i < steps - 1: continue
		for side in 2:
			poses[side] = feelers.pose(run, side)
			if not active: continue
			var path := _ground_path(poses[side])
			var phase: float = attack.age - attack.water_strikes[side].delay
			if phase >= WATER_HIT_START and phase <= return_at + .144:
				var stroke := int(reverse and phase >= WaterFlagella.REVERSE_START + .04)
				rig.width = WIDTH[int(rig.rank) - 1] * (1.0 + .19 * feelers.extensions[side])
				_sweep(run, rig, attack, path, previous[side], stroke, poses[side], side)
			previous[side] = path

	rig.water_poses = poses
	var lead: int = attack.get("water_lead", 0)
	rig.path = _ground_path(poses[lead] if poses[lead].size() >= 2 else poses[1 - lead])
	rig.extend = feelers.extensions[lead]
	rig.width = WIDTH[int(rig.rank) - 1] * (1.0 + .19 * float(rig.extend))
	var angles: PackedFloat32Array = rig.angles
	var path: PackedVector2Array = rig.path
	for i in range(mini(LINKS, path.size() - 1)):
		angles[i] = (path[i + 1] - path[i]).angle()
	rig.angles = angles
	if active and attack.age >= finish: rig.erase("attack")


static func _start_water_strikes(attack: Dictionary, mount: Transform2D) -> void:
	var local := mount.basis_xform_inv(Vector2.from_angle(attack.aim))
	var lead := int(local.y > 0.0) if absf(local.y) > .03 else int(attack.side > 0.0)
	attack.water_lead = lead
	var strikes: Array[Dictionary] = []
	for side in 2:
		var turn := local.angle_to(WaterFlagella.rest_axis(side))
		strikes.append({"aim": attack.aim, "delay": 0.0 if side == lead else WaterFlagella.SIDE_DELAY,
			"sign": 1.0 if turn >= 0.0 else -1.0, "hits": [{}, {}], "snapped": [false, false]})
	attack.water_strikes = strikes


static func _aim_water_strikes(attack: Dictionary, mount: Transform2D, dt: float) -> void:
	var target: Dictionary = attack.target
	if target.is_empty() or target.hp <= 0.0: return
	for side in 2:
		var strike: Dictionary = attack.water_strikes[side]
		var socket := mount * WaterFlagella.root_offset(side)
		var toward := socket.direction_to(target.pos)
		if not toward.is_zero_approx():
			strike.aim = lerp_angle(strike.aim, toward.angle(), 1.0 - exp(-14.0 * dt))


static func _ground_path(pose: PackedVector3Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for node in pose:
		path.append(Vector2(node.x, node.z))
	return path


static func _rig(run, origin: Vector2, rank: int) -> Dictionary:
	var rig: Dictionary = run.flagellum
	if not rig.is_empty() and origin.distance_squared_to(rig.origin) <= 190.0 * 190.0: return rig
	var angles = PackedFloat32Array()
	angles.resize(LINKS)
	angles.fill((-Vector2(run.facing)).angle() - .54)
	run.flagellum = {"origin": origin, "rank": rank, "side": -1.0, "angles": angles,
		"path": PackedVector2Array([origin]), "width": WIDTH[rank - 1], "extend": 0.0}
	return run.flagellum

static func _swing_angle(age: float, reverse: bool) -> float:
	if reverse and age >= REVERSE_START:
		return lerpf(1.24, -1.15, smoothstep(REVERSE_START, REVERSE_END - .046, age))
	return lerpf(-1.19, 1.24, smoothstep(WINDUP, FIRST_END - .048, age))

static func _sweep(run, rig: Dictionary, attack: Dictionary, path: PackedVector2Array,
		previous: PackedVector2Array, stroke: int, water_pose := PackedVector3Array(), side := -1):
	if path.size() < 2: return
	var linked: bool = run.links.get("gel_lash", "") == "lash_glob"
	var water_cast := side >= 0
	var strike: Dictionary = attack.water_strikes[side] if water_cast else attack
	var already_hit: Dictionary = strike.hits[stroke]
	var share := .50 if water_cast else 1.0
	var struck_at = Vector2.INF
	var origin: Vector2 = path[0]
	var push: float = (120.0 + attack.rank * 25.0) * (1.30 if attack.drive else 1.0) * share
	for target in run.nearby(origin, float(attack.reach) + float(rig.width), 66.0) + run.nests:
		if target.hp <= 0.0 or already_hit.has(target.uid): continue
		var contact = _contact(path, previous, target.pos, float(target.radius) + float(rig.width) * .75)
		if not contact.is_finite() or not run.line_clear(contact, target.pos): continue
		already_hit[target.uid] = true
		var distance = clampf(origin.distance_to(contact) / float(attack.reach), 0.0, 1.0)
		var damage: float = attack.damage * lerpf(.70, 1.48, distance) * (1.0 if stroke == 0 else .83) * share
		var dealt: float
		if target.kind == "nest":
			dealt = run.damage_nest(target, damage)
			if dealt <= 0.0: continue
		else:
			dealt = run.deal(target, damage, "neutral", false, "gel_lash", run.mine_hit_origin(origin))
			if dealt > 0.0:
				target.gel_slow_until = maxf(float(target.get("gel_slow_until", 0.0)), run.elapsed + .62 + attack.rank * .18)
				if linked: target.gel_until = run.elapsed + 2.0
				if target.kind in ["grunt", "runner", "shooter"]:
					var outward = origin.direction_to(target.pos)
					target.knock += outward.rotated(float(attack.side) * (.46 if stroke == 0 else -.46)) * push
		run._impact_on(target, contact, origin.angle_to_point(contact), dealt, INK, 1.08 + attack.rank * .12, "gel_lash", "gel_lash")
		if dealt > 0.0: struck_at = contact
	var snap: bool = struck_at.is_finite() or (not water_cast and attack.age >= (.206 if stroke == 0 else .397))
	if not strike.snapped[stroke] and snap:
		strike.snapped[stroke] = true
		var at: Vector2 = struck_at if struck_at.is_finite() else path[-1]
		if not water_cast: run.flagellum_snap_at = at
		run.emit_fx("flagellum_snap", origin, path[-1], 20.0 + attack.rank * 8.0, INK, .22 + attack.rank * .026, "gel_lash")
		run.effects.back().merge({"path": path, "rank": attack.rank, "recoil": stroke > 0, "drive": attack.drive})
		if water_cast:
			run.effects.back().merge({"water_contact": at, "water_pose": water_pose, "water_grade": run.lv("gel_lash"), "water_side": side})


static func _contact(path: PackedVector2Array, previous: PackedVector2Array, at: Vector2, radius: float) -> Vector2:
	var radius_squared = radius * radius
	for i in range(path.size() - 1, 0, -1):
		var point = Geometry2D.get_closest_point_to_segment(at, path[i - 1], path[i])
		if point.distance_squared_to(at) <= radius_squared: return point
		if i >= previous.size(): continue
		point = Geometry2D.get_closest_point_to_segment(at, previous[i], path[i])
		if point.distance_squared_to(at) <= radius_squared: return point
	return Vector2.INF
