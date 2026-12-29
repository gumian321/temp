extends "res://scripts/four_pillars/pillar_tide.gd"
## 复用工坊的十三组虫种、补充速度和密度。生存局把生态展开到半小时，每批新虫继续成长。
const ELITES := ["ram_colossus", "belljar_matron", "reliquary_warden"]
const DURATION := 1800.0
const ARMOR_START := 240.0
var schedule: Dictionary = Balance.spec().survival
var now := 0.0
var next_elite := 60.0
var next_pack := 135.0
var hunter := false
var arcade := false
var armored := 0
var impact_time := 0.0

func _init(run_seed: int, config: Dictionary):
	super(run_seed, config)
	timed = true
	hunter = values.has("gear")

func wave_at(t: float) -> int:
	return clampi(schedule.times.bsearch(t, false) - 1, 0, values.waves.size() - 1)

func age(sim_time: float) -> float:
	# 攻击与动画用慢动作时间，刷怪、首领预告和胜负只扣除暂停及首猎。
	if not started(): return 0.0
	var seconds := super.age(sim_time)+impact_time
	return DURATION if seconds >= DURATION-0.000001 else seconds

func apply_stats(e: Dictionary, live := false):
	if not values.foes.has(e.kind):
		return
	super.apply_stats(e, live)
	var hp_factor := 1.0
	var pace := 1.0
	var force := 1.0
	if e.has("pursuer"):
		# 钳姬与前八轮分开计价。工坊的生命、速度、伤害、防御对首领照常有效。
		var i := int(e.pursuer) - 1
		hp_factor = schedule.hunt_boss_hp[i] if hunter else schedule.boss_hp[i]
		pace = 1.12 + i * 0.052
		force = 1.0 + i * 0.075
		if arcade:
			# 给首领留下施放组合招式的时间。早期容许单器游走，后期考验跨节输出。
			hp_factor *= [3.15,3.8,4.45,5.3,6.1,7.0,8.6,9.6,11.2][i]
			pace *= 1.0+0.022*i
		e.skill_scale = force
	elif e.has("spawn_wave"):
		# 记录出生时刻，F5 热载时按原阶段重算，既不重复乘算也不把残血虫重新灌满。
		if not e.has("birth_seconds"):
			e.birth_seconds = now
		var minutes := float(e.birth_seconds) / 60.0
		var finale := smoothstep(27.0, 30.0, minutes)
		hp_factor = 1.0 + 0.07 * minutes + 0.010 * minutes * minutes + 4.0 * finale
		pace = 0.90 + 0.011 * minutes + 0.10 * finale
		force = 0.90 + 0.046 * minutes + 0.34 * finale
		var rise := smoothstep(3.0,15.0,minutes)
		if hunter:
			hp_factor *= 0.88 + rise * 0.44 + finale * 0.4
			force *= 1.0 + rise * 0.23
		else:
			hp_factor *= 1.0 + rise * (0.9 + 0.085 * minutes) + 0.7 * finale
		if arcade:
			var late:=smoothstep(12.0,28.0,minutes)
			hp_factor *= 1.0+3.3*rise+7.2*late+3.1*finale
			pace *= 1.0+0.09*rise+0.14*late
			force *= 1.0+0.19*late
		# 部分先锋长出额外铜甲。甲层只在出生时生成，重读难度不能修复。
		if not live and e.birth_seconds >= ARMOR_START and (e.tier == "elite" or e.uid % 20 < 2 + floori((minutes-4.0)/5.0)):
			e.carapace = 5 + floori(minutes/5.0) + (4 if e.tier=="elite" else 0)
			if arcade:
				e.carapace+=floori(maxf(0.0,minutes-6.0)*0.75)
			e.speed_boost = 1.16
			armored += 1
		pace *= float(e.get("speed_boost",1.0))
		if e.tier == "elite":
			hp_factor *= 1.0 + 0.022 * minutes
	e.hp *= hp_factor
	e.max_hp *= hp_factor
	e.speed *= pace
	e.damage *= force

func advance(mgr, run, dt: float, scale_hp: float):
	if not started():
		return
	now = age(run.elapsed)
	super.advance(mgr, run, dt, scale_hp)
	var head: Vector2 = run.centipede.head
	var allowed: bool = values.global.density > 0 and resting <= 0.0
	if now >= next_elite:
		# 每轮的第 1、2 分钟出现精英，避开首领登场。后半程形成互补的精英小队。
		var minute := int(now / 60.0)
		next_elite = (minute + (2 if minute % 3 == 2 else 1)) * 60.0
		if allowed:
			var number := 1 + int(minute >= 12) + int(minute >= 24)
			for j in number:
				if mgr.enemies.size() >= GROUP_LIMIT:
					break
				var p: Vector2 = mgr._find_spawn_point(head, run.cave, 450, 595)
				var kind: String = ELITES[(int(minute / 3.0) + minute % 3 - 1 + j) % 3]
				if p.is_finite() and not run.cave.wall_blocked(p, values.foes[kind].radius):
					mgr.spawn_enemy(kind, p, 1.0)
	if now >= next_pack:
		next_pack = now + (22.0 if now >= 1620.0 else (48.0 if now >= 900.0 else 90.0))
		if allowed and mgr.enemies.size() < GROUP_LIMIT - 15 and fmod(now, 180.0) > 14.0:
			if formation % 2 or now < 390.0:
				mgr._spawn_furnace_ring(head, run.cave, 1.0, run)
			else:
				mgr._spawn_inspection_ring(head, run.cave, 1.0, run)
