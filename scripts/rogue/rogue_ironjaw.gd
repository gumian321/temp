extends "res://scripts/cave_world.gd"

# The route drawing, combat rooms and terrain share these coordinates.
const SCALE = 5.0
const ORGAN_SIGHT = 128.0
const PLAN_BOUNDS = Rect2(12, -15, 2388, 1022)
const START = Vector2(120, 392)
const ENTRANCE = Vector2(278, 405)
const FORK = Vector2(462, 394)
const MAIN = Vector2(780, 427)
const CHAMBER = Vector2(1042, 455)
const ELITE_ENTRY = Vector2(645, 177)
const ELITE = Vector2(868, 114)
const ELITE_EXIT = Vector2(1110, 176)
const ORE = Vector2(570, 640)
const DEEP_ORE = Vector2(916, 759)
const WALL_A = Vector2(922, 633)
const WALL_B = Vector2(916, 591)
const NORTH_WALL_A = Vector2(1067, 273)
const NORTH_WALL_B = Vector2(1067, 319)
const MERGE = Vector2(1440, 420)
const MID_SHOP = MERGE + Vector2(18, -18)
const NECK = Vector2(1598, 345)
const HUSK = Vector2(1666, 716)
const GATE_JOIN = Vector2(1820, 422)
const LATE_SHOP = GATE_JOIN + Vector2(43, -11)
const GATE = Vector2(1904, 425)
const ARENA = Vector2(2100, 424)
const EXIT = Vector2(2312, 354)
const DRAIN_LIP = Vector2(300, 665)
const DRAIN_OUT = Vector2(270, 533)
const SHORTCUTS = [[WALL_A, WALL_B], [NORTH_WALL_A, NORTH_WALL_B]]
const WALL_START = .34
const WALL_END = .66
const SWARM_CHAMBER_MOUTHS = [
	[Vector2(-260,-30), Vector2(-35,-280), Vector2(156,229)],
	[Vector2(-238,110), Vector2(40,-287), Vector2(104,240)],
	[Vector2(-260,-66), Vector2(-12,-282), Vector2(165,215)]
]
const ROOMS = [
	[START, Vector2(95, 72)], [ENTRANCE, Vector2(107, 83)], [FORK, Vector2(98, 73)],
	[Vector2(390, 392), Vector2(49, 47)],
	[MAIN, Vector2(144, 106)], [CHAMBER, Vector2(123, 105)],
	[ELITE_ENTRY, Vector2(96, 73)], [ELITE, Vector2(142, 105)], [ELITE_EXIT, Vector2(109, 83)],
	[ORE, Vector2(106, 88)], [DEEP_ORE, Vector2(145, 111)],
	[MERGE, Vector2(162, 117)], [HUSK, Vector2(151, 106)], [GATE_JOIN, Vector2(72, 61)],
	[ARENA, Vector2(160, 125)], [EXIT, Vector2(64, 47)]
]
const ROUTES = [
	[27.0, [START, ENTRANCE, FORK, Vector2(621, 438), MAIN, CHAMBER,
		Vector2(1218, 460), Vector2(1310, 391), MERGE]],
	[23.0, [FORK, Vector2(525, 273), ELITE_ENTRY, Vector2(759, 141), ELITE,
		ELITE_EXIT, Vector2(1260, 251), MERGE]],
	[25.0, [FORK, Vector2(489, 535), ORE, Vector2(737, 687), DEEP_ORE,
		Vector2(1167, 751), Vector2(1271, 640), Vector2(1348, 529), Vector2(1449, 512), MERGE]],
	[18.0, [MERGE, NECK, Vector2(1712, 369), GATE_JOIN]],
	[28.0, [MERGE, Vector2(1483, 550), Vector2(1513, 623), HUSK, Vector2(1798, 608), GATE_JOIN]],
	[28.0, [GATE_JOIN, GATE, ARENA, Vector2(2212, 415), EXIT]],
	[21.0, [DEEP_ORE, Vector2(920, 684), WALL_A, WALL_B, Vector2(848, 543), Vector2(800, 509), MAIN]],
	[22.0, [ELITE_EXIT, Vector2(1066,220), NORTH_WALL_A, NORTH_WALL_B, Vector2(1048,365), CHAMBER]],
	[19.0, [DEEP_ORE, Vector2(756, 878), Vector2(516, 872), Vector2(377, 800), DRAIN_LIP, DRAIN_OUT, ENTRANCE]],
	[22.0, [ARENA, Vector2(2222, 417), Vector2(2210, 543), Vector2(2256, 590)]]
]
const DRAIN_ROUTE = 8
const FIRST_REST = Vector2(1250, 424)
const FIRST_SHOP = FIRST_REST + Vector2(12, -13)
const FIRST_MERGE_UPPER = Vector2(1518, 346)
const FIRST_MERGE_LOWER = Vector2(1507, 527)
const FIRST_APPROACHES = [
	[27.0, [START, ENTRANCE, FORK, Vector2(621, 438), MAIN, CHAMBER, Vector2(1167, 461), FIRST_REST]],
	[21.0, [FORK, Vector2(525, 273), ELITE_ENTRY, Vector2(759, 141), ELITE, ELITE_EXIT,
		Vector2(1177, 234), Vector2(1238, 315), FIRST_REST]],
	[25.0, [FORK, Vector2(489, 535), ORE, Vector2(737, 687), DEEP_ORE, Vector2(1167, 751),
		Vector2(1271, 640), Vector2(1255, 543), FIRST_REST]],
]
const FIRST_CONFLUENCE = [25.0, [FIRST_REST, Vector2(1313, 387), Vector2(1370, 403), MERGE]]
const FIRST_ROOMS = [
	[FIRST_REST, Vector2(54, 46)], [Vector2(813, 43), Vector2(41, 29)],
	[Vector2(921, 50), Vector2(43, 31)], [Vector2(994, 675), Vector2(52, 38)],
	[FIRST_MERGE_UPPER, Vector2(37, 33)], [FIRST_MERGE_LOWER, Vector2(42, 40)],
]
const FIRST_PILLARS = [
	[Vector2(285, 446), Vector2(13, 11)],
	[Vector2(749, 393), Vector2(18, 21)], [Vector2(841, 473), Vector2(20, 21)],
	[Vector2(868, 147), Vector2(14, 16)], [Vector2(967, 709), Vector2(16, 16)],
]
const FIRST_WEAPON_CACHE = "outpost_cache"
const FIRST_WEAPON_CACHE_AT = Vector2(390, 392)
const EQUIPMENT_DROPS = 11
const MYSTERY_SOURCES = [FIRST_WEAPON_CACHE, "brood_elite", "stone_elite", "mine_elite", "king"]
const VEINS = [
	{"at": Vector2(230, 477), "approach": Vector2(247, 443), "range": 24.0, "ore": 6},
	{"at": Vector2(577, 727), "approach": Vector2(575, 690), "range": 23.0, "ore": 4},
	{"at": Vector2(937, 869), "approach": Vector2(928, 830), "range": 29.0, "ore": 8}
]
const PILLARS = [
	[Vector2(727, 362), Vector2(14, 24)], [Vector2(883, 478), Vector2(18, 13)],
	[Vector2(870, 706), Vector2(15, 22)], [Vector2(1000, 789), Vector2(17, 19)],
	[Vector2(1400, 472), Vector2(14, 22)], [Vector2(1509, 347), Vector2(19, 14)],
	[Vector2(1609, 763), Vector2(14, 22)],
	[Vector2(2051, 370), Vector2(15, 22)], [Vector2(2154, 470), Vector2(17, 17)]
]
const SWARM_HALLS = [MAIN, CHAMBER, ELITE, DEEP_ORE, MERGE, HUSK]
const ENCOUNTERS = [
	{"id": "entrance", "title": "前哨洞", "at": ENTRANCE, "reach": 365.0, "radius": 240.0,
		"waves": [[6,1,0,0,0], [7,2,0,0,1]], "elite_loot": "outpost"},
	{"id": "fork", "title": "岔口", "at": FORK, "reach": 305.0, "radius": 247.0, "waves": [[7,4,2,0,0]]},
	{"id": "main", "title": "碎岩厅", "at": MAIN, "reach": 495.0, "radius": 366.0,
		"waves": [[9,3,1,0,0], [8,4,2,1,1]], "elite_loot": "stone_elite"},
	{"id": "chamber", "title": "伏击洞", "at": CHAMBER, "reach": 402.0, "radius": 320.0,
		"waves": [[7,4,2,1,0], [7,4,1,0,1]]},
	{"id": "elite_entry", "title": "巢口", "at": ELITE_ENTRY, "reach": 370.0, "radius": 288.0,
		"waves": [[7,5,1,0,0], [6,5,1,0,1]], "elite_loot": "brood_elite"},
	{"id": "elite_exit", "title": "巢后道", "at": ELITE_EXIT, "reach": 357.0, "radius": 293.0,
		"waves": [[8,4,2,0,0], [6,4,1,0,1]]},
	{"id": "ore", "title": "矿脉", "at": ORE, "reach": 395.0, "radius": 283.0,
		"waves": [[9,2,1,0,0], [7,3,2,0,1]], "elite_loot": "mine_elite"},
	{"id": "deep_ore", "title": "深矿房", "at": DEEP_ORE + Vector2(98,-23), "reach": 342.0, "radius": 254.0,
		"waves": [[8,3,2,0,0], [6,3,1,0,1]]},
	{"id": "merge", "title": "回转洞", "at": MERGE, "reach": 480.0, "radius": 400.0,
		"waves": [[8,6,2,1,0], [10,5,4,1,0], [9,6,4,2,0]]},
	{"id": "husk_guards", "title": "遗蜕厅口", "at": HUSK + Vector2(-62,-41), "reach": 370.0, "radius": 240.0,
		"waves": [[7,3,2,0,0], [8,3,1,1,1]]}
]
const FIRST_ENCOUNTERS = [
	{"id": "entrance", "title": "前哨洞", "at": ENTRANCE, "reach": 365.0, "waves": [
		{"pause": 1.5, "groups": [
			{"kind": "grunt", "points": [Vector2(311, 374), Vector2(330, 398), Vector2(283, 424)]},
		]},
		{"pause": 1.7, "groups": [
			{"kind": "grunt", "points": [Vector2(317, 359), Vector2(345, 383), Vector2(353, 434)]},
			{"kind": "runner", "points": [Vector2(301, 456)]},
		]},
		{"groups": [
			{"kind": "runner", "points": [Vector2(344, 413)], "skill": "pounce", "loot": "outpost"},
			{"kind": "grunt", "points": [Vector2(315, 374), Vector2(320, 444)]},
		]},
	]},
	{"id": "fork", "at": FORK - Vector2(19, 0), "reach": 245.0, "after": "entrance", "waves": [
		{"groups": [
			{"kind": "grunt", "points": [Vector2(443, 350), Vector2(472, 370), Vector2(485, 422), Vector2(445, 430)]},
			{"kind": "runner", "points": [Vector2(481, 403)]},
			{"kind": "runner", "points": [Vector2(457, 453)], "skill": "pounce"},
		]},
	]},
	{"id": "main", "title": "碎岩厅", "at": MAIN, "reach": 475.0, "coins": 4, "weapon": "shell", "rank": 1, "waves": [
		{"groups": [
			{"kind": "guard", "points": [Vector2(811, 429)], "skill": "stone_charge", "loot": "stone_upgrade"},
			{"kind": "shooter", "points": [Vector2(818, 365)], "skill": "sentry"},
			{"kind": "grunt", "points": [Vector2(726, 444), Vector2(790, 482), Vector2(855, 414),
				Vector2(756, 359), Vector2(813, 473)]},
			{"kind": "runner", "points": [Vector2(761, 499)]},
		]},
	]},
	{"id": "chamber", "title": "伏击洞", "at": CHAMBER, "reach": 350.0, "waves": [
		{"groups": [
			{"kind": "shooter", "points": [Vector2(977, 512), Vector2(1119, 413)], "skill": "sentry"},
			{"kind": "runner", "points": [Vector2(1105, 494)], "skill": "pounce"},
			{"kind": "grunt", "points": [Vector2(1001, 420), Vector2(1021, 418), Vector2(1013, 487),
				Vector2(1070, 420), Vector2(1080, 481), Vector2(1065, 495)]},
		]},
	]},
	{"id": "elite_entry", "title": "巢口", "at": ELITE_ENTRY, "reach": 280.0, "waves": [
		{"groups": [
			{"kind": "shooter", "points": [Vector2(704, 145)], "skill": "sentry"},
			{"kind": "runner", "points": [Vector2(627, 230)]},
			{"kind": "grunt", "points": [Vector2(672, 150), Vector2(680, 193), Vector2(656, 132)]},
		]},
	]},
	{"id": "brood", "title": "织卵蛛母", "at": ELITE, "reach": 450.0, "coins": 4, "weapon": "spore", "rank": 1, "waves": [
		{"pause": 1.45, "groups": [
			{"kind": "elite", "points": [Vector2(891, 109)], "skill": "silk", "loot": "brood_upgrade"},
			{"kind": "grunt", "points": [Vector2(848, 96), Vector2(905, 134), Vector2(936, 99)]},
		]},
		{"holdouts": 1, "groups": [
			{"kind": "runner", "points": [Vector2(822, 47), Vector2(925, 52), Vector2(946, 68)]},
			{"kind": "grunt", "points": [Vector2(931, 160), Vector2(898, 177), Vector2(883, 129), Vector2(951, 179)]},
		]},
	]},
	{"id": "ore", "title": "矿脉", "at": ORE, "reach": 310.0, "waves": [
		{"groups": [
			{"kind": "runner", "points": [Vector2(614, 674)], "skill": "pounce"},
			{"kind": "grunt", "points": [Vector2(550, 612), Vector2(585, 606), Vector2(571, 673), Vector2(625, 643)]},
		]},
	]},
	{"id": "deep_ore", "title": "深矿房", "at": DEEP_ORE, "reach": 465.0, "coins": 5, "weapon": "pool", "rank": 1, "waves": [
		{"groups": [
			{"kind": "elite", "points": [Vector2(917, 797)], "skill": "rockfall"},
			{"kind": "runner", "points": [Vector2(869, 749), Vector2(920, 828)]},
			{"kind": "grunt", "points": [Vector2(990, 690), Vector2(1007, 727), Vector2(961, 762),
				Vector2(936, 680), Vector2(1018, 760)]},
		]},
	]},
	{"id": "merge", "at": MERGE, "reach": 440.0, "waves": [
		{"pause": 1.35, "groups": [
			{"kind": "guard", "points": [Vector2(1490, 416)], "skill": "stone_charge"},
			{"kind": "grunt", "points": [Vector2(1489, 382), Vector2(1534, 374), Vector2(1466, 403), Vector2(1532, 410)]},
		]},
		{"holdouts": 2, "pause": 1.25, "groups": [
			{"kind": "runner", "points": [FIRST_MERGE_LOWER], "skill": "pounce"},
			{"kind": "runner", "points": [Vector2(1480, 481), Vector2(1519, 495)]},
			{"kind": "grunt", "points": [Vector2(1449, 464), Vector2(1528, 516), Vector2(1519, 548)]},
		]},
		{"holdouts": 1, "groups": [
			{"kind": "shooter", "points": [Vector2(1548, 453)], "skill": "sentry"},
			{"kind": "grunt", "points": [Vector2(1526, 409), Vector2(1522, 443), Vector2(1431, 381), Vector2(1560, 422)]},
		]},
	]},
	{"id": "gate_patrol", "title": "首领前厅", "at": GATE_JOIN, "reach": 315.0, "waves": [
		{"groups": [
			{"kind": "guard", "points": [Vector2(1831, 429)], "skill": "stone_charge"},
			{"kind": "shooter", "points": [Vector2(1854, 390)], "skill": "sentry"},
			{"kind": "grunt", "points": [Vector2(1790, 410), Vector2(1811, 451), Vector2(1853, 440)]},
		]},
	]},
	{"id": "husk_guards", "title": "遗蜕厅口", "at": HUSK + Vector2(-62,-41), "reach": 370.0, "radius": 285.0,
		"waves": [[7,3,1,0,0], [8,3,2,1,0]]},
]
const SIDE_BOSSES = [
	{"id": "brood", "title": "织卵蛛母", "at": ELITE, "form": 1, "hp": 1680.0, "radius": 545.0},
	{"id": "stone", "title": "裂壳螳螂", "at": MAIN, "form": 2, "hp": 1860.0, "radius": 605.0},
	{"id": "mine", "title": "掘矿巨螯", "at": DEEP_ORE, "form": 0, "hp": 1950.0, "radius": 565.0},
	{"id": "husk", "title": "遗蜕甲卫", "at": HUSK, "form": 0, "hp": 2950.0, "radius": 615.0}
]
const BRANCH_GEAR = [
	["hunter", "nest", "mark", "swarm", "chain", "wraith_hook", "shade_nest", "ossuary_mark", "rattle_chain"],
	["lance", "blade", "shell", "cleave", "orb", "chain", "critical", "ember_helix", "cinder_ray", "flare_claw", "magma_lob",
		"fault_spines", "stone_roller", "shale_pit", "basalt_guard", "hook_gust", "roving_eye", "slipstream", "pinch_kites"],
	["pool", "spore", "infection", "mire", "vitality", "tide_sickle", "pressure_wave", "gel_lash", "gel_glob",
		"sun_lance", "mirror_ray", "vigil_mine", "sanctuary", "halochakram"]
]
const GEAR_POOLS = {
	"brood_elite": 0, "brood": 0,
	"stone_elite": 1, "stone": 1,
	"mine_elite": 2, "mine": 2
}
const HATCHERY_STAGE = 1
const HATCHERY_NAME = "孵化巢"
const HATCHERY_ENTRY = Vector2(850, -665)
const HATCHERY_FORK = Vector2(1575, -760)
const HATCHERY_INNER_ROOM = Vector2(2085, -910)
const HATCHERY_DEEP_ROOM = Vector2(3310, -1040)
const HATCHERY_NURSERY = Vector2(4740, -1950)
const HATCHERY_GALLERY = Vector2(6930, -2770)
const HATCHERY_INNER_EXIT = Vector2(9160, -1740)
const HATCHERY_OUTER_ROOM = Vector2(2220, 235)
const HATCHERY_REST = Vector2(3770, 1150)
const HATCHERY_OUTER_GUARDS = Vector2(4840, 2190)
const HATCHERY_SHELF = Vector2(6480, 2290)
const HATCHERY_SHELTER = Vector2(7460, 2410)
const HATCHERY_OUTER_EXIT = Vector2(9070, 1450)
const HATCHERY_JOIN = Vector2(10640, -660)
const HATCHERY_FOYER = Vector2(11820, -65)
const HATCHERY_ARENA = Vector2(13010, 45)
const HATCHERY_FIRST_HALL_ROUTE = [Vector2(1790, -844), Vector2(1966, -798), HATCHERY_INNER_ROOM, Vector2(2262, -918)]
const HATCHERY_OUTER_ROUTE = [HATCHERY_FORK, Vector2(1695, -475), Vector2(1810, -100),
	HATCHERY_OUTER_ROOM, Vector2(2630, 590), Vector2(3120, 960), HATCHERY_REST, Vector2(4280, 1635),
	HATCHERY_OUTER_GUARDS, Vector2(5400, 2500), Vector2(5970, 2610), HATCHERY_SHELF, Vector2(6910, 2010),
	HATCHERY_SHELTER, Vector2(8040, 2230), Vector2(8520, 1800), HATCHERY_OUTER_EXIT,
	Vector2(9600, 1020), Vector2(10000, 450), Vector2(10375, -200), HATCHERY_JOIN]
