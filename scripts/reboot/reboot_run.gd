extends RefCounted
## 单局吸血鬼幸存者 × 纯蜈蚣 × 可挖矿洞主控制器。

signal visual_event(kind: String, payload: Dictionary)
signal dialogue_requested(beat_id: String, blocking: bool)
signal level_up_ready(choices: Array)
signal chest_ready(summary: Dictionary)
signal shop_ready(offers: Array)
signal run_finished(victory: bool, summary: Dictionary)

const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Draft = preload("res://scripts/reboot/reboot_draft.gd")
const Terrain = preload("res://scripts/reboot/reboot_terrain.gd")
const Centipede = preload("res://scripts/reboot/reboot_centipede.gd")
const Weapons = preload("res://scripts/reboot/reboot_weapons.gd")
const Enemies = preload("res://scripts/reboot/reboot_enemies.gd")
const HitReadout = preload("res://scripts/reboot/reboot_hit_readout.gd")
const Story = preload("res://scripts/reboot/reboot_story.gd")
const Actives = preload("res://scripts/reboot/reboot_actives.gd")
const Discoveries = preload("res://scripts/reboot/reboot_discoveries.gd")
const Hunt = preload("res://scripts/four_pillars/pillar_hunt.gd")
const Survival = preload("res://scripts/reboot/survival/survival.gd")
const FIRST_XP := 100.0
const CHOICE_GAPS := [1.2, 1.5, 1.8, 2.0]
const ARC_SOURCES := ["arc", "arc_chain", "arc_orb", "prism_beam", "overload_grid", "tempest_halo", "prism_judgement", "volt_acid"]

var save_data
var save_profile
var cave: Terrain
var centipede: Centipede
var weapons: Weapons
var enemy_mgr: Enemies
var hunt: Hunt
var survival: Survival
var actives := Actives.new()
var discoveries := Discoveries.new()
var audio_callback := Callable()

var active := false
var paused := false
var victory := false
var defeated := false
var elapsed := 0.0
var level := 1
var xp := 0.0
var xp_next := FIRST_XP
var next_choice_at := 0.0
var kills := 0
var walls_broken := 0
var copper_earned := 0
var rerolls_left := 1

var gems: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var floaters: Array[Dictionary] = []
var feedback := HitReadout.new()
var sonar_waves: Array[Dictionary] = []
var sonar_target := Vector2.INF
var sonar_until := 0.0
var announcement := ""
var announcement_timer := 0.0

var merchant_present := true
var merchant_traded := false
var pending_choices: Array[Dictionary] = []
var shop_offers: Array[Dictionary] = []
var flags := {}
var district := 0
var survey := {}
var last_attack_origin := Vector2.INF
var hitstop_timer := 0.0
var next_hitstop := 0.0
var _num_window_at := 0.0
var _num_window_count := 0

func start(save_ref, seed_hint: int = 0, profile: Dictionary = {}, defer_encounters := false, timed := false):
	save_data = save_ref
	save_profile = save_ref
	var run_seed := seed_hint if seed_hint != 0 else int(Time.get_ticks_usec() & 0x7fffffff)
	cave = Terrain.new(run_seed)
	cave.excavation_listener = Callable(self, "_on_excavated")
	cave.vault_breached.connect(_on_terrain_vault_breached)
	cave.alarm_crystal_broken.connect(_on_alarm_crystal_broken)
	cave.jaw_struck.connect(_on_jaw_struck)
	discoveries.reset(cave)

	centipede = Centipede.new()
	var fam: String = save_data.starter_family if save_data != null else "bone"
	var starter_id: String = str(Catalog.FAMILIES.get(fam, Catalog.FAMILIES["bone"]).starter)
	var meta: Dictionary = save_data.upgrades if save_data != null else {}
	centipede.setup(Vector2.ZERO, starter_id, meta, cave)
	cave.can_break_vault_gates = bool(centipede.stats.get("can_break_hard_gate", false))

	weapons = Weapons.new()
	weapons.clear()
	enemy_mgr = Enemies.new()
	enemy_mgr.clear()
	if profile.is_empty():
		var vals := Hunt.Balance.defaults()
		var presets: Dictionary = Hunt.Balance.spec().get("presets", {})
		if presets.has("标准") and presets["标准"] is Dictionary:
			vals.global.merge(presets["标准"], true)
		profile = {"name": "标准", "values": vals, "revision": 0}
	survival = Survival.new(run_seed, profile) if timed else null
	hunt = survival if timed else Hunt.new(run_seed, profile)
	if timed:
		survival.prepare(cave)
	enemy_mgr.tide = hunt.tide
	actives.reset()

	active = true
	paused = false
	victory = false
	defeated = false
	elapsed = 0.0
	level = 1
	xp = 0.0
	xp_next = FIRST_XP
	next_choice_at = 0.0
	kills = 0
	walls_broken = 0
	copper_earned = 0
	rerolls_left = 1 + int(meta.get("reroll", 0))
	gems.clear()
	chests.clear()
	floaters.clear()
	feedback = HitReadout.new()
	sonar_waves.clear()
	sonar_target = Vector2.INF
	sonar_until = 0.0
	announcement = ""
	announcement_timer = 0.0
	merchant_present = true
	merchant_traded = false
	pending_choices.clear()
	flags.clear()
	survey.clear()
	last_attack_origin = Vector2.INF
	hitstop_timer = 0.0
	next_hitstop = 0.0
	_num_window_at = 0.0
	_num_window_count = 0

	# 每座密室放置一个标本进化箱。
	for v in cave.vaults:
		chests.append({"pos": v.pos, "vault_id": v.id, "opened": false, "gold": true})

	# 猎器正式局先单挑。其余模式照常放置能量块和前哨虫群。
	if defer_encounters:
		return
	for k in 8:
		var a := TAU * float(k) / 8.0
		spawn_gem(Vector2.from_angle(a) * 145.0, 6, false)
	if survival != null:
		# 第一批只从两侧接近，留出看清开局武器、收集能量块和选定路线的时间。
		hunt.tide.buildup = 20.0
		hunt.tide.open(enemy_mgr, cave, 0.0, centipede.head, 2)
		survival.begin_watch(self)
		return
	hunt.tide.open(enemy_mgr, cave)
	announce("任选一方  ·  击败神兽，冲碎四柱，再回中央决战", 5.5)
	_trigger_story("run_intro_ch1", false)

func _trigger_story(beat_id: String, blocking: bool = false):
	if flags.get("story:" + beat_id, false):
		return
	flags["story:" + beat_id] = true
	if save_data != null:
		save_data.mark_story(beat_id)
	dialogue_requested.emit(beat_id, blocking)

