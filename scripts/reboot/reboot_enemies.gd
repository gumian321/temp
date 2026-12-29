extends RefCounted
## 第 1 关「淘汰铜窟」暗黑标本馆敌群导演：
## 标本造物与元素变种、五幕生态节奏及层主「铁颚裁断官 · 钳姬 09」。

const Tide = preload("res://scripts/four_pillars/pillar_tide.gd")
const MAX_ENEMIES := Tide.GROUP_LIMIT
const GROWTH_LIMIT := 600.0
const FURNACE_RADIUS := 122.0
const FURNACE_FUSE := 0.85
# 攻击与地面预警共用同一套位移、碰撞尺寸。改变蓄力时长不改变攻击距离。
const CONTACT_PAD := 18.0
const HOP_SPEED := 290.0
const HOP_TIME := 0.38
const HOP_HEIGHT := 28.0
const HOP_CLEARANCE := 14.0
const PIN_SPEED := 540.0
const PIN_TIME := 0.24
const PIN_REACH := 58.0
const LAMP_RANGE := 345.0
const LAMP_HALF := 0.28
const SNIP_STEP := 62.0
const SNIP_RADIUS := 72.0
const RAM_SPEED := 620.0
const RAM_TIME := 0.78
const RAM_BREACH := 88.0
const SHEAR_RADIUS := 155.0
const SHEAR_HALF := 0.78
const BLADE_START := 34.0
const BLADE_END := 440.0
const BLADE_RADIUS := 26.0
const BODY_PUSH_RADIUS := 26.0
const COIL_STRANGLE_RADIUS := 195.0
const PILLAR_REGEN_DELAY := 5.5
const ACT_STARTS := [0.0, 90.0, 210.0, 360.0, 480.0]
const ACT_NAMES := ["废槽残蛹", "试剂泄漏", "巡检拉网", "猎螯清场", "裁断前夜"]
const ELITE_TIMES := [55.0, 120.0, 190.0, 265.0, 340.0, 420.0, 505.0, 565.0]
const EVENT_TIMES := [150.0, 230.0, 300.0, 390.0, 455.0, 535.0]

const ARCHETYPES := {
	# === 一、废槽残次体（杂兵 · 3 种，各具差异化机制） ===
	"shard_larva": {
		"name": "碎瓷残蛹",
		"tier": "fodder",
		"sprite": "enemy_shard_larva",
		"hp": 20.0,
		"speed": 106.0,
		"radius": 15.0,
		"damage": 8.0,
		"xp": 6,
		"copper": 0,
		"color": Color("#e88a4a"),
	},
	"nail_crawler": {
		"name": "钉背铜卒",
		"tier": "fodder",
		"sprite": "enemy_nail_crawler",
		"hp": 46.0,
		"speed": 110.0,
		"radius": 18.0,
		"damage": 12.0,
		"xp": 9,
		"copper": 1,
		"front_armor": 0.52,
		"color": Color("#d9a35b"),
	},
	"vial_hopper": {
		"name": "漏瓶酸蚤",
		"tier": "fodder",
		"sprite": "enemy_vial_hopper",
		"hp": 28.0,
		"speed": 80.0,
		"radius": 15.0,
		"damage": 11.0,
		"xp": 8,
		"copper": 0,
		"color": Color("#66f07a"),
	},
	"ember_shell": {
		"name":"火甲虫", "tier":"fodder", "sprite":"enemy_furnace_mite",
		"hp":75.0, "speed":91.0, "radius":20.0, "damage":16.0,
		"xp":12, "copper":1, "front_armor":0.42, "color":Color("#ff7440"),
	},
	"dew_slime": {
		"name":"凝露黏虫", "tier":"fodder", "sprite":"enemy_shard_larva",
		"hp":58.0, "speed":85.0, "radius":18.0, "damage":10.0,
		"xp":10, "copper":1, "color":Color("#5bedff"),
	},
	"spore_colony": {
		"name":"菌群虫", "tier":"fodder", "sprite":"enemy_vial_hopper",
		"hp":48.0, "speed":97.0, "radius":18.0, "damage":11.0,
		"xp":10, "copper":1, "color":Color("#bbff68"),
	},
	# === 二、标本馆捕手（干扰者 · 4 种，直击百足肉身与地形） ===
	"pin_mantis": {
		"name": "钉板螳螂",
		"tier": "disruptor",
		"sprite": "enemy_pin_mantis",
		"hp": 68.0,
		"speed": 138.0,
		"radius": 19.0,
		"damage": 14.0,
		"xp": 18,
		"copper": 2,
		"color": Color("#ffd670"),
	},
	"lantern_moth": {
		"name": "提灯检视蛾",
		"tier": "disruptor",
		"sprite": "enemy_lantern_moth",
		"hp": 64.0,
		"speed": 100.0,
		"radius": 19.0,
		"damage": 16.0,
		"xp": 18,
		"copper": 2,
		"color": Color("#ff9b42"),
	},
	"furnace_mite": {
		"name": "焦炉爆囊",
		"tier": "disruptor",
		"sprite": "enemy_furnace_mite",
		"hp": 44.0,
		"speed": 142.0,
		"radius": 18.0,
		"damage": 22.0,
		"xp": 15,
		"copper": 2,
		"color": Color("#ff622e"),
	},
	"shears_stalker": {
		"name": "剪尾猎螯",
		"tier": "disruptor",
		"sprite": "enemy_shears_stalker",
		"hp": 62.0,
		"speed": 164.0,
		"radius": 17.0,
		"damage": 15.0,
		"xp": 17,
		"copper": 2,
		"color": Color("#f0c478"),
	},
	# === 三、展厅重器（标本精英 · 3 种，必掉进化宝箱） ===
	"ram_colossus": {
		"name": "撞壁铁砧兽",
		"tier": "elite",
		"sprite": "enemy_ram_colossus",
		"hp": 450.0,
		"speed": 106.0,
		"radius": 32.0,
		"damage": 26.0,
		"xp": 68,
		"copper": 16,
		"front_armor": 0.65,
		"color": Color("#e88c4f"),
	},
	"reliquary_warden": {
		"name": "圣匣供盾官",
		"tier": "elite",
		"sprite": "enemy_reliquary_warden",
		"hp": 310.0,
		"speed": 98.0,
		"radius": 26.0,
		"damage": 14.0,
		"xp": 58,
		"copper": 14,
		"color": Color("#c56bff"),
	},
	"belljar_matron": {
		"name": "钟罩育卵体",
		"tier": "elite",
		"sprite": "enemy_belljar_matron",
		"hp": 410.0,
		"speed": 54.0,
		"radius": 33.0,
		"damage": 16.0,
		"xp": 64,
		"copper": 15,
		"color": Color("#72f093"),
	},
}

# 旧存档/脚本别名兼容映射，确保任何外部旧调用都不会崩溃
const LEGACY_ALIASES := {
	"grub": "shard_larva",
	"beetle": "nail_crawler",
	"flea": "vial_hopper",
	"spore": "vial_hopper",
	"sniper_moth": "lantern_moth",
	"web_spinner": "pin_mantis",
	"volatile_grub": "furnace_mite",
	"tail_biter": "shears_stalker",
	"iron_guard": "reliquary_warden",
	"shield_linker": "reliquary_warden",
	"ironback": "ram_colossus",
	"brood_sac": "belljar_matron",
}

var enemies: Array[Dictionary] = []
var enemy_bullets: Array[Dictionary] = []
var warnings: Array[Dictionary] = []
var webs: Array[Dictionary] = []           # 圣匣展板减速结界（兼容原接口名）
var tethers: Array[Dictionary] = []        # 圣匣供盾连线 {from, to, warden_uid}
var specimen_pins: Array[Dictionary] = []  # 钉板螳螂锁尾钉 & 钳姬 09 展板巨钉
var acid_spills: Array[Dictionary] = []    # 漏瓶酸蚤打爆后留下的友方增益腐敌酸雾
var siphon_streams: Array[Dictionary] = [] # 钟罩育卵体吸晶流光
var sweep_beams: Array[Dictionary] = []    # 展板三钉结算后的短暂残光
var boss: Dictionary = {}

var next_uid := 1
var tide: Tide
var cells: Dictionary = {}
var body_positions := PackedVector2Array()
var body_radii := PackedFloat32Array()
var solving_crowd := false
const CELL_EDGE := 112.0
var spawn_timer := 0.45
var elite_index := 0
var event_index := 0
var alarm_burst_timer := 0.0
var boss_spawned := false
var boss_defeated := false
var pressure := 20.0
var current_act := 1

func clear():
	cells.clear()
	body_positions.clear()
	body_radii.clear()
	enemies.clear()
	enemy_bullets.clear()
	warnings.clear()
	webs.clear()
	tethers.clear()
	specimen_pins.clear()
	acid_spills.clear()
	siphon_streams.clear()
	sweep_beams.clear()
	boss = {}
	next_uid = 1
	spawn_timer = 0.5
	elite_index = 0
	event_index = 0
	alarm_burst_timer = 0.0
	boss_spawned = false
	boss_defeated = false
	pressure = 20.0
	current_act = 1

func _wave_time(run) -> float:
	return tide.age(run.elapsed) if tide != null else run.elapsed

func _health_scale(run) -> float:
	if tide != null and tide.timed:
		return 1.0 # 生存局只按战斗时间成长，拿到升级不会反过来强化敌人。
	return 1.0 + minf(_wave_time(run), GROWTH_LIMIT) / 240.0 + float(run.level - 1) * 0.055

