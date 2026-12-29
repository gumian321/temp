extends Node2D
const CombatArt=preload("res://scripts/combat_art.gd")
## A few bounded world markers, above fire effects and below the HUD.
const UI = preload("res://scripts/game_ui.gd")
const Art = preload("res://scripts/encounter_art.gd")
const Encounters = preload("res://scripts/encounter_director.gd")
const COLORS = {"charger": Color("ff6c89"), "broodmother": Color("bca0ff"), "wormhole": Color("9cc5ff"), "spitter": Color("c3ec72"), "treasure": Color("ffd16f"), "hatchling": Color("bca0ff")}
const INK = Color("1a1019")
const CHARGE_LENGTH = Encounters.CHARGE_SPEED * Encounters.CHARGE_DURATION
var game

func setup(owner_game):
	game = owner_game
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw():
	paint(self)

func paint(canvas):
	if game == null or game.run == null or game.screen not in ["game", "pause", "result", "rewards"] or game.radar_mode: return
	var director = game.run.encounters
	var zoom: float = game.zoom
	var viewport: Vector2 = get_viewport_rect().size
	if director.phase == "warning":
		for marker in director.markers:
			var at: Vector2 = game.world(marker)
			var color: Color = COLORS.get(director.event_type, Color.WHITE)
			pointer(canvas, at, color, viewport)
			if not Rect2(Vector2.ZERO, viewport).grow(70).has_point(at): continue
			arrival_marker(canvas, at, zoom, color, 1.0 - director.warning_left / director.WARNING_TIME)
			var text = game.db.ui("WAITING", "待出现") if director.warning_waiting else game.db.ui("INCOMING", "即将出现")
			caption(canvas, at + Vector2(0, -48 * zoom), text, color)
	for e in game.combat.enemies:
		if not e.has("encounter_type") or e.hp <= 0 or e.get("despawn", false): continue
		if e.encounter_type == "charger" and e.encounter_phase in ["release", "dash"]: continue
		var color: Color = COLORS[e.encounter_type]
		var at: Vector2 = game.world(e.position)
		var winding_up: bool = e.encounter_type == "charger" and e.encounter_phase == "windup"
		var visible_lane = false
		var progress := 0.0
		# A lane can enter the screen while its caster is still outside it.
		if winding_up:
			progress = clampf(1.0 - float(e.phase_left) / Encounters.CHARGE_WINDUP, 0, 1)
			visible_lane = charge_lane(canvas, e, zoom, viewport, progress)
		# The lane already communicates incoming direction; avoid an opposing edge arrow.
		if e.encounter_type != "hatchling" and not visible_lane: pointer(canvas, at, color, viewport)
		if not Rect2(Vector2.ZERO, viewport).grow(130).has_point(at): continue
		var radius = float(e.radius) * zoom * 1.6 + 4
		if e.encounter_type == "hatchling": continue
		if e.encounter_type != "charger":
			stamp(canvas, "warning_seal", at, Vector2.ONE * radius * 2.2, 0, Color(color, 0.7))
		var text: String = {
			"charger": game.db.ui("LANCER", "冲锋虫"),
			"broodmother": game.db.ui("BROODMOTHER", "裂殖母虫"),
			"wormhole": game.db.ui("WORMHOLE", "虫洞"),
			"spitter": game.db.ui("VENOM SPITTER", "毒涎虫"),
			"treasure": game.db.ui("TREASURE", "藏宝虫"),
		}[e.encounter_type]
		if e.encounter_type == "charger":
			if winding_up:
				countdown(canvas, at, radius, color, progress)
				text = game.db.ui("CHARGE", "冲锋")
			elif e.encounter_phase == "recover":
				text = game.db.ui("STAGGERED", "僵直")
				color = Color("80ecd5")
		elif e.encounter_type == "treasure":
			text += "  %.1fs" % maxf(0, director.TREASURE_LIFETIME - e.age)
		elif e.encounter_type == "spitter" and e.encounter_phase == "windup":
			countdown(canvas, at, radius, color, 1.0 - float(e.phase_left) / Encounters.SPIT_WINDUP)
			var aim: Vector2 = e.charge_direction
			for offset in [-.29, .29]:
				CombatArt.line(canvas, at + aim * radius, at + aim.rotated(offset) * (radius + 70.0 * zoom), Color(color, .65), 2.0, true)
			text = game.db.ui("VENOM FAN", "毒弹蓄力")
		elif e.encounter_type in ["broodmother", "wormhole"]:
			var brood_progress = clampf(1.0 - float(e.birth_left) / float(Encounters.BIRTH_INTERVAL[e.encounter_type]), 0.0, 1.0)
			countdown(canvas, at, radius, color, brood_progress)
			if e.encounter_type == "wormhole": draw_aperture(canvas, at, float(e.radius) * zoom, float(e.age), brood_progress, color)
		caption(canvas, at + Vector2(0, -radius - 8), text, color)
	var momentum = game.combat.momentum
	if momentum.burst_left > 0:
		var at: Vector2 = game.world(game.player.head)
		stamp(canvas, "warning_seal", at, Vector2.ONE * 100 * zoom, float(game.player.motion.elapsed) * .6, Color("ffd16f", .75))