const HATCHERY_INNER_ROOM_SHAPE = [HATCHERY_INNER_ROOM, Vector2(307, 242)]
const HATCHERY_ROOMS = [
	[HATCHERY_ENTRY, Vector2(304, 232)], [HATCHERY_FORK, Vector2(195, 174)],
	HATCHERY_INNER_ROOM_SHAPE, [HATCHERY_DEEP_ROOM, Vector2(305, 262)],
	[HATCHERY_NURSERY, Vector2(573, 431)], [HATCHERY_GALLERY, Vector2(558, 495)],
	[HATCHERY_INNER_EXIT, Vector2(452, 358)], [HATCHERY_OUTER_ROOM, Vector2(352, 282)],
	[HATCHERY_REST, Vector2(467, 375)], [HATCHERY_OUTER_GUARDS, Vector2(448, 367)],
	[HATCHERY_SHELF, Vector2(528, 428)], [HATCHERY_SHELTER, Vector2(457, 345)],
	[HATCHERY_OUTER_EXIT, Vector2(453, 369)], [HATCHERY_JOIN, Vector2(388, 346)],
	[HATCHERY_FOYER, Vector2(516, 416)], [HATCHERY_ARENA, Vector2(649, 553)],
]
const HATCHERY_PILLARS = [
	[HATCHERY_NURSERY + Vector2(105, 182), Vector2(89, 78)],
	[HATCHERY_GALLERY + Vector2(39, -255), Vector2(119, 87)],
	[HATCHERY_SHELF + Vector2(-110, -194), Vector2(113, 80)],
	[HATCHERY_OUTER_EXIT + Vector2(84, 182), Vector2(75, 72)],
	[HATCHERY_FOYER + Vector2(-43, -198), Vector2(91, 78)],
]
const HATCHERY_FIRST_EGG = Vector2(1802, -825)
const HATCHERY_INTRO_EGG = Vector2(355, -113)
const HATCHERY_WATCHED_EGG = HATCHERY_NURSERY + Vector2(-154, 92)
const HATCHERY_LARGE_BROOD = 12
# Larger clutches sit in the mouths of the inner passages. Small eggs are set back along the walls.
const HATCHERY_EGGS = [
	[Vector2(355, -113), 3], [Vector2(925, -785), 3],
	[HATCHERY_FIRST_EGG, HATCHERY_LARGE_BROOD], [Vector2(2040, -729), 3], [Vector2(2170, -1066), 3],
	[Vector2(2810, -1070), HATCHERY_LARGE_BROOD], [Vector2(3160, -1248), 3], [Vector2(3415, -862), 3],
	[Vector2(4510, -1815), HATCHERY_LARGE_BROOD], [Vector2(5060, -1980), 3],
	[Vector2(6090, -2520), HATCHERY_LARGE_BROOD], [Vector2(7140, -2960), 3],
	[Vector2(8475, -2090), HATCHERY_LARGE_BROOD], [Vector2(9315, -1490), 3],
]
const HATCHERY_MOUTH_REPAIR = Vector2(1690, -529)
const HATCHERY_REPAIR = HATCHERY_REST + Vector2(-20, 25)
const HATCHERY_HEAL = HATCHERY_REST + Vector2(55, -28)
const HATCHERY_ENCOUNTERS = [
	{"id": "hatchery_entry", "at": HATCHERY_ENTRY, "reach": 340.0, "radius": 232.0,
		"waves": [[5, 4, 1, 0, 0]]},
	{"id": "hatchery_inner", "at": HATCHERY_INNER_ROOM, "reach": 355.0, "radius": 247.0,
		"waves": [[4, 3, 1, 0, 0]]},
	{"id": "hatchery_deep", "at": HATCHERY_DEEP_ROOM, "reach": 365.0, "radius": 247.0,
		"waves": [[5, 3, 2, 0, 0], [3, 4, 0, 1, 0]]},
	{"id": "hatchery_nursery", "at": HATCHERY_NURSERY, "reach": 480.0, "radius": 375.0,
		"waves": [[6, 4, 2, 0, 0]]},
	{"id": "hatchery_gallery", "at": HATCHERY_GALLERY, "reach": 468.0, "radius": 367.0,
		"waves": [[5, 4, 2, 1, 0]]},
	{"id": "hatchery_inner_exit", "at": HATCHERY_INNER_EXIT, "reach": 411.0, "radius": 270.0,
		"waves": [[4, 4, 1, 0, 0]]},
	{"id": "hatchery_outer", "at": HATCHERY_OUTER_ROOM, "reach": 397.0, "radius": 263.0,
		"waves": [[5, 2, 3, 0, 0]]},
	{"id": "hatchery_outer_guards", "at": HATCHERY_OUTER_GUARDS, "reach": 389.0, "radius": 258.0,
		"waves": [[5, 4, 1, 1, 0]]},
	{"id": "hatchery_shelf", "at": HATCHERY_SHELF, "reach": 465.0, "radius": 361.0,
		"waves": [[6, 2, 3, 0, 0]]},
	{"id": "hatchery_outer_exit", "at": HATCHERY_OUTER_EXIT, "reach": 431.0, "radius": 332.0,
		"waves": [[5, 3, 2, 1, 0]]},
	{"id": "hatchery_foyer", "at": HATCHERY_FOYER, "reach": 394.0, "radius": 224.0,
		"waves": [[4, 4, 2, 1, 0]]},
]
const HATCHERY_CAMPAIGN_EGGS = [
	[HATCHERY_INTRO_EGG, 3],
	[HATCHERY_FIRST_EGG, HATCHERY_LARGE_BROOD], [Vector2(2018, -753), 3],
	[HATCHERY_WATCHED_EGG, HATCHERY_LARGE_BROOD], [HATCHERY_GALLERY + Vector2(122, 151), 3],
]
const HATCHERY_WEB_SPIDER = Vector2(1950, -867)
const HATCHERY_WEB_MOUTH = Vector2(1766, -813)
const HATCHERY_CAMPAIGN_PILLARS = [
	HATCHERY_PILLARS[0], HATCHERY_PILLARS[1], HATCHERY_PILLARS[2], HATCHERY_PILLARS[3], HATCHERY_PILLARS[4],
	[Vector2(1884, -980), Vector2(82, 106)], [Vector2(2174, -738), Vector2(82, 100)],
	[HATCHERY_NURSERY + Vector2(20, -185), Vector2(80, 65)],
	[HATCHERY_OUTER_ROOM + Vector2(-128, 94), Vector2(63, 59)],
	[HATCHERY_OUTER_ROOM + Vector2(107, -119), Vector2(64, 58)],
]
const HATCHERY_OUTER_POSTS = [HATCHERY_OUTER_ROOM + Vector2(10, -183), HATCHERY_OUTER_ROOM + Vector2(34, 179)]
const HATCHERY_SHELF_POSTS = [HATCHERY_SHELF + Vector2(140, -183), HATCHERY_SHELF + Vector2(195, 156)]
const HATCHERY_CAMPAIGN_ENCOUNTERS = [
	{"id": "hatchery_entry", "at": HATCHERY_ENTRY, "reach": 335.0, "radius": 214.0, "waves": [[4, 2, 0, 0, 0]]},
	{"id": "hatchery_inner", "at": HATCHERY_FIRST_EGG, "reach": 205.0, "waves": [
		{"groups": [{"kind": "grunt", "points": [HATCHERY_WEB_SPIDER], "skill": "hatchery_web"}]},
	]},
	{"id": "hatchery_deep", "at": HATCHERY_DEEP_ROOM, "reach": 365.0, "radius": 247.0, "waves": [[4, 2, 1, 0, 0]]},
	{"id": "hatchery_nursery", "at": HATCHERY_NURSERY, "reach": 465.0, "waves": [
		{"groups": [
			{"kind": "elite", "points": [HATCHERY_WATCHED_EGG + Vector2(-25, -130)], "skill": "brood_keeper"},
			{"kind": "grunt", "points": [HATCHERY_NURSERY + Vector2(164, -84), HATCHERY_NURSERY + Vector2(207, -35)]},
		]},
	]},
	{"id": "hatchery_gallery", "at": HATCHERY_GALLERY, "reach": 455.0, "radius": 360.0, "waves": [[4, 2, 1, 1, 0]]},
	{"id": "hatchery_inner_exit", "at": HATCHERY_INNER_EXIT, "reach": 405.0, "radius": 270.0, "waves": [[4, 2, 1, 0, 0]]},
	{"id": "hatchery_outer", "at": HATCHERY_OUTER_ROOM, "reach": 390.0, "waves": [
		{"groups": [
			{"kind": "shooter", "points": [HATCHERY_OUTER_POSTS[0]], "skill": "needle_wing", "other_post": HATCHERY_OUTER_POSTS[1]},
			{"kind": "grunt", "points": [HATCHERY_OUTER_ROOM + Vector2(197, 74), HATCHERY_OUTER_ROOM + Vector2(260, 79),
				HATCHERY_OUTER_ROOM + Vector2(201, 143)]},
		]},
	]},
	{"id": "hatchery_outer_guards", "at": HATCHERY_OUTER_GUARDS, "reach": 389.0, "radius": 258.0,
		"waves": [[4, 3, 0, 1, 0]]},
	{"id": "hatchery_shelf", "at": HATCHERY_SHELF, "reach": 455.0, "waves": [
		{"groups": [
			{"kind": "shooter", "points": [HATCHERY_SHELF_POSTS[0]], "skill": "needle_wing", "other_post": HATCHERY_SHELF_POSTS[1]},
			{"kind": "runner", "points": [HATCHERY_SHELF + Vector2(-60, 170), HATCHERY_SHELF + Vector2(5, 220),
				HATCHERY_SHELF + Vector2(60, 183)]},
			{"kind": "grunt", "points": [HATCHERY_SHELF + Vector2(220, 34), HATCHERY_SHELF + Vector2(252, 5)]},
		]},
	]},
	{"id": "hatchery_outer_exit", "at": HATCHERY_OUTER_EXIT, "reach": 425.0, "radius": 326.0, "waves": [[4, 2, 1, 1, 0]]},
	HATCHERY_ENCOUNTERS[-1],
]
const GROVE_STAGE = 2
const GROVE_NAME = "根甲晶窟"
const GROVE_ENEMY_ORDER = {
	"neutral": ["earth"], "water": ["wind"], "wind": ["earth"],
	"fire": ["water", "fire", "wind"], "earth": ["fire", "earth"],
	"holy": ["holy", "earth"], "undead": ["fire", "undead"],
}
const GROVE_COUNTER_RECIPES = {
	"water": "chain_orb", "wind": "cleave_blade", "earth": "shell_lance",
	"fire": "pool_spore", "holy": "hunter_nest", "undead": "prism_halo",
}
const GROVE_KIT_POSITIONS = [Vector2(94, 12), Vector2(174, 23)]
const GROVE_ENTRY = Vector2(850, 320)
const GROVE_FORK = Vector2(1810, 560)
const GROVE_ARMOR = Vector2(3020, -320)
const GROVE_CRYSTALS = Vector2(4870, -1160)
const GROVE_RIDGE = Vector2(6480, -690)
const GROVE_BROOD = Vector2(3150, 1500)
const GROVE_SPORES = Vector2(4970, 2190)
const GROVE_REST = Vector2(6500, 1650)
const GROVE_JOIN = Vector2(7690, 540)
const GROVE_WARD_HALL = Vector2(8860, 505)
const GROVE_GATE = Vector2(9500, 530)
const GROVE_ARENA = Vector2(10560, 530)
const GROVE_WET_ROUTE = [GROVE_FORK, Vector2(2200, 975), Vector2(2650, 1390), GROVE_BROOD,
	Vector2(3770, 1710), Vector2(4420, 2120), GROVE_SPORES, Vector2(5580, 2200), Vector2(6040, 2000),
	GROVE_REST, Vector2(6960, 1280), Vector2(7390, 835), GROVE_JOIN]
