extends "res://scripts/chasm_world.gd"
## Persistent excavatable rock. Rendering, swept collisions and navigation read
## these same world cells; removing a cell opens it for every system at once.
const CELL = 24.0
const CHUNK = 16
const DRAW_PATCH = 4
const NAV_STEP = 48.0
const ROOM_STEP = 1056.0
const BITE_INTERVAL = 0.16
const NAV_REPLANS_PER_FRAME = 4
const NAV_CELLS_PER_FRAME = 48
const NAV_PREPARE_USEC=1200
const LOCAL_NAV_RANGE=1536.0
const NAV_FIRST_MARGIN = 4
const WIDE_NAV_RADIUS = 64.0
const CHASE_PROBE_LIMIT = 6
const CHASE_PROBE_USEC = 400
const LOCAL_CHASE_RANGE = 560.0
const LOCAL_CHASE_USEC = 550
const MAX_LOCAL_CHASE_JOBS = 16
const LocalRoute = preload("res://scripts/cave_local_route.gd")
const ContourMesh = preload("res://scripts/cave_contour_mesh.gd")
const NativeSweep=preload("res://scripts/cave_sweep_accelerator.gd")
const NativeOverlapCache=preload("res://scripts/cave_overlap_cache.gd")
const NavigationPathMemo=preload("res://scripts/navigation_path_memo.gd")
var use_shared_nav_paths=OS.get_environment("RBPEW_ENABLE_SHARED_NAV_PATHS")!="0" and OS.get_environment("RBPEW_LEGACY_SHARED_NAV_PATHS")!="1"
var nav_path_memo=NavigationPathMemo.new()
var use_native_sweep=OS.get_environment("RBPEW_ENABLE_NATIVE_CAVE_SWEEP")!="0" and OS.get_environment("RBPEW_LEGACY_NATIVE_CAVE_SWEEP")!="1"
const NATIVE_OVERLAP_MIN_RADIUS=64.0
var use_native_overlap=OS.get_environment("RBPEW_ENABLE_NATIVE_OVERLAP")!="0" and OS.get_environment("RBPEW_LEGACY_NATIVE_OVERLAP")!="1"
var use_wide_near_contact=OS.get_environment("RBPEW_ENABLE_WIDE_NEAR_CONTACT")!="0" and OS.get_environment("RBPEW_LEGACY_WIDE_NEAR_CONTACT")!="1"
var native_accel=NativeSweep.new()
var native_available=false
var native_overlap_cache=NativeOverlapCache.new()

func _init():
	if use_native_sweep or use_native_overlap:native_available=native_accel.ready()
	if use_collision_working_set:
		var geometry_setting=OS.get_environment("RBPEW_GEOMETRY_CAPACITY")
		var row_setting=OS.get_environment("RBPEW_COLLISION_ROW_CAPACITY")
		if not geometry_setting.is_empty():geometry_capacity=clampi(int(geometry_setting),128,32768)
		if not row_setting.is_empty():collision_row_capacity=clampi(int(row_setting),128,8192)
	if use_clear_point_ring:
		var clear_setting=OS.get_environment("RBPEW_CLEAR_POINT_CAPACITY")
		if not clear_setting.is_empty():clear_point_capacity=clampi(int(clear_setting),128,65536)
static var empty_shape={"pieces":[],"outline":PackedVector2Array()}
var enabled = false
var seed_value = 20261020
var chunks: Dictionary = {}
var geometry: Dictionary = {}
var use_outline_only_geometry=OS.get_environment("RBPEW_LEGACY_OUTLINE_ONLY_GEOMETRY")!="1"
var outline_only_builds=0
var outline_only_promotions=0
var geometry_hits=0
var geometry_misses=0
var geometry_empty_misses=0
var geometry_mask_zero=0
var geometry_mask_full=0
var geometry_mask_mixed=0
var geometry_evictions=0
var geometry_eviction_batches=0
# Optional larger row working set. Healthy full-rate AI retests did not show
# a consistent gain, so retain2048 rows by default. Builders, ordered dictionaries
# and128-entry FIFO eviction batches stay the same. Geometry keeps its budget.
# Geometry residency also gates visibility_ready. Row hits can change the
# geometry access/FIFO order too; cache changes preserve exact physical queries,
# while the time at which navigation tries a visibility test can differ.
var use_collision_working_set=OS.get_environment("RBPEW_ENABLE_COLLISION_WORKING_SET")=="1" and OS.get_environment("RBPEW_LEGACY_COLLISION_WORKING_SET")!="1"
var geometry_capacity=12000
var collision_row_capacity=8192 if use_collision_working_set else 2048
var collision_rows: Dictionary = {}
var collision_row_hits=0
var collision_row_misses=0
var collision_row_evictions=0
const COLLISION_BLOCK_LIMIT=2048
var use_collision_blocks=OS.get_environment("RBPEW_LEGACY_COLLISION_BLOCKS")!="1"
var collision_blocks:Dictionary={}
var collision_block_ring:Array=[]
var collision_block_cursor=0
var collision_block_revision=-1
var collision_block_hits=0
var collision_block_misses=0
var collision_fragment_hits=0
var collision_fragment_misses=0
var collision_block_evictions=0
var sweep_neighborhoods: Dictionary = {}
var sweep_neighborhood_order: Array = []
const SWEEP_NEIGHBORHOOD_LIMIT=512
const LOCAL_SWEEP_DISTANCE=8.0
const EXTENDED_SWEEP_DISTANCE=32.0
var use_extended_sweeps=OS.get_environment("RBPEW_LEGACY_EXTENDED_SWEEPS")!="1"
var extended_sweeps=0
var sweep_neighborhood_grows=0
var use_near_contact_probe=OS.get_environment("RBPEW_ENABLE_NEAR_CONTACT_PROBE")!="0" and OS.get_environment("RBPEW_LEGACY_NEAR_CONTACT_PROBE")!="1"
var near_contact_probes=0
var near_contact_hits=0
var near_contact_fallbacks=0
const SWEEP_NEIGHBORHOOD_STEP=8.0
var use_wide_sweep_tiles=OS.get_environment("RBPEW_ENABLE_WIDE_SWEEP_TILES")!="0"
var use_native_small_sweeps=OS.get_environment("RBPEW_ENABLE_NATIVE_SMALL_SWEEPS")=="1"
const SWEEP_RESULT_LIMIT=1024
var use_sweep_result_cache=OS.get_environment("RBPEW_LEGACY_SWEEP_RESULTS")!="1"
var sweep_results:Dictionary={}
var sweep_result_ring:Array=[]
var sweep_result_cursor=0
var sweep_result_revision=-1
var sweep_result_mode=-1
var sweep_result_hits=0
var sweep_result_misses=0
var use_sweep_local_invalidation=OS.get_environment("RBPEW_LEGACY_SWEEP_LOCAL_INVALIDATION")!="1"
var sweep_result_invalidations=0
const RECOVERY_RESULT_LIMIT=512
var use_recovery_cache=OS.get_environment("RBPEW_LEGACY_RECOVERY_CACHE")!="1"
var recovery_results:Dictionary={}
var recovery_ring:Array=[]
var recovery_cursor=0
var recovery_revision=-1
var recovery_hits=0
var recovery_misses=0
var recovery_invalidations=0
var use_sweep_neighborhoods=true
var legacy_regions: Dictionary = {}
var patch_versions:Dictionary={}
var free_regions:Dictionary={}
var free_radii:Dictionary={}
var blocked_free_regions:Dictionary={}
var move_certificate_step:float=16.0
var use_sweep_clipping=true
var use_clearance_cache=true
var clear_points:Dictionary={}
var clear_point_count=0
var use_clear_point_ring=OS.get_environment("RBPEW_ENABLE_CLEAR_POINT_RING")=="1"
var clear_point_capacity=8192
var clear_point_ring:Array=[]
var clear_point_cursor=0
var clear_point_ring_active=false
const WALL_OVERLAP_MEMO_LIMIT=2048
var use_wall_overlap_memo=OS.get_environment("RBPEW_ENABLE_WALL_OVERLAP_MEMO")=="1" and OS.get_environment("RBPEW_LEGACY_WALL_OVERLAP_MEMO")!="1"
var wall_overlap_memo:Dictionary={}
var wall_overlap_ring:Array=[]
var wall_overlap_cursor=0
var wall_overlap_revision=-1
var wall_overlap_hits=0
var wall_overlap_misses=0
var wall_overlap_invalidations=0
const MATERIAL_CERTIFICATE_LIMIT=4096
const MATERIAL_CERTIFICATE_STEP=8.0
var use_material_certificates=OS.get_environment("RBPEW_LEGACY_MATERIAL_CERTIFICATES")!="1"
var material_certificates:Dictionary={}
var material_certificate_ring:Array=[]
var material_certificate_cursor=0
var material_certificate_revision=-1
var material_certificate_hits=0
var material_certificate_misses=0
var material_certificate_builds=0
var room_cache: Dictionary = {}
var nav_grids: Dictionary = {}
var nav_open: Dictionary = {}
var nav_clear_certificates:Dictionary={}
var nav_clear_certificate_revision=-1
var nav_clear_certificate_checks=0
var revision = 0
var mining_active = false
var mining_point = Vector2.ZERO
var mining_surface := Vector2.ZERO
var mining_normal := Vector2.ZERO
var bite_timer = 0.0
var bite_serial = 0
var events: Array = []
var loot_events: Array = []
var removed_count = 0
var ore_total = 0
const ORE_HARD_WALL_MARGIN = 40.0
var ore_clearance: Dictionary = {}
var nav_budget_active = false
var nav_replans = 0
var nav_serial = 0
var nav_cells_left = NAV_CELLS_PER_FRAME
var nav_clock_ms = 0.0
var nav_waiting: Dictionary = {}
var nav_ticket_serial = 0
var nav_ticket_head = 0
var nav_frame = 0
var nav_prepare_us=0
var chase_probes = 0
var chase_probe_us = 0
var local_chase_jobs: Array = []
var local_chase_searches: Dictionary = {}
var next_local_chase_id := 1
var nav_opening_revision := -1
var nav_opening_bounds := Rect2()
# Replay-only overrides; normal games retain both original wall-clock limits.
var nav_prepare_limit_usec=NAV_PREPARE_USEC
var replay_spawn_prewarm_cells=0
var use_nav_row_skip=OS.get_environment("RBPEW_LEGACY_NAV_ROW_SKIP")!="1"
var nav_scanned_cells=0
var nav_skipped_cells=0
var nav_skipped_rows=0
var nav_row_tests=0
var nav_ready_rebuilds=0
var use_local_nav_invalidation=OS.get_environment("RBPEW_LEGACY_NAV_INVALIDATION")!="1"
var navigation_dirty_cells=Rect2i()
var nav_invalidation_calls=0
var nav_invalidation_cells=0
var nav_invalidation_clear_kept=0
var nav_invalidation_outside_kept=0
var nav_invalidation_grids_unchanged=0
var nav_invalidation_fragile_clear=0

class ContourEdge extends RefCounted:
	var a:Vector2
	var b:Vector2
	var delta:Vector2
	var length_squared:float
	var normal:Vector2
	var bounds:Rect2
	var cell:Vector2i
	func _init(from:Vector2,to:Vector2i):
		a=from;cell=to

func reset_cave(active: bool, world_seed: int = 20261020):
	enabled = active
	seed_value = world_seed
	chunks.clear(); geometry.clear(); collision_rows.clear(); legacy_regions.clear(); room_cache.clear(); nav_grids.clear(); nav_open.clear()
	nav_path_memo.clear()
	nav_clear_certificates.clear();nav_clear_certificate_revision=-1;nav_clear_certificate_checks=0
	geometry_hits=0;geometry_misses=0;geometry_empty_misses=0;geometry_mask_zero=0;geometry_mask_full=0;geometry_mask_mixed=0;geometry_evictions=0;geometry_eviction_batches=0
	outline_only_builds=0;outline_only_promotions=0
	collision_row_hits=0;collision_row_misses=0;collision_row_evictions=0;collision_block_evictions=0
	clear_collision_blocks();collision_block_hits=0;collision_block_misses=0;collision_fragment_hits=0;collision_fragment_misses=0
	sweep_neighborhoods.clear();sweep_neighborhood_order.clear()
	extended_sweeps=0;sweep_neighborhood_grows=0
	near_contact_probes=0;near_contact_hits=0;near_contact_fallbacks=0
	clear_sweep_results();sweep_result_hits=0;sweep_result_misses=0;sweep_result_invalidations=0
	clear_recovery_results();recovery_hits=0;recovery_misses=0;recovery_invalidations=0
	patch_versions.clear()
	free_regions.clear()
	free_radii.clear()
	blocked_free_regions.clear()
	clear_points.clear();clear_point_count=0;clear_point_ring.clear();clear_point_cursor=0;clear_point_ring_active=use_clear_point_ring
	clear_wall_overlap_memo();wall_overlap_hits=0;wall_overlap_misses=0;wall_overlap_invalidations=0
	native_overlap_cache.clear();native_overlap_cache.hits=0;native_overlap_cache.misses=0;native_overlap_cache.invalidations=0
	clear_material_certificates();material_certificate_hits=0;material_certificate_misses=0;material_certificate_builds=0
	cache.clear(); events.clear(); loot_events.clear()
	revision = 0; removed_count = 0; ore_total = 0; bite_timer = 0; bite_serial = 0
	ore_clearance.clear()
	nav_budget_active = false; nav_replans = 0; nav_serial = 0
	nav_cells_left = NAV_CELLS_PER_FRAME
	nav_clock_ms = 0
	nav_scanned_cells=0;nav_skipped_cells=0;nav_skipped_rows=0;nav_row_tests=0;nav_ready_rebuilds=0
	navigation_dirty_cells=Rect2i();nav_invalidation_calls=0;nav_invalidation_cells=0;nav_invalidation_clear_kept=0;nav_invalidation_outside_kept=0;nav_invalidation_grids_unchanged=0;nav_invalidation_fragile_clear=0
	nav_waiting.clear(); nav_ticket_serial = 0; nav_ticket_head = 0; nav_frame = 0
	local_chase_jobs.clear()
	local_chase_searches.clear()
	next_local_chase_id = 1
	nav_opening_revision = -1
	nav_opening_bounds = Rect2()
	mining_active = false
	mining_surface = Vector2.ZERO
	mining_normal = Vector2.ZERO

