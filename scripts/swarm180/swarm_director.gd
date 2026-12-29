extends "res://scripts/reboot/reboot_enemies.gd"
## 仅按这 180 秒的时间表出怪。敌人、警告、掉落用同一时钟。没有挖掘、区域解锁或支线。
const Motion = preload("res://scripts/swarm180/swarm_motion.gd")
# 时间，场内常规敌人目标数量，每秒补充上限，速度倍率，普通虫池（重复表示权重）
const WAVES := [
	[0, 20, 3.1, 0.88, ["shard_larva","shard_larva","vial_hopper"]],
	[10, 39, 5.0, 0.95, ["shard_larva","vial_hopper","vial_hopper","nail_crawler"]],
	[22, 58, 7.2, 1.02, ["shard_larva","vial_hopper","nail_crawler","dew_slime","spore_colony"]],
	[38, 79, 9.7, 1.06, ["nail_crawler","nail_crawler","shard_larva","spore_colony","vial_hopper"]],
	[55, 104, 12.7, 1.09, ["furnace_mite","shard_larva","vial_hopper","dew_slime","spore_colony"]],
	[67, 46, 4.4, 1.02, ["shard_larva","vial_hopper","dew_slime"]],
	[79, 101, 11.8, 1.07, ["ember_shell","nail_crawler","vial_hopper","dew_slime","shears_stalker"]],
	[98, 117, 13.4, 1.13, ["vial_hopper","shard_larva","spore_colony","shears_stalker"]],
	[110, 60, 5.5, 1.08, ["dew_slime","furnace_mite","nail_crawler","shard_larva"]],
	[124, 136, 15.5, 1.12, ["ember_shell","spore_colony","nail_crawler","vial_hopper","shears_stalker"]],
	[142, 129, 12.6, 1.12, ["shears_stalker","dew_slime","vial_hopper","nail_crawler","ember_shell"]],
	[158, 161, 18.7, 1.22, ["furnace_mite","vial_hopper","shard_larva","shears_stalker","nail_crawler"]],
	[171, 192, 24.0, 1.26, ["ember_shell","vial_hopper","shears_stalker","nail_crawler","furnace_mite"]],
]
const EVENTS := [
	[11,"shoal"], [18,"flight"], [32,"rush"], [40,"shoal"], [48,"ring"], [60,"flight"],
	[64,"shoal"], [81,"ram"], [88,"shoal"], [96,"ring"], [105,"rush"], [119,"flight"],
	[126,"shoal"], [133,"ring"], [139,"shoal"], [145,"ironjaw"], [154,"shoal"],
	[160,"flight"], [167,"shoal"], [171,"ring"], [175,"shoal"],
]
# 基础生命，速度，伤害，半径，经验，残血吞食线。发亮的白蛹和青虫始终可吃。
const FOES := {
	"shard_larva":[13,99,0,14,1,1.0],
	"dew_slime":[17,115,0,15,1,1.0],
	"vial_hopper":[16,117,8,15,1,0.40],
	"nail_crawler":[35,96,11,19,2,0.45],
	"spore_colony":[28,118,11,17,2,0.40],
	"furnace_mite":[21,161,11,15,1,0.5],
	"lantern_moth":[14,231,8,14,1,0.5],
	"shears_stalker":[38,184,12,17,2,0.43],
	"ember_shell":[87,124,16,21,3,0.35],
	"ram_colossus":[1300,151,19,42,18,0.14],
	"boss_ironjaw":[3650,167,22,53,30,0.0],
}
const GRID := 96.0
const CAP := 198
const OFFSETS := [Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,0),Vector2i.ZERO,Vector2i(1,0),Vector2i(-1,1),Vector2i(0,1),Vector2i(1,1)]
var rng := RandomNumberGenerator.new()
var wave_idx := 0
var next_event := 0
var spawn_credit := 0.0
var grid := {}
var tick := 0
var major: Dictionary = {}
var spores: Array[Dictionary] = []
var next_spore := 32.0
const SPORE_RADIUS := 78.0
const SPORE_DELAY := 1.16

func open(seed_value: int):
	rng.seed = seed_value
	# Each of the eight keyboard directions leads to a starter brood.
	for i in 8:
		var a := TAU * i / 8.0
		var first := introduce("shard_larva", Vector2.from_angle(a)*(228.0+float(i%3)*14.0),0.0,0.0)
		first.xp = 1
		var second := introduce("vial_hopper" if i%2==0 else "shard_larva",Vector2.from_angle(a+0.062)*521.0,0.0,0.0)
		second.xp = 2

