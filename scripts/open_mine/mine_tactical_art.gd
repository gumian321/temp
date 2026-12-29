extends RefCounted

const Warnings := preload("res://scripts/rogue/rogue_warning_art.gd")
const PLATES := preload("res://assets/open_mine/mine_tactical_enemies.png")
const FX := preload("res://assets/open_mine/mine_tactics_fx_atlas.png")
const WARD := Rect2(4, 4, 192, 192)
const CORNER := Rect2(204, 198, 72, 78)
const CRACKS := Rect2(4, 204, 176, 162)
const CRYSTALS := Rect2(212, 4, 128, 116)
const BEAK := Rect2(212, 128, 156, 60)
const ABDOMEN := Rect2(4, 178, 136, 92)
const BROOD := Rect2(148, 196, 192, 112)
const BREAK_TIME := .22

var links := {}
var fading: Array[Dictionary] = []
var focus_uid := -1
var focus_at := -INF

func track_focus(actions, now: float):
	var uid: int = actions.focus.get("uid", -1)
	if uid != focus_uid:
		focus_uid = uid
		focus_at = now

func draw_focus(canvas, center: Vector2, radius: float, now: float):
	var settle := smoothstep(0.0, .19, now - focus_at)
	var offset := (radius + lerpf(17.0, 7.0, settle)) * float(canvas.zoom)
	var side := clampf(radius * .62, 11.0, 18.0) * float(canvas.zoom)
	for i in 4:
		canvas.draw_set_transform(center, i * PI * .5)
		canvas.draw_texture_rect_region(FX, Rect2(-offset, -offset, side, side), CORNER)
	canvas.draw_set_transform(Vector2.ZERO)

# Keep the visible intervals, never the uncut line. A break can only shorten them.
func draw_links(canvas, run, visible: Rect2):
	var current := {}
	for actor: Dictionary in run.enemies:
		if actor.hp <= 0.0 or not run.tactics.warded(actor): continue
		var source: Dictionary = run.actor_by_id(actor.mine_ward_source)
		if source.is_empty() or source.hp <= 0.0: continue
		var key := Vector2i(actor.uid, source.uid)
		var a: Vector2 = actor.pos
		var b: Vector2 = source.pos
		var spans: Array[Vector2] = []
		if visible.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(2.0)):
			spans = run.combat_actions.visible_spans(a, b)
		current[key] = spans
		if spans.is_empty(): continue
		var pulse := .75 + .17 * sin(float(run.elapsed) * 8.0)
		for i in range(0, spans.size(), 2):
			Warnings.paint_ward_span(canvas, spans[i], spans[i + 1], run.elapsed, pulse)
		if spans[0].is_equal_approx(a): _anchor(canvas, run, a, b)
		if spans[-1].is_equal_approx(b): _anchor(canvas, run, b, a)
	for key in links:
		if not current.has(key) and not links[key].is_empty():
			fading.append({"key":key, "spans":links[key], "born":run.elapsed})
	links = current
	for i in range(fading.size() - 1, -1, -1):
		var old := fading[i]
		var progress := clampf((run.elapsed - old.born) / BREAK_TIME, 0.0, 1.0)
		if progress >= 1.0 or current.has(old.key):
			fading.remove_at(i)
			continue
		for j in range(0, old.spans.size(), 2):
			var a: Vector2 = old.spans[j]
			var b: Vector2 = old.spans[j + 1]
			var end := a.lerp(b, 1.0 - progress)
			var spans: Array[Vector2] = run.combat_actions.visible_spans(a, end)
			for k in range(0, spans.size(), 2):
				Warnings.paint_ward_span(canvas, spans[k], spans[k + 1], run.elapsed, 1.0 - progress)

