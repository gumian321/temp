extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const MotionArt = preload("res://scripts/rogue/rogue_motion_art.gd")
const Trajectory = preload("res://scripts/rogue/rogue_trajectory.gd")
const FIRE = preload("res://assets/ironjaw_elemental/fire_vfx.png")
const WATER = preload("res://assets/ironjaw_elemental/water_vfx.png")
const NORMAL_FLAGELLUM = preload("res://assets/ironjaw_elemental/flagellum.png")
const GEL_FLAGELLUM = preload("res://assets/ironjaw_elemental/gel_ribbon.png")
const CHARGED_FLAGELLUM = preload("res://assets/ironjaw_elemental/flagellum_charged.png")
const FLAGELLUM_SOCKET = preload("res://assets/ironjaw_elemental/flagellum_socket.png")
const SPLASHES = preload("res://assets/ironjaw_elemental/splash_frames.png")
const LIQUID = preload("res://assets/ironjaw_elemental/liquid_stamps.png")

const CELL = 160
const FIRE_WEAPONS = ["ember_helix", "cinder_ray", "flare_claw", "magma_lob"]
const WATER_WEAPONS = ["tide_sickle", "pressure_wave", "gel_lash", "gel_glob"]
const PROJECTILES = ["ember_helix", "magma_lob", "tide_sickle", "pressure_wave", "gel_glob"]
const AMBER = Color("ffc081")
const FOAM = Color("bcf6ed")
const SPRAY = Color("81cbd5")

const FIRE_CLIPS = {"ember": Vector2i(0, 4), "beam": Vector2i(1, 5),
	"eruption": Vector2i(4, 10), "flare": Vector2i(5, 7)}
const WATER_CLIPS = {"front": Vector2i(0, 5), "splash": Vector2i(2, 8),
	"lash": Vector2i(4, 4), "wake": Vector2i(5, 4)}
enum FireStill {MOLTEN_BOLT, PUDDLE, SMOKE, TRAIL, FILAMENT, SPATTER, EMBER, ASH, HOT_CORE, BEAM_CORE}
enum WaterStill {GEL, BUBBLE, SPLAT, TRAIL, STRAND, MIST, EDGE, FRONT}

static var tiles: Dictionary = {}

static func paint_shot(canvas, shot: Dictionary, clock: float) -> bool:
	if shot.visual not in PROJECTILES: return false
	var scale: float = shot.get("visual_scale", 1.0)
	var axis = Vector2(shot.velocity).normalized()
	var age: float = clock - shot.born
	var at: Vector2 = shot.pos
	if shot.visual != "magma_lob":
		paint_tail(canvas, shot, Trajectory.trail_points(shot), 1.0)
	match shot.visual:
		"ember_helix":
			var heat = AMBER if shot.get("outer", false) else Color.WHITE
			_sprite(canvas, _loop(FIRE, FIRE_CLIPS.ember, age * 23.0), at - axis * 10.0 * scale,
				Vector2(64, 34) * scale, axis.angle(), Color(heat, .94))
			var tip = FireStill.HOT_CORE if shot.visual_rank >= 3 else FireStill.EMBER
			_sprite(canvas, _still(FIRE, tip), at + axis * 2.0, Vector2(34, 25) * scale,
				axis.angle(), Color("ffe7b8"))
		"magma_lob":
			_paint_lob(canvas, shot, scale)
		"tide_sickle":
			MotionArt.sickle(canvas, shot, age, scale)
		"pressure_wave":
			_paint_front(canvas, shot, axis, age, scale)
		"gel_glob":
			MotionArt.glob(canvas, shot, clock, scale)
	return true

static func paint_tail(canvas, shot: Dictionary, path: PackedVector2Array, fade: float) -> bool:
	var scale: float = shot.get("visual_scale", 1.0)
	match shot.visual:
		"ember_helix":
			paint_path(canvas, _still(FIRE, FireStill.TRAIL), path, Vector2(34, 12) * scale, Color(AMBER, fade * .78))
		"tide_sickle":
			MotionArt.ribbon(canvas, MotionArt.texture(MotionArt.Sprite.AIRFLOW), path,
				Vector2(39, 10) * scale, Color("b0eff8", fade * .80), true, true)
		"gel_glob":
			MotionArt.ribbon(canvas, MotionArt.texture(MotionArt.Sprite.AIRFLOW), path,
				Vector2(31, 5) * scale, Color("78e9e6", fade * .61), true, true)
		"pressure_wave":
			pass
		_: return false
	return true

