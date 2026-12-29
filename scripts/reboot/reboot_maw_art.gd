extends RefCounted
## 同一张雕版图分离关节、弹壳、火芯和断甲。尾迹按真实飞行距离截短。
const CombatArt = preload("res://scripts/combat_art.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const SHEET = preload("res://assets/reboot/folio/ink_maw.png")
const PARTS := [
	Rect2(5,80,305,182), Rect2(317,112,307,112), Rect2(631,104,305,122), Rect2(949,73,295,192),
	Rect2(7,439,305,53), Rect2(322,418,302,97), Rect2(630,397,307,141), Rect2(945,408,306,113),
	Rect2(30,672,258,225), Rect2(317,667,303,237), Rect2(630,651,308,260), Rect2(957,662,290,233),
	Rect2(20,957,276,278), Rect2(335,1000,277,188), Rect2(698,966,158,252), Rect2(942,964,311,253),
	# 羽翅另以根部为轴开合，中央躯干保持方向。
	Rect2(942,1013,102,109), Rect2(1148,1013,105,109), Rect2(1044,964,104,253)
]
const GOLD := Color("#ffce61")
const ENAMEL := Color(1.35, 1.22, 0.40)
const BLADE := Color(1.27, 0.91, 0.31)
const AMBER := Color("#ffb625")
const TUSK_HINGE := Vector2(0.092, 0.325)
const HINGE := Vector2(0.135,0.46)
static var falloff := _make_falloff()

static func _make_falloff() -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.24, 0.55, 1.0])
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.64), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = ramp
	return tex

# 局部金光与刃口用同一个转轴，镜像、张合和缩放时不会漂到牙外。
static func _shine(c: CanvasItem, at: Vector2, span: float, pulse: float, tint: Color):
	var halo := Vector2.ONE * span
	var glint := halo * (0.40 + 0.46 * pulse)
	c.draw_texture_rect(falloff, Rect2(at - halo * 0.5, halo), false, tint * Color(AMBER, 0.34 + 0.24 * pulse))
	c.draw_texture_rect(CombatArt.texture("glint"), Rect2(at - glint * 0.5, glint), false, tint * Color(1.4, 1.28, 1.1, 0.52 + 0.48 * pulse))

static func tusk(c: CanvasItem, socket: Vector2, angle: float, size: Vector2, t: float, tint: Color, extended := false):
	var extent := size.abs()
	var pivot := HINGE if extended else TUSK_HINGE
	var rect := Rect2(-pivot * extent, extent)
	var side := signf(size.y)
	var pulse := pow(maxf(0.0, sin(t * 3.2 + side * 0.92)), 6.0)
	c.draw_set_transform(socket, angle, Vector2(1, side))
	if extended:
		c.draw_texture_rect_region(SHEET, rect, PARTS[0], tint * BLADE)
	else:
		c.draw_texture_rect(Folio.texture("tusk"), rect, false, tint * ENAMEL)
	var ridge := Vector2(0.81, 0.40) if extended else Vector2(0.89, 0.37)
	_shine(c, rect.position + ridge * extent, extent.x * 0.91, pulse, tint)
	c.draw_set_transform(Vector2.ZERO)

static func stamp(c: CanvasItem, id: int, at: Vector2, span: float, angle := 0.0, tint := Color.WHITE, pivot := Vector2(0.5,0.5), flip := false):
	var src: Rect2 = PARTS[id]
	var size := src.size * (span / src.size.x)
	c.draw_set_transform(at, angle, Vector2(1, -1 if flip else 1))
	c.draw_texture_rect_region(SHEET, Rect2(-pivot * size,size), src, tint)
	c.draw_set_transform(Vector2.ZERO)

static func prize(c: CanvasItem, at: Vector2, span: float, t: float, opacity := 1.0):
	var s := span / 311.0
	var flap := sin(t * 24.0) * 0.44
	var col := Color(Color.WHITE, opacity)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		stamp(c, 16+i, at + Vector2(46.0 * side,-3.0) * s, 103.0 * s, side * flap, col, Vector2(1 if i==0 else 0, 0.72))
	stamp(c, 18, at, 104.0 * s, 0, col)

