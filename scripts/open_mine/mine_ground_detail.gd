extends Node2D

const Land := preload("res://scripts/open_mine/mine_terrain.gd")
const ATLAS := preload("res://assets/open_mine/mine_biome_props_atlas.png")
const POOL := preload("res://shaders/mine_hazard_pool.gdshader")
const STRIDE := Land.DRAW_PATCH * Land.CELL
const RAYS := 256
const SIDES := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const DEPENDENTS := [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]

class Surface extends ColorRect:
	var distances := Image.create_empty(RAYS,1,false,Image.FORMAT_R8)
	var baked := 0

var pools := Node2D.new()
var warmed := false
var ecology := 0
var patches := {}
var versions := {}
var revision := -1
var window := Rect2i()
var full := true
var hazards: Array = []
var rng := RandomNumberGenerator.new()

func _init():
	name = "MineWallFoot"
	pools.name = "MineHazards"
	z_index = -8
	pools.z_index = -8

func reset(land, spec: Dictionary, biome: int):
	ecology = biome
	patches.clear()
	versions = land.patch_versions.duplicate()
	revision = land.revision
	window = Rect2i()
	for quad in pools.get_children():
		pools.remove_child(quad)
		quad.queue_free()
	hazards = spec.get("hazards", [])
	for hazard: Dictionary in hazards:
		var quad := Surface.new()
		quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quad.position = hazard.pos - Vector2.ONE * hazard.radius
		quad.size = Vector2.ONE * hazard.radius * 2.0
		quad.hide()
		var ink := ShaderMaterial.new()
		ink.shader = POOL
		ink.set_shader_parameter("kind", ["poison", "spores", "lava"].find(hazard.kind))
		ink.set_shader_parameter("radius", hazard.radius)
		ink.set_shader_parameter("origin", hazard.pos)
		quad.material = ink
		pools.add_child(quad)
	queue_redraw()

func update(world, view: Rect2, complete: bool):
	var run = world.game.run
	var land = run.cave
	position = world.world(Vector2.ZERO)
	scale = Vector2.ONE * world.zoom
	pools.transform = transform
	var low := Vector2i(((view.position - Vector2.ONE * 36.0) / STRIDE).floor())
	var high := Vector2i(((view.end + Vector2.ONE * 36.0) / STRIDE).ceil())
	var next := Rect2i(low, high - low)
	var dirty := false
	if revision != land.revision:
		dirty = _invalidate(land, next)
		revision = land.revision
	if dirty or window != next or full != complete:
		window = next
		full = complete
		for y in range(low.y, high.y):
			for x in range(low.x, high.x):
				var key := Vector2i(x,y)
				if not patches.has(key): patches[key] = _scatter(land, key)
		queue_redraw()
	if hazards.is_empty(): return
	if not warmed and is_inside_tree(): _warm_pool(view.get_center())
	var approach := view.grow(220.0)
	for i in hazards.size():
		var hazard: Dictionary = hazards[i]
		var quad: Surface = pools.get_child(i)
		var active: bool = approach.intersects(quad.get_rect()) and run.chapter.hazard_active(hazard)
		quad.visible = active and view.intersects(quad.get_rect())
		if not active: continue
		# Spread distant ray casts over the approach. Teleports finish them immediately.
		if quad.baked < RAYS:
			_update_reach(land, hazard, quad, RAYS if quad.visible else 24)
		if not quad.visible: continue
		quad.material.set_shader_parameter("elapsed", run.elapsed)
		quad.material.set_shader_parameter("strength", run.chapter.hazard_strength(hazard))
		quad.material.set_shader_parameter("rich", full)

func _warm_pool(at: Vector2):
	# Compile with the first frame of the layer, before the first pool enters view.
	# Zero strength discards the single pixel, including on the WebGL path.
	warmed = true
	var pixel := ColorRect.new()
	pixel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixel.size = Vector2.ONE
	pixel.position = at
	var ink := ShaderMaterial.new()
	ink.shader = POOL
	ink.set_shader_parameter("radius", 1.0)
	ink.set_shader_parameter("strength", 0.0)
	pixel.material = ink
	add_child(pixel)
	RenderingServer.frame_post_draw.connect(pixel.queue_free, CONNECT_ONE_SHOT)

