extends "res://scripts/open_mine/mine_v5_chapter.gd"

const P1_RADIUS := [1050.0, 1450.0, 1850.0]
const P1_WAVE := .75
const P1_ECHO := 4.5
const P1_REPAIR := {"station_mid":15, "station_outer":25}
const P1_HARDWARE := {
	"sonar":{"name":"声呐触须", "prices":[15,35], "steps":["1450 px · 分类回声","1850 px · 矿图保留残影"]},
	"acid":{"name":"溶酸腺体", "prices":[10,25], "steps":["完整酸囊 ×1 · 凿穿白壳硬岩","晶心 ×1 · 凿穿深层晶壁"]},
}
const P1_FORGE := [0,12,24,36]
const P1_SALVAGE := [0,6,14,24,38]

var sonar_tones := 0
var sonar_cursor := 0
var enemy_echoes := []

func scan() -> bool:
	if r.elapsed + .00001 < sonar_ready: return false
	var radius: float = P1_RADIUS[sonar_level]
	var hits: Array[Dictionary] = []
	for point: Dictionary in sonar_targets(r.pos,radius):
		var distance: float = r.pos.distance_to(point.pos)
		var site: Dictionary = r.cave.site_by_id(point.id)
		var group: String = point.group
		var symbol := "▲" if group == "ore" else ("◆" if group == "gear" else "!")
		var label := scan_group_label(point,site)
		if group == "gear" and site.kind != "molt": symbol = "⚙"
		hits.append(point.merged({"delay":P1_WAVE * distance / radius, "symbol":symbol, "label":label}))
	hits.sort_custom(func(a, b): return a.delay < b.delay if a.delay != b.delay else a.id < b.id)
	pulse = {"origin":r.pos, "born":r.elapsed, "hits":hits, "radius":radius, "level":sonar_level}
	sonar_tones = 0
	sonar_cursor = 0
	enemy_echoes.clear()
	if r.talents.rank("sonar_mark"):
		for enemy: Dictionary in r.enemies:
			var distance: float = r.pos.distance_to(enemy.pos)
			if enemy.hp > 0.0 and distance <= radius:
				enemy_echoes.append({"actor":enemy, "at":r.elapsed + P1_WAVE * distance / radius})
	sonar_ready = r.elapsed + SONAR_COOLDOWN * (1.0 - .15 * r.talents.rank("keen_feeler"))
	if hits.is_empty(): r.announce("附近暂无未探信号 · 沿金色主线罗盘继续深入", 3.2)
	return true

func scan_group_label(point: Dictionary, site: Dictionary) -> String:
	if point.has("cell"): return "铜矿脉"
	match point.group:
		"ore": return "富矿晶洞"
		"gear": return "武器遗蜕" if site.get("kind") == "molt" else "设施"
		_: return "霸主" if site.get("kind") == "den" else "危险虫巢"

func advance_scan():
	if pulse.is_empty(): return
	var age: float = r.elapsed - pulse.born
	for index in range(sonar_cursor, pulse.hits.size()):
		var point: Dictionary = pulse.hits[index]
		if age < point.delay: break
		sonar_cursor += 1
		if not sonar_hit_live(point): continue
		if pulse.level == 2: remember_echo(point)
		if sonar_tones < 4: r.sound_events.append({"kind":"echo","index":sonar_tones,"pos":point.pos})
		sonar_tones += 1
	for index in range(enemy_echoes.size()-1, -1, -1):
		var pending: Dictionary = enemy_echoes[index]
		if r.elapsed < pending.at: continue
		if pending.actor.hp > 0.0 and pending.actor in r.enemies:
			pending.actor.p1_sonar_until = r.elapsed + 6.0
		enemy_echoes.remove_at(index)
	if age >= P1_WAVE + P1_ECHO: pulse.clear()

func _site_can_echo(site: Dictionary) -> bool:
	if not super._site_can_echo(site): return false
	match site.kind:
		"molt": return not molt_choices(site.id).is_empty()
		"den": return not encounters.defeated() and encounters._boss_unsealed()
		"drill": return not events.get(site.id,{}).get("won",false)
		"crystal":
			if site.id == "crystal_core": return encounters.cargo.is_empty()
		"supply": return not r.flags.has("opened_" + str(site.id))
	return true

func organ_light() -> float:
	return [0.0,140.0,190.0][r.talents.rank("glow_pouch")]

func dashed_cooldown() -> float:
	return r.last_dash_cooldown

func tick_nearby(site: Dictionary):
	if dock_available(site): r.last_dock = site.id

func settle_death():
	if death_settled: return
	death_settled = true
	r.death_serial += 1
	var ratios := [.50, .70, .85]
	var saved := ceili(carried * ratios[r.talents.rank("glow_pouch")])
	var spilled := carried - saved
	r.currency += saved
	pack = {"pos":r.pos, "amount":spilled, "death_id":r.death_serial} if spilled > 0 else {}
	carried = 0
	r.xp = floorf(r.xp * .70)
	r.last_settled_death = r.death_serial
	encounters.on_death()

func can_buy(id: String) -> bool:
	if not P1_HARDWARE.has(id) or not r.at_camp(): return false
	var level := grade(id)
	if level >= 2: return false
	var cost: int = P1_HARDWARE[id].prices[level]
	if id == "sonar": return r.available_bank() >= cost
	if level == 0: return r.bag.acid > 0 and r.available_bank("acid_i") >= cost
	return r.district == 1 and milestones.has("rift_first_crystal") \
		and r.bag.crystal > 0 and r.available_bank("acid_ii") >= cost

