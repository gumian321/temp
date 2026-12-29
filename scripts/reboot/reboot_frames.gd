extends RefCounted
## 逐帧原画。用局内时间或剩余寿命寻帧，调试跳帧、暂停和出屏再回来都不重播。
## 每个序列共用一把尺。画幅是整段最大动作的世界尺寸，不能将小液滴拉满整摊。

enum {
	# 5 号帧组已删除，保留后续帧组编号。陷阱图集只有 8 帧蛛网。
	ACID, VENOM, WET, SURF, WEB, SPLASH = 6, SPATTER,
	FLARE, SPARKS, VAPOR, SHARDS, SLASH, FLASH, FIRE, JET,
	SPILL, COIN, TONIC, CRYSTAL, CLUSTER, AMETHYST, CHEST, CYST,
	SPIT, SEEP, SEDGE, OVER_SPIT, BITE, SWEEP, ECHO, WAKE,
	STEP, THREAD, MIASMA, ABYSS_EYE, SPRING,
	SK_ARC_CHAIN, SK_OVERLOAD_GRID, SK_ARC_ORB, SK_TEMPEST_HALO, SK_PRISM_BEAM, SK_PRISM_JUDGEMENT,
	SK_SPINE_LANCE, SK_BLOOD_CORRIDOR, SK_PINCER_CLEAVE, SK_ABYSS_JAWS, SK_MAGMA_SPRAY, SK_FIRE_PILLAR,
	SK_INFERNO_BREATH, SK_CALDERA, SK_FIREBALL, SK_SOLAR_FISSION, SK_KEEN_EYE, SK_HYPER_NERVE,
	SK_ACID_GLAND, SK_MOLT_HEART, SK_SWIFT_LEGS, SK_MAGNET_FEELERS, SK_BRASS_PIN, SK_CHITIN_PLATE,
	SK_HUNTER_WASP, SK_ROYAL_SWARM, SK_BONE_SENTRY, SK_OSSUARY_CHOIR, SK_SPECIMEN_PIN, SK_HUNDRED_PIN_FUNERAL,
	SK_WATER_JET, SK_TIDAL_LANCE, SK_WHIRLPOOL, SK_MAELSTROM, SK_BUBBLE_PRISON, SK_PEARL_TIDE,
	SK_ACID_TRAIL, SK_EMERALD_PLAGUE, SK_SPORE_POD, SK_BLOOM_CATACLYSM, SK_VENOM_NEEDLES, SK_CONTAGION_STORM,
}

