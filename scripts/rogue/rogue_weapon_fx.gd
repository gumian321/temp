extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Lightning = preload("res://scripts/rogue/rogue_lightning_art.gd")
const SHADER = preload("res://shaders/rogue_weapon_fx.gdshader")

const INK = {
	"neutral": Color("f3bd73"), "water": Color("49bbed"), "earth": Color("b48750"),
	"fire": Color("ff713a"), "wind": Color("83ebcc"), "holy": Color("ffe4a0"),
	"undead": Color("aa80ef"),
}
const HEAD_INK = [Color("f4ca86"), Color("ffd690"), Color("ffe1a1"), Color("ffcf79")]
const PISTOL_OUTLINE := Color("352137")
const SHOT_PROFILES = {
	"core": [Vector2(26, 15), 5.8, 0],
	"shell": [Vector2(48, 34), 12.0, 0],
	"lance": [Vector2(54, 22), 8.4, 1],
	"bone_drill": [Vector2(64, 32), 13.0, 2],
	"arc": [Vector2(36, 25), 8.4, 0],
	"relay_arc": [Vector2(44, 31), 11.0, 2],
	"spore": [Vector2(28, 26), 8.0, 0],
	"acid": [Vector2(27, 21), 8.0, 1],
	"prism_arc": [Vector2(29, 23), 6.8, 0],
	"prism_needle": [Vector2(39, 17), 6.4, 1],
	"prism_spore": [Vector2(29, 27), 8.4, 2],
	"prism_bolt": [Vector2(55, 32), 11.0, 2],
	"thorn": [Vector2(33, 17), 7.5, 0],
	"echo": [Vector2(27, 16), 6.2, 1],
	"hunter": [Vector2(52, 41), 10.0, 2],
	"ember_helix": [Vector2(31, 21), 10.2, 1],
	"tide_sickle": [Vector2(21, 60), 9.5, 2],
	"pressure_wave": [Vector2(35, 66), 8.0, 1],
	"gel_glob": [Vector2(36, 29), 10.0, 2],
}
const EFFECTS = [
	"weapon_muzzle", "weapon_burst", "acid_splash", "ward_contact", "hunter_lightning",
	"storm_network", "relay_impact", "storm_beam", "cleave_sweep", "cleave_cross",
	"jaw_open", "jaw_snap", "prism_relay", "prism_freeze", "prism_rend",
	"prism_venom", "shell_shatter", "poison_eruption", "link",
]
const WAKE_PARTICLE_BUDGET = 216
const IMPACT_PARTICLE_BUDGET = 576

enum Shape { BODY, SPARK, WAVE, SURFACE, GLOW, PISTOL }

class DrawBatch extends Node2D:
	var instances: MultiMesh
	var used := 0

	func setup(quad: Mesh, shader: ShaderMaterial, capacity: int, depth: int):
		material = shader
		z_index = depth
		instances = MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_2D
		instances.use_colors = true
		instances.use_custom_data = true
		instances.mesh = quad
		instances.instance_count = capacity
		instances.visible_instance_count = 0
		instances.custom_aabb = AABB(Vector3(-512, -512, -1), Vector3(8192, 8192, 2))

	func put(at: Vector2, size: Vector2, angle: float, tint: Color, data: Color) -> bool:
		if used >= instances.instance_count: return false
		instances.set_instance_transform_2d(used, Transform2D(angle, size, 0.0, at))
		instances.set_instance_color(used, tint)
		instances.set_instance_custom_data(used, data)
		used += 1
		return true

	func _draw():
		draw_multimesh(instances, null)

var floor
var bodies
var details
var material: ShaderMaterial

func attach(canvas: Node2D):
	var quad = QuadMesh.new()
	quad.size = Vector2.ONE
	material = ShaderMaterial.new()
	material.shader = SHADER
	floor = DrawBatch.new()
	floor.setup(quad, material, 160, -1)
	canvas.add_child(floor)
	bodies = DrawBatch.new()
	bodies.setup(quad, material, 1024, 0)
	canvas.add_child(bodies)
	details = DrawBatch.new()
	details.setup(quad, material, 864, 0)
	canvas.add_child(details)