func noise_id(cell: Vector2i, salt: int = 0) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (seed_value * 83492791) ^ salt)

func initial_trail(origin: Vector2, forward: Vector2) -> Array[Vector2]:
	# New modules need actual open space even before the head has travelled.
	# Seed a roomy spiral in the starting chamber, with a straight neck behind
	# the head, instead of extrapolating an infinite line through unmined rock.
	var points: Array[Vector2] = [origin]
	for i in range(1, 21): points.append(origin - forward * i * 4.0)
	var side = forward.orthogonal()
	var center = origin - forward * 80 + side * 48
	var angle = -PI * 0.5
	var traveled = 80.0
	while points.size() < 1400 and traveled < 4000:
		var radius = 80.0 + 9.0 * absf(angle + PI * 0.5)
		angle -= 4.0 / (radius * 0.8)
		var next = center + forward * cos(angle) * radius + side * sin(angle) * radius * 0.6
		if blocked(next, 31): break
		traveled += points.back().distance_to(next); points.append(next)
	return points

func room_at(id: Vector2i) -> Vector2:
	if not room_cache.has(id):
		var n = noise_id(id, 21371)
		room_cache[id] = Vector2(id) * ROOM_STEP + Vector2(float(n % 149) - 74, float((n / 151) % 127) - 63)
	return room_cache[id]

func segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b))

func original_solid(cell: Vector2i) -> bool:
	var p = (Vector2(cell) + Vector2.ONE * 0.5) * CELL
	# Continuous distortion bends chambers and corridors without rectangular
	# generation boundaries or a visible, repeated tile silhouette.
	p += Vector2(sin(p.y * 0.013) * 26 + sin(p.y * 0.027 + p.x * 0.011) * 12,
		sin(p.x * 0.009) * 25 + sin(p.x * 0.019 - p.y * 0.012) * 13)
	var rough = float(noise_id(Vector2i(cell.x / 3, cell.y / 3), 193) % 11) - 5.0
	# A readable first chamber, an ore-bearing shortcut to the east, and an
	# existing northern detour. Subsequent chambers continue without a border.
	if p.x > -600 and p.x < 1120 and absf(p.y) < 450:
		var opening = ((p + Vector2(80, 0)) / Vector2(430 + rough, 300 + rough)).length() < 1.0
		var annex = ((p - Vector2(760, 0)) / Vector2(280 + rough, 250 + rough)).length() < 1.0
		var detour = segment_distance(p, Vector2(40, -250), Vector2(620, -310)) < 75 + rough
		detour = detour or segment_distance(p, Vector2(620, -310), Vector2(760, -100)) < 85 + rough
		if opening or annex or detour: return false
	var low = Vector2i((p / ROOM_STEP).floor())
	for y in 2:
		for x in 2:
			var id = low + Vector2i(x, y)
			var center = room_at(id)
			var n = noise_id(id, 713)
			var extent = Vector2(335 + n % 70, 290 + (n / 73) % 65) + Vector2.ONE * rough
			if id not in [Vector2i.ZERO, Vector2i.RIGHT] and ((p - center) / extent).length_squared() < 1.0: return false
			if id != Vector2i.RIGHT and segment_distance(p, center, room_at(id + Vector2i.LEFT)) < 88 + n % 22 + rough: return false
			if n % 3 != 0 and segment_distance(p, center, room_at(id + Vector2i.UP)) < 86 + n % 29 + rough: return false
	return true

func chunk_id(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / CHUNK).floor())

func cell_index(cell: Vector2i) -> int:
	return posmod(cell.y, CHUNK) * CHUNK + posmod(cell.x, CHUNK)

func chunk_at(id: Vector2i) -> Dictionary:
	if not chunks.has(id):
		var solids = PackedByteArray(); solids.resize(CHUNK * CHUNK)
		for y in CHUNK:
			for x in CHUNK: solids[y * CHUNK + x] = 1 if original_solid(id * CHUNK + Vector2i(x, y)) else 0
		chunks[id] = {"solid": solids, "damage": {}, "paid": {}, "version": 0, "damage_version": 0}
	return chunks[id]

func solid(cell: Vector2i) -> bool:
	return chunk_at(chunk_id(cell)).solid[cell_index(cell)] != 0

func ore(cell: Vector2i) -> int:
	var kind = original_ore(cell)
	if kind == 0 or not enabled: return kind
	if ore_clearance.has(cell): return ore_clearance[cell]
	# Legacy dark walls cannot be excavated. Reserve their whole painted
	# footprint, plus a mining head and the cell's fractured contour, before
	# assigning ore. Rendering, hardness and rewards all read this same field.
	var center = (Vector2(cell) + Vector2.ONE * 0.5) * CELL
	var margin = CELL * 0.75 + ORE_HARD_WALL_MARGIN
	for pit in nearby(Rect2(center, Vector2.ZERO).grow(margin)):
		var local = (center - Vector2(pit.at)).rotated(-float(pit.angle)).abs()
		var half = SIZE * float(pit.scale) * 0.5 + Vector2.ONE * margin
		if local.x <= half.x and local.y <= half.y:
			kind = 0
			break
	if ore_clearance.size() >= 4096:
		var oldest = ore_clearance.keys()
		for i in 128: ore_clearance.erase(oldest[i])
	ore_clearance[cell] = kind
	return kind

func original_ore(cell: Vector2i) -> int:
	# The first deposit is visible from the starting chamber.
	if cell.x >= 14 and cell.x <= 16 and absi(cell.y) <= 2: return 1
	var block = Vector2i((Vector2(cell) / 12.0).floor())
	var n = noise_id(block, 7793)
	if n % 9 != 0: return 0
	var center = block * 12 + Vector2i(3 + n % 5, 3 + (n / 17) % 5)
	return 1 + n % 3 if Vector2(cell - center).length_squared() <= 5.0 else 0

func durability(cell: Vector2i) -> int:
	return 6 if ore(cell) > 0 else 2

func can_excavate(_cell: Vector2i) -> bool:
	return true

func bite_damage(_cell: Vector2i, strong: bool) -> int:
	return 2 if strong else 1

func mining_yield(_cell: Vector2i, requested: int) -> int:
	return requested

func vertex(point: Vector2i) -> Vector2:
	var p = Vector2(point) * CELL
	return p + Vector2(sin(p.y * 0.029 + p.x * 0.008) * 2.8 + sin(p.y * 0.067) * 0.9,
		sin(p.x * 0.027 - p.y * 0.013) * 2.6 + sin(p.x * 0.061) * 0.8)

func project_contour(at: Vector2, corners: PackedVector2Array) -> Vector2:
	return corners[0].lerp(corners[1], at.x).lerp(corners[3].lerp(corners[2], at.x), at.y)

func cave_piece(polygon: PackedVector2Array) -> Dictionary:
	var normals = PackedVector2Array()
	var bounds = Rect2(polygon[0], Vector2.ZERO)
	for i in polygon.size():
		bounds = bounds.expand(polygon[i])
		var edge = polygon[(i + 1) % polygon.size()] - polygon[i]
		normals.append(Vector2(edge.y, -edge.x).normalized())
	return {"polygon": polygon, "normals": normals, "bounds": bounds, "miter": 1.0, "cave_piece": true}

func cell_shape(cell: Vector2i) -> Dictionary:
	if geometry.has(cell):
		geometry_hits+=1
		var result:Dictionary=geometry[cell]
		if result.pieces==null:
			# Preserve dictionary identity and key order for renderer caches.
			# The first build's immutable template/corners survive until this
			# promotion, so no second template lookup can alter cache ordering.
			result.pieces=project_cell_pieces(result._lazy_source,result._lazy_corners)
			result.erase("_lazy_source");result.erase("_lazy_corners")
			outline_only_promotions+=1
		return result
	return build_cell_geometry(cell,false)

func cell_outline(cell:Vector2i)->PackedVector2Array:
	if not use_outline_only_geometry:return cell_shape(cell).outline
	if geometry.has(cell):geometry_hits+=1;return geometry[cell].outline
	return build_cell_geometry(cell,true).outline

func project_cell_pieces(source:Dictionary,corners:PackedVector2Array)->Array:
	var pieces:Array=[]
	for local_polygon in source.pieces:
		var polygon=PackedVector2Array()
		for at in local_polygon:polygon.append(project_contour(at,corners))
		pieces.append(cave_piece(polygon))
	return pieces

func _contour_template(mask: int, cell: Vector2i) -> Dictionary:
	return ContourMesh.fractured_template(mask, cell, seed_value)

func coarse_mask(cell: Vector2i) -> int:
	var mask = 0
	var local_x=posmod(cell.x,CHUNK);var local_y=posmod(cell.y,CHUNK)
	if local_x>0 and local_x<CHUNK-1 and local_y>0 and local_y<CHUNK-1:
		var solids:PackedByteArray=chunk_at(chunk_id(cell)).solid
		var index:int=local_y*CHUNK+local_x
		for y:int in 3:
			for x:int in 3:
				if solids[index+(y-1)*CHUNK+x-1]!=0:mask|=1<<(y*3+x)
	else:
		for y in 3:
			for x in 3:
				var neighbor := cell + Vector2i(x - 1, y - 1)
				if chunk_at(chunk_id(neighbor)).solid[cell_index(neighbor)] != 0: mask |= 1 << (y * 3 + x)
	return mask

func build_cell_geometry(cell:Vector2i,outline_only:bool)->Dictionary:
	geometry_misses+=1
	var mask := coarse_mask(cell)
	if mask==0:geometry_mask_zero+=1
	elif mask==511:geometry_mask_full+=1
	else:geometry_mask_mixed+=1
	var source = _contour_template(mask, cell)
	if source.pieces.is_empty():
		geometry_empty_misses+=1
		if geometry.size()>=geometry_capacity:
			var oldest=geometry.keys()
			for i in 128:geometry.erase(oldest[i])
			geometry_evictions+=128;geometry_eviction_batches+=1
		geometry[cell]=empty_shape
		return empty_shape
	var corners = PackedVector2Array([vertex(cell), vertex(cell + Vector2i.RIGHT), vertex(cell + Vector2i.ONE), vertex(cell + Vector2i.DOWN)])
	# Partial payload lives inside the SAME bounded entry, so every existing
	# geometry.erase/clear path (dig, eviction, reset and diagnostics) releases
	# its source/corners together. It never escapes through public cell_shape.
	var pieces= null if outline_only else project_cell_pieces(source,corners)
	var outline=PackedVector2Array()
	for at in source.outline: outline.append(project_contour(at, corners))
	var result = {"pieces": pieces, "outline": outline}
	if outline_only:
		result._lazy_source=source;result._lazy_corners=corners;outline_only_builds+=1
	if geometry.size() >= geometry_capacity:
		var oldest = geometry.keys()
		for i in 128: geometry.erase(oldest[i])
		geometry_evictions+=128;geometry_eviction_batches+=1
	geometry[cell] = result
	return result

func contains(pit: Dictionary, point: Vector2, radius: float) -> bool:
	if not pit.has("cave_piece"): return super.contains(pit, point, radius)
	if not Rect2(pit.bounds).grow(radius).has_point(point): return false
	if Geometry2D.is_point_in_polygon(point,pit.polygon): return true
	if radius <= 0: return false
	for i in pit.polygon.size():
		if Geometry2D.get_closest_point_to_segment(point, pit.polygon[i], pit.polygon[(i + 1) % pit.polygon.size()]).distance_squared_to(point) <= radius * radius: return true
	return false

func sweep(pit: Dictionary, start: Vector2, delta: Vector2, radius: float) -> Dictionary:
	if not pit.has("cave_piece") or radius <= 0: return super.sweep(pit, start, delta, radius)
	if not Rect2(pit.bounds).grow(radius + 0.4).intersects(Rect2(start, Vector2.ZERO).expand(start + delta).grow(0.4)): return {}
	var squared = delta.length_squared()
	if squared < 0.0000000001: return {}
	var earliest = INF; var normal = Vector2.ZERO
	for i in pit.polygon.size():
		var a: Vector2 = pit.polygon[i]; var b: Vector2 = pit.polygon[(i + 1) % pit.polygon.size()]
		var n: Vector2 = pit.normals[i]
		var speed = n.dot(delta)
		if speed < -0.0000001:
			var time = (radius - n.dot(start - a)) / speed
			if time >= 0 and time <= 1 and time < earliest:
				var edge = b - a
				var along = (start + delta * time - n * radius - a).dot(edge) / edge.length_squared()
				if along >= 0 and along <= 1: earliest = time; normal = n
		var offset = start - a
		var projection = offset.dot(delta)
		var discriminant = projection * projection - squared * (offset.length_squared() - radius * radius)
		if discriminant < 0: continue
		var time = (-projection - sqrt(discriminant)) / squared
		if time >= 0 and time <= 1 and time < earliest:
			earliest = time; normal = (start + delta * time - a).normalized()
	return {"time": earliest, "normal": normal, "pit": pit} if earliest <= 1 else {}

func nearby(area: Rect2) -> Array:
	# All legacy pits in cave mode are outside the protected first chambers.
	# Their maximum painted radius is below 620px; centers are beyond 1850px.
	# Avoid recreating/filtering those distant definitions for every swarm move.
	if not enabled: return super.nearby(area)
	if area.position.abs().max(area.end.abs()).length_squared() < 1000 * 1000: return []
	# All five opening centers are inside the cave's 1700px exclusion. The
	# remaining pit set depends only on this procedural grid rectangle. Reuse
	# its exact ordered geometry for orbiting map guards and repeated sweeps.
	var search: Rect2 = area.grow(620)
	var low: Vector2i = Vector2i(((search.position-Vector2(430,270))/1450).floor())
	var high: Vector2i = Vector2i(((search.end-Vector2(430,270))/1450).floor())
	var key = Vector4i(low.x,low.y,high.x,high.y)
	if legacy_regions.has(key): return legacy_regions[key]
	var result: Array = []
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var point = Vector2(x,y)*1450+Vector2(430,270)
			if point.length()<1850: continue
			var pit_seed = absi(x*73856093 ^ y*19349663)
			if pit_seed%3==0: continue
			result.append(shape("%d:%d"%[x,y],point,.85+(pit_seed%5)*.09,float(pit_seed%17)*.23))
	if legacy_regions.size()>=256: legacy_regions.erase(legacy_regions.keys()[0])
	legacy_regions[key] = result
	return result

