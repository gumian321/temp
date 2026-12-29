extends RefCounted
## 四方独立进度。守兽与破防的镇柱先后进入同一个武器命中列表。
const Terrain = preload("res://scripts/reboot/reboot_terrain.gd")
const Tide = preload("res://scripts/four_pillars/pillar_tide.gd")
const Balance = Tide.Balance
const IDS := ["qinglong", "zhuque", "baihu", "xuanwu"]
const NAMES := ["雷脊龙螈", "炽羽蛾皇", "断钢猎虎甲", "玄甲重鳌"]
const FULL_NAMES := ["雷脊龙螈 · 01号", "炽羽蛾皇 · 02号", "断钢猎虎甲 · 03号", "玄甲重鳌 · 04号"]
const DIRECTIONS := ["东", "南", "西", "北"]
const COLORS := [Color("#53efb8"), Color("#ff764a"), Color("#ffc766"), Color("#c2a2ff")]
const TECHNIQUES := ["交雷", "落羽", "虎扑", "震潮"]
const TIPS := ["斜向避开交叉雷击", "变向避开追踪落火", "侧闪躲开扑击", "向内冲刺穿过震波"]
const GUARDED := 0
const OPEN := 1
const BROKEN := 2
const WAKE_DISTANCE := 1120.0
const GUARD_ARENA_RADIUS := 500.0
const MILESTONES := [0.75, 0.50, 0.25]

var tide: Tide
var sites: Array[Dictionary] = []
var broken := 0
var near := -1
var pinned := -1
var engaged := false
# 每场战斗有独立的波前。更换起点与速度时保持原有镇柱的覆盖范围。
const WAVE_LIMIT := 46.0 + 365.0 * 1.7
var wave_start := 46.0
var wave_speed := 365.0
var hazards: Array[Dictionary] = []
var last_break := -10.0
var boss_cast := 0
var next_cast := 0.0
var focus_label := ""
var focus_until := -1.0

func _init(run_seed: int, config: Dictionary, director: Tide = null):
	tide = director if director != null else Tide.new(run_seed, config)
	for i in IDS.size():
		sites.append({"pos":Terrain.SHRINE_POSITIONS[i], "stage":GUARDED, "actor":{}, "changed":-100.0})

func near_guard() -> bool:
	return near >= 0 and sites[near].stage != BROKEN

func target(head: Vector2) -> int:
	if pinned >= 0 and sites[pinned].stage != BROKEN:
		return pinned
	return _nearest(head)

func cycle_target(head: Vector2):
	var current := target(head)
	if current < 0:
		return
	for step_index in range(1, 5):
		var candidate := (current + step_index) % sites.size()
		if sites[candidate].stage != BROKEN:
			# 转回最近的一柱，恢复按距离自动导航。
			pinned = -1 if candidate == _nearest(head) else candidate
			return

func _nearest(head: Vector2) -> int:
	if near_guard():
		return near
	var distance := INF
	var index := -1
	for i in sites.size():
		var p := sites[i]
		if p.stage != BROKEN and head.distance_squared_to(p.pos) < distance:
			distance = head.distance_squared_to(p.pos)
			index = i
	return index

func waypoint(i: int) -> Vector2:
	return Terrain.BOSS_ARENA_CENTER if i < 0 else Vector2(sites[i].pos)

func goal(i: int) -> String:
	if i < 0:
		return "中央决战" if engaged else "返回中央"
	return "%s · %s%s" % [DIRECTIONS[i], NAMES[i], "柱" if sites[i].stage == OPEN else ""]

func priority(run, text: String, duration := 3.5):
	focus_label = text
	focus_until = run.elapsed + duration
	run.announce(text, duration)

func _awaken(run, i: int):
	var site := sites[i]
	var home := Vector2(site.pos).move_toward(Vector2.ZERO, 138.0)
	var e: Dictionary = run.enemy_mgr.spawn_enemy(IDS[i], home, 1.0, {
		"shrine":i, "tier":"guardian", "name":FULL_NAMES[i], "color":COLORS[i], "radius":50.0,
		"home":home, "cast_at":run.elapsed + 1.9, "casting":-1.0, "cycle":0, "milestone_idx":0,
		"seal_rank":broken, "xp":0, "copper":0, "angle":home.angle_to_point(run.centipede.head),
	})
	tide.apply_stats(e)
	site.actor = e
	site.changed = run.elapsed
	priority(run, "%s方镇柱  ·  先杀%s，再破柱心" % [DIRECTIONS[i], NAMES[i]], 2.8)
	run.play_sfx("boss_dash")

