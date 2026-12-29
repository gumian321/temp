extends Node2D

const MIX := preload("res://shaders/mine_particle_mix.gdshader")
const ADD := preload("res://shaders/mine_particle_add.gdshader")
const GLOW := preload("res://shaders/mine_glow_sprite.gdshader")
const DOT := 0
const STREAK := 1
const CHIP := 2
const STAR := 3
const SMOKE := 4
const SHIELD := 5
const RING := 6
const STAIN := 7
const MOTES := 60
const DECALS := 128
const LEAN_DECALS := 32
const STONE_SPRAY := [Vector4(6, 2, 80, 185), Vector2(.28, .46), 4.2, 0.0, 0.0]
const DIG_SPARKS := [Vector4(5, 1.5, 140, 270), Vector2(.18, .32), 5.8, .014, .75]
const STRIKE := [Vector4(7, 2, 160, 320), Vector2(.20, .36), 5.2, .014, .85]
const CLANG := [Vector4(6, 1.5, 220, 390), Vector2(.16, .30), 6.8, .018, .90]
const SHATTER := [Vector4(9, 3, 135, 265), Vector2(.38, .58), 3.6, 0.0, .65]
const BLAST_FIRE := [Vector4(7, 2, 190, 430), Vector2(.26, .52), 4.8, .016, .90]
const BLAST_SMOKE := [Vector4(18, 44, 55, 135), Vector2(.50, .85), 3.2, 0.0, 0.0]
const DASH_DUST := [Vector4(9, 19, 35, 80), Vector2(.28, .44), 4.8, 0.0, 0.0]
const COUNTER := [Vector4(8, 2, 180, 350), Vector2(.24, .40), 5.5, .020, .90]
const SHELL := [Vector4(7, 3, 95, 250), Vector2(.30, .52), 4.6, 0.0, 0.0]

class Particle:
	var position := Vector2.ZERO
	var velocity := Vector2.ZERO
	var size := Vector2.ZERO
	var angle := 0.0
	var spin := 0.0
	var age := 0.0
	var life := 0.0
	var drag := 0.0
	var stretch := 0.0
	var tint := Color.WHITE
	var shape := 0
	var hot := 0.0
	var priority := 0

class Pool:
	var mesh: MultiMesh
	var items: Array[Particle] = []
	var next := 0

	func _init(capacity: int):
		for index in capacity: items.append(Particle.new())

	func claim(priority: int, capacity: int) -> Particle:
		for offset in capacity:
			var index := (next + offset) % capacity
			var item := items[index]
			if item.age < item.life and item.priority > priority: continue
			next = (index + 1) % capacity
			item.priority = priority
			item.age = 0.0
			return item
		return null

	func clear():
		for item in items: item.life = 0.0
		next = 0
		if mesh != null: mesh.visible_instance_count = 0

static var artwork: ImageTexture
var regular := Pool.new(320)
var sparks := Pool.new(260)
var decals := Pool.new(DECALS)
var floaters := Pool.new(MOTES)
var glow_mesh: MultiMesh
var lights := 0
var rng := RandomNumberGenerator.new()
var rich := true
var mote_kind: int
var rock_count := 0
var dash_dust_clock := 0.0
var last_rock := -INF
var hit_times := {}
var view := Rect2()
var world_origin := Vector2.ZERO
var zoom := 1.0

func _ready():
	if DisplayServer.get_name() == "headless": return
	_build_batches()

func _build_batches():
	if artwork == null: artwork = _paint_atlas()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	decals.mesh = _batch("GroundDecals", decals.items.size(), MIX, quad, -8)
	glow_mesh = _batch("EnvironmentGlow", 96, GLOW, quad, -1)
	floaters.mesh = _batch("EcologyMotes", MOTES, ADD, quad, -1)
	regular.mesh = _batch("ImpactParticles", regular.items.size(), MIX, quad, 0)
	sparks.mesh = _batch("ImpactSparks", sparks.items.size(), ADD, quad, 0)

func _batch(label: String, count: int, effect: Shader, quad: QuadMesh, layer: int) -> MultiMesh:
	var batches := MultiMesh.new()
	batches.transform_format = MultiMesh.TRANSFORM_2D
	batches.use_colors = true
	batches.use_custom_data = true
	batches.mesh = quad
	batches.instance_count = count
	batches.visible_instance_count = 0
	var ink := ShaderMaterial.new()
	ink.shader = effect
	if effect != GLOW: ink.set_shader_parameter("atlas_tex", artwork)
	var layer_node := MultiMeshInstance2D.new()
	layer_node.name = label
	layer_node.multimesh = batches
	layer_node.material = ink
	layer_node.z_index = layer
	add_child(layer_node)
	return batches

