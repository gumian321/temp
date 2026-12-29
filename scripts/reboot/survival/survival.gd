extends "res://scripts/four_pillars/pillar_hunt.gd"
## 铜窟生存。沿用四兽的命中、招式、骨骼和血条，洞厅位置不再决定出场或胜负。
const Director = preload("res://scripts/reboot/survival/survival_tide.gd")
const Cartography = preload("res://scripts/reboot/survival/survival_map.gd")
const Links = preload("res://scripts/reboot/survival/breakthrough.gd")
const Evolution = preload("res://scripts/reboot/survival/hunt_evolution.gd")
const DURATION := Director.DURATION
const PERIOD := 180.0
const ROUNDS := 9
const WARNING := 12.0
const SECONDARY := [1, 3, 0, 1]
var map := Cartography.new()
var links
var round_no := 0
var slain := 0
var escaped := 0
var warned := 0
var foe := {}
var chase_at := 0.0
var cut_off := 0.0
var next_prey := 24.0
var last_minute := false
var hunt_mode := false
var arcade := false
var boss_skills:=0
var siege := preload("res://scripts/reboot/survival/copper_siege.gd").new()
var next_medicine := 0.0
var spoils := 0
var armor_notice := false
var cracked := 0
var by_combo := 0
var next_crack_label := 0.0

func _init(run_seed: int, config: Dictionary):
	super(run_seed, config, Director.new(run_seed, config))
	hunt_mode = config.values.has("gear")
	links = Evolution.new() if hunt_mode else Links.new()
	# 四个槽位只为复用守兽的动画与命中，生存局没有柱心和返程目标。
	for site in sites:
		site.pos = Vector2.ZERO

func prepare(cave):
	cave.sites = cave.sites.filter(func(item): return item.kind not in ["shrine", "den"])
	cave.arena_pillars.clear()
	map.setup(cave)

func begin_watch(run):
	if hunt_mode:
		run.kit.reward_limit = ROUNDS
	map.reveal(run.centipede.head)
	links.refresh(run)
	if not hunt_mode:
		priority(run, "守住 30 分钟   ·   每 3 分钟首领来袭   ·   C 查看组合突破", 5.0)

func include_hitstop(lost: float):
	if tide.started():
		var director := tide as Director
		director.impact_time += lost

func finished(elapsed: float) -> bool:
	return tide.age(elapsed) >= DURATION

func finish_time() -> float:
	return tide.started_at + DURATION - (tide as Director).impact_time

func next_xp(level: int) -> float:
	if arcade: return 68.0 + 25.0*level + 0.24*level*level
	return 95.0 + 46.0 * level + 3.6 * level * level

func pierce(run, e: Dictionary, amount: float, source: String, dot: bool, manual: bool) -> float:
	var combination := source == "breakthrough"
	if dot:
		return amount * 0.20
	e.carapace -= e.carapace if combination else (3 if manual else 1)
	if e.carapace > 0:
		return amount * 0.20
	e.erase("carapace")
	e.armor_shred = maxf(e.armor_shred,1.8)
	cracked += 1
	if combination:
		by_combo += 1
		e.pinned_timer = maxf(e.pinned_timer,0.48)
		if run.elapsed >= next_crack_label:
			next_crack_label = run.elapsed + 2.5
			run.add_floater(e.pos-Vector2(0,e.radius+13),"碎甲",Color("#ffe0aa"))
		return amount * 1.75
	return amount

func choice_gap(level: int) -> float:
	if arcade: return minf(26.0,10.0+level*0.40)
	return minf(51.0, 10.0 + 2.25 * level) if hunt_mode else minf(36.0, 4.0 + 1.6 * level)

func can_drop_heal(run) -> bool:
	if run.elapsed < next_medicine:
		return false
	next_medicine = run.elapsed + 9.0 + tide.age(run.elapsed) / 180.0
	return true

func elite_reward(run):
	# 标本箱交给定时首领。沿途精英提供补给与吸取，避免半小时内数十次自动灌满武器。
	spoils += 1
	for g in run.gems:
		if Vector2(g.pos).distance_squared_to(run.centipede.head) <= 960.0 ** 2:
			g.magnetized = true
	run.copper_earned += 18
	run.centipede.heal(10)
	if spoils%3 == 0:
		if hunt_mode: run.kit.rerolls = mini(5,run.kit.rerolls+1)
		else: run.rerolls_left += 1
	if arcade: run.egg()
	else: run.announce("精英补给  ·  +10 生命" + ("  +1 重抽" if spoils%3==0 else ""),2.0)
	run.play_sfx("chest")

