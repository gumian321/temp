extends RefCounted
const Rig = preload("res://scripts/four_pillars/pillar_rig.gd")
const Hunt = preload("res://scripts/four_pillars/pillar_hunt.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const PILLARS = preload("res://assets/four_pillars/pillars.png")
const GOLD := Color("#ffd48a")
const BONE := Color("#fff1d6")
const INK := Color("#120e13")
const FACES := [Rect2(317,291,259,256), Rect2(879,285,267,245), Rect2(334,836,267,293), Rect2(937,908,211,266)]

static func portrait(c: CanvasItem, i: int, p: Vector2, d: float, tint := Color.WHITE):
	c.draw_texture_rect_region(Rig.ATLAS, Rect2(p - Vector2.ONE * d * 0.5, Vector2.ONE * d), FACES[i], tint)

static func column(c: CanvasItem, i: int, p: Vector2, height: float, tint := Color.WHITE, ruined := false):
	var src := Rect2(156 + (i % 2) * 631, 623 * (i / 2), 320, 623)
	var span := src.size * (height / 623.0)
	if ruined:
		src.position.y += 491.0
		src.size.y = 132.0
		span.y *= 132.0 / 623.0
	c.draw_texture_rect_region(PILLARS, Rect2(p - Vector2(span.x * 0.5, span.y), span), src, tint)

static func _caption(c: CanvasItem, font: Font, at: Vector2, text: String, col: Color, px := 15):
	var p := (at - Vector2(115.0, 0.0)).round()
	c.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, 230.0, px, 5, INK)
	c.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, 230.0, px, col)

static func landmarks(c: CanvasItem, world, run, view: Rect2):
	var hunt: Hunt = run.hunt
	var t := float(run.elapsed)
	for i in hunt.sites.size():
		var site := hunt.sites[i]
		var pos: Vector2 = site.pos
		if not view.has_point(pos):
			continue
		var color: Color = Hunt.COLORS[i]
		var shattered: bool = site.stage == Hunt.BROKEN
		var guarding: bool = site.stage == Hunt.GUARDED
		var base := pos + Vector2(0, 42.0)
		var height := 178.0
		var age := t - float(site.changed)
		var tint := Color(0.65, 0.61, 0.65) if shattered else Color.WHITE
		world._contact_shadow(c, base - Vector2(0, 8), Vector2(132.0, 45.0), 0.85)
		if not shattered:
			var flash := float(site.actor.get("flash", 0.0)) if not guarding else 0.0
			base += Vector2(sin(t * 53.0) * flash * 4, 0)
			if not guarding:
				tint = Color(1.5 + flash, 1.28, 1.18)
			Cels.loop(c, Cels.MIASMA, t, pos, Vector2(154, 200), 0, Color(color, 0.58))
		column(c, i, base, height, tint, shattered)
		if shattered:
			if age < 1.2:
				Cels.once(c, Cels.SHARDS, age / 1.2, pos, Vector2.ONE * 265, 0.0, color)
			continue
		var core := base - Vector2(0, height * 0.5)
		Cels.loop(c, Cels.SPARKS, t, core, Vector2(80, 114), 0.0, Color(color, 0.95))
		if guarding and not site.actor.is_empty():
			var at: Vector2 = site.actor.pos
			var angle := core.angle_to_point(at)
			Cels.loop(c, Cels.THREAD, t, (at + core) * 0.5, Vector2(at.distance_to(core), 17.0), angle, Color(color, 0.89))
			world._contact_shadow(c, at + Vector2(0, 38), Vector2(170, 61), 0.7)
	if hunt.engaged:
		for rock in run.cave.arena_pillars:
			if rock.intact and view.has_point(rock.pos) and run.cave.wall_blocked(rock.pos, 8):
				Cels.loop(c, Cels.SPARKS, t, rock.pos, Vector2.ONE * 100.0, 0.0, GOLD)