func collision_row(y: int, left: int, right: int) -> Array:
	# Only the exposed contour can stop an outside body. Interior tessellation
	# edges are for rendering/penetration recovery, not a second physical wall.
	var key = Vector3i(left, right, y)
	if collision_rows.has(key):collision_row_hits+=1;return collision_rows[key]
	collision_row_misses+=1
	var edges: Array = []
	if use_collision_blocks:edges=collision_fragments(y,left,right)
	else:
		for x in range(left, right + 1):
			var outline: PackedVector2Array = cell_outline(Vector2i(x, y))
			for i in range(0, outline.size(), 2):
				var a = outline[i]; var b = outline[i + 1]; var delta = b - a
				var edge=ContourEdge.new(a,Vector2i(x,y))
				edge.b=b;edge.delta=delta;edge.length_squared=delta.length_squared()
				edge.normal=Vector2(delta.y,-delta.x).normalized();edge.bounds=Rect2(a,Vector2.ZERO).expand(b)
				edges.append(edge)
	if collision_rows.size() >= collision_row_capacity:
		var oldest = collision_rows.keys()
		for i in 128: collision_rows.erase(oldest[i])
		collision_row_evictions+=128
	collision_rows[key] = edges
	return edges

func clear_collision_blocks():
	collision_blocks.clear();collision_block_ring.clear();collision_block_cursor=0;collision_block_revision=-1

func collision_fragments(y:int,left:int,right:int)->Array:
	# Nearby orbit/sweep queries often shift one end of the same row. Reuse
	# immutable edges per cell instead of rebuilding them for every x range.
	# Fill only requested cells; a small query never prewarms a whole block.
	if collision_block_revision!=revision:clear_collision_blocks();collision_block_revision=revision
	var edges:Array=[]
	for bx in range(floori(float(left)/CHUNK),floori(float(right)/CHUNK)+1):
		var key=Vector2i(bx,y)
		var version:int=chunk_at(Vector2i(bx,floori(float(y)/CHUNK))).version
		var entry:Dictionary
		if collision_blocks.has(key):
			entry=collision_blocks[key];collision_block_hits+=1
			if int(entry.version)!=version:entry.cells.clear();entry.version=version
		else:
			collision_block_misses+=1;entry={"version":version,"cells":{}}
			if collision_block_ring.size()==COLLISION_BLOCK_LIMIT:
				collision_blocks.erase(collision_block_ring[collision_block_cursor]);collision_block_ring[collision_block_cursor]=key;collision_block_cursor=(collision_block_cursor+1)%COLLISION_BLOCK_LIMIT
				collision_block_evictions+=1
			else:collision_block_ring.append(key)
			collision_blocks[key]=entry
		for x in range(maxi(left,bx*CHUNK),mini(right,(bx+1)*CHUNK-1)+1):
			var local=x-bx*CHUNK
			if entry.cells.has(local):collision_fragment_hits+=1
			else:
				collision_fragment_misses+=1
				var fragments:Array=[]
				var outline:PackedVector2Array=cell_outline(Vector2i(x,y))
				for i in range(0,outline.size(),2):
					var a=outline[i];var b=outline[i+1];var delta=b-a
					var edge=ContourEdge.new(a,Vector2i(x,y))
					edge.b=b;edge.delta=delta;edge.length_squared=delta.length_squared()
					edge.normal=Vector2(delta.y,-delta.x).normalized();edge.bounds=Rect2(a,Vector2.ZERO).expand(b)
					fragments.append(edge)
				entry.cells[local]=fragments
			edges.append_array(entry.cells[local])
	return edges

func wall_blocked(point: Vector2, radius: float = 0.0) -> bool:
	if use_wall_overlap_memo and enabled and radius>=64 and radius<=512:
		# The existing monotonic empty-footprint cache already answers these.
		# Reserve the bounded new memo for expensive blocked decisions.
		if use_clearance_cache and clear_points.has(radius) and clear_points[radius].has(point):return false
		return memoized_wall_blocked(point,radius)
	return wall_blocked_uncached(point,radius)

func clear_wall_overlap_memo():
	wall_overlap_memo.clear();wall_overlap_ring.clear();wall_overlap_cursor=0;wall_overlap_revision=-1

func memoized_wall_blocked(point:Vector2,radius:float)->bool:
	# Orbit guards often stay at the identical wall contact while their desired
	# point rotates. Reuse the complete overlap decision, including its filled
	# center test, only for an identical point and full-precision radius.
	if wall_overlap_revision!=revision:
		clear_wall_overlap_memo();wall_overlap_revision=revision
	if wall_overlap_memo.has(radius) and wall_overlap_memo[radius].has(point):
		var cached:Dictionary=wall_overlap_memo[radius][point]
		if cached.valid:wall_overlap_hits+=1;return cached.blocked
	wall_overlap_misses+=1
	var result=wall_blocked_uncached(point,radius)
	if not result:
		if wall_overlap_memo.has(radius) and wall_overlap_memo[radius].has(point):wall_overlap_memo[radius][point].valid=false
		return false
	if wall_overlap_memo.has(radius) and wall_overlap_memo[radius].has(point):
		var cached:Dictionary=wall_overlap_memo[radius][point]
		cached.blocked=result;cached.valid=true
		return result
	var low=Vector2i(((point-Vector2.ONE*(radius+6))/CELL).floor())
	var high=Vector2i(((point+Vector2.ONE*(radius+6))/CELL).floor())
	var entry={"radius":radius,"point":point,"blocked":result,"valid":true,"bounds":Rect2i(low,high-low+Vector2i.ONE)}
	if wall_overlap_ring.size()==WALL_OVERLAP_MEMO_LIMIT:
		var old:Dictionary=wall_overlap_ring[wall_overlap_cursor];wall_overlap_memo[old.radius].erase(old.point)
		if wall_overlap_memo[old.radius].is_empty():wall_overlap_memo.erase(old.radius)
		wall_overlap_ring[wall_overlap_cursor]=entry;wall_overlap_cursor=(wall_overlap_cursor+1)%WALL_OVERLAP_MEMO_LIMIT
	else:wall_overlap_ring.append(entry)
	if not wall_overlap_memo.has(radius):wall_overlap_memo[radius]={}
	wall_overlap_memo[radius][point]=entry
	return result

func invalidate_wall_overlap_memo(changed:Rect2i):
	# The original center and radius boundary tests only read this inclusive
	# cell rectangle. A changed contour outside it cannot affect the result.
	# Keep negative results under the same rule: floating-point contour rebuilds
	# near an edit retain the original solver's exact tangent decisions.
	if wall_overlap_revision!=revision-1:return
	for entry:Dictionary in wall_overlap_ring:
		if entry.valid and Rect2i(entry.bounds).intersects(changed):entry.valid=false;wall_overlap_invalidations+=1
	wall_overlap_revision=revision

func wall_blocked_uncached(point: Vector2, radius: float = 0.0) -> bool:
	if not enabled: return false
	# Rock only shrinks between resets. A previously clear exact footprint
	# remains clear, including a head/guard held at the same wall contact.
	# Keep radius as a full-precision dictionary key, not a quantized Vector3.
	if use_clearance_cache and clear_points.has(radius) and clear_points[radius].has(point):return false
	if use_material_certificates and radius>=1 and material_certificate_overlaps(point,radius):return true
	# A center already inside rock is blocked even when its entire query lies
	# deep inside a solid region, far from the external contour.
	var center_low = Vector2i(((point - Vector2.ONE * 6) / CELL).floor())
	var center_high = Vector2i(((point + Vector2.ONE * 6) / CELL).floor())
	for y in range(center_low.y, center_high.y + 1):
		for x in range(center_low.x, center_high.x + 1):
			for piece in cell_shape(Vector2i(x, y)).pieces:
				if contains(piece, point, 0):
					if use_material_certificates and radius>=1:store_material_certificate(point,Vector2i(x,y),point)
					return true
	if radius > 0:
		var boundary_clear=false
		if use_native_overlap and native_available and radius>=NATIVE_OVERLAP_MIN_RADIUS:
			var native_result=native_overlap_cache.query(self,point,radius,native_accel)
			if native_result>=0:
				var item:ContourEdge=native_overlap_cache.matched_edge
				var closest=Geometry2D.get_closest_point_to_segment(point,item.a,item.b)
				if use_material_certificates and radius>=1:store_material_certificate(closest,item.cell,point,item.bounds)
				return true
			boundary_clear=native_result==-1
		if not boundary_clear:
			var low = Vector2i(((point - Vector2.ONE * (radius + 6)) / CELL).floor())
			var high = Vector2i(((point + Vector2.ONE * (radius + 6)) / CELL).floor())
			for y in range(low.y, high.y + 1):
				for item:ContourEdge in collision_row(y, low.x, high.x):
					if not item.bounds.grow(radius).has_point(point):continue
					var closest=Geometry2D.get_closest_point_to_segment(point,item.a,item.b)
					if closest.distance_squared_to(point)<=radius*radius:
						if use_material_certificates and radius>=1:store_material_certificate(closest,item.cell,point,item.bounds)
						return true
	if use_clearance_cache:
		if use_clear_point_ring or clear_point_ring_active:store_clear_point(point,radius)
		else:
			if clear_point_count>=8192:clear_points.clear();clear_point_count=0
			if not clear_points.has(radius):clear_points[radius]={}
			clear_points[radius][point]=true;clear_point_count+=1
	return false

func store_clear_point(point:Vector2,radius:float):
	# Exact clear footprints remain valid as terrain only shrinks. Retire one
	# oldest entry at a time instead of discarding every hot footprint at once.
	# Keep the original hit path and full-precision radius dictionary keys.
	if clear_point_ring_active!=use_clear_point_ring or (clear_point_count==0 and not clear_point_ring.is_empty()):
		clear_points.clear();clear_point_count=0;clear_point_ring.clear();clear_point_cursor=0;clear_point_ring_active=use_clear_point_ring
	if clear_points.has(radius) and clear_points[radius].has(point):return
	if use_clear_point_ring:
		if clear_point_ring.size()==clear_point_capacity:
			var old:Array=clear_point_ring[clear_point_cursor]
			clear_points[old[0]].erase(old[1])
			if clear_points[old[0]].is_empty():clear_points.erase(old[0])
			old[0]=radius;old[1]=point
			clear_point_cursor=(clear_point_cursor+1)%clear_point_capacity
		else:
			clear_point_ring.append([radius,point]);clear_point_count+=1
	else:
		if clear_point_count>=8192:clear_points.clear();clear_point_count=0
		clear_point_count+=1
	if not clear_points.has(radius):clear_points[radius]={}
	clear_points[radius][point]=true

func clear_material_certificates():
	material_certificates.clear();material_certificate_ring.clear();material_certificate_cursor=0;material_certificate_revision=-1

func material_certificate_overlaps(point:Vector2,radius:float)->bool:
	# A real rock point strictly inside this circle proves overlap, including
	# neighboring positions and different radii. Borderline circles keep the
	# original solver and its half-open Rect2 boundary behavior.
	if material_certificate_revision!=revision:clear_material_certificates();material_certificate_revision=revision
	var key=Vector2i((point/MATERIAL_CERTIFICATE_STEP).floor())
	if material_certificates.has(key):
		var witness:Dictionary=material_certificates[key]
		# Vector2 math is float32 in the shipped engine. Leave several ULPs
		# of room at distant coordinates rather than turning roundoff into a
		# positive certificate for a tangent that the original solver rejects.
		var skin=maxf(.002,maxf(absf(point.x),absf(point.y))*.000001)
		var inside=radius-skin
		if inside>0 and int(chunk_at(witness.chunk).version)==int(witness.version) and point.distance_squared_to(witness.point)<inside*inside and (not witness.has("bounds") or Rect2(witness.bounds).grow(radius).has_point(point)):
			material_certificate_hits+=1;return true
	material_certificate_misses+=1
	return false

func store_material_certificate(point:Vector2,cell:Vector2i,query:Vector2,bounds=null):
	var key=Vector2i((query/MATERIAL_CERTIFICATE_STEP).floor())
	var id=chunk_id(cell)
	var entry={"point":point,"chunk":id,"version":chunk_at(id).version}
	if bounds!=null:entry.bounds=bounds
	material_certificate_builds+=1
	if material_certificates.has(key):material_certificates[key]=entry;return
	if material_certificate_ring.size()==MATERIAL_CERTIFICATE_LIMIT:
		material_certificates.erase(material_certificate_ring[material_certificate_cursor]);material_certificate_ring[material_certificate_cursor]=key;material_certificate_cursor=(material_certificate_cursor+1)%MATERIAL_CERTIFICATE_LIMIT
	else:material_certificate_ring.append(key)
	material_certificates[key]=entry

func blocked(point: Vector2, radius: float = 0.0) -> bool:
	return wall_blocked(point, radius) or super.blocked(point, radius)

func clear_sweep_results():
	sweep_results.clear();sweep_result_ring.clear();sweep_result_cursor=0
	sweep_result_revision=-1;sweep_result_mode=-1

