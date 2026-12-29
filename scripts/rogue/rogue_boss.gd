extends RefCounted
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const TITLES = ["铁颚 · 冲锋兽", "巢母 · 育卵者", "疫巫 · 织疫者", "暴君 · 灾厄之巢"]
const SCHEDULE = [120.0, 300.0, Balance.FULL_PRESSURE_TIME, Balance.ENDLESS_START]
const BASE_HEALTH = [7200.0, 34500.0, 98000.0, 170000.0]
const ARRIVAL_TIME = 1.2
const CHARGE_SPEED = 760.0
const SPIRAL_SPEED = 165.0
const SPIRAL_CURVE = .65
const SWEEP_DOT = .20
const OPEN_ARMOR_TIME = 1.85
const MAJOR_PLATES = 6
const MAJOR_OPEN_TIME = 2.65
const HATCHERY_EGG_OPEN_TIME = 4.25
const GROVE_OPEN_TIME = 4.0
const MAJOR_HEALTH = [5070.0, 6840.0, 7080.0, 91000.0]
const TYRANT_STAGE_HEALTH = 8100.0
const TYRANT_MOLT_TIME = 4.0
const PURSUIT_RANGE = 330.0
const TYRANT_PURSUIT_RANGE = 285.0
const PHASE_COLORS = [Color("ecd4a2"), Color("ff8e74"), Color("d7a6ff")]

static func create(kind: int, at: Vector2, elapsed: float, uid: int, endless: bool = false) -> Dictionary:
	var hp = BASE_HEALTH[kind] * pow(maxf(1.0, elapsed / SCHEDULE[kind]), 1.35)
	if endless: hp = BASE_HEALTH[-1] * pow(maxf(1.0, elapsed / SCHEDULE[-1]), 1.50)
	var shell = [.78, .74, .68, .94][kind]
	if endless: shell = .94
	var attack_scale = (1.0 + clampf((elapsed - SCHEDULE[0]) * .00030, 0.0, .55)) * Balance.endless_damage_scale(elapsed)
	if kind >= 2 and not endless: attack_scale *= .84
	return {
		"uid":uid,"pos":at,"hp":hp,"max_hp":hp,"radius":48.0+kind*6,"speed":102.0,
		"damage":24.0*attack_scale,"attack_scale":attack_scale,"shell":shell,"kind":"boss","boss_kind":kind,"element":"neutral",
		"species":["beetle","queen","mantis","queen"][kind],"angle":0.0,"flash":0.0,"poison":0.0,"bleed":0.0,
		"conduct":0.0,"mark":0.0,"dot_clock":0.0,"knock":Vector2.ZERO,"attack_clock":1.65,"turn":0,"phase":1,
		"charge":0.0,"charge_dir":Vector2.RIGHT,"charge_hit":false,"recover":0.0,"windup":0.0,"dead":false,
	}

static func damage_multiplier(boss: Dictionary) -> float:
	if boss.get("mine_egg_rules", false):
		if boss.mine_vulnerable > 0.0: return 1.65
		return .25 if boss.get("guarded_eggs", 0) > 0 else .70
	if boss.get("mine_boss",false): return 1.60 if boss.mine_vulnerable > 0.0 else .70
	if boss.has("plates"):
		if not shell_open(boss): return 0.0
		return 1.95 if boss.get("tyrant_molt", false) else 1.35
	if boss.get("emerging", 0.0) > 0.0: return .40
	if boss.get("burrowed", false): return .12
	if boss.recover > 0.0 and boss.charge <= 0.0: return 1.35
	return boss.shell

static func shell_open(boss: Dictionary) -> bool:
	return boss.recover > 0.0 and boss.charge <= 0.0 and not boss.get("plate_broken", false)

static func plate_floor(boss: Dictionary) -> float:
	return boss.max_hp * (float(int(boss.plates) - 1) / MAJOR_PLATES)

static func major_phase(boss: Dictionary) -> int:
	if boss.get("tyrant_molt", false): return 2 if boss.element == "earth" else 1
	return clampi(1 + floori((MAJOR_PLATES - int(boss.plates)) / 2.0), 1, 3)

static func begin_recovery(boss: Dictionary, duration: float):
	if boss.has("plates"):
		boss.plate_broken = false
		duration = maxf(duration, boss.get("open_time", MAJOR_OPEN_TIME))
	boss.recover = duration

static func finish_egg(game, egg: Dictionary, broken: bool):
	var queen: Dictionary = game.boss
	if queen.get("uid", -1) != egg.get("queen_uid", -2) or queen.get("egg_round", -1) != egg.get("egg_round", -2) or queen.get("guarded_eggs", 0) <= 0:
		return
	if queen.get("mine_egg_rules", false):
		if egg.get("mine_egg_settled", false): return
		egg.mine_egg_settled = true
		queen.guarded_eggs -= 1
		if queen.hp > 0.0 and not game.major_player_withdrawn():
			if broken: game.mine_queen_egg_broken(queen, egg)
			elif queen.guarded_eggs == 0 and queen.recover <= 0.0: begin_recovery(queen, MAJOR_OPEN_TIME)
		return
	queen.guarded_eggs = 0 if broken else int(queen.guarded_eggs) - 1
	if queen.guarded_eggs > 0 or queen.hp <= 0.0 or game.major_player_withdrawn(): return
	if broken:
		queen.egg_break_time = game.elapsed
		for other in game.nests:
			if other.get("queen_uid", -1) == queen.uid and other.get("egg_round", -1) == queen.egg_round:
				other.hp = 0.0
		if queen.get("mine_boss",false):
			game.mine_queen_egg_broken(queen,egg)
			return
	queen.windup = 0.0
	begin_recovery(queen, HATCHERY_EGG_OPEN_TIME if broken else MAJOR_OPEN_TIME)
	game.emit_fx("armor_change", queen.pos, Vector2.ZERO, queen.radius, Color("ffe1a0"), .42)

static func charge_radius(actor: Dictionary) -> float:
	return float(actor.radius) + 13.0

