extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Flagellum = preload("res://scripts/rogue/rogue_gel_flagellum.gd")
const CADENCE = {
	"ember_helix": [.96, .91, .87, .82], "cinder_ray": [1.56, 1.52, 1.47, 1.41],
	"flare_claw": [1.08, 1.06, 1.03, 1.0], "magma_lob": [1.85, 1.81, 1.77, 1.73],
	"tide_sickle": [1.28, 1.25, 1.21, 1.17], "pressure_wave": [1.18, 1.15, 1.11, 1.08],
	"gel_lash": [1.27, 1.23, 1.17, 1.11], "gel_glob": [1.42, 1.37, 1.33, 1.27],
}
const REACH = {
	"ember_helix": [410.0, 452.0, 510.0, 596.0],
	"cinder_ray": [490.0, 540.0, 600.0, 670.0],
	"flare_claw": [136.0, 169.0, 201.0, 240.0],
	"magma_lob": [445.0, 480.0, 530.0, 590.0],
	"tide_sickle": [285.0, 318.0, 382.0, 462.0],
	"pressure_wave": [330.0, 380.0, 440.0, 530.0],
	"gel_glob": [400.0, 450.0, 510.0, 580.0],
}
const SHOT_SCALE = [.98, 1.18, 1.48, 1.86]
const BEAM_CHARGE = .12
const BEAM_STEP = .14
const BEAM_PULSES = [3, 4, 5, 7]
const CLAW_DELAY = .11
const CLAW_FOLLOWUP = .154
const SICKLE_TRACE_SAMPLES := 72
const WET_STREAK_LIFE := 2.0
const GLOB_TAP_DAMAGE := .20

static func cast(run, id: String, rank: int, dash: bool = false) -> bool:
	if id == "gel_lash": return Flagellum.begin(run, rank, dash)
	if id == "tide_sickle" and run.convoy_attacks:
		if run.shots.any(func(shot): return shot.visual == "tide_sickle" and not shot.dead): return false
	var origin: Vector2 = run.cast_origin(id)
	var reach: float = REACH[id][rank - 1]
	var victim: Dictionary = run.attack_target(id, origin, reach, {}, id in ["cinder_ray", "magma_lob"], Vector2.ZERO, true)
	if victim.is_empty(): victim = run.attack_nest_target(id, origin, reach)
	if victim.is_empty(): return false
	var axis: Vector2 = run._shot_direction(origin, victim.pos)
	var scale: float = run.organ_damage_scale(id, rank)
	var tint: Color = Catalog.ELEMENT_COLORS[Catalog.attack_element(id)]
	run._weapon_muzzle(origin, axis, 19.0 + rank * 3.0, tint, id)
	match id:
		"ember_helix":
			var speed = 540.0
			var crossing = clampf(origin.distance_to(victim.pos) / speed, .11, reach / speed)
			var twists = maxi(1, roundi(crossing / .22))
			var damage: float = [30.0, 39.0, 55.0, 76.0][rank - 1] * scale
			for pair in (2 if rank == 4 else 1):
				for phase in [0.0, PI]:
					var shot = _launch(run, id, rank, origin, axis * speed, damage * (1.0 if pair == 0 else .73),
						reach / speed, [1, 2, 3, 5][rank - 1], 91.0 + rank * 12.0)
					shot.merge({"curve_axis": axis, "curve_time": 0.0, "curve_speed": speed,
						"phase": phase, "frequency": PI * (twists + pair) / crossing, "outer": pair == 1,
						"spread": [19.0, 27.0, 37.0, 33.0][rank - 1] + pair * 33.0, "hit_radius": 6.0 + rank * 1.8})
		"cinder_ray", "flare_claw":
			_begin_channel(run, id, rank, origin, axis, victim, reach, scale)
		"magma_lob":
			var goal: Vector2 = run.clip_to_cave(origin, victim.pos if origin.distance_squared_to(victim.pos) > 4.0 else origin + axis * 12.0)
			var distance = origin.distance_to(goal)
			var flight = clampf(distance / 650.0, .24, .70)
			var shot = _launch(run, id, rank, origin, axis * maxf(8.0, distance / flight), [57.0, 73.0, 98.0, 125.0][rank - 1] * scale,
				flight + .04, 0, 72.0)
			shot.merge({"goal": goal, "lob_height": clampf(distance * .32, 43.0 + rank * 8.0, 90.0 + rank * 15.0), "rank": rank,
				"magma_rank": clampi(run.lv(id), rank, Catalog.MAX_LEVEL),
				"blast_radius": [65.0, 82.0, 106.0, 129.0][rank - 1], "pool_damage": [23.0, 30.0, 41.0, 56.0][rank - 1] * scale})
			if run._combat_has_link(id,"claw_magma"): shot.claw_magma_edge = run._link_effect_key("claw_magma")
		"tide_sickle":
			_launch_sickle(run, rank, origin, axis, origin.distance_to(victim.pos), reach, scale)
		"pressure_wave":
			var damage: float = [38.0, 54.0, 76.0, 115.0][rank - 1] * scale
			var pressure_rank := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
			_launch_wave(run, rank, origin, axis, reach, damage, pressure_rank)
			if rank == 4:
				run.elemental_channels[run.casting_part.feedback_uid] = {"weapon": id, "age": 0.0, "until": .22, "reach": reach, "damage": damage * .84,
					"origin": origin, "axis": axis, "pressure_rank": pressure_rank}
		"gel_glob":
			var shot = _launch(run, id, rank, origin, axis * 575.0, [42.0, 59.0, 85.0, 117.0][rank - 1] * scale,
				1.42 + rank * .08, 0, 76.0 + rank * 9.0)
			shot.merge({"hit_radius": [10.0, 14.0, 18.0, 24.0][rank - 1], "rebounds": [1, 1, 2, 3][rank - 1],
				"seek_radius": 117.0 + rank * 31.0, "splash_radius": [43.0, 59.0, 76.0, 105.0][rank - 1],
				"rank": rank, "glob_grade": clampi(run.lv(id), rank, Catalog.MAX_LEVEL)})
			if run.convoy_attacks:
				var distance := origin.distance_to(victim.pos)
				var hop_limit := 2 + int(shot.glob_grade >= 4) + int(shot.glob_grade >= 8)
				shot.glob_hops_left = clampi(ceili(distance / 70.0), 1, hop_limit)
				shot.glob_target = victim
				_plan_glob_hop(run, shot, shot.born)
	return true

