extends Node2D
## 出土原画放在真实地形背面，每次掘进由地形网格自然遮挡。岩面上另留一截会动的
## 矿脉，只有站在这面岩壁前才能看见。声呐只照见夹层轮廓，不会照亮背后的敌人。
const Finds = preload("res://scripts/reboot/reboot_discoveries.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Rig = preload("res://scripts/reboot/reboot_stratum_rig.gd")
const HollowArt = preload("res://scripts/reboot/reboot_hollow_art.gd")
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")
const STRATA = preload("res://assets/reboot/folio/ink_strata.png")
const PIECES = preload("res://assets/reboot/folio/ink_excavation.png")
const PLATES := [
	Rect2(20, 59, 575, 532), Rect2(637, 96, 607, 444), Rect2(4, 699, 605, 505), Rect2(635, 659, 604, 538),
]
const CUTS := [
	Rect2(5, 63, 310, 215), Rect2(389, 13, 170, 296), Rect2(752, 7, 65, 305), Rect2(966, 49, 271, 231),
	Rect2(7, 401, 303, 165), Rect2(379, 325, 180, 294), Rect2(627, 368, 294, 207), Rect2(951, 318, 291, 296),
	Rect2(3, 718, 313, 170), Rect2(398, 633, 156, 299), Rect2(632, 683, 302, 181), Rect2(977, 657, 236, 255),
	Rect2(2, 990, 315, 220), Rect2(368, 945, 192, 296), Rect2(640, 952, 288, 282), Rect2(957, 957, 275, 269),
]
enum { SEAM, LAMP, CHAIN, COPPER, SPINE, RIB, SKULL, WING, ROOT, TRUMPET, CAP, DEW, RIFT, ARM, CLAW, QUARTZ }
const SPANS := [257.0, 272.0, 265.0, 262.0]
const CENTER := Vector2(0.5, 0.5)
const BOTTOM := Vector2(0.5, 0.98)
const TOP := Vector2(0.5, 0.02)

class Signs extends Node2D:
	var paint: Callable
	func _draw():
		paint.call(self)

var signs := Signs.new()
var hollows := HollowArt.new()
var active: Array[Dictionary] = []
var traces: Array[Dictionary] = []
var run
var font: Font
var reporting := false
var report_at := Vector2.ZERO
var window_bounds := Rect2()
var offers: Array[Dictionary] = []
var captions: Array[Rect2] = []

func _init():
	name = "BuriedChambers"
	z_index = -7
	material = Folio.ink(Folio.Ink.DECOR)
	add_child(hollows)
	signs.paint = _draw_signs
	signs.name = "MineralTraces"
	signs.z_index = 10
	add_child(signs)

func sync(session, view: Rect2):
	hollows.sync(session, view)
	var redraw := not active.is_empty()
	var mark := not traces.is_empty()
	active.clear()
	traces.clear()
	run = session
	window_bounds = view
	offers.clear()
	captions.clear()
	if run == null:
		reporting = false
		queue_redraw()
		signs.queue_redraw()
		hide()
		return
	show()
	# 目标公告下方留两行。按视口定位，冲刺时也不跟随虫头扫过四柱引路标。
	var guarded: bool = run.hunt != null and (run.hunt.near_guard() or (run.hunt.engaged and not run.enemy_mgr.boss.is_empty()))
	report_at = Vector2(view.get_center().x, view.position.y + minf(134.0 if guarded else 92.0, view.size.y * 0.24))
	var land = run.discoveries
	var head: Vector2 = run.centipede.head
	var echo := smoothstep(0.0, 0.60, float(land.echo_until) - float(run.elapsed))
	var window := view.grow(220.0)
	for site in land.sites:
		var p: Vector2 = site.pos
		if not window.has_point(p):
			continue
		if site.opened or site.progress > 0.0:
			active.append(site)
		if site.opened:
			continue
		if site.parent >= 0 and not land.sites[site.parent].opened and site.progress == 0.0:
			continue
		var face: Vector2 = site.face
		var axis := face.direction_to(p)
		var distance := head.distance_to(face)
		var daylight := 1.0 - smoothstep(304.0, 445.0, distance)
		var gleam := echo * (1.0 - smoothstep(440, Finds.ECHO_RANGE, distance))
		if daylight <= 0.0 and gleam <= 0.0:
			continue
		var probe := face - axis * (45.0 if site.progress <= 0.0 else 12.0)
		if distance > 74.0 and not run.cave.wall_hit(head, probe, 0.0).is_empty():
			daylight = 0.0
		if daylight > 0.0 or gleam > 0.0:
			traces.append({"site": site, "visible": daylight, "echo": gleam, "axis": axis, "distance": distance})
	if redraw or not active.is_empty():
		queue_redraw()
	var report: bool = not land.last_find.is_empty() and run.elapsed - land.last_find.when < 2.40
	if mark or not traces.is_empty() or reporting or report or hollows.signs_changed():
		signs.queue_redraw()
	reporting = report

static func _stamp(c: CanvasItem, key: int, at: Vector2, span: float, tint: Color,
		angle := 0.0, pivot := CENTER, mirror := false):
	var rect: Rect2 = CUTS[key]
	var extent := rect.size * span / maxf(rect.size.x, rect.size.y)
	c.draw_set_transform(at, angle, Vector2(-1 if mirror else 1, 1))
	c.draw_texture_rect_region(PIECES, Rect2(-extent * pivot, extent), rect, tint)
	c.draw_set_transform(Vector2.ZERO)

static func _plate(c: CanvasItem, site: Dictionary, tint: Color):
	var rect: Rect2 = PLATES[site.kind]
	var size: Vector2 = rect.size * SPANS[site.kind] / rect.size.x
	c.draw_texture_rect_region(STRATA, Rect2(Vector2(site.pos) - size * 0.5, size), rect, tint)

func _draw():
	if run == null:
		return
	for site in active:
		var age: float = run.elapsed - site.when
		var t: float = run.elapsed + site.phase
		var near := 1.0 - smoothstep(38, 155, Vector2(site.pos).distance_to(run.centipede.head))
		var flash := 1.0 - smoothstep(0.32, 1.52, age)
		var value := 0.92 - near * 0.18 + flash * 0.14
		var hit_age := maxf(0.0, run.elapsed - float(site.get("hit", -10.0)))
		var p: Vector2 = site.pos
		var cavity_r: float = SPANS[site.kind] * 0.48
		draw_circle(p + Vector2(0, 4), cavity_r, Color(0.04, 0.038, 0.035, 0.56))
		Rig.draw(self, site, PLATES[site.kind], SPANS[site.kind], run.centipede.head, t, age,
			hit_age, Color(value, value * 0.99, value * 0.96, 0.95))
		match int(site.kind):
			Finds.CART: _cart(p, t, age)
			Finds.FOSSIL: _bones(p, t, age, site.opened)
			Finds.WELL: _well(p, t, age)
			Finds.IDOL: _abyss(p, t, age, site.opened)
		if age < 0.61:
			Cels.once(self, Cels.SHARDS, age / 0.61, p, Vector2.ONE * 255, site.phase, Color(Finds.COLORS[site.kind], 0.79))

static func _swing(t: float, age: float) -> float:
	return 0.12 * sin(3.6 * t) + 0.62 * sin(10 * age) * exp(-2.2 * age)

static func _lantern(p: Vector2, angle: float) -> Vector2:
	return p + Vector2(32, -66) + Vector2(0, 32).rotated(angle)

func _cart(p: Vector2, t: float, age: float):
	var a := _swing(t, age)
	var hook := _lantern(p, a)
	_stamp(self, CHAIN, p + Vector2(32, -66), 37, Color.WHITE, a, TOP)
	_stamp(self, LAMP, hook, 49, Color.WHITE, a * 0.79, TOP)
	Cels.loop(self, Cels.SPARKS, t, hook + Vector2(0, 22), Vector2.ONE * 32, 0, Color("#ffbd63", 0.74), 9)
	_stamp(self, COPPER, p + Vector2(47, 68), 48, Color.WHITE, 0.095 * sin(16 * age) * exp(-2.35 * age), BOTTOM)
	# 铜币从侧翻的矿车口依次蹦出，在地上翻两次面后淡出。
	for i in 12:
		var u := (age - i * 0.061) / 1.08
		if u < 0.0 or u > 1.0:
			continue
		var arc := absf(sin(u * PI * 2.9)) * (1.0 - u) * (44 + 7 * (i % 4))
		var shift := Vector2(16 + 53.0 * sin(i * 3.7), 25 + 20 * sin(i * 1.4))
		var at := p + Vector2(31, 44) + shift * (1.0 - pow(1.0 - u, 3.0)) - Vector2(0, arc)
		Cels.loop(self, Cels.COIN, t + i * 0.13, at, Vector2.ONE * (14 + i % 5), u * 4, Color(Color.WHITE, 1.0 - smoothstep(0.75, 1.0, u)), 17)

func _bones(p: Vector2, t: float, age: float, opened: bool):
	var rock := 0.21 * sin(age * 18.0) * exp(-age * 1.75)
	for i in 3:
		var a := 0.28 - (0.24 * i) + rock + 0.042 * sin(t * 2.4 - i)
		_stamp(self, RIB, p + Vector2(77 + i * 12, -27 + i * 20), 55.0 - i * 5.0, Color(0.87, 0.87, 0.87), a, Vector2(0.8, 0.09))
	var socket := p + Vector2(-44, -39)
	Cels.loop(self, Cels.MIASMA, t, socket + Vector2(0, -17), Vector2(48, 47), 0, Color("#deedff", 0.74), 9.0)
	if not opened:
		return
	# 骨翼从眼窝里爬出，折翼、滑翔、回落。影子始终留在岩床上。
	var u := fposmod(age, 6.5)
	var flight := smoothstep(0.18, 1.18, u) * (1.0 - smoothstep(5.4, 6.32, u))
	if flight <= 0:
		return
	var at := socket + Vector2(65 - 75 * cos(1.04 * u), -33 * sin(1.04 * u) - 13) * flight
	var size := 46.0 * flight
	var beat := sin(14 * t)
	var heading := 0.29 * sin(u * 1.04)
	var col := Color("#ffefcf", 0.8 * flight)
	for wing in [-1, 1]:
		var flap := 0.68 * beat * (1.0 if u < 1.85 else 0.46)
		_stamp(self, WING, at, size * (0.89 + 0.12 * beat), col, heading + (0.36 + flap) * wing, Vector2(0.13, 0.82), wing < 0)
	_stamp(self, SKULL, at + Vector2(0, 3), size * 0.69, col, heading - PI * 0.13)

static func _fountain(c: CanvasItem, p: Vector2, t: float, age: float, tint: Color):
	var h := 58.0 + 27.0 * (1.0 - smoothstep(0.4, 2.0, age))
	Cels.loop(c, Cels.SPRING, t, p + Vector2(5, 15 - h * 0.5), Vector2(h * 0.92, h), 0, tint, 13)

func _well(p: Vector2, t: float, age: float):
	Cels.loop(self, Cels.WET, t, p + Vector2(6, 8), Vector2(95, 43), -0.18, Color("#8bffc0", 0.79), 12)
	_fountain(self, p, t, age, Color("#c6ffdf"))
	for i in 3:
		var a := sin(t * 2.5 + i) * 0.11 + sin(age * 16) * exp(-1.9 * age) * 0.20
		var base := p + Vector2(-61 + i * 9, 52 + i * 7)
		var length := 46 + 21 * sin(i * 2.1)
		_stamp(self, TRUMPET, base, length, Color.WHITE, a, BOTTOM, i % 2 == 1)
		if i == 1:
			_stamp(self, CAP, base + Vector2(0, -length * 0.81).rotated(a), 37, Color(0.95, 1.0, 0.92), a * 1.7, BOTTOM)
	_stamp(self, DEW, p + Vector2(53, 19), 37, Color.WHITE, 0.06 * sin(t * 3.1), BOTTOM)
	Cels.loop(self, Cels.MIASMA, t, p + Vector2(7, -32), Vector2(134, 88), 0.0, Color("#8befae", 0.42), 7)

static func _eye(c: CanvasItem, p: Vector2, t: float, age: float, head: Vector2, awake: bool, tint: Color):
	var blink := absf(fposmod(t + 2.3, 4.6) - 2.3)
	var frame := mini(5, floori(blink * 33.0))
	if not awake or age < 0.49:
		frame = clampi(floori(age * 12.0), 0, 5) if awake else 0
	elif frame == 5 and absf(head.x - p.x) > 40.0:
		frame = 6 if head.x < p.x else 7
	Cels.frame(c, Cels.ABYSS_EYE, frame, p + Vector2(4, 15), Vector2(62, 38), 0, tint)

func _abyss(p: Vector2, t: float, age: float, awake: bool):
	for side in [-1, 1]:
		var lift := 0.45 + 0.55 * smoothstep(0.0, 0.54, age)
		var roll := 0.24 * sin(t * 2.8 + side)
		var tentacle := Vector2(side * 49, 49)
		_stamp(self, ARM, p + tentacle, (85 + sin(t * 2.6) * 5) * lift, Color.WHITE, side * (0.44 + roll), BOTTOM, side < 0)
		_stamp(self, CLAW, p + Vector2(side * 35, 49), 58 * lift, Color.WHITE, -side * (roll + 0.18), BOTTOM, side < 0)
	_eye(self, p, t, age, run.centipede.head, awake, Color.WHITE)
	_stamp(self, QUARTZ, p + Vector2(-78, 63), 42, Color(0.89, 0.89, 0.89), sin(age * 20) * exp(-2 * age) * 0.26, BOTTOM)
	Cels.loop(self, Cels.MIASMA, t, p + Vector2(0, 30), Vector2(149, 85), 0.0, Color("#bd90f5", 0.58), 8)

# 发光通道只取活动灯、眼、涌泉与眼窝中逸出的骨雾。
static func radiance(c: CanvasItem, session, view: Rect2):
	if not "discoveries" in session:
		return
	HollowArt.radiance(c, session, view)
	if session.discoveries.found == 0:
		return
	var window := view.grow(133.0)
	for site in session.discoveries.sites:
		if not site.opened or not window.has_point(site.pos):
			continue
		var p: Vector2 = site.pos
		var t: float = session.elapsed + site.phase
		var age: float = session.elapsed - site.when
		match int(site.kind):
			Finds.CART:
				var a := _swing(t, age)
				_stamp(c, LAMP, _lantern(p, a), 49, Color("#ffa02f", 0.34), a * 0.79, TOP)
			Finds.WELL:
				_fountain(c, p, t, age, Color("#6df7b7", 0.24))
			Finds.FOSSIL:
				Cels.loop(c, Cels.MIASMA, t, p + Vector2(-44, -56), Vector2(48, 47), 0, Color("#ffe5bc", 0.51), 9.0)
			Finds.IDOL:
				_eye(c, p, t, age, session.centipede.head, true, Color("#d95bff", 0.22))

func _text(p: Vector2, label: String, col: Color, px: int, width := 344.0):
	if font == null:
		return
	var at := Vector2(roundf(p.x), roundf(p.y)) - Vector2(width * 0.5, 0.0)
	signs.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, width, px, 5, Color(0.025, 0.02, 0.025, col.a))
	signs.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, width, px, col)

