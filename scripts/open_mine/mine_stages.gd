extends RefCounted

const Depths = preload("res://scripts/open_mine/mine_act1_depths.gd")
const Act2 = preload("res://scripts/open_mine/mine_act2_stages.gd")
const CombatProfile = preload("res://scripts/open_mine/mine_combat_profile.gd")

const P1_IDS := ["p1_old_copper", "p1_white_rift"]
const ACT1_IDS := ["act1_01_pit", "act1_02_acid", "act1_03_ironjaw", "act1_04_rift"]
const ACT_CAPS := {1:4, 2:5, 3:6}
const RESOURCE_META := {
	"copper":{"name":"铜矿", "act":1, "portable_risk":true},
	"acid_sac":{"name":"完整酸囊", "act":1, "portable_risk":false},
	"crystal":{"name":"裂谷晶心", "act":1, "portable_risk":false},
	"blast_core":{"name":"爆裂矿芯", "act":1, "portable_risk":false},
	"venom_gland":{"name":"毒晶", "act":2, "portable_risk":false},
	"iron_marrow":{"name":"熔铁", "act":2, "portable_risk":false},
	"overclock_core":{"name":"超频核心", "act":2, "portable_risk":false},
}

const PIT := {
	"id":"act1_01_pit", "act":1, "number":"1-1", "title":"浅层试掘坑", "layout_version":1,
	"bounds":Rect2(-1300,-1100,2800,2200), "theme":"copper", "base_rock_tier":0,
	"weapon_pool":["lance","blade","nest","shell"], "molt_rank":1,
	"enemy_scale":{"hp":1.0,"dmg":1.0}, "next_stage":"act1_02_acid", "shaft":"pit_shaft",
	"rooms":[
		{"id":"camp","kind":"camp","title":"井口营地","pos":Vector2.ZERO,"extent":Vector2(222,180)},
		{"id":"molt_first","kind":"molt","title":"古代遗蜕 · 铜脉尽头","pos":Vector2(544,408),"extent":Vector2(113,100),
			"choices":["lance","blade","nest"],"discover":true},
		{"id":"pit_switch","kind":"room","title":"折轨岔口","pos":Vector2(476,-150),"extent":Vector2(170,116),
			"enemies":["guard","runner","grunt","grunt","shooter"],"requires_objective":"deposit"},
		{"id":"pit_rail","kind":"room","title":"井道检修间","pos":Vector2(826,-461),"extent":Vector2(219,158),
			"enemies":["guard","guard","runner","runner","grunt","grunt","shooter","runner","grunt","shooter","grunt"],"discover":true},
		{"id":"pit_shelf","kind":"crystal","title":"警报晶洞 · 西壁矿带","pos":Vector2(-552,-88),"extent":Vector2(155,133),
			"enemies":["grunt","runner","grunt","guard"],"habitat":"crystal_alarm","discover":true,"sonar":false},
		{"id":"pit_shaft","kind":"shaft","title":"东北升降井","pos":Vector2(1092,-744),"extent":Vector2(151,116)},
	],
	"rails":[Vector2(19,-29),Vector2(302,-90),Vector2(476,-150),Vector2(637,-286),
		Vector2(826,-461),Vector2(999,-629),Vector2(1092,-744)],
	"paths":[
		[Vector2(85,64),Vector2(250,187.5),46.0],
		[Vector2(-139,-22),Vector2(-381,-64),63.0],
	],
	"rail_width":65.0,
	"starter_cells":[Vector2i(13,10),Vector2i(14,10),Vector2i(14,11),Vector2i(15,11),
		Vector2i(16,12),Vector2i(17,12),Vector2i(17,13),Vector2i(18,13)],
	"ore_lodes":{
		"pit_switch_lode":[Vector2(488,-268),Vector2(656,-379),6,2],
		"pit_shaft_lode":[Vector2(881,-601),Vector2(1044,-688),4,2],
		"pit_west_lode":[Vector2(-452,-129),Vector2(-609,-233),4,2],
	},
	"gates":[
		{"id":"pit_plug","rect":Rect2(1008,-792,144,108),"kind":"shaft",
			"title":"东北升降井","hint":"领取首座遗蜕并累计卸矿 15 铜后，就能挖通井口。"},
	],
	"objectives":[
		{"id":"first_molt","kind":"relic","site":"molt_first","title":"领取首座遗蜕",
			"detail":"按 R 找东南铜脉，挖到遗蜕后长按 F。","xp":40},
		{"id":"deposit","kind":"deposit","site":"camp","title":"带回铜矿",
			"detail":"回井口营地长按 F 卸矿。","amount":15,"xp":40},
		{"id":"pit_exit","kind":"shaft","site":"pit_shaft","title":"下潜到酸蚀旧矿道",
			"detail":"沿铁轨去东北，挖通井口并长按 F。","xp":40,"points":1},
	],
}