const GROVE_ROOMS = [
	[GROVE_ENTRY, Vector2(340, 248)], [GROVE_FORK, Vector2(290, 250)],
	[GROVE_ARMOR, Vector2(433, 340)], [GROVE_CRYSTALS, Vector2(560, 401)],
	[GROVE_RIDGE, Vector2(445, 340)], [GROVE_BROOD, Vector2(450, 340)],
	[GROVE_SPORES, Vector2(568, 418)], [GROVE_REST, Vector2(432, 319)],
	[GROVE_JOIN, Vector2(368, 312)], [GROVE_WARD_HALL, Vector2(492, 396)],
	[GROVE_ARENA, Vector2(586, 510)],
]
const GROVE_PILLARS = [
	[GROVE_ARMOR + Vector2(-72, -173), Vector2(83, 75)],
	[GROVE_CRYSTALS + Vector2(39, 187), Vector2(114, 90)],
	[GROVE_SPORES + Vector2(97, -201), Vector2(126, 85)],
	[GROVE_WARD_HALL + Vector2(-172, 198), Vector2(88, 82)],
	[GROVE_WARD_HALL + Vector2(134, -181), Vector2(93, 104)],
]
const GROVE_ENCOUNTERS = [
	{"id": "grove_entry", "at": GROVE_ENTRY, "reach": 340.0, "radius": 224.0, "waves": [[6, 2, 1, 0, 0]], "element": "wind"},
	{"id": "grove_armor", "at": GROVE_ARMOR, "reach": 415.0, "radius": 288.0,
		"waves": [[4, 2, 1, 1, 0]], "element": "earth"},
	{"id": "grove_crystals", "at": GROVE_CRYSTALS, "reach": 460.0, "radius": 347.0,
		"waves": [[5, 3, 2, 1, 0]], "element": "earth"},
	{"id": "grove_ridge", "at": GROVE_RIDGE, "reach": 415.0, "radius": 300.0, "waves": [[5, 4, 2, 0, 0]], "element": "wind"},
	{"id": "grove_brood", "at": GROVE_BROOD, "reach": 406.0, "radius": 283.0, "waves": [[4, 6, 1, 0, 0]], "element": "water"},
	{"id": "grove_spores", "at": GROVE_SPORES, "reach": 472.0, "radius": 354.0, "waves": [[5, 6, 3, 0, 0]], "element": "undead"},
]
const GROVE_WARD = {"id": "grove_ward", "reach": 415.0, "radius": 130.0,
	"waves": [[0, 0, 0, 1, 0]], "element": "earth"}
