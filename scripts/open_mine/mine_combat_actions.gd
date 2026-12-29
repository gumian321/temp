extends RefCounted

const FOCUS_TIME := 6.5
const FOCUS_REACH := 35.0
const FOCUS_ORDER := ["shield_linker", "brood_sac", "sniper_moth", "web_spinner", "tail_biter", "volatile_grub"]
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Trajectory = preload("res://scripts/rogue/rogue_trajectory.gd")
const DASH_INVULNERABILITY := .24
const WARNING_WINDOW := .42
const PHYSICS_TOLERANCE := .017
const COUNTER_TINT := Color("#7ef2d4")
const LINE_WARNINGS := ["charge", "mine_sniper", "boss_seeker"]
const AREA_WARNINGS := ["tail_bite", "slam", "rockfall", "pursuit"]
const TIPS := {
	"iron_guard": ["正面重甲减伤 · 绕侧、诱撞岩壁或凿壁包抄", 3.6],
	"shield_linker": ["后排供盾虫在维持护盾 · 右键标记优先击破", 3.8],
	"brood_sac": ["孵化母囊会持续产虫 · 右键标记优先摧毁", 3.6]
}

var owner: WeakRef
var r:
	get: return owner.get_ref()
var focus: Dictionary = {}
var dash: Dictionary = {}
var candidates: Dictionary = {}
var next_attack := 0
var sweep_group: Dictionary = {}
var in_sweep := false
var counter_at := -INF
var counter_position := Vector2.ZERO
var speed_until := 0.0
var life_serial := 0
var pending_tips: Array[String] = []

func _init(run):
	owner = weakref(run)

func select_focus(at: Vector2, radius: float):
	var best: Dictionary = {}
	var order := FOCUS_ORDER.size() + 2
	var distance := radius * radius
	var visible: Rect2 = r.view_rect()
	for group: Array in [r.enemies, r.nests]:
		for actor: Dictionary in group:
			var candidate_distance: float = at.distance_squared_to(actor.pos)
			if candidate_distance > radius * radius or not visible.has_point(actor.pos): continue
			if not _eligible(actor) or not r.mine_point_lit(actor.pos): continue
			var priority := _focus_priority(actor)
			if priority > order: continue
			if priority == order and (candidate_distance > distance or (candidate_distance == distance and actor.uid >= best.uid)):
				continue
			best = actor
			order = priority
			distance = candidate_distance
	if best.is_empty():
		focus.clear()
		return
	focus = {"kind": "nest" if best.kind == "nest" else "enemy", "uid": best.uid, "until": r.elapsed + FOCUS_TIME}
	r.tactics.sounds.append("focus_lock")

func _focus_priority(actor: Dictionary) -> int:
	if actor.kind == "nest": return 1
	var order: int = FOCUS_ORDER.find(actor.get("mine_role", ""))
	if order >= 0: return order
	return FOCUS_ORDER.size() + int(actor.kind not in ["boss", "elite"])

func _eligible(actor: Dictionary) -> bool:
	if actor.hp <= 0.0: return false
	if actor.kind != "nest":
		return not (actor.has("plates") and r.major_player_withdrawn())
	if actor.get("dormant", false) or not r._nest_can_take_damage(actor, false): return false
	var boss: Dictionary = r.boss
	if boss.is_empty() or boss.hp <= 0.0 or r.major_player_withdrawn(): return false
	if actor.get("queen_uid", -1) == boss.uid:
		return actor.egg_round == boss.egg_round and boss.get("guarded_eggs", 0) > 0
	return actor.get("mine_sac_owner", -1) == boss.uid and actor.get("mine_sac_phase", 0) == boss.phase \
		and not actor.get("mine_sac_settled", false)

func focus_actor(prune := true) -> Dictionary:
	if focus.is_empty(): return {}
	if r.elapsed < float(focus.until):
		if focus.kind == "enemy":
			var enemy: Dictionary = r.actor_by_id(focus.uid)
			if not enemy.is_empty() and _eligible(enemy): return enemy
		else:
			for core: Dictionary in r.nests:
				if core.uid == focus.uid and _eligible(core): return core
	if prune: focus.clear()
	return {}

func marked_target(kind: String, origin: Vector2, reach: float, excluded := {}, away_from := Vector2.ZERO) -> Dictionary:
	if focus.get("kind", "") != kind or excluded.has(focus.get("uid", -1)): return {}
	var actor := focus_actor()
	if actor.is_empty(): return {}
	var offset: Vector2 = actor.pos - origin
	if offset.length_squared() > reach * reach or offset.dot(away_from) > offset.length() * .35: return {}
	if not r.view_rect().has_point(actor.pos) or not r._target_visible_from(origin, actor.pos): return {}
	return actor