static func _anchor(canvas, run, point: Vector2, other: Vector2):
	var screen: Vector2 = canvas.world(point)
	if not canvas.get_viewport_rect().has_point(screen) or not run.view_rect().has_point(point): return
	if not run.mine_point_lit(point): return
	canvas.draw_set_transform(screen, point.angle_to_point(other), Vector2.ONE * canvas.zoom)
	canvas.draw_texture_rect_region(PLATES, Rect2(-6, -5, 12, 10), CRYSTALS)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_shell(canvas, actor: Dictionary, center: Vector2, now: float):
	var radius: float = (actor.radius + 13.0) * canvas.zoom
	var amount := clampf(actor.ward / maxf(.001, actor.ward_max), 0.0, 1.0)
	var flash := clampf(actor.flash / .12, 0.0, 1.0)
	var alpha := .44 + .22 * amount + .30 * flash
	canvas.draw_circle(center, radius * .88, Color("#7bdcf7", .045 + flash * .22))
	canvas.draw_texture_rect_region(FX, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
		WARD, Color(1.0 + flash, 1.0 + flash, 1.0 + flash, alpha))
	var start := -PI * .5
	canvas.draw_arc(center, radius * .98, start, start + amount * TAU, 42, Color("#baf6ff", .62 + .3 * flash), 1.5 * canvas.zoom, true)
	for i in 2:
		var angle := .7 * now + i * PI
		var p := center + Vector2.from_angle(angle) * radius * .86
		canvas.draw_set_transform(p, angle + .3, Vector2.ONE * canvas.zoom)
		canvas.draw_texture_rect_region(FX, Rect2(-3, -5, 6, 10), CORNER, Color(.7, 1.5, 2.5, .8))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_stagger(canvas, center: Vector2, actor: Dictionary, now: float):
	var origin := center - Vector2(0, actor.radius + 21.0) * float(canvas.zoom)
	for i in 3:
		var angle := now * 5.0 + i * TAU / 3.0
		var p := origin + Vector2(cos(angle) * 14.0, sin(angle) * 5.0) * float(canvas.zoom)
		canvas.draw_set_transform(p, angle * .6, Vector2.ONE * canvas.zoom)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(2,-3), Vector2(6,-6), Vector2(5,-2)]), Color("#ec9e4a"))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,-6),Vector2(1,-1),Vector2(4,0),Vector2(1,1),
			Vector2(0,6),Vector2(-1,1),Vector2(-4,0),Vector2(-1,-1)]), Color("#ffedb3"))
	canvas.draw_set_transform(Vector2.ZERO)

# The attachment atlas faces right. Its local axes are swapped relative to the body sprites.
static func set_actor_pose(canvas, actor: Dictionary, screen: Vector2, recoil: Vector2, extent := 1.0):
	var angle: float = canvas.enemy_visual_heading(actor)
	if canvas.use_instance_batches:
		screen.y -= float(actor.get("drill_lift", 0.0)) * canvas.zoom
		angle += float(actor.get("drill_tilt", 0.0))
	var scale := Vector2(recoil.y, recoil.x) * extent * float(canvas.zoom)
	canvas.draw_set_transform(screen, angle, scale)

static func draw_part(canvas, actor: Dictionary, run, screen: Vector2, recoil: Vector2):
	var role: String = actor.get("mine_role", "")
	var extent := float(actor.get("visual_extent", actor.radius * 2.8 + 10.0))
	set_actor_pose(canvas, actor, screen, recoil, extent)
	var flash := clampf(float(actor.flash) / .12, 0.0, 1.0)
	var tint := Color(1.0 + flash * .6, 1.0 + flash * .55, 1.0 + flash * .55)
	match role:
		"shield_linker":
			canvas.draw_texture_rect_region(PLATES, Rect2(-.75, -.36, .78, .72), CRYSTALS, tint)
		"sniper_moth":
			canvas.draw_texture_rect_region(PLATES, Rect2(.17, -.14, .78, .28), BEAK, tint)
		"volatile_grub":
			var abdomen := Rect2(-.65, -.31, .84, .62)
			canvas.draw_texture_rect_region(PLATES, abdomen, ABDOMEN, tint)
			if actor.has("mine_fuse"):
				var heat := clampf(1.0 - actor.mine_fuse / run.tactics.FUSE_TIME, 0.0, 1.0)
				var pulse := absf(sin(float(run.elapsed) * 17.0))
				canvas.draw_texture_rect_region(FX, abdomen, CRACKS, Color(1.0, 1.0, 1.0, .25 + heat * .6 + .14 * pulse))
		"brood_sac":
			var ready := 1.0 - smoothstep(0.0, 1.0, float(actor.mine_ready - run.elapsed))
			var contraction := ready * (.5 + .5 * cos(float(actor.mine_ready - run.elapsed) * 18.0))
			var dim := Vector2(1.24 - contraction * .22, .76 + contraction * .09)
			canvas.draw_texture_rect_region(PLATES, Rect2(-dim * .5, dim), BROOD, Color(tint, .83 + .16 * ready))
			canvas.draw_circle(Vector2.ZERO, .18 + .05 * ready, Color("#ffddf2", .08 + .25 * contraction + .34 * flash))
	canvas.draw_set_transform(Vector2.ZERO)
