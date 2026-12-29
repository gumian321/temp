extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Clips = preload("res://scripts/rogue/rogue_elemental_art.gd")
const Mechanics = preload("res://scripts/rogue/rogue_branch_weapons.gd")
const MotionArt = preload("res://scripts/rogue/rogue_motion_art.gd")
const Trajectory = preload("res://scripts/rogue/rogue_trajectory.gd")
const ATLAS = preload("res://assets/ironjaw_elemental/branch_effects.png")

const FRAME = 128
const ROW_LENGTH = [7, 7, 4, 6, 8, 5, 4, 8]
const HIT_ROWS = {"earth": 1, "holy": 4, "undead": 6}
const SHOT_ROWS = {"stone_roller": Vector2i(0, 8), "shade_nest": Vector2i(4, 11)}
const TAIL_ROWS = {"stone_roller": Vector2i(3, 8), "shade_nest": Vector2i(1, 11)}
const GOLD = Color("fff2bd")
const BONE = Color("dababf")
const DUST = Color("e3ba83")

static var frames: Dictionary = {}

static func paint_effect(canvas, effect: Dictionary, bounds: Rect2) -> bool:
	if effect.kind != "branch_weapon": return false
	var at: Vector2 = effect.pos
	var end: Vector2 = effect.end
	var radius: float = effect.radius
	if not bounds.intersects(Rect2(at, Vector2.ZERO).expand(end).grow(radius + 260.0)): return true
	var progress = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var fade = 1.0 - smoothstep(.41, 1.0, progress)
	var scale: float = 1.0 + (effect.rank - 1) * .11
	var heading = at.angle_to_point(end) if not at.is_equal_approx(end) else at.x * .024 + at.y * .014
	var extent = radius * lerpf(1.31, 1.92, progress)
	match effect.shape:
		"spike":
			var height = radius * (1.23 + scale * .55)
			canvas.sprite(_frame(1, progress), at, Vector2(1.76, 1.0) * radius, heading, Color(DUST, fade * .68))
			canvas.sprite(_frame(0, .13 + progress * .87), at + Vector2.UP * height * .37,
				Vector2(radius * 1.39, height), 0.0, Color(Color.WHITE, fade))
		"rock", "pit":
			var time = 1.0 - progress if effect.shape == "pit" else progress
			canvas.sprite(_frame(1, time), at, Vector2(extent, extent * .86), heading, Color(DUST, fade))
		"guard_raise", "guard_block", "guard_shatter", "guard_thump", "guard_wave":
			MotionArt.shield_hit(canvas, effect, progress)
		"gust":
			MotionArt.gust(canvas, at, radius, progress, heading, effect.rank)
		"wake", "crosswind":
			MotionArt.wind_route(canvas, effect, progress)
		"sun_aim", "sun":
			MotionArt.sun(canvas, effect, progress)
		"holy", "halo":
			canvas.sprite(_frame(4, progress), at, Vector2.ONE * extent, heading, Color(GOLD, fade))
		"ray":
			_line(canvas, effect.path, _frame(5, progress), radius * 2.50, Color(GOLD, fade * .80))
			_line(canvas, effect.path, _tile(0, 10), radius * .89, Color(GOLD, fade))
			for i in range(1, effect.path.size()):
				canvas.sprite(_frame(4, progress * .56), effect.path[i], Vector2.ONE * radius * 2.21, heading, Color(GOLD, fade))
		"hook", "chain":
			_line(canvas, effect.path, _tile(1, 11), radius * (1.54 if effect.shape == "hook" else .95), Color(BONE, fade))
			if effect.shape == "hook":
				var axis = _last_direction(effect.path)
				var tip = end - axis * radius * progress * 1.1
				canvas.sprite(_tile(0, 11), tip, Vector2(2.95, 1.36) * radius, axis.angle(), Color(BONE, fade))
		"bone":
			canvas.sprite(_frame(7, progress), at, Vector2(extent, extent * .87), heading, Color(BONE, fade * .90))
			canvas.sprite(_frame(6, progress), at, Vector2(extent * .83, extent), heading + .92, Color(BONE, fade))
	return true

