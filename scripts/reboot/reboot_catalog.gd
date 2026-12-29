extends RefCounted
## 《铁颚洞穴 · 蜕壳录》武器、被动、超武蜕变、位置专精与基地永久成长目录。

const MAX_WEAPON_LEVEL := 5
const MAX_PASSIVE_LEVEL := 5
const MAX_ACTIVE_LEVEL := 5
const Balance = preload("res://scripts/four_pillars/pillar_balance.gd")
const MAX_SEGMENTS := 10
const RESERVE_CAPACITY := 10
const DAMAGE_PER_LEVEL := 0.45
const MAX_PASSIVES := 6

const FAMILIES := {
	"bone": {
		"name": "骨刃系",
		"subtitle": "穿透 · 反弹 · 斩弹",
		"color": Color("#f3dfb9"),
		"accent": Color("#e58a4f"),
		"starter": "spine_lance",
	},
	"arc": {
		"name": "电弧系",
		"subtitle": "连锁 · 环绕 · 折光",
		"color": Color("#7ce8ff"),
		"accent": Color("#38a8e8"),
		"starter": "arc_chain",
	},
	"venom": {
		"name": "疫酸系",
		"subtitle": "曳尾 · 传染 · 连爆",
		"color": Color("#8ff09c"),
		"accent": Color("#4db86e"),
		"starter": "acid_trail",
	},
	"swarm": {
		"name": "标本系",
		"subtitle": "钉锢 · 猎蜂 · 骨哨",
		"color": Color("#f7d06b"),
		"accent": Color("#b47cff"),
		"starter": "specimen_pin",
	},
	"fire": {
		"name": "熔火系", "subtitle": "喷射 · 分裂 · 地裂",
		"color": Color("#ff9153"), "accent": Color("#ff542f"), "starter": "fireball",
	},
	"water": {
		"name": "潮汐系", "subtitle": "贯穿 · 聚怪 · 浮空",
		"color": Color("#62e3fb"), "accent": Color("#328cff"), "starter": "water_jet",
	},
}

const ZONE_META := {
	"front": {
		"title": "首段 · 锋锐区",
		"short": "首",
		"color": Color("#ffba72"),
		"desc": "索敌 +20%，命中挂猎首印记（中尾段追击 +18% 伤害），更易破甲破岩。",
	},
	"mid": {
		"title": "中段 · 侧舷区",
		"short": "躯",
		"color": Color("#8ee6ff"),
		"desc": "投射物/多段规模 +1，范围 +18%，转向时侧舷齐射提速并增幅暴击。",
	},
	"tail": {
		"title": "尾段 · 曳痕区",
		"short": "尾",
		"color": Color("#9af09f"),
		"desc": "持续时间 +40%，伤害 +25%，甩尾机动按线速度额外增伤最高 +35%。",
	},
}