func begin_frame(clock: float):
	material.set_shader_parameter("clock", fposmod(clock, 4096.0))
	floor.used = 0
	bodies.used = 0
	details.used = 0

func end_frame():
	floor.instances.visible_instance_count = floor.used
	bodies.instances.visible_instance_count = bodies.used
	details.instances.visible_instance_count = details.used

func clear():
	begin_frame(0.0)
	end_frame()

static func element_for(source: String, fallback: String = "neutral") -> String:
	if source.is_empty(): return fallback
	var element = Catalog.attack_element(source)
	return element if INK.has(element) else fallback

static func shot_element(shot: Dictionary) -> String:
	return element_for(shot.get("pressure_recipe", ""), element_for(shot.get("source_weapon", "")))

static func body_extent(shot: Dictionary) -> Vector2:
	var profile: Array = SHOT_PROFILES.get(shot.visual, SHOT_PROFILES.core)
	var size: Vector2 = profile[0]
	if shot.get("heavy", false): size = Vector2(38, 22)
	elif shot.visual == "core": size = Vector2(34, 16)
	if shot.visual == "lance" and shot_element(shot) == "earth": size = Vector2(32, 18)
	return size * float(shot.get("visual_scale", 1.0))

func _put(batch, at: Vector2, size: Vector2, angle: float, ink: Color,
		element: String, shape: Shape, age: float = 0.0, form: float = 0.0) -> bool:
	if ink.a <= .008 or size.x <= .1 or size.y <= .1: return false
	return batch.put(at, size, angle, ink, Color(Catalog.ELEMENT_COLUMN[element], int(shape), age, form))

func paint_sunlight(canvas, effect: Dictionary, bounds: Rect2):
	var radius: float = effect.radius
	if not bounds.grow(radius * 1.20).has_point(effect.pos): return
	var age = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var charge: bool = effect.shape == "sun_aim"
	var alpha = lerpf(.07, .24, age) if charge else .66 * (1.0 - smoothstep(.12, 1.0, age))
	var spread = lerpf(.54, .85, age) if charge else lerpf(.79, 1.24, age)
	var extent: Vector2 = Vector2(2.45, 1.46) * radius * spread * canvas.zoom
	_put(floor, canvas.world(effect.pos), extent, 0.0, Color("ffca74", alpha), "holy", Shape.GLOW, age)

func paint_shot(canvas, shot: Dictionary, points: PackedVector2Array, clock: float):
	var element = shot_element(shot)
	var tint: Color = HEAD_INK[shot.get("head_stage", 0)] if shot.visual == "core" else INK[element]
	var profile: Array = SHOT_PROFILES.get(shot.visual, SHOT_PROFILES.core)
	var rank: int = shot.get("visual_rank", int(shot.get("head_stage", 0)) + 1)
	var heading = Vector2(shot.velocity).angle()
	var seed = fposmod(float(shot.born) * .143 + heading * .47, .90)
	paint_trail(canvas, shot, points, 1.0, clock)
	if rank >= 2 or element in ["fire", "wind"]:
		_wake_particles(canvas, points, element, tint, rank, seed, clock)
	var at: Vector2 = canvas.world(shot.pos)
	var size = body_extent(shot) * canvas.zoom
	var form: int = 1 if shot.get("heavy", false) else profile[2]
	if shot.get("returning", false): form = 2
	var shape := Shape.PISTOL if shot.visual == "core" and not shot.get("heavy", false) else Shape.BODY
	if shape == Shape.PISTOL:
		var ahead: Vector2 = canvas.world(Vector2(shot.pos) + Vector2(shot.velocity).normalized() * 28.0)
		heading = at.angle_to_point(ahead)
	if not _put(bodies, at, size, heading, tint, element, shape, 0.0, float(form) + seed):
		Art.stamp(canvas, "glint", at, size * .63, heading, tint)

