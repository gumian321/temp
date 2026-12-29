extends RefCounted

const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const HatcheryArt = preload("res://scripts/rogue/rogue_hatchery_art.gd")
const RUSH = preload("res://assets/rogue_warnings/rush.png")
const RUSH_FLASH = preload("res://assets/rogue_warnings/rush_flash.png")
const RUSH_HIGHLIGHT = preload("res://assets/rogue_warnings/rush_highlight.png")
const CHEVRON = preload("res://assets/rogue_warnings/chevron.png")
const FLOW = preload("res://assets/rogue_warnings/flow_strip.png")
const METEOR = preload("res://assets/rogue_warnings/meteor.png")
const MINE = preload("res://assets/rogue_warnings/mine.png")
const TELEGRAPHS = preload("res://assets/rogue_warnings/painted_telegraphs.png")
const GROUND_WAVE = preload("res://assets/rogue_warnings/ground_wave.png")
const BOSS_ARRIVAL = preload("res://assets/rogue_warnings/boss_arrival.png")
const ARRIVAL_RING = preload("res://assets/rogue_warnings/arrival_ring.png")
const ARRIVAL_ICON = preload("res://assets/rogue_warnings/arrival_icon.png")

const RED = Color("ff4759")
const HOT = Color("ff9a9a")
const SHADOW = Color("3e111b")
const PAINT_RED = Color(1.0, .55, .65)
const FLOW_TILE = Vector2(160, 40)
const FLOW_COLUMNS = 8
const FLOW_FRAMES = 32
const SPIRAL_LENGTH = 154.0
const SPIRAL_TURN = Boss.SPIRAL_CURVE * SPIRAL_LENGTH / Boss.SPIRAL_SPEED
const DISK_REGION = Rect2(627, 0, 627, 627)
const DISK_CENTER = Vector2(937, 305)
const SWEEP_REGION = Rect2(240, 646, 378, 565)
const SWEEP_CENTER = Vector2(283, 935)
const WAVE_REGION = Rect2(627, 627, 627, 627)
const WAVE_CENTER = Vector2(938, 935)
const RING_CENTER = Vector2(308, 307)

# JianTou_Bian, JianTou and Rune_034_1 alpha from Anim_FX_Rush_Warning_003.
const RUSH_ALPHA = [Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(0, .875, 0),
	Vector3(.167, .857, .015), Vector3(1, 1, .20), Vector3(.444, .70, .10), Vector3(0, .40, 0),
	Vector3(.50, .673, .204), Vector3(.571, .945, .239), Vector3(0, .50, 0), Vector3(0, .187, 0), Vector3.ZERO]

static var spiral_meshes: Dictionary = {}
static var annulus_meshes: Dictionary = {}