func summary(run) -> Dictionary:
	return {"survival":true, "elapsed":minf(DURATION, tide.age(run.elapsed)), "bosses":slain,
		"waves":round_no, "links":links.peak, "breakthroughs":links.names(), "link_casts":links.casts,
		"combo_breaks":by_combo, "link_record":_link_record(), "advice":_advice()}

func _link_record() -> String:
	if arcade:
		return "接力 %d 次    最长 %d 跳    碎甲 %d 次    反爆 %d 次    奥义 %d 次" % [
			links.net.strikes, links.net.max_depth, by_combo, links.flares, links.overdrives]
	if links.casts == 0: return ""
	var best := 0
	for i in links.NAMES.size():
		if links.triggered.get(i,0) > links.triggered.get(best,0):
			best = i
	if hunt_mode:
		return "%s  ·  %s    共生攻击 %d 次    暴走 %d 次    碎甲 %d 次    反扑 %d 次    击杀 %d 只" % [
			links.NAMES[best],links.Forms.FORMS[links.highest[best]],links.casts,links.overdrives,by_combo,links.parries,links.molt_kills]
	return "组合技共 %d 次   ·   %s %d 次   ·   组合碎甲 %d 次" % [
		links.casts, Links.NAMES[best], links.triggered.get(best,0), by_combo]

func _advice() -> String:
	if arcade:
		if not links.gear.forged: return "按 E 调整相邻甲节。两件 5 级猎器就能嵌合，腾出空节。"
		if not links.gear.spent_cores: return "把第三件 5 级猎器移到嵌合体旁，消耗一枚首领晶核完成变态。"
		return "右键释放终末奥义。不同终末器官各有 6 秒冷却。"
	if links.peak == 0:
		var target_index: int = links.recommended()
		if hunt_mode: return "按 C 查看「%s」。装上其中两件，合计 4 级共生。"%links.NAMES[target_index]
		return "按 C 选「%s」。装上%s两系武器，合计 4 级即可突破。" % [Links.NAMES[target_index], Links.recipe(target_index)]
	if links.active_count() == 0:
		return "检查断节和背包。把配方的两件武器装回身上，就能恢复组合技。"
	if has_boss():
		if near < 0:
			return "把钳姬的冲锋引向岩壁。她撞晕时，用右键招式集中攻击。"
		var skill: int = hazards.front().index if not hazards.is_empty() else near
		return "再遇%s时，%s，等预警快结束再交冲刺。" % [foe.name, TIPS[skill]]
	if links.active_count() < Links.SLOTS:
		if hunt_mode: return "按 C 选另一套猎器。两套能同时生效，断开后接回即可恢复。"
		return "还可以再启用一组。按 C 看图谱，相邻配方能共用一件武器。"
	return "虫潮合围时，按 Q 挡弹，留一次冲刺穿出包围圈。"

static func clock(seconds: float) -> String:
	var whole := maxi(0, int(seconds))
	return "%02d:%02d" % [int(whole/60.0), whole%60]

func has_boss() -> bool:
	return not foe.is_empty() and foe.hp > 0.0

func target(_head: Vector2) -> int:
	return near

func next_name() -> String:
	if round_no >= ROUNDS:
		return "终潮"
	if round_no == ROUNDS-1:
		return "钳姬 09"
	return ("异化·" if round_no >= 4 else "") + NAMES[round_no % 4]

func next_in(elapsed: float) -> float:
	return maxf(0.0, (round_no+1) * PERIOD - tide.age(elapsed))