func announce(text: String, duration: float = 3.2):
	announcement = text
	announcement_timer = duration

func play_sfx(kind: String):
	if audio_callback.is_valid():
		audio_callback.call(kind)

func shake(strength: float):
	visual_event.emit("shake", {"strength": strength, "direction": centipede.facing})

func trigger_hitstop(duration: float = 0.042):
	if survival != null:
		if elapsed < next_hitstop: return
		next_hitstop = elapsed + 1.85
	hitstop_timer = maxf(hitstop_timer, clampf(duration, 0.0, 0.08))

func _unlock_compendium(category: String, entry_id: String) -> void:
	if entry_id.is_empty():
		return
	var prof = save_profile if save_profile != null else save_data
	if prof != null and prof.has_method("unlock_compendium"):
		var bonus := int(prof.unlock_compendium(category, entry_id))
		if bonus > 0:
			add_floater(centipede.head + Vector2(0, -62), "手账点亮 +%d 铜币" % bonus, Color("#ffd887"), true)

func step(dt: float, intent: Vector2):
	if not active or paused or victory or defeated:
		return
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - dt)
		var slowed := dt * 0.16
		if survival != null: survival.include_hitstop(dt - slowed)
		dt = slowed
	elapsed += dt
	announcement_timer = maxf(0.0, announcement_timer - dt)
	if survival != null and survival.finished(elapsed) and centipede.hp > 0.0:
		elapsed = survival.finish_time()
		active = false
		victory = true
		copper_earned += 120
		_finish_run(true)
		return

	var in_web := enemy_mgr.player_in_web(centipede.head)
	var move_scale := (0.55 if in_web else 1.0) * (1.22 if elapsed < discoveries.lightened_until else 1.0)
	var move_events := centipede.step(dt, intent, cave, move_scale)
	if not centipede.is_dashing():
		var tethered := enemy_mgr.apply_tether_constraint(centipede.head)
		if tethered.distance_squared_to(centipede.head) > 0.25:
			centipede.move_head(tethered)
	if move_events.coil_finished:
		weapons.spawn_coil_shockwave(centipede.head, 48.0 * float(centipede.stats.get("damage", 1.0)), self)
		shake(0.55)
		play_sfx("cleave")
	if Vector2(move_events.dash_excavate).is_finite():
		shake(0.28)
		play_sfx("rock")
	if (centipede.is_dashing() or centipede.was_dashing) and cave != null and cave.has_method("try_break_alarm_crystal_at"):
		cave.try_break_alarm_crystal_at(centipede.head, Centipede.HEAD_RADIUS + 56.0)
	# 首猎保留移动、战斗和掉落，暂缓暗室孵化、守兽苏醒以及探索奖励。
	var encounters_active := hunt == null or hunt.tide.started()
	if encounters_active:
		cave.check_player_landmarks(centipede.head)
		discoveries.step(self)
		if not active or paused:
			return
		if hunt != null:
			hunt.step(self, dt)
	if not active or paused:
		return
	actives.step(dt, self)
	if not active or paused:
		return
	weapons.update(dt, self)
	last_attack_origin = Vector2.INF
	if not active:
		return
	enemy_mgr.update(dt, self)
	if not active or paused:
		return
	weapons.reactions.step_larvae(self, dt)
	if not active or paused:
		return
	_step_wet_pools()
	if centipede.hp <= 0.0:
		defeated = true
		active = false
		_finish_run(false)
		return
	if not encounters_active:
		_update_floaters_and_sonar(dt)
		return
	_survey_chamber()
	_update_gems(dt)
	# 拾取后结算积存经验（决战阶段亦允许正常升级蜕变）。
	if xp >= xp_next and elapsed >= next_choice_at and not paused:
		gain_xp(0.0)
	if not paused:
		_update_chests()
	_update_floaters_and_sonar(dt)

func _step_wet_pools():
	if cave == null or not ("wet_pools" in cave) or cave.wet_pools.is_empty():
		return
	var has_arc_body := centipede.is_dashing() or centipede.is_coiling()
	if not has_arc_body:
		for seg in centipede.segments:
			if str(seg.get("family", "")) == "arc":
				has_arc_body = true
				break
	if not has_arc_body:
		return
	var base_dmg := 18.0 * float(centipede.stats.get("damage", 1.0)) * (1.0 + float(level - 1) * 0.10)
	for pool: Dictionary in cave.wet_pools:
		if elapsed < float(pool.get("cd_until", -10.0)):
			continue
		var pr := float(pool.get("radius", 148.0))
		if centipede.head.distance_squared_to(pool.pos) <= pr * pr:
			if _trigger_wet_pool_conduction(pool, base_dmg):
				pool.cd_until = elapsed + 1.05
				break

func _trigger_wet_pool_conduction(pool: Dictionary, shock_dmg: float) -> bool:
	var p_center: Vector2 = pool.pos
	var p_rad := float(pool.get("radius", 148.0))
	var struck := 0
	for other in enemy_mgr.enemies:
		if float(other.hp) <= 0.0 or other.get("away", false) or other.has("shrine") and other.tier == "seal":
			continue
		var rr := p_rad + float(other.radius)
		if Vector2(other.pos).distance_squared_to(p_center) <= rr * rr:
			other.slow_timer = maxf(float(other.get("slow_timer", 0.0)), 1.25)
			other.slow_factor = minf(float(other.get("slow_factor", 1.0)), 0.65)
			last_attack_origin = p_center
			damage_enemy(other, maxf(10.0, shock_dmg), "puddle_shock", 45.0, 1.15, true)
			struck += 1
	if struck > 0:
		pool.cd_until = elapsed + 0.65
		weapons.bursts.append({"pos": p_center, "radius": p_rad * 0.92, "life": 0.28, "max_life": 0.28, "color": Color("#7ce8ff")})
		add_floater(p_center + Vector2(0, -26), "水脉导电!", Color("#7ce8ff"), true)
		play_sfx("arc")
		return true
	return false

func _survey_chamber():
	# 击退和远程击杀会把能量块留在身后。首次到达各洞厅直接获得探索经验，原地转圈不重复发放。
	if enemy_mgr.boss_spawned or survey.size() == cave.chamber_xp.size():
		return
	for center in cave.chamber_xp:
		if centipede.head.distance_squared_to(center) > 220.0 * 220.0 or survey.has(center):
			continue
		survey[center] = true
		var reward := roundi(cave.chamber_xp[center] * float(centipede.stats.xp_gain))
		add_floater(centipede.head + Vector2(-50, -56), "探索 +%d 经验" % reward, Color("#ffdf86"), true)
		gain_xp(reward)
		break