static func _launch(run, id: String, rank: int, origin: Vector2, velocity: Vector2, damage: float,
		life: float, pierce: int, trail: float) -> Dictionary:
	var shot: Dictionary = run.projectile(origin, velocity, damage, "neutral", pierce, life, false, id, trail, id)
	if id in ["ember_helix", "tide_sickle", "gel_glob"]:
		shot.path = PackedVector2Array([origin])
	shot.visual_rank = rank
	shot.visual_scale = SHOT_SCALE[rank - 1]
	return shot

static func _launch_wave(run, rank: int, origin: Vector2, axis: Vector2, reach: float, damage: float,
		pressure_rank: int, echo := false) -> void:
	var speed = 510.0 if not echo else 760.0
	var shot = _launch(run, "pressure_wave", rank, origin, axis * speed, damage, reach / speed, 6 + rank * 3, 37.0 + rank * 9.0)
	var width: float = [27.0, 40.0, 54.0, 74.0][rank - 1] * (1.24 if echo else 1.0)
	shot.merge({"hit_radius": width, "push": 106.0 + rank * 31.0 + (62.0 if echo else 0.0),
		"slow": .55 + rank * .15, "echo": echo, "pressure_rank": pressure_rank, "wave_reach": reach})

static func finish_wave(run, shot: Dictionary, visible: Rect2) -> void:
	var width: float = shot.get("hit_radius", 27.0)
	var at: Vector2 = shot.pos
	if not visible.grow(width).has_point(at): return
	run.emit_fx("pressure_wave_break", at, at + Vector2(shot.velocity).normalized(), width,
		Catalog.ELEMENT_COLORS.water, .52, "pressure_wave")
	var splash: Dictionary = run.effects.back()
	splash.pressure_rank = shot.get("pressure_rank", shot.get("visual_rank", 1))
	splash.echo = shot.get("echo", false)
	splash.wall = shot.get("pressure_wall", false)

