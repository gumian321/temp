extends RefCounted

const FUSE_TIME := .95
const BLAST_RADIUS := 92.0
const BROOD_INTERVAL := 5.5
const WARD_PULSE := .5
const CARGO_SPAWN_DISTANCE := 100.0
const NAMES := {
	"iron_guard": "铁盾重卫", "shield_linker": "供盾虫", "sniper_moth": "狙击蛾",
	"web_spinner": "织网蛛", "tail_biter": "裂齿虫", "volatile_grub": "自爆孢子虫",
	"brood_sac": "活体母囊", "acid_bearer": "酸池虫"
}

var owner: WeakRef
var r:
	get: return owner.get_ref()
var next_sniper_at := 0.0
var outcomes: Dictionary = {}
var sounds: Array[String] = []

func _init(run):
	owner = weakref(run)

func configure(actor: Dictionary, role: String, saved: Dictionary):
	if NAMES.has(role) and not actor.has("title"): actor.title = NAMES[role]
	if role in ["shield_linker", "sniper_moth", "tail_biter", "web_spinner", "acid_bearer", "brood_sac", "volatile_grub"]:
		actor.room_skill = "mine_" + role
		actor.erase("room_salvo")
	if role == "brood_sac": actor.species = "sac"
	if role == "sniper_moth": actor.species = "moth"
	if role == "web_spinner":
		actor.species = "widow"
		actor.web_brace_until = 0.0
	actor.mine_ready = r.elapsed + float(saved.get("ready", BROOD_INTERVAL if role == "brood_sac" else .5))
	actor.mine_stagger_until = r.elapsed + float(saved.get("stagger", 0.0))
	actor.mine_panic_until = r.elapsed + float(saved.get("panic", 0.0))
	if saved.has("emerging"): actor.emerging = saved.emerging
	if saved.has("fuse"): actor.mine_fuse = saved.fuse
	if saved.has("ward"): actor.mine_saved_ward = saved.ward
	if saved.has("warning"):
		var warning: Dictionary = saved.warning.duplicate(true)
		warning.owner = actor.uid
		warning.erase("combat_key")
		r.warnings.append(warning)
		actor.mine_aiming = true
		if warning.kind == "mine_web": actor.web_brace_until = r.elapsed + warning.left
		if warning.kind == "mine_sniper":
			next_sniper_at = maxf(next_sniper_at, r.elapsed + maxf(0.0, warning.left - .50))

func snapshot_actor(actor: Dictionary) -> Dictionary:
	var data := {
		"ready":maxf(0.0, float(actor.get("mine_ready", r.elapsed)) - r.elapsed),
		"stagger":maxf(0.0, float(actor.get("mine_stagger_until", r.elapsed)) - r.elapsed),
		"panic":maxf(0.0, float(actor.get("mine_panic_until", r.elapsed)) - r.elapsed),
		"emerging":maxf(0.0, float(actor.get("emerging", 0.0)))
	}
	if actor.has("mine_fuse"): data.fuse = actor.mine_fuse
	if actor.has("mine_ward_source"):
		var source: Dictionary = r.actor_by_id(actor.mine_ward_source)
		if not source.is_empty(): data.ward = {"source_slot":source.resident_index, "hp":actor.ward,"pulse":actor.mine_ward_clock}
	if actor.get("mine_aiming", false):
		for warning: Dictionary in r.warnings:
			if warning.owner == actor.uid and not warning.get("mine_cancelled", false):
				data.warning = warning.duplicate(true)
				data.warning.erase("owner")
				data.warning.erase("combat_key")
				break
	return data

func warded(actor: Dictionary) -> bool:
	return actor.has("mine_ward_source") and float(actor.get("ward", 0.0)) > 0.0

func _ward_target(actor: Dictionary) -> bool:
	return actor.hp > 0.0 and actor.kind in ["guard", "elite"]

func _drop_ward(actor: Dictionary):
	actor.erase("mine_ward_source")
	actor.erase("mine_ward_clock")
	actor.ward = 0.0