const WEAPONS := {
	# === 骨刃系 (Bone) ===
	"spine_lance": {
		"name": "脊骨穿刺",
		"family": "bone",
		"role": "穿透扇射",
		"evolve_passive": "keen_eye",
		"evolve_id": "blood_corridor",
		"preferred_zone": "front",
		"cooldown": 0.78,
		"damage": 14.0,
		"speed": 760.0,
		"count": 2,
		"pierce": 3,
		"color": Color("#f5e5c0"),
		"desc": "骨矛穿透成排的敌人，击碎岩壁时溅出骨片。",
		"upgrades": [
			"骨矛数量 +1，穿透 +1",
			"骨矛飞行速度 +15%",
			"骨矛数量 +1，穿透 +2",
			"骨矛末段命中触发裂骨溅射",
		],
	},
	"saw_wheel": {
		"name": "断头锯轮",
		"family": "bone",
		"role": "撞壁反弹",
		"evolve_passive": "keen_eye",
		"evolve_id": "thousand_saws",
		"preferred_zone": "mid",
		"cooldown": 1.20,
		"damage": 17.0,
		"speed": 490.0,
		"count": 2,
		"bounces": 4,
		"color": Color("#f7be7c"),
		"desc": "锯轮撞墙后反弹，每次反弹都会增加伤害。",
		"upgrades": [
			"锯轮数量 +1，弹射次数 +1",
			"锯轮半径 +30%",
			"弹射次数 +2，每次反弹伤害 +20%",
			"锯轮数量 +1，撞壁迸发铜屑冲击波",
		],
	},
	"pincer_cleave": {
		"name": "双螯断斩",
		"family": "bone",
		"role": "重斩 · 切弹",
		"evolve_passive": "chitin_plate",
		"evolve_id": "abyss_jaws",
		"preferred_zone": "front",
		"cooldown": 0.98,
		"damage": 22.0,
		"radius": 118.0,
		"count": 1,
		"color": Color("#ffd09c"),
		"desc": "双螯横扫，能破甲、碎岩、劈开敌弹。",
		"upgrades": [
			"斩波范围 +22%，击退增强",
			"斩击破岩范围扩大",
			"连斩一次反向交叉波",
			"斩波范围 +30%，切碎敌弹时回复少量生命",
		],
	},
	# === 电弧系 (Arc) ===
	"arc_chain": {
		"name": "裂空电链",
		"family": "arc",
		"role": "多跳连锁",
		"evolve_passive": "hyper_nerve",
		"evolve_id": "overload_grid",
		"preferred_zone": "mid",
		"cooldown": 0.92,
		"damage": 13.0,
		"jumps": 4,
		"count": 1,
		"color": Color("#7ce8ff"),
		"desc": "闪电在附近的敌人之间跳跃，连续造成伤害。",
		"upgrades": [
			"电链跳跃次数 +2",
			"同时释放 2 条电链",
			"跳跃次数 +2，传导范围扩大",
			"同时释放 3 条电链，末跳引发雷暴",
		],
	},
	"arc_orb": {
		"name": "游离雷卫",
		"family": "arc",
		"role": "环绕护体",
		"evolve_passive": "hyper_nerve",
		"evolve_id": "tempest_halo",
		"preferred_zone": "mid",
		"cooldown": 0.45,
		"damage": 10.0,
		"count": 2,
		"radius": 92.0,
		"color": Color("#9ff4ff"),
		"desc": "电球环绕这节身体，电击并推开靠近的敌人。",
		"upgrades": [
			"雷卫 +1，公转更快",
			"环绕半径 +22%",
			"雷卫 +1，接触电击范围扩大",
			"雷卫 +2，周期向外释放电环脉冲",
		],
	},
	"prism_beam": {
		"name": "折光棱束",
		"family": "arc",
		"role": "折射激光",
		"evolve_passive": "hyper_nerve",
		"evolve_id": "prism_judgement",
		"preferred_zone": "front",
		"cooldown": 1.40,
		"damage": 19.0,
		"count": 1,
		"color": Color("#c8fbff"),
		"desc": "光束贯穿敌群，首次命中时向四周分裂。",
		"upgrades": [
			"折射分支 +1，光束加宽",
			"光束射程 +18%",
			"同时发射 2 道棱束",
			"折射分支 +2，折射点触发晶爆",
		],
	},
	# === 疫酸系 (Venom) ===
	"acid_trail": {
		"name": "腐酸拖尾",
		"family": "venom",
		"role": "曳尾毒潭",
		"evolve_passive": "acid_gland",
		"evolve_id": "emerald_plague",
		"preferred_zone": "tail",
		"cooldown": 1.15,
		"damage": 9.0,
		"radius": 72.0,
		"duration": 4.2,
		"color": Color("#86f296"),
		"desc": "沿路留下酸池，让敌人减速并削弱护甲。",
		"upgrades": [
			"酸池半径 +22%，持续 +1.2 秒",
			"每次酸蚀造成更多伤害",
			"每次连铺 2 处酸池，减速增强",
			"酸池半径 +30%，池内击杀会扩张新酸面",
		],
	},
	"spore_pod": {
		"name": "寄生孢弹",
		"family": "venom",
		"role": "追踪分裂",
		"evolve_passive": "acid_gland",
		"evolve_id": "bloom_cataclysm",
		"preferred_zone": "tail",
		"cooldown": 1.30,
		"damage": 15.0,
		"speed": 340.0,
		"count": 2,
		"color": Color("#aef57d"),
		"desc": "孢子追踪敌人，命中后炸出一圈碎片。",
		"upgrades": [
			"孢球数量 +1，爆炸范围 +20%",
			"孢球爆炸附带持续中毒",
			"孢球数量 +1，次级分裂增加",
			"孢球数量 +2，爆炸后残留短暂毒雾",
		],
	},
	"venom_needles": {
		"name": "玻璃毒针雨",
		"family": "venom",
		"role": "环射 · 传染爆",
		"evolve_passive": "acid_gland",
		"evolve_id": "contagion_storm",
		"preferred_zone": "mid",
		"cooldown": 1.12,
		"damage": 9.5,
		"speed": 620.0,
		"count": 6,
		"color": Color("#6fe8b6"),
		"desc": "向四周发射毒针，中毒的敌人死后爆开。",
		"upgrades": [
			"毒针 +3，传染范围扩大",
			"毒针和持续中毒伤害提升",
			"毒针 +3，穿透 +1",
			"毒针 +4，毒爆可二次连锁引爆",
		],
	},
	# === 标本系 (Swarm) ===
	"hunter_wasp": {
		"name": "裂甲猎蜂",
		"family": "swarm",
		"role": "索敌集火",
		"evolve_passive": "brass_pin",
		"evolve_id": "royal_swarm",
		"preferred_zone": "tail",
		"cooldown": 1.00,
		"damage": 13.5,
		"speed": 560.0,
		"count": 2,
		"color": Color("#f5d273"),
		"desc": "放出猎蜂追击敌人，优先攻击精英和首领。",
		"upgrades": [
			"猎蜂数量 +1，对精英伤害 +25%",
			"猎蜂飞行速度 +20%",
			"猎蜂数量 +2，咬中目标在 2 秒内受到的伤害 +15%",
			"猎蜂数量 +2，击杀目标后立刻再扑下一个",
		],
	},
	"specimen_pin": {
		"name": "标本钉阵",
		"family": "swarm",
		"role": "天降钉锢",
		"evolve_passive": "brass_pin",
		"evolve_id": "hundred_pin_funeral",
		"preferred_zone": "mid",
		"cooldown": 1.50,
		"damage": 24.0,
		"radius": 68.0,
		"count": 2,
		"color": Color("#ffe38a"),
		"desc": "标本针落下，刺伤周围敌人并钉住杂兵。",
		"upgrades": [
			"标本针 +1，冲击半径 +20%",
			"钉锢时间延长至 1.5 秒",
			"标本针 +1，命中精英触发破甲",
			"标本针 +2，拔针时追加环形金刺",
		],
	},
	"bone_sentry": {
		"name": "游走骨哨",
		"family": "swarm",
		"role": "布阵棘雨",
		"evolve_passive": "brass_pin",
		"evolve_id": "ossuary_choir",
		"preferred_zone": "tail",
		"cooldown": 2.45,
		"damage": 11.5,
		"duration": 6.0,
		"count": 1,
		"color": Color("#d8b0ff"),
		"desc": "在身后布下骨哨，定时向附近敌人射针。",
		"upgrades": [
			"骨哨每次齐射针数 +2，存在更久",
			"骨哨索敌范围扩大",
			"同时可多部署 1 座骨哨",
			"骨哨消散时向四周炸出环形骨刺",
		],
	},
	"magma_spray": {
		"name": "熔岩喷射", "family": "fire", "role": "持续灼烧",
		"evolve_passive": "acid_gland", "evolve_id": "inferno_breath", "preferred_zone": "front",
		"cooldown": 1.04, "damage": 6.0, "color": Color("#ff9643"),
		"desc": "持续向前喷出扇形熔岩，灼烧沿途敌人。",
		"upgrades": ["射程增加 18%","喷射时间延长","扇面扩大","喷射间隔缩短"],
	},
	"fireball": {
		"name": "爆燃火球", "family": "fire", "role": "爆裂分裂",
		"evolve_passive": "brass_pin", "evolve_id": "solar_fission", "preferred_zone": "mid",
		"cooldown": 1.12, "damage": 15.5, "color": Color("#ff7138"),
		"desc": "火球撞击敌人或岩壁时爆炸，迸出小火球。",
		"upgrades": ["分裂火球 +2","爆炸范围扩大","主火球 +1","分裂火球的爆炸范围扩大"],
	},
	"fire_pillar": {
		"name": "地狱火柱", "family": "fire", "role": "延时喷发",
		"evolve_passive": "keen_eye", "evolve_id": "caldera", "preferred_zone": "tail",
		"cooldown": 1.78, "damage": 21.0, "color": Color("#ff9252"),
		"desc": "在敌人脚下撕开地裂，依次喷出火柱。",
		"upgrades": ["火柱 +1","范围扩大","火柱 +1","喷发更快"],
	},
	"water_jet": {
		"name": "高压水炮", "family": "water", "role": "贯穿击退",
		"evolve_passive": "hyper_nerve", "evolve_id": "tidal_lance", "preferred_zone": "front",
		"cooldown": 0.95, "damage": 12.5, "color": Color("#4fdfff"),
		"desc": "高压水束贯穿整排敌人，击退并打湿目标。",
		"upgrades": ["水束变宽","击退增强","追加第二波水压","射程增加 20%"],
	},
	"whirlpool": {
		"name": "深海漩涡", "family": "water", "role": "牵引聚怪",
		"evolve_passive": "acid_gland", "evolve_id": "maelstrom", "preferred_zone": "mid",
		"cooldown": 1.95, "damage": 10.0, "color": Color("#559bff"),
		"desc": "漩涡牵引周围敌人，持续浸湿目标。",
		"upgrades": ["牵引范围扩大","持续时间延长","吸力增强","收束时爆发水浪"],
	},
	"bubble_prison": {
		"name": "水泡牢笼", "family": "water", "role": "浮空封锁",
		"evolve_passive": "chitin_plate", "evolve_id": "pearl_tide", "preferred_zone": "tail",
		"cooldown": 1.65, "damage": 12.0, "color": Color("#8af3ff"),
		"desc": "水泡托起杂兵，减速强敌，破裂时溅射。",
		"upgrades": ["水泡 +1","浮空延长","水泡 +1","爆裂范围扩大"],
	},
}