func introduce(kind: String, p: Vector2, t: float, emerge := 0.35) -> Dictionary:
	var data: Array = FOES[kind]
	var is_large := kind in ["ram_colossus","boss_ironjaw"]
	var e := spawn_boss_ironjaw(p,t) if kind == "boss_ironjaw" else spawn_enemy(kind,p)
	if is_large:
		major = e
	var scale := 1.0 if is_large else (1.0 + 0.0049 * t + 0.48 * smoothstep(80.0,170.0,t))
	e.max_hp = ceilf(data[0]*scale)
	e.hp = e.max_hp
	e.radius = float(data[3])
	e.speed = data[1] * rng.randf_range(0.92,1.08) * float(WAVES[wave_idx][3])
	e.damage = float(data[2])
	e.xp = data[4]
	e.edible = data[5] == 1.0
	e.eat_at = e.hp*data[5]
	e.wake = emerge
	e.push = Vector2.ZERO
	e.angle = p.angle()+PI
	e.sway = rng.randf_range(-0.2,0.2)
	e.acid_until = 0.0
	e.orb_until = 0.0
	e.state = "chase"
	e.skill_cd = 1.45 if is_large else rng.randf_range(0.8,2.5)
	e.line = Vector2.ZERO
	e.travel = 0.0
	e.wobble = rng.randf_range(0,TAU)
	return e

func _place(cent, dist: float, bias: float) -> Vector2:
	var p: Vector2 = cent.head
	for attempt in 9:
		var angle := rng.randf_range(0,TAU)
		if attempt < 4 and rng.randf() < bias:
			angle = cent.facing.angle() + rng.randf_range(-1.0,1.0)
		var at := p + Vector2.from_angle(angle)*dist
		if (at/(Motion.HALL-Vector2(14,14))).length_squared() < 1.0:
			return at
	return Motion.confine(p - p.normalized()*dist,24)

func _formation(run, kind: String):
	var cent = run.centipede
	var t: float = run.elapsed
	var head: Vector2 = cent.head
	if kind == "shoal":
		# Soft prey in compact schools let a long weapon fire straight through a crowd.
		var size := 14 if t<30 else (30 if t<80 else (48 if t<128 else 70))
		var direction: Vector2 = cent.facing.rotated(rng.randf_range(-0.7,0.7))
		var distance := 455.0
		if ((head+direction*(distance+150.0))/Motion.HALL).length_squared()>0.92:
			direction = head.direction_to(Vector2.ZERO).rotated(rng.randf_range(-0.7,0.7))
		var rows := ceili(sqrt(float(size)))
		for i in size:
			if enemies.size() >= CAP: break
			var depth := (i % rows)*34.0
			var side := (floorf(float(i)/rows)-(rows-1)*0.5)*35.0
			var p := head+direction*(distance+depth-absf(side)*0.55)+direction.orthogonal()*side
			p += Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1.0,12.0)
			p = Motion.confine(p,20)
			if p.distance_squared_to(head)<250*250: continue
			var e := introduce("shard_larva" if i%3==0 else "vial_hopper",p,t,0.39)
			e.speed *= 1.17
			e.hp = minf(e.hp,23.0)
			e.damage = 7.0
			e.angle = p.angle_to_point(head)
		return
	if kind in ["ram","ironjaw"]:
		var heavy := kind == "ironjaw"
		var e := introduce("boss_ironjaw" if heavy else "ram_colossus", _place(cent, 495, 0.7), t, 0.84)
		e.angle = Vector2(e.pos).angle_to_point(head)
		run.announce("钳姬现身  ·  躲开红线" if heavy else "铁砧兽  ·  侧移躲开冲撞", Color("#ff9975"), 2.5)
		run.play_sfx("shell")
		return
	if kind=="ring":
		# A real exit between two horns of the encirclement, biased towards open floor.
		var gap: float = cent.facing.angle() + rng.randf_range(-0.88,0.88)
		if head.length()>820.0:
			gap = head.angle_to_point(Vector2.ZERO)+rng.randf_range(-1.16,1.16)
		var count := 26 if t < 90 else 35
		run.announce("合围  ·  找到缺口", Color("#ff9c77"), 1.8)
		for i in count:
			if enemies.size() >= CAP: break
			var a := gap + 0.43 + (TAU-0.86) * float(i)/(count-1)
			var p := head + Vector2.from_angle(a)*rng.randf_range(362,398)
			p = Motion.confine(p,18)
			if p.distance_squared_to(head) < 240.0*240.0: continue
			var e := introduce("nail_crawler" if t < 120 or i%3 != 0 else "ember_shell",p,t,0.72)
			e.angle = p.angle_to_point(head)
			e.speed *= 1.21
		return
	# Long parallel lanes cross the player's path instead of tracking every dodge.
	var flight := kind == "flight"
	var source := _place(cent, 642, 0.48)
	var forward := source.direction_to(head)
	var side := forward.orthogonal()
	var count := 24 if t < 50 else 42
	run.announce("飞蛾过境" if flight else "疾镰横穿", Color("#ffcf86"), 1.5)
	for i in count:
		if enemies.size() >= CAP: break
		var column := i % 3
		var p := source + side * ((i / 3 - count / 6.0) * 57.0 + rng.randf_range(-21,21)) - forward * column * 52.0
		var e := introduce("lantern_moth" if flight else "furnace_mite", p, t, 0.40)
		e.angle = forward.angle()
		e.line = forward * rng.randf_range(235.0, 272.0)
		e.travel = 5.6

