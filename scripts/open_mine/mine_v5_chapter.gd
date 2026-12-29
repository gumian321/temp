extends "res://scripts/open_mine/mine_v5_exploration.gd"

const Encounters = preload("res://scripts/open_mine/mine_v5_encounters.gd")
const ABILITIES := {
	"slide":{"name":"高速矿道滑行", "prices":[10,18,27], "steps":["空矿道移速 +35%","空矿道移速 +50%","空矿道移速 +65%，冲刺冷却降低 25%"]},
	"drill":{"name":"铁颚钻头", "prices":[12,24], "steps":["加快挖掘软岩与铜矿","软岩掘进几乎不停步"]},
	"blast":{"name":"爆破冲刺", "prices":[14,24,34], "steps":["冲刺撞墙炸开扇形岩壁","扩大冲刺爆岩范围","爆岩震晕墙后近处的小怪"]},
	"sonar":{"name":"声呐触须", "prices":[10,20], "steps":["半径 1050 px，三色回声","半径 1350 px，残影留在矿图"]},
	"acid":{"name":"溶酸腺体", "prices":[0,0], "steps":["凿穿白壳硬岩","凿穿深层晶壁"]},
	"pouch":{"name":"萤光体节与体囊", "prices":[12,22], "steps":["点亮活体节，阵亡保底 75%","扩大体节照明，阵亡保底 90%"]}
}
const FORGE_COST := [0,8,14,22]
const RIFT_MOLTS := {
	"molt_storm":["chain","orb","cleave"], "molt_edge":["cleave","blade","orb"],
	"molt_tide":["tide_sickle","pressure_wave","mirror_ray"], "molt_light":["sun_lance","mirror_ray","pressure_wave"],
	"molt_rift_extra":["sun_lance","orb","tide_sickle"]
}
const RIFT_CRYSTALS := {"crystal_key":1, "crystal_cache":4}
const SLIDE_SPEED := [1.0,1.35,1.50,1.65]
const ORGAN_LIGHT := [0.0,142.0,192.0]

var abilities := {}
var milestones := {}
var encounters: Encounters

func _init(owner, local: Dictionary = {}, profile: Dictionary = {}):
	super(owner, local)
	abilities = profile.get("abilities", {}).duplicate()
	milestones = profile.get("milestones", {}).duplicate()
	encounters = _make_encounters(owner, local.get("encounters", {}))
	sync_abilities()

func _make_encounters(owner, state: Dictionary) -> Encounters:
	return Encounters.new(owner,self,state)

func profile_save() -> Dictionary:
	return {"abilities":abilities.duplicate(), "milestones":milestones.duplicate()}

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	saved.encounters = encounters.snapshot()
	return saved

func grade(id: String) -> int:
	return int(abilities.get(id, 0))

func sync_abilities():
	acid_level = grade("acid")
	sonar_level = grade("sonar")
	pouch_level = grade("pouch")
	r.cave.acid_rank = acid_level
	r.cave.shaft_unlocked = milestones.has("jaw")

func set_sonar(_level: int) -> bool:
	return false

func learn_acid() -> bool:
	return buy("acid")

func can_buy(id: String) -> bool:
	if not ABILITIES.has(id) or r.nearby_site().get("id") != "camp": return false
	var level := grade(id)
	var costs: Array = ABILITIES[id].prices
	if level >= costs.size() or r.currency < costs[level]: return false
	if id == "acid":
		return r.bag.acid >= 1 if level == 0 else r.district == 1 and r.bag.crystal >= 1
	return true

func buy(id: String) -> bool:
	if not can_buy(id): return false
	var level := grade(id)
	if id == "acid":
		var material := "acid" if level == 0 else "crystal"
		r.bag[material] -= 1
	r.currency -= ABILITIES[id].prices[level]
	abilities[id] = level + 1
	sync_abilities()
	return true

func dashed_cooldown() -> float:
	return .65 * (.75 if grade("slide") == 3 else 1.0)

func organ_light() -> float:
	return ORGAN_LIGHT[pouch_level]

func heartbeat_interval() -> float:
	return 0.0 if encounters.defeated() else super.heartbeat_interval()