func paint_trail(canvas, shot: Dictionary, path: PackedVector2Array, fade: float, clock: float):
	if path.size() < 2 or fade <= .01: return
	var element = shot_element(shot)
	var rank: int = shot.get("visual_rank", int(shot.get("head_stage", 0)) + 1)
	var profile: Array = SHOT_PROFILES.get(shot.visual, SHOT_PROFILES.core)
	var tint: Color = HEAD_INK[shot.get("head_stage", 0)] if shot.visual == "core" else INK[element]
	var width: float = (float(profile[1]) + (3.0 if shot.get("heavy", false) else 0.0)) * canvas.zoom
	var points = path
	if path.size() == 2 and path[0].distance_squared_to(path[1]) > 26.0 * 26.0:
		points = PackedVector2Array([path[0], path[0].lerp(path[1], .29), path[0].lerp(path[1], .61), path[1]])
	var length := 0.0
	for i in range(1, points.size()): length += points[i - 1].distance_to(points[i])
	if length <= .01: return
	var core = PackedVector2Array()
	var filament = PackedVector2Array()
	var shades = PackedColorArray()
	var highlights = PackedColorArray()
	var stride := 0.0
	var hot = tint.lerp(Color.WHITE, .63)
	var pistol: bool = shot.visual == "core" and not shot.get("heavy", false)
	var rim_tint: Color = PISTOL_OUTLINE if pistol else tint
	var rim_alpha := .90 if pistol else .54 + rank * .045
	var ripple := 0.0 if pistol else (.30 if element == "wind" else .16)
	for i in points.size():
		if i > 0: stride += points[i - 1].distance_to(points[i])
		var progress = stride / length
		var alpha = (1.0 - progress) * (1.0 - progress) * fade
		var at: Vector2 = canvas.world(points[i])
		var tangent = points[1].direction_to(points[0]) if i == 0 else points[i].direction_to(points[i - 1])
		var wave = sin(stride * .13 - clock * 27.0) * width * ripple
		var offset = tangent.orthogonal() * wave * smoothstep(0.0, .46, progress)
		core.append(at)
		filament.append(at + offset)
		shades.append(Color(rim_tint, alpha * rim_alpha))
		highlights.append(Color(hot, alpha * (.69 + rank * .055)))
	var texture = "stream" if element in ["water", "fire"] else "nerve"
	Art.stroke(canvas, texture, core, width * 1.30, Color.WHITE, shades)
	Art.stroke(canvas, "nerve", filament, width * .52, Color.WHITE, highlights)

func _wake_particles(canvas, points: PackedVector2Array, element: String, tint: Color, rank: int, seed: float, clock: float):
	if points.size() < 2 or details.used >= WAKE_PARTICLE_BUDGET: return
	var count = 1 + int(rank >= 3) + int(rank == 4 and element in ["fire", "water", "holy"])
	var cycle = fposmod(clock * 3.8 + seed, 1.0)
	var distance = 8.0 + cycle * 23.0
	var segment := 1
	var passed := 0.0
	for i in count:
		while segment < points.size() and passed + points[segment].distance_to(points[segment - 1]) < distance:
			passed += points[segment].distance_to(points[segment - 1])
			segment += 1
		if segment >= points.size(): break
		var direction = points[segment - 1].direction_to(points[segment])
		var side = direction.orthogonal() * (1.0 if i % 2 == 0 else -1.0)
		var at = points[segment - 1] + direction * (distance - passed) + side * (1.5 + cycle * (7.0 + i * 1.5))
		if element == "fire": at += Vector2.UP * cycle * 6.5
		var size = Vector2(8.0 - i, 5.7 - i * .55) * canvas.zoom
		_put(details, canvas.world(at), size, direction.angle(), Color(tint, sin(cycle * PI) * (.82 - i * .16)),
			element, Shape.SPARK, cycle, seed)
		distance += 18.0