func step(run, dt: float):
	var head: Vector2 = run.centipede.head
	near = -1
	for i in sites.size():
		var site := sites[i]
		if site.stage == BROKEN:
			continue
		var close := head.distance_squared_to(site.pos) <= WAKE_DISTANCE * WAKE_DISTANCE
		if close:
			near = i
			if site.actor.is_empty():
				_awaken(run, i)
		if site.actor.is_empty():
			continue
		var e: Dictionary = site.actor
		if e.get("away", false) != (not close):
			e.away = not close
			hazards.clear()
			if site.stage == GUARDED:
				e.casting = -1.0
				e.cast_at = run.elapsed + 1.3
		if not close:
			if site.stage == GUARDED:
				e.pos = Vector2(e.pos).move_toward(e.home, dt * e.speed)
			continue
		if site.stage == OPEN:
			e.pos = site.pos
			if (run.centipede.is_dashing() or run.centipede.was_dashing) and head.distance_to(site.pos) < 83.0 and run.elapsed >= e.ready_at:
				# 冲刺击碎已暴露的柱心，远程武器也可以慢慢拆掉。
				run.damage_enemy(e, float(e.max_hp) * 8.0, "shatter", 0, 1.0, false)
		else:
			_step_guard(run, site, e, dt)
	if broken == 4 and not run.enemy_mgr.boss.is_empty():
		_step_final(run, run.enemy_mgr.boss, head)
	_tick_hazards(run)

func _check_guardian_milestones(run, e: Dictionary, index: int):
	if float(e.hp) <= 0.0 or float(e.max_hp) <= 1.0:
		return
	var ratio := float(e.hp) / float(e.max_hp)
	var m_idx := int(e.get("milestone_idx", 0))
	while m_idx < MILESTONES.size() and ratio <= MILESTONES[m_idx]:
		m_idx += 1
		e.milestone_idx = m_idx
		var center: Vector2 = e.pos
		for k in 6:
			var ang := TAU * float(k) / 6.0 + float(m_idx) * 0.4
			run.spawn_gem(center + Vector2.from_angle(ang) * 52.0, 22, k % 2 == 0)
		var toward_head := center.direction_to(run.centipede.head)
		run.spawn_gem(center + toward_head * 78.0, 0, false, true)
		run.weapons.bursts.append({"pos": center, "radius": 116.0, "life": 0.28, "max_life": 0.28, "color": COLORS[index]})
		run.add_floater(center + Vector2(0, -48), "碎甲 · 生命补给", COLORS[index], true)

func _step_guard(run, site: Dictionary, e: Dictionary, dt: float):
	var head: Vector2 = run.centipede.head
	var index := int(e.shrine)
	_check_guardian_milestones(run, e, index)
	var pos: Vector2 = e.pos
	var distance := head.distance_to(pos)
	var axis := pos.direction_to(head)
	if distance > 10.0 and absf(axis.x) > 0.08:
		e.angle = axis.angle()
	if e.casting > run.elapsed or e.get("stagger", -1.0) > run.elapsed:
		return
	if run.elapsed >= e.cast_at and distance < 680.0:
		var rule: Dictionary = tide.values.foes[e.kind]
		var enraged: bool = e.hp * 2.0 < e.max_hp
		_cast(run, e, index, enraged)
		e.cast_at = run.elapsed + maxf(rule.cooldown * (0.78 if enraged else 1.0), rule.warning + 0.55)
		e.casting = run.elapsed + rule.warning + (0.32 if index == 2 else 0.08)
		if index == 2 and enraged:
			e.casting += maxf(0.44, rule.warning * 0.64) + 0.32
			e.cast_at = maxf(e.cast_at, e.casting + 0.35)
		e.cycle += 1
		return
	var path := axis
	if index == 0 or index == 1:
		var range_wanted := 180.0 if index == 0 else 212.0
		path = (axis * clampf((distance - range_wanted) / 90, -1, 1) + axis.orthogonal() * (0.78 if index == 1 else -0.54)).limit_length()
	var speed := float(e.speed) * (0.7 if e.slow_timer > 0 else 1.0)
	var next := pos + path * speed * dt
	if not e.has("pursuer"):
		next = Vector2(site.pos) + (next - Vector2(site.pos)).limit_length(GUARD_ARENA_RADIUS)
		if next.distance_to(site.pos) < 96.0:
			next = Vector2(site.pos) + Vector2(site.pos).direction_to(pos) * 96.0 + axis.orthogonal() * speed * dt
	e.pos = run.cave.move(pos, next, float(e.radius))

