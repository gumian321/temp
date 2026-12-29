extends RefCounted
## 指针招式的弹道。命中用前后两帧间的扫掠线段，折返和追击保留施放时的数值。
var shots: Array[Dictionary] = []

static func limit_point(run, start: Vector2, end: Vector2, margin := 3.0) -> Vector2:
	if run.cave != null and start.distance_squared_to(end) > 0.001:
		var hit: Dictionary = run.cave.wall_hit(start, end, margin)
		if not hit.is_empty():
			return Vector2(hit.position).move_toward(start, 2.0)
	return end

static func targetable(run, e: Dictionary) -> bool:
	return not e.is_empty() and e.hp > 0.0 and not e.get("away", false) and run.elapsed >= float(e.get("ready_at", -1.0))

static func nearest(run, point: Vector2, reach: float, ignored := {}) -> Dictionary:
	var closest := {}
	var best := reach * reach
	for e: Dictionary in run.enemy_mgr.enemies:
		var dist := point.distance_squared_to(e.pos)
		if dist > best or ignored.has(e.uid) or not targetable(run, e):
			continue
		if run.cave != null and not run.cave.wall_hit(point, e.pos, 1.0).is_empty():
			continue
		best = dist
		closest = e
	return closest

static func clear_line(run, start: Vector2, end: Vector2, thickness: float):
	var axis := end - start
	var length2 := maxf(0.001, axis.length_squared())
	var bullets: Array = run.enemy_mgr.enemy_bullets
	for i in range(bullets.size() - 1, -1, -1):
		var rel := Vector2(bullets[i].pos) - start
		if rel.distance_squared_to(axis * clampf(rel.dot(axis) / length2, 0.0, 1.0)) <= thickness * thickness:
			bullets.remove_at(i)

static func acid(run, pos: Vector2, radius: float, power: float, duration: float, evo: bool):
	run.weapons.pools.append({"pos":pos, "radius":radius, "damage":power, "life":duration,
		"max_life":duration, "tick":0.0, "color":Color("#c2ee65"), "slow":0.32,
		"spread_on_kill":false, "chain_pools":evo, "zone":"active"})

func launch(cast: Dictionary, kind: String, art: String, start: Vector2, direction: Vector2,
		speed: float, radius: float, distance: float, power := 1.0) -> Dictionary:
	var p := {"kind":kind, "art":art + ("_e" if cast.evo else ""), "evolved":cast.evo, "master":cast.master,
		"pos":start, "origin":start, "vel":direction * speed, "radius":radius, "damage":cast.damage * power,
		"remaining":distance, "age":0.0, "hit":{}, "pierce":1, "spin":0.0, "area":cast.area,
		"returning":false, "target":{}, "homing":0.0, "side":0.0}
	shots.append(p)
	return p

func step(dt: float, run):
	for i in range(shots.size() - 1, -1, -1):
		var p := shots[i]
		p.age += dt
		var start: Vector2 = p.pos
		var next := _move(p, run, dt)
		var dest := limit_point(run, start, next, minf(6.0, p.radius * 0.4))
		var ended: bool = dest.distance_squared_to(next) > 0.001 or p.remaining <= 0.01 or p.age >= 3.0
		p.pos = dest
		if p.kind == "lance" or (p.kind == "saw" and p.returning and p.master):
			clear_line(run, start, dest, p.radius + 14.0)
		if run.cave != null:
			run.cave.try_break_alarm_crystal_along(start, dest, p.radius)
		run.enemy_mgr.damage_pins_in_radius(dest, p.radius + 9.0, p.damage, run)
		if _collide(p, run, start, dest):
			ended = true
		if not ended:
			continue
		if p.kind == "saw" and not p.returning:
			p.returning = true
			p.hit.clear()
			p.remaining = 1000.0
			continue
		_finish(p, run)
		shots.remove_at(i)

func _move(p: Dictionary, run, dt: float) -> Vector2:
	var start: Vector2 = p.pos
	var speed := Vector2(p.vel).length()
	if p.kind == "saw":
		p.spin += dt * 23.0
		if p.returning:
			var head: Vector2 = run.centipede.head
			p.vel = start.direction_to(head) * 980.0
			p.remaining = start.distance_to(head)
			speed = 980.0
		else:
			p.remaining = maxf(0.0, p.remaining - dt * speed)
			var progress := 1.0 - float(p.remaining) / maxf(1.0, p.length)
			var goal: Vector2 = p.origin + p.axis * (p.length - p.remaining)
			goal += Vector2(p.axis).orthogonal() * (sin(PI * progress) * p.side)
			p.vel = start.direction_to(goal) * speed
			return goal
	elif p.homing > 0.0 and p.age >= float(p.get("rearm", 0.0)):
		if not targetable(run, p.target):
			p.target = nearest(run, start, 360.0, p.hit)
		if not p.target.is_empty():
			var angle := rotate_toward(Vector2(p.vel).angle(), start.angle_to_point(p.target.pos), dt * p.homing)
			p.vel = Vector2.from_angle(angle) * speed
	var travel := minf(dt * speed, p.remaining)
	p.remaining -= travel
	return start + Vector2(p.vel).normalized() * travel