static func _launch_sickle(run, rank: int, origin: Vector2, axis: Vector2, distance: float, reach: float, scale: float):
	var span = maxf(reach * .80, minf(reach + 26.0, distance + 73.0 + rank * 4.0))
	var side = 1.0 if int(run.metric.casts.get("tide_sickle", 0)) % 2 == 0 else -1.0
	var flight = clampf(span / 363.0 + .23, .88, 1.58)
	var grade := clampi(run.lv("tide_sickle"), rank, Catalog.MAX_LEVEL)
	var return_speed := 520.0 + rank * 76.0
	var lane: float = [69.0, 87.0, 108.0, 138.0][rank - 1]
	var convoy: bool = run.convoy_attacks
	if convoy:
		span = clampf(distance + 49.0 + rank * 7.0, 112.0, reach + 26.0)
		lane = minf(47.0 + grade * 2.2, span * .28)
		flight = clampf(span / 352.0 + .36, 1.02, 1.73) + grade * .004
		return_speed = 440.0 + rank * 47.0
	var shot = _launch(run, "tide_sickle", rank, origin, axis * 520.0,
		[35.0, 54.0, 82.0, 118.0][rank - 1] * scale, flight + .72, 15, 120.0 + rank * 18.0)
	shot.merge({"curve_axis": axis, "curve_time": 0.0, "flight": flight, "span": span,
		"target_distance": distance, "lane": side * lane, "sickle_convoy": convoy,
		"return_speed": return_speed, "rank": rank, "sickle_grade": grade, "sickle_socket": origin,
		"sickle_trace": PackedVector4Array([Vector4(origin.x, origin.y, 0.0, 0.0)]),
		"hit_radius": [12.0, 15.0, 20.0, 26.0][rank - 1]})
	# Narrow passages reduce the banking width before flight. An actual wall
	# contact still recalls the blade if the cave or the target cuts it short.
	var last = origin
	for step in range(1, 10):
		var point = _sickle_point(shot, float(step) * .036)
		if not run.line_clear(last, point):
			shot.lane *= .49
			break
		last = point

static func _begin_channel(run, id: String, rank: int, origin: Vector2, axis: Vector2, victim: Dictionary,
		reach: float, scale: float):
	var channel = {"rank": rank, "origin": origin, "axis": axis, "reach": reach, "age": 0.0, "tint": Catalog.ELEMENT_COLORS[Catalog.attack_element(id)]}
	match id:
		"cinder_ray":
			channel.merge({"target": victim, "until": BEAM_CHARGE + BEAM_STEP * (BEAM_PULSES[rank - 1] - 1) + .066,
				"next": BEAM_CHARGE, "pulses": BEAM_PULSES[rank - 1],
				"width": [9.0, 15.0, 23.0, 34.0][rank - 1], "damage": [20.0, 24.0, 32.0, 40.0][rank - 1] * scale, "end": origin})
		"flare_claw":
			channel.merge({"until": [.34, .34, .50, .63][rank - 1], "next": CLAW_DELAY, "swings": 0,
				"damage": [70.0, 99.0, 119.0, 148.0][rank - 1] * scale, "half_angle": [.68, .84, .99, 1.24][rank - 1]})
	channel.weapon = id
	run.elemental_channels[run.casting_part.feedback_uid] = channel

static func update(run, dt: float):
	for uid in run.elemental_channels.keys():
		run.casting_part = run.weapon_owners.get(uid, {})
		if run.casting_part.get("id", "") != run.elemental_channels[uid].weapon:
			run.elemental_channels.erase(uid)
			continue
		var id: String = run.casting_part.id
		var channel: Dictionary = run.elemental_channels[uid]
		channel.age += dt
		channel.origin = run.cast_origin(id)
		match id:
			"cinder_ray": _update_beam(run, channel, dt)
			"flare_claw": _update_claw(run, channel)
			"pressure_wave":
				if channel.age >= channel.until:
					_launch_wave(run, 4, channel.origin, channel.axis, channel.reach, channel.damage,
						channel.get("pressure_rank", 4), true)
		if channel.age >= channel.until: run.elemental_channels.erase(uid)
	run.casting_part = {}

static func _update_beam(run, channel: Dictionary, dt: float):
	var origin: Vector2 = channel.origin
	var reach: float = channel.reach
	var victim: Dictionary = channel.target
	if not victim.is_empty() and victim.hp > 0.0 and origin.distance_squared_to(victim.pos) <= pow(reach + 36.0, 2):
		var desired: Vector2 = run._shot_direction(origin, victim.pos)
		var axis: Vector2 = channel.axis
		channel.axis = axis.rotated(clampf(axis.angle_to(desired), -dt * 3.0, dt * 3.0))
	var end: Vector2 = run.clip_to_cave(origin, origin + Vector2(channel.axis) * reach)
	channel.end = end
	var linked: bool = run._combat_has_link("cinder_ray","helix_ray")
	var mark := _instance_mark_key(run,"helix_ray","cinder_until") if linked else ""
	while channel.pulses > 0 and channel.next <= minf(channel.age, channel.until):
		channel.next += BEAM_STEP
		channel.pulses -= 1
		var contacts: Array = run._swept_contacts({"hit": {}, "hit_radius": channel.width}, origin, end)
		var count: int = mini(contacts.size(), channel.rank * 2 + 1)
		for i in count:
			var enemy: Dictionary = contacts[i][1]
			var damage = _strike(run, enemy, origin.lerp(end, contacts[i][0]), channel.axis, channel.damage,
				"cinder_ray", channel.tint, .92)
			if linked and damage > 0.0 and enemy.kind != "nest": enemy[mark] = run.elapsed + 2.0
		if channel.rank == 4 and channel.pulses == 0:
			var focus: Vector2 = end if count == 0 else origin.lerp(end, contacts[count - 1][0])
			run._blast_damage(focus, 82.0, channel.damage * 2.05, "neutral", -1, "cinder_ray")
			_splash(run, focus, channel.axis, 82.0, "cinder_ray", .40, 4)