static func paint(canvas, run, warning: Dictionary, visible: Rect2):
	var origin: Vector2 = warning.pos
	var reach: float = warning.radius
	var bounds = Rect2(origin, Vector2.ZERO)
	if warning.kind in ["charge", "burrow", "sweep", "fracture", "boss_seeker", "boss_intercept", "hatchery_web"]: bounds = bounds.expand(warning.end)
	if warning.kind == "shot": reach = 265.0
	if not visible.intersects(bounds.grow(maxf(reach, 40.0))): return
	var age = maxf(0.0, float(warning.total) - float(warning.left))
	var ready = clampf(age / maxf(.001, warning.total), 0.0, 1.0)
	var at: Vector2 = canvas.world(origin)
	var radius: float = float(warning.radius) * canvas.zoom
	match warning.kind:
		"charge": _charge(canvas, at, canvas.world(warning.end), radius, age, ready)
		"slam", "rockfall": _impact(canvas, at, radius, ready, METEOR)
		"pursuit":
			if warning.left <= 1.06:
				_impact(canvas, at, radius, clampf(1.0 - warning.left / 1.06, 0.0, 1.0), null)
		"boss_seeker":
			var end: Vector2 = canvas.world(run.clip_to_cave(origin, warning.end))
			var ink = RED.lerp(HOT, smoothstep(.70, 1.0, ready) * .55)
			_ribbon(canvas, at, end, radius * .90, _flow_frame(age), Color(ink, .44 + ready * .46))
			var arrow_at = at.lerp(end, fposmod(age * 2.7, 1.0))
			_arrow(canvas, arrow_at, at.angle_to_point(end), radius * .85, .92)
		"boss_intercept":
			var end: Vector2 = canvas.world(warning.end)
			_impact(canvas, end, radius, ready, METEOR)
			_stamp(canvas, GROUND_WAVE, at, Vector2.ONE * radius, -.38 * age, Color(RED, (1.0 - ready) * .60))
		"pool", "egg", "silk": _impact(canvas, at, radius, ready, MINE)
		"hatchery_web": HatcheryArt.paint_web(canvas, warning, .48 + ready * .49, false)
		"ring": _annulus(canvas, at, radius, float(warning.inner) * canvas.zoom, age, ready)
		"shot", "fan", "spiral", "salvo": _barrage(canvas, run, warning, at, age, ready)
		"fracture":
			var end: Vector2 = canvas.world(warning.end)
			var edge = RED.lerp(HOT, smoothstep(.72, 1.0, ready) * .72)
			_ribbon(canvas, at, end, radius * 2.0, _flow_frame(age), Color(edge, .60 + ready * .29))
			_ribbon(canvas, at, end, radius * .37, _flow_frame(age + .14), Color(edge, .76))
		"burrow":
			var destination: Vector2 = canvas.world(warning.end)
			var advance = at.lerp(destination, lerpf(.38, 1.0, ready))
			_ribbon(canvas, at, advance, radius * .58, _flow_frame(age), Color(RED, .72))
			_impact(canvas, destination, radius, ready, METEOR)
		"sweep":
			var end: Vector2 = canvas.world(warning.end)
			_sweep(canvas, at, at.angle_to_point(end), radius, ready)

static func _charge(canvas, at: Vector2, end: Vector2, radius: float, age: float, ready: float):
	var length = at.distance_to(end)
	if length < .01: return
	var edge = RED.lerp(HOT, smoothstep(.76, 1.0, ready) * .68)
	var frame = ready * (RUSH_ALPHA.size() - 1)
	var i = mini(floori(frame), RUSH_ALPHA.size() - 2)
	var alpha: Vector3 = RUSH_ALPHA[i].lerp(RUSH_ALPHA[i + 1], frame - i)
	var angle = at.angle_to_point(end)
	_stamp(canvas, BOSS_ARRIVAL, at, Vector2.ONE * radius * 2.0, 0.0, Color(RED, .19))
	_stamp(canvas, GROUND_WAVE, end, Vector2.ONE * radius * 2.0, 0.0, Color(edge, .44))
	canvas.draw_set_transform(at, angle)
	var art = Rect2(0, -radius, length, radius * 2.0)
	canvas.draw_texture_rect(RUSH, art, false, Color(PAINT_RED, .52 + alpha.y * .38))
	canvas.draw_texture_rect(RUSH_FLASH, art, false, Color(RED, alpha.x * .61))
	canvas.draw_texture_rect(RUSH_HIGHLIGHT, art, false, Color(HOT, alpha.z))
	canvas.draw_texture_rect_region(FLOW, art, _flow_region(_flow_frame(age)), Color(edge, .84))
	canvas.draw_set_transform(Vector2.ZERO)
	var spacing: float = 103.0 * canvas.zoom
	var phase = fposmod(age / .5 + .10, 1.0)
	var travel = spacing * _arrow_travel(phase)
	var size = minf(radius * .78, length * .42)
	var axis = at.direction_to(end)
	for index in ceili(length / spacing):
		var x = index * spacing + travel
		var fade = smoothstep(0.0, size * .6, minf(x, length - x))
		if fade > 0.0:
			_arrow(canvas, at + axis * x, angle, size, fade * _arrow_opacity(phase))

