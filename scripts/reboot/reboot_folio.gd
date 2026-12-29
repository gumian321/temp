extends RefCounted
## 铜窟自然史图集。保留每张原始透明 PNG，按单独量取的轮廓定位，避免等分切掉长角和翅尖。
const PIGMENT = preload("res://shaders/reboot_etching.gdshader")
const PAGE = preload("res://shaders/reboot_charcoal.gdshader")
enum Ink { FAUNA, SKILL, RELIC, PORTRAIT, DECOR, HAZARD, GROUND }
static var brushes := {}

static func ink(layer: Ink) -> ShaderMaterial:
	if not brushes.has(layer):
		var mat := ShaderMaterial.new()
		mat.shader = PIGMENT
		# 每类取不同黑场和纸白，让单色敌群、图标与洞边的景物保持明度层次。
		var spec: Vector3 = [
			Vector3(0.446, 0.91, 0.60), Vector3(0.442, 0.99, 0.48),
			Vector3(0.455, 0.97, 0.55), Vector3(0.506, 0.98, 0.46),
			Vector3(0.408, 0.76, 0.52), Vector3(0.268, 1.21, 0.40),
			Vector3(0.450, 0.96, 0.26),
		][layer]
		mat.set_shader_parameter("midpoint", spec.x)
		mat.set_shader_parameter("paper", spec.y)
		mat.set_shader_parameter("line_weight", spec.z)
		# 地表压低白线和彩墨；已出土的洞室保留更多明暗，宝箱、敌人和预警不褪色。
		if layer == Ink.GROUND or layer == Ink.DECOR:
			mat.set_shader_parameter("ground_wash", 1.0 if layer == Ink.GROUND else 0.40)
		brushes[layer] = mat
	return brushes[layer]

static func mount_print(host: Node):
	if DisplayServer.get_name() == "headless":
		return
	var top := CanvasLayer.new()
	top.name = "Charcoal"
	top.layer = 90
	host.add_child(top)
	var sheet_view := ColorRect.new()
	sheet_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = PAGE
	sheet_view.material = mat
	top.add_child(sheet_view)