static func advance_charge(game, actor: Dictionary, dt: float) -> bool:
	if actor.charge <= 0: return false
	var previous: Vector2 = actor.pos
	var speed: float = actor.get("charge_speed", CHARGE_SPEED)
	var finish = previous + Vector2(actor.charge_dir) * speed * minf(dt, actor.charge)
	var radius: float = game.enemy_footprint(actor)
	var terrain_end: Vector2 = game.clip_to_cave(previous, finish, radius)
	actor.pos = game.clip_enemy_barrier(previous, terrain_end, radius)
	actor.charge -= dt
	var hit_wall: bool = actor.pos.distance_squared_to(finish) > .01
	if hit_wall: actor.charge = 0.0
	var damage: float = actor.get("charge_damage", 30.0 * float(actor.get("attack_scale", 1.0)))
	var strike: Dictionary = actor.get("combat_rush", {})
	if game.combat_actions != null: game.combat_actions.enter_sweep(strike)
	game._begin_damage_group(actor.get("charge_organs", {}))
	if actor.has("charge_organs"):
		var organ_damage := damage * (1.25 if game.combat_overhaul else 1.0)
		game.hurt_organs_along(previous, actor.pos, charge_radius(actor), organ_damage, actor.charge_organs, true)
	if not actor.charge_hit:
		var contact = Geometry2D.get_closest_point_to_segment(game.pos, previous, actor.pos)
		if contact.distance_to(game.pos) < charge_radius(actor) and game.line_clear(contact, game.pos) \
				and game.enemy_guard_clear(contact, game.pos):
			game.hurt(damage, contact)
			actor.charge_hit = true
	game._end_damage_group()
	if game.combat_actions != null:
		game.combat_actions.exit_sweep()
		var danger := charge_radius(actor)
		game.combat_actions.sweep_resolved(strike, previous, actor.pos, danger, danger + 7.0, true)
		if actor.charge <= 0.0:
			game.combat_actions.finish_sweep(strike)
			actor.erase("combat_rush")
	if actor.charge <= 0:
		var mining_boss: bool = actor.get("mine_boss",false) and actor.boss_kind == 0
		var mine_rock: bool = game.combat_overhaul and actor.has("mine_rock_recovery")
		if hit_wall and mine_rock and terrain_end.distance_squared_to(finish) > .01 and terrain_end.is_equal_approx(actor.pos):
			var rock: Dictionary = game.cave.wall_hit(previous, finish, radius)
			if game.impact_mine_rock(actor, rock): return true
		if hit_wall and ((mining_boss and not mine_rock) or actor.get("mine_breach",false)):
			var hit: Dictionary = game.cave.wall_hit(previous,finish,radius)
			if not hit.is_empty():
				game.mine_charge_collided(actor,hit)
				if mining_boss: return true
		if float(actor.get("ward", 0.0)) > 0.0 and game.cave != null:
			var ahead: Vector2 = actor.pos + Vector2(actor.charge_dir) * 12.0
			if hit_wall or not game.cave.clear_segment(actor.pos, ahead, game.enemy_footprint(actor)):
				actor.ward = maxf(0.0, actor.ward - actor.ward_max * .35)
				game.emit_fx("armor_change", actor.pos, Vector2.ZERO, float(actor.radius) + 20.0, Color("b9ddae"), .43)
		var role: String = actor.get("ironjaw_role", "")
		var duration: float = actor.get("charge_recovery", 2.0)
		if actor.has("wall_recovery") and (hit_wall or not game.cave.clear_segment(actor.pos,actor.pos+Vector2(actor.charge_dir)*16.0,radius)):
			duration = actor.wall_recovery
		if role == "king" and actor.pos.distance_squared_to(finish) > .01: duration = 3.10
		begin_recovery(actor, duration)
	return true

