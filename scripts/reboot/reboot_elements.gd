extends RefCounted
## 水火武器的持续攻击。场地、命中和绘制共享同一份半径、方向与生存时间。
const Flight = preload("res://scripts/reboot/reboot_active_flight.gd")
var fields: Array[Dictionary] = []

func _field(kind: String, pos: Vector2, life: float, radius: float, damage: float, evo: bool, zone := "") -> Dictionary:
	var effect := {"kind":kind, "art":kind + ("_e" if evo else ""), "pos":pos, "life":life,
		"max_life":life, "radius":radius, "damage":damage, "evo":evo, "tick":0.0, "zone":zone}
	fields.append(effect)
	return effect

func cast(run, seg: Dictionary, origin: Vector2, aim: Vector2, damage: float, area: float, duration: float, reach: float, bonus: int, zone := "") -> bool:
	var evo: bool = seg.evolved != ""
	var lv: int = seg.level
	var target: Dictionary = run.find_target(origin, 680.0 * reach, false)
	if target.is_empty():
		return false
	match seg.id:
		"magma_spray":
			var radius := (325.0 if lv >= 2 else 276.0) * reach * (1.0 + 0.08 * float(bonus))
			var f := _field("flame", origin, (0.67 if lv >= 3 else 0.48) * duration, radius, damage, evo, zone)
			f.owner = seg
			f.angle = aim.angle()
			f.sweep = f.angle
			f.width = (0.52 if lv >= 4 else 0.36) * minf(1.55, area * (1.0 + 0.14 * float(bonus)))
			f.interval = (0.106 if lv >= 5 else 0.145) / (1.0 + 0.20 * float(bonus))
			run.play_sfx("flame")
		"fireball":
			var count := (2 if lv >= 4 else 1) + bonus
			for i in count:
				var axis := aim.rotated((i - (count - 1) * 0.5) * 0.17)
				var p := _ball(origin, axis * 515.0, damage, evo, 16.0, 1.35 * reach, zone)
				p.split = 5 if lv >= 2 else 3
				p.blast = (92.0 if lv >= 3 else 68.0) * area
				p.chain = lv >= 5
				run.weapons.projectiles.append(p)
			run.play_sfx("fireball")
		"fire_pillar":
			var count := 2 + int(lv >= 2) + int(lv >= 4) + bonus
			var placed: Array[Vector2] = []
			for i in count:
				# 第一柱锁定最近目标，后续优先覆盖尚未喷发的区域。
				var victim := target
				if not placed.is_empty():
					var best := 0.0
					for e in run.enemies_in_radius(origin, 640.0 * reach):
						var separation := INF
						for pos in placed:
							separation = minf(separation, pos.distance_squared_to(e.pos))
						if separation > best:
							best = separation
							victim = e
				placed.append(victim.pos)
				var delay := 0.14 + i * (0.095 if lv >= 5 else 0.145)
				var f := _field("pillar", victim.pos, delay + (0.82 if evo else 0.51), (89.0 if lv >= 3 else 66.0) * area, damage, evo, zone)
				f.delay = delay
				f.triggered = 0
			run.play_sfx("pillar")
		"water_jet":
			var count := (2 if evo else 1) + mini(bonus, 2)
			for i in count:
				var spread := (i - (count - 1) * 0.5) * (0.13 if count > 1 else 0.0)
				var axis := aim.rotated(spread)
				var extent := (605.0 if lv >= 5 else 505.0) * reach
				var f := _field("jet", origin, 0.44 if lv >= 4 else 0.31, extent, damage, evo, zone)
				f.owner = seg
				f.axis = axis
				f.width = (25.0 if lv >= 2 else 17.0) * area
				f.push = 330.0 if lv >= 3 else 185.0
				f.pulses = 2 if lv >= 4 else 1
				f.seen = {}
				f.span = 0.0
			run.play_sfx("jet")
		"whirlpool":
			var count := 1 + mini(bonus, 2)
			var used := {}
			for i in count:
				var v_target: Dictionary = target if i == 0 else run.find_target_excluding(origin, 680.0 * reach, used)
				if v_target.is_empty():
					break
				used[v_target.uid] = true
				var f := _field("vortex", v_target.pos, (1.86 if lv >= 3 else 1.36) * duration, (159.0 if lv >= 2 else 125.0) * area * (1.0 + 0.08 * float(bonus)), damage, evo, zone)
				f.pull = (236.0 if lv >= 4 else 148.0) * (1.45 if evo else 1.0)
				f.interval = 0.28 / (1.0 + 0.14 * float(bonus))
				f.finish = lv >= 5
				f.tide = false
			run.play_sfx("tide")
		"bubble_prison":
			var count := 1 + int(lv >= 2) + int(lv >= 4) + bonus + (2 if evo else 0)
			var taken := {}
			for i in count:
				var victim: Dictionary = run.find_target_excluding(origin, 655.0 * reach, taken)
				if victim.is_empty():
					break
				taken[victim.uid] = true
				var hold := (1.12 if lv >= 3 else 0.79) * duration + i * 0.048
				var f := _field("bubble", victim.pos, hold, (107.0 if lv >= 5 else 75.0) * area, damage, evo, zone)
				f.target = victim
				f.size = maxf(33.0, victim.radius * 1.46)
				f.lift = victim.tier not in ["boss","elite"]
				if f.lift:
					victim.suspended_until = maxf(float(victim.get("suspended_until", 0.0)), run.elapsed + hold)
				else:
					_slow(victim, hold)
				run.weapons.deal_damage(run, victim, damage * 0.58, "water", 0.0, 1.0, origin, zone)
			run.play_sfx("bubble")
	return true