func trigger_alarm_swarm(duration: float = 15.0, run = null, origin: Vector2 = Vector2.INF):
	if tide != null and (not tide.started() or tide.values.global.density <= 0):
		return
	alarm_burst_timer = maxf(alarm_burst_timer, duration)
	pressure = minf(100.0, pressure + 32.0)
	if run == null:
		return
	var center := origin if origin.is_finite() else Vector2(run.centipede.head)
	var scale_hp := _health_scale(run)
	var squad := ["lantern_moth", "lantern_moth", "shears_stalker", "shears_stalker", "furnace_mite", "furnace_mite", "shard_larva", "shard_larva", "shard_larva", "shard_larva"]
	if _wave_time(run) < ACT_STARTS[1]:
		squad = ["lantern_moth", "shard_larva", "shard_larva", "shard_larva", "shard_larva"]
		alarm_burst_timer = minf(alarm_burst_timer, 7.0)
	var reinforcements := squad.size()
	if tide != null:
		if run.elapsed<tide.quiet_until: return
		reinforcements = tide.buildup_limit(reinforcements,run.elapsed)
	for k in reinforcements:
		if enemies.size() >= MAX_ENEMIES:
			break
		var sp := _find_spawn_point(center, run.cave, 410.0, 560.0)
		if sp.is_finite():
			spawn_enemy(squad[k], sp, scale_hp)

func spawn_enemy(kind: String, pos: Vector2, scale_hp: float = 1.0, extra: Dictionary = {}) -> Dictionary:
	var resolved := str(LEGACY_ALIASES.get(kind, kind))
	var tpl: Dictionary = ARCHETYPES.get(resolved, ARCHETYPES["shard_larva"])
	var e := {
		"uid": next_uid,
		"kind": resolved,
		"name": str(tpl.name),
		"tier": str(tpl.tier),
		"sprite": str(tpl.sprite),
		"pos": pos,
		"vel": Vector2.ZERO,
		"angle": 0.0,
		"hp": float(tpl.hp) * scale_hp,
		"max_hp": float(tpl.hp) * scale_hp,
		"speed": float(tpl.speed),
		"radius": float(tpl.radius),
		"damage": float(tpl.damage),
		"xp": int(tpl.xp),
		"copper": int(tpl.copper),
		"color": tpl.color,
		"front_armor": float(tpl.get("front_armor", 0.0)),
		"flash": 0.0,
		"slow_timer": 0.0,
		"pinned_timer": 0.0,
		"armor_shred": 0.0,
		"poison_timer": 0.0,
		"poison_dps": 0.0,
		"frenzy_timer": 0.0,
		"vuln_mult": 1.0,
		"ward_hp": 0.0,
		"ward_source": -1,
		"skill_cd": randf_range(1.1, 2.5),
		"state": "chase",
		"state_timer": 0.0,
		"charge_dir": Vector2.RIGHT,
		"fuse": -1.0,
		"hop_z": 0.0,
		"hop_dir": Vector2.RIGHT,
		"cone_angle": randf() * TAU,
		"lock_meter": 0.0,
		"siphon_cd": 3.8,
		"stored_xp": 0,
		"stored_copper": 0,
		"coiled_until": -1.0,
		"wobble": randf() * TAU,
	}
	if tide != null and not extra.has("shrine"):
		e.spawn_wave = tide.wave
		e.spawn_health = scale_hp
		tide.apply_stats(e)
	elif tide == null:
		# 试招靶虫沿用物种防御，不读取战役的个人方案。
		e.defense = Tide.Balance.defense_points(resolved, Tide.Balance.spec().values)
	e.merge(extra, true)
	next_uid += 1
	enemies.append(e)
	return e

func spawn_boss_ironjaw(pos: Vector2, elapsed: float) -> Dictionary:
	if boss_spawned and not boss.is_empty():
		return boss
	boss_spawned = true
	# 十分钟的成型流派能连续打出多次超武，让二阶段有时间使出双剪。
	var scale := 1.0 + 4.2 * pow(clampf(elapsed / GROWTH_LIMIT, 0.0, 1.0), 2)
	var max_hp := 4600.0 * scale
	boss = {
		"uid": next_uid,
		"kind": "boss_ironjaw",
		"name": "铁颚裁断官 · 钳姬 09",
		"tier": "boss",
		"sprite": "boss_ironjaw_body",
		"pos": pos,
		"vel": Vector2.ZERO,
		"angle": PI,
		"hp": max_hp,
		"max_hp": max_hp,
		"speed": 152.0,
		"radius": 50.0,
		"damage": 28.0,
		"xp": 280,
		"copper": 140,
		"color": Color("#ff9d66"),
		"front_armor": 0.35,
		"flash": 0.0,
		"slow_timer": 0.0,
		"pinned_timer": 0.0,
		"armor_shred": 0.0,
		"poison_timer": 0.0,
		"poison_dps": 0.0,
		"frenzy_timer": 0.0,
		"vuln_mult": 1.0,
		"ward_hp": 0.0,
		"ward_source": -1,
		"phase": 1,
		"state": "stalk",
		"state_timer": 1.4,
		"charge_dir": Vector2.LEFT,
		"charge_chain": 0,
		"attack_cycle": 0,
		"pincer_spread": 0.28,
		"pincer_target": 0.28,
		"sweep_angle": 0.0,
		"pillar_regen_timer": PILLAR_REGEN_DELAY,
		"wobble": 0.0,
	}
	next_uid += 1
	if tide != null:
		tide.apply_stats(boss)
	else:
		boss.defense = Tide.Balance.defense_points(boss.kind, Tide.Balance.spec().values)
	enemies.append(boss)
	return boss

func _advance_spawns(dt: float, run):
	if tide != null and not tide.started():
		return
	var elapsed := _wave_time(run)
	var cent = run.centipede
	var scale_hp := _health_scale(run)

	if tide != null and tide.timed:
		tide.advance(self, run, dt, scale_hp)
		return

	# 0. 五幕生态节拍播报
	var act := _act_for_time(elapsed)
	if act > current_act and not boss_spawned and not boss_defeated:
		current_act = act
		match act:
			2:
				run.announce("生态变动 · 试剂泄漏：打爆漏瓶酸蚤破甲，借焦炉爆囊炸墙挖矿！", 4.4)
			3:
				run.announce("生态变动 · 巡检拉网：躲开提灯探照光锥，冲刺可扯断螳螂标本钉！", 4.6)
			4:
				run.announce("生态变动 · 猎螯清场：提防剪尾猎螯绕后，假蜕壳可触发反噬眩晕！", 4.6)
			5:
				run.announce("虫潮狂暴 · 双精英即将夹击，追踪剩余镇柱！", 4.8)

	# 常规虫潮与关卡门槛独立。钟表只推进生态和精英波，不召唤层主。
	if tide != null and not boss_defeated:
		tide.advance(self, run, dt, scale_hp)
	if tide != null and tide.values.global.density <= 0:
		# 调成纯首领战之后，错过的事件不积压到下次打开虫潮时一起生成。
		while elite_index < ELITE_TIMES.size() and elapsed >= ELITE_TIMES[elite_index]:
			elite_index += 1
		while event_index < EVENT_TIMES.size() and elapsed >= EVENT_TIMES[event_index]:
			event_index += 1
	elif tide != null and not boss_defeated:
		# 前四幕逐步引入三种精英，第五幕安排一次双精英夹击。
		if not boss_spawned and enemies.size() < MAX_ENEMIES and elite_index < ELITE_TIMES.size() and elapsed >= ELITE_TIMES[elite_index]:
			var dual := elite_index == 6
			elite_index += 1
			var ek := "reliquary_warden" if dual else _pick_elite_kind(elapsed, cent.head, run.cave)
			var sp := _find_spawn_point(cent.head, run.cave, 460.0, 620.0)
			if sp.is_finite():
				var el := spawn_enemy(ek, sp, scale_hp)
				var hint := ""
				match ek:
					"ram_colossus": hint = "（可引它撞碎密室门或撞壁露炉芯！）"
					"reliquary_warden": hint = "（优先击碎圣匣，连结护盾将集体碎裂眩晕！）"
					"belljar_matron": hint = "（它会抢吃地上的能量块，击破喷出 1.5 倍宝藏！）"
				run.announce("展厅重器出没 · %s%s" % [el.name, hint], 4.4)

			if dual:
				var flank := _find_spawn_point(cent.head, run.cave, 470.0, 620.0)
				if flank.is_finite() and enemies.size() < MAX_ENEMIES:
					spawn_enemy("ram_colossus", flank, scale_hp)
					run.announce("双展厅重器联袂来袭 · 圣匣供盾官 & 撞壁铁砧兽！", 4.6)

		if not boss_spawned and event_index < EVENT_TIMES.size() and elapsed >= EVENT_TIMES[event_index]:
			event_index += 1
			if event_index % 2 == 1:
				_spawn_furnace_ring(cent.head, run.cave, scale_hp, run)
			else:
				_spawn_inspection_ring(cent.head, run.cave, scale_hp, run)