static func step(game, boss:Dictionary, dt:float):
	if float(boss.get("molt_until", 0.0)) > game.elapsed: return
	boss.recover=maxf(0,boss.recover-dt)
	boss.windup = maxf(0, boss.windup - dt)
	var role: String = boss.get("ironjaw_role", "")
	var major = boss.has("plates")
	var mining: bool = boss.get("mine_boss",false)
	if mining:
		boss.mine_vulnerable = maxf(0.0,boss.mine_vulnerable-dt)
		var phase := 3 if boss.hp <= boss.max_hp / 3.0 else (2 if boss.hp <= boss.max_hp * 2.0 / 3.0 else 1)
		if game.combat_overhaul: phase = mini(phase, boss.phase + 1)
		if phase > boss.phase:
			boss.phase = phase
			boss.turn = 0
			boss.speed += 12.0
			boss.attack_clock = minf(boss.attack_clock,.62)
			game.emit_fx("armor_change",boss.pos,Vector2.ZERO,boss.radius,PHASE_COLORS[phase - 1],.55)
	elif major and major_phase(boss) > boss.phase:
		boss.phase = major_phase(boss)
		boss.turn = 0
		boss.speed += 24.0 if boss.boss_kind == 3 else 11.0
		boss.attack_clock = minf(boss.attack_clock, .65)
	elif not major and boss.hp<=boss.max_hp*.5 and boss.phase==1:
		boss.phase=2
		game.announce("%s · 狂暴", 2.5, [boss.get("title", TITLES[boss.boss_kind])])
		game.emit_fx("burst",boss.pos,Vector2.ZERO,90,Color("ff6985"),.6)
	if advance_charge(game, boss, dt): return
	var toward:Vector2=game.pos-boss.pos
	var circles: bool = boss.get("hatchery_queen", false) or boss.get("grove_witch", false)
	boss.angle=toward.angle()
	if major and game.major_player_withdrawn():
		boss.recover = 0.0
		boss.windup = 0.0
		if boss.has("guarded_eggs"): boss.guarded_eggs = 0
		boss.erase("grove_flank_to")
		boss.burrowed = false
		boss.blind_time = 0.0
		boss.attack_clock = .9
		if Vector2(boss.pos).distance_squared_to(game.arena_center) > 40.0 * 40.0:
			game.move_actor(boss, Vector2(boss.pos).direction_to(game.arena_center), 180.0, dt)
		return
	if boss.has("grove_flank_to"):
		_step_grove_flank(game, boss, dt)
		return
	if boss.windup > 0.0:
		if major: boss.angle = boss.get("attack_angle", boss.angle)
		return
	if (not role.is_empty() or major or mining) and (boss.recover > 0.0 or boss.get("guarded_eggs", 0) > 0):
		if circles:
			var pace = .25 if boss.get("grove_witch", false) else .45
			_circle_player(game, boss, toward, dt, pace if boss.recover > 0.0 else 1.0)
		else:
			boss.angle = boss.get("attack_angle", boss.angle)
		return
	var tyrant = major and boss.boss_kind == 3
	var can_see: bool = game.line_clear(boss.pos, game.pos)
	var pressure_distance = TYRANT_PURSUIT_RANGE if tyrant else PURSUIT_RANGE
	if major and boss.phase == 3 and not boss.get("first_layout", false) \
		and (toward.length_squared() >= pressure_distance * pressure_distance or (tyrant and not can_see)):
		_press_retreat(game, boss, toward, can_see, dt)
		return
	if (not tyrant and not game.view_rect().grow(-65).has_point(boss.pos)) or not can_see:
		if boss.has("plates"):
			boss.blind_time = float(boss.get("blind_time", 0.0)) + dt
			# A pillar can block the chase but cannot stall a round of the duel.
			if boss.blind_time >= 1.65 and toward.length_squared() < pow(game.arena_radius * 1.30, 2.0):
				boss.blind_time = 0.0
				if boss.get("first_layout", false) and boss.plates > 3:
					if _charge_around_cover(game, boss, toward.normalized()): return
				else:
					boss.windup = 1.05
					boss.attack_clock = 1.25
					game.warn("ring", boss.pos, Vector2.ZERO, 258.0, boss.windup, boss.uid, 127.0)
					return
		if boss.recover<=0: game.move_actor(boss, toward.normalized(), 240, dt)
		boss.attack_clock=maxf(boss.attack_clock,.85)
		return
	if boss.has("blind_time"): boss.blind_time = 0.0
	var chase_distance = 190.0 - (boss.phase - 1) * 26.0 if tyrant else 190.0
	if circles:
		_circle_player(game, boss, toward, dt)
	elif boss.recover<=0 and toward.length()>chase_distance:
		game.move_actor(boss, toward.normalized(), boss.speed, dt)
	boss.attack_clock-=dt
	if boss.attack_clock>0:return
	var pattern:int=boss.turn%3
	var type:int=boss.boss_kind
	if type==3:type=boss.turn%3;pattern=(boss.turn/3)%3
	var target:Vector2=game.pos
	var origin:Vector2=boss.pos
	var direction=(target-origin).normalized()
	var delay=.95 if boss.phase==1 else .72
	boss.recover = 0.0
	boss.windup = delay
	if mining:
		_mine_attack(game,boss,origin,target,direction)
		boss.turn += 1
		boss.attack_clock = [1.24,1.02,.82][boss.phase - 1]
		return
	if major:
		boss.attack_angle = boss.angle
		_major_attack(game, boss, origin, target, direction)
		boss.turn += 1
		boss.attack_clock = [1.65, 1.20, .90][boss.phase - 1]
		if tyrant and boss.phase == 3: boss.attack_clock = .50
		return
	if not role.is_empty():
		boss.attack_angle = direction.angle()
		_ironjaw_attack(game, boss, role, origin, target, direction, delay)
		boss.turn += 1
		boss.attack_clock = 2.0 + delay if boss.phase == 1 else 1.70
		return
	match type:
		0:
			match pattern:
				0:
					var endpoint: Vector2 = game.clip_to_cave(origin, origin + direction * 490, game.enemy_footprint(boss))
					if endpoint.distance_squared_to(origin) < 400:
						game.warn("slam", target, Vector2.ZERO, 100, delay, boss.uid)
					else:
						game.warn("charge", origin, endpoint, 72, delay, boss.uid)
				1: game.warn("slam",target,Vector2.ZERO,100,delay,boss.uid)
				2:
					boss.windup += .20
					game.warn("ring",origin,Vector2.ZERO,225,boss.windup,boss.uid,120)
		1:
			match pattern:
				0:
					for i in 3:
						var at=target+Vector2.from_angle(i*TAU/3+boss.angle)*150
						game.lob_hostile(origin, game.clip_to_cave(target, at), "enemy_egg", 30.0, 0.0)
					boss.windup = 0.0
					begin_recovery(boss, OPEN_ARMOR_TIME)
				1: game.warn("fan",origin,target,330,delay,boss.uid,0,9 if boss.phase==1 else 13)
				2:
					boss.windup += .36
					for i in 3:game.warn("slam",target+direction.orthogonal()*(i-1)*130,Vector2.ZERO,76,delay+i*.18,boss.uid)
		2:
			match pattern:
				0:
					boss.windup += .48
					for i in 4:game.warn("pool",target+Vector2.from_angle(i*TAU/4+boss.angle)*135,Vector2.ZERO,85,delay+i*.16,boss.uid)
				1:game.warn("spiral",origin,target,300,delay,boss.uid,0,16 if boss.phase==1 else 24)
				2:game.warn("salvo",origin,target,310,delay,boss.uid,0,18 if boss.phase==1 else 26)
	boss.turn+=1
	if boss.phase == 2 and game.expedition and not game.preview and not game.endless:
		boss.attack_clock = 2.1 + delay
	else:
		boss.attack_clock = (3.35 if boss.phase == 1 else 2.65) + delay