func _ball(pos: Vector2, velocity: Vector2, damage: float, evo: bool, radius: float, life: float, zone := "") -> Dictionary:
	return {"kind":"fireball", "art":"fireball_e" if evo else "fireball", "pos":pos,
		"vel":velocity, "radius":radius, "damage":damage, "life":life, "bounces":0,
		"hit_ids":{}, "evo":evo, "split":0, "blast":31.0, "chain":false, "zone":zone, "origin":pos}

func detonate(p: Dictionary, run):
	var r: float = p.blast
	var p_zone := str(p.get("zone", ""))
	run.weapons._burst("flare_e" if p.evo else "flare", p.pos, r, 0.36, p.evo)
	run.weapons.deal_radius_damage(run, p.pos, r, p.damage, "fire", 68.0, p.pos, p_zone)
	for j in p.split:
		var axis := Vector2.from_angle(j * TAU / p.split + p.vel.angle())
		var ember := _ball(p.pos + axis * 16, axis * 365.0, p.damage * 0.34, p.evo, 8.5, 0.51, p_zone)
		# 刚分裂的弹头先飞离母球命中的目标，避免在同一碰撞体内立刻全部引爆。
		ember.hit_ids = p.hit_ids.duplicate()
		ember.blast = 49.0 if p.chain else 18.0
		if p.evo:
			ember.homing = 6.5
		run.weapons.projectiles.append(ember)

func _slow(e: Dictionary, duration: float):
	e.slow_timer = maxf(float(e.slow_timer), duration)
	e.slow_factor = minf(float(e.get("slow_factor", 1.0)), 0.54)