const EVOLUTIONS := {
	"blood_corridor": {
		"name": "血宴穿廊",
		"base": "spine_lance",
		"passive": "keen_eye",
		"family": "bone",
		"color": Color("#ffcf87"),
		"desc": "【蜕变超武】极速连射猩金贯穿骨枪，暴击时四散爆出裂骨飞刺。",
	},
	"thousand_saws": {
		"name": "千骸回旋",
		"base": "saw_wheel",
		"passive": "keen_eye",
		"family": "bone",
		"color": Color("#ffba66"),
		"desc": "【蜕变超武】发射巨型燃金锯轮，在矿壁间高频弹射并持续撕碎整排虫潮。",
	},
	"abyss_jaws": {
		"name": "深渊铁颚",
		"base": "pincer_cleave",
		"passive": "chitin_plate",
		"family": "bone",
		"color": Color("#ffdba6"),
		"desc": "【蜕变超武】双螯斩扩大为巨型交叉月牙波，清空前方弹幕并一击凿穿硬岩。",
	},
	"overload_grid": {
		"name": "雷网过载",
		"base": "arc_chain",
		"passive": "hyper_nerve",
		"family": "arc",
		"color": Color("#9ef7ff"),
		"desc": "【蜕变超武】释放密集高压雷链并在落点唤下天雷，全屏导电连锁。",
	},
	"tempest_halo": {
		"name": "风暴雷环",
		"base": "arc_orb",
		"passive": "hyper_nerve",
		"family": "arc",
		"color": Color("#b5fbff"),
		"desc": "【蜕变超武】六枚超载雷卫高速环切，每秒向外释放大范围环形闪电。",
	},
	"prism_judgement": {
		"name": "折光圣裁",
		"base": "prism_beam",
		"passive": "hyper_nerve",
		"family": "arc",
		"color": Color("#e0feff"),
		"desc": "【蜕变超武】三道粗壮白青棱束穿透全场，每次折射皆引发晶化光爆。",
	},
	"emerald_plague": {
		"name": "翡翠瘟潮",
		"base": "acid_trail",
		"passive": "acid_gland",
		"family": "venom",
		"color": Color("#7aff9c"),
		"desc": "【蜕变超武】沸腾酸海覆盖爬行路线，池内阵亡的敌人炸出连环毒潭。",
	},
	"bloom_cataclysm": {
		"name": "灾厄母孢",
		"base": "spore_pod",
		"passive": "acid_gland",
		"family": "venom",
		"color": Color("#b8ff73"),
		"desc": "【蜕变超武】巨型追踪母孢持续分裂爆破，留下高腐蚀孢子风暴。",
	},
	"contagion_storm": {
		"name": "瘟疫连爆",
		"base": "venom_needles",
		"passive": "acid_gland",
		"family": "venom",
		"color": Color("#6bf7c5"),
		"desc": "【蜕变超武】全周高频发射玻璃毒针风暴，触发无限连锁毒爆清屏。",
	},
	"royal_swarm": {
		"name": "皇庭蜂群",
		"base": "hunter_wasp",
		"passive": "brass_pin",
		"family": "swarm",
		"color": Color("#ffe278"),
		"desc": "【蜕变超武】召唤遮天蔽日的金翅猎蜂洪流，狂暴围猎精英与 Boss。",
	},
	"hundred_pin_funeral": {
		"name": "百钉葬礼",
		"base": "specimen_pin",
		"passive": "brass_pin",
		"family": "swarm",
		"color": Color("#fff09c"),
		"desc": "【蜕变超武】天降密集黄铜标本钉雨，将大片虫潮钉死在原地后同步引爆。",
	},
	"ossuary_choir": {
		"name": "骸骨圣咏",
		"base": "bone_sentry",
		"passive": "brass_pin",
		"family": "swarm",
		"color": Color("#e3beff"),
		"desc": "【蜕变超武】高频布设共鸣骨哨阵，持续倾泻全自动追踪骨刺弹幕。",
	},
	"inferno_breath": {
		"name": "赤龙吐息", "base": "magma_spray", "passive": "acid_gland",
		"family": "fire", "color": Color("#ffda50"),
		"desc": "【蜕变超武】灼热龙息向两侧扫动，扫过的敌人持续燃烧。",
	},
	"solar_fission": {
		"name": "裂日星火", "base": "fireball", "passive": "brass_pin",
		"family": "fire", "color": Color("#ffba37"),
		"desc": "【蜕变超武】日核爆开，分裂火球追踪敌人并二次爆破。",
	},
	"caldera": {
		"name": "炼狱裂谷", "base": "fire_pillar", "passive": "keen_eye",
		"family": "fire", "color": Color("#ff6c70"),
		"desc": "【蜕变超武】裂谷接连喷发，每个落点还会发生一次余震。",
	},
	"tidal_lance": {
		"name": "怒涛贯流", "base": "water_jet", "passive": "hyper_nerve",
		"family": "water", "color": Color("#75fff6"),
		"desc": "【蜕变超武】两股交错的激流反复贯穿并推开敌人。",
	},
	"maelstrom": {
		"name": "沧海归墟", "base": "whirlpool", "passive": "acid_gland",
		"family": "water", "color": Color("#a796ff"),
		"desc": "【蜕变超武】大漩涡高速收紧，中心爆发两次潮汐冲击。",
	},
	"pearl_tide": {
		"name": "幻海囚珠", "base": "bubble_prison", "passive": "chitin_plate",
		"family": "water", "color": Color("#ffc5ef"),
		"desc": "【蜕变超武】成群的幻彩水泡禁锢敌人，破裂后再迸出一圈水浪。",
	},
}

