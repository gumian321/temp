extends RefCounted
## Analytic poses for a single atlas batch. All pieces have their own pivot and path.
const Art = preload("res://scripts/combat_art.gd")
const SHELL_FAMILIES = ["nuke", "mine", "flak"]
const SHELL_KEYS = ["left_shell", "right_shell", "shell_chip"]
# Trace the two lips and loose chip of the cracked egg in combat_fx.png.
const LEFT_SHELL = [Vector2(959, 477), Vector2(963, 421), Vector2(988, 374),
	Vector2(1008, 385), Vector2(1019, 424), Vector2(1040, 451), Vector2(1069, 469),
	Vector2(1071, 519), Vector2(1096, 584), Vector2(1042, 578), Vector2(995, 554)]
const RIGHT_SHELL = [Vector2(1105, 429), Vector2(1130, 391), Vector2(1154, 366),
	Vector2(1190, 369), Vector2(1219, 393), Vector2(1235, 440), Vector2(1233, 500),
	Vector2(1208, 548), Vector2(1170, 573), Vector2(1182, 524), Vector2(1170, 487),
	Vector2(1184, 446), Vector2(1165, 423), Vector2(1145, 443), Vector2(1121, 444)]
const SHELL_CHIP = [Vector2(1003, 572), Vector2(1020, 567), Vector2(1059, 583),
	Vector2(1061, 595), Vector2(1044, 609), Vector2(1019, 606)]
const SAP_DROP = [Vector2(811, 432), Vector2(827, 428), Vector2(840, 439),
	Vector2(837, 457), Vector2(819, 480), Vector2(804, 482), Vector2(795, 467),
	Vector2(798, 450)]
static var pieces: Dictionary = {}

class PoseBatch extends RefCounted:
	var cutouts: Dictionary
	var indices := PackedInt32Array()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var streamed:Dictionary={}

	func _init(source: Dictionary,canvas=null):
		cutouts = source
		if canvas!=null and canvas.has_method("begin_blast_burst"):streamed=canvas.begin_blast_burst(source)

	func place(key: String, at: Vector2, extent: Vector2, angle: float, tint: Color):
		if tint.a <= 0.001:
			return
		if not streamed.is_empty():
			streamed.stream.place(streamed.group,key,at,extent,angle,tint)
			return
		var piece: Array = cutouts[key]
		var first := points.size()
		var pose := Transform2D(angle, extent, 0.0, at)
		for local in piece[0]:
			points.append(pose * local)
			colors.append(tint)
		for index in piece[1]:
			indices.append(first + index)
		uvs.append_array(piece[2])

	func submit(canvas):
		if not streamed.is_empty():
			if streamed.group.count>0:canvas.draw_multimesh(streamed.group.instances,Art.SHEETS.combat_fx)
			return
		if not indices.is_empty():
			# Keep overlapping translucent bursts in their original paint order.
			Art.flush_ordered(canvas)
			Art.submit(canvas, indices, points, colors, uvs, Art.SHEETS.combat_fx)
			Art.flush_ordered(canvas)

static func prepare():
	if not pieces.is_empty():
		return
	for key in ["haze", "glint", "streak", "shard"]:
		var rect := Art.texture(key).region
		add_cutout(key, [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)])
	add_cutout("left_shell", LEFT_SHELL)
	add_cutout("right_shell", RIGHT_SHELL)
	add_cutout("shell_chip", SHELL_CHIP)
	add_cutout("sap", SAP_DROP)

static func add_cutout(key: String, outline: Array):
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	var local := PackedVector2Array()
	var uv := PackedVector2Array()
	var atlas_size: Vector2 = Art.SHEETS.combat_fx.get_size()
	for point in outline:
		local.append((point - bounds.get_center()) / bounds.size)
		uv.append(point / atlas_size)
	pieces[key] = [local, Geometry2D.triangulate_polygon(local), uv]

