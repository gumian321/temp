extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const Spider = preload("res://scripts/spider_art.gd")
const SILK = preload("res://assets/rogue_warnings/hatchery_silk.png")
const WALL_SILK = Rect2(201, 8, 1386, 539)
const STICKY_SILK = Rect2(12, 576, 1750, 298)

const CURTAINS = [
	[Vector2(1752, -907), Vector2(166, 65), -.30],
	[Vector2(1897, -886), Vector2(133, 51), .13],
	[Vector2(2111, -1018), Vector2(214, 82), -.14],
	[Vector2(2150, -800), Vector2(159, 57), 2.66],
	[Vector2(2340, -878), Vector2(142, 53), -2.13],
]
const SPIDER_LEGS = [
	[Vector2(13, 8), Vector2(30, 26), Vector2(51, 28)],
	[Vector2(8, 12), Vector2(22, 39), Vector2(39, 50)],
	[Vector2(1, 12), Vector2(-7, 43), Vector2(-19, 57)],
	[Vector2(-8, 10), Vector2(-32, 36), Vector2(-51, 42)],
]

static func paint_room(canvas, visible: Rect2):
	if not visible.intersects(Rect2(1630, -1085, 800, 380)): return
	var zoom: float = canvas.zoom
	var egg_at: Vector2 = canvas.world(Ironjaw.HATCHERY_FIRST_EGG)
	Art.stamp(canvas, "slime_impact", egg_at, Vector2(228, 148) * zoom, -.22, Color("77536a", .36))
	Art.stamp(canvas, "haze", egg_at, Vector2(134, 105) * zoom, 0.0, Color("e4a983", .20))
	var chamber: Vector2 = canvas.world(Ironjaw.HATCHERY_INNER_ROOM)
	Art.stamp(canvas, "slime_impact", chamber, Vector2(422, 273) * zoom, -.22, Color("815068", .33))
	for curtain in CURTAINS:
		_stamp_silk(canvas, canvas.world(curtain[0]), Vector2(curtain[1]) * zoom, curtain[2], WALL_SILK, Color("bcb0c3", .70))

static func paint_spider(canvas, enemy: Dictionary, elapsed: float, tint: Color,
		feet := PackedVector2Array(), heading := INF):
	var at: Vector2 = canvas.world(enemy.pos)
	var zoom: float = canvas.zoom
	var angle: float = heading if is_finite(heading) else enemy.angle
	var ready := clampf((enemy.web_brace_until - elapsed) * 5.0, 0.0, 1.0)
	var joint_tint = Color("93748d").lerp(Color("ffd2a8"), ready * .66)
	var leg_tint = Color("664a61").lerp(tint, maxf(ready * .15, float(enemy.flash) * 2.2))
	Art.stamp(canvas, "shadow", at + Vector2(0, 7) * zoom, Vector2(120, 96) * zoom, angle, Color(0, 0, 0, .66))
	at += Vector2.UP * float(enemy.get("drill_lift", 0.0)) * zoom
	angle += float(enemy.get("drill_tilt", 0.0))
	var point_index := 0
	for side in [-1.0, 1.0]:
		for index in SPIDER_LEGS.size():
			var a: Vector2
			var b: Vector2
			var c: Vector2
			if feet.is_empty():
				var row: Array = SPIDER_LEGS[index]
				var twitch := sin(elapsed * 5.6 + index * 1.32 + side) * 2.8
				var reach := ready * (10.0 if index == 0 else -4.0)
				var hip: Vector2 = row[0] * Vector2(1, side)
				var knee: Vector2 = row[1] * Vector2(1, side) + Vector2(twitch + reach, -3.0 * side * ready)
				var tip: Vector2 = row[2] * Vector2(1, side) + Vector2(twitch * 1.25 + reach, 2.0 * side * ready)
				a = at + hip.rotated(angle) * zoom
				b = at + knee.rotated(angle) * zoom
				c = at + tip.rotated(angle) * zoom
			else:
				a = canvas.world(feet[point_index])
				b = canvas.world(feet[point_index + 1])
				c = canvas.world(feet[point_index + 2])
				point_index += 3
				if index == 0: # Front legs lift during the silk cast.
					b += Vector2(4.0, -side * 2.0).rotated(angle) * ready * zoom
					c += Vector2(8.0, side * 3.0).rotated(angle) * ready * zoom
			canvas.draw_polyline(PackedVector2Array([a, b, c]), Color("211827"), 7.0 * zoom, true)
			canvas.draw_line(a, b, leg_tint, 4.5 * zoom, true)
			canvas.draw_line(b, c, joint_tint, 2.8 * zoom, true)
			canvas.draw_circle(b, 2.8 * zoom, joint_tint)
	Spider.prepare()
	var shell: Texture2D = Spider.pieces.get("body")
	var size = Vector2(60, 35) * zoom
	if shell != null:
		canvas.draw_set_transform(at, angle)
		var shell_tint = Color("cba3b7").lerp(tint, clampf(float(enemy.flash) * 2.4, 0.0, 1.0))
		canvas.draw_texture_rect(shell, Rect2(-size * .5, size), false, shell_tint)
		canvas.draw_set_transform(Vector2.ZERO)
	var eyes = at + Vector2(18, 0).rotated(angle) * zoom
	var eye_tint = Color("ffac7d").lerp(Color("ffe9b3"), ready)
	for side in [-1.0, 1.0]:
		var offset = Vector2(0, side * 3.9).rotated(angle) * zoom
		canvas.draw_circle(eyes + offset, (1.9 + .8 * ready) * zoom, eye_tint)
	if ready > 0.0:
		Art.stamp(canvas, "haze", eyes, Vector2.ONE * (22.0 + 16.0 * ready) * zoom, angle, Color(eye_tint, .72 * ready))

static func paint_web(canvas, span: Dictionary, strength: float, laid: bool):
	var from: Vector2 = canvas.world(span.pos)
	var to: Vector2 = canvas.world(span.end)
	var width: float = span.radius * canvas.zoom
	var ink = Color("ffd095") if laid else Color("ff8c61")
	canvas.draw_line(from, to, Color(ink, (.17 if laid else .09) * strength), width * 2.0, true)
	var tint = Color(ink, strength * (1.0 if laid else .58))
	_stamp_silk(canvas, from.lerp(to, .5), Vector2(from.distance_to(to), width * 2.0), from.angle_to_point(to), STICKY_SILK, tint)

static func _stamp_silk(canvas: CanvasItem, at: Vector2, size: Vector2, angle: float, region: Rect2, color: Color):
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect_region(SILK, Rect2(-size * .5, size), region, color)
	canvas.draw_set_transform(Vector2.ZERO)