const GROVE_ARMOR_BYPASS = [GROVE_ARMOR + Vector2(-294, -64), GROVE_ARMOR + Vector2(-272, -254),
	GROVE_ARMOR + Vector2(-108, -332), GROVE_ARMOR + Vector2(123, -292), GROVE_ARMOR + Vector2(231, -153)]
const GROVE_ARMOR_RIDGE = GROVE_ARMOR + Vector2(-48, -165)
const GROVE_ARMOR_RIDGE_RADII = Vector2(176, 50)
const GROVE_ARMOR_RIDGE_ANGLE = -.32
const GROVE_SHELL_POST = GROVE_ARMOR + Vector2(94, -9)
const GROVE_SHIELD_SOURCE_POST = GROVE_ARMOR + Vector2(248, -109)
const GROVE_SPORE_BANK = 145.0
const GROVE_SHALLOWS = [
	[GROVE_FORK + Vector2(235, 225), Vector2(116, 63), .55],
	[GROVE_BROOD + Vector2(40, 17), Vector2(210, 103), .12],
	[GROVE_SPORES + Vector2(-45, 9), Vector2(297, 114), -.07],
]
const GROVE_CAMPAIGN_PILLARS = [
	GROVE_PILLARS[1], GROVE_PILLARS[2], GROVE_PILLARS[3], GROVE_PILLARS[4],
	[GROVE_FORK + Vector2(70, -167), Vector2(42, 42)],
	[GROVE_ARMOR + Vector2(68, 157), Vector2(87, 63)],
]
const GROVE_CAMPAIGN_ENCOUNTERS = [
	{"id": "grove_entry", "at": GROVE_ENTRY, "reach": 352.0, "waves": [{"groups": [
		{"kind": "grunt", "skill": "grove_ram", "points": [GROVE_ENTRY + Vector2(25, -50)]},
		{"kind": "grunt", "skill": "grove_scout", "points": [GROVE_ENTRY + Vector2(123, 48), GROVE_ENTRY + Vector2(187, -18)]},
	]}]},
	{"id": "grove_armor", "at": GROVE_ARMOR, "reach": 421.0, "waves": [{"groups": [
		{"kind": "guard", "skill": "grove_shell", "points": [GROVE_SHELL_POST]},
		{"kind": "grunt", "skill": "grove_shield_source", "points": [GROVE_SHIELD_SOURCE_POST]},
	]}]},
	GROVE_ENCOUNTERS[2],
	{"id": "grove_ridge", "at": GROVE_RIDGE, "reach": 411.0, "radius": 300.0, "waves": [[3, 4, 0, 0, 0]]},
	{"id": "grove_brood", "at": GROVE_BROOD, "reach": 404.0, "radius": 283.0, "waves": [[3, 5, 0, 0, 0]]},
	{"id": "grove_spores", "at": GROVE_SPORES, "reach": 465.0, "waves": [{"groups": [
		{"kind": "elite", "skill": "grove_spore", "points": [GROVE_SPORES + Vector2(170, 29)]},
		{"kind": "runner", "points": [GROVE_SPORES + Vector2(263, -77), GROVE_SPORES + Vector2(287, 101),
			GROVE_SPORES + Vector2(197, 137)]},
	]}]},
]
const GROVE_CAMPAIGN_WARD = {"id": "grove_ward", "reach": 415.0, "waves": [{"groups": [
	{"kind": "guard", "skill": "grove_gate_guard", "points": [GROVE_WARD_HALL + Vector2(112, 14)]},
]}]}
const TYRANT_STAGE = 3
const TYRANT_NAME = "暴君蜕壳巢"
const TYRANT_ENTRY = Vector2(910, 330)
const TYRANT_FLOOD = Vector2(2580, 980)
const TYRANT_REST = Vector2(4770, -180)
const TYRANT_GUARD_HALL = Vector2(6840, 630)
const TYRANT_GATE = Vector2(7840, 620)
const TYRANT_ARENA = Vector2(8890, 370)
const TYRANT_ROUTE = [Vector2.ZERO, Vector2(345, 100), TYRANT_ENTRY, Vector2(1450, 525),
	Vector2(1980, 880), TYRANT_FLOOD, Vector2(3210, 955), Vector2(3750, 675), Vector2(4100, 265),
	Vector2(4380, -10), TYRANT_REST, Vector2(5240, -150), Vector2(5795, 130), Vector2(6180, 515),
	TYRANT_GUARD_HALL, Vector2(7430, 657), TYRANT_GATE, Vector2(8360, 528), TYRANT_ARENA, Vector2(9340, 410)]