func draw_aperture(canvas, at: Vector2, radius: float, age: float, progress: float, color: Color):
	var opening = radius * (.49 + .13 * progress)
	CombatArt.circle(canvas, at, opening, Color("100e20"))
	for i in 5:
		var angle = i * TAU / 5.0 + age * .65
		var rim = opening * (1.08 + .08 * sin(angle * 2.0 + age))
		CombatArt.arc(canvas, at, rim, angle, angle + .8, 8, Color(color, .85), maxf(1.0, radius * .07), true)
		CombatArt.arc(canvas, at, opening * .63, angle - .3, angle + .25, 6, Color(color, .4), 1.5, true)
	CombatArt.circle(canvas, at, opening * .18, Color(color, .35 + .45 * progress))

func countdown(canvas, at: Vector2, radius: float, color: Color, progress: float):
	CombatArt.arc(canvas,at, radius, -PI * .5, PI * 1.5, 48, Color(INK, .9), 5.0, true)
	CombatArt.arc(canvas,at, radius, -PI * .5, PI * 1.5, 48, Color(color, .25), 1.5, true)
	if progress > .001:
		CombatArt.arc(canvas,at, radius, -PI * .5, -PI * .5 + TAU * progress, 48, color, 2.5, true)

func arrival_marker(canvas, at: Vector2, zoom: float, color: Color, progress: float):
	# Keep the footprint fixed; only the countdown arc advances.
	var radius = 36.0 * zoom
	CombatArt.circle(canvas,at, radius, Color(color, .09))
	countdown(canvas, at, radius, color, clampf(progress, 0, 1))
	for i in range(4):
		var direction = Vector2.from_angle(i * PI * .5)
		CombatArt.line(canvas,at + direction * (radius - 7 * zoom), at + direction * (radius + 4 * zoom), color, 2, true)

func lane_outline(length: float, radius: float) -> PackedVector2Array:
	var points = PackedVector2Array()
	for i in range(17):
		points.append(Vector2(length, 0) + Vector2.from_angle(-PI * .5 + PI * i / 16) * radius)
	for i in range(17):
		points.append(Vector2.from_angle(PI * .5 + PI * i / 16) * radius)
	points.append(points[0])
	return points

func charge_lane(canvas, e: Dictionary, zoom: float, viewport: Vector2, progress: float) -> bool:
	var direction: Vector2 = Vector2(e.charge_direction).normalized()
	if direction.is_zero_approx(): return false
	var start: Vector2 = game.world(e.position)
	var end: Vector2 = game.world(Vector2(e.position) + direction * CHARGE_LENGTH)
	var radius = float(e.radius) * zoom
	var bounds = Rect2(start, Vector2.ZERO).expand(end).grow(radius + 5)
	if not bounds.intersects(Rect2(Vector2.ZERO, viewport)): return false
	var color: Color = COLORS.charger
	canvas.draw_set_transform(start, direction.angle())
	# Outer geometry always shows the full sweep. Charge progress stays inside it.
	var outline = lane_outline(CHARGE_LENGTH * zoom, radius)
	canvas.draw_texture_rect(Art.decal("charge_lane"),Rect2(0, -radius, CHARGE_LENGTH * zoom, radius * 2.0),false,Color(color,.55+progress*.3))
	var fill_length = CHARGE_LENGTH * progress * zoom
	if fill_length > 0:
		CombatArt.rect(canvas,Rect2(0, -radius * .78, fill_length, radius * 1.56), Color(color, .13))
	CombatArt.polyline(canvas,outline, Color(INK, .9), 4.5, true)
	CombatArt.polyline(canvas,outline, Color(color, .55 + progress * .35), 1.5, true)
	for i in range(5):
		var along = 54.0 + i * 62.0
		var lit = clampf((progress * CHARGE_LENGTH - along) / 26.0 + .5, 0, 1)
		var arrow = PackedVector2Array([Vector2(along - 8, -9) * zoom, Vector2(along + 4, 0) * zoom, Vector2(along - 8, 9) * zoom])
		CombatArt.polyline(canvas,arrow, Color(INK, .85), 5.0, true)
		CombatArt.polyline(canvas,arrow, Color(color, .3 + .7 * lit), 2.5, true)
	canvas.draw_set_transform(Vector2.ZERO)
	return true

func stamp(canvas, id: String, at: Vector2, extent: Vector2, angle: float, tint: Color):
	if extent.x <= 0 or extent.y <= 0: return
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect(Art.decal(id), Rect2(-extent * .5, extent), false, tint)
	canvas.draw_set_transform(Vector2.ZERO)

func caption(canvas, at: Vector2, text: String, tint: Color):
	var font = UI.font()
	var pos = at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x / 2, 0)
	canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color("160b1e"))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tint)

func pointer(canvas, at: Vector2, color: Color, viewport: Vector2):
	var safe = Rect2(60, 185, viewport.x - 120, viewport.y - 340)
	if safe.has_point(at): return
	var center = viewport * 0.5
	var direction = center.direction_to(at)
	var anchor = at.clamp(safe.position, safe.end)
	# Stay out of the minimap and bottom skill rail.
	if anchor.x > viewport.x - 230: anchor.y = minf(anchor.y, viewport.y - 280)
	# Screen-space direction marker: fixed dimensions, tinted by encounter kind.
	canvas.draw_set_transform(anchor, direction.angle())
	var arrow = PackedVector2Array([Vector2(-11, -9), Vector2(13, 0), Vector2(-11, 9), Vector2(-5, 0)])
	CombatArt.polygon(canvas,arrow, color)
	arrow.append(arrow[0])
	CombatArt.polyline(canvas,arrow, INK, 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
