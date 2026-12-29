extends Node2D
## 地貌层不参与掉落、碰撞与寻路。每簇三叶共用一个根，四节叶柄在 GPU 上逐关节转动。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const CombatArt = preload("res://scripts/combat_art.gd")
const FERN = preload("res://shaders/reboot_fern.gdshader")
const MAX_CLUMPS := 512
const MAX_BITS := 12
const MAX_HEIGHT := 24.0
# 俯视下让侧叶铺开，给弯曲叶尖和风摆留出高度余量。
const COVER_SCALE := Vector2(1.22, 0.88)
const LITTER := ["moss", "rootstock", "gravel"]
const RANGE := 80.0

class Root:
	var pos: Vector2
	var height: float
	var variety: float
	var wind: float
	var lean := 0.0
	var impulse := 0.0
	var pressure := 0.0
	var side := 1.0
	var last_contact := -10.0
	var held := false

	func _init(p: Vector2, size: float, phase: float):
		pos = p
		height = size
		variety = phase
		wind = fposmod((p.x * 0.015 + p.y * 0.007) / TAU, 1.0)
		side = 1.0 if phase > 0.5 else -1.0

	func clear_pose():
		lean = 0.0
		pressure = 0.0
		impulse = 0.0
		last_contact = -10.0
		held = false
		side = 1.0 if variety > 0.5 else -1.0

	func relax(goal: float, weight: float, dt: float):
		# 阻尼弹簧。分小步避免慢帧下草倒向另一侧或越摆越大。
		pressure = lerpf(pressure, weight, 1.0 - exp(-dt * (24.0 if weight > pressure else 5.6)))
		var left := dt
		while left > 0.0:
			var h := minf(left, 1.0 / 90.0)
			var frequency := (23.0 if weight > 0.13 else 11.8) + variety * 2.2
			impulse += ((goal - lean) * frequency * frequency - impulse * frequency * 1.19) * h
			lean = clampf(lean + impulse * h, -1.57, 1.57)
			left -= h
		if weight == 0.0 and absf(lean) + absf(impulse) + pressure < 0.001:
			lean = 0.0
			impulse = 0.0
			pressure = 0.0

class Bed:
	var bounds: Rect2
	var center: Vector2
	var roots: Array[Root] = []
	var damp := false
	var ground_scale := 1.0
	var slot := -1
	var moving := false
	var insects: Array[Vector3] = []
	var last_ripple := -5.0
	var ripple_at := Vector2.ZERO

var beds: Array[Bed] = []
var stems := MultiMeshInstance2D.new()
var ink := ShaderMaterial.new()
var bits: Array[Dictionary] = []
var clock := -1.0
var previous_head := Vector2.INF
var present: Array[Bed] = []
var centers := PackedVector2Array()
var enemies: Array[Vector3] = []
var count := 0
var last_view := Rect2()
var body_area := Rect2()
var travel := Vector2.ZERO
var ground_cover := false

func _init():
	name = "FernBeds"
	var tiles := PackedVector4Array()
	for id in ["frond", "blade", "crozier", "leaf", "seedpod"]:
		var uv: Rect2 = Folio.REGIONS[id]
		var atlas := Folio.sheet(id).get_size()
		tiles.append(Vector4(uv.position.x / atlas.x, uv.position.y / atlas.y, uv.size.x / atlas.x, uv.size.y / atlas.y))
	ink.shader = FERN
	ink.set_shader_parameter("tiles", tiles)
	ink.set_shader_parameter("herbs", Folio.FAUNA)
	stems.texture = Folio.UNDERLAY
	stems.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stems.material = ink
	stems.multimesh = MultiMesh.new()
	stems.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	stems.multimesh.use_custom_data = true
	stems.multimesh.mesh = _fronds()
	stems.multimesh.instance_count = MAX_CLUMPS
	stems.multimesh.visible_instance_count = 0
	add_child(stems)