static func _update_claw(run, channel: Dictionary):
	var swings: int = [1, 1, 2, 3][channel.rank - 1]
	while channel.swings < swings and channel.age >= channel.next:
		var strike: int = channel.swings
		channel.swings += 1
		channel.next += CLAW_FOLLOWUP
		var axis = Vector2(channel.axis).rotated([.22, -.25, 0.0][strike])
		var origin: Vector2 = channel.origin
		var reach: float = channel.reach * (1.13 if strike == 2 else 1.0)
		var half_angle: float = channel.half_angle * (.64 if strike == 2 else 1.0)
		var damage: float = channel.damage * [1.0, .68, .87][strike]
		var linked = false
		if run._combat_has_link("flare_claw","claw_magma"):
			var edge: String = run._link_effect_key("claw_magma")
			for zone in run.zones:
				if zone.get("magma", false) and (edge == "claw_magma" or zone.get("claw_magma_edge","") == edge) and _in_arc(run, origin, axis, zone.pos, reach + zone.radius * .65, half_angle):
					damage *= 1.35
					half_angle += .21
					linked = true
					run._record_link_feedback("claw_magma", zone.pos, axis, "blade")
					break
		var end: Vector2 = run.clip_to_cave(origin, origin + axis * reach)
		run.emit_fx("elemental_claw", origin, end, reach, channel.tint, .25, "flare_claw")
		run.effects.back().merge({"arc": sweep_arc(run, origin, axis, reach, half_angle), "reverse": strike == 1,
			"heated": linked, "rank": channel.rank, "finisher": strike == 2})
		for enemy in run.nearby(origin, reach, 66.0) + run.nests:
			if enemy.hp <= 0.0 or not _in_arc(run, origin, axis, enemy.pos, reach + enemy.radius, half_angle): continue
			var dealt = _strike(run, enemy, enemy.pos, axis, damage, "flare_claw", channel.tint, 1.18)
			if dealt > 0.0 and _can_push(enemy): enemy.knock += axis * (86.0 + channel.rank * 26.0 + 65.0 * int(strike == 2))

static func sweep_arc(run, origin: Vector2, axis: Vector2, reach: float, half_angle: float) -> PackedVector2Array:
	var arc = PackedVector2Array()
	for i in 21:
		var angle = lerpf(-half_angle, half_angle, float(i) / 20.0)
		arc.append(run.clip_to_cave(origin, origin + axis.rotated(angle) * reach))
	return arc

static func _in_arc(run, origin: Vector2, axis: Vector2, point: Vector2, reach: float, half_angle: float) -> bool:
	var delta = point - origin
	return delta.length_squared() <= reach * reach and (delta.is_zero_approx() or delta.normalized().dot(axis) >= cos(half_angle)) \
		and run.line_clear(origin, point)

static func _strike(run, victim: Dictionary, contact: Vector2, axis: Vector2, damage: float, id: String,
		tint: Color, feedback: float) -> float:
	var dealt: float
	if victim.kind == "nest":
		dealt = run.damage_nest(victim, damage)
		if dealt <= 0.0: return 0.0
	else: dealt = run.deal(victim, damage, "neutral", true, id, run.mine_hit_origin(Vector2(victim.pos) - axis))
	run._impact_on(victim, contact, axis.angle(), dealt, tint, feedback, id, id)
	return dealt

static func curved_destination(run, shot: Dictionary, dt: float) -> Vector2:
	var start: Vector2 = shot.pos
	var finish: Vector2
	shot.curve_time += dt
	if shot.visual == "tide_sickle":
		finish = _sickle_destination(run, shot, dt)
	else:
		var t: float = shot.curve_time
		var sway = sin(t * shot.frequency + shot.phase) * smoothstep(0.0, .12, t)
		var axis: Vector2 = shot.curve_axis
		finish = Vector2(shot.origin) + axis * (t * shot.curve_speed) + axis.orthogonal() * (shot.spread * sway)
	if not start.is_equal_approx(finish): shot.velocity = (finish - start) / dt
	return finish

