extends RefCounted
## 第一关独有的出怪与数值。编辑器、预案和战斗读同一张表。
const Balance = preload("res://scripts/four_pillars/pillar_balance.gd")
const GROUP_LIMIT := 180
const RUSH_TIME := 7.0

var scheme := ""
var revision := -1
var values: Dictionary
# 首猎期间没有虫潮。开潮后只按开潮以来的时间计算波次、精英与生命成长。
var started_at := -1.0
var timed := false
var buildup := 0.0  # 主玩法与猎器生存局各有起步时间，四柱沿用原有开场和波次。
var quiet_until := 0.0
var wave := 0
var budget := 0.0
var formation := 0
var rush_in := 0.0
var rush_left := 0.0
var front := 0
var next_front := 0.0
var resting := 0.0
var wave_total := 0
var peak := 0
var hits := 0
var harm_by_kind := {}
var last_hit := ""
var scent := Vector2.ZERO
var still_for := 0.0
var tunnel: Dictionary = {}
var seed_rng := RandomNumberGenerator.new()

func _init(run_seed: int, config: Dictionary):
	seed_rng.seed = run_seed ^ 74221
	_set_profile(config)
	rush_in = values.waves[0].interval * 0.7

func _set_profile(config: Dictionary):
	scheme = config.name
	revision = int(config.revision)
	values = config.values
	_count_weights()

func _count_weights():
	wave_total = 0
	for n in values.waves[wave].pool.values():
		wave_total += int(n)

func reload(config: Dictionary, run):
	_set_profile(config)
	rush_in = minf(rush_in, float(values.waves[wave].interval))
	if values.global.density == 0 or values.foes.burrow.burst <= 0:
		tunnel.clear()
		still_for = 0.0
	if values.waves[wave].rush <= 0 or values.global.density == 0:
		rush_left = 0.0
	budget = 0.0
	for enemy in run.enemy_mgr.enemies:
		if enemy.hp > 0:
			apply_stats(enemy, true)

func apply_stats(e: Dictionary, live := false):
	var kind := str(e.kind)
	if not values.foes.has(kind):
		return
	var rule: Dictionary = values.foes[kind]
	var globals: Dictionary = values.global
	var ratio := float(e.hp) / maxf(0.01, float(e.max_hp)) if live else 1.0
	var factor := float(e.get("spawn_health", 1.0))
	if e.has("spawn_wave"):
		factor *= float(values.waves[int(e.spawn_wave)].get("health", 100)) * 0.01
	if e.has("seal_rank"):
		factor = 1.0 + int(e.seal_rank) * float(globals.growth) / 100.0
	e.max_hp = float(rule.hp) * factor * float(globals.health) * 0.01
	e.hp = e.max_hp * ratio
	e.defense = Balance.defense_points(kind, values)
	if rule.has("speed"):
		var multiplier := 1.0
		if e.has("spawn_wave"):
			multiplier = float(values.waves[int(e.spawn_wave)].speed) * 0.01
		e.speed = float(rule.speed) * float(globals.pace) * 0.01 * multiplier
	if rule.has("damage"):
		e.damage = float(rule.damage) * float(globals.harm) * 0.01
	if rule.has("radius"):
		e.radius = float(rule.radius)
		e.xp = int(rule.xp)

func record_hit(source: String, lost: float):
	last_hit = source
	hits += 1
	harm_by_kind[source] = float(harm_by_kind.get(source, 0)) + lost

func report(run, end: String):
	Balance.write_result({"name":scheme, "revision":revision, "end":end, "elapsed":age(run.elapsed) if timed else run.elapsed,
		"level":run.level, "kills":run.kills, "hits":hits, "damage":harm_by_kind,
		"last":last_hit, "seals":run.hunt.broken, "peak":peak, "casts":run.actives.casts,
		"mode":"survival" if timed else "pillars", "bosses":run.hunt.slain if timed else 0,
		"at":int(Time.get_unix_time_from_system())})

func wave_at(t: float) -> int:
	var times: Array = Balance.spec().times
	var index := times.size() - 1
	while index > 0 and times[index] > t:
		index -= 1
	return index

func roll(index: int) -> String:
	var pool: Dictionary = values.waves[index].pool
	var total := wave_total
	if index != wave:
		total = 0
		for n in pool.values():
			total += int(n)
	var pick := seed_rng.randi_range(0, total - 1)
	for key in pool:
		pick -= int(pool[key])
		if pick < 0:
			return key
	return "shard_larva"

func started() -> bool:
	return started_at >= 0.0

func age(now: float) -> float:
	return maxf(0.0, now - started_at) if started() else 0.0

func buildup_scale(now: float) -> float:
	if buildup<=0: return 1.0
	return minf(1.0,age(now)/buildup)**2

# 普通虫、巢卵和警报增援共享同一条增长曲线。密度为零时仍保持零只。
func buildup_limit(total: int, now: float) -> int:
	return mini(total,1+floori(total*buildup_scale(now)))

