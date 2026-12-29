extends RefCounted

const IDS := ["act2_01_roots", "act2_02_spores", "act2_03_magma", "act2_04_weaver"]
const FIRE := ["ember_helix","cinder_ray","flare_claw","magma_lob"]
const EARTH := ["fault_spines","stone_roller","shale_pit","basalt_guard"]
const WIND := ["hook_gust","roving_eye","pinch_kites"]
const WEAPONS := FIRE + EARTH + WIND
const TECH_COST := {"venom_gland":3}
const OVERCLOCK_COST := {"iron_marrow":2,"venom_gland":1,"overclock_core":1}
const ELITE_HP := 1650.0
const HUNT := ["runner","runner","grunt","guard","shooter","shooter"]
const ROOT_GUARD := ["guard","guard","runner","grunt","shooter"]
const MAGMA_GUARD := ["elite","guard","guard","runner","runner","shooter","shooter"]

const ROOTS := {
	"id":IDS[0], "act":2, "number":"2-1", "title":"根甲毒窟", "layout_version":1,
	"bounds":Rect2(-2800,-2500,6800,5000), "theme":"venom", "base_rock_tier":1, "rail_width":92.0,
	"next_stage":IDS[1], "shaft":"root_shaft", "shaft_gate":"root_plug",
	"weapon_pool":FIRE, "molt_rank":3, "enemy_scale":{"hp":1.36,"dmg":1.25},
	"beacons":["root_lamp_w","root_lamp_n","root_lamp_e"], "beacon_reach":535.0,
	"drill_site":"root_drill","drill_gate":"root_drill_gate",
	"rooms":[
		{"id":"camp","kind":"camp","title":"根甲营地","pos":Vector2.ZERO,"extent":Vector2(280,210)},
		{"id":"root_lamp_w","kind":"beacon","title":"西根净化信标","pos":Vector2(-1350,590),"extent":Vector2(235,186),"enemies":ROOT_GUARD,"discover":true},
		{"id":"root_lamp_n","kind":"beacon","title":"北根净化信标","pos":Vector2(872,-1174),"extent":Vector2(206,190),"enemies":HUNT,"discover":true},
		{"id":"root_lamp_e","kind":"beacon","title":"东根净化信标","pos":Vector2(2006,831),"extent":Vector2(236,178),"enemies":ROOT_GUARD,"discover":true},
		{"id":"root_fire_w","kind":"molt","title":"西根遗蜕 · 双螺焰","pos":Vector2(-1495,474),"extent":Vector2(111,88),"choices":["ember_helix"],"requires_beacon":"root_lamp_w","discover":true},
		{"id":"root_fire_n","kind":"molt","title":"北根遗蜕 · 熔芯束","pos":Vector2(984,-1309),"extent":Vector2.ZERO,"choices":["cinder_ray"],"requires_beacon":"root_lamp_n","discover":true},
		{"id":"root_fire_e","kind":"molt","title":"东根遗蜕 · 熔螯","pos":Vector2(2104,966),"extent":Vector2.ZERO,"choices":["flare_claw"],"requires_beacon":"root_lamp_e","discover":true},
		{"id":"root_drill","kind":"drill","title":"根甲深层钻机","pos":Vector2(2880,-390),"extent":Vector2(329,237),"shortcut":[Vector2(2690,-326),Vector2(2420,15),Vector2(2050,438)]},
		{"id":"root_shaft","kind":"shaft","title":"孢雾地缝升降井","pos":Vector2(3554,-780),"extent":Vector2(140,125)},
	],
	"rails":[Vector2.ZERO,Vector2(1010,-224),Vector2(1760,-373),Vector2(2430,-385),Vector2(2880,-390),Vector2(3554,-780)],
	"paths":[
		[Vector2.ZERO,Vector2(-680,215),86.0],[Vector2(-680,215),Vector2(-1350,590),80.0],
		[Vector2(750,-165),Vector2(410,-720),80.0],[Vector2(410,-720),Vector2(872,-1174),90.0],
		[Vector2(1350,-286),Vector2(1510,475),94.0],[Vector2(1510,475),Vector2(2006,831),94.0],
	],
	"hazards":[
		{"site":"root_lamp_w","pos":Vector2(-1350,590),"radius":340.0,"kind":"poison","dps":7.0},
		{"site":"root_lamp_n","pos":Vector2(872,-1174),"radius":310.0,"kind":"poison","dps":7.0},
		{"site":"root_lamp_e","pos":Vector2(2006,831),"radius":350.0,"kind":"poison","dps":7.0},
	],
	"ore_lodes":{
		"root_bank":[Vector2(310,-195),Vector2(810,-325),13,3],
		"root_east":[Vector2(2050,1028),Vector2(2380,1000),12,3],
	},
	"gates":[
		{"id":"root_drill_gate","rect":Rect2(2500,-685,756,566),"inner":Rect2(2560,-609,640,432),
			"opening":[Vector2(2429,-385),Vector2(2645,-390),88.0],"title":"根甲钻机隔离闸","hint":"启动三座净化信标解除毒雾隔离。"},
		{"id":"root_plug","kind":"shaft","rect":Rect2(3495,-823,118,102),"title":"孢雾地缝升降井","hint":"完成深层钻机守卫后凿开井盖。"},
	],
	"objectives":[
		{"id":"root_purify","kind":"beacons","site":"root_lamp_w","title":"净化三座根窟","detail":"沿西、北、东三条支洞找信标，长按 F 驱散当地毒雾、露出遗蜕。","xp":60},
		{"id":"root_defend","kind":"act2_drill","site":"root_drill","title":"夺回深层钻机","detail":"长按 F 启动钻机，在虫潮中守住 20 秒。","xp":65},
		{"id":"root_descend","kind":"shaft","site":"root_shaft","title":"进入孢雾地缝","detail":"沿钻机后的铁轨挖开隔离井，长按 F 下潜。","xp":40,"points":1},
	],
}

