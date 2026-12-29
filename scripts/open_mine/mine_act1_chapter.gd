extends "res://scripts/open_mine/mine_p1_chapter.gd"

const IRONBACK_FIELDS := ["pos","hp","angle","attack_clock","emerging","recover","windup",
	"charge","charge_dir","charge_hit","knock","charge_organs"]

var ironback := {}

func _init(owner, local: Dictionary = {}, profile: Dictionary = {}):
	super(owner,local,profile)
	_update_exit_locks()
	for structure: Dictionary in r.cave.spec.gates:
		if events.get(structure.id,{}).get("phase") == "open": r.cave.unlock_gate(structure.id)

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	if not ironback.is_empty() and ironback.hp > 0.0:
		var state: Dictionary = saved.events.get("ironback",{}).duplicate()
		var actor := {}
		for field: String in IRONBACK_FIELDS:
			if ironback.has(field): actor[field] = ironback[field]
		state.actor = actor
		state.warnings = r.warnings.filter(func(warning): return warning.owner == ironback.uid)
		saved.events.ironback = state
	return saved

func restore_field():
	for id: String in r.cave.spec.get("beacons",[]):
		if beacon_lit(id): _light_beacon(r.cave.site_by_id(id),false)
	var record: Dictionary = events.get("ironback",{})
	if record.has("actor"):
		_spawn_ironback(record.get("count",1),record.actor,record.get("warnings",[]))
		record.erase("actor")
		record.erase("warnings")

func scan_group_label(point: Dictionary, site: Dictionary) -> String:
	if r.cave.spec.ore_lodes.has(point.id) or point.id == "seam_first": return "铜矿脉"
	if site.get("kind") == "beacon": return "照明信标"
	if site.get("kind") == "guard_room": return "守井精英"
	if site.get("kind") == "breakwall": return "古裂岩门"
	return super.scan_group_label(point,site)

func _site_can_echo(site: Dictionary) -> bool:
	if not super._site_can_echo(site): return false
	var required_gate: String = site.get("requires_gate","")
	if not required_gate.is_empty() and not r.cave.open_gates.has(required_gate): return false
	var required_goal: String = site.get("requires_objective","")
	if not required_goal.is_empty() and not r.objective_received(required_goal): return false
	match site.kind:
		"beacon": return not beacon_lit(site.id)
		"breakwall": return not breakwall_open()
		"blast_core","seam": return not events.has(site.id)
		"blast_gate": return events.get(site.id,{}).get("phase","") not in ["armed","open"]
		"collapse": return not r.cave.collapse_sealed
		"pillar": return events.get(site.id,{}).get("phase","") != "broken"
		"guard_room": return not warden_defeated() if site.id == "acid_warden" else events.get(site.id,{}).get("phase","") != "defeated"
	return true

func heartbeat_interval() -> float:
	return 0.0

func molt_choices(id: String) -> Array:
	return r.cave.site_by_id(id).get("choices",[]).filter(func(weapon): return weapon in r.cave.spec.weapon_pool)

func molt_rank(_id: String) -> int:
	return r.cave.spec.molt_rank

func can_buy(id: String) -> bool:
	if id == "acid" and (r.district == 0 or acid_level >= 1): return false
	return super.can_buy(id)

func _acid_upgraded(_level: int):
	refresh_goals("凿穿白壳硬岩")

func _molt_awarded(_id: String, weapon: String):
	if refresh_goals(r.gear_name(weapon)): return
	var detail: String = r.gear_name(weapon)
	if weapon == "blade" and r.lv("lance") > 0: detail += " · 按 E 将环刃装在骨矛旁，再选这组联动"
	r.show_handoff("破封古代遗蜕",detail)

func _on_station_restored(site: Dictionary):
	r.show_handoff(site.title,"矿站通电 · 复活点已更新")

func action_for(site: Dictionary) -> String:
	match site.get("kind",""):
		"beacon":
			return "校准照明信标" if can_calibrate(site) else ""
		"shaft":
			return "钻穿升降井" if not shaft_site().is_empty() else ""
		"breakwall","guard_room":
			return ""
	return super.action_for(site)

