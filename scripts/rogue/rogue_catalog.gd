extends RefCounted
## Independent run rules. Presentation reuses the project's original art.
const ACTIVE_SLOTS = 4
const PASSIVE_SLOTS = 6
const EXPEDITION_SLOTS = 25
const MAX_LEVEL = 10
const PATTERN_LEVELS = 4
const HUNTER_COUNTS = [2, 3, 5, 7, 7, 8, 8, 9, 9, 10]
const DAMAGE_PER_EXTRA_LEVEL = .08
const PASSIVE_STRENGTH_PER_EXTRA_LEVEL = .5
const POWER_LIMIT = 8
const POWER_STEP = .03
const FAMILIES = ["storm", "blade", "plague", "brood"]
const ELEMENT_ORDER = ["water", "earth", "fire", "wind", "holy", "undead"]
const BRANCH_ACTIVES = [
	"fault_spines", "stone_roller", "shale_pit", "basalt_guard",
	"hook_gust", "roving_eye", "slipstream", "pinch_kites",
	"sun_lance", "mirror_ray", "vigil_mine", "sanctuary", "halochakram",
	"wraith_hook", "shade_nest", "ossuary_mark", "rattle_chain",
]
const ACTIVES = [
	"chain", "orb", "lance", "blade", "pool", "spore", "hunter", "nest", "shell", "cleave", "prism",
	"ember_helix", "cinder_ray", "flare_claw", "magma_lob", "tide_sickle", "pressure_wave", "gel_lash", "gel_glob",
	"fault_spines", "stone_roller", "shale_pit", "basalt_guard",
	"hook_gust", "roving_eye", "slipstream", "pinch_kites",
	"sun_lance", "mirror_ray", "vigil_mine", "sanctuary", "halochakram",
	"wraith_hook", "shade_nest", "ossuary_mark", "rattle_chain",
]
const LINKS = {
	"chain_orb": {"parts": ["chain", "orb"], "title": "双向雷网", "effect": "电链接通雷卫，从另一侧继续放电。雷卫优先电击其他敌人。", "fusion": "storm_fused"},
	"lance_blade": {"parts": ["lance", "blade"], "title": "骨刺绽裂", "effect": "骨矛留下标记。附近的环刃追斩标记目标，造成追加伤害并向四周甩出飞刃。", "fusion": "blade_fused"},
	"pool_spore": {"parts": ["pool", "spore"], "title": "毒潭喷发", "effect": "孢子命中潭内敌人，消耗毒潭，沿飞行方向推出毒雾。", "fusion": "plague_fused"},
	"hunter_nest": {"parts": ["hunter", "nest"], "title": "猎虫投刺", "effect": "猎虫把巢刺带给精英或首领，扎伤主目标后向外散射。", "fusion": "brood_fused"},
	"orb_lance": {"parts": ["orb", "lance"], "title": "折向骨矛", "effect": "每轮一支骨矛经过雷卫后折向侧敌，保留穿透。"},
	"chain_pool": {"parts": ["chain", "pool"], "title": "潭边放电", "effect": "电链首次掠过毒潭时，沿潭边放电，扫击潭内敌人。"},
	"orb_spore": {"parts": ["orb", "spore"], "title": "绕身孢子", "effect": "每轮一枚孢子挂在雷卫上，碰到贴身敌人才爆开。"},
	"chain_hunter": {"parts": ["chain", "hunter"], "title": "猎物回雷", "effect": "每轮第一只扑中敌人的猎虫引来落雷，造成额外雷伤。"},
	"blade_pool": {"parts": ["blade", "pool"], "title": "拖行毒带", "effect": "移动中用环刃扫过潭边，消耗一点毒潭时长，身后留下短毒带。"},
	"lance_nest": {"parts": ["lance", "nest"], "title": "穿廊刺列", "effect": "一批棘刺跟着骨矛的射线穿过前排。"},
	"blade_hunter": {"parts": ["blade", "hunter"], "title": "猎虫回防", "effect": "环刃切中近身敌人后，调一只猎虫折返追加扑咬，并击退小怪。"},
	"spore_nest": {"parts": ["spore", "nest"], "title": "伏地毒刺", "effect": "一枚巢刺钉在孢子爆点，等后续敌人踩中时毒爆。"},
	"shell_lance": {"parts": ["shell", "lance"], "title": "碎甲骨钻", "effect": "重弹砸碎甲壳并追加伤害，放出一枚骨钻，停下时碎爆。"},
	"cleave_blade": {"parts": ["cleave", "blade"], "title": "双螯夹断", "effect": "螯镰挥斩后，双螯在受击处合拢，夹伤附近敌人并把小怪卷向中心。"},
	"prism_orb": {"parts": ["prism", "orb"], "title": "三色棱镜", "effect": "雷卫把随机齐射压成一枚追踪棱弹。爆开时轮换麻痹、撕裂和毒潭。"},
	"helix_ray": {"parts": ["ember_helix", "cinder_ray"], "title": "灼纹共振", "effect": "熔芯束留下 2 秒灼纹，双螺焰命中灼纹目标时伤害提高 35%。"},
	"claw_magma": {"parts": ["flare_claw", "magma_lob"], "title": "卷熔斩", "effect": "熔螯扫到前方的熔浆时，卷起熔浆，斩击更宽且伤害提高 35%。"},
	"sickle_wave": {"parts": ["tide_sickle", "pressure_wave"], "title": "回流切割", "effect": "压潮锋留下 2 秒水痕，回潮刃返程命中水痕目标时伤害提高 40%。"},
	"lash_glob": {"parts": ["gel_lash", "gel_glob"], "title": "凝浆连爆", "effect": "凝胶鞭毛留下 2 秒黏胶，弹浆泡击中时引爆黏胶，扩大喷溅半径。"},
	"fault_roller": {"parts": ["fault_spines", "stone_roller"], "title": "碎岩连震", "branch": "rock", "effect": "两件武器先后打中同一目标，震落石片，追加一次小范围碎岩冲击。"},
	"pit_bastion": {"parts": ["shale_pit", "basalt_guard"], "title": "岩盾合围", "branch": "pull", "effect": "两件武器先后打中同一目标，追加一次崩震，把附近小怪拢向受击处。"},
	"eye_bend": {"parts": ["hook_gust", "roving_eye"], "title": "风眼折射", "branch": "gust", "effect": "两件武器先后打中同一目标，蹿出一股侧风，推开附近小怪并追加风伤。"},
	"wake_kites": {"parts": ["slipstream", "pinch_kites"], "title": "夹风回涌", "branch": "gust", "effect": "两件武器先后打中同一目标，叠出一股回风，追加风伤并推开附近小怪。"},
	"noon_mirror": {"parts": ["sun_lance", "mirror_ray"], "title": "正午聚焦", "branch": "flash", "effect": "两件武器先后打中同一目标，在受击处聚成一次范围光爆。"},
	"vigil_wall": {"parts": ["vigil_mine", "sanctuary"], "title": "守夜回光", "branch": "heal", "effect": "两件武器先后打中同一目标，光爆命中后额外回复少量头部生命。"},
	"prism_halo": {"parts": ["prism", "halochakram"], "title": "折彩合曜", "branch": "flash", "effect": "混沌弹囊与游曜盘先后打中同一目标，在受击处引发范围光爆。"},
	"hook_bones": {"parts": ["wraith_hook", "rattle_chain"], "title": "钩骨反噬", "branch": "bone", "effect": "两件武器先后打中同一目标，在半秒内引发一次延迟的碎骨爆。"},
	"shade_seal": {"parts": ["shade_nest", "ossuary_mark"], "title": "骸哨引葬", "branch": "bone", "effect": "骨针与骨印先后打中同一目标，留下一次延迟的碎骨爆。"},
	"mine_fault_eye":{"parts":["fault_spines","roving_eye"],"title":"裂脊扬风","branch":"gust","element":"wind","effect":"裂地锥与游风眼先后命中同一目标，激起风压，推开周围小怪。"},
	"mine_roller_gust":{"parts":["stone_roller","hook_gust"],"title":"旋风碎岩","branch":"rock","element":"earth","effect":"滚岩囊与折风矢先后命中同一目标，在受击处震落碎岩。"},
	"mine_pit_kites":{"parts":["shale_pit","pinch_kites"],"title":"风剪陷井","branch":"pull","element":"earth","effect":"沉砾井与对流刃先后命中同一目标，崩震将附近小怪拉入井心。"},
	"mine_bastion_gust":{"parts":["basalt_guard","hook_gust"],"title":"玄甲折风","branch":"gust","element":"wind","effect":"玄甲盾与折风矢先后命中同一目标，释放侧风，推开附近小怪。"},
	"mine_fault_pit":{"parts":["fault_spines","shale_pit"],"title":"地陷回震","branch":"rock","effect":"裂地锥与沉砾井先后命中同一目标，受击处崩裂，碎岩伤及周围敌人。"},
}
const MINE_ACT2_LINKS := ["helix_ray","claw_magma","fault_roller","pit_bastion","eye_bend",
	"mine_fault_eye","mine_roller_gust","mine_pit_kites","mine_bastion_gust","mine_fault_pit"]