func trigger_dash(intent: Vector2) -> bool:
	if not active or paused:
		return false
	var res := centipede.try_dash(intent)
	if res.is_empty():
		return false
	weapons.spawn_decoy(res.decoy_pos, float(res.decoy_angle), 24.0 * float(centipede.stats.get("damage", 1.0)))
	enemy_mgr.break_tether_pins_on_dash(self)
	visual_event.emit("evade", {"direction": res.dir})
	play_sfx("dash")
	return true

func trigger_active(world_point: Vector2) -> bool:
	return actives.cast(self, world_point)

func cycle_active(direction: int) -> bool:
	if not active or paused or victory or defeated:
		return false
	return actives.cycle(centipede, direction, elapsed)

func trigger_coil() -> bool:
	if not active or paused:
		return false
	if not centipede.try_coil():
		return false
	announce("百足盘绕！全体节 360° 弹幕超频！", 2.4)
	shake(0.35)
	play_sfx("coil")
	return true

func trigger_sonar(change_target := false):
	if not active or paused:
		return
	if survival != null:
		if not hunt.tide.started(): return
		if change_target:
			survival.links.cycle(self)
			return
	sonar_waves.append({
		"pos": centipede.head,
		"radius": 24.0,
		"max_radius": 2200.0,
		"life": 1.15,
		"max_life": 1.15,
	})
	play_sfx("sonar")
	if hunt == null:
		return
	if survival != null:
		survival.map.reveal(centipede.head, true)
		sonar_target = survival.map.echo_target(self)
		sonar_until = elapsed + 8.0
		return
	if change_target:
		hunt.cycle_target(centipede.head)
	var i := _sync_sonar_target()
	sonar_until = elapsed + 8.0
	var desc := "声呐"
	if change_target and i >= 0:
		desc = "锁定" if hunt.pinned >= 0 else "自动跟踪最近一柱"
	hunt.priority(self, "%s · %s   %.0f 米" % [desc, hunt.goal(i), centipede.head.distance_to(sonar_target) * 0.1], 3.1)

func _sync_sonar_target() -> int:
	var i: int = hunt.near if hunt.near_guard() else hunt.target(centipede.head)
	sonar_target = hunt.waypoint(i)
	if i < 0 and not enemy_mgr.boss.is_empty():
		sonar_target = enemy_mgr.boss.pos
	elif i >= 0 and not hunt.sites[i].actor.is_empty():
		sonar_target = hunt.sites[i].actor.pos
	return i

func interact_nearby() -> bool:
	if not active or paused:
		return false
	# 1. 黑市商贩「铃」
	if merchant_present and not merchant_traded and centipede.head.distance_to(Terrain.MERCHANT_POS) <= 130.0:
		_trigger_story("merchant_met", false)
		shop_offers = _build_shop_offers()
		paused = true
		shop_ready.emit(shop_offers)
		return true
	return false

func nearby_interact_prompt() -> String:
	if merchant_present and not merchant_traded and centipede.head.distance_to(Terrain.MERCHANT_POS) <= 130.0:
		return "按 F 与黑市商贩「铃」交易（仅限 1 笔）"
	return ""

func summon_boss_ironjaw(_in_arena := true):
	if survival != null or enemy_mgr.boss_spawned or hunt == null or hunt.broken != 4:
		return
	cave.open_final_arena()
	var boss := enemy_mgr.spawn_boss_ironjaw(Terrain.BOSS_ARENA_CENTER, elapsed)
	boss.name = "四象裁断 · 钳姬 09"
	boss.away = true
	boss.radius = 62.0
	hunt.priority(self, "四柱尽毁  ·  钳姬 09 已在中央苏醒，返回裁断场", 5.0)
	shake(0.65)
	play_sfx("boss_dash")

func on_boss_phase2():
	announce("钳姬 09 甲壳崩裂 · 进入双螯全功率二阶段！", 4.2)
	shake(0.75)
	_trigger_story("boss_ironjaw_phase2", false)

func on_boss_pillar_smashed(pos: Vector2):
	trigger_hitstop(0.048)
	shake(0.6)
	play_sfx("rock")
	announce("铜岩柱粉碎！钳姬陷入眩晕——立刻集火！", 3.0)
	for k in 8:
		spawn_gem(pos + Vector2.from_angle(TAU * float(k) / 8.0) * 34.0, 14, k % 2 == 0)
	spawn_gem(pos, 0, false, true) # 回血蜜晶！

func on_boss_defeated(pos: Vector2):
	if survival != null:
		survival.finish_boss(self, pos)
		return
	victory = true
	active = false
	copper_earned += 120
	for k in 14:
		spawn_gem(pos + Vector2.from_angle(TAU * float(k) / 14.0) * 44.0, 20, true)
	shake(0.9)
	_trigger_story("boss_ironjaw_defeated", true)
	_finish_run(true)

func survived_seconds() -> float:
	return hunt.tide.age(elapsed) if survival != null else elapsed

func _finish_run(did_win: bool):
	var paid_copper := copper_earned
	if save_data != null:
		if save_data.has_method("scale_copper_payout"):
			paid_copper = int(save_data.scale_copper_payout(copper_earned))
		save_data.record_run("copper_pit", copper_earned, kills, survived_seconds(), level, did_win)
	var result := {
		"victory": did_win,
		"elapsed": elapsed,
		"level": level,
		"kills": kills,
		"walls_broken": walls_broken,
		"seals": hunt.broken,
		"scheme": hunt.tide.scheme,
		"peak": hunt.tide.peak,
		"casts": actives.casts,
		"last_foe": Hunt.Balance.spec().actors.get(hunt.tide.last_hit, [""])[0],
		"discoveries": discoveries.found,
		"discovery_types": discoveries.kinds.size(),
		"caches": discoveries.hollows.caches,
		"hives": discoveries.hollows.hives,
		"cache_boxes": discoveries.hollows.boxes,
		"nectars": discoveries.hollows.hearts,
		"copper": paid_copper,
		"segments": centipede.segments.size(),
	}
	if survival != null:
		result.merge(survival.summary(self), true)
	run_finished.emit(did_win, result)

func _on_jaw_struck(ore_hit: bool):
	play_sfx("ore_bite" if ore_hit else "rock_bite")