static func _mine_attack(game, actor: Dictionary, origin: Vector2, target: Vector2, axis: Vector2):
	var phase: int = actor.phase
	actor.windup = 0.0
	actor.attack_angle = axis.angle()
	if actor.boss_kind == 0:
		match actor.turn % 3:
			0:
				var finish := origin + axis * (460.0 + 45.0 * phase)
				var warning_end: Vector2 = game.clip_to_cave(origin,finish,game.enemy_footprint(actor))
				_major_warning(game,actor,"charge",origin,warning_end,68.0,.96)
				game.warnings[-1].mine_charge_end = finish
			1:
				for i in phase:
					var side := axis.orthogonal() * (i - (phase - 1) * .5) * 108.0
					var impact: Vector2 = game.clip_to_cave(target,target + side,12.0)
					_major_warning(game,actor,"slam",impact,Vector2.ZERO,82.0,.72 + i*.20)
			2:
				_major_warning(game,actor,"ring",origin,Vector2.ZERO,217.0 + 25.0 * phase,.87,100.0)
				if phase == 3: _major_warning(game,actor,"slam",target,Vector2.ZERO,104.0,1.45)
		return
	if actor.boss_kind == 2:
		match actor.turn % 3:
			0:
				var side := axis.orthogonal()
				_fracture(game,actor,origin,Vector2.ZERO,axis,1.05,36.0)
				if phase >= 2:
					_fracture(game,actor,origin,side*116.0,axis,1.42,29.0)
					_fracture(game,actor,origin,-side*116.0,axis,1.42,29.0)
			1:
				for i in phase:
					var stamp: Vector2 = game.clip_to_cave(target,target + axis.orthogonal()*(i-(phase-1)*.5)*135.0,12.0)
					_major_warning(game,actor,"pool",stamp,Vector2.ZERO,83.0+phase*8.0,1.03+i*.21)
			2:
				_major_warning(game,actor,"fan",origin,target,320.0,.90,0.0,5+phase*2)
				if phase == 3: _major_warning(game,actor,"spiral",origin,target,350.0,1.62,0.0,16)
		return
	match actor.turn % 3:
		0: _warn_queen_eggs(game,actor,target,axis.orthogonal(),1.05)
		1: _major_warning(game,actor,"fan",origin,target,320.0,.82,0.0,5 + phase * 2)
		2:
			for i in phase:
				var impact: Vector2 = game.clip_to_cave(target,target + axis.orthogonal()*(i - (phase-1)*.5)*105.0,10.0)
				_major_warning(game,actor,"silk",impact,Vector2.ZERO,72.0,.85+i*.16)
			if phase == 3: _major_warning(game,actor,"salvo",origin,target,315.0,1.46,0.0,13)

static func _circle_player(game, boss: Dictionary, toward: Vector2, dt: float, pace: float = 1.0):
	var distance = toward.length()
	var forward = toward.normalized() if distance > 1.0 else Vector2.from_angle(boss.angle)
	var advance = clampf((distance - 165.0) / 105.0, -.65, 1.0)
	var flank = 1.0 - smoothstep(220.0, 340.0, distance)
	var side = 1.0 if int(boss.turn) % 4 < 2 else -1.0
	var from_center: Vector2 = boss.pos - game.arena_center
	var rim = smoothstep(game.arena_radius - 185.0, game.arena_radius - 78.0, from_center.length())
	var direction = forward * advance + forward.orthogonal() * flank * side - from_center.normalized() * rim
	game.move_actor(boss, direction.normalized(), float(boss.speed) * pace, dt)

static func _press_retreat(game, boss: Dictionary, toward: Vector2, can_see: bool, dt: float):
	boss.attack_clock -= dt
	if boss.attack_clock > 0.0:
		if toward.length_squared() > 130.0 * 130.0:
			game.move_actor(boss, toward.normalized(), boss.speed * 1.35, dt)
		return
	var origin: Vector2 = boss.pos
	var target: Vector2 = game.pos
	var tyrant = boss.boss_kind == 3
	var intercept = Vector2.INF
	if tyrant and (not can_see or boss.get("last_pressure", "") == "seeker"):
		intercept = _intercept_point(game, boss, target, toward.normalized())
	boss.burrowed = intercept.is_finite()
	if boss.burrowed:
		_major_warning(game, boss, "boss_intercept", origin, intercept, 104.0, 1.02)
		boss.last_pressure = "boss_intercept"
	elif can_see:
		_major_warning(game, boss, "boss_seeker", origin, target, 30.0, .94, 0.0, 2 if tyrant else 1, .28)
		boss.last_pressure = "seeker"
	else:
		_major_warning(game, boss, "pursuit", target, Vector2.ZERO, 84.0, 1.12, 0.0, 0, .64)
	boss.windup = maxf(boss.windup, .94)
	boss.attack_angle = toward.angle()
	boss.attack_clock = .52 if tyrant else .92

static func _intercept_point(game, boss: Dictionary, target: Vector2, axis: Vector2) -> Vector2:
	if game.cave == null: return Vector2.INF
	var velocity = Vector2.ZERO if game.body == null else Vector2(game.body.velocity)
	var direction = velocity.normalized() if velocity.length_squared() > 70.0 * 70.0 else axis
	var lead = clampf(velocity.length() * .69, 93.0, 225.0)
	var clearance: float = game.enemy_footprint(boss)
	for heading in [direction, direction.orthogonal(), -direction.orthogonal()]:
		var proposed: Vector2 = target + heading * lead
		var offset: Vector2 = (proposed - game.arena_center).limit_length(game.arena_radius + 114.0)
		var at: Vector2 = game.clip_to_cave(target, game.arena_center + offset, clearance)
		if at.distance_squared_to(target) < 74.0 * 74.0 or game.cave.wall_blocked(at, clearance): continue
		return at
	return Vector2.INF

static func _major_warning(game, boss: Dictionary, kind: String, at: Vector2, end: Vector2,
		reach: float, delay: float, inner: float = 0.0, shots: int = 0, lock_left: float = 0.0):
	boss.windup = maxf(boss.windup, delay)
	game.warn(kind, at, end, reach, delay, boss.uid, inner, shots, lock_left)

static func _warn_queen_eggs(game, queen: Dictionary, target: Vector2, side: Vector2, delay: float):
	queen.egg_round += 1
	if queen.get("mine_egg_rules", false): queen.mine_egg_serial = 0
	var offsets := [-122.0] if queen.get("mine_egg_count",2) == 1 else [-122.0,122.0]
	for offset in offsets:
		var landing: Vector2 = game.clip_to_cave(target, target + side * offset, 18.0)
		_major_warning(game, queen, "egg", landing, Vector2.ZERO, 32.0, delay)


