extends RefCounted
## Independent run rules. Presentation reuses the project's original art.
const ACTIVE_SLOTS = 4
const PASSIVE_SLOTS = 6
const EXPEDITION_SLOTS = 25
const MAX_LEVEL = 4
const POWER_LIMIT = 8
const POWER_STEP = .03
const FAMILIES = ["storm", "blade", "plague", "brood"]
const ACTIVES = ["chain", "orb", "lance", "blade", "pool", "spore", "hunter", "nest", "shell", "cleave", "prism"]
const LINKS = {
	"chain_orb": {"parts": ["chain", "orb"], "title": "双向雷网", "effect": "电链接通雷卫，从另一侧放出紫色电链。雷卫优先电击其他敌人。", "fusion": "storm_fused"},
	"lance_blade": {"parts": ["lance", "blade"], "title": "骨刺绽裂", "effect": "环刃切中被骨矛扎过的敌人，骨刺碎成一圈飞刃。", "fusion": "blade_fused"},
	"pool_spore": {"parts": ["pool", "spore"], "title": "毒潭喷发", "effect": "孢子命中潭内敌人，消耗毒潭，沿飞行方向推出毒雾。", "fusion": "plague_fused"},
	"hunter_nest": {"parts": ["hunter", "nest"], "title": "猎虫投刺", "effect": "一批巢刺由猎虫带到精英身边，再向外散射。", "fusion": "brood_fused"},
	"orb_lance": {"parts": ["orb", "lance"], "title": "折向骨矛", "effect": "每轮一支骨矛经过雷卫后折向侧敌，保留穿透。"},
	"chain_pool": {"parts": ["chain", "pool"], "title": "潭边放电", "effect": "电链首次掠过毒潭时，沿潭边放电，扫击潭内敌人。"},
	"orb_spore": {"parts": ["orb", "spore"], "title": "绕身孢子", "effect": "每轮一枚孢子挂在雷卫上，碰到贴身敌人才爆开。"},
	"chain_hunter": {"parts": ["chain", "hunter"], "title": "猎物回雷", "effect": "每轮第一只扑中敌人的猎虫引来落雷，造成额外雷伤。"},
	"blade_pool": {"parts": ["blade", "pool"], "title": "拖行毒带", "effect": "移动中用环刃扫过潭边，消耗一点毒潭时长，身后留下短毒带。"},
	"lance_nest": {"parts": ["lance", "nest"], "title": "穿廊刺列", "effect": "一批棘刺跟着骨矛的射线穿过前排。"},
	"blade_hunter": {"parts": ["blade", "hunter"], "title": "猎虫回防", "effect": "环刃切中贴身小怪后，调一只猎虫折返扑咬并击退它。"},
	"spore_nest": {"parts": ["spore", "nest"], "title": "伏地毒刺", "effect": "一枚巢刺钉在孢子爆点，等后续敌人踩中时毒爆。"},
	"shell_lance": {"parts": ["shell", "lance"], "title": "碎甲骨钻", "effect": "重弹砸破甲壳，放出一枚贯穿后排的骨钻。骨钻撞墙或飞到尽头时碎爆。"},
	"cleave_blade": {"parts": ["cleave", "blade"], "title": "双螯夹断", "effect": "螯镰挥斩后，双螯在受击处合拢，夹伤附近敌人并把小怪卷向中心。"},
	"prism_orb": {"parts": ["prism", "orb"], "title": "三色棱镜", "effect": "雷卫把随机齐射压成一枚追踪棱弹。爆开时轮换麻痹、撕裂和毒潭。"}
}
const FUSED = ["storm_fused", "blade_fused", "plague_fused", "brood_fused"]
const ORGAN_ART = {
	"chain": "tesla", "orb": "emp", "lance": "sniper", "blade": "boneblade",
	"pool": "toxin", "spore": "parasite", "hunter": "drone_bay", "nest": "mine_spawner",
	"shell": "cannon", "cleave": "shotgun", "prism": "flak",
	"conductor": "chip_chain", "static": "chip_control", "critical": "chip_piercing",
	"hemorrhage": "chip_shrapnel", "infection": "chip_exploding", "mire": "mine",
	"mark": "drone_unit", "swarm": "repair_bay", "vitality": "repair",
	"haste": "chip_mammoth", "magnet": "scrap_bay", "stride": "fuel", "carapace": "shield", "salve": "repair_drone",
	"storm_fused": "tesla", "blade_fused": "sniper", "plague_fused": "toxin", "brood_fused": "drone_bay"
}
const NAMES = {"storm":"雷暴传导", "blade":"血刃穿杀", "plague":"疫潮蔓延", "brood":"虫群猎杀", "neutral":"生存补强"}
const COLORS = {"storm":Color("86dcff"), "blade":Color("ff7493"), "plague":Color("a8ec8c"), "brood":Color("ebc27a"), "neutral":Color("e3dfce")}
const STARTERS = {"storm":"chain", "blade":"lance", "plague":"pool", "brood":"hunter"}
const CONTRACTS = {
	"vow_glass":{"name":"脆壳狂怒","family":"neutral","kind":"contract","role":"契约 · 以命换伤","text":"全部伤害 ×1.45，本局最大生命降低 25%。"},
	"vow_overclock":{"name":"失控超频","family":"storm","kind":"contract","role":"契约 · 攻守取舍","text":"全部攻击频率 ×1.35；冲刺回复延长 1 秒。"},
	"vow_ricochet":{"name":"骨弹折射","family":"blade","kind":"contract","role":"契约 · 跳弹","text":"穿透耗尽的骨矛与棘刺会跳向额外目标；射击直接伤害降低 15%。"},
	"vow_domain":{"name":"腐土领主","family":"plague","kind":"contract","role":"契约 · 控场取舍","text":"毒潭范围与持续时间 ×1.4；移动速度降低 15%。"},
	"vow_hunt":{"name":"巢王献祭","family":"brood","kind":"contract","role":"契约 · 虫群代价","text":"额外 3 只猎虫、每轮 6 枚巢刺；最大生命降低 20%。没有对应技能时暂不生效。"}
}
const CARDS = {
	"chain": {"name":"裂空电链", "family":"storm", "kind":"active", "role":"连锁 · 直伤", "steps":["每 0.85 秒发出一枚电弹，命中后逐个弹向最多 3 个目标，每跳基础伤害 16", "电弹 3 → 5 跳，伤害 16 → 22", "同时发出两枚电弹，每枚 6 跳", "同时三枚电弹，每枚 8 跳，末跳雷爆"]},
	"orb": {"name":"游离雷卫", "family":"storm", "kind":"active", "role":"环绕 · 导电", "steps":["2 枚雷卫环绕，接触电击并标记导电", "雷卫 2 → 3；半径扩大", "雷卫 3 → 4；接触激发短电链", "6 枚雷卫；周期向外放电"]},
	"lance": {"name":"脊骨穿刺", "family":"blade", "kind":"active", "role":"射击 · 穿透", "steps":["每 0.60 秒发射 2 枚骨矛，各穿透 2 个目标", "骨矛 2 → 3；伤害提高", "骨矛 3 → 5；穿透 4 个目标", "双层七矛扇；贯穿 6 个目标"]},
	"blade": {"name":"赤骨环刃", "family":"blade", "kind":"active", "role":"近战 · 出血", "steps":["3 把骨刃环绕切割，造成出血", "骨刃 3 → 4；回转更快", "6 把骨刃；每次命中叠加出血", "8 把骨刃；每圈向外甩出飞刃"]},
	"pool": {"name":"腐蚀毒潭", "family":"plague", "kind":"active", "role":"区域 · 持续", "steps":["每 1.8 秒发射酸弹，落地铺出毒潭，腐蚀并减速", "同时发射 2 枚酸弹，范围扩大", "同时发射 3 枚，毒潭持续更久", "同时发射 4 枚，毒潭周期扩张"]},
	"spore": {"name":"寄生孢群", "family":"plague", "kind":"active", "role":"追踪 · 爆发", "steps":["3 枚追踪孢子命中炸开，留下毒素", "孢子 3 → 5；爆炸范围扩大", "孢子 5 → 7；击中分裂出毒潭", "孢子 9 枚；连爆伤害提高"]},
	"hunter": {"name":"裂甲猎虫", "family":"brood", "kind":"active", "role":"召唤 · 集火", "steps":["2 只猎虫飞扑，接触时撕咬，优先锁定精英与首领", "猎虫 2 → 3，攻击更快", "5 只猎虫，标记目标承受额外伤害", "7 只猎虫，击杀触发群体扑击"]},
	"nest": {"name":"巢心棘雨", "family":"brood", "kind":"active", "role":"召唤 · 齐射", "steps":["每 1.35 秒从虫群中射出 4 枚追踪棘刺", "棘刺 4 → 6", "棘刺 8 枚；贯穿第二目标", "棘刺 12 枚；命中首领触发副射"]},
	"shell": {"name":"骨壳重弹", "family":"neutral", "kind":"active", "role":"物理 · 爆破", "steps":["发射重弹，击中后炸伤附近敌人", "爆炸范围和伤害提高", "装填更快，爆炸进一步扩大", "发射两枚重弹"]},
	"cleave": {"name":"螯镰斩", "family":"blade", "kind":"active", "role":"近战 · 挥砍", "steps":["头部双螯朝最近的敌人挥斩，扫出流血", "镰刃伸得更远", "挥刀更快，镰刃更长", "更宽的镰斩带出交错刀痕"]},
	"prism": {"name":"混沌弹囊", "family":"neutral", "kind":"active", "role":"随机 · 齐射", "steps":["每轮随机发出三枚电弹、穿透骨刺或爆炸孢弹", "每轮四枚弹", "每轮五枚弹，伤害提高", "每轮七枚弹"]},
	"conductor": {"name":"导电神经", "family":"storm", "kind":"passive", "role":"联动 · 跳电", "steps":["电链每跳额外伤害 +8%；导电目标再多一跳", "每跳额外伤害 +12%", "每跳额外伤害 +16%", "每跳额外伤害 +20%；导电持续约 6 秒"]},
	"static": {"name":"雷步回路", "family":"storm", "kind":"passive", "role":"冲刺 · 放电", "steps":["每次冲刺释放 2 条电链", "冲刺释放 3 链", "冲刺释放 4 链；回复缩短", "冲刺释放 6 链；电击引发雷爆"]},
	"critical": {"name":"锐化复眼", "family":"blade", "kind":"passive", "role":"暴击 · 伤害", "steps":["暴击率 +12%；暴击造成 2 倍伤害", "暴击率 +24%", "暴击率 +36%", "暴击率 +48%；暴击伤害变为 2.6 倍"]},
	"hemorrhage": {"name":"血宴倒钩", "family":"blade", "kind":"passive", "role":"出血 · 斩杀", "steps":["骨矛也造成出血；流血敌人受伤 +10%", "流血敌人受伤 +20%", "流血敌人受伤 +30%；低血量斩杀", "出血击杀喷射三枚穿透骨矛"]},
	"infection": {"name":"疫爆孢囊", "family":"plague", "kind":"passive", "role":"毒杀 · 连爆", "steps":["染毒敌人死亡引发毒爆，可传播毒素", "毒爆范围扩大 20%", "毒爆伤害提高；传播更久", "毒爆范围扩大 50%；残留小毒潭"]},
	"mire": {"name":"腐土根系", "family":"plague", "kind":"passive", "role":"区域 · 控场", "steps":["毒潭范围 +15%；减速加强", "毒潭范围 +30%", "毒潭范围 +45%；接触叠加腐蚀", "毒潭范围 +60%；毒杀延长附近毒潭"]},
	"mark": {"name":"蜂王号令", "family":"brood", "kind":"passive", "role":"标记 · 猎王", "steps":["对首领和精英的虫群伤害 +25%", "猎王伤害 +50%", "猎王伤害 +75%。标记击杀回复 2 生命，间隔 4 秒", "猎王伤害 +100%。标记击杀提前一次猎虫扑击，间隔 2 秒"]},
	"swarm": {"name":"共生巢群", "family":"brood", "kind":"passive", "role":"召唤 · 数量", "steps":["猎虫 +1；巢刺 +2", "猎虫 +2；巢刺 +4", "猎虫 +3；巢刺 +6", "猎虫 +4；巢刺 +8；每次冲刺召唤齐射"]},
	"vitality": {"name":"再生甲壳", "family":"neutral", "kind":"passive", "role":"生存 · 回复", "steps":["每阶最大生命 +18，立刻回复 12", "最大生命 +36。5 秒未受伤后每秒回复 0.15", "最大生命 +54。5 秒未受伤后每秒回复 0.30", "最大生命 +72。5 秒未受伤后每秒回复 0.45"]},
	"haste": {"name":"急速神经", "family":"neutral", "kind":"passive", "role":"攻速 · 全局", "steps":["全部攻击频率 +12%", "全部攻击频率 +24%", "全部攻击频率 +36%", "全部攻击频率 +48%"]},
	"magnet": {"name":"拾荒触须", "family":"neutral", "kind":"passive", "role":"经验 · 拾取", "steps":["战利品拾取半径 +55，晶片经验 +5%", "拾取半径 +110，晶片经验 +10%", "拾取半径 +165，晶片经验 +15%", "拾取半径 +220，晶片经验 +20%"]},
	"stride": {"name":"疾行足节", "family":"neutral", "kind":"passive", "role":"走位 · 冲刺", "steps":["移动速度 +10%；冲刺回复缩短 0.35 秒", "移速 +20%；回复缩短 0.70 秒", "移速 +30%；回复缩短 1.05 秒", "移速 +40%；回复缩短 1.40 秒"]},
	"carapace": {"name":"硬甲节", "family":"neutral", "kind":"passive", "expedition_only":true, "role":"防御 · 减伤", "steps":["受伤减少 4%", "受伤减少 8%", "受伤减少 12%", "受伤减少 16%"]},
	"salve": {"name":"回生腺", "family":"neutral", "kind":"passive", "expedition_only":true, "role":"回复 · 治疗晶片", "steps":["治疗晶片回复量 +10%", "治疗晶片回复量 +20%", "治疗晶片回复量 +30%", "治疗晶片回复量 +40%"]}
}

