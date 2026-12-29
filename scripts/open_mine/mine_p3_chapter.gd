extends "res://scripts/open_mine/mine_act1_chapter.gd"

const DeepEncounters = preload("res://scripts/open_mine/mine_p3_encounters.gd")
const EXPLOSION_TIME := 3.0

func _make_encounters(owner, state: Dictionary) -> Encounters:
	return DeepEncounters.new(owner,self,state)

func restore_field():
	super.restore_field()
	r.cave.collapse_sealed = events.get("collapse_vault",{}).get("phase") == "sealed"
	if r.district == 3:
		for id: String in r.cave.spec.pillars:
			if not pillar_broken(id): _spawn_pillar(r.cave.site_by_id(id))

func can_buy(id: String) -> bool:
	if id == "acid" and acid_level == 1:
		return (r.district == 3 and r.at_camp() and milestones.has("rift_first_crystal")
			and r.bag.crystal > 0 and r.reservations.get("acid_ii",0) == 25 and r.available_bank("acid_ii") >= 25)
	return super.can_buy(id)

func _station_reserve_key(id: String) -> String:
	return "deep_station" if r.district == 3 and id == "station_outer" else ""

func can_restore(site: Dictionary) -> bool:
	if site.get("id") == "station_outer" and r.district == 3 and not r.flags.has("opened_rift_supply"): return false
	return super.can_restore(site)

func forge_available() -> bool:
	return r.state == "paused" and r.at_camp()

func salvage(part: Dictionary, slot: int) -> bool:
	var item := forge_item(part,slot)
	if item.is_empty() or not super.salvage(part,slot): return false
	r.release_socket(item.item_uid)
	r.refresh_links()
	return true

func claim_crystal(site: Dictionary) -> bool:
	if r.district != 3 or not r.site_in_reach(site) or claimed(site.id): return false
	var amount: int = r.cave.spec.crystal_sites.get(site.id,0)
	if amount == 0: return false
	events[site.id] = {"choice":"crystal"}
	r.bag.crystal += amount
	if site.id == "crystal_key":
		milestones.rift_first_crystal = true
		r.currency += 25
		r.reservations.acid_ii = 25
		r.show_handoff("取得浅晶洞晶心","晶心 ×1 · 通行储备 25 铜")
	else:
		r.show_handoff("采集回声晶心","晶心 ×%d" % amount)
	return true

func _molt_awarded(id: String, weapon: String):
	super._molt_awarded(id,weapon)
	var site: Dictionary = r.cave.site_by_id(id)
	if site.has("rune"): r.drop_rune(site.rune,site.pos)
	r.note_codex("weapon:" + weapon)

func record_clear(site: Dictionary, at: Vector2):
	if r.district < 2:
		super.record_clear(site,at)
		return
	if site.get("kind") != "nest" or events.has(site.id): return
	events[site.id] = {"cleared":true}
	if r.district == 4:
		r.add_loot(at,12,"ore")
		r.drop_rune(r.Runes.DATA.keys()[r.cave.layout_seed % r.Runes.DATA.size()],at)
		r.show_handoff("清理本轮异变虫巢","回营可开启新的异变矿井")
		r.checkpoint_due = true
		return
	var spot: Vector2 = r.cave.safe_position(at,8.0) if r.cave.wall_blocked(at,8.0) else at
	if site.get("crystal",0):
		r.finds.append({"kind":"crystal","pos":spot,"work_id":"find_%d" % r.mint_item()})
	if site.has("gear"): r.finds.append({"kind":site.gear,"rank":2,"pos":spot})
	if site.has("rune"): r.drop_rune(site.rune,spot)
	r.spawn_pod(spot)
	r.announce("虫巢已清理 · 长按 F 剥取巢心",3.0)

func note_blast_core(site: Dictionary) -> bool:
	if not r.cave.spec.get("core_sites",[]).has(site.get("id")) or events.has(site.id) or not r.site_in_reach(site): return false
	events[site.id] = {"choice":"blast_core"}
	r.bag.blast_core = r.bag.get("blast_core",0)+1
	if not refresh_goals("爆破芯 ×2 已齐备"):
		r.show_handoff(site.title,"爆破芯 %d/2" % r.bag.blast_core)
	return true