func _on_excavated(source: String, opened: Array):
	if survival != null:
		survival.map.excavate(opened)
		if source == "pursuit": return
	# 夹层崩塌只展开景物，不再为整间岩室结算一遍矿石和经验。
	if source == Discoveries.COLLAPSE:
		return
	discoveries.excavated(cave, opened, elapsed)
	if source == "four_seals":
		discoveries.hollows.clear_arena()
		return
	discoveries.hollows.excavated(cave, opened, elapsed)
	walls_broken += opened.size()
	if walls_broken >= 4:
		_trigger_story("first_wall_break", false)
	var step_stride := maxi(1, int(ceil(float(opened.size()) / 12.0)))
	for i in range(0, opened.size(), step_stride):
		var item: Dictionary = opened[i]
		var cell: Vector2i = item.cell
		var pos := cave.cell_center(cell)
		var is_ore := bool(item.get("ore", false))
		if is_ore:
			spawn_gem(pos, 10 + (step_stride - 1) * 4, true)
		elif randf() < 0.42:
			spawn_gem(pos, 6 + (step_stride - 1) * 3, false)

func _on_terrain_vault_breached(_vault_id: String, pos: Vector2):
	on_vault_breached({"title": "隐藏标本密室", "pos": pos})

func on_vault_breached(vault: Dictionary):
	announce("破壁成功！打开了「%s」——内藏标本进化箱！" % str(vault.get("title", "密室")), 4.5)
	shake(0.5)
	play_sfx("rock")
	_trigger_story("first_vault_breach", false)

func _on_alarm_crystal_broken(_site_id: String, pos: Vector2):
	announce("警报晶腔 · 中心有回血蜜晶，小心巡检队包围！", 4.5)
	shake(0.45)
	enemy_mgr.trigger_alarm_swarm(15.0, self, pos)
	spawn_gem(pos, 0, false, true)
	for k in 16:
		var a := TAU * float(k) / 16.0
		spawn_gem(pos + Vector2.from_angle(a) * randf_range(24.0, 88.0), 16, k % 3 == 0)

func spawn_gem(pos: Vector2, xp_val: int, is_copper: bool = false, is_heal: bool = false):
	var copper := maxi(1, int(round(float(xp_val) * 0.25 * float(centipede.stats.get("copper_bonus", 1.0))))) if is_copper else 0
	# 同一小片地面的同类奖励就近合并，保留经验与铜币，治疗蜜晶单独拾取。
	if hunt != null and gems.size() >= 30 and not is_heal:
		for i in range(gems.size() - 1, maxi(-1, gems.size() - 92), -1):
			var prev := gems[i]
			if prev.magnetized or prev.heal > 0 or (prev.copper > 0) != is_copper:
				continue
			if Vector2(prev.pos).distance_squared_to(pos) < 48.0 ** 2:
				prev.xp += xp_val
				prev.copper += copper
				return
	if gems.size() >= 260:
		gems.pop_front()
	gems.append({
		"pos": pos,
		"born": elapsed,
		"xp": xp_val,
		"copper": copper,
		"heal": 28.0 if is_heal else 0.0,
		"magnetized": false,
		"bob": randf() * TAU,
	})

func _update_gems(dt: float):
	var mag_r := float(centipede.stats.get("magnet", 120.0))
	var mag_r2 := mag_r * mag_r
	var seg_mag_r := 88.0 * (mag_r / 120.0)
	var seg_mag_r2 := seg_mag_r * seg_mag_r
	var seg_pts: Array = centipede.segment_positions
	var i := gems.size() - 1
	while i >= 0:
		var g: Dictionary = gems[i]
		g.bob = float(g.bob) + dt * 5.0
		var gpos := Vector2(g.pos)
		var target_pt: Vector2 = centipede.head
		var dvec := target_pt - gpos
		var d2 := dvec.length_squared()
		if d2 <= mag_r2:
			g.magnetized = true
		elif not g.magnetized:
			for sp: Vector2 in seg_pts:
				var sd2 := sp.distance_squared_to(gpos)
				if sd2 <= seg_mag_r2:
					g.magnetized = true
					target_pt = sp
					dvec = target_pt - gpos
					d2 = sd2
					break
		if g.magnetized:
			for sp: Vector2 in seg_pts:
				var sd2 := sp.distance_squared_to(gpos)
				if sd2 < d2:
					d2 = sd2
					target_pt = sp
					dvec = target_pt - gpos
			var dist := sqrt(maxf(d2, 0.001))
			gpos += (dvec / dist) * minf(dist, 580.0 * dt)
			g.pos = gpos
			d2 = (target_pt - gpos).length_squared()
		var collected := d2 <= 28.0 * 28.0 or centipede.head.distance_squared_to(gpos) <= 28.0 * 28.0
		if not collected and not seg_pts.is_empty():
			for sp: Vector2 in seg_pts:
				if sp.distance_squared_to(gpos) <= 28.0 * 28.0:
					collected = true
					break
		if collected:
			if int(g.xp) > 0:
				gain_xp(float(g.xp) * float(centipede.stats.get("xp_gain", 1.0)))
			if int(g.copper) > 0:
				copper_earned += int(g.copper)
			if float(g.heal) > 0.0:
				var before := centipede.hp
				centipede.heal(float(g.heal))
				var actual := roundi(centipede.hp - before)
				if actual > 0:
					add_floater(centipede.head + Vector2(0, -42), "+%d 生命" % actual, Color("#9affb0"), true)
			play_sfx("gem")
			gems.remove_at(i)
		i -= 1

func gain_xp(amount: float):
	xp += amount * (float(hunt.tide.values.global.gain) * 0.01 if hunt != null else 1.0)
	if survival != null:
		xp = minf(xp, xp_next * 2.0)
	if xp >= xp_next and elapsed >= next_choice_at and not paused and pending_choices.is_empty():
		xp -= xp_next
		next_choice_at = elapsed + (survival.choice_gap(level) if survival != null else CHOICE_GAPS[mini(level - 1, CHOICE_GAPS.size() - 1)])
		level += 1
		xp_next = survival.next_xp(level) if survival != null else 120.0 * level + 8.0 * level * level
		if level >= 6 and not cave.can_break_vault_gates:
			cave.can_break_vault_gates = true
			announce("蜕壳进阶（Lv.6）！冲刺现已可直接凿穿「古裂密室门」！", 4.5)
		pending_choices = build_level_choices()
		paused = true
		play_sfx("levelup")
		level_up_ready.emit(pending_choices)

func skill_config(id: String) -> Dictionary:
	if hunt != null and hunt.tide != null:
		var skills: Dictionary = hunt.tide.values.get("skills", {})
		if skills.has(id):
			return skills[id]
	return {}

