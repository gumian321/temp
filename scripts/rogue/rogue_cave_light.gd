extends Node2D

const Cave = preload("res://scripts/cave_world.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const FOG = preload("res://shaders/rogue_cave_fog.gdshader")
const PROJECTILE_LIGHT = preload("res://shaders/rogue_projectile_sight.gdshader")
const RAY_COUNT = 384
const RAY_STEP = TAU / RAY_COUNT
const SHADOW_RANGE = 480.0
const UPDATE_DISTANCE = 6.0
const ORGAN_UPDATE_DISTANCE = 12.0
const ORGAN_ROWS = Catalog.EXPEDITION_SLOTS
const CHUNK_SIZE = float(Cave.CELL * Cave.CHUNK)
const PROJECTILE_REACH = 78.0
const PROJECTILE_RAY_STRIDE = 4
const PROJECTILE_RAYS = RAY_COUNT / PROJECTILE_RAY_STRIDE
const PROJECTILE_EDGE_CELL = 64.0

class ProjectileMask extends Node2D:
	# Each light covers only its own quad. The full-screen fog samples the combined mask once.
	var positions = PackedVector2Array()
	var radius = Vector2.ZERO
	var shadows: ImageTexture

	func _draw():
		if shadows == null: return
		for i in positions.size():
			draw_texture_rect_region(shadows, Rect2(positions[i] - radius, radius * 2.0),
				Rect2(0, i, shadows.get_width(), 1), Color.WHITE, false, false)

var shadow_origin = Vector2.INF
var terrain_generation = -1
var extent = Vector2.ZERO
var rays = PackedVector2Array()
var distances = PackedByteArray()
var shadow_image: Image
var shadow_texture: ImageTexture
var organ_shadow_bytes = PackedByteArray()
var organ_shadow_centers = PackedVector2Array()
var organ_rows = PackedVector4Array()
var organ_ranges = PackedFloat32Array()
var organ_texture: ImageTexture
var fog: ShaderMaterial
var projectile_view: SubViewport
var projectile_mask: ProjectileMask
var projectile_shadow_bytes = PackedByteArray()
var projectile_shadow_image: Image
var projectile_edges: Dictionary = {}
var projectile_edge_generation = -1

func _ready():
	for i in RAY_COUNT: rays.append(Vector2.from_angle(i * RAY_STEP))
	distances.resize(RAY_COUNT)
	distances.fill(255)
	shadow_image = Image.create_from_data(RAY_COUNT, 1, false, Image.FORMAT_R8, distances)
	shadow_texture = ImageTexture.create_from_image(shadow_image)
	fog = ShaderMaterial.new()
	fog.shader = FOG
	fog.set_shader_parameter("shadow_map", shadow_texture)
	fog.set_shader_parameter("shadow_range", SHADOW_RANGE)
	fog.set_shader_parameter("half_ray_texel", .5 / RAY_COUNT)
	organ_shadow_bytes.resize(RAY_COUNT * ORGAN_ROWS)
	organ_shadow_bytes.fill(255)
	organ_shadow_centers.resize(ORGAN_ROWS)
	organ_shadow_centers.fill(Vector2.INF)
	organ_rows.resize(ORGAN_ROWS)
	organ_ranges.resize(ORGAN_ROWS)
	var organ_image = Image.create_from_data(RAY_COUNT, ORGAN_ROWS, false, Image.FORMAT_R8, organ_shadow_bytes)
	organ_texture = ImageTexture.create_from_image(organ_image)
	fog.set_shader_parameter("organ_shadow_map", organ_texture)
	material = fog
	projectile_view = SubViewport.new()
	projectile_view.world_2d = World2D.new()
	projectile_view.disable_3d = true
	projectile_view.transparent_bg = true
	projectile_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(projectile_view)
	projectile_mask = ProjectileMask.new()
	var projectile_material = ShaderMaterial.new()
	projectile_material.shader = PROJECTILE_LIGHT
	projectile_material.set_shader_parameter("half_ray_texel", .5 / PROJECTILE_RAYS)
	projectile_mask.material = projectile_material
	projectile_view.add_child(projectile_mask)
	fog.set_shader_parameter("projectile_light_mask", projectile_view.get_texture())

func reset():
	shadow_origin = Vector2.INF
	terrain_generation = -1
	organ_shadow_centers.fill(Vector2.INF)
	projectile_edge_generation = -1
	projectile_edges.clear()
	_clear_projectile_lights()
	hide()

func sync(terrain, head: Vector2, screen_head: Vector2, facing: Vector2, zoom: float, elapsed: float,
		gold_vein: Vector2 = Vector2.INF, parts: Array = [], shots: Array = []):
	var terrain_changed := sync_occlusion(terrain, head)
	_update_organ_lights(terrain, parts, head, screen_head, zoom, terrain_changed)
	_update_projectile_lights(terrain, shots, head, screen_head, zoom)
	fog.set_shader_parameter("head", screen_head)
	fog.set_shader_parameter("shadow_head", screen_head + (shadow_origin - head) * zoom)
	fog.set_shader_parameter("head_world", head)
	fog.set_shader_parameter("facing", facing)
	fog.set_shader_parameter("zoom", zoom)
	fog.set_shader_parameter("elapsed", elapsed)
	var vein_active = gold_vein.is_finite()
	fog.set_shader_parameter("vein_active", vein_active)
	if vein_active: fog.set_shader_parameter("vein_offset", gold_vein - head)

func sync_occlusion(terrain, head: Vector2) -> bool:
	var size := get_viewport_rect().size
	if size != extent:
		extent = size
		queue_redraw()
	var terrain_changed: bool = terrain.geometry_generation != terrain_generation
	if terrain_changed or shadow_origin.distance_squared_to(head) >= UPDATE_DISTANCE * UPDATE_DISTANCE:
		_update_shadows(terrain, head)
	return terrain_changed

func _update_shadows(terrain, head: Vector2):
	shadow_origin = head
	terrain_generation = terrain.geometry_generation
	_trace_shadows(terrain, head, SHADOW_RANGE, distances)
	shadow_image.set_data(RAY_COUNT, 1, false, Image.FORMAT_R8, distances)
	shadow_texture.update(shadow_image)

var organ_reach := Ironjaw.ORGAN_SIGHT

func set_organ_reach(reach: float):
	if is_equal_approx(reach, organ_reach): return
	organ_reach = reach
	organ_shadow_centers.fill(Vector2.INF)

func _update_organ_lights(terrain, parts: Array, head: Vector2, screen_head: Vector2, zoom: float, terrain_changed: bool):
	if terrain_changed: organ_shadow_centers.fill(Vector2.INF)
	var count = 0
	var max_screen_radius := 0.0
	var visible := Rect2(Vector2.ZERO,extent)
	var bounds = Rect2()
	var scratch = PackedByteArray()
	for i in range(1, parts.size()):
		if count == ORGAN_ROWS: break
		var part: Dictionary = parts[i]
		var at: Vector2 = part.position
		var screen_at = screen_head + (at - head) * zoom
		var reach: float = organ_reach + part.get("mine_light_bonus",0.0)
		if reach <= 0.0 or part.hp <= 0.0 or not visible.grow(reach*zoom).has_point(screen_at): continue
		if not is_equal_approx(reach,organ_ranges[count]) or at.distance_squared_to(organ_shadow_centers[count]) >= ORGAN_UPDATE_DISTANCE * ORGAN_UPDATE_DISTANCE:
			var world = terrain.cave
			if world == null or world.wall_blocked(at): continue
			if scratch.is_empty(): scratch.resize(RAY_COUNT)
			_trace_shadows(terrain,at,reach,scratch)
			for ray in RAY_COUNT: organ_shadow_bytes[count * RAY_COUNT + ray] = scratch[ray]
			organ_shadow_centers[count] = at
		var offset = at - organ_shadow_centers[count]
		organ_rows[count] = Vector4(screen_at.x, screen_at.y, offset.x, offset.y)
		organ_ranges[count] = reach
		max_screen_radius = maxf(max_screen_radius,reach*zoom)
		bounds = Rect2(screen_at, Vector2.ZERO) if count == 0 else bounds.expand(screen_at)
		count += 1
	if not scratch.is_empty():
		var image = Image.create_from_data(RAY_COUNT, ORGAN_ROWS, false, Image.FORMAT_R8, organ_shadow_bytes)
		organ_texture.update(image)
	bounds = bounds.grow(max_screen_radius)
	fog.set_shader_parameter("organ_count", count)
	if count > 0:
		fog.set_shader_parameter("organ_lights", organ_rows)
		fog.set_shader_parameter("organ_light_ranges",organ_ranges)
		fog.set_shader_parameter("organ_bounds", Vector4(bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y))

func _clear_projectile_lights():
	if projectile_mask.positions.is_empty(): return
	projectile_mask.positions.clear()
	projectile_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	fog.set_shader_parameter("projectile_lights_active", false)

func _update_projectile_lights(terrain, shots: Array, head: Vector2, screen_head: Vector2, zoom: float):
	if shots.is_empty() or terrain.cave == null or extent.x <= 0.0 or extent.y <= 0.0:
		_clear_projectile_lights()
		return
	var mask_size = Vector2i((extent * .5).ceil()).max(Vector2i(2, 2))
	if projectile_view.size != mask_size: projectile_view.size = mask_size
	var mask_scale = Vector2(mask_size) / extent
	var radius = PROJECTILE_REACH * zoom
	var visible = Rect2(Vector2.ZERO, extent).grow(radius)
	var positions = PackedVector2Array()
	var origins = PackedVector2Array()
	var seen = {}
	for shot in shots:
		if shot.life <= 0.0 or shot.get("dead", false): continue
		var at: Vector2 = shot.pos
		var screen_at = screen_head + (at - head) * zoom
		if not visible.has_point(screen_at) or seen.has(at): continue
		# Travelled shots already passed the same wall collision in the simulation.
		if shot.travel <= 0.0 and terrain.cave.wall_blocked(at): continue
		seen[at] = true
		origins.append(at)
		positions.append(screen_at * mask_scale)
	if positions.is_empty():
		_clear_projectile_lights()
		return
	if projectile_edge_generation != terrain.geometry_generation:
		_index_projectile_edges(terrain)
	var rows = projectile_shadow_image.get_height() if projectile_shadow_image != null else 0
	var grow = rows < origins.size()
	if grow: rows = nearest_po2(origins.size())
	projectile_shadow_bytes.resize(PROJECTILE_RAYS * rows)
	projectile_shadow_bytes.fill(255)
	for i in origins.size():
		_trace_projectile_shadows(origins[i], i * PROJECTILE_RAYS)
	if grow:
		projectile_shadow_image = Image.create_from_data(PROJECTILE_RAYS, rows, false, Image.FORMAT_R8, projectile_shadow_bytes)
		projectile_mask.shadows = ImageTexture.create_from_image(projectile_shadow_image)
		projectile_mask.material.set_shader_parameter("ray_distances", projectile_mask.shadows)
		projectile_mask.material.set_shader_parameter("shadow_rows", float(rows))
	else:
		projectile_shadow_image.set_data(PROJECTILE_RAYS, rows, false, Image.FORMAT_R8, projectile_shadow_bytes)
		projectile_mask.shadows.update(projectile_shadow_image)
	projectile_mask.positions = positions
	projectile_mask.radius = mask_scale * radius
	projectile_mask.queue_redraw()
	projectile_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	fog.set_shader_parameter("projectile_lights_active", true)

func _index_projectile_edges(terrain):
	projectile_edge_generation = terrain.geometry_generation
	projectile_edges.clear()
	# Only nearby rock contours can block the short projectile light.
	for id in terrain.visible_chunks:
		var edges: PackedVector2Array = terrain.meshes[id].edges
		for i in range(0, edges.size(), 2):
			var a = edges[i]
			var b = edges[i + 1]
			var low = Vector2i(((a.min(b) - Vector2.ONE * PROJECTILE_REACH) / PROJECTILE_EDGE_CELL).floor())
			var high = Vector2i(((a.max(b) + Vector2.ONE * PROJECTILE_REACH) / PROJECTILE_EDGE_CELL).floor())
			for y in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					var cell = Vector2i(x, y)
					if not projectile_edges.has(cell): projectile_edges[cell] = []
					var nearby: Array = projectile_edges[cell]
					nearby.append(a)
					nearby.append(b)

func _trace_projectile_shadows(at: Vector2, row: int):
	var cell = Vector2i((at / PROJECTILE_EDGE_CELL).floor())
	var edges: Array = projectile_edges.get(cell, [])
	var limit = Vector2.ONE * PROJECTILE_REACH
	for i in range(0, edges.size(), 2):
		var a: Vector2 = edges[i] - at
		var b: Vector2 = edges[i + 1] - at
		var low = a.min(b)
		var high = a.max(b)
		if low.x > limit.x or low.y > limit.y or high.x < -limit.x or high.y < -limit.y: continue
		_cast_edge(a, b, PROJECTILE_REACH, projectile_shadow_bytes, PROJECTILE_RAY_STRIDE, row)

func _trace_shadows(terrain, origin: Vector2, radius: float, output: PackedByteArray):
	output.fill(255)
	var reach = Rect2(origin, Vector2.ZERO).grow(radius)
	var relative_reach = Rect2(-Vector2.ONE * radius, reach.size)
	# The terrain already holds the exposed segments of every painted chunk.
	for id: Vector2i in terrain.visible_chunks:
		var chunk = Rect2(Vector2(id) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)
		if not reach.intersects(chunk.grow(8.0)): continue
		var edges: PackedVector2Array = terrain.meshes[id].edges
		for i in range(0, edges.size(), 2):
			var a = edges[i] - origin
			var b = edges[i + 1] - origin
			if not Rect2(a.min(b), (b - a).abs()).grow(1.0).intersects(relative_reach):
				continue
			_cast_edge(a, b, radius, output)

func _cast_edge(a: Vector2, b: Vector2, radius: float, output: PackedByteArray,
		stride: int = 1, row: int = 0):
	var angle = a.angle()
	var sweep = angle_difference(angle, b.angle())
	var step = RAY_STEP * stride
	var count = RAY_COUNT / stride
	var first = ceili((angle + minf(0.0, sweep)) / step)
	var last = floori((angle + maxf(0.0, sweep)) / step)
	var edge = b - a
	var offset = a.cross(edge)
	# The segment can only affect rays within its angular span.
	for i in range(first, last + 1):
		var index = posmod(i, count)
		var divisor = rays[index * stride].cross(edge)
		if absf(divisor) < .0001: continue
		var distance = offset / divisor
		if distance >= 0.0 and distance < radius:
			var pixel = row + index
			output[pixel] = mini(output[pixel], roundi(distance * (255.0 / radius)))

func _draw():
	draw_rect(Rect2(Vector2.ZERO, extent), Color.WHITE)