static func _sickle_point(shot: Dictionary, progress: float) -> Vector2:
	var axis: Vector2 = shot.curve_axis
	var forward = float(shot.span) * sin(PI * progress)
	# The throw opens into its widest bank beyond the victim. The narrow ends of
	# the loop let both passes cut through the original line of aim.
	var distance: float = shot.target_distance
	var start_bank = maxf(0.0, distance - 24.0 - shot.rank * 3.0)
	if shot.get("sickle_convoy", false): start_bank = distance + 7.0
	var full_bank = maxf(start_bank + 2.0, lerpf(distance, shot.span, .54))
	var width = lerpf(.12, 1.0, smoothstep(start_bank, full_bank, forward))
	var bank = float(shot.lane) * sin(TAU * progress) * width
	return Vector2(shot.origin) + axis * forward + axis.orthogonal() * bank

static func _sickle_destination(run, shot: Dictionary, dt: float) -> Vector2:
	var socket: Vector2 = run.cast_origin("tide_sickle")
	shot.sickle_socket = socket
	var start: Vector2 = shot.pos
	if shot.get("recalled", false) or shot.curve_time >= shot.flight:
		return start.move_toward(socket, shot.return_speed * dt)
	var progress: float = shot.curve_time / shot.flight
	var goal = _sickle_point(shot, progress)
	goal += (socket - Vector2(shot.origin)) * smoothstep(.5, 1.0, progress)
	return goal

static func _sickle_loft(shot: Dictionary, at: Vector2) -> float:
	var progress := clampf(float(shot.curve_time) / float(shot.flight), 0.0, 1.0)
	var socket: Vector2 = shot.sickle_socket
	return sin(PI * progress) * smoothstep(9.0, 96.0, at.distance_to(socket))

static func record_sickle(shot: Dictionary, at: Vector2) -> void:
	# Each sample stores its gameplay position, age, and height along the thrown arc.
	var trace: PackedVector4Array = shot.sickle_trace
	if trace.size() >= SICKLE_TRACE_SAMPLES: trace.remove_at(0)
	trace.append(Vector4(at.x, at.y, shot.curve_time, _sickle_loft(shot, at)))
	shot.sickle_trace = trace

static func turn_sickle(run, shot: Dictionary, wall_hit: bool) -> bool:
	if wall_hit and not shot.get("recalled", false):
		_wet_water(run, shot, shot.pos, -Vector2(shot.velocity).normalized(), 22.0)
	if shot.get("returning", false):
		if run.lv("tide_sickle") == 0: return true
		var socket: Vector2 = run.cast_origin("tide_sickle")
		if wall_hit:
			if shot.get("recalled", false) or not run.line_clear(shot.pos, socket): return true
			shot.recalled = true
		if Vector2(shot.pos).distance_squared_to(socket) <= 11.0 * 11.0:
			if shot.rank == 4:
				run._blast_damage(shot.pos, 95.0, shot.damage * .83 * run.projectile_contact_factor(shot), "neutral", -1, "tide_sickle")
			var splash_axis := -Vector2(shot.velocity).normalized()
			var splash := _splash(run, shot.pos, splash_axis,
				95.0 if shot.rank == 4 else 27.0, "tide_sickle", .36, shot.rank)
			if not splash.is_empty(): splash.sickle_shot = shot
			_wet_water(run, shot, shot.pos, splash_axis, 38.0 if shot.rank == 4 else 21.0)
			return true
		return shot.life <= 0.0
	if wall_hit or shot.curve_time >= shot.flight * .5:
		shot.returning = true
		shot.recalled = wall_hit
		if not shot.has("penetration_rank"):
			shot.hit.clear()
			shot.pierce = 15
		if shot.rank >= 3: shot.hit_radius *= 1.45 if shot.rank == 4 else 1.22
	return shot.life <= 0.0

static func impact_damage(run, shot: Dictionary, victim: Dictionary) -> float:
	var damage: float = shot.damage
	if shot.visual == "tide_sickle" and shot.get("returning", false) and not shot.has("penetration_rank"):
		damage *= [1.0, 1.0, 1.23, 1.45][shot.rank - 1]
	var recipe = _projectile_link(run, shot, victim)
	if recipe == "helix_ray": damage *= 1.35
	elif recipe == "sickle_wave": damage *= 1.40
	return damage

static func _projectile_link(run, shot: Dictionary, victim: Dictionary) -> String:
	if (shot.visual == "ember_helix" and run._combat_has_link("ember_helix","helix_ray")
			and victim.get(_instance_mark_key(run,"helix_ray","cinder_until"),0.0) > run.elapsed):
		return "helix_ray"
	if shot.visual == "tide_sickle" and shot.get("returning", false) and run._combat_has_link("tide_sickle", "sickle_wave") \
			and victim.get(_tide_mark_key(run), 0.0) > run.elapsed:
		return "sickle_wave"
	return ""

static func _tide_mark_key(run) -> String:
	return _instance_mark_key(run,"sickle_wave","tide_until")

