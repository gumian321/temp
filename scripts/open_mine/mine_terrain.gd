extends "res://scripts/cave_world.gd"

const MAP_NAMES := ["旧铜矿", "白晶裂谷"]
const BOUNDS := [Rect2(-6912, -5760, 18432, 13056), Rect2(-3264, -2880, 9408, 6720)]
const POCKET := 1152
const SURVEY := 96
const SIGHT_RADIUS := 396.0
const GRAINS := ContourMesh.SUBDIVISIONS
const GRAIN_STEP := CELL / GRAINS
const GRAIN_STRIDE := GRAINS + 1
const CENTER_GRAIN := 1 << ((GRAIN_STRIDE * GRAIN_STRIDE) >> 1)
const CHIP_LIFE := .40
enum Stratum { EARTH, CHALK, COPPER, CRYSTAL }
const CHIP_COLORS := [Color("#bb9673"), Color("#ced3bd"), Color("#f1a364"), Color("#a4e2d7")]
const CAMP := Vector2.ZERO
const STATION := Vector2(3240, -1008)
const LOWER_STATION := Vector2(2784, 1368)
const LANDING := Vector2(336, 0)
const SHAFT := Vector2(6552, -1824)
const PUMP := SHAFT + Vector2(100,120)
const PUMP_FACE := PUMP + Vector2(140,322)
const RIFT_GUARD := Vector2(2424,-104)
const PLACES := [
	[
		["camp", "井口营地", CAMP, "camp"],
		["nest", "酸甲虫巢", Vector2(-1008, 240), "nest"],
		["locker", "塌方工具库", Vector2(1176, 528), "tools"],
		["station", "断轨矿站", STATION, "station"],
		["shaft", "通往白晶裂谷的废井", SHAFT, "shaft"],
		["vault", "白壳宝库", Vector2(-2496, -1848), "vault"],
		["ossuary", "巨蜕骨床", Vector2(-4656, 3408), "nest"],
		["smelter", "北坡熔炉", Vector2(3360, -4176), "vault"],
		["sump", "沉砂货场", Vector2(8376, 4320), "tools"],
	],
	[
		["camp", "裂谷前哨", CAMP, "camp"],
		["shaft", "返回旧铜矿的吊井", LANDING, "shaft"],
		["locker", "遗落的钻架", Vector2(816, -792), "tools"],
		["nest", "裂隙虫床", Vector2(-1080, 744), "nest"],
		["station", "深层中转站", LOWER_STATION, "station"],
		["vault", "晶心洞", Vector2(2064, -1440), "crystal"],
		["seam", "镜晶窖", Vector2(4344, 2184), "crystal"],
	]
]

var district: int
var layout_seed: int
var bounds: Rect2
var sites: Array[Dictionary] = []
var habitats: Array[Dictionary] = []
var rail_points := PackedVector2Array()
var rooms_by_chunk := {}
var paths_by_chunk := {}
var ore_by_chunk := {}
var geology := FastNoiseLite.new()
var drill_rank := 0
var acid_rank := 0
var fast_bites := false
var drill_upgrade := 0
var blast_upgrade := 1
var chips: Array[Dictionary] = []
var chip_clock := 0.0
var bite_stratum := Stratum.EARTH
var workfaces: Array[Vector2] = []
var bite_rate := 1.0
var bite_depth := 1.0
var bite_paused := false
var mining_ink := 0.0
var mining_ink_cell := Vector2i.MAX
var excavation_listener := Callable()
var ore_yield_modifier := Callable()

func next_workface(depot: Vector2, shift: int) -> Dictionary:
	var reel := 8 + shift % 5
	var fallback := depot
	for offset in 24:
		var axis := Vector2.from_angle((shift * 7 + offset) * TAU / 24.0)
		var at := (depot + axis * (reel - 2) * SURVEY).snapped(Vector2.ONE * CELL) + Vector2.ONE * CELL * .5
		fallback = at
		var cell := Vector2i((at / CELL).floor())
		if solid(cell) and not workfaces.has(at): return {"pos":at,"wire":reel}
	return {"pos":fallback,"wire":reel}