func buy(id: String) -> bool:
	if not can_buy(id): return false
	var level := grade(id)
	if id == "acid":
		r.bag["acid" if level == 0 else "crystal"] -= 1
		r.reservations.erase("acid_i" if level == 0 else "acid_ii")
	r.currency -= P1_HARDWARE[id].prices[level]
	abilities[id] = level + 1
	sync_abilities()
	if id == "acid": _acid_upgraded(level+1)
	return true

func _acid_upgraded(level: int):
	r.complete_objective("acid_%d" % level, "溶酸破岩", "岩层通行已解锁", 40)

func can_restore(site: Dictionary) -> bool:
	var id: String = site.get("id", "")
	var reserve_key := _station_reserve_key(id)
	return P1_REPAIR.has(id) and not repaired(id) and r.site_in_reach(site) \
		and r.available_bank(reserve_key) + carried >= P1_REPAIR[id]

func restore_station(site: Dictionary) -> bool:
	if not can_restore(site): return false
	var key := _station_reserve_key(site.id)
	var cost: int = P1_REPAIR[site.id]
	var reserved := mini(cost, r.reservations.get(key, 0))
	var from_carried := mini(carried, cost - reserved)
	carried -= from_carried
	r.currency -= cost - from_carried
	if not key.is_empty(): r.reservations.erase(key)
	events[site.id] = {"repaired":true}
	tick_nearby(site)
	r.hp = r.max_hp
	r.stamina = r.max_stamina()
	r.molt_revive_used = false
	_on_station_restored(site)
	return true

func _station_reserve_key(id: String) -> String:
	return "deep_station" if r.district == 1 and id == "station_outer" else ""

func _on_station_restored(site: Dictionary):
	if r.district == 0 and milestones.has("linked"):
		r.complete_objective("mid_ready", "中层立足", "%s通电" % ExpeditionText.text(site.title), 40)
	else:
		r.show_handoff(ExpeditionText.text(site.title), "补给站已通电")

func forge_price(part: Dictionary, slot: int) -> int:
	var item := forge_item(part, slot)
	var rank := int(item.get("rank", item.get("fusion_level", 0)))
	return P1_FORGE[rank] if rank in [1,2,3] and item.id in Catalog.ACTIVES else 0

func can_forge(part: Dictionary, slot: int) -> bool:
	if not super.can_forge(part, slot): return false
	return r.available_bank() >= forge_price(part, slot)

func salvage_value(part: Dictionary, slot: int) -> int:
	var item := forge_item(part, slot)
	if item.is_empty() or item.id not in Catalog.ACTIVES: return 0
	return P1_SALVAGE[int(item.get("rank",item.get("fusion_level",0)))]

func wake_crystal(id: String):
	if alarm_active(id): return
	super.wake_crystal(id)
	r.spawn_pod(r.cave.site_by_id(id).pos)

func record_clear(site: Dictionary, at: Vector2):
	if site.get("kind") != "nest" or events.get(site.id, {}).get("cleared", false): return
	super.record_clear(site, at)
	r.spawn_pod(at)

func claim_molt(id: String, weapon: String) -> bool:
	if not super.claim_molt(id, weapon): return false
	_molt_awarded(id,weapon)
	return true

func _molt_awarded(id: String, weapon: String):
	if id == "molt_first":
		r.complete_objective("first_molt", "初探信号", r.gear_name(weapon), 40)
	else:
		r.show_handoff("破封古代遗蜕", r.gear_name(weapon))

func claim_crystal(site: Dictionary) -> bool:
	if not super.claim_crystal(site): return false
	if site.id == "crystal_key":
		milestones.rift_first_crystal = true
		if acid_level < 2:
			r.currency += 25
			r.reservations.acid_ii = 25
		r.show_handoff("取得浅晶洞晶心", "晶心 ×1 · 通行储备 25 铜")
	return true

func lead() -> Dictionary:
	var result := super.lead()
	if r.district == 0 and claimed("molt_first") and deposited < 15 and not milestones.has("jaw"):
		result.detail = "回到营地或修好的矿站，长按 F 将 15 铜入库。"
	elif r.district == 0 and result.title == "溶酸破岩" and r.bag.acid == 0:
		result.detail = "沿西口虫壳清巢，长按 F 剥离完整酸囊。"
	return result

func task_followup(_id: String) -> Dictionary:
	return {} if not objective_position().is_finite() else lead()

func detail_for(site: Dictionary) -> String:
	if dock_available(site): return "进入安全圈逐步回满血量与颚能。长按 F 卸矿，短按打开补给。"
	if site.kind == "station":
		return ExpeditionText.text("修复需要 %d 铜矿，可使用随身和库内铜矿。") % P1_REPAIR[site.id]
	return super.detail_for(site)

func objective_position() -> Vector2:
	var id := ""
	if r.district == 0:
		if milestones.has("jaw"): return Land.DEEP_SHAFT
		if not claimed("molt_first"): id = "molt_first"
		elif deposited < 15: id = r.last_dock
		elif acid_level == 0:
			if r.bag.acid > 0: id = "camp"
			else:
				for item in r.finds:
					if item.kind == "acid": return item.pos
				id = "nest_west"
		elif not milestones.has("linked"): id = "molt_bone" if not claimed("molt_bone") else "station_mid"
		elif not repaired("station_mid") and not encounters.drill_won(): id = "station_mid"
		else: id = "jaw_den"
	elif milestones.has("queen"): return Vector2.INF
	elif acid_level < 2: id = "camp" if milestones.has("rift_first_crystal") else "crystal_key"
	elif not repaired("station_outer"): id = "station_outer"
	elif encounters.cargo.get("status") != "delivered": id = "station_outer" if encounters.cargo_carried() else "crystal_core"
	else: id = "queen_den"
	return r.cave.site_by_id(id).get("pos", Vector2.INF)