func _offer_wards(source: Dictionary):
	var group: String = source.room_enemy
	var candidates: Array = []
	var connected := 0
	for actor: Dictionary in r.enemies:
		if actor.get("room_enemy","") != group or not _ward_target(actor): continue
		if actor.get("mine_ward_source",-1) == source.uid:
			connected += 1
		elif not actor.has("mine_ward_source") and r.elapsed >= float(actor.get("mine_stagger_until", 0.0)) \
				and source.pos.distance_squared_to(actor.pos) <= 420.0 ** 2:
			candidates.append(actor)
	candidates.sort_custom(func(a, b):
		var weight_a := int(a.get("mine_named","").is_empty() and a.kind == "elite")
		var weight_b := int(b.get("mine_named","").is_empty() and b.kind == "elite")
		if weight_a != weight_b: return weight_a < weight_b
		var dist_a: float = source.pos.distance_squared_to(a.pos)
		var dist_b: float = source.pos.distance_squared_to(b.pos)
		return a.resident_index < b.resident_index if is_equal_approx(dist_a, dist_b) else dist_a < dist_b)
	for i in mini(candidates.size(), 2 - connected):
		var actor: Dictionary = candidates[i]
		actor.mine_ward_source = source.uid
		actor.ward_max = actor.max_hp * .45
		actor.ward = actor.ward_max
		actor.mine_ward_clock = WARD_PULSE
		var saved: Dictionary = actor.get("mine_saved_ward",{})
		if saved.get("source_slot", -1) == source.resident_index:
			actor.ward = clampf(saved.hp, 0.0, actor.ward_max)
			actor.mine_ward_clock = clampf(saved.pulse, 0.0, WARD_PULSE)
		actor.erase("mine_saved_ward")

func update(dt: float):
	for actor: Dictionary in r.enemies:
		if not actor.has("mine_ward_source"): continue
		var source: Dictionary = r.actor_by_id(actor.mine_ward_source)
		if actor.hp <= 0.0 or source.is_empty() or source.hp <= 0.0 or actor.pos.distance_squared_to(source.pos) > 420.0 ** 2:
			_drop_ward(actor)
			continue
		actor.mine_ward_clock -= dt
		while float(actor.mine_ward_clock) <= .000001:
			actor.mine_ward_clock += WARD_PULSE
			actor.ward = minf(actor.ward_max, actor.ward + actor.ward_max * .14)
	for actor: Dictionary in r.enemies:
		if actor.hp > 0.0 and actor.get("mine_role") == "shield_linker" and not actor.get("mine_cover_stalled", false):
			_offer_wards(actor)
	for group: String in r.residents.keys():
		if not counts_fuses(group): continue
		var fuses: Dictionary = r.residents[group].get("mine_fuses", {})
		for slot in fuses.keys():
			var fuse: Dictionary = fuses[slot]
			var previous: float = fuse.left
			fuse.left = maxf(0.0, fuse.left - dt)
			_fuse_tick(fuse.pos, previous, fuse.left)
			if fuse.left > .000001: continue
			fuses.erase(slot)
			_detonate(fuse.pos, group, slot)

func counts_fuses(group: String) -> bool:
	return r.active_habitats.has(group) or group in ["v5_drill", "v5_cargo", "rig_crew"]

func interrupt(actor: Dictionary, seconds: float):
	actor.mine_stagger_until = maxf(actor.get("mine_stagger_until", 0.0), r.elapsed + seconds)
	actor.recover = maxf(actor.get("recover", 0.0), seconds)
	actor.windup = 0.0 if actor.kind == "boss" else false
	if actor.has("charge"): actor.charge = 0.0
	actor.erase("combat_rush")
	actor.knock = Vector2.ZERO
	for warning: Dictionary in r.warnings:
		if warning.owner == actor.uid: warning.mine_cancelled = true