const FUSION_CARDS = {
	"storm_fused": {"name":"束雷节", "family":"storm", "kind":"active", "role":"二合 · 正面集火", "steps":["将环绕和分流收束为一道窄束雷击，优先打精英和首领。导电神经加强对已导电目标的雷击。"]},
	"blade_fused": {"name":"回骨节", "family":"blade", "kind":"active", "role":"二合 · 直线穿杀", "steps":["骨矛沿原路折返，去回各能命中同一目标。锐化复眼和血宴倒钩继续作用于骨矛。"]},
	"plague_fused": {"name":"腐蚀囊", "family":"plague", "kind":"active", "role":"二合 · 定点腐蚀", "steps":["只保留一口深潭。敌人停留越久，腐蚀越深。腐土根系拓宽深潭，疫爆孢囊传播毒杀。"]},
	"brood_fused": {"name":"猎巢节", "family":"brood", "kind":"active", "role":"二合 · 虫群集火", "steps":["猎虫轮流扑向同一只高威胁目标，巢刺也往那里集中。蜂王号令和共生巢群继续生效。"]}
}

static func card(id: String) -> Dictionary:
	return CARDS.get(id, FUSION_CARDS.get(id, {}))

static func links_for(id: String) -> Array:
	var result = []
	for key in LINKS:
		if id in LINKS[key].parts: result.append(key)
	return result