func step(run, dt: float):
	if not tide.started():
		return
	var now := tide.age(run.elapsed)
	var head: Vector2 = run.centipede.head
	map.reveal(head)
	if not armor_notice and now >= Director.ARMOR_START:
		armor_notice = true
		priority(run,"铜甲虫来袭   ·   组合技一击碎甲，右键招式可连破三层",4.2)
	if round_no < ROUNDS and next_in(run.elapsed) <= WARNING and warned <= round_no:
		warned = round_no + 1
		if not hunt_mode:
			priority(run, "%s接近  ·  留好冲刺" % next_name(), 2.8)
		run.play_sfx("sonar")
	if round_no < ROUNDS and next_in(run.elapsed) <= 0.000001:
		_arrive(run)
	if not last_minute and now >= DURATION-60.0:
		last_minute = true
		priority(run, "最后一分钟   ·   活到计时结束就能撤离", 4.0)
		tide.surge()
	if has_boss():
		_pursue(run)
		if near >= 0:
			_step_guard(run, sites[near], foe, dt)
		elif engaged:
			_step_final(run, foe, head)
	if arcade: siege.step(run,self,now)
	_tick_hazards(run)
	if run.centipede.hp <= 0.0:
		return
	links.step(run, dt)
	if hunt_mode and now >= next_prey and (round_no >= ROUNDS or next_in(run.elapsed) > WARNING):
		_draw_prey(run, now)

# 优先选与虫头直通的支路。极窄的矿道里只给首领开路，普通猎物不会破坏岩壁。
func _approach(run, radius: float, distance: float, dig := true) -> Vector2:
	var head: Vector2 = run.centipede.head
	var angle: float = run.centipede.facing.angle() + tide.seed_rng.randf_range(-0.45, 0.45)
	var fallback := Vector2.INF
	for scale in [1.0, 0.82, 0.63]:
		for i in 24:
			var axis := Vector2.from_angle(angle + ((i+1) >> 1) * (1.0 if i%2 else -1.0) * TAU / 24.0)
			var spot: Vector2 = head + axis * distance * scale
			if not run.cave.bounds.grow(-radius-120).has_point(spot) or run.cave.wall_blocked(spot, radius):
				continue
			if run.cave.wall_hit(head, spot, 5.0).is_empty():
				return spot
			if not fallback.is_finite():
				fallback = spot
	if dig:
		for i in 12:
			var axis := Vector2.from_angle(angle + i * TAU / 12.0)
			var spot := head + axis * 288.0
			if not run.cave.bounds.grow(-radius-150).has_point(spot):
				continue
			if run.cave.open_pursuit_path(head, spot, radius):
				return spot
		return Vector2.INF
	return fallback

func _arrive(run):
	var pos := _approach(run, 56.0, 475.0)
	if not pos.is_finite():
		return
	# 换班没有击杀收益。旧首领退场，避免把两套不可兼容的全屏预警叠在一起。
	if has_boss():
		foe.hp = 0.0
		escaped += 1
		_clear_actor()
	var title := next_name()
	round_no += 1
	chase_at = run.elapsed + 2.0
	cut_off = 0.0
	if round_no == ROUNDS:
		engaged = true
		foe = run.enemy_mgr.spawn_boss_ironjaw(pos, run.elapsed)
		foe.pursuer = round_no
		foe.angle = pos.angle_to_point(run.centipede.head)
		next_cast = run.elapsed + 3.8
		tide.apply_stats(foe)
		priority(run, "引她撞墙，趁眩晕反击" if hunt_mode else "钳姬 09  ·  引她冲向岩壁，趁眩晕反击", 4.0)
	else:
		near = (round_no-1) % 4
		foe = run.enemy_mgr.spawn_enemy(IDS[near], pos, 1.0, {
			"shrine":near, "tier":"guardian", "pursuer":round_no, "name":title, "color":COLORS[near],
			"radius":50.0, "home":pos, "cast_at":run.elapsed+1.85, "casting":-1.0,
			"cycle":0, "milestone_idx":0, "xp":0, "copper":0, "angle":pos.angle_to_point(run.centipede.head)})
		sites[near].actor = foe
		tide.apply_stats(foe)
		if round_no > 4:
			priority(run, "第 %d 轮  ·  交替%s" % [round_no,TECHNIQUES[SECONDARY[near]]], 3.2)
		elif not hunt_mode:
			priority(run, "第 %d 轮  ·  击败后组合技伤害 +12%%" % round_no, 3.2)
	if arcade: foe.poise_window=3.1+0.17*round_no
	foe.ready_at = run.elapsed + 0.45
	tide.rush_left = 0.0
	tide.rush_in = maxf(tide.rush_in, 8.0)
	run.weapons.bursts.append({"pos":pos,"radius":135.0,"color":foe.color,"life":0.56,"max_life":0.56})
	run.shake(0.38)
	run.play_sfx("boss_dash")