func expose_workface(at: Vector2):
	if workfaces.has(at): return
	workfaces.append(at)
	_add_vein(at - Vector2(85,40), at + Vector2(105,110), 68)
	ore_clearance.clear()
	var center := Vector2i((at / CELL).floor())
	_refresh_work_area(Rect2i(center-Vector2i(9,9),Vector2i(19,19)),at)

func drain_pump():
	var center := PUMP_FACE - Vector2(35,85)
	var area := Rect2i(Vector2i(((PUMP-Vector2(74,65))/CELL).floor()), Vector2i(16,18))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cell := Vector2i(x,y)
			var at := (Vector2(cell)+Vector2.ONE*.5)*CELL
			if segment_distance(at,PUMP,center) > 47 and ((at-center)/Vector2(98,74)).length_squared() > 1: continue
			var chunk := chunk_at(chunk_id(cell))
			var index := cell_index(cell)
			if not chunk.solid[index]: continue
			chunk.solid[index] = 0
			chunk.damage.erase(index)
			chunk.version += 1
			chunk.damage_version += 1
	_refresh_work_area(area,PUMP)

func _refresh_work_area(area: Rect2i, at: Vector2):
	var low := Vector2i((Vector2(area.position-Vector2i.ONE)/DRAW_PATCH).floor())
	var high := Vector2i((Vector2(area.end+Vector2i.ONE)/DRAW_PATCH).floor())
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var patch := Vector2i(x,y)
			patch_versions[patch] = int(patch_versions.get(patch,0))+1
	for cell in geometry.keys():
		if area.grow(1).has_point(cell): geometry.erase(cell)
	invalidate_excavation(area,at)

func workface_at(at: Vector2) -> Vector2:
	var closest := Vector2.INF
	var reach := 165.0 ** 2
	for face in workfaces:
		var distance := at.distance_squared_to(face)
		if distance < reach:
			closest = face
			reach = distance
	return closest

func _init(which: int = 0, seed_hint: int = -1):
	district = which
	layout_seed = seed_hint
	bounds = BOUNDS[clampi(which,0,BOUNDS.size()-1)]
	geology.seed = 98573 + which * 733
	geology.frequency = .00087
	geology.fractal_octaves = 2
	if seed_hint == -1: _build_layout(which)

func _build_layout(which: int):
	for row in PLACES[which]:
		var site := {"id": row[0], "title": row[1], "pos": row[2], "kind": row[3]}
		sites.append(site)
		var size := Vector2(305, 215)
		if site.kind in ["vault", "crystal", "tools"]: size = Vector2(150, 115)
		_add_room(site.pos, size)
		if site.kind == "nest": _habitat(site.pos, "acid", site.id)
		elif site.kind in ["vault", "crystal"]: _habitat(site.pos, "guard", site.id)
	_build_pockets()
	if which == 0:
		rail_points = PackedVector2Array([Vector2(60,-36), Vector2(600,-84), Vector2(1464,-408), Vector2(2256,-480), STATION, Vector2(4200,-1152), Vector2(5304,-1656), SHAFT])
		_add_path(Vector2(-158,68), Vector2(-760,230), 73)
		_add_path(Vector2(114,65), Vector2(302,220), 69)
		_add_vein(Vector2(246,160), Vector2(550,350), 82)
		_add_vein(Vector2(610,369), Vector2(1020,495), 74)
	else:
		_add_room(RIFT_GUARD,Vector2(134,103))
		_add_path(RIFT_GUARD-Vector2(38,168),RIFT_GUARD+Vector2(46,170),62)
		rail_points = PackedVector2Array([LANDING, Vector2(120,50), Vector2(-48,24), Vector2(-528,312)])
		_add_path(CAMP, LANDING, 90)
		_add_vein(Vector2(230,-120), Vector2(502,-407), 78)
	for i in range(1,rail_points.size()):
		var from := rail_points[i-1]
		var to := rail_points[i]
		# A collapsed section leaves two real rail ends for the player to reconnect.
		if i == 2 or i == 5:
			_add_path(from, from.lerp(to,.42), 76)
			_add_path(from.lerp(to,.64), to, 78)
		else: _add_path(from, to, 76)

func site_by_id(key: String) -> Dictionary:
	for site in sites:
		if site.id == key: return site
	return {}