# 面板预设和实战共用反应名称、配对、说明、识别色。
const REACTIONS := {
	"conduct": {"name":"感电", "pair":["water", "arc"], "weapons":["whirlpool","arc_chain"], "desc":"电流传给附近湿润的敌人", "color":Color("#7be8ff")},
	"steam": {"name":"蒸汽爆破", "pair":["water", "fire"], "weapons":["water_jet","fireball"], "desc":"爆破周围敌人，削弱护甲", "color":Color("#ffe1ba")},
	"combust": {"name":"毒爆", "pair":["fire", "venom"], "weapons":["venom_needles","fireball"], "desc":"点燃毒素，连爆相邻染毒目标", "color":Color("#ff9950")},
	"diffuse": {"name":"扩散", "pair":["water", "venom"], "weapons":["whirlpool","spore_pod"], "desc":"水流将毒素带给周围敌人", "color":Color("#8af3b0")},
	"molten": {"name":"熔刃", "pair":["fire", "bone"], "weapons":["magma_spray","spine_lance"], "desc":"骨刃追加灼伤，延长燃烧", "color":Color("#ffbd5d")},
	"magnetic": {"name":"电磁穿刺", "pair":["arc", "bone"], "weapons":["arc_chain","spine_lance"], "desc":"命中时追加穿透电弧", "color":Color("#b1afff")},
}