func _cast(run, e: Dictionary, index: int, enraged: bool):
	if e.has("shrine") and round_no > 4 and e.cycle % 2 == 1:
		index = SECONDARY[e.shrine]
	boss_skills+=1
	super._cast(run, e, index, enraged)

func _pursue(run):
	if run.elapsed < chase_at:
		return
	chase_at = run.elapsed + 0.55
	var head: Vector2 = run.centipede.head
	var distance := head.distance_to(foe.pos)
	if distance < 800.0 and run.cave.wall_hit(foe.pos, head, 9.0).is_empty():
		cut_off = 0.0
		return
	cut_off += 0.55
	if cut_off < (1.1 if distance > 880.0 else 3.3):
		return
	if hazards.any(func(h):return not h.has("plated")) or foe.state not in ["chase", "stalk"] or run.enemy_mgr.has_active_boss_triad():
		return
	var pos := _approach(run, 56.0, 440.0)
	if not pos.is_finite():
		return
	cut_off = 0.0
	foe.pos = pos
	foe.angle = pos.angle_to_point(head)
	foe.cast_at = run.elapsed + 1.45
	foe.state_timer = 1.45
	next_cast = run.elapsed + 1.8
	foe.ready_at = run.elapsed + 0.40
	if not hunt_mode:
		run.add_floater(pos-Vector2(0,76), "追袭", Color("#ffb566"), true)
	run.play_sfx("rock")

func _draw_prey(run, now: float):
	next_prey = now + 4.0
	var options: Array[int] = []
	for n in run.quarry:
		var e: Dictionary = run.quarry[n]
		if e.hp > 0 and e.state == "nest" and e.pos.distance_to(run.centipede.head) > 470.0:
			options.append(n)
	if options.is_empty():
		return
	var pos := _approach(run, 35, 382, false)
	if not pos.is_finite():
		return
	var n: int = links.preferred_prey(run,options)
	var e: Dictionary = run.quarry[n]
	e.pos = pos
	e.home = pos
	e.angle = pos.angle_to_point(run.centipede.head)
	e.state = "chase"
	e.attack_at = run.elapsed + 1.8
	e.footing = run.Prey.Footing.new(n,pos,e.angle)
	e.max_hp = 348.0 * maxf(0.55,tide.values.global.health*0.01) * (1.0 + now * 0.0025)
	e.hp = e.max_hp
	next_prey = now + (36.0 if now < 300.0 else 55.0)

func _clear_actor():
	if near >= 0:
		sites[near].actor = {}
	near = -1
	foe = {}
	engaged = false
	hazards.clear()

func killed(run, e: Dictionary):
	if not is_same(e, foe):
		return
	run.kills += 1
	run.feedback.killed(run.elapsed)
	finish_boss(run, e.pos)

func finish_boss(run, pos: Vector2):
	if foe.is_empty():
		return
	var title: String = foe.name
	_clear_actor()
	slain += 1
	tide.resting = 6.0
	tide.rush_left = 0.0
	tide.rush_in = maxf(tide.rush_in, 11.0)
	run.clear_enemy_bullets_in_radius(pos, 720.0)
	run.centipede.coil_charge = run.centipede.coil_max
	run.centipede.invuln_timer = maxf(run.centipede.invuln_timer, 1.5)
	run.centipede.dash_charges = run.centipede.dash_max_charges
	run.centipede.dash_recharge_timer = 0.0
	run.shake(0.55)
	if hunt_mode:
		run.kit.shatter()
		run.centipede.heal(18.0)
		run.centipede.protect(8,9)
		run._offer("首领战利品  ·  蜕神晶核 +1  ·  重抽 +1" if arcade else "首领战利品  ·  +30 铜  ·  +1 重抽")
		run.play_sfx("chest")
	else:
		run.rerolls_left += 1
		run._open_specimen_chest(false)
	priority(run, ("击败%s  ·  蜕神晶核 +1    E 完成变态" if arcade else "击败%s  ·  组合技威力 +12%%  ·  盘绕回满") % title, 3.5)