static func campaign_link_recipes() -> Array:
	return LINKS.keys().filter(func(key: String): return not key.begins_with("mine_"))

const FUSED = ["storm_fused", "blade_fused", "plague_fused", "brood_fused"]
const ELEMENT_NAMES = {"neutral": "无属性", "water": "水", "earth": "土", "fire": "火", "wind": "风", "holy": "圣", "undead": "不死"}
const ELEMENT_COLUMN = {"neutral": 0, "water": 1, "earth": 2, "fire": 3, "wind": 4, "holy": 5, "undead": 6}
const ELEMENT_COLORS = {
	"neutral": Color("dedbd1"), "water": Color("68c5ff"), "earth": Color("cdac70"),
	"fire": Color("ff8b56"), "wind": Color("8ce9b8"), "holy": Color("fff2a9"), "undead": Color("c695ff"),
}
const WEAPON_ELEMENTS = {
	"pool": "water", "spore": "water", "shell": "fire", "lance": "fire",
	"chain": "wind", "orb": "wind", "cleave": "earth", "blade": "earth",
	"prism": "holy", "hunter": "undead", "nest": "undead",
	"ember_helix": "fire", "cinder_ray": "fire", "flare_claw": "fire", "magma_lob": "fire",
	"tide_sickle": "water", "pressure_wave": "water", "gel_lash": "water", "gel_glob": "water",
	"fault_spines": "earth", "stone_roller": "earth", "shale_pit": "earth", "basalt_guard": "earth",
	"hook_gust": "wind", "roving_eye": "wind", "slipstream": "wind", "pinch_kites": "wind",
	"sun_lance": "holy", "mirror_ray": "holy", "vigil_mine": "holy", "sanctuary": "holy", "halochakram": "holy",
	"wraith_hook": "undead", "shade_nest": "undead", "ossuary_mark": "undead", "rattle_chain": "undead",
	"plague_fused": "water", "storm_fused": "wind", "blade_fused": "fire", "brood_fused": "undead",
}
# Gravity's Ragnarok Online Lv.1 table, with the seven supported columns and rows.
# Rows defend. Columns attack in ELEMENT_COLUMN order.
const ELEMENT_DAMAGE = {
	"neutral": [100, 100, 100, 100, 100, 100, 100],
	"water":   [100,  25, 100,  90, 150, 100, 100],
	"earth":   [100, 100,  25, 150,  90, 100, 100],
	"fire":    [100, 150,  90,  25, 100, 100,  90],
	"wind":    [100,  90, 150, 100,  25, 100, 100],
	"holy":    [100, 100, 100, 100, 100,   0, 125],
	"undead":  [100, 100, 100, 125, 100, 125,   0],
}