func detail_for(site: Dictionary) -> String:
	match site.get("kind",""):
		"camp":
			return "短按 F 查看补给与升降井，长按 F 卸铜入库。"
		"station":
			if repaired(site.id): return "补满血量和体力，可卸矿或乘矿车回营。踏入后设为复活点。"
			return "长按 F 修复需 %d 铜，可用随身和安全库铜矿。通电后成为复活点。" % P1_REPAIR[site.id]
		"beacon":
			return "照明已启用。" if beacon_lit(site.id) else "长按 F 校准。两处照明齐备后，东翼守井闸将开启。"
		"breakwall":
			return "墙后的藏室已经打开。" if breakwall_open() else r.cave.gate("ancient_gate").hint
		"guard_room":
			return "守井精英已击败，挖通东北侧的升降井。" if warden_defeated() else "酸甲巨虫盘踞在井口。"
		"shaft":
			return "升降井已经接通。" if stage_cleared() else "按主线完成关卡目标后，可挖通井口。"
	return super.detail_for(site)

func _current_objective() -> Dictionary:
	for task: Dictionary in r.cave.spec.objectives:
		if not r.objective_received(task.id): return task
	return {}

func task_followup(id: String) -> Dictionary:
	if not r.cave.spec.objectives.any(func(task): return task.id == id): return {}
	return super.task_followup(id) if not _current_objective().is_empty() or not r.cave.spec.get("shaft","").is_empty() else {}

func lead() -> Dictionary:
	var task := _current_objective()
	if task.is_empty():
		return {"title":"本关已完成","detail":"回营使用升降井选层，也可以继续探索。"}
	var title: String = task.title
	var detail: String = task.detail
	match task.kind:
		"deposit": title = ExpeditionText.text("带回铜矿 · %d / %d") % [mini(deposited,task.amount),task.amount]
		"acid":
			if r.bag.acid > 0:
				detail = "回营地短按 F 打开补给，选择「溶酸腺体」。" if r.combat_overhaul else "回营地用预留的酸囊和 10 铜学习溶酸。"
			elif r.combat_overhaul and _acid_sac_position().is_finite():
				detail = "等酸池退去，靠近金色标记后长按 F 取酸囊。"
			elif _inspect_white_shell_first():
				detail = "沿矿轨向东，查看挡住矿道的白壳硬岩。"
			elif r.combat_overhaul and r.pos.x > Land.CAMP.x and not r.at_camp():
				detail = "沿铁轨退回营地，往西跟着绿色酸痕找虫巢。清巢后长按 F 取酸囊。"
		"beacons":
			title = ExpeditionText.text("点亮东翼 · %d / 2") % beacon_count()
		"shaft":
			if r.district == 1 and warden_defeated(): detail = "守井精英已击败。挖通升降井并长按 F。"
	return {"title":title,"detail":detail}

func objective_position() -> Vector2:
	var task := _current_objective()
	if task.is_empty(): return Vector2.INF
	var next_site: String = task.get("site","camp")
	match task.kind:
		"deposit": next_site = r.last_dock
		"acid":
			if r.bag.acid > 0: next_site = "camp"
			elif _inspect_white_shell_first(): return r.cave.spec.white_shell_approach
			else:
				var sac := _acid_sac_position()
				if sac.is_finite(): return sac
		"beacons":
			var nearest := INF
			for id: String in r.cave.spec.beacons:
				if beacon_lit(id): continue
				var distance: float = r.pos.distance_squared_to(r.cave.site_by_id(id).pos)
				if distance >= nearest: continue
				nearest = distance
				next_site = id
		"shaft":
			if r.district == 1 and not warden_defeated(): next_site = "acid_warden"
	return r.cave.site_by_id(next_site).get("pos",Vector2.INF)

func _acid_sac_position() -> Vector2:
	for item: Dictionary in r.finds:
		if item.kind == "acid": return item.pos
	return Vector2.INF

func _inspect_white_shell_first() -> bool:
	return not events.has("white_shell_seen") and not r.charted_sites.has("nest_west") \
		and (not r.combat_overhaul or not _acid_sac_position().is_finite())

func discover_white_shell():
	if events.has("white_shell_seen"): return
	events.white_shell_seen = {"phase":"discovered"}
	r.checkpoint_due = true
	if r.combat_overhaul:
		r.report_task("progress", "白壳硬岩", "需要一级溶酸。")
	else:
		r.announce("白壳硬岩挡住去路 · 沿西侧绿色酸痕找虫巢",4.0)

func refresh_goals(detail: String = "") -> bool:
	var advanced := false
	for task: Dictionary in r.cave.spec.objectives:
		if r.objective_received(task.id): continue
		if not _condition_met(task): break
		r.complete_objective(task.id,task.title,detail if not detail.is_empty() else _reward_text(task),task.xp,task.get("points",0))
		advanced = true
		detail = ""
	_update_exit_locks()
	return advanced

