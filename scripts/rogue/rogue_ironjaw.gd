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
const SWARM_START = 300.0
const SWARM_RELEASE_TIMES = [300.0, 360.0, 420.0, 480.0, 480.0, 540.0, 420.0, 360.0, INF, 540.0]
const EQUIPMENT_DROPS = 10
const MYSTERY_SOURCES = ["brood_elite", "stone_elite", "mine_elite", "king"]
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
const SIDE_BOSSES = [
	{"id": "brood", "title": "织卵蛛母", "at": ELITE, "form": 1, "hp": 1680.0, "radius": 545.0},
	{"id": "stone", "title": "裂壳螳螂", "at": MAIN, "form": 2, "hp": 1860.0, "radius": 605.0},
	{"id": "mine", "title": "掘矿巨螯", "at": DEEP_ORE, "form": 0, "hp": 1950.0, "radius": 565.0},
	{"id": "husk", "title": "遗蜕甲卫", "at": HUSK, "form": 0, "hp": 2950.0, "radius": 615.0}
]
const BRANCH_GEAR = [
	["hunter", "nest", "mark", "swarm", "chain"],
	["lance", "blade", "shell", "cleave", "orb", "chain", "critical"],
	["pool", "spore", "infection", "mire", "vitality"]
]
const GEAR_POOLS = {
	"brood_elite": 0, "brood": 0,
	"stone_elite": 1, "stone": 1,
	"mine_elite": 2, "mine": 2
}
const STAGE_ROUTES = [
	[],
	[Vector2.ZERO, Vector2(260,-70), Vector2(440,-240), Vector2(570,-490),
		Vector2(795,-520), Vector2(940,-720), Vector2(1070,-1030), Vector2(1400,-1060), Vector2(1615,-1000)],
	[Vector2.ZERO, Vector2(275,36), Vector2(450,245), Vector2(385,480),
		Vector2(635,680), Vector2(875,645), Vector2(1060,920), Vector2(1380,1010), Vector2(1620,1060)],
	[Vector2.ZERO, Vector2(270,-25), Vector2(445,-218), Vector2(685,-285),
		Vector2(905,-180), Vector2(1160,-218), Vector2(1395,-20), Vector2(1650,105),
		Vector2(1915,84), Vector2(2230,57), Vector2(2520,35)]
]
const STAGE_RESTS = [Vector2.ZERO,Vector2(570,-490),Vector2(635,680),Vector2(905,-180)]
const STAGE_ARENAS = [Vector2.ZERO,Vector2(1400,-1060),Vector2(1380,1010),Vector2(2230,57)]
const MARKERS = [
	[START, Color("a7decc")], [ENTRANCE, Color("e3dfce")], [FORK, Color("e3dfce")],
	[CHAMBER, Color("e3dfce")], [ELITE_ENTRY, Color("e3dfce")], [ELITE_EXIT, Color("e3dfce")],
	[ORE, Color("eac578")], [MERGE, Color("a7decc")]
]

var stage = 0
var corridor_segments: Array[Dictionary] = []
var vein_remaining = PackedInt32Array()
var vein_approaches = PackedVector2Array()
var open_shortcuts = PackedByteArray([0, 0])
var shortcut_revision = 0

func _init(chapter: int = 0):
	stage = chapter
	if stage > 0: return
	for route in ROUTES:
		var points: Array = route[1]
		var width: float = route[0]
		for i in range(1, points.size()):
			var from: Vector2 = points[i-1]
			var to: Vector2 = points[i]
			corridor_segments.append({"from": from, "to": to, "width": width,
				"bounds": Rect2(from, Vector2.ZERO).expand(to).grow(width + 4.0)})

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
	if stage == 0: return PLAN_BOUNDS
	var bounds = Rect2(STAGE_ROUTES[stage][0], Vector2.ZERO)
	for at in STAGE_ROUTES[stage]: bounds = bounds.expand(at)
	return bounds.grow(445.0)

func map_position(point: Vector2) -> Vector2:
	return plan(point) if stage == 0 else point

func map_to_world(point: Vector2) -> Vector2:
	return world(point) if stage == 0 else point

func map_routes() -> Array:
	if stage == 0: return ROUTES
	return [[128.0,STAGE_ROUTES[stage]]]

func shop_positions() -> PackedVector2Array:
	if stage == 0: return PackedVector2Array([world(MID_SHOP), world(LATE_SHOP)])
	return PackedVector2Array([STAGE_RESTS[stage] + Vector2(-104, -114)])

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
		for route_index in ROUTES.size():
			if route_index == DRAIN_ROUTE: continue
			var route: Array = ROUTES[route_index]
			var points: Array = route[1]
			var width: float = float(route[0]) * SCALE
			for i in range(1, points.size()):
				var door = route_index - 6 if route_index in [6, 7] else -1
				_append_swarm_leg(passages, world(points[i - 1]), world(points[i]), width, door)
				passages[-1].opens_at = SWARM_RELEASE_TIMES[route_index]
		var arena = world(ARENA)
		_append_swarm_leg(passages, arena + Vector2(-28,-275), arena + Vector2(-30,-60), 88.0)
		_append_swarm_leg(passages, arena + Vector2(90,268), arena + Vector2(54,65), 88.0)
	else:
		var points: Array = STAGE_ROUTES[stage]
		for i in range(1, points.size()):
			_append_swarm_leg(passages, points[i - 1], points[i], 98.0)
		for room in [STAGE_RESTS[stage], STAGE_ARENAS[stage]]:
			for offset in SWARM_CHAMBER_MOUTHS[stage - 1]:
				_append_swarm_leg(passages, room + Vector2(offset), room + Vector2(offset) * .25, 88.0)
	return passages

func _append_swarm_leg(passages: Array[Dictionary], from: Vector2, to: Vector2, width: float, shortcut: int = -1):
	passages.append({"id": passages.size(), "center": from.lerp(to, .5), "axis": from.direction_to(to),
		"half_length": from.distance_to(to) * .5, "width": width, "shortcut": shortcut})

func map_markers() -> Array:
	if stage == 0: return MARKERS
	return [
		[Vector2.ZERO, Color("a7decc")],
		[STAGE_RESTS[stage], Color("e3dfce")]
	]

func wide_swarm_room(point: Vector2) -> bool:
	if stage > 0: return true
	for room in SWARM_HALLS:
		if point.distance_squared_to(world(room)) < 570.0 * 570.0: return true
	return false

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

func original_solid(cell: Vector2i) -> bool:
	if stage > 0: return _stage_solid(cell)
	var point = cell_point(cell)
	if _shortcut_rock(point): return true
	for pillar in PILLARS:
		if ((point - Vector2(pillar[0])) / Vector2(pillar[1])).length_squared() < 1.0: return true
	var rough = float(noise_id(cell, 193) % 9) - 4.0
	for room in ROOMS:
		var center: Vector2 = room[0]
		var radii: Vector2 = room[1]
		if ((point - center) / (radii + Vector2.ONE * rough)).length_squared() < 1.0: return false
	for segment in corridor_segments:
		if Rect2(segment.bounds).has_point(point) and segment_distance(point, segment.from, segment.to) < float(segment.width) + rough: return false
	return true

func _stage_solid(cell: Vector2i) -> bool:
	var point = (Vector2(cell) + Vector2.ONE * .5) * CELL
	var rough = float(noise_id(cell, 193) % 15) - 7.0
	if (point / Vector2(300,235)).length_squared() < 1.0: return false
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
		var point = (Vector2(cell) + Vector2.ONE * .5) * CELL - STAGE_RESTS[stage]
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