const FAUNA = preload("res://assets/reboot/folio/ink_depths.png")
const RELICS = preload("res://assets/reboot/folio/ink_relics.png")
const DIGEST = preload("res://assets/reboot/folio/ink_digest.png")
const ARSENAL = preload("res://assets/reboot/folio/ink_arsenal.png")
const ARMORY = preload("res://assets/reboot/folio/ink_armory.png")
const ELEMENTS = preload("res://assets/reboot/folio/ink_elements.png")
const FACES = preload("res://assets/reboot/folio/faces.png")
const TRACES = preload("res://assets/reboot/folio/ink_traces.png")
const FLIGHT = preload("res://assets/reboot/folio/ink_flight.png")
const TRIM = preload("res://assets/reboot/folio/trim.png")
const PLATES = preload("res://assets/reboot/folio/plates.png")
const UNDERLAY = preload("res://assets/reboot/folio/ink_underlay.png")
const BROOD = preload("res://assets/reboot/enemies/ink_brood.png")
const HUNTERS = preload("res://assets/reboot/enemies/ink_hunters.png")
const CARAPACE = preload("res://assets/reboot/enemies/ink_elements.png")
const SPECIMEN = preload("res://assets/reboot/folio/ink_specimen.png")
const GUARDIANS = preload("res://assets/four_pillars/guardians.png")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const REGIONS := {
	# folio/ink_depths.png
	"ironjaw": Rect2(8, 87, 319, 184),
	"pincer": Rect2(358, 90, 285, 187),
	"eyelid": Rect2(677, 101, 300, 158),
	"iris": Rect2(1083, 66, 76, 230),
	"gill": Rect2(9, 380, 296, 179),
	"coxa": Rect2(328, 388, 286, 148),
	"tibia": Rect2(638, 409, 295, 128),
	"tendril": Rect2(950, 417, 294, 115),
	"blade": Rect2(83, 648, 201, 255),
	"crozier": Rect2(404, 639, 127, 265),
	"leaf": Rect2(683, 630, 195, 273),
	"rootstock": Rect2(952, 718, 293, 127),
	"seedpod": Rect2(71, 948, 189, 262),
	"leaflet": Rect2(369, 952, 199, 254),
	"slate": Rect2(640, 987, 277, 182),
	"salt": Rect2(981, 942, 233, 269),
	# folio/ink_relics.png
	"head": Rect2(9, 66, 303, 194),
	"saddle": Rect2(332, 63, 282, 210),
	"tail": Rect2(638, 92, 283, 153),
	"mandible": Rect2(945, 84, 288, 183),
	"scythe": Rect2(11, 371, 302, 220),
	"shear": Rect2(321, 391, 299, 140),
	"wing": Rect2(627, 344, 306, 250),
	"needle": Rect2(942, 436, 298, 63),
	"coin": Rect2(28, 649, 264, 269),
	"tonic": Rect2(352, 628, 249, 297),
	"crystal": Rect2(682, 644, 211, 282),
	"crystal_5": Rect2(969, 639, 244, 279),
	"crystal_20": Rect2(31, 950, 250, 292),
	"coffer": Rect2(319, 988, 297, 241),
	"bell": Rect2(646, 958, 261, 279),
	"shop": Rect2(942, 955, 303, 290),
	# folio/ink_digest.png
	"flesh": Rect2(29, 44, 275, 265),
	"frenzy": Rect2(325, 37, 286, 274),
	"volley": Rect2(633, 29, 302, 288),
	"chitin": Rect2(951, 27, 289, 290),
	"apex": Rect2(8, 352, 301, 260),
	"boss_chunk": Rect2(319, 350, 299, 259),
	"acid_cyst": Rect2(637, 334, 291, 283),
	"chitin_mine": Rect2(945, 335, 303, 279),
	"larva": Rect2(11, 687, 300, 192),
	"cocoon": Rect2(345, 652, 242, 270),
	"spit": Rect2(622, 704, 303, 152),
	"over_spit": Rect2(936, 672, 313, 208),
	"bite": Rect2(9, 972, 289, 247),
	"crown": Rect2(321, 942, 291, 280),
	"armor": Rect2(630, 989, 293, 221),
	"dart": Rect2(938, 1040, 310, 93),
	# folio/ink_arsenal.png
	"spine_lance": Rect2(29, 19, 272, 290),
	"blood_corridor": Rect2(337, 10, 282, 303),
	"arc_chain": Rect2(636, 98, 295, 191),
	"overload_grid": Rect2(951, 16, 284, 292),
	"acid_trail": Rect2(39, 340, 218, 281),
	"emerald_plague": Rect2(308, 323, 304, 298),
	"hunter_wasp": Rect2(631, 327, 298, 288),
	"royal_swarm": Rect2(936, 317, 315, 302),
	"saw_wheel": Rect2(15, 646, 280, 279),
	"thousand_saws": Rect2(316, 630, 306, 299),
	"arc_orb": Rect2(670, 628, 194, 308),
	"tempest_halo": Rect2(930, 628, 314, 299),
	"spore_pod": Rect2(19, 958, 268, 279),
	"bloom_cataclysm": Rect2(306, 938, 320, 300),
	"specimen_pin": Rect2(673, 949, 198, 287),
	"hundred_pin_funeral": Rect2(926, 938, 314, 299),
	# folio/ink_armory.png
	"pincer_cleave": Rect2(25, 41, 260, 271),
	"abyss_jaws": Rect2(316, 21, 305, 286),
	"prism_beam": Rect2(642, 61, 275, 250),
	"prism_judgement": Rect2(943, 14, 292, 296),
	"venom_needles": Rect2(25, 321, 262, 299),
	"contagion_storm": Rect2(313, 324, 312, 301),
	"bone_sentry": Rect2(685, 323, 225, 303),
	"ossuary_choir": Rect2(945, 321, 301, 303),
	"keen_eye": Rect2(9, 656, 297, 254),
	"hyper_nerve": Rect2(319, 636, 304, 298),
	"acid_gland": Rect2(646, 631, 271, 299),
	"brass_pin": Rect2(974, 648, 246, 276),
	"chitin_plate": Rect2(10, 980, 297, 232),
	"swift_legs": Rect2(319, 945, 302, 308),
	"magnet_feelers": Rect2(655, 952, 247, 287),
	"molt_heart": Rect2(957, 940, 276, 312),
	# folio/ink_elements.png
	"magma_spray": Rect2(4, 52, 303, 251),
	"inferno_breath": Rect2(307, 6, 331, 305),
	"fireball": Rect2(651, 7, 295, 300),
	"solar_fission": Rect2(958, 13, 288, 290),
	"fire_pillar": Rect2(17, 312, 284, 311),
	"caldera": Rect2(314, 316, 310, 304),
	"water_jet": Rect2(624, 366, 315, 224),
	"tidal_lance": Rect2(939, 342, 314, 278),
	"whirlpool": Rect2(3, 643, 305, 280),
	"maelstrom": Rect2(314, 629, 306, 303),
	"bubble_prison": Rect2(670, 630, 215, 305),
	"pearl_tide": Rect2(950, 642, 302, 278),
	"meteor": Rect2(2, 1002, 305, 177),
	"breaker": Rect2(313, 1005, 301, 180),
	"gate": Rect2(627, 939, 304, 302),
	"vault": Rect2(941, 977, 312, 247),
	# folio/faces.png
	"protagonist": Rect2(17, 7, 559, 619),
	"sui": Rect2(635, 26, 616, 600),
	"ling": Rect2(15, 630, 543, 621),
	"officer": Rect2(621, 637, 625, 614),
	# folio/ink_traces.png
	"web": Rect2(337, 45, 280, 263),
	"sweep": Rect2(636, 75, 295, 216),
	"chips": Rect2(958, 53, 266, 254),
	"acid": Rect2(24, 372, 272, 218),
	"wet": Rect2(317, 380, 300, 183),
	"slash": Rect2(636, 328, 290, 290),
	"spatter": Rect2(940, 337, 289, 271),
	"broken": Rect2(24, 648, 276, 255),
	"wings": Rect2(318, 690, 309, 151),
	"dust": Rect2(627, 697, 300, 143),
	"sparks": Rect2(968, 642, 248, 250),
	"echo": Rect2(41, 935, 222, 283),
	"flash": Rect2(289, 985, 324, 176),
	"surf": Rect2(632, 936, 279, 277),
	"splash": Rect2(940, 937, 281, 274),
	# folio/ink_flight.png
	"spear": Rect2(7, 133, 302, 92),
	"spear_e": Rect2(319, 121, 301, 104),
	"venom": Rect2(635, 133, 291, 79),
	"quill": Rect2(933, 101, 312, 131),
	"wasp_body": Rect2(12, 389, 296, 174),
	"wasp_wing": Rect2(332, 425, 276, 92),
	"queen_body": Rect2(630, 387, 303, 175),
	"queen_wing": Rect2(947, 409, 299, 111),
	"jet": Rect2(5, 713, 300, 130),
	"surge": Rect2(314, 682, 312, 180),
	"plume": Rect2(632, 687, 304, 176),
	"tongues": Rect2(941, 693, 309, 173),
	"prison": Rect2(8, 953, 295, 271),
	"jelly": Rect2(315, 959, 304, 265),
	"ember": Rect2(631, 950, 283, 280),
	"burst": Rect2(943, 958, 299, 259),
	# folio/trim.png
	"hip": Rect2(19, 128, 276, 85),
	"foot": Rect2(331, 144, 279, 65),
	"joint": Rect2(645, 126, 278, 86),
	"hook": Rect2(958, 144, 278, 67),
	"splinter": Rect2(38, 432, 241, 101),
	"droplet": Rect2(352, 436, 230, 67),
	"stroke": Rect2(645, 433, 273, 79),
	"coal": Rect2(1008, 415, 175, 117),
	"fossil": Rect2(13, 673, 288, 224),
	"fern": Rect2(334, 653, 271, 246),
	"fungus": Rect2(642, 664, 274, 246),
	"sprout": Rect2(960, 663, 272, 235),
	"crate": Rect2(28, 966, 252, 263),
	"wheel": Rect2(332, 976, 278, 247),
	"tags": Rect2(671, 956, 212, 271),
	"pick": Rect2(955, 967, 249, 259),
	# folio/plates.png
	"panel": Rect2(27, 135, 1199, 204),
	"rail": Rect2(25, 417, 1203, 210),
	"alert": Rect2(27, 693, 1200, 202),
	"label": Rect2(27, 958, 1199, 206),
	# folio/ink_underlay.png
	"ammonite": Rect2(29, 51, 279, 260),
	"shale": Rect2(330, 166, 285, 126),
	"frond": Rect2(657, 28, 283, 296),
	"moss": Rect2(982, 173, 233, 117),
	"bark": Rect2(33, 355, 254, 237),
	"bracket": Rect2(321, 384, 298, 181),
	"stalk": Rect2(746, 358, 64, 244),
	"cap": Rect2(987, 404, 227, 142),
	"timber": Rect2(19, 667, 279, 238),
	"rim": Rect2(327, 635, 290, 289),
	"plank": Rect2(635, 724, 305, 169),
	"tag": Rect2(1019, 651, 160, 261),
	"axe": Rect2(19, 950, 278, 292),
	"awl": Rect2(442, 955, 57, 283),
	"thread": Rect2(733, 966, 83, 254),
	"gravel": Rect2(966, 1030, 246, 132),
	# enemies/ink_brood.png
	"shard_larva": Rect2(44, 124, 539, 241),
	"nail_crawler": Rect2(650, 100, 563, 292),
	"vial_hopper": Rect2(43, 497, 550, 244),
	"furnace_mite": Rect2(651, 462, 558, 304),
	"ram_colossus": Rect2(41, 852, 560, 312),
	"belljar_matron": Rect2(653, 837, 537, 339),
	# enemies/ink_hunters.png
	"pin_mantis": Rect2(21, 156, 587, 183),
	"lance_tip": Rect2(662, 173, 578, 143),
	"shears_stalker": Rect2(21, 501, 582, 162),
	"shears_tip": Rect2(663, 515, 574, 137),
	"lantern_moth": Rect2(22, 795, 583, 341),
	"moth_wing": Rect2(687, 781, 531, 380),
	# enemies/ink_elements.png
	"ember_shell": Rect2(77, 91, 486, 308),
	"cold_shell": Rect2(678, 92, 485, 307),
	"dew_slime": Rect2(52, 488, 521, 271),
	"spore_colony": Rect2(662, 470, 525, 301),
	"reliquary_warden": Rect2(42, 843, 540, 290),
	"oracle_key": Rect2(644, 897, 564, 231),
	# folio/ink_specimen.png
	"diadem": Rect2(27, 80, 276, 214),
	"neckplate": Rect2(347, 61, 262, 252),
	"backplate": Rect2(659, 69, 241, 239),
	"shieldplate": Rect2(977, 63, 247, 250),
	"shortplate": Rect2(82, 370, 154, 238),
	"tailplate": Rect2(325, 391, 271, 198),
	"tailhook": Rect2(640, 412, 288, 154),
	"membrane": Rect2(973, 388, 253, 199),
	"tusk": Rect2(21, 685, 273, 215),
	"femur": Rect2(329, 708, 282, 117),
	"shin": Rect2(639, 734, 284, 89),
	"claw": Rect2(968, 722, 250, 130),
	"antenna": Rect2(16, 1044, 289, 83),
	"whip": Rect2(323, 1067, 290, 35),
	"pinhead": Rect2(635, 1025, 295, 128),
	"copperstone": Rect2(966, 1012, 264, 149),
}
const GROUPS := {
	FAUNA: "ironjaw pincer eyelid iris gill coxa tibia tendril blade crozier leaf rootstock seedpod leaflet slate salt",
	RELICS: "head saddle tail mandible scythe shear wing needle coin tonic crystal crystal_5 crystal_20 coffer bell shop",
	DIGEST: "flesh frenzy volley chitin apex boss_chunk acid_cyst chitin_mine larva cocoon spit over_spit bite crown armor dart",
	ARSENAL: "spine_lance blood_corridor arc_chain overload_grid acid_trail emerald_plague hunter_wasp royal_swarm saw_wheel thousand_saws arc_orb tempest_halo spore_pod bloom_cataclysm specimen_pin hundred_pin_funeral",
	ARMORY: "pincer_cleave abyss_jaws prism_beam prism_judgement venom_needles contagion_storm bone_sentry ossuary_choir keen_eye hyper_nerve acid_gland brass_pin chitin_plate swift_legs magnet_feelers molt_heart",
	ELEMENTS: "magma_spray inferno_breath fireball solar_fission fire_pillar caldera water_jet tidal_lance whirlpool maelstrom bubble_prison pearl_tide meteor breaker gate vault",
	FACES: "protagonist sui ling officer",
	TRACES: "web sweep chips acid wet slash spatter broken wings dust sparks echo flash surf splash",
	FLIGHT: "spear spear_e venom quill wasp_body wasp_wing queen_body queen_wing jet surge plume tongues prison jelly ember burst",
	TRIM: "hip foot joint hook splinter droplet stroke coal fossil fern fungus sprout crate wheel tags pick",
	PLATES: "panel rail alert label",
	UNDERLAY: "ammonite shale frond moss bark bracket stalk cap timber rim plank tag axe awl thread gravel",
	BROOD: "shard_larva nail_crawler vial_hopper furnace_mite ram_colossus belljar_matron",
	HUNTERS: "pin_mantis lance_tip shears_stalker shears_tip lantern_moth moth_wing",
	CARAPACE: "ember_shell cold_shell dew_slime spore_colony reliquary_warden oracle_key",
	SPECIMEN: "diadem neckplate backplate shieldplate shortplate tailplate tailhook membrane tusk femur shin claw antenna whip pinhead copperstone",
}
static var _tiles: Dictionary[String, AtlasTexture] = {}
static var _guardian_tiles: Dictionary[String, AtlasTexture] = {}