func _condition_met(task: Dictionary) -> bool:
	match task.kind:
		"relic": return claimed(task.site)
		"deposit": return deposited >= task.amount
		"acid": return acid_level >= task.tier
		"beacons": return beacon_count() == r.cave.spec.beacons.size()
		"shaft": return stage_cleared()
	return false

func _reward_text(task: Dictionary) -> String:
	match task.kind:
		"relic": return "装备已取得"
		"deposit": return "铜矿已入库"
		"beacons": return "守井闸已开启"
		"shaft": return "升降井已接通"
	return "岩层通行已解锁"

func _update_exit_locks():
	if r.district == 0 and claimed("molt_first") and deposited >= 15: r.cave.unlock_gate("pit_plug")
	if r.district == 1 and warden_defeated(): r.cave.unlock_gate("acid_plug")

func shaft_site() -> Dictionary:
	if stage_cleared(): return {}
	var task := _current_objective()
	if task.get("kind") != "shaft": return {}
	if r.district == 1 and not warden_defeated(): return {}
	var site: Dictionary = r.cave.site_by_id(r.cave.spec.shaft)
	if not r.site_in_reach(site,104.0) or r.cave.wall_blocked(site.pos,7.0): return {}
	return site

func stage_cleared() -> bool:
	return events.get(r.cave.spec.shaft,{}).get("phase") == "open"

func finish_shaft() -> bool:
	var site := shaft_site()
	if site.is_empty(): return false
	events[site.id] = {"phase":"open","reward_committed":true}
	milestones["complete:" + r.stage_id()] = true
	milestones["unlocked:" + r.cave.spec.next_stage] = true
	refresh_goals()
	return true

func can_calibrate(site: Dictionary) -> bool:
	return (r.district == 1 and acid_level >= 1 and site.get("id") in r.cave.spec.beacons
		and not beacon_lit(site.id) and r.site_in_reach(site))

func beacon_lit(id: String) -> bool:
	return events.get(id,{}).get("phase") == "lit"

func beacon_count() -> int:
	var count := 0
	for id: String in r.cave.spec.get("beacons",[]): count += int(beacon_lit(id))
	return count

func calibrate_beacon(site: Dictionary) -> bool:
	if not can_calibrate(site): return false
	events[site.id] = {"phase":"lit","lit_at":r.elapsed}
	_light_beacon(site,true)
	if beacon_count() == r.cave.spec.beacons.size():
		r.cave.unlock_gate("east_guard_gate","beacon")
		events.east_guard_gate = {"phase":"open"}
		refresh_goals("东翼通电 · 守井闸已开启")
	else:
		r.show_handoff(site.title,"照明已启用 · %d/2" % beacon_count())
	r.checkpoint_due = true
	return true

func _light_beacon(site: Dictionary, discover: bool):
	r.jobs.lamps[site.id] = site.pos
	r.jobs.lit_revision += 1
	if not discover: return
	var at: Vector2 = site.pos
	var reach: float = r.mine_lamp_radius()
	var tile := Vector2i((at / Land.SURVEY).floor())
	var span := ceili(reach / Land.SURVEY)
	for y in range(-span, span+1):
		for x in range(-span, span+1):
			var id := tile + Vector2i(x,y)
			var position := (Vector2(id) + Vector2(.5,.5)) * Land.SURVEY
			if not r.cave.bounds.has_point(position) or at.distance_squared_to(position) > reach*reach: continue
			var hit: Dictionary = r.cave.wall_hit(at,position)
			if not hit.is_empty(): continue
			if r.survey.get(id,-1) == 0: continue
			r.survey[id] = 0
			r.surveyed.emit(id,0)
	r.emit_fx("ring",at,Vector2.ZERO,115.0,Color("#a3eede"),.68)
	r.sound_events.append({"kind":"supply","pos":at})

func warden_defeated() -> bool:
	return events.get("acid_warden",{}).get("phase") == "defeated"

func defeat_warden():
	if warden_defeated(): return
	events.acid_warden = {"phase":"defeated"}
	_update_exit_locks()
	r.announce("酸甲巨虫已击败 · 挖通东北井口",3.4)
	r.checkpoint_due = true

func record_clear(site: Dictionary, at: Vector2):
	if site.get("id") != "nest_west" or events.get(site.id,{}).get("cleared",false): return
	events[site.id] = {"cleared":true}
	var drop: Vector2 = r.cave.safe_position(at,8.0) if r.cave.wall_blocked(at,8.0) else at
	r.finds.append({"kind":"acid","pos":drop,"work_id":"find_%d" % r.mint_item()})
	r.spawn_pod(drop)
	r.announce("酸甲虫巢已清理 · 长按 F 剥离完整酸囊",4.0)