const TYRANT_ROOMS = [
	[TYRANT_ENTRY, Vector2(430, 325)], [TYRANT_FLOOD, Vector2(665, 500)],
	[TYRANT_REST, Vector2(455, 330)], [TYRANT_GUARD_HALL, Vector2(655, 480)], [TYRANT_ARENA, Vector2(690, 560)],
]
const TYRANT_PILLARS = [
	[TYRANT_FLOOD + Vector2(-200, 185), Vector2(105, 83)],
	[TYRANT_FLOOD + Vector2(146, -203), Vector2(122, 105)],
	[TYRANT_GUARD_HALL + Vector2(-207, -188), Vector2(120, 94)],
	[TYRANT_GUARD_HALL + Vector2(134, 214), Vector2(106, 86)],
	[TYRANT_ARENA + Vector2(-250, -177), Vector2(82, 68)],
	[TYRANT_ARENA + Vector2(220, 185), Vector2(93, 79)],
]
const TYRANT_ENCOUNTERS = [
	{"id": "tyrant_entry", "at": TYRANT_ENTRY, "reach": 350.0, "radius": 240.0, "waves": [[5, 4, 0, 0, 0]]},
	{"id": "tyrant_flood", "at": TYRANT_FLOOD, "reach": 485.0, "radius": 370.0, "waves": [[9, 8, 2, 0, 0]]},
	{"id": "tyrant_bank", "at": Vector2(3750, 675), "reach": 340.0, "radius": 212.0, "waves": [[5, 4, 2, 0, 0]]},
	{"id": "tyrant_gate", "at": TYRANT_GUARD_HALL, "reach": 470.0, "radius": 315.0,
		"waves": [[6, 5, 2, 1, 0]], "reward": "cache"},
]
const STAGE_ROUTES = [
	[],
	[Vector2.ZERO, Vector2(260,-70), Vector2(440,-240), Vector2(570,-490), HATCHERY_ENTRY,
		Vector2(1195,-730), HATCHERY_FORK, HATCHERY_INNER_ROOM, Vector2(2520,-1035),
		Vector2(2850,-1080), HATCHERY_DEEP_ROOM, Vector2(3810,-1240), Vector2(4210,-1620),
		HATCHERY_NURSERY, Vector2(5260,-2270), Vector2(5870,-2330), Vector2(6290,-2690), HATCHERY_GALLERY,
		Vector2(7470,-2500), Vector2(8060,-2060), Vector2(8590,-2160), HATCHERY_INNER_EXIT, Vector2(9670,-1470),
		Vector2(10110,-1000), HATCHERY_JOIN, Vector2(11150,-440), HATCHERY_FOYER,
		Vector2(12350,35), HATCHERY_ARENA, Vector2(13430,35)],
	[Vector2.ZERO, Vector2(340, 112), GROVE_ENTRY, Vector2(1330, 510), GROVE_FORK,
		Vector2(2300, 220), Vector2(2670, -100), GROVE_ARMOR, Vector2(3630, -515),
		Vector2(4160, -915), GROVE_CRYSTALS, Vector2(5480, -1080), Vector2(5920, -895), GROVE_RIDGE,
		Vector2(6960, -330), Vector2(7400, 60), GROVE_JOIN, Vector2(8220, 560),
		GROVE_WARD_HALL, GROVE_GATE, Vector2(9900, 540), GROVE_ARENA, Vector2(10900, 510)],
	[Vector2.ZERO, Vector2(270,-25), Vector2(445,-218), Vector2(685,-285),
		Vector2(905,-180), Vector2(1160,-218), Vector2(1395,-20), Vector2(1650,105),
		Vector2(1915,84), Vector2(2230,57), Vector2(2520,35)]
]
const STAGE_RESTS = [Vector2.ZERO,HATCHERY_REST,GROVE_REST,Vector2(905,-180)]
const STAGE_ARENAS = [Vector2.ZERO,HATCHERY_ARENA,GROVE_ARENA,Vector2(2230,57)]
const STAGE_START_RADII = Vector2(300, 235)
# Each loop has two entrances on the original route. Chapter one uses plan coordinates.
const ORE_LIFT := Vector2(1080, 1000)
const ORE_VAULT := Vector2(1350, 1220)
const BROOD_CELLAR := Vector2(5190, -3350)
const BROOD_VAULT := Vector2(6370, -4350)
const CRYSTAL_FAULT := Vector2(4680, -2350)
const CRYSTAL_HEART := Vector2(6020, -3030)
const FLOOD_SLUICE := Vector2(3680, 2240)
const FLOOD_FORGE := Vector2(5230, 2810)
const BRANCH_DIRECTIONS := {
	"deep_ore": "深矿房 · 向东南下行可到封存矿库",
	"hatchery_nursery": "育卵厅 · 北侧岔道通往母卵库",
	"grove_crystals": "晶簇厅 · 沿北侧裂隙可到晶核祭场",
	"tyrant_flood": "淹没的通道 · 下游泄洪闸通往铸巢"
}
const SIDE_ROUTES := [
	[31.0, [DEEP_ORE, Vector2(1005, 884), ORE_LIFT, Vector2(1172, 1130), ORE_VAULT, Vector2(1490, 1070), Vector2(1580, 875), HUSK]],
	[147.0, [HATCHERY_NURSERY, Vector2(4810, -2650), BROOD_CELLAR, Vector2(5660, -3920), BROOD_VAULT, Vector2(6840, -3640), HATCHERY_GALLERY]],
	[154.0, [GROVE_CRYSTALS, Vector2(4550, -1800), CRYSTAL_FAULT, Vector2(5240, -2830), CRYSTAL_HEART, Vector2(6660, -2300), Vector2(6750, -1500), GROVE_RIDGE]],
	[168.0, [TYRANT_FLOOD, Vector2(3070, 1550), FLOOD_SLUICE, Vector2(4380, 2710), FLOOD_FORGE, Vector2(5980, 2350), Vector2(6430, 1540), TYRANT_GUARD_HALL]]
]
const SIDE_ROOMS := [
	[[ORE_LIFT, Vector2(88, 70)], [ORE_VAULT, Vector2(124, 93)]],
	[[BROOD_CELLAR, Vector2(445, 375)], [BROOD_VAULT, Vector2(610, 495)]],
	[[CRYSTAL_FAULT, Vector2(530, 395)], [CRYSTAL_HEART, Vector2(590, 455)]],
	[[FLOOD_SLUICE, Vector2(525, 420)], [FLOOD_FORGE, Vector2(670, 490)]]
]
# Main-route patrol, first branch encounter, then a guarded weapon cache.
const EXTRA_ENCOUNTERS := [
	[
		{"id":"stone_patrol", "title":"运输道伏兵", "at":Vector2(1170, 460), "reach":225, "radius":139, "waves":[[2,2,1,0,0]]},
		{"id":"ore_lift", "title":"废矿升降井", "at":ORE_LIFT, "reach":345, "radius":265, "waves":[[3,4,1,0,0],[2,2,1,1,0]], "coins":5},
		{"id":"ore_vault", "title":"封存矿库", "at":ORE_VAULT, "reach":450, "radius":330, "waves":[[4,2,2,1,0],[2,3,1,0,1]], "coins":9, "weapon":"fault_spines", "rank":2}
	], [
		{"id":"brood_patrol", "title":"合流口猎群", "at":Vector2(11230, -355), "reach":310, "radius":190, "waves":[[2,4,2,1,0]]},
		{"id":"brood_cellar", "title":"孵化侧窖", "at":BROOD_CELLAR, "reach":355, "radius":275, "waves":[[2,4,2,0,0]], "coins":7},
		{"id":"brood_vault", "title":"母卵库", "at":BROOD_VAULT, "reach":460, "radius":352, "waves":[[3,3,2,1,0],[2,5,2,0,1]], "coins":12, "weapon":"shade_nest", "rank":2}
	], [
		{"id":"crystal_patrol", "title":"晶脊巡卫", "at":Vector2(8240, 535), "reach":310, "radius":180, "waves":[[2,3,2,1,0]]},
		{"id":"crystal_fault", "title":"断晶裂隙", "at":CRYSTAL_FAULT, "reach":375, "radius":285, "waves":[[2,4,3,1,0]], "coins":9},
		{"id":"crystal_heart", "title":"晶核祭场", "at":CRYSTAL_HEART, "reach":450, "radius":345, "holdouts":0, "waves":[
			{"groups":[{"kind":"guard","skill":"grove_shell","points":[CRYSTAL_HEART + Vector2(182, 65)]},
				{"kind":"shooter","skill":"grove_shield_source","points":[CRYSTAL_HEART + Vector2(-180, -92)]}]},
			[2,4,3,1,1]], "coins":15, "weapon":"mirror_ray", "rank":3}
	], [
		{"id":"sluice_patrol", "title":"堤道封锁", "at":Vector2(5795, 130), "reach":305, "radius":186, "waves":[[2,3,2,2,0]]},
		{"id":"flood_sluice", "title":"下层泄洪闸", "at":FLOOD_SLUICE, "reach":410, "radius":315, "waves":[[3,5,2,1,0],[2,3,2,1,0]], "coins":11},
		{"id":"flood_forge", "title":"沉没铸巢", "at":FLOOD_FORGE, "reach":480, "radius":365, "waves":[[3,4,3,2,0],[2,4,2,1,1]], "coins":18, "weapon":"magma_lob", "rank":3}
	]
]
const MARKERS = [
	[START, Color("a7decc")], [ENTRANCE, Color("e3dfce")], [FORK, Color("e3dfce")],
	[CHAMBER, Color("e3dfce")], [ELITE_ENTRY, Color("e3dfce")], [ELITE_EXIT, Color("e3dfce")],
	[ORE, Color("eac578")], [MERGE, Color("a7decc")]
]