static func _instance_mark_key(run, recipe: String, prefix: String) -> String:
	var key: String = run._link_effect_key(recipe)
	return prefix if key == recipe else prefix + "_" + key

static func on_hit(run, shot: Dictionary, victim: Dictionary, contact: Vector2, dealt: float):
	var direction = Vector2(shot.velocity).normalized()
	if (run.convoy_attacks and shot.visual == "tide_sickle" and dealt > 0.0
			and run.view_rect().grow(64.0).has_point(contact)):
		run.emit_fx("tide_sickle_contact", contact, contact + direction, shot.hit_radius,
			Catalog.ELEMENT_COLORS.water, .25, "tide_sickle")
		var spray: Dictionary = run.effects.back()
		spray.sickle_grade = shot.sickle_grade
		spray.loft = _sickle_loft(shot, contact)
		_wet_water(run, shot, contact, direction, clampf(15.0 + float(shot.hit_radius) * .54, 21.0, 36.0))
	if shot.visual in ["ember_helix", "tide_sickle"] and dealt > 0.0 and not shot.get("linked_hit", false):
		var recipe = _projectile_link(run, shot, victim)
		if not recipe.is_empty():
			shot.linked_hit = true
			run._record_link_feedback(recipe, contact, direction, "blade" if recipe == "helix_ray" else "plague")
	elif shot.visual == "pressure_wave" and dealt > 0.0 and victim.kind != "nest":
		if _can_push(victim): victim.knock += direction * float(shot.push)
		_slow(run, victim, shot.slow)
		if run._combat_has_link("pressure_wave", "sickle_wave"): victim[_tide_mark_key(run)] = run.elapsed + 2.0
	elif shot.visual == "gel_glob":
		var radius: float = shot.splash_radius
		if run.links.get("gel_glob", "") == "lash_glob" and victim.get("gel_until", 0.0) > run.elapsed:
			radius *= 1.48
			victim.erase("gel_until")
			run._record_link_feedback("lash_glob", contact, direction, "plague")
		if dealt > 0.0 and victim.kind != "nest": _slow(run, victim, .58)
		run._blast_damage(contact, radius, shot.damage * .48 * run.projectile_contact_factor(shot),
			"neutral", victim.uid, "gel_glob")
		_splash(run, contact, direction, radius, "gel_glob", .43, shot.rank)

static func rebound_from_enemy(run, shot: Dictionary, victim: Dictionary = {}) -> bool:
	if shot.rebounds <= 0 or shot.life <= 0.0: return false
	if victim.is_empty(): victim = run.target(shot.pos, shot.seek_radius, shot.hit)
	if victim.is_empty(): return false
	_rebound(run, shot, run._shot_direction(shot.pos, victim.pos))
	return true

static func rebound_from_wall(run, shot: Dictionary, start: Vector2, finish: Vector2, attempted: Vector2) -> bool:
	var hit: Dictionary = run.cave.wall_hit(start, attempted)
	var normal: Vector2 = hit.get("normal", -Vector2(shot.velocity).normalized())
	var axis = Vector2(shot.velocity).normalized().bounce(normal)
	var rebounds: bool = shot.rebounds > 0 and shot.life > 0.0 and not hit.is_empty() \
		and run.line_clear(finish, finish + axis * 9.0)
	var radius: float = shot.splash_radius * (.79 if shot.rank == 4 else .60)
	if shot.rank == 4:
		run._blast_damage(finish, radius, shot.damage * .54 * run.projectile_contact_factor(shot), "neutral", -1, "gel_glob")
	_splash(run, finish, axis, radius, "gel_glob", .31, shot.rank)
	if rebounds: _rebound(run, shot, axis)
	return rebounds

static func _rebound(run, shot: Dictionary, axis: Vector2):
	run._keep_impact_trail(shot, run.view_rect().grow(80.0))
	shot.path = PackedVector2Array([shot.pos])
	shot.rebounds -= 1
	shot.velocity = axis * maxf(380.0, Vector2(shot.velocity).length() * .83)
	if not shot.has("penetration_rank"):
		shot.damage *= .86 if shot.rank == 4 else .78
		shot.pierce = 0

static func glob_grade(shot: Dictionary) -> int:
	return clampi(int(shot.get("glob_grade", shot.get("visual_rank", 1))), 1, Catalog.MAX_LEVEL)

static func glob_hop_height(grade: int) -> float:
	return 76.0 + grade * 4.1