const GUARDIAN_QUADRANTS := {
	"qinglong": Vector2i(0, 0),
	"zhuque": Vector2i(1, 0),
	"baihu": Vector2i(0, 1),
	"xuanwu": Vector2i(1, 1),
}

const COMPENDIUM_ENEMIES := [
	{"id": "shard_larva", "name": "碎瓷残蛹", "tag": "群虫 · 丰肉", "icon": "shard_larva", "reward": 8,
		"desc": "废槽中成群滚向虫头的幼体。朝虫群纵深发射金枪，一次能贯穿多只。", "clue": "在淘汰铜窟外围矿道击败碎瓷残蛹。"},
	{"id": "nail_crawler", "name": "钉背铜卒", "tag": "群虫 · 硬甲", "icon": "nail_crawler", "reward": 8,
		"desc": "正面覆有厚铜甲壳。绕到侧后方攻击，或用断空钳击破前甲。", "clue": "在铜窟矿道击破钉背铜卒的正面铜甲。"},
	{"id": "vial_hopper", "name": "漏瓶酸蚤", "tag": "群虫 · 丰肉", "icon": "vial_hopper", "reward": 8,
		"desc": "腾空跳跃追击，趁落地后集中攻击。阵亡时溢出的酸液会腐蚀周围敌群。", "clue": "趁漏瓶酸蚤落地间隙将其击败。"},
	{"id": "ember_shell", "name": "火甲虫", "tag": "群虫 · 硬甲", "icon": "ember_shell", "reward": 8,
		"desc": "背负灼热火甲，正面减伤显著。潮汐水系攻击可迅速浇灭其护甲抗性。", "clue": "在试剂矿道击败披覆火甲的甲虫。"},
	{"id": "dew_slime", "name": "凝露黏虫", "tag": "群虫 · 丰肉", "icon": "dew_slime", "reward": 8,
		"desc": "浑身浸满导电黏液，爬行缓慢。电弧系命中可引发大范围感电。", "clue": "在潮湿洞厅击败凝露黏虫。"},
	{"id": "spore_colony", "name": "菌群虫", "tag": "群虫 · 翅囊", "icon": "spore_colony", "reward": 8,
		"desc": "混入虫潮压缩走位空间，受熔火点燃易爆。", "clue": "在菌脉回廊削弱并击败菌群虫。"},
	{"id": "furnace_mite", "name": "焦炉爆囊", "tag": "猎手 · 疾镰", "icon": "furnace_mite", "reward": 8,
		"desc": "逼近虫头或濒死时点亮焦炉引信自爆。拉开距离，用远程招式提前引爆。", "clue": "化解焦炉爆囊的自爆冲锋。"},
	{"id": "pin_mantis", "name": "钉板螳螂", "tag": "猎手 · 疾镰", "icon": "pin_mantis", "reward": 8,
		"desc": "掷出黄铜标本钉牵制百足走位。冲刺可挣断锁钉。", "clue": "在中段虫潮中击败投掷锁钉的钉板螳螂。"},
	{"id": "lantern_moth", "name": "提灯检视蛾", "tag": "猎手 · 翅囊", "icon": "lantern_moth", "reward": 8,
		"desc": "扇形探照光束锁定虫头召集增援。击落它可引爆灯芯震晕周围敌群。", "clue": "击落巡检阵中的提灯检视蛾。"},
	{"id": "shears_stalker", "name": "剪尾猎螯", "tag": "猎手 · 疾镰", "icon": "shears_stalker", "reward": 8,
		"desc": "高速绕后专袭百足尾节。蜕壳冲刺留下的诱饵残壳可令其反噬眩晕。", "clue": "反制绕后突袭的剪尾猎螯并将其击败。"},
	{"id": "ram_colossus", "name": "撞壁铁砧兽", "tag": "精英 · 霸主", "icon": "ram_colossus", "reward": 12,
		"desc": "蓄力直线猛冲的重装标本。可诱导它撞开古裂密室硬岩门，撞壁后甲芯暴露。", "clue": "在 55 秒后的矿道遭遇战中击败撞壁铁砧兽。"},
	{"id": "reliquary_warden", "name": "圣匣供盾官", "tag": "精英 · 霸主", "icon": "reliquary_warden", "reward": 12,
		"desc": "向周围三名精锐投射减伤护盾连线。优先斩首供盾官即可瞬间瓦解敌阵护盾。", "clue": "斩断护盾连线并击败圣匣供盾官。"},
	{"id": "belljar_matron", "name": "钟罩育卵体", "tag": "精英 · 霸主", "icon": "belljar_matron", "reward": 12,
		"desc": "持续孵化幼虫并抢走地面晶石，击破玻璃钟罩后将吐出丰厚战利品与标本箱。", "clue": "击碎钟罩育卵体夺回被夺走的晶石。"},
	{"id": "qinglong", "name": "雷脊龙螈 · 01号", "tag": "雷击标本", "icon": "qinglong", "reward": 12,
		"desc": "高压导电巨螈。释放十字交错雷击封锁直线，沿斜向即可脱出雷区。", "clue": "铜窟生存第 3、15 分钟迎战雷脊龙螈。"},
	{"id": "zhuque", "name": "炽羽蛾皇 · 02号", "tag": "磷火标本", "icon": "zhuque", "reward": 12,
		"desc": "焦炉磷火母体。沿猎物前进轨迹连落火羽，看到预警立即折向。", "clue": "铜窟生存第 6、18 分钟迎战炽羽蛾皇。"},
	{"id": "baihu", "name": "断钢猎虎甲 · 03号", "tag": "突袭标本", "icon": "baihu", "reward": 12,
		"desc": "重刃突袭造物。蓄力猛扑，半血后追加折返二连扑，需横移侧闪。", "clue": "铜窟生存第 9、21 分钟迎战断钢猎虎甲。"},
	{"id": "xuanwu", "name": "玄甲重鳌 · 04号", "tag": "震波标本", "icon": "xuanwu", "reward": 12,
		"desc": "厚重甲壳标本。背甲震出向外扩散的环形冲击波，迎波冲刺即可无伤穿过。", "clue": "铜窟生存第 12、24 分钟迎战玄甲重鳌。"},
	{"id": "boss_ironjaw", "name": "钳姬 09 · 铁颚裁断官", "tag": "第 1 层考官首领", "icon": "ironjaw", "reward": 15,
		"desc": "统辖淘汰铜窟的铁颚考官，汇集四具镇馆标本的烙印神通。引她撞上岩壁，趁她眩晕时集火。", "clue": "铜窟生存第 27 分钟迎战钳姬 09。"},
]

