extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const ATLAS = preload("res://assets/ironjaw_elemental/weapon_motion_fx.png")
const FRAME_SIZES = [
	Vector2(304, 108), Vector2(304, 104), Vector2(304, 116),
	Vector2(224, 304), Vector2(304, 174), Vector2(240, 240),
	Vector2(304, 264), Vector2(112, 304), Vector2(304, 192),
]
const AIR = Color("d8f4f9")
const FOAM = Color("c0faff")
const SAND = Color("d4b486")
const LIGHT = Color("fff0be")

enum Sprite { BLADE, FLAME, AIRFLOW, VORTEX, SICKLE, GEL, BASALT, SHAFT, FLASH }
static var frames: Dictionary = {}

static func texture(id: int) -> AtlasTexture:
	if not frames.has(id):
		var frame = AtlasTexture.new()
		frame.atlas = ATLAS
		frame.region = Rect2(Vector2(id % 3, floori(id / 3.0)) * 320.0 + Vector2(8, 8), FRAME_SIZES[id])
		frame.filter_clip = true
		frames[id] = frame
	return frames[id]

static func blade(canvas, effect: Dictionary, t: float):
	var path: PackedVector2Array = effect.arc
	if path.size() < 2: return
	if effect.reverse:
		path = path.duplicate()
		path.reverse()
	var fire: bool = effect.kind == "elemental_claw"
	var extra: bool = effect.finisher
	var rank: int = effect.rank
	var reach: float = effect.radius
	var fade = 1.0 - smoothstep(.33, 1.0, t)
	var front = lerpf(.77, 1.0, smoothstep(0.0, .36, t))
	var back = lerpf(0.0, .53, smoothstep(.29, 1.0, t))
	var blade_trace = section(path, back, front)
	var width = (42.0 + rank * 9.0 + 11.0 * int(extra)) * lerpf(.95, 1.13, t)
	var color = Color("ffe2b3") if effect.heated else Color.WHITE
	var art = texture(Sprite.FLAME if fire else Sprite.BLADE)
	ribbon(canvas, art, blade_trace, Vector2(width * .78, width), Color(color, fade), false, true)
	# The second edge follows inside the cutting path and leaves space between the blades.
	if rank >= 3 or fire:
		var origin: Vector2 = effect.pos
		var ember_trace = section(path, back * .93, front * .93)
		for i in ember_trace.size(): ember_trace[i] = origin.lerp(ember_trace[i], .79 if fire else .82)
		var warm = Color("ffb166") if fire else Color("ffe2b0")
		ribbon(canvas, art, ember_trace, Vector2(width * .30, width * .48), Color(warm, fade * .57), false, true)
	if blade_trace.size() < 2: return
	var edge: Vector2 = blade_trace[-1]
	var tangent = blade_trace[-2].direction_to(edge)
	sparks(canvas, edge, tangent, t, reach * .45, 4 if rank >= 3 else 2,
		Color("ffad5e") if fire else LIGHT, false)

static func sickle(canvas, shot: Dictionary, age: float, scale: float):
	var at: Vector2 = shot.pos
	var spin = age * (23.0 + shot.visual_rank * 2.4)
	var returning: bool = shot.get("returning", false)
	var extent = Vector2(76, 45) * scale
	if returning:
		canvas.sprite(texture(Sprite.SICKLE), shot.previous, extent, spin - .68, Color(FOAM, .25))
	canvas.sprite(texture(Sprite.SICKLE), at, extent, spin, Color.WHITE)

static func glob(canvas, shot: Dictionary, clock: float, scale: float):
	var age: float = clock - shot.born
	var since_bounce: float = clock - float(shot.get("rebound_at", -INF))
	var rebound = sin(since_bounce * 38.0 + 1.1) * (1.0 - smoothstep(0.0, .24, since_bounce)) if since_bounce < .24 else 0.0
	var stretch = 1.09 + sin(age * 14.0) * .06 - rebound * .37
	var angle = Vector2(shot.velocity).angle()
	var size = (53.0 + 2.2 * shot.visual_rank) * scale
	canvas.sprite(texture(Sprite.GEL), shot.pos, Vector2(stretch, 1.0 / stretch) * size, angle * .22)