const SPORES := {
	"id":IDS[1], "act":2, "number":"2-2", "title":"孢雾地缝", "layout_version":1,
	"bounds":Rect2(-2300,-2300,6400,5000), "theme":"venom", "base_rock_tier":2, "rail_width":94.0,
	"next_stage":IDS[2], "shaft":"spore_shaft", "shaft_gate":"spore_plug",
	"weapon_pool":EARTH, "molt_rank":3, "enemy_scale":{"hp":1.48,"dmg":1.31},
	"sample_sites":["spore_sample_n","spore_sample_s","spore_sample_e"],
	"rooms":[
		{"id":"camp","kind":"camp","title":"地缝勘探营地","pos":Vector2.ZERO,"extent":Vector2(280,211)},
		{"id":"spore_sample_n","kind":"seam","title":"北壁毒晶","pos":Vector2(482,-1230),"extent":Vector2(252,169),"enemies":HUNT,"material":"venom_gland","amount":2,"discover":true},
		{"id":"spore_sample_s","kind":"seam","title":"南巢毒晶","pos":Vector2(1489,1185),"extent":Vector2(239,174),"enemies":ROOT_GUARD,"material":"venom_gland","amount":2,"discover":true},
		{"id":"spore_sample_e","kind":"seam","title":"东端毒晶","pos":Vector2(2537,-721),"extent":Vector2(205,173),"enemies":HUNT,"material":"venom_gland","amount":2,"discover":true},
		{"id":"spore_earth_n","kind":"molt","title":"北壁遗蜕 · 裂地锥","pos":Vector2(310,-1260),"extent":Vector2.ZERO,"choices":["fault_spines"],"requires_sample":"spore_sample_n","discover":true},
		{"id":"spore_earth_s","kind":"molt","title":"南巢遗蜕 · 滚岩囊","pos":Vector2(1640,1190),"extent":Vector2.ZERO,"choices":["stone_roller"],"requires_sample":"spore_sample_s","discover":true},
		{"id":"spore_earth_e","kind":"molt","title":"东端遗蜕 · 沉砾井","pos":Vector2(2666,-784),"extent":Vector2.ZERO,"choices":["shale_pit"],"requires_sample":"spore_sample_e","discover":true},
		{"id":"spore_shelter","kind":"molt","title":"通风洞遗蜕 · 玄甲盾","pos":Vector2(-1100,510),"extent":Vector2(190,132),"enemies":ROOT_GUARD,"choices":["basalt_guard"],"discover":true},
		{"id":"spore_shaft","kind":"shaft","title":"玄武岩隔离井","pos":Vector2(3550,-65),"extent":Vector2(173,142)},
	],
	"rails":[Vector2.ZERO,Vector2(1060,-52),Vector2(2190,-61),Vector2(3550,-65)],
	"paths":[
		[Vector2(505,-32),Vector2(368,-620),94.0],[Vector2(368,-620),Vector2(482,-1230),85.0],
		[Vector2(1110,-48),Vector2(946,584),86.0],[Vector2(946,584),Vector2(1489,1185),94.0],
		[Vector2(2170,-60),Vector2(2537,-721),96.0],[Vector2.ZERO,Vector2(-1100,510),84.0],
	],
	"hazards":[
		{"site":"spore_sample_n","pos":Vector2(465,-1140),"radius":326.0,"kind":"spores","dps":11.0},
		{"site":"spore_sample_s","pos":Vector2(1420,1110),"radius":327.0,"kind":"spores","dps":11.0},
		{"site":"spore_sample_e","pos":Vector2(2490,-680),"radius":293.0,"kind":"spores","dps":11.0},
	],
	"rock_zones":[{"rect":Rect2(3240,-2300,125,5000),"tier":3,"solid":true}],
	"ore_lodes":{
		"spore_north":[Vector2(262,-842),Vector2(187,-1300),12,3],
		"spore_east":[Vector2(2110,-423),Vector2(2470,-524),12,3],
	},
	"gates":[
		{"id":"spore_plug","kind":"shaft","rect":Rect2(3495,-112,118,98),"title":"玄武岩隔离井","hint":"净化三座毒晶脉，在营地完成三级溶酸／热能改造。"},
	],
	"objectives":[
		{"id":"spore_collect","kind":"samples","site":"spore_sample_n","title":"开采三座毒晶脉","detail":"趁孢雾退去进洞，长按 F 取走毒晶。每取走一脉，孢雾便会散去。","xp":65},
		{"id":"spore_heat","kind":"acid","site":"camp","title":"升级三级溶酸／热能","detail":"回营改造台使用预留的 3 枚毒晶，取得开凿玄武岩和耐热能力。","tier":3,"xp":50},
		{"id":"spore_exit","kind":"shaft","site":"spore_shaft","title":"穿过玄武岩隔离井","detail":"沿东侧铁轨凿穿三级岩脊和井盖，长按 F 进入熔岩矿脉。","xp":40,"points":1},
	],
}

