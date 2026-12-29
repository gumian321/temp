extends RefCounted
## 水迹只存在于显示层。根据地面接触点采样，碰撞、伤害和寻路不读取此处的状态。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const MAX_WAKES := 24
const DURATION := 0.37
const ACID_INK := Color(0.90, 1.0, 0.54, 0.84)
const PLAGUE_INK := Color(0.53, 1.0, 0.72, 0.87)
const SPILL_INK := Color(0.67, 1.0, 0.88, 0.84)
const WATER_INK := Color(0.83, 0.96, 1.0, 0.78)

var clock := -1.0
var marks: Array[Dictionary] = []
# x、y 是上一次脚点，z 为最近一次拨水时刻（负数表示在干地），w 为最后采样时刻。
var feet: Dictionary[int, Vector4] = {}
var wet := PackedVector4Array()
var colors := PackedColorArray()

func reset():
	clock = -1.0
	marks.clear()
	feet.clear()
	wet.clear()
	colors.clear()

func _patch(p: Vector2, extent: Vector2, ink: Color):
	wet.append(Vector4(p.x, p.y, 1.0 / extent.x, 1.0 / extent.y))
	colors.append(ink)

func sync(run, fx, beds: Array, view: Rect2, chambers: Array = []):
	var now := float(run.elapsed)
	if clock == now:
		return
	if now < clock or now - clock > DURATION:
		reset()
	var dt := now - clock
	clock = now
	while not marks.is_empty() and now - float(marks.front().time) >= DURATION:
		marks.pop_front()
	wet.clear()
	colors.clear()
	for pool: Dictionary in fx.visible_pools:
		if pool.max_life - pool.life >= 0.14 and pool.life > 0.22:
			_patch(pool.pos, Vector2(0.94, 0.77) * pool.radius, PLAGUE_INK if fx._evolved_pool(pool) else ACID_INK)
	for spill: Dictionary in run.enemy_mgr.acid_spills:
		if spill.max_life - spill.life >= 0.14 and spill.life > 0.22 and view.has_point(spill.pos):
			_patch(spill.pos, Vector2(0.92, 0.72) * spill.radius, SPILL_INK)
	for bed in beds:
		if bed.damp:
			var k := float(bed.ground_scale)
			_patch(bed.center + Vector2(0, 11) * k, Vector2(95, 40) * k, WATER_INK)
	for site: Dictionary in chambers:
		if site.opened and site.kind == run.discoveries.WELL:
			_patch(site.pos + Vector2(6, 8), Vector2(48, 22), SPILL_INK)
	if wet.is_empty():
		feet.clear()
		return
	var cent = run.centipede
	_touch(-1, cent.head, 81.0 if cent.is_dashing() else 63.0, dt)
	for i in range(1, cent.segment_positions.size(), 3):
		_touch(-3 - i, cent.segment_positions[i], 53.0, dt)
	_touch(-2, cent.tail_pos, 41.0, dt)
	for e: Dictionary in run.enemy_mgr.enemies:
		if e.hp <= 0 or e.kind == "lantern_moth" or not view.has_point(e.pos):
			continue
		if float(e.get("hop_z", 0.0)) > 10.0 or float(e.get("suspended_until", 0.0)) > now:
			continue
		_touch(e.uid, e.pos, clampf(e.radius * 2.8, 26.0, 69.0), dt)
	# 移除死亡、跳起或离开视野的敌人，不保留跨房间的运动轨迹。
	for key: int in feet.keys():
		if feet[key].w < clock - 0.0005:
			feet.erase(key)

