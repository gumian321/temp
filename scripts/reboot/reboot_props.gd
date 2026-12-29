extends RefCounted
## 铜窟的八种活动陈设。底部稳定，叶柄、菌盖、工具、车轴与纸签从各自的支点运动。
## 位置从洞厅轮廓取一次，使用独立随机源。仅更新视野内的陈设，不增加实体或碰撞。
const Folio := preload("res://scripts/reboot/reboot_folio.gd")
const CombatArt := preload("res://scripts/combat_art.gd")
const TYPES := ["fossil", "fern", "fungus", "sprout", "crate", "wheel", "tags", "pick"]
const SIZES := [38.0, 22.0, 29.0, 23.0, 32.0, 35.0, 22.0, 28.0]
const MID := Vector2(0.5, 0.5)
var contents: Array[Dictionary] = []
var waves: Array[Dictionary] = []

func reset(land):
	contents.clear()
	waves.clear()
	# 试招室留出中间的靶场。洞口只留一块较大的化石，低矮的菌株并入草丛。
	if land.chamber_xp.is_empty():
		_place(land, 5, Vector2(-320, -126), 36, 2.23)
		_place(land, 3, Vector2(285, -166), 22, 4.3)
		return
	_place(land, 0, Vector2(116, -211), 54, 4.1)
	_place(land, 3, Vector2(194, 160), 23, 2.5)
	_place(land, 5, Vector2(-292, 84), 34, 0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(land.layout_seed) + 613
	for hall: Vector2 in land.chamber_xp:
		var start := rng.randf_range(0, TAU)
		var extent := 450 if land.chamber_xp[hall] < 96 else 670
		var count := rng.randi_range(1, 2)
		var first := rng.randi_range(0, TYPES.size() - 1)
		var separation := rng.randf_range(2.2, 4.0)
		for j in count:
			var ray := Vector2.from_angle(start + j * separation)
			var spot := Vector2.INF
			for distance in range(175, extent, 36):
				var pt := hall + ray * distance
				if land.wall_blocked(pt, 37.0):
					break
				if absf(pt.y) > 65:
					spot = pt
			if spot == Vector2.INF:
				continue
			var kind := (first + j) % TYPES.size()
			# 大轮廓只给嵌在地里的化石和断轮，同一洞厅至多一件。
			var large := j == 0 and kind in [0, 5]
			var span: float = rng.randf_range(48, 56) if large else float(SIZES[kind]) * rng.randf_range(0.85, 1.08)
			_place(land, kind, spot, span, rng.randf_range(0, TAU))

func _place(land, index: int, at: Vector2, span: float, offset: float):
	if land.wall_blocked(at, span * 0.62):
		return
	for other in contents:
		if at.distance_squared_to(other.pos) < 130.0 * 130.0:
			return
	contents.append({"art": TYPES[index], "pos": at, "size": span, "offset": offset})

func disturb(t: float, origin: Vector2, strength: float):
	waves.append({"time": t, "pos": origin, "power": strength})
	if waves.size() > 5:
		waves.pop_front()

func draw(c: CanvasItem, run, view: Rect2):
	var t := float(run.elapsed)
	while not waves.is_empty() and (t - waves.front().time > 2.5 or t < waves.front().time):
		waves.pop_front()
	var near := view.grow(99)
	var head: Vector2 = run.centipede.head
	for item in contents:
		var p: Vector2 = item.pos
		if not near.has_point(p):
			continue
		var local := t * 0.62 + float(item.offset)
		var d := p.distance_to(head)
		var gust := 0.0
		if d < 168.0:
			var approach := 1.0 - smoothstep(24.0, 168.0, d)
			var speed := minf(1.8, Vector2(run.centipede.velocity).length() / 170.0)
			gust += approach * speed * (0.7 if p.x > head.x else -0.7)
		for w in waves:
			var distance := p.distance_to(w.pos)
			var age := t - float(w.time) - distance / 830.0
			if age > 0 and distance < 720.0:
				gust += w.power * (1.0 - distance / 720.0) * sin(17.0 * age) * exp(-3.9 * age)
		paint(c, item.art, p, item.size, local, clampf(gust, -1.4, 1.4), 0.78 if item.art in ["fern", "fossil", "sprout"] else 0.94)

# 原画朝向、悬挂点和覆盖顺序均在同一局部坐标中。缩放时轴心保持不变。
class Stage:
	var c: CanvasItem
	var at: Vector2
	var span: float
	var time: float
	var gust: float
	var pigment: float

	func _init(canvas: CanvasItem, origin: Vector2, extent: float, t: float, force: float, value: float):
		c = canvas
		at = origin
		span = extent
		time = t
		gust = force
		pigment = value

	func shadow(offset: Vector2, extent: Vector2, opacity: float):
		var art := CombatArt.texture("shadow")
		var crop: Rect2 = art.region
		crop.size.y = 115.0
		var sz := extent * span
		c.draw_set_transform(at + offset * span, 0.0, Vector2.ONE)
		c.draw_texture_rect_region(art.atlas, Rect2(-sz * 0.5, sz), crop, Color(0.0, 0.0, 0.0, opacity))

	func part(id: String, joint: Vector2, extent: float, pivot := MID, angle := 0.0, value := 1.0,
			reverse := false, alpha := 1.0):
		var tex := Folio.texture(id)
		var sz := tex.get_size()
		sz *= span * extent / maxf(sz.x, sz.y)
		c.draw_set_transform(at + joint * span, angle, Vector2(-1 if reverse else 1, 1))
		c.draw_texture_rect(tex, Rect2(-pivot * sz, sz), false, Color(value * pigment, value * pigment, value * pigment, alpha))

	func shale():
		# 壳体卡在页岩中，只在接近时松动。几粒表层碎石顺坡滑下。
		shadow(Vector2(0.02, 0.34), Vector2(1.22, 0.48), 0.54)
		var tremor := maxf(0.0, sin(time * 2.1))
		var nudge := 0.067 * tremor * tremor + 0.18 * gust
		part("ammonite", Vector2(0.0, 0.25), 0.83, Vector2(0.5, 0.87), nudge - 0.05, 1.08)
		part("shale", Vector2(0, 0.24), 1.0, MID, 0.0, 0.94)
		part("gravel", Vector2(-0.23 - 0.03 * tremor, 0.23 - 0.04 * absf(gust)), 0.35, MID, nudge, 1.21)
		part("coal", Vector2(0.32 - nudge * 0.19, 0.19 + nudge * 0.14), 0.17, MID, -nudge * 1.75, 1.26)

	func fern():
		# 先摆外侧短枝，最高的一枝最后跟上风向。
		shadow(Vector2(0.0, 0.39), Vector2(1.16, 0.46), 0.50)
		for j in 5:
			var side := -1 if j % 2 == 0 else 1
			var axis := (0.81 if j < 2 else 0.34) * side if j < 4 else -0.17
			var height := 0.49 + j * 0.096
			var sway := 0.116 * sin(time * 2.35 - j * 0.48) + 0.05 * sin(time * 4.5 - j) + gust * height * 0.54
			part("frond", Vector2(0.07 * side, 0.38), height, Vector2(0.42, 0.98), axis + sway, 0.86 + j * 0.12, side < 0)
		part("moss", Vector2(0, 0.37), 0.68, MID, -0.05 + 0.017 * gust, 0.92)

	func shelf():
		shadow(Vector2(-0.03, 0.34), Vector2(1.10, 0.50), 0.52)
		part("bark", Vector2(-0.07, 0.02), 0.87, MID, 0.0, 0.88)
		for j in 3:
			var pivot: Vector2 = [Vector2(0.06, 0.23), Vector2(-0.22, 0.05), Vector2(0.09, -0.19)][j]
			var lean := 0.065 * sin(time * 2.6 - j) + gust * 0.19
			part("bracket", pivot, [0.63, 0.48, 0.75][j], Vector2(0.38, 0.56), 0.11 - j * 0.082 + lean, 0.86 + j * 0.13, j == 1)
		spores(Vector2(0.30, -0.11))

	func mushrooms():
		shadow(Vector2(-0.01, 0.38), Vector2(1.24, 0.48), 0.54)
		part("shale", Vector2(0, 0.29), 1.0, MID, 0.0, 0.92)
		for i in 5:
			var root := Vector2([0.15, -0.16, -0.08, 0.057, -0.22][i], 0.32 + 0.04 * sin(i))
			var length: float = [0.36, 0.29, 0.72, 0.51, 0.19][i]
			var swing := sin(time * 2.8 + i * 1.44)
			var tilt: float = [0.62, -0.54, -0.15, 0.25, 0.16][i] + swing * 0.091 + 0.23 * gust
			var pos := root + Vector2(0.043, -0.90).rotated(tilt) * length
			var cap_width := 0.11 + length * 0.48
			part("stalk", root, length, Vector2(0.47, 0.93), tilt, 0.89)
			# 帽檐绕柄顶摆，滞后于菌柄。长短不同的菌株各有频率。
			var roll := tilt * 0.44 + 0.33 + 0.12 * sin(time * (3.1 + i * 0.12) + i * 1.44 - 0.62) + gust * 0.22
			part("cap", pos, cap_width, Vector2(0.5, 0.69), roll, 1.15)
		part("gravel", Vector2(-0.03, 0.37), 0.56, MID, 0.0, 0.98)
		spores(Vector2(-0.08, -0.34))

	func spores(origin: Vector2):
		for j in 5:
			var u := fposmod(time * 0.52 + j * 0.21, 1.0)
			var drift := Vector2((0.085 + 0.028 * j) * sin(5.6 * u + j * 1.3) + 0.24 * gust, -u * 0.46)
			part("splinter", origin + drift, 0.032 + 0.012 * (j % 2) + 0.028 * absf(gust), MID, j + u * 3.9, 1.56, false, 0.74 * sin(u * PI))

	func crate():
		shadow(Vector2(0.02, 0.42), Vector2(1.26, 0.46), 0.56)
		var jostle := 0.055 * sin(time * 2.05) + gust * 0.32
		var foot := Vector2(0.21, 0.43)
		part("timber", Vector2(0.0, 0.062), 0.93, MID, 0.0, 0.94)
		part("axe", foot, 0.96, Vector2(0.50, 0.96), -0.36 + jostle, 1.18)
		part("gravel", Vector2(-0.24, 0.406), 0.33, MID, -jostle * 0.18, 1.04)

	func wheel():
		# 不规则断轮绕真实轴心歪转，断板架在轮前，不能跟着轮转。
		shadow(Vector2(0.0, 0.40), Vector2(1.28, 0.46), 0.56)
		var swing := 0.23 * sin(time * 1.76) + 0.041 * sin(time * 3.52) + 0.52 * gust
		part("rim", Vector2(0, 0.01), 0.97, Vector2(0.531, 0.50), swing, 1.06)
		part("plank", Vector2(0.024, 0.25), 0.93, MID, -0.065 + 0.023 * gust, 0.89)
		part("coal", Vector2(-0.35, 0.39), 0.245, MID, -0.11 + 0.04 * gust, 1.08)
		part("gravel", Vector2(0.19, 0.39), 0.35, MID, 0.05 * swing)

	func tags():
		shadow(Vector2(-0.04, 0.18), Vector2(0.76, 0.40), 0.36)
		var pin := Vector2(-0.06, -0.42)
		var joint := pin + Vector2(0.0, 0.16)
		part("tag", joint, 0.65, Vector2(0.5, 0.10), -0.47 + 0.16 * sin(time * 3.45 + 0.49) - 0.43 * gust, 0.70)
		part("tag", joint, 0.77, Vector2(0.5, 0.10), 0.14 + 0.21 * sin(time * 2.93 - 0.31) - 0.38 * gust, 1.08)
		part("thread", pin, 0.244, Vector2(0.45, 0.09), 0.05 * sin(time * 3.12), 1.18)

	func tools():
		shadow(Vector2(0.0, 0.36), Vector2(1.14, 0.44), 0.52)
		var beat := pow(maxf(0, sin(3.36 * time)), 5.0)
		var delay := pow(maxf(0, sin(3.36 * time - 0.44)), 5.0)
		part("axe", Vector2(0.008, 0), 1.02, Vector2(0.5, 0.57), -0.71 - beat * 0.19 + 0.32 * gust, 1.14)
		part("awl", Vector2(-0.03, 0.04), 1.08, Vector2(0.46, 0.47), 0.73 + delay * 0.13 - 0.18 * gust, 1.34)

static func paint(c: CanvasItem, id: String, at: Vector2, span: float, t: float, force := 0.0, value := 1.0):
	var rig := Stage.new(c, at, span, t, force, value)
	match id:
		"fossil": rig.shale()
		"fern": rig.fern()
		"fungus": rig.shelf()
		"sprout": rig.mushrooms()
		"crate": rig.crate()
		"wheel": rig.wheel()
		"tags": rig.tags()
		"pick": rig.tools()
	c.draw_set_transform(Vector2.ZERO)
