extends RefCounted

const ATLAS := preload("res://assets/open_mine/mine_props_atlas.png")
const TILE_LENGTH := 128.0
const HALF_WIDTH := 24.0
const TILE := Rect2(4, 4, 128, 64)

# Vertices stay in world space. Both segments at a bend share the same cross-section.
static func build(path: PackedVector2Array) -> ArrayMesh:
	var points := PackedVector2Array()
	for point in path:
		if points.is_empty() or not points[-1].is_equal_approx(point):
			points.append(point)
	if points.size() < 2: return null
	var offsets := PackedVector2Array()
	var normal := points[0].direction_to(points[1]).orthogonal()
	offsets.append(normal * HALF_WIDTH)
	for i in range(1, points.size() - 1):
		var next := points[i].direction_to(points[i + 1]).orthogonal()
		var bisector := (normal + next).normalized()
		if bisector.is_zero_approx(): bisector = next
		offsets.append(bisector * (HALF_WIDTH / maxf(.45, next.dot(bisector))))
		normal = next
	offsets.append(normal * HALF_WIDTH)

	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var atlas_size := Vector2(ATLAS.get_size())
	var uv_start := (TILE.position + Vector2(.5, .5)) / atlas_size
	var uv_end := (TILE.end - Vector2(.5, .5)) / atlas_size
	var walked := 0.0
	for i in range(points.size() - 1):
		var length := points[i].distance_to(points[i + 1])
		var end := walked + length
		for tile in range(floori(walked / TILE_LENGTH), ceili(end / TILE_LENGTH)):
			var origin := tile * TILE_LENGTH
			var first := maxf(walked, origin)
			var last := minf(end, origin + TILE_LENGTH)
			if last <= first: continue
			var base := vertices.size()
			for distance: float in [first, last]:
				var along := (distance - walked) / length
				var center := points[i].lerp(points[i + 1], along)
				var across := offsets[i].lerp(offsets[i + 1], along)
				var u := (distance - origin) / TILE_LENGTH
				if tile % 2 == 1: u = 1.0 - u
				var tex_x := lerpf(uv_start.x, uv_end.x, u)
				vertices.append(center + across)
				vertices.append(center - across)
				uvs.append(Vector2(tex_x, uv_start.y))
				uvs.append(Vector2(tex_x, uv_end.y))
			indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
		walked = end
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