func update(dt: float, run):
	_advance_spawns(dt, run)
	# 冷却和控制状态仍使用战斗时间，不能扣除首猎用时。
	var elapsed: float = run.elapsed
	var cent = run.centipede
	# 2. 更新筛选警报压力值
	var nearby_threat := 0.0
	for e in enemies:
		if Vector2(e.pos).distance_squared_to(cent.head) < 380.0 * 380.0:
			nearby_threat += 5.0 if e.tier == "elite" else (14.0 if e.tier == "boss" else (2.5 if e.tier == "disruptor" else 1.4))
	var target_pressure := clampf(nearby_threat * 1.4 + (30.0 if alarm_burst_timer > 0.0 else 0.0), 8.0, 100.0)
	pressure = lerpf(pressure, target_pressure, clampf(dt * 1.8, 0.0, 1.0))

	# 3. 刷新圣匣供盾连线 & 清空每帧动态渲染列表
	tethers.clear()
	siphon_streams.clear()
	_refresh_reliquary_tethers()

	# 高密度虫潮只与相邻网格计算排斥，避免逐对遍历全场。
	cells.clear()
	body_positions.resize(enemies.size())
	body_radii.resize(enemies.size())
	for slot in enemies.size():
		var enemy := enemies[slot]
		if enemy.hp <= 0.0 or enemy.get("away", false):
			continue
		var at: Vector2 = enemy.pos
		var key := Vector2i((at / CELL_EDGE).floor())
		enemy.crowd_slot = slot
		body_positions[slot] = at
		body_radii[slot] = enemy.radius
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(slot)

	# 4. 更新所有敌人行为与状态
	solving_crowd = true
	var i := enemies.size() - 1
	while i >= 0:
		var e: Dictionary = enemies[i]
		if float(e.hp) <= 0.0:
			enemies.remove_at(i)
			i -= 1
			continue
		if e.get("away", false):
			i -= 1
			continue
		e.flash = maxf(0.0, float(e.flash) - dt * 5.0)
		e.slow_timer = maxf(0.0, float(e.slow_timer) - dt)
		if e.slow_timer <= 0.0:
			e.slow_factor = 1.0
		e.pinned_timer = maxf(0.0, float(e.pinned_timer) - dt)
		e.armor_shred = maxf(0.0, float(e.armor_shred) - dt)
		if float(e.get("wasp_mark", 0.0)) > 0.0:
			e.wasp_mark = maxf(0.0, float(e.wasp_mark) - dt)
		e.frenzy_timer = maxf(0.0, float(e.frenzy_timer) - dt)
		e.wobble = float(e.wobble) + dt * (8.5 if float(e.frenzy_timer) > 0.0 else 6.0)
		if float(e.get("coiled_until", -1.0)) > 0.0 and elapsed >= float(e.get("coiled_until", -1.0)):
			e.coiled_until = -1.0
		if e.state != "stun":
			e.vuln_mult = 1.0

		if float(e.get("burn_s", 0.0)) > 0.0:
			var burning := minf(dt, float(e.burn_s))
			run.damage_enemy(e, e.burn_dps * burning, "burn_dot", 0.0, 1.0, false)
			e.burn_s -= burning
			if e.burn_s <= 0.0:
				e.burn_dps = 0.0
			if e.hp <= 0.0:
				enemies.remove_at(i)
				i -= 1
				continue
		if float(e.poison_timer) > 0.0:
			var tick := minf(dt, float(e.poison_timer))
			run.damage_enemy(e, float(e.poison_dps) * tick, "venom_dot", 0.0, 1.0, false)
			if float(e.hp) <= 0.0:
				enemies.remove_at(i)
				i -= 1
				continue
			e.poison_timer = maxf(0.0, float(e.poison_timer) - tick)
			if e.poison_timer <= 0.0:
				e.poison_dps = 0.0
		if float(e.get("plague_timer", 0.0)) > 0.0:
			e.plague_timer = maxf(0.0, float(e.plague_timer) - dt)
			if e.plague_timer <= 0.0:
				e.plague_steps = 0
				e.plague_radius = 0.0

		if float(e.get("suspended_until", 0.0)) > elapsed:
			i -= 1
			continue
		if e.has("shrine"):
			if e.tier == "guardian" and Vector2(e.pos).distance_squared_to(cent.head) <= (float(e.radius) + 15.0) ** 2:
				if run.has_method("contact"): run.contact(e,e.damage)
				else: run.hit_player(e.damage, e.pos, e.kind)
			i -= 1
			continue
		if e.has("prey"):
			run.step_prey(e, dt)
			body_positions[i] = e.pos
			i -= 1
			continue
		if e.kind == "boss_ironjaw":
			_step_boss_ironjaw(e, dt, run)
		else:
			_step_normal_enemy(e, dt, run)
			_push_fodder_off_segments(e, cent, run)
		# 逆序更新时，先前已移动的邻居也使用本帧位置。
		body_positions[i] = e.pos

		# 移动后再次检查存活，再结算接触伤害。
		if e.hp <= 0.0:
			enemies.remove_at(i)
		elif float(e.get("hop_z", 0.0)) < HOP_CLEARANCE:
			var hit_r := float(e.radius) + CONTACT_PAD
			if Vector2(e.pos).distance_squared_to(cent.head) <= hit_r * hit_r:
				var contact_damage := float(e.damage) * (0.5 if e.get("quenched", false) else 1.0)
				if run.has_method("contact"): run.contact(e,contact_damage)
				else: run.hit_player(contact_damage,e.pos,e.kind)
		i -= 1

	solving_crowd = false
	# 5. 更新百足盘绕绞杀、标本钉、酸液溅射、敌弹、减速展板、预警与旋转光刃
	_apply_coil_strangle(dt, run)
	_update_specimen_pins(dt, run)
	_update_acid_spills(dt, run)
	_update_enemy_bullets(dt, run)
	_update_warnings(dt, run)
	_update_webs(dt)
	_update_sweep_beams(dt, run)

# 连环自爆和击退可以在邻居的移动回合之前改变位置。
func sync_displacement(e: Dictionary):
	if solving_crowd and e.has("crowd_slot"):
		body_positions[e.crowd_slot] = e.pos

func _act_for_time(elapsed: float) -> int:
	for i in range(ACT_STARTS.size() - 1, 0, -1):
		if elapsed >= ACT_STARTS[i]:
			return i + 1
	return 1

func _pick_kind(elapsed: float) -> String:
	return tide.roll(tide.wave_at(elapsed)) if tide != null else "shard_larva"

func _pick_elite_kind(elapsed: float, player_pos: Vector2, cave) -> String:
	if elapsed < 95.0:
		return "ram_colossus"
	# 靠近未开密室门时提高撞壁铁砧兽出现率，方便玩家演「引牛撞门」
	if cave != null:
		for v in cave.vaults:
			if not v.opened and player_pos.distance_to(v.gate_pos) < 560.0 and randf() < 0.55:
				return "ram_colossus"
	var pool := ["ram_colossus", "reliquary_warden", "belljar_matron"]
	return pool[randi() % pool.size()]

func _find_spawn_point(around: Vector2, cave, min_d: float = 490.0, max_d: float = 700.0) -> Vector2:
	for _attempt in 14:
		var a := randf() * TAU
		var d := randf_range(min_d, max_d)
		var pt := around + Vector2.from_angle(a) * d
		if cave == null:
			return pt
		if not cave.bounds.grow(-130.0).has_point(pt):
			continue
		if not cave.wall_blocked(pt, 24.0):
			return pt
	return Vector2.INF

func _spawn_inspection_ring(center: Vector2, cave, scale_hp: float, run):
	var spawned := 0
	for k in 12:
		if enemies.size() >= MAX_ENEMIES:
			break
		var a := TAU * float(k) / 12.0
		var pt := center + Vector2.from_angle(a) * 435.0
		if cave != null and (not cave.bounds.grow(-130.0).has_point(pt) or cave.wall_blocked(pt, 22.0)):
			continue
		var kind := "lantern_moth" if k % 3 == 0 else "shard_larva"
		spawn_enemy(kind, pt, scale_hp)
		spawned += 1
	if spawned > 0:
		run.announce("突发事件 · 巡检探照围猎！先打爆提灯蛾可反晕全场！", 4.2)

func _spawn_furnace_ring(center: Vector2, cave, scale_hp: float, run):
	var spawned := 0
	for k in 10:
		if enemies.size() >= MAX_ENEMIES:
			break
		var a := TAU * float(k) / 10.0
		var pt := center + Vector2.from_angle(a) * 420.0
		if cave != null and (not cave.bounds.grow(-130.0).has_point(pt) or cave.wall_blocked(pt, 22.0)):
			continue
		var kind := "furnace_mite" if k % 2 == 0 else "vial_hopper"
		spawn_enemy(kind, pt, scale_hp)
		spawned += 1
	if spawned > 0:
		run.announce("突发事件 · 焦炉失控！引爆焦炉爆囊可炸矿清屏！", 4.2)

func _refresh_reliquary_tethers():
	for e in enemies:
		e.ward_hp = 0.0
		e.ward_source = -1
	for warden in enemies:
		if warden.kind != "reliquary_warden" or float(warden.hp) <= 0.0:
			continue
		# 只保留得分最低的三只，无需为整片虫群分配字典和排序。
		var nearest: Array[Dictionary] = []
		var scores: Array[float] = []
		var origin: Vector2 = warden.pos
		for ally in enemies:
			if ally.has("shrine") or ally.get("away", false) or ally.kind == "reliquary_warden" or float(ally.hp) <= 0.0:
				continue
			var d2 := Vector2(ally.pos).distance_squared_to(origin)
			if d2 > 360.0 * 360.0:
				continue
			var score := d2 * (0.25 if ally.tier == "elite" or ally.tier == "boss" else 1.0)
			if scores.size() == 3 and score >= scores[2]:
				continue
			var rank := scores.bsearch(score, false)
			scores.insert(rank, score)
			nearest.insert(rank, ally)
			if scores.size() > 3:
				scores.pop_back()
				nearest.pop_back()
		for ally in nearest:
			ally.ward_hp = 60.0
			ally.ward_source = int(warden.uid)
			tethers.append({"from": origin, "to": ally.pos, "warden_uid": int(warden.uid)})