static func _impact(canvas, at: Vector2, radius: float, ready: float, texture: Texture2D):
	var edge = RED.lerp(HOT, smoothstep(.70, 1.0, ready) * .68)
	var opacity = .44 + .51 * smoothstep(0.0, 1.0, ready)
	_ground_stamp(canvas, DISK_REGION, DISK_CENTER, 246.0, at, radius, 0.0, opacity)
	if texture != null:
		var extent = Vector2.ONE * radius * lerpf(.45, .95, ready)
		_stamp(canvas, texture, at, extent, .175 * ready, Color(edge, .65))

static func _annulus(canvas, at: Vector2, radius: float, inner: float, age: float, ready: float):
	if radius <= inner: return
	var transform = Transform2D(age * .11, Vector2.ONE * radius, 0.0, at)
	canvas.draw_mesh(_annulus_mesh(inner / radius), TELEGRAPHS, transform,
		Color(PAINT_RED, .38 + .53 * smoothstep(0.0, 1.0, ready)))
	var front = lerpf(minf(radius, inner * 1.14), radius, ready)
	_ground_stamp(canvas, WAVE_REGION, WAVE_CENTER, 220.0, at, front, -.12 * age, .20 + .23 * ready)

static func _sweep(canvas, at: Vector2, angle: float, radius: float, ready: float):
	_ground_stamp(canvas, SWEEP_REGION, SWEEP_CENTER, 256.0, at, radius, angle, .38 + .54 * smoothstep(0.0, 1.0, ready))

static func _barrage(canvas, run, warning: Dictionary, at: Vector2, age: float, ready: float):
	var start: Vector2 = warning.pos
	var target: Vector2 = warning.end
	var is_shooter = warning.kind == "shot"
	var spiral = warning.kind == "spiral"
	var edge = RED.lerp(HOT, smoothstep(.75, 1.0, ready) * .65)
	var length = 204.0 if warning.kind == "fan" else SPIRAL_LENGTH
	var axes: PackedVector2Array
	if is_shooter:
		axes = run.shooter_directions(start, target, warning.count)
		length = clampf(start.distance_to(target), 48.0, 265.0)
	else:
		axes = Boss.barrage_directions(warning.kind, start.angle_to_point(target), warning.count)
	var zoom: float = canvas.zoom
	var core = (22.0 if is_shooter else 41.0) * zoom
	_stamp(canvas, GROUND_WAVE, at, Vector2.ONE * core * 2.0, 0.0, Color(RED, .70))
	_stamp(canvas, MINE if spiral else ARRIVAL_RING, at, Vector2.ONE * core * lerpf(.64, 2.0, ready),
		age * .175, Color(edge, .82))
	var phase = fposmod(age / .5 + .09, 1.0)
	var travel = _arrow_travel(phase)
	var frame = _flow_frame(age)
	var beam_tint = Color(edge, .72 + .27 * ready if is_shooter else .62 + .27 * ready)
	var arrow_size = (23.0 if is_shooter else 16.0) * zoom
	for i in axes.size():
		var axis = axes[i]
		var angle = axis.angle()
		var near: Vector2 = canvas.world(start + axis * minf(core * .76 / zoom, length * .28))
		var far: Vector2 = canvas.world(start + axis * length)
		var arrow_at = near.lerp(far, lerpf(.12, .91, travel))
		if spiral:
			var transform = Transform2D(angle, Vector2.ONE * zoom, 0.0, at)
			canvas.draw_mesh(_spiral_mesh(frame), FLOW, transform, beam_tint)
			var turn = SPIRAL_TURN * lerpf(.23, .95, travel)
			arrow_at = transform * _spiral_point(turn)
			angle += turn
		else:
			angle = near.angle_to_point(far)
			_ribbon(canvas, near, far, (28.0 if is_shooter else 19.0) * zoom, frame, beam_tint)
		if is_shooter or i % 2 == 0 or i == axes.size() - 1:
			_arrow(canvas, arrow_at, angle, arrow_size, _arrow_opacity(phase))