func paint_water_seed(at: Vector2, zoom: float, angle: float, depth: bool, scale: float):
	var size = (Vector2(36, 28) if depth else Vector2(29, 23)) * zoom * scale
	_put(bodies, at, size, angle, INK.water, "water", Shape.BODY, 0.0, 1.16 if not depth else .43)

func paint_pool(canvas, zone: Dictionary, visible: Rect2):
	var radius: float = zone.radius
	if not visible.grow(radius).has_point(zone.pos): return
	var deep: bool = zone.get("deep", false)
	var tint = Color("4abecb") if deep else Color("5196d5")
	if zone.get("pressure_recipe", "") == "prism_orb": tint = tint.lerp(INK.holy, .30)
	tint.a = smoothstep(0.0, .42, zone.life) * (.73 if deep else .61)
	_put(floor, canvas.world(zone.pos), Vector2.ONE * radius * 2.10 * canvas.zoom, 0.0, tint, "water",
		Shape.SURFACE, 0.0, (1.0 if deep else 0.0) + fposmod(float(zone.pos.x) * .019, .91))

func paint_trap(canvas, trap: Dictionary, clock: float):
	var at: Vector2 = canvas.world(trap.pos)
	var zoom: float = canvas.zoom
	var armed: bool = trap.arm <= clock
	var fade = minf(1.0, float(trap.life) / .34)
	var ring_tint = Color(INK.water, fade * (.26 if armed else .50))
	_put(floor, at, Vector2.ONE * 82.0 * zoom, 0.0, ring_tint, "water", Shape.WAVE, .54 if armed else .34)
	for i in 3:
		var axis = Vector2.from_angle(i * TAU / 3.0 + .26)
		_put(details, at + axis * 11.0 * zoom, Vector2(20, 12) * zoom, axis.angle(),
			Color(INK.undead, fade), "undead", Shape.BODY, 0.0, float(i) * .2)

func paint_ward(at: Vector2, direction: Vector2, zoom: float, phase: float):
	_put(bodies, at, Vector2(34, 29) * zoom, direction.angle(), INK.wind, "wind", Shape.BODY, 0.0, 2.0 + fposmod(phase, .90))

func paint_blade_chip(at: Vector2, direction: Vector2, zoom: float, phase: float, extension: float):
	var progress = fposmod(phase * 5.7, 1.0)
	var place = at + (direction.orthogonal() * (9.0 + 23.0 * progress) - direction * (4.0 + 5.0 * progress)) * zoom
	_put(details, place, Vector2(12.0, 7.0) * zoom * (1.0 - progress * .53), direction.angle() + progress,
		Color(INK.earth, sin(progress * PI) * extension), "earth", Shape.SPARK, progress, .24)

func paint_impact(canvas, hit: Dictionary, opacity: float):
	var age = 1.0 - clampf(hit.life / hit.total, 0.0, 1.0)
	var element = element_for(hit.get("source_weapon", ""))
	var tint: Color = INK[element]
	var at: Vector2 = canvas.world(hit.pos)
	var reach = minf(46.0, hit.radius) * canvas.zoom
	var direction = Vector2.from_angle(hit.angle)
	var fade = opacity * (1.0 - smoothstep(.25, 1.0, age))
	var size = reach * lerpf(.62, 1.04, age)
	var bite = hit.get("visual", "") == "hunter"
	if bite:
		for side in [-1.0, 1.0]:
			var offset = direction.orthogonal() * side * reach * (.24 + .25 * age)
			_put(details, at + offset, Vector2(size * 1.26, size * .43), hit.angle + side * .66,
				Color(tint, fade), "undead", Shape.BODY, age, 1.23)
	else:
		var shape = Shape.BODY if element == "fire" else Shape.WAVE
		var angle = direction.rotated(-age * .78).angle() if element == "fire" else hit.angle
		_put(details, at + direction * size * .12, Vector2(1.28, 1.0) * size, angle, Color(tint, fade),
			element, shape, age, .28)
	if details.used < IMPACT_PARTICLE_BUDGET:
		_particles(at, reach * .74, direction, element, tint, 3 if bite else 4, age, fade, false)