func _build_pockets():
	var low := Vector2i((bounds.position / POCKET).ceil())
	var high := Vector2i((bounds.end / POCKET).floor())
	var centers := {}
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var key := Vector2i(x, y)
			var n := int(noise_id(key, 423 + district))
			var p := Vector2(key * POCKET) + Vector2(n % 391 - 195, (n / 401) % 359 - 179)
			if not bounds.grow(-260).has_point(p): continue
			centers[key] = p
			var near_site := false
			for site in sites:
				if p.distance_squared_to(site.pos) < 570.0 ** 2:
					near_site = true
					break
			if near_site: continue
			_add_room(p, Vector2(235 + n % 150, 166 + (n / 13) % 135))
			var axis := Vector2.from_angle(n % 181 * PI / 180.0)
			_add_vein(p + axis * 170.0, p + axis * 420.0, 56 + n % 36)
			var tag := "%d_%d" % [x, y]
			if n % 5 < 3:
				_habitat(p, ["foragers", "acid", "sentries"][n % 3], tag)
			if n % 4 == 0:
				sites.append({"id":"cache_" + tag, "title":"埋藏的货箱", "kind":"cargo", "pos":p + Vector2(66,24)})
	for key: Vector2i in centers:
		var n := int(noise_id(key, 281 + district))
		for step: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
			if not centers.has(key + step) or (n + step.y * 7) % 4 == 0: continue
			var a: Vector2 = centers[key]
			var b: Vector2 = centers[key + step]
			if a.distance_to(CAMP) < 700 or b.distance_to(CAMP) < 700: continue
			var bend := a.lerp(b,.49) + a.direction_to(b).orthogonal() * (n % 260 - 130)
			_add_path(a, bend, 62 + n % 42)
			_add_path(bend, b, 62 + n % 42)

func _habitat(at: Vector2, kind: String, key: String):
	habitats.append({"id": key, "pos": at, "kind": kind})

func _index_shape(index: Dictionary, area: Rect2, shape: Array):
	var low := Vector2i((area.position / (CELL * CHUNK)).floor())
	var high := Vector2i((area.end / (CELL * CHUNK)).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var key := Vector2i(x,y)
			if not index.has(key): index[key] = []
			index[key].append(shape)

func _add_room(at: Vector2, extent: Vector2):
	_index_shape(rooms_by_chunk, Rect2(at - extent, extent * 2).grow(32), [at, extent])

func _add_path(a: Vector2, b: Vector2, width: float):
	_index_shape(paths_by_chunk, Rect2(a, Vector2.ZERO).expand(b).grow(width+32), [a,b,width])

func _add_vein(a: Vector2, b: Vector2, width: float):
	_index_shape(ore_by_chunk, Rect2(a, Vector2.ZERO).expand(b).grow(width+20), [a,b,width])

func nearby(_area: Rect2) -> Array:
	return []

func chamber_candidates(point: Vector2, _radius: float) -> Array[Vector2]:
	# Resume beside the same rock face when a saved head just overlaps its contour.
	# The parent tests these offsets for collision before searching its wider rings.
	var candidates: Array[Vector2] = []
	for distance in [GRAIN_STEP, CELL*.5, float(CELL)]:
		for i in 12:
			candidates.append(point + Vector2.from_angle(TAU*i/12.0)*distance)
	return candidates

func can_excavate(cell: Vector2i) -> bool:
	return bounds.has_point(cell_center(cell))

func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(.5,.5)) * CELL

func original_solid(cell: Vector2i) -> bool:
	var p := cell_center(cell)
	if not bounds.has_point(p): return true
	var key := chunk_id(cell)
	var ripple := sin(p.x * .012 + p.y * .009) * 14.0 + sin(p.y * .023) * 9.0
	for room: Array in rooms_by_chunk.get(key, []):
		if ((p - Vector2(room[0])) / (Vector2(room[1]) + Vector2.ONE * ripple)).length_squared() < 1.0: return false
	for path: Array in paths_by_chunk.get(key, []):
		if segment_distance(p, path[0], path[1]) < path[2] + ripple: return false
	return true