func _collide(p: Dictionary, run, start: Vector2, dest: Vector2) -> bool:
	if p.get("payload", "") == "pod" or p.age < float(p.get("rearm", 0.0)):
		return false
	for e: Dictionary in run.enemies_along_segment(start, dest, p.radius + 3.0):
		# 被标记的目标优先，猎蜂可绕过挡在它前面的杂兵。
		if p.kind == "wasp" and targetable(run, p.target) and not is_same(p.target, e):
			continue
		if p.hit.has(e.uid) or not targetable(run, e):
			continue
		if run.cave != null and not run.cave.wall_hit(start, e.pos, 1.0).is_empty():
			continue
		p.hit[e.uid] = true
		if p.get("payload", "") == "meteor":
			p.pos = e.pos
			return true
		var source := str(p.kind)
		var armor := 1.0
		match p.kind:
			"lance":
				armor = 1.45
			"spore", "needle":
				run.enemy_mgr.apply_poison(e, 1.6, p.damage * 0.34, 0, 0.0)
				if p.kind == "spore" and p.evolved:
					acid(run, e.pos, 52.0 * p.area, p.damage * 0.46, 1.6, true)
					run.weapons.pools.back().group = p.group
			"fireball":
				source = "fire"
		run.weapons.deal_damage(run, e, p.damage, source, 60.0, armor, start, "active")
		run.weapons._spark("splash" if source in ["spore","needle"] else "spark", e.pos, 29.0, p.evolved)
		if p.kind == "wasp" and p.evolved and not p.returning:
			p.returning = true
			p.vel = Vector2(p.vel).rotated(PI * 0.64)
			p.target = e
			p.hit.clear()
			p.remaining = 740.0
			p.pos = Vector2(p.pos).move_toward(start, 12.0)
			p.rearm = p.age + 0.14
			p.homing = 25.0
			return false
		if p.kind in ["saw", "lance"]:
			continue
		p.pierce -= 1
		if p.pierce <= 0:
			return true
	return false

func _finish(p: Dictionary, run):
	var fragments := 0
	var blast := 0.0
	var family := ""
	var fx := ""
	if p.kind == "lance":
		fragments = 6 if p.master else 0
		blast = 86.0
		family = "bone"
		fx = "nova"
	elif p.get("payload", "") == "meteor":
		fragments = 10 if p.master else 6
		blast = 122.0
		family = "fire"
		fx = "flare_e" if p.evolved else "flare"
	elif p.get("payload", "") == "pod":
		fragments = 7 if p.master else 5
		blast = 105.0
		family = "venom"
		fx = "bloom"
	else:
		return
	blast *= float(p.area)
	run.weapons._burst(fx, p.pos, blast, 0.42, p.evolved)
	run.weapons.deal_radius_damage(run, p.pos, blast, p.damage * (0.65 if family == "bone" else 1.0), family, 90.0, p.pos, "active")
	var cast := {"evo":p.evolved, "master":false, "damage":p.damage, "area":p.area}
	var ids := {}
	var acid_hits := {}
	for i in fragments:
		var axis := Vector2.from_angle(TAU * i / fragments + Vector2(p.vel).angle())
		if family == "bone":
			launch(cast, "shard", "chip", p.pos, axis, 545.0, 7.0, 198.0, 0.33)
		elif family == "venom":
			var spore := launch(cast, "spore", "pod", p.pos, axis, 410.0, 11.0, 490.0, 0.31)
			spore.homing = 13.0
			spore.group = acid_hits
			spore.target = nearest(run, p.pos, 340.0, ids)
			if not spore.target.is_empty():
				ids[spore.target.uid] = true
		else:
			var ember := launch(cast, "fireball", "fireball", p.pos, axis, 475.0, 8.0, 365.0, 0.27)
			ember.rearm = 0.09
			ember.homing = 16.0 if p.evolved else 0.0