func build_level_choices(reroll := false) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	# 1. 可直接超武蜕变的最高优先级
	for idx in centipede.evolvable_indices():
		var seg := centipede.segments[idx]
		var info := Catalog.weapon_info(str(seg.id))
		var evo_id := str(info.evolve_id)
		var evo := Catalog.evolution_info(evo_id)
		pool.append({
			"kind": "evolve",
			"segment_index": idx,
			"id": evo_id,
			"title": evo.name,
			"tag": "超武蜕变",
			"color": evo.color,
			"desc": str(evo.desc).trim_prefix("【蜕变超武】"),
			"weight": 10.0,
		})

	# 2. 已有武器升级
	var owned_ids := {}
	for item in centipede.segments:
		if owned_ids.has(item.id):
			continue
		owned_ids[item.id] = true
		var target := centipede.upgrade_target(item.id)
		if target >= 0 and centipede.can_receive_weapon(item.id):
			var seg := centipede.segments[target]
			var info := Catalog.weapon_info(str(seg.id))
			var next_lv := int(seg.level) + 1
			var tuned_base := float(skill_config(str(seg.id)).get("damage", float(info.damage)))
			var up_desc := Catalog.upgrade_description(seg.id, next_lv, tuned_base)
			if not centipede.auto_assembly:
				up_desc = "背包获得 1 级体节，叠到同名节后\n%s" % up_desc
			pool.append({
				"kind": "weapon",
				"id": seg.id,
				"title": "%s Lv.%d" % [info.name, next_lv] if centipede.auto_assembly else info.name,
				"tag": "%s · 强化" % Catalog.FAMILIES[info.family].name if centipede.auto_assembly else "同名体节 · 待装",
				"color": info.color,
				"desc": up_desc,
				"weight": 3.4,
			})

	# 3. 新增未拥有武器节
	if centipede.segments.size() < Catalog.MAX_SEGMENTS or not centipede.auto_assembly:
		for wid in Catalog.WEAPONS:
			if owned_ids.has(wid) or not centipede.can_receive_weapon(wid):
				continue
			var info := Catalog.weapon_info(wid)
			pool.append({
				"kind": "weapon",
				"id": wid,
				"title": info.name,
				"tag": "%s · 新体节" % Catalog.FAMILIES[info.family].name if centipede.auto_assembly else "新体节 · 待装",
				"color": info.color,
				"desc": info.desc,
				"weight": 2.4,
			})

	# 4. 被动升级 / 新被动
	for pid in Catalog.PASSIVES:
		var cur := int(centipede.passives.get(pid, 0))
		if cur >= Catalog.MAX_PASSIVE_LEVEL:
			continue
		if cur == 0 and centipede.passives.size() >= Catalog.MAX_PASSIVES:
			continue
		var pinfo := Catalog.passive_info(pid)
		pool.append({
			"kind": "passive",
			"id": pid,
			"title": "%s Lv.%d" % [pinfo.name, cur + 1],
			"tag": "基因被动",
			"color": pinfo.color,
			"desc": str(pinfo.desc).get_slice("（", 0).trim_suffix("。") + "。",
			"weight": 2.1,
		})

	# 5. 每种装配中的招式只入池一次，装备与主动分开升级。
	var selected := actives.selected(centipede)
	for seg in centipede.active_segments():
		var wid := str(seg.id)
		var rank := centipede.active_rank(wid)
		if rank >= Catalog.MAX_ACTIVE_LEVEL:
			continue
		var before := actives.stats(self, seg, rank)
		var after := actives.stats(self, seg, rank + 1)
		pool.append({
			"kind": "active", "id": wid, "icon_id": wid if str(seg.evolved).is_empty() else str(seg.evolved),
			"title": "%s Lv.%d" % [Catalog.active_name(seg), rank + 1], "tag": "右键 · 主动强化",
			"color": Color("#ffd276"), "desc": Catalog.active_desc(seg),
			"rank": rank, "before": before, "after": after,
			"weight": 4.2 if selected.id == wid else 2.0,
		})

	# 濒危时留出一张即时修复，仍可选择蜕变路线。
	if pool.size() < 3 or (not reroll and centipede.hp <= centipede.max_hp * 0.35):
		pool.append({"kind": "heal", "id": "nectar", "title": "髓液修复", "tag": "补给", "color": Color("#99ffba"), "desc": "立刻回复 45% 最大生命，并获得 25 铜币。", "weight": 1.0})

	if survival != null:
		return survival.links.draft(self, pool, reroll)
	return Draft.draw(centipede, pool, reroll)

func pick_level_choice(index: int) -> bool:
	if index < 0 or index >= pending_choices.size():
		return false
	var c := pending_choices[index]
	if c.kind == "weapon" and not centipede.can_receive_weapon(c.id):
		return false
	if c.kind == "active" and not centipede.upgrade_active(str(c.id)):
		return false
	pending_choices.clear()
	match c.kind:
		"evolve":
			var evo_id := centipede.evolve_segment(int(c.segment_index))
			if not evo_id.is_empty():
				_unlock_compendium("evolutions", evo_id)
				announce("超武蜕变成功 · 「%s」觉醒！" % str(c.title), 4.0)
				_trigger_story("first_evolution", false)
		"weapon":
			var received := centipede.receive_weapon(str(c.id))
			if received.action == "reserve":
				announce("「%s」已放入背包，按 E 挂载" % Catalog.weapon_info(c.id).name)
			elif received.action == "add":
				announce("新招式「%s」   滚轮切换 · 右键施放" % Catalog.active_name(received.segment), 3.2)
		"passive":
			centipede.add_passive(str(c.id))
		"active":
			announce("右键 · %s%s" % [c.title, "   " + Catalog.active_mastery(c.id) if centipede.active_rank(c.id) == 3 else ""], 2.6)
		"heal":
			centipede.heal(centipede.max_hp * 0.45)
			copper_earned += 25
	paused = false
	return true

func reroll_level_choices() -> bool:
	if rerolls_left <= 0 or pending_choices.is_empty():
		return false
	rerolls_left -= 1
	pending_choices = build_level_choices(true)
	level_up_ready.emit(pending_choices)
	return true

func _update_chests():
	for c in chests:
		if c.opened:
			continue
		if centipede.head.distance_to(c.pos) <= 84.0 and cave.wall_hit(centipede.head, c.pos, 0.0).is_empty():
			c.opened = true
			if c.has("vault_id"):
				for v in cave.vaults:
					if v.id == c.vault_id:
						v.looted = true
			if survival != null and c.get("elite",false):
				survival.elite_reward(self)
			else:
				_open_specimen_chest(c.get("gold", true) and not enemy_mgr.boss_spawned)
			break