func movement_wall_hit(start: Vector2, finish: Vector2, radius: float) -> Dictionary:
	# Large actors held against a cave wall often submit the exact same short
	# sweep on successive ticks. Reuse only identical inputs and unchanged
	# terrain; preserve the original solver, contact winner and caller ownership.
	if not use_sweep_result_cache or not enabled or not (radius>=64 and radius<=512) or start.distance_squared_to(finish)>256:
		return wall_hit(start,finish,radius)
	var mode=int(use_sweep_clipping)+(int(use_sweep_neighborhoods)<<1)+(int(use_extended_sweeps)<<2)
	if sweep_result_revision!=revision or sweep_result_mode!=mode:
		clear_sweep_results();sweep_result_revision=revision;sweep_result_mode=mode
	var key=Vector4(start.x,start.y,finish.x,finish.y)
	if sweep_results.has(radius) and sweep_results[radius].has(key):
		var cached:Dictionary=sweep_results[radius][key]
		if cached.valid:sweep_result_hits+=1;return cached.hit.duplicate()
	sweep_result_misses+=1
	var result=wall_hit(start,finish,radius)
	if sweep_results.has(radius) and sweep_results[radius].has(key):
		var cached:Dictionary=sweep_results[radius][key]
		cached.hit=result.duplicate();cached.valid=true
		return result
	var area=Rect2(start,Vector2.ZERO).expand(finish).grow(radius+6)
	var low=Vector2i((area.position/CELL).floor());var high=Vector2i((area.end/CELL).floor())
	var entry={"radius":radius,"key":key,"hit":result.duplicate(),"valid":true,"bounds":Rect2i(low,high-low+Vector2i.ONE)}
	if sweep_result_ring.size()==SWEEP_RESULT_LIMIT:
		var old:Dictionary=sweep_result_ring[sweep_result_cursor];sweep_results[old.radius].erase(old.key)
		if sweep_results[old.radius].is_empty():sweep_results.erase(old.radius)
		sweep_result_ring[sweep_result_cursor]=entry;sweep_result_cursor=(sweep_result_cursor+1)%SWEEP_RESULT_LIMIT
	else:sweep_result_ring.append(entry)
	if not sweep_results.has(radius):sweep_results[radius]={}
	sweep_results[radius][key]=entry
	return result

func invalidate_sweep_results(changed:Rect2i):
	if not use_sweep_local_invalidation or sweep_result_revision!=revision-1:return
	# The original wall_hit cell AABB includes the full swept circle plus its
	# contour jitter margin. Edits outside it cannot change any accepted hit.
	for entry:Dictionary in sweep_result_ring:
		if entry.valid and Rect2i(entry.bounds).intersects(changed):entry.valid=false;sweep_result_invalidations+=1
	sweep_result_revision=revision

func wall_hit(start: Vector2, finish: Vector2, radius: float = 0.0) -> Dictionary:
	if not enabled: return {}
	var area = Rect2(start, Vector2.ZERO).expand(finish).grow(radius + 6)
	var low = Vector2i((area.position / CELL).floor())
	var high = Vector2i((area.end / CELL).floor())
	var delta:Vector2=finish-start
	var squared:float=delta.length_squared()
	if squared<0.0000000001:return {}
	if use_near_contact_probe and radius>=1 and radius<=(512 if use_wide_near_contact else 64) and is_finite(squared) and squared>1024 and squared<=4096.0*4096.0 and start.abs().max(finish.abs()).x<32768 and start.abs().max(finish.abs()).y<32768:
		var near=near_contact_hit(start,finish,radius,delta,squared)
		if not near.is_empty():return near
	var extended_radius=radius>=64 or (use_native_small_sweeps and use_native_sweep and native_available)
	var local_limit=EXTENDED_SWEEP_DISTANCE if use_extended_sweeps and extended_radius else LOCAL_SWEEP_DISTANCE
	if use_sweep_neighborhoods and radius<=512 and squared<=local_limit*local_limit:
		if squared>LOCAL_SWEEP_DISTANCE*LOCAL_SWEEP_DISTANCE:extended_sweeps+=1
		return local_wall_hit(start,finish,radius,delta,squared)
	var query:Rect2=Rect2(start,Vector2.ZERO).expand(finish).grow(radius+.8)
	var earliest:float=INF
	var closest:ContourEdge
	var closest_row=2147483647
	var delta_y:float=finish.y-start.y
	var reverse_rows=use_sweep_clipping and delta_y<0
	for row in range(high.y-low.y+1):
		var y:int=high.y-row if reverse_rows else low.y+row
		var limit=minf(1,earliest) if use_sweep_clipping else 1.0
		if use_sweep_clipping and absf(delta_y)>.0001:
			# A nearer contact makes rows beyond its expanded footprint irrelevant.
			# Visit in travel order, with a conservative cell/jitter/radius margin.
			var minimum_time=((float(y+1)*CELL+radius+6-start.y) if reverse_rows else (float(y)*CELL-radius-6-start.y))/delta_y
			if minimum_time>limit+.0000001:break
		# Restrict each row to the swept corridor. A long diagonal ray must not
		# inspect every rock in its entire rectangular bounding box.
		var row_low = low.x
		var row_high = high.x
		if absf(delta_y) > 0.0001:
			var a = (float(y) * CELL - radius - 6 - start.y) / delta_y
			var b = (float(y + 1) * CELL + radius + 6 - start.y) / delta_y
			var enter = clampf(minf(a, b), 0, limit)
			var leave = clampf(maxf(a, b), 0, limit)
			var left = lerpf(start.x, finish.x, enter)
			var right = lerpf(start.x, finish.x, leave)
			row_low = floori((minf(left, right) - radius - 6) / CELL)
			row_high = floori((maxf(left, right) + radius + 6) / CELL)
		elif use_sweep_clipping and limit<1:
			var clipped_x=start.x+delta.x*limit
			row_low=floori((minf(start.x,clipped_x)-radius-6)/CELL)
			row_high=floori((maxf(start.x,clipped_x)+radius+6)/CELL)
		for item:ContourEdge in collision_row(y, row_low, row_high):
			if not item.bounds.intersects(query):continue
			var time:float=contour_time(item,start,delta,squared,radius)
			# Keep the original ascending-row winner for exact-time corner ties.
			if time<earliest or (closest!=null and time==earliest and y<closest_row):earliest=time;closest=item;closest_row=y
	if closest==null:return {}
	var position:Vector2=start+delta*earliest
	var contact:Vector2=Geometry2D.get_closest_point_to_segment(position,closest.a,closest.b)
	var normal:Vector2=(position-contact).normalized() if radius>0 else closest.normal
	return {"time":earliest,"normal":normal,"cell":closest.cell,"position":position}

func near_contact_hit(start:Vector2,finish:Vector2,radius:float,delta:Vector2,squared:float)->Dictionary:
	near_contact_probes+=1
	var query=Rect2(start,Vector2.ZERO).expand(finish).grow(radius+.8)
	var earliest:float=INF
	var closest:ContourEdge
	var edges=local_sweep_edges(start,radius,32.0)
	if use_native_sweep and native_available and not edges.is_empty():
		var result=_native_sweep_result(edges,start,delta,radius,32.0,query)
		if not result.is_empty():
			var index=int(result[0]);earliest=result[1]
			if index>=0 and earliest>=0 and earliest*sqrt(squared)<24.0:
				near_contact_hits+=1
				return sweep_contact(edges[index],start,delta,earliest,radius)
			near_contact_fallbacks+=1;return {}
	# Preserve the original full sweep arithmetic and ascending tie order.
	# The unused 8px ring keeps accepted contacts inside the cached neighborhood.
	for edge:ContourEdge in edges:
		if not edge.bounds.intersects(query):continue
		var time=contour_time(edge,start,delta,squared,radius)
		if time<earliest:earliest=time;closest=edge
	if closest!=null and earliest>=0 and earliest*sqrt(squared)<24.0:
		near_contact_hits+=1
		var position=start+delta*earliest
		var contact=Geometry2D.get_closest_point_to_segment(position,closest.a,closest.b)
		var normal=(position-contact).normalized() if radius>0 else closest.normal
		return {"time":earliest,"normal":normal,"cell":closest.cell,"position":position}
	near_contact_fallbacks+=1
	return {}

func _native_sweep_result(edges:Array,start:Vector2,delta:Vector2,radius:float,distance:float,query:Rect2)->PackedFloat64Array:
	var step=32.0 if use_wide_sweep_tiles and radius>=64 else SWEEP_NEIGHBORHOOD_STEP
	var tile=Vector3i(floori(start.x/step),floori(start.y/step),int(distance))
	if use_extended_sweeps and radius>=64 and distance>LOCAL_SWEEP_DISTANCE:tile.z=0
	return native_accel.scan(edges,sweep_neighborhoods[radius][tile],start,delta,radius,query)

func sweep_contact(edge:ContourEdge,start:Vector2,delta:Vector2,time:float,radius:float)->Dictionary:
	var position:Vector2=start+delta*time
	var contact:Vector2=Geometry2D.get_closest_point_to_segment(position,edge.a,edge.b)
	var normal:Vector2=(position-contact).normalized() if radius>0 else edge.normal
	return {"time":time,"normal":normal,"cell":edge.cell,"position":position}

func local_sweep_edges(start:Vector2,radius:float,distance:float)->Array:
	var step=32.0 if use_wide_sweep_tiles and radius>=64 else SWEEP_NEIGHBORHOOD_STEP
	var tile=Vector3i(floori(start.x/step),floori(start.y/step),int(distance))
	# Only the added 16/32px cases share a growable entry. Keep the existing
	# tight 1/2/4/8px neighborhoods for ordinary movement and short slides.
	var growable=use_extended_sweeps and radius>=64 and distance>LOCAL_SWEEP_DISTANCE
	if growable:tile.z=0
	var replacing=sweep_neighborhoods.has(radius) and sweep_neighborhoods[radius].has(tile)
	if replacing:
		var cached:Dictionary=sweep_neighborhoods[radius][tile]
		if not growable or float(cached.distance)>=distance:return cached.edges
		sweep_neighborhood_grows+=1
	# Every sweep up to this bound fits in a conservative disk. Retain
	# only edges that can intersect its moving circumference, in original order.
	# Large boss footprints otherwise scan dozens of rows of irrelevant edges
	# on every tiny slide along the same wall.
	var center=(Vector2(tile.x,tile.y)+Vector2.ONE*.5)*step
	var margin=step*sqrt(.5)+distance+.01
	var outer=radius+margin;var inner=maxf(0,radius-margin)
	var low=Vector2i(((center-Vector2.ONE*(outer+6))/CELL).floor())
	var high=Vector2i(((center+Vector2.ONE*(outer+6))/CELL).floor())
	var edges:Array=[]
	for y in range(low.y,high.y+1):
		for edge:ContourEdge in collision_row(y,low.x,high.x):
			if Geometry2D.get_closest_point_to_segment(center,edge.a,edge.b).distance_squared_to(center)>outer*outer:continue
			# An edge wholly inside the circle for every start cannot yield an
			# entering contact. Penetration recovery still uses wall_blocked.
			if inner>0 and center.distance_squared_to(edge.a)<inner*inner and center.distance_squared_to(edge.b)<inner*inner:continue
			edges.append(edge)
	if not replacing and sweep_neighborhood_order.size()>=SWEEP_NEIGHBORHOOD_LIMIT:
		var oldest:Array=sweep_neighborhood_order.pop_front()
		sweep_neighborhoods[oldest[0]].erase(oldest[1])
		if sweep_neighborhoods[oldest[0]].is_empty():sweep_neighborhoods.erase(oldest[0])
	if not sweep_neighborhoods.has(radius):sweep_neighborhoods[radius]={}
	sweep_neighborhoods[radius][tile]={"edges":edges,"bounds":Rect2i(low,high-low+Vector2i.ONE),"distance":distance}
	if not replacing:sweep_neighborhood_order.append([radius,tile])
	return edges

func local_wall_hit(start:Vector2,finish:Vector2,radius:float,delta:Vector2,squared:float)->Dictionary:
	var query=Rect2(start,Vector2.ZERO).expand(finish).grow(radius+.8)
	var earliest:float=INF
	var closest:ContourEdge
	var distance=1.0 if squared<=1 else (2.0 if squared<=4 else (4.0 if squared<=16 else LOCAL_SWEEP_DISTANCE))
	if squared>64:distance=16.0 if squared<=256 else EXTENDED_SWEEP_DISTANCE
	var edges=local_sweep_edges(start,radius,distance)
	if use_native_sweep and native_available and not edges.is_empty():
		var result=_native_sweep_result(edges,start,delta,radius,distance,query)
		if not result.is_empty():return {} if result[0]<0 else sweep_contact(edges[int(result[0])],start,delta,result[1],radius)
	for edge:ContourEdge in edges:
		if not edge.bounds.intersects(query):continue
		var time:float=contour_time(edge,start,delta,squared,radius)
		if time<earliest:earliest=time;closest=edge
	if closest==null:return {}
	var position:Vector2=start+delta*earliest
	var contact:Vector2=Geometry2D.get_closest_point_to_segment(position,closest.a,closest.b)
	var normal:Vector2=(position-contact).normalized() if radius>0 else closest.normal
	return {"time":earliest,"normal":normal,"cell":closest.cell,"position":position}

func contour_time(edge:ContourEdge,start:Vector2,delta:Vector2,squared:float,radius:float)->float:
	# Keep the same face/circular-corner sweep, but allocate one hit dictionary
	# for the winning contact. Static types avoid Variant math on every edge.
	var earliest:float=INF
	var n: Vector2 = edge.normal
	var speed:float = n.dot(delta)
	if speed < -0.0000001:
		var time:float = (radius - n.dot(start - edge.a)) / speed
		if time >= 0 and time <= 1:
			var along:float = (start + delta * time - n * radius - edge.a).dot(edge.delta) / edge.length_squared
			if along >= 0 and along <= 1: earliest = time
	if radius > 0:
		for i in 2:
			var vertex:Vector2=edge.a if i==0 else edge.b
			# The native helper also reports exit contacts for inside starts; the
			# movement sweep only accepts the entering root, as before.
			if start.distance_squared_to(vertex)<radius*radius:continue
			var time:float=Geometry2D.segment_intersects_circle(start,start+delta,vertex,radius)
			if time >= 0 and time <= 1 and time < earliest: earliest = time
	return earliest

func move(start: Vector2, desired: Vector2, radius: float) -> Vector2:
	if not enabled:return super.move(start,desired,radius)
	if radius>64:return move_contour(start,desired,radius)
	# A verified empty disk contains every straight motion between its points.
	# Cache a conservative disk around a 16px cell, including a subpixel skin;
	# open-space movement then needs no repeated overlap/sweep queries. Close
	# wall contact retains the exact contour solver below.
	var free_key=Vector3i(floori(start.x/move_certificate_step),floori(start.y/move_certificate_step),ceili(radius/8.0)*8)
	var free_center=(Vector2(free_key.x,free_key.y)+Vector2.ONE*.5)*move_certificate_step
	if radius<=64 and desired.distance_squared_to(free_center)<=move_certificate_step*move_certificate_step:
		if not free_regions.has(free_key):
			if free_regions.size()>=8192:
				var oldest=free_regions.keys()
				for i in 128:
					var old:Vector3i=oldest[i]
					if not free_regions[old]:
						var tile=Vector2i(old.x,old.y)
						blocked_free_regions[tile].erase(old.z)
						if blocked_free_regions[tile].is_empty():blocked_free_regions.erase(tile)
					free_regions.erase(old)
			free_regions[free_key]=not blocked(free_center,float(free_key.z)+move_certificate_step+.5)
			if not free_regions[free_key]:
				var tile=Vector2i(free_key.x,free_key.y)
				if not blocked_free_regions.has(tile):blocked_free_regions[tile]={}
				blocked_free_regions[tile][free_key.z]=true
			free_radii[free_key.z]=true
		if free_regions[free_key]:return desired
	return move_contour(start,desired,radius)

