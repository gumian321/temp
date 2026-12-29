extends Node2D
## 完整洞室位于岩层下。独立铰点、宝箱和破卵复用局内时钟，停顿、回屏均不重播。
const Hollows = preload("res://scripts/reboot/reboot_hollows.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const CombatArt = preload("res://scripts/combat_art.gd")
const ROOMS = preload("res://assets/reboot/folio/ink_hollows.png")
const DETAILS = preload("res://assets/reboot/folio/ink_hollow_parts.png")
const SEQUENCE = preload("res://assets/reboot/folio/cels_breach.png")
const PLATES := [
	Rect2(10,52,607,529), Rect2(636,169,611,370),
	Rect2(8,662,611,553), Rect2(626,704,616,449),
]
enum { GAP, SILK, FLAKE, ROPE, SCARAB, WING, CUP, LANTERN, FANG, TENDRIL, SHELL, VEIL, NEST, NECTAR, RESIN, COINS }
const PARTS := [
	Rect2(9,66,299,202), Rect2(326,99,294,136), Rect2(677,88,221,158), Rect2(1058,10,88,298),
	Rect2(64,326,191,270), Rect2(330,326,265,282), Rect2(695,326,182,272), Rect2(1029,320,141,297),
	Rect2(27,652,263,266), Rect2(327,700,292,196), Rect2(648,654,267,264), Rect2(968,636,260,302),
	Rect2(9,974,295,263), Rect2(382,961,178,271), Rect2(741,948,75,288), Rect2(943,1013,298,195),
]
const CELS := [
	Rect2(46,66,239,207), Rect2(357,66,237,207), Rect2(666,56,233,217), Rect2(973,37,232,236),
	Rect2(52,325,232,259), Rect2(355,319,235,284), Rect2(661,317,239,267), Rect2(968,316,244,268),
	Rect2(56,646,217,256), Rect2(368,646,217,256), Rect2(677,646,217,256), Rect2(988,641,218,262),
	Rect2(45,949,241,266), Rect2(352,942,237,273), Rect2(659,945,244,272), Rect2(967,947,251,270),
]
const CENTER := Vector2(0.5, 0.5)
const TOP := Vector2(0.5, 0.01)
const FOOT := Vector2(0.5, 0.96)

class Front extends Node2D:
	var paint: Callable
	func _draw():
		paint.call()

var front := Front.new()
var visible_rooms: Array[Dictionary] = []
var hints: Array[Dictionary] = []
var reporting := false
var looting := false
var last_frame := false
var run

func _init():
	name = "SecretHollows"
	material = Folio.ink(Folio.Ink.DECOR)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	front.name = "HatchingAndTreasure"
	front.z_index = 7
	front.material = Folio.ink(Folio.Ink.RELIC)
	front.paint = _foreground
	add_child(front)

func sync(session, view: Rect2):
	run = session
	var redraw := not visible_rooms.is_empty()
	last_frame = reporting or not hints.is_empty() or not visible_rooms.is_empty()
	visible_rooms.clear()
	hints.clear()
	reporting = false
	looting = false
	if run != null:
		var book = run.discoveries.hollows
		var clock: float = run.elapsed
		var head: Vector2 = run.centipede.head
		var pulse := smoothstep(0.0, 0.42, float(run.discoveries.echo_until) - clock)
		var area := view.grow(274)
		for room in book.rooms:
			if room.retired:
				continue
			if room.opened:
				if area.has_point(room.pos):
					visible_rooms.append(room)
					if not room.hive and not room.finished and head.distance_squared_to(room.pos) < 430.0 ** 2:
						looting = true
				continue
			var face: Vector2 = room.face
			if not view.grow(68).has_point(face):
				continue
			var dist := head.distance_to(face)
			var scan := pulse * (1.0 - smoothstep(580, 820, dist))
			var close := 1.0 - smoothstep(246, 410, dist)
			if scan + close <= 0:
				continue
			var axis := face.direction_to(room.pos)
			if axis.is_zero_approx():
				axis = Vector2(room.mouth).direction_to(room.pos)
			if close > 0.0 and dist > 75.0 and not run.cave.wall_hit(head, face - axis * 36.0, 0.0).is_empty():
				close = 0.0
			if scan + close > 0:
				hints.append({"room":room, "axis":axis, "distance":dist, "scan":scan, "near":close})
		reporting = not book.last.is_empty() and clock - book.last.when < Hollows.REPORT_LIFE
	if redraw or not visible_rooms.is_empty():
		queue_redraw()
		front.queue_redraw()

func signs_changed() -> bool:
	return reporting or last_frame or not hints.is_empty() or not visible_rooms.is_empty()

func covers_guide(point: Vector2) -> bool:
	# 只让遮住宝箱或出巢口的方向标暂时让开。小地图和守兽战提示始终保留。
	for room in visible_rooms:
		if not room.finished and point.distance_squared_to(room.pos) < (225.0 * room.scale + 26.0) ** 2:
			return true
	return false

func light_sources(lights: Array):
	# 入口与洞底都有余光，各自沿现有的岩壁投影。侧身躲避时仍能看清出巢方向。
	for room in visible_rooms:
		var distance := Vector2(room.pos).distance_to(run.centipede.head)
		var strength := 1.0 - smoothstep(355.0, 565.0, distance)
		if room.finished:
			strength *= 1.0 - smoothstep(0.6, 1.6, run.elapsed - room.paid_at)
		if strength < 0.28:
			continue
		lights.append({"position":room.pos, "hp":1.0, "mine_light_bonus":269.0 * room.scale * strength - 155.0})
		lights.append({"position":room.entrance, "hp":1.0, "mine_light_bonus":146.0 * strength - 155.0})

static func _cut(c: CanvasItem, paper: Texture2D, src: Rect2, at: Vector2, span: float,
		color: Color, angle: float, pivot: Vector2, mirror: bool):
	var size := src.size * (span / maxf(src.size.x, src.size.y))
	c.draw_set_transform(at, angle, Vector2(-1.0 if mirror else 1.0, 1.0))
	c.draw_texture_rect_region(paper, Rect2(-size * pivot, size), src, color)
	c.draw_set_transform(Vector2.ZERO)

static func _part(c: CanvasItem, id: int, at: Vector2, span: float, tint := Color.WHITE,
		angle := 0.0, pivot := CENTER, mirror := false):
	_cut(c, DETAILS, PARTS[id], at, span, tint, angle, pivot, mirror)

# 逐个量取锁扣与卵底的位置，开盖飞出的硬币不应将宝箱向上顶起。
static func _cel(c: CanvasItem, index: int, at: Vector2, width: float, tint: Color, angle: float):
	var src: Rect2 = CELS[index]
	var unit := width / (240.0 if index < 8 else 260.0)
	var foot := Vector2(src.size.x * 0.5, src.size.y - (21.0 if index == 5 else 0.0))
	c.draw_set_transform(at, angle, Vector2.ONE)
	c.draw_texture_rect_region(SEQUENCE, Rect2(-foot * unit, src.size * unit), src, tint)
	c.draw_set_transform(Vector2.ZERO)

static func _pit_shadow(c: CanvasItem, at: Vector2, size: Vector2, opacity: float):
	var art := CombatArt.texture("shadow")
	var crop: Rect2 = art.region
	crop.size.y = 115.0
	c.draw_texture_rect_region(art.atlas, Rect2(at - size * 0.5, size), crop, Color(0.0, 0.0, 0.0, opacity))

func _draw():
	if run == null:
		return
	for room in visible_rooms:
		var t: float = run.elapsed + room.phase
		var age: float = run.elapsed - room.when
		var p: Vector2 = room.pos
		var s: float = room.scale
		var settle := exp(-5.0 * age)
		var front_ledge := 1 if not room.hive else 3
		var fade := smoothstep(0, 0.54, run.elapsed - room.paid_at) if room.finished else 0.0
		var reveal := smoothstep(-0.01, 0.23, age)
		var v := (0.96 - fade * 0.19) * reveal
		var pigment := Color(v, v, v, 0.94)
		var flip := int(room.seed) % 2 == 1
		# Sunken cavity pit shadow & rim occlusion (masked naturally by MineTerrainLayer at z=-6).
		_pit_shadow(self, p + Vector2(0.0, 10.0) * s, Vector2(468.0, 382.0) * s, 0.76 * reveal)
		_pit_shadow(self, p + Vector2(0.0, 16.0) * s, Vector2(336.0, 268.0) * s, 0.48 * reveal)
		if room.hive:
			CombatArt.stamp(self, "haze", p + Vector2(0.0, 18.0) * s, Vector2(310.0, 236.0) * s, 0.0,
				Color(0.84, 0.30, 0.16, 0.22 * reveal * (1.0 - fade * 0.55)))
		else:
			CombatArt.stamp(self, "haze", p + Vector2(0.0, 6.0) * s, Vector2(328.0, 248.0) * s, 0.0,
				Color(1.0, 0.72, 0.26, 0.26 * reveal * (1.0 - fade * 0.60)))
		_cut(self, ROOMS, PLATES[front_ledge - 1], p + Vector2(-13, -58 + 9.0 * settle) * s,
			307.0 * s, pigment, 0, CENTER, false)
		_cut(self, ROOMS, PLATES[front_ledge], p + Vector2(9, 83 - 7.0 * settle) * s,
			346.0 * s, Color(pigment, 0.82), 0, CENTER, flip)
		if room.hive:
			_jaws(p, s, t, age, pigment)
		else:
			_shrine(p, s, t, age, room, pigment, fade)
		if age < 0.82:
			var gate: Vector2 = room.entrance
			Cels.once(self, Cels.SHARDS, age / 0.66, gate, Vector2(195,160), gate.angle_to_point(p), Color("#fff1d5",0.87))
			Cels.once(self, Cels.VAPOR, age / 0.82, p, Vector2(295,203) * s, 0, Color("#e3d0ba",0.55))

func _shrine(p: Vector2, s: float, t: float, age: float, room: Dictionary, tint: Color, fade := 0.0):
	for i in 2:
		var direction := 1 if i else -1
		var rope := p + Vector2(-10 + 96 * direction, -141) * s
		var a := 0.12 * sin(2.1 * t + i) + 0.48 * sin(age * 11.0 + i) * exp(-age * 2.4)
		var lantern_pos := rope + Vector2(0, 25 * s).rotated(a)
		CombatArt.stamp(self, "haze", lantern_pos + Vector2(0, 26 * s), Vector2.ONE * 138.0 * s, 0.0,
			Color(1.0, 0.70, 0.24, 0.28 * (1.0 - fade * 0.55)))
		_part(self, ROPE, rope, 28 * s, tint, a, TOP)
		_part(self, LANTERN, lantern_pos, 60 * s, Color("#ffe0a3"), a * 0.81, TOP)
	var hinge := p + Vector2(-13, -104 + sin(t * 2.8) * 2.0) * s
	var lift := 0.10 * cos(t * 3.5) + 0.85 * exp(-2.4 * age)
	var jolt := sin(age * 19.0) * exp(-4.5 * age)
	for box in room.pieces:
		if not box.opened:
			continue
		var dt: float = run.elapsed - box.when
		lift += 0.95 * sin(12.0 * dt) * exp(-3 * dt)
		jolt += sin(dt * 23.0) * exp(-6.0 * dt)
	for side in [-1, 1]:
		_part(self, WING, hinge + Vector2(side * 5, 0) * s, 44 * s, tint, side * (0.12 - lift), Vector2(0.18,0.78), side < 0)
	_part(self, SCARAB, hinge, 41 * s, Color.WHITE)
	_pit_shadow(self, p + Vector2(-64, 121) * s, Vector2(82, 32) * s, 0.46)
	_part(self, COINS, p + Vector2(-66 + jolt * 3,108 - absf(jolt) * 5) * s, 65 * s, tint, jolt * 0.09)
	_pit_shadow(self, p + Vector2(110, 117) * s, Vector2(54, 22) * s, 0.44)
	_part(self, CUP, p + Vector2(110, 112) * s, 54 * s, tint, -0.20 + 0.4 * sin(16 * age) * exp(-age * 2.1) + jolt * 0.16, FOOT)

func _jaws(p: Vector2, s: float, t: float, age: float, tint: Color):
	var pulse := 0.078 * sin(t * 3.0) + 0.27 * exp(-2.2 * age) * sin(age * 10.4)
	var jaw := p + Vector2(-16, -69) * s
	var near := 1.0 - smoothstep(51, 246, jaw.distance_to(run.centipede.head))
	for side in [-1, 1]:
		_part(self, FANG, jaw + Vector2(side * 79, -53) * s, 77.0 * s, tint,
			side * (-0.4 + pulse + near * 0.22), Vector2(0.83,0.105), side < 0)
		_part(self, TENDRIL, jaw + Vector2(side * 122, 108) * s, 74.0 * s, tint,
			side * (1.3 + pulse * 2.4 + 0.12 * sin(t * 2.7 + side)), Vector2(0.89,0.23), side < 0)
	_part(self, VEIL, p + Vector2(54, -139) * s, 78 * s, Color(tint,0.69), pulse * 0.52, TOP)
	_part(self, RESIN, p + Vector2(-72, -119) * s, 37.0 * s, tint, pulse, TOP)

func _foreground():
	if run == null:
		return
	for room in visible_rooms:
		var age: float = run.elapsed - room.when
		var size: float = lerpf(0.80, 1.0, (float(room.scale) - 0.72) / 0.28)
		for i in room.pieces.size():
			var obj: Dictionary = room.pieces[i]
			var p: Vector2 = obj.pos
			var t: float = run.elapsed + obj.phase
			var dt: float = run.elapsed - obj.when
			var lit := 0.52 + 0.48 * smoothstep(0.02, 0.24, age)
			if room.hive:
				var slot := clampi(floori(4 + dt * 12.0), 0, 7)
				var roll := sin(t * 12.0) * 0.06 * (1.0 - smoothstep(0, 0.4, dt))
				var value := lit * (1.0 - 0.55 * smoothstep(0.18, 0.53, dt))
				_pit_shadow(front, p + Vector2(0.0, 22.0 * size), Vector2(68.0, 28.0) * size, 0.52 * lit)
				_cel(front, 8 + slot, p + Vector2(0, 24 * size), 59 * size, Color(value, value, value, 1.0), roll)
				if dt > -0.10 and dt <= 0.37:
					Cels.once(front, Cels.SEEP, (dt + 0.10) / 0.47, p, Vector2.ONE * 84 * size, obj.phase, Color("#fe6b40", 0.78))
				if dt > 0 and dt < 0.4:
					_part(front, SHELL, p + Vector2(0, -20.0 * dt), (38.0 + 135.0 * dt) * size, Color(Color.WHITE,1.0 - dt/0.4), obj.phase + dt)
			else:
				var slot := clampi(floori(dt * 12.0), 0, 7) if obj.opened else int(sin(t * 3.0) > 0.89)
				var value := lit * (0.60 if slot == 7 else 1.19)
				var lid := p + Vector2(0, 24) * size
				var box_w := (81.0 if i == 2 else 68.0) * size
				_pit_shadow(front, p + Vector2(0.0, 21.0 * size), Vector2(box_w * 1.18, box_w * 0.46), 0.58 * lit)
				_cel(front, slot, lid, box_w, Color(value, value * 0.96, value * 0.80), sin(age * 15 + i) * exp(-age * 4.3) * 0.16)
				if not obj.opened:
					Cels.loop(front, Cels.SPARKS, t, p - Vector2(0, 22) * size, Vector2.ONE * 45, -0.08, Color("#ffe587",0.89), 10)
				elif dt < 0.65:
					Cels.once(front, Cels.FLASH, dt / 0.65, p, Vector2.ONE * 84, 0, Color("#ffd86a", 0.74))
		if room.hive and room.nectar.is_finite():
			var pos: Vector2 = room.nectar
			var sway := 0.045 * sin(run.elapsed * 4.0 + room.phase)
			if room.finished:
				var settle: float = run.elapsed - room.paid_at
				sway = sin(settle * 22.0) * 0.36 * exp(-settle * 5.8)
			_pit_shadow(front, pos + Vector2(0.0, 20.0) * size, Vector2(86.0, 34.0) * size, 0.54)
			_part(front, NEST, pos + Vector2(0, 19) * size, 77 * size, Color("#e4d7c9"), sway, FOOT)
			if not room.finished:
				_nectar(front, room, run.elapsed, size, false)
		if room.finished and run.elapsed - room.paid_at < 0.50:
			var origin: Vector2 = room.nectar if room.hive else room.pos
			Cels.once(front, Cels.SPARKS, (run.elapsed - room.paid_at) * 2.0, origin, Vector2.ONE * 162, 0, Hollows.GOLD)

static func _nectar(c: CanvasItem, room: Dictionary, clock: float, size: float, glow: bool):
	var t: float = clock + room.phase
	var at := Vector2(room.nectar) + Vector2(0, -19 + 4 * sin(t * 4.0)) * size
	_part(c, NECTAR, at, 55 * size, Color("#ffae2d",0.70) if glow else Color.WHITE, sin(t * 3.5) * 0.09)
	Cels.loop(c, Cels.SPARKS, t, at, Vector2.ONE * 68 * size, 0.0, Color("#ffdc68", 0.72), 10)

static func radiance(c: CanvasItem, session, view: Rect2):
	var window := view.grow(230)
	for room in session.discoveries.hollows.opened:
		if not window.has_point(room.pos):
			continue
		var p: Vector2 = room.pos
		var s := float(room.scale)
		var size: float = lerpf(0.80, 1.0, (s - 0.72) / 0.28)
		var t: float = float(session.elapsed) + float(room.phase)
		var age: float = float(session.elapsed) - float(room.when)
		var fade := smoothstep(0.0, 0.90, float(session.elapsed) - float(room.paid_at)) if room.finished else 0.0
		if not room.hive:
			for i in 2:
				var direction := 1 if i else -1
				var rope := p + Vector2(-10 + 96 * direction, -141) * s
				var a := 0.12 * sin(2.1 * t + i) + 0.48 * sin(age * 11.0 + i) * exp(-age * 2.4)
				_part(c, LANTERN, rope + Vector2(0, 25 * s).rotated(a), 62.0 * s,
					Color("#ffab36", 0.64 * (1.0 - fade * 0.55)), a * 0.81, TOP)
		for obj: Dictionary in room.pieces:
			var dt: float = session.elapsed - obj.when
			if room.hive:
				if dt > -0.26 and dt < 0.22:
					Cels.once(c, Cels.SPARKS, (dt + 0.26) / 0.48, obj.pos, Vector2.ONE * 72 * size, obj.phase, Color("#ff482a", 0.82))
			elif not obj.opened:
				CombatArt.stamp(c, "haze", obj.pos, Vector2.ONE * 78.0 * size, 0.0, Color("#ffa62b", 0.34))
				Cels.loop(c, Cels.SPARKS, session.elapsed + obj.phase, obj.pos - Vector2(0, 22) * size, Vector2.ONE * 50 * size, -0.08, Color("#ffb930", 0.92), 10)
			elif dt < 0.65:
				Cels.once(c, Cels.FLASH, dt / 0.65, obj.pos, Vector2.ONE * 92 * size, 0, Color("#ffc23d", 0.68))
		if room.hive and room.nectar.is_finite() and not room.finished:
			_nectar(c, room, session.elapsed, size, true)

func draw_hints(c: CanvasItem, host):
	if run == null:
		return
	var clock: float = run.elapsed
	# 宝藏与虫巢的外观线索完全相同。只见从墙里逸出的白尘和受风拨动的蛛丝。
	for hint in hints:
		var room: Dictionary = hint.room
		var axis: Vector2 = hint.axis
		var face: Vector2 = room.face
		var strength := maxf(hint.near, hint.scan)
		var t: float = clock + room.phase
		var kick := exp(-7.4 * maxf(0, clock - float(room.hit)))
		var angle := axis.angle() - PI * 0.5
		var cut := face + axis * 17.0
		var alpha := strength * (0.90 + 0.06 * sin(t * 4.1))
		_pit_shadow(c, cut + axis * 4.0, Vector2(106.0, 52.0), alpha * 0.52)
		_part(c, GAP, cut, 93.0 + 16.0 * hint.scan + kick * 11.0, Color(0.89,0.86,0.80,alpha), angle)
		_part(c, SILK, cut - axis * 9.0, 69.0, Color(0.95,0.92,0.85,alpha * 0.76), angle + 0.045 * sin(t * 4.8))
		for i in 4:
			var u := fposmod(t * 0.73 + i * 0.247,1.0)
			var drift := cut - axis * (11.0 + u * 34.0) + axis.orthogonal() * sin(t * 2.5 + i * 1.49) * 17.0
			_part(c, FLAKE, drift, 6.0 + (i % 3) * 1.7, Color(Hollows.ECHO, alpha * sin(u * PI)), t + i * 1.2)
		if hint.scan > 0.05:
			Cels.loop(c, Cels.THREAD, t, cut + axis * 42.0, Vector2(98, 21), axis.angle(), Color(Hollows.ECHO, hint.scan * 0.67), 12)
	for room in visible_rooms:
		if room.finished or Vector2(room.pos).distance_squared_to(run.centipede.head) > 430.0 ** 2:
			continue
		if room.hive:
			if room.nectar.is_finite():
				var label := "王浆" if reporting else "王浆  ·  生命上限 +%d" % Hollows.Treasure.NECTAR
				host.offer(room.nectar,label,Hollows.GOLD,-1000.0)
		elif not reporting:
			for box in room.pieces:
				if not box.opened:
					var text := "%d/3  ·  %s" % [room.taken,Hollows.Treasure.vault_hint(run.centipede)]
					host.offer(box.pos,text,Hollows.GOLD,Vector2(box.pos).distance_to(run.centipede.head)-850.0)

func report(host) -> bool:
	if not reporting:
		return false
	var note: Dictionary = run.discoveries.hollows.last
	var other: Dictionary = run.discoveries.last_find
	if not other.is_empty() and other.when > note.when:
		return false
	var age: float = run.elapsed - note.when
	var rise: float = run.elapsed - note.appeared
	var a := smoothstep(0,0.14,rise) * (1.0 - smoothstep(2.15, Hollows.REPORT_LIFE, age))
	var base: Vector2 = host.report_at + Vector2(0, 8 * exp(-9 * rise))
	host._text(base, note.title, Color(note.tint, a), 22)
	host._text(base + Vector2(0,24), note.text, Color("#fff1d8",a), 16, 420)
	return true
