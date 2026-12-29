extends "res://scripts/open_mine/mine_v5_terrain.gd"

const Stages = preload("res://scripts/open_mine/mine_stages.gd")
signal ancient_gate_breached(source: String)

var spec: Dictionary
var ore_cells := {}
var open_gates := {}
var collapse_sealed := false

func _init(seed_hint: int, floor_index: int, combat_overhaul := false):
	super(seed_hint, floor_index, false, false)
	_build_layout(floor_index, combat_overhaul)
	p1_rules = true

func _build_layout(which: int, combat_overhaul := false):
	spec = Stages.stage(which, combat_overhaul)
	bounds = spec.bounds
	geology.seed = layout_seed
	var layout_rng := RandomNumberGenerator.new()
	layout_rng.seed = layout_seed
	for room: Dictionary in spec.rooms:
		var site := room.duplicate()
		if site.has("shortcut"): site.shortcut = PackedVector2Array(site.shortcut)
		if site.has("jitter"):
			var span: Vector2 = site.jitter
			site.pos += Vector2(layout_rng.randf_range(-span.x,span.x),layout_rng.randf_range(-span.y,span.y))
			var elbow := Vector2(site.pos)*.46 + Vector2(0,layout_rng.randf_range(-100,100))
			_add_path(Vector2.ZERO,elbow,66.0)
			_add_path(elbow,site.pos,61.0)
		sites.append(site)
		if site.extent != Vector2.ZERO: _add_room(site.pos, site.extent)
		if site.get("sonar",true) and site.kind in ["molt","crystal","station","beacon","nest","guard_room","breakwall","den","blast_core","blast_gate","pillar","drill","supply","collapse","seam"]:
			var group := "ore" if site.kind in ["crystal","collapse","seam"] else ("nest" if site.kind in ["nest","guard_room","den"] else "gear")
			signals.append({"id":site.id,"pos":site.pos,"group":group})
		var tactical_roster: Array = Stages.CombatProfile.ROOM_ROSTERS.get(site.id, []) if combat_overhaul else []
		if site.has("enemies") or not tactical_roster.is_empty():
			var habitat := {"id":site.id,"pos":site.pos,"kind":site.get("habitat","act1_room"),
				"roster":site.get("enemies",[]),"requires_gate":site.get("requires_gate",""),
				"requires_objective":site.get("requires_objective","")}
			if not tactical_roster.is_empty(): habitat.combat_roster = tactical_roster
			habitats.append(habitat)
		if site.get("habitat") == "crystal_alarm" or site.kind == "collapse":
			var seam := Rect2(Vector2(site.pos)-Vector2(site.extent),Vector2(site.extent)*2.0).grow(72.0)
			_index_shape(alarm_faces,seam,[seam,site.id])
	rail_points = PackedVector2Array(spec.rails)
	for i in range(1,rail_points.size()):
		_add_path(rail_points[i-1],rail_points[i],spec.rail_width)
	for path: Array in spec.paths: _add_path(path[0],path[1],path[2])
	var starter: Array = spec.get("starter_cells",[])
	for cell: Vector2i in starter: ore_cells[cell] = 2
	if not starter.is_empty():
		signals.append({"id":"seam_first","pos":Vector2(372,278),"group":"ore","cells":starter})
	for id: String in spec.ore_lodes:
		var lode: Array = spec.ore_lodes[id]
		var start: Vector2 = lode[0]
		var finish: Vector2 = lode[1]
		var cells: Array[Vector2i] = []
		for sample in int(lode[2]):
			var at := start.lerp(finish,float(sample)/maxi(1,int(lode[2])-1))
			var cell := Vector2i((at / CELL).floor())
			ore_cells[cell] = int(lode[3])
			if cell not in cells: cells.append(cell)
		signals.append({"id":id,"pos":start.lerp(finish,.5),"group":"ore","cells":cells})

func _seal_level(_cell: Vector2i) -> int:
	return 0

func _den_pillar(_point: Vector2) -> bool:
	return false

func rock_tier(cell: Vector2i) -> int:
	var at := cell_center(cell)
	var tier: int = spec.base_rock_tier
	for zone: Dictionary in spec.get("rock_zones",[]):
		if zone.rect.has_point(at) and not zone.get("inner",Rect2()).has_point(at): tier = maxi(tier,int(zone.tier))
	return tier

func hard_rock(cell: Vector2i) -> bool:
	return rock_tier(cell) > 0

func gate_at(cell: Vector2i) -> Dictionary:
	var at := cell_center(cell)
	for gate: Dictionary in spec.gates:
		if gate.rect.has_point(at) and not gate.get("inner",Rect2()).has_point(at): return gate
	return {}

func locked_gate_at(cell: Vector2i) -> Dictionary:
	var gate := gate_at(cell)
	return gate if not gate.is_empty() and not open_gates.has(gate.id) else {}

func original_solid(cell: Vector2i) -> bool:
	if not bounds.has_point(cell_center(cell)): return true
	var at := cell_center(cell)
	if ore_cells.has(cell) or not gate_at(cell).is_empty() or _collapsed_at(at): return true
	if spec.get("boss_face",Rect2()).has_point(at): return true
	if spec.get("collapse",{}).get("face",Rect2()).has_point(at): return true
	if spec.get("boss_kind",-1) == 0:
		var den: Vector2 = site_by_id(spec.boss_site).pos
		if at.distance_squared_to(den+Vector2(-193,-58)) < 60.0**2 or at.distance_squared_to(den+Vector2(162,75)) < 72.0**2:
			return true
	for zone: Dictionary in spec.get("rock_zones",[]):
		if zone.get("solid",false) and zone.rect.has_point(at) and not zone.get("inner",Rect2()).has_point(at): return true
	return super.original_solid(cell)