const ACID := {
	"id":"act1_02_acid", "act":1, "number":"1-2", "title":"酸蚀旧矿道", "layout_version":1,
	"bounds":Rect2(-1560,-1600,4200,3200), "theme":"copper", "base_rock_tier":0,
	"weapon_pool":["lance","blade","shell","pool","spore","hunter","nest"], "molt_rank":1,
	"enemy_scale":{"hp":1.10,"dmg":1.12}, "next_stage":"act1_03_ironjaw", "shaft":"acid_shaft",
	"rooms":[
		{"id":"camp","kind":"camp","title":"旧矿道营地","pos":Vector2.ZERO,"extent":Vector2(246,184)},
		{"id":"nest_west","kind":"nest","title":"西口酸甲虫巢","pos":Vector2(-887,214),"extent":Vector2(194,148),
			"enemies":["guard","runner","grunt","shooter"],"habitat":"acid","discover":true},
		{"id":"molt_edge","kind":"molt","title":"古代遗蜕 · 酸蚀环刃","pos":Vector2(658,-475),"extent":Vector2(152,123),
			"choices":["blade","pool","spore"],"enemies":["guard","runner","grunt","shooter"],"discover":true},
		{"id":"station_mid","kind":"station","title":"旧矿道中环矿站","pos":Vector2(1034,-85),"extent":Vector2(214,150)},
		{"id":"acid_crossing","kind":"room","title":"东翼断轨岔口","pos":Vector2(1928,-60),"extent":Vector2(155,143),
			"enemies":["guard","runner","runner","grunt","grunt"]},
		{"id":"east_beacon_n","kind":"beacon","title":"北线照明信标","pos":Vector2(1976,-642),"extent":Vector2(166,153),
			"enemies":["guard","guard","runner","runner","shooter","grunt","grunt"],"discover":true},
		{"id":"east_beacon_s","kind":"beacon","title":"南线照明信标","pos":Vector2(2126,520),"extent":Vector2(194,159),
			"enemies":["guard","guard","runner","runner","shooter","grunt","grunt","grunt"],"discover":true},
		{"id":"acid_warden","kind":"guard_room","title":"酸甲巨虫守井房","pos":Vector2(2370,-1137),"extent":Vector2(177,151),
			"enemies":["elite","guard","guard","runner","runner","shooter","shooter","grunt","grunt","grunt"],
			"requires_gate":"east_guard_gate","discover":true},
		{"id":"acid_shaft","kind":"shaft","title":"断轨域升降井","pos":Vector2(2472,-1190),"extent":Vector2.ZERO},
		{"id":"ironback_yard","kind":"room","title":"铁背旧工地","pos":Vector2(530,620),"extent":Vector2(253,171)},
		{"id":"ancient_wall","kind":"breakwall","title":"古裂岩门","pos":Vector2(862,648),"extent":Vector2.ZERO},
		{"id":"crack_vault","kind":"room","title":"古岩藏室","pos":Vector2(1196,648),"extent":Vector2(167,127),"discover":true},
	],
	"rails":[Vector2(0,-26),Vector2(500,-62),Vector2(1034,-85),Vector2(1505,-81),Vector2(1928,-60)],
	"rail_width":72.0,
	"paths":[
		[Vector2(-120,45),Vector2(-497,134),70.0],[Vector2(-497,134),Vector2(-887,214),70.0],
		[Vector2(478,-58),Vector2(593,-268),60.0],[Vector2(593,-268),Vector2(658,-475),53.0],
		[Vector2(1895,-104),Vector2(1976,-642),62.0],
		[Vector2(1918,5),Vector2(2040,270),65.0],[Vector2(2040,270),Vector2(2126,520),64.0],
		[Vector2(1976,-642),Vector2(2138,-907),64.0],[Vector2(2138,-907),Vector2(2370,-1137),62.0],
		[Vector2(42,98),Vector2(278,336),65.0],[Vector2(278,336),Vector2(493,612),65.0],
		[Vector2(530,620),Vector2(1196,648),70.0],
	],
	"acid_trail":[Vector2(-112,28),Vector2(-341,89),Vector2(-594,158),Vector2(-825,204)],
	"white_shell_approach":Vector2(1683,-74),
	"rock_zones":[{"rect":Rect2(1704,-1600,120,3200),"tier":1,"solid":true}],
	"ore_lodes":{
		"acid_trail_lode":[Vector2(-261,115),Vector2(-643,221),9,2],
		"acid_mid_lode":[Vector2(534,-188),Vector2(819,-238),9,2],
		"white_shell_lode":[Vector2(1482,-159),Vector2(1795,-151),9,1],
		"south_beacon_lode":[Vector2(1976,77),Vector2(2277,449),9,1],
		"north_beacon_lode":[Vector2(1934,-758),Vector2(2280,-1080),10,1],
		"vault_lode":[Vector2(1078,678),Vector2(1298,758),5,1],
		"acid_west_lode":[Vector2(-653,-340),Vector2(-918,-508),6,1],
	},
	"beacons":["east_beacon_n","east_beacon_s"], "beacon_reach":620.0,
	"gates":[
		{"id":"east_guard_gate","rect":Rect2(2090,-1409,523,496),"inner":Rect2(2217,-1288,324,292),
			"opening":[Vector2(2125,-887),Vector2(2269,-1037),58.0],
			"title":"东翼守井闸","hint":"校准北线和南线两座照明信标，闸门才会开启。"},
		{"id":"ancient_gate","rect":Rect2(894,430,523,435),"inner":Rect2(1080,502,261,286),
			"opening":[Vector2(864,638),Vector2(1114,645),58.0],"kind":"breakwall",
			"title":"古裂岩门","hint":"引铁背重甲冲撞裂纹。学会爆破冲刺后也能炸开。"},
		{"id":"acid_plug","rect":Rect2(2427,-1230,116,96),"kind":"shaft",
			"title":"断轨域升降井","hint":"击败酸甲巨虫后，挖通升降井。"},
	],
	"breakwall":{
		"id":"ironback_breach", "gate":"ancient_gate", "site":"ancient_wall", "vault":"crack_vault",
		"actor_id":"ironback", "spawn":Vector2(570,632),"replace_seconds":30.0,
		"armor":{"hp":405.0,"front_damage_factor":.40,"charge_speed":680.0,"charge_windup":.95},
		"reward":{"xp":55,"weapon":"shell","rank":2},"first_kill":{"xp":18,"copper":2},
	},
	"objectives":[
		{"id":"acid_1","kind":"acid","site":"nest_west","title":"掌握一级溶酸",
			"detail":"沿西侧酸痕找到虫巢。清巢后长按 F 剥离酸囊，带回营地。","tier":1,"xp":40},
		{"id":"light_east","kind":"beacons","title":"点亮东翼",
			"detail":"穿过白壳岩，长按 F 校准两座照明信标。","xp":40},
		{"id":"acid_exit","kind":"shaft","site":"acid_shaft","title":"击败守井精英并开井",
			"detail":"进入守井房击败酸甲巨虫，再挖通井口并长按 F。","xp":40,"points":1},
	],
}