func _replenish(run,dt: float):
	var cent = run.centipede
	while wave_idx+1 < WAVES.size() and run.elapsed >= WAVES[wave_idx+1][0]:
		wave_idx += 1
	if next_event < EVENTS.size() and run.elapsed >= EVENTS[next_event][0]:
		_formation(run, EVENTS[next_event][1])
		next_event += 1
	var wave: Array = WAVES[wave_idx]
	spawn_credit = minf(3.0,spawn_credit + dt*wave[2])
	var kinds: Array = wave[4]
	while spawn_credit >= 1.0 and enemies.size() < wave[1]:
		spawn_credit -= 1.0
		var kind: String = kinds[rng.randi()%kinds.size()]
		var at := _place(cent,rng.randf_range(475.0,745.0),0.47)
		var e := introduce(kind,at,run.elapsed)
		e.angle = at.angle_to_point(cent.head)
		if run.elapsed<17.0 and e.edible: e.xp = 2

func _steer_heavy(e: Dictionary, run, dt: float) -> Vector2:
	var head: Vector2 = run.centipede.head
	var p: Vector2 = e.pos
	var boss_now: bool = e.tier == "boss"
	var rage: bool = boss_now and e.hp < e.max_hp*0.58
	if boss_now:
		e.phase = 2 if rage else 1
		e.pincer_spread = move_toward(e.pincer_spread,0.82 if e.state=="windup" else 0.28,dt*3)
	e.state_timer -= dt
	match e.state:
		"windup":
			if e.state_timer <= 0:
				e.state = "charge"
				e.state_timer = 0.59
				run.play_sfx("sweep")
			return Vector2.ZERO
		"charge":
			if e.state_timer <= 0 or (p / (Motion.HALL - Vector2(14,14))).length_squared() >= 1.0:
				e.state = "stun"
				e.state_timer = 0.98 if not rage else 0.64
				run.flash(p,128.0, Color("#ffaa6d"))
				run.kick(0.34)
				return Vector2.ZERO
			return e.charge_dir * 1110.0
		"stun":
			if e.state_timer <= 0.0:
				e.state = "chase"
				e.skill_cd = 1.05 if rage else 1.95
			return Vector2.ZERO
	e.skill_cd -= dt
	if e.skill_cd <= 0.0 and p.distance_squared_to(head) <= 840.0*840.0:
		e.state = "windup"
		e.state_timer = 0.76 if rage else 0.95
		e.charge_dir = p.direction_to(head + run.centipede.velocity*0.19)
		e.angle = Vector2(e.charge_dir).angle()
		return Vector2.ZERO
	return p.direction_to(head) * (e.speed + minf(243.0,p.distance_to(head)*0.22))