func reset(seed: int, ecology: int):
	rng.seed = seed ^ 0x5a3b8a1
	mote_kind = ecology
	for pool in [regular, sparks, decals, floaters]: pool.clear()
	if glow_mesh != null: glow_mesh.visible_instance_count = 0
	world_origin = Vector2.ZERO
	view = Rect2()
	lights = 0
	last_rock = -INF
	rock_count = 0
	dash_dust_clock = 0.0
	hit_times.clear()

func set_quality(full: bool):
	if rich == full: return
	rich = full
	if not rich:
		floaters.clear()
		for index in range(LEAN_DECALS, DECALS): decals.items[index].life = 0.0
		if decals.mesh != null: decals.mesh.visible_instance_count = mini(decals.mesh.visible_instance_count, LEAN_DECALS)
		if glow_mesh != null: glow_mesh.visible_instance_count = mini(glow_mesh.visible_instance_count, 8)

func _put(pool: Pool, item: Particle, shape: int, at: Vector2, size: Vector2, tint: Color,
		life: float, hot: float, motion := Vector2.ZERO, drag := 0.0, stretch := 0.0):
	item.shape = shape
	item.position = at
	item.size = size
	item.tint = tint
	item.life = life
	item.hot = hot
	item.velocity = motion
	item.drag = drag
	item.stretch = stretch
	item.angle = motion.angle() if stretch > 0.0 else rng.randf_range(0.0, TAU)
	item.spin = rng.randf_range(-6.0, 6.0) if pool == regular and shape == CHIP else 0.0

func _spray(pool: Pool, shape: int, amount: int, at: Vector2, tint: Color, preset: Array,
		axis := Vector2.ZERO, arc := PI, priority := 1):
	var span: Vector4 = preset[0]
	var life: Vector2 = preset[1]
	var direction := axis.angle()
	var count := amount if rich else maxi(1, ceili(amount * 0.5))
	for index in count:
		var item := pool.claim(priority, pool.items.size())
		if item == null: break
		var heading := direction + rng.randf_range(-arc, arc)
		var velocity := Vector2.from_angle(heading) * rng.randf_range(span.z, span.w)
		_put(pool, item, shape, at, Vector2(span.x, span.y), tint, rng.randf_range(life.x, life.y), preset[4],
			velocity, preset[2], preset[3])

func _pulse(shape: int, at: Vector2, tint: Color, size: Vector2, life: float):
	var item := sparks.claim(2, sparks.items.size())
	if item != null: _put(sparks, item, shape, at, size, tint, life, .22)

func _decal(shape: int, at: Vector2, radius: float, tint: Color):
	var item := decals.claim(0, DECALS if rich else LEAN_DECALS)
	_put(decals, item, shape, at, Vector2.ONE * radius * 2.0, tint, INF, 0.0)

func emit_event(kind: StringName, at: Vector2, axis: Vector2, tint: Color, subject: int, elapsed: float):
	match kind:
		&"dig_rock", &"hard_rock", &"blast_rock", &"rock_impact":
			if kind in [&"blast_rock", &"rock_impact"]: _decal(STAIN, at + axis * 5.0, 49.0, Color("#170f0c8a"))
			elif kind != &"rock_impact":
				rock_count += maxi(1, subject)
				if rock_count >= 3:
					_decal(CHIP, at + axis * 5.0, rng.randf_range(12, 18), Color("#48352b56"))
					rock_count %= 3
			if elapsed - last_rock < .036: return
			last_rock = elapsed
			_spray(regular, CHIP, 6, at, Color(tint.darkened(.28), .91), STONE_SPRAY, axis, 1.02)
			_spray(sparks, STREAK, 4 if kind == &"dig_rock" else 7, at, Color(tint, .79), DIG_SPARKS, axis, 1.02)
			if kind != &"dig_rock": _pulse(DOT, at, Color(tint, .46), Vector2(28, 46), .13)
		&"block", &"flank":
			if elapsed - float(hit_times.get(subject, -INF)) < .07: return
			if hit_times.size() >= 128: hit_times.clear()
			hit_times[subject] = elapsed
			var front := kind == &"block"
			_spray(sparks, STREAK, 10 if front else 7, at, Color(tint, .84), CLANG if front else STRIKE, axis, .83)
			if not front: _spray(sparks, STAR, 4, at, Color(tint, .84), STRIKE, axis, .87)
		&"shield_break":
			_spray(sparks, SHIELD, 16, at, Color(tint, .90), SHATTER, Vector2.ZERO, PI, 2)
			_pulse(RING, at, Color(tint, .70), Vector2(24, 88), .32)
			_pulse(DOT, at, Color(tint, .59), Vector2(116, 188), .15)
		&"explosion":
			_decal(STAIN, at, 54.0, Color("#170e0a91"))
			_spray(regular, SMOKE, 10, at, Color("#37251f9d"), BLAST_SMOKE)
			_spray(sparks, STREAK, 24, at, Color(tint, .90), BLAST_FIRE, Vector2.ZERO, PI, 2)
			_pulse(RING, at, Color(tint, .78), Vector2(20, 104), .28)
			_pulse(DOT, at, Color(tint, .62), Vector2(88, 198), .15)
		&"sniper_wall":
			_spray(sparks, STREAK, 10, at, Color(tint, .82), CLANG, axis, .87)
			_spray(regular, SMOKE, 5, at, Color("#8c857873"), DASH_DUST, axis, .87)
		&"counter":
			_spray(sparks, STREAK, 12, at, Color(tint, .86), COUNTER, Vector2.ZERO, PI, 2)
			_spray(sparks, STAR, 4, at, Color(tint, .86), COUNTER, Vector2.ZERO, PI, 2)
			_pulse(RING, at, Color(tint, .81), Vector2(22, 96), .34)
		&"sever", &"kill", &"acid_kill", &"elite_kill":
			var severed := kind == &"sever"
			_spray(regular, CHIP, 6 if severed else 8, at, Color(tint.darkened(.30), .82), SHELL)
			_spray(sparks, STREAK, 14 if severed else 4, at, Color(tint, .79), STRIKE)
			if kind == &"acid_kill": _decal(STAIN, at, 34.0, Color("#455c2866"))
			if kind == &"elite_kill": _decal(STAIN, at, 29.0, Color(tint.darkened(.60), .34))
		&"muzzle":
			_pulse(DOT, at + axis * 8.0, Color(tint, .42), Vector2(48, 70), .07)
		&"burst":
			_pulse(DOT, at, Color(tint, .62), Vector2(128, 205), .15)