func _particles(at: Vector2, reach: float, axis: Vector2, element: String, tint: Color,
		count: int, age: float, fade: float, spread: bool):
	for i in count:
		var seed = fposmod(at.x * .077 + at.y * .031 + float(i) * .743, 1.0)
		var angle = axis.angle() + (i * TAU / count + seed * .51 if spread else (seed - .50) * 2.72)
		var ray = Vector2.from_angle(angle)
		var speed = .48 + .55 * seed
		var t = 1.0 - (1.0 - age) * (1.0 - age)
		var place = at + ray * reach * (.12 + t * speed)
		if element == "fire": place += Vector2.UP * reach * age * (.22 + seed * .28)
		if element == "water": place += Vector2.UP * reach * sin(age * PI) * .22
		var size = clampf(reach * (.15 + seed * .13), 3.0, 12.0) * (1.15 - .55 * age)
		var extent = Vector2(size * (1.5 if element in ["fire", "wind"] else 1.0), size)
		_put(details, place, extent, angle + age * seed, Color(tint, fade * (.64 + seed * .36)),
			element, Shape.SPARK, age, seed * .90)

func _burst(at: Vector2, reach: float, axis: Vector2, element: String, age: float, fade: float, count: int):
	var tint: Color = INK[element]
	_put(details, at, Vector2.ONE * (2.02 * reach), axis.angle(), Color(tint, fade * .74), element, Shape.WAVE, age, .19)
	if element == "fire":
		var lift = Vector2.UP * (reach * age * .24)
		_put(details, at + lift, Vector2(.95, .62) * reach, -PI * .5 + axis.x * .20,
			Color(tint, fade), "fire", Shape.BODY, age, .82)
	_particles(at, reach, axis, element, tint, count, age, fade, true)