const MAGMA := {
	"id":IDS[2], "act":2, "number":"2-3", "title":"熔岩矿脉", "layout_version":1,
	"bounds":Rect2(-2450,-2500,7100,5300), "theme":"magma", "base_rock_tier":2, "rail_width":96.0,
	"next_stage":IDS[3], "shaft":"magma_shaft", "shaft_gate":"magma_plug",
	"weapon_pool":WIND, "molt_rank":3, "enemy_scale":{"hp":1.61,"dmg":1.41},
	"elite_site":"magma_lord", "sample_sites":["magma_iron_w","magma_iron_s"],
	"rooms":[
		{"id":"camp","kind":"camp","title":"冷却台营地","pos":Vector2.ZERO,"extent":Vector2(293,215)},
		{"id":"magma_iron_w","kind":"seam","title":"凝壳熔铁脉","pos":Vector2(777,-1050),"extent":Vector2(254,208),"enemies":ROOT_GUARD,"material":"iron_marrow","amount":3,"discover":true},
		{"id":"magma_iron_s","kind":"seam","title":"热泉熔铁脉","pos":Vector2(2180,1170),"extent":Vector2(244,206),"enemies":HUNT,"material":"iron_marrow","amount":3,"discover":true},
		{"id":"magma_wind_w","kind":"molt","title":"冷风遗蜕 · 折风矢","pos":Vector2(920,-1200),"extent":Vector2.ZERO,"choices":["hook_gust"],"requires_sample":"magma_iron_w","discover":true},
		{"id":"magma_wind_s","kind":"molt","title":"热泉遗蜕 · 游风眼","pos":Vector2(2348,1262),"extent":Vector2.ZERO,"choices":["roving_eye"],"requires_sample":"magma_iron_s","discover":true},
		{"id":"magma_lord","kind":"guard_room","title":"熔岩领主","pos":Vector2(3346,-532),"extent":Vector2(430,307),
			"enemies":MAGMA_GUARD,"habitat":"magma_lord","requires_objective":"magma_supply","discover":true},
		{"id":"magma_wind_e","kind":"molt","title":"熔壳遗蜕 · 对流刃","pos":Vector2(3470,-690),"extent":Vector2.ZERO,"choices":["pinch_kites"],"requires_clear":"magma_lord","discover":true},
		{"id":"magma_shaft","kind":"shaft","title":"织疫主厅升降井","pos":Vector2(4260,-970),"extent":Vector2(160,144)},
	],
	"rails":[Vector2.ZERO,Vector2(1150,-84),Vector2(2330,-159),Vector2(3346,-532),Vector2(4260,-970)],
	"paths":[
		[Vector2(515,-37),Vector2(447,-536),85.0],[Vector2(447,-536),Vector2(777,-1050),96.0],
		[Vector2(1850,-132),Vector2(1790,602),92.0],[Vector2(1790,602),Vector2(2180,1170),96.0],
		[Vector2(2900,-365),Vector2(2930,286),91.0],[Vector2(2930,286),Vector2(3600,-294),91.0],
	],
	"rock_zones":[{"rect":Rect2(2688,-2500,130,5300),"tier":3,"solid":true}],
	"hazards":[
		{"pos":Vector2(774,-1126),"radius":114.0,"kind":"lava","dps":18.0},
		{"pos":Vector2(2110,1250),"radius":128.0,"kind":"lava","dps":18.0},
		{"pos":Vector2(3142,-406),"radius":122.0,"kind":"lava","dps":18.0},
		{"pos":Vector2(3590,-615),"radius":105.0,"kind":"lava","dps":18.0},
	],
	"ore_lodes":{
		"magma_copper_w":[Vector2(249,-196),Vector2(785,-340),16,4],
		"magma_copper_s":[Vector2(2070,1392),Vector2(2540,1325),15,4],
		"magma_copper_e":[Vector2(3550,-1051),Vector2(4050,-1075),15,4],
	},
	"gates":[
		{"id":"magma_plug","kind":"shaft","rect":Rect2(4192,-1024,130,111),"title":"织疫主厅升降井","hint":"击败熔岩领主，才能开凿井盖。"},
	],
	"objectives":[
		{"id":"magma_supply","kind":"samples","site":"magma_iron_w","title":"采集两脉熔铁","detail":"沿冷道绕过熔浆，长按 F 开采两处凝壳矿脉。","xp":65},
		{"id":"magma_duel","kind":"act2_elite","site":"magma_lord","title":"击败熔岩领主","detail":"避开重甲正面的蓄力冲撞，绕到侧背攻击。领主携带超频核心。","xp":90},
		{"id":"magma_exit","kind":"shaft","site":"magma_shaft","title":"前往织疫主厅","detail":"可先回营改装一件五阶武器，再挖开东北井盖。","xp":40,"points":1},
	],
}

