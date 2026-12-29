extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const SunMissile = preload("res://scripts/rogue/rogue_sun_missile.gd")
const MirrorMissile = preload("res://scripts/rogue/rogue_mirror_missile.gd")
const SentryPod = preload("res://scripts/rogue/rogue_sentry_pod.gd")
const PulseEscort = preload("res://scripts/rogue/rogue_pulse_escort.gd")
const GuardBarrier = preload("res://scripts/rogue/rogue_guard_barrier.gd")
const WindBoomerang = preload("res://scripts/rogue/rogue_wind_boomerang.gd")
const RovingWind = preload("res://scripts/rogue/rogue_roving_wind.gd")
const WindSummon = preload("res://scripts/rogue/rogue_slipstream.gd")
const WindShear = preload("res://scripts/rogue/rogue_wind_shear.gd")
const SPECS = {
	"fault_spines": [1.40, 465.0, 47.0], "stone_roller": [1.29, 506.0, 53.0],
	"shale_pit": [2.05, 428.0, 33.0], "basalt_guard": [1.63, 390.0, 72.0],
	"hook_gust": [1.05, 498.0, 60.0], "roving_eye": [1.98, 430.0, 34.0],
	"slipstream": [1.16, 376.0, 86.0], "pinch_kites": [1.39, 460.0, 58.0],
	"sun_lance": [1.49, 530.0, 95.0], "mirror_ray": [1.46, 546.0, 91.0],
	"vigil_mine": [1.70, 440.0, 104.0], "sanctuary": [2.18, 284.0, 38.0],
	"halochakram": [1.92, 460.0, 45.0], "wraith_hook": [1.29, 445.0, 77.0],
	"shade_nest": [2.00, 490.0, 43.0], "ossuary_mark": [1.78, 500.0, 51.0],
	"rattle_chain": [1.99, 455.0, 46.0],
}
const RANK_DAMAGE = [1.0, 1.24, 1.61, 2.10]
const RANK_CADENCE = [1.0, .96, .91, .85]
const SHOT_SCALE = [1.0, 1.17, 1.42, 1.75]
const INK_FAMILIES = {"earth": "blade", "wind": "storm", "holy": "storm", "undead": "brood"}
const SUN_IMPACT_INTERVAL := .25
const MIRROR_FOLLOW_DAMAGE := .81

var fields: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var link_clock: Dictionary = {}
var wake = PackedVector2Array()
var wake_at = 0.0
var spirit_volley: WindSummon
var _mirror_tube_ready := -INF

func clear():
	fields.clear()
	pending.clear()
	link_clock.clear()
	wake.clear()
	wake_at = 0.0
	_mirror_tube_ready = -INF
	if spirit_volley != null:
		spirit_volley.cancel(spirit_volley.started)
		spirit_volley = null

func active() -> bool:
	return not fields.is_empty() or not pending.is_empty() or not wake.is_empty() or spirit_volley != null

static func cadence(id: String, rank: int) -> float:
	return SPECS[id][0] * RANK_CADENCE[rank - 1]

func update(run, dt: float):
	if spirit_volley != null: _update_spirits(run, dt)
	if not run.convoy_attacks and run.lv("slipstream") > 0:
		if wake.is_empty() or wake[-1].distance_squared_to(run.pos) > 180.0 * 180.0:
			wake = PackedVector2Array([run.pos])
		if wake[-1].distance_squared_to(run.pos) > 12.0 * 12.0:
			wake.append(run.pos)
			if wake.size() > 24: wake.remove_at(0)
			wake_at = run.elapsed
		elif run.elapsed - wake_at > .45:
			wake = PackedVector2Array([run.pos])
	else:
		wake.clear()
	var next_mirror := _queued_mirror()
	for i in range(pending.size() - 1, -1, -1):
		var action = pending[i]
		if action.has("mirror"):
			var flight: MirrorMissile = action.mirror
			if run.lv(action.id) <= 0:
				pending.remove_at(i)
				continue
			if flight.path.is_empty():
				if flight != next_mirror or run.elapsed < maxf(flight.launch_at, _mirror_tube_ready): continue
				_mirror_tube_ready = run.elapsed + flight.launch_interval
			if _advance_mirror(run, flight, action.damage, dt): pending.remove_at(i)
			continue
		var missile: SunMissile = action.get("missile")
		if missile != null:
			if not missile.advance(run, dt): continue
			action.at = missile.position
		elif action.due > run.elapsed:
			continue
		pending.remove_at(i)
		if run.lv(action.id) == 0 and not Catalog.LINKS.has(action.id): continue
		if missile != null and is_inf(missile.arrived_at): continue
		if action.get("cross_slash", false):
			_cross_slash(run, action, true)
		elif action.has("gust_grade"):
			var origin: Vector2 = run.cast_origin(action.id)
			var focus: Dictionary = action.focus
			if focus.hp <= 0.0:
				var next: Dictionary = run.target(origin, SPECS[action.id][1] + (action.rank - 1) * 32.0)
				if not next.is_empty(): focus = next
			_launch_gust(run, action.id, action.rank, origin, focus, run._shot_direction(origin, focus.pos),
				action.side, action.damage, action.gust_grade, true)
		elif action.has("vortex_grade"):
			var origin: Vector2 = run.cast_origin(action.id)
			var earlier: Dictionary = action.focus
			var excluded := {}
			excluded[earlier.uid] = true
			var reach: float = SPECS[action.id][1] + (action.rank - 1) * 32.0
			var focus: Dictionary = run.target(origin, reach, excluded)
			if focus.is_empty(): focus = earlier
			_launch_eye(run, action.rank, origin, focus, action.damage, action.vortex_grade, action.side, true)
		elif action.has("path"):
			_cut(run, action.id, action.rank, action.shape, action.path, action.radius, action.damage, action.force)
		else:
			_burst(run, action.id, action.rank, action.shape, action.at, action.radius, action.damage,
				action.force, action.get("spine", {}), missile)
	for i in range(fields.size() - 1, -1, -1):
		var field = fields[i]
		if field.has("escort_wings"):
			if run.lv(field.id) == 0 or _advance_escort(run, field, field.escort_wings):
				fields.remove_at(i)
			continue
		field.left -= dt
		var ejecting: bool = field.has("pod") and is_finite(field.pod.triggered_at)
		if run.lv(field.id) == 0 or (field.left <= 0.0 and not ejecting):
			fields.remove_at(i)
			continue
		if field.id == "ossuary_mark" and field.focus.hp <= 0.0:
			_transfer_mark(run, field)
			fields.remove_at(i)
			continue
		_move_field(run, field, dt)
		if field.next > run.elapsed: continue
		_pulse(run, field)