const CLIPS := {
	ACID: { "sheet": preload("res://assets/reboot/folio/cels_acid.png"), "size": Vector2(277, 199),
		"frames": [
			Rect2(121, 139, 93, 63), Rect2(393, 106, 154, 113), Rect2(656, 77, 246, 165), Rect2(955, 72, 277, 190),
			Rect2(16, 378, 276, 199), Rect2(331, 378, 274, 200), Rect2(643, 377, 275, 201), Rect2(957, 375, 275, 202),
			Rect2(15, 686, 280, 204), Rect2(329, 692, 276, 197), Rect2(642, 692, 278, 198), Rect2(955, 692, 277, 198),
			Rect2(15, 1005, 277, 200), Rect2(340, 1021, 233, 161), Rect2(681, 1030, 197, 150), Rect2(1036, 1068, 101, 76),
		]},
	VENOM: { "sheet": preload("res://assets/reboot/folio/cels_venom.png"), "size": Vector2(297, 201),
		"frames": [
			Rect2(130, 145, 78, 53), Rect2(393, 102, 161, 121), Rect2(642, 86, 275, 150), Rect2(945, 75, 296, 180),
			Rect2(8, 379, 296, 194), Rect2(320, 373, 297, 201), Rect2(632, 371, 299, 203), Rect2(945, 368, 301, 206),
			Rect2(9, 673, 298, 214), Rect2(317, 683, 306, 203), Rect2(634, 687, 299, 200), Rect2(947, 692, 295, 195),
			Rect2(9, 1005, 289, 195), Rect2(335, 1014, 257, 172), Rect2(679, 1028, 197, 155), Rect2(1046, 1069, 97, 73),
		]},
	WET: { "sheet": preload("res://assets/reboot/folio/cels_water.png"), "size": Vector2(296, 182),
		"frames": [
			Rect2(10, 86, 295, 182), Rect2(323, 86, 296, 181), Rect2(636, 90, 295, 174), Rect2(950, 81, 295, 184),
			Rect2(9, 386, 296, 194), Rect2(323, 406, 296, 172), Rect2(636, 403, 297, 178), Rect2(950, 399, 295, 182),
		]},
	SURF: { "sheet": preload("res://assets/reboot/folio/cels_water.png"), "size": Vector2(283, 275),
		"frames": [
			Rect2(16, 646, 281, 277), Rect2(334, 646, 277, 271), Rect2(638, 638, 285, 282), Rect2(956, 639, 281, 284),
			Rect2(17, 954, 284, 274), Rect2(327, 961, 287, 263), Rect2(639, 960, 289, 270), Rect2(952, 961, 285, 276),
		]},
	WEB: { "sheet": preload("res://assets/reboot/folio/cels_traps.png"), "size": Vector2(282, 257),
		"frames": [
			Rect2(80, 104, 163, 133), Rect2(369, 74, 198, 173), Rect2(648, 58, 270, 216), Rect2(959, 37, 283, 259),
			Rect2(20, 347, 283, 258), Rect2(334, 344, 280, 259), Rect2(646, 345, 282, 257), Rect2(961, 345, 281, 257),
		]},
	SPLASH: { "sheet": preload("res://assets/reboot/folio/cels_spray.png"), "size": Vector2(280, 266),
		"frames": [
			Rect2(114, 133, 92, 79), Rect2(391, 100, 159, 138), Rect2(662, 71, 235, 185), Rect2(951, 22, 280, 266),
			Rect2(26, 348, 256, 244), Rect2(351, 371, 236, 216), Rect2(671, 409, 221, 180), Rect2(993, 524, 218, 52),
		]},
	SPATTER: { "sheet": preload("res://assets/reboot/folio/cels_spray.png"), "size": Vector2(275, 260),
		"frames": [
			Rect2(115, 758, 90, 71), Rect2(372, 728, 204, 137), Rect2(657, 685, 251, 212), Rect2(958, 644, 275, 260),
			Rect2(26, 958, 271, 269), Rect2(338, 970, 261, 256), Rect2(650, 981, 256, 239), Rect2(963, 1013, 258, 198),
		]},
	FLARE: { "sheet": preload("res://assets/reboot/folio/cels_embers.png"), "size": Vector2(273, 273),
		"frames": [
			Rect2(134, 184, 70, 94), Rect2(401, 158, 144, 122), Rect2(685, 84, 188, 202), Rect2(949, 25, 273, 273),
			Rect2(32, 353, 240, 245), Rect2(368, 381, 217, 212), Rect2(700, 422, 144, 157), Rect2(1011, 446, 127, 133),
		]},
	SPARKS: { "sheet": preload("res://assets/reboot/folio/cels_embers.png"), "size": Vector2(243, 263),
		"frames": [
			Rect2(52, 703, 215, 210), Rect2(359, 667, 220, 246), Rect2(658, 643, 243, 263), Rect2(972, 657, 240, 242),
			Rect2(54, 979, 225, 238), Rect2(349, 994, 246, 214), Rect2(675, 1001, 218, 217), Rect2(979, 1012, 219, 210),
		]},
	VAPOR: { "sheet": preload("res://assets/reboot/folio/cels_vapor.png"), "size": Vector2(285, 236),
		"frames": [
			Rect2(112, 192, 101, 66), Rect2(412, 125, 141, 136), Rect2(691, 76, 189, 193), Rect2(954, 35, 285, 236),
			Rect2(40, 348, 250, 212), Rect2(379, 368, 201, 183), Rect2(719, 395, 149, 151), Rect2(1033, 429, 114, 93),
		]},
	SHARDS: { "sheet": preload("res://assets/reboot/folio/cels_vapor.png"), "size": Vector2(255, 245),
		"frames": [
			Rect2(111, 752, 99, 81), Rect2(396, 716, 153, 142), Rect2(671, 689, 230, 191), Rect2(973, 660, 255, 245),
			Rect2(45, 1001, 234, 210), Rect2(381, 1025, 186, 173), Rect2(707, 1050, 154, 142), Rect2(1029, 1072, 137, 110),
		]},
	SLASH: { "sheet": preload("res://assets/reboot/folio/cels_rush.png"), "size": Vector2(311, 130),
		"frames": [
			Rect2(80, 149, 86, 48), Rect2(342, 131, 162, 80), Rect2(627, 121, 279, 103), Rect2(928, 116, 311, 126),
			Rect2(10, 410, 299, 131), Rect2(360, 412, 245, 117), Rect2(687, 416, 213, 107), Rect2(1090, 432, 47, 67),
		]},
	FLASH: { "sheet": preload("res://assets/reboot/folio/cels_rush.png"), "size": Vector2(297, 271),
		"frames": [
			Rect2(101, 743, 113, 73), Rect2(352, 706, 218, 136), Rect2(627, 631, 291, 283), Rect2(936, 633, 306, 263),
			Rect2(18, 969, 288, 234), Rect2(354, 1011, 226, 159), Rect2(700, 1043, 160, 115), Rect2(1019, 1051, 136, 89),
		]},
	FIRE: { "sheet": preload("res://assets/reboot/folio/cels_streams.png"), "size": Vector2(350, 174),
		"frames": [
			Rect2(18, 54, 348, 174), Rect2(401, 54, 352, 174), Rect2(785, 54, 351, 174), Rect2(1171, 54, 353, 174),
			Rect2(18, 310, 354, 174), Rect2(401, 310, 353, 174), Rect2(786, 310, 349, 174), Rect2(1172, 310, 349, 174),
		]},
	JET: { "sheet": preload("res://assets/reboot/folio/cels_streams.png"), "size": Vector2(350, 174),
		"frames": [
			Rect2(16, 559, 352, 174), Rect2(400, 559, 351, 174), Rect2(785, 559, 350, 174), Rect2(1170, 559, 352, 174),
			Rect2(17, 815, 351, 174), Rect2(400, 815, 350, 174), Rect2(784, 815, 352, 174), Rect2(1171, 815, 351, 174),
		]},
	SPILL: { "sheet": preload("res://assets/reboot/folio/cels_spill.png"), "size": Vector2(301, 214),
		"frames": [
			Rect2(125, 132, 84, 78), Rect2(381, 87, 181, 146), Rect2(651, 77, 260, 182), Rect2(942, 58, 300, 214),
			Rect2(2, 372, 299, 213), Rect2(316, 372, 299, 213), Rect2(629, 372, 301, 213), Rect2(942, 372, 302, 214),
			Rect2(2, 686, 300, 213), Rect2(315, 685, 303, 215), Rect2(627, 685, 303, 215), Rect2(942, 685, 303, 214),
			Rect2(2, 999, 284, 212), Rect2(337, 1010, 247, 180), Rect2(668, 1036, 215, 145), Rect2(1020, 1063, 139, 91),
		]},
	COIN: { "sheet": preload("res://assets/reboot/folio/cels_loot.png"), "size": Vector2(242, 258),
		"frames": [
			Rect2(37, 34, 242, 251), Rect2(380, 31, 184, 258), Rect2(756, 32, 51, 258), Rect2(1009, 30, 172, 261),
			Rect2(35, 347, 243, 253), Rect2(380, 343, 186, 261), Rect2(757, 343, 53, 260), Rect2(1004, 344, 189, 260),
		]},
	TONIC: { "sheet": preload("res://assets/reboot/folio/cels_loot.png"), "size": Vector2(197, 278),
		"frames": [
			Rect2(58, 650, 198, 278), Rect2(372, 651, 197, 277), Rect2(686, 650, 197, 278), Rect2(999, 650, 197, 278),
			Rect2(58, 964, 198, 278), Rect2(372, 963, 197, 279), Rect2(686, 963, 197, 279), Rect2(999, 964, 197, 278),
		]},
	CRYSTAL: { "sheet": preload("res://assets/reboot/folio/cels_crystal.png"), "size": Vector2(224, 266),
		"frames": [
			Rect2(60, 24, 224, 275), Rect2(376, 27, 223, 268), Rect2(687, 29, 228, 261), Rect2(1000, 31, 227, 254),
			Rect2(57, 353, 226, 243), Rect2(376, 356, 220, 244), Rect2(690, 348, 224, 259), Rect2(1003, 342, 224, 265),
		]},
	CLUSTER: { "sheet": preload("res://assets/reboot/folio/cels_crystal.png"), "size": Vector2(234, 266),
		"frames": [
			Rect2(41, 646, 236, 269), Rect2(364, 646, 221, 266), Rect2(692, 649, 193, 262), Rect2(1008, 649, 195, 259),
			Rect2(61, 961, 198, 264), Rect2(370, 963, 211, 262), Rect2(677, 962, 222, 267), Rect2(987, 962, 231, 266),
		]},
	AMETHYST: { "sheet": preload("res://assets/reboot/folio/cels_hoard.png"), "size": Vector2(245, 280),
		"frames": [
			Rect2(42, 15, 247, 280), Rect2(353, 15, 246, 279), Rect2(668, 15, 240, 281), Rect2(982, 15, 235, 281),
			Rect2(42, 329, 237, 279), Rect2(353, 329, 244, 281), Rect2(670, 329, 245, 281), Rect2(984, 329, 245, 281),
		]},
	CHEST: { "sheet": preload("res://assets/reboot/folio/cels_hoard.png"), "size": Vector2(261, 238),
		"frames": [
			Rect2(29, 674, 259, 211), Rect2(343, 674, 259, 211), Rect2(654, 668, 261, 216), Rect2(966, 653, 262, 232),
			Rect2(25, 960, 262, 238), Rect2(341, 973, 259, 226), Rect2(656, 989, 261, 210), Rect2(970, 989, 259, 209),
		]},
	CYST: { "sheet": preload("res://assets/reboot/folio/cels_digest.png"), "size": Vector2(249, 255),
		"frames": [
			Rect2(43, 31, 235, 254), Rect2(351, 30, 235, 253), Rect2(653, 31, 248, 248), Rect2(960, 30, 257, 257),
			Rect2(40, 339, 248, 250), Rect2(352, 337, 237, 261), Rect2(662, 339, 235, 261), Rect2(968, 341, 238, 258),
		]},
	SPIT: { "sheet": preload("res://assets/reboot/folio/cels_digest.png"), "size": Vector2(282, 144),
		"frames": [
			Rect2(27, 706, 277, 144), Rect2(332, 712, 281, 131), Rect2(640, 707, 282, 128), Rect2(947, 703, 285, 132),
			Rect2(19, 1024, 285, 126), Rect2(331, 1020, 281, 132), Rect2(641, 1019, 282, 147), Rect2(953, 1017, 279, 148),
		]},
	SEEP: { "sheet": preload("res://assets/reboot/folio/cels_bank.png"), "size": Vector2(284, 163),
		"frames": [
			Rect2(16, 90, 283, 164), Rect2(329, 91, 284, 163), Rect2(643, 91, 283, 163), Rect2(957, 91, 283, 163),
			Rect2(16, 404, 283, 163), Rect2(329, 404, 284, 163), Rect2(643, 404, 283, 163), Rect2(956, 404, 284, 163),
		]},
	SEDGE: { "sheet": preload("res://assets/reboot/folio/cels_bank.png"), "size": Vector2(271, 205),
		"frames": [
			Rect2(23, 716, 269, 160), Rect2(336, 710, 271, 166), Rect2(650, 693, 269, 183), Rect2(963, 678, 272, 198),
			Rect2(23, 985, 271, 205), Rect2(336, 1003, 271, 187), Rect2(650, 1012, 270, 178), Rect2(963, 1022, 269, 168),
		]},
	OVER_SPIT: { "sheet": preload("res://assets/reboot/folio/cels_tell.png"), "size": Vector2(271, 149),
		"frames": [
			Rect2(34, 84, 258, 151), Rect2(345, 82, 262, 152), Rect2(662, 79, 261, 158), Rect2(968, 74, 271, 163),
			Rect2(30, 372, 262, 162), Rect2(345, 382, 262, 146), Rect2(662, 383, 261, 141), Rect2(977, 382, 262, 145),
		]},
	BITE: { "sheet": preload("res://assets/reboot/folio/cels_tell.png"), "size": Vector2(257, 212),
		"frames": [
			Rect2(53, 657, 215, 208), Rect2(360, 655, 232, 207), Rect2(663, 650, 253, 210), Rect2(971, 648, 275, 211),
			Rect2(60, 955, 205, 208), Rect2(368, 956, 221, 205), Rect2(674, 954, 237, 207), Rect2(990, 953, 238, 209),
		]},
	SWEEP: { "sheet": preload("res://assets/reboot/folio/cels_wake.png"), "size": Vector2(258, 178),
		"frames": [
			Rect2(28, 85, 255, 173), Rect2(346, 80, 253, 179), Rect2(659, 75, 257, 182), Rect2(976, 78, 265, 171),
			Rect2(39, 391, 260, 172), Rect2(351, 389, 257, 175), Rect2(657, 385, 252, 181), Rect2(964, 381, 256, 183),
		]},
	ECHO: { "sheet": preload("res://assets/reboot/folio/cels_wake.png"), "size": Vector2(234, 256),
		"frames": [
			Rect2(112, 717, 94, 143), Rect2(415, 692, 132, 198), Rect2(713, 678, 164, 216), Rect2(1000, 655, 225, 260),
			Rect2(50, 972, 227, 254), Rect2(351, 979, 227, 233), Rect2(698, 995, 179, 206), Rect2(1011, 1023, 140, 153),
		]},
	WAKE: { "sheet": preload("res://assets/reboot/folio/cels_contact.png"), "size": Vector2(242, 191),
		"frames": [
			Rect2(147, 141, 42, 63), Rect2(423, 122, 103, 107), Rect2(700, 91, 172, 156), Rect2(975, 68, 243, 191),
			Rect2(42, 377, 245, 194), Rect2(350, 386, 230, 178), Rect2(689, 408, 195, 153), Rect2(1041, 446, 113, 96),
		]},
	STEP: { "sheet": preload("res://assets/reboot/folio/cels_contact.png"), "size": Vector2(247, 182),
		"frames": [
			Rect2(103, 765, 115, 59), Rect2(388, 743, 173, 95), Rect2(665, 712, 214, 131), Rect2(962, 685, 248, 163),
			Rect2(30, 987, 253, 184), Rect2(354, 991, 220, 178), Rect2(685, 1017, 186, 152), Rect2(1001, 1117, 174, 50),
		]},
	THREAD: { "sheet": preload("res://assets/reboot/folio/cels_threads.png"), "size": Vector2(274, 42),
		"frames": [
			Rect2(21, 142, 273, 40), Rect2(334, 141, 276, 40), Rect2(648, 140, 272, 42), Rect2(961, 139, 273, 42),
			Rect2(22, 456, 274, 42), Rect2(336, 456, 273, 40), Rect2(647, 453, 274, 44), Rect2(962, 454, 273, 40),
		]},
	MIASMA: { "sheet": preload("res://assets/reboot/folio/cels_threads.png"), "size": Vector2(247, 187),
		"frames": [
			Rect2(32, 747, 248, 98), Rect2(347, 730, 247, 117), Rect2(663, 693, 243, 159), Rect2(975, 666, 246, 184),
			Rect2(36, 969, 243, 187), Rect2(347, 994, 246, 163), Rect2(656, 1049, 250, 108), Rect2(972, 1061, 250, 95),
		]},
	ABYSS_EYE: { "sheet": preload("res://assets/reboot/folio/cels_spring.png"), "size": Vector2(281, 176),
		"frames": [
			Rect2(16, 90, 281, 151), Rect2(330, 88, 281, 152), Rect2(643, 86, 281, 154), Rect2(957, 84, 281, 157),
			Rect2(16, 393, 281, 167), Rect2(330, 390, 281, 176), Rect2(644, 391, 280, 172), Rect2(958, 391, 280, 172),
		]},
	SPRING: { "sheet": preload("res://assets/reboot/folio/cels_spring.png"), "size": Vector2(249, 261),
		"frames": [
			Rect2(91, 756, 136, 147), Rect2(388, 694, 164, 209), Rect2(675, 657, 218, 246), Rect2(973, 642, 249, 261),
			Rect2(37, 972, 242, 243), Rect2(369, 1002, 212, 213), Rect2(699, 1034, 181, 181), Rect2(1028, 1073, 136, 142),
		]},
	SK_ARC_CHAIN: { "sheet": preload("res://assets/reboot/folio/cels_skill_arc1.png"), "size": Vector2(295, 191),
		"frames": [
			Rect2(9, 61, 295, 191), Rect2(322, 61, 295, 191), Rect2(635, 61, 295, 191), Rect2(948, 61, 295, 191),
			Rect2(9, 374, 295, 191), Rect2(322, 374, 295, 191), Rect2(635, 374, 295, 191), Rect2(948, 374, 295, 191),
		]},
	SK_OVERLOAD_GRID: { "sheet": preload("res://assets/reboot/folio/cels_skill_arc1.png"), "size": Vector2(284, 292),
		"frames": [
			Rect2(14, 636, 284, 292), Rect2(327, 636, 284, 292), Rect2(640, 636, 284, 292), Rect2(953, 636, 284, 292),
			Rect2(14, 949, 284, 292), Rect2(327, 949, 284, 292), Rect2(640, 949, 284, 292), Rect2(953, 949, 284, 292),
		]},
	SK_ARC_ORB: { "sheet": preload("res://assets/reboot/folio/cels_skill_arc2.png"), "size": Vector2(186, 295),
		"frames": [
			Rect2(63, 9, 186, 295), Rect2(376, 9, 186, 295), Rect2(689, 9, 186, 295), Rect2(1002, 9, 186, 295),
			Rect2(63, 322, 186, 295), Rect2(376, 322, 186, 295), Rect2(689, 322, 186, 295), Rect2(1002, 322, 186, 295),
		]},
	SK_TEMPEST_HALO: { "sheet": preload("res://assets/reboot/folio/cels_skill_arc2.png"), "size": Vector2(295, 281),
		"frames": [
			Rect2(9, 642, 295, 281), Rect2(322, 642, 295, 281), Rect2(635, 642, 295, 281), Rect2(948, 642, 295, 281),
			Rect2(9, 955, 295, 281), Rect2(322, 955, 295, 281), Rect2(635, 955, 295, 281), Rect2(948, 955, 295, 281),
		]},
	SK_PRISM_BEAM: { "sheet": preload("res://assets/reboot/folio/cels_skill_arc3.png"), "size": Vector2(275, 250),
		"frames": [
			Rect2(19, 31, 275, 250), Rect2(332, 31, 275, 250), Rect2(645, 31, 275, 250), Rect2(958, 31, 275, 250),
			Rect2(19, 344, 275, 250), Rect2(332, 344, 275, 250), Rect2(645, 344, 275, 250), Rect2(958, 344, 275, 250),
		]},
	SK_PRISM_JUDGEMENT: { "sheet": preload("res://assets/reboot/folio/cels_skill_arc3.png"), "size": Vector2(291, 295),
		"frames": [
			Rect2(11, 635, 291, 295), Rect2(324, 635, 291, 295), Rect2(637, 635, 291, 295), Rect2(950, 635, 291, 295),
			Rect2(11, 948, 291, 295), Rect2(324, 948, 291, 295), Rect2(637, 948, 291, 295), Rect2(950, 948, 291, 295),
		]},
	SK_SPINE_LANCE: { "sheet": preload("res://assets/reboot/folio/cels_skill_bone1.png"), "size": Vector2(272, 290),
		"frames": [
			Rect2(20, 11, 272, 290), Rect2(333, 11, 272, 290), Rect2(646, 11, 272, 290), Rect2(959, 11, 272, 290),
			Rect2(20, 324, 272, 290), Rect2(333, 324, 272, 290), Rect2(646, 324, 272, 290), Rect2(959, 324, 272, 290),
		]},
	SK_BLOOD_CORRIDOR: { "sheet": preload("res://assets/reboot/folio/cels_skill_bone1.png"), "size": Vector2(275, 295),
		"frames": [
			Rect2(19, 635, 275, 295), Rect2(332, 635, 275, 295), Rect2(645, 635, 275, 295), Rect2(958, 635, 275, 295),
			Rect2(19, 948, 275, 295), Rect2(332, 948, 275, 295), Rect2(645, 948, 275, 295), Rect2(958, 948, 275, 295),
		]},
	SK_PINCER_CLEAVE: { "sheet": preload("res://assets/reboot/folio/cels_skill_bone2.png"), "size": Vector2(260, 271),
		"frames": [
			Rect2(26, 21, 260, 271), Rect2(339, 21, 260, 271), Rect2(652, 21, 260, 271), Rect2(965, 21, 260, 271),
			Rect2(26, 334, 260, 271), Rect2(339, 334, 260, 271), Rect2(652, 334, 260, 271), Rect2(965, 334, 260, 271),
		]},
	SK_ABYSS_JAWS: { "sheet": preload("res://assets/reboot/folio/cels_skill_bone2.png"), "size": Vector2(295, 277),
		"frames": [
			Rect2(9, 644, 295, 277), Rect2(322, 644, 295, 277), Rect2(635, 644, 295, 277), Rect2(948, 644, 295, 277),
			Rect2(9, 957, 295, 277), Rect2(322, 957, 295, 277), Rect2(635, 957, 295, 277), Rect2(948, 957, 295, 277),
		]},
	SK_MAGMA_SPRAY: { "sheet": preload("res://assets/reboot/folio/cels_skill_fire1.png"), "size": Vector2(295, 244),
		"frames": [
			Rect2(9, 34, 295, 244), Rect2(322, 34, 295, 244), Rect2(635, 34, 295, 244), Rect2(948, 34, 295, 244),
			Rect2(9, 347, 295, 244), Rect2(322, 347, 295, 244), Rect2(635, 347, 295, 244), Rect2(948, 347, 295, 244),
		]},
	SK_FIRE_PILLAR: { "sheet": preload("res://assets/reboot/folio/cels_skill_fire1.png"), "size": Vector2(269, 295),
		"frames": [
			Rect2(22, 635, 269, 295), Rect2(335, 635, 269, 295), Rect2(648, 635, 269, 295), Rect2(961, 635, 269, 295),
			Rect2(22, 948, 269, 295), Rect2(335, 948, 269, 295), Rect2(648, 948, 269, 295), Rect2(961, 948, 269, 295),
		]},
	SK_INFERNO_BREATH: { "sheet": preload("res://assets/reboot/folio/cels_skill_fire2.png"), "size": Vector2(295, 272),
		"frames": [
			Rect2(9, 20, 295, 272), Rect2(322, 20, 295, 272), Rect2(635, 20, 295, 272), Rect2(948, 20, 295, 272),
			Rect2(9, 333, 295, 272), Rect2(322, 333, 295, 272), Rect2(635, 333, 295, 272), Rect2(948, 333, 295, 272),
		]},
	SK_CALDERA: { "sheet": preload("res://assets/reboot/folio/cels_skill_fire2.png"), "size": Vector2(295, 289),
		"frames": [
			Rect2(9, 638, 295, 289), Rect2(322, 638, 295, 289), Rect2(635, 638, 295, 289), Rect2(948, 638, 295, 289),
			Rect2(9, 951, 295, 289), Rect2(322, 951, 295, 289), Rect2(635, 951, 295, 289), Rect2(948, 951, 295, 289),
		]},
	SK_FIREBALL: { "sheet": preload("res://assets/reboot/folio/cels_skill_fire3.png"), "size": Vector2(290, 295),
		"frames": [
			Rect2(11, 9, 290, 295), Rect2(324, 9, 290, 295), Rect2(637, 9, 290, 295), Rect2(950, 9, 290, 295),
			Rect2(11, 322, 290, 295), Rect2(324, 322, 290, 295), Rect2(637, 322, 290, 295), Rect2(950, 322, 290, 295),
		]},
	SK_SOLAR_FISSION: { "sheet": preload("res://assets/reboot/folio/cels_skill_fire3.png"), "size": Vector2(288, 290),
		"frames": [
			Rect2(12, 637, 288, 290), Rect2(325, 637, 288, 290), Rect2(638, 637, 288, 290), Rect2(951, 637, 288, 290),
			Rect2(12, 950, 288, 290), Rect2(325, 950, 288, 290), Rect2(638, 950, 288, 290), Rect2(951, 950, 288, 290),
		]},
	SK_KEEN_EYE: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas1.png"), "size": Vector2(295, 252),
		"frames": [
			Rect2(9, 30, 295, 252), Rect2(322, 30, 295, 252), Rect2(635, 30, 295, 252), Rect2(948, 30, 295, 252),
			Rect2(9, 343, 295, 252), Rect2(322, 343, 295, 252), Rect2(635, 343, 295, 252), Rect2(948, 343, 295, 252),
		]},
	SK_HYPER_NERVE: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas1.png"), "size": Vector2(295, 289),
		"frames": [
			Rect2(9, 638, 295, 289), Rect2(322, 638, 295, 289), Rect2(635, 638, 295, 289), Rect2(948, 638, 295, 289),
			Rect2(9, 951, 295, 289), Rect2(322, 951, 295, 289), Rect2(635, 951, 295, 289), Rect2(948, 951, 295, 289),
		]},
	SK_ACID_GLAND: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas2.png"), "size": Vector2(267, 295),
		"frames": [
			Rect2(23, 9, 267, 295), Rect2(336, 9, 267, 295), Rect2(649, 9, 267, 295), Rect2(962, 9, 267, 295),
			Rect2(23, 322, 267, 295), Rect2(336, 322, 267, 295), Rect2(649, 322, 267, 295), Rect2(962, 322, 267, 295),
		]},
	SK_MOLT_HEART: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas2.png"), "size": Vector2(261, 295),
		"frames": [
			Rect2(26, 635, 261, 295), Rect2(339, 635, 261, 295), Rect2(652, 635, 261, 295), Rect2(965, 635, 261, 295),
			Rect2(26, 948, 261, 295), Rect2(339, 948, 261, 295), Rect2(652, 948, 261, 295), Rect2(965, 948, 261, 295),
		]},
	SK_SWIFT_LEGS: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas3.png"), "size": Vector2(289, 295),
		"frames": [
			Rect2(12, 9, 289, 295), Rect2(325, 9, 289, 295), Rect2(638, 9, 289, 295), Rect2(951, 9, 289, 295),
			Rect2(12, 322, 289, 295), Rect2(325, 322, 289, 295), Rect2(638, 322, 289, 295), Rect2(951, 322, 289, 295),
		]},
	SK_MAGNET_FEELERS: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas3.png"), "size": Vector2(247, 287),
		"frames": [
			Rect2(33, 639, 247, 287), Rect2(346, 639, 247, 287), Rect2(659, 639, 247, 287), Rect2(972, 639, 247, 287),
			Rect2(33, 952, 247, 287), Rect2(346, 952, 247, 287), Rect2(659, 952, 247, 287), Rect2(972, 952, 247, 287),
		]},
	SK_BRASS_PIN: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas4.png"), "size": Vector2(246, 276),
		"frames": [
			Rect2(33, 18, 246, 276), Rect2(346, 18, 246, 276), Rect2(659, 18, 246, 276), Rect2(972, 18, 246, 276),
			Rect2(33, 331, 246, 276), Rect2(346, 331, 246, 276), Rect2(659, 331, 246, 276), Rect2(972, 331, 246, 276),
		]},
	SK_CHITIN_PLATE: { "sheet": preload("res://assets/reboot/folio/cels_skill_pas4.png"), "size": Vector2(295, 230),
		"frames": [
			Rect2(9, 667, 295, 230), Rect2(322, 667, 295, 230), Rect2(635, 667, 295, 230), Rect2(948, 667, 295, 230),
			Rect2(9, 980, 295, 230), Rect2(322, 980, 295, 230), Rect2(635, 980, 295, 230), Rect2(948, 980, 295, 230),
		]},
	SK_HUNTER_WASP: { "sheet": preload("res://assets/reboot/folio/cels_skill_swarm1.png"), "size": Vector2(295, 285),
		"frames": [
			Rect2(9, 14, 295, 285), Rect2(322, 14, 295, 285), Rect2(635, 14, 295, 285), Rect2(948, 14, 295, 285),
			Rect2(9, 327, 295, 285), Rect2(322, 327, 295, 285), Rect2(635, 327, 295, 285), Rect2(948, 327, 295, 285),
		]},
	SK_ROYAL_SWARM: { "sheet": preload("res://assets/reboot/folio/cels_skill_swarm1.png"), "size": Vector2(295, 283),
		"frames": [
			Rect2(9, 641, 295, 283), Rect2(322, 641, 295, 283), Rect2(635, 641, 295, 283), Rect2(948, 641, 295, 283),
			Rect2(9, 954, 295, 283), Rect2(322, 954, 295, 283), Rect2(635, 954, 295, 283), Rect2(948, 954, 295, 283),
		]},
	SK_BONE_SENTRY: { "sheet": preload("res://assets/reboot/folio/cels_skill_swarm2.png"), "size": Vector2(219, 295),
		"frames": [
			Rect2(47, 9, 219, 295), Rect2(360, 9, 219, 295), Rect2(673, 9, 219, 295), Rect2(986, 9, 219, 295),
			Rect2(47, 322, 219, 295), Rect2(360, 322, 219, 295), Rect2(673, 322, 219, 295), Rect2(986, 322, 219, 295),
		]},
	SK_OSSUARY_CHOIR: { "sheet": preload("res://assets/reboot/folio/cels_skill_swarm2.png"), "size": Vector2(293, 295),
		"frames": [
			Rect2(10, 635, 293, 295), Rect2(323, 635, 293, 295), Rect2(636, 635, 293, 295), Rect2(949, 635, 293, 295),
			Rect2(10, 948, 293, 295), Rect2(323, 948, 293, 295), Rect2(636, 948, 293, 295), Rect2(949, 948, 293, 295),
		]},
	SK_SPECIMEN_PIN: { "sheet": preload("res://assets/reboot/folio/cels_skill_swarm3.png"), "size": Vector2(198, 287),
		"frames": [
			Rect2(57, 13, 198, 287), Rect2(370, 13, 198, 287), Rect2(683, 13, 198, 287), Rect2(996, 13, 198, 287),
			Rect2(57, 326, 198, 287), Rect2(370, 326, 198, 287), Rect2(683, 326, 198, 287), Rect2(996, 326, 198, 287),
		]},
	SK_HUNDRED_PIN_FUNERAL: { "sheet": preload("res://assets/reboot/folio/cels_skill_swarm3.png"), "size": Vector2(295, 281),
		"frames": [
			Rect2(9, 642, 295, 281), Rect2(322, 642, 295, 281), Rect2(635, 642, 295, 281), Rect2(948, 642, 295, 281),
			Rect2(9, 955, 295, 281), Rect2(322, 955, 295, 281), Rect2(635, 955, 295, 281), Rect2(948, 955, 295, 281),
		]},
	SK_WATER_JET: { "sheet": preload("res://assets/reboot/folio/cels_skill_tide1.png"), "size": Vector2(295, 210),
		"frames": [
			Rect2(9, 51, 295, 210), Rect2(322, 51, 295, 210), Rect2(635, 51, 295, 210), Rect2(948, 51, 295, 210),
			Rect2(9, 364, 295, 210), Rect2(322, 364, 295, 210), Rect2(635, 364, 295, 210), Rect2(948, 364, 295, 210),
		]},
	SK_TIDAL_LANCE: { "sheet": preload("res://assets/reboot/folio/cels_skill_tide1.png"), "size": Vector2(295, 261),
		"frames": [
			Rect2(9, 652, 295, 261), Rect2(322, 652, 295, 261), Rect2(635, 652, 295, 261), Rect2(948, 652, 295, 261),
			Rect2(9, 965, 295, 261), Rect2(322, 965, 295, 261), Rect2(635, 965, 295, 261), Rect2(948, 965, 295, 261),
		]},
	SK_WHIRLPOOL: { "sheet": preload("res://assets/reboot/folio/cels_skill_tide2.png"), "size": Vector2(295, 271),
		"frames": [
			Rect2(9, 21, 295, 271), Rect2(322, 21, 295, 271), Rect2(635, 21, 295, 271), Rect2(948, 21, 295, 271),
			Rect2(9, 334, 295, 271), Rect2(322, 334, 295, 271), Rect2(635, 334, 295, 271), Rect2(948, 334, 295, 271),
		]},
	SK_MAELSTROM: { "sheet": preload("res://assets/reboot/folio/cels_skill_tide2.png"), "size": Vector2(295, 292),
		"frames": [
			Rect2(9, 636, 295, 292), Rect2(322, 636, 295, 292), Rect2(635, 636, 295, 292), Rect2(948, 636, 295, 292),
			Rect2(9, 949, 295, 292), Rect2(322, 949, 295, 292), Rect2(635, 949, 295, 292), Rect2(948, 949, 295, 292),
		]},
	SK_BUBBLE_PRISON: { "sheet": preload("res://assets/reboot/folio/cels_skill_tide3.png"), "size": Vector2(208, 295),
		"frames": [
			Rect2(52, 9, 208, 295), Rect2(365, 9, 208, 295), Rect2(678, 9, 208, 295), Rect2(991, 9, 208, 295),
			Rect2(52, 322, 208, 295), Rect2(365, 322, 208, 295), Rect2(678, 322, 208, 295), Rect2(991, 322, 208, 295),
		]},
	SK_PEARL_TIDE: { "sheet": preload("res://assets/reboot/folio/cels_skill_tide3.png"), "size": Vector2(295, 272),
		"frames": [
			Rect2(9, 646, 295, 272), Rect2(322, 646, 295, 272), Rect2(635, 646, 295, 272), Rect2(948, 646, 295, 272),
			Rect2(9, 959, 295, 272), Rect2(322, 959, 295, 272), Rect2(635, 959, 295, 272), Rect2(948, 959, 295, 272),
		]},
	SK_ACID_TRAIL: { "sheet": preload("res://assets/reboot/folio/cels_skill_venom1.png"), "size": Vector2(218, 281),
		"frames": [
			Rect2(47, 16, 218, 281), Rect2(360, 16, 218, 281), Rect2(673, 16, 218, 281), Rect2(986, 16, 218, 281),
			Rect2(47, 329, 218, 281), Rect2(360, 329, 218, 281), Rect2(673, 329, 218, 281), Rect2(986, 329, 218, 281),
		]},
	SK_EMERALD_PLAGUE: { "sheet": preload("res://assets/reboot/folio/cels_skill_venom1.png"), "size": Vector2(295, 289),
		"frames": [
			Rect2(9, 638, 295, 289), Rect2(322, 638, 295, 289), Rect2(635, 638, 295, 289), Rect2(948, 638, 295, 289),
			Rect2(9, 951, 295, 289), Rect2(322, 951, 295, 289), Rect2(635, 951, 295, 289), Rect2(948, 951, 295, 289),
		]},
	SK_SPORE_POD: { "sheet": preload("res://assets/reboot/folio/cels_skill_venom2.png"), "size": Vector2(268, 279),
		"frames": [
			Rect2(22, 17, 268, 279), Rect2(335, 17, 268, 279), Rect2(648, 17, 268, 279), Rect2(961, 17, 268, 279),
			Rect2(22, 330, 268, 279), Rect2(335, 330, 268, 279), Rect2(648, 330, 268, 279), Rect2(961, 330, 268, 279),
		]},
	SK_BLOOM_CATACLYSM: { "sheet": preload("res://assets/reboot/folio/cels_skill_venom2.png"), "size": Vector2(295, 277),
		"frames": [
			Rect2(9, 644, 295, 277), Rect2(322, 644, 295, 277), Rect2(635, 644, 295, 277), Rect2(948, 644, 295, 277),
			Rect2(9, 957, 295, 277), Rect2(322, 957, 295, 277), Rect2(635, 957, 295, 277), Rect2(948, 957, 295, 277),
		]},
	SK_VENOM_NEEDLES: { "sheet": preload("res://assets/reboot/folio/cels_skill_venom3.png"), "size": Vector2(258, 295),
		"frames": [
			Rect2(27, 9, 258, 295), Rect2(340, 9, 258, 295), Rect2(653, 9, 258, 295), Rect2(966, 9, 258, 295),
			Rect2(27, 322, 258, 295), Rect2(340, 322, 258, 295), Rect2(653, 322, 258, 295), Rect2(966, 322, 258, 295),
		]},
	SK_CONTAGION_STORM: { "sheet": preload("res://assets/reboot/folio/cels_skill_venom3.png"), "size": Vector2(295, 285),
		"frames": [
			Rect2(9, 640, 295, 285), Rect2(322, 640, 295, 285), Rect2(635, 640, 295, 285), Rect2(948, 640, 295, 285),
			Rect2(9, 953, 295, 285), Rect2(322, 953, 295, 285), Rect2(635, 953, 295, 285), Rect2(948, 953, 295, 285),
		]},
}