static func attack_element(source: String) -> String:
	if ELEMENT_NAMES.has(source): return source
	if LINKS.has(source): return link_element(source)
	return WEAPON_ELEMENTS.get(source, "neutral")

static func link_element(key: String) -> String:
	if not LINKS.has(key): return ""
	if LINKS[key].has("element"): return LINKS[key].element
	var parts: Array = LINKS[key].parts
	var first: String = WEAPON_ELEMENTS.get(parts[0], "neutral")
	return first if first == WEAPON_ELEMENTS.get(parts[1], "neutral") else ""

static func element_key(element: String) -> String:
	return ELEMENT_NAMES[element] if element == "neutral" else ELEMENT_NAMES[element] + "系"

static func element_caption(element: String) -> String:
	return ExpeditionText.text(element_key(element))

static func element_percent(attack: String, defense: String) -> int:
	var index: int = ELEMENT_COLUMN.get(attack, -1)
	return ELEMENT_DAMAGE[defense][index] if index >= 0 and ELEMENT_DAMAGE.has(defense) else 100
const ORGAN_ART = {
	"chain": "tesla", "orb": "emp", "lance": "sniper", "blade": "boneblade",
	"pool": "toxin", "spore": "parasite", "hunter": "drone_bay", "nest": "mine_spawner",
	"shell": "cannon", "cleave": "shotgun", "prism": "flak",
	"ember_helix": "flame", "cinder_ray": "sniper", "flare_claw": "boneblade", "magma_lob": "rocket",
	"tide_sickle": "boneblade", "pressure_wave": "sonic", "gel_lash": "parasite", "gel_glob": "toxin",
	"fault_spines": "sniper", "stone_roller": "cannon", "shale_pit": "blackhole", "basalt_guard": "shield",
	"hook_gust": "rocket", "roving_eye": "sonic", "slipstream": "fuel", "pinch_kites": "flak",
	"sun_lance": "tesla", "mirror_ray": "emp", "vigil_mine": "mine", "sanctuary": "repair", "halochakram": "boneblade",
	"wraith_hook": "parasite", "shade_nest": "drone_bay", "ossuary_mark": "toxin", "rattle_chain": "mine_spawner",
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
	"vow_overclock":{"name":"失控超频","family":"storm","kind":"contract","role":"契约 · 攻守取舍","text":"攻击频率 +35%，冲刺距离 −15%。"},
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
	"ember_helix": {"name":"双螺焰", "family":"neutral", "kind":"active", "expedition_only":true, "role":"螺旋 · 穿透", "steps":[
		"两股火梭沿相反的螺旋轨道穿行，各能穿过一个目标", "螺旋张开，每股可穿过两个目标",
		"火梭更粗，沿更宽的螺旋穿过三个目标", "内外两对火梭交缠，共四道火轨，每道可穿过五个目标"]},
	"cinder_ray": {"name":"熔芯束", "family":"neutral", "kind":"active", "expedition_only":true, "role":"激光 · 持续扫射", "steps":[
		"短暂蓄力后，以细束追扫目标，连续打三拍", "光束加宽加长，连续打四拍",
		"热束再加宽，连续打五拍，可穿过更多目标", "粗束连续打七拍，最后在最远的受击处炸开"]},
	"flare_claw": {"name":"熔螯", "family":"neutral", "kind":"active", "expedition_only":true, "role":"近身 · 重斩", "steps":[
		"蓄力后从挂载节挥出火刃，扫击并推退贴身小怪", "扩大挥砍范围，斩得更重",
		"第一刀后追加一道反向斩击", "交叉斩后再向前伸出一记重斩，推退更远"]},
	"magma_lob": {"name":"熔滴囊", "family":"neutral", "kind":"active", "expedition_only":true, "role":"抛射 · 熔浆", "steps":[
		"抛出滚烫液滴，落地喷溅，留下短暂灼烧地面的熔浆", "喷溅扩大，熔浆持续更久",
		"喷溅更重，熔浆区域扩大", "重型熔滴落地后，熔浆在半秒后再喷发一次并向外扩开"]},
	"tide_sickle": {"name":"回潮刃", "family":"neutral", "kind":"active", "expedition_only":true, "role":"回旋 · 双程切割", "steps":[
		"水刃旋转飞出，绕过弯头再从另一侧回到挂载节。去程和回程可分别伤敌。", "两段弧线拉开，覆盖范围扩大。",
		"去程更远，回程加宽且切得更重。", "水刃绕出更大的弧线，接回挂载节时炸开一道水花。"]},
	"pressure_wave": {"name":"压潮锋", "family":"neutral", "kind":"active", "expedition_only":true, "role":"横向波锋 · 击退", "steps":[
		"推出一道宽水锋，贯穿前排、推退小怪并短暂减速", "水锋加宽，推力提高",
		"浪锋继续加宽，击退更远，减速延长", "后浪追上前浪，第二道更宽、更快的浪锋再推一次"]},
	"gel_lash": {"name":"凝胶鞭毛", "family":"neutral", "kind":"active", "expedition_only":true, "role":"软体 · 鞭打", "steps":[
		"鞭毛随走位拖摆，接近敌人时甩击。冲刺可主动甩出更重的一鞭", "鞭身伸得更远，末梢击退和减速加强",
		"鞭身换上粗大的亮纹，扫过更宽的范围", "第一鞭后反手抽回，同一目标可连吃两次，冲刺也能触发双抽"]},
	"gel_glob": {"name":"弹浆泡", "family":"neutral", "kind":"active", "expedition_only":true, "role":"反弹 · 溅射", "steps":[
		"软浆球撞墙会反弹，打到敌人会喷溅，并可折向邻近目标", "喷溅加宽，折向距离提高",
		"最多反弹两次，每次折返仍能喷溅", "巨浆泡最多反弹三次，撞墙也会炸伤附近敌人"]},
	"fault_spines": {"name":"裂地锥", "family":"neutral", "kind":"active", "expedition_only":true, "role":"地面 · 连续突刺", "steps":[
		"沿地面逐根顶出三道岩锥，刺伤沿途敌人。", "增加到四道，锥列更长。",
		"五道岩锥依次翻起，刺得更宽。", "七道岩锥连续翻起，末端顶出更宽、更重的大岩锥。"]},
	"stone_roller": {"name":"滚岩囊", "family":"neutral", "kind":"active", "expedition_only":true, "role":"重弹 · 碾压", "steps":[
		"岩球向前滚动，越滚越大，挤开小怪。", "滚得更远，能碾过更多敌人。",
		"初始岩球更大，能穿过成排的敌人。", "巨岩第一次撞敌时震出石片，滚到尽头或撞墙时再碎爆。"]},
	"shale_pit": {"name":"沉砾井", "family":"neutral", "kind":"active", "expedition_only":true, "role":"定点 · 聚怪", "steps":[
		"在目标脚下砸出砾井，两次下沉会伤敌并把小怪拽进井心。", "第三次下沉，聚拢半径扩大。",
		"下沉更强，井心伤害提高。", "连沉三次后整个砾井坍塌，碎岩扫过更大的范围。"]},
	"basalt_guard": {"name":"玄甲盾", "family":"neutral", "kind":"active", "expedition_only":true, "role":"弧盾 · 拦弹", "steps":[
		"虫头前方升起一面弧形岩盾，推开近敌并拦下一枚敌弹。", "两块岩甲接合，可拦两枚敌弹。",
		"弧盾加宽，可拦三枚敌弹。", "三块岩甲最多拦五枚敌弹，第一次挡弹时震飞附近的小怪。"]},
	"hook_gust": {"name":"折风矢", "family":"neutral", "kind":"active", "expedition_only":true, "role":"弧线 · 侧切", "steps":[
		"一束气流沿着弧线绕到侧面，转回前方贯穿敌人。", "飞得更快，转向后能贯穿更多敌人。",
		"绕弧更宽，气流穿透与伤害提高。", "两束气流各走一侧，从不同弧线切入同一片敌群。"]},
	"roving_eye": {"name":"游风眼", "family":"neutral", "kind":"active", "expedition_only":true, "role":"游走 · 推挤", "steps":[
		"一团移动的风眼缓慢追敌，周期扫伤并把旁边小怪甩开。", "风眼更宽，边缘推力提高。",
		"存活更久，能多扫几次。", "放出前后两团风眼，分别追逐独立的敌群。"]},
	"slipstream": {"name":"回风踏", "family":"neutral", "kind":"active", "expedition_only":true, "role":"走位 · 风尾", "steps":[
		"走位时沿最近的移动轨迹扫出风刃。停下会向近敌短挥，冲刺可主动甩出长风尾。", "风尾更长，扫过的路面更宽。",
		"停步时的风刃加长，冲刺过后风尾也更有力。", "风尾扫过后沿原轨迹回涌一次，来回各能命中。"]},
	"pinch_kites": {"name":"对流刃", "family":"neutral", "kind":"active", "expedition_only":true, "role":"双轨 · 合击", "steps":[
		"两束风刃从目标两侧同时划向中心，两路都能切伤。", "拉开两路距离，夹击范围扩大。",
		"两束切得更长、更重。", "双刃交会后炸出风压，推开中心附近的小怪。"]},
	"sun_lance": {"name":"昼光桩", "family":"neutral", "kind":"active", "expedition_only":true, "role":"落点 · 连环", "steps":[
		"标定目标脚边，短暂蓄光后从上方击落一道光。", "落点扩大，中心伤害提高。",
		"光桩打两次，第二落点更远。", "三根光桩依次砸向前方，最后一击产生更大的光爆。"]},
	"mirror_ray": {"name":"折光镜", "family":"neutral", "kind":"active", "expedition_only":true, "role":"折射 · 穿线", "steps":[
		"先把光导向侧面的折射点，再斜切目标，两段射线都伤敌。", "折射线加长加宽。",
		"折射角更大，可以切到更多后排。", "左右各架一面折光镜，两道折线扫过不同路线。"]},
	"vigil_mine": {"name":"长明盏", "family":"neutral", "kind":"active", "expedition_only":true, "role":"陷阱 · 感应", "steps":[
		"落下一盏光雷，短暂充能后被附近敌人触发。", "感应范围与爆光半径扩大。",
		"充能更快，光爆伤害上升。", "第一次引爆后重新点亮一次，等后续敌人靠近再炸。"]},
	"sanctuary": {"name":"晨光壁", "family":"neutral", "kind":"active", "expedition_only":true, "role":"随身 · 攻守", "steps":[
		"向敌人打出一道短光，随后光壁跟着挂载节震荡两次。首次震荡命中可回复少量头部生命。", "光壁变宽，持续三次震荡。",
		"震荡范围与头部回复提升。", "四次震荡，末次命中还会修补受损体节。"]},
	"halochakram": {"name":"游曜盘", "family":"neutral", "kind":"active", "expedition_only":true, "role":"绕敌 · 切割", "steps":[
		"光盘围着目标旋转，周期切伤目标与周围敌人。", "轨道更宽，光盘切割更频繁。",
		"两枚光盘在相反位置绕切。", "三枚光盘合围，消失前同时收向中心，引发光爆。"]},
	"wraith_hook": {"name":"幽骨钩", "family":"neutral", "kind":"active", "expedition_only":true, "role":"牵引 · 直线", "steps":[
		"骨钩沿直线伸出，伤敌并把小怪扯向挂载节。", "钩索加长，拖拽更强。",
		"钩头开口变宽，能捎上旁边的小怪。", "两道钩索从两侧合拢，回抽时再切一次中间的敌人。"]},
	"shade_nest": {"name":"骸哨座", "family":"neutral", "kind":"active", "expedition_only":true, "role":"驻扎 · 召唤", "steps":[
		"在前方放一座短命骸哨，向附近敌人打出较窄的骨针。", "哨座多打一轮，骨针更重。",
		"存活更久，骨针穿得更远。", "左右同时布哨，两座哨的射线在前排交会。"]},
	"ossuary_mark": {"name":"葬骨印", "family":"neutral", "kind":"active", "expedition_only":true, "role":"附着 · 转移", "steps":[
		"骨印粘在敌人身上持续伤敌。宿主死亡时爆开并转移一次。", "骨印跳两次，爆开范围扩大。",
		"附着时间更长，印记跳伤提高。", "优先在两只敌人身上分别挂印，每枚最多转移三次。"]},
	"rattle_chain": {"name":"骨环锁", "family":"neutral", "kind":"active", "expedition_only":true, "role":"布阵 · 封路", "steps":[
		"插下两枚骨桩，周期伤害并减速踩过骨索的敌人。", "拉宽骨桩间距，骨索变粗。",
		"持续更长，脉冲更重。", "三枚骨桩围成三角，三段骨索一起封路。"]},
	"conductor": {"name":"导电神经", "family":"storm", "kind":"passive", "role":"联动 · 跳电", "steps":["电链每跳额外伤害 +8%；导电目标再多一跳", "每跳额外伤害 +12%", "每跳额外伤害 +16%", "每跳额外伤害 +20%；导电持续约 6 秒"]},
	"static": {"name":"雷步回路", "family":"storm", "kind":"passive", "role":"冲刺 · 放电", "steps":["每次冲刺释放 2 条电链", "冲刺释放 3 链", "冲刺释放 4 链", "冲刺释放 5 链"]},
	"critical": {"name":"锐化复眼", "family":"blade", "kind":"passive", "role":"暴击 · 伤害", "steps":["暴击率 +12%；暴击造成 2 倍伤害", "暴击率 +24%", "暴击率 +36%", "暴击率 +48%；暴击伤害变为 2.6 倍"]},
	"hemorrhage": {"name":"血宴倒钩", "family":"blade", "kind":"passive", "role":"出血 · 斩杀", "steps":["骨矛也造成出血；流血敌人受伤 +10%", "流血敌人受伤 +20%", "流血敌人受伤 +30%；低血量斩杀", "出血击杀喷射三枚穿透骨矛"]},
	"infection": {"name":"疫爆孢囊", "family":"plague", "kind":"passive", "role":"毒杀 · 连爆", "steps":["染毒敌人死亡引发毒爆，可传播毒素", "毒爆范围扩大 20%", "毒爆伤害提高；传播更久", "毒爆范围扩大 50%；残留小毒潭"]},
	"mire": {"name":"腐土根系", "family":"plague", "kind":"passive", "role":"区域 · 控场", "steps":["毒潭范围 +15%；减速加强", "毒潭范围 +30%", "毒潭范围 +45%；接触叠加腐蚀", "毒潭范围 +60%；毒杀延长附近毒潭"]},
	"mark": {"name":"蜂王号令", "family":"brood", "kind":"passive", "role":"标记 · 猎王", "steps":["对首领和精英的虫群伤害 +25%", "猎王伤害 +50%", "猎王伤害 +75%。标记击杀回复 2 生命，间隔 4 秒", "猎王伤害 +100%。标记击杀提前一次猎虫扑击，间隔 2 秒"]},
	"swarm": {"name":"共生巢群", "family":"brood", "kind":"passive", "role":"召唤 · 数量", "steps":["猎虫 +1；巢刺 +2", "猎虫 +2；巢刺 +4", "猎虫 +3；巢刺 +6", "猎虫 +4；巢刺 +8；每次冲刺召唤齐射"]},
	"vitality": {"name":"再生甲壳", "family":"neutral", "kind":"passive", "role":"生存 · 回复", "steps":["每阶最大生命 +18，立刻回复 12", "最大生命 +36。5 秒未受伤后每秒回复 0.15", "最大生命 +54。5 秒未受伤后每秒回复 0.30", "最大生命 +72。5 秒未受伤后每秒回复 0.45"]},
	"haste": {"name":"急速神经", "family":"neutral", "kind":"passive", "role":"攻速 · 全局", "steps":["全部攻击频率 +12%", "全部攻击频率 +24%", "全部攻击频率 +36%", "全部攻击频率 +48%"]},
	"magnet": {"name":"拾荒触须", "family":"neutral", "kind":"passive", "role":"经验 · 拾取", "steps":["战利品拾取半径 +55，晶片经验 +5%", "拾取半径 +110，晶片经验 +10%", "拾取半径 +165，晶片经验 +15%", "拾取半径 +220，晶片经验 +20%"]},
	"stride": {"name":"疾行足节", "family":"neutral", "kind":"passive", "role":"走位 · 冲刺", "steps":["移动速度 +10%", "移动速度 +20%", "移动速度 +30%", "移动速度 +40%"]},
	"carapace": {"name":"硬甲节", "family":"neutral", "kind":"passive", "expedition_only":true, "role":"防御 · 减伤", "steps":["受伤减少 4%", "受伤减少 8%", "受伤减少 12%", "受伤减少 16%"]},
	"salve": {"name":"回生腺", "family":"neutral", "kind":"passive", "expedition_only":true, "role":"回复 · 消耗品", "steps":["生命晶片与修复甲片的回复量 +10%", "生命晶片与修复甲片的回复量 +20%", "生命晶片与修复甲片的回复量 +30%", "生命晶片与修复甲片的回复量 +40%"]}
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

static func combat_rank(level: int, levels_per_rank: int) -> int:
	return ceili(float(level) / levels_per_rank)

static func pattern_rank(rank: int) -> int:
	return mini(rank, PATTERN_LEVELS)

static func extra_levels(rank: int) -> int:
	return maxi(0, rank - PATTERN_LEVELS)

static func rank_damage_multiplier(rank: int) -> float:
	return 1.0 + extra_levels(rank) * DAMAGE_PER_EXTRA_LEVEL

static func passive_strength(rank: int) -> float:
	return pattern_rank(rank) + extra_levels(rank) * PASSIVE_STRENGTH_PER_EXTRA_LEVEL

static func count_slots(build:Dictionary, kind:String)->int:
	var count=0
	for id in build:
		if card(id).get("kind", "") == kind: count+=1
	return count

static func has_free_slot(build: Dictionary, kind: String, expedition: bool) -> bool:
	if expedition: return true
	var limit = ACTIVE_SLOTS if kind == "active" else PASSIVE_SLOTS
	return count_slots(build, kind) < limit

static func points(build:Dictionary, family:String, levels_per_rank: int = 1)->int:
	var total=0
	for id in build:
		if card(id).get("family", "") == family: total += combat_rank(build[id], levels_per_rank)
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
	return ExpeditionText.text(name_key(id))

static func name_key(id: String) -> String:
	if CONTRACTS.has(id): return CONTRACTS[id].name
	const REWARDS := {"feast": "饱餐一顿", "power": "极限增幅", "refresh": "晶片共鸣", "ore": "回收矿石"}
	return REWARDS.get(id, card(id).get("name", id))

const EXPEDITION_WEAPON_STEPS = {
	"orb": ["2 枚雷卫慢转，相连的电线电击穿过的敌人，附加导电", "3 枚雷卫围成三角，扩大拦截范围",
		"4 枚雷卫，电网命中后会跳电", "6 枚雷卫，电网更宽"],
	"blade": ["3 把骨刃贴身蓄势，周期向外扫开，斩中就流血", "4 把骨刃，扫得更远",
		"6 把骨刃，出刀更快", "8 把骨刃，每次外扫会甩出飞刃"],
	"pool": ["以弧线浇出酸液，预判敌人走位，落地积成减速毒潭", "每轮浇出 2 股酸液，毒潭范围扩大",
		"每轮浇出 3 股酸液，毒潭持续更久", "每轮浇出 4 股酸液，毒潭进一步扩大"],
	"hunter": ["2 只蝶形猎虫在体节两侧拍翅，优先扑向精英与首领，命中后飞回护航", "3 只蝶形猎虫，出击更频繁",
		"5 只蝶形猎虫，每次扑击伤害提高", "7 只蝶形猎虫，进一步提高扑击伤害"],
	"plague_fused": ["抛洒浓酸形成深潭，持续浸泡会叠加腐蚀。可用分潭改造一次浇出两口较小的潭。"]
}

const HIGH_RANK_PASSIVE_EFFECTS = {
	"conductor": "提高跳电附伤并延长导电",
	"static": "提高冲刺电击的伤害",
	"critical": "提高暴击率",
	"hemorrhage": "提高对出血目标的伤害",
	"infection": "提高毒爆伤害并延长中毒",
	"mire": "增强毒潭减速",
	"mark": "提高虫群对精英与首领的伤害",
	"swarm": "提高猎虫、巢刺和猎巢节的伤害",
	"vitality": "每阶额外增加 9 最大生命，提高再生速度",
	"haste": "每阶再提高 6% 攻击频率",
	"magnet": "扩大拾取范围，提高晶片经验",
	"stride": "每阶再提高 5% 移速",
	"carapace": "每阶再减少 2% 受到的伤害",
	"salve": "每阶再提高 5% 生命晶片与修复甲片的回复量",
}

const RANKED_PROJECTILE_STEPS = {
	"lance": ["每 0.60 秒发射 2 枚骨矛", "骨矛 2 → 3，伤害提高", "骨矛 3 → 5，扇面加宽", "双层七矛扇"],
	"nest": ["每 1.35 秒从虫群中射出 4 枚追踪棘刺", "棘刺 4 → 6", "发射 8 枚棘刺", "棘刺 12 枚，命中首领触发副射"],
	"prism": ["每轮随机发出三枚电弹、骨刺或爆炸孢弹", "每轮四枚弹", "每轮五枚弹，伤害提高", "每轮七枚弹"],
	"tide_sickle": ["水刃旋转飞出，再从另一侧回到挂载节。往返共用命中次数。", "两段弧线拉开，覆盖范围扩大。",
		"去程更远，回程加宽。", "水刃绕出更大的弧线，接回挂载节时炸开一道水花。"],
	"pressure_wave": ["推出宽水锋，命中时推退小怪并短暂减速", "水锋加宽，推力提高",
		"水锋更宽，减速加强", "尾部追加一道回响水锋"],
	"stone_roller": ["岩球向前滚动，越滚越大，挤开小怪。", "滚得更远，碾压范围增大。",
		"岩球加重，击退加强。", "巨岩首次碾中时震开小怪，停下时炸裂。"],
	"hook_gust": ["气流沿着弧线绕到侧面，再转回前方。", "气流飞得更快。", "绕弧更宽，伤害提高。",
		"两束气流各走一侧，从不同弧线切入敌群。"],
	"hemorrhage": ["骨矛也造成出血，流血敌人受伤 +10%", "流血敌人受伤 +20%", "流血敌人受伤 +30%，低血量斩杀",
		"出血击杀喷射三枚骨矛"],
	"blade_fused": ["骨矛沿原路折返，往返共用命中次数。锐化复眼和血宴倒钩继续作用于骨矛。"],
}
const RANKED_PROJECTILE_CARDS := ["lance", "shell", "nest", "spore", "prism", "ember_helix", "tide_sickle",
	"pressure_wave", "gel_glob", "stone_roller", "hook_gust", "shade_nest", "blade_fused"]

static func effect(id:String, next_level:int, expedition: bool = false, ranked_penetration: bool = false)->String:
	if ranked_penetration and id == "vow_ricochet":
		return ExpeditionText.text("骨矛与棘刺可用剩余的贯穿次数折向附近敌人。可折向的弹体初始伤害降低 15%。")
	if CONTRACTS.has(id):return ExpeditionText.text(CONTRACTS[id].text)
	if id=="feast":return ExpeditionText.text("立刻回复最大生命的 20%")
	if id=="power":return ExpeditionText.text("全部伤害 +3%，本局最多累计 +24%")
	if id=="refresh":return ExpeditionText.text("吸取地上全部经验晶片")
	if id=="ore":return ExpeditionText.text("获得 8 矿石")
	var info := card(id)
	var steps: Array = EXPEDITION_WEAPON_STEPS.get(id, info.steps) if expedition else info.steps
	if ranked_penetration: steps = RANKED_PROJECTILE_STEPS.get(id, steps)
	if next_level > PATTERN_LEVELS:
		if HIGH_RANK_PASSIVE_EFFECTS.has(id):
			return ExpeditionText.text("五阶起，%s。") % ExpeditionText.text(HIGH_RANK_PASSIVE_EFFECTS[id])
		var bonus := roundi((rank_damage_multiplier(next_level) - 1.0) * 100.0)
		if id == "hunter":
			return ExpeditionText.text("%d 只猎虫护航，优先扑向精英与首领。扑击伤害比四阶提高 %d%%。") % [HUNTER_COUNTS[clampi(next_level, 1, MAX_LEVEL) - 1], bonus]
		return ExpeditionText.text("%s\n伤害比四阶提高 %d%%。") % [ExpeditionText.text(steps.back()), bonus]
	return ExpeditionText.text(steps[clampi(next_level-1,0,steps.size()-1)])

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

static func milestone(family: String, stage: int, ranked_penetration: bool = false) -> String:
	return ExpeditionText.text(milestone_key(family, stage, ranked_penetration))

static func milestone_key(family:String, stage:int, ranked_penetration: bool = false)->String:
	if ranked_penetration and family == "blade" and stage == 1: return "骨刃会造成出血"
	var texts={
		"storm":["电击施加导电。导电敌人受电伤 +20%，首领 +35%", "击杀跳电；电链增加分支", "导电击杀在目标脚下触发雷爆"],
		"blade":["骨矛穿透 +1；骨刃会造成出血", "对出血目标暴击率 +20%", "出血敌人低于 18% 生命时斩杀"],
		"plague":["毒潭使目标减速并持续染毒", "染毒敌人死亡传播毒爆", "毒杀留下残潭；毒潭持续扩张"],
		"brood":["猎虫优先攻击精英与首领", "猎虫击中标记猎物；棘刺追加伤害", "标记击杀提前一次猎虫扑击，间隔 2 秒"]}
	return texts.get(family,["","",""])[clampi(stage-1,0,2)]