func begin(world, dt: float):
	world_origin = world.world(Vector2.ZERO)
	zoom = world.zoom
	var viewport: Vector2 = world.get_viewport_rect().size / zoom
	view = Rect2(world.camera - viewport * .5, viewport)
	lights = 0
	var run = world.game.run
	if run.dash_left > 0.0:
		dash_dust_clock -= dt
		if dash_dust_clock <= 0.0 and dt > 0.0:
			_spray(regular, SMOKE, 2, run.pos - run.dash_axis * 19.0, Color("#a991755a"), DASH_DUST, -run.dash_axis, 1.05, 0)
			dash_dust_clock = .03
	else:
		dash_dust_clock = 0.0

func glow(at: Vector2, size: Vector2, tint: Color, sharp: float, angle := 0.0):
	if glow_mesh == null or lights >= glow_mesh.instance_count or not view.grow(maxf(size.x, size.y) * .5).has_point(at): return
	glow_mesh.set_instance_transform_2d(lights, Transform2D(angle, size * zoom, 0.0, at * zoom + world_origin))
	glow_mesh.set_instance_color(lights, tint)
	glow_mesh.set_instance_custom_data(lights, Color(sharp, 0, 0, 0))
	lights += 1

func finish(dt: float, elapsed: float):
	if glow_mesh == null: return
	glow_mesh.visible_instance_count = lights
	_render(regular, dt)
	_render(sparks, dt)
	_render(decals, dt, true)
	if rich: _motes(dt, elapsed)

func _render(pool: Pool, dt: float, persistent := false):
	var count := 0
	for item in pool.items:
		if item.age >= item.life: continue
		var opacity := item.tint.a
		var size := item.size.x
		if not persistent:
			item.age += dt
			if item.age >= item.life: continue
			item.position += item.velocity * dt
			item.velocity *= exp(-item.drag * dt)
			item.angle += item.spin * dt
			var age := item.age / item.life
			size = lerpf(size, item.size.y, age)
			opacity *= 1.0 - smoothstep(.06, 1.0, age)
		else:
			item.age += dt
			opacity *= lerpf(1.0, .68, smoothstep(18.0, 70.0, item.age))
		var stretch := clampf(1.0 + item.stretch * item.velocity.length(), 1.0, 3.0)
		var dimensions := Vector2(size * stretch, size)
		if not view.grow(dimensions.x * .5).has_point(item.position): continue
		_write(pool.mesh, count, item, dimensions, opacity)
		count += 1
	pool.mesh.visible_instance_count = count

func _write(mesh: MultiMesh, index: int, item: Particle, size: Vector2, opacity: float):
	mesh.set_instance_transform_2d(index, Transform2D(item.angle, size * zoom, 0.0, item.position * zoom + world_origin))
	mesh.set_instance_color(index, Color(item.tint, clampf(opacity, 0.0, 1.0)))
	mesh.set_instance_custom_data(index, Color(float(item.shape % 4) / 255.0, float(item.shape >> 2) / 255.0, item.hot, 0.0))

