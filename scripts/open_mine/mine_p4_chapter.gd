extends "res://scripts/open_mine/mine_p3_chapter.gd"

const Act2 = preload("res://scripts/open_mine/mine_act2_stages.gd")
const Act2Encounters = preload("res://scripts/open_mine/mine_p4_encounters.gd")
const OVERCLOCK_MULTIPLIER := 1.20
const OVERCLOCK_SALVAGE := 56

func _make_encounters(owner, state: Dictionary) -> Encounters:
	return Act2Encounters.new(owner,self,state)

func _act_two() -> bool:
	return r.cave.spec.act == 2

func finish_boss(actor: Dictionary):
	if not _act_two():
		super.finish_boss(actor)
		if r.district == 3:
			milestones["unlocked:" + Act2.IDS[0]] = true
			r.show_handoff("第一幕完成","第二幕与异变矿井已解锁")
		return
	events[r.cave.spec.boss_site] = {"phase":"defeated","reward_committed":true}
	milestones["complete:" + r.stage_id()] = true
	milestones.act2_complete = true
	r.reward_once("boss:" + r.cave.spec.boss_site,270,2)
	r.bag.overclock_core += 1
	r.bag.iron_marrow += 3
	r.bag.venom_gland += 2
	refresh_goals("第二幕通关 · 超频核心 ×1 · 熔铁 ×3 · 毒晶 ×2")
	r.checkpoint_due = true

func open_armory():
	if milestones.has("act2_armory"): return
	milestones.act2_armory = true
	r.note_codex("form:spider")
	r.show_handoff("军械库开放","回营可换蜘蛛形态，并保存配装")
	r.checkpoint_due = true

func _can_spend(cost: Dictionary, keep_tech := true) -> bool:
	for id: String in cost:
		var reserved := int(Act2.TECH_COST.get(id,0)) if keep_tech and acid_level < 3 else 0
		if int(r.bag.get(id,0)) - reserved < int(cost[id]): return false
	return true

func _spend(cost: Dictionary):
	for id: String in cost: r.bag[id] -= int(cost[id])

func can_buy(id: String) -> bool:
	if id == "heat":
		return (milestones.has("act2_armory") and milestones.has("root_tech_sample")
			and acid_level == 2 and r.at_camp() and _can_spend(Act2.TECH_COST,false))
	return super.can_buy(id)

func buy(id: String) -> bool:
	if id != "heat": return super.buy(id)
	if not can_buy(id): return false
	_spend(Act2.TECH_COST)
	abilities.acid = 3
	sync_abilities()
	refresh_goals("三级溶酸／热能已解锁 · 可凿穿玄武岩")
	r.checkpoint_due = true
	return true

func can_overclock(part: Dictionary, slot: int) -> bool:
	if not milestones.has("act2_armory") or r.weapon_level_cap < 5: return false
	var item := forge_item(part,slot)
	return (not item.is_empty() and int(item.get("rank",item.get("fusion_level",0))) == 4
		and (item.id in Catalog.ACTIVES or item.id in Catalog.FUSED) and _can_spend(Act2.OVERCLOCK_COST))

func overclock(part: Dictionary, slot: int) -> bool:
	if not can_overclock(part,slot): return false
	_spend(Act2.OVERCLOCK_COST)
	if slot >= 0:
		r.reserve[slot].rank = 5
	else:
		var index: int = r.body.parts.find(part)
		var integrity := float(part.hp) / float(part.max_hp)
		r.body.change_organ(index,part.id,5)
		part.hp = part.max_hp * integrity
		r._sync_attached_organs()
	r.checkpoint_due = true
	return true

func salvage_value(part: Dictionary, slot: int) -> int:
	var item := forge_item(part,slot)
	if int(item.get("rank",item.get("fusion_level",0))) == 5: return OVERCLOCK_SALVAGE
	return super.salvage_value(part,slot)

func can_calibrate(site: Dictionary) -> bool:
	if not _act_two(): return super.can_calibrate(site)
	return (site.get("id") in r.cave.spec.get("beacons",[]) and not beacon_lit(site.id)
		and r.site_in_reach(site))