static func fusion_parts(id: String) -> Array:
	for recipe in LINKS.values():
		if recipe.get("fusion", "") == id: return recipe.parts
	return []

static func level_of(build:Dictionary, id:String)->int:
	return int(build.get(id,0))

static func count_slots(build:Dictionary, kind:String)->int:
	var count=0
	for id in build:
		if card(id).get("kind", "") == kind: count+=1
	return count

static func has_free_slot(build: Dictionary, kind: String, expedition: bool) -> bool:
	if expedition: return build.size() < EXPEDITION_SLOTS
	var limit = ACTIVE_SLOTS if kind == "active" else PASSIVE_SLOTS
	return count_slots(build, kind) < limit

static func points(build:Dictionary, family:String)->int:
	var total=0
	for id in build:
		if card(id).get("family", "") == family: total+=int(build[id])
	return total

static func tier(build:Dictionary, family:String)->int:
	return mini(3,points(build,family)/2)

static func legal(build:Dictionary, banished:Dictionary, expedition: bool = false, allow_replacement: bool = false)->Array:
	var result=[]
	var consumed = []
	for id in FUSED:
		if build.has(id): consumed.append_array(fusion_parts(id))
	var can_replace = expedition and allow_replacement
	for id in CARDS:
		if id in consumed or banished.has(id) or level_of(build,id)>=MAX_LEVEL: continue
		if not expedition and CARDS[id].get("expedition_only", false): continue
		var kind: String = CARDS[id].kind
		if not can_replace and not build.has(id) and not has_free_slot(build, kind, expedition): continue
		result.append(id)
	return result