static func _paint_lob(canvas, shot: Dictionary, scale: float):
	var origin: Vector2 = shot.origin
	var goal: Vector2 = shot.goal
	var span = goal - origin
	var progress = clampf(float(shot.travel) / maxf(span.length(), 1.0), 0.0, 1.0)
	var peak: float = shot.lob_height
	var landing_tint = smoothstep(.24, .91, progress) * .30
	_sprite(canvas, _still(FIRE, FireStill.PUDDLE), goal, Vector2(1.7, 1.22) * shot.blast_radius,
		span.angle(), Color(AMBER, landing_tint))
	Art.stamp(canvas, "shadow", canvas.world(shot.pos), Vector2(41, 23) * canvas.zoom * scale, span.angle(), Color.WHITE)
	var path = PackedVector2Array()
	for i in range(8):
		var t = maxf(0.0, progress - float(i) * .038)
		path.append(origin.lerp(goal, t) + Vector2.UP * (4.0 * peak * t * (1.0 - t)))
	paint_path(canvas, _still(FIRE, FireStill.TRAIL), path, Vector2(38, 19) * scale, Color(AMBER, .78))
	var tangent = span + Vector2.UP * (4.0 * peak * (1.0 - 2.0 * progress))
	var angle = tangent.angle()
	_sprite(canvas, _loop(FIRE, FIRE_CLIPS.ember, progress * 7.0), path[0] - tangent.normalized() * 16.0 * scale,
		Vector2(76, 50) * scale, angle, Color(AMBER, .91))
	_sprite(canvas, _still(FIRE, FireStill.MOLTEN_BOLT), path[0], Vector2(39, 35) * scale, angle + progress * 4.0)

static func _paint_front(canvas, shot: Dictionary, axis: Vector2, age: float, scale: float):
	var extent = Vector2(62.0 + 17.0 * scale, float(shot.hit_radius) * 2.20)
	var echoed: bool = shot.get("echo", false)
	var heading = axis.angle()
	_sprite(canvas, _still(WATER, WaterStill.FRONT), shot.pos - axis * (16.0 + scale * 6.0),
		extent * Vector2(1.28, 1.05), heading, Color(SPRAY, .42 if echoed else .29))
	_sprite(canvas, _loop(WATER, WATER_CLIPS.front, age * 13.0), shot.pos, extent, heading,
		Color.WHITE if echoed else Color(FOAM, .92))
	if shot.visual_rank >= 3:
		var slide = sin(age * 13.0) * float(shot.hit_radius) * .16
		_sprite(canvas, _loop(WATER, WATER_CLIPS.wake, age * 17.0), shot.pos - axis * 6.0 + axis.orthogonal() * slide,
			extent * Vector2(1.22, .79), heading, Color(FOAM, .52))

static func paint_channels(canvas, run, visible: Rect2):
	for uid in run.elemental_channels:
		var id: String = run.weapon_owners.get(uid, {}).get("id", "")
		if id not in ["cinder_ray", "flare_claw"]: continue
		var channel: Dictionary = run.elemental_channels[uid]
		if not visible.grow(channel.reach).has_point(channel.origin): continue
		if id == "cinder_ray":
			_paint_beam(canvas, channel)
		elif channel.age < .11:
			var axis: Vector2 = channel.axis
			var t = smoothstep(0.0, .11, channel.age)
			_sprite(canvas, _frame(FIRE, FIRE_CLIPS.flare, t * .27), channel.origin + axis * 17.0,
				Vector2(42, 27) * (.60 + t * .46), axis.angle(), Color(AMBER, .84))

