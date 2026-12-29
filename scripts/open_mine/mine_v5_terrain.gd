extends "res://scripts/open_mine/mine_terrain.gd"

const COMPACT_BOUNDS := Rect2(-3200, -2400, 6400, 4800)
const RING_LIMITS := [1100.0, 2100.0, 3100.0]
const FIRST_SEAM := Vector2(490, 289)
const DEEP_SHAFT := Vector2(2524, -1578)
const SHAFT_PLUG := Rect2(DEEP_SHAFT - Vector2(62,51), Vector2(124,102))
const DEEP_RING := Vector2(2075.0, 2198.0)
enum ExcavationLock { NONE, WHITE_SHELL, DEEP_CRYSTAL, SHAFT }
const FIXED := [
	["molt_first", "古代遗蜕 · 铜脉尽头", "molt", Vector2(805, 415), Vector2(123, 100), 0],
	["molt_bone", "古代遗蜕 · 骨刃窖", "molt", Vector2(1375, 465), Vector2(135, 108), 0],
	["molt_toxin", "古代遗蜕 · 酸蚀石台", "molt", Vector2(475, 1505), Vector2(140, 116), 1],
	["molt_brood", "古代遗蜕 · 虫纹石台", "molt", Vector2(-1245, -1175), Vector2(140, 118), 1],
	["crystal_near", "警报晶洞 · 断轨北侧", "crystal", Vector2(890, -810), Vector2(165, 132), 0],
	["crystal_mid", "警报晶洞 · 西南矿带", "crystal", Vector2(-1240, 1035), Vector2(175, 138), 1],
	["crystal_outer", "警报晶洞 · 深铜夹层", "crystal", Vector2(-2420, -230), Vector2(182, 145), 1],
	["nest_west", "西口酸甲虫巢", "nest", Vector2(-842, 205), Vector2(177, 139), 0],
	["nest_outer", "裂齿重甲巢", "nest", Vector2(-1910, -1515), Vector2(200, 158), 1],
	["drill_mid", "失落钻机 · 东坡", "drill", Vector2(1735, 1030), Vector2(164, 135), 1],
	["drill_outer", "失落钻机 · 外轨", "drill", Vector2(2580, 565), Vector2(170, 140), 1],
	["station_mid", "断轨矿站", "station", Vector2(1510, -395), Vector2(237, 132), 0],
	["station_outer", "外环中转站", "station", Vector2(2315, -685), Vector2(243, 146), 0],
	["jaw_den", "铁颚冲锋兽巢穴", "den", Vector2(2360, -1550), Vector2(286, 219), 1]
]
const EXTRA := [
	["molt_extra", "古代遗蜕 · 夹层", "molt", Vector2(-510, 1715), Vector2(123, 105), 0],
	["crystal_extra", "警报晶洞 · 北壁", "crystal", Vector2(290, -1700), Vector2(165, 130), 1],
	["nest_extra", "伏地虫巢", "nest", Vector2(-1840, 1585), Vector2(172, 140), 1]
]
const RIFT_FIXED := [
	["molt_storm", "古代遗蜕 · 雷石龛", "molt", Vector2(780,-400), Vector2(127,112), 1],
	["molt_edge", "古代遗蜕 · 双螯岩室", "molt", Vector2(1360,625), Vector2(146,121), 1],
	["molt_tide", "古代遗蜕 · 暗流涡口", "molt", Vector2(-2340,790), Vector2(152,131), 2],
	["molt_light", "古代遗蜕 · 白曜岩室", "molt", Vector2(2130,1290), Vector2(150,118), 2],
	["crystal_key", "裂谷浅晶洞", "crystal", Vector2(770,560), Vector2(169,134), 1],
	["crystal_cache", "回声晶窖", "crystal", Vector2(-1150,-1000), Vector2(169,136), 1],
	["crystal_core", "招财大晶核洞", "crystal", Vector2(2570,20), Vector2(192,147), 2],
	["nest_web", "裂谷织丝巢", "nest", Vector2(-964,220), Vector2(166,141), 1],
	["nest_deep", "深晶重甲巢", "nest", Vector2(-2435,-570), Vector2(183,144), 2],
	["drill_mid", "失落钻机 · 裂谷东坡", "drill", Vector2(1765,930), Vector2(145,114), 1],
	["drill_outer", "失落钻机 · 裂谷外轨", "drill", Vector2(2826,684), Vector2(152,123), 2],
	["station_mid", "白晶矿站", "station", Vector2(1510,-395), Vector2(229,133), 0],
	["station_outer", "深层中转站", "station", Vector2(2315,-685), Vector2(237,134), 2],
	["queen_den", "巢母育卵者巢穴", "den", Vector2(2310,-1575), Vector2(292,224), 2]
]
const RIFT_EXTRA := [
	["molt_rift_extra", "古代遗蜕 · 夜光夹层", "molt", Vector2(-380,1685), Vector2(124,103), 1],
	["crystal_rift_extra", "深北警报晶洞", "crystal", Vector2(200,-1720), Vector2(161,120), 1],
	["nest_rift_extra", "斜谷追尾巢", "nest", Vector2(-1485,1660), Vector2(152,111), 2]
]