func calibrate_beacon(site: Dictionary) -> bool:
	if not _act_two(): return super.calibrate_beacon(site)
	if not can_calibrate(site): return false
	events[site.id] = {"phase":"lit","lit_at":r.elapsed}
	_light_beacon(site,true)
	for relic: Dictionary in r.cave.sites:
		if relic.get("requires_beacon") == site.id: r.charted_sites[relic.id] = true
	var total: int = r.cave.spec.beacons.size()
	if beacon_count() == total:
		if r.cave.spec.has("drill_gate"): open_stage_gate(r.cave.spec.drill_gate,"purify")
		if r.cave.spec.has("boss_unlock_gate"): open_stage_gate(r.cave.spec.boss_unlock_gate,"purify")
		refresh_goals("净化网已连通")
	else:
		r.show_handoff(site.title,"孢雾已散 · %d/%d" % [beacon_count(),total])
	r.checkpoint_due = true
	return true

func hazard_active(hazard: Dictionary) -> bool:
	var id: String = hazard.get("site","")
	return id.is_empty() or (not beacon_lit(id) and not events.get(id,{}).has("sample"))

func hazard_strength(hazard: Dictionary) -> float:
	if not hazard_active(hazard): return 0.0
	if hazard.kind == "spores":
		return clampf(sin(r.elapsed*1.15 + float(Vector2(hazard.pos).y)*.013)*1.5 + .25,0.0,1.0)
	return .35 if hazard.kind == "lava" and acid_level >= 3 else 1.0

func molt_unsealed(site: Dictionary) -> bool:
	if site.has("requires_beacon") and not beacon_lit(site.requires_beacon): return false
	if site.has("requires_sample") and not events.get(site.requires_sample,{}).has("sample"): return false
	return not site.has("requires_clear") or events.get(site.requires_clear,{}).get("phase") == "defeated"

func molt_choices(id: String) -> Array:
	if not _act_two(): return super.molt_choices(id)
	var site: Dictionary = r.cave.site_by_id(id)
	return site.get("choices",[]).duplicate() if molt_unsealed(site) else []

func can_collect_seam(site: Dictionary) -> bool:
	return (site.get("kind") == "seam" and not events.get(site.id,{}).has("sample")
		and r.site_in_reach(site) and not r.cave.wall_blocked(site.pos,8.0))

func collect_seam(site: Dictionary) -> bool:
	if not can_collect_seam(site): return false
	var id: String = site.material
	r.bag[id] += int(site.amount)
	events[site.id] = {"sample":id}
	var title := "%s ×%d" % [r.Stages.RESOURCE_META[id].name,site.amount]
	if r.stage_id() == Act2.IDS[1] and _samples_done(): milestones.root_tech_sample = true
	for relic: Dictionary in r.cave.sites:
		if relic.get("requires_sample") == site.id: r.charted_sites[relic.id] = true
	r.emit_fx("burst",site.pos,Vector2.ZERO,94.0,Color("#b2ed93") if id == "venom_gland" else Color("#ff915e"),.64)
	r.spawn_pod(site.pos)
	if not refresh_goals(title): r.show_handoff(site.title,title)
	r.checkpoint_due = true
	return true

func defeat_molten_lord(at: Vector2):
	var id: String = r.cave.spec.elite_site
	if events.get(id,{}).get("phase") == "defeated": return
	events[id] = {"phase":"defeated","reward_committed":true}
	r.bag.overclock_core += 1
	r.bag.iron_marrow += 2
	r.spawn_pod(at)
	r.note_codex("boss:molten_lord")
	r.charted_sites.magma_wind_e = true
	refresh_goals("超频核心 ×1 · 熔铁 ×2 · 现可五阶超频")
	r.checkpoint_due = true

func _samples_done() -> bool:
	return r.cave.spec.sample_sites.all(func(id): return events.get(id,{}).has("sample"))

func _condition_met(task: Dictionary) -> bool:
	match task.kind:
		"samples": return _samples_done()
		"act2_drill": return events.get(task.site,{}).get("won",false)
		"act2_elite": return events.get(task.site,{}).get("phase") == "defeated"
		"boss_breach": return events.has("boss_breach")
	return super._condition_met(task)