# 标本系跨系反应独立登记，既完整接入实战反应、选牌提示与邻接充能，又不挤占试验场固定六行预设排版。
const SWARM_REACTIONS := {
	"parasite": {"name":"寄生爆虫", "pair":["swarm", "venom"], "weapons":["hunter_wasp","venom_needles"], "desc":"虫毒孵化蚀骨幼体，引爆并传染周围敌群", "color":Color("#b9ff78")},
	"conductive_net": {"name":"导电网阵", "pair":["swarm", "arc"], "weapons":["specimen_pin","arc_chain"], "desc":"铜钉张开高压电网，连锁电击并钉锢目标", "color":Color("#8ff2ff")},
	"pin_storm": {"name":"穿甲钉暴", "pair":["swarm", "bone"], "weapons":["hunter_wasp","spine_lance"], "desc":"骨刃共振碎甲，向四周迸射穿甲金刺", "color":Color("#ffe082")},
}

const COUNTERS := {
	"ember_shell": {"family":"water", "text":"水浇灭火甲"},
	"dew_slime": {"family":"arc", "text":"电击湿润黏液"},
	"spore_colony": {"family":"fire", "text":"火引燃菌群"},
	"nail_crawler": {"family":"bone", "text":"骨刃破重甲"},
	"ram_colossus": {"family":"bone", "text":"骨刃破重甲"},
	"pin_mantis": {"family":"swarm", "text":"标本钉制螳镰"},
	"lantern_moth": {"family":"swarm", "text":"标本击碎提灯"},
}