# 墙上只画实物线索。文字留给已经打开的房间里能拿的东西。
func offer(at: Vector2, label: String, tint: Color, rank: float, below := false):
	if run.elapsed - run.actives.last_cast < 0.24 or tint.a < 0.38:
		return
	var rect := window_bounds.grow_individual(-68,-78,-68,-110)
	if rect.has_point(at):
		offers.append({"at":at, "label":label, "color":tint, "rank":rank, "below":below})

func _captions():
	if font == null or offers.is_empty():
		return
	var scanning: bool = run.elapsed < run.discoveries.echo_until
	var reporting_now := reporting or hollows.reporting
	offers.sort_custom(func(a,b): return a.rank < b.rank)
	for note in offers:
		if reporting_now and note.rank >= 0.0:
			continue
		var pos: Vector2 = note.at
		var w := font.get_string_size(note.label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 20.0
		var lift := 56.0 + 22.0 * (1.0 - smoothstep(0.0,95.0,pos.distance_to(run.centipede.head)))
		for side in [1.0,-1.0] if note.below else [-1.0,1.0]:
			var where := pos + Vector2(0,lift * side)
			var band := Rect2(where - Vector2(w * 0.5,14),Vector2(w,28))
			if not _fits(band):
				continue
			signs.draw_rect(band, Color(0.04, 0.036, 0.034, 0.62 * note.color.a))
			signs.draw_line(Vector2(band.position.x + 6.0, band.end.y - 1.0), Vector2(band.end.x - 6.0, band.end.y - 1.0), Color(note.color, 0.46 * note.color.a), 1.4, true)
			_text(where + Vector2(0,6),note.label,note.color,16,w)
			captions.append(band)
			break
		if captions.size() >= (2 if scanning and not reporting_now else 1):
			break

func _fits(band: Rect2) -> bool:
	var clear_area := window_bounds.grow_individual(-22,-94,-22,-122)
	if not clear_area.encloses(band):
		return false
	var head: Vector2 = run.centipede.head
	if band.grow_individual(64,42,64,98).has_point(head):
		return false
	if (reporting or hollows.reporting) and band.grow_individual(225,56,225,36).has_point(report_at):
		return false
	if run.sonar_until > run.elapsed and band.intersects(Rect2(window_bounds.end - Vector2(246,262),Vector2(246,262))):
		return false
	for previous in captions:
		if previous.grow(14).intersects(band):
			return false
	return true

func _draw_signs(c: CanvasItem):
	if run == null:
		return
	var land = run.discoveries
	var t := float(run.elapsed)
	offers.clear()
	captions.clear()
	for hint in traces:
		var site: Dictionary = hint.site
		var p: Vector2 = site.pos
		var kind := int(site.kind)
		var axis: Vector2 = hint.axis
		var contact: Vector2 = site.face
		var ink: Color = Finds.COLORS[kind]
		var local: float = t + site.phase
		var progress := float(site.progress)
		var warm := smoothstep(0.0, 0.60, t - float(land.sites[site.parent].when)) if site.parent >= 0 else 1.0
		var seen: float = maxf(hint.visible * warm, hint.echo)
		var signal_strength := (1.0 - smoothstep(102, 352, float(hint.distance))) * 0.14 + 0.23 * float(hint.echo)
		var shine := minf(0.46, signal_strength + progress * 0.26) * seen
		# 声呐勾出暗影，真实出土后才展示全色与内部运动。
		if shine > 0.008:
			_plate(c, site, Color(0.88, 0.85, 0.81, shine))
		var strength := 0.86 + sin(local * 3.5) * 0.08
		var age := maxf(0.0, t - float(site.hit))
		var tap := sin(age * 41) * exp(-age * 6.0)
		var angle := axis.angle()
		var seam_span := clampf(site.gap * 0.62, 54.0, 109.0)
		var center := contact + axis * (seam_span * 0.37 + 11 + tap * 5)
		var face_angle := angle if axis.x >= 0 else angle + PI
		_stamp(c, kind * 4, center, seam_span, Color(Color.WHITE, seen * strength), face_angle + tap * 0.085)
		var glint := center + axis * (seam_span * (-0.35 + 0.71 * fposmod(local * 0.91, 1.0)))
		Cels.loop(c, Cels.SPARKS, local, glint, Vector2.ONE * 40, angle, Color(ink, 0.82 * seen), 10.0)
		if kind == Finds.IDOL:
			Cels.frame(c, Cels.ABYSS_EYE, clampi(int(4.5 * sin(local * 2.0)), 0, 4), center, Vector2(29, 15), face_angle, Color(Color.WHITE, seen))
		# 露头随切面往里退，脉芯固定在真正的目标位置，每次受力都会露出更多轮廓。
		var near := 1.0 - smoothstep(125.0, 280.0, float(hint.distance))
		var reveal := maxf(progress, maxf(0.63 * near, 0.70 * float(hint.echo)))
		if not site.ready and reveal > 0.01:
			var end := p - axis * 14.0
			var length := center.distance_to(end)
			Cels.loop(c, Cels.THREAD, local, (center + end) * 0.5, Vector2(length, 15), angle, Color(ink, seen * reveal * 0.74), 13)
		if reveal > 0.01:
			var prize: int = [LAMP, SKULL, DEW, QUARTZ][kind]
			var offset := Vector2(0, -3.0 * sin(t * 5)) if site.ready else axis * tap * 3.0
			var tint := Color.WHITE.lerp(ink, 0.56 * (1.0 - progress))
			if kind == Finds.WELL:
				tint = Color(0.80, 1.32, 1.02)
			_stamp(c, prize, p + offset, 28.0 + 28.0 * reveal, Color(tint, seen * reveal), tap * 0.08)
		if age < 0.30:
			Cels.once(c, Cels.SHARDS, age / 0.30, contact, Vector2.ONE * 66, angle, Color(ink, seen))
	hollows.draw_hints(c, self)
	_captions()
	if hollows.report(self) or land.last_find.is_empty():
		return
	var latest: Dictionary = land.last_find
	var age: float = t - latest.when
	if age < 0.0 or age >= 2.40:
		return
	var alpha := smoothstep(0.04, 0.20, age) * (1.0 - smoothstep(2.14, 2.40, age))
	var label_at := report_at + Vector2(0, 7.0 * exp(-9 * age))
	_text(label_at, "本局  " + Finds.preview(latest.kind), Color(Finds.COLORS[latest.kind], alpha), 22)
	_text(label_at + Vector2(0, 24), str(latest.reward), Color("#fff1d4", alpha), 16)
	MawArt.prize(c,label_at + Vector2(-128,-7),41.0,t,alpha)