func move_contour(start:Vector2,desired:Vector2,radius:float)->Vector2:
	var legacy_area=Rect2(start,Vector2.ZERO).expand(desired).grow(radius*2)
	var destination=desired if legacy_area.position.abs().max(legacy_area.end.abs()).length_squared()<1000*1000 else super.move(start,desired,radius)
	var point = start
	var remaining = destination - start
	# Consecutive slides at an irregular corner can end a fraction inside an
	# adjacent expanded face. Resolve that tiny overlap before the next sweep.
	if wall_blocked(point,radius):
		point=movement_recovery(point,radius,true) if use_recovery_cache and radius<=512 else recover_penetration(point,radius)
	var contact_normals = PackedVector2Array()
	var intended_remaining = remaining
	for iteration in 3:
		if remaining.length_squared() < 0.0000001: break
		var hit = movement_wall_hit(point,point+remaining,radius) if use_sweep_result_cache and radius>=64 and radius<=512 else wall_hit(point,point+remaining,radius)
		if hit.is_empty(): point += remaining; break
		var travel = maxf(0, float(hit.time) - 0.35 / maxf(0.35, remaining.length()))
		point += remaining * travel
		intended_remaining *= 1.0 - travel
		var normal: Vector2 = hit.normal
		contact_normals.append(normal)
		# Clip the original intent against every contacted face together.
		# Re-projecting an already clipped slide could turn it backwards and
		# alternate between two chipped faces forever under the same input.
		remaining = intended_remaining - normal * minf(0, intended_remaining.dot(normal)) if contact_normals.size() == 1 else clip_contact_motion(intended_remaining, contact_normals)
	return point

static func clip_contact_motion(intent: Vector2, normals: PackedVector2Array) -> Vector2:
	# In 2D the closest feasible motion is the intent, a face tangent, or zero
	# at the crease. Every candidate must satisfy all encountered half-planes.
	var best = Vector2.ZERO
	var error = intent.length_squared()
	for normal in normals:
		var candidate = intent - normal * minf(0, intent.dot(normal))
		var valid = true
		for other in normals:
			if candidate.dot(other) < -0.00001:
				valid = false
				break
		if valid and candidate.distance_squared_to(intent) < error:
			best = candidate
			error = candidate.distance_squared_to(intent)
	return best

func clear_recovery_results():
	recovery_results.clear();recovery_ring.clear();recovery_cursor=0;recovery_revision=-1

func movement_recovery(point:Vector2,radius:float,known_blocked:bool=false)->Vector2:
	# Recovery depends on the exact starting footprint, not this frame's dt or
	# intended displacement. An actor resting at a corner otherwise repeats
	# the same filled-polygon recovery even when every sweep has a different end.
	if recovery_revision!=revision:
		clear_recovery_results();recovery_revision=revision
	if recovery_results.has(radius) and recovery_results[radius].has(point):
		var cached:Dictionary=recovery_results[radius][point]
		if cached.valid:recovery_hits+=1;return cached.result
	recovery_misses+=1
	var result=recover_penetration(point,radius) if known_blocked or wall_blocked(point,radius) else point
	if recovery_results.has(radius) and recovery_results[radius].has(point):
		var cached:Dictionary=recovery_results[radius][point]
		cached.result=result;cached.valid=true
		return result
	var low=Vector2i(((point-Vector2.ONE*(radius+CELL))/CELL).floor())
	var high=Vector2i(((point+Vector2.ONE*(radius+CELL))/CELL).floor())
	var entry={"radius":radius,"point":point,"result":result,"valid":true,"bounds":Rect2i(low,high-low+Vector2i.ONE)}
	if recovery_ring.size()==RECOVERY_RESULT_LIMIT:
		var old:Dictionary=recovery_ring[recovery_cursor];recovery_results[old.radius].erase(old.point)
		if recovery_results[old.radius].is_empty():recovery_results.erase(old.radius)
		recovery_ring[recovery_cursor]=entry;recovery_cursor=(recovery_cursor+1)%RECOVERY_RESULT_LIMIT
	else:recovery_ring.append(entry)
	if not recovery_results.has(radius):recovery_results[radius]={}
	recovery_results[radius][point]=entry
	return result

func invalidate_recovery_results(changed:Rect2i):
	# All recovery reads are inside radius+CELL: filled pieces use this exact
	# cell rectangle; the <=2px lip repair's clearance queries fit inside it.
	# A distant bite cannot change a resting actor's response. Invalid entries
	# keep their existing ring slot, avoiding duplicate keys during excavation.
	if recovery_revision!=revision-1:return
	for entry:Dictionary in recovery_ring:
		if entry.valid and Rect2i(entry.bounds).intersects(changed):entry.valid=false;recovery_invalidations+=1
	recovery_revision=revision

func recover_penetration(point:Vector2,radius:float)->Vector2:
	var lip=separate_lip(point,radius)
	if lip!=Vector2.INF:return lip
	var shapes:Array=[]
	var low=Vector2i(((point-Vector2.ONE*(radius+CELL))/CELL).floor())
	var high=Vector2i(((point+Vector2.ONE*(radius+CELL))/CELL).floor())
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):shapes.append_array(cell_shape(Vector2i(x,y)).pieces)
	var clear=safe_among(point,radius,shapes)
	return clear if point.distance_squared_to(clear)<CELL*CELL else point

func separate_lip(point:Vector2,radius:float)->Vector2:
	# Repair subpixel lip overlap against the exposed boundary, rather than
	# oscillating through internal tessellation faces. Accept only <=2px moves
	# that pass the complete original clearance query; deeper recovery retains
	# the filled-polygon solver above.
	var low=Vector2i(((point-Vector2.ONE*(radius+6))/CELL).floor())
	var high=Vector2i(((point+Vector2.ONE*(radius+6))/CELL).floor())
	var best=Vector2.INF;var distance=4.0
	for y in range(low.y,high.y+1):
		for edge:ContourEdge in collision_row(y,low.x,high.x):
			var contact=Geometry2D.get_closest_point_to_segment(point,edge.a,edge.b)
			var normal=(point-contact).normalized()
			if normal.dot(edge.normal)<=0:normal=edge.normal
			var candidate=contact+normal*(radius+.4)
			var squared=candidate.distance_squared_to(point)
			if squared<distance and not wall_blocked(candidate,radius):best=candidate;distance=squared
	return best

func chamber_candidates(point:Vector2,radius:float)->Array[Vector2]:
	# Whole enemy formations can be much wider than a corridor. Searching 720
	# concentric probes for each new map node caused quarter-second stalls.
	# Try nearby chamber interiors first, then verify the full circular footprint
	# against the same exact rock/legacy collisions before accepting a placement.
	var candidates:Array[Vector3]=[Vector3(-80,0,280),Vector3(760,0,230)]
	var region=Vector2i((point/ROOM_STEP).floor())
	for y in range(-1,3):
		for x in range(-1,3):
			var id=region+Vector2i(x,y)
			if id in [Vector2i.ZERO,Vector2i.RIGHT]:continue
			var n=noise_id(id,713)
			var room=room_at(id)
			candidates.append(Vector3(room.x,room.y,minf(335+n%70,290+(n/73)%65)-20))
	var chamber_points:Array[Vector2]=[]
	for entry:Vector3 in candidates:
		if radius>entry.z:continue
		var center=Vector2(entry.x,entry.y)
		# Invert the generation warp; the final physical check remains decisive.
		var candidate=center
		for i in 3:
			var warp=Vector2(sin(candidate.y*.013)*26+sin(candidate.y*.027+candidate.x*.011)*12,sin(candidate.x*.009)*25+sin(candidate.x*.019-candidate.y*.012)*13)
			candidate=center-warp
		var toward=point-candidate
		candidate+=toward.limit_length(maxf(0,entry.z-radius-30))
		chamber_points.append(candidate)
	chamber_points.sort_custom(func(a,b):return a.distance_squared_to(point)<b.distance_squared_to(point))
	return chamber_points

func safe_position(point: Vector2, radius: float) -> Vector2:
	if not enabled: return super.safe_position(point, radius)
	if not blocked(point, radius): return point
	for candidate:Vector2 in chamber_candidates(point,radius):
		if not blocked(candidate,radius):return candidate
	# Search close rings first; preserve whole-prefab formation footprints.
	for ring in range(1, 37):
		for i in 20:
			var candidate = point + Vector2.from_angle(float(i) * TAU / 20.0) * ring * 48.0
			if not blocked(candidate, radius): return candidate
	return super.safe_position(point, radius)

func prepare_placement(memory:Dictionary,requested:Vector2,radius:float)->bool:
	# New map columns are several chambers offscreen. Warm one small batch of
	# their exact placement geometry per frame before spawning a whole prefab.
	if memory.is_empty():
		var candidates:Array[Vector2]=[requested]
		candidates.append_array(chamber_candidates(requested,radius))
		memory.candidates=candidates;memory.which=0;memory.cursor=-1
	if memory.which>=memory.candidates.size():
		memory.point=requested;memory.split=true;memory.revision=revision
		return true
	var at:Vector2=memory.candidates[memory.which]
	if memory.cursor<0:
		if wall_blocked(at):memory.which+=1;return false
		memory.low=Vector2i(((at-Vector2.ONE*(radius+6))/CELL).floor())
		memory.high=Vector2i(((at+Vector2.ONE*(radius+6))/CELL).floor())
		memory.cursor=0
	var width:int=memory.high.x-memory.low.x+1
	var count:int=width*(memory.high.y-memory.low.y+1)
	if memory.cursor<count:
		var began=Time.get_ticks_usec()
		var limit=mini(count,int(memory.cursor)+replay_spawn_prewarm_cells) if replay_spawn_prewarm_cells>0 else count
		while memory.cursor<limit:
			var index=int(memory.cursor)
			cell_shape(Vector2i(memory.low)+Vector2i(index%width,index/width));memory.cursor+=1
			if replay_spawn_prewarm_cells<=0 and Time.get_ticks_usec()-began>=750:break
		return false
	if not blocked(at,radius):
		memory.point=at;memory.radius=radius;memory.revision=revision
		return true
	memory.which+=1;memory.cursor=-1
	return false

func clear_segment(start: Vector2, finish: Vector2, radius: float = 0.0) -> bool:
	if not enabled: return super.clear_segment(start, finish, radius)
	# One continuous sweep shares the movement contour, instead of repeating a
	# circle/rock overlap query every 22px along the same route.
	if wall_blocked(start,radius) or wall_blocked(finish,radius) or not wall_hit(start,finish,radius).is_empty():return false
	return super.clear_segment(start, finish, radius)

func ray_clear(start: Vector2, finish: Vector2) -> bool:
	if not enabled: return true
	return not wall_blocked(start) and not wall_blocked(finish) and wall_hit(start,finish).is_empty()

func _mining_contact(point: Vector2, intent: Vector2, facing: Vector2, radius: float, dt: float) -> Dictionary:
	mining_active = false
	if not enabled or dt <= 0 or intent.length_squared() < 0.05: return {}
	var direction = intent.normalized()
	if facing.dot(direction) < 0.4: return {}
	# Start outside the same swept footprint used by movement. Expanding the
	# radius here would put a resting head inside the wall and hide its first hit.
	var hit = wall_hit(point, point + direction * 12.0, radius)
	# A shallow fractured lip can still stop forward travel. Accept every
	# approaching face; only a tangent or receding side wall should not chew.
	if hit.is_empty() or Vector2(hit.normal).dot(direction) >= -0.001: return {}
	if hit.has("cell") and not can_excavate(hit.cell): return {}
	mining_active = true
	mining_point = point + direction * (radius + 10)
	mining_normal = hit.normal
	mining_surface = Vector2(hit.position) - mining_normal * radius
	return hit

func dig(point: Vector2, intent: Vector2, facing: Vector2, radius: float, dt: float, strong: bool = false):
	var hit := _mining_contact(point, intent, facing, radius, dt)
	if hit.is_empty():
		bite_timer = 0
		return
	var direction := intent.normalized()
	bite_timer += minf(dt, 0.1)
	if bite_timer < BITE_INTERVAL: return
	bite_timer -= BITE_INTERVAL; bite_serial += 1
	var contact: Vector2i = hit.get("cell", Vector2i((mining_point / CELL).floor()))
	var removed = 0
	var changed_low = Vector2i.MAX
	var changed_high = Vector2i.MIN
	for cell in _mining_cells(point, direction, contact):
		if not can_excavate(cell) or not solid(cell): continue
		var data = chunk_at(chunk_id(cell))
		var index = cell_index(cell)
		var health = durability(cell)
		var damage = mini(health, int(data.damage.get(index, 0)) + bite_damage(cell, strong))
		data.damage[index] = damage; data.damage_version += 1
		var value = 2 if ore(cell) > 0 else 0
		var paid = int(data.paid.get(index, 0))
		var earned = floori(float(damage * value) / health)
		if earned > paid:
			var amount = mining_yield(cell, earned - paid)
			data.paid[index] = earned
			if amount > 0:
				var drop = point - direction * 10 + direction.orthogonal() * float((noise_id(cell) % 21) - 10)
				loot_events.append({"position": drop, "value": amount, "pack": false, "cave_ore": true})
				ore_total += amount
		if damage >= health:
			data.solid[index] = 0; data.damage.erase(index)
			data.version += 1
			removed += 1; removed_count += 1
			# Opening either side of a corner also changes its curve. Refresh
			# the shared collision/paint contour, including diagonal chunks.
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var neighbor_cell = cell + Vector2i(dx, dy)
					changed_low=changed_low.min(neighbor_cell);changed_high=changed_high.max(neighbor_cell)
					geometry.erase(neighbor_cell)
					var patch=Vector2i((Vector2(neighbor_cell)/DRAW_PATCH).floor())
					patch_versions[patch]=int(patch_versions.get(patch,0))+1
					var neighbor_id = chunk_id(neighbor_cell)
					if neighbor_id != chunk_id(cell) and chunks.has(neighbor_id): chunks[neighbor_id].version += 1
	if removed > 0:
		invalidate_excavation(Rect2i(changed_low,changed_high-changed_low+Vector2i.ONE),point)
	events.append({"position": mining_point, "normal": -direction, "serial": bite_serial, "broken": removed > 0})