static func _paint_beam(canvas, channel: Dictionary):
	var start: Vector2 = channel.origin
	var end: Vector2 = channel.end
	var axis: Vector2 = channel.axis
	var charge = smoothstep(.0, .12, channel.age)
	var angle = axis.angle()
	var span = start.distance_to(end)
	var width: float = channel.width
	if channel.age < .12:
		_sprite(canvas, _frame(FIRE, FIRE_CLIPS.flare, charge * .34), start + axis * 11.0,
			Vector2.ONE * (24.0 + width * .93) * (.64 + charge * .48), angle, Color(AMBER, .93))
		_sprite(canvas, _still(FIRE, FireStill.BEAM_CORE), start.lerp(end, .5), Vector2(span, 3.5 + width * .17),
			angle, Color(AMBER, charge * .34))
		return
	if span < 2.0: return
	var fade = 1.0 - .45 * smoothstep(channel.until - .10, channel.until, channel.age)
	var tremor = sin(channel.age * 37.0)
	var middle = start.lerp(end, .5)
	_sprite(canvas, _still(FIRE, FireStill.FILAMENT), middle, Vector2(span, width * 2.26),
		angle, Color("eb8756", fade * .31))
	_sprite(canvas, _loop(FIRE, FIRE_CLIPS.beam, channel.age * 33.0), middle, Vector2(span, width * (1.34 + tremor * .17)),
		angle, Color(AMBER, fade * .77))
	_sprite(canvas, _still(FIRE, FireStill.BEAM_CORE), middle, Vector2(span, width * (.59 + tremor * .06)),
		angle, Color("fff0da", fade * .96))
	if channel.rank >= 3:
		var offset = axis.orthogonal() * width * (.34 + tremor * .11)
		_sprite(canvas, _loop(FIRE, FIRE_CLIPS.beam, channel.age * 26.0 + 2.0), middle + offset,
			Vector2(span * .98, width * .60), angle, Color("ffeac6", fade * .51))
	_sprite(canvas, _loop(FIRE, FIRE_CLIPS.flare, channel.age * 19.0), start + axis * 9.0,
		Vector2(1.9, 1.30) * (22.0 + width), angle, Color(AMBER, fade))
	_sprite(canvas, _loop(FIRE, FIRE_CLIPS.flare, channel.age * 24.0 + 2.0), end - axis * 7.0,
		Vector2(1.30, .82) * (19.0 + width), angle, Color(AMBER, fade * .75))

static func paint_flagellum(canvas, rig: Dictionary, visible: Rect2):
	if not visible.grow(400.0).has_point(rig.origin): return
	var path: PackedVector2Array = rig.path
	if path.size() < 2: return
	var extend: float = rig.extend
	var width: float = rig.width
	var texture: Texture2D = CHARGED_FLAGELLUM if rig.rank >= 3 else (GEL_FLAGELLUM if rig.rank == 2 else NORMAL_FLAGELLUM)
	var heading = path[0].angle_to_point(path[1])
	paint_path(canvas, texture, path, Vector2(2.38, 1.18) * width,
		Color.WHITE.lerp(Color("bef4eb"), extend * .70), false)
	_sprite(canvas, FLAGELLUM_SOCKET, path[0] + Vector2.from_angle(heading) * (11.0 + rig.rank * 2.0),
		Vector2(30, 21) * (1.0 + rig.rank * .12), heading)
	if extend > .44:
		var tangent = path[-2].angle_to_point(path[-1])
		_sprite(canvas, _still(WATER, WaterStill.BUBBLE), path[-1], Vector2(2.3, 1.42) * width,
			tangent, Color(FOAM, extend * .81))

static func paint_zone(canvas, zone: Dictionary):
	var time: float = zone.total - zone.life
	var fade = minf(1.0, zone.life * 2.4)
	var size = Vector2(2.18, 1.70) * float(zone.radius)
	var pulse = sin(time * 6.5) * .09 + .91
	_sprite(canvas, _still(FIRE, FireStill.PUDDLE), zone.pos, size, zone.angle, Color(1.0, .84, .73, fade * .93))
	_sprite(canvas, _still(FIRE, FireStill.SPATTER), zone.pos, size * .76, zone.angle + .62,
		Color("df7c48", fade * pulse * (.61 if zone.rank == 4 else .45)))
	var drift = Vector2.from_angle(zone.angle + .73) * float(zone.radius) * .19
	_sprite(canvas, _still(FIRE, FireStill.SMOKE), zone.pos + drift + Vector2.UP * (7.0 + 7.0 * pulse), size * .59, zone.angle - time * .40,
		Color("e9785c", fade * .48))

static func paint_impact(canvas, hit: Dictionary, opacity: float) -> bool:
	var source: String = hit.get("source_weapon", "")
	var hot = source in FIRE_WEAPONS
	if not hot and source not in WATER_WEAPONS: return false
	var t = 1.0 - clampf(hit.life / hit.total, 0.0, 1.0)
	var fade = (1.0 - smoothstep(.30, 1.0, t)) * opacity
	var heading = Vector2.from_angle(hit.angle)
	var size: float = hit.radius * lerpf(.73, 1.19, t)
	if source in ["gel_glob", "tide_sickle"]:
		var drop = _tile(LIQUID, 0, 0, 96) if source == "gel_glob" else MotionArt.texture(MotionArt.Sprite.AIRFLOW)
		_sprite(canvas, drop, Vector2(hit.pos) + heading * size * .11, Vector2(1.20, .65) * size,
			hit.angle, Color(FOAM, fade * .74))
		return true
	var stamp = _frame(FIRE, FIRE_CLIPS.flare, t * .83) if hot else _frame(WATER, WATER_CLIPS.lash, t * .95)
	_sprite(canvas, stamp, Vector2(hit.pos) + heading * size * .14, Vector2(1.30, 1.02) * size, hit.angle,
		Color(AMBER if hot else FOAM, fade))
	return true