func _touch(key: int, p: Vector2, span: float, dt: float):
	var last: Vector4 = feet.get(key, Vector4(p.x, p.y, -1, 0))
	var previous := Vector2(last.x, last.y)
	var travel := p - previous
	var d2 := travel.length_squared()
	# 重置姿势、试招重放或原地不动时不能凭空打水。
	if d2 > 210.0 * 210.0 or d2 < 144.0 * dt * dt:
		feet[key] = Vector4(p.x, p.y, last.z if d2 < 4.0 else -1.0, clock)
		return
	var interval := 0.125 if key == -1 else (0.19 if key < 0 else 0.30)
	if clock - last.z < interval:
		feet[key] = Vector4(p.x, p.y, last.z, clock)
		return
	for i in wet.size():
		var f := wet[i]
		var offset := Vector2(f.x, f.y)
		var metric := Vector2(f.z, f.w)
		var hit := p
		if ((hit - offset) * metric).length_squared() >= 1.0:
			# 离开水洼时不要重播入水。仅在两端都在外面时补查冲刺扫过的线段。
			if d2 < 24.0 * 24.0 or ((previous - offset) * metric).length_squared() < 1.0:
				continue
			hit = Geometry2D.get_closest_point_to_segment(offset, previous, p)
			if ((hit - offset) * metric).length_squared() >= 1.0:
				continue
		feet[key] = Vector4(p.x, p.y, clock, clock)
		# 同一足迹只留一次水花。敌群最密时优先确保虫头仍然有反馈。
		for j in range(marks.size() - 1, -1, -1):
			if clock - float(marks[j].time) > 0.11:
				break
			if hit.distance_squared_to(marks[j].p) < 26.0 * 26.0:
				return
		if marks.size() >= MAX_WAKES:
			if key >= 0:
				return
			marks.pop_front()
		var splash := last.z < 0.0 or d2 > 480.0 * 480.0 * dt * dt
		var ink := colors[i]
		if key >= 0:
			ink.a *= 0.66
		marks.append({"time":clock, "p":hit, "angle":travel.angle(), "span":span, "color":ink, "splash":splash})
		return
	feet[key] = Vector4(p.x, p.y, -1, clock)

func draw(c: CanvasItem):
	for mark in marks:
		var u := clampf((clock - float(mark.time)) / DURATION, 0.0, 1.0)
		var extent := float(mark.span)
		var angle := float(mark.angle)
		var base_col: Color = mark.color
		var env := smoothstep(0.0, 0.09, u) * (1.0 - smoothstep(0.52, 1.0, u))
		var spread := lerpf(0.88, 1.24, sqrt(u))
		var dir := Vector2.from_angle(angle)
		var trail: Vector2 = Vector2(mark.p) - dir * (extent * u * 0.29)
		# Expanding outer meniscus echo ring behind the primary directional wake crest.
		var meniscus := Color(base_col.r * 0.92, base_col.g * 0.98, base_col.b, base_col.a * env * 0.44)
		Cels.once(c, Cels.WAKE, clampf(u * 0.88 + 0.10, 0.0, 0.999), trail - dir * (extent * 0.11),
				Vector2(1.26, 1.40) * (extent * spread), angle, meniscus)
		var crest := Color(minf(base_col.r * 1.08, 1.0), minf(base_col.g * 1.06, 1.0), minf(base_col.b * 1.06, 1.0), base_col.a * env)
		Cels.once(c, Cels.WAKE, u, trail, Vector2(1.04, 1.17) * (extent * lerpf(0.94, 1.12, u)), angle, crest)
		if mark.splash:
			var spray_env := smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.46, 0.96, u))
			var spray_col := Color(crest.r, crest.g, crest.b, base_col.a * spray_env)
			Cels.once(c, Cels.STEP, u, Vector2(mark.p) - Vector2(0.0, extent * 0.17),
					Vector2(1.46, 0.80) * extent, 0.0, spray_col)
			if u < 0.72:
				Cels.once(c, Cels.SPLASH, u / 0.72, Vector2(mark.p) - Vector2(0.0, extent * 0.10),
						Vector2(1.12, 0.62) * extent, 0.0, Color(spray_col.r, spray_col.g, spray_col.b, spray_col.a * 0.48))