static func projectile(c: CanvasItem, orb: Dictionary, t: float, glow := false):
	var dir: Vector2 = orb.vel.normalized()
	var rad := float(orb.radius)
	var phase := t * 23.0
	var at: Vector2 = orb.pos
	var angle := dir.angle()
	var pulse := 0.5 + 0.5 * sin(phase)
	var length := minf(at.distance_to(orb.origin), 265.0 + rad * 1.3)
	var tail := 4 + int(phase) % 4
	if length > 5.0:
		c.draw_set_transform(at, angle)
		if not glow:
			c.draw_texture_rect_region(SHEET, Rect2(-length, -rad * 0.92, length, rad * 1.84), PARTS[tail], Color(0.09, 0.07, 0.05, 0.46))
		c.draw_texture_rect_region(SHEET, Rect2(-length, -rad * 0.74, length, rad * 1.48), PARTS[tail], Color(AMBER, 0.42) if glow else Color(1.32, 1.16, 0.54, 0.94))
		c.draw_set_transform(Vector2.ZERO)
	var core := at + dir * rad * 0.17
	if not glow:
		var shadow := Vector2.ONE * rad * 2.4
		c.draw_texture_rect(falloff, Rect2(at - shadow * 0.5, shadow), false, Color(0.07, 0.05, 0.04, 0.65))
		stamp(c, 3, at - dir * rad * 0.38, 2.1 * rad, angle, BLADE)
		for i in 2:
			var flank := 1.0 if i==0 else -1.0
			var open := 0.06 + 0.115 * sin(phase)
			var behind := at - dir * rad * 0.94
			stamp(c, 2, behind + dir.orthogonal() * rad * flank * 0.51, rad * 1.91, angle - flank * open, BLADE, Vector2(0.08, 0.54), i == 0)
	stamp(c, 1, core, rad * (2.41 + 0.1 * sin(phase)), angle, Color(GOLD, 0.98) if glow else Color(1.3, 1.21, 0.84))
	if not glow:
		_shine(c, core + dir * rad * 0.85, rad * 1.95, pulse, Color.WHITE)

# 战场亮部与普通绘制共享同一弹道，元素底色上只在弹尖补一小点金光。
static func draw_active(c: CanvasItem, run, fx, t: float, glow := false):
	for p: Dictionary in run.actives.flight.shots:
		if p.kind == "lance":
			projectile(c, p, t, glow)
			continue
		if p.kind in ["needle", "wasp", "spore", "fireball"]:
			var span := minf(Vector2(p.pos).distance_to(p.origin), minf(86.0, 5.0 * float(p.radius)))
			if span > 3.0:
				var width := clampf(float(p.radius) * 0.94, 6.5, 15.0)
				var ribbon := Rect2(-span, -width * 0.5, span, width)
				c.draw_set_transform(p.pos, Vector2(p.vel).angle())
				c.draw_texture_rect_region(SHEET, ribbon, PARTS[4 + int(t * 22.0) % 4], Color(AMBER, 0.55) if glow else Color(1.34, 1.11, 0.52, 0.83))
				c.draw_set_transform(Vector2.ZERO)
		fx._shot(c, p, t, 0.0, glow)
		var point := Vector2(p.pos) + Vector2(p.vel).normalized() * float(p.radius) * 0.55
		var phase := 0.5 + 0.5 * sin(t * 18.0 + float(p.origin.y))
		_shine(c, point, maxf(19.0, 1.66 * float(p.radius)), phase, Color(GOLD, 0.6 if glow else 0.9))
	for storm: Dictionary in run.actives.storms:
		for orb: Vector2 in storm.orbs:
			Parts.fit(c, "tempest_halo" if storm.evo else "arc_orb", orb, 43.0, t, t * 3.0, Color(GOLD, 0.54) if glow else Color.WHITE)
			if not glow:
				_shine(c, orb + Vector2(4.0, -5.0), 22.0, 0.7, Color.WHITE)