static func _hatchery_release(game, queen: Dictionary, kind: String, aim: Vector2) -> void:
	queen.hatchery_release = {"kind": kind, "aim": aim,
		"at": game.elapsed - float(queen.get("impact_stop_total", 0.0))}


static func _step_grove_flank(game, boss: Dictionary, dt: float):
	var offset: Vector2 = boss.grove_flank_to - boss.pos
	if offset.length_squared() > 10.0 * 10.0 and boss.grove_flank_left > 0.0:
		boss.grove_flank_left -= dt
		boss.angle = offset.angle()
		game.move_actor(boss, offset.normalized(), minf(270.0, offset.length() / maxf(.001, dt)), dt)
		return
	boss.erase("grove_flank_to")
	boss.attack_angle = Vector2(boss.pos).angle_to_point(game.pos)
	boss.angle = boss.attack_angle
	_major_warning(game, boss, "fan", boss.pos, game.pos, 330.0, .77, 0.0, 7 + boss.phase * 2)
	game.warnings[-1].show_warning = false

static func _charge_around_cover(game, boss: Dictionary, toward: Vector2) -> bool:
	var origin: Vector2 = boss.pos
	var center: Vector2 = game.arena_center
	var footprint: float = game.enemy_footprint(boss)
	var limit: float = game.arena_radius - 146.0
	var endpoint = origin
	var score = INF
	for turn in [0.0, .55, -.55, 1.05, -1.05, 1.55, -1.55, 2.15, -2.15, PI]:
		var aim = center + (origin + toward.rotated(turn) * 370.0 - center).limit_length(limit)
		var candidate: Vector2 = game.clip_to_cave(origin, aim, footprint)
		if candidate.distance_squared_to(origin) < 82.0 * 82.0: continue
		var cost = candidate.distance_to(game.pos)
		if not game.line_clear(candidate, game.pos): cost += game.arena_radius
		if cost >= score: continue
		score = cost
		endpoint = candidate
	if endpoint == origin: return false
	boss.attack_angle = origin.angle_to_point(endpoint)
	boss.angle = boss.attack_angle
	boss.attack_clock = 1.25
	_major_warning(game, boss, "charge", origin, endpoint, 68.0, 1.16)
	return true

static func _fracture(game, boss: Dictionary, origin: Vector2, lateral: Vector2, axis: Vector2, delay: float, width: float = 44.0):
	var start: Vector2 = game.clip_to_cave(origin, origin + lateral, 5.0)
	var end: Vector2 = game.clip_to_cave(start, start + axis * 460.0, 5.0)
	if start.distance_squared_to(end) < 72.0 * 72.0:
		_major_warning(game, boss, "slam", start, Vector2.ZERO, 94.0, delay)
	else:
		_major_warning(game, boss, "fracture", start, end, width, delay)