func _motes(dt: float, elapsed: float):
	const COLOR := [Color("#e8be8457"), Color("#a5e87052"), Color("#c7f7ff75"), Color("#9df2746b"), Color("#ff945985")]
	const SPEED := [Vector4(-10, 10, -6, 8), Vector4(-8, 12, 12, 26), Vector4(-7, 7, -9, 9), Vector4(-12, 12, -14, -4), Vector4(-22, 22, -48, -22)]
	var bounds := view.grow(90.0)
	var count := 0
	for index in MOTES:
		var item := floaters.items[index]
		if item.age >= item.life:
			var speed: Vector4 = SPEED[mote_kind]
			item.position = bounds.position + bounds.size * Vector2(rng.randf(), rng.randf())
			item.life = rng.randf_range(1.8, 3.6) if mote_kind == 4 else rng.randf_range(3.5, 7.5)
			item.age = rng.randf_range(0, item.life * .66)
			item.velocity = Vector2(rng.randf_range(speed.x, speed.y), rng.randf_range(speed.z, speed.w))
			item.shape = [STAR if index % 3 == 0 else DOT, SMOKE if index % 2 == 0 else DOT,
				STAR if index % 3 != 0 else DOT, DOT, STREAK if index % 3 == 0 else DOT][mote_kind]
			item.tint = Color("#cf8ef061") if mote_kind == 3 and index % 5 == 0 else COLOR[mote_kind]
			item.size.x = rng.randf_range(3.0, 7.0)
			item.hot = .27 if mote_kind in [0, 1, 3] else .56
			item.angle = item.velocity.angle()
		item.age += dt
		var drift := sin(elapsed * (1.1 + float(mote_kind) * .2) + index) * (5.0 + float(mote_kind))
		item.position += (item.velocity + Vector2(drift, 0.0)) * dt
		if not bounds.has_point(item.position):
			item.position = bounds.position + Vector2(fposmod(item.position.x - bounds.position.x, bounds.size.x),
				fposmod(item.position.y - bounds.position.y, bounds.size.y))
		if not view.grow(10.0).has_point(item.position): continue
		var pulse := .68 + .29 * sin(elapsed * (1.8 + .66 * float(mote_kind)) + index * 1.7)
		var fade := smoothstep(0.0, .22, item.age) * (1.0 - smoothstep(.64, 1.0, item.age / item.life))
		var size := Vector2.ONE * item.size.x
		if item.shape == STREAK: size.x *= 1.45
		_write(floaters.mesh, count, item, size, item.tint.a * pulse * fade)
		count += 1
	floaters.mesh.visible_instance_count = count

static func _paint_atlas() -> ImageTexture:
	var image := Image.create_empty(256, 128, false, Image.FORMAT_RGBA8)
	for shape in 8:
		for y in range(2, 62):
			for x in range(2, 62):
				var p := (Vector2(x, y) + Vector2(.5, .5)) / 32.0 - Vector2.ONE
				var radius := p.length()
				var grain := float((x * 17 + y * 37 + x * y * 13) % 31) / 31.0
				var alpha := 0.0
				match shape:
					DOT: alpha = exp(-5.7 * radius * radius) * (1.0 - smoothstep(.56, .88, radius))
					STREAK: alpha = (1.0 - smoothstep(.05, .51, absf(p.y) / maxf(.1, 1.0 - absf(p.x)))) * (1.0 - smoothstep(.23, .88, absf(p.x)))
					CHIP: alpha = 1.0 - smoothstep(.50, .65, maxf(absf(p.y + .23 * p.x), absf(p.x - .29 * p.y)) + .16 * p.x + .10 * grain)
					STAR: alpha = 1.0 - smoothstep(.55, .89, pow(pow(absf(p.x), .56) + pow(absf(p.y), .56), 1.78))
					SMOKE: alpha = exp(-3.4 * radius * radius) * (1.0 - smoothstep(.52, .89, radius + .14 * sin(9.0 * p.x + 4.0 * p.y))) * (.70 + .30 * grain)
					SHIELD: alpha = 1.0 - smoothstep(.05, .16, absf(maxf(absf(p.x) * .92 + absf(p.y) * .52, absf(p.y)) - .64))
					RING: alpha = 1.0 - smoothstep(.023, .090, absf(radius - .74))
					STAIN: alpha = (1.0 - smoothstep(.30, .85, radius + .12 * sin(6.0 * p.angle()) + .18 * grain)) * (.56 + .42 * grain)
				var heat := (1.0 - minf(radius, 1.0)) * (.76 + .24 * grain)
				image.set_pixel(x + (shape % 4) * 64, y + (shape >> 2) * 64, Color(heat, heat, heat, alpha))
	return ImageTexture.create_from_image(image)