static func paint_effect(canvas, effect: Dictionary, visible: Rect2) -> bool:
	var kind: String = effect.kind
	var source: String = effect.get("source_weapon", "")
	var muzzle = kind == "weapon_muzzle" and (source in FIRE_WEAPONS or source in WATER_WEAPONS)
	var blade = effect.has("arc") and kind in ["elemental_claw", "cleave_sweep", "cleave_cross"]
	if not blade and not muzzle and kind not in ["elemental_splash", "acid_splash", "flagellum_snap"]: return false
	if not visible.grow(effect.radius).has_point(effect.pos): return kind != "acid_splash"
	var t = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	if blade:
		MotionArt.blade(canvas, effect, t)
		return true
	match kind:
		"weapon_muzzle":
			var hot = source in FIRE_WEAPONS
			var frame = _frame(FIRE, FIRE_CLIPS.flare, t * .62) if hot else _frame(WATER, WATER_CLIPS.lash, t * .78)
			if source in ["gel_glob", "tide_sickle"]: frame = MotionArt.texture(MotionArt.Sprite.AIRFLOW)
			var axis = Vector2(effect.pos).direction_to(effect.end)
			_sprite(canvas, frame, Vector2(effect.pos) + axis * 11.0, Vector2(1.56, 1.08) * float(effect.radius),
				axis.angle(), Color(AMBER if hot else FOAM, 1.0 - t * .81))
		"flagellum_snap": _paint_flagellum_snap(canvas, effect, t)
		"elemental_splash": _paint_splash(canvas, effect, t, source)
		"acid_splash":
			_paint_acid_drops(canvas, effect, t)
			return false
	return true

static func _paint_flagellum_snap(canvas, effect: Dictionary, t: float):
	var path: PackedVector2Array = effect.path
	var fade = 1.0 - smoothstep(.17, 1.0, t)
	var width = 17.0 + effect.rank * 5.0 + (12.0 if effect.drive else 0.0)
	paint_path(canvas, _still(WATER, WaterStill.TRAIL), path, Vector2(width * .49, width),
		Color(FOAM, fade * .72), false)
	var tip: Vector2 = path[-1]
	var tangent = path[-2].direction_to(tip)
	var extent = Vector2(1.40, 1.02) * (effect.radius + 12.0)
	_sprite(canvas, _frame(WATER, WATER_CLIPS.lash, t), tip - tangent * 6.0, extent,
		tangent.angle(), Color(FOAM, fade), effect.recoil)
	if effect.rank >= 3:
		_sprite(canvas, _still(WATER, WaterStill.SPLAT), tip + tangent * effect.radius * t * .48, extent * (.44 + t * .27),
			tangent.angle() - .38, Color(SPRAY, fade * .65))

static func _paint_splash(canvas, effect: Dictionary, t: float, source: String):
	var hot = source in FIRE_WEAPONS
	var rank: int = effect.get("rank", 1)
	var at: Vector2 = effect.pos
	var heading = at.angle_to_point(effect.end)
	var fade = 1.0 - smoothstep(.64, 1.0, t)
	var radius: float = effect.radius
	var heat = Color.WHITE if source == "magma_lob" else AMBER
	if hot:
		var clip = FIRE_CLIPS.eruption if source == "magma_lob" else FIRE_CLIPS.flare
		var size = Vector2(2.15, 1.95) * radius
		_sprite(canvas, _still(FIRE, FireStill.ASH), at + Vector2(0, -radius * .12 * t), size * (.49 + t * .35),
			heading - t * .51, Color(AMBER, (.33 + t * .30) * fade))
		_sprite(canvas, _frame(FIRE, clip, t), at, size, heading, Color(heat, fade))
		if rank == 4 and source == "magma_lob":
			_sprite(canvas, _frame(FIRE, FIRE_CLIPS.flare, t), at, size * .72, heading + .81, Color(AMBER, fade * .62))
	elif source == "gel_glob":
		var axis = Vector2.from_angle(heading)
		var spread = .57 + t * .83
		var disc = MotionArt.texture(MotionArt.Sprite.GEL)
		_sprite(canvas, disc, at + axis * radius * t * .16, Vector2(1.39, .47) * radius * spread,
			heading + PI * .5, Color(FOAM, 1.0 - smoothstep(.02, .54, t)))
		_droplets(canvas, at, heading, radius, t, 7 if rank == 4 else 5, FOAM, .89)
	elif source == "tide_sickle":
		_sprite(canvas, MotionArt.texture(MotionArt.Sprite.AIRFLOW), at,
			Vector2(1.87, .51) * radius * lerpf(.51, 1.25, t), heading + t, Color(FOAM, fade * .75))
		_droplets(canvas, at, heading, radius, t, 5 if rank == 4 else 3, FOAM, .72)
	else:
		var size = Vector2(2.14, 1.87) * radius
		_sprite(canvas, _frame(WATER, WATER_CLIPS.splash, t), at, size, heading, Color(FOAM, fade))
		_sprite(canvas, _still(WATER, WaterStill.SPLAT), at + Vector2.from_angle(heading) * (radius * t * .20),
			size * (.43 + t * .24), heading + t * .65, Color(SPRAY, (1.0 - smoothstep(.16, .84, t)) * .68))
		_droplets(canvas, at, heading, radius, t, 5 if rank == 4 else 3, FOAM, .73)