func original_ore(cell: Vector2i) -> int:
	var p := cell_center(cell)
	if not bounds.has_point(p): return 0
	for vein: Array in ore_by_chunk.get(chunk_id(cell), []):
		if segment_distance(p, vein[0], vein[1]) < vein[2] + sin(p.x*.037)*14:
			return 2 if district == 0 else 3
	# Small independent seams make even an uncharted crosscut worth inspecting.
	var coarse := Vector2i((Vector2(cell)/13.0).floor())
	var n := int(noise_id(coarse, 961 + district))
	if n % 7 != 0: return 0
	var offset := Vector2(posmod(cell.x,13) - (3+n%7), posmod(cell.y,13) - (3+(n/11)%7))
	return 1 + district if offset.length_squared() < 7 else 0

func hard_rock(cell: Vector2i) -> bool:
	var p := (Vector2(cell) + Vector2(.5,.5)) * CELL
	if district == 0 and p.distance_squared_to(Vector2(-2496,-1848)) < 430.0 ** 2: return true
	return geology.get_noise_2d(p.x,p.y) > (.14 if district == 0 else -.03)

func durability(cell: Vector2i) -> int:
	if hard_rock(cell): return 8
	return 4 if original_ore(cell) > 0 else 2

func mining_yield(cell: Vector2i, _requested: int) -> int:
	# A broad seam is visible along its whole length. Only its richer cells contain
	# a recoverable nugget, and partial bites never pay for that nugget twice.
	if noise_id(cell,307) % 3 != 0 and not workface_at((Vector2(cell)+Vector2.ONE*.5)*CELL).is_finite(): return 0
	return 1 if not chunk_at(chunk_id(cell)).paid.has(cell_index(cell)) else 0

func bite_damage(cell: Vector2i, strong: bool) -> int:
	var damage := 2 if strong else 1
	if fast_bites: damage += 1
	if drill_rank > 0: damage += mini(drill_rank, 3)
	if acid_rank > 0 and hard_rock(cell): damage += 3 + mini(acid_rank, 3)
	return damage

func reset_cave(active: bool, world_seed: int = 20261020):
	super.reset_cave(active, world_seed)
	chips.clear()
	chip_clock = 0.0

func solid(cell: Vector2i) -> bool:
	var data := chunk_at(chunk_id(cell))
	var index := cell_index(cell)
	if data.solid[index] == 0: return false
	return not data.has("grain_cuts") or (int(data.grain_cuts.get(index, 0)) & CENTER_GRAIN) == 0

func _contour_template(mask: int, cell: Vector2i) -> Dictionary:
	var data: Dictionary = chunks[chunk_id(cell)]
	if data.has("grain_cuts"):
		var cuts: int = data.grain_cuts.get(cell_index(cell), 0)
		if cuts: return ContourMesh.excavated_template(mask, cell, seed_value, cuts)
	return super._contour_template(mask, cell)

func _begin_dig(point: Vector2, intent: Vector2, facing: Vector2, radius: float, dt: float) -> Dictionary:
	chip_clock += maxf(dt, 0.0)
	while not chips.is_empty() and chip_clock - chips.front().born >= CHIP_LIFE: chips.pop_front()
	bite_timer = maxf(-dt, bite_timer - dt)
	if bite_paused:
		mining_active = false
		return {}
	return _mining_contact(point, intent, facing, radius, dt)

func dig(point: Vector2, intent: Vector2, facing: Vector2, radius: float, dt: float, strong: bool = false):
	var hit := _begin_dig(point, intent, facing, radius, dt)
	if hit.is_empty(): return
	var cell: Vector2i = hit.cell
	if cell != mining_ink_cell:
		mining_ink = 0.0
		mining_ink_cell = cell
	if bite_timer > 0.0: return
	var data := chunk_at(chunk_id(cell))
	# A half-cracked wall from a previous save still takes less work at this face.
	var strength := maxi(1, durability(cell) - int(data.damage.get(cell_index(cell), 0)))
	var resistance := float(strength) / bite_damage(cell, strong)
	var depth := 4.0 + 14.0 / (1.0 + .65 * resistance)
	if drill_upgrade > 0 and not hard_rock(cell): depth += 5.0 * drill_upgrade
	var center := Vector2(hit.position) + intent.normalized() * depth * bite_depth
	var cuts := {}
	var grains: Array[Vector2] = []
	_collect_grains(center, radius + GRAIN_STEP, cuts, grains)
	if grains.is_empty(): return
	var interval := .044 + .012 * resistance
	bite_timer += interval * ([.8,.64,.42][drill_upgrade] if fast_bites else 1.0) / bite_rate
	bite_serial += 1
	bite_stratum = _stratum(cell)
	mining_point = mining_surface
	_apply_grains(cuts, point, "bite")
	if excavation_listener.is_valid():
		var cut: int = data.grain_cuts.get(cell_index(cell), 0) if data.has("grain_cuts") else 0
		mining_ink = 0.0
		if (cut & CENTER_GRAIN) == 0:
			var removed := 0
			while cut != 0:
				cut &= cut - 1
				removed += 1
			mining_ink = clampf(removed / 11.0, 0.0, 1.0)
	_scatter_chips(grains)