func _invalidate(land, visible_patches: Rect2i) -> bool:
	# A cut on the edge of a patch can change the footing across the boundary.
	var dirty := false
	for key: Vector2i in land.patch_versions:
		if versions.get(key) == land.patch_versions[key]: continue
		versions[key] = land.patch_versions[key]
		for offset: Vector2i in DEPENDENTS:
			var neighbor := key + offset
			patches.erase(neighbor)
			if visible_patches.has_point(neighbor): dirty = true
		if hazards.is_empty(): continue
		var changed := Rect2(Vector2(key) * STRIDE, Vector2.ONE * STRIDE).grow(Land.CELL)
		for quad: Surface in pools.get_children():
			if quad.get_rect().intersects(changed): quad.baked = 0
	return dirty

func _update_reach(land, hazard: Dictionary, quad: Surface, budget: int):
	# Use the same wall query as contact damage. Only rebuild after a nearby cut.
	var at: Vector2 = hazard.pos
	var until := mini(quad.baked + budget, RAYS)
	for i in range(quad.baked, until):
		var end := at + Vector2.from_angle(TAU * i / RAYS) * float(hazard.radius)
		var hit: Dictionary = land.wall_hit(at, end)
		var ratio: float = 1.0 if hit.is_empty() else at.distance_to(hit.position) / hazard.radius
		quad.distances.set_pixel(i, 0, Color(ratio,0,0))
	quad.baked = until
	if until < RAYS: return
	var texture: ImageTexture = quad.material.get_shader_parameter("reach")
	if texture == null:
		quad.material.set_shader_parameter("reach", ImageTexture.create_from_image(quad.distances))
	else:
		texture.update(quad.distances)

func _scatter(land, key: Vector2i) -> Dictionary:
	# No game RNG. A given patch gets the same candidates regardless of visit order.
	rng.seed = hash(Vector3i(key.x, key.y, land.layout_seed))
	if rng.randf() < .19: return {}
	var first := rng.randi_range(0,15)
	var point := Vector2.INF
	var best := 0
	# Eight distinct candidates, giving corners preference on the first four.
	for i in 8:
		if best > 0 and i >= 4: break
		var n := (first + i * 7) % 16
		var cell := key * Land.DRAW_PATCH + Vector2i(n % 4, n >> 2)
		if land.solid(cell): continue
		var edges := 0
		for direction: Vector2i in SIDES:
			if land.solid(cell + direction): edges += 1
		if edges <= best or edges > 2: continue
		var candidate: Vector2 = land.cell_center(cell)
		if not _clear(land, candidate): continue
		point = candidate
		best = edges
		if edges == 2: break
	if best == 0: return {}
	var width := rng.randf_range(40.0,60.0)
	return {"at":point, "width":width, "variant":rng.randi_range(0,3), "lean":rng.randf() < .46,
		"opacity":rng.randf_range(.54,.74), "mirror":rng.randf() < .5}

func _clear(land, at: Vector2) -> bool:
	for site: Dictionary in land.sites:
		if at.distance_squared_to(site.pos) < 98.0 * 98.0: return false
	for hazard: Dictionary in hazards:
		if at.distance_to(hazard.pos) < hazard.radius + 40.0: return false
	var rail: PackedVector2Array = land.rail_points
	for i in range(1,rail.size()):
		if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, rail[i-1], rail[i])) < 49.0 * 49.0: return false
	return not land.wall_blocked(at, 5.0)

func _draw():
	for y in range(window.position.y,window.end.y):
		for x in range(window.position.x,window.end.x):
			var d: Dictionary = patches[Vector2i(x,y)]
			if d.is_empty() or (not full and not d.lean): continue
			var span := Vector2(1.0, 72.0/88.0) * float(d.width)
			var dest := Rect2(d.at - span * .5, span)
			if d.mirror: dest.size.x *= -1.0
			var frame := Rect2(4 + 96*d.variant, 4 + 80*ecology, 88, 72)
			draw_texture_rect_region(ATLAS, dest, frame, Color(.85,.83,.77,d.opacity))