const COMPENDIUM_DISCOVERIES := [
	{"id": "cart", "name": "遗失的铜斗", "tag": "岩层遗迹 · 锋锐", "icon": "crate", "reward": 10,
		"desc": "埋藏在软铜脉深处的旧矿斗。凿穿领取后本局全局伤害 +6%，并喷涌铜币、吸回周围掉落。", "clue": "按 R 顺着岩壁裂缝冲刺掘进，挖出铜斗矿室。"},
	{"id": "fossil", "name": "海龙遗骨", "tag": "岩层遗迹 · 巨颚", "icon": "fossil", "reward": 10,
		"desc": "远古海龙残留在矿层中的颌骨化石。出土后本局主动招式威力 +20%，立即回满冲刺并获重投 +1。", "clue": "探索走廊两侧暗脉，凿出远古海龙遗骨。"},
	{"id": "well", "name": "菌髓活泉", "tag": "岩层遗迹 · 生机", "icon": "fungus", "reward": 10,
		"desc": "岩缝深处涌动的活性菌泉。本局生命上限 +8，立刻治疗伤势（溢出转护盾）并获 6 秒疾行。", "clue": "掘开带有菌丝暗脉的实岩，寻获菌髓活泉。"},
	{"id": "idol", "name": "窥渊石祠", "tag": "岩层遗迹 · 迅捷", "icon": "bell", "reward": 10,
		"desc": "学派弃置在暗层中的石雕旧祠。本局全体节攻速 +6%，立刻回满百足盘绕、抹除附近敌弹并照见暗脉。", "clue": "顺声呐回声凿穿深层矿壁，发现窥渊石祠。"},
	{"id": "cache", "name": "古裂藏金窟", "tag": "隐藏秘洞 · 三箱蜕变", "icon": "coffer", "reward": 10,
		"desc": "蛛丝漏风背后的古王宝库。散落满地铜币，开齐三口秘宝箱可直接令一件武器蜕变或直升一级，另得重投 +1。", "clue": "冲开往外吹白屑的蛛丝秘洞，在藏金窟内开启秘宝箱。"},
	{"id": "hive", "name": "暗层育王巢", "tag": "隐藏秘洞 · 虫巢王浆", "icon": "jelly", "reward": 10,
		"desc": "封印着五枚巨卵的险恶虫巢。顶住破壳虫潮冲入巢底夺取琥珀王浆，可使本局生命上限 +20 并大额回血叠盾。", "clue": "破开蛛丝秘洞遭遇虫巢孵化，深入巢底夺取王浆。"},
]