func dash_excavate(point: Vector2, axis: Vector2, radius: float, travel: float) -> Vector2:
	var hit := wall_hit(point, point + axis * (travel + 3.0), radius)
	if hit.is_empty() or Vector2(hit.normal).dot(axis) >= -0.28 or not can_excavate(hit.cell): return Vector2.INF
	var surface := Vector2(hit.position) - Vector2(hit.normal) * radius
	var cuts := {}
	var grains: Array[Vector2] = []
	_collect_grains(surface - axis * 43.0, 151.0 if blast_upgrade < 2 else 198.0, cuts, grains, axis)
	if grains.is_empty(): return Vector2.INF
	mining_active = true
	mining_ink = 0.0
	mining_surface = surface
	mining_point = surface
	mining_normal = hit.normal
	bite_stratum = _stratum(hit.cell)
	bite_serial += 1
	_apply_grains(cuts, point, "blast")
	_scatter_chips(grains, 18)
	return surface

func _collect_grains(center: Vector2, radius: float, cuts: Dictionary, grains: Array[Vector2], axis := Vector2.ZERO,
		rock_filter := Callable()):
	# The rounded jaw cuts only rock overlapping its next footprint. A grazing
	# cheek therefore shaves a corner while a head-on push makes a body-wide bore.
	var reach := Vector2.ONE * (radius + 5.0)
	var low := Vector2i(((center - reach) / CELL).floor())
	var high := Vector2i(((center + reach) / CELL).floor())
	var interior := bounds.grow(-GRAIN_STEP * .5)
	var fan := not axis.is_zero_approx()
	for cy in range(low.y, high.y + 1):
		for cx in range(low.x, high.x + 1):
			var cell := Vector2i(cx, cy)
			if not _grain_cell_available(cell, rock_filter): continue
			var mask := coarse_mask(cell)
			if mask == 0: continue
			var left_open := _grain_cell_available(cell + Vector2i.LEFT, rock_filter)
			var upper_open := _grain_cell_available(cell + Vector2i.UP, rock_filter)
			var corner_open := _grain_cell_available(cell - Vector2i.ONE, rock_filter)
			var data: Dictionary = chunks[chunk_id(cell)]
			var old: int = data.grain_cuts.get(cell_index(cell), 0) if data.has("grain_cuts") else 0
			var samples := ContourMesh.density_samples(mask)
			var corners := PackedVector2Array([vertex(cell), vertex(cell + Vector2i.RIGHT), vertex(cell + Vector2i.ONE), vertex(cell + Vector2i.DOWN)])
			for y in GRAINS:
				for x in GRAINS:
					if (x == 0 and not left_open) or (y == 0 and not upper_open): continue
					if x == 0 and y == 0 and not corner_open: continue
					var i := y * GRAIN_STRIDE + x
					if old & (1 << i): continue
					var local := Vector2i(x, y)
					var node := cell * GRAINS + local
					var density := samples[i]
					if density < ContourMesh.ISO - .055: continue
					var at := project_contour(Vector2(local) / GRAINS, corners)
					var offset := at - center
					var distance := offset.length_squared()
					if distance > radius * radius or not interior.has_point(Vector2(node) * GRAIN_STEP): continue
					if fan:
						var forward := offset.dot(axis)
						if forward <= 0.0 or forward * forward < distance * .36: continue
					if density < ContourMesh.ISO + .055 and density + ContourMesh.fracture_bias(node, seed_value) < ContourMesh.ISO: continue
					grains.append(at)
					_mark_grain(cuts, cell, i)
					# Both polygons at a shared edge must lose the very same sample.
					if x == 0: _mark_grain(cuts, cell + Vector2i.LEFT, i + GRAINS)
					if y == 0: _mark_grain(cuts, cell + Vector2i.UP, i + GRAINS * GRAIN_STRIDE)
					if x == 0 and y == 0: _mark_grain(cuts, cell - Vector2i.ONE, GRAIN_STRIDE * GRAIN_STRIDE - 1)

