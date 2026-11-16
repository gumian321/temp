extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const Brood = preload("res://scripts/brood_theme.gd")
const Lightning = preload("res://scripts/rogue/rogue_lightning_art.gd")
const Mutation = preload("res://scripts/mutation_weapon_art.gd")
const SoftOrgan = preload("res://scripts/soft_organ_art.gd")

const BLADE_TRAIL = Color("dc526e")
const BLADE_EDGE = Color("ffd4bb")
const HUNTER_TINT = Color("f1ce97")

var hunters = SoftOrgan.new()

func paint(canvas, run, visible: Rect2):
	var clock: float = run.orbit_clock
	for id in ["orb", "blade"]:
		var rank: int = run.lv(id)
		if rank <= 0: continue
		var origin: Vector2 = run.cast_origin(id)
		var points: Array = run.orbit_positions(id)
		for i in points.size():
			var at: Vector2 = points[i]
			if not visible.has_point(at): continue
			var phase = clock + float(i) * .37
			if id == "orb":
				_paint_ward(canvas, run, origin, at, phase, rank)
			else:
				_paint_blade(canvas, run, origin, at, phase, rank)
	_paint_hunters(canvas, run, visible)

static func _paint_ward(canvas, run, origin: Vector2, at: Vector2, phase: float, rank: int):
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

	Art.stamp(canvas, "haze", center, Vector2(43, 32) * size * pulse, forward.angle(), Color("46b2ff", .43))
	Lightning.current(canvas, after, center, phase, 3.8 * size, Color(Lightning.SKY, .88))
	Lightning.current(canvas, center, canvas.world(branch), phase + .23, 2.8 * size, Color("a4d9ff", .79))
	Art.stamp(canvas, "haze", center, Vector2.ONE * 15.0 * size * pulse, 0.0, Color(Lightning.CORE, .88))
	Art.stamp(canvas, "glint", center, Vector2(10, 14) * size * pulse,
		forward.angle() + phase * 3.4, Color(Lightning.CORE, .86))
	for i in 2:
		var travel = fposmod(phase * (2.35 + .41 * i) + i * .47, 1.0)
		var spark = center.lerp(after, .16 + travel * .74) + radial * ((i * 2 - 1) * travel * 8.0 * size)
		var glow = sin(travel * PI) * .88
		Art.stamp(canvas, "glint", spark, Vector2(4, 8) * size, forward.angle(), Color(Lightning.SKY, glow))

static func _paint_blade(canvas, run, origin: Vector2, at: Vector2, phase: float, rank: int):
	var zoom: float = canvas.zoom
	var size = (1.0 + (rank - 1) * .085) * zoom
	var arm = at - origin
	var bank = sin(phase * 10.0)
	var sweep = .44 + .10 * bank
	var center: Vector2 = canvas.world(at)
	var path = PackedVector2Array([center])
	var light = PackedColorArray([BLADE_EDGE])
	var shade = PackedColorArray([Color(BLADE_TRAIL, .78)])
	var previous = at
	# Sample behind the blade on its counterclockwise orbit and stop the wake at stone.
	for i in range(1, 6):
		var progress = float(i) / 5.0
		var goal = origin + arm.rotated(sweep * progress)
		var point: Vector2 = run.clip_to_cave(previous, goal)
		path.append(canvas.world(point))
		var fade = (1.0 - progress) * (1.0 - progress)
		var glimmer = .59 + .41 * sin(phase * 18.0 + progress * 7.0)
		light.append(Color(BLADE_EDGE, fade * glimmer))
		shade.append(Color(BLADE_TRAIL, fade * .78))
		if point.distance_squared_to(goal) > .25: break
		previous = point
	Art.stroke(canvas, "nerve", path, 18.0 * size, Color.WHITE, shade)
	Art.stroke(canvas, "nerve", path, 5.0 * size, Color.WHITE, light)

	var angle = arm.angle() + bank * .24
	Mutation.sprite(canvas, "boneblade", 2, center, Vector2(29.0 + bank * 4.0, 46.0) * size, angle)
	var bevel = center + Vector2.from_angle(angle) * 10.0 * size
	Art.stamp(canvas, "glint", bevel, Vector2(6, 15) * size, angle, Color(BLADE_EDGE, .47 + .34 * bank))

func _paint_hunters(canvas, run, visible: Rect2):
	hunters.begin_frame()
	var rank: int = run.lv("hunter")
	if rank <= 0: return
	var origin: Vector2 = run.cast_origin("hunter")
	var spots: Array = run.hunter_positions(run.hunter_count(rank))
	var texture = Brood.texture("enemy_grub")
	var size: Vector2 = Vector2(29, 36) * canvas.zoom
	for i in spots.size():
		var at: Vector2 = spots[i]
		if not visible.has_point(at): continue
		var heading = origin.direction_to(at).orthogonal()
		var clock: float = run.elapsed * 2.7 + float(i) * .62
		var sway = sin(clock * 5.8)
		var center: Vector2 = canvas.world(at) + heading * sway * 1.8 * canvas.zoom
		hunters.paint(canvas, "hunter:%d" % i, texture, center, size,
			heading.angle() + PI * .5 + sway * .13, "drone_unit", clock, 0.0, HUNTER_TINT)

static func paint_hunter_charge(canvas, at: Vector2, heading: Vector2, clock: float, size: float):
	var side = heading.orthogonal()
	var swing = side * sin(clock * 14.0) * size * 4.0
	var rear = at - heading * 19.0 * size
	var nose = at + heading * 12.0 * size
	Lightning.current(canvas, rear + side * 8.0 * size, nose + swing, clock, 2.6 * size, Color(Lightning.SKY, .74))
	Lightning.current(canvas, rear - side * 8.0 * size, nose - swing, clock + .34, 1.9 * size, Color(Lightning.RELAY, .68))