static func matching_card(build: Dictionary, banished: Dictionary, rng: RandomNumberGenerator, exclude: Array, expedition: bool = false) -> String:
	if build.is_empty(): return ""
	var candidates = legal(build, banished, expedition)
	var matches = candidates.filter(func(id): return build.has(id))
	if matches.is_empty():
		matches = candidates.filter(func(id): return points(build, CARDS[id].family) > 0)
	# When every matching organ is mastered, its copy can be recycled for ore.
	if matches.is_empty(): matches = build.keys()
	var fresh = matches.filter(func(id): return id not in exclude)
	if not fresh.is_empty(): matches = fresh
	return matches[rng.randi_range(0, matches.size() - 1)]

static func offer(build:Dictionary, banished:Dictionary, rng:RandomNumberGenerator, exclude:Array=[], guaranteed:String="", power_available: bool = true, featured: String = "", expedition: bool = false)->Array:
	var pool = legal(build, banished, expedition, true)
	pool.erase(guaranteed)
	if build.is_empty():
		pool=pool.filter(func(id):return CARDS[id].kind=="active")
	var preferred=pool.filter(func(id):return id not in exclude)
	var result=[] if guaranteed.is_empty() else [guaranteed]
	if featured in pool:
		result.append(featured)
		pool.erase(featured)
		preferred.erase(featured)
	if preferred.size()>=3-result.size(): pool=preferred
	while not pool.is_empty() and result.size()<3:
		var weights=[]
		var total=0.0
		for id in pool:
			var synergy=points(build,CARDS[id].family) if CARDS[id].family!="neutral" else 0
			var weight=1.0 + minf(4.0,synergy*.55) + (2.2 if build.has(id) else 0.0)
			# A second active is useful early; never force all three choices into one route.
			if CARDS[id].kind=="active" and count_slots(build,"active")<2:weight+=2.0
			if result.size()==2 and result.all(func(chosen):return CARDS[chosen].family==CARDS[id].family):weight*=.22
			weights.append(weight);total+=weight
		var roll=rng.randf()*total
		var pick=pool.size()-1
		for i in pool.size():
			roll-=weights[i]
			if roll<=0:pick=i;break
		result.append(pool[pick]);pool.remove_at(pick)
	# Eventually every slot may be full and mastered. These give an honest endless sink.
	for id in ["feast", "power" if power_available else "ore", "refresh"]:
		if result.size()<3:result.append(id)
	return result