static func _plan_glob_hop(run, shot: Dictionary, started: float) -> void:
	var from: Vector2 = shot.pos
	var target: Dictionary = shot.glob_target
	if target.hp <= 0.0 or not run.line_clear(from, target.pos):
		var next: Dictionary = run.target(from, shot.seek_radius)
		if next.is_empty(): next = run._target_nest(from, shot.seek_radius)
		if not next.is_empty():
			target = next
			shot.glob_target = target
	var goal: Vector2 = run.clip_to_cave(from, from.lerp(target.pos, 1.0 / int(shot.glob_hops_left)))
	var duration := clampf(from.distance_to(goal) / 440.0, .29, .41)
	shot.glob_from = from
	shot.glob_goal = goal
	shot.glob_started = started
	shot.glob_duration = duration
	shot.velocity = run._shot_direction(from, goal) * maxf(1.0, from.distance_to(goal) / duration)

static func _glob_phase(shot: Dictionary, clock: float) -> float:
	return clampf((clock - float(shot.glob_started)) / float(shot.glob_duration), 0.0, 1.0)

static func glob_motion(shot: Dictionary, clock: float) -> Vector3:
	var phase := _glob_phase(shot, clock)
	var height := glob_hop_height(glob_grade(shot)) * 4.0 * phase * (1.0 - phase)
	var squeeze := .82 * maxf(1.0 - smoothstep(0.0, .12, phase), smoothstep(.92, 1.0, phase))
	return Vector3(height, squeeze, phase)

static func advance_glob(run, shot: Dictionary, dt: float, visible: Rect2) -> bool:
	shot.life -= dt
	var final: bool = shot.glob_hops_left == 1
	var from: Vector2 = shot.glob_from
	var target: Dictionary = shot.glob_target
	if final and target.hp > 0.0 and run.line_clear(from, target.pos):
		shot.glob_goal = target.pos
	var phase := _glob_phase(shot, run.elapsed)
	run._record_friendly_path(shot, from.lerp(shot.glob_goal, phase), visible)
	if phase < 1.0: return false
	_land_glob(run, shot, final, dt)
	shot.glob_hops_left -= 1
	# The next arc starts on the actual contact tick, with its foot still at the landing point.
	if not final: _plan_glob_hop(run, shot, run.elapsed)
	return final

static func _land_glob(run, shot: Dictionary, final: bool, dt: float) -> void:
	var at: Vector2 = shot.pos
	var axis: Vector2 = run._shot_direction(shot.glob_from, at)
	var target: Dictionary = shot.glob_target
	var grade := glob_grade(shot)
	var radius := float(shot.splash_radius) if final else 23.0 + grade * 1.55
	var damage := float(shot.damage) * (1.0 if final else GLOB_TAP_DAMAGE)
	if final and target.hp > 0.0 and run.links.get("gel_glob", "") == "lash_glob" \
			and target.get("gel_until", 0.0) > run.elapsed and Vector2(target.pos).distance_to(at) <= radius \
			and run.line_clear(at, target.pos):
		radius *= 1.48
		target.erase("gel_until")
		run._record_link_feedback("lash_glob", at, axis, "plague")
	# A clustered enemy can take one light hit on the route and a separate full hit at the end.
	var struck: Dictionary = {} if final else shot.hit
	for victim in run.nearby(at, radius, run.MAX_TARGET_RADIUS):
		if struck.has(victim.uid) or not run.line_clear(at, victim.pos): continue
		struck[victim.uid] = true
		var dealt: float = run.deal(victim, damage, "neutral", true, "gel_glob", at)
		if final and victim.uid == target.uid and dealt > 0.0: _slow(run, victim, .58)
	for core in run.nests:
		if core.hp <= 0.0 or struck.has(core.uid) or at.distance_to(core.pos) >= radius + 24.0 \
				or not run.line_clear(at, core.pos): continue
		if run.damage_nest(core, damage) > 0.0: struck[core.uid] = true
	if not run.view_rect().grow(radius).has_point(at): return
	var duration := .17 if final else .14
	run.emit_fx("gel_glob_land", at, at + axis, radius, Catalog.ELEMENT_COLORS.water, duration, "gel_glob")
	var effect: Dictionary = run.effects.back()
	effect.life += dt # Compensate for aging new effects at the end of this tick.
	effect.merge({"glob_grade": grade, "glob_final": final, "glob_landed_at": run.elapsed})

static func land_magma(run, shot: Dictionary, point: Vector2):
	var radius: float = shot.blast_radius
	var life = 1.60 + shot.rank * .34
	var magma_rank: int = shot.get("magma_rank", shot.rank)
	run._blast_damage(point, radius, shot.damage, "neutral", -1, "magma_lob")
	run.zones.append({"pos": point, "radius": radius * .84, "life": life, "total": life, "tick": .18,
		"damage": shot.pool_damage, "hostile": false, "magma": true, "angle": Vector2(shot.velocity).angle(), "rank": shot.rank,
		"magma_rank": magma_rank,
		"eruption_at": run.elapsed + .52 if shot.rank == 4 else INF, "eruption_damage": float(shot.damage) * .73})
	var pool: Dictionary = run.zones.back()
	if shot.has("claw_magma_edge"): pool.claw_magma_edge = shot.claw_magma_edge
	if shot.has("mount_uid"): pool.mount_uid = shot.mount_uid
	if shot.has("item_uid"): pool.item_uid = shot.item_uid
	_splash(run, point, Vector2(shot.velocity).normalized(), radius, "magma_lob", .53, shot.rank, magma_rank)