const LATER := [
	{"id":"act1_03_ironjaw","act":1,"number":"1-3","title":"断轨铁颚域"},
	{"id":"act1_04_rift","act":1,"number":"1-4","title":"白晶织丝峡"},
]
const PLAYABLE := [PIT, ACID]
const MUTATION_ID := "act1_mutation"

static func ids(edition: String) -> Array:
	if edition == "act1_p4": return ACT1_IDS + [MUTATION_ID] + Act2.IDS
	if edition == "act1_p3": return ACT1_IDS + [MUTATION_ID]
	return ACT1_IDS if edition == "act1" else P1_IDS

static func playable(stage_index: int, edition := "act1") -> bool:
	if edition == "act1_p4": return stage_index >= 0 and stage_index < ids(edition).size()
	return stage_index >= 0 and stage_index < (5 if edition == "act1_p3" else PLAYABLE.size())

static func specs(edition := "act1") -> Array:
	if edition == "act1_p4": return specs("act1_p3") + Act2.SPECS
	if edition == "act1_p3": return PLAYABLE + [Depths.IRONJAW, Depths.RIFT, Depths.MUTATION]
	return PLAYABLE + LATER

static func stage(stage_index: int, combat_overhaul := false) -> Dictionary:
	var spec: Dictionary = specs("act1_p4")[stage_index]
	if not combat_overhaul: return spec
	var scale: Vector2 = CombatProfile.SCALES[stage_index]
	return spec.merged({"legacy_enemy_scale":spec.enemy_scale, "enemy_scale":{"hp":scale.x,"dmg":scale.y}}, true)

static func title(stage_index: int) -> String:
	return specs()[stage_index].title

static func rank_cap(edition: String, milestones: Dictionary, act := 1) -> int:
	if edition == "act1_p4" and (act == 2 or milestones.has("unlocked:" + Act2.IDS[0])): return ACT_CAPS[2]
	return ACT_CAPS[1]