signal crystal_cut(site_id: String)

var seals := {}
var rich_walls := {}
var alarm_faces := {}
var cut_crystals := {}
var signals: Array[Dictionary] = []
var chapters := false
var shaft_unlocked := false
var p1_rules := false

func _init(seed_hint: int, floor_index := 0, chapter_playtest := false, build_layout := true):
	super(floor_index, seed_hint & 0x7fffffff)
	chapters = chapter_playtest
	if build_layout: _build_layout(floor_index)

func _build_layout(which: int):
	bounds = COMPACT_BOUNDS
	geology.seed = layout_seed & 0x7fffffff
	sites.append({"id":"camp", "title":"白晶裂谷前哨" if which == 1 else "井口营地", "pos":CAMP, "kind":"camp"})
	_add_room(CAMP, Vector2(275, 207))
	_add_path(Vector2(88, 55), Vector2(410, 244), 65)
	_add_path(Vector2(-100, 42), Vector2(-505, 133), 68)
	_add_vein(Vector2(405, 234), Vector2(695, 385), 72)
	_add_vein(Vector2(673, 484), Vector2(1040, 569), 60)
	signals.append({"id":"seam_first", "pos":FIRST_SEAM, "group":"ore"})
	rail_points = PackedVector2Array([Vector2(15,-25), Vector2(483,-123), Vector2(645,-180),
		Vector2(1125,-295), Vector2(1510,-395), Vector2(1760,-485), Vector2(1955,-562), Vector2(2315,-685)])
	for i in range(1, rail_points.size()):
		if i in [2, 6]: continue
		_add_path(rail_points[i - 1], rail_points[i], 73)
	_add_vein(Vector2(1000,-352), Vector2(1445,-540), 69)
	_add_vein(Vector2(1890,-486), Vector2(2172,-756), 91)
	for row in (RIFT_FIXED if which == 1 else FIXED): _place_site(row, Vector2.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed + which * 9973
	var extra := RIFT_EXTRA.duplicate() if which == 1 else EXTRA.duplicate()
	for index in rng.randi_range(0, 2):
		var row: Array = extra.pop_at(rng.randi_range(0, extra.size() - 1))
		_place_site(row, Vector2(rng.randi_range(-108, 108), rng.randi_range(-90, 90)))
	if chapters:
		for id: String in ["drill_mid","drill_outer"]:
			var drill := site_by_id(id)
			var station := site_by_id("station_mid" if id == "drill_mid" else "station_outer")
			var axis := Vector2(drill.pos).direction_to(station.pos)
			var room_reach := _edge_reach(drill.extent, axis)
			var mouth: Vector2 = drill.pos + axis * (room_reach + 123.0)
			_add_path(mouth, station.pos, 56.0)
			drill.shortcut = PackedVector2Array([drill.pos + axis * (room_reach - 57.0), mouth + axis * 36.0])

func _edge_reach(extent: Vector2, axis: Vector2) -> float:
	return minf(extent.x / maxf(absf(axis.x), .001), extent.y / maxf(absf(axis.y), .001))

func den_site() -> Dictionary:
	return site_by_id("queen_den" if district == 1 else "jaw_den")

func _place_site(row: Array, offset: Vector2):
	var at: Vector2 = row[3] + offset
	var extent: Vector2 = row[4]
	var kind: String = row[2]
	var site := {"id":row[0], "title":row[1], "kind":kind, "pos":at, "extent":extent, "acid":row[5]}
	sites.append(site)
	_add_room(at, extent)
	var group := "ore" if kind == "crystal" else ("nest" if kind in ["nest", "den"] else "gear")
	signals.append({"id":site.id, "pos":at, "group":group})
	if kind != "station" or site.acid > 0:
		# The solid rectangular collar is imposed after room/rail generation.
		# The larger ellipses and any future seeded path cannot puncture it.
		var inner := Rect2(at - extent, extent * 2.0).grow(26.0)
		var outer := inner.grow(134.0 if kind == "den" else 62.0)
		_index_shape(seals, outer, [outer, inner, site.acid])
	if kind == "crystal":
		var chamber := Rect2(at - extent, extent * 2.0)
		var wall := chamber.grow(83.0)
		_index_shape(rich_walls, wall, [wall])
		_index_shape(alarm_faces, wall, [wall, site.id])
		_habitat(at, "crystal_alarm", site.id)
	elif kind == "nest":
		var habitat_kind := "acid" if site.id == "nest_west" else ("web_nest" if site.id == "nest_web" else "elite_nest")
		_habitat(at, habitat_kind, site.id)

func _seal_level(cell: Vector2i) -> int:
	var p := cell_center(cell)
	if district == 1 and p.length_squared() >= DEEP_RING.x ** 2 and p.length_squared() < DEEP_RING.y ** 2: return 3
	for band: Array in seals.get(chunk_id(cell), []):
		if band[0].has_point(p) and not band[1].has_point(p): return int(band[2]) + 1
	return 0

func excavation_lock(cell: Vector2i) -> ExcavationLock:
	if chapters and district == 0 and not shaft_unlocked and SHAFT_PLUG.has_point(cell_center(cell)):
		return ExcavationLock.SHAFT
	var required := _seal_level(cell) - 1
	if required <= acid_rank: return ExcavationLock.NONE
	return ExcavationLock.DEEP_CRYSTAL if required == 2 else ExcavationLock.WHITE_SHELL

func can_excavate(cell: Vector2i) -> bool:
	return super.can_excavate(cell) and excavation_lock(cell) == ExcavationLock.NONE

func original_solid(cell: Vector2i) -> bool:
	if _seal_level(cell) > 0: return true
	var point := cell_center(cell)
	if district == 0 and chapters and SHAFT_PLUG.has_point(point): return true
	if _den_pillar(point): return true
	return super.original_solid(cell)

func _den_pillar(point: Vector2) -> bool:
	if district == 0:
		return point.distance_squared_to(Vector2(2236,-1522)) < 22.0 ** 2 \
			or point.distance_squared_to(Vector2(2404,-1450)) < 26.0 ** 2
	return point.distance_squared_to(Vector2(2210,-1540)) < 24.0 ** 2 \
		or point.distance_squared_to(Vector2(2384,-1460)) < 27.0 ** 2

func hard_rock(cell: Vector2i) -> bool:
	if _seal_level(cell) > 1: return true
	var point := cell_center(cell)
	if chapters and _den_pillar(point): return false
	var radius := point.length()
	var threshold := .24 if radius < RING_LIMITS[1] else -.1
	return radius > RING_LIMITS[0] and geology.get_noise_2d(point.x,point.y) > threshold - float(district) * .16

func _ordinary_rock(cell: Vector2i) -> bool:
	return can_excavate(cell) and _seal_level(cell) == 0 and not hard_rock(cell) \
		and (district != 0 or not SHAFT_PLUG.has_point(cell_center(cell)))

func open_drill_shortcut(site: Dictionary):
	var line: PackedVector2Array = site.shortcut
	var cuts := {}
	var grains: Array[Vector2] = []
	var steps := ceili(line[0].distance_to(line[1]) / 26.0)
	for i in steps + 1: _collect_grains(line[0].lerp(line[1],float(i)/steps),56.0,cuts,grains)
	_finish_machine_cut(cuts, grains, site.pos, line[0].direction_to(line[1]), "drill")

func crack_charge_wall(hit: Dictionary, axis: Vector2, radius: float):
	var normal: Vector2 = hit.normal
	var surface: Vector2 = hit.position - normal * radius
	var cuts := {}
	var grains: Array[Vector2] = []
	_collect_grains(surface + axis * 20.0, 68.0, cuts, grains, Vector2.ZERO, _ordinary_rock)
	_finish_machine_cut(cuts, grains, surface, axis, "boss")

func _finish_machine_cut(cuts: Dictionary, grains: Array[Vector2], point: Vector2, axis: Vector2, source: String):
	if cuts.is_empty(): return
	mining_surface = point
	mining_normal = -axis
	bite_serial += 1
	_apply_grains(cuts, point, source)
	_scatter_chips(grains, 18)

func original_ore(cell: Vector2i) -> int:
	var p := cell_center(cell)
	if bounds.has_point(p):
		for shape: Array in rich_walls.get(chunk_id(cell), []):
			if shape[0].has_point(p): return 3
	return super.original_ore(cell)

func mining_yield(cell: Vector2i, requested: int) -> int:
	# Rich wall cells pay when the actual center grain breaks, once per cell.
	if original_ore(cell) == 3: return 2
	if p1_rules and district == 0 and cell_center(cell).distance_squared_to(FIRST_SEAM) <= 92.0 ** 2: return 2
	var nuggets := super.mining_yield(cell, requested)
	return nuggets * 2 if cell_center(cell).distance_squared_to(FIRST_SEAM) < 126.0 ** 2 else nuggets

func rock_tier(cell: Vector2i) -> int:
	if p1_rules: return maxi(0, _seal_level(cell) - 1)
	return maxi(super.rock_tier(cell), _seal_level(cell) - 1)

func sonar_ore_cells(point: Dictionary) -> Array:
	if point.has("cells"): return point.cells
	var cells: Array[Vector2i] = []
	if point.id != "seam_first": return cells
	var center := Vector2i((Vector2(point.pos)/CELL).floor())
	var reach := ceili(105.0/CELL)
	for y in range(-reach,reach+1):
		for x in range(-reach,reach+1):
			var cell := center + Vector2i(x,y)
			if cell_center(cell).distance_squared_to(point.pos) <= 105.0**2: cells.append(cell)
	return cells

func sonar_ore_position(cell: Vector2i) -> Vector2:
	# The mining payout is tied to the center grain of the warped rock cell.
	var corners := PackedVector2Array([vertex(cell), vertex(cell + Vector2i.RIGHT),
		vertex(cell + Vector2i.ONE), vertex(cell + Vector2i.DOWN)])
	return project_contour(Vector2(.5, .5), corners)

func sonar_ore_available(cell: Vector2i) -> bool:
	if not bounds.has_point(cell_center(cell)) or not can_excavate(cell) or not solid(cell): return false
	var data := chunk_at(chunk_id(cell))
	return not data.paid.has(cell_index(cell)) and ore(cell) > 0 and mining_yield(cell, 1) > 0 \
		and wall_blocked(sonar_ore_position(cell))

func _apply_grains(cuts: Dictionary, point: Vector2, source := "world"):
	super._apply_grains(cuts, point, source)
	if p1_rules and source not in ["bite","blast"]: return
	for cell: Vector2i in cuts:
		var p := cell_center(cell)
		for face: Array in alarm_faces.get(chunk_id(cell), []):
			if not cut_crystals.has(face[1]) and face[0].has_point(p):
				cut_crystals[face[1]] = true
				crystal_cut.emit(face[1])