func _step_final(run, boss: Dictionary, head: Vector2):
	var dist := head.distance_to(Terrain.BOSS_ARENA_CENTER)
	if not engaged:
		if dist > 750.0:
			return
		engaged = true
		boss.away = false
		run.centipede.coil_charge = run.centipede.coil_max
		next_cast = run.elapsed + 2.5
		priority(run, "四象裁断 · 钳姬 09     引它撞上岩柱，趁眩晕集火", 4.2)
		run._trigger_story("boss_ironjaw_intro", true)
		return
	if not boss.has("pursuer") and (dist > 1120.0 or Vector2(boss.pos).length() > 1000.0):
		engaged = false
		boss.away = true
		boss.pos = Terrain.BOSS_ARENA_CENTER
		boss.state = "stalk"
		boss.state_timer = 1.4
		hazards.clear()
		return
	var boss_busy: bool = boss.state in ["stun", "phase_shift", "hall_shear_windup", "hall_shear", "pin_cast"]
	if not boss_busy and run.enemy_mgr.has_method("has_active_boss_triad"):
		boss_busy = run.enemy_mgr.has_active_boss_triad()
	if boss_busy:
		next_cast = maxf(next_cast, run.elapsed + 0.45)
	elif run.elapsed >= next_cast and head.distance_to(boss.pos) < 790.0:
		var phase_two: bool = boss.phase >= 2
		_cast(run, boss, boss_cast % 4, phase_two)
		boss_cast += 1
		var rule: Dictionary = tide.values.foes.boss_ironjaw
		next_cast = run.elapsed + maxf(rule.cooldown * (0.74 if phase_two else 1.0), rule.warning + 0.9)

func _cast(run, e: Dictionary, index: int, enraged: bool):
	var rule: Dictionary = tide.values.foes[e.kind]
	var head: Vector2 = run.centipede.head
	var velocity: Vector2 = Vector2(run.centipede.velocity).limit_length(285.0)
	var start: Vector2 = e.pos
	var aim := head + velocity * 0.16
	var axis := start.direction_to(aim)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var shared_overheat := {}
	var template := {"source":e.kind, "index":index, "a":start, "b":aim, "hit":false, "fired":false,
		"wind":float(rule.warning), "start":float(run.elapsed), "duration":0.24, "hit_segs":shared_overheat,
		"force":float(e.get("skill_scale",1.0))}
	match index:
		0:
			for j in (3 if enraged else 2):
				var line := axis.rotated(PI * (0.5 * j if j < 2 else 0.25))
				hazards.append(template.merged({"shape":"bolt","a":aim - line * 346, "b":aim + line * 346, "r":28.0}, true))
		1:
			var dir := velocity.normalized() if velocity.length() > 40.0 else axis.orthogonal()
			for j in (5 if enraged else 3):
				var impact := aim + dir * j * 99.0 + dir.orthogonal() * (sin(j * 2.0) * 53.0)
				hazards.append(template.merged({"shape":"fire", "a":impact, "r":79.0, "start":run.elapsed + j * 0.21, "duration":0.45}, true))
		2:
			var end := start + axis * clampf(start.distance_to(aim) + 124.0, 212.0, 605.0)
			if e.has("shrine") and not e.has("pursuer"):
				var center: Vector2 = sites[e.shrine].pos
				end = center + (end - center).limit_length(GUARD_ARENA_RADIUS + 20.0)
			hazards.append(template.merged({"shape":"dash", "b":end, "r":49.0, "duration":0.32}, true))
			if enraged:
				hazards.append(template.merged({"shape":"dash", "a":end, "b":start,
					"start":run.elapsed + rule.warning + 0.32, "wind":maxf(0.44, rule.warning * 0.64), "r":49.0, "duration":0.32}, true))
		3:
			for j in (2 if enraged else 1):
				hazards.append(template.merged({"shape":"wave", "start":run.elapsed + j * 0.92,
					"r":28.0, "duration":wave_duration()}, true))
	run.play_sfx("sonar")

static func hit_radius(h: Dictionary) -> float:
	# 以虫头中心判断命中，预警也要包含原有的 12 像素接触余量。
	return float(h.r) + 12.0

func wave_duration() -> float:
	return (WAVE_LIMIT-wave_start)/wave_speed

func wave_radius(active: float) -> float:
	return wave_start + wave_speed * maxf(active, 0.0)