func closest(at: Vector2, radius: float, excluded := {}, favor_hazard := false) -> Dictionary:
	var score := INF
	var target := {}
	for e in enemies:
		if e.hp<=0 or e.wake>0 or excluded.has(e.uid):
			continue
		var d2: float = Vector2(e.pos).distance_squared_to(at)
		if d2 > (radius + e.radius) * (radius + e.radius):
			continue
		if favor_hazard and e.edible: d2 *= 5.0
		if e.tier != "fodder" and e.tier != "disruptor": d2 *= 0.48
		if d2 < score:
			score = d2
			target = e
	return target

func near(p: Vector2) -> Array:
	var key := Vector2i((p/GRID).floor())
	var nearby := []
	for offset in OFFSETS:
		var k: Vector2i = key + offset
		if grid.has(k):
			nearby.append_array(grid[k])
	return nearby

func _disperse(e: Dictionary, dt: float):
	var avoid := Vector2.ZERO
	for peer in near(e.pos):
		if peer.uid == e.uid or peer.hp<=0.0: continue
		var away: Vector2 = e.pos-peer.pos
		var d2 := away.length_squared()
		var radius: float = (e.radius + peer.radius) * 0.97
		if d2 > 0.01 and d2 < radius*radius:
			var d := sqrt(d2)
			avoid += away*((radius-d)/d)
	e.pos += avoid.limit_length(18.0)*minf(0.8,dt*19.0)

# 孢子先飞到固定落点，再爆开。离开红圈或用无敌帧都能躲避。
func _spore_shots(run, head: Vector2):
	for i in range(spores.size()-1,-1,-1):
		var shot := spores[i]
		if run.elapsed < shot.strike: continue
		spores.remove_at(i)
		run.flash(shot.pos, SPORE_RADIUS, Color("#ff6e64"))
		if head.distance_squared_to(shot.pos) < SPORE_RADIUS * SPORE_RADIUS:
			run.wound(15.0, Vector2(shot.origin).direction_to(head))
	if run.elapsed < next_spore: return
	for e in enemies:
		if e.kind != "spore_colony" or e.wake > 0: continue
		var dist := head.distance_squared_to(e.pos)
		if dist < 180*180 or dist > 608*608: continue
		spores.append({"origin":e.pos,"pos":head,"strike":run.elapsed+SPORE_DELAY})
		next_spore = run.elapsed + 4.35
		break

func update(dt: float,run):
	tick += 1
	var head: Vector2 = run.centipede.head
	for i in range(enemies.size()-1,-1,-1):
		var e := enemies[i]
		if e.hp <= 0.0 or (e.tier not in ["elite","boss"] and Vector2(e.pos).distance_squared_to(head)>1150.0*1150.0):
			enemies.remove_at(i)
	_replenish(run,dt)
	_spore_shots(run,head)
	grid.clear()
	for e in enemies:
		e.flash = maxf(0.0,e.flash-dt*7.0)
		e.slow_timer = maxf(0.0,e.slow_timer-dt)
		if e.wake > 0.0:
			e.wake = maxf(0.0,e.wake-dt)
			continue
		var heavy: bool = e.tier in ["elite","boss"]
		var goal: Vector2
		if heavy:
			goal = _steer_heavy(e,run,dt)
		elif e.travel>0.0:
			e.travel -= dt
			goal = e.line
		else:
			var p: Vector2 = e.pos
			var close := smoothstep(40.0,380.0,p.distance_to(head))
			var intercept: float = (0.65 if e.kind=="shears_stalker" else 0.23) * close
			var toward := p.direction_to(head + run.centipede.velocity*intercept)
			goal = toward.rotated(e.sway*close)*float(e.speed)
			if e.slow_timer>0: goal *= 0.55
		if not goal.is_zero_approx():
			e.angle = rotate_toward(e.angle,goal.angle(),dt*9.0)
		e.vel = goal + e.push
		e.pos += e.vel*dt
		e.push = Vector2(e.push).move_toward(Vector2.ZERO,dt*890.0)
		if e.travel<=0:
			e.pos = Motion.confine(e.pos, 16.0 if not heavy else 29.0)
		var cell := Vector2i((Vector2(e.pos)/GRID).floor())
		if not grid.has(cell): grid[cell] = []
		grid[cell].append(e)
	# Alternate the relaxation pass across subjects to keep large shoals inexpensive.
	for e in enemies:
		if e.wake <= 0 and (e.uid+tick)%3==0 and e.tier not in ["boss","elite"]:
			_disperse(e, dt*3.0)