func _open_specimen_chest(show_modal := true):
	var rewards: Array[String] = []
	var evolved_name := ""
	var evos := centipede.evolvable_indices()
	if not evos.is_empty():
		var idx := evos[0]
		var evo_id := centipede.evolve_segment(idx)
		if not evo_id.is_empty():
			_unlock_compendium("evolutions", evo_id)
			evolved_name = str(Catalog.evolution_info(evo_id).name)
			rewards.append("【超武蜕变】%s 觉醒！" % evolved_name)
			_trigger_story("first_evolution", false)
	# 额外随机升级 1~2 件体节 + 铜币爆发
	var upgrades_given := 0
	for i in centipede.segments.size():
		if upgrades_given >= (1 if not evolved_name.is_empty() else 2):
			break
		var seg := centipede.segments[i]
		if str(seg.get("evolved", "")).is_empty() and int(seg.level) < Catalog.MAX_WEAPON_LEVEL:
			seg.level = int(seg.level) + 1
			rewards.append("%s → Lv.%d" % [Catalog.weapon_display_name(seg), int(seg.level)])
			upgrades_given += 1
	if upgrades_given == 0 and evolved_name.is_empty():
		var all_ids := Catalog.WEAPONS.keys()
		var pick_id := str(all_ids[randi() % all_ids.size()])
		var res := centipede.receive_weapon(pick_id)
		if res.action == "full":
			rewards.append("额外髓液修复 +40 HP")
			centipede.heal(40.0)
		else:
			rewards.append(("已放入背包：%s" if res.action == "reserve" else "获取体节：%s") % Catalog.weapon_info(pick_id).name)
	var bonus_copper := randi_range(28, 45)
	copper_earned += bonus_copper
	rewards.append("+%d 铜币" % bonus_copper)
	centipede.heal(25.0)
	play_sfx("chest")
	if show_modal:
		paused = true
	else:
		announce("标本箱 · " + "   ".join(rewards), 3.6)
	chest_ready.emit({"rewards": rewards, "evolved": evolved_name, "modal": show_modal})

func _build_shop_offers() -> Array[Dictionary]:
	var available := Catalog.WEAPONS.keys().filter(centipede.can_receive_weapon)
	var w_pick := str(available.pick_random()) if not available.is_empty() else ""
	var w_info := Catalog.weapon_info(w_pick)
	var weapon_offer := {"id": "contraband_seg", "weapon_id": w_pick, "cost": 22,
		"title": "违禁体节 · %s" % w_info.get("name", "背包已满"), "disabled": w_pick.is_empty(),
		"desc": "获得武器节，附带 +20% 盘绕充能。" if centipede.auto_assembly else "武器节放入背包，附带 +20% 盘绕充能。"}
	return [
		weapon_offer,
		{"id": "amber_salve", "title": "纯化骨瓷髓液", "cost": 16, "desc": "立刻回满生命，且本局最大生命永久 +30。"},
		{"id": "specimen_crate", "title": "走私进化匣", "cost": 30, "desc": "立刻开启 1 只标本进化箱（优先触发超武蜕变！）。"},
	]

func buy_shop_offer(index: int) -> bool:
	if merchant_traded or index < 0 or index >= shop_offers.size():
		return false
	var offer := shop_offers[index]
	if offer.id == "contraband_seg" and not centipede.can_receive_weapon(offer.weapon_id):
		return false
	var cost := int(offer.cost)
	if copper_earned < cost:
		announce("铜币不足（需要 %d 铜币）" % cost, 2.2)
		return false
	copper_earned -= cost
	merchant_traded = true
	merchant_present = false
	paused = false
	match offer.id:
		"contraband_seg":
			centipede.receive_weapon(str(offer.weapon_id))
			centipede.add_coil_charge(20.0)
			announce("铃：「多谢惠顾，47 号——我先溜啦！」", 3.2)
		"amber_salve":
			centipede.salve_bonus += 30.0
			centipede.recompute_stats(true)
			announce("铃：「喝完快跑，09 号的脚步声近了！」", 3.2)
		"specimen_crate":
			_open_specimen_chest()
	play_sfx("chest")
	return true

func close_shop():
	paused = false

func hit_player(raw_damage: float, from_pos: Vector2, source := "other"):
	if raw_damage <= 0.0 or centipede.invuln_timer > 0.0 or centipede.hp <= 0.0:
		return
	var shield_before := centipede.temp_shield
	var remaining := centipede.absorb_shield(raw_damage)
	feedback.block(elapsed, shield_before - centipede.temp_shield)
	if remaining <= 0.0:
		centipede.invuln_timer = maxf(centipede.invuln_timer, 0.25)
		return
	var previous := centipede.hp
	var dealt := centipede.take_damage(remaining)
	if dealt > 0.0:
		if hunt != null:
			centipede.invuln_timer = hunt.tide.values.global.safe
			hunt.tide.record_hit(source, previous - centipede.hp)
		var dir := (centipede.head - from_pos).normalized()
		feedback.hurt(elapsed, previous, centipede.hp, -dir)
		visual_event.emit("hurt", {"strength": clampf(dealt / 26.0, 0.40, 0.94), "direction": dir})
		play_sfx("player_hit")