func on_death(actor: Dictionary):
	if actor.get("mine_death_seen", false): return
	actor.mine_death_seen = true
	match actor.get("mine_role",""):
		"shield_linker":
			for target: Dictionary in r.enemies:
				if target.hp <= 0.0 or target.get("mine_ward_source",-1) != actor.uid: continue
				_drop_ward(target)
				interrupt(target, 1.5)
				r.emit_fx("armor_change", target.pos, Vector2.ZERO, target.radius + 23.0, Color("#93e5ee"), .46)
				r.emit_visual(&"shield_break", target.pos, Vector2.ZERO, Color("#93e5ee"))
		"brood_sac":
			for young: Dictionary in r.enemies:
				if young.hp > 0.0 and young.get("room_enemy") == actor.room_enemy and young.get("sac_parent",-1) == actor.resident_index \
						and actor.pos.distance_squared_to(young.pos) <= 140.0 ** 2:
					young.mine_panic_until = r.elapsed + 1.2
			r.emit_fx("burst", actor.pos, Vector2.ZERO, 53.0, Color("#de99e3"), .38)
		"volatile_grub":
			if actor.get("mine_exploded", false): return
			var group: String = actor.room_enemy
			if not r.residents.has(group): r.residents[group] = {}
			var book: Dictionary = r.residents[group]
			if not book.has("mine_fuses"): book.mine_fuses = {}
			book.mine_fuses[actor.resident_index] = {"pos":actor.pos, "left":actor.get("mine_fuse", FUSE_TIME)}
			if not actor.has("mine_fuse"): _sound("fuse", actor.pos)
		"sniper_moth":
			if actor.get("mine_aiming", false): outcomes.mine_sniper = {"result":"cancelled", "uid":actor.uid}

func _detonate(at: Vector2, group: String, slot: int):
	var raw: float = 28.0 * r.mine_enemy_scale().y
	var radius_squared := BLAST_RADIUS ** 2
	r._begin_damage_group({})
	r.hurt_warned_area(r.combat_actions.fuse_key(group, slot), at, BLAST_RADIUS, raw, 0.0, 13.0, 1.25, true)
	r._end_damage_group()
	for target: Dictionary in r.enemies:
		if target.hp <= 0.0 or at.distance_squared_to(target.pos) > radius_squared or not r.line_clear(at, target.pos): continue
		if target.kind == "boss" and (r.major_player_withdrawn() or target.get("emerging",0.0) > 0.0): continue
		if target.has("mine_ward_source") or float(target.get("ward", 0.0)) > 0.0: _drop_ward(target)
		interrupt(target, 1.5)
		var portion := .06 if target.kind == "boss" or not target.get("mine_named", "").is_empty() else .12
		var damage: float = 1.8 * raw + target.max_hp * portion
		target.hp = maxf(0.0, target.hp - damage)
		target.flash = .12
		r._show_hit_feedback(target, damage, "neutral", false, r.HitMatchup.NORMAL, false, r.MineHitStyle.VOLATILE)
		if target.hp <= 0.0: on_death(target)
	outcomes.mine_volatile = {"result":"resolved","group":group,"slot":slot,"pos":at,"radius":BLAST_RADIUS}
	r.emit_fx("boss_shockwave", at, Vector2.ZERO, BLAST_RADIUS, Color("#ff873f"), .45)
	r.emit_fx("burst", at, Vector2.ZERO, BLAST_RADIUS, Color("#ffb268"), .38)
	r.emit_visual(&"explosion", at, Vector2.ZERO, Color("#ff9a4d"))
	_sound("blast", at)

func _sound(name: String, at: Vector2):
	if r.view_rect().has_point(at) and (r.mine_point_lit(at) \
			or (name in ["rock", "lock"] and r.pos.distance_squared_to(at) <= 396.0 ** 2)):
		if not sounds.has(name): sounds.append(name)

func _fuse_tick(at: Vector2, previous: float, left: float):
	for beat in [.68, .44, .25, .10]:
		if previous > beat and left <= beat:
			_sound("fuse_tick", at)
			break

func step(actor: Dictionary, dt: float) -> bool:
	match actor.get("mine_role", ""):
		"shield_linker": _step_linker(actor, dt)
		"sniper_moth": _step_sniper(actor, dt)
		"tail_biter": _step_tail(actor, dt)
		"web_spinner": _step_web(actor, dt)
		"acid_bearer": r.move_actor(actor, Vector2(actor.pos).direction_to(r.pos) * (-.45 if actor.pos.distance_to(r.pos) < 195.0 else .75), actor.speed, dt)
		"brood_sac":
			actor.knock = Vector2.ZERO
			if r.elapsed >= actor.mine_ready: _hatch(actor)
		"volatile_grub": _step_volatile(actor, dt)
		_: return false
	return true