func invalidate_excavation(changed: Rect2i, point: Vector2):
	for key:Vector3i in collision_rows.keys():
		if key.z>=changed.position.y and key.z<changed.end.y and key.x<changed.end.x and key.y>=changed.position.x:collision_rows.erase(key)
	for i in range(sweep_neighborhood_order.size()-1,-1,-1):
		var key:Array=sweep_neighborhood_order[i]
		if not sweep_neighborhoods[key[0]][key[1]].bounds.intersects(changed):continue
		sweep_neighborhoods[key[0]].erase(key[1]);sweep_neighborhood_order.remove_at(i)
		if sweep_neighborhoods[key[0]].is_empty():sweep_neighborhoods.erase(key[0])
	# Excavation only removes material: certified empty disks stay valid.
	var free_low=Vector2i(((Vector2(changed.position)*CELL-Vector2.ONE*104)/move_certificate_step).floor())
	var free_high=Vector2i(((Vector2(changed.end)*CELL+Vector2.ONE*104)/move_certificate_step).floor())
	for y in range(free_low.y,free_high.y+1):
		for x in range(free_low.x,free_high.x+1):
			var tile=Vector2i(x,y)
			if not blocked_free_regions.has(tile):continue
			for radius_bucket in blocked_free_regions[tile]:free_regions.erase(Vector3i(x,y,radius_bucket))
			blocked_free_regions.erase(tile)
	revision += 1
	nav_opening_revision = revision
	nav_opening_bounds = Rect2(Vector2(changed.position) * CELL, Vector2(changed.size) * CELL)
	if nav_clear_certificate_revision==revision-1:nav_clear_certificate_revision=revision
	invalidate_sweep_results(changed)
	invalidate_wall_overlap_memo(changed)
	native_overlap_cache.invalidate(changed,revision)
	if material_certificate_revision==revision-1:material_certificate_revision=revision
	# Every affected chunk version has advanced, including seam neighbors.
	if collision_block_revision==revision-1:collision_block_revision=revision
	invalidate_recovery_results(changed)
	var previous_dirty=navigation_dirty_cells
	navigation_dirty_cells=changed
	invalidate_navigation(point, 160.0)
	navigation_dirty_cells=previous_dirty

func _mining_cells(point: Vector2, direction: Vector2, _contact: Vector2i) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	var low = Vector2i(((point - Vector2.ONE * 82) / CELL).floor())
	var high = Vector2i(((point + Vector2.ONE * 82) / CELL).floor())
	# Keep a tapered bite in the fractured rock terrain.
	var width = 55.0 + sin(point.x * 0.028 + point.y * 0.023) * 3.0
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell = Vector2i(x, y)
			var offset = (Vector2(cell) + Vector2.ONE * 0.5) * CELL - point
			var forward = offset.dot(direction)
			var sideways = absf(offset.cross(direction))
			var brush = Vector2((forward - 28.0) / 43.0, sideways / width)
			if forward < 4 or brush.length_squared() > 1.0: continue
			targets.append(cell)
	return targets

func nav_passable(id: Vector2i, radius: int) -> bool:
	var key = Vector3i(id.x, id.y, radius)
	if nav_open.size() > 60000:nav_open.clear();nav_clear_certificates.clear()
	var center=(Vector2(id)+Vector2.ONE*.5)*NAV_STEP
	if not nav_open.has(key):nav_open[key]=not blocked(center,radius)
	if use_local_nav_invalidation and nav_open[key]:
		if nav_clear_certificate_revision!=revision:nav_clear_certificates.clear();nav_clear_certificate_revision=revision
		if not nav_clear_certificates.has(key):
			# Marching vertices are rounded independently to float32. A deletion
			# can move an otherwise shared boundary out by a fraction of an ULP.
			# Only circles clear beyond that resolution may survive excavation.
			var coordinate=maxf(absf(center.x),absf(center.y))+radius+CELL*2.0
			var margin=maxf(.0001,coordinate*.0000005)
			nav_clear_certificates[key]=not blocked(center,radius+margin)
			nav_clear_certificate_checks+=1
	return nav_open[key]

func navigation(target: Vector2, radius: float) -> Dictionary:
	return navigation_for_clearance(target, ceili(maxf(8, radius) / 8.0) * 8)

func navigation_for_clearance(target: Vector2, bucket: int) -> Dictionary:
	var goal = Vector2i((target / NAV_STEP).floor())
	if not nav_grids.has(bucket) or not Rect2i(nav_grids[bucket].region).grow(-12).has_point(goal):
		var grid = AStarGrid2D.new()
		var region = Rect2i(goal - Vector2i(40, 40), Vector2i(81, 81))
		grid.region = region; grid.cell_size = Vector2.ONE * NAV_STEP; grid.offset = Vector2.ONE * NAV_STEP * 0.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.update()
		if use_shared_nav_paths:nav_path_memo.touch(grid)
		# Unknown cells remain blocked until checked. Preparing all 6,561 cells
		# synchronously used to freeze the first enemy that needed a detour.
		grid.fill_solid_region(region, true)
		if use_shared_nav_paths:nav_path_memo.touch(grid)
		var ready_stride=ceili(float(region.size.x)/32.0)
		var ready_rows:Array[int]=[];ready_rows.resize(region.size.y*ready_stride);ready_rows.fill(0)
		nav_grids[bucket] = {"grid": grid, "region": region, "radius": bucket, "filled": {},"preparing":{},"prepared":{},"ready_rows":ready_rows,"ready_stride":ready_stride,"ready_valid":true,"ready_count":0}
	return nav_grids[bucket]

func rebuild_navigation_ready(data:Dictionary):
	var region:Rect2i=data.region
	var stride=ceili(float(region.size.x)/32.0)
	var rows:Array[int]=[];rows.resize(region.size.y*stride);rows.fill(0)
	for id:Vector2i in data.filled:
		if not region.has_point(id):continue
		var local=id-region.position
		var index=local.y*stride+(local.x>>5)
		rows[index]=rows[index]|(1<<(local.x&31))
	data.ready_rows=rows;data.ready_stride=stride;data.ready_valid=true;data.ready_count=data.filled.size()
	nav_ready_rebuilds+=1

func navigation_row_ready(rows:Array,stride:int,y:int,left:int,right:int)->bool:
	# Use 32-bit words inside 64-bit integers, so a full word never touches
	# the sign bit. Bounds are relative to the AStar region, including seams.
	while left<right:
		var shift=left&31
		var count=mini(32-shift,right-left)
		var mask=((1<<count)-1)<<shift
		if (int(rows[y*stride+(left>>5)])&mask)!=mask:return false
		left+=count
	return true

func prepare_navigation_legacy(data:Dictionary,origin:Vector2,target:Vector2,margin:int)->bool:
	# Keep the comparison loop free of per-cell instrumentation/bitmap work.
	# Cursor differences count visited cells once at each exit instead.
	var start=Vector2i((origin/NAV_STEP).floor())
	var goal=Vector2i((target/NAV_STEP).floor())
	var low=start.min(goal);var high=start.max(goal)
	var wanted=Rect2i(low,high-low+Vector2i.ONE).grow(margin).intersection(data.region)
	if data.prepared.has(wanted):return true
	data.ready_valid=false
	var cursor=int(data.preparing.get(wanted,0));var original_cursor=cursor
	var count=wanted.size.x*wanted.size.y
	var memo_dirty = false
	while cursor<count:
		if nav_budget_active and (nav_cells_left<=0 or nav_prepare_us+chase_probe_us>=nav_prepare_limit_usec):
			data.preparing[wanted]=cursor;nav_scanned_cells+=cursor-original_cursor;return false
		var id=wanted.position+Vector2i(cursor%wanted.size.x,cursor/wanted.size.x)
		cursor+=1
		if data.filled.has(id):continue
		var began=Time.get_ticks_usec()
		if nav_passable(id, data.radius):
			data.grid.set_point_solid(id, false)
			if use_shared_nav_paths and not memo_dirty:
				nav_path_memo.touch(data.grid)
				memo_dirty = true
		data.filled[id]=true;nav_cells_left-=1
		nav_prepare_us+=Time.get_ticks_usec()-began
	nav_scanned_cells+=cursor-original_cursor
	data.preparing.erase(wanted)
	if data.prepared.size()>=256:data.prepared.clear()
	data.prepared[wanted]=true
	return true

func prepare_navigation(data: Dictionary, origin: Vector2, target: Vector2, margin: int) -> bool:
	if not use_nav_row_skip:return prepare_navigation_legacy(data,origin,target,margin)
	var start = Vector2i((origin / NAV_STEP).floor())
	var goal = Vector2i((target / NAV_STEP).floor())
	var low = start.min(goal); var high = start.max(goal)
	var wanted = Rect2i(low, high - low + Vector2i.ONE).grow(margin).intersection(data.region)
	if data.prepared.has(wanted):return true
	if not data.get("ready_valid",false) or int(data.get("ready_count",-1))!=data.filled.size():rebuild_navigation_ready(data)
	var cursor=int(data.preparing.get(wanted,0))
	var count=wanted.size.x*wanted.size.y
	var scanned=0
	var first=true
	var region:Rect2i=data.region
	var memo_dirty = false
	while cursor<count:
		if nav_budget_active and (nav_cells_left<=0 or nav_prepare_us+chase_probe_us>=nav_prepare_limit_usec):
			data.preparing[wanted]=cursor;nav_scanned_cells+=scanned;return false
		var column=cursor%wanted.size.x
		if first or column==0:
			var row=cursor/wanted.size.x
			var left=wanted.position.x+column-region.position.x
			var remaining=wanted.size.x-column
			nav_row_tests+=1
			if navigation_row_ready(data.ready_rows,data.ready_stride,wanted.position.y+row-region.position.y,left,left+remaining):
				cursor+=remaining;nav_skipped_rows+=1;nav_skipped_cells+=remaining
				first=false;continue
		first=false
		var id=wanted.position+Vector2i(cursor%wanted.size.x,cursor/wanted.size.x)
		cursor+=1;scanned+=1
		if data.filled.has(id):continue
		var began=Time.get_ticks_usec()
		# Unprepared cells are already solid. Only a newly open cell changes
		# the solver graph, and one invalidation covers this entire batch.
		if nav_passable(id, data.radius):
			data.grid.set_point_solid(id, false)
			if use_shared_nav_paths and not memo_dirty:
				nav_path_memo.touch(data.grid)
				memo_dirty = true
		data.filled[id]=true;nav_cells_left-=1
		nav_prepare_us+=Time.get_ticks_usec()-began
		var local=id-region.position
		var index=local.y*int(data.ready_stride)+(local.x>>5)
		data.ready_rows[index]=int(data.ready_rows[index])|(1<<(local.x&31))
		data.ready_count+=1
	nav_scanned_cells+=scanned
	data.preparing.erase(wanted)
	if data.prepared.size()>=256:data.prepared.clear()
	data.prepared[wanted]=true
	return true

func invalidate_navigation(point: Vector2, reach: float):
	nav_invalidation_calls+=1
	if use_local_nav_invalidation and navigation_dirty_cells.has_area():
		invalidate_navigation_excavation(navigation_dirty_cells);return
	for data in nav_grids.values():
		data.prepared.clear();data.preparing.clear()
		if not use_nav_row_skip:data.ready_valid=false
		var low = Vector2i(((point - Vector2.ONE * (reach + data.radius)) / NAV_STEP).floor())
		var high = Vector2i(((point + Vector2.ONE * (reach + data.radius)) / NAV_STEP).floor())
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var id = Vector2i(x, y)
				var key=Vector3i(x,y,data.radius)
				nav_open.erase(key);nav_clear_certificates.erase(key)
				# Reopen dirty clearance cells through the existing per-frame budget.
				# A bite must not synchronously test hundreds of circles for every
				# actor radius. Movement still sweeps the actual rock each tick.
				if data.filled.has(id):
					data.filled.erase(id);data.grid.set_point_solid(id,true)
					if use_shared_nav_paths:nav_path_memo.touch(data.grid)
					nav_invalidation_cells+=1
					if data.get("ready_valid",false) and Rect2i(data.region).has_point(id):
						var local=id-Vector2i(data.region.position)
						var index=local.y*int(data.ready_stride)+(local.x>>5)
						data.ready_rows[index]=int(data.ready_rows[index])&~(1<<(local.x&31));data.ready_count-=1