var stage = 0
var first_layout = false
var hatchery_layout = false
var grove_layout = false
var tyrant_layout = false
var first_rooms: Array = ROOMS
var first_pillars: Array = PILLARS
var hatchery_rooms: Array = HATCHERY_ROOMS
var hatchery_inner_route: Array = STAGE_ROUTES[HATCHERY_STAGE]
var side_rooms: Array = []
var campaign_rooms: Array = []
var corridor_segments: Array[Dictionary] = []
var vein_remaining = PackedInt32Array()
var vein_approaches = PackedVector2Array()
var open_shortcuts = PackedByteArray([0, 0])
var shortcut_revision = 0

func _init(chapter: int = 0, campaign: bool = false):
	stage = chapter
	first_layout = campaign and stage == 0
	if first_layout:
		first_rooms = ROOMS + FIRST_ROOMS
		first_pillars = FIRST_PILLARS + PILLARS.slice(2)
	hatchery_layout = campaign and stage == HATCHERY_STAGE
	if hatchery_layout:
		var room_index = hatchery_inner_route.find(HATCHERY_INNER_ROOM)
		hatchery_inner_route = hatchery_inner_route.slice(0, room_index) + HATCHERY_FIRST_HALL_ROUTE \
			+ hatchery_inner_route.slice(room_index + 1)
		hatchery_rooms = HATCHERY_ROOMS.duplicate()
		hatchery_rooms[hatchery_rooms.find(HATCHERY_INNER_ROOM_SHAPE)] = [HATCHERY_INNER_ROOM + Vector2(27, 12), Vector2(245, 184)]
	grove_layout = campaign and stage == GROVE_STAGE
	tyrant_layout = campaign and stage == TYRANT_STAGE
	if campaign:
		side_rooms = SIDE_ROOMS[stage]
		if first_layout: first_rooms += side_rooms
		else: campaign_rooms = _stage_rooms() + side_rooms
	if stage > GROVE_STAGE and not tyrant_layout: return
	var margin = 15.0 if stage == 0 else 37.0
	var routes = map_routes()
	if grove_layout: routes.append([73.0, GROVE_ARMOR_BYPASS])
	for route in routes:
		var points: Array = route[1]
		var width: float = route[0]
		for i in range(1, points.size()):
			var from: Vector2 = points[i-1]
			var to: Vector2 = points[i]
			corridor_segments.append({"from": from, "to": to, "width": width,
				"bounds": Rect2(from, Vector2.ZERO).expand(to).grow(width + margin)})