const PASSIVES := {
	"keen_eye": {
		"name": "锐化复眼",
		"color": Color("#ffbe80"),
		"desc": "全局暴击率 +10%、全局伤害 +10%（骨矛 / 锯轮 / 火柱超武蜕变催化）。",
		"per_level": {"crit": 0.10, "damage": 0.10},
	},
	"hyper_nerve": {
		"name": "超频神经",
		"color": Color("#8ceeff"),
		"desc": "全体节攻击频率 +12%（电弧系 / 高压水炮超武蜕变催化）。",
		"per_level": {"haste": 0.12},
	},
	"acid_gland": {
		"name": "腐液腺囊",
		"color": Color("#99f29e"),
		"desc": "攻击范围 +14%、持续时间 +15%（疫酸系 / 熔岩喷射 / 深海漩涡超武催化）。",
		"per_level": {"area": 0.14, "duration": 0.15},
	},
	"brass_pin": {
		"name": "黄铜针匣",
		"color": Color("#ffe288"),
		"desc": "奇数级全局投射物/召唤 +1，偶数级全伤 +12%（标本系 / 爆燃火球超武催化）。",
		"per_level": {"projectile_step": 1, "damage_per_pair": 0.12},
	},
	"chitin_plate": {
		"name": "骨瓷甲壳",
		"color": Color("#ebe6d8"),
		"desc": "最大生命 +25、受伤减免 +6%（双螯断斩 / 水泡牢笼超武催化）。",
		"per_level": {"max_hp": 25.0, "armor": 0.06},
	},
	"swift_legs": {
		"name": "百足疾行",
		"color": Color("#a8f0da"),
		"desc": "移动速度 +12%、蜕壳冲刺回复加快 18%、全体节攻速 +5%。",
		"per_level": {"speed": 0.12, "dash_rate": 0.18, "haste": 0.05},
	},
	"magnet_feelers": {
		"name": "拾晶触须",
		"color": Color("#b2d8ff"),
		"desc": "吸附半径 +70、经验获取 +14%、攻击范围 +6%。",
		"per_level": {"magnet": 70.0, "xp_gain": 0.14, "area": 0.06},
	},
	"molt_heart": {
		"name": "蜕生之心",
		"color": Color("#ffb0c2"),
		"desc": "每秒自然回复 +2.2 生命、盘绕充能 +22%，主动击杀回血 +60%。",
		"per_level": {"regen": 2.2, "coil_rate": 0.22},
	},
}