func earned_crystals() -> int:
	# Using the first core for Acid II is required even if a different chamber was opened first.
	return maxi(0, int(r.bag.crystal) - int(acid_level < 2))

func forge_item(part: Dictionary, slot: int) -> Dictionary:
	if not forge_available(): return {}
	if slot >= 0: return r.reserve_item(slot)
	if r.body.parts.find(part) <= 0 or part.get("hp", 0.0) <= 0.0: return {}
	return part

func forge_available() -> bool:
	return r.state == "paused" and r.nearby_site().get("id") == "camp"

func observe_loadout():
	if not r.links.is_empty(): milestones.linked = true

func forge_price(part: Dictionary, slot: int) -> int:
	var item := forge_item(part, slot)
	var rank := int(item.get("rank", item.get("fusion_level", 0)))
	return FORGE_COST[rank] if rank in [1,2,3] and item.id in Catalog.ACTIVES else 0

func can_forge(part: Dictionary, slot: int) -> bool:
	var price := forge_price(part, slot)
	if price == 0 or r.currency < price: return false
	var item := forge_item(part, slot)
	return int(item.get("rank", item.get("fusion_level", 0))) != 3 or earned_crystals() > 0

func forge(part: Dictionary, slot: int) -> bool:
	if not can_forge(part, slot): return false
	var item := forge_item(part, slot)
	var rank := int(item.get("rank", item.get("fusion_level", 0)))
	r.currency -= forge_price(part,slot)
	if rank == 3: r.bag.crystal -= 1
	if slot >= 0:
		item.rank = rank + 1
	else:
		var index: int = r.body.parts.find(part)
		var integrity := float(part.hp) / float(part.max_hp)
		r.body.change_organ(index, part.id, rank + 1)
		r.body.parts[index].hp = r.body.parts[index].max_hp * integrity
		r._sync_attached_organs()
	return true

func salvage_value(part: Dictionary, slot: int) -> int:
	var item := forge_item(part, slot)
	if item.is_empty() or item.id not in Catalog.ACTIVES: return 0
	return 4 + 3 * int(item.get("rank",item.get("fusion_level",0)))

func salvage(part: Dictionary, slot: int) -> bool:
	var value := salvage_value(part, slot)
	if value == 0: return false
	if slot >= 0:
		r.reserve.remove_at(slot)
	else:
		r.body.remove_parts([r.body.parts.find(part)])
		r.body.step_flagella(0.0)
		r._sync_attached_organs()
	r.currency += value
	return true

func _molt_stock(id: String) -> Array:
	return RIFT_MOLTS[id].duplicate() if RIFT_MOLTS.has(id) else super._molt_stock(id)

func molt_rank(id: String) -> int:
	return 2 if RIFT_MOLTS.has(id) else 1

func record_clear(site: Dictionary, at: Vector2):
	if r.district == 0:
		super.record_clear(site, at)
		return
	if site.get("kind") != "nest" or events.get(site.id, {}).get("cleared", false): return
	events[site.id] = {"cleared":true}
	var spot: Vector2 = r.cave.safe_position(at, 8.0) if r.cave.wall_blocked(at, 8.0) else at
	r.finds.append({"kind":"crystal","pos":spot})
	r.finds.append({"kind":"orb" if site.id == "nest_web" else "pressure_wave","pos":spot,"rank":2})
	r.announce("裂谷虫巢已清理 · 掉落晶心与二阶武器", 4.0)

func claim_crystal(site: Dictionary) -> bool:
	var id: String = site.get("id","")
	if not RIFT_CRYSTALS.has(id) or r.nearby_site().get("id") != id or claimed(id): return false
	var amount: int = RIFT_CRYSTALS[id]
	events[id] = events.get(id, {}).merged({"choice":"crystal"}, true)
	r.bag.crystal += amount
	r.announce("采到晶心 +%d", 3.0, [amount])
	return true