static func paint_arrival(canvas, at: Vector2, radius: float, ready: float, boss: bool):
	var diameter = Vector2.ONE * radius * 2.0
	if boss:
		# BornWarningBoss places Ring_043 on the ground and expands it until emergence.
		var fade = 1.0 - smoothstep(.89, 1.0, ready)
		_stamp(canvas, BOSS_ARRIVAL, at, diameter * lerpf(.005, 1.0, ready), 0.0, Color(RED, fade * .39))
		_stamp(canvas, GROUND_WAVE, at, diameter * lerpf(.22, 1.0, ready), 0.0, Color(RED, fade * .81))
		return
	# Born_Ring_In briefly overshoots before settling and folds away at the end.
	var size = lerpf(0.0, 1.10, ease(clampf(ready / .04, 0.0, 1.0), .38))
	size -= .10 * smoothstep(.04, .10, ready)
	size *= 1.0 - smoothstep(.90, 1.0, ready)
	_stamp(canvas, ARRIVAL_RING, at, diameter * size, 0.0, Color(RED, .78))

static func paint_landing(canvas, shot: Dictionary):
	var at: Vector2 = canvas.world(shot.goal)
	var radius: float = shot.radius * canvas.zoom
	var distance: float = Vector2(shot.origin).distance_to(shot.goal)
	var ready = clampf(shot.travel / maxf(distance, 1.0), 0.0, 1.0)
	if shot.visual == "enemy_egg":
		var extent = radius * lerpf(.42, 1.0, ready)
		_stamp(canvas, GROUND_WAVE, at, Vector2.ONE * radius * 2.0, 0.0, Color(RED, .60))
		_stamp(canvas, ARRIVAL_RING, at, Vector2.ONE * extent * 2.0, 0.0, Color(RED, .92))
		_stamp(canvas, ARRIVAL_ICON, at, Vector2(1.02, .79) * extent, 0.0, Color(HOT, .84))
	else:
		_impact(canvas, at, radius, ready, MINE)

static func paint_hatch(canvas, at: Vector2, radius: float, ready: float):
	var diameter = Vector2.ONE * radius * 2.0
	_stamp(canvas, GROUND_WAVE, at, diameter, 0.0, Color(RED, .50))
	_stamp(canvas, ARRIVAL_RING, at, diameter * lerpf(.48, 1.0, ready), 0.0, Color(HOT, .81))

static func paint_hazard(canvas, zone: Dictionary):
	var fade = smoothstep(0.0, .32, zone.life)
	if zone.get("boss_hazard", "") == "hatchery_web":
		HatcheryArt.paint_web(canvas, zone, fade, true)
		return
	var at: Vector2 = canvas.world(zone.pos)
	var diameter = Vector2.ONE * float(zone.radius) * canvas.zoom * 2.0
	var age = float(zone.total) - float(zone.life)
	if zone.get("boss_hazard", "") == "scorch":
		_ground_stamp(canvas, DISK_REGION, DISK_CENTER, 246.0, at, diameter.x * .5, age * .16, .49 * fade)
		return
	_stamp(canvas, GROUND_WAVE, at, diameter, 0.0, Color(RED, fade * .41))
	_stamp(canvas, MINE, at, diameter, age * .175, Color(RED, fade * (.60 + .12 * sin(age * 5.0))))

static func paint_shockwave(canvas, at: Vector2, radius: float, ready: float):
	_ground_stamp(canvas, WAVE_REGION, WAVE_CENTER, 220.0, at, radius * lerpf(.52, 1.05, ready),
		.175 * ready, (1.0 - ready) * .92)

static func _flow_frame(age: float) -> int:
	return int(fposmod(age * .5, 1.0) * FLOW_FRAMES)

static func _flow_region(frame: int) -> Rect2:
	return Rect2(Vector2(frame % FLOW_COLUMNS, floori(float(frame) / FLOW_COLUMNS)) * FLOW_TILE, FLOW_TILE)

static func _arrow_travel(phase: float) -> float:
	# Jiantou's velocity falls linearly to zero over each half-second particle.
	return phase * (2.0 - phase)

static func _arrow_opacity(phase: float) -> float:
	return 1.0 - smoothstep(.716, 1.0, phase)