static func update_magma(run, zone: Dictionary):
	if run.elapsed >= zone.eruption_at:
		zone.eruption_at = INF
		zone.radius *= 1.36
		run._blast_damage(zone.pos, zone.radius, zone.eruption_damage, "neutral", -1, "magma_lob")
		_splash(run, zone.pos, Vector2.from_angle(zone.angle), zone.radius, "magma_lob", .64, 4, zone.get("magma_rank", 4), true)
	if zone.tick > 0.0: return
	zone.tick = .40
	for victim in run.nearby(zone.pos, zone.radius, 66.0):
		if run.line_clear(zone.pos, victim.pos): run.deal(victim, zone.damage, "dot", false, "magma_lob")
	for core in run.nests:
		if core.hp > 0.0 and Vector2(core.pos).distance_to(zone.pos) <= zone.radius + 24.0 and run.line_clear(zone.pos, core.pos):
			run.damage_nest(core, zone.damage)

static func _wet_water(run, shot: Dictionary, at: Vector2, axis: Vector2, radius: float) -> void:
	if not run.convoy_attacks or not run.view_rect().grow(radius * 3.0).has_point(at): return
	var source: String = shot.source_weapon
	var kind := source + "_wet"
	if axis.is_zero_approx(): axis = shot.get("curve_axis", Vector2.RIGHT)
	var cave = run.cave
	if cave != null and cave.wall_blocked(at, 7.0):
		# A clipped throw hits at the wall edge. Move the wash along the open floor.
		at = run.clip_to_cave(at, at + axis * 11.0)
	var wash_radius := _fit_wet_mark(cave, at, radius)
	if wash_radius == 0.0: return
	for effect in run.effects:
		if effect.kind == kind and effect.total - effect.life < .13 \
				and effect.radius >= wash_radius and at.distance_squared_to(effect.pos) < 110.0:
			return
	var scatter := RandomNumberGenerator.new()
	scatter.seed = hash([at, shot.born, shot.get("sickle_grade", glob_grade(shot))])
	# A footprint stores its ground position, radius and delay from the impact.
	var marks := PackedVector4Array([Vector4(at.x, at.y, wash_radius, .018)])
	for i in 6:
		var ray := axis.rotated(lerpf(-1.62, 1.62, float(i) / 5.0) + scatter.randf_range(-.24, .24))
		var spot: Vector2 = run.clip_to_cave(at, at + ray * wash_radius * scatter.randf_range(.91, 1.83))
		if at.distance_squared_to(spot) < pow(wash_radius * .70, 2.0): continue
		var spot_radius := _fit_wet_mark(cave, spot, wash_radius * scatter.randf_range(.14, .32))
		if spot_radius > 0.0:
			marks.append(Vector4(spot.x, spot.y, spot_radius, .095 + i * .026 + scatter.randf_range(0.0, .055)))
	run.emit_fx(kind, at, at + axis, wash_radius, Catalog.ELEMENT_COLORS.water, WET_STREAK_LIFE, source)
	run.effects.back().merge({"wet_marks": marks, "wet_seed": scatter.randf()})

static func _fit_wet_mark(cave, at: Vector2, radius: float) -> float:
	if cave == null: return radius
	for scale: float in [1.0, .65, .40]:
		var fitted := radius * scale
		if not cave.wall_blocked(at, fitted): return fitted
	return 0.0

static func _splash(run, at: Vector2, axis: Vector2, radius: float, source: String, life: float, rank: int,
		magma_rank := 0, eruption := false) -> Dictionary:
	if run.view_rect().grow(radius).has_point(at):
		run.emit_fx("elemental_splash", at, at + axis, radius, Catalog.ELEMENT_COLORS[Catalog.attack_element(source)], life, source)
		var effect: Dictionary = run.effects.back()
		effect.rank = rank
		if magma_rank > 0:
			effect.magma_rank = magma_rank
			effect.magma_eruption = eruption
		return effect
	return {}

static func _can_push(victim: Dictionary) -> bool:
	return victim.kind in ["grunt", "runner", "shooter"]

static func _slow(run, victim: Dictionary, duration: float):
	victim.gel_slow_until = maxf(float(victim.get("gel_slow_until", 0.0)), run.elapsed + duration)
