extends "res://scripts/cave_world.gd"

const Art = preload("res://scripts/combat_art.gd")
const SEED = 555
const PACK = [Vector2(119, -122), Vector2(196, -64), Vector2(-178, 26), Vector2(196, 64), Vector2(119, 122), Vector2(68, 0)]
const SINGLE = Vector2(112, -22)
const BOSS = Vector2(206, -18)
const COLOR_SCALE = Color("81918a")
const COLOR_TARGET = Color("ad9a79")

func original_solid(cell: Vector2i) -> bool:
	var at = ((Vector2(cell) + Vector2.ONE * .5) * CELL).abs()
	var corner = (at - Vector2(365, 146)).max(Vector2.ZERO)
	return corner.length() > 121.0 + float(noise_id(cell, 193) % 11) - 5.0

func nearby(_area: Rect2) -> Array:
	return []

func original_ore(_cell: Vector2i) -> int:
	return 0

func can_excavate(_cell: Vector2i) -> bool:
	return false

static func chain_pack() -> Array:
	var targets := PACK.duplicate()
	# Give the first target a neighbor within one hop of the standard starting position.
	targets[2] = Vector2(-96, 26)
	return targets


static func paint_floor(canvas: CanvasItem, world, formation: String, pack: Array = PACK):
	var center: Vector2 = world.world(Vector2(0, 0))
	var zoom: float = world.zoom
	Art.stamp(canvas, "haze", center, Vector2(900, 500) * zoom, 0.0, Color(.38, .45, .40, .36))
	for x in range(-352, 353, 88):
		for y in range(-132, 133, 66):
			var at: Vector2 = world.world(Vector2(x, y))
			canvas.draw_line(at - Vector2(4, 0) * zoom, at + Vector2(4, 0) * zoom, Color(COLOR_SCALE,.30), 1.0 * zoom)
			canvas.draw_line(at - Vector2(0, 4) * zoom, at + Vector2(0, 4) * zoom, Color(COLOR_SCALE,.30), 1.0 * zoom)
	for y in [-176.0, 176.0]:
		var start: Vector2 = world.world(Vector2(-375, y))
		var stop: Vector2 = world.world(Vector2(375, y))
		canvas.draw_dashed_line(start, stop, Color(COLOR_SCALE, .50), 1.8 * zoom, 12.0 * zoom, true, true)
		for x in range(-352, 353, 44):
			var at: Vector2 = world.world(Vector2(x, y))
			var mark = -signf(y) * (14.0 if x % 88 == 0 else 7.0)
			canvas.draw_line(at, at + Vector2(0, mark) * zoom, Color(COLOR_SCALE, .48), 1.7 * zoom, true)
	canvas.draw_arc(center, 66.0 * zoom, 0, TAU, 54, Color(COLOR_SCALE, .42), 1.6 * zoom, true)
	for i in 4:
		var axis = Vector2.from_angle(PI * .25 + float(i) * PI * .5)
		var at = center + axis * 66.0 * zoom
		canvas.draw_line(at - axis * 6.0 * zoom, at + axis * 7.0 * zoom, Color(COLOR_SCALE, .65), 2.0 * zoom, true)
	var targets = pack if formation == "pack" else [BOSS if formation == "boss" else SINGLE]
	for point in targets:
		var at: Vector2 = world.world(point)
		var radius = (30.0 if formation == "pack" else 53.0) * zoom
		Art.stamp(canvas, "haze", at, Vector2.ONE * radius * 3.2, 0, Color(COLOR_TARGET, .26))
		canvas.draw_arc(at, radius, 0, TAU, 38, Color(COLOR_TARGET, .65), 1.8 * zoom, true)
		for i in 4:
			var axis = Vector2.from_angle(float(i) * PI * .5)
			canvas.draw_line(at + axis * radius * .87, at + axis * radius * 1.16,
				Color(COLOR_TARGET, .73), 1.8 * zoom, true)