func paint_effect(canvas, run, effect: Dictionary, visible: Rect2) -> bool:
	if effect.kind not in EFFECTS: return false
	var bounds = Rect2(effect.pos, Vector2.ZERO).expand(effect.end).grow(effect.radius + 170.0)
	if not visible.intersects(bounds): return true
	var age = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var fade = 1.0 - smoothstep(.13, 1.0, age)
	var at: Vector2 = canvas.world(effect.pos)
	var end: Vector2 = canvas.world(effect.end)
	var axis = at.direction_to(end)
	if axis == Vector2.ZERO: axis = Vector2.RIGHT
	var zoom: float = canvas.zoom
	var reach: float = effect.radius * zoom
	var source: String = effect.get("source_weapon", "")
	var element = element_for(source)
	var beat: float = run.elapsed
	match effect.kind:
		"weapon_muzzle":
			var size = minf(reach, 29.0 * zoom)
			var tint: Color = effect.color if element == "neutral" else INK[element]
			_put(details, at + axis * size * .29, Vector2(1.70, .96) * size, axis.angle(), Color(tint, fade),
				element, Shape.BODY, age, .24)
			_particles(at, size * 1.15, axis, element, tint, 3, age, fade, false)
		"weapon_burst":
			_burst(at, reach, axis, element, age, fade, 8 if element == "fire" else 6)
		"acid_splash":
			_burst(at, reach, -axis, "water", age, fade, 9)
		"ward_contact":
			Lightning.current(canvas, at, end, beat, 2.8 * zoom, Color(INK.wind, fade))
			_burst(end, reach * .60, axis, "wind", age, fade, 3)
		"hunter_lightning":
			var bright = fade * (1.0 - smoothstep(.22, .82, age))
			var apex = at - Vector2(29.0, 153.0) * zoom
			Lightning.current(canvas, apex, at, beat, 4.1 * zoom, Color(Lightning.SKY, bright))
			Lightning.current(canvas, at + Vector2(56.0, -87.0) * zoom, at, beat + .22, 2.1 * zoom, Color(INK.wind, bright))
			_burst(at, reach * .89, Vector2.UP, "undead", age, fade, 7)
		"storm_network", "relay_impact", "storm_beam":
			var beam = effect.kind == "storm_beam"
			Lightning.current(canvas, at, end, beat, (4.6 if beam else 3.2) * zoom, Color(INK.wind, fade))
			var side = axis.orthogonal() * (6.0 if beam else 4.0) * zoom
			Lightning.current(canvas, at + side, end - side, beat + .24, 1.95 * zoom, Color("c5ffd9", fade * .78))
			_burst(end, reach * (.81 if beam else .62), axis, "wind", age, fade, 5)
		"shell_shatter":
			if at.distance_squared_to(end) > 12.0 * 12.0 * zoom * zoom:
				_ribbon(canvas, at, end, "fire", 11.0 * zoom, fade)
			_burst(at, reach, axis, "fire", age, fade, 11)
		"prism_relay":
			Lightning.current(canvas, at, end, beat, 2.6 * zoom, Color(INK.holy, fade))
			_burst(end, reach * .60, axis, "holy", age, fade, 5)
		"prism_freeze", "prism_rend", "prism_venom":
			_burst(at, reach, axis, "holy", age, fade, 8)
			var accent: String = {"prism_freeze": "wind", "prism_rend": "earth", "prism_venom": "water"}[effect.kind]
			_particles(at, reach * .80, axis, accent, INK[accent], 5, age, fade, true)
			if effect.kind == "prism_rend":
				for sign in [-1.0, 1.0]:
					_put(details, at, Vector2(1.59, .14) * reach, axis.angle() + sign * .62, Color(INK.holy, fade),
						"holy", Shape.BODY, age, 1.18)
		"poison_eruption":
			var front = at.lerp(end, ease(age, .64))
			_ribbon(canvas, at, front, "water", reach * .52, fade)
			_burst(front, reach * .76, axis, "water", age, fade, 8)
		"cleave_sweep", "cleave_cross":
			_paint_cleave(canvas, run, effect, at, end, age, fade)
		"jaw_open", "jaw_snap":
			_paint_jaw(canvas, effect.kind == "jaw_open", at, reach, axis, age, fade)
		"link":
			_paint_link(canvas, source, at, end, axis, reach, age, fade, beat)
	return true

static func _ribbon(canvas, start: Vector2, end: Vector2, element: String, width: float, fade: float):
	if start.distance_squared_to(end) < 1.0: return
	var ink: Color = INK[element]
	var path = PackedVector2Array([start, start.lerp(end, .47), end])
	var shades = PackedColorArray([Color(ink, fade * .12), Color(ink, fade * .70), Color(ink, fade * .21)])
	var bright = ink.lerp(Color.WHITE, .65)
	var core = PackedColorArray([Color(bright, 0.0), Color(bright, fade * .93), Color(bright, fade * .14)])
	Art.stroke(canvas, "stream", path, width, Color.WHITE, shades)
	Art.stroke(canvas, "nerve", path, width * .31, Color.WHITE, core)