func damage_enemy(e: Dictionary, amount: float, source: String = "", knockback: float = 0.0, armor_mult: float = 1.0, show_number: bool = true, is_active_skill := false) -> bool:
	var attack_origin: Vector2 = centipede.head
	if last_attack_origin.is_finite():
		attack_origin = last_attack_origin
	elif weapons != null and not weapons.active_firing_segment.is_empty():
		for si in mini(centipede.segments.size(), centipede.segment_positions.size()):
			if is_same(centipede.segments[si], weapons.active_firing_segment):
				attack_origin = centipede.segment_positions[si]
				break
	last_attack_origin = Vector2.INF
	if not active or float(e.hp) <= 0.0 or e.get("away", false) or elapsed < float(e.get("ready_at", -1.0)):
		return false
	var dmg := weapons.reactions.mark(e, source, amount, self)
	# 毒伤与燃烧按经过的秒数累计，不保底扣血或掷暴击。
	var dot := source in ["venom_dot", "burn_dot"]
	var is_crit := not dot and source not in ["reaction", "puddle_shock"] and randf() < float(centipede.stats.get("crit", 0.06))
	if is_crit:
		dmg *= 1.85
		if source == "blood_corridor":
			weapons._spawn_bone_shatter(e.pos, amount * 0.50, Catalog.EVOLUTIONS.blood_corridor.color)
	var eff_armor := float(e.get("front_armor", 0.0))
	var exposed: bool = float(e.get("armor_shred", 0.0)) > 0.0 or e.get("state", "") == "stun"
	if exposed:
		eff_armor = 0.0
	var flank_broken := false
	if eff_armor > 0.0:
		var facing_dir := Vector2.from_angle(float(e.get("angle", 0.0)))
		var dist_vec := attack_origin - Vector2(e.pos)
		var to_attacker := dist_vec.normalized() if dist_vec.length_squared() > 0.001 else (centipede.head - Vector2(e.pos)).normalized()
		var flank_hit := facing_dir.dot(to_attacker) <= 0.30
		if not dot and (armor_mult > 1.1 or flank_hit):
			flank_broken = true
			e.armor_shred = maxf(float(e.get("armor_shred", 0.0)), 3.0)
			dmg *= 1.20
			if e.tier != "fodder" or armor_mult >= 1.25:
				trigger_hitstop(0.036)
			if elapsed - float(e.get("shred_note_at", -10.0)) >= 0.90:
				e.shred_note_at = elapsed
				add_floater(Vector2(e.pos) + Vector2(0, -float(e.radius) - 12.0), "破盾!", Color("#ffd878"))
		else:
			dmg *= (1.0 - eff_armor * 0.65)
	# 基础防御和正面甲壳分开结算。破甲当击即生效，冲刺碎柱始终有效。
	if not exposed and not flank_broken and source != "shatter":
		dmg *= 100.0 / (100.0 + float(e.get("defense", 0.0)))
	if float(e.get("ward_hp", 0.0)) > 0.0:
		dmg *= 0.40
	var vuln := float(e.get("vuln_mult", 1.0))
	if e.has("moth_until") and e.moth_until>elapsed: vuln=maxf(vuln,1.45)
	if float(e.get("wasp_mark", 0.0)) > 0.0:
		vuln *= 1.15
	if vuln > 1.01:
		dmg *= vuln
	if hunt != null:
		var mult_key := "active_power" if is_active_skill else "power"
		dmg *= float(hunt.tide.values.global.get(mult_key, hunt.tide.values.global.power)) * 0.01
	if survival != null:
		if source != "breakthrough":
			dmg *= survival.links.power
		if e.has("carapace"):
			dmg = survival.pierce(self,e,dmg,source,dot,is_active_skill)
	dmg = maxf(0.0 if dot else 1.0, dmg)
	# 渊喉仅在本次合口完成减伤结算后检查剩余血量。吐骨和普攻不触发。
	if source=="graft_swallow" and e.tier=="fodder" and not e.has("prey") and e.hp-dmg<e.max_hp*0.25:
		dmg=maxf(dmg,e.hp)
	e.hp = float(e.hp) - dmg
	if not dot:
		e.flash = 1.0
	# 电系攻击命中水洼中的敌人时触发环境水洼感电涟漪
	if not dot and source != "puddle_shock" and source in ARC_SOURCES and cave != null and ("wet_pools" in cave):
		for pool: Dictionary in cave.wet_pools:
			if elapsed >= float(pool.get("cd_until", -10.0)) and Vector2(e.pos).distance_squared_to(pool.pos) <= (float(pool.radius) + float(e.radius)) ** 2:
				_trigger_wet_pool_conduction(pool, dmg * 0.48)
				break
	# 跳字显示：靶场遵守开关；正式局对暴击、主动招式、元素反应、破防及高威命中正常显示（带防刷屏节流）
	var want_num := false
	if not dot and source != "shatter":
		if hunt == null:
			want_num = show_number
		else:
			var heavy_hit: bool = is_crit or is_active_skill or source in ["reaction", "puddle_shock"] or vuln > 1.15 or flank_broken
			var notable_hit: bool = show_number and (dmg >= 38.0 or dmg >= float(e.max_hp) * 0.34 or str(e.get("tier", "")) in ["elite", "guardian", "boss"])
			if heavy_hit or notable_hit:
				if elapsed - _num_window_at > 0.14:
					_num_window_at = elapsed
					_num_window_count = 0
				var per_cd := elapsed - float(e.get("num_at", -10.0)) >= (0.04 if heavy_hit else 0.16)
				if per_cd and (_num_window_count < 14 or is_crit):
					want_num = true
					_num_window_count += 1
					e.num_at = elapsed
	if want_num:
		var num_col := Color("#7ce8ff") if source == "puddle_shock" else (Color("#ffb25c") if (vuln > 1.15 or is_active_skill) else (Color("#ffe47a") if is_crit else Color("#f4efe4")))
		add_floater(Vector2(e.pos) + Vector2(randf_range(-10, 10), -float(e.radius)),
			"%d%s" % [int(round(dmg)), "!" if (is_crit or vuln > 1.15 or is_active_skill) else ""],
			num_col)
		if e.hp <= 0.0 and e.get("xp", 0) > 0:
			floaters.back().above_drop = true
	if knockback > 0.0 and e.tier != "boss" and not e.has("shrine") and float(e.pinned_timer) <= 0.0:
		var push_axis := (Vector2(e.pos) - attack_origin).normalized()
		if push_axis.is_zero_approx():
			push_axis = (Vector2(e.pos) - centipede.head).normalized()
		var push := push_axis * knockback * 0.14
		e.pos = cave.move(e.pos, Vector2(e.pos) + push, float(e.radius)) if cave != null else (Vector2(e.pos) + push)
		enemy_mgr.sync_displacement(e)
	if float(e.hp) <= 0.0:
		if is_active_skill and not e.has("shrine"):
			actives.recover(self)
		_on_enemy_died(e)
		return true
	return false

func _on_enemy_died(e: Dictionary):
	var ekind := str(e.get("kind", ""))
	if not ekind.is_empty() and ekind != "seal":
		_unlock_compendium("enemies", ekind)
	if e.has("shrine"):
		trigger_hitstop(0.045)
		hunt.killed(self, e)
		return
	kills += 1
	feedback.killed(elapsed)
	centipede.add_coil_charge(4.2 if e.tier == "elite" else 1.4)
	if e.xp > 0 or e.copper > 0:
		var has_coin: bool = e.copper > 0 and (e.tier in ["elite", "boss"] or e.uid % 5 == 0)
		if e.xp > 0 or has_coin:
			spawn_gem(e.pos, int(e.xp), has_coin)
	if e.tier == "elite":
		chests.append({"pos": e.pos, "opened": false, "gold": false, "elite":true})
	elif randf() < (float(hunt.tide.values.global.medicine) * 0.01 if hunt != null else 0.035):
		if survival == null or survival.can_drop_heal(self):
			spawn_gem(e.pos + Vector2(12, 0), 0, false, true)
	enemy_mgr.on_enemy_killed(e, self)
	play_sfx("kill")

