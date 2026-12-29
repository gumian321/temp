extends RefCounted

const ASSET_FOLDER = "CatGunnerPreview"
const PROJECT_MANIFEST = "res://data/cat_gunner_feedback.json"
const PROJECT_ATLAS = preload("res://assets/cat_gunner/feedback.png")
const IMPACT_SCALE = 2.5
const FRAME_COUNTS = {"smoke": 4, "bullet": 1, "muzzle": 1, "glow": 1,
	"fireball": 9, "blast": 9, "ring": 1, "flare": 1, "damage": 10, "critical": 10}

var atlas: Texture2D
var frames: Dictionary = {}

func is_loaded() -> bool:
	return atlas != null

func load_project() -> bool:
	return _load_atlas(PROJECT_MANIFEST, PROJECT_ATLAS)

func load_from(directory: String) -> bool:
	var manifest = directory.path_join("feedback.json")
	var image_path = directory.path_join("feedback.png")
	if not FileAccess.file_exists(manifest) or not FileAccess.file_exists(image_path): return false
	var image = Image.load_from_file(image_path)
	if image == null or image.is_empty(): return false
	return _load_atlas(manifest, ImageTexture.create_from_image(image))

func _load_atlas(manifest: String, texture: Texture2D) -> bool:
	if not FileAccess.file_exists(manifest): return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(manifest))
	if not data is Dictionary or not data.get("regions") is Dictionary: return false
	var regions = {}
	var bounds = Rect2(Vector2.ZERO, texture.get_size())
	for key in FRAME_COUNTS:
		var rows = data.regions.get(key)
		if not rows is Array or rows.size() != FRAME_COUNTS[key]: return false
		var cells: Array[Rect2] = []
		for row in rows:
			if not row is Array or row.size() != 4: return false
			if not row.all(func(value): return value is float or value is int): return false
			var cell = Rect2(row[0], row[1], row[2], row[3])
			if not cell.has_area() or not bounds.encloses(cell): return false
			cells.append(cell)
		regions[key] = cells
	atlas = texture
	frames = regions
	return true

func stamp(canvas, key: String, frame: int, at: Vector2, size: Vector2, angle: float, tint: Color):
	if is_zero_approx(angle):
		_stamp_rect(canvas, key, frame, at, size, tint)
		return
	canvas.draw_set_transform(at, angle)
	_stamp_rect(canvas, key, frame, Vector2.ZERO, size, tint)
	canvas.draw_set_transform(Vector2.ZERO)

func _stamp_rect(canvas, key: String, frame: int, at: Vector2, size: Vector2, tint: Color):
	canvas.draw_texture_rect_region(atlas, Rect2(at - size * .5, size), frames[key][frame], tint)

func paint_smoke(canvas, puffs: Array, visible_world: Rect2, elapsed: float, zoom: float):
	for puff in puffs:
		if not visible_world.has_point(puff.pos): continue
		var age = clampf((elapsed - puff.born) / puff.life, 0.0, 1.0)
		var at: Vector2 = canvas.world(puff.pos + puff.drift * age)
		var size = Vector2.ONE * puff.size * lerpf(.70, 1.62, age) * zoom
		var fade = puff.opacity * (1.0 - age) * (1.0 - age * .45)
		_stamp_rect(canvas, "smoke", puff.frame, at, size, Color(.92, .94, 1.0, fade))

func paint_shot(canvas, shot: Dictionary, elapsed: float, zoom: float):
	zoom *= float(shot.get("visual_scale", 1.0))
	canvas.draw_set_transform(canvas.world(shot.pos), Vector2(shot.velocity).angle())
	match shot.visual:
		"acid", "spore", "prism_spore":
			var frame = posmod(floori(elapsed * 18.0 + shot.travel * .04), 9)
			var tint = Color("a8ec8c") if shot.visual == "acid" else Color("e4b5ff")
			_stamp_rect(canvas, "fireball", frame, Vector2.ZERO, Vector2(34, 30) * zoom, tint)
		"arc", "prism_arc":
			_stamp_rect(canvas, "glow", 0, Vector2.ZERO, Vector2(35, 25) * zoom, Color("82e5ff"))
			_stamp_rect(canvas, "bullet", 0, Vector2.ZERO, Vector2(23, 16) * zoom, Color("c5f9ff"))
		"thorn", "echo":
			_stamp_rect(canvas, "glow", 0, Vector2.ZERO, Vector2(31, 24) * zoom, Color("ffe1a5"))
			_stamp_rect(canvas, "bullet", 0, Vector2.ZERO, Vector2(17, 13) * zoom, Color("fff2d4"))
		"core":
			var stage = int(shot.get("head_stage", 0))
			var scale = 1.0 if shot.has("visual_scale") else 1.0 + stage * .17
			var tint = Color("ffc767").lerp(Color("fff6d8"), .78 - stage * .16)
			if stage >= 1:
				_stamp_rect(canvas, "glow", 0, Vector2.ZERO, Vector2(46, 25) * zoom * scale, Color(tint, .9))
			_stamp_rect(canvas, "bullet", 0, Vector2.ZERO, Vector2(29, 16) * zoom * scale, tint.lerp(Color.WHITE, .34))
		_:
			_stamp_rect(canvas, "bullet", 0, Vector2.ZERO, Vector2(28, 17) * zoom, Color("fff3d9"))
	canvas.draw_set_transform(Vector2.ZERO)