const SPLASH_OFFSET := [0.05, 0.0, -0.02, -0.05, -0.04, -0.02, 0.07, 0.31]
const SPREAD := 0.19
const DRAIN := 0.36

# 前后各四帧，只有中间完整的八帧循环。按地点给气泡不同的频率和相位。
static func pool_index(age: float, life: float, seed_value: float) -> int:
	if age < SPREAD:
		return clampi(floori(age * 4.0 / SPREAD), 0, 3)
	if life <= DRAIN:
		return 12 + clampi(floori((DRAIN - life) * 4.0 / DRAIN), 0, 3)
	return 4 + (floori((age - SPREAD) * (9.0 + 2.0 * seed_value) + seed_value * 8.0) % 8)

static func phase(p: Vector2) -> float:
	return fposmod(p.x * 0.0137 + p.y * 0.0219, 1.0)

static func frame(c: CanvasItem, clip: int, index: int, p: Vector2, span: Vector2,
		angle := 0.0, col := Color.WHITE, flip := false) -> void:
	if col.a <= 0.001:
		return
	var track: Dictionary = CLIPS[clip]
	var src: Rect2 = track.frames[index]
	var extent: Vector2 = span * src.size / track.size
	var origin := -extent * 0.5
	# 液滴落地后的最后几帧贴回地面。火舌和蒸汽的生长点留在下缘。
	if clip == CHEST or clip == SEDGE or clip == STEP or clip == MIASMA or clip == SPRING:
		origin.y = span.y * 0.5 - extent.y
	elif clip == SPLASH:
		origin.y += span.y * SPLASH_OFFSET[index]
	elif clip == FLARE or clip == VAPOR:
		origin.y += (span.y - extent.y) * (0.50 if index < 5 else (7.0 - index) * 0.18)
	c.draw_set_transform(p, angle, Vector2(-1 if flip else 1, 1))
	c.draw_texture_rect_region(track.sheet, Rect2(origin, extent), src, col, false, true)
	c.draw_set_transform(Vector2.ZERO)