func _paint_link(canvas, source: String, at: Vector2, end: Vector2, axis: Vector2, reach: float,
		age: float, fade: float, clock: float):
	match source:
		"blade_fused":
			var side = axis.orthogonal() * reach * .11
			_ribbon(canvas, at + side, end - side, "fire", reach * .29, fade)
			_ribbon(canvas, at - side, end + side, "fire", reach * .18, fade * .74)
		"plague_fused":
			_burst(at, reach * .47, axis, "water", age, fade * .74, 4)
		"brood_fused", "hunter_nest", "blade_hunter":
			_ribbon(canvas, at, end, "undead", reach * .31, fade)
			_burst(end, reach * .70, axis, "undead", age, fade, 7)
			if source == "blade_hunter": _particles(end, reach, axis, "earth", INK.earth, 4, age, fade, false)
		"orb_lance":
			_ribbon(canvas, at, end, "fire", reach * .21, fade * .78)
			_burst(end, reach * .59, axis, "wind", age, fade, 4)
		"chain_pool":
			Lightning.current(canvas, at, end, clock, 2.8 * canvas.zoom, Color(INK.wind, fade))
			_burst(end, reach * .88, axis, "water", age, fade, 5)
		"orb_spore":
			_burst(end, reach, axis, "water", age, fade, 6)
			_particles(end, reach * .83, axis, "wind", INK.wind, 4, age, fade, true)
		"spore_nest":
			_put(details, end, Vector2.ONE * reach * 1.86, 0.0, Color(INK.water, fade * .56),
				"water", Shape.WAVE, .32 + age * .52, .24)
			for i in 3:
				var ray = Vector2.from_angle(i * TAU / 3.0 + .34)
				var point = end + ray * reach * lerpf(.83, .33, age)
				_put(details, point, Vector2(.68, .39) * reach, ray.angle() + PI,
					Color(INK.undead, fade), "undead", Shape.BODY, age, float(i) * .21)
		"blade_pool":
			_ribbon(canvas, at, end, "water", reach * .62, fade * .83)
			_particles(at, reach * .55, axis, "earth", INK.earth, 4, age, fade, false)
		"lance_nest":
			_ribbon(canvas, at, end, "fire", reach * .17, fade)
			_ribbon(canvas, at - axis.orthogonal() * reach * .18, end, "undead", reach * .28, fade)
		"lance_blade":
			_ribbon(canvas, at, end, "earth", reach * .31, fade)
			_burst(end, reach * .82, axis, "earth", age, fade, 7)
		_:
			var element = element_for(source)
			_ribbon(canvas, at, end, element, reach * .28, fade)
			_burst(end, reach * .65, axis, element, age, fade, 4)

func _paint_cleave(canvas, run, effect: Dictionary, at: Vector2, end: Vector2, age: float, fade: float):
	var reach = at.distance_to(end)
	if reach < 1.0: return
	var mirrored: float = -1.0 if effect.kind == "cleave_cross" else 1.0
	var angle = at.angle_to_point(end) + mirrored * lerpf(-.78, .57, ease(age, .60))
	var path = PackedVector2Array()
	var shade = PackedColorArray()
	var edge = PackedColorArray()
	var tip: Vector2 = effect.pos
	for i in 10:
		var progress = float(i) / 9.0
		var ray = Vector2.from_angle(angle - mirrored * progress * 1.48)
		var goal: Vector2 = effect.pos + ray * (reach / canvas.zoom) * lerpf(.98, .53, progress)
		var point: Vector2 = run.clip_to_cave(effect.pos, goal)
		if i == 0: tip = point
		path.append(canvas.world(point))
		var alpha = sin(PI * (.12 + progress * .88)) * fade
		shade.append(Color(INK.earth, alpha * .94))
		edge.append(Color("fff0c7", alpha * .99))
	Art.stroke(canvas, "nerve", path, (13.0 + 7.0 * (1.0 - age)) * canvas.zoom, Color.WHITE, shade)
	Art.stroke(canvas, "nerve", path, 4.4 * canvas.zoom, Color.WHITE, edge)
	_particles(canvas.world(tip), 27.0 * canvas.zoom, Vector2.from_angle(angle).orthogonal() * mirrored,
		"earth", INK.earth, 5, age, fade, false)

func _paint_jaw(canvas, opened: bool, at: Vector2, reach: float, axis: Vector2, age: float, fade: float):
	var spread = lerpf(.76, .38, age) if opened else lerpf(.35, .12, age)
	for side in [-1.0, 1.0]:
		var offset = axis.orthogonal() * (reach * spread * side)
		var size = Vector2(1.43, .30) * reach
		_put(details, at + offset, size, axis.angle() - side * (.27 + spread * .24),
			Color(INK.earth, .65 + age * .32 if opened else fade), "earth", Shape.BODY, age, .14)
	if not opened: _burst(at, reach * .78, axis, "earth", age, fade, 8)