func damage_factor(actor: Dictionary, kind: String) -> float:
	var sonar := .25 if r.elapsed < float(actor.get("p1_sonar_until", 0.0)) else 0.0
	var marked: bool = focus.get("kind", "") == kind and focus.get("uid", -1) == actor.uid and not focus_actor().is_empty()
	return 1.0 + minf(.43, sonar + (.18 if marked else 0.0))

func clear_transient():
	focus.clear()
	dash = {}
	candidates.clear()
	life_serial += 1
	speed_until = 0.0
	counter_at = -INF
	pending_tips.clear()

func _body_positions() -> Dictionary:
	var positions := {-1: r.pos}
	if r.body_takes_damage():
		for part: Dictionary in r.live_parts(): positions[part.feedback_uid] = part.position
	return positions

func start_dash():
	dash = {}
	if r.elapsed < counter_at + 1.0: return
	var points := _body_positions()
	var protection := {-1: r.elapsed + r.invulnerable}
	if r.body_takes_damage():
		for part: Dictionary in r.live_parts():
			protection[part.feedback_uid] = maxf(r.body_dodge_until, part.get("hurt_until", 0.0))
	dash = {"serial": life_serial, "number": int(r.metric.dash_count) + 1, "started": r.elapsed,
		"end": r.elapsed + DASH_INVULNERABILITY, "before": points, "after": points, "protection": protection, "awarded": false}
	for warning: Dictionary in r.warnings:
		var left: float = warning.left
		if left <= 0.0 or left > WARNING_WINDOW or warning.get("mine_cancelled", false): continue
		if warning.kind not in LINE_WARNINGS and warning.kind not in AREA_WARNINGS: continue
		var actor: Dictionary = r.actor_by_id(warning.owner)
		if actor.is_empty() or actor.hp <= 0.0 or (actor.has("plates") and r.major_player_withdrawn()): continue
		var threatened := _warning_contacts(warning, actor, points)
		if threatened.is_empty(): continue
		if not warning.has("combat_key"):
			next_attack += 1
			warning.combat_key = next_attack
		_remember(warning.combat_key, threatened)
	for actor: Dictionary in r.enemies:
		if actor.hp > 0.0 and actor.has("mine_fuse"):
			_remember_fuse(actor.room_enemy, actor.resident_index, actor.pos, actor.mine_fuse, points)
	for group: String in r.residents:
		if not r.tactics.counts_fuses(group): continue
		var fuses: Dictionary = r.residents[group].get("mine_fuses", {})
		for slot in fuses:
			var fuse: Dictionary = fuses[slot]
			_remember_fuse(group, int(slot), fuse.pos, fuse.left, points)

func record_dash_positions():
	if not dash.is_empty(): dash.after = _body_positions()

func update():
	focus_actor()
	for key in candidates.keys():
		if r.elapsed > float(candidates[key].deadline): candidates.erase(key)
	if r.chapter == null: return
	for actor: Dictionary in r.enemies:
		var role: String = actor.get("mine_role", "")
		if role not in ["shield_linker", "brood_sac"] or actor.hp <= 0.0 or not r.view_rect().has_point(actor.pos): continue
		if r.pos.distance_squared_to(actor.pos) <= 420.0 ** 2 and r.mine_point_lit(actor.pos): _queue_tip(role)
	if pending_tips.is_empty() or r.task_feedback_active() or r.announcement_left > 0.0: return
	var tip: String = pending_tips.pop_front()
	r.chapter.milestones["combat_v2_tip:" + tip] = true
	r.announce(TIPS[tip][0], TIPS[tip][1])

func _queue_tip(role: String):
	if r.chapter == null or r.chapter.milestones.has("combat_v2_tip:" + role) or pending_tips.has(role): return
	pending_tips.append(role)

func shield_block(actor: Dictionary, from: Vector2):
	if not r.view_rect().has_point(actor.pos) or not r.mine_point_lit(actor.pos): return
	_queue_tip("iron_guard")
	if r.elapsed < float(actor.get("mine_block_fx_at", 0.0)): return
	actor.mine_block_fx_at = r.elapsed + .13
	var axis: Vector2 = Vector2(actor.pos).direction_to(from)
	var contact: Vector2 = actor.pos + axis * float(actor.radius)
	r.emit_fx("impact", contact, contact + axis * 27.0, 21.0, Color("#9ebac0"), .19)
	if not r.tactics.sounds.has("shield_clang"): r.tactics.sounds.append("shield_clang")

