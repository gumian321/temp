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
const MAJOR_HEALTH = [3900.0, 12800.0, 26000.0, 70000.0]
const MAJOR_PHASES = [
	["硬壳冲锋", "连踏", "双重震地"],
	["织巢", "封路", "孵潮"],
	["浸蚀", "蚀幕", "瘴潮"],
	["蓄斩", "裂地", "崩核"],
]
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
		"damage":24.0*attack_scale,"attack_scale":attack_scale,"shell":shell,"kind":"boss","boss_kind":kind,
		"species":["beetle","queen","mantis","queen"][kind],"angle":0.0,"flash":0.0,"poison":0.0,"bleed":0.0,
		"conduct":0.0,"mark":0.0,"dot_clock":0.0,"knock":Vector2.ZERO,"attack_clock":1.65,"turn":0,"phase":1,
		"charge":0.0,"charge_dir":Vector2.RIGHT,"charge_hit":false,"recover":0.0,"windup":0.0,"dead":false,
	}

static func damage_multiplier(boss: Dictionary) -> float:
	if boss.has("plates"): return 1.35 if shell_open(boss) else 0.0
	if boss.get("emerging", 0.0) > 0.0: return .40
	if boss.get("burrowed", false): return .12
	if boss.recover > 0.0 and boss.charge <= 0.0: return 1.35
	return boss.shell

static func shell_open(boss: Dictionary) -> bool:
	return boss.recover > 0.0 and boss.charge <= 0.0 and not boss.get("plate_broken", false)

static func plate_floor(boss: Dictionary) -> float:
	return boss.max_hp * (float(int(boss.plates) - 1) / MAJOR_PLATES)

static func major_phase(boss: Dictionary) -> int:
	return clampi(1 + floori((MAJOR_PLATES - int(boss.plates)) / 2.0), 1, 3)

static func major_phase_name(boss: Dictionary) -> String:
	return MAJOR_PHASES[boss.boss_kind][major_phase(boss) - 1]

static func begin_recovery(boss: Dictionary, duration: float):
	if boss.has("plates"):
		boss.plate_broken = false
		duration = maxf(duration, MAJOR_OPEN_TIME)
	boss.recover = duration

static func charge_radius(actor: Dictionary) -> float:
	return float(actor.radius) + 13.0

static func advance_charge(game, actor: Dictionary, dt: float) -> bool:
	if actor.charge <= 0: return false
	var previous: Vector2 = actor.pos
	var speed: float = actor.get("charge_speed", CHARGE_SPEED)
	var finish = previous + Vector2(actor.charge_dir) * speed * minf(dt, actor.charge)
	actor.pos = game.clip_to_cave(previous, finish, game.enemy_footprint(actor))
	actor.charge -= dt
	if actor.pos.distance_squared_to(finish) > .01: actor.charge = 0.0
	var damage: float = actor.get("charge_damage", 30.0 * float(actor.get("attack_scale", 1.0)))
	if actor.has("charge_organs"):
		game.hurt_organs_along(previous, actor.pos, charge_radius(actor), damage, actor.charge_organs)
	if not actor.charge_hit:
		var contact = Geometry2D.get_closest_point_to_segment(game.pos, previous, actor.pos)
		if contact.distance_to(game.pos) < charge_radius(actor) and game.line_clear(contact, game.pos):
			game.hurt(damage)
			actor.charge_hit = true
	if actor.charge <= 0:
		var role: String = actor.get("ironjaw_role", "")
		var duration: float = actor.get("charge_recovery", 2.0)
		if role == "king" and actor.pos.distance_squared_to(finish) > .01: duration = 3.10
		begin_recovery(actor, duration)
	return true