func can_arm_gate(site: Dictionary) -> bool:
	return (site.get("kind") == "blast_gate" and events.get(site.id,{}).is_empty()
		and r.bag.get("blast_core",0) >= 2 and r.site_in_reach(site))

func arm_gate(site: Dictionary) -> bool:
	if not can_arm_gate(site): return false
	r.bag.blast_core -= 2
	events[site.id] = {"phase":"armed","deadline":r.elapsed+EXPLOSION_TIME,"reward_committed":false}
	r.announce("爆破芯已埋设 · 后退等待引爆",3.0)
	return true

func open_stage_gate(id: String, source: String) -> bool:
	if not r.cave.unlock_gate(id,source): return false
	events[id] = {"phase":"open","reward_committed":true}
	r.checkpoint_due = true
	return true

func note_boss_breach(opened: Array[Dictionary]):
	var spec: Dictionary = r.cave.spec
	if not spec.has("boss_face") or events.has("boss_breach") or not r.cave.open_gates.has(spec.boss_unlock_gate): return
	if not opened.any(func(rock): return spec.boss_face.has_point(r.cave.cell_center(rock.cell))): return
	events.boss_breach = {"phase":"open"}
	r.checkpoint_due = true

func tick_field():
	tick_ironback()
	if r.district == 2:
		var gate: Dictionary = events.get("blast_gate",{})
		if gate.get("phase") == "armed" and r.elapsed >= gate.deadline:
			_explode_gate()
		_tick_collapse()

func tick_pillars():
	if r.district != 3: return
	for core: Dictionary in r.nests.duplicate():
		if core.has("mine_pillar") and core.hp <= 0.0: break_pillar(core.mine_pillar)

func _explode_gate():
	if not open_stage_gate("blast_gate","demolition"): return
	var at: Vector2 = r.cave.site_by_id("blast_gate").pos
	if r.pos.distance_squared_to(at) < 250.0**2:
		var safe: Vector2 = r.clip_to_cave(r.pos,r.pos+at.direction_to(r.pos)*44.0,r.body.collision_radius(0))
		r.place_head(safe,r.facing)
	r.emit_fx("burst",at,Vector2.ZERO,177.0,Color("#ffb972"),.85)
	r.sound_events.append({"kind":"supply","pos":at})
	refresh_goals("铁闸炸通")

func wake_crystal(id: String):
	var spec: Dictionary = r.cave.spec.get("collapse",{})
	if id != spec.get("id"):
		super.wake_crystal(id)
		return
	if events.has(id): return
	events[id] = {"phase":"active","deadline":r.elapsed+spec.seconds,"next_rock":r.elapsed+2.2,
		"position":Vector2(spec.safe),"visited":false,"ore":false}
	r.announce("晶窖正在塌方 · 带矿撤到洞外",4.0)
	r.checkpoint_due = true

func note_collapse_ore():
	var state: Dictionary = events.get("collapse_vault",{})
	if state.get("phase") == "active" and r.cave.spec.collapse.area.has_point(r.pos):
		state.ore = true

func _tick_collapse():
	var state: Dictionary = events.get("collapse_vault",{})
	if state.get("phase") != "active": return
	var spec: Dictionary = r.cave.spec.collapse
	var inside: bool = spec.area.grow(16.0).has_point(r.pos) or spec.seal.grow(16.0).has_point(r.pos)
	state.visited = state.visited or inside
	if not inside and state.visited and state.ore:
		r.complete_objective("collapse_escape","塌方晶窖抢宝","已带矿撤到洞外",55)
	if r.elapsed >= state.deadline:
		state.phase = "sealed"
		r.cave.seal_collapse()
		if inside:
			var safe: Vector2 = state.position
			if r.cave.wall_blocked(safe,r.body.collision_radius(0)): safe = r.cave.safe_position(safe,r.body.collision_radius(0))
			r.place_head(safe,r.facing)
			r.hp = maxf(1.0,r.hp*.70)
			r.announce("晶窖塌封 · 已被推到洞外，体囊矿石已带出",4.2)
		var at: Vector2 = r.cave.site_by_id(spec.id).pos
		r.emit_fx("burst",at,Vector2.ZERO,195.0,Color("#deaf8e"),.9)
		r.checkpoint_due = true
	elif inside and r.elapsed >= state.next_rock:
		var remain: float = state.deadline-r.elapsed
		state.next_rock = r.elapsed+lerpf(.38,2.25,remain/spec.seconds)
		var at: Vector2 = r.pos + Vector2.from_angle(remain*5.8)*52.0
		r.emit_fx("impact",at,Vector2.ZERO,32.0,Color("#d4a991"),.41)