func open(mgr, cave, now := 0.0, center := Vector2.ZERO, initial := 10):
	if started():
		return
	started_at = now
	if values.global.density <= 0:
		return
	var count := roundi(minf(values.waves[0].cap, initial) * values.global.density * 0.01)
	for k in count:
		var offset := Vector2.from_angle(TAU * float(k) / count) * 370.0
		var kind := roll(0)
		if cave.wall_blocked(center + offset, values.foes[kind].radius):
			offset *= 0.73
			if cave.wall_blocked(center + offset, values.foes[kind].radius):
				continue
		mgr.spawn_enemy(kind, center + offset, 0.9, {"skill_cd":2.5})

func surge():
	if values.global.density > 0 and values.waves[wave].rush > 0:
		rush_left = RUSH_TIME
		front = 0
		next_front = 0.0
		rush_in = values.waves[wave].interval

static func pressure_rate_scale(pressure_val: float) -> float:
	if pressure_val > 68.0:
		return 0.68
	if pressure_val < 32.0:
		return 1.28
	return 1.0

func advance(mgr, run, dt: float, scale_hp: float):
	if not started():
		return
	var player: Vector2 = run.centipede.head
	var wave_time := age(run.elapsed)
	var index := wave_at(wave_time)
	if index != wave:
		wave = index
		_count_weights()
		rush_in = minf(rush_in, float(values.waves[wave].interval))
	var row: Dictionary = values.waves[wave]
	var density := float(values.global.density) * 0.01
	var count := 0
	# 把远处被洞壁隔断的虫群让给前方通道，保留关卡目标和精英的追击距离。
	for i in range(mgr.enemies.size() - 1, -1, -1):
		var foe: Dictionary = mgr.enemies[i]
		if foe.has("shrine") or foe.has("prey") or foe.tier == "boss":
			continue
		var limit := 2050.0 if foe.tier == "elite" else 1120.0
		if Vector2(foe.pos).distance_squared_to(player) > limit * limit:
			mgr.enemies.remove_at(i)
		elif foe.hp > 0:
			count += 1
	peak = maxi(peak, count)
	mgr.alarm_burst_timer = maxf(0.0, mgr.alarm_burst_timer - dt)
	if mgr.spawn_timer > 0.0 or run.elapsed<quiet_until:
		mgr.spawn_timer = maxf(0.0, mgr.spawn_timer - dt)
		return
	if density <= 0.0:
		return
	# 起步时从单只逐渐增加到正常队列。此间不推进伏击和夹击计时，也不累积欠下的虫量。
	if wave_time < buildup:
		var progress := buildup_scale(run.elapsed)
		var limit := mini(GROUP_LIMIT,roundi(row.cap*density))
		var cap := buildup_limit(limit,run.elapsed)
		var pace := float(row.rate)*density*pressure_rate_scale(mgr.pressure)*lerpf(0.04,1.0,progress)
		_refill(mgr,run,dt,scale_hp,cap-count,pace,1+floori(7*progress))
		return
	var before_ambush: int = mgr.enemies.size()
	_ambush(mgr, run, dt, scale_hp, density)
	count += mgr.enemies.size() - before_ambush
	# 生存局不会切换成中央决战。钳姬存活时仍要保留最后一分钟的夹击。
	var final_duel: bool = not timed and mgr.boss_spawned and run.hunt.engaged
	var guarding: bool = run.hunt.near_guard() or (timed and run.hunt.engaged)
	var breath := pressure_rate_scale(float(mgr.pressure)) if not final_duel else 1.0
	resting = maxf(0.0, resting - dt)
	rush_in -= dt * breath
	rush_left = maxf(0.0, rush_left - dt)
	if rush_in <= 0.0:
		rush_in = row.interval
		if not final_duel and resting <= 0.0:
			surge()
			if rush_left > 0.0:
				run.play_sfx("swarm")
	var extra := int(row.rush) if rush_left > 0.0 and not final_duel else 0
	if extra > 0 and breath < 1.0:
		extra = roundi(float(extra) * breath)
	var rate: float = float(row.rate) * breath
	if extra > 0:
		rate += extra / 2.0
	if mgr.alarm_burst_timer > 0.0 and not final_duel:
		extra += 18
		rate += 6.0
	var target := mini(GROUP_LIMIT, roundi((row.cap + extra) * density))
	if final_duel:
		# 中央战仍有少量杂兵，把红色危险区域留给首领招式。
		target = mini(target, roundi(22 * density))
		rate = minf(4.5, rate)
	elif guarding:
		target = roundi(target * 0.87)
		rate *= 0.82
	elif resting > 0.0:
		target = roundi(target * 0.42)
		rate *= 0.32
	# 浪头在 1.2 秒内列队涌入。每轮先投放夹击增援，余下时间按高峰速率补充。
	if rush_left > 0.0 and extra > 0 and front < 3:
		next_front -= dt
		if next_front <= 0:
			var quota := roundi(extra * density * (front + 1) / 3.0) - roundi(extra * density * front / 3.0)
			var troops := mini(maxi(0, target - count), quota)
			if troops > 0:
				var half := ceili(troops * 0.5)
				var before_front: int = mgr.enemies.size()
				_pack(mgr, run, half, scale_hp, true)
				if troops > half:
					_pack(mgr, run, troops - half, scale_hp, true)
				count += mgr.enemies.size() - before_front
			next_front = 0.56
			front += 1
	_refill(mgr,run,dt,scale_hp,target-count,rate*density)