func visible_spans(start: Vector2, finish: Vector2) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var steps := maxi(1, ceili(start.distance_to(finish) / 19.0))
	var view: Rect2 = r.view_rect()
	for index in steps:
		var a := start.lerp(finish, float(index) / steps)
		var b := start.lerp(finish, float(index + 1) / steps)
		var middle := a.lerp(b, .5)
		if view.has_point(middle) and r.mine_point_lit(middle):
			if not spans.is_empty() and spans[-1].is_equal_approx(a):
				spans[-1] = b
			else:
				spans.append(a)
				spans.append(b)
	return spans

func _remember(key: Variant, threatened: Array):
	if not threatened.is_empty() and not candidates.has(key):
		candidates[key] = {"dash": dash, "parts": threatened, "deadline": r.elapsed + WARNING_WINDOW + PHYSICS_TOLERANCE}

func fuse_key(group: String, slot: int) -> String:
	return "%s/%d" % [group, slot]

func _remember_fuse(group: String, slot: int, center: Vector2, left: float, points: Dictionary):
	if left <= 0.0 or left > WARNING_WINDOW: return
	if not r.view_rect().has_point(center) or not r.mine_point_lit(center): return
	_remember(fuse_key(group, slot), _circle_contacts(points, center, r.tactics.BLAST_RADIUS, 0.0, 13.0))

func _circle_contacts(points: Dictionary, center: Vector2, radius: float, inner: float, margin: float) -> Array:
	var contacts: Array = []
	for id in points:
		if r._inside_strike(points[id], center, radius, inner, Vector2.ZERO, margin if id == -1 else r.ORGAN_HIT_RADIUS):
			contacts.append(id)
	return contacts

func _warning_contacts(warning: Dictionary, actor: Dictionary, points: Dictionary) -> Array:
	var start: Vector2 = warning.pos
	if warning.kind in AREA_WARNINGS:
		if not r.view_rect().has_point(start) or not r.mine_point_lit(start): return []
		var falling_zone: bool = warning.kind == "rockfall" and actor.get("room_skill", "") != "rockfall"
		return _circle_contacts(points, start, warning.radius, warning.inner, 10.0 if falling_zone else 13.0)
	var aim: Vector2 = start.direction_to(warning.end)
	var contacts: Array = []
	if warning.kind == "charge":
		var footprint: float = r.enemy_footprint(actor)
		var end: Vector2 = r.clip_to_cave(start, warning.get("mine_charge_end", warning.end), footprint)
		end = r.clip_enemy_barrier(start, end, footprint)
		_add_warning_contacts(contacts, points, start, end, warning.radius, warning.radius + 7.0, true)
	else:
		var seeker: bool = warning.kind == "boss_seeker"
		var count := int(warning.count) if seeker else 1
		for index in count:
			var spread := index - (count - 1) * .5
			var muzzle: Vector2 = r.clip_to_cave(start, start + aim.orthogonal() * spread * 31.0)
			var end: Vector2 = r.clip_to_cave(muzzle, muzzle + aim.rotated(spread * .095) * (1164.5 if seeker else 3920.0))
			_add_warning_contacts(contacts, points, muzzle, end, 19.0, r.ORGAN_HIT_RADIUS, false)
	return contacts

func _add_warning_contacts(contacts: Array, points: Dictionary, start: Vector2, finish: Vector2,
		head_radius: float, organ_radius: float, charge: bool):
	for id in points:
		if contacts.has(id): continue
		var at: Vector2 = points[id]
		var contact := Geometry2D.get_closest_point_to_segment(at, start, finish)
		if not r.view_rect().has_point(contact) or not r.mine_point_lit(contact): continue
		if _path_hits(at, start, finish, head_radius if id == -1 else organ_radius, charge): contacts.append(id)

func _path_hits(at: Vector2, start: Vector2, finish: Vector2, radius: float, charge: bool) -> bool:
	if charge:
		var contact := Geometry2D.get_closest_point_to_segment(at, start, finish)
		return contact.distance_squared_to(at) < radius * radius and r.line_clear(contact, at) and r.enemy_guard_clear(contact, at)
	var fraction := Trajectory.impact_time(start, finish, at, radius)
	return fraction >= 0.0 and r.line_clear(start.lerp(finish, fraction), at)

func _take_candidate(key: Variant) -> Dictionary:
	var candidate: Dictionary = candidates.get(key, {})
	candidates.erase(key)
	if candidate.is_empty() or r.elapsed > float(candidate.deadline): return {}
	return candidate