func cast(run, id: String, rank: int, dash: bool = false) -> bool:
	var summon: bool = run.convoy_attacks and id == WindSummon.ID
	if summon and spirit_volley != null: return false
	var origin: Vector2 = run.pos if summon else run.cast_origin(id)
	var reach: float = SPECS[id][1] + (rank - 1) * 32.0
	var nest_target := id != "basalt_guard"
	var focus: Dictionary = run.attack_target(id, origin, reach, {}, id in ["sun_lance", "ossuary_mark"], Vector2.ZERO, nest_target)
	if focus.is_empty() and (nest_target or not run.combat_overhaul): focus = run.attack_nest_target(id, origin, reach)
	if focus.is_empty() and (run.combat_overhaul or not (id == WindSummon.ID and dash and not summon)): return false
	var goal: Vector2 = focus.get("pos", origin + Vector2(run.dash_axis) * 130.0)
	var axis: Vector2 = run._shot_direction(origin, goal)
	var amount: float = SPECS[id][2] * RANK_DAMAGE[rank - 1] * run.organ_damage_scale(id, rank)
	var index = rank - 1
	match id:
		"fault_spines":
			var count: int = [3, 4, 5, 7][index]
			var art_rank := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
			var gap = maxf(47.0, (origin.distance_to(goal) - 44.0) / (count - 1))
			var last = origin
			for step in count:
				var at: Vector2 = run.clip_to_cave(origin, origin + axis * (44.0 + gap * step))
				if step > 0 and at.distance_squared_to(last) < 24.0 * 24.0: break
				var big = rank == 4 and step == count - 1
				_queue_area(run, id, rank, "spike", at, 49.0 + rank * 6.0 + (38.0 if big else 0.0),
					amount * (1.42 if big else 1.0), .036 + step * .076, 91.0,
					{"rank": art_rank, "from": last, "axis": axis, "step": step, "finisher": big})
				last = at
		"stone_roller":
			var speed = 367.0 + rank * 20.0
			var grade: int = run.lv(id)
			if run.convoy_attacks: speed = 328.0 + (rank - 1) * 6.0 - (grade - rank) * 2.5
			var shot := _launch(run, id, rank, origin, axis, speed, reach / speed, amount, 1 + rank,
				15.0 + rank * 4.0)
			shot.roller_grade = grade
		"shale_pit":
			var pulses: int = [2, 3, 3, 4][index]
			var field = _add_field(run, id, rank, goal, axis, 76.0 + rank * 13.0, amount, pulses * .43 + .22, .14)
			field.pulses = pulses
			field.pit_grade = clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
		"basalt_guard":
			_raise_guard(run, id, rank, goal, amount)
		"hook_gust":
			var turns = 2 if rank == 4 else 1
			var grade := clampi(run.lv(id), rank, Catalog.MAX_LEVEL) if run.convoy_attacks else 0
			for turn in turns:
				var side: float = (-1.0 if int(run.metric.casts.get(id, 0)) % 2 == 0 else 1.0) * (1.0 if turn == 0 else -1.0)
				if grade > 0 and turn == 1:
					pending.append({"id": id, "rank": rank, "gust_grade": grade, "focus": focus,
						"side": side, "damage": amount, "due": run.elapsed + .25 + (grade - 4) * .012})
				else:
					_launch_gust(run, id, rank, origin, focus, axis, side, amount, grade)
		"roving_eye":
			if run.convoy_attacks:
				var grade := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
				var hand := 1.0 if int(run.metric.casts.get(id, 0)) % 2 == 0 else -1.0
				_launch_eye(run, rank, origin, focus, amount, grade, hand)
				if rank == 4:
					pending.append({"id": id, "rank": rank, "vortex_grade": grade, "focus": focus,
						"side": -hand, "damage": amount * .69, "due": run.elapsed + .26 + (grade - 4) * .01})
			else:
				for i in (2 if rank == 4 else 1):
					var start: Vector2 = run.clip_to_cave(origin, origin.lerp(goal, .67) + axis.orthogonal() * (-66.0 if i > 0 else 0.0))
					var field = _add_field(run, id, rank, start, axis.rotated(-.74 if i > 0 else .17), 53.0 + rank * 10.0,
						amount * (.69 if i > 0 else 1.0), 1.12 + rank * .22, .075)
					field.speed = 173.0 + rank * 22.0
		"slipstream":
			if summon:
				var grade := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
				var hand := -1.0 if int(run.metric.casts.get(id, 0)) % 2 == 0 else 1.0
				spirit_volley = WindSummon.new(run.elapsed, grade, origin, axis, focus, reach, amount, rank == 4, hand)
				run.emit_fx(WindSummon.VISUAL, origin, goal, 42.0, Color("ddffe4"), spirit_volley.lifetime(), id)
				run.effects.back().spirits = spirit_volley
			else:
				_cast_wake(run, id, rank, origin, goal, axis, amount, dash)
		"pinch_kites":
			if run.convoy_attacks:
				var grade := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
				var cut := {"id": id, "rank": rank, "grade": grade, "damage": amount, "at": goal, "axis": axis,
					"lift": clampf(float(focus.get("radius", 22.0)) * .68 + 18.0, 29.0, 47.0),
					"cross_slash": true, "due": run.elapsed + WindShear.FOLLOW_DELAY}
				_cross_slash(run, cut, false)
				pending.append(cut)
			else:
				var wing = axis.orthogonal() * (67.0 + rank * 12.0)
				for side in [-1.0, 1.0]:
					var flare: Vector2 = run.clip_to_cave(goal, origin.lerp(goal, .43) + wing * side)
					var bow: Vector2 = run.clip_to_cave(goal, flare.lerp(goal, .50) + axis * (34.0 + rank * 6.0))
					var course = PackedVector2Array()
					for i in 7:
						var u = float(i) / 6.0
						course.append(flare.lerp(bow, u).lerp(bow.lerp(goal, u), u))
					course.append(goal + course[-2].direction_to(goal) * (54.0 + rank * 6.0))
					_queue_path(run, id, rank, "crosswind", course, 15.0 + rank * 3.8, amount, .095, 104.0)
				if rank == 4: _queue_area(run, id, rank, "gust", goal, 101.0, amount * .92, .23, 153.0)
		"sun_lance":
			_cast_sun_lance(run, rank, origin, focus, axis, amount)
		MirrorMissile.ID:
			if run.convoy_attacks:
				if _queued_mirror() != null: return false
				_cast_mirrors(run, rank, origin, focus, amount)
			else:
				for i in (2 if rank == 4 else 1):
					var span = axis.orthogonal() * (-1.0 if i > 0 else 1.0) * (65.0 + rank * 16.0)
					var mirror: Vector2 = run.clip_to_cave(origin, origin.lerp(goal, .50) + span)
					var end: Vector2 = goal + mirror.direction_to(goal) * (45.0 + rank * 33.0)
					_queue_path(run, id, rank, "ray", PackedVector2Array([origin, mirror, end]),
						13.0 + rank * 4.0, amount * (1.0 if i == 0 else .81), .10 + .15 * i)
		SentryPod.ID:
			var radius := 62.0 + rank * 11.0
			var field: Dictionary
			if run.convoy_attacks:
				var grade := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
				var pod := SentryPod.new(run, grade, origin, goal, axis)
				var delay: float = pod.armed_at - run.elapsed
				field = _add_field(run, id, rank, pod.site, axis, radius + (grade - rank) * 2.0, amount, delay + 3.0, delay)
				field.pod = pod
			else:
				field = _add_field(run, id, rank, goal, axis, radius, amount, 3.20, .37 - rank * .04)
			field.charges = 2 if rank == 4 else 1
		PulseEscort.ID:
			var pulses: int = [2, 3, 3, 4][index]
			var radius := 95.0 + rank * 19.0
			var field: Dictionary
			if run.convoy_attacks:
				var grade := clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
				radius += (grade - rank) * 2.6
				var wings := PulseEscort.new(run, grade, rank, origin, goal, axis, pulses, radius)
				field = _add_field(run, id, rank, origin, axis, radius, amount, wings.ends_at() - run.elapsed, INF)
				field.escort_wings = wings
			else:
				field = _add_field(run, id, rank, origin, axis, radius, amount, pulses * .34 + .23, .095)
				field.pulses = pulses
				_queue_path(run, id, rank, "ray", PackedVector2Array([origin, goal]), 12.0 + rank * 3.0, amount * .61, .075)
			field.healed = false
		"halochakram":
			var field = _add_field(run, id, rank, goal, axis, 44.0 + rank * 6.0, amount, 1.21 + rank * .15, .075)
			field.focus = focus
			field.pulses = 3 + int(rank >= 3) + int(rank == 4)
			field.discs = [1, 1, 2, 3][index]
		"wraith_hook":
			if rank == 4:
				for side in [-1.0, 1.0]:
					var start: Vector2 = run.clip_to_cave(origin, origin + axis.orthogonal() * 48.0 * side)
					_queue_path(run, id, rank, "hook", PackedVector2Array([start, goal + axis * 37.0]),
						19.0, amount * .73, .05, -221.0)
				_queue_path(run, id, rank, "hook", PackedVector2Array([origin, goal + axis * 46.0]),
					24.0, amount * .88, .23, -262.0)
			else:
				_queue_path(run, id, rank, "hook", PackedVector2Array([origin, goal + axis * (28.0 + rank * 15.0)]),
					10.0 + rank * 4.0, amount, .06, -142.0 - rank * 27.0)
		"shade_nest":
			for i in (2 if rank == 4 else 1):
				var side = axis.orthogonal() * (-1.0 if i > 0 else 1.0) * (64.0 if rank == 4 else 18.0)
				var at: Vector2 = run.clip_to_cave(origin, origin.lerp(goal, .36) + side)
				var field = _add_field(run, id, rank, at, axis, 270.0 + rank * 39.0,
					amount * (.77 if i > 0 else 1.0), 1.09 + rank * .20, .13 + i * .13)
				field.rounds = 2 + rank
		"ossuary_mark":
			return _cast_marks(run, id, rank, origin, reach, amount)
		"rattle_chain":
			var field = _add_field(run, id, rank, goal, axis, 78.0 + rank * 14.0, amount, 1.19 + rank * .25, .055)
			var vertices = PackedVector2Array()
			for side in [-1.0, 1.0]:
				vertices.append(run.clip_to_cave(goal, goal + axis.orthogonal() * field.radius * side))
			if rank == 4:
				vertices.append(run.clip_to_cave(goal, goal - axis * field.radius * 1.24))
				vertices.append(vertices[0])
			field.path = vertices
	return true