func breakwall_open() -> bool:
	return events.get("ancient_gate",{}).get("phase") == "open"

func breakwall_hint() -> Dictionary:
	var side: Dictionary = r.cave.spec.get("breakwall",{})
	if side.is_empty() or breakwall_open(): return {}
	var site: Dictionary = r.cave.site_by_id(side.site)
	if r.pos.distance_squared_to(site.pos) > 520.0 ** 2: return {}
	var message: String = r.cave.gate(side.gate).hint
	var delay := ironback_wait()
	if delay > 0.0:
		message = ExpeditionText.text("另一只铁背 %d 秒后出现。") % ceili(delay)
	return {"title":ExpeditionText.text("附近支线 · 引怪破壁"),"detail":ExpeditionText.text(message)}

func ironback_wait() -> float:
	return maxf(0.0,float(events.get("ironback",{}).get("replace_at",0.0))-r.elapsed)

func tick_ironback():
	var side: Dictionary = r.cave.spec.get("breakwall",{})
	if side.is_empty() or breakwall_open() or not ironback.is_empty(): return
	var record: Dictionary = events.get("ironback",{})
	if record.is_empty() and r.pos.distance_squared_to(side.spawn) > 580.0 ** 2: return
	if ironback_wait() > 0.0: return
	var count: int = record.get("count",0)+1
	events.ironback = {"count":count,"phase":"live"}
	_spawn_ironback(count)
	r.checkpoint_due = true

func _spawn_ironback(count: int, saved: Dictionary = {}, saved_warnings: Array = []):
	var side: Dictionary = r.cave.spec.breakwall
	var armor: Dictionary = side.armor
	var at: Vector2 = saved.get("pos",side.spawn)
	if r.cave.wall_blocked(at,30.0): at = r.cave.safe_position(at,30.0)
	ironback = r.spawn_enemy("guard",false,0,true,at)
	r._assign_first_room_skill(ironback,"stone_charge")
	ironback.merge({"act1_ironback":side.actor_id,"spawn_count":count,"mine_breach":true,
		"mine_post":side.spawn,"rig_raider":false,"max_hp":armor.hp,"hp":armor.hp,"damage":13.0,"speed":94.0,
		"charge_speed":armor.charge_speed,"charge_damage":21.0,"charge_windup":armor.charge_windup,"charge_recovery":1.2,
		"charge_organs":{},"attack_clock":.42,"emerging":.32,"species":"beetle","title":"铁背重甲",
		"frontal_armor":true,"front_damage_factor":armor.front_damage_factor},true)
	ironback.merge(saved,true)
	if r.combat_overhaul:
		var scale: Vector2 = r.mine_enemy_scale()
		ironback.damage = 13.0 * scale.y
		ironback.charge_damage = 21.0 * scale.y
	ironback.pos = at
	for entry: Dictionary in saved_warnings:
		var warning := entry.duplicate()
		warning.owner = ironback.uid
		r.warnings.append(warning)

func ironback_killed(enemy: Dictionary):
	if enemy.get("spawn_count") == 1:
		var prize: Dictionary = r.cave.spec.breakwall.first_kill
		if r.reward_once("ironback:first_kill",prize.xp):
			r.add_loot(enemy.pos,prize.copper,"ore")
	ironback = {}
	var state := {"count":enemy.spawn_count,"phase":"done"}
	if not breakwall_open():
		state.merge({"phase":"waiting","replace_at":r.elapsed+r.cave.spec.breakwall.replace_seconds},true)
	events.ironback = state
	if not breakwall_open(): r.announce("古裂岩门仍封闭 · 30 秒后会有铁背补位",3.8)
	r.checkpoint_due = true

func ancient_gate_opened(source: String):
	if breakwall_open(): return
	var side: Dictionary = r.cave.spec.breakwall
	events[side.gate] = {"phase":"open","source":source,"reward_committed":true}
	var at: Vector2 = r.cave.site_by_id(side.vault).pos
	r.finds.append({"kind":side.reward.weapon,"rank":side.reward.rank,"pos":at})
	r.complete_objective(side.id,"引怪破壁","%s · %d 阶" % [r.gear_name(side.reward.weapon),side.reward.rank],side.reward.xp)
	r.emit_fx("burst",r.cave.mining_surface,Vector2.ZERO,116.0,Color("#ffd695"),.62)