const META_UPGRADES := [
	{"id": "vitality", "name": "骨瓷强化", "max_rank": 5, "base_cost": 25, "step_cost": 20, "desc": "每级基础最大生命 +20"},
	{"id": "might", "name": "锋锐蚀刻", "max_rank": 5, "base_cost": 30, "step_cost": 25, "desc": "每级全局伤害 +8%"},
	{"id": "bite", "name": "破壁齿颚", "max_rank": 4, "base_cost": 25, "step_cost": 25, "desc": "每级破岩效率 +35%，2 级可冲破硬岩门"},
	{"id": "magnet", "name": "引晶触须", "max_rank": 4, "base_cost": 20, "step_cost": 20, "desc": "每级初始吸附半径 +45，铜币掉落 +10%"},
	{"id": "dash", "name": "轻蜕反应", "max_rank": 4, "base_cost": 30, "step_cost": 25, "desc": "每级冲刺冷却缩短 12%，满级多 1 次冲刺"},
	{"id": "reroll", "name": "样本重抽", "max_rank": 3, "base_cost": 35, "step_cost": 35, "desc": "每级增加 1 次升级时重抽的机会"},
]

const CHAPTERS := [
	{
		"index": 0,
		"id": "copper_pit",
		"code": "I",
		"name": "淘汰铜窟",
		"subtitle": "底层废弃培养矿道",
		"boss_name": "铁颚裁断官 · 钳姬 09",
		"theme": "copper",
		"unlocked_default": true,
		"playable": true,
		"desc": "装上两系武器，突破组合技。每三分钟首领来袭，第 27 分钟钳姬追入矿道，撑满半小时就能撤离。",
	},
	{
		"index": 1,
		"id": "acid_brood",
		"code": "II",
		"name": "酸蚀育茧室",
		"subtitle": "中下层温床回廊（阶段 2 开放）",
		"boss_name": "摇篮育母 · 茧姬 14",
		"theme": "acid",
		"unlocked_default": false,
		"playable": false,
		"desc": "渗出荧光酸溪的蜂巢溶洞与挂满丝茧的活性菌壁。击破护卫丝茧、打断窒息摇篮。",
	},
	{
		"index": 2,
		"id": "crystal_grove",
		"code": "III",
		"name": "晶化标本林",
		"subtitle": "中上层折射展厅（阶段 2 开放）",
		"boss_name": "封存标本师 · 晶姬 21",
		"theme": "rift",
		"unlocked_default": false,
		"playable": false,
		"desc": "透亮冰蓝的晶化标本展区。碎裂晶柱引发晶爆，打碎痴迷永恒静态的晶姬。",
	},
	{
		"index": 3,
		"id": "zero_dome",
		"code": "IV",
		"name": "零号展穹",
		"subtitle": "顶层琉璃王座（阶段 2 开放）",
		"boss_name": "零号完美标本 · 终末女皇 00",
		"theme": "magma",
		"unlocked_default": false,
		"playable": false,
		"desc": "三层同心可坍缩晶矿大展厅。迎战三阶段蜕壳的终末女皇，冲向地表微光。",
	},
]

static func zone_for_slot(index: int, total: int) -> String:
	if index <= 1:
		return "front"
	if total >= 4 and index >= total - 2:
		return "tail"
	return "mid"