func _launch_gust(run, id: String, rank: int, origin: Vector2, focus: Dictionary, axis: Vector2, side: float,
		amount: float, grade: int, followup := false):
	if grade > 0:
		var flight := WindBoomerang.new(run, origin, focus, axis, grade, side, followup)
		var blade := _launch(run, id, rank, origin, flight.departure, 425.0, flight.duration() + .09,
			amount, rank + 1, 10.0 + rank * 2.0)
		blade.wind_boomerang = flight
		return

	var goal: Vector2 = focus.pos
	var lateral := axis.orthogonal() * (54.0 + rank * 13.0) * side
	var a: Vector2 = run.clip_to_cave(origin, origin.lerp(goal, .27) + lateral)
	var b: Vector2 = run.clip_to_cave(goal, origin.lerp(goal, .74) + lateral * .78)
	var speed := 554.0 + rank * 42.0
	var shot := _launch(run, id, rank, origin, run._shot_direction(origin, a), speed,
		1.34, amount, rank + 1, 10.0 + rank * 2.0)
	shot.gust_curve = {"a": a, "b": b, "goal": goal, "focus": focus, "time": 0.0,
		"duration": clampf(origin.distance_to(goal) / speed + .12, .23, .68)}
	shot.trail = 120.0 + rank * 17.0

static func gust_destination(run, shot: Dictionary, dt: float) -> Vector2:
	var curve: Dictionary = shot.gust_curve
	curve.time += dt
	var progress = clampf(curve.time / curve.duration, 0.0, 1.0)
	var focus: Dictionary = curve.focus
	if focus.hp > 0.0 and not Vector2(curve.goal).is_equal_approx(focus.pos):
		var next: Vector2 = Vector2(curve.goal).move_toward(focus.pos, dt * 285.0)
		if run.line_clear(curve.b, next):
			curve.b += (next - Vector2(curve.goal)) * .65
			curve.goal = next
	var origin: Vector2 = shot.origin
	var goal := origin.bezier_interpolate(curve.a, curve.b, curve.goal, progress)
	var tangent := Vector2(shot.pos).direction_to(goal)
	if tangent != Vector2.ZERO: shot.velocity = tangent * Vector2(shot.velocity).length()
	if progress >= 1.0: shot.erase("gust_curve")
	return goal

func _launch_eye(run, rank: int, origin: Vector2, focus: Dictionary, amount: float,
		grade: int, hand: float, followup := false) -> void:
	var axis: Vector2 = run._shot_direction(origin, focus.pos)
	var vortex := RovingWind.new(run, origin, focus.pos, axis, grade, hand, followup)
	var field := _add_field(run, RovingWind.ID, rank, origin, axis, 53.0 + rank * 10.0,
		amount, vortex.launch_time + 1.12 + rank * .22, vortex.launch_time + .075)
	field.focus = focus
	field.vortex = vortex