func invalidate_navigation_excavation(changed:Rect2i):
	if nav_clear_certificate_revision!=revision:nav_clear_certificates.clear();nav_clear_certificate_revision=revision
	# Every changed cell's fractured polygon lies inside its jittered quad.
	# Its vertex jitter is <4px; include float32 coordinate roundoff as well.
	var bounds=Rect2(Vector2(changed.position)*CELL,Vector2(changed.size)*CELL)
	var coordinate=maxf(bounds.position.abs().max(bounds.end.abs()).x,bounds.position.abs().max(bounds.end.abs()).y)
	bounds=bounds.grow(4.0+coordinate*.000001)
	for data in nav_grids.values():
		var radius:float=data.radius
		var low=Vector2i(((bounds.position-Vector2.ONE*radius)/NAV_STEP-Vector2.ONE*.5).ceil())
		var high=Vector2i(((bounds.end+Vector2.ONE*radius)/NAV_STEP-Vector2.ONE*.5).floor())
		var changed_grid=false
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var id=Vector2i(x,y);var key=Vector3i(x,y,int(radius))
				var filled=data.filled.has(id)
				# Retain only clear circles with a measured float32 safety margin.
				# Exact tangencies follow the old dirty/recheck path, including
				# externally filled AStar cells without a clearance certificate.
				if nav_clear_certificates.get(key,false) and (nav_open.get(key,false) or (filled and not data.grid.is_point_solid(id))):
					nav_invalidation_clear_kept+=1;continue
				var center=(Vector2(id)+Vector2.ONE*.5)*NAV_STEP
				if center.distance_squared_to(center.clamp(bounds.position,bounds.end))>radius*radius:
					nav_invalidation_outside_kept+=1;continue
				if nav_open.get(key,false) or (filled and not data.grid.is_point_solid(id)):nav_invalidation_fragile_clear+=1
				nav_open.erase(key);nav_clear_certificates.erase(key)
				if not filled:continue
				data.filled.erase(id);data.grid.set_point_solid(id,true);changed_grid=true;nav_invalidation_cells+=1
				if use_shared_nav_paths:nav_path_memo.touch(data.grid)
				if data.get("ready_valid",false):
					var local=id-Vector2i(data.region.position)
					var index=local.y*int(data.ready_stride)+(local.x>>5)
					data.ready_rows[index]=int(data.ready_rows[index])&~(1<<(local.x&31));data.ready_count-=1
		if changed_grid:
			data.prepared.clear();data.preparing.clear()
		else:nav_invalidation_grids_unchanged+=1

func nearest_nav(id: Vector2i, data: Dictionary) -> Vector2i:
	if data.region.has_point(id) and not data.grid.is_point_solid(id): return id
	for ring in range(1, 9):
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring: continue
				var candidate = id + Vector2i(x, y)
				if data.region.has_point(candidate) and not data.grid.is_point_solid(candidate): return candidate
	return Vector2i(2147483647, 2147483647)

func reachable_nav_start(origin: Vector2, radius: float, data: Dictionary, memory: Dictionary) -> Vector2i:
	var saved: Vector2i = memory.get("cave_entry_id", Vector2i(2147483647, 2147483647))
	if memory.get("cave_entry_from", Vector2.INF) == origin and memory.get("cave_entry_radius", -1.0) == radius and data.region.has_point(saved) and not data.grid.is_point_solid(saved):
		return saved
	var cell = Vector2i((origin / NAV_STEP).floor())
	var candidate = nearest_nav(cell, data)
	if candidate.x == 2147483647: return candidate
	if clear_segment(origin, data.grid.get_point_position(candidate), radius):
		memory.cave_entry_id = candidate; memory.cave_entry_from = origin; memory.cave_entry_radius = radius
		return candidate
	# The closest grid cell can be on the other side of a thin wall or corner.
	# Only connect A* to points the actor can physically reach from its pose.
	var best = Vector2i(2147483647, 2147483647)
	var distance = INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var id = cell + Vector2i(x, y)
			if id == candidate or not data.region.has_point(id) or data.grid.is_point_solid(id): continue
			var at: Vector2 = data.grid.get_point_position(id)
			var distance_sq = origin.distance_squared_to(at)
			if distance_sq < distance and clear_segment(origin, at, radius):
				best = id
				distance = distance_sq
	if best.x != 2147483647:
		memory.cave_entry_id = best; memory.cave_entry_from = origin; memory.cave_entry_radius = radius
	return best

func begin_navigation_frame(dt: float = 1.0 / 60):
	# A removed wall cannot obstruct an existing route. Let the swarm keep its
	# verified routes while a few actors per tick discover the new shortcut.
	nav_budget_active = true; nav_replans = 0; nav_cells_left = NAV_CELLS_PER_FRAME
	nav_prepare_us=0
	chase_probes = 0; chase_probe_us = 0
	nav_clock_ms += maxf(0, dt) * 1000.0
	nav_frame += 1
	# Drop requests belonging to actors that died or stopped navigating.
	for ticket in nav_waiting.keys():
		if nav_frame - int(nav_waiting[ticket]) > 2: nav_waiting.erase(ticket)
	advance_navigation_queue()
	advance_local_chases()

func advance_local_chases():
	if local_chase_searches.is_empty(): return
	for id in local_chase_searches.keys():
		var search: LocalRoute = local_chase_searches[id]
		var keep_frames = 90 if search.done and not search.route.is_empty() else 3
		if nav_frame - search.last_frame > keep_frames:
			local_chase_searches.erase(id)
			local_chase_jobs.erase(id)
	if local_chase_jobs.is_empty(): return
	var started = Time.get_ticks_usec()
	var deadline = started + mini(LOCAL_CHASE_USEC, nav_prepare_limit_usec / 2)
	for i in local_chase_jobs.size():
		if Time.get_ticks_usec() >= deadline: break
		var id: int = local_chase_jobs.pop_front()
		var search: LocalRoute = local_chase_searches[id]
		search.advance(clear_segment, mini(deadline, Time.get_ticks_usec() + 300))
		if not search.done: local_chase_jobs.append(id)
	nav_prepare_us += Time.get_ticks_usec() - started

func advance_navigation_queue():
	while nav_ticket_head < nav_ticket_serial and not nav_waiting.has(nav_ticket_head): nav_ticket_head += 1

func follow_route(origin: Vector2, target: Vector2, radius: float, memory: Dictionary) -> Vector2:
	if not memory.has("cave_path") or memory.cave_path.is_empty():
		return follow_visible(origin, target, radius, memory)
	var path: PackedVector2Array = memory.get("cave_path", PackedVector2Array())
	var original_size = path.size()
	while path.size() > 0:
		var distance_sq = origin.distance_squared_to(path[0])
		if distance_sq >= 12 * 12: break
		var next = path[1] if path.size() > 1 else target
		# Keep the corner waypoint until the actor can sweep into the next leg.
		var clear = false
		var checked_from: Vector2 = memory.get("cave_corner_from", Vector2.INF)
		if checked_from.distance_squared_to(origin) >= 5.0 * 5.0 or memory.get("cave_corner_next", Vector2.INF) != next or memory.get("cave_corner_revision", -1) != revision or memory.get("cave_corner_radius", -1.0) != radius:
			clear = clear_segment(origin, next, radius)
			if not clear:
				memory.cave_corner_from = origin
				memory.cave_corner_next = next
				memory.cave_corner_revision = revision
				memory.cave_corner_radius = radius
		if clear:
			remember_chase_leg(origin, next, radius, memory)
			if path.size() == 1:
				memory.cave_visible = true
				memory.cave_tracked_goal = target
		elif distance_sq > .01 and not clear:
			break
		path.remove_at(0)
	if path.size() != original_size: memory.cave_path = path
	if path.size() > 0:
		return checked_chase_direction(origin, path[0], radius, memory) if memory.get("cave_pursuit", false) else origin.direction_to(path[0])
	if memory.get("cave_visible", false): return follow_visible(origin, target, radius, memory)
	# Reaching the last usable waypoint must respect the retry cooldown. An
	# exhausted partial route used to rejoin the planning queue on every tick.
	defer_failed_route(origin, target, memory)
	return Vector2.ZERO

func follow_visible(origin: Vector2, target: Vector2, radius: float, memory: Dictionary) -> Vector2:
	if not memory.get("cave_visible", false): return Vector2.ZERO
	if not memory.get("cave_pursuit", false): return origin.direction_to(target)
	var waypoint: Vector2 = memory.get("cave_leg_to", Vector2.INF)
	var tracked_goal: Vector2 = memory.get("cave_tracked_goal", Vector2.INF)
	if not waypoint.is_finite() or origin.distance_squared_to(waypoint) < 16.0 * 16.0 or tracked_goal.distance_squared_to(target) > 32.0 * 32.0:
		waypoint = origin + (target - origin).limit_length(112.0)
		var toward = checked_chase_direction(origin, waypoint, radius, memory)
		if not toward.is_zero_approx(): memory.cave_tracked_goal = target
		return toward
	return checked_chase_direction(origin, waypoint, radius, memory)

func remember_chase_leg(origin: Vector2, waypoint: Vector2, radius: float, memory: Dictionary):
	memory.cave_leg_from = origin
	memory.cave_leg_to = waypoint
	memory.cave_leg_radius = radius

func checked_chase_direction(origin: Vector2, waypoint: Vector2, radius: float, memory: Dictionary) -> Vector2:
	var verified = memory.get("cave_leg_to", Vector2.INF) == waypoint and memory.get("cave_leg_radius", -1.0) == radius
	if verified:
		var from: Vector2 = memory.cave_leg_from
		verified = origin.distance_squared_to(Geometry2D.get_closest_point_to_segment(origin, from, waypoint)) <= .04
	if not verified:
		if chase_probe_us >= CHASE_PROBE_USEC or nav_prepare_us + chase_probe_us >= nav_prepare_limit_usec: return Vector2.ZERO
		if not chase_clear(origin, waypoint, radius):
			var coarse: PackedVector2Array = memory.get("cave_path", PackedVector2Array())
			if coarse.size() > 1 and coarse[0] == waypoint:
				memory.cave_refine_goal = coarse[mini(3, coarse.size() - 1)]
			reject_chase_route(memory)
			return Vector2.ZERO
		remember_chase_leg(origin, waypoint, radius, memory)
	return origin.direction_to(waypoint)

func reject_chase_route(memory: Dictionary):
	memory.erase("cave_path")
	memory.erase("cave_chase_path")
	memory.erase("cave_drive_until")
	memory.erase("cave_leg_to")
	memory.cave_visible = false
	memory.cave_until = 0.0
	memory.cave_far_until = 0.0
	memory.cave_wait_since = nav_clock_ms - 450.0
	memory.cave_rejected_frame = nav_frame

func defer_failed_route(origin: Vector2, target: Vector2, memory: Dictionary):
	var repeated = memory.get("cave_failure_revision", -1) == revision and origin.distance_squared_to(memory.get("cave_failure_from", Vector2.INF)) < 32.0 * 32.0 and target.distance_squared_to(memory.get("cave_failure_target", Vector2.INF)) < 64.0 * 64.0
	var failures = mini(5, int(memory.get("cave_failures", 0)) + 1) if repeated and memory.get("cave_pursuit", false) else 1
	if not repeated:
		memory.cave_failure_from = origin
		memory.cave_failure_target = target
		memory.cave_failure_revision = revision
	memory.cave_failures = failures
	memory.cave_no_route = true
	# Still try the independently budgeted short steps while cooling down.
	# A changed goal or newly mined opening can invalidate the backoff.
	memory.cave_until = nav_clock_ms + 300.0 + (failures - 1) * 260.0

func release_chase_ticket(memory: Dictionary):
	var ticket = int(memory.get("cave_ticket", -1))
	if ticket < 0: return
	if nav_waiting.erase(ticket): advance_navigation_queue()
	memory.erase("cave_ticket")
	memory.erase("cave_plan_origin")
	memory.erase("cave_plan_target")

func chase_clear(start: Vector2, finish: Vector2, radius: float) -> bool:
	if chase_probe_us >= CHASE_PROBE_USEC or nav_prepare_us + chase_probe_us >= nav_prepare_limit_usec: return false
	var started = Time.get_ticks_usec()
	var clear = clear_segment(start, finish, radius)
	chase_probe_us += Time.get_ticks_usec() - started
	return clear