static func weapon_info(id: String) -> Dictionary:
	return WEAPONS.get(id, {})

static func level_damage(base: float, level: int) -> float:
	return base * (1.0 + float(level - 1) * DAMAGE_PER_LEVEL)

static func upgrade_description(id: String, next_level: int, base_override: float = -1.0) -> String:
	var info := weapon_info(id)
	var lv := clampi(next_level, 2, MAX_WEAPON_LEVEL)
	var base: float = base_override if base_override > 0.0 else float(info.damage)
	return "%s\n基础伤害  %.1f → %.1f" % [info.upgrades[lv - 2],
		level_damage(base, lv - 1), level_damage(base, lv)]

static func evolution_info(id: String) -> Dictionary:
	return EVOLUTIONS.get(id, {})

static func passive_info(id: String) -> Dictionary:
	return PASSIVES.get(id, {})

static func active_name(seg: Dictionary) -> String:
	var wid := str(seg.id)
	if not str(seg.get("evolved", "")).is_empty():
		return Balance.spec().actives[wid].evo_name
	return Balance.spec().skill_catalog["active_" + wid][0]

static func active_desc(seg: Dictionary) -> String:
	var wid := str(seg.id)
	var desc: String = Balance.spec().skill_catalog["active_" + wid][2]
	if not str(seg.get("evolved", "")).is_empty():
		desc += active_evolution_desc(wid)
	return desc

static func active_evolution_desc(wid: String) -> String:
	return Balance.spec().actives[wid].evo_desc

static func active_mastery(wid: String) -> String:
	return Balance.spec().actives[wid].mastery

static func active_stats(seg: Dictionary, rank: int, tuning: Dictionary = {}) -> Dictionary:
	if tuning.is_empty():
		tuning = Balance.spec().values.skills["active_" + str(seg.id)]
	var evolved := not str(seg.get("evolved", "")).is_empty()
	var power := float(tuning.damage) * (1.0 + 0.25 * (rank - 1)) * (1.0 + 0.12 * (int(seg.level) - 1))
	var reach := float(tuning.reach)
	if seg.id == "magma_spray" and rank >= 3:
		reach *= 1.25
	return {"damage": power * (1.35 if evolved else 1.0), "reach": reach,
		"cooldown": float(tuning.cooldown) * (1.0 - 0.06 * (rank - 1))}

static func weapon_display_name(seg: Dictionary) -> String:
	var evo_id: String = str(seg.get("evolved", ""))
	if not evo_id.is_empty() and EVOLUTIONS.has(evo_id):
		return str(EVOLUTIONS[evo_id].name)
	return str(WEAPONS.get(str(seg.get("id", "")), {}).get("name", seg.get("id", "")))

static func weapon_color(seg: Dictionary) -> Color:
	var evo_id: String = str(seg.get("evolved", ""))
	if not evo_id.is_empty() and EVOLUTIONS.has(evo_id):
		return EVOLUTIONS[evo_id].color
	return WEAPONS.get(str(seg.get("id", "")), {}).get("color", Color("#f2e4c8"))

static func family_color(family: String) -> Color:
	return FAMILIES.get(family, {}).get("color", Color("#e6dfd0"))

static func can_evolve(seg: Dictionary, passives: Dictionary) -> bool:
	if not str(seg.get("evolved", "")).is_empty():
		return false
	if int(seg.get("level", 1)) < MAX_WEAPON_LEVEL:
		return false
	var info := weapon_info(str(seg.get("id", "")))
	if info.is_empty():
		return false
	var req_passive: String = str(info.get("evolve_passive", ""))
	return int(passives.get(req_passive, 0)) >= 1

static func all_reactions() -> Dictionary:
	var merged := REACTIONS.duplicate()
	for k in SWARM_REACTIONS:
		merged[k] = SWARM_REACTIONS[k]
	return merged

static func upgrade_cost(meta_id: String, current_rank: int) -> int:
	for row in META_UPGRADES:
		if row.id == meta_id:
			return int(row.base_cost) + current_rank * int(row.step_cost)
	return 999