static func _fronds() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for branch in 3:
		for row in 5:
			var base := vertices.size()
			for col in 2:
				vertices.append(Vector2(branch, row))
				uvs.append(Vector2(col, [1.0, 0.76, 0.52, 0.26, 0.0][row]))
			if row < 4:
				for ix in [0, 1, 2, 1, 3, 2]:
					indices.append(base + ix)
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = vertices
	buffers[Mesh.ARRAY_TEX_UV] = uvs
	buffers[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
	mesh.custom_aabb = AABB(Vector3(-1.6,-1.6,-1), Vector3(3.2,3.2,2))
	return mesh

func reset(land):
	beds.clear()
	rewind()
	# 铜窟和试招室铺矮草。独立敞厅直接种植外围高蕨，不走这里。
	ground_cover = true
	ink.set_shader_parameter("ground_cover", true)
	material = Folio.ink(Folio.Ink.DECOR)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(land.layout_seed) ^ 274910
	if land.chamber_xp.is_empty():
		_patch(land, rng, Vector2(-259, 185), Vector2(98, 50), 0.36, false)
		_patch(land, rng, Vector2(278, -154), Vector2(91, 48), -0.34, true)
		return
	# 出生点斜侧可立即走入，主轨、小地图指路与出生点的蜈蚣保持清晰。
	_patch(land, rng, Vector2(-179, -136), Vector2(126, 61), -0.32, true)
	_patch(land, rng, Vector2(163, 155), Vector2(132, 69), -0.45, false)
	_patch(land, rng, Vector2(-104, 217), Vector2(70, 50), 0.0, false)
	var i := 0
	for center: Vector2 in land.chamber_xp:
		var scale := 1.0 if land.chamber_xp[center] < 64 else 1.27
		for side in [-1, 1]:
			var a := (0.74 if (i + side) % 3 != 0 else 1.92) + (PI if side == -1 else 0.0) + rng.randf_range(-0.23, 0.23)
			var edge := center + Vector2.from_angle(a) * 204.0 * scale
			var radii := Vector2(rng.randf_range(80, 150), rng.randf_range(46, 79))
			_patch(land, rng, edge, radii * scale, a + PI * 0.46, (i + side) % 4 == 0)
		i += 1
	# 在走廊侧边留出短小的草舌。每隔几条路保留一条干燥的裸岩通道。
	for path in land.routes:
		for j in range(1, path.size()):
			var a: Vector2 = path[j-1]
			var b: Vector2 = path[j]
			if a.distance_squared_to(b) < 510.0 * 510.0 or rng.randf() < 0.35:
				continue
			var axis := a.direction_to(b)
			var at := a.lerp(b, rng.randf_range(0.40, 0.62)) + axis.orthogonal() * rng.randf_range(79.0, 108.0) * (-1.0 if j % 2 else 1.0)
			_patch(land, rng, at, Vector2(96, 42), axis.angle(), false)

func rewind():
	for bed in present:
		for plant in bed.roots:
			plant.clear_pose()
		bed.slot = -1
		bed.moving = false
		bed.last_ripple = -5.0
	present.clear()
	clock = -1.0
	previous_head = Vector2.INF
	last_view = Rect2()
	bits.clear()
	count = 0
	stems.multimesh.visible_instance_count = 0
	queue_redraw()

func _patch(land, rng: RandomNumberGenerator, center: Vector2, radius: Vector2, angle: float, wet: bool):
	if land.wall_blocked(center, 7.0):
		return
	var bed := Bed.new()
	bed.center = center
	bed.bounds = Rect2(center, Vector2.ZERO)
	bed.damp = wet
	bed.ground_scale = clampf(radius.y / 62.0, 0.65, 1.32)
	# 抖动的蜂巢采样，外缘疏，中心密。每片地形用同一个局部种子复现。
	var dx := rng.randf_range(23.0, 30.0)
	var dy := rng.randf_range(17.0, 23.0)
	var bend := rng.randf_range(-0.32, 0.32)
	var margin := rng.randf_range(0.0, TAU)
	var growth := rng.randf_range(0.91, 1.13)
	var cols := ceili(radius.x / dx)
	var rows := ceili(radius.y / dy)
	for y in range(-rows, rows + 1):
		for x in range(-cols, cols + 1):
			var local := Vector2((x + 0.5 * abs(y % 2) + rng.randf_range(-0.41, 0.41)) * dx, (y + rng.randf_range(-0.38, 0.38)) * dy)
			var r := (local / radius).length()
			var edge := 0.94 + 0.16 * sin(3.0 * local.angle() + margin) + 0.10 * cos(5.0 * local.angle() - margin)
			if r > edge + rng.randf_range(-0.10, 0.11) or rng.randf() < 0.12:
				continue
			local.y += radius.y * bend * sin(local.x * 0.036 + margin)
			var p := center + local.rotated(angle)
			if absf(p.y) < 55.0 or land.wall_blocked(p, 11.0):
				continue
			var height := growth * rng.randf_range(31.0, 60.0) * (1.0 - smoothstep(0.48, 1.1, r) * 0.35)
			if ground_cover:
				# 沿用原来的采样点和湿地范围，缩短叶柄，保留外疏内密的草床。
				height = minf(MAX_HEIGHT, height * 0.43)
			bed.bounds = bed.bounds.expand(p)
			bed.roots.append(Root.new(p, height, rng.randf()))
	if bed.roots.size() >= 4:
		bed.bounds = bed.bounds.grow(82.0)
		bed.roots.sort_custom(func(a: Root, b: Root): return a.pos.y < b.pos.y)
		beds.append(bed)

func _body(run, view: Rect2):
	var cent = run.centipede
	var head: Vector2 = cent.head
	travel = cent.velocity
	centers.clear()
	if previous_head.is_finite() and head.distance_squared_to(previous_head) < 240.0 * 240.0:
		centers.append(previous_head)
	centers.append(head)
	for p: Vector2 in cent.segment_positions:
		centers.append(p)
	centers.append(cent.tail_pos - Vector2.from_angle(cent.tail_angle) * 39.0)
	previous_head = head
	body_area = Rect2(head, Vector2.ZERO)
	for point in centers:
		body_area = body_area.expand(point)
	body_area = body_area.grow(RANGE)
	enemies.clear()
	for e: Dictionary in run.enemy_mgr.enemies:
		if e.hp <= 0.0 or e.kind == "lantern_moth" or not view.has_point(e.pos):
			continue
		if float(e.get("hop_z", 0.0)) > 10.0 or float(e.get("suspended_until", 0.0)) > clock:
			continue
		enemies.append(Vector3(e.pos.x, e.pos.y, float(e.radius)))


func _step(plant: Root, bed: Bed, dt: float, dash: bool):
	var origin := plant.pos - Vector2(0, plant.height * 0.28)
	var nearest := RANGE * RANGE
	var diff := Vector2.ZERO
	if body_area.has_point(origin):
		for j in range(1, centers.size()):
			var a := centers[j-1]
			var b := centers[j]
			if absf(a.x-origin.x) > 158.0 and absf(b.x-origin.x) > 158.0:
				continue
			var span := b - a
			var d := origin - (a + span * clampf((origin - a).dot(span) / maxf(span.length_squared(), 0.001), 0.0, 1.0))
			if d.length_squared() < nearest:
				nearest = d.length_squared()
				diff = d
	var contact := 1.0 - smoothstep(15, plant.height * 0.41 + (55.0 if dash else 39.0), sqrt(nearest))
	var strong := contact > 0.55
	if contact < 0.17:
		plant.held = false
	if contact < 0.6:
		for insect in bed.insects:
			var offset := origin - Vector2(insect.x, insect.y)
			if offset.length_squared() > 8100:
				continue
			var n := (1.0 - smoothstep(4, insect.z + 22.0, offset.length())) * 0.57
			if n > contact:
				diff = offset
				contact = n
	if contact < 0.001 and plant.pressure == 0.0:
		return
	if absf(diff.x) > 8.0 and (plant.pressure < 0.52 or absf(diff.x) > 24.0):
		plant.side = signf(diff.x)
	var drive := plant.side * contact * (1.46 if dash else 1.08)
	# 只在穿入时抖落一两片，留在草丛里不会持续冒出碎叶。慢走也能触发。
	if strong and not plant.held:
		plant.held = true
		if dt > 0 and travel.length_squared() > 576.0 and clock - plant.last_contact > 0.54:
			plant.last_contact = clock
			if (dash or plant.variety > 0.77) and bits.size() < MAX_BITS:
				var toss := travel.limit_length(470.0) * 0.17
				toss += Vector2(plant.side * (37.0 + plant.variety * 62.0), -64.0 - plant.height)
				bits.append({"p": origin, "time": clock, "v": toss, "spin": plant.side * (3.1 + plant.variety * 5.3)})
	plant.relax(drive, contact, dt)

func sync(run, view: Rect2):
	var t := float(run.elapsed)
	if t < clock:
		rewind()
	var dt := clampf(t - clock if clock >= 0.0 else 0.0, 0, 0.08)
	if t == clock and previous_head == run.centipede.head and last_view == view:
		return
	last_view = view
	clock = t
	_body(run, view.grow(98.0))
	var dash: bool = run.centipede.is_dashing()
	while not bits.is_empty() and t - bits[0].time >= 0.56:
		bits.pop_front()
	present.clear()
	count = 0
	for bed in beds:
		if not bed.bounds.intersects(view) or count + bed.roots.size() > MAX_CLUMPS:
			if bed.slot >= 0:
				for plant in bed.roots:
					plant.clear_pose()
				bed.slot = -1
				bed.moving = false
				bed.last_ripple = -5.0
			continue
		present.append(bed)
		# 草根的世界坐标静态。画面中草丛顺序变化才重传变换，远处草浪只读风场。
		var shifted := bed.slot != count
		bed.slot = count
		bed.insects.clear()
		var area := bed.bounds.grow(36.0)
		for insect in enemies:
			if area.has_point(Vector2(insect.x, insect.y)):
				bed.insects.append(insect)
		var touched := bed.bounds.intersects(body_area) or not bed.insects.is_empty()
		if not shifted and not touched and not bed.moving:
			count += bed.roots.size()
			continue
		bed.moving = false
		if bed.damp and bed.center.distance_squared_to(run.centipede.head) < 5200 and t - bed.last_ripple > 0.47 and run.centipede.velocity.length_squared() > 128.0:
			bed.last_ripple = t
			bed.ripple_at = run.centipede.head
		for plant in bed.roots:
			var was_moving := plant.pressure > 0.0
			if touched or was_moving:
				_step(plant, bed, dt, dash)
			if shifted:
				var spread := COVER_SCALE if ground_cover else Vector2.ONE
				var pose := Transform2D(0.0, spread * plant.height, 0, plant.pos)
				stems.multimesh.set_instance_transform_2d(count, pose)
			if shifted or was_moving or plant.pressure > 0.0:
				stems.multimesh.set_instance_custom_data(count, Color(0.5 + plant.lean / 3.4, plant.pressure, plant.variety, (plant.wind + float(bed.damp)) * 0.5))
			if plant.pressure > 0.0:
				bed.moving = true
			count += 1
	stems.multimesh.visible_instance_count = count
	ink.set_shader_parameter("seconds", clock)
	queue_redraw()

func _draw():
	var shadow_art := CombatArt.texture("shadow")
	var shadow_crop: Rect2 = shadow_art.region
	shadow_crop.size.y = 115.0
	for bed in present:
		var at := bed.center
		var width := bed.ground_scale
		# Grounded humus/loam recessed shadow bed under every fern clump (dry or damp).
		var loam_span := Vector2(236.0, 118.0) * width
		draw_texture_rect_region(shadow_art.atlas, Rect2(at + Vector2(0.0, 10.0 * width) - loam_span * 0.5, loam_span),
			shadow_crop, Color(0.0, 0.0, 0.0, 0.52 if bed.damp else 0.44))
		if bed.damp:
			var water := at + Vector2(0, 11.0 * width)
			var inner_pool := Vector2(174.0, 78.0) * width
			draw_texture_rect_region(shadow_art.atlas, Rect2(water - inner_pool * 0.5, inner_pool),
				shadow_crop, Color(0.02, 0.06, 0.06, 0.34))
			Cels.loop(self, Cels.WET, clock + Cels.phase(water), water, Vector2(216, 92) * width, 0.11, Color(0.58, 0.78, 0.79, 0.68), 7.0)
			var u := (clock - bed.last_ripple) / 0.6
			if u >= 0.0 and u < 1.0:
				var rp := water.lerp(bed.ripple_at, 0.72)
				Cels.once(self, Cels.WAKE, clampf(u * 0.92, 0.0, 0.999), rp, Vector2(148, 82) * (width * lerpf(0.85, 1.18, u)), 0.08, Color(0.74, 0.96, 0.96, 0.36 * (1.0 - u)))
				Cels.once(self, Cels.SPLASH, u, rp, Vector2(124, 68) * width, 0.08, Color(0.88, 1.0, 1.0, 0.56))
		for j in range(0, bed.roots.size(), 3):
			var plant := bed.roots[j]
			var pad := Vector2(plant.height * 1.18, plant.height * 0.46)
			draw_texture_rect_region(shadow_art.atlas, Rect2(plant.pos + Vector2(0.0, 4.0) - pad * 0.5, pad),
				shadow_crop, Color(0.0, 0.0, 0.0, 0.34))
			var kind: String = LITTER[(j / 3) % LITTER.size()]
			var scale_mul := 0.58 if kind == "gravel" else 1.08
			var col := Color(0.38, 0.46, 0.44, 0.80) if bed.damp else Color(0.36, 0.41, 0.36, 0.78)
			Folio.fit(self, kind, plant.pos + Vector2(0.0, 2.0), plant.height * scale_mul, 0.31 * (plant.variety - 0.5), col)

func draw_bits(c: CanvasItem):
	for leaf in bits:
		var age := clock - float(leaf.time)
		var p: Vector2 = leaf.p + leaf.v * age + Vector2(0, 218.0 * age * age)
		var fade := 1.0 - smoothstep(0.34, 0.56, age)
		var flip := 0.18 + 0.82 * absf(cos(leaf.spin * age * 1.6))
		Folio.stamp(c, "leaflet", p + Vector2(1.0, 3.0), Vector2(5.0 * flip, 7.0), age * leaf.spin, Color(0.0, 0.0, 0.0, fade * 0.30))
		Folio.stamp(c, "leaflet", p, Vector2(6.5 * flip, 8.5), age * leaf.spin, Color(0.92, 1.0, 0.90, fade))