func step(dt: float, run):
	for i in range(fields.size() - 1, -1, -1):
		var f := fields[i]
		f.life -= dt
		f.tick -= dt
		var age: float = f.max_life - f.life
		# 以实体体节追踪喷口。换位后仍认同一节，卸下则停止持续攻击。
		if f.has("owner"):
			var index: int = run.centipede.mounted_index(f.owner)
			if index < 0:
				fields.remove_at(i)
				continue
			f.pos = run.centipede.segment_positions[index]
		var f_zone := str(f.get("zone", ""))
		match f.kind:
			"flame":
				f.sweep = f.angle + (0.46 * sin(TAU * age / f.max_life) if f.evo else 0.0)
				if f_zone == "active":
					f.pos = run.centipede.head
					var phase := clampf(age / float(f.max_life), 0.0, 1.0)
					if f.evo:
						phase = 1.0 - absf(2.0 * phase - 1.0)
					f.sweep = f.angle + lerpf(-0.74, 0.74, phase)
				f.span = f.radius * lerpf(0.32, 1.0, smoothstep(0.0, 0.13, age))
				if f_zone == "active" and run.cave != null:
					var wall: Dictionary = run.cave.wall_hit(f.pos, f.pos + Vector2.from_angle(f.sweep) * f.span, 3.0)
					if not wall.is_empty():
						f.span = Vector2(f.pos).distance_to(wall.position)
				if f.tick <= 0:
					f.tick += f.interval
					run.weapons.deal_arc_damage(run, f.pos, Vector2.from_angle(f.sweep), f.span, f.width, f.damage, "fire", 15.0, 1.0, f_zone)
			"pillar":
				if age >= f.delay and f.triggered == 0:
					run.weapons.deal_radius_damage(run, f.pos, f.radius, f.damage, "fire", 115.0, f.pos, f_zone)
					f.triggered = 1
				if f.evo and f_zone != "active" and age >= f.delay + 0.36 and f.triggered == 1:
					run.weapons.deal_radius_damage(run, f.pos, f.radius, f.damage * 0.65, "fire", 70.0, f.pos, f_zone)
					f.triggered = 2
			"jet":
				if f.pulses == 2 and age >= 0.20:
					f.seen.clear()
					f.pulses = 1
				f.span = f.radius * smoothstep(0.0, 0.105, age)
				# 射程保留原值，沿发射方向逐帧裁到当前岩壁，离墙后能重新伸长。
				if run.cave != null:
					var hit: Dictionary = run.cave.wall_hit(f.pos, f.pos + f.axis * f.span, 5.0)
					if not hit.is_empty():
						f.span = Vector2(f.pos).distance_to(hit.position)
				if f_zone == "active":
					Flight.clear_line(run, f.pos, f.pos + f.axis * f.span, f.width + 8.0)
					if run.cave != null:
						run.cave.try_break_alarm_crystal_along(f.pos, f.pos + f.axis * f.span, f.width)
				for enemy in run.enemies_along_segment(f.pos, f.pos + f.axis * f.span, f.width):
					if not f.seen.has(enemy.uid):
						f.seen[enemy.uid] = true
						run.weapons.deal_damage(run, enemy, f.damage, "water", f.push, 1.0, f.pos, f_zone)
						run.weapons._spark("foam", enemy.pos, 32.0, f.evo)
			"vortex":
				for enemy in run.enemies_in_radius(f.pos, f.radius):
					if f_zone == "active" and (not Flight.targetable(run, enemy) or not Flight.limit_point(run, f.pos, enemy.pos).is_equal_approx(enemy.pos)):
						continue
					_slow(enemy, 0.27)
					if not enemy.get("fixed", false) and enemy.tier != "boss" and enemy.pinned_timer <= 0.0:
						var delta := Vector2(f.pos) - Vector2(enemy.pos)
						var force: float = f.pull * dt * (0.26 if enemy.tier == "elite" else 1.0)
						var goal := Vector2(enemy.pos) + delta.limit_length(force) + delta.orthogonal().limit_length(force * 0.40)
						enemy.pos = run.cave.move(enemy.pos, goal, enemy.radius) if run.cave != null else goal
					if f.tick <= 0.0:
						run.weapons.deal_damage(run, enemy, f.damage, "water", 0.0, 1.0, f.pos, f_zone)
				if f.tick <= 0.0:
					f.tick += float(f.get("interval", 0.28))
				if f.evo and f_zone != "active" and not f.tide and f.life <= 0.45:
					f.tide = true
					_wave(f, run)
				if f.finish and f.life <= 0.0:
					_wave(f, run)
					if f_zone == "active" and f.evo:
						_field("echo", f.pos, 0.25, f.radius * 1.13, f.damage * 1.80, true, f_zone)
			"bubble":
				f.pos = f.target.pos
				if f.target.hp <= 0.0:
					f.life = 0.0
				if f.life <= 0.0:
					_wave(f, run)
					if f.evo and f_zone != "active":
						_field("echo", f.pos, 0.23, f.radius * 1.28, f.damage * 0.62, true, f_zone)
			"echo":
				if f.life <= 0.0:
					_wave(f, run)
		if f.life <= 0.0:
			fields.remove_at(i)

func _wave(f: Dictionary, run):
	run.weapons.deal_radius_damage(run, f.pos, f.radius, f.damage * (1.7 if f.kind == "vortex" else 1.0), "water", 79.0, f.pos, str(f.get("zone", "")))
	run.weapons._burst("foam", f.pos, f.radius, 0.36, f.evo)