func _spawn_pillar(site: Dictionary):
	r.uid += 1
	r.nests.append({"uid":r.uid,"kind":"nest","pos":site.pos,"radius":33.0,
		"hp":events.get(site.id,{}).get("hp",260.0),"left":INF,"total":1.0,"mine_pillar":site.id})

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	for core: Dictionary in r.nests:
		if core.has("mine_pillar") and core.hp > 0.0: saved.events[core.mine_pillar] = {"phase":"intact","hp":core.hp}
	return saved

func pillar_broken(id: String) -> bool:
	return events.get(id,{}).get("phase") == "broken"

func pillar_count() -> int:
	var count := 0
	for id: String in r.cave.spec.get("pillars",[]): count += int(pillar_broken(id))
	return count

func break_pillar(id: String) -> bool:
	if id not in r.cave.spec.get("pillars",[]) or pillar_broken(id): return false
	events[id] = {"phase":"broken","reward_committed":true}
	var site: Dictionary = r.cave.site_by_id(id)
	r.nests = r.nests.filter(func(core): return core.get("mine_pillar") != id)
	var at: Vector2 = site.pos
	r.drop_rune(site.rune,at)
	(encounters as DeepEncounters).weaken_queen()
	r.pillar_shock_at = r.elapsed
	r.emit_fx("boss_shockwave",at,Vector2.ZERO,186.0,Color("#d0a4fc"),.62)
	r.emit_visual(&"burst", at, Vector2.ZERO, Color("#d0a4fc"))
	r.complete_objective(id,"拆除" + site.title,"巢母最大生命 -%d%% · 共鸣晶石 ×1" % (12*pillar_count()),55)
	r.checkpoint_due = true
	return true

func finish_boss(actor: Dictionary):
	var spec: Dictionary = r.cave.spec
	events[spec.boss_site] = {"phase":"defeated","reward_committed":true}
	milestones["complete:" + spec.id] = true
	milestones["unlocked:" + spec.next_stage] = true
	if actor.boss_kind == 0:
		milestones.ultimate_fusion = true
		r.add_loot(actor.pos,24,"ore")
	else:
		milestones.act1_complete = true
	r.reward_once("boss:" + spec.boss_site,220,2)
	refresh_goals("终极融合已解锁" if actor.boss_kind == 0 else "第一幕完成 · 异变矿井已解锁")
	r.checkpoint_due = true

func stage_cleared() -> bool:
	if r.district in [2,3]: return encounters.defeated()
	if r.district == 4: return events.has("mutation_nest")
	return super.stage_cleared()

func shaft_site() -> Dictionary:
	if r.district < 2: return super.shaft_site()
	if r.district != 2 or not stage_cleared(): return {}
	var site: Dictionary = r.cave.site_by_id(r.cave.spec.shaft)
	if r.site_in_reach(site,104.0) and not r.cave.wall_blocked(site.pos,7.0): return site
	return {}

func finish_shaft() -> bool:
	if r.district < 2: return super.finish_shaft()
	return not shaft_site().is_empty()

func _update_exit_locks():
	super._update_exit_locks()
	if r.district == 2 and encounters.defeated(): r.cave.unlock_gate(r.cave.spec.shaft_gate)

func _condition_met(task: Dictionary) -> bool:
	match task.kind:
		"cores": return r.cave.spec.core_sites.all(func(id): return events.has(id))
		"blast_gate": return events.get(task.site,{}).get("phase") == "open"
		"shipment": return repaired("station_outer") and encounters.cargo.get("status") == "delivered"
		"boss": return encounters.defeated()
	return super._condition_met(task)