func _tick_hazards(run):
	var cent = run.centipede
	var head: Vector2 = cent.head
	for i in range(hazards.size() - 1, -1, -1):
		var h := hazards[i]
		var age := float(run.elapsed) - float(h.start) - float(h.wind)
		if age < 0.0:
			continue
		if age > h.duration:
			hazards.remove_at(i)
			continue
		if not h.fired:
			h.fired = true
			run.play_sfx("cleave" if h.shape == "dash" else "rock")
			run.shake(0.13)
		var origin: Vector2 = h.a
		var prev_origin: Vector2 = h.get("prev_origin", h.a)
		var dist := head.distance_to(origin)
		var hit_segs: Dictionary = h.get("hit_segs", {})
		var overheated_now := 0
		match h.shape:
			"bolt":
				origin = Geometry2D.get_closest_point_to_segment(head, h.a, h.b)
				dist = head.distance_to(origin)
				if cent.has_method("overheat_segments_along"):
					overheated_now = cent.overheat_segments_along(h.a, h.b, hit_radius(h), hit_segs, 2, 2.2)
			"dash":
				origin = Vector2(h.a).lerp(h.b, age / float(h.duration))
				h.prev_origin = origin
				dist = head.distance_to(origin)
				if cent.has_method("overheat_segments_along"):
					overheated_now = cent.overheat_segments_along(prev_origin, origin, hit_radius(h), hit_segs, 2, 2.2)
				if h.source == "baihu":
					var tiger: Dictionary = sites[2].actor
					if not tiger.is_empty() and tiger.kind == "baihu":
						tiger.pos = run.cave.move(tiger.pos, origin, float(tiger.radius)) if tiger.has("pursuer") else origin
						tiger.angle = Vector2(h.a).angle_to_point(h.b)
			"fire":
				if cent.has_method("overheat_segments_along"):
					overheated_now = cent.overheat_segments_along(h.a, h.a, hit_radius(h), hit_segs, 2, 2.2)
			"wave":
				var wr := wave_radius(age)
				dist = absf(dist - wr)
				if cent.has_method("overheat_segment"):
					var band := hit_radius(h) + 26.0
					for s_idx in cent.segment_positions.size():
						if hit_segs.size() >= 2:
							break
						if hit_segs.has(s_idx):
							continue
						if absf(cent.segment_positions[s_idx].distance_to(h.a) - wr) <= band:
							hit_segs[s_idx] = true
							cent.overheat_segment(s_idx, 2.2)
							overheated_now += 1
		if overheated_now > 0:
			run.add_floater(head + Vector2(0, -38), "体节过热 ×%d" % hit_segs.size(), Color("#ff9c66"), true)
		if not h.hit and dist <= hit_radius(h):
			h.hit = true
			var base := float(h.power) if h.has("power") else float(tide.values.foes[h.source].skill)
			var damage := base * float(tide.values.global.harm) * 0.01 * float(h.get("force", 1.0))
			if damage > 0:
				run.hit_player(damage, origin, h.source)

func killed(run, e: Dictionary):
	var index := int(e.shrine)
	var site := sites[index]
	if not is_same(site.actor, e):
		return
	site.changed = run.elapsed
	hazards.clear()
	run.weapons.bursts.append({"pos":e.pos, "life":0.42, "max_life":0.42, "radius":164.0, "color":COLORS[index]})
	if site.stage == GUARDED:
		run.kills += 1
		site.stage = OPEN
		site.actor = run.enemy_mgr.spawn_enemy("seal", site.pos, 1.0, {
			"tier":"seal", "shrine":index, "seal_rank":broken, "name":NAMES[index] + "柱",
			"radius":48.0, "speed":0.0, "damage":0.0, "color":COLORS[index],
			"xp":0, "copper":0, "ready_at":run.elapsed + 0.35})
		tide.apply_stats(site.actor)
		run.centipede.dash_charges = run.centipede.dash_max_charges
		run.centipede.dash_recharge_timer = 0.0
		priority(run, "%s已败  ·  空格冲撞柱心，或靠近自动攻击" % NAMES[index], 4.0)
		run.shake(0.5)
		run.play_sfx("cleave")
		return
	site.stage = BROKEN
	site.actor = {}
	broken += 1
	near = -1
	if pinned == index:
		pinned = -1
	last_break = run.elapsed
	tide.resting = 5.0
	tide.rush_left = 0.0
	tide.rush_in = 10.0
	for other in sites:
		if not other.actor.is_empty():
			other.actor.seal_rank = broken
			tide.apply_stats(other.actor, true)
	run.centipede.coil_charge = run.centipede.coil_max
	run.centipede.invuln_timer = maxf(run.centipede.invuln_timer, 1.4)
	run.shake(0.72)
	run.play_sfx("rock")
	run.clear_enemy_bullets_in_radius(site.pos, 515)
	run._open_specimen_chest(false)
	run.sonar_until = 0.0
	if broken == 4:
		run.summon_boss_ironjaw(true)
	else:
		priority(run, "%s柱崩毁   %d / 4    标本箱已开启 · 盘绕回满" % [NAMES[index], broken], 3.5)