func original_ore(cell: Vector2i) -> int:
	return 2 if ore_cells.has(cell) else 0

func mining_yield(cell: Vector2i, _requested: int) -> int:
	return ore_cells.get(cell,0)

func _stratum(cell: Vector2i) -> Stratum:
	if spec.theme == "copper" and ore(cell) > 0: return Stratum.COPPER
	return super._stratum(cell)

func can_excavate(cell: Vector2i) -> bool:
	var at := cell_center(cell)
	if spec.get("boss_face",Rect2()).has_point(at) and not open_gates.has(spec.boss_unlock_gate): return false
	return (bounds.has_point(at) and not _collapsed_at(at)
		and locked_gate_at(cell).is_empty() and rock_tier(cell) <= acid_rank)

func excavation_lock(cell: Vector2i) -> ExcavationLock:
	if not locked_gate_at(cell).is_empty() or _collapsed_at(cell_center(cell)): return ExcavationLock.SHAFT
	var tier := rock_tier(cell)
	if tier <= acid_rank: return ExcavationLock.NONE
	return ExcavationLock.WHITE_SHELL if tier == 1 else ExcavationLock.DEEP_CRYSTAL

func gate(id: String) -> Dictionary:
	for entry: Dictionary in spec.gates:
		if entry.id == id: return entry
	return {}

func den_site() -> Dictionary:
	return site_by_id(spec.get("boss_site",""))

func _collapsed_at(at: Vector2) -> bool:
	return collapse_sealed and (spec.collapse.area.has_point(at) or spec.collapse.seal.has_point(at))

func seal_collapse():
	if collapse_sealed: return
	collapse_sealed = true
	var fill: Rect2 = spec.collapse.area.merge(spec.collapse.seal)
	var first := Vector2i((fill.position/CELL).floor())
	var last := Vector2i((fill.end/CELL).ceil())
	for y in range(first.y,last.y):
		for x in range(first.x,last.x):
			var cell := Vector2i(x,y)
			if not _collapsed_at(cell_center(cell)): continue
			var data := chunk_at(chunk_id(cell))
			var index := cell_index(cell)
			data.solid[index] = 1
			data.damage.erase(index)
			if data.has("grain_cuts"): data.grain_cuts.erase(index)
			data.version += 1
			data.damage_version += 1
			var patch := Vector2i((Vector2(cell)/DRAW_PATCH).floor())
			patch_versions[patch] = int(patch_versions.get(patch,0))+1
	geometry.clear()
	clear_points.clear()
	clear_point_ring.clear()
	clear_point_count = 0
	clear_point_cursor = 0
	free_regions.clear()
	free_radii.clear()
	blocked_free_regions.clear()
	nav_grids.clear()
	nav_open.clear()
	nav_clear_certificates.clear()
	clear_material_certificates()
	clear_collision_blocks()
	invalidate_excavation(Rect2i(first-Vector2i.ONE,last-first+Vector2i(2,2)),fill.get_center())

func unlock_gate(id: String, source: String = "") -> bool:
	var structure := gate(id)
	if structure.is_empty() or open_gates.has(id): return false
	open_gates[id] = true
	if not source.is_empty() and structure.has("opening"):
		_cut_gate(structure,source)
	return true

func _cut_gate(structure: Dictionary, source: String):
	var line: Array = structure.opening
	var start: Vector2 = line[0]
	var finish: Vector2 = line[1]
	var radius: float = line[2]
	var cuts := {}
	var grains: Array[Vector2] = []
	var steps := maxi(1,ceili(start.distance_to(finish)/24.0))
	for i in steps+1:
		_collect_grains(start.lerp(finish,float(i)/steps),radius,cuts,grains,Vector2.ZERO,func(cell):
			return (can_excavate(cell) and gate_at(cell).get("id",structure.id) == structure.id
				and not spec.get("boss_face",Rect2()).has_point(cell_center(cell))))
	if cuts.is_empty(): return
	mining_surface = start
	mining_point = start
	mining_normal = -start.direction_to(finish)
	bite_stratum = Stratum.EARTH
	bite_serial += 1
	_apply_grains(cuts,start,source)
	_scatter_chips(grains,18)

func breach_ancient_gate(hit: Dictionary, source: String, footprint: float) -> bool:
	var side: Dictionary = spec.get("breakwall",{})
	if hit.is_empty() or side.is_empty(): return false
	var normal: Vector2 = hit.normal
	var face: Vector2 = hit.position - normal * footprint
	var contact := Vector2i(((face-normal*10.0)/CELL).floor())
	var structure := locked_gate_at(hit.cell)
	if structure.is_empty(): structure = locked_gate_at(contact)
	if structure.get("id") != side.gate: return false
	var line: Array = structure.opening
	if segment_distance(face,line[0],line[1]) > float(line[2]) + 12.0: return false
	if not unlock_gate(side.gate,source): return false
	ancient_gate_breached.emit(source)
	return true

func dash_excavate(point: Vector2, axis: Vector2, radius: float, distance: float) -> Vector2:
	var hit := wall_hit(point,point+axis*(distance+3.0),radius)
	if not hit.is_empty() and Vector2(hit.normal).dot(axis) < -.28 and breach_ancient_gate(hit,"blast",radius):
		mining_active = true
		return mining_surface
	return super.dash_excavate(point,axis,radius,distance)