static func _paint_acid_drops(canvas, effect: Dictionary, t: float):
	var at: Vector2 = effect.pos
	var heading = at.angle_to_point(effect.end)
	var radius: float = effect.radius * .73
	var travel = 1.0 - pow(1.0 - t, 2.5)
	var fade = 1.0 - smoothstep(.10, 1.0, t)
	var seed = posmod(int(at.x * .3 + at.y * .7), 16)
	var frame = (seed + 4 * mini(3, int(t * 5.0))) % 16
	var extent = radius * (1.05 + .78 * travel)
	_sprite(canvas, _tile(SPLASHES, frame % 4, frame / 4, 64), at, Vector2(extent, extent * .84), heading, Color("70d8fb", fade * .69))
	_droplets(canvas, at, heading, radius, t, 6, Color("defdff"), .80)

static func _droplets(canvas, at: Vector2, heading: float, radius: float, t: float, count: int, tint: Color, opacity: float):
	var fade = (1.0 - smoothstep(.12, 1.0, t)) * opacity
	var travel = 1.0 - pow(1.0 - t, 2.5)
	var seed = posmod(int(at.x * .3 + at.y * .7), 16)
	for i in count:
		var direction = Vector2.from_angle(heading + TAU * float(i) / count + sin(float(i) * 4.1 + seed) * .43)
		var distance = radius * (.54 + .16 * float(i % 3))
		var position = at + direction * (distance * travel) + Vector2.UP * (42.0 * t * (1.0 - t))
		var extent = clampf(radius * .31, 11.0, 35.0) * lerpf(1.08, .57, t)
		var frame = (i + seed) % 4
		_sprite(canvas, _tile(LIQUID, frame % 2, frame / 2, 96), position, Vector2(extent, extent * .69),
			direction.angle(), Color(tint, fade))

# Project a painted strip onto the actual path, including bends and rebounds.
static func paint_path(canvas, texture: Texture2D, path: PackedVector2Array, width: Vector2, tint: Color, fade_tail: bool = true):
	MotionArt.ribbon(canvas, texture, path, width, tint, fade_tail)

static func _sprite(canvas, texture: Texture2D, at: Vector2, size: Vector2, heading: float, tint: Color = Color.WHITE, flip: bool = false):
	if size.x <= 0.1 or size.y <= 0.1 or tint.a <= .008: return
	canvas.draw_set_transform(canvas.world(at), heading, Vector2(1.0, -1.0 if flip else 1.0) * canvas.zoom)
	canvas.draw_texture_rect(texture, Rect2(-size * .5, size), false, tint)
	canvas.draw_set_transform(Vector2.ZERO)

static func _frame(atlas: Texture2D, clip: Vector2i, t: float) -> AtlasTexture:
	return _tile(atlas, mini(clip.y - 1, floori(clampf(t, 0.0, 1.0) * clip.y)), clip.x, CELL)

static func _loop(atlas: Texture2D, clip: Vector2i, frame: float) -> AtlasTexture:
	return _tile(atlas, posmod(floori(frame), clip.y), clip.x, CELL)

static func _still(atlas: Texture2D, column: int) -> AtlasTexture:
	return _tile(atlas, column, 6, CELL)

static func _tile(atlas: Texture2D, column: int, row: int, cell: int) -> AtlasTexture:
	var cached: Dictionary = tiles.get_or_add(atlas, {})
	var index = Vector2i(column, row)
	if not cached.has(index):
		var frame = AtlasTexture.new()
		frame.atlas = atlas
		frame.region = Rect2(column * cell, row * cell, cell, cell)
		frame.filter_clip = true
		cached[index] = frame
	return cached[index]