const WEAVER := {
	"id":IDS[3], "act":2, "number":"2-4", "title":"织疫主厅", "layout_version":1,
	"bounds":Rect2(-2450,-2550,7100,5200), "theme":"venom", "base_rock_tier":2, "rail_width":102.0,
	"next_stage":"", "shaft":"", "boss_kind":2, "boss_health":14600.0,
	"boss_site":"plague_weaver", "boss_unlock_gate":"weaver_gate", "boss_face":Rect2(2920,-594,94,140),
	"weapon_pool":WEAPONS, "molt_rank":3, "enemy_scale":{"hp":1.74,"dmg":1.5},
	"rooms":[
		{"id":"camp","kind":"camp","title":"织疫前哨","pos":Vector2.ZERO,"extent":Vector2(302,223)},
		{"id":"weaver_filter_w","kind":"beacon","title":"北侧净化阀","pos":Vector2(1560,-1130),"extent":Vector2(260,179),"enemies":HUNT,"discover":true},
		{"id":"weaver_filter_s","kind":"beacon","title":"南侧净化阀","pos":Vector2(2160,652),"extent":Vector2(260,195),"enemies":ROOT_GUARD,"discover":true},
		{"id":"weaver_forge","kind":"seam","title":"主厅前富毒晶","pos":Vector2(864,590),"extent":Vector2(191,156),"enemies":ROOT_GUARD,"material":"venom_gland","amount":3,"discover":true},
		{"id":"plague_weaver","kind":"den","title":"疫巫 · 织疫者","pos":Vector2(3690,-514),"extent":Vector2(586,462)},
	],
	"beacons":["weaver_filter_w","weaver_filter_s"], "beacon_reach":515.0,
	"rails":[Vector2.ZERO,Vector2(800,-152),Vector2(1590,-344),Vector2(2600,-514),Vector2(3690,-514)],
	"paths":[
		[Vector2(820,-154),Vector2(864,590),93.0],[Vector2(1400,-301),Vector2(1560,-1130),91.0],
		[Vector2(2090,-426),Vector2(2160,652),94.0],
	],
	"hazards":[
		{"site":"weaver_filter_w","pos":Vector2(1560,-1130),"radius":334.0,"kind":"poison","dps":8.0},
		{"site":"weaver_filter_s","pos":Vector2(2160,652),"radius":346.0,"kind":"poison","dps":8.0},
	],
	"ore_lodes":{"hall_banks":[Vector2(290,-190),Vector2(815,-305),16,4]},
	"rock_zones":[{"rect":Rect2(2920,-594,94,140),"tier":3,"solid":true}],
	"gates":[
		{"id":"weaver_gate","rect":Rect2(2950,-1058,1380,1090),"inner":Rect2(3090,-984,1200,940),
			"opening":[Vector2(2856,-518),Vector2(3170,-518),98.0],"title":"织疫主厅隔离门","hint":"长按 F 复位两座净化阀。门开后还要凿开三级岩壁。"},
	],
	"objectives":[
		{"id":"weaver_filters","kind":"beacons","site":"weaver_filter_w","title":"复位两座净化阀","detail":"长按 F 关闭南、北两条孢雾支线，降低主厅内的毒压。","xp":65},
		{"id":"weaver_breach","kind":"boss_breach","site":"plague_weaver","title":"凿开织疫主厅","detail":"沿中央轨道凿开门后的玄武岩，主动进入主厅。","xp":50},
		{"id":"weaver_victory","kind":"boss","site":"plague_weaver","title":"击败疫巫 · 织疫者","detail":"避开毒线和孢池。打碎护毒囊可让疫巫硬直，短时间内承受更多伤害。","xp":90,"points":1},
	],
}

const SPECS := [ROOTS, SPORES, MAGMA, WEAVER]