static func name_of(id:String)->String:
	if CONTRACTS.has(id):return CONTRACTS[id].name
	return {"feast":"饱餐一顿", "power":"极限增幅", "refresh":"晶片共鸣", "ore":"回收矿石"}.get(id,card(id).get("name",id))

static func effect(id:String, next_level:int)->String:
	if CONTRACTS.has(id):return CONTRACTS[id].text
	if id=="feast":return "立刻回复最大生命的 20%"
	if id=="power":return "全部伤害 +3%，本局最多累计 +24%"
	if id=="refresh":return "吸取地上全部经验晶片"
	if id=="ore":return "获得 8 矿石"
	var steps: Array = card(id).steps
	return steps[clampi(next_level-1,0,steps.size()-1)]

static func boss_offer(build:Dictionary, banished:Dictionary, contracts:Dictionary, rng:RandomNumberGenerator, exclude:Array=[], guaranteed:String="", power_available: bool = true, expedition: bool = false)->Array:
	var result=offer(build,banished,rng,exclude,guaranteed,power_available,"",expedition)
	var pool=[]
	for id in CONTRACTS:
		if not contracts.has(id) and not banished.has(id):pool.append(id)
	if not pool.is_empty():
		var preferred=pool.filter(func(id):return id not in exclude)
		if not preferred.is_empty():pool=preferred
		result[2]=pool[rng.randi_range(0,pool.size()-1)]
	return result

static func milestone(family:String, stage:int)->String:
	var texts={
		"storm":["电击施加导电。导电敌人受电伤 +20%，首领 +35%", "击杀跳电；电链增加分支", "导电击杀在目标脚下触发雷爆"],
		"blade":["骨矛穿透 +1；骨刃会造成出血", "对出血目标暴击率 +20%", "出血敌人低于 18% 生命时斩杀"],
		"plague":["毒潭使目标减速并持续染毒", "染毒敌人死亡传播毒爆", "毒杀留下残潭；毒潭持续扩张"],
		"brood":["猎虫优先攻击精英与首领", "猎虫击中标记猎物；棘刺追加伤害", "标记击杀提前一次猎虫扑击，间隔 2 秒"]}
	return texts.get(family,["","",""])[clampi(stage-1,0,2)]