func paint_impact(canvas, effect: Dictionary, zoom: float, scale: float = IMPACT_SCALE, fade_factor: float = 1.0, compact: bool = false):
	var age = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var frame = mini(frames.blast.size() - 1, floori(age * frames.blast.size()))
	var hot: Color = effect.color.lerp(Color("fff5d8"), .53)
	var at: Vector2 = canvas.world(effect.pos)
	if compact:
		var reach = minf(46.0, effect.radius) * zoom
		var drift = Vector2.from_angle(effect.angle) * age * reach * .26
		stamp(canvas, "blast", frame, at + drift, Vector2.ONE * reach * lerpf(.76, 1.0, age),
			effect.angle, Color(hot, (1.0 - smoothstep(.30, 1.0, age)) * fade_factor))
		return
	var radius: float = effect.radius * zoom * scale
	var size = radius * lerpf(.96, 2.02, ease(age, .48))
	var opacity = (1.0 - smoothstep(.68, 1.0, age)) * fade_factor
	var plume = mini(frames.fireball.size() - 1, floori(age * frames.fireball.size()))
	var heat = opacity * lerpf(.95, .18, age)
	stamp(canvas, "fireball", plume, at, Vector2.ONE * radius * lerpf(1.0, 1.76, age),
		effect.angle + .45, Color(effect.color, heat))
	stamp(canvas, "blast", frame, at, Vector2.ONE * size, effect.angle, Color(hot, opacity))
	if age < .32:
		var flash = 1.0 - age / .32
		stamp(canvas, "flare", 0, at, Vector2.ONE * radius * 1.58, effect.angle, Color("fff9dc", flash * .84 * fade_factor))
	if effect.radius > 55.0:
		# The fire streak has transparent edges even when rotated and enlarged.
		for i in 3:
			var direction = Vector2.from_angle(effect.angle + (i - 1) * 1.32)
			stamp(canvas, "muzzle", 0, at + direction * radius * age * .72,
				Vector2(.83, .34) * radius, direction.angle(), Color(hot, (1.0 - age) * .96 * fade_factor))

func paint_effect(canvas, effect: Dictionary, visible_world: Rect2, zoom: float, impact_scale: float = 1.0, compact: bool = false) -> bool:
	var kind: String = effect.kind
	if kind not in ["cat_muzzle", "cat_hit", "cat_blast"]: return false
	if not visible_world.has_point(effect.pos): return true
	var fade = clampf(effect.life / effect.total, 0.0, 1.0)
	var at: Vector2 = canvas.world(effect.pos)
	var size = effect.radius * zoom
	match kind:
		"cat_muzzle":
			var angle = Vector2(effect.pos).angle_to_point(effect.end)
			stamp(canvas, "glow", 0, at, Vector2.ONE * size * 2.5, 0.0, Color(effect.color, fade))
			stamp(canvas, "muzzle", 0, at + Vector2.from_angle(angle) * size * .35,
				Vector2(size * 2.6, size * 1.25), angle, Color(effect.color, fade))
		"cat_hit":
			stamp(canvas, "flare", 0, at, Vector2.ONE * size * (1.0 + fade), 0.0, Color(effect.color, fade))
		"cat_blast":
			var frame = mini(8, floori((1.0 - fade) * 9.0))
			var extent = minf(128.0 * zoom, size * lerpf(1.3, 1.0, fade)) if compact else size * impact_scale * (1.15 + (1.0 - fade) * .95)
			stamp(canvas, "blast", frame, at, Vector2.ONE * extent, 0.0, Color(effect.color, minf(1.0, fade * 2.3)))
			if not compact: stamp(canvas, "glow", 0, at, Vector2.ONE * size * impact_scale, 0.0, Color(effect.color, fade * .75))
	return true

func paint_number(canvas, number: Dictionary, center: Vector2, age: float, alpha: float):
	var key = "critical" if number.critical else "damage"
	var size = (34.0 if number.critical else (19.0 if number.family == "dot" else 25.0)) * (1.0 + .16 * maxf(0.0, 1.0 - age * 5.0))
	var amount = str(maxi(1, roundi(number.value)))
	var advance = size * .73
	var start = center - Vector2((amount.length() - 1) * advance * .5, 0.0)
	for i in amount.length():
		_stamp_rect(canvas, key, amount.unicode_at(i) - 48, start + Vector2(advance * i, 0.0),
			Vector2.ONE * size, Color(1, 1, 1, alpha))