func _find_nearby_decoy(pos: Vector2, run, max_range: float = 340.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d2 := max_range * max_range
	for d in run.weapons.decoys:
		var d2 := pos.distance_squared_to(Vector2(d.pos))
		if d2 < best_d2:
			best_d2 = d2
			best = d
	return best

func _chase_target_pos(e: Dictionary, run) -> Vector2:
	# 破壳后先挤过实际凿出的洞颈。冲进巢内的玩家会被就地追击。
	if e.has("brood_exit"):
		var gate: Vector2 = e.brood_exit
		var inward: Vector2 = gate.direction_to(e.brood_pos)
		if run.elapsed >= e.brood_until or (Vector2(e.pos) - gate).dot(inward) < 21.0:
			e.erase("brood_exit")
		elif (run.centipede.head - gate).dot(inward) < 0.0:
			return gate
	var decoy := _find_nearby_decoy(Vector2(e.pos), run, 340.0)
	if not decoy.is_empty():
		return Vector2(decoy.pos)
	if "kit" in run and 25 in run.kit.live and e.tier=="fodder" and not e.has("prey"):
		var light: Vector2=run.weapons.hunt_lure(e.pos)
		if light.is_finite(): return light
	var cent = run.centipede
	if e.kind == "shears_stalker":
		return Vector2(cent.tail_pos)
	if e.kind == "pin_mantis":
		var seg_count: int = cent.segment_positions.size()
		if seg_count >= 2:
			return Vector2(cent.segment_positions[seg_count / 2])
		return Vector2(cent.tail_pos)
	return Vector2(cent.head)

# 预警跟随施法者当前动作，击退、定身和转阶段均无需另跑一个计时器。
static func _windup(e: Dictionary, state: String, seconds: float, axis: Vector2):
	e.state = state
	e.state_timer = seconds
	e.windup_time = seconds
	e.charge_dir = axis
	e.overheated_segs = {}

static func boss_charge_time(b: Dictionary) -> float:
	return 0.84 if b.phase >= 2 else 0.76

static func boss_charge_speed(b: Dictionary) -> float:
	return 760.0 if b.phase >= 2 else 640.0

static func roll_speed(e: Dictionary) -> float:
	return 245.0 * (1.25 if float(e.frenzy_timer) > 0.0 else 1.0)

static func snip_point(e: Dictionary, cave) -> Vector2:
	var target := Vector2(e.pos) + Vector2(e.charge_dir) * SNIP_STEP
	return cave.move(e.pos, target, float(e.radius)) if cave != null else target

func _step_normal_enemy(e: Dictionary, dt: float, run):
	if float(e.pinned_timer) > 0.0:
		return
	var target := _chase_target_pos(e, run)
	var to_t := target - Vector2(e.pos)
	var dist := to_t.length()
	var dir := to_t / maxf(dist, 0.001)
	var spd := float(e.speed) * (float(e.get("slow_factor", 0.48)) if float(e.slow_timer) > 0.0 else 1.0) * (1.35 if float(e.frenzy_timer) > 0.0 else 1.0)
	if e.has("brood_exit"):
		spd *= 1.52
	e.hop_z = 0.0

	match e.kind:
		"shard_larva":
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if e.state == "roll_burst":
				e.state_timer = float(e.state_timer) - dt
				var roll_step := Vector2(e.charge_dir) * roll_speed(e) * dt
				e.pos = run.cave.move(e.pos, Vector2(e.pos) + roll_step, float(e.radius)) if run.cave != null else (Vector2(e.pos) + roll_step)
				e.angle = Vector2(e.charge_dir).angle()
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.skill_cd = 2.6
				return
			if float(e.skill_cd) <= 0.0 and dist < 135.0 and dist > 38.0:
				e.state = "roll_burst"
				e.state_timer = 0.36
				e.charge_dir = dir
				return

		"vial_hopper":
			if e.state == "hop_windup":
				e.state_timer = float(e.state_timer) - dt
				e.angle = dir.angle()
				if float(e.state_timer) <= 0.0:
					e.state = "hop"
					e.state_timer = HOP_TIME
					e.hop_dir = dir
				return
			if e.state == "hop":
				e.state_timer = float(e.state_timer) - dt
				var t_norm := clampf(1.0 - float(e.state_timer) / HOP_TIME, 0.0, 1.0)
				e.hop_z = sin(t_norm * PI) * HOP_HEIGHT
				var leap_step := Vector2(e.hop_dir) * HOP_SPEED * dt
				e.pos = run.cave.move(e.pos, Vector2(e.pos) + leap_step, float(e.radius)) if run.cave != null else (Vector2(e.pos) + leap_step)
				e.angle = Vector2(e.hop_dir).angle()
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.hop_z = 0.0
					e.skill_cd = 1.05
				return
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if float(e.skill_cd) <= 0.0 and dist < 340.0:
				_windup(e, "hop_windup", 0.24, dir)
				return

		"furnace_mite":
			if float(e.fuse) >= 0.0:
				e.fuse = float(e.fuse) - dt
				# 过载时仍缓慢逼近一点点，营造逼迫感
				var creep := dir * 48.0 * dt
				e.pos = run.cave.move(e.pos, Vector2(e.pos) + creep, float(e.radius)) if run.cave != null else (Vector2(e.pos) + creep)
				if float(e.fuse) <= 0.0:
					_detonate_furnace(e, run, true)
					e.hp = 0.0
				return
			if dist < 94.0 or float(e.hp) <= float(e.max_hp) * 0.25:
				_arm_furnace(e, FURNACE_FUSE)
				return

		"pin_mantis":
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if e.state == "pin_windup":
				e.state_timer = float(e.state_timer) - dt
				e.angle = Vector2(e.charge_dir).angle()
				if float(e.state_timer) <= 0.0:
					e.state = "pin_lunge"
					e.state_timer = PIN_TIME
				return
			if e.state == "pin_lunge":
				e.state_timer = float(e.state_timer) - dt
				var old_p: Vector2 = e.pos
				var step_v := Vector2(e.charge_dir) * PIN_SPEED * dt
				e.pos = run.cave.move(e.pos, Vector2(e.pos) + step_v, float(e.radius)) if run.cave != null else (Vector2(e.pos) + step_v)
				e.angle = Vector2(e.charge_dir).angle()
				_overheat_body_on_sweep(run, e, old_p, e.pos, float(e.radius) + 6.0)
				# 突刺命中主角任意体节附近 -> 钉下一根黄铜标本钉锁住拖尾！
				if _check_mantis_pin_hit(e, run):
					e.state = "chase"
					e.skill_cd = 5.4
					return
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.skill_cd = 3.8
				return
			if float(e.skill_cd) <= 0.0 and dist < 220.0 and dist > 55.0:
				_windup(e, "pin_windup", 0.68, dir)
				return

		"lantern_moth":
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			var to_head := Vector2(run.centipede.head) - Vector2(e.pos)
			var head_dist := to_head.length()
			var desired_a := to_head.angle()
			e.cone_angle = rotate_toward(float(e.cone_angle), desired_a, dt * 1.45)
			var in_cone := head_dist <= LAMP_RANGE and absf(wrapf(desired_a - float(e.cone_angle), -PI, PI)) <= LAMP_HALF
			if in_cone and run.cave != null and not run.cave.wall_hit(e.pos, run.centipede.head, 4.0).is_empty():
				in_cone = false
			if in_cone and float(e.skill_cd) <= 0.0:
				e.lock_meter = minf(1.0, float(e.lock_meter) + dt / 0.65)
				if float(e.lock_meter) >= 1.0:
					e.lock_meter = 0.0
					e.skill_cd = 3.4
					var fire_dir := Vector2.from_angle(float(e.cone_angle))
					enemy_bullets.append({
						"pos": e.pos,
						"vel": fire_dir * 540.0,
						"radius": 8.5,
						"damage": float(e.damage), "source": e.kind,
						"life": 1.8,
						"homing": 0.35,
						"color": Color("#ff473d"),
					})
					# 吹响检视狂热：周围 320px 敌人加速扑杀！
					run.weapons.bursts.append({"pos": e.pos, "radius": 180.0, "life": 0.28, "max_life": 0.28, "color": Color("#ff8a3d")})
					for ally in enemies:
						if ally.uid != e.uid and float(ally.hp) > 0.0 and Vector2(ally.pos).distance_squared_to(e.pos) <= 320.0 * 320.0:
							ally.frenzy_timer = maxf(float(ally.frenzy_timer), 3.2)
			else:
				e.lock_meter = maxf(0.0, float(e.lock_meter) - dt * 1.2)
			# 保持中远距游弋
			if head_dist < 220.0:
				dir = -to_head.normalized() * 0.75 + to_head.normalized().orthogonal() * 0.45
			elif head_dist < 330.0:
				dir = to_head.normalized().orthogonal() * (1.0 if int(e.uid) % 2 == 0 else -1.0) * 0.75

		"shears_stalker":
			if e.state == "stun":
				e.state_timer = float(e.state_timer) - dt
				e.vuln_mult = 1.8
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.vuln_mult = 1.0
					e.skill_cd = 2.6
				return
			if e.state == "snip_windup":
				e.state_timer = float(e.state_timer) - dt
				e.angle = Vector2(e.charge_dir).angle()
				if float(e.state_timer) <= 0.0:
					# 优先检查剪刀范围内有没有玩家的假蜕壳诱饵！
					var decoy := _find_nearby_decoy(Vector2(e.pos), run, 148.0)
					if not decoy.is_empty():
						decoy.life = 0.0
						e.state = "stun"
						e.state_timer = 1.6
						e.vuln_mult = 1.8
						e.armor_shred = 2.0
						run.weapons.bursts.append({"pos": e.pos, "radius": 78.0, "life": 0.25, "max_life": 0.25, "color": Color("#8ff4ff")})
						run.add_floater(Vector2(e.pos) + Vector2(0, -24), "诱壳反噬！", Color("#9ff4ff"))
						run.centipede.add_coil_charge(12.0)
						return
					# 否则向前猛剪一段
					e.pos = snip_point(e, run.cave)
					if Vector2(e.pos).distance_to(run.centipede.head) <= SNIP_RADIUS or Vector2(e.pos).distance_to(run.centipede.tail_pos) <= 68.0:
						run.hit_player(float(e.damage), e.pos, e.kind)
					run.weapons.bursts.append({"pos": Vector2(e.pos) + Vector2(e.charge_dir) * 26.0, "radius": 52.0, "life": 0.16, "max_life": 0.16, "color": Color("#ffd085")})
					e.state = "chase"
					e.skill_cd = 2.4
				return
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if float(e.skill_cd) <= 0.0 and dist < 110.0:
				_windup(e, "snip_windup", 0.50, dir)
				return

		"ram_colossus":
			if e.state == "windup":
				e.state_timer = float(e.state_timer) - dt
				e.angle = Vector2(e.charge_dir).angle()
				if float(e.state_timer) <= 0.0:
					e.state = "charge"
					e.state_timer = RAM_TIME
				return
			if e.state == "charge":
				e.state_timer = float(e.state_timer) - dt
				var old_ram_p: Vector2 = e.pos
				var step_v := Vector2(e.charge_dir) * RAM_SPEED * dt
				if run.cave != null:
					var next_p := Vector2(e.pos) + step_v
					var breached: Dictionary = run.cave.try_breach_vault_at(next_p, RAM_BREACH)
					if not breached.is_empty():
						e.state = "stun"
						e.state_timer = 2.0
						e.vuln_mult = 1.75
						run.on_vault_breached(breached)
						return
					var hit: Dictionary = run.cave.wall_hit(e.pos, next_p, float(e.radius))
					if not hit.is_empty():
						run.cave.carve_circle(Vector2(hit.position), 78.0, "blast", false)
						for g_i in 4:
							run.spawn_gem(Vector2(hit.position) + Vector2.from_angle(TAU * float(g_i) / 4.0) * 26.0, 10, g_i % 2 == 0)
						e.state = "stun"
						e.state_timer = 2.0
						e.vuln_mult = 1.75
						run.add_floater(Vector2(e.pos) + Vector2(0, -34), "撞壁露芯！", Color("#ffbe73"))
						run.shake(0.42)
						return
				e.pos = Vector2(e.pos) + step_v
				e.angle = Vector2(e.charge_dir).angle()
				_overheat_body_on_sweep(run, e, old_ram_p, e.pos, float(e.radius))
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.skill_cd = 3.2
				return
			if e.state == "stun":
				e.state_timer = float(e.state_timer) - dt
				e.vuln_mult = 1.75
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.vuln_mult = 1.0
					e.skill_cd = 2.8
				return
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if float(e.skill_cd) <= 0.0 and dist < 410.0:
				_windup(e, "windup", 0.78, dir)
				return

		"reliquary_warden":
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if float(e.skill_cd) <= 0.0 and dist < 370.0:
				e.skill_cd = 5.2
				webs.append({"pos": run.centipede.head, "radius": 92.0, "life": 5.0, "max_life": 5.0, "kind": "display_frame"})
			if dist < 210.0:
				dir = -dir * 0.65

		"belljar_matron":
			e.skill_cd = maxf(0.0, float(e.skill_cd) - dt)
			if float(e.skill_cd) <= 0.0 and enemies.size() < MAX_ENEMIES and (tide == null or tide.values.global.density > 0):
				e.skill_cd = 5.2
				for k in mini(2, MAX_ENEMIES - enemies.size()):
					var off := Vector2.from_angle(randf() * TAU) * 44.0
					spawn_enemy("shard_larva", Vector2(e.pos) + off, 1.0)
			# 周期吸取周围地上的能量块与铜币回血！
			if e.state == "siphon":
				e.state_timer = float(e.state_timer) - dt
				var gi: int = run.gems.size() - 1
				var pulled := 0
				while gi >= 0 and pulled < 6:
					var g: Dictionary = run.gems[gi]
					if float(g.heal) <= 0.0:
						var gv := Vector2(e.pos) - Vector2(g.pos)
						var gd := gv.length()
						if gd <= 275.0:
							pulled += 1
							siphon_streams.append({"from": Vector2(g.pos), "to": Vector2(e.pos)})
							if gd <= float(e.radius) + 12.0:
								e.stored_xp = int(e.stored_xp) + int(g.xp)
								e.stored_copper = int(e.stored_copper) + int(g.copper)
								e.hp = minf(float(e.max_hp), float(e.hp) + 14.0)
								run.gems.remove_at(gi)
							else:
								g.pos = Vector2(g.pos) + (gv / maxf(gd, 0.001)) * 220.0 * dt
					gi -= 1
				if float(e.state_timer) <= 0.0:
					e.state = "chase"
					e.siphon_cd = 4.6
			else:
				e.siphon_cd = maxf(0.0, float(e.siphon_cd) - dt)
				if float(e.siphon_cd) <= 0.0:
					e.state = "siphon"
					e.state_timer = 2.0

	# 普通软碰撞与地形滑动
	var push := Vector2.ZERO
	var at := Vector2(e.pos)
	var cell := Vector2i((at / CELL_EDGE).floor())
	var radius := float(e.radius)
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var key := Vector2i(x, y)
			if not cells.has(key):
				continue
			var bucket: PackedInt32Array = cells[key]
			for slot in bucket:
				var dvec := at - body_positions[slot]
				var min_sep := radius + body_radii[slot]
				var d2 := dvec.length_squared()
				if d2 > 0.01 and d2 < min_sep * min_sep:
					var separation := sqrt(d2)
					push += dvec / separation * (min_sep - separation) * 3.2
	var move := (dir * spd + push * (2.15 if e.has("brood_exit") else 1.0)) * dt
	if run.cave != null:
		e.pos = run.cave.move(e.pos, Vector2(e.pos) + move, float(e.radius))
	else:
		e.pos = Vector2(e.pos) + move
	if e.kind == "lantern_moth":
		e.angle = float(e.cone_angle)
	elif dir.length_squared() > 0.01:
		e.angle = dir.angle()

func _check_mantis_pin_hit(e: Dictionary, run) -> bool:
	var cent = run.centipede
	var hit_pt := Vector2.INF
	if Vector2(e.pos).distance_to(cent.head) <= PIN_REACH:
		hit_pt = cent.head
	else:
		for sp: Vector2 in cent.segment_positions:
			if Vector2(e.pos).distance_to(sp) <= PIN_REACH:
				hit_pt = sp
				break
	if not hit_pt.is_finite():
		return false
	# 最多同时保留 2 根锁尾钉
	var tether_pins := 0
	for p in specimen_pins:
		if str(p.kind) == "tether":
			tether_pins += 1
	if tether_pins < 2:
		specimen_pins.append({
			"uid": next_uid,
			"kind": "tether",
			"owner_uid": int(e.uid),
			"pos": hit_pt,
			"hp": 45.0,
			"max_hp": 45.0,
			"radius": 165.0,
			"life": 6.0,
			"max_life": 6.0,
		})
		next_uid += 1
		run.add_floater(hit_pt + Vector2(0, -24), "已钉锁！冲刺扯断！", Color("#ffe07a"), true)
		run.play_sfx("player_hit")
	return true

func break_tether_pins_on_dash(run) -> int:
	# 先拔完所有锁链钉，再结算冲击。范围伤害也会删钉，不能边遍历边引爆。
	var anchors := PackedVector2Array()
	for i in range(specimen_pins.size()-1,-1,-1):
		var p: Dictionary = specimen_pins[i]
		if str(p.kind) == "tether":
			anchors.append(p.pos)
			specimen_pins.remove_at(i)
	for pos in anchors:
		run.weapons.bursts.append({"pos": pos, "radius": 115.0, "life": 0.25, "max_life": 0.25, "color": Color("#ffe27a")})
		run.damage_enemies_in_radius(pos, 115.0, 42.0, "pin_snap", 180.0)
	var broken := anchors.size()
	if broken > 0:
		run.centipede.add_coil_charge(18.0 * float(broken))
		run.add_floater(run.centipede.head + Vector2(0, -32), "扯断标本钉！+盘绕", Color("#ffe88a"), true)
		run.shake(0.32)
	return broken

func damage_pins_in_radius(center: Vector2, radius: float, amount: float, run, respect_walls := false):
	var i := specimen_pins.size() - 1
	while i >= 0:
		var p: Dictionary = specimen_pins[i]
		if Vector2(p.pos).distance_to(center) <= radius + 22.0 \
				and (not respect_walls or run.cave == null or run.cave.wall_hit(center, p.pos, 1.5).is_empty()):
			p.hp = float(p.hp) - amount
			if float(p.hp) <= 0.0:
				run.weapons.bursts.append({"pos": p.pos, "radius": 82.0, "life": 0.22, "max_life": 0.22, "color": Color("#ffe27a")})
				run.centipede.add_coil_charge(14.0)
				run.add_floater(Vector2(p.pos) + Vector2(0, -20), "击碎标本钉！", Color("#ffe88a"))
				specimen_pins.remove_at(i)
		i -= 1

func apply_tether_constraint(pos: Vector2) -> Vector2:
	var out := pos
	for p in specimen_pins:
		if str(p.kind) != "tether":
			continue
		var anchor: Vector2 = p.pos
		var max_r := float(p.radius)
		var dv := out - anchor
		var d := dv.length()
		if d > max_r:
			out = anchor + (dv / d) * max_r
	return out

func has_active_boss_triad() -> bool:
	if not sweep_beams.is_empty():
		return true
	for p in specimen_pins:
		if str(p.get("kind", "")) == "boss_triad":
			return true
	return false

func respawn_arena_pillars(run, count: int = 2) -> int:
	if run == null or run.cave == null or not ("arena_pillars" in run.cave):
		return 0
	var broken_list: Array[Dictionary] = []
	for rock: Dictionary in run.cave.arena_pillars:
		if not bool(rock.get("intact", false)):
			broken_list.append(rock)
	if broken_list.is_empty():
		return 0
	var head: Vector2 = run.centipede.head
	broken_list.sort_custom(func(a: Dictionary, b_rock: Dictionary):
		return head.distance_squared_to(a.pos) > head.distance_squared_to(b_rock.pos))
	var restored := 0
	for k in mini(count, broken_list.size()):
		var pillar := broken_list[k]
		var p_pos: Vector2 = pillar.pos
		var p_rad: float = float(pillar.radius)
		var head_clear := p_rad + float(run.centipede.HEAD_RADIUS) + 12.0
		if head.distance_to(p_pos) < head_clear:
			var push_dir := p_pos.direction_to(head)
			if push_dir.is_zero_approx():
				push_dir = Vector2.UP
			run.centipede.head = p_pos + push_dir * head_clear
		if not boss.is_empty() and Vector2(boss.pos).distance_to(p_pos) < p_rad + float(boss.radius) + 12.0:
			var b_dir := p_pos.direction_to(boss.pos)
			if b_dir.is_zero_approx():
				b_dir = Vector2.DOWN
			boss.pos = p_pos + b_dir * (p_rad + float(boss.radius) + 12.0)
		run.cave.restore_pillar_rock(pillar)
		run.weapons.bursts.append({"pos": p_pos, "radius": p_rad + 46.0, "life": 0.34, "max_life": 0.34, "color": Color("#ffd48a")})
		run.add_floater(p_pos + Vector2(0, -40), "铜岩柱坠落！", Color("#ffd48a"), true)
		restored += 1
	if restored > 0:
		run.shake(0.52)
		run.play_sfx("rock")
		run.announce("裁断场震塌 · %d 根铜岩柱重新砸落！引钳姬撞柱破防！" % restored, 3.2)
	return restored

func _push_fodder_off_segments(e: Dictionary, cent, run):
	if e.tier in ["elite", "boss"] or e.has("shrine") or e.get("fixed", false):
		return
	if float(e.get("hop_z", 0.0)) >= 10.0 or float(e.get("suspended_until", 0.0)) > run.elapsed:
		return
	if cent.segment_positions.is_empty():
		return
	var e_pos: Vector2 = e.pos
	var e_rad := float(e.radius)
	# 虫头碰撞由接触伤害单独结算
	if e_pos.distance_squared_to(cent.head) <= pow(float(cent.HEAD_RADIUS) + e_rad + 2.0, 2.0):
		return
	var min_sep := BODY_PUSH_RADIUS + e_rad
	var min_sep2 := min_sep * min_sep
	for idx in cent.segment_positions.size():
		var sp: Vector2 = cent.segment_positions[idx]
		var delta := e_pos - sp
		var d2 := delta.length_squared()
		if d2 >= min_sep2:
			continue
		var seg_ang: float = cent.segment_angles[idx] if idx < cent.segment_angles.size() else cent.facing.angle()
		var lateral := Vector2.from_angle(seg_ang).orthogonal()
		var out_dir: Vector2
		if d2 > 0.001:
			out_dir = delta / sqrt(d2)
			var side_sign := 1.0 if out_dir.dot(lateral) >= 0.0 else -1.0
			out_dir = (out_dir * 0.65 + lateral * side_sign * 0.35).normalized()
		else:
			out_dir = lateral * (1.0 if int(e.uid) % 2 == 0 else -1.0)
		var target := sp + out_dir * (min_sep + 2.0)
		# 避免把杂兵推向虫头正脸引发误伤
		var head_safe := float(cent.HEAD_RADIUS) + e_rad + 6.0
		if target.distance_squared_to(cent.head) < head_safe * head_safe:
			var side_sign := 1.0 if (target - cent.head).dot(lateral) >= 0.0 else -1.0
			target = sp + lateral * side_sign * (min_sep + 4.0)
		e_pos = run.cave.move(e_pos, target, e_rad) if run.cave != null else target
		e.pos = e_pos

func _overheat_body_on_sweep(run, attacker: Dictionary, a: Vector2, b: Vector2, radius: float):
	var cent = run.centipede
	if not cent.has_method("overheat_segments_along"):
		return
	if not attacker.has("overheated_segs"):
		attacker.overheated_segs = {}
	var hit_set: Dictionary = attacker.overheated_segs
	var added: int = cent.overheat_segments_along(a, b, radius, hit_set, 2, 2.2)
	if added > 0:
		run.add_floater(cent.head + Vector2(0, -36), "体节过热 ×%d" % hit_set.size(), Color("#ff9c66"), true)

func _apply_coil_strangle(dt: float, run):
	var cent = run.centipede
	var initial_pulse: bool = cent.has_method("consume_coil_pulse") and cent.consume_coil_pulse()
	if not cent.is_coiling() and not initial_pulse:
		return
	var tick_pulse := initial_pulse
	if cent.is_coiling():
		cent.coil_strangle_timer = float(cent.coil_strangle_timer) + dt
		if cent.coil_strangle_timer >= 0.44:
			cent.coil_strangle_timer -= 0.44
			tick_pulse = true
	var center: Vector2 = cent.coil_enclosure_center() if cent.has_method("coil_enclosure_center") else cent.coil_center
	var base_dmg := (38.0 if initial_pulse else 24.0) * float(cent.stats.get("damage", 1.0)) * (1.0 + 0.06 * float(cent.segments.size()))
	var squeezed := 0
	for idx in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[idx]
		if float(e.hp) <= 0.0 or e.get("away", false) or e.has("shrine") or run.elapsed < float(e.get("ready_at", -1.0)):
			continue
		var reach := COIL_STRANGLE_RADIUS + float(e.radius)
		var in_ring := Vector2(e.pos).distance_squared_to(center) <= reach * reach
		if not in_ring:
			for sp: Vector2 in cent.segment_positions:
				if Vector2(e.pos).distance_squared_to(sp) <= pow(74.0 + float(e.radius), 2.0):
					in_ring = true
					break
		if not in_ring:
			continue
		e.armor_shred = maxf(float(e.get("armor_shred", 0.0)), 4.0)
		if e.tier != "boss":
			e.coiled_until = float(run.elapsed) + 4.8
			if not e.get("fixed", false) and dt > 0.0:
				var to_c := center - Vector2(e.pos)
				var d := to_c.length()
				if d > 26.0:
					var pull_step := (to_c / d) * minf(d - 24.0, (185.0 if initial_pulse else 125.0) * dt)
					e.pos = run.cave.move(e.pos, Vector2(e.pos) + pull_step, float(e.radius)) if run.cave != null else (Vector2(e.pos) + pull_step)
		if tick_pulse:
			squeezed += 1
			run.damage_enemy(e, base_dmg, "coil", 0.0, 1.8)
	if initial_pulse or (tick_pulse and squeezed > 0):
		run.weapons.bursts.append({"pos": center, "radius": COIL_STRANGLE_RADIUS * 0.88, "life": 0.28, "max_life": 0.28, "color": Color("#8ff4ff")})
		if initial_pulse and squeezed > 0:
			run.add_floater(center + Vector2(0, -32), "百足绞杀！破甲 ×%d" % squeezed, Color("#9ef7ff"), true)

# ==================== 层主 Boss · 铁颚裁断官 · 钳姬 09 ====================
func _step_boss_ironjaw(b: Dictionary, dt: float, run):
	var cent = run.centipede
	var hp_ratio := float(b.hp) / maxf(1.0, float(b.max_hp))
	var p2 := int(b.phase) >= 2

	# 平滑驱动左右独立巨螯张合角度
	b.pincer_spread = lerpf(float(b.pincer_spread), float(b.pincer_target), clampf(dt * 11.0, 0.0, 1.0))

	# 二阶段若场上可撞铜岩柱全部碎尽，定期震落再生 2 根岩柱保留撞柱破防博弈
	if p2 and dt > 0.0 and run.cave != null and "arena_pillars" in run.cave and not run.cave.arena_pillars.is_empty():
		var any_intact := false
		for rock: Dictionary in run.cave.arena_pillars:
			if bool(rock.get("intact", false)):
				any_intact = true
				break
		if any_intact:
			b.pillar_regen_timer = PILLAR_REGEN_DELAY
		else:
			b.pillar_regen_timer = float(b.get("pillar_regen_timer", PILLAR_REGEN_DELAY)) - dt
			if float(b.pillar_regen_timer) <= 0.0:
				respawn_arena_pillars(run, 2)
				b.pillar_regen_timer = 7.5

	if int(b.phase) == 1 and hp_ratio <= 0.50:
		b.phase = 2
		b.state = "phase_shift"
		b.state_timer = 1.25
		b.pincer_target = 0.92
		run.on_boss_phase2()
		# 二阶段召唤 2 只钉板螳螂左右封锁走位
		for side_sign in [-1.0, 1.0]:
			if enemies.size() >= MAX_ENEMIES or (tide != null and tide.values.global.density <= 0):
				break
			var sp := Vector2(b.pos) + Vector2(side_sign * 150.0, side_sign * 90.0)
			if run.cave == null or not run.cave.wall_blocked(sp, 22.0):
				spawn_enemy("pin_mantis", sp, 1.4)
		return

	var to_p := Vector2(cent.head) - Vector2(b.pos)
	var dist := to_p.length()
	var dir := to_p / maxf(dist, 0.001)

	match b.state:
		"phase_shift":
			b.state_timer = float(b.state_timer) - dt
			b.pincer_target = 0.92
			if float(b.state_timer) <= 0.0:
				b.state = "stalk"
				b.state_timer = 0.75
			return

		"stun":
			b.state_timer = float(b.state_timer) - dt
			b.vuln_mult = 1.65
			b.pincer_target = 0.62
			if float(b.state_timer) <= 0.0:
				b.state = "stalk"
				b.vuln_mult = 1.0
				b.state_timer = 0.85 if p2 else 1.15
			return

		"charge_windup":
			b.state_timer = float(b.state_timer) - dt
			b.angle = Vector2(b.charge_dir).angle()
			b.pincer_target = -0.18 # 双螯猛然合拢成攻城尖锥！
			if float(b.state_timer) <= 0.0:
				b.state = "charge"
				b.state_timer = boss_charge_time(b)
				run.play_sfx("boss_dash")
			return

		"charge":
			b.state_timer = float(b.state_timer) - dt
			b.pincer_target = -0.20
			var spd := boss_charge_speed(b)
			var step_v := Vector2(b.charge_dir) * spd * dt
			var next_p := Vector2(b.pos) + step_v
			if run.cave != null:
				var pillar: Dictionary = run.cave.try_smash_pillar_at(next_p, float(b.radius) + CONTACT_PAD)
				if not pillar.is_empty():
					run.on_boss_pillar_smashed(pillar.pos)
					b.state = "stun"
					b.state_timer = 2.2
					b.vuln_mult = 1.65
					b.charge_chain = 0
					return
				var hit: Dictionary = run.cave.wall_hit(b.pos, next_p, float(b.radius))
				if not hit.is_empty():
					run.cave.carve_circle(Vector2(hit.position), 88.0, "blast", false)
					run.shake(0.6)
					b.state = "stun"
					b.state_timer = 1.65 if not p2 else 1.30
					b.vuln_mult = 1.45
					b.charge_chain = 0
					var bolts := 10 if p2 else 6
					for k in bolts:
						var a := TAU * float(k) / float(bolts)
						enemy_bullets.append({
							"pos": b.pos,
							"vel": Vector2.from_angle(a) * 300.0,
							"radius": 9.0,
							"damage": float(b.damage) * 18.0 / 28.0, "source":b.kind,
							"life": 2.3,
							"color": Color("#ff385c"),
						})
					return
			b.pos = next_p
			_overheat_body_on_sweep(run, b, next_p - step_v, next_p, float(b.radius))
			if float(b.state_timer) <= 0.0:
				# 二阶段未撞柱/墙时触发回马二连折返剪冲！
				if p2 and int(b.charge_chain) == 0:
					b.charge_chain = 1
					_windup(b, "charge_windup", 0.48, Vector2(b.pos).direction_to(cent.head))
				else:
					b.charge_chain = 0
					b.state = "stalk"
					b.state_timer = 0.95 if p2 else 1.35
			return

		"shear_windup":
			b.state_timer = float(b.state_timer) - dt
			b.angle = Vector2(b.charge_dir).angle()
			b.pincer_target = 0.98 # 双螯极大张开！
			if float(b.state_timer) <= 0.0:
				b.pincer_spread = -0.14
				b.pincer_target = 0.28
				# 双螯交叉月牙剪波
				var base_a := Vector2(b.charge_dir).angle()
				var count := 7 if p2 else 5
				for k in count:
					var offset := lerpf(-0.62, 0.62, float(k) / float(maxi(1, count - 1)))
					var a := base_a + offset
					enemy_bullets.append({
						"pos": Vector2(b.pos) + Vector2.from_angle(a) * 44.0,
						"vel": Vector2.from_angle(a) * (360.0 if k % 2 == 0 else 270.0),
						"radius": 11.5,
						"damage": float(b.damage) * 20.0 / 28.0, "source":b.kind,
						"life": 2.1,
						"color": Color("#ff4c6e"),
					})
				if dist <= SHEAR_RADIUS and absf(wrapf(dir.angle() - base_a, -PI, PI)) <= SHEAR_HALF:
					run.hit_player(float(b.damage) * 26.0 / 28.0, b.pos, b.kind)
				if cent.has_method("overheat_segment"):
					var shear_hits := 0
					for s_idx in cent.segment_positions.size():
						if shear_hits >= 2:
							break
						var s_vec: Vector2 = cent.segment_positions[s_idx] - Vector2(b.pos)
						var s_dist := s_vec.length()
						if s_dist <= SHEAR_RADIUS + BODY_PUSH_RADIUS and (s_dist < 1.0 or absf(wrapf(s_vec.angle() - base_a, -PI, PI)) <= SHEAR_HALF):
							cent.overheat_segment(s_idx, 2.2)
							shear_hits += 1
				run.weapons.bursts.append({"pos": Vector2(b.pos) + Vector2.from_angle(base_a) * 56.0, "radius": 135.0, "life": 0.24, "max_life": 0.24, "color": Color("#ff5e78")})
				run.shake(0.5)
				run.play_sfx("cleave")
				b.state = "stalk"
				b.state_timer = 1.0 if p2 else 1.35
			return

		"pin_cast":
			b.state_timer = float(b.state_timer) - dt
			b.pincer_target = 0.55
			if float(b.state_timer) <= 0.0:
				# 拍下 3 根标本展板巨钉形成三角裁断阵！
				var triad_id := next_uid
				next_uid += 1
				var anchor := Vector2(cent.head) + Vector2(cent.facing).normalized() * 75.0
				for k in 3:
					var a := dir.angle() + TAU * float(k) / 3.0
					var pt := anchor + Vector2.from_angle(a) * 165.0
					if run.cave != null:
						pt = run.cave.move(anchor, pt, 24.0)
					specimen_pins.append({
						"uid": next_uid,
						"kind": "boss_triad",
						"triad_id": triad_id,
						"pos": pt,
						"hp": 65.0,
						"max_hp": 65.0,
						"radius": 24.0,
						"life": 2.4,
						"max_life": 2.4,
					})
					next_uid += 1
				run.shake(0.35)
				run.play_sfx("cleave")
				b.state = "stalk"
				b.state_timer = 1.15 if p2 else 1.45
			return

		"hall_shear_windup":
			b.state_timer = float(b.state_timer) - dt
			b.pincer_target = 1.05
			b.angle = float(b.sweep_angle)
			if float(b.state_timer) <= 0.0:
				b.state = "hall_shear"
				b.state_timer = 2.9
				run.play_sfx("boss_dash")
			return

		"hall_shear":
			b.state_timer = float(b.state_timer) - dt
			b.pincer_target = 0.72
			b.sweep_angle = float(b.sweep_angle) + dt * 1.18
			b.angle = float(b.sweep_angle)
			# 预警和生效中的双刃都直接跟随当前角度。
			for arm_i in 2:
				var a := float(b.sweep_angle) + float(arm_i) * PI
				var start_p := Vector2(b.pos) + Vector2.from_angle(a) * BLADE_START
				var end_p := Vector2(b.pos) + Vector2.from_angle(a) * BLADE_END
				var closest := Geometry2D.get_closest_point_to_segment(cent.head, start_p, end_p)
				if closest.distance_to(cent.head) <= BLADE_RADIUS:
					run.hit_player(float(b.damage) * 22.0 / 28.0, closest, b.kind)
				_overheat_body_on_sweep(run, b, start_p, end_p, BLADE_RADIUS)
			if float(b.state_timer) <= 0.0:
				b.state = "stalk"
				b.state_timer = 1.1
			return

	# 默认逼近与选招（呼吸开合双螯）
	b.pincer_target = 0.24 + 0.12 * sin(float(b.wobble) * 0.7)
	var spd := float(b.speed) * (1.22 if p2 else 1.0)
	# 减速只影响追击，已经显示的冲刺预警仍对应相同的攻击距离。
	if b.slow_timer > 0.0:
		spd *= float(b.get("slow_factor", 1.0))
	var move := dir * spd * dt
	b.pos = run.cave.move(b.pos, Vector2(b.pos) + move, float(b.radius)) if run.cave != null else (Vector2(b.pos) + move)
	b.angle = dir.angle()
	b.state_timer = float(b.state_timer) - dt
	if float(b.state_timer) <= 0.0:
		var next_mod := (int(b.attack_cycle) + 1) % (4 if p2 else 3)
		if next_mod in [2, 3] and run.hunt != null and not run.hunt.hazards.is_empty():
			b.state_timer = 0.35
			return
		b.attack_cycle = int(b.attack_cycle) + 1
		var mod := next_mod
		match mod:
			1:
				_windup(b, "charge_windup", 0.72 if p2 else 0.90, dir)
				b.charge_chain = 0
			2:
				b.state = "pin_cast"
				b.state_timer = 0.55
				run.announce("钳姬 09 投下「标本展板三钉」——可击碎钉柱破阵！", 2.4)
			3:
				_windup(b, "hall_shear_windup", 0.85, dir)
				b.sweep_angle = dir.angle()
			_:
				_windup(b, "shear_windup", 0.62 if p2 else 0.76, dir)

func _arm_furnace(e: Dictionary, delay: float):
	# 连爆缩短引信时，只加快已有的预警，不重复画圈。
	e.fuse = minf(float(e.fuse), delay) if e.fuse >= 0.0 else delay
	for w in warnings:
		if w.get("owner_uid", -1) == e.uid:
			w.life = e.fuse
			w.pos = e.pos
			return
	warnings.append({"kind": "ring", "pos": e.pos, "radius": FURNACE_RADIUS,
		"life": e.fuse, "max_life": FURNACE_FUSE, "owner_uid": e.uid})

func _detonate_furnace(e: Dictionary, run, hurts_player: bool):
	# 受击死亡可能发生在本帧预警更新之后，立即撤掉范围。
	for i in range(warnings.size() - 1, -1, -1):
		if warnings[i].get("owner_uid", -1) == e.uid:
			warnings.remove_at(i)
	run.weapons.bursts.append({"pos": e.pos, "radius": 130.0, "life": 0.30, "max_life": 0.30, "color": Color("#ff6633")})
	run.shake(0.32)
	# 炸碎附近软铜岩壁并爆出矿脉晶屑！
	if run.cave != null:
		var carved: int = run.cave.carve_circle(e.pos, 96.0, "furnace_blast", false)
		if carved > 0:
			run.add_floater(Vector2(e.pos) + Vector2(0, -28), "焦炉炸壁！", Color("#ffbe78"))
	if hurts_player and Vector2(e.pos).distance_to(run.centipede.head) <= FURNACE_RADIUS:
		run.hit_player(float(e.damage), e.pos, e.kind)
	if hurts_player and run.centipede.has_method("overheat_segments_along"):
		var blast_segs := {}
		run.centipede.overheat_segments_along(e.pos, e.pos, FURNACE_RADIUS, blast_segs, 2, 2.2)
	for other in enemies:
		if other.uid != e.uid and float(other.hp) > 0.0 and Vector2(other.pos).distance_to(e.pos) <= 138.0:
			run.damage_enemy(other, 62.0, "furnace_chain", 160.0, 1.3)
			if other.kind == "furnace_mite" and float(other.hp) > 0.0:
				_arm_furnace(other, 0.14)

func apply_poison(e: Dictionary, duration: float, dps: float, steps: int = 0, radius: float = 0.0):
	e.poison_timer = maxf(float(e.poison_timer), duration)
	e.poison_dps = maxf(float(e.poison_dps), dps)
	if steps > 0:
		e.plague_timer = maxf(float(e.get("plague_timer", 0.0)), duration)
		e.plague_steps = maxi(int(e.get("plague_steps", 0)), steps)
		e.plague_radius = maxf(float(e.get("plague_radius", 0.0)), radius)

func on_enemy_killed(e: Dictionary, run):
	match e.kind:
		"vial_hopper":
			# 玻璃酸瓶炸裂：留下一滩腐蚀敌人的翠绿酸雾！
			acid_spills.append({"pos": e.pos, "radius": 84.0, "life": 3.5, "max_life": 3.5, "tick": 0.0})
			run.weapons.bursts.append({"pos": e.pos, "radius": 86.0, "life": 0.24, "max_life": 0.24, "color": Color("#6cf582")})
		"furnace_mite":
			_detonate_furnace(e, run, false)
		"lantern_moth":
			# 提灯爆裂眩晕附近敌群！
			run.weapons.bursts.append({"pos": e.pos, "radius": 175.0, "life": 0.28, "max_life": 0.28, "color": Color("#ffb957")})
			var stunned := 0
			for other in enemies:
				if other.uid != e.uid and float(other.hp) > 0.0 and other.tier != "boss" and Vector2(other.pos).distance_to(e.pos) <= 175.0:
					other.pinned_timer = maxf(float(other.pinned_timer), 1.2)
					other.frenzy_timer = 0.0
					stunned += 1
			if stunned > 0:
				run.add_floater(Vector2(e.pos) + Vector2(0, -24), "提灯爆晕 ×%d" % stunned, Color("#ffd982"))
		"pin_mantis":
			# 击杀螳螂同时解除它钉下的锁尾钉
			for pi in range(specimen_pins.size() - 1, -1, -1):
				if int(specimen_pins[pi].get("owner_uid", -1)) == int(e.uid):
					specimen_pins.remove_at(pi)
		"reliquary_warden":
			# 击碎圣匣：所有连结护盾玻璃碎裂并集体眩晕破甲！
			run.weapons.bursts.append({"pos": e.pos, "radius": 160.0, "life": 0.34, "max_life": 0.34, "color": Color("#d482ff")})
			var shattered := 0
			for other in enemies:
				if int(other.get("ward_source", -1)) == int(e.uid) and float(other.hp) > 0.0:
					other.ward_hp = 0.0
					other.ward_source = -1
					other.armor_shred = maxf(float(other.armor_shred), 3.5)
					if other.tier != "boss":
						other.pinned_timer = maxf(float(other.pinned_timer), 1.5)
					run.weapons.bursts.append({"pos": other.pos, "radius": 68.0, "life": 0.22, "max_life": 0.22, "color": Color("#e0a6ff")})
					shattered += 1
			if shattered > 0:
				run.add_floater(Vector2(e.pos) + Vector2(0, -30), "圣匣破盾！震晕 ×%d" % shattered, Color("#e4b3ff"))
		"belljar_matron":
			# 钟罩碎裂：返还 1.5 倍抢走的经验与铜币！
			var bonus_xp := maxi(40, int(round(float(e.get("stored_xp", 0)) * 1.5)))
			var bonus_c := maxi(10, int(round(float(e.get("stored_copper", 0)) * 1.5)))
			run.weapons.bursts.append({"pos": e.pos, "radius": 130.0, "life": 0.32, "max_life": 0.32, "color": Color("#7aff9c")})
			var drops := clampi(6 + bonus_xp / 18, 6, 14)
			for k in drops:
				var a := TAU * float(k) / float(drops)
				run.spawn_gem(Vector2(e.pos) + Vector2.from_angle(a) * randf_range(22.0, 74.0), maxi(8, bonus_xp / drops), k % 2 == 0)
			run.copper_earned += bonus_c
			run.add_floater(Vector2(e.pos) + Vector2(0, -34), "钟罩爆浆！+%d 铜币" % bonus_c, Color("#9effb8"))

	# 只有毒针赋予传染层数。普通毒伤与孢子不会自动升级成无限连爆。
	var steps := int(e.get("plague_steps", 0))
	if steps > 0 and float(e.get("plague_timer", 0.0)) > 0.0:
		var radius := float(e.plague_radius)
		run.weapons._burst("splash", e.pos, radius, 0.36, steps > 2)
		for other in enemies:
			if other.uid != e.uid and float(other.hp) > 0.0 and Vector2(other.pos).distance_to(e.pos) <= radius:
				apply_poison(other, 3.0, float(e.poison_dps), steps - 1, radius)
				run.damage_enemy(other, maxf(18.0, float(e.poison_dps) * 1.4), "plague_pop", 40.0, 1.0, false)

	if e.kind == "boss_ironjaw":
		boss_defeated = true
		boss = {}
		specimen_pins.clear()
		sweep_beams.clear()
		run.on_boss_defeated(e.pos)

func _update_specimen_pins(dt: float, run):
	var finished_triads := {}
	var i := specimen_pins.size() - 1
	while i >= 0:
		var p: Dictionary = specimen_pins[i]
		p.life = float(p.life) - dt
		if float(p.life) <= 0.0:
			if str(p.kind) == "boss_triad":
				var tid := int(p.triad_id)
				if not finished_triads.has(tid):
					finished_triads[tid] = []
				finished_triads[tid].append(Vector2(p.pos))
			specimen_pins.remove_at(i)
		i -= 1
	# 钳姬 09 展板三钉引爆，剩余至少两根才结算连线。
	for tid in finished_triads:
		var pts: Array = finished_triads[tid]
		if pts.size() >= 2:
			var triad_overheated := {}
			for idx in pts.size():
				var a: Vector2 = pts[idx]
				var b: Vector2 = pts[(idx + 1) % pts.size()]
				if pts.size() == 2 and idx == 1:
					break
				sweep_beams.append({"from": a, "to": b, "life": 0.34, "max_life": 0.34})
				var cl := Geometry2D.get_closest_point_to_segment(run.centipede.head, a, b)
				if cl.distance_to(run.centipede.head) <= BLADE_RADIUS:
					run.hit_player(float(boss.get("damage", 28.0)) * 24.0 / 28.0, cl, "boss_ironjaw")
				if run.centipede.has_method("overheat_segments_along"):
					run.centipede.overheat_segments_along(a, b, BLADE_RADIUS, triad_overheated, 2, 2.2)
			run.shake(0.38)
			run.play_sfx("cleave")

func _update_acid_spills(dt: float, run):
	var i := acid_spills.size() - 1
	while i >= 0:
		var sp: Dictionary = acid_spills[i]
		sp.life = float(sp.life) - dt
		sp.tick = float(sp.tick) - dt
		if float(sp.tick) <= 0.0:
			sp.tick = 0.35
			var r := float(sp.radius)
			for e in enemies:
				if float(e.hp) <= 0.0:
					continue
				if Vector2(e.pos).distance_to(Vector2(sp.pos)) <= r + float(e.radius):
					e.armor_shred = maxf(float(e.armor_shred), 3.0)
					run.damage_enemy(e, 7.5, "vial_spill", 0.0, 1.2, false)
		if float(sp.life) <= 0.0:
			acid_spills.remove_at(i)
		i -= 1

func _update_enemy_bullets(dt: float, run):
	var cent = run.centipede
	var impacts: Array[Dictionary] = []
	var i := enemy_bullets.size() - 1
	while i >= 0:
		var b: Dictionary = enemy_bullets[i]
		b.life = float(b.life) - dt
		if float(b.get("homing", 0.0)) > 0.0:
			b.homing = float(b.homing) - dt
			var spd := Vector2(b.vel).length()
			var cur_a := Vector2(b.vel).angle()
			var want_a := (Vector2(cent.head) - Vector2(b.pos)).angle()
			b.vel = Vector2.from_angle(rotate_toward(cur_a, want_a, dt * 2.2)) * spd
		var old_bp: Vector2 = b.pos
		var next_p := old_bp + Vector2(b.vel) * dt
		var remove := float(b.life) <= 0.0
		if not remove and run.cave != null:
			if not run.cave.wall_hit(old_bp, next_p, float(b.radius) * 0.6).is_empty():
				remove = true
		if not remove and run.has_method("guard_bullet"):
			remove = run.guard_bullet(b, old_bp, next_p)
		var hit_head := not remove and next_p.distance_squared_to(cent.head) <= pow(float(b.radius) + 18.0, 2.0)
		if not remove and not b.get("piercing", false) and cent.has_method("is_segment_overheated"):
			var seg_reach2 := pow(float(b.radius) + BODY_PUSH_RADIUS, 2.0)
			for s_idx in cent.segment_positions.size():
				if cent.is_segment_overheated(s_idx):
					continue
				var sp: Vector2 = cent.segment_positions[s_idx]
				# 仅在弹道未直击虫头、或该体节比虫头更靠近来袭方向时由甲壳替虫头挡弹
				if hit_head and old_bp.distance_squared_to(cent.head) <= old_bp.distance_squared_to(sp):
					continue
				var near_pt := Geometry2D.get_closest_point_to_segment(sp, old_bp, next_p) if not old_bp.is_equal_approx(next_p) else next_p
				if near_pt.distance_squared_to(sp) <= seg_reach2:
					cent.overheat_segment(s_idx, 0.9)
					run.weapons.bursts.append({"pos": near_pt, "radius": 28.0, "life": 0.16, "max_life": 0.16, "color": Color("#ffcf76")})
					hit_head = false
					remove = true
					break
		b.pos = next_p
		if hit_head:
			impacts.append(b)
			remove = true
		if remove:
			enemy_bullets.remove_at(i)
		i -= 1
	# 反刺、主动招式或破柱可能清屏。先移走命中的弹体，再按原命中顺序结算。
	for hit in impacts:
		run.hit_player(float(hit.damage), hit.pos, hit.get("source","other"))

func _update_warnings(dt: float, _run):
	var i := warnings.size() - 1
	while i >= 0:
		var w: Dictionary = warnings[i]
		if w.has("owner_uid"):
			# 引信是唯一倒计时。定身或浮空时引信暂停，虫子离场后预警随之消失。
			w.life = 0.0
			for e in enemies:
				if e.uid == w.owner_uid and e.hp > 0.0:
					w.pos = e.pos
					w.life = e.fuse
					break
		else:
			w.life = float(w.life) - dt
		if float(w.life) <= 0.0:
			warnings.remove_at(i)
		i -= 1

func _update_webs(dt: float):
	var i := webs.size() - 1
	while i >= 0:
		webs[i].life = float(webs[i].life) - dt
		if float(webs[i].life) <= 0.0:
			webs.remove_at(i)
		i -= 1

func _update_sweep_beams(dt: float, _run):
	var i := sweep_beams.size() - 1
	while i >= 0:
		sweep_beams[i].life = float(sweep_beams[i].life) - dt
		if float(sweep_beams[i].life) <= 0.0:
			sweep_beams.remove_at(i)
		i -= 1

func player_in_web(pos: Vector2) -> bool:
	for w in webs:
		if pos.distance_squared_to(w.pos) <= float(w.radius) * float(w.radius):
			return true
	return false