func _step_volatile(actor: Dictionary, dt: float):
	var at: Vector2 = actor.pos
	if not actor.has("mine_fuse"):
		var near := at.distance_squared_to(r.pos) <= 74.0 ** 2
		for part: Dictionary in r.body.parts.slice(1):
			if part.hp > 0.0 and at.distance_squared_to(part.position) <= 74.0 ** 2:
				near = true
				break
		if near:
			actor.mine_fuse = FUSE_TIME
			_sound("fuse", at)
	else:
		var previous: float = actor.mine_fuse
		actor.mine_fuse -= dt
		_fuse_tick(at, previous, actor.mine_fuse)
		if actor.mine_fuse <= .000001:
			actor.mine_exploded = true
			actor.hp = 0.0
			_detonate(at, actor.room_enemy, actor.resident_index)
			return
	var direction := at.direction_to(r.pos)
	r._turn_enemy(actor, direction.angle(), dt)
	r.move_actor(actor, direction, 28.0 if actor.has("mine_fuse") else actor.speed, dt)

func _step_linker(actor: Dictionary, dt: float):
	var at: Vector2 = actor.pos
	var has_team := false
	var linked := false
	var cover := Vector2.INF
	for target: Dictionary in r.enemies:
		if target.uid == actor.uid or target.hp <= 0.0 or target.get("room_enemy") != actor.room_enemy: continue
		has_team = true
		if target.get("mine_ward_source") == actor.uid:
			linked = true
			var behind: Vector2 = target.pos + Vector2(r.pos).direction_to(target.pos) * 60.0
			if cover == Vector2.INF or at.distance_squared_to(behind) < at.distance_squared_to(cover): cover = behind
	var already_hidden: bool = not r.line_clear(r.pos, at)
	actor.mine_hidden_for = float(actor.get("mine_hidden_for",0.0)) + dt \
		if already_hidden and (linked or actor.get("mine_cover_stalled", false)) else 0.0
	if not already_hidden: actor.mine_cover_stalled = false
	if not has_team and not already_hidden and r.elapsed >= actor.mine_ready:
		r.hostile_shot(at, at.direction_to(r.pos) * 255.0, actor.mine_shot_damage)
		actor.mine_ready = r.elapsed + 2.4
	var direction := Vector2.ZERO
	var room: Dictionary = r.cave.site_by_id(actor.room_enemy)
	var radius: float = r.enemy_footprint(actor)
	var allowed: Rect2 = r.cave.bounds
	if not room.is_empty():
		var extent := Vector2(room.extent) - Vector2.ONE * radius
		allowed = Rect2(Vector2(room.pos) - extent, extent * 2.0)
	if actor.mine_hidden_for >= 3.0:
		if not actor.has("navigation"): actor.navigation = {}
		direction = r.cave.chase_direction(at, r.pos, r.enemy_footprint(actor), actor.navigation)
		if direction.is_zero_approx(): direction = at.direction_to(r.pos)
		var probe: Vector2 = r.clip_to_cave(at, at + direction * 26.0, radius)
		if not allowed.has_point(probe) or at.distance_squared_to(probe) < 25.0:
			direction = _peek_direction(at, allowed, radius)
			if direction.is_zero_approx() and not actor.get("mine_cover_stalled",false):
				actor.mine_cover_stalled = true
				for target: Dictionary in r.enemies:
					if target.get("mine_ward_source",-1) == actor.uid: _drop_ward(target)
	elif at.distance_squared_to(r.pos) < 220.0 ** 2:
		direction = Vector2(r.pos).direction_to(at)
		if cover.is_finite() and at.direction_to(cover).dot(direction) > .15: direction = at.direction_to(cover)
	if direction.is_zero_approx(): return
	var next: Vector2 = r.clip_to_cave(at, at + direction * 72.0 * dt, radius)
	if not allowed.has_point(next): return
	if actor.mine_hidden_for < 3.0 and not r.line_clear(r.pos, next):
		var wall: Dictionary = r.cave.wall_hit(r.pos, next)
		if not wall.is_empty() and (r.cave.rock_tier(wall.cell) > r.cave.acid_rank \
				or (r.cave.has_method("locked_gate_at") and not r.cave.locked_gate_at(wall.cell).is_empty())):
			return
	actor.pos = next
	actor.knock = Vector2.ZERO
	r._turn_enemy(actor, direction.angle(), dt)