func circle_resolved(key: Variant, center: Vector2, radius: float, inner: float, head_margin: float):
	var candidate := _take_candidate(key)
	if candidate.is_empty(): return
	var movement: Dictionary = candidate.dash
	var current := _body_positions()
	if not _circle_contacts(current, center, radius, inner, head_margin).is_empty(): return
	var old_contacts := _circle_contacts(movement.before, center, radius, inner, head_margin)
	var dash_contacts := _circle_contacts(movement.after, center, radius, inner, head_margin)
	for id in candidate.parts:
		if id in old_contacts and id not in dash_contacts and _left_by_dashing(movement, current, id):
			_reward(movement)
			return

func start_sweep(warning: Dictionary, count: int, duration: float) -> Dictionary:
	return {"candidate": _take_candidate(warning.get("combat_key", -1)), "source": warning.owner,
		"until": r.elapsed + duration + PHYSICS_TOLERANCE, "remaining": count, "touched": false,
		"claimed": false, "passed": {}, "held": {}}

func enter_sweep(strike: Dictionary):
	in_sweep = true
	sweep_group = strike

func exit_sweep():
	in_sweep = false
	sweep_group = {}

func contact(part: Dictionary, amount: float):
	if not in_sweep or amount <= 0.0: return
	if not sweep_group.is_empty(): sweep_group.touched = true
	if dash.is_empty() or r.elapsed >= float(dash.end) or sweep_group.get("claimed", false): return
	var id: int = -1 if part.is_empty() else part.feedback_uid
	if r.elapsed < float(dash.protection.get(id, INF)): return
	if id == -1:
		if r.invulnerable <= 0.0 or not is_equal_approx(r.elapsed + r.invulnerable, dash.started + .27): return
	elif r.elapsed < float(part.get("hurt_until", 0.0)) or not is_equal_approx(r.body_dodge_until, dash.end):
		return
	if _reward(dash) and not sweep_group.is_empty(): sweep_group.claimed = true

func _sweep_candidate(strike: Dictionary) -> Dictionary:
	if strike.is_empty() or strike.touched or strike.claimed or r.elapsed > float(strike.until): return {}
	var source: Dictionary = r.actor_by_id(strike.source)
	if source.is_empty() or source.hp <= 0.0 or (source.has("plates") and r.major_player_withdrawn()): return {}
	return strike.candidate

func sweep_resolved(strike: Dictionary, start: Vector2, finish: Vector2, head_radius: float,
		organ_radius: float, charge := false):
	var candidate := _sweep_candidate(strike)
	if candidate.is_empty() or start.is_equal_approx(finish): return
	var movement: Dictionary = candidate.dash
	var current := _body_positions()
	for id in candidate.parts:
		if not movement.after.has(id): continue
		var radius := head_radius if id == -1 else organ_radius
		if _path_hits(movement.after[id], start, finish, radius, charge): strike.held[id] = true
		if _left_by_dashing(movement, current, id) and _path_hits(movement.before[id], start, finish, radius, charge):
			strike.passed[id] = true

func finish_sweep(strike: Dictionary):
	if strike.is_empty(): return
	strike.remaining -= 1
	if strike.remaining > 0: return
	var candidate := _sweep_candidate(strike)
	if candidate.is_empty(): return
	var current := _body_positions()
	for id in strike.passed:
		if current.has(id) and not strike.held.has(id) and _reward(candidate.dash):
			strike.claimed = true
			return

func _left_by_dashing(movement: Dictionary, current: Dictionary, id: int) -> bool:
	return current.has(id) and movement.after.has(id) and r.elapsed >= float(movement.protection[id]) \
		and Vector2(movement.before[id]).distance_squared_to(movement.after[id]) >= 9.0

func _reward(movement: Dictionary) -> bool:
	if r.hp <= 0.0 or r.state != "running" or movement.serial != life_serial or movement.awarded \
			or r.elapsed < counter_at + 1.0 or float(movement.started) <= counter_at:
		return false
	movement.awarded = true
	counter_at = r.elapsed
	counter_position = r.pos
	speed_until = r.elapsed + 1.4
	candidates.clear()
	r.recover_stamina(15.0)
	r.cooldown.core = maxf(0.0, float(r.cooldown.get("core", 0.0)) - .55)
	for part: Dictionary in r.live_parts():
		if Catalog.ACTIVES.has(part.id) or part.id in Catalog.FUSED:
			part.weapon_clock = maxf(0.0, float(part.get("weapon_clock", 0.0)) - .55)
	r.emit_fx("ring", r.pos, Vector2.ZERO, 92.0, COUNTER_TINT, .36)
	r.emit_fx("dash", r.pos, r.pos - Vector2(r.dash_axis) * 72.0, 34.0, COUNTER_TINT, .16)
	r.emit_visual(&"counter", r.pos, Vector2.ZERO, COUNTER_TINT)
	r.tactics.sounds.append("perfect_dodge")
	return true