static func wind_route(canvas, effect: Dictionary, t: float):
	var path: PackedVector2Array = effect.path
	var paired: bool = effect.shape == "crosswind"
	var width: float = effect.radius * (2.40 if paired else 2.62)
	var head = lerpf(.40, 1.0, smoothstep(0.0, .44, t))
	var tail = lerpf(0.0, .74, smoothstep(.29, 1.0, t))
	var fade = 1.0 - smoothstep(.24, 1.0, t)
	var moving = section(path, tail, head)
	ribbon(canvas, texture(Sprite.AIRFLOW), moving, Vector2(width * .58, width), Color(AIR, fade * .89), false, true)
	if effect.rank >= 3 or not paired:
		var second = section(path, tail * .63, lerpf(.26, .89, t))
		ribbon(canvas, texture(Sprite.AIRFLOW), second, Vector2(width * 1.13, width * 1.17), Color(AIR, fade * .31), false, true)
	if paired and moving.size() > 1:
		sparks(canvas, moving[-1], moving[-2].direction_to(moving[-1]), t, width * .74, 3, AIR, false)

static func gust(canvas, at: Vector2, radius: float, t: float, heading: float, rank: int):
	var fade = 1.0 - smoothstep(.12, 1.0, t)
	for side in [-1.0, 1.0]:
		var axis = Vector2.from_angle(heading + side * .60 + t * .84)
		var drift = axis.orthogonal() * radius * side * (.13 + t * .53)
		canvas.sprite(texture(Sprite.AIRFLOW), at + drift, Vector2(2.10, .62) * radius * (.65 + t * .53),
			axis.angle(), Color(AIR, fade * .57))
	sparks(canvas, at, Vector2.from_angle(heading), t, radius, 5 if rank == 4 else 3, SAND, true)

static func vortex(canvas, field: Dictionary, t: float, fade: float):
	var at: Vector2 = field.pos
	var radius: float = field.radius
	var axis: Vector2 = field.axis
	var rise = smoothstep(0.0, .18, t)
	var height = radius * (1.22 + .60 * rise)
	var lean = sin(t * 8.5) * .14 + axis.x * .13
	canvas.sprite(texture(Sprite.AIRFLOW), at - axis * radius * .24, Vector2(2.15, .51) * radius,
		axis.angle() + sin(t * 7.0) * .44, Color(AIR, fade * .43))
	canvas.sprite(texture(Sprite.VORTEX), at + Vector2.UP * height * .36, Vector2(radius * (1.13 + sin(t * 12.0) * .13), height),
		lean, Color(AIR, fade * (.58 + rise * .29)))
	var curl = sin(t * 9.6)
	canvas.sprite(texture(Sprite.AIRFLOW), at + Vector2(curl * radius * .24, -height * (.36 + curl * .11)),
		Vector2(1.28, .45) * radius, lean - .24 * curl, Color(AIR, fade * (.24 + .19 * curl)))
	for i in (5 if field.rank == 4 else 3):
		var lift = fposmod(t * .85 + i * .31, 1.0)
		var angle = t * (6.5 + i * .52) + i * 2.4
		var orbit = Vector2.from_angle(angle) * Vector2(1.0, .42) * radius * lerpf(.73, .32, lift)
		var point = at + orbit + Vector2.UP * height * lift * .69
		Art.stamp(canvas, "rock_chip", canvas.world(point), Vector2(12, 7) * canvas.zoom * (1.0 - lift * .56),
			angle, Color(SAND, fade * sin(PI * lift) * .69))