func reset_cave(active: bool, world_seed: int = 20261020):
	super.reset_cave(active, world_seed)
	if stage > 0: return
	vein_remaining.clear()
	for vein in VEINS: vein_remaining.append(vein.ore)
	vein_approaches.clear()
	for vein in VEINS:
		var approach = world(vein.approach)
		vein_approaches.append(approach if not wall_blocked(approach, 12.0) else safe_position(approach, 12.0))
	open_shortcuts.fill(0)
	shortcut_revision = 0

func map_bounds() -> Rect2:
	if stage == 0:
		if first_layout: return PLAN_BOUNDS.expand(ORE_VAULT + Vector2(140, 114))
		return PLAN_BOUNDS
	var bounds = Rect2(STAGE_ROUTES[stage][0], Vector2.ZERO)
	for route in map_routes():
		for at in route[1]: bounds = bounds.expand(at)
	var rooms = _stage_rooms()
	if not rooms.is_empty():
		bounds = bounds.expand(-STAGE_START_RADII).expand(STAGE_START_RADII)
		for room in rooms:
			bounds = bounds.expand(room[0] - room[1]).expand(room[0] + room[1])
		return bounds.grow(144.0)
	return bounds.grow(445.0)

func map_position(point: Vector2) -> Vector2:
	return plan(point) if stage == 0 else point

func map_to_world(point: Vector2) -> Vector2:
	return world(point) if stage == 0 else point

func map_routes() -> Array:
	if stage == 0:
		if first_layout: return FIRST_APPROACHES + ROUTES.slice(3) + [FIRST_CONFLUENCE, SIDE_ROUTES[stage]]
		return ROUTES
	var extra: Array = [SIDE_ROUTES[stage]] if not side_rooms.is_empty() else []
	if stage == HATCHERY_STAGE: return [[106.0, hatchery_inner_route], [193.0, HATCHERY_OUTER_ROUTE]] + extra
	if stage == GROVE_STAGE: return [[114.0, STAGE_ROUTES[stage]], [183.0, GROVE_WET_ROUTE]] + extra
	if tyrant_layout: return [[148.0, TYRANT_ROUTE]] + extra
	return [[128.0,STAGE_ROUTES[stage]]]

func _stage_rooms() -> Array:
	if not campaign_rooms.is_empty(): return campaign_rooms
	if stage == HATCHERY_STAGE: return hatchery_rooms
	if stage == GROVE_STAGE: return GROVE_ROOMS
	return TYRANT_ROOMS if tyrant_layout else []

func shop_positions() -> PackedVector2Array:
	if stage == 0:
		return PackedVector2Array([world(FIRST_SHOP if first_layout else MID_SHOP), world(LATE_SHOP)])
	var rest: Vector2 = TYRANT_REST if tyrant_layout else STAGE_RESTS[stage]
	return PackedVector2Array([rest + Vector2(-104, -114)])

func side_bosses() -> Array:
	return [SIDE_BOSSES[-1]] if first_layout else SIDE_BOSSES

func first_refuge(point: Vector2) -> bool:
	return first_layout and point.distance_squared_to(world(FIRST_REST)) < 238.0 * 238.0

func nearby_gold_vein(from: Vector2) -> Vector2:
	if stage != 0: return Vector2.INF
	var closest = Vector2.INF
	var limit = 300.0 * 300.0
	for index in vein_approaches.size():
		if vein_remaining[index] <= 0: continue
		var approach = vein_approaches[index]
		var distance = from.distance_squared_to(approach)
		if distance >= limit or not ray_clear(from, approach): continue
		limit = distance
		closest = world(VEINS[index].at)
	return closest

func swarm_legs() -> Array[Dictionary]:
	var passages: Array[Dictionary] = []
	if stage == 0:
		var routes = map_routes()
		for route_index in routes.size():
			if route_index == DRAIN_ROUTE: continue
			var route: Array = routes[route_index]
			var points: Array = route[1]
			var width: float = float(route[0]) * SCALE
			for i in range(1, points.size()):
				var door = route_index - 6 if route_index in [6, 7] else -1
				_append_swarm_leg(passages, world(points[i - 1]), world(points[i]), width, door)
		var arena = world(ARENA)
		_append_swarm_leg(passages, arena + Vector2(-28,-275), arena + Vector2(-30,-60), 88.0)
		_append_swarm_leg(passages, arena + Vector2(90,268), arena + Vector2(54,65), 88.0)
	else:
		var rooms = _stage_rooms()
		for route in map_routes():
			var points: Array = route[1]
			var width: float = route[0] if not rooms.is_empty() else 98.0
			for i in range(1, points.size()):
				_append_swarm_leg(passages, points[i - 1], points[i], width)
		if not rooms.is_empty():
			for room in rooms:
				if room[0] in [HATCHERY_FORK, HATCHERY_REST, HATCHERY_SHELTER, GROVE_FORK, GROVE_REST, TYRANT_REST]: continue
				for heading in [Vector2(-.95, -.2), Vector2(.28, -.91), Vector2(.56, .72)]:
					var offset: Vector2 = room[1] * heading
					_append_swarm_leg(passages, room[0] + offset * .85, room[0] + offset * .36, 115.0)
		else:
			for room in [STAGE_RESTS[stage], STAGE_ARENAS[stage]]:
				for offset in SWARM_CHAMBER_MOUTHS[stage - 1]:
					_append_swarm_leg(passages, room + Vector2(offset), room + Vector2(offset) * .25, 88.0)
	return passages

func _append_swarm_leg(passages: Array[Dictionary], from: Vector2, to: Vector2, width: float, shortcut: int = -1):
	passages.append({"id": passages.size(), "center": from.lerp(to, .5), "axis": from.direction_to(to),
		"half_length": from.distance_to(to) * .5, "width": width, "shortcut": shortcut})

func map_markers() -> Array:
	var markers: Array = []
	for room in side_rooms: markers.append([room[0], Color("eac578")])
	if stage == 0: return MARKERS + markers
	if stage == HATCHERY_STAGE:
		return [[Vector2.ZERO, Color("a7decc")], [HATCHERY_FORK, Color("e3dfce")],
			[HATCHERY_REPAIR, Color("9cf6c6")], [HATCHERY_SHELTER, Color("9cf6c6")]] + markers
	if stage == GROVE_STAGE:
		return [[Vector2.ZERO, Color("a7decc")], [GROVE_FORK, Color("e3dfce")], [GROVE_REST, Color("9cf6c6")]] + markers
	if tyrant_layout:
		return [[Vector2.ZERO, Color("a7decc")], [TYRANT_REST, Color("9cf6c6")]] + markers
	return [
		[Vector2.ZERO, Color("a7decc")],
		[STAGE_RESTS[stage], Color("e3dfce")]
	]

func wide_swarm_room(point: Vector2) -> bool:
	var rooms = _stage_rooms()
	if not rooms.is_empty():
		for room in rooms:
			var radii: Vector2 = room[1]
			if radii.y >= 325.0 and ((point - Vector2(room[0])) / radii).length_squared() < 1.0: return true
		return false
	if stage > 0: return true
	for room in side_rooms:
		if ((plan(point) - Vector2(room[0])) / Vector2(room[1])).length_squared() < 1.0: return true
	for room in SWARM_HALLS:
		if point.distance_squared_to(world(room)) < 570.0 * 570.0: return true
	return false