func note_boss_breach(opened: Array[Dictionary]):
	var already_open := events.has("boss_breach")
	super.note_boss_breach(opened)
	if _act_two() and not already_open and events.has("boss_breach"):
		refresh_goals("主厅已凿通")

func _update_exit_locks():
	if not _act_two():
		super._update_exit_locks()
		return
	var spec: Dictionary = r.cave.spec
	if not spec.has("shaft_gate"): return
	var task := _current_objective()
	if stage_cleared() or task.get("kind") == "shaft": r.cave.unlock_gate(spec.shaft_gate)

func stage_cleared() -> bool:
	if not _act_two(): return super.stage_cleared()
	return encounters.defeated() if r.cave.spec.has("boss_site") else events.get(r.cave.spec.shaft,{}).get("phase") == "open"

func shaft_site() -> Dictionary:
	if not _act_two(): return super.shaft_site()
	if r.cave.spec.shaft.is_empty() or _current_objective().get("kind") != "shaft": return {}
	var site: Dictionary = r.cave.site_by_id(r.cave.spec.shaft)
	return site if r.site_in_reach(site,104.0) and not r.cave.wall_blocked(site.pos,7.0) else {}

func finish_shaft() -> bool:
	if not _act_two(): return super.finish_shaft()
	var site := shaft_site()
	if site.is_empty(): return false
	events[site.id] = {"phase":"open","reward_committed":true}
	milestones["complete:" + r.stage_id()] = true
	milestones["unlocked:" + r.cave.spec.next_stage] = true
	refresh_goals("升降井已接通")
	r.checkpoint_due = true
	return true

func objective_position() -> Vector2:
	if not _act_two(): return super.objective_position()
	var task := _current_objective()
	if task.is_empty(): return Vector2.ZERO
	var id: String = task.site
	if task.kind == "beacons":
		for beacon: String in r.cave.spec.beacons:
			if not beacon_lit(beacon):
				id = beacon
				break
	elif task.kind == "samples":
		for sample: String in r.cave.spec.sample_sites:
			if not events.get(sample,{}).has("sample"):
				id = sample
				break
	elif task.kind == "boss_breach":
		return r.cave.spec.boss_face.get_center()
	return r.cave.site_by_id(id).get("pos",Vector2.INF)

func lead() -> Dictionary:
	if not _act_two(): return super.lead()
	var task := _current_objective()
	if task.is_empty():
		return {"title":"第二幕已通关" if r.cave.spec.has("boss_site") else "升降井已接通","detail":"回营可在升降井往返已开放矿区。"}
	var title := ExpeditionText.text(task.title)
	if task.kind == "beacons": title += " · %d/%d" % [beacon_count(),r.cave.spec.beacons.size()]
	if task.kind == "samples":
		var count: int = r.cave.spec.sample_sites.filter(func(id): return events.get(id,{}).has("sample")).size()
		title += " · %d/%d" % [count,r.cave.spec.sample_sites.size()]
	return {"title":title,"detail":task.detail}

func detail_for(site: Dictionary) -> String:
	if _act_two():
		match site.kind:
			"beacon": return "净化已启用。" if beacon_lit(site.id) else "长按 F 净化这片孢雾。"
			"seam":
				if events.has(site.id): return "矿脉已采集。"
				return ExpeditionText.format_message("长按 F 取得%s ×%d。",[r.Stages.RESOURCE_META[site.material].name,site.amount])
			"molt":
				if not molt_unsealed(site): return "先净化、采矿或清理遗蜕前的守卫。"
	return super.detail_for(site)

func scan_group_label(point: Dictionary, site: Dictionary) -> String:
	if _act_two():
		if site.get("kind") == "seam": return r.Stages.RESOURCE_META[site.material].name + "矿脉"
		if site.get("kind") == "beacon": return "净化设施"
	return super.scan_group_label(point,site)

func timed_warning() -> String:
	if _act_two() and encounters.drill.has("integrity"):
		var health := roundi(encounters.drill.integrity / Act2Encounters.DRILL_HEALTH * 100.0)
		return ExpeditionText.text("钻机耐久 %d%% · %d 秒") % [health,ceili(encounters.drill.left)]
	return super.timed_warning()