func lead() -> Dictionary:
	if r.district < 2: return super.lead()
	if r.district == 2 and stage_cleared():
		return {"title":"前往白晶织丝峡","detail":"终极融合已解锁。挖通东北井口并长按 F。"}
	if r.district == 4 and stage_cleared():
		return {"title":"异变虫巢已清理","detail":"回营卸矿，或在升降井开启新的种子。"}
	var task := _current_objective()
	if task.is_empty(): return super.lead()
	var detail: String = task.detail
	match task.kind:
		"cores": return {"title":ExpeditionText.text("找齐爆破芯 · %d/2") % r.bag.get("blast_core",0),"detail":detail}
		"blast_gate":
			if events.get("blast_gate",{}).get("phase") == "armed": detail = "已埋设，退离铁闸。"
		"acid":
			if milestones.has("rift_first_crystal"): detail = "已预留 1 晶心和 25 铜。回营学习二级溶酸。"
		"shipment":
			if encounters.cargo_carried(): detail = "保护尾端晶核，带到深层中转站后长按 F 交付。"
			elif repaired("station_outer"): detail = "去大晶核洞，长按 F 将晶核挂到尾端。"
	return {"title":task.title,"detail":detail}

func objective_position() -> Vector2:
	if r.district < 2: return super.objective_position()
	if r.district == 2 and stage_cleared(): return r.cave.site_by_id(r.cave.spec.shaft).pos
	if r.district == 4 and stage_cleared(): return Vector2.ZERO
	var task := _current_objective()
	if task.is_empty(): return Vector2.INF
	var id: String = task.site
	match task.kind:
		"cores":
			for core: String in r.cave.spec.core_sites:
				if not events.has(core):
					id = core
					break
		"acid":
			if milestones.has("rift_first_crystal"): id = "camp"
		"shipment":
			if not r.flags.has("opened_rift_supply"): id = "rift_supply"
			elif repaired("station_outer") and not encounters.cargo_carried(): id = "crystal_core"
	return r.cave.site_by_id(id).get("pos",Vector2.INF)

func detail_for(site: Dictionary) -> String:
	match site.kind:
		"blast_core":
			return "爆破芯已取走。" if events.has(site.id) else "长按 F 取走爆破芯。"
		"blast_gate":
			return "爆破芯 %d/2 · 两枚齐备后长按 F 埋设。" % r.bag.get("blast_core",0)
		"pillar":
			return "共振已断开。" if pillar_broken(site.id) else "长按 F 或用武器摧毁，降低巢母生命和护卵数。"
		"collapse":
			return "晶窖已塌封。" if r.cave.collapse_sealed else "第一口凿开晶窖后，25 秒内携矿撤出。"
		"station":
			if site.id == "station_outer" and not r.flags.has("opened_rift_supply"): return "先长按 F 打开轨旁补给箱，领取修站用的 25 铜。"
	return super.detail_for(site)

func timed_warning() -> String:
	for id: String in ["blast_gate","collapse_vault"]:
		var state: Dictionary = events.get(id,{})
		if state.get("phase","") in ["armed","active"]:
			var seconds := ceili(maxf(0.0,state.deadline-r.elapsed))
			var label := "铁闸引爆 · %d 秒" if id == "blast_gate" else "晶窖塌方 · %d 秒"
			return ExpeditionText.text(label) % seconds
	return ""

func nearby_side() -> Dictionary:
	var early := breakwall_hint()
	if not early.is_empty(): return early
	var primary: String = _current_objective().get("site","")
	for site: Dictionary in r.cave.sites:
		if site.id == primary or site.kind not in ["pillar","drill","collapse"] or r.pos.distance_squared_to(site.pos) > 350.0**2: continue
		if site.kind == "pillar" and pillar_broken(site.id): continue
		if site.kind == "collapse" and r.cave.collapse_sealed: continue
		return {"title":ExpeditionText.format_message("附近支线 · %s",[site.title]),"detail":detail_for(site)}
	return {}