func chase_direction(origin: Vector2, target: Vector2, radius: float, memory: Dictionary) -> Vector2:
	if nav_clock_ms < float(memory.get("cave_drive_until", 0.0)):
		var waypoint: Vector2 = memory.cave_drive_waypoint
		if origin.distance_squared_to(waypoint) > 18.0 * 18.0 and origin.distance_squared_to(memory.cave_drive_from) < 36.0 * 36.0 and target.distance_squared_to(memory.cave_drive_target) < 72.0 * 72.0 and radius == memory.cave_drive_radius:
			return checked_chase_direction(origin, waypoint, radius, memory)
	memory.cave_pursuit = true
	if not enabled:
		memory.erase("cave_chase_path")
		memory.erase("cave_local_search")
		return direction(origin, target, radius, memory)
	if memory.has("cave_chase_path"):
		var path: PackedVector2Array = memory.cave_chase_path
		var committed = bool(memory.get("cave_local_path", false))
		var goal_shift = target.distance_squared_to(memory.cave_chase_target)
		if not path.is_empty() and (committed or goal_shift < 112.0 * 112.0) and radius == memory.cave_chase_radius:
			# Finish the verified corridor when the player runs ahead. Only
			# interrupt it for a confirmed nearby shortcut to the new goal.
			if committed and goal_shift >= 72.0 * 72.0 and origin.distance_squared_to(target) < 240.0 * 240.0 and chase_probes < CHASE_PROBE_LIMIT and nav_clock_ms >= float(memory.get("cave_chase_probe_at", 0.0)):
				chase_probes += 1
				memory.cave_chase_probe_at = nav_clock_ms + 240.0
				if chase_clear(origin, target, radius):
					return follow_chase_steps(origin, target, radius, memory, PackedVector2Array([target]))
			# An externally moved actor must revalidate its entry to this path.
			var previous: Vector2 = memory.cave_chase_from
			if previous.distance_squared_to(origin) < 24.0 * 24.0:
				var waypoint_distance = origin.distance_squared_to(path[0])
				if waypoint_distance <= .01 or (waypoint_distance < 4.0 * 4.0 and (path.size() == 1 or chase_clear(origin, path[1], radius))):
					path.remove_at(0)
				elif (path[0] - previous).dot(path[0] - origin) <= 0.0:
					# Catch a crossing in one long tick without oscillating
					# across the endpoint. A corner still needs safe entry.
					if path.size() == 1 or chase_clear(origin, path[1], radius): path.remove_at(0)
				if not path.is_empty():
					memory.cave_chase_path = path
					memory.cave_chase_from = origin
					var toward = checked_chase_direction(origin, path[0], radius, memory)
					if memory.has("cave_chase_path"): return toward
		memory.erase("cave_chase_path")
	var search: LocalRoute = local_chase_searches.get(memory.get("cave_local_search", 0))
	if search != null:
		if radius != search.radius or origin.distance_squared_to(memory.cave_local_from) > 16.0 * 16.0:
			memory.erase("cave_local_search")
		else:
			search.last_frame = nav_frame
			if not search.done: return Vector2.ZERO
			if not search.route.is_empty():
				# A hit may have displaced the actor while its search was queued.
				# Recheck that connector before consuming a completed search.
				if chase_probe_us >= CHASE_PROBE_USEC or nav_prepare_us + chase_probe_us >= nav_prepare_limit_usec: return Vector2.ZERO
				var path = search.route.duplicate()
				if origin.is_equal_approx(search.origin) or chase_clear(origin, search.origin, radius):
					if not origin.is_equal_approx(search.origin): path.insert(0, search.origin)
					memory.erase("cave_local_search")
					memory.erase("cave_refine_goal")
					return follow_chase_steps(origin, target, radius, memory, path, true)
			memory.erase("cave_local_search")
			memory.cave_local_retry = nav_clock_ms + 1400.0
			memory.cave_local_revision = search.revision
			memory.cave_local_goal = search.target
	else:
		memory.erase("cave_local_search")
	if origin.distance_squared_to(target) > LOCAL_NAV_RANGE * LOCAL_NAV_RANGE:
		return direction(origin, target, radius, memory)
	var has_route = memory.get("cave_visible", false) or (memory.has("cave_path") and not memory.cave_path.is_empty())
	if not has_route and chase_probes < CHASE_PROBE_LIMIT and nav_clock_ms >= float(memory.get("cave_chase_probe_at", 0.0)):
		chase_probes += 1
		memory.cave_chase_probe_at = nav_clock_ms + 240.0
		var ahead = origin + (target - origin).limit_length(112.0)
		if chase_clear(origin, ahead, radius):
			return follow_chase_steps(origin, target, radius, memory, PackedVector2Array([ahead]))
	var planned = direction(origin, target, radius, memory)
	if not planned.is_zero_approx():
		memory.erase("cave_wait_since")
		memory.erase("cave_refine_goal")
		# A verified leg between corners yields the same steering direction on
		# the next few ticks. Check the waypoint and moving target first, then
		# revisit the full route state before a turn or planning request.
		if not memory.has("cave_ticket") and memory.has("cave_path") and memory.cave_path.size() > 5:
			var waypoint: Vector2 = memory.cave_path[0]
			if origin.distance_squared_to(waypoint) > 24.0 * 24.0:
				memory.cave_drive_waypoint = waypoint
				memory.cave_drive_from = origin
				memory.cave_drive_target = target
				memory.cave_drive_radius = radius
				memory.cave_drive_until = nav_clock_ms + 150.0
		return planned
	if not memory.has("cave_wait_since"): memory.cave_wait_since = nav_clock_ms
	# When the destination is far away, repair the broken part of an otherwise
	# useful coarse route instead of searching all the way to the player.
	var local_goal: Vector2 = target if origin.distance_squared_to(target) <= LOCAL_CHASE_RANGE * LOCAL_CHASE_RANGE else memory.get("cave_refine_goal", Vector2.INF)
	var retrying = memory.get("cave_local_revision", -1) == revision and nav_clock_ms < float(memory.get("cave_local_retry", 0.0))
	if retrying: retrying = local_goal.distance_squared_to(memory.cave_local_goal) < 72.0 * 72.0
	if not retrying and origin.distance_squared_to(local_goal) <= LOCAL_CHASE_RANGE * LOCAL_CHASE_RANGE and nav_clock_ms - float(memory.cave_wait_since) >= 450.0:
		request_local_chase(origin, local_goal, radius, memory)
	return Vector2.ZERO

func request_local_chase(origin: Vector2, target: Vector2, radius: float, memory: Dictionary):
	# Nearby bodies with the same footprint can enter the same corridor.
	# Each still checks its own connector, including after knockback.
	for id in local_chase_searches:
		var search: LocalRoute = local_chase_searches[id]
		if search.radius != radius or (search.done and search.route.is_empty()): continue
		if origin.distance_squared_to(search.origin) > 36.0 * 36.0 or target.distance_squared_to(search.target) > 64.0 * 64.0: continue
		release_chase_ticket(memory)
		memory.cave_local_search = id
		memory.cave_local_from = origin
		search.last_frame = nav_frame
		return
	if local_chase_jobs.size() >= MAX_LOCAL_CHASE_JOBS: return
	release_chase_ticket(memory)
	var id = next_local_chase_id
	next_local_chase_id += 1
	local_chase_searches[id] = LocalRoute.new(origin, target, radius, revision, nav_frame)
	local_chase_jobs.append(id)
	memory.cave_local_search = id
	memory.cave_local_from = origin

func follow_chase_steps(origin: Vector2, target: Vector2, radius: float, memory: Dictionary, path: PackedVector2Array, local: bool = false) -> Vector2:
	release_chase_ticket(memory)
	memory.cave_chase_path = path
	memory.cave_chase_target = target
	memory.cave_chase_radius = radius
	memory.cave_chase_from = origin
	memory.cave_local_path = local
	memory.erase("cave_wait_since")
	remember_chase_leg(origin, path[0], radius, memory)
	return origin.direction_to(path[0])

func visibility_ready(origin:Vector2,target:Vector2,radius:float)->bool:
	var area=Rect2(origin,Vector2.ZERO).expand(target).grow(radius+6)
	var low=Vector2i((area.position/CELL).floor());var high=Vector2i((area.end/CELL).floor())
	if (high.x-low.x+1)*(high.y-low.y+1)>4096:return false
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			if not geometry.has(Vector2i(x,y)):return false
	return true

func direction(origin: Vector2, target: Vector2, radius: float, memory: Dictionary) -> Vector2:
	if not enabled: return super.direction(origin, target, radius, memory)
	if origin.distance_squared_to(target)>LOCAL_NAV_RANGE*LOCAL_NAV_RANGE:
		# A map guard several chambers away cannot use the player's 81x81 local
		# grid. Casting its entire 9,000px route generated cold rock for hundreds
		# of milliseconds. Steer around the nearby wall until within local A*;
		# positions, collisions, weapon timers and damage still update every tick.
		if memory.has("cave_far_direction") and nav_clock_ms<float(memory.get("cave_far_until",0)) and origin.distance_squared_to(memory.cave_far_origin)<24*24:
			return memory.cave_far_direction
		var toward=origin.direction_to(target)
		var finish=origin+toward*72
		var hit=wall_hit(origin,finish,radius+1)
		var legacy=first_hit(origin,finish,radius+1,nearby(Rect2(origin,Vector2.ZERO).expand(finish).grow(radius*2)))
		if not legacy.is_empty() and (hit.is_empty() or legacy.time<hit.time):hit=legacy
		if not hit.is_empty():
			var normal:Vector2=hit.normal
			var tangent=normal.orthogonal()
			if tangent.dot(toward)<0:tangent=-tangent
			toward=(tangent+normal*.25).normalized()
		var steering=toward
		memory.cave_far_direction=steering;memory.cave_far_origin=origin;memory.cave_far_until=nav_clock_ms+220
		var ticket=int(memory.get("cave_ticket",-1))
		if nav_waiting.has(ticket):nav_waiting.erase(ticket);advance_navigation_queue()
		# Also release an already-expired ticket when leaving local navigation.
		memory.erase("cave_ticket")
		memory.erase("cave_plan_target")
		memory.erase("cave_plan_origin")
		return steering
	# Most actors share the player goal and a small set of clearance sizes.
	var tick = nav_clock_ms
	var following = follow_route(origin, target, radius, memory)
	if memory.get("cave_rejected_frame", -1) == nav_frame: return Vector2.ZERO
	# Mining only removes obstacles. Keep moving on verified routes until
	# their normal refresh, and replan failed routes immediately on a bite.
	var current_revision = int(memory.get("cave_revision", -1)) == revision
	var usable = not following.is_zero_approx() and not memory.get("cave_no_route", false)
	var pursuing = bool(memory.get("cave_pursuit", false))
	# Keep a working detour during excavation, but let a newly opened direct
	# route replace it once the same hull can sweep through the opening.
	if usable and not current_revision and nav_opening_revision == revision and not memory.get("cave_visible", false) and memory.get("cave_shortcut_revision", -1) != revision:
		var direct_bounds = Rect2(origin, Vector2.ZERO).expand(target).grow(radius + CELL)
		if direct_bounds.intersects(nav_opening_bounds) and origin.distance_squared_to(target) <= LOCAL_CHASE_RANGE * LOCAL_CHASE_RANGE and chase_probe_us < CHASE_PROBE_USEC and nav_prepare_us + chase_probe_us < nav_prepare_limit_usec:
			memory.cave_shortcut_revision = revision
			if visibility_ready(origin, target, radius + 1.0) and chase_clear(origin, target, radius + 1.0):
				release_chase_ticket(memory)
				memory.cave_path = PackedVector2Array()
				memory.cave_visible = true
				memory.cave_revision = revision
				memory.cave_target = target
				memory.cave_radius = radius
				memory.cave_until = tick + 900.0
				memory.cave_tracked_goal = target
				remember_chase_leg(origin, target, radius, memory)
				return origin.direction_to(target)
	var retarget_distance = 96.0
	var valid_until = float(memory.get("cave_until", 0))
	if pursuing and not usable:
		retarget_distance = 64.0
	elif pursuing and origin.distance_squared_to(target) > 520.0 * 520.0 and memory.has("cave_path") and memory.cave_path.size() > 5:
		# The player changing position rarely changes the next leg of a long
		# detour. Refresh sooner near the last turn or after physical blockage.
		retarget_distance = 240.0
		if valid_until > 0.0: valid_until += 700.0
	var cached = (current_revision or usable) and float(memory.get("cave_radius", -1)) == radius and Vector2(memory.get("cave_target", Vector2.INF)).distance_squared_to(target) < retarget_distance * retarget_distance
	if cached and tick < valid_until and (not following.is_zero_approx() or memory.get("cave_no_route", false) or origin.distance_squared_to(target) < 24 * 24):
		if memory.has("cave_ticket"): release_chase_ticket(memory)
		return following
	if nav_budget_active:
		# FIFO requests also serve large swarms where early actors' routes expire
		# before the last actor has received its first plan.
		if not nav_waiting.has(int(memory.get("cave_ticket", -1))):
			memory.cave_ticket = nav_ticket_serial; nav_ticket_serial += 1
			memory.erase("cave_plan_target")
			memory.erase("cave_plan_origin")
		nav_waiting[memory.cave_ticket] = nav_frame
		if nav_replans >= NAV_REPLANS_PER_FRAME or int(memory.cave_ticket) != nav_ticket_head: return following
	nav_replans += 1; nav_serial += 1
	var path = PackedVector2Array()
	var planned_target = target
	var complete = true
	if not memory.has("cave_plan_target") and visibility_ready(origin,target,radius+1) and clear_segment(origin, target, radius + 1):
		# Swept movement still checks collisions each tick. Rechecking this long
		# line for every actor every tick just repeats the same clearance work.
		memory.cave_visible = true
		memory.cave_tracked_goal = target
		remember_chase_leg(origin, target, radius, memory)
		memory.erase("cave_margin")
	else:
		var planned_origin: Vector2 = memory.get("cave_plan_origin", origin)
		planned_target = memory.get("cave_plan_target", target)
		# Let the queue head finish one bounded window. In a chase, the player
		# can cross a grid cell before the previous window has been prepared.
		if planned_origin.distance_squared_to(origin) > 192.0 * 192.0 or planned_target.distance_squared_to(target) > 320.0 * 320.0:
			planned_origin = origin
			planned_target = target
		# A 67.5 px ranged hull can use an escape lane that the usual 72 px
		# bucket closes. Share a whole-pixel grid for these pursuit footprints.
		var wide_ranged = (
			radius >= WIDE_NAV_RADIUS and pursuing
			and memory.get("kind", "") in ["AISwarmingUnit", "AIFollowingUnit"]
			and not memory.get("guns", []).is_empty()
		)
		var data = navigation_for_clearance(planned_target, ceili(radius)) if wide_ranged else navigation(planned_target, radius + 2.0)
		var initial_margin = NAV_FIRST_MARGIN if planned_origin.distance_squared_to(planned_target) < 350.0 * 350.0 else 8
		var previous_target: Vector2 = memory.get("cave_target", planned_target)
		var margin = int(memory.get("cave_margin", initial_margin)) if previous_target.distance_squared_to(planned_target) < 240.0 * 240.0 else initial_margin
		if not prepare_navigation(data, planned_origin, planned_target, margin):
			memory.cave_plan_origin = planned_origin
			memory.cave_plan_target = planned_target
			return following
		memory.cave_visible = false
		var start = reachable_nav_start(origin, radius, data, memory)
		var goal = nearest_nav(Vector2i((planned_target / NAV_STEP).floor()), data)
		complete = false
		if start.x != 2147483647 and goal.x != 2147483647:
			# Large bodies can advance toward a firing angle even when the last
			# stretch is too narrow. Keep widening the search for the full route.
			var allow_partial = radius >= 32.0
			path = nav_path_memo.path(data.grid,start,goal,allow_partial) if use_shared_nav_paths else data.grid.get_point_path(start, goal, allow_partial)
			complete = not path.is_empty() and path[-1] == data.grid.get_point_position(goal)
			# Skip waypoints only where the actor's complete footprint fits.
			# Bound smoothing too: repeatedly extending the same ray all the way
			# to a distant goal bypassed the cell budget and rebuilt cold geometry.
			if path.size()>3 and clear_segment(origin,path[3],radius+1):
				for i in 3:path.remove_at(0)
			elif path.size()>1 and clear_segment(origin,path[1],radius+1):path.remove_at(0)
		# A long wall may need a wider detour than the first local search. Grow
		# it on a later retry using the same preparation budget.
		memory.cave_margin = margin if complete else mini(40, margin + 8)
	memory.erase("cave_plan_target")
	memory.erase("cave_plan_origin")
	memory.cave_path = path; memory.cave_revision = revision; memory.cave_radius = radius; memory.cave_target = planned_target
	memory.cave_no_route = path.is_empty() and not memory.cave_visible
	memory.cave_until = tick + (900 if complete else (650 if path.size() > 1 else 350)) + (nav_serial * 73) % 225
	if memory.cave_no_route and pursuing: defer_failed_route(origin, planned_target, memory)
	elif complete: memory.erase("cave_failures")
	if nav_budget_active:
		nav_waiting.erase(int(memory.cave_ticket)); memory.erase("cave_ticket"); advance_navigation_queue()
	return follow_route(origin, target, radius, memory)