func _peek_direction(at: Vector2, allowed: Rect2, radius: float) -> Vector2:
	for distance in [48.0, 96.0, 144.0]:
		for i in 16:
			var probe := at + Vector2.from_angle(i * TAU / 16.0) * float(distance)
			if allowed.has_point(probe) and r.cave.clear_segment(at, probe, radius) and r.line_clear(probe, r.pos):
				return at.direction_to(probe)
	return Vector2.ZERO

func _step_sniper(actor: Dictionary, dt: float):
	var at: Vector2 = actor.pos
	if actor.get("mine_aiming", false): return
	var toward := at.direction_to(r.pos)
	var dist: float = at.distance_to(r.pos)
	if r.elapsed < float(actor.get("mine_sidestep_until",0.0)):
		var along := toward.orthogonal() * float(actor.mine_sidestep_side)
		r.move_actor(actor, along, actor.speed, dt)
		return
	if dist < 240.0 or dist > 380.0:
		r.move_actor(actor, -toward if dist < 240.0 else toward, actor.speed, dt)
		return
	if r.elapsed < maxf(actor.mine_ready, next_sniper_at) or not r.view_rect().has_point(at) or not r._target_visible_from(r.pos, at):
		return
	var aiming := 0
	for warning: Dictionary in r.warnings:
		if warning.kind != "mine_sniper" or warning.get("mine_cancelled", false): continue
		var shooter: Dictionary = r.actor_by_id(warning.owner)
		if not shooter.is_empty() and shooter.hp > 0.0 and r.view_rect().has_point(shooter.pos): aiming += 1
	if aiming >= 2: return
	next_sniper_at = r.elapsed + .65
	actor.mine_aiming = true
	actor.angle = toward.angle()
	r.warn("mine_sniper", at, r.pos, 19.0, 1.15, actor.uid, 0.0, 1, .40)

func _step_tail(actor: Dictionary, dt: float):
	if actor.get("mine_aiming", false): return
	var target: Vector2 = r.pos
	var rear := 0.0
	for i in range(r.body.parts.size() - 1, 0, -1):
		var part: Dictionary = r.body.parts[i]
		if part.hp <= 0.0: continue
		if r.body.character_id != "spider":
			target = part.position
			break
		var projection: float = (Vector2(part.position) - r.pos).dot(r.facing)
		if projection <= rear:
			rear = projection
			target = part.position
	var at: Vector2 = actor.pos
	if r.elapsed >= actor.mine_ready and at.distance_squared_to(target) <= 130.0 ** 2 and r.line_clear(at, target):
		actor.mine_aiming = true
		r.warn("tail_bite", target, Vector2.ZERO, 58.0, .95, actor.uid)
		return
	var direction := at.direction_to(target)
	r._turn_enemy(actor, direction.angle(), dt)
	r.move_actor(actor, direction, actor.speed, dt)

func _step_web(actor: Dictionary, dt: float):
	var at: Vector2 = actor.pos
	var toward := at.direction_to(r.pos)
	var distance: float = at.distance_to(r.pos)
	if r.elapsed >= actor.mine_ready and not actor.get("mine_aiming", false) and distance < 390.0 and r.line_clear(at, r.pos):
		var axis: Vector2 = r.body.velocity.normalized() if r.body.velocity.length_squared() > 1.0 else r.facing
		var center: Vector2 = r.clip_to_cave(r.pos, r.pos + axis * 90.0, 9.0)
		var offset := axis.orthogonal() * 65.0
		var start: Vector2 = r.clip_to_cave(center, center - offset, 6.0)
		var finish: Vector2 = r.clip_to_cave(center, center + offset, 6.0)
		actor.mine_aiming = true
		actor.web_brace_until = r.elapsed + .55
		r.warn("mine_web", start, finish, 29.0, .55, actor.uid)
	if not actor.get("mine_aiming", false):
		r._turn_enemy(actor, toward.angle(), dt)
		r.move_actor(actor, -toward if distance < 140.0 else toward * .6, actor.speed, dt)