func _grain_cell_available(cell: Vector2i, rock_filter: Callable) -> bool:
	return rock_filter.call(cell) if rock_filter.is_valid() else can_excavate(cell)

func _mark_grain(cuts: Dictionary, cell: Vector2i, index: int):
	cuts[cell] = int(cuts.get(cell, 0)) | (1 << index)

func rock_tier(cell: Vector2i) -> int:
	return int(hard_rock(cell))

func _apply_grains(cuts: Dictionary, point: Vector2, source := "world"):
	var low := Vector2i.MAX
	var high := Vector2i.MIN
	var opened: Array[Dictionary] = []
	for cell: Vector2i in cuts:
		var data := chunk_at(chunk_id(cell))
		if not data.has("grain_cuts"): data.grain_cuts = {}
		var index := cell_index(cell)
		var before: int = data.grain_cuts.get(index, 0)
		var after := before | int(cuts[cell])
		data.grain_cuts[index] = after
		data.version += 1
		data.damage_version += 1
		if data.solid[index] and (after & CENTER_GRAIN) and not (before & CENTER_GRAIN):
			removed_count += 1
			data.damage.erase(index)
			var bright := ore(cell) > 0
			if excavation_listener.is_valid():
				opened.append({"cell":cell, "ore":bright, "tier":rock_tier(cell)})
			if bright and not data.paid.has(index):
				var amount := mining_yield(cell, 1)
				if ore_yield_modifier.is_valid():
					amount = ore_yield_modifier.call(amount) if source in ["bite", "blast"] else 0
				data.paid[index] = 2
				if amount > 0:
					loot_events.append({"position":mining_surface.lerp(point, .42), "value":amount, "pack":false, "cave_ore":true})
					ore_total += amount
		geometry.erase(cell)
		var patch := Vector2i((Vector2(cell) / DRAW_PATCH).floor())
		patch_versions[patch] = int(patch_versions.get(patch, 0)) + 1
		low = low.min(cell)
		high = high.max(cell)
	invalidate_excavation(Rect2i(low, high - low + Vector2i.ONE), point)
	if not opened.is_empty(): excavation_listener.call(source, opened)

func _stratum(cell: Vector2i) -> Stratum:
	if ore(cell) > 0: return Stratum.CRYSTAL if district else Stratum.COPPER
	return Stratum.CHALK if hard_rock(cell) else Stratum.EARTH

func _scatter_chips(grains: Array[Vector2], limit := 6):
	var count := mini(limit, grains.size())
	for i in count:
		var at := grains[floori((float(i) + .5) * grains.size() / count)]
		var noise := noise_id(Vector2i((at / GRAIN_STEP).round()), bite_serial)
		var sideways := float(noise % 181 - 90)
		var velocity := mining_normal * (53.0 + noise % 53) + mining_normal.orthogonal() * sideways
		var ink: Color = CHIP_COLORS[_stratum(Vector2i((at / CELL).floor()))]
		chips.append({"pos":at, "v":velocity, "born":chip_clock, "size":2.4 + .45 * (noise % 6), "color":ink, "angle":noise % 31, "spin":sideways * .09})

func terrain_save() -> Dictionary:
	var edits := {}
	for id: Vector2i in chunks:
		var data: Dictionary = chunks[id]
		if data.damage_version > 0:
			edits[id] = {"solid":data.solid.duplicate(), "damage":data.damage.duplicate(), "paid":data.paid.duplicate(), "version":data.version, "damage_version":data.damage_version}
			if data.has("grain_cuts"): edits[id].grain_cuts = data.grain_cuts.duplicate()
	return {"chunks":edits, "removed":removed_count, "ore":ore_total}

func restore_terrain(data: Dictionary):
	# Called on a fresh district, before its first collision or render query.
	chunks.merge(data.get("chunks", {}).duplicate(true), true)
	removed_count = data.get("removed", 0)
	ore_total = data.get("ore", 0)
