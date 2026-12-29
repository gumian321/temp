extends ColorRect
## 武器的统一绘制入口。只读本局时钟、武器实例和命中记录，试验场与战役共用。
const Motion = preload("res://scripts/reboot/reboot_skill_motion.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Atlas = preload("res://scripts/reboot/reboot_fx_atlas.gd")
const ElementAtlas = preload("res://scripts/reboot/reboot_element_atlas.gd")
const ACID = preload("res://shaders/reboot_acid.gdshader")
var surface := ShaderMaterial.new()
var droplets := PackedVector4Array()
var visible_pools: Array[Dictionary] = []
var crowding := 0.0
var shot_bounds: Rect2
var sky_top := 0.0

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.shader = ACID
	material = surface
	droplets.resize(40)
	hide()

static func _strip(key: String) -> Array:
	return Atlas.STRIPS[key] if Atlas.STRIPS.has(key) else ElementAtlas.STRIPS[key]

static func _cel(c: CanvasItem, key: String, frame: int, pos: Vector2, angle: float,
		scale: float, alpha := 1.0, length_scale := -1.0, emission := Color.TRANSPARENT):
	var strip := _strip(key)
	var sheet := Atlas.SHEET if Atlas.STRIPS.has(key) else ElementAtlas.SHEET
	var src: Rect2 = strip[0]
	src.position.x += (frame % int(strip[1])) * (src.size.x + Atlas.GUTTER)
	var size := Vector2(length_scale if length_scale >= 0.0 else scale, scale)
	c.draw_set_transform(pos, angle, Vector2.ONE)
	c.draw_texture_rect_region(sheet, Rect2(-Vector2(strip[2]) * size, src.size * size),
		src, Color(emission, emission.a * alpha) if emission.a > 0.0 else Color(0.88, 0.88, 0.83, alpha * 0.87), false, true)
	_reset(c)

static func _progress(effect: Dictionary) -> float:
	return clampf(1.0 - float(effect.life) / float(effect.max_life), 0.0, 0.9999)

const IMPACTS := {
	"thunder": Cels.SPARKS, "contact": Cels.FLASH, "shock": Cels.FLASH,
	"splash": Cels.SPLASH, "bloom": Cels.SPLASH, "crown": Cels.SHARDS, "nova": Cels.SHARDS,
	"pulse": Cels.ECHO, "steam": Cels.VAPOR, "combust": Cels.FLARE, "flare": Cels.FLARE,
	"flare_e": Cels.FLARE, "diffuse": Cels.SPLASH, "molten": Cels.FLARE, "foam": Cels.WET,
	"conduct": Cels.FLASH, "magnetic": Cels.SHARDS, "spark": Cels.SPARKS, "wake": Cels.VAPOR,
}

static func _once(c: CanvasItem, key: String, u: float, pos: Vector2, angle: float, scale: float, alpha: float):
	var span: float = _strip(key)[0].size.x * scale
	var clip: int = IMPACTS.get(key, Cels.SPARKS)
	var extent := Vector2.ONE * span
	var tint := Color(Color.WHITE, alpha)
	match key:
		"combust":
			tint = Color(1.0, 0.72, 0.34, alpha)
			Cels.once(c, Cels.SHARDS, u, pos, extent * 0.74, angle + 0.4, Color(1.0, 0.46, 0.20, alpha * 0.78))
		"molten":
			tint = Color(1.0, 0.58, 0.24, alpha)
		"steam":
			tint = Color(0.86, 0.97, 1.0, alpha * 0.92)
		"conduct":
			tint = Color(0.68, 0.96, 1.0, alpha)
			Cels.once(c, Cels.SPARKS, u, pos, extent * 0.82, -angle, Color(0.92, 0.99, 1.0, alpha * 0.76))
		"magnetic":
			tint = Color(0.86, 0.68, 1.0, alpha)
		"diffuse":
			tint = Color(0.62, 1.0, 0.66, alpha)
		"thunder":
			extent = Vector2.ONE * minf(span, 92.0)
			tint = Color(0.84, 0.98, 1.0, alpha)
		"shock", "contact":
			tint = Color(0.80, 0.97, 1.0, alpha)
	if key in ["nova", "magnetic", "pulse"]:
		for i in 3:
			var a := angle + TAU * float(i) / 3.0
			var at := pos + Vector2.from_angle(a) * span * (0.10 + 0.39 * u)
			var piece_sz := Vector2(0.27, 0.64) if key == "pulse" else Vector2.ONE * 0.53
			Cels.once(c, clip, u, at, piece_sz * span, a, tint)
		return
	if clip == Cels.VAPOR:
		pos.y -= u * span * 0.49
		angle = 0.0
		tint.a *= 0.74
	elif clip == Cels.FLARE:
		angle = 0.0
		pos.y -= span * 0.18
	elif key == "bloom":
		Parts.fit(c, "bloom_cataclysm", pos, span * (0.23 + 0.77 * smoothstep(0, 0.50, u)), u * 1.33, angle, Color(Color.WHITE, alpha * (1.0 - smoothstep(0.52, 1.0, u))))
		tint = Color("#bcff87", alpha * 0.62)
	elif key == "splash":
		tint = Color("#cfff90", alpha)
	elif key == "foam":
		# 湍流命中多个目标时，碎浪从各自脚边扬起，不横着盖住整排虫子。
		var phase := Cels.phase(pos)
		if span < 90.0:
			var drift := (phase - 0.5) * 0.64
			extent *= Vector2(0.50 + phase * 0.22, 0.34 + phase * 0.10)
			pos += Vector2(drift * span * 0.61, span * (0.12 - 0.13 * u))
			tint.a *= 0.84
			var cel := clampi(floori(u * (7.0 + 1.9 * phase)), 0, 7)
			Cels.frame(c, Cels.STEP, cel, pos, extent, drift, tint, phase < 0.5)
			return
		extent.y *= 0.62
		angle = (phase - 0.5) * 0.39
	Cels.once(c, clip, u, pos, extent, angle, tint)

static func _reset(c: CanvasItem):
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func sync(run, view: Rect2):
	var w = run.weapons
	shot_bounds = view.grow(185.0)
	sky_top = view.position.y - 45.0
	var pressure: float = (w.projectiles.size() + w.beams.size() * 3.0 + w.slash_arcs.size() * 6.0
		+ w.pins.size() + w.elements.fields.size() * 4.0 + w.bursts.size() * 1.5)
	crowding = smoothstep(3.0, 9.0, run.centipede.segments.size()) * smoothstep(16.0, 92.0, pressure)
	_sync_pools(w.pools, run.elapsed, view)

func _sync_pools(pools: Array, t: float, view: Rect2):
	# 液面按实际范围合并。帧动画负责气泡和飞沫，同一位置只叠一次。
	visible_pools.clear()
	var bounds := Rect2()
	var n := 0
	for pool: Dictionary in pools:
		var p: Vector2 = pool.pos
		var radius := float(pool.radius)
		var region := Rect2(p, Vector2.ZERO).grow(radius * 1.16 + 8.0)
		if not region.intersects(view) or n >= droplets.size():
			continue
		var age := float(pool.max_life) - float(pool.life)
		var growth := lerpf(0.52, 1.0, smoothstep(0.0, 0.16, age)) * smoothstep(0.0, 0.27, float(pool.life))
		droplets[n] = Vector4(p.x, p.y, 1.0 / maxf(1.0, radius * growth), float(_evolved_pool(pool)))
		bounds = bounds.merge(region) if n else region
		n += 1
		var covered := false
		for i in visible_pools.size():
			var other: Dictionary = visible_pools[i]
			var d2 := p.distance_squared_to(other.pos)
			var larger := float(other.radius)
			# 连续排酸只在旧液面退去时交给已铺开的新液面。保留两股真实伤害与底色。
			if d2 < (0.48 * minf(radius, larger)) ** 2 and _evolved_pool(pool) == _evolved_pool(other) and absf(larger - radius) < radius * 0.10:
				if other.life <= Cels.DRAIN and pool.life > other.life and (age >= Cels.SPREAD or other.life < 0.11):
					visible_pools[i] = pool
				covered = true
				break
			if _evolved_pool(pool) and not _evolved_pool(other):
				continue
			var sep := radius * 0.93 + maxf(0.0, larger - radius)
			if larger >= radius * 0.96 and float(other.life) > 0.42 and d2 <= sep * sep:
				covered = true
				break
		if covered:
			continue
		visible_pools.append(pool)
	visible = n > 0
	if visible:
		self_modulate.a = 1.0 - 0.36 * crowding
		bounds = bounds.intersection(view)
		position = bounds.position
		size = bounds.size
		surface.set_shader_parameter("origin", position)
		surface.set_shader_parameter("extent", size)
		surface.set_shader_parameter("pools", droplets)
		surface.set_shader_parameter("count", n)
		surface.set_shader_parameter("seconds", t)

static func _evolved_pool(pool: Dictionary) -> bool:
	return pool.get("evolved", false) or pool.get("chain_pools", false)

func draw_pools(c: CanvasItem, focus := 0.0):
	for pool in visible_pools:
		var evo := _evolved_pool(pool)
		var tint := Color(0.77, 1.0, 0.90) if evo else Color(0.94, 1.0, 0.80)
		tint.a = (0.81 - 0.32 * crowding) * (1.0 - 0.49 * focus)
		Cels.pool(c, pool.pos, pool.radius, pool.life, pool.max_life, Cels.VENOM if evo else Cels.ACID, tint)

func shot_density(w) -> float:
	return maxf(0.70 * crowding, smoothstep(38.0, 145.0, w.projectiles.size()))

static func _missile(c: CanvasItem, id: String, at: Vector2, span: Vector2, t: float,
		angle: float, tint: Color, light: bool):
	# 光晕在半分辨率下取完整轮廓。细小的关节形变只在前景解算一次。
	if light:
		Folio.stamp(c, id, at, span, angle, tint)
	else:
		Parts.paint(c, id, at, span, t, angle, tint)

static func _shot(c: CanvasItem, p: Dictionary, t: float, density: float, light := false):
	var pos: Vector2 = p.pos
	var vel: Vector2 = p.vel
	var r := float(p.radius)
	var art: String = p.art
	var angle := vel.angle()
	var evo := art.ends_with("_e") or bool(p.get("evolved", false))
	var tint := Color(1.0, 1.0, 1.0, 1.0 - 0.10 * density)
	var span := r * (1.0 - 0.14 * density)
	if light:
		var hue: Color = Motion.TRAILS[art][2] if Motion.TRAILS.has(art) else Color("#ffe8af")
		if art == "lance_e":
			hue = Color("#ff7439")
		var energy := (1.0 if evo else 0.87) * (1.0 - density * 0.70)
		tint = Color(hue, energy)
	match p.kind:
		"saw":
			if light:
				Folio.fit(c, "saw_wheel", pos, r * 2.14, p.spin, Color(tint, tint.a * 0.34))
				return
			# 锯齿与物理转轴共用中心，尾迹始终背向速度。
			Cels.loop(c, Cels.SLASH, t + r, pos - vel.normalized() * r * 1.35, Vector2(2.6, 1.12) * span, angle, Color("#e6b46f", (0.58 if evo else 0.39) * (1.0 - density * 0.75)), 20.0)
			Parts.fit(c, "thousand_saws" if evo else "saw_wheel", pos, r * 2.14, t, p.spin, tint)
		"lance":
			_missile(c, "spear_e" if evo else "spear", pos - vel.normalized() * span * 1.4, Vector2(7.6, 1.85) * span, t, angle, tint, light)
		"needle":
			var key := "dart" if art == "quill" else ("quill" if evo else "venom")
			_missile(c, key, pos - vel.normalized() * r, Vector2(6.1, 1.65) * span, t * 2.0, angle, tint, light)
		"shard":
			Folio.fit(c, "splinter", pos, 3.2 * span, angle, tint)
		"wasp":
			var width := span * (3.96 if evo else 3.54)
			if light:
				Folio.stamp(c, "queen_body" if evo else "wasp_body", pos, Vector2(1, 0.57) * width, angle, Color(tint, tint.a * 0.68))
			else:
				Parts.wasp(c, pos, width, t, angle, evo, tint)
		"fireball":
			_missile(c, "meteor", pos - vel.normalized() * r * 0.93, Vector2(4.2, 2.25) * span, t * 1.8, angle, Color(0.83, 0.83, 0.83) if evo and not light else tint, light)
		"spore":
			var key := "bloom_cataclysm" if evo else "spore_pod"
			if light:
				Folio.fit(c, key, pos, span * 2.38, angle + t * 3.4, tint)
			else:
				Parts.fit(c, key, pos, span * 2.38, t, angle + t * 3.4, tint)

static func _guards(c: CanvasItem, cent, t: float):
	for i in cent.segments.size():
		var seg: Dictionary = cent.segments[i]
		if not seg.has("orb_positions"):
			continue
		var evo := not str(seg.evolved).is_empty()
		var center: Vector2 = cent.segment_positions[i]
		for j in seg.orb_positions.size():
			var p: Vector2 = seg.orb_positions[j]
			var radial := p - center
			var from := center + radial.rotated(-0.58)
			Cels.loop(c, Cels.FLASH, t + j * 0.14, (from + p) * 0.5, Vector2(p.distance_to(from), 21.0), from.angle_to_point(p), Color(1, 1, 1, 0.84 if evo else 0.57), 21.0)
			Parts.fit(c, "tempest_halo" if evo else "arc_orb", p, 42.0 if evo else 30.0, t, t * 2.4 + j)

static func _deployments(c: CanvasItem, w, t: float):
	var occupied := {}
	for s: Dictionary in w.sentries:
		var p: Vector2 = s.pos
		var cell := Vector2i((p / 28.0).round())
		if occupied.has(cell):
			continue
		occupied[cell] = true
		var age := float(s.max_life) - float(s.life)
		var beat := 1.0 - float(s.tick) / float(s.interval)
		var h := lerpf(0.46, 1.0, smoothstep(0.0, 0.15, age))
		var choir: bool = s.art == "choir_e"
		var height := h * (91.0 if choir else 71.0)
		Parts.fit(c, "ossuary_choir" if choir else "bone_sentry", p - Vector2(0, height * 0.38), height, t * 1.9, -0.13 * (1.0 - smoothstep(0.0, 0.27, beat)))
		if beat < 0.48:
			Cels.once(c, Cels.SHARDS, beat / 0.48, p - Vector2(0, height * 0.83), Vector2.ONE * 46, 0.0, Color("#dabbe8"))
	for pin: Dictionary in w.pins:
		var p: Vector2 = pin.pos
		var u := clampf(1.0 - float(pin.delay) / 0.24, 0.0, 1.0)
		var pull := 1.0 - smoothstep(0.0, 0.16, float(pin.stay))
		var lift := 54.0 * pull * pull if pin.landed else 196.0 * (1.0 - u * u)
		var opacity := 1.0 - pull * 0.6 if pin.landed else smoothstep(0.0, 0.32, u)
		if not pin.landed:
			Cels.once(c, Cels.SHARDS, u, p, Vector2.ONE * minf(2.0 * pin.radius, 76.0), 0.0, Color(1, 0.87, 0.67, 0.64))
		var height := 83.0 if pin.evolved else 64.0
		var angle := PI * 0.5 + 0.08 * sin(t * 15.0 + p.x)
		var base := p - Vector2(0, lift) - Vector2.from_angle(angle) * (height * 0.48)
		Folio.stamp(c, "needle", base, Vector2(height, height * 0.21), angle, Color(Color.WHITE, opacity))
		if pin.evolved:
			Parts.fit(c, "wings", base - Vector2(0, height * 0.27), 45, 2.3 * t, 0, Color(Color.WHITE, opacity))

# 每条路径有先导、亮峰、余辉三张原画。前景双层叠绘：外围电离色晕 + 锐利亮白电芯。
func _discharge(c: CanvasItem, a: Vector2, b: Vector2, art: String, phase: float, route: int, light := false):
	var length := a.distance_to(b)
	if length < 2.0:
		return
	var small := length < 141.0
	var evo := art == "bolt_e"
	var strip := art
	if small:
		strip = "jump_e" if evo else "jump"
	var pose := route % 4
	var local := phase
	if phase >= 0.44:
		pose = (pose + 1 + route % 3) % 4
		local = (phase - 0.44) / 0.56
	else:
		local /= 0.44
	var cel := 0 if local < 0.21 else (1 if local < 0.61 else 2)
	var intensity := 1.0 - 0.4 * smoothstep(0.56, 1.0, local)
	intensity *= 1.0 - smoothstep(0.68, 1.0, phase)
	var fade := intensity * (1.0 - crowding * 0.23)
	var height := clampf(length / (112.0 if small else 230.0), 0.64, 1.12)
	var len_scale := length / (112.0 if small else 256.0)
	var ang := a.angle_to_point(b)
	if light:
		_cel(c, strip, pose * 3 + cel, a, ang, height, fade, len_scale, Motion.LILAC if evo else Motion.ICE)
		return
	var corona := Color(0.74, 0.52, 1.0, 0.48) if evo else Color(0.32, 0.88, 1.0, 0.44)
	_cel(c, strip, pose * 3 + cel, a, ang, height * 1.44, fade, len_scale, corona)
	_cel(c, strip, pose * 3 + cel, a, ang, height, fade, len_scale, Color(0.96, 0.99, 1.0, 0.98))

func _beams(c: CanvasItem, beams: Array, t: float, light := false):
	var links := {}
	var nodes := {}
	for beam: Dictionary in beams:
		var u := _progress(beam)
		var art: String = beam.art
		var pts: Array = beam.pts
		if beam.has("width"):
			var alpha := 1.0 - smoothstep(0.55, 1.0, u)
			var evo_prism := art == "prism_e"
			var spread := float(beam.width) / 19.0 * (0.83 + sin(PI * u) * 0.30)
			spread *= (1.0 if evo_prism else 0.69) * (1.0 - 0.26 * crowding)
			alpha *= 0.88 if evo_prism else 0.74
			alpha *= 1.0 - (0.48 if beam.get("split", false) else 0.23) * crowding
			var beam_a := alpha * (0.77 if beam.get("split", false) else 1.0)
			var frame := int(t * 35)
			for j in pts.size() - 1:
				var p: Vector2 = pts[j]
				var end: Vector2 = pts[j + 1]
				var length := p.distance_to(end)
				if length < 1.0:
					continue
				var ang := p.angle_to_point(end)
				var len_scale := length / 256.0
				if light:
					_cel(c, art, frame, p, ang, spread, beam_a, len_scale, Motion.LILAC if evo_prism else Motion.ICE)
				else:
					var halo := Color(0.80, 0.48, 1.0, 0.46) if evo_prism else Color(0.36, 0.90, 1.0, 0.42)
					_cel(c, art, frame, p, ang, spread * 1.45, beam_a, len_scale, halo)
					_cel(c, art, frame, p, ang, spread, beam_a, len_scale, Color(0.98, 0.99, 1.0, 0.97))
			continue
		# 只让画面逐跳传递，结算仍是即时伤害。播到分支时用施法时刻选图，暂停不抖动。
		var cast := roundi((t - float(beam.max_life) + float(beam.life)) * 60.0)
		for j in range(pts.size() - 1):
			var phase := (u - minf(0.23, j * 0.022)) / 0.77
			if phase < 0.0:
				break
			if phase >= 1.0:
				continue
			var a: Vector2 = pts[j]
			var b: Vector2 = pts[j + 1]
			var ka := Vector2i((a / 10.0).round())
			var kb := Vector2i((b / 10.0).round())
			var key := Vector4i(ka.x, ka.y, kb.x, kb.y) if ka < kb else Vector4i(kb.x, kb.y, ka.x, ka.y)
			if links.has(key):
				continue
			links[key] = true
			var route := absi(ka.x * 7 + ka.y * 11 + kb.x * 13 + kb.y * 17 + j + cast)
			_discharge(c, a, b, art, phase, route, light)
			if not nodes.has(kb) and phase < 0.76:
				nodes[kb] = true
				_once(c, "contact", phase / 0.76, b, route * 0.37, 0.95, (0.69 if light else 1.0) * (1.0 - 0.3 * crowding))

func _bursts(c: CanvasItem, effects: Array, light := false):
	var occupied := {}
	var strikes := 0
	var spacing := lerpf(32.0, 76.0, crowding)
	for fx: Dictionary in effects:
		if not fx.has("art"):
			continue
		var key: String = fx.art
		var p: Vector2 = fx.pos
		if key != "thunder" and not shot_bounds.has_point(p) and float(fx.radius) < 130.0:
			continue
		var cell := Vector2i((p / spacing).round())
		# 十节齐射时只保留局部第一处爆花，保留落雷的独立路径。
		if occupied.get(cell) == key or (key != "thunder" and crowding > 0.65 and occupied.has(cell)):
			continue
		occupied[cell] = key
		var u := _progress(fx)
		var opacity := (1.0 - smoothstep(0.78, 1.0, u)) * clampf(10.0 / maxf(10.0, effects.size()), 0.6, 1.0)
		var angle := fposmod(p.x * 2.17 + p.y, TAU)
		if key == "thunder":
			# 最后一跳到达约需 74 ms，落雷错开约一帧，避免所有落点同步闪白。
			var strike := (u - 0.21 - 0.045 * (strikes % 5)) / 0.57
			var path := "sky0" if (cell.x + cell.y + strikes) % 2 == 0 else "sky1"
			strikes += 1
			if strike < 0.0:
				continue
			if strike < 1.0:
				# 施法点在画面下半部时，雷光也从视野上方进入。
				var reach := maxf(520.0, p.y - sky_top)
				var sky := p - Vector2(cos(angle) * 122.0, reach)
				var sky_ang := sky.angle_to_point(p)
				var sky_len := sky.distance_to(p) / 512.0
				var sky_a := opacity * (1.0 - smoothstep(0.68, 1.0, strike))
				var sky_frame := int(strike * 6)
				if light:
					_cel(c, path, sky_frame, sky, sky_ang, 1.0, sky_a, sky_len, Motion.ICE)
				else:
					_cel(c, path, sky_frame, sky, sky_ang, 1.42, sky_a, sky_len, Color(0.42, 0.88, 1.0, 0.44))
					_cel(c, path, sky_frame, sky, sky_ang, 1.0, sky_a, sky_len, Color(0.97, 0.99, 1.0, 0.98))
			if light:
				continue
			_once(c, key, minf(strike * 0.8, 0.999), p, 0.0, clampf(float(fx.radius) / 98.0, 0.72, 1.24), opacity)
			continue
		opacity *= 1.0 - 0.59 * crowding
		var boost := 1.0 - 0.21 * crowding
		if key == "crown":
			opacity *= 0.74
		if not light and key == "flare_e" and fx.radius > 60.0:
			_once(c, "crown", u, p, -angle + u * 1.9, fx.radius / 72.0, opacity * 0.76)
		if key in ["splash","crown","nova","shock","flare","spark"] and not fx.get("evolved",false):
			boost *= 0.58 if key in ["splash","crown"] else 0.75
			opacity *= 0.72
		if light:
			var clip: int = IMPACTS.get(key, Cels.SPARKS)
			if clip == Cels.FLARE or clip == Cels.SPARKS or clip == Cels.FLASH:
				var span: float = fx.radius * 2.17 * boost
				var color: Color = Motion.IMPACTS.get(key, Motion.ICE if clip == Cels.FLASH else Motion.GOLD)
				if clip == Cels.FLARE:
					angle = 0.0
					p.y -= span * 0.18
				Cels.once(c, clip, u, p, Vector2.ONE * span, angle, Color(color, opacity * 0.76))
			continue
		var src: Rect2 = _strip(key)[0]
		_once(c, key, u, p, 0.0 if key == "steam" else angle, float(fx.radius) * 2.17 * boost / src.size.x, opacity)

func draw_currents(c: CanvasItem, fields: Array, t: float, light := false):
	# 将持续的水流、火舌和旋涡压到虫身下方，破浪的碎沫与火星仍从脚边飞过。
	var drawn := {}
	var opacity := 1.0 - smoothstep(3, 16, fields.size()) * 0.44
	for f: Dictionary in fields:
		var p: Vector2 = f.pos
		var age: float = f.max_life - f.life
		if f.kind == "jet":
			if f.span < 0.5:
				continue
			var axis: Vector2 = f.axis
			var span := Vector2(f.span, f.width * (2.74 if f.evo else 2.40))
			var alpha := smoothstep(0.0, 0.11, f.life) * opacity * (1.0 - 0.31 * crowding)
			var tint := Color("#50cfff", alpha * 0.29) if light else Color(0.76, 0.94, 0.99, alpha * 0.75)
			Cels.loop(c, Cels.JET, age, p + axis * f.span * 0.5, span, axis.angle(), tint, 20.0)
			if f.evo and not light:
				Cels.loop(c, Cels.JET, age + 0.16, p + axis * f.span * 0.38, span * Vector2(0.76, 0.54), axis.angle(), Color(0.57, 0.83, 1, alpha * 0.52), 22.0)
		elif f.kind == "vortex":
			var cell := Vector2i((p / 50.0).round())
			if drawn.has(cell):
				continue
			drawn[cell] = true
			var scale := float(f.radius) / 106.0 * (0.58 + 0.42 * smoothstep(0.0, 0.24, age))
			var fade := smoothstep(0.0, 0.26, f.life)
			var alpha := (0.77 if f.evo else 0.6) * fade * (1.0 - 0.40 * crowding)
			var clock := age + Cels.phase(p)
			var tint := Color("#54cfff", 0.36 * alpha) if light else Color(Color.WHITE, alpha)
			Cels.loop(c, Cels.SURF, clock, p, Vector2.ONE * scale * 221.0, -t * 0.37, tint, 12.0)
			if light:
				continue
			Cels.loop(c, Cels.SURF, clock + 0.4, p, Vector2.ONE * scale * 125.0, -t * 1.21, Color(Color.WHITE, alpha * 0.68), 16.0)
			if f.evo:
				Parts.fit(c, "breaker", p + Vector2.from_angle(-t * 3.2) * scale * 68.0, 86.0 * scale, t, -t * 3.2 - 1.57, Color(Color.WHITE, fade))
	_reset(c)

static func lift(e: Dictionary, t: float) -> float:
	var remaining: float = e.get("suspended_until", 0.0) - t
	return (25.0 + 5.0 * sin(t * 9 + e.uid)) * smoothstep(0.0, 0.14, remaining)

func _elements(c: CanvasItem, fields: Array, t: float):
	var opacity := 1.0 - smoothstep(3, 16, fields.size()) * 0.44
	for f: Dictionary in fields:
		var p: Vector2 = f.pos
		var age: float = f.max_life - f.life
		var fade := smoothstep(0.0, 0.11, f.life) * opacity
		match f.kind:
			"flame":
				if f.evo:
					var crest := p + Vector2.from_angle(f.sweep) * minf(f.span * 0.37, 146.0)
					Parts.fit(c, "inferno_breath", crest, 118.0, t * 2.4, f.sweep - 0.42, Color(Color.WHITE, fade * smoothstep(0.0, 0.11, age)))
			"pillar":
				# 火星由喷发粒子负责，保留能看清断层和抛石的空隙。
				if shot_bounds.has_point(p):
					Motion.draw_slate(c, f, age, fade)
			"bubble":
				p.y -= lift(f.target, t)
				var phase := t + float(f.target.uid)
				Parts.fit(c, "jelly" if f.evo else "prison", p, f.size * 2.44, phase, sin(phase * 3.3) * 0.31, Color(Color.WHITE, fade))

static func _cut(c: CanvasItem, sl: Dictionary, u: float, alpha: float):
	# 两片刀刃共用实际攻击起点，残影跟随合拢轨迹以强化金属挥砍重量感。
	var r := float(sl.radius)
	var theta := float(sl.angle)
	var evo_cut: bool = str(sl.art) != "cleave"
	var closing := smoothstep(0.0, 0.48, u)
	var open := lerpf(float(sl.arc) * 0.49, -0.11, closing) + smoothstep(0.58, 1.0, u) * 0.27
	var trail_open := lerpf(float(sl.arc) * 0.56, 0.04, smoothstep(0.0, 0.58, u)) + smoothstep(0.62, 1.0, u) * 0.22
	var blade_sz := Vector2(1.03, 0.43) * r * (1.0 - 0.42 * smoothstep(0.51, 1.0, u))
	var origin: Vector2 = sl.pos
	var blade_tex := Folio.texture("mandible" if not evo_cut else "scythe")
	var ghost_col := Color(1.0, 0.34, 0.40, alpha * 0.40) if evo_cut else Color(1.0, 0.78, 0.40, alpha * 0.32)
	var main_col := Color(1.0, 0.96, 0.92, alpha)
	for side: int in [-1, 1]:
		if u < 0.72:
			c.draw_set_transform(origin, theta + trail_open * float(side), Vector2(1, -side))
			c.draw_texture_rect(blade_tex, Rect2(-blade_sz * Vector2(0.13, 0.62), blade_sz * 1.03), false, ghost_col)
		c.draw_set_transform(origin, theta + open * float(side), Vector2(1, -side))
		c.draw_texture_rect(blade_tex, Rect2(-blade_sz * Vector2(0.13, 0.62), blade_sz), false, main_col)
	c.draw_set_transform(Vector2.ZERO)
	if u > 0.10:
		var slash_col := Color(1.0, 0.52, 0.54, alpha * 0.84) if evo_cut else Color(1.0, 0.92, 0.74, alpha * 0.80)
		Cels.once(c, Cels.SLASH, (u - 0.10) / 0.90, origin + Vector2.from_angle(theta) * r * 0.63, Vector2(1.28, 0.68) * r, theta + closing * 0.47, slash_col)

func draw_weapons(c: CanvasItem, run, t: float):
	var w = run.weapons
	var density := shot_density(w)
	_guards(c, run.centipede, t)
	_deployments(c, w, t)
	_elements(c, w.elements.fields, t)
	_beams(c, w.beams, t)
	_bursts(c, w.bursts)
	for sl: Dictionary in w.slash_arcs:
		var u := _progress(sl)
		var alpha := (1.0 - smoothstep(0.67, 1.0, u)) * (1.0 - 0.39 * crowding)
		if sl.art == "cleave":
			alpha *= 0.81
		_cut(c, sl, u, alpha)
	for p: Dictionary in w.projectiles:
		if shot_bounds.has_point(p.pos):
			_shot(c, p, t, density)
	_bursts(c, w.sparks)
	_reset(c)