func _cast_wake(run, id: String, rank: int, origin: Vector2, goal: Vector2, axis: Vector2, amount: float, dash: bool):
	var route = PackedVector2Array()
	if dash:
		var front: Vector2 = run.clip_to_cave(run.pos, Vector2(run.pos) + Vector2(run.dash_axis) * (223.0 + rank * 30.0))
		route = PackedVector2Array([run.pos, front])
	elif wake.size() >= 3 and run.elapsed - wake_at < .30:
		var steps = mini(wake.size(), 5 + rank * 4)
		for i in range(steps):
			route.append(wake[wake.size() - 1 - i])
		if not run.line_clear(origin, route[0]): route.clear()
	if route.size() < 2:
		var front := goal + axis * (23.0 + rank * 14.0)
		route = PackedVector2Array([origin, front])
	var width = 18.0 + rank * 5.0
	var damage = amount * (1.25 if dash else 1.0)
	_queue_path(run, id, rank, "wake", route, width, damage, .037, 94.0)
	if rank == 4:
		var returning = route.duplicate()
		returning.reverse()
		_queue_path(run, id, rank, "wake", returning, width * 1.19, damage * .78, .21, 128.0)

func _update_spirits(run, dt: float) -> void:
	if run.lv(WindSummon.ID) <= 0:
		spirit_volley.cancel(run.elapsed)
		spirit_volley = null
		return
	var hits := spirit_volley.advance(run, dt)
	var victim := spirit_volley.focus
	for spirit in hits:
		if victim.hp <= 0.0: break
		var direction := Vector2(spirit.direction.x, spirit.direction.z).normalized()
		var strong := spirit_volley.is_finisher(spirit)
		var amount := spirit_volley.damage(spirit)
		var damage := _strike(run, WindSummon.ID, victim, spirit.position, direction, amount,
			48.0 if strong else 0.0, run.convoy_attacks)
		if damage > 0.0 and run.convoy_attacks and run.view_rect().grow(70.0).has_point(spirit.position):
			var radius := clampf(float(victim.radius) * .86, 15.0, 27.0)
			run.emit_fx(WindSummon.CONTACT, spirit.position, spirit.position + direction,
				radius * (1.24 if strong else 1.0), Color("fbffd1"), .265 if strong else .215, WindSummon.ID)
			run.effects.back().merge({"height": spirit.height, "strong": strong})
	if spirit_volley.remaining == 0: spirit_volley = null

func _raise_guard(run, id: String, rank: int, goal: Vector2, amount: float):
	var head: Vector2 = run.pos
	var axis: Vector2 = run._shot_direction(head, goal)
	var setback = clampf(head.distance_to(goal), 46.0, 102.0 + rank * 11.0)
	var at: Vector2 = run.clip_to_cave(head, head + axis * setback)
	var side = axis.orthogonal() * (53.0 + rank * 20.0)
	var face = PackedVector2Array()
	for i in 9:
		var lane = float(i) * .25 - 1.0
		var point = at + side * lane - axis * (lane * lane) * (25.0 + rank * 6.0)
		face.append(run.clip_to_cave(at, point))
	var field = _add_field(run, id, rank, at, axis, side.length(), amount, .78 + rank * .25, INF)
	field.path = face
	field.guard_grade = clampi(run.lv(id), rank, Catalog.MAX_LEVEL)
	field.plates = [1, 2, 2, 3][rank - 1]
	field.capacity = [1, 2, 3, 5][rank - 1]
	field.blocks = field.capacity
	field.blocked_at = -INF
	_cut(run, id, rank, "guard_raise", face, 22.0 + rank * 6.0, amount, 144.0)
	_queue_area(run, id, rank, "guard_thump", at, 62.0 + rank * 18.0, amount * .64, .13, 117.0)

func first_barrier(start: Vector2, finish: Vector2) -> Dictionary:
	var nearest = {}
	var distance = INF
	for field in fields:
		if field.id != "basalt_guard" or field.blocks <= 0: continue
		var path: PackedVector2Array = field.path
		for i in range(1, path.size()):
			var point = Geometry2D.segment_intersects_segment(start, finish, path[i - 1], path[i])
			if point == null: continue
			var gap = start.distance_squared_to(point)
			if gap >= distance: continue
			distance = gap
			nearest = {"field": field, "pos": point}
	return nearest