static func _static_init():
	for atlas: Texture2D in GROUPS:
		for id in GROUPS[atlas].split(" "):
			var tile := AtlasTexture.new()
			tile.resource_name = id
			tile.atlas = atlas
			tile.region = REGIONS[id]
			tile.filter_clip = true
			_tiles[id] = tile
	var gsz := GUARDIANS.get_size() * 0.5
	for gid in GUARDIAN_QUADRANTS:
		var cell: Vector2i = GUARDIAN_QUADRANTS[gid]
		var gtile := AtlasTexture.new()
		gtile.resource_name = gid
		gtile.atlas = GUARDIANS
		gtile.region = Rect2(Vector2(cell) * gsz, gsz)
		gtile.filter_clip = true
		_guardian_tiles[gid] = gtile

static func compendium_texture(icon_id: String) -> AtlasTexture:
	if _tiles.has(icon_id):
		return _tiles[icon_id]
	if _guardian_tiles.has(icon_id):
		return _guardian_tiles[icon_id]
	return _tiles.get("ironjaw")

static func compendium_entries(category: String) -> Array[Dictionary]:
	match category:
		"enemies":
			var out_e: Array[Dictionary] = []
			out_e.assign(COMPENDIUM_ENEMIES)
			return out_e
		"actives":
			var entries: Array[Dictionary] = []
			for id in Catalog.WEAPONS:
				var info := Catalog.weapon_info(id)
				var seg := {"id":id, "level":1}
				var entry: Dictionary = Catalog.Balance.spec().actives[id]
				var base := Catalog.active_stats(seg, 1)
				var detail := "%s\n\n主动 3 级  %s\n\n蜕变 · %s\n%s" % [
					Catalog.active_desc(seg), entry.mastery, entry.evo_name, entry.evo_desc]
				entries.append({"id":id, "icon":id, "name":Catalog.active_name(seg), "reward":0,
					"tag":"%s  ·  基础冷却 %.1f 秒" % [info.name, base.cooldown], "desc":detail})
			return entries
		"discoveries":
			var out_d: Array[Dictionary] = []
			out_d.assign(COMPENDIUM_DISCOVERIES)
			return out_d
		"evolutions":
			var out_v: Array[Dictionary] = []
			for wid in Catalog.WEAPONS:
				var winfo: Dictionary = Catalog.weapon_info(wid)
				var evo_id := str(winfo.get("evolve_id", ""))
				var einfo: Dictionary = Catalog.evolution_info(evo_id)
				var pinfo: Dictionary = Catalog.passive_info(str(winfo.get("evolve_passive", "")))
				var fam_name := str(Catalog.FAMILIES.get(str(einfo.get("family", "bone")), {}).get("name", "标本系"))
				out_v.append({
					"id": evo_id,
					"name": str(einfo.get("name", evo_id)),
					"tag": "%s · 蜕变超武" % fam_name,
					"icon": evo_id,
					"reward": 15,
					"desc": "%s\n配方：%s Lv.%d  +  %s" % [
						str(einfo.get("desc", "")).trim_prefix("【蜕变超武】"),
						str(winfo.get("name", wid)), Catalog.MAX_WEAPON_LEVEL, str(pinfo.get("name", "")),
					],
					"clue": "将「%s」升至 Lv.%d 并配齐「%s」，在实战中完成超武蜕变。" % [
						str(winfo.get("name", wid)), Catalog.MAX_WEAPON_LEVEL, str(pinfo.get("name", "")),
					],
				})
			return out_v
	return []

static func texture(id: String) -> AtlasTexture:
	return _tiles.get(id)

static func sheet(id: String) -> Texture2D:
	return _tiles[id].atlas

static func fit(c: CanvasItem, id: String, pos: Vector2, span: float, angle := 0.0, tint := Color.WHITE):
	var src: Rect2 = REGIONS[id]
	stamp(c, id, pos, src.size * (span / maxf(src.size.x, src.size.y)), angle, tint)

static func stamp(c: CanvasItem, id: String, pos: Vector2, size: Vector2, angle := 0.0, tint := Color.WHITE):
	if tint.a <= 0 or size.x <= 0 or size.y <= 0:
		return
	# 切换战斗画布的局部变换后必须复位，后续掉落物和文字仍用世界坐标。
	if angle == 0.0:
		c.draw_texture_rect(_tiles[id], Rect2(pos - size * 0.5, size), false, tint)
	else:
		c.draw_set_transform(pos, angle)
		c.draw_texture_rect(_tiles[id], Rect2(-size * 0.5, size), false, tint)
		c.draw_set_transform(Vector2.ZERO)