static func shield(canvas, field: Dictionary, age: float, fade: float, clock: float):
	var path: PackedVector2Array = field.path
	var span = path[0].distance_to(path[-1])
	if span < 2.0: return
	var rise = sin(smoothstep(0.0, .17, age) * PI * .5)
	var strength = float(field.blocks) / field.capacity
	var flash = 1.0 - smoothstep(0.0, .22, clock - float(field.blocked_at))
	var thickness = 44.0 + field.rank * 12.0
	ribbon(canvas, texture(Sprite.AIRFLOW), path, Vector2.ONE * thickness,
		Color(SAND, fade * (.27 + flash * .26)), false, true)
	for i in field.plates:
		var u: float = (float(i) + .50) / field.plates
		var point = sample(path, u)
		var tangent = sample(path, maxf(0.0, u - .10)).direction_to(sample(path, minf(1.0, u + .10)))
		var height = thickness * lerpf(.31, 1.08, rise) * lerpf(.83, 1.10, 1.0 - absf(u * 2.0 - 1.0))
		var swing = sin((clock - field.born) * 6.0 + i) * .042
		var tint = Color("966c56").lerp(Color.WHITE, .66 + strength * .34).lerp(LIGHT, flash * .52)
		canvas.sprite(texture(Sprite.BASALT), point + Vector2.UP * height * .30,
			Vector2(minf(span * 1.11 / field.plates, 162.0), height), tangent.x * .29 + swing,
			Color(tint, fade * (1.0 if field.blocks > 0 else .65)))

static func shield_hit(canvas, effect: Dictionary, t: float):
	var fade = 1.0 - smoothstep(.12, 1.0, t)
	var radius: float = effect.radius
	var at: Vector2 = effect.pos
	var axis = at.direction_to(effect.end)
	if effect.shape == "guard_raise":
		ribbon(canvas, texture(Sprite.AIRFLOW), effect.path, Vector2.ONE * radius * 1.7,
			Color(SAND, fade * .60), false, true)
		return
	if effect.shape == "guard_thump":
		canvas.sprite(texture(Sprite.AIRFLOW), at, Vector2(1.75, .48) * radius * lerpf(.57, 1.0, t),
			at.x * .019, Color(SAND, fade * .54))
		sparks(canvas, at, Vector2.UP, t, radius * .78, 3, SAND, true)
		return
	var stronger: bool = effect.shape in ["guard_wave", "guard_shatter"]
	var size = Vector2(1.75, .94) * radius * lerpf(.57, 1.19, t)
	canvas.sprite(texture(Sprite.FLASH), at + axis * (radius * .25 * t), size,
		axis.angle(), Color(LIGHT if stronger else SAND, fade * .77))
	sparks(canvas, at, axis, t, radius, 6 if stronger else 4, SAND, true)

static func sun(canvas, effect: Dictionary, t: float):
	var at: Vector2 = effect.pos
	var radius: float = effect.radius
	var height: float = 168.0 + effect.rank * 24.0 + radius * .34
	var charge: bool = effect.shape == "sun_aim"
	if charge:
		var marker = (.39 + t * .33) * radius
		canvas.sprite(texture(Sprite.FLASH), at, Vector2(2.10, .53) * marker, 0.0, Color(LIGHT, .20 + .34 * t))
		var fall = smoothstep(.53, 1.0, t)
		if fall <= 0.0: return
		var tip = at + Vector2.UP * (height * .57 * (1.0 - fall))
		var length = height * lerpf(.55, 1.0, fall)
		canvas.sprite(texture(Sprite.SHAFT), tip + Vector2.UP * length * .47,
			Vector2(radius * lerpf(.28, .50, fall), length), 0.0, Color(LIGHT, fall * .93))
		return
	var flare = 1.0 - smoothstep(.10, .56, t)
	var spread = 1.0 - smoothstep(.17, 1.0, t)
	canvas.sprite(texture(Sprite.SHAFT), at + Vector2.UP * height * .48,
		Vector2(radius * lerpf(.83, .38, t), height), 0.0, Color(Color.WHITE, flare))
	canvas.sprite(texture(Sprite.FLASH), at + Vector2.UP * radius * .13, Vector2(1.95, 1.06) * radius * lerpf(.73, 1.10, t),
		sin(at.x * .12) * .11, Color(LIGHT, spread))
	sparks(canvas, at, Vector2.UP, t, radius, 6 if effect.rank == 4 else 4, LIGHT, false)

