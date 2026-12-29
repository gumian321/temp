extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const Brood = preload("res://scripts/brood_theme.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Lightning = preload("res://scripts/rogue/rogue_lightning_art.gd")
const Mutation = preload("res://scripts/mutation_weapon_art.gd")
const SoftOrgan = preload("res://scripts/soft_organ_art.gd")
const WeaponFx = preload("res://scripts/rogue/rogue_weapon_fx.gd")

const BLADE_TRAIL = Color("dc526e")
const BLADE_EDGE = Color("ffd4bb")
const HUNTER_TINT = Color("f1ce97")
const BUTTERFLY_SIZE = 48.0
const WING_COLUMNS = [0.0, .39, .61, 1.0]
const WING_WAKE = Color("d2b1ff")

static var wing_uv = PackedVector2Array()
static var wing_triangles = PackedInt32Array()

var hunters = SoftOrgan.new()

func paint(canvas, run, visible: Rect2, fx: WeaponFx, draw_hunters := true):
	var clock: float = run.orbit_clock
	for part: Dictionary in run.weapon_owners.values():
		var id: String = part.id
		if id not in ["orb", "blade", "hunter"]: continue
		run.casting_part = part
		if id == "hunter":
			if draw_hunters: _paint_hunters(canvas, run, visible)
			continue
		var rank: int = run.pattern_rank(id)
		if rank <= 0: continue
		var origin: Vector2 = run.cast_origin(id)
		var points: Array = run.orbit_positions(id)
		if run.uses_modern_combat() and id == "orb":
			for wire in run.ward_wires(points):
				if not visible.intersects(Rect2(wire[0], Vector2.ZERO).expand(wire[1]).grow(12.0)): continue
				Lightning.current(canvas, canvas.world(wire[0]), canvas.world(wire[1]), clock, 2.65 * canvas.zoom,
					Color(WeaponFx.INK.wind, .35))
		var extension: float = run.blade_extension(rank) if run.uses_modern_combat() and id == "blade" else -1.0
		for i in points.size():
			var at: Vector2 = points[i]
			if not visible.has_point(at): continue
			var phase = clock + float(i) * .37
			if id == "orb":
				_paint_ward(canvas, run, origin, at, phase, rank, fx, i == 0 and run.carried_spore > 0.0)
			else:
				_paint_blade(canvas, run, origin, at, phase, rank, extension, fx)
	run.casting_part = {}

static func _paint_ward(canvas, run, origin: Vector2, at: Vector2, phase: float, rank: int, fx: WeaponFx, carrying: bool):
	var zoom: float = canvas.zoom
	var size = zoom * (1.0 + (rank - 1) * .10)
	var arm = at - origin
	var radial = arm.normalized()
	var forward = radial.orthogonal()
	var center: Vector2 = canvas.world(at)
	var pulse = .88 + .12 * sin(phase * 9.0)
	var tail: Vector2 = run.clip_to_cave(at, origin + arm.rotated(-(.36 + .08 * sin(phase * 7.0))))
	var branch_tip = at + (radial.rotated(sin(phase * 12.0) * .64) - forward * .22) * (19.0 + 8.0 * pulse)
	var branch: Vector2 = run.clip_to_cave(at, branch_tip)
	var after: Vector2 = canvas.world(tail)
	if fx != null:
		var middle = after.lerp(center, .47) + radial * 3.8 * zoom
		var wisp = PackedVector2Array([after, middle, center])
		var mint: Color = WeaponFx.INK.wind
		var colors = PackedColorArray([Color(mint, .08), Color(mint, .45), Color(mint, .69)])
		Art.stroke(canvas, "stream", wisp, 11.0 * zoom, Color.WHITE, colors)
		Lightning.current(canvas, center, canvas.world(branch), phase, 1.65 * zoom, Color(mint, pulse * .51))
		fx.paint_ward(center, forward, zoom, phase)
		if carrying: fx.paint_water_seed(center - radial * 8.5 * zoom, zoom, forward.angle(), false, .62)
		return
	var tint: Color = run.attack_tint("orb", Lightning.SKY)
	var halo: Color = run.attack_tint("orb", Color("46b2ff"))
	var branch_tint: Color = run.attack_tint("orb", Color("a4d9ff"))

	Art.stamp(canvas, "haze", center, Vector2(43, 32) * size * pulse, forward.angle(), Color(halo, .43))
	Lightning.current(canvas, after, center, phase, 3.8 * size, Color(tint, .88))
	Lightning.current(canvas, center, canvas.world(branch), phase + .23, 2.8 * size, Color(branch_tint, .79))
	Art.stamp(canvas, "haze", center, Vector2.ONE * 15.0 * size * pulse, 0.0, Color(Lightning.CORE, .88))
	Art.stamp(canvas, "glint", center, Vector2(10, 14) * size * pulse,
		forward.angle() + phase * 3.4, Color(Lightning.CORE, .86))
	for i in 2:
		var travel = fposmod(phase * (2.35 + .41 * i) + i * .47, 1.0)
		var spark = center.lerp(after, .16 + travel * .74) + radial * ((i * 2 - 1) * travel * 8.0 * size)
		var glow = sin(travel * PI) * .88
		Art.stamp(canvas, "glint", spark, Vector2(4, 8) * size, forward.angle(), Color(tint, glow))

static func _paint_blade(canvas, run, origin: Vector2, at: Vector2, phase: float, rank: int, extension: float, fx: WeaponFx):
	var zoom: float = canvas.zoom
	var size = (1.0 + (rank - 1) * (.035 if fx != null else .085)) * zoom
	var arm = at - origin
	var bank = sin(phase * 10.0)
	var sweep = .44 + .10 * bank
	var center: Vector2 = canvas.world(at)
	var tint: Color = WeaponFx.INK.earth if fx != null else BLADE_TRAIL
	var edge = Color("ffe3ae") if fx != null else BLADE_EDGE
	if extension >= 0.0:
		size *= lerpf(.76, 1.08, extension)
		var strike = smoothstep(.38, .96, extension)
		var reach = arm.length() * zoom
		if strike > 0.0 and reach > 16.0 * zoom:
			Art.stamp(canvas, "skill_wake_boneblade", center - arm * (.29 * zoom),
				Vector2(reach * .76, 37.0 * size), arm.angle(), Color(tint, strike * .80))
	var path = PackedVector2Array([center])
	var light = PackedColorArray([edge])
	var shade = PackedColorArray([Color(tint, .78)])
	var previous = at
	# Sample behind the blade on its counterclockwise orbit and stop the wake at stone.
	for i in range(1, 6):
		var progress = float(i) / 5.0
		var goal = origin + arm.rotated(sweep * progress)
		var point: Vector2 = run.clip_to_cave(previous, goal)
		path.append(canvas.world(point))
		var fade = (1.0 - progress) * (1.0 - progress)
		var glimmer = .59 + .41 * sin(phase * 18.0 + progress * 7.0)
		light.append(Color(edge, fade * glimmer))
		shade.append(Color(tint, fade * .78))
		if point.distance_squared_to(goal) > .25: break
		previous = point
	Art.stroke(canvas, "nerve", path, (13.0 if fx != null else 18.0) * size, Color.WHITE, shade)
	Art.stroke(canvas, "nerve", path, (3.2 if fx != null else 5.0) * size, Color.WHITE, light)

	var angle = arm.angle() + bank * .24
	Mutation.sprite(canvas, "boneblade", 2, center, Vector2(27.0 + bank * 3.0, 43.0) * size, angle, edge if fx != null else Color.WHITE)
	var bevel = center + Vector2.from_angle(angle) * 10.0 * size
	Art.stamp(canvas, "glint", bevel, Vector2(6, 15) * size, angle, Color(edge, .47 + .34 * bank))
	if fx != null and extension > .47:
		fx.paint_blade_chip(center, arm.normalized(), zoom, phase, extension)

func _paint_hunters(canvas, run, visible: Rect2):
	var rank: int = run.lv("hunter")
	if rank <= 0: return
	var spots: Array = run.hunter_positions(run.hunter_count(rank))
	if run.uses_modern_combat():
		var airborne: Dictionary = run.hunters_in_flight()
		var scale: float = 1.0 + (run.pattern_rank("hunter") - 1) * .04
		for i in spots.size():
			if airborne.has(i) or not visible.has_point(spots[i]): continue
			var sway = sin(run.elapsed * 3.2 + i * .8)
			_butterfly(canvas, spots[i], Vector2(run.facing).angle() + .27 * sway,
				run.elapsed, i, scale, sway * .18)
		return
	hunters.begin_frame()
	var origin: Vector2 = run.cast_origin("hunter")
	var texture = Brood.texture("enemy_grub")
	var size = Vector2(29, 36) * canvas.zoom
	for i in spots.size():
		var at: Vector2 = spots[i]
		if not visible.has_point(at): continue
		var heading = origin.direction_to(at).orthogonal()
		var clock: float = run.elapsed * 2.7 + float(i) * .62
		var sway = sin(clock * 5.8)
		var center: Vector2 = canvas.world(at) + heading * sway * 1.8 * canvas.zoom
		hunters.paint(canvas, "hunter:%d" % i, texture, center, size,
			heading.angle() + PI * .5 + sway * .13, "drone_unit", clock, 0.0, HUNTER_TINT)

static func paint_hunter_flight(canvas, shot: Dictionary, path: PackedVector2Array, clock: float, facing: Vector2):
	var heading = Vector2(shot.velocity).angle()
	var scale: float = shot.get("visual_scale", 1.0)
	var slot: float = shot.get("hunter_slot", float(shot.born) * 13.0)
	var age = maxf(0.0, clock - float(shot.born))
	var turn = sin(age * 22.0 + slot * PI) * .36
	var returning: Dictionary = shot.get("escort_return", {})
	if not returning.is_empty():
		heading = lerp_angle(heading, facing.angle(), smoothstep(.62, 1.0, returning.age / returning.duration))
	paint_hunter_wake(canvas, path, .80 if returning.is_empty() else .37)
	_butterfly(canvas, shot.pos, heading, clock, slot, scale, turn)

static func paint_hunter_wake(canvas, path: PackedVector2Array, fade: float):
	if path.size() < 2 or fade <= .01: return
	var points = PackedVector2Array()
	var colors = PackedColorArray()
	for i in path.size():
		var t = float(i) / (path.size() - 1)
		points.append(canvas.world(path[i]))
		colors.append(Color(WING_WAKE, (1.0 - t) * (1.0 - t) * fade * .72))
	Art.stroke(canvas, "nerve", points, canvas.zoom * 3.0, Color.WHITE, colors)

static func _butterfly(canvas, at: Vector2, heading: float, clock: float, slot: float, scale: float, bank: float):
	if wing_uv.is_empty():
		for row in 3:
			for u in WING_COLUMNS: wing_uv.append(Vector2(u, row * .5))
		for row in 2:
			for column in 3:
				var a = row * 4 + column
				wing_triangles.append_array(PackedInt32Array([a, a + 1, a + 4, a + 1, a + 5, a + 4]))
	# Fold each outer wing independently around the icon's stationary thorax.
	var beat = clock * 33.0 + slot * 1.13
	var left = .49 + .51 * (.5 + .5 * cos(beat - .18 + bank))
	var right = .49 + .51 * (.5 + .5 * cos(beat + .18 - bank))
	var extent: Vector2 = Vector2(1.15, .94) * BUTTERFLY_SIZE * canvas.zoom * scale
	var center: Vector2 = canvas.world(at)
	var rotation = heading + PI * .5
	var points = PackedVector2Array()
	var tones = PackedColorArray()
	for uv in wing_uv:
		var pose = uv - Vector2.ONE * .5
		var tone = Color.WHITE
		if uv.x < .01 or uv.x > .99:
			var positive = uv.x > .5
			var open = right if positive else left
			var hinge = .11 if positive else -.11
			pose.x = lerpf(hinge, pose.x, open)
			pose.y += sin(beat + (bank if positive else -bank)) * .095 * lerpf(1.15, .55, uv.y)
			tone = Color("a08bd1").lerp(Color.WHITE, open)
		points.append(center + (pose * extent).rotated(rotation))
		tones.append(tone)
	Art.submit(canvas, wing_triangles, points, tones, wing_uv, Gear.texture(null, "hunter"))

static func paint_hunter_charge(canvas, at: Vector2, heading: Vector2, clock: float, size: float):
	var side = heading.orthogonal()
	var swing = side * sin(clock * 14.0) * size * 4.0
	var rear = at - heading * 19.0 * size
	var nose = at + heading * 12.0 * size
	Lightning.current(canvas, rear + side * 8.0 * size, nose + swing, clock, 2.6 * size, Color(Lightning.SKY, .74))
	Lightning.current(canvas, rear - side * 8.0 * size, nose - swing, clock + .34, 1.9 * size, Color(Lightning.RELAY, .68))