func tick_warning(warning: Dictionary, actor: Dictionary, dt: float) -> bool:
	if warning.kind == "mine_sniper":
		var tracking := minf(dt, maxf(0.0, warning.left - .40))
		if tracking > 0.0:
			if r.line_clear(actor.pos, r.pos):
				warning.end = r.pos
				warning.occluded = 0.0
			else:
				warning.occluded = float(warning.get("occluded", 0.0)) + tracking
				if warning.occluded > .199999: return cancel_warning(warning, actor, 1.2)
		if warning.left > .40 and warning.left - dt <= .40: _sound("lock", actor.pos)
	warning.left -= dt
	if warning.left > .000001: return false
	actor.mine_aiming = false
	match warning.kind:
		"mine_sniper":
			var axis: Vector2 = r._shot_direction(warning.pos, warning.end)
			var shot: Dictionary = r.hostile_shot(warning.pos, axis * 560.0, 28.0 * r.mine_enemy_scale().y)
			shot.visual = "mine_sniper"
			shot.mine_hits = {}
			shot.combat_sweep = r.combat_actions.start_sweep(warning, 1, shot.life)
			actor.mine_ready = r.elapsed + 2.6
			actor.mine_sidestep_until = r.elapsed + 1.1
			actor.mine_sidestep_side = -float(actor.get("mine_sidestep_side", 1.0 if actor.resident_index % 2 else -1.0))
			outcomes.mine_sniper = {"result":"fired","uid":actor.uid,"from":warning.pos,"to":warning.end}
		"tail_bite":
			if r.line_clear(actor.pos, warning.pos):
				r._begin_damage_group({})
				r.hurt_warned_area(warning.get("combat_key", -1), warning.pos, 58.0, actor.mine_bite_damage, 0.0, 13.0, 1.35, true)
				r._end_damage_group()
				r.emit_fx("impact", warning.pos, Vector2.ZERO, 58.0, Color("#e1b281"), .30)
				outcomes.tail_bite = {"result":"resolved","pos":warning.pos,"radius":58.0}
			else: outcomes.tail_bite = {"result":"cancelled","pos":warning.pos}
			actor.mine_ready = r.elapsed + 1.5
		"mine_web":
			r.zones.append({"pos":warning.pos,"end":warning.end,"radius":warning.radius,"life":5.5,
				"total":5.5,"tick":0.0,"hostile":true,"damage":0.0,"slow":.42,"boss_hazard":"hatchery_web",
				"mine_web":true,"mine_web_group":actor.room_enemy})
			r.emit_fx("hatchery_silk_cast", actor.pos, Vector2(warning.pos).lerp(warning.end, .5), 12.0, Color("fff0c8"), .25)
			actor.mine_ready = r.elapsed + 4.0
	return true

func cancel_warning(warning: Dictionary, actor: Dictionary, cooldown: float) -> bool:
	if not actor.is_empty():
		actor.mine_aiming = false
		actor.mine_ready = r.elapsed + cooldown
	outcomes[warning.kind] = {"result":"cancelled","uid":warning.owner}
	return true