static func _major_attack(game, boss: Dictionary, origin: Vector2, target: Vector2, axis: Vector2):
	if axis.is_zero_approx(): axis = Vector2.RIGHT
	var side = axis.orthogonal()
	var phase: int = boss.phase
	var alternate = int(boss.turn) % 2 == 1
	if boss.get("tyrant_molt", false):
		if phase == 1:
			var aim: Vector2 = game.arena_center + (origin + axis * 445.0 - game.arena_center).limit_length(game.arena_radius - 85.0)
			var end: Vector2 = game.clip_to_cave(origin, aim, game.enemy_footprint(boss))
			if origin.distance_squared_to(end) >= 52.0 * 52.0:
				_major_warning(game, boss, "charge", origin, end, 66.0, 1.12)
			else:
				_major_warning(game, boss, "sweep", origin, target, 218.0, 1.0)
		else:
			_major_warning(game, boss, "ring", origin, Vector2.ZERO, 282.0, 1.06, 118.0)
			_fracture(game, boss, origin, side * (96.0 if alternate else -96.0), axis, 1.62, 52.0)
		return
	match int(boss.boss_kind):
		0:
			var first_layout: bool = boss.get("first_layout", false)
			if first_layout and boss.plates <= 3 and alternate:
				_major_warning(game, boss, "ring", origin, Vector2.ZERO, 275.0, 1.08, 130.0)
			elif first_layout or phase == 1 or (phase == 2 and alternate):
				var aim: Vector2 = game.arena_center + (origin + axis * 460.0 - game.arena_center).limit_length(game.arena_radius - 146.0)
				var end: Vector2 = game.clip_to_cave(origin, aim, game.enemy_footprint(boss))
				if (first_layout or not alternate) and origin.distance_squared_to(end) > 38.0 * 38.0:
					_major_warning(game, boss, "charge", origin, end, 68.0, 1.16)
				else:
					_major_warning(game, boss, "sweep", origin, target, 248.0, 1.02)
			elif phase == 2:
				for i in range(-1, 2):
					var stamp: Vector2 = game.clip_to_cave(target, target + side * float(i) * 112.0, 5.0)
					_major_warning(game, boss, "slam", stamp, Vector2.ZERO, 94.0, .94 + (i + 1) * .28)
			else:
				_major_warning(game, boss, "ring", origin, Vector2.ZERO, 275.0, .90, 140.0)
				var center = origin if not alternate else game.clip_to_cave(origin, target, 5.0)
				_major_warning(game, boss, "slam", center, Vector2.ZERO, 126.0, 1.56)
		1:
			var hatchery: bool = boss.get("hatchery_queen", false)
			if hatchery and not alternate:
				if phase > 1:
					_major_warning(game, boss, "fan", origin, target, 330.0, .85, 0.0, 9 if phase == 2 else 13)
					if game.cave.hatchery_layout:
						game.warnings[-1].hatchery_followup = true
						return
				_warn_queen_eggs(game, boss, target, side, 1.10)
			elif phase == 1 and (not alternate or hatchery):
				for offset in [-128.0, 128.0]:
					var stamp: Vector2 = game.clip_to_cave(target, target + side * offset, 5.0)
					_major_warning(game, boss, "silk", stamp, Vector2.ZERO, 76.0, 1.0)
			elif phase == 1:
				for offset in [-106.0, 106.0]:
					var landing: Vector2 = game.clip_to_cave(target, target + side * offset, 16.0)
					_major_warning(game, boss, "egg", landing, Vector2.ZERO, 32.0, 1.10)
			elif phase == 2:
				_major_warning(game, boss, "fan", origin, target, 330.0, .90, 0.0, 11)
				var stamp: Vector2 = game.clip_to_cave(target, target + axis * 80.0, 5.0)
				_major_warning(game, boss, "silk", stamp, Vector2.ZERO, 93.0, 1.44)
			else:
				_major_warning(game, boss, "salvo", origin, target, 305.0, .87, 0.0, 16)
				if not hatchery:
					for offset in [-144.0, 144.0]:
						var landing: Vector2 = game.clip_to_cave(target, target + side * offset, 16.0)
						_major_warning(game, boss, "egg", landing, Vector2.ZERO, 32.0, 1.32)
				_major_warning(game, boss, "slam", target, Vector2.ZERO, 83.0, 1.90 if alternate else 1.77)
		2:
			if boss.get("grove_witch", false) and game.cave.grove_layout:
				var lateral = side * (-1.0 if alternate else 1.0)
				var center: Vector2 = game.arena_center
				var pool_at = center + (target + lateral * 97.0 - center).limit_length(game.arena_radius - 93.0)
				pool_at = game.clip_to_cave(target, pool_at, 10.0)
				var flank_to = center + (origin - lateral * 222.0 + axis * 32.0 - center).limit_length(game.arena_radius - 112.0)
				_major_warning(game, boss, "pool", pool_at, Vector2.ZERO, 81.0 + phase * 8.0, .91)
				game.warnings[-1].show_warning = false
				game.warnings[-1].grove_flank_to = game.clip_to_cave(origin, flank_to, game.enemy_footprint(boss))
			elif boss.get("grove_witch", false) and alternate:
				for side_offset in [-166.0, 166.0]:
					var at: Vector2 = game.clip_to_cave(target, target + side * side_offset, 8.0)
					_major_warning(game, boss, "pool", at, Vector2.ZERO, 88.0, 1.08)
				_major_warning(game, boss, "fan", origin, target, 300.0, 1.54, 0.0, 7 + phase * 2)
			elif phase == 1 and not alternate:
				_major_warning(game, boss, "pool", target, Vector2.ZERO, 96.0, 1.1)
			else:
				_major_warning(game, boss, "spiral", origin, target, 310.0, .96, 0.0, 12 + phase * 2)
				if phase >= 2:
					for offset in [-115.0, 115.0]:
						var stamp: Vector2 = game.clip_to_cave(target, target + side * offset, 8.0)
						_major_warning(game, boss, "pool", stamp, Vector2.ZERO, 78.0, 1.43)
				if phase == 3:
					var aim = origin + (side if alternate else -side) * 260.0
					_major_warning(game, boss, "fan", origin, aim, 290.0, 1.84, 0.0, 9)
		3:
			if phase == 1:
				# Lock the aim for a long beat before releasing the cut.
				_fracture(game, boss, origin, Vector2.ZERO, axis, 1.42)
				if alternate:
					_major_warning(game, boss, "slam", target, Vector2.ZERO, 92.0, 1.94)
			elif phase == 2:
				var turn_side = -side if alternate else side
				_fracture(game, boss, origin, turn_side * 114.0, axis, .94, 48.0)
				_fracture(game, boss, origin, -turn_side * 114.0, axis, 1.34, 48.0)
				_major_warning(game, boss, "pursuit", target, Vector2.ZERO, 88.0, 1.93, 0.0, 0, .75)
			elif alternate:
				_major_warning(game, boss, "pursuit", target, Vector2.ZERO, 102.0, 1.10, 0.0, 0, .73)
				_major_warning(game, boss, "pursuit", target, Vector2.ZERO, 113.0, 1.96, 0.0, 0, .73)
				_major_warning(game, boss, "ring", origin, Vector2.ZERO, 311.0, 2.66, 147.0)
			else:
				_major_warning(game, boss, "ring", origin, Vector2.ZERO, 311.0, 1.08, 147.0)
				_major_warning(game, boss, "pursuit", target, Vector2.ZERO, 112.0, 1.94, 0.0, 0, .73)
				_fracture(game, boss, origin, side * 86.0, axis, 2.44, 62.0)

static func _ironjaw_attack(game, boss: Dictionary, role: String, origin: Vector2, target: Vector2, axis: Vector2, delay: float):
	if axis.is_zero_approx(): axis = Vector2.RIGHT
	var side = axis.orthogonal()
	var pattern = int(boss.turn) % (4 if boss.phase == 2 else 3)
	match role:
		"brood":
			match pattern:
				0:
					for offset in [-122.0,122.0]:
						var at = game.clip_to_cave(target, target + side * offset, 5.0)
						game.warn("silk", at, Vector2.ZERO, 82.0, delay, boss.uid)
				1:
					for i in (3 if boss.phase == 2 else 2):
						var to: Vector2 = game.clip_to_cave(origin, target + side * (i - .5) * 123.0, 20.0)
						game.lob_hostile(origin, to, "enemy_egg", 32.0, 0.0)
					boss.windup = 0.0
					begin_recovery(boss, 2.0)
				2: game.warn("fan", origin, target, 244.0, delay, boss.uid, 0.0, 7)
				_: game.warn("sweep", origin, origin + axis * 265.0, 222.0, delay, boss.uid)
		"stone":
			match pattern:
				0, 3: game.warn("sweep", origin, origin + axis * 260.0, 233.0, delay, boss.uid)
				1:
					var to: Vector2 = game.clip_to_cave(origin, origin + axis * 318.0, 26.0)
					game.warn("charge", origin, to, 61.0, delay, boss.uid)
					var back: Vector2 = game.clip_to_cave(to, to - axis * 188.0 + side * 60.0, 26.0)
					game.warn("charge", to, back, 61.0, delay + .70, boss.uid)
					boss.windup = delay + .70
				2: game.warn("ring", origin, Vector2.ZERO, 246.0, delay + .16, boss.uid, 132.0)
		"mine":
			match pattern:
				0, 3:
					var breach: Vector2 = game.clip_to_cave(origin, target, 32.0)
					game.warn("burrow", origin, breach, 91.0, delay + .25, boss.uid, 0.0, 6)
					boss.windup = delay + .25
					boss.burrowed = true
				1:
					for i in range(-1, 2):
						var rock: Vector2 = game.clip_to_cave(target, target + side * i * 104.0, 6.0)
						game.warn("rockfall", rock, Vector2.ZERO, 62.0, delay + (i + 1) * .13, boss.uid)
					boss.windup = delay + .26
				2: game.warn("slam", target, Vector2.ZERO, 114.0, delay, boss.uid)
		"husk":
			match pattern:
				0: game.warn("ring", origin, Vector2.ZERO, 270.0, delay, boss.uid, 108.0)
				1, 3: game.warn("salvo", origin, target, 285.0, delay, boss.uid, 0.0, 15)
				2: game.warn("sweep", origin, origin + axis * 230.0, 220.0, delay, boss.uid)