# 8 帧一次性特效和持续地表分开寻帧，收尾时不会重新放一遍落地动作。
static func once(c: CanvasItem, clip: int, u: float, p: Vector2, span: Vector2,
		angle := 0.0, col := Color.WHITE) -> void:
	frame(c, clip, clampi(floori(u * 8.0), 0, 7), p, span, angle, col)

static func loop(c: CanvasItem, clip: int, seconds: float, p: Vector2, span: Vector2,
		angle := 0.0, col := Color.WHITE, fps := 11.0) -> void:
	frame(c, clip, posmod(floori(seconds * fps), 8), p, span, angle, col)

static func pool(c: CanvasItem, p: Vector2, radius: float, life: float, total: float,
		clip: int, col: Color, splash := true) -> void:
	var age := maxf(0.0, total - life)
	var seed_value := phase(p)
	var cel := pool_index(age, life, seed_value)
	var inclination := (seed_value - 0.5) * 0.56
	col.a *= smoothstep(0.0, 0.11, life)
	frame(c, clip, cel, p, Vector2(2.16, 1.86) * radius,
			inclination, col, seed_value < 0.5)
	if splash and age < 0.38:
		var spray := Color(0.49, 1.0, 0.86) if clip != ACID else Color(0.88, 1.0, 0.52)
		spray.a = col.a * 0.87
		once(c, SPLASH, age / 0.38, p - Vector2(0, radius * 0.25),
				Vector2(1.68, 1.20) * radius, -inclination, spray)

# 张开以后的蛛丝只颤动中段。出生过程不随循环重复。
static func spread(c: CanvasItem, clip: int, age: float, p: Vector2, diameter: float,
		angle: float, col: Color) -> void:
	var cel := clampi(floori(age * 20.0), 0, 3)
	if age >= 0.2:
		cel = 4 + floori((age - 0.2) * 7.0 + phase(p) * 4.0) % 4
	frame(c, clip, cel, p, Vector2.ONE * diameter, angle, col)

static func fire_regions() -> PackedVector4Array:
	var rects := PackedVector4Array()
	for src: Rect2 in CLIPS[FIRE].frames:
		rects.append(Vector4(src.position.x, src.position.y, src.size.x, src.size.y))
	return rects