static func paint(canvas, at: Vector2, effect: Dictionary, progress: float, zoom: float, pigment: Color, detailed: bool):
	prepare()
	var local_egg: bool = effect.kind == "egg_burst"
	var family := str(effect.get("fx_family", "impact"))
	var shell := local_egg or family in SHELL_FAMILIES
	var heavy := family == "nuke" and not local_egg
	var friendly := bool(effect.get("friendly", true))
	var reach := maxf(12.0, clampf(float(effect.radius), 16.0, 155.0) * zoom)
	var scale := clampf(reach * 0.28, 8.0, 30.0 * maxf(zoom, 0.55))
	var origin := Vector2(effect.position)
	var seed := origin.x * 0.037 + origin.y * 0.061
	var heading := Vector2(effect.get("direction", Vector2.RIGHT)).angle() if local_egg else seed
	var ink := Color.WHITE if friendly else Color("ff9bb4")
	var hot := pigment.lerp(Color("fff0c9"), 0.54)
	var batch := PoseBatch.new(pieces,canvas)

	# The dark plume rolls out after ignition. The individual lobes drift and
	# dissipate at different rates, leaving gaps between them.
	if not local_egg:
		for i in (5 if heavy else 3) if detailed else 1:
			var age := clampf((progress - 0.10 - i * 0.035) / 0.78, 0.0, 1.0)
			var axis := Vector2.from_angle(seed + i * 2.4 + age * 0.32)
			var center := at + axis * reach * (0.13 + 0.37 * age) + Vector2.UP * reach * age * 0.14
			var size := scale * (2.25 + 0.44 * sin(seed + i))
			batch.place("haze", center, Vector2(size * 1.16, size), seed - age + i,
				Color(Color("46362f"), sin(PI * age) * (0.42 if heavy else 0.33)))

	# A short white-hot opening and successive pressure jets. The jets elongate
	# along their motion, separate from the centre and burn out before the chips.
	var flash := 1.0 - smoothstep(0.025, 0.20, progress)
	batch.place("haze", at, Vector2.ONE * scale * (2.9 if heavy else 2.35), seed,
		Color(pigment, flash * 0.85))
	var jets := 7 if heavy else (4 if local_egg else 5)
	for i in jets if detailed else 1:
		var age := (progress - i * 0.009) / 0.33
		if age < 0.0 or age >= 1.0:
			continue
		var angle := heading + TAU * i / jets + sin(seed + i * 4.1) * 0.35
		var speed := 0.62 + 0.29 * sin(seed + i * 2.6) ** 2
		var axis := Vector2.from_angle(angle)
		var center := at + axis * reach * (0.08 + speed * age)
		var length := scale * (0.85 + sin(PI * age) * 1.30)
		if detailed:
			batch.place("haze", center - axis * length * 0.28, Vector2(length, length * 0.52), angle,
				Color(pigment.lerp(hot, 0.75 - age * 0.65), (1.0 - age) ** 2.0 * 0.88))
		batch.place("streak", center, Vector2(length, length * 0.38), angle,
			Color(hot, (1.0 - age) ** 1.4))
	batch.place("glint", at, Vector2.ONE * scale * 2.65, heading, Color(hot.lerp(Color.WHITE, 0.40), flash))

	# Chips start close to the rupture. Drag, sideways drift, staggered launch,
	# and an edge-on turn keep the contours from moving as a single image.
	var chips := 8 if heavy else (4 if local_egg else 5)
	for i in chips if detailed else 3:
		var age := (progress - 0.025 - i * 0.012) / (0.66 + 0.03 * i)
		if age < 0.0 or age >= 1.0:
			continue
		var angle := heading + PI + i * 2.40 + sin(seed + i) * 0.36
		var axis := Vector2.from_angle(angle)
		var drift := sin(seed + i * 3.1)
		var travel := 1.0 - (1.0 - age) ** 2.4
		var center := at + axis * (scale * 0.21 + reach * (0.58 + 0.27 * drift) * travel)
		center += axis.orthogonal() * reach * drift * age * 0.18 + Vector2.DOWN * reach * age * age * 0.17
		var size := scale * (1.0 + 0.31 * drift) * (0.72 if i > 2 else 1.0)
		var turn := age * (2.6 + 1.1 * drift)
		var extent := Vector2(size * (0.30 + 0.70 * absf(cos(turn))), size)
		var tint := ink if shell else ink.lerp(Color("bfb09a"), 0.55)
		tint.a = 1.0 - smoothstep(0.44, 1.0, age)
		var key: String = SHELL_KEYS[i] if shell and i < SHELL_KEYS.size() else "shard"
		batch.place(key, center, extent, angle + turn, tint)

	# Tiny hot sap and embers outrun the heavy pieces and dim individually.
	var sparks := 12 if heavy else (5 if local_egg else 8)
	for i in sparks if detailed else 2:
		var age := (progress - 0.025 - i * 0.009) / (0.60 + 0.026 * i)
		if age < 0.0 or age >= 1.0:
			continue
		var angle := heading + i * 2.39996 + sin(seed + i * 5.3) * 0.4
		var axis := Vector2.from_angle(angle)
		var speed := 0.49 + 0.53 * sin(seed + i * 4.3) ** 2
		var center := at + axis * reach * speed * (1.0 - (1.0 - age) ** 2.8)
		center += Vector2.DOWN * reach * age * age * (0.10 + speed * 0.08)
		var size := maxf(2.4, scale * (0.15 + 0.10 * speed)) * (1.0 - age * 0.48)
		var tint := hot.lerp(pigment, age)
		tint.a = (1.0 - age) ** 1.4
		batch.place("sap" if shell and friendly else "glint", center,
			Vector2(size * (1.65 - age * 0.65), size), angle, tint)
	batch.submit(canvas)