func shaft_site() -> Dictionary:
	if r.district != 0 or not milestones.has("jaw") or r.pos.distance_squared_to(Land.DEEP_SHAFT) > 104.0 ** 2: return {}
	if r.cave.wall_blocked(Land.DEEP_SHAFT, r.body.collision_radius(0)) or not r.line_clear(r.pos, Land.DEEP_SHAFT): return {}
	return {"id":"v5_shaft","kind":"shaft","pos":Land.DEEP_SHAFT,"title":"通往白晶裂谷的废井"}

func crossing() -> Dictionary:
	if r.district == 0 and shaft_site().is_empty(): return {}
	if r.district == 1 and (r.nearby_site().get("id") != "camp" or encounters.cargo_carried()): return {}
	var saved: Dictionary = r.snapshot()
	var previous: Dictionary = saved.districts[r.district].exploration
	var next: int = 1 - r.district
	if not saved.districts.has(next): saved.districts[next] = {"exploration":{}}
	var destination: Dictionary = saved.districts[next]
	var local: Dictionary = destination.get("exploration", {})
	local.carried = int(local.get("carried", 0)) + int(previous.carried)
	destination.exploration = local
	previous.carried = 0
	saved.district = next
	saved.pos = Land.CAMP if next == 1 else Land.DEEP_SHAFT
	saved.erase("history")
	return saved

func action_for(site: Dictionary) -> String:
	match site.get("kind",""):
		"shaft": return "下井进入白晶裂谷"
		"drill": return encounters.drill_action(site)
		"crystal":
			if RIFT_CRYSTALS.has(site.id) and not claimed(site.id): return "采集晶心"
			if site.id == "crystal_core" and encounters.cargo.is_empty(): return "拖走招财大晶核"
		"station":
			if site.id == "station_outer" and encounters.cargo_carried() and repaired(site.id): return "交付招财大晶核"
	return super.action_for(site)

func detail_for(site: Dictionary) -> String:
	if site.kind == "drill": return encounters.drill_detail(site)
	if site.kind == "den":
		if r.district == 0 and milestones.has("jaw"): return "凿穿巢穴东侧的废井，前往白晶裂谷。"
		if r.district == 1 and milestones.has("queen"): return "巢母已击败，深渊征服。"
		return "实岩后是首领的巢穴，破壁即可开战。"
	return super.detail_for(site)

func lead() -> Dictionary:
	if milestones.has("queen"):
		return {"title":"深渊征服","detail":"可继续探索，未完成的大晶核仍可交付。"}
	if r.district == 0:
		if milestones.has("jaw"): return {"title":"深入白晶裂谷","detail":"凿穿铁颚巢穴东侧的废井。"}
		if not claimed("molt_first"):
			return {"title":"初探信号","detail":"用 R 探查东南铜脉，破壁找到第一座遗蜕。"}
		if deposited < 15:
			return {"title":ExpeditionText.text("带回铜矿 · %d / 15") % deposited,"detail":"回到营地或修好的矿站会自动入库。"}
		if acid_level == 0:
			return {"title":"溶酸破岩","detail":"带完整酸囊回营，学习一级溶酸。" if r.bag.acid > 0 else "沿西口虫壳清巢，取得完整酸囊。"}
		if not milestones.has("linked") or (not repaired("station_mid") and not encounters.drill_won()):
			return {"title":"中层立足","detail":"配出一组邻接联动，再修矿站或完成一次守机。"}
		return {"title":Encounters.TITLES[0],"detail":"循东北深处的心跳，用一级溶酸破开巢壁。"}
	if acid_level < 2:
		return {"title":"凿穿深层晶壁","detail":"回前哨学习二级溶酸。" if r.bag.crystal > 0 else "探查东南的浅晶洞，取得首枚晶心。"}
	if not repaired("station_outer"):
		return {"title":"深层立足","detail":"修复深层中转站。可选目标 · 合出一件终极武器。"}
	if encounters.cargo.get("status") != "delivered":
		return {"title":"招财大晶核撤离","detail":"保护尾端晶核，把它拖到深层中转站。" if encounters.cargo_carried() else "找到外环的招财大晶核洞。"}
	return {"title":Encounters.TITLES[1],"detail":"挖开东北深处的巢壁，破坏虫卵创造破绽。"}