func advance_sniper(shot: Dictionary, start: Vector2, finish: Vector2, wall_hit: bool) -> bool:
	var impact_end := 1.0
	var barrier := {}
	var blocker
	if r.lv("basalt_guard") > 0:
		for system in r.branch_systems():
			var hit: Dictionary = system.first_barrier(start, finish)
			if hit.is_empty() or start.distance_squared_to(hit.pos) > start.distance_squared_to(start.lerp(finish, impact_end)): continue
			impact_end = start.distance_to(hit.pos) / maxf(.001, start.distance_to(finish))
			barrier = hit
			blocker = system
	var contacts: Array[Dictionary] = []
	_add_sniper_contact(contacts, shot, start, finish, r.pos, 19.0, {}, -1)
	if r.body_takes_damage():
		for part: Dictionary in r.body.parts.slice(1):
			if part.hp > 0.0:
				_add_sniper_contact(contacts, shot, start, finish, part.position, r.ORGAN_HIT_RADIUS, part, part.feedback_uid)
	contacts.sort_custom(func(a,b): return a.fraction < b.fraction)
	r._begin_damage_group(shot.mine_hits)
	for contact: Dictionary in contacts:
		if contact.fraction > impact_end: break
		if r._intercept_cargo_shot(shot, start, finish, contact.fraction):
			r._end_damage_group()
			return true
		shot.mine_hits[contact.id] = true
		if contact.part.is_empty(): r.hurt(shot.damage, contact.pos)
		else: r._hurt_organ(contact.part, shot.damage * 1.25, contact.pos)
	r._end_damage_group()
	if r._intercept_cargo_shot(shot, start, finish, impact_end): return true
	if not barrier.is_empty():
		blocker.block(r, barrier)
		r.Trajectory.record(shot, barrier.pos)
		return true
	r.Trajectory.record(shot, finish)
	if wall_hit:
		outcomes.mine_sniper_impact = {"result":"wall","pos":finish}
		r.emit_fx("mining", finish, Vector2.ZERO, 38.0, Color("#ffb778"), .40)
		r.emit_visual(&"sniper_wall", finish, finish.direction_to(start), Color("#ff936a"))
		_sound("rock", finish)
	return wall_hit or shot.life <= 0.0

func _add_sniper_contact(contacts: Array[Dictionary], shot: Dictionary, start: Vector2, finish: Vector2,
		at: Vector2, radius: float, part: Dictionary, id: int):
	if shot.mine_hits.has(id): return
	var fraction: float = r.Trajectory.impact_time(start, finish, at, radius)
	if fraction >= 0.0 and r.line_clear(start.lerp(finish, fraction), at):
		contacts.append({"fraction":fraction, "id":id, "part":part, "pos":start.lerp(finish, fraction)})

func spawn_points(center: Vector2, count: int, radii: Array, room := {}, cargo := false) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for radius in radii:
		for n in 16:
			var at := center + Vector2.from_angle(n * TAU / 16.0 + r.elapsed * .11) * float(radius)
			if not room.is_empty() and not Rect2(Vector2(room.pos) - Vector2(room.extent), Vector2(room.extent) * 2.0).has_point(at): continue
			if not r.cave.bounds.has_point(at) or r.cave.wall_blocked(at, 23.0) or not r.line_clear(center, at): continue
			if cargo and (at.distance_squared_to(r.pos) < CARGO_SPAWN_DISTANCE ** 2 or not r.view_rect().has_point(at) or not r._target_visible_from(r.pos, at)): continue
			if points.any(func(previous): return previous.distance_squared_to(at) < 52.0 ** 2): continue
			if r.enemies.any(func(enemy): return enemy.hp > 0.0 and Vector2(enemy.pos).distance_squared_to(at) < 36.0 ** 2): continue
			points.append(at)
			if points.size() == count: return points
	return []

func _hatch(actor: Dictionary):
	actor.mine_ready = r.elapsed + BROOD_INTERVAL
	var group: String = actor.room_enemy
	var alive := 0
	for other: Dictionary in r.enemies:
		if other.hp > 0.0 and other.get("room_enemy") == group: alive += 1
	if alive > 4: return
	var room: Dictionary = r.cave.site_by_id(group)
	var spots := spawn_points(actor.pos, 2, [53.0, 78.0], room)
	if spots.size() != 2: return
	var record: Dictionary = r.residents[group]
	var serial := int(record.get("mine_brood_next", 1000))
	for at in spots:
		r.spawn_mine_young(group, serial, actor.resident_index, at)
		serial += 1
	record.mine_brood_next = serial
	r.emit_fx("ring", actor.pos, Vector2.ZERO, 52.0, Color("#dc9cf0"), .55)