static func actors(c: CanvasItem, run):
	var hunt: Hunt = run.hunt
	var t := float(run.elapsed)
	if hunt.near_guard():
		var site := hunt.sites[hunt.near]
		if site.stage != Hunt.GUARDED or site.actor.is_empty():
			return
		var e: Dictionary = site.actor
		var at: Vector2 = e.pos
		var color: Color = Hunt.COLORS[hunt.near]
		var charge := float(e.casting) > t
		if charge:
			Cels.loop(c, Cels.SWEEP, t, at, Vector2.ONE * 194.0, t, Color(color, 0.94), 15.0)
		Rig.draw(c, at, e, t, 169.0 if hunt.near != 1 else 181.0)
		if charge or float(e.hp) < e.max_hp * 0.5:
			Cels.loop(c, Cels.SPARKS, t, at - Vector2(0, 44.0), Vector2(157, 135), 0, Color(color, 0.82))
	elif hunt.engaged and not run.enemy_mgr.boss.is_empty():
		var boss: Dictionary = run.enemy_mgr.boss
		for i in 4:
			var angle := t * (1.45 if boss.phase == 2 else 0.8) + i * PI * 0.5
			var orb := Vector2(boss.pos) + Vector2.from_angle(angle) * Vector2(107, 70) - Vector2(0, 25)
			Cels.loop(c, Cels.SPARKS, t + i * 0.26, orb, Vector2.ONE * 60.0, angle, Hunt.COLORS[i])
			portrait(c, i, orb, 32 if i == hunt.boss_cast % 4 else 22, Color(1.36, 1.26, 1.22, 0.91))

# 这里只画出招后的火焰、刀锋与雷光。预警底色和轮廓统一交给 RebootWarnings。
static func impacts(c: CanvasItem, run):
	for h in run.hunt.hazards:
		var age := float(run.elapsed) - float(h.start) - float(h.wind)
		if age < 0.0 or age > h.duration:
			continue
		var u := age / float(h.duration)
		var start: Vector2 = h.a
		var end: Vector2 = h.b
		match h.shape:
			"dash":
				Cels.once(c, Cels.SLASH, u, start.lerp(end, u), Vector2.ONE * 200.0, start.angle_to_point(end), Hunt.COLORS[h.index])
			"bolt":
				Cels.once(c, Cels.FLASH, u, start.lerp(end, 0.5), Vector2(start.distance_to(end), 44), start.angle_to_point(end), Color("#ffb593"))
			"fire":
				Cels.once(c, Cels.FIRE, u, start - Vector2(0, h.r * 0.34), Vector2.ONE * h.r * 2.45, 0, Color("#ffb679"))


static func overlay(c: CanvasItem, world, run):
	var hunt: Hunt = run.hunt
	var t := float(run.elapsed)
	var z := float(world.zoom)
	if hunt == null or world.ui_font == null:
		return
	var head: Vector2 = run.centipede.head
	var index := hunt.target(head)
	var goal := hunt.waypoint(index)
	var dist := head.distance_to(goal)
	if hunt.near_guard() and dist < 525.0:
		var site := hunt.sites[index]
		var open: bool = site.stage == Hunt.OPEN
		var pos: Vector2 = world.world(site.pos)
		_caption(c, world.ui_font, pos - Vector2(0, 146 * z), "空格 · 撞碎柱心" if open else Hunt.NAMES[index] + "柱  ·  受守护", GOLD if open else Hunt.COLORS[index])
	elif not hunt.engaged and run.sonar_until <= t and dist >= 330.0:
		var axis := head.direction_to(goal)
		var tip: Vector2 = world.world(head) + axis * minf(233.0, dist * z * 0.82)
		var accent: Color = Hunt.COLORS[index] if index >= 0 else GOLD
		Parts.paint(c, "dart", tip, Vector2(48, 17), t, axis.angle(), accent)
		_caption(c, world.ui_font, tip + Vector2(0, 29), "%.0f 米" % (dist * 0.1), BONE, 14)