static func sparks(canvas, at: Vector2, axis: Vector2, t: float, radius: float, count: int, tint: Color, stone: bool):
	var fade = 1.0 - smoothstep(.18, 1.0, t)
	var travel = ease(t, .44)
	var phase = at.x * .062 + at.y * .046
	for i in count:
		var a = (float(i) / maxf(1.0, count - 1.0) - .5) * 3.07 + sin(phase + i * 2.4) * .31
		var ray = axis.rotated(a)
		if ray.is_zero_approx(): ray = Vector2.from_angle(a * 1.7)
		var point = at + ray * radius * (.20 + travel * (.49 + float(i % 3) * .15))
		point += Vector2.UP * radius * .42 * sin(PI * t)
		var size = lerpf(1.0, .51, t) * (11.0 + 3.0 * (i % 3)) * canvas.zoom
		Art.stamp(canvas, "rock_chip" if stone else "glint", canvas.world(point),
			Vector2(1.0 if stone else 1.63, .71) * size, ray.angle() + (t * 2.9 if stone else 0.0), Color(tint, fade * .77))

static func sample(path: PackedVector2Array, progress: float) -> Vector2:
	var offset = clampf(progress, 0.0, 1.0) * (path.size() - 1)
	return path[floori(offset)].lerp(path[ceili(offset)], fposmod(offset, 1.0))

static func section(path: PackedVector2Array, start: float, end: float) -> PackedVector2Array:
	if path.size() < 2 or start >= end: return path
	var interval = float(path.size() - 1)
	var points = PackedVector2Array([sample(path, start)])
	for i in range(floori(start * interval) + 1, ceili(end * interval)):
		points.append(path[i])
	points.append(sample(path, end))
	return points

# Project genuine alpha-masked texture along the path; never fill the area inside a bend.
static func ribbon(canvas, texture_source: Texture2D, path: PackedVector2Array, width: Vector2, tint: Color,
		fade_tail: bool = true, soft_caps: bool = false):
	if path.size() < 2 or tint.a <= .008: return
	var distance = PackedFloat32Array([0.0])
	for i in range(1, path.size()): distance.append(distance[-1] + path[i - 1].distance_to(path[i]))
	if distance[-1] < 1.5: return
	var base = texture_source
	var region = Rect2(Vector2.ZERO, base.get_size())
	if base is AtlasTexture:
		region = base.region.grow(-1.0)
		base = base.atlas
	var texels = base.get_size()
	var points = PackedVector2Array()
	var uv = PackedVector2Array()
	var colors = PackedColorArray()
	var indices = PackedInt32Array()
	for i in path.size():
		var t: float = distance[i] / distance[-1]
		var tangent = path[maxi(0, i - 1)].direction_to(path[mini(i + 1, path.size() - 1)])
		if tangent.is_zero_approx(): tangent = path[i - 1].direction_to(path[i]) if i > 0 else Vector2.RIGHT
		var at: Vector2 = canvas.world(path[i])
		var normal = tangent.orthogonal() * (lerpf(width.x, width.y, t) * canvas.zoom * .5)
		var opacity = lerpf(1.0, .02, t * t) if fade_tail else 1.0
		if soft_caps and path.size() > 2: opacity *= smoothstep(0.0, .13, t) * (1.0 - smoothstep(.84, 1.0, t))
		var tone = Color(tint, tint.a * opacity)
		points.append(at - normal)
		points.append(at + normal)
		uv.append((region.position + Vector2(t, 0.0) * region.size) / texels)
		uv.append((region.position + Vector2(t, 1.0) * region.size) / texels)
		colors.append(tone)
		colors.append(tone)
		if i > 0:
			var first = (i - 1) * 2
			indices.append_array(PackedInt32Array([first, first + 1, first + 2, first + 1, first + 3, first + 2]))
	Art.submit(canvas, indices, points, colors, uv, base)