static func step(game, boss:Dictionary, dt:float):
	boss.recover=maxf(0,boss.recover-dt)
	boss.windup = maxf(0, boss.windup - dt)
	var role: String = boss.get("ironjaw_role", "")
	var major = boss.has("plates")
	if major and major_phase(boss) > boss.phase:
		boss.phase = major_phase(boss)
		boss.turn = 0
		boss.speed += 11.0
		boss.attack_clock = minf(boss.attack_clock, .65)
		game.announce("%s · %s" % [TITLES[boss.boss_kind], major_phase_name(boss)], 2.5)
		game.emit_fx("burst", boss.pos, Vector2.ZERO, 124.0, PHASE_COLORS[boss.phase - 1], .7)
	elif not major and boss.hp<=boss.max_hp*.5 and boss.phase==1:
		boss.phase=2
		game.announce(boss.get("title", TITLES[boss.boss_kind])+" · 狂暴",2.5)
		game.emit_fx("burst",boss.pos,Vector2.ZERO,90,Color("ff6985"),.6)
	if advance_charge(game, boss, dt): return
	var toward:Vector2=game.pos-boss.pos
	boss.angle=toward.angle()
	if boss.windup > 0.0:
		if major: boss.angle = boss.get("attack_angle", boss.angle)
		return
	if boss.has("plates") and game.major_player_withdrawn():
		boss.recover = 0.0
		boss.blind_time = 0.0
		boss.attack_clock = .9
		if Vector2(boss.pos).distance_squared_to(game.arena_center) > 40.0 * 40.0:
			game.move_actor(boss, Vector2(boss.pos).direction_to(game.arena_center), 180.0, dt)
		return
	if (not role.is_empty() or boss.has("plates")) and boss.recover > 0.0:
		boss.angle = boss.get("attack_angle", boss.angle)
		return
	if not game.view_rect().grow(-65).has_point(boss.pos) or not game.line_clear(boss.pos,game.pos):
		if boss.has("plates"):
			boss.blind_time = float(boss.get("blind_time", 0.0)) + dt
			# A pillar can block the chase but cannot stall a round of the duel.
			if boss.blind_time >= 1.65 and toward.length_squared() < pow(game.arena_radius * 1.30, 2.0):
				boss.blind_time = 0.0
				boss.windup = 1.05
				boss.attack_clock = 1.25
				game.warn("ring", boss.pos, Vector2.ZERO, 258.0, boss.windup, boss.uid, 127.0)
				return
		if boss.recover<=0: game.move_actor(boss, toward.normalized(), 240, dt)
		boss.attack_clock=maxf(boss.attack_clock,.85)
		return
	if boss.has("blind_time"): boss.blind_time = 0.0
	if boss.recover<=0 and toward.length()>190:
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
	if major:
		boss.attack_angle = boss.angle
		_major_attack(game, boss, origin, target, direction)
		boss.turn += 1
		boss.attack_clock = [1.65, 1.20, .90][boss.phase - 1]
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

static func _major_warning(game, boss: Dictionary, kind: String, at: Vector2, end: Vector2,
		reach: float, delay: float, inner: float = 0.0, shots: int = 0):
	boss.windup = maxf(boss.windup, delay)
	game.warn(kind, at, end, reach, delay, boss.uid, inner, shots)

static func _fracture(game, boss: Dictionary, origin: Vector2, lateral: Vector2, axis: Vector2, delay: float):
	var start: Vector2 = game.clip_to_cave(origin, origin + lateral, 5.0)
	var end: Vector2 = game.clip_to_cave(start, start + axis * 460.0, 5.0)
	if start.distance_squared_to(end) < 72.0 * 72.0:
		_major_warning(game, boss, "slam", start, Vector2.ZERO, 94.0, delay)
	else:
		_major_warning(game, boss, "fracture", start, end, 44.0, delay)

