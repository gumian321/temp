extends RefCounted

const Land = preload("res://scripts/open_mine/mine_v5_terrain.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const SONAR_RADIUS := [750.0, 1050.0, 1350.0]
const SONAR_COOLDOWN := 4.0
const WAVE_TIME := .72
const ECHO_TIME := 2.15
const SAFE_RATIO := [.5, .75, .9]
const REPAIR_COST := {"station_mid":12, "station_outer":18}
const MOLT_CHOICES := {
	"molt_first":["lance","blade","pool"], "molt_bone":["blade","lance","hunter"],
	"molt_toxin":["pool","spore","blade"], "molt_brood":["hunter","nest","spore"],
	"molt_extra":["spore","lance","shell"]
}
const SIGNAL_COLORS := {"ore":Color("#ffd687"), "gear":Color("#8fe8c8"), "nest":Color("#e57173")}

var _owner: WeakRef
var r:
	get: return _owner.get_ref()
var sonar_level := 0
var sonar_ready := 0.0
var acid_level := 0
var pouch_level := 0
var carried := 0
var deposited := 0
var pack := {}
var echoes := {}
var events := {}
var pulse := {}
var death_settled := false

func _init(owner, saved: Dictionary = {}):
	_owner = weakref(owner)
	sonar_level = clampi(saved.get("sonar_level", 0), 0, 2)
	sonar_ready = saved.get("sonar_ready", 0.0)
	acid_level = clampi(saved.get("acid_level", 0), 0, 1)
	pouch_level = clampi(saved.get("pouch_level", 0), 0, 2)
	carried = maxi(0, saved.get("carried", 0))
	deposited = maxi(0, saved.get("deposited", 0))
	pack = saved.get("pack", {}).duplicate()
	echoes = saved.get("echoes", {}).duplicate()
	events = saved.get("events", {}).duplicate(true)

func snapshot() -> Dictionary:
	return {"sonar_level":sonar_level, "sonar_ready":sonar_ready, "acid_level":acid_level, "pouch_level":pouch_level,
		"carried":carried, "deposited":deposited, "pack":pack.duplicate(),
		"echoes":echoes.duplicate(), "events":events.duplicate(true)}

func scan() -> bool:
	if r.elapsed < sonar_ready: return false
	var radius: float = SONAR_RADIUS[sonar_level]
	var hits: Array[Dictionary] = []
	for signal_point: Dictionary in sonar_targets(r.pos,radius):
		var distance: float = r.pos.distance_to(signal_point.pos)
		hits.append(signal_point.merged({"delay":WAVE_TIME * distance / radius}))
		if sonar_level == 2: remember_echo(signal_point)
	pulse = {"origin":r.pos, "born":r.elapsed, "hits":hits, "radius":radius, "level":sonar_level}
	sonar_ready = r.elapsed + SONAR_COOLDOWN
	return true

func signal_explored(point: Dictionary) -> bool:
	return r.charted_sites.has(point.id)

func sonar_targets(origin: Vector2, radius: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var already_marked := {}
	for point: Dictionary in r.cave.signals:
		var resolved := _resolve_signal(point,origin,radius)
		if resolved.is_empty(): continue
		if resolved.has("cell"):
			if already_marked.has(resolved.cell): continue
			already_marked[resolved.cell] = true
		result.append(resolved)
	return result

func _resolve_signal(point: Dictionary, origin: Vector2, radius: float) -> Dictionary:
	if point.id != "seam_first" and not point.has("cells"):
		return point if origin.distance_squared_to(point.pos) <= radius * radius and sonar_hit_live(point) else {}
	var nearest := radius * radius
	var chosen := Vector2i.MAX
	for cell: Vector2i in r.cave.sonar_ore_cells(point):
		var distance := origin.distance_squared_to(r.cave.sonar_ore_position(cell))
		if distance > nearest or not r.cave.sonar_ore_available(cell): continue
		chosen = cell
		nearest = distance
	return _ore_echo(point,chosen) if chosen != Vector2i.MAX else {}

func _ore_echo(point: Dictionary, cell: Vector2i) -> Dictionary:
	return {"id":point.id,"group":"ore","cell":cell,"pos":r.cave.sonar_ore_position(cell)}

func sonar_hit_live(point: Dictionary) -> bool:
	if point.has("cell"): return r.cave.sonar_ore_available(point.cell)
	var site: Dictionary = r.cave.site_by_id(point.id)
	return not site.is_empty() and not signal_explored(point) and _site_can_echo(site)

func _site_can_echo(site: Dictionary) -> bool:
	if r.is_looted(site) or not r._site_exposed(site): return false
	match site.kind:
		"station": return not repaired(site.id)
		"crystal": return not claimed(site.id)
		"nest","guard_room": return not r.residents.get(site.id,{}).has("cleared")
	return true

func remember_echo(point: Dictionary):
	echoes[point.id] = point.get("cell",true)

func map_echoes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sonar_level != 2: return result
	for point: Dictionary in r.cave.signals:
		if not echoes.has(point.id): continue
		var saved = echoes[point.id]
		if saved is Vector2i and not r.cave.sonar_ore_cells(point).has(saved): continue
		var resolved := _ore_echo(point,saved) if saved is Vector2i else _resolve_signal(point,point.pos,INF)
		if not resolved.is_empty() and sonar_hit_live(resolved): result.append(resolved)
	return result

func signal_color(point: Dictionary, scan_level: int) -> Color:
	return Color("#ffeccd") if scan_level == 0 else SIGNAL_COLORS[point.group]

func heartbeat_interval() -> float:
	var den: Dictionary = r.cave.den_site()
	var distance: float = r.pos.distance_to(den.pos)
	if distance > 1050.0: return 0.0
	return lerpf(.28, 1.45, smoothstep(115.0, 1050.0, distance))

func excavation_lock_ahead() -> Land.ExcavationLock:
	var land: Land = r.cave
	var hit := land.wall_hit(r.pos, r.pos + r.facing * 18.0, r.body.collision_radius(0))
	if hit.is_empty() or not land.bounds.has_point(land.cell_center(hit.cell)): return Land.ExcavationLock.NONE
	return land.excavation_lock(hit.cell)

func dock_available(site: Dictionary) -> bool:
	return site.get("kind") == "camp" or site.get("kind") == "station" and repaired(site.id)

func repaired(id: String) -> bool:
	return events.get(id, {}).get("repaired", false)

func tick_nearby(site: Dictionary):
	if not dock_available(site): return
	r.last_dock = site.id
	bank_copper()

func bank_copper():
	if carried == 0: return
	r.currency += carried
	deposited += carried
	r.announce("铜矿已入库 +%d", 2.4, [carried])
	carried = 0

func settle_death():
	if death_settled: return
	death_settled = true
	var saved := ceili(carried * SAFE_RATIO[pouch_level])
	var spilled := carried - saved
	r.currency += saved
	deposited += saved
	pack = {"pos":r.pos, "amount":spilled} if spilled > 0 else {}
	carried = 0

func pack_in_reach() -> bool:
	return not pack.is_empty() and r.pos.distance_squared_to(pack.pos) <= 82.0 ** 2 and r.line_clear(r.pos, pack.pos)

func pack_is_nearest(site: Dictionary) -> bool:
	return pack_in_reach() and (site.is_empty() or r.pos.distance_squared_to(pack.pos) <= r.pos.distance_squared_to(site.pos))

func collect_pack() -> bool:
	if not pack_in_reach(): return false
	var amount: int = pack.amount
	carried += amount
	pack.clear()
	r.announce("回收矿包 · 铜矿 +%d", 2.5, [amount])
	return true

func set_sonar(level: int) -> bool:
	if r.nearby_site().get("id") != "camp" or level not in [0, 1, 2] or level == sonar_level: return false
	sonar_level = level
	return true

func learn_acid() -> bool:
	if r.nearby_site().get("id") != "camp" or acid_level > 0 or r.bag.acid < 1: return false
	r.bag.acid -= 1
	acid_level = 1
	r.cave.acid_rank = acid_level
	r.announce("已解锁一级溶酸 · 顶住白壳硬岩即可凿开", 4.0)
	return true

func restore_station(site: Dictionary) -> bool:
	var id: String = site.get("id", "")
	if not REPAIR_COST.has(id) or repaired(id) or r.nearby_site().get("id") != id: return false
	var cost: int = REPAIR_COST[id]
	if r.currency + carried < cost: return false
	var carried_cost := mini(cost, carried)
	carried -= carried_cost
	r.currency -= cost - carried_cost
	events[id] = {"repaired":true}
	tick_nearby(site)
	r.announce("矿站已修复 · 可以入库、修复并乘矿车回营", 3.5)
	return true

func action_for(site: Dictionary) -> String:
	match site.get("kind", ""):
		"camp": return "营地补给"
		"station": return "矿站补给" if repaired(site.id) else "修复矿站"
		"molt": return "" if claimed(site.id) else "查看遗蜕武器"
	return ""

func detail_for(site: Dictionary) -> String:
	match site.get("kind", ""):
		"camp": return "铜矿自动入库，可免费修复并校准声呐。"
		"station":
			if repaired(site.id): return "可自动入库、免费修复或乘矿车回营。"
			return ExpeditionText.text("修复需要 %d 铜矿，可使用随身和库内铜矿。") % REPAIR_COST[site.id]
		"molt": return "遗蜕已领取。" if claimed(site.id) else "选取一节武器，接入你的配装。"
		"crystal":
			return "虫群已经被惊醒。" if alarm_active(site.id) else "富矿嵌满岩壁，第一口挖掘会惊醒虫群。"
		"nest": return "巢穴已清理。" if events.get(site.id, {}).get("cleared", false) else "绿光卵囊下藏着虫群，清巢可取得完整酸囊。"
		"drill": return "钻机工地已抵达，守机将在下一阶段开放。"
		"den": return "深井已可抵达，首领战暂待开启。"
	return ""

func molt_choices(id: String) -> Array:
	var offered := _molt_stock(id)
	if id == "molt_first" or offered.is_empty(): return offered
	var partners: Array = []
	for segment: Dictionary in r.body.parts:
		if segment.hp <= 0.0: continue
		for recipe: String in r.links_for_weapon(segment.id):
			for partner: String in Catalog.LINKS[recipe].parts:
				if partner != segment.id and not partners.has(partner) and r.lv(partner) == 0: partners.append(partner)
	# Keep at least two authored room choices. Recommend one new partner in the first slot.
	if not partners.is_empty():
		var matched := offered.filter(func(weapon): return partners.has(weapon))
		var partner: String = partners[0] if matched.is_empty() else matched[0]
		offered.erase(partner)
		offered.push_front(partner)
	return offered.slice(0, 3)

func _molt_stock(id: String) -> Array:
	return MOLT_CHOICES.get(id, []).duplicate()

func molt_rank(_id: String) -> int:
	return 1

func claimed(id: String) -> bool:
	return events.get(id, {}).has("choice")

func claim_molt(id: String, weapon: String) -> bool:
	if r.nearby_site().get("id") != id or claimed(id) or weapon not in molt_choices(id): return false
	if r.reserve.size() >= r.reserve_capacity():
		r.announce("背包已满，遗蜕武器仍在石台上。", 3.0)
		return false
	if not r._award_organ(weapon, molt_rank(id), "古代武器遗蜕"): return false
	events[id] = {"choice":weapon}
	return true

func alarm_active(id: String) -> bool:
	return events.get(id, {}).get("alarmed", false)

func wake_crystal(id: String):
	if alarm_active(id): return
	events[id] = {"alarmed":true}
	var site: Dictionary = r.cave.site_by_id(id)
	r.announce("晶洞震响 · 沉睡虫群醒了", 3.1)
	r.emit_fx("ring", r.cave.mining_surface, Vector2.ZERO, 96.0, Color("#ed9867"), .55)
	for habitat: Dictionary in r.cave.habitats:
		if habitat.id == site.id:
			r._wake_habitat(habitat)
			break

func record_clear(site: Dictionary, at: Vector2):
	var id: String = site.get("id", "")
	if site.get("kind") != "nest" or events.get(id, {}).get("cleared", false): return
	events[id] = {"cleared":true}
	# Core payouts are independent of the gear backpack. The weapon can wait on the floor.
	var drop: Vector2 = r.cave.safe_position(at, 8.0) if r.cave.wall_blocked(at, 8.0) else at
	r.finds.append({"kind":"acid", "pos":drop})
	r.finds.append({"kind":"shell" if id == "nest_west" else "hunter", "pos":drop, "rank":1 if id == "nest_west" else 2})
	r.announce("虫巢已清理 · 掉落完整酸囊与武器", 4.0)