func _refill(mgr, run, dt: float, scale_hp: float, room: int, rate: float, max_batch := 16):
	if room <= 0 or rate <= 0.0:
		budget = 0.0
		return
	budget = minf(16.0, budget + dt*rate)
	var batch := mini(max_batch,clampi(roundi(rate*0.32),2,8))
	if budget < mini(room,batch): return
	var request := mini(max_batch,mini(room,int(budget)))
	budget -= request
	_pack(mgr, run, request, scale_hp)

# 地下虫群循着停留处的气味破土。蓄力后锁定旧坐标，玩家可以主动把虫群引到空处。
func _ambush(mgr, run, dt: float, scale_hp: float, density: float):
	var rule: Dictionary = values.foes.burrow
	if rule.burst <= 0 or run.hunt.engaged or resting > 0:
		tunnel.clear()
		still_for = 0.0
		return
	var head: Vector2 = run.centipede.head
	if tunnel.is_empty():
		if head.distance_squared_to(scent) > 150.0 ** 2:
			scent = head
			still_for = 0.0
		still_for += dt
		if still_for >= rule.lurk:
			tunnel = {"pos":head, "start":run.elapsed, "delay":rule.warning, "radius":116.0}
			run.play_sfx("rock")
		return
	if run.elapsed < tunnel.start + tunnel.delay:
		return
	var center: Vector2 = tunnel.pos
	var radius := float(tunnel.radius)
	tunnel.clear()
	still_for = 0.0
	scent = head
	run.weapons.bursts.append({"pos":center, "life":0.35, "max_life":0.35, "radius":radius, "color":Color("#ff583d")})
	run.play_sfx("rock")
	if head.distance_to(center) <= radius:
		run.hit_player(float(rule.damage) * float(values.global.harm) * 0.01, center, "burrow")
		run.shake(0.34)
	var count := mini(maxi(0, GROUP_LIMIT - mgr.enemies.size()), roundi(rule.burst * density))
	for j in count:
		var at := center + Vector2.from_angle(TAU * j / count) * (66.0 + 26 * (j % 2))
		var kind := roll(wave)
		if run.cave == null or not run.cave.wall_blocked(at, values.foes[kind].radius):
			mgr.spawn_enemy(kind, at, scale_hp, {"frenzy_timer":1.8})

# 每组一条队列。夹击时交替前后，保证出生点距离足够，避免在一侧墙内不断生成。
func _pack(mgr, run, count: int, scale_hp: float, vanguard := false):
	var cent = run.centipede
	var head: Vector2 = cent.head
	var cave = run.cave
	var heading: Vector2 = cent.facing
	if heading.is_zero_approx():
		heading = Vector2.RIGHT
	var base := heading.angle()
	if rush_left > 0.0:
		base += PI * (formation % 2) + seed_rng.randf_range(-0.5, 0.5)
	else:
		base += [0.0, 1.53, -1.53, 3.1, 0.0][formation % 5] + seed_rng.randf_range(-0.62, 0.62)
	formation += 1
	var axis := Vector2.from_angle(base)
	var anchor := Vector2.INF
	for attempt in 14:
		axis = Vector2.from_angle(base + ((attempt + 1) >> 1) * (0.46 if attempt % 2 else -0.46))
		var pos := head + axis * (seed_rng.randf_range(382, 440) if vanguard else seed_rng.randf_range(442, 604))
		if cave == null or (cave.bounds.grow(-100).has_point(pos) and not cave.wall_blocked(pos, 30.0)):
			anchor = pos
			break
	if not anchor.is_finite():
		return
	for k in count:
		var kind := roll(wave)
		var radius := float(values.foes[kind].radius)
		var col := k % 7
		var at := anchor + axis.orthogonal() * (((col + 1) >> 1) * (39.0 if col % 2 else -39.0)) + axis * floorf(k / 7.0) * 45.0
		if cave != null and (cave.wall_blocked(at, radius) or not cave.bounds.grow(-80).has_point(at)):
			at = anchor + axis * k * 31.0
			if cave.wall_blocked(at, radius):
				at = mgr._find_spawn_point(head, cave, 424, 660)
				if not at.is_finite() or cave.wall_blocked(at, radius):
					continue
		mgr.spawn_enemy(kind, at, scale_hp, {"rush_until":run.elapsed + 2.4} if vanguard else {})