func hatchery_refuge(point: Vector2) -> bool:
	return point.distance_squared_to(HATCHERY_REST) < 315.0 * 315.0 \
		or point.distance_squared_to(HATCHERY_SHELTER) < 300.0 * 300.0 \
		or point.distance_squared_to(HATCHERY_JOIN) < 260.0 * 260.0 \
		or (hatchery_layout and (point.distance_squared_to(HATCHERY_INTRO_EGG) < 290.0 * 290.0 \
			or point.distance_squared_to(HATCHERY_FORK) < 218.0 * 218.0))

func grove_refuge(point: Vector2) -> bool:
	return point.distance_squared_to(GROVE_REST) < 300.0 * 300.0 or point.distance_squared_to(GROVE_JOIN) < 245.0 * 245.0 \
		or (grove_layout and point.x <= GROVE_ENTRY.x + 57.0)

func tyrant_refuge(point: Vector2) -> bool:
	return point.distance_squared_to(TYRANT_REST) < 290.0 * 290.0

func drain_latch() -> Vector2:
	return world(DRAIN_LIP.lerp(DRAIN_OUT, .49))

static func world(point: Vector2) -> Vector2:
	return (point - START) * SCALE

static func plan(point: Vector2) -> Vector2:
	return point / SCALE + START

func cell_point(cell: Vector2i) -> Vector2:
	return plan((Vector2(cell) + Vector2.ONE * .5) * CELL)

func _shortcut_rock(point: Vector2, margin: float = 0.0) -> bool:
	for pair in SHORTCUTS:
		var from: Vector2 = pair[0]
		var axis: Vector2 = pair[1] - from
		var offset = point - from
		var direction = axis.normalized()
		var along = offset.dot(direction)
		var length = axis.length()
		if along >= WALL_START * length - margin and along <= WALL_END * length + margin and absf(offset.cross(direction)) <= 29.0 + margin: return true
	return false

func _wall_offset(point: Vector2) -> float:
	# Broad scallops remain visible at game scale and use the same rock mask for collision and art.
	var phase := float(seed_value % 359) * PI / 180.0
	var at := point * (1.0 if stage == 0 else 0.4)
	var shape := sin(at.x * 0.027 + phase) * cos(at.y * 0.019 - phase) * 0.65 + sin(at.y * 0.046 + at.x * 0.011) * 0.35
	return shape * (12.0 if stage == 0 else 30.0)

func original_solid(cell: Vector2i) -> bool:
	if stage > 0: return _stage_solid(cell)
	var point = cell_point(cell)
	if _shortcut_rock(point): return true
	for pillar in first_pillars:
		if ((point - Vector2(pillar[0])) / Vector2(pillar[1])).length_squared() < 1.0: return true
	var rough := _wall_offset(point) + float(noise_id(cell, 193) % 5) - 2.0
	for room in first_rooms:
		var center: Vector2 = room[0]
		var radii: Vector2 = room[1]
		if ((point - center) / (radii + Vector2.ONE * rough)).length_squared() < 1.0: return false
	return not _in_corridor(point, rough)

func _in_corridor(point: Vector2, rough: float) -> bool:
	for segment in corridor_segments:
		if Rect2(segment.bounds).has_point(point) and segment_distance(point, segment.from, segment.to) < float(segment.width) + rough: return true
	return false

func _stage_solid(cell: Vector2i) -> bool:
	var point = (Vector2(cell) + Vector2.ONE * .5) * CELL
	var rough := _wall_offset(point) + float(noise_id(cell, 193) % 9) - 4.0
	if (point / STAGE_START_RADII).length_squared() < 1.0: return false
	if grove_layout and point.distance_squared_to(GROVE_ARMOR_RIDGE) < GROVE_ARMOR_RIDGE_RADII.x ** 2:
		var local = (point - GROVE_ARMOR_RIDGE).rotated(-GROVE_ARMOR_RIDGE_ANGLE)
		if (local / GROVE_ARMOR_RIDGE_RADII).length_squared() < 1.0: return true
	var rooms = _stage_rooms()
	if not rooms.is_empty():
		var pillars = TYRANT_PILLARS if tyrant_layout else GROVE_PILLARS
		if stage == HATCHERY_STAGE: pillars = HATCHERY_CAMPAIGN_PILLARS if hatchery_layout else HATCHERY_PILLARS
		elif grove_layout: pillars = GROVE_CAMPAIGN_PILLARS
		for pillar in pillars:
			if ((point - Vector2(pillar[0])) / Vector2(pillar[1])).length_squared() < 1.0: return true
		for room in rooms:
			if ((point - Vector2(room[0])) / (Vector2(room[1]) + Vector2.ONE * rough)).length_squared() < 1.0: return false
		return not _in_corridor(point, rough)
	if ((point - STAGE_RESTS[stage]) / Vector2(330,262)).length_squared() < 1.0: return false
	if ((point - STAGE_ARENAS[stage]) / Vector2(417,340)).length_squared() < 1.0: return false
	var points: Array = STAGE_ROUTES[stage]
	for i in range(1, points.size()):
		if segment_distance(point, points[i-1], points[i]) < 106.0 + rough: return false
	return true

func nearby(_area: Rect2) -> Array:
	return []

func original_ore(cell: Vector2i) -> int:
	if stage > 0:
		var rest: Vector2 = TYRANT_REST if tyrant_layout else STAGE_RESTS[stage]
		var point = (Vector2(cell) + Vector2.ONE * .5) * CELL - rest
		if absf(point.x) < 135.0 and absf(absf(point.y) - 257.0) < 48.0: return 2
		return 0
	return 2 if vein_at(cell_point(cell)) >= 0 else 0

func vein_at(point: Vector2) -> int:
	for index in VEINS.size():
		var vein: Dictionary = VEINS[index]
		if point.distance_squared_to(vein.at) < float(vein.range) * float(vein.range): return index
	return -1

func mining_yield(cell: Vector2i, requested: int) -> int:
	if stage > 0: return requested
	var index = vein_at(cell_point(cell))
	if index < 0: return 0
	var earned = mini(requested, vein_remaining[index])
	vein_remaining[index] -= earned
	return earned

func can_excavate(cell: Vector2i) -> bool:
	return (stage == 0 and _shortcut_rock(cell_point(cell), 6.0)) or original_ore(cell) > 0

func durability(cell: Vector2i) -> int:
	return 2 if stage == 0 and _shortcut_rock(cell_point(cell), 6.0) else super.durability(cell)

func refresh_shortcuts(radius: float):
	if stage > 0 or revision == shortcut_revision: return
	shortcut_revision = revision
	for index in SHORTCUTS.size():
		if open_shortcuts[index]: continue
		var pair = SHORTCUTS[index]
		if clear_segment(world(pair[0]), world(pair[1]), radius): open_shortcuts[index] = 1

func shortcut_open(index: int = 0) -> bool:
	var pair = SHORTCUTS[index]
	return clear_segment(world(pair[0]), world(pair[1]), 21.0)

func move_player(from: Vector2, to: Vector2, radius: float) -> Vector2:
	if drain_blocks(from, to, radius): to.y = drain_latch().y - radius - .01
	var finish = move(from, to, radius)
	if drain_blocks(from, finish, radius):
		finish.y = drain_latch().y - radius - .01
		if clear_segment(from, finish, radius): return finish
	elif not wall_blocked(finish, radius):
		return finish
	# A contour slide or the drain restriction can leave the circle on a
	# second wall. Keep the reachable part of the step on the safe side.
	if wall_blocked(from, radius):
		var recovered = movement_recovery(from, radius, true)
		if not wall_blocked(recovered, radius) and not drain_blocks(from, recovered, radius):
			return recovered
		return from
	var clear = from
	for _attempt in 7:
		var candidate = clear.lerp(finish, .5)
		if clear_segment(from, candidate, radius): clear = candidate
		else: finish = candidate
	return clear

func drain_blocks(from: Vector2, to: Vector2, radius: float) -> bool:
	if stage != 0 or to.y <= from.y: return false
	var latch = drain_latch()
	var plane = latch.y - radius
	if from.y > plane or to.y <= plane: return false
	var crossing = from.lerp(to, (plane - from.y) / (to.y - from.y))
	return absf(crossing.x - latch.x) < 124.0