func damage_enemies_in_radius(center: Vector2, radius: float, damage: float, source: String, knockback: float = 0.0, _ignored: bool = false):
	var custom_origin := last_attack_origin
	enemy_mgr.damage_pins_in_radius(center, radius, damage, self)
	for e in enemy_mgr.enemies:
		if float(e.hp) <= 0.0 or e.get("away", false):
			continue
		var rr := radius + float(e.radius)
		if Vector2(e.pos).distance_squared_to(center) <= rr * rr:
			last_attack_origin = custom_origin if custom_origin.is_finite() else center
			damage_enemy(e, damage, source, knockback, 1.0)
	last_attack_origin = Vector2.INF

func damage_enemies_in_arc(origin: Vector2, dir: Vector2, radius: float, half_angle: float, damage: float, source: String, knockback: float, armor_mult: float):
	var custom_origin := last_attack_origin
	enemy_mgr.damage_pins_in_radius(origin + dir.normalized() * (radius * 0.45), radius * 0.72, damage * 1.25, self)
	var dn := dir.normalized()
	for e in enemy_mgr.enemies:
		if float(e.hp) <= 0.0:
			continue
		var dvec := Vector2(e.pos) - origin
		var dist := dvec.length()
		if dist <= radius + float(e.radius):
			if dist < 24.0 or absf(dn.angle_to(dvec / maxf(dist, 0.001))) <= half_angle:
				last_attack_origin = custom_origin if custom_origin.is_finite() else origin
				damage_enemy(e, damage, source, knockback, armor_mult)
	last_attack_origin = Vector2.INF

func clear_enemy_bullets_in_radius(center: Vector2, radius: float) -> int:
	var cleared := 0
	var i := enemy_mgr.enemy_bullets.size() - 1
	while i >= 0:
		if Vector2(enemy_mgr.enemy_bullets[i].pos).distance_to(center) <= radius:
			enemy_mgr.enemy_bullets.remove_at(i)
			cleared += 1
		i -= 1
	return cleared

func clear_enemy_bullets_in_arc(origin: Vector2, dir: Vector2, radius: float, half_angle: float) -> int:
	var cleared := 0
	var dn := dir.normalized()
	var i := enemy_mgr.enemy_bullets.size() - 1
	while i >= 0:
		var dvec := Vector2(enemy_mgr.enemy_bullets[i].pos) - origin
		var dist := dvec.length()
		if dist <= radius and (dist < 24.0 or absf(dn.angle_to(dvec / maxf(dist, 0.001))) <= half_angle):
			enemy_mgr.enemy_bullets.remove_at(i)
			cleared += 1
		i -= 1
	return cleared

func find_target(from: Vector2, max_range: float, prioritize_elite: bool) -> Dictionary:
	return find_target_excluding(from, max_range, {}, prioritize_elite)

func find_target_excluding(from: Vector2, max_range: float, exclude: Dictionary, prioritize_elite: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var best_score := INF
	var r2 := max_range * max_range
	var self_def_r2 := 175.0 * 175.0
	var head_pos: Vector2 = centipede.head if centipede != null else from
	for e in enemy_mgr.enemies:
		if float(e.hp) <= 0.0 or exclude.has(e.uid) or e.get("away", false) or elapsed < float(e.get("ready_at", -1.0)):
			continue
		var d2 := Vector2(e.pos).distance_squared_to(from)
		if d2 > r2:
			continue
		var score := d2
		if e.has("shrine"):
			score *= 0.22 if e.tier == "seal" else (0.32 if prioritize_elite else 0.65)
		elif Vector2(e.pos).distance_squared_to(head_pos) <= self_def_r2 or d2 <= self_def_r2:
			score *= 0.12 if e.tier == "disruptor" else 0.18
		elif prioritize_elite and e.tier in ["elite", "boss"]:
			score *= 0.20
		if score < best_score:
			best_score = score
			best = e
	return best

func enemies_in_radius(center: Vector2, radius: float) -> Array:
	var out := []
	for e in enemy_mgr.enemies:
		if float(e.hp) <= 0.0:
			continue
		var rr := radius + float(e.radius)
		if Vector2(e.pos).distance_squared_to(center) <= rr * rr:
			out.append(e)
	return out

func enemies_along_segment(a: Vector2, b: Vector2, width: float) -> Array:
	var out := []
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.001)
	# 同一帧会有上百条短弹道。先用能包住线段与端帽的圆快速排除远处目标，
	# 贴近弹道时继续用原始投影检测、目标半径与穿透次序。保留亚像素余量。
	var center := a + ab * 0.5
	var reach := width + 0.5 * sqrt(len2) + 0.25
	for e: Dictionary in enemy_mgr.enemies:
		var pos: Vector2 = e.pos
		var radius := float(e.radius)
		var limit := reach + radius
		if pos.distance_squared_to(center) > limit * limit or float(e.hp) <= 0.0 or e.get("away", false):
			continue
		var t := clampf((pos - a).dot(ab) / len2, 0.0, 1.0)
		var proj := a + ab * t
		var rr := width + radius
		if pos.distance_squared_to(proj) <= rr * rr:
			out.append(e)
	if out.size() > 1:
		out.sort_custom(func(first, second): return ab.dot(first.pos) < ab.dot(second.pos))
	return out

func add_floater(pos: Vector2, text: String, color: Color, player_feedback := false):
	if floaters.size() > 64:
		floaters.pop_front()
	var is_tactical := player_feedback or not text[0].is_valid_int()
	var dur := 0.86 if is_tactical else 0.58
	floaters.append({"pos": pos, "text": text, "color": color, "player_feedback": player_feedback, "life": dur, "max_life": dur})

func _update_floaters_and_sonar(dt: float):
	if hunt != null and survival == null and sonar_until > elapsed:
		_sync_sonar_target()
	var i := floaters.size() - 1
	while i >= 0:
		floaters[i].life = float(floaters[i].life) - dt
		floaters[i].pos = Vector2(floaters[i].pos) + Vector2(0, -34.0 * dt)
		if float(floaters[i].life) <= 0.0:
			floaters.remove_at(i)
		i -= 1
	var j := sonar_waves.size() - 1
	while j >= 0:
		var sw := sonar_waves[j]
		sw.life = float(sw.life) - dt
		sw.radius = lerpf(float(sw.max_radius), 24.0, maxf(0.0, float(sw.life) / float(sw.max_life)))
		if float(sw.life) <= 0.0:
			sonar_waves.remove_at(j)
		j -= 1