func first_monster_barrier(start: Vector2, finish: Vector2, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var earliest := INF
	for field in fields:
		if field.id != "basalt_guard" or field.blocks <= 0 or field.left <= 0.0: continue
		var barrier: GuardBarrier = field.get("guard_barrier")
		if barrier == null:
			barrier = GuardBarrier.new(field.path, GuardBarrier.half_depth_at(field.get("guard_grade", field.rank)))
			field.guard_barrier = barrier
		var time := barrier.hit_time(start, finish, radius)
		if time >= earliest: continue
		earliest = time
		best = {"field": field, "time": time}
	return best

func monster_barrier_at(born: float) -> GuardBarrier:
	for field in fields:
		if field.id == "basalt_guard" and field.born == born and field.blocks > 0 and field.left > 0.0:
			return field.get("guard_barrier")
	return null

func block(run, impact: Dictionary):
	var field: Dictionary = impact.field
	field.blocks -= 1
	field.blocked_at = run.elapsed
	var shock: Vector2 = impact.pos + Vector2(field.axis) * 52.0
	_fx(run, field.id, field.rank, "guard_shatter" if field.blocks == 0 else "guard_block",
		impact.pos, shock, 44.0 + field.rank * 5.0, .38)
	if field.rank == 4 and not field.get("returned", false):
		field.returned = true
		_burst(run, field.id, 4, "guard_wave", impact.pos, 111.0, field.damage * .82, 155.0)
	if field.blocks == 0: field.left = minf(field.left, .35)

func _cast_marks(run, id: String, rank: int, origin: Vector2, reach: float, amount: float) -> bool:
	var excluded = {}
	for field in fields:
		if field.id == id: excluded[field.focus.uid] = true
	var made = false
	for i in (2 if rank == 4 else 1):
		var victim: Dictionary = run.attack_target(id, origin, reach, excluded, true, Vector2.ZERO, true)
		if victim.is_empty(): break
		excluded[victim.uid] = true
		if victim.kind == "nest":
			_burst(run, id, rank, "bone", victim.pos, 58.0 + rank * 7.0, amount * 1.50)
			made = true
			continue
		var field = _add_field(run, id, rank, victim.pos, Vector2.RIGHT, 46.0 + rank * 9.0, amount,
			1.09 + rank * .31, .045)
		field.focus = victim
		field.jumps = [1, 2, 2, 3][rank - 1]
		made = true
	if not made and run.attack_target(id, origin, reach).is_empty():
		var core: Dictionary = run.attack_nest_target(id, origin, reach)
		if not core.is_empty():
			_burst(run, id, rank, "bone", core.pos, 58.0 + rank * 7.0, amount * 1.50)
			return true
	return made

func _transfer_mark(run, field: Dictionary):
	var at: Vector2 = field.focus.pos
	_burst(run, field.id, field.rank, "bone", at, field.radius, field.damage * 1.11)
	if field.jumps <= 0: return
	var excluded = {field.focus.uid: true}
	for other in fields:
		if other.id == field.id: excluded[other.focus.uid] = true
	var next: Dictionary = run.target(at, field.radius * 2.60, excluded)
	if next.is_empty(): return
	var child = _add_field(run, field.id, field.rank, next.pos, field.axis, field.radius,
		field.damage * .88, 1.06 + .15 * field.rank, .095)
	child.focus = next
	child.jumps = field.jumps - 1
	var jump = _fx(run, field.id, field.rank, "chain", at, next.pos, 13.0 + field.rank * 3.0, .26)
	if not jump.is_empty(): jump.path = PackedVector2Array([at, next.pos])

func _move_field(run, field: Dictionary, dt: float):
	match field.id:
		"roving_eye":
			var vortex: RovingWind = field.get("vortex")
			if vortex != null:
				vortex.advance(run, field, dt)
				return
			var last: Vector2 = field.pos
			var aim: Vector2 = field.axis
			var focus: Dictionary = field.get("focus", {})
			if not focus.is_empty() and focus.hp > 0.0 and last.distance_to(focus.pos) > 34.0:
				aim = aim.rotated(clampf(aim.angle_to(last.direction_to(focus.pos)), -dt * 3.2, dt * 3.2))
			var ahead: Vector2 = last + aim * float(field.speed) * dt
			field.pos = run.clip_to_cave(last, ahead)
			if Vector2(field.pos).distance_squared_to(ahead) > 4.0: aim = aim.rotated(1.17)
			field.axis = aim
		"sanctuary": field.pos = run.cast_origin(field.id)
		"halochakram":
			if field.focus.hp > 0.0: field.pos = field.focus.pos
		"ossuary_mark": field.pos = field.focus.pos

func _pulse(run, field: Dictionary):
	var at: Vector2 = field.pos
	var amount: float = field.damage
	var radius: float = field.radius
	var id: String = field.id
	var rank: int = field.rank
	match id:
		"shale_pit":
			field.next = run.elapsed + .43
			field.pulses -= 1
			if field.pulses < 0: return
			field.pit_pulse_at = run.elapsed
			if rank == 4 and field.pulses == 0:
				field.pit_collapsed = true
				_burst(run, id, rank, "rock", at, radius * 1.27, amount * 1.87, 141.0)
			else:
				_burst(run, id, rank, "pit", at, radius, amount, -171.0 - rank * 13.0)
		"roving_eye":
			field.next = run.elapsed + .30
			var taken = {}
			for other in fields:
				if is_same(other, field) or other.id != id: continue
				var focus: Dictionary = other.get("focus", {})
				if not focus.is_empty(): taken[focus.uid] = true
			field.focus = run.target(at, 305.0, taken)
			if field.focus.is_empty() and not taken.is_empty(): field.focus = run.target(at, 305.0)
			var vortex: RovingWind = field.get("vortex")
			if vortex != null: vortex.pulse_at = run.elapsed
			_burst(run, id, rank, "gust", at, radius, amount, 127.0 + rank * 16.0)
		SentryPod.ID:
			if field.has("pod"):
				_pulse_pod(run, field, field.pod)
				return
			field.next = run.elapsed + .12
			if run.target(at, radius * .75).is_empty() and run._target_nest(at, radius * .8).is_empty(): return
			_burst(run, id, rank, "holy", at, radius, amount)
			field.charges -= 1
			if field.charges <= 0: field.left = 0.0
			else: field.next = run.elapsed + .58
		"sanctuary":
			field.next = run.elapsed + .34
			field.pulses -= 1
			if field.pulses < 0: return
			var final = rank == 4 and field.pulses == 0
			var hits = _burst(run, id, rank, "holy", at, radius * (1.20 if final else 1.0), amount, 61.0)
			if hits > 0 and not field.healed:
				run._recover(1.0 + .44 * rank)
				field.healed = true
			if hits > 0 and final: run._repair_organs(2.7, true)
		"halochakram":
			field.next = run.elapsed + [.34, .30, .28, .26][rank - 1]
			field.pulses -= 1
			if field.pulses < 0: return
			if rank == 4 and field.pulses == 0:
				_burst(run, id, rank, "holy", at, radius * 1.58, amount * 1.22)
				field.left = 0.0
				return
			for point in orbit_points(run, field):
				_burst(run, id, rank, "halo", point, radius, amount * (.71 if field.discs > 1 else 1.0))
		"shade_nest":
			field.next = run.elapsed + .32
			if field.rounds <= 0: return
			var focus: Dictionary = run.target(at, radius, {}, true)
			if focus.is_empty(): focus = run._target_nest(at, radius)
			if focus.is_empty(): return
			var aim: Vector2 = run._shot_direction(at, focus.pos)
			_launch(run, id, rank, at, aim, 680.0 + rank * 30.0, .68, amount, rank - 1, 8.0 + rank * 2.0)
			field.axis = aim
			field.rounds -= 1
		"ossuary_mark":
			field.next = run.elapsed + .39
			_strike(run, id, field.focus, at, Vector2.RIGHT, amount, 0.0)
			_fx(run, id, rank, "bone", at, at, 31.0 + rank * 5.0, .31)
		"rattle_chain":
			field.next = run.elapsed + .36
			_cut(run, id, rank, "chain", field.path, 12.0 + 4.0 * rank, amount)
		_: field.next = INF

func _advance_escort(run, field: Dictionary, wings: PulseEscort) -> bool:
	var clock: float = run.elapsed
	var mount: Vector2 = run.cast_origin(PulseEscort.ID)
	field.pos = mount
	if not wings.bolt_finished:
		var u := wings.bolt_progress(clock)
		var tip := wings.origin.lerp(wings.goal, u)
		for entry in run._swept_contacts(wings.bolt_contacts, wings.bolt_previous, tip):
			var victim: Dictionary = entry[1]
			wings.bolt_contacts.hit[victim.uid] = true
			_strike(run, PulseEscort.ID, victim, victim.pos, wings.axis, field.damage * .61, 0.0, run.convoy_attacks)
		wings.bolt_previous = tip
		wings.bolt_finished = u >= 1.0
		if wings.bolt_finished and not run.convoy_attacks:
			var ray := _fx(run, PulseEscort.ID, field.rank, "ray", wings.origin, wings.goal, wings.bolt_contacts.hit_radius, .16)
			if not ray.is_empty(): ray.path = PackedVector2Array([wings.origin, wings.goal])
	for wave in wings.waves:
		if wave.finished or clock < wave.due: continue
		if not wave.center.is_finite():
			var fraction := clampf((wave.due - wings.previous_time) / maxf(.00001, clock - wings.previous_time), 0.0, 1.0)
			wave.center = wings.previous_mount.lerp(mount, fraction) if run.line_clear(wings.previous_mount, mount) else mount
			var slot: int = run.body.module_index(PulseEscort.ID) if run.body != null else -1
			var heading: Vector2 = run.body.segment_pose(run.body.parts[slot].segment).direction if slot > 0 else run.facing
			wave.heading = heading.angle()
			if not run.convoy_attacks: _fx(run, PulseEscort.ID, field.rank, "holy", wave.center, wave.center, wave.reach, wave.duration)
		for victim in wave.contacts(run, clock):
			var axis := wave.center.direction_to(victim.pos)
			if _strike(run, PulseEscort.ID, victim, victim.pos, axis, field.damage, 61.0, run.convoy_attacks) <= 0.0: continue
			if not field.healed:
				field.healed = true
				if run.hp > 0.0: wings.recall(clock, victim.pos, run.pos)
			if wave.finisher and not wings.repair_spent:
				wings.repair_spent = true
				run._repair_organs(2.7, true)
	if is_finite(wings.return_started) and not wings.return_done:
		wings.trace_return(clock, run.pos)
		if clock >= wings.return_due:
			var before: float = run.hp
			run._recover(1.0 + .44 * field.rank)
			wings.actual_gain = run.hp - before
			wings.return_done = true
	wings.previous_time = clock
	wings.previous_mount = mount
	field.left = maxf(0.0, wings.ends_at() - clock)
	return field.left <= 0.0


func _pulse_pod(run, field: Dictionary, pod: SentryPod) -> void:
	if is_inf(pod.triggered_at):
		field.next = run.elapsed + .12
		if pod.senses_enemy(run, field.radius):
			pod.triggered_at = run.elapsed
			field.next = run.elapsed + SentryPod.EJECT_TIME
			field.left = maxf(field.left, SentryPod.EJECT_TIME + SentryPod.CLOSE_TIME)
		return

	pod.triggered_at = INF
	pod.burst_at = run.elapsed
	field.charges -= 1
	if run.convoy_attacks:
		if run.view_rect().grow(field.radius + 85.0).has_point(pod.site):
			run.emit_fx(SentryPod.BURST, pod.site, pod.site, field.radius, Color("ffd16a"), SentryPod.FLASH_TIME, SentryPod.ID)
			run.effects.back().pod = pod
		_damage_area(run, SentryPod.ID, pod.site, field.radius, field.damage, 0.0, true)
	else:
		_burst(run, SentryPod.ID, field.rank, "holy", pod.site, field.radius, field.damage)
	if field.charges == 0:
		field.next = INF
		field.left = SentryPod.CLOSE_TIME
	else:
		pod.armed_at = run.elapsed + SentryPod.RELOAD_TIME
		field.next = pod.armed_at

static func orbit_points(run, field: Dictionary) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var center: Vector2 = field.pos
	var radius = 29.0 + field.rank * 8.0
	if field.rank == 4 and field.pulses <= 1:
		radius *= smoothstep(0.0, .26, maxf(0.0, field.next - run.elapsed))
	for i in field.discs:
		var axis = Vector2.from_angle(run.elapsed * (2.7 + field.rank * .4) + TAU * float(i) / field.discs)
		points.append(run.clip_to_cave(center, center + axis * radius))
	return points

func _add_field(run, id: String, rank: int, at: Vector2, axis: Vector2, radius: float, damage: float,
		life: float, delay: float) -> Dictionary:
	var field = {"id": id, "rank": rank, "pos": at, "axis": axis, "radius": radius, "damage": damage,
		"left": life, "total": life, "born": run.elapsed, "next": run.elapsed + delay}
	fields.append(field)
	return field

func _queue_area(run, id: String, rank: int, shape: String, at: Vector2, radius: float, damage: float,
		delay: float, push: float = 0.0, spine: Dictionary = {}) -> void:
	var action := {"id": id, "rank": rank, "shape": shape, "at": at, "radius": radius, "damage": damage,
		"due": run.elapsed + delay, "force": push}
	if not spine.is_empty(): action.spine = spine
	pending.append(action)

func _cast_sun_lance(run, rank: int, origin: Vector2, focus: Dictionary, axis: Vector2, amount: float) -> void:
	const ID := "sun_lance"
	var strikes: int = [1, 1, 2, 3][rank - 1]
	var grade: int = run.lv(ID)
	var goal: Vector2 = focus.pos
	var route := RandomNumberGenerator.new()
	route.seed = hash([run.elapsed, origin, goal])
	var first_side := -1.0 if route.randf() < .5 else 1.0
	for i in strikes:
		var radius := 68.0 + rank * 10.0 + (28.0 if i == 2 else 0.0)
		var damage := amount * (1.0 if i == 0 else .72)
		if run.convoy_attacks:
			var delay := i * SunMissile.LAUNCH_GAP
			var side := first_side if i % 2 == 0 else -first_side
			var spread := side * (.68 + (grade - 1) * .046 + i * .065) * route.randf_range(.87, 1.13)
			var missile := SunMissile.new(run.elapsed + delay, grade, i, focus, spread)
			missile.advance(run, 0.0)
			_queue_area(run, ID, rank, "sun", goal, radius, damage, delay)
			pending[-1].missile = missile
		else:
			var at: Vector2 = run.clip_to_cave(goal, goal + axis * (i * 48.0))
			var delay := .44 + (grade - 1) * .026 + i * SUN_IMPACT_INTERVAL
			_fx(run, ID, rank, "sun_aim", at, at, radius, delay)
			_queue_area(run, ID, rank, "sun", at, radius, damage, delay)

func _queued_mirror() -> MirrorMissile:
	for action in pending:
		var flight: MirrorMissile = action.get("mirror")
		if flight != null and flight.path.is_empty(): return flight
	return null


func _cast_mirrors(run, rank: int, origin: Vector2, focus: Dictionary, damage: float) -> void:
	var grade := clampi(run.lv(MirrorMissile.ID), rank, Catalog.MAX_LEVEL)
	var count := MirrorMissile.volley_count(grade)
	var random := RandomNumberGenerator.new()
	random.seed = hash([MirrorMissile.ID, run.elapsed, run.metric.casts.get(MirrorMissile.ID, 0), origin, focus.pos])
	var side := 1.0 if random.randf() < .5 else -1.0
	var due: float = run.elapsed + .065
	var total := damage * (1.0 + MIRROR_FOLLOW_DAMAGE if rank == 4 else 1.0)
	var leading := total / (1.0 + MIRROR_FOLLOW_DAMAGE * (count - 1))
	for i in count:
		var spread := Vector2(random.randf_range(.80, 1.22), random.randf_range(.75, 1.26))
		var flight := MirrorMissile.new(due, grade, rank, i, focus, side, spread)
		flight.launch_interval = random.randf_range(.22, .27)
		pending.append({"id": MirrorMissile.ID, "mirror": flight,
			"damage": leading * (1.0 if i == 0 else MIRROR_FOLLOW_DAMAGE)})
		due += flight.launch_interval
		side = -side


func _advance_mirror(run, flight: MirrorMissile, damage: float, dt: float) -> bool:
	var first := maxi(1, flight.path.size())
	var arrived := flight.advance(run, dt)
	var visible: Rect2 = run.view_rect().grow(62.0)
	for i in range(first, flight.path.size()):
		var start := MirrorMissile.ground_point(flight.path[i - 1])
		var end := MirrorMissile.ground_point(flight.path[i])
		var axis := start.direction_to(end)
		for contact in run._swept_contacts(flight.contacts, start, end):
			var victim: Dictionary = contact[1]
			flight.contacts.hit[victim.uid] = true
			var at := start.lerp(end, float(contact[0]))
			if _strike(run, MirrorMissile.ID, victim, at, axis, damage, 0.0, true) <= 0.0: continue
			if not visible.has_point(at): continue
			run.emit_fx(MirrorMissile.CONTACT, at, at + axis, 16.0, Color("fff2bd"), .16, MirrorMissile.ID)
			run.effects.back().lift = lerpf(flight.path[i - 1].y, flight.path[i].y, float(contact[0]))
	if arrived and not flight.path.is_empty():
		var at := MirrorMissile.ground_point(flight.path[-1])
		run.emit_fx(MirrorMissile.FINISH, at, at, 26.0 + flight.grade * 1.7,
			Color("83edff"), MirrorMissile.FADE_TIME, MirrorMissile.ID)
		run.effects.back().flight = flight
	return arrived


func _cross_slash(run, cut: Dictionary, finishing: bool) -> void:
	var center: Vector2 = cut.at
	var axis := WindShear.diagonal(cut.axis, finishing)
	var reach := WindShear.half_span(cut.grade, finishing)
	var start: Vector2 = run.clip_to_cave(center, center - axis * reach)
	var finish: Vector2 = run.clip_to_cave(center, center + axis * reach)
	var contacts := {"hit": {}, "hit_radius": 15.0 + float(cut.rank) * 3.8}
	for entry in run._swept_contacts(contacts, start, finish):
		var victim: Dictionary = entry[1]
		contacts.hit[victim.uid] = true
		var hit_at := start.lerp(finish, float(entry[0]))
		_strike(run, WindShear.ID, victim, hit_at, axis, cut.damage, 104.0, run.convoy_attacks)
	if run.view_rect().grow(reach + 44.0).has_point(center):
		run.emit_fx(WindShear.CUT, center, finish, reach, Color("f8ffe7"), WindShear.CUT_LIFE, WindShear.ID)
		run.effects.back().merge({"grade": cut.grade, "lift": cut.lift, "finishing": finishing,
			"halves": Vector2(center.distance_to(start), center.distance_to(finish))})
		if finishing:
			run.emit_fx(WindShear.IMPACT, center, center, 26.0 + float(cut.grade) * 2.0,
				Color("fff5ce"), WindShear.IMPACT_LIFE, WindShear.ID)
			run.effects.back().merge({"grade": cut.grade, "lift": cut.lift})
	if finishing and cut.rank == 4:
		_burst(run, WindShear.ID, cut.rank, WindShear.PRESSURE, center, 101.0, cut.damage * .92, 153.0)


func _queue_path(run, id: String, rank: int, shape: String, path: PackedVector2Array, width: float, damage: float,
		delay: float, push: float = 0.0):
	pending.append({"id": id, "rank": rank, "shape": shape, "path": path, "radius": width, "damage": damage,
		"due": run.elapsed + delay, "force": push})

func _burst(run, id: String, rank: int, shape: String, at: Vector2, radius: float, damage: float,
		force: float = 0.0, spine: Dictionary = {}, missile: SunMissile = null) -> int:
	var effect := {} if run.convoy_attacks and id == RovingWind.ID else _fx(run, id, rank, shape, at, at, radius, .48 if rank == 4 else .35)
	if not effect.is_empty():
		if not spine.is_empty(): effect.spine = spine
		if missile != null: effect.missile = missile
	return _damage_area(run, id, at, radius, damage, force)

func _damage_area(run, id: String, at: Vector2, radius: float, damage: float, force: float, custom_impact := false) -> int:
	var hits = 0
	for victim in run.nearby(at, radius, 66.0) + run.nests:
		if victim.hp <= 0.0 or at.distance_to(victim.pos) > radius + victim.radius or not run.line_clear(at, victim.pos): continue
		if _strike(run, id, victim, victim.pos, at.direction_to(victim.pos), damage, force, custom_impact) > 0.0: hits += 1
	return hits

func _cut(run, id: String, rank: int, shape: String, path: PackedVector2Array, width: float, amount: float,
		force: float = 0.0):
	var stamp = PackedVector2Array([path[0]])
	var contacts = {"hit": {}, "hit_radius": width}
	for i in range(1, path.size()):
		var start: Vector2 = stamp[-1]
		var end: Vector2 = run.clip_to_cave(start, path[i])
		if end.distance_squared_to(start) < 1.0: break
		stamp.append(end)
		for entry in run._swept_contacts(contacts, start, end):
			var victim: Dictionary = entry[1]
			contacts.hit[victim.uid] = true
			var hit_at = start.lerp(end, float(entry[0]))
			var axis = path[0].direction_to(victim.pos) if force < 0.0 else start.direction_to(end)
			var dealt = _strike(run, id, victim, hit_at, axis, amount, force)
			if id == "rattle_chain" and dealt > 0.0 and victim.kind != "nest":
				victim.branch_slow_until = run.elapsed + .57 + rank * .10
		if not end.is_equal_approx(path[i]): break
	if stamp.size() > 1:
		var fx = _fx(run, id, rank, shape, stamp[0], stamp[-1], width, .38 if rank >= 3 else .29)
		if not fx.is_empty(): fx.path = stamp

func _strike(run, id: String, victim: Dictionary, at: Vector2, axis: Vector2,
		amount: float, force: float, custom_impact := false) -> float:
	if victim.kind == "nest":
		return run.damage_nest(victim, amount)
	var damage: float = run.deal(victim, amount, "neutral", false, id, run.mine_hit_origin(at))
	if damage <= 0.0: return 0.0
	var pushed: bool = force != 0.0 and victim.kind in ["grunt", "runner", "shooter"]
	if pushed: victim.knock += axis * force
	if run.convoy_attacks and id == RovingWind.ID:
		if run.view_rect().grow(72.0).has_point(at):
			var radius := clampf(float(victim.radius) * 1.12, 16.0, 32.0)
			run.emit_fx(RovingWind.PUSH, at, at + axis, radius, Color("ecffcf"), .205 if pushed else .16, id)
			run.effects.back().launched = pushed
	elif not custom_impact:
		var tint: Color = Catalog.ELEMENT_COLORS.get(Catalog.attack_element(id), Color.WHITE)
		run._impact_on(victim, at, axis.angle(), damage, tint, 1.06, id, "", id)
	link_hit(run, id, victim, at, axis, damage)
	return damage

func link_hit(run, id: String, victim: Dictionary, at: Vector2, axis: Vector2, damage: float):
	if damage <= 0.0 or victim.kind == "nest": return
	for key: String in run._combat_recipes(id):
		_trigger_link(run,key,id,victim,at,axis,damage)

func _trigger_link(run, key: String, id: String, victim: Dictionary, at: Vector2, axis: Vector2, damage: float):
	var branch: String = Catalog.LINKS.get(key, {}).get("branch", "")
	if branch.is_empty(): return
	if not victim.has("branch_link"): victim.branch_link = {}
	var marks: Dictionary = victim.branch_link
	var pair: String = run._link_effect_key(key)
	var mark: Dictionary = marks.get(pair, {})
	marks[pair] = {"id": id, "until": run.elapsed + 2.45}
	if mark.is_empty() or mark.id == id or mark.until < run.elapsed or run.elapsed < float(link_clock.get(pair, -INF)): return
	link_clock[pair] = run.elapsed + .42
	marks.erase(pair)
	var element: String = Catalog.link_element(key)
	run._record_link_feedback(key, at, axis, INK_FAMILIES[element])
	var damage_bonus = clampf(damage * .42, 13.0, 65.0)
	var shape: String = {"rock": "rock", "pull": "pit", "gust": "gust", "flash": "holy", "heal": "holy", "bone": "bone"}[branch]
	if branch == "bone":
		_queue_area(run, key, 3, shape, victim.pos, 68.0, damage_bonus, .26)
		return
	var force: float = -135.0 if branch == "pull" else (142.0 if branch == "gust" else 0.0)
	var hits = _burst(run, key, 3, shape, victim.pos, 71.0 * run._link_reach(key), damage_bonus, force)
	if hits > 0 and branch == "heal": run._recover(1.6)

func _launch(run, id: String, rank: int, at: Vector2, axis: Vector2, speed: float, life: float,
		damage: float, pierce: int, width: float) -> Dictionary:
	var shot: Dictionary = run.projectile(at, axis * speed, damage, "neutral", pierce, life, false, id, 74.0 + rank * 13.0, id)
	shot.merge({"branch_shot": true, "visual_rank": rank, "visual_scale": SHOT_SCALE[rank - 1],
		"hit_radius": width, "start_radius": width, "path": PackedVector2Array([at])}, true)
	return shot

func projectile_hit(run, shot: Dictionary, victim: Dictionary, at: Vector2, damage: float):
	var axis = Vector2(shot.velocity).normalized()
	if run.convoy_attacks and shot.has("wind_boomerang") and damage > 0.0 and run.view_rect().grow(90.0).has_point(at):
		var flight: WindBoomerang = shot.wind_boomerang
		var socket := at.lerp(victim.pos, .48)
		var body_height := clampf(float(victim.get("radius", 17.0)) * 1.15, 17.0, 36.0)
		run.emit_fx(WindBoomerang.CONTACT, socket, socket + axis, 19.0 + flight.grade * 1.25, Color("e9f5c6"),
			.25, "hook_gust")
		var contact: Dictionary = run.effects.back()
		contact.lift = lerpf(flight.height_at(flight.age), body_height, .56)
		contact.hand = flight.hand
	if damage > 0.0 and shot.visual == "stone_roller":
		if victim.kind in ["grunt", "runner", "shooter"]:
			victim.knock += axis * (75.0 + shot.visual_rank * 26.0)
		var first_burst: bool = shot.visual_rank == 4 and shot.hit.size() == 1
		if run.convoy_attacks:
			_roller_debris(run, shot, at, "stone_roller_contact", first_burst)
		if first_burst:
			_burst(run, shot.visual, 4, "rock", at, 87.0, shot.damage * .72 * run.projectile_contact_factor(shot), 104.0)
	link_hit(run, shot.source_weapon, victim, at, axis, damage)

func finish_projectile(run, shot: Dictionary):
	if run.convoy_attacks and shot.has("wind_boomerang"):
		var flight: WindBoomerang = shot.wind_boomerang
		if flight.trace.size() >= 2 and run.view_rect().grow(160.0).has_point(shot.pos):
			run.emit_fx(WindBoomerang.FADE, shot.pos, shot.pos, 120.0, Color("e9f5c6"), .21, "hook_gust")
			run.effects.back().wind_boomerang = flight
		return
	if shot.visual != "stone_roller": return
	var finisher: bool = shot.visual_rank == 4
	if run.convoy_attacks: _roller_debris(run, shot, shot.pos, "stone_roller_break", finisher)
	if finisher and shot.travel >= 4.0:
		_burst(run, shot.visual, 4, "rock", shot.pos, 103.0, shot.damage * .82 * run.projectile_contact_factor(shot), 135.0)

func _roller_debris(run, shot: Dictionary, at: Vector2, kind: String, strong: bool) -> void:
	if not run.view_rect().grow(140.0).has_point(at): return
	var axis: Vector2 = shot.velocity.normalized()
	var lifetime := .55 if kind == "stone_roller_break" else (.40 if strong else .27)
	run.emit_fx(kind, at, at + axis, shot.hit_radius, Color("e4b582"), lifetime, "stone_roller")
	var effect: Dictionary = run.effects.back()
	effect.roller_shot = shot
	effect.strong = strong

static func _fx(run, id: String, rank: int, shape: String, at: Vector2, end: Vector2, radius: float, life: float) -> Dictionary:
	var wide = Rect2(at, Vector2.ZERO).expand(end).grow(radius + 40.0)
	if not run.view_rect().intersects(wide): return {}
	var element: String = Catalog.attack_element(id)
	run.emit_fx("branch_weapon", at, end, radius, Catalog.ELEMENT_COLORS.get(element, Color.WHITE), life, id)
	var effect: Dictionary = run.effects.back()
	effect.merge({"shape": shape, "rank": rank, "element": element})
	return effect