static func barrage_directions(kind: String, aim: float, count: int) -> PackedVector2Array:
	var directions = PackedVector2Array()
	var middle = floori(count * .5)
	for i in count:
		# The radial salvo leaves a gap facing away from the locked target.
		if kind == "salvo" and i > middle - 2 and i < middle + 2: continue
		var angle = lerpf(-.72, .72, float(i) / maxi(1, count - 1)) if kind == "fan" else i * TAU / count + .17
		directions.append(Vector2.from_angle(aim + angle))
	return directions

static func resolve(game, warning:Dictionary, last_warning: bool = true):
	var owner=game.actor_by_id(warning.owner)
	if owner.is_empty() or owner.hp<=0:return
	var at:Vector2=warning.pos
	var radius:float=warning.radius
	var attack_scale: float = owner.get("attack_scale", 1.0)
	var tyrant = owner.has("plates") and owner.boss_kind == 3
	if tyrant: attack_scale *= [1.0, 1.08, 1.24][owner.phase - 1]
	match warning.kind:
		"boss_seeker":
			var direction = at.direction_to(warning.end)
			if direction.is_zero_approx(): direction = Vector2.from_angle(owner.angle)
			var strike: Dictionary = {}
			if game.combat_actions != null:
				strike = game.combat_actions.start_sweep(warning, warning.count, 1.7)
			for i in warning.count:
				var spread = float(i) - (warning.count - 1) * .5
				var muzzle: Vector2 = game.clip_to_cave(at, at + direction.orthogonal() * spread * 31.0)
				var shot: Dictionary = game.hostile_shot(muzzle, direction.rotated(spread * .095) * 685.0,
					(27.0 if tyrant else 22.0) * attack_scale)
				shot.visual = "boss_seeker"
				if not strike.is_empty(): shot.combat_sweep = strike
				if game.combat_overhaul: shot.organ_scale = 1.25
				shot.seek_left = 1.22 if tyrant else 1.02
				shot.path = PackedVector2Array([muzzle])
				shot.life = 1.7
				shot.trail = 86.0
		"boss_intercept":
			var landing: Vector2 = game.clip_enemy_barrier(owner.pos, warning.end, game.enemy_footprint(owner))
			owner.pos = landing
			owner.burrowed = false
			if landing.is_equal_approx(warning.end):
				game.hurt_area(landing, radius, 29.0 * attack_scale, 0.0, Vector2.ZERO, 13.0,
					1.25 if game.combat_overhaul else .62)
				game.emit_fx("boss_shockwave", landing, Vector2.ZERO, radius, Color("dcb2ff"), .36)
		"charge":
			var start: Vector2 = owner.pos
			var finish: Vector2 = warning.get("mine_charge_end",warning.end)
			owner.charge_dir = start.direction_to(finish)
			owner.charge = start.distance_to(finish) / float(owner.get("charge_speed", CHARGE_SPEED))
			if game.combat_actions != null and owner.charge > 0.0:
				owner.combat_rush = game.combat_actions.start_sweep(warning, 1, owner.charge)
			owner.charge_hit = false
			if game.body_takes_damage(): owner.charge_organs = {}
			owner.angle = owner.charge_dir.angle()
			if owner.get("ironjaw_role", "") == "king":
				owner.attack_angle = owner.angle
				var ahead = Vector2(warning.end) + Vector2(owner.charge_dir) * 10.0
				owner.charge_recovery = 3.1 if not game.cave.clear_segment(warning.end, ahead, game.enemy_footprint(owner)) else 1.75
			if owner.get("tyrant_molt", false):
				owner.attack_angle = owner.angle
				var ahead = Vector2(warning.end) + Vector2(owner.charge_dir) * 18.0
				owner.charge_recovery = 6.0 if not game.cave.clear_segment(warning.end, ahead, game.enemy_footprint(owner)) else owner.open_time
			if owner.kind == "guard" or owner.get("room_skill", "") in ["pounce", "stone_charge", "grove_ram", "grove_gate_guard"]:
				owner.windup = false
			if owner.charge <= 0.0: begin_recovery(owner, owner.get("charge_recovery", OPEN_ARMOR_TIME))
			return
		"slam", "ring", "pursuit":
			var damage = 30.0 if warning.kind == "pursuit" else 26.0
			var organ_scale = 1.25 if game.combat_overhaul else (.57 if tyrant else .85)
			game.hurt_warned_area(warning.get("combat_key", -1), at, radius, damage * attack_scale, warning.inner, 13.0, organ_scale)
			game.emit_fx("boss_shockwave", at, Vector2.ZERO, radius, Color("ff617f"), .40)
			if tyrant and owner.phase == 3 and warning.kind == "pursuit":
				game.zones.append({"pos": at, "radius": radius * .78, "life": 2.20, "total": 2.20,
					"tick": .38, "hostile": true, "damage": 10.0 * attack_scale, "boss_hazard": "scorch"})
		"fracture":
			var contact = Geometry2D.get_closest_point_to_segment(game.pos, at, warning.end)
			var damage = 29.0 * attack_scale
			var hits := {}
			game._begin_damage_group(hits)
			if contact.distance_to(game.pos) < radius + 13.0 and game.line_clear(contact, game.pos):
				game.hurt(damage, contact)
			game.hurt_organs_along(at, warning.end, radius, damage * (1.25 if game.combat_overhaul else (.72 if tyrant else 1.0)), hits)
			game._end_damage_group()
			game.emit_fx("fracture_hit", at, warning.end, radius, Color("c79aff"), .40)
		"pool":
			if game.combat_overhaul and owner.has("mine_acid_dps"):
				game.lob_hostile(owner.pos, at, "enemy_pool", radius, owner.mine_acid_dps)
				game.enemy_shots[-1].mine_acid_dps = owner.mine_acid_dps
				return
			if owner.get("mine_boss",false) and owner.boss_kind == 2:
				game.zones.append({"pos":at,"radius":radius,"life":4.5,"total":4.5,
					"tick":.16,"hostile":true,"damage":12.0*attack_scale,"boss_hazard":"witch","slow":.82})
				game.emit_fx("ring",at,Vector2.ZERO,radius,Color("#b5db76"),.55)
				return
			if warning.has("grove_flank_to"):
				game.add_grove_spore_cloud(at, radius, 3.8, 14.0 * attack_scale)
				owner.grove_flank_to = warning.grove_flank_to
				owner.grove_flank_left = .91
				owner.windup = 0.0
				return
			if owner.get("room_skill", "") == "grove_spore":
				game.add_grove_spore_cloud(at, radius, 3.2, 6.5 * game.intensity_rules().damage)
				game.release_grove_spore_escort(owner, at)
				owner.windup = false
				begin_recovery(owner, .78)
				return
			game.lob_hostile(owner.pos, at, "enemy_pool", radius, 14.0*attack_scale)
		"egg":
			if owner.get("hatchery_queen", false):
				game.spawn_nest(at, false, owner)
				_hatchery_release(game, owner, "egg", Vector2.from_angle(owner.angle))
			else: game.lob_hostile(owner.pos, at, "enemy_egg", radius, 0.0)
		"sweep":
			var axis = at.direction_to(warning.end)
			game.hurt_area(at, radius, 24.0 * attack_scale, 0.0, axis, 12.0, 1.25 if game.combat_overhaul else .85)
			game.emit_fx("cleave_sweep", at, warning.end, radius, Color("ffad98"), .35)
		"silk", "rockfall":
			var silk = warning.kind == "silk"
			if owner.get("room_skill", "") == warning.kind:
				owner.windup = false
				begin_recovery(owner, .80)
				if silk:
					var damage: float = 5.0 * game.intensity_rules().damage if owner.get("route_elite", false) else 0.0
					game.zones.append({"pos": at, "radius": radius, "life": 2.75, "total": 2.75,
						"tick": 0.0, "hostile": true, "damage": damage, "slow": .68, "boss_hazard": "silk"})
				else:
					game.hurt_warned_area(warning.get("combat_key", -1), at, radius, 24.0 * attack_scale, 0.0, 13.0,
						1.25 if game.combat_overhaul else .68)
					game.emit_fx("mining", at, Vector2.ZERO, radius * .67, Color("e8bc88"), .52)
				return
			var duration = 4.2 if silk else 3.0
			game.zones.append({"pos": at, "radius": radius, "life": duration, "total": duration,
				"tick": 0.0, "hostile": true, "damage": (10.0 if silk else 15.0) * attack_scale, "boss_hazard": warning.kind})
			if warning.has("combat_key"):
				game.zones[-1].combat_key = warning.combat_key
				game.zones[-1].combat_source = warning.owner
		"burrow":
			var breach: Vector2 = game.clip_enemy_barrier(owner.pos, warning.end, game.enemy_footprint(owner))
			var strike: Vector2 = at.direction_to(breach)
			var near_wall: bool = not game.cave.clear_segment(breach, breach + strike * 12.0, 32.0)
			owner.pos = breach
			owner.burrowed = false
			if not breach.is_equal_approx(warning.end):
				begin_recovery(owner, OPEN_ARMOR_TIME)
				return
			game.hurt_area(breach, radius, 22.0 * attack_scale, 0.0, Vector2.ZERO, 0.0, 1.25 if game.combat_overhaul else .85)
			game.emit_fx("mining", breach, Vector2.ZERO, radius, Color("f2bd82"), .65)
			var toward = breach.direction_to(game.pos)
			if toward.is_zero_approx(): toward = Vector2.RIGHT
			for i in warning.count:
				var rock = game.hostile_shot(breach, toward.rotated((i - (warning.count - 1) * .5) * .24) * 235.0,
					10.0 * attack_scale)
				rock.visual = "enemy_rock"
			begin_recovery(owner, 2.65 if near_wall else OPEN_ARMOR_TIME)
			return
		"fan", "spiral", "salvo":
			var aim = at.angle_to_point(warning.end)
			var spiral = warning.kind == "spiral"
			var nursery_fan: bool = warning.kind == "fan" and owner.get("hatchery_queen", false)
			for axis in barrage_directions(warning.kind, aim, warning.count):
				var shot: Dictionary = game.hostile_shot(at, axis * (SPIRAL_SPEED if spiral else 195.0),
					14.0 * attack_scale, SPIRAL_CURVE if spiral else 0.0)
				if game.combat_overhaul: shot.organ_scale = 1.25
				if nursery_fan: shot.hatchery_seed = true
			if nursery_fan: _hatchery_release(game, owner, "fan", Vector2.from_angle(aim))
			if warning.get("hatchery_followup", false):
				var toward = at.direction_to(game.pos)
				var side = Vector2.from_angle(aim).orthogonal() if toward.is_zero_approx() else toward.orthogonal()
				_warn_queen_eggs(game, owner, game.pos, side, 1.55)
				return
	if owner.kind != "boss": return
	if owner.has("plates"):
		if last_warning:
			owner.windup = 0.0
			if owner.get("guarded_eggs", 0) > 0: return
			var duration = 3.0 if tyrant and owner.phase == 3 else OPEN_ARMOR_TIME
			if owner.get("grove_witch", false): duration = GROVE_OPEN_TIME
			begin_recovery(owner, duration)
	elif owner.windup <= .001:
		begin_recovery(owner, OPEN_ARMOR_TIME)