static func paint_fields(canvas, run, bounds: Rect2, draw_shale_pits := true, draw_basalt_guard := true,
		draw_roving_eye := true, draw_sentry_pods := true):
	var fields := []
	for system in run.branch_systems(): fields.append_array(system.fields)
	for field in fields:
		if field.has("pod") and (not draw_sentry_pods or run.elapsed < field.pod.landed_at or field.charges == 0): continue
		if not draw_shale_pits and field.id == "shale_pit": continue
		if not draw_basalt_guard and field.id == "basalt_guard": continue
		if not draw_roving_eye and field.id == "roving_eye": continue
		if not bounds.grow(minf(230.0, field.radius + 30.0)).has_point(field.pos): continue
		var at: Vector2 = field.pos
		var heading: float = Vector2(field.axis).angle()
		var t: float = run.elapsed - field.born
		var fade: float = minf(1.0, field.left * 4.8)
		var size: float = 46.0 + field.rank * 9.0
		match field.id:
			"basalt_guard":
				MotionArt.shield(canvas, field, t, fade, run.elapsed)
			"shale_pit":
				var reach: float = field.radius
				canvas.sprite(_tile(2, 8), at, Vector2(1.78, 1.38) * reach, heading, Color("957052", fade * .81))
				canvas.sprite(_loop(1, t * 10.0), at, Vector2.ONE * reach * 1.23, heading - t, Color(DUST, fade * .42))
			"roving_eye":
				MotionArt.vortex(canvas, field, t, fade)
			"vigil_mine":
				var pulse = sin(t * 8.5) * .18 + .82
				canvas.sprite(_tile(2, 10), at, Vector2.ONE * size * .71, heading, Color(GOLD, fade))
				canvas.sprite(_loop(4, t * 9.0), at, Vector2.ONE * size * pulse * 1.12, heading, Color(GOLD, fade * .75))
			"sanctuary":
				if field.has("escort_wings") and run.convoy_attacks: continue
				var radius: float = field.radius
				canvas.sprite(_tile(1, 10), at, Vector2(1.68, 1.40) * radius, heading, Color(GOLD, fade * .48))
				canvas.sprite(_tile(4, 10), at, Vector2(1.78, 1.52) * radius, heading + t * .60, Color(GOLD, fade * .56))
			"halochakram":
				for point in Mechanics.orbit_points(run, field):
					canvas.sprite(_tile(3, 10), point, Vector2(size * 1.17, size * .82), point.angle_to_point(at) + PI * .5, Color(GOLD, fade))
			"shade_nest":
				canvas.sprite(_tile(2, 11), at, Vector2(size, size * .92), heading - PI * .5, Color(BONE, fade))
			"ossuary_mark":
				canvas.sprite(_tile(3, 11), at + Vector2.UP * 19.0, Vector2.ONE * size * .57,
					t * -1.1, Color(BONE, fade * .83))
			"rattle_chain":
				_line(canvas, field.path, _tile(1, 11), 12.0 + field.rank * 2.0, Color(BONE, fade * .54))
				for point in field.path:
					canvas.sprite(_tile(3, 11), point, Vector2.ONE * size * .55, heading, Color(BONE, fade))

static func paint_shot(canvas, shot: Dictionary, clock: float) -> bool:
	if shot.visual != "hook_gust" and not SHOT_ROWS.has(shot.visual): return false
	paint_tail(canvas, shot, Trajectory.trail_points(shot), 1.0)
	var scale: float = shot.visual_scale
	var direction = Vector2(shot.velocity).angle()
	if shot.visual == "hook_gust":
		canvas.sprite(MotionArt.texture(MotionArt.Sprite.AIRFLOW), shot.pos, Vector2(73, 35) * scale,
			direction + sin((clock - shot.born) * 25.0) * .08, Color(MotionArt.AIR, .92))
		return true
	var row: Vector2i = SHOT_ROWS[shot.visual]
	if shot.visual == "stone_roller":
		var diameter: float = shot.hit_radius * 2.10
		canvas.sprite(_tile(row.x, row.y), shot.pos, Vector2.ONE * diameter,
			shot.travel / (diameter * .5), Color.WHITE)
	else:
		var angle = direction + sin((clock - shot.born) * 23.0) * .036
		canvas.sprite(_tile(row.x, row.y), shot.pos, Vector2(49, 31) * scale, angle)
	return true

static func paint_tail(canvas, shot: Dictionary, path: PackedVector2Array, fade: float) -> bool:
	if shot.visual == "hook_gust":
		MotionArt.ribbon(canvas, MotionArt.texture(MotionArt.Sprite.AIRFLOW), path,
			Vector2(44, 21) * float(shot.visual_scale), Color(MotionArt.AIR, fade * .68), true, true)
		return true
	if not TAIL_ROWS.has(shot.visual): return false
	var row: Vector2i = TAIL_ROWS[shot.visual]
	var color: Color = Catalog.ELEMENT_COLORS[Catalog.attack_element(shot.visual)]
	var scale: float = shot.get("visual_scale", 1.0)
	Clips.paint_path(canvas, _tile(row.x, row.y), path, Vector2(34, 13) * scale, Color(color, fade * .65))
	return true

static func paint_impact(canvas, effect: Dictionary, opacity: float) -> bool:
	var id: String = effect.get("source_weapon", "")
	if not id in Catalog.BRANCH_ACTIVES and not Catalog.LINKS.get(id, {}).has("branch"): return false
	var element = Catalog.attack_element(id)
	var t = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var extent: float = effect.radius * (1.17 + t * .57)
	if element == "wind":
		canvas.sprite(MotionArt.texture(MotionArt.Sprite.AIRFLOW), effect.pos, Vector2(1.1, .57) * extent,
			effect.angle, Color(MotionArt.AIR, opacity * .60 * (1.0 - t * t)))
		return true
	var row: int = HIT_ROWS[element]
	var color: Color = Catalog.ELEMENT_COLORS[element]
	canvas.sprite(_frame(row, t * .84), effect.pos, Vector2(extent, extent * .84), effect.angle, Color(color, opacity * (1.0 - t * t)))
	return true

static func _line(canvas, path: PackedVector2Array, texture: Texture2D, width: float, tint: Color):
	Clips.paint_path(canvas, texture, path, Vector2(width, width * .73), tint, false)

static func _last_direction(path: PackedVector2Array) -> Vector2:
	return path[-2].direction_to(path[-1]) if path.size() > 1 else Vector2.RIGHT

static func _frame(row: int, progress: float) -> AtlasTexture:
	return _tile(mini(ROW_LENGTH[row] - 1, floori(clampf(progress, 0.0, 1.0) * ROW_LENGTH[row])), row)

static func _loop(row: int, phase: float) -> AtlasTexture:
	return _tile(posmod(floori(phase), ROW_LENGTH[row]), row)

static func _tile(column: int, row: int) -> AtlasTexture:
	var key = Vector2i(column, row)
	if not frames.has(key):
		var frame = AtlasTexture.new()
		frame.atlas = ATLAS
		frame.region = Rect2(column * FRAME, row * FRAME, FRAME, FRAME)
		frame.filter_clip = true
		frames[key] = frame
	return frames[key]