static func _major_attack(game, boss: Dictionary, origin: Vector2, target: Vector2, axis: Vector2):
	if axis.is_zero_approx(): axis = Vector2.RIGHT
	var side = axis.orthogonal()
	var phase: int = boss.phase
	var alternate = int(boss.turn) % 2 == 1
	match int(boss.boss_kind):
		0:
			if phase == 1 or (phase == 2 and alternate):
				var aim: Vector2 = game.arena_center + (origin + axis * 460.0 - game.arena_center).limit_length(game.arena_radius - 146.0)
				var end: Vector2 = game.clip_to_cave(origin, aim, game.enemy_footprint(boss))
				if not alternate and origin.distance_squared_to(end) > 38.0 * 38.0:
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
			if phase == 1 and not alternate:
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
				for offset in [-144.0, 144.0]:
					var landing: Vector2 = game.clip_to_cave(target, target + side * offset, 16.0)
					_major_warning(game, boss, "egg", landing, Vector2.ZERO, 32.0, 1.32)
				_major_warning(game, boss, "slam", target, Vector2.ZERO, 83.0, 1.90 if alternate else 1.77)
		2:
			if phase == 1 and not alternate:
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
				_fracture(game, boss, origin, turn_side * 118.0, axis, .94)
				_fracture(game, boss, origin, -turn_side * 118.0, axis, 1.34)
				_fracture(game, boss, origin, Vector2.ZERO, axis, 1.96)
			else:
				_major_warning(game, boss, "ring", origin, Vector2.ZERO, 288.0, 1.03, 150.0)
				_major_warning(game, boss, "slam", origin, Vector2.ZERO, 126.0, 1.68)
				_fracture(game, boss, origin, side * (-88.0 if alternate else 88.0), axis, 2.22)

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
	match warning.kind:
		"charge":
			var start: Vector2 = owner.pos
			owner.charge_dir = start.direction_to(warning.end)
			owner.charge = start.distance_to(warning.end) / float(owner.get("charge_speed", CHARGE_SPEED))
			owner.charge_hit = false
			if game.body_takes_damage(): owner.charge_organs = {}
			owner.angle = owner.charge_dir.angle()
			if owner.get("ironjaw_role", "") == "king":
				owner.attack_angle = owner.angle
				var ahead = Vector2(warning.end) + Vector2(owner.charge_dir) * 10.0
				owner.charge_recovery = 3.1 if not game.cave.clear_segment(warning.end, ahead, game.enemy_footprint(owner)) else 1.75
			if owner.kind == "guard": owner.windup = false
			if owner.charge <= 0.0: begin_recovery(owner, owner.get("charge_recovery", OPEN_ARMOR_TIME))
			return
		"slam", "ring":
			game.hurt_area(at, radius, 26.0 * attack_scale, warning.inner)
			game.emit_fx("boss_shockwave",at,Vector2.ZERO,radius,Color("ff617f"),.40)
		"fracture":
			var contact = Geometry2D.get_closest_point_to_segment(game.pos, at, warning.end)
			var damage = 29.0 * attack_scale
			if contact.distance_to(game.pos) < radius + 13.0 and game.line_clear(contact, game.pos):
				game.hurt(damage)
			game.hurt_organs_along(at, warning.end, radius, damage, {})
			game.emit_fx("fracture_hit", at, warning.end, radius, Color("c79aff"), .40)
		"pool":
			game.lob_hostile(owner.pos, at, "enemy_pool", radius, 14.0*attack_scale)
		"egg":
			game.lob_hostile(owner.pos, at, "enemy_egg", radius, 0.0)
		"sweep":
			var axis = at.direction_to(warning.end)
			game.hurt_area(at, radius, 24.0 * attack_scale, 0.0, axis, 12.0)
			game.emit_fx("cleave_sweep", at, warning.end, radius, Color("ffad98"), .35)
		"silk", "rockfall":
			var silk = warning.kind == "silk"
			var duration = 4.2 if silk else 3.0
			game.zones.append({"pos": at, "radius": radius, "life": duration, "total": duration,
				"tick": 0.0, "hostile": true, "damage": (10.0 if silk else 15.0) * attack_scale, "boss_hazard": warning.kind})
		"burrow":
			var breach: Vector2 = warning.end
			var strike: Vector2 = at.direction_to(breach)
			var near_wall: bool = not game.cave.clear_segment(breach, breach + strike * 12.0, 32.0)
			owner.pos = breach
			owner.burrowed = false
			game.hurt_area(breach, radius, 22.0 * attack_scale, 0.0, Vector2.ZERO, 0.0)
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
			for axis in barrage_directions(warning.kind, aim, warning.count):
				game.hostile_shot(at, axis * (SPIRAL_SPEED if spiral else 195.0),
					14.0 * attack_scale, SPIRAL_CURVE if spiral else 0.0)
	if owner.kind != "boss": return
	if owner.has("plates"):
		if last_warning:
			owner.windup = 0.0
			var duration = 3.35 if owner.boss_kind == 3 and owner.phase == 3 else OPEN_ARMOR_TIME
			begin_recovery(owner, duration)
	elif owner.windup <= .001:
		begin_recovery(owner, OPEN_ARMOR_TIME)