static func _ribbon(canvas, start: Vector2, end: Vector2, width: float, frame: int, color: Color):
	var length = start.distance_to(end)
	if length < .01: return
	canvas.draw_set_transform(start, start.angle_to_point(end))
	canvas.draw_texture_rect_region(FLOW, Rect2(0, -width * .5, length, width), _flow_region(frame), color)
	canvas.draw_set_transform(Vector2.ZERO)

static func _arrow(canvas, at: Vector2, angle: float, size: float, alpha: float):
	if size <= .01 or alpha <= .01: return
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect(CHEVRON, Rect2(-Vector2.ONE * size * .59, Vector2.ONE * size * 1.18),
		false, Color(SHADOW, alpha * .82))
	canvas.draw_texture_rect(CHEVRON, Rect2(-Vector2.ONE * size * .5, Vector2.ONE * size), false, Color(HOT, alpha * .95))
	canvas.draw_set_transform(Vector2.ZERO)

static func _spiral_point(turn: float) -> Vector2:
	return Vector2(sin(turn), 1.0 - cos(turn)) * (SPIRAL_LENGTH / SPIRAL_TURN)

static func _spiral_mesh(frame: int) -> ArrayMesh:
	if spiral_meshes.has(frame): return spiral_meshes[frame]
	var vertices = PackedVector2Array()
	var uv = PackedVector2Array()
	var tile = _flow_region(frame).grow(-.5)
	for i in range(9):
		var progress = float(i) / 8.0
		var turn = SPIRAL_TURN * lerpf(.20, 1.0, progress)
		var center = _spiral_point(turn)
		var edge = Vector2.from_angle(turn).orthogonal() * 10.0
		vertices.append_array([center - edge, center + edge])
		uv.append_array([tile.position + Vector2(progress * tile.size.x, 0.0), Vector2(tile.position.x + progress * tile.size.x, tile.end.y)])
	for i in uv.size(): uv[i] /= FLOW.get_size()
	var mesh = _strip_mesh(vertices, uv)
	spiral_meshes[frame] = mesh
	return mesh

static func _annulus_mesh(inner: float) -> ArrayMesh:
	if annulus_meshes.has(inner): return annulus_meshes[inner]
	var vertices = PackedVector2Array()
	var uv = PackedVector2Array()
	var indices = PackedInt32Array()
	# Warp the painted band to match the actual inner and outer hit radii.
	var source = [124.0, 141.0, 245.0, 270.0]
	var radii = [maxf(0.0, inner - .045), inner, 1.0, 1.10]
	var extent = TELEGRAPHS.get_size()
	const STEPS = 64
	const STRIDE = 4
	for i in range(STEPS + 1):
		var direction = Vector2.from_angle(i * TAU / STEPS)
		for band in STRIDE:
			vertices.append(direction * radii[band])
			uv.append((RING_CENTER + direction * source[band]) / extent)
			if i < STEPS and band < STRIDE - 1:
				var a = i * STRIDE + band
				indices.append_array([a, a + 1, a + STRIDE + 1, a, a + STRIDE + 1, a + STRIDE])
	var mesh = _mesh(vertices, uv, indices)
	annulus_meshes[inner] = mesh
	return mesh

static func _strip_mesh(vertices: PackedVector2Array, uv: PackedVector2Array) -> ArrayMesh:
	var indices = PackedInt32Array()
	for i in range(0, vertices.size() - 2, 2):
		indices.append_array([i, i + 1, i + 3, i, i + 3, i + 2])
	return _mesh(vertices, uv, indices)

static func _mesh(vertices: PackedVector2Array, uv: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var data = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

static func _ground_stamp(canvas, region: Rect2, center: Vector2, source_radius: float, at: Vector2,
		radius: float, angle: float, opacity: float):
	var scale = radius / source_radius
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect_region(TELEGRAPHS, Rect2((region.position - center) * scale, region.size * scale), region, Color(PAINT_RED, opacity))
	canvas.draw_set_transform(Vector2.ZERO)

static func _stamp(canvas, texture: Texture2D, at: Vector2, size: Vector2, angle: float, color: Color):
	if size.x <= .01 or size.y <= .01: return
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect(texture, Rect2(-size * .5, size), false, color)
	canvas.draw_set_transform(Vector2.ZERO)
