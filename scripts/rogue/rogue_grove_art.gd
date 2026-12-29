extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const Brood = preload("res://scripts/brood_theme.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const UI = preload("res://scripts/game_ui.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const ATLAS = preload("res://assets/combat_generated/grove_ward_room.png")
const RIDGE = Rect2(48, 180, 868, 347)
const GUARD = Rect2(1050, 130, 568, 454)
const SOURCE = Rect2(1776, 236, 311, 269)
const CRYSTAL_LIGHT = Color("97e9cc")
const RAM_CAPTION = Color("ffe0a1")
const RAM_SIZE = Vector2(105, 83)

static func paint_ridge(canvas, visible: Rect2):
	var center = Ironjaw.GROVE_ARMOR_RIDGE
	if not visible.grow(206.0).has_point(center): return
	var at: Vector2 = canvas.world(center)
	var zoom: float = canvas.zoom
	var size = Ironjaw.GROVE_ARMOR_RIDGE_RADII * Vector2(2.16, 2.33) * zoom
	Art.stamp(canvas, "shadow", at + Vector2(0, 13) * zoom, size * Vector2(1.04, 1.09),
		Ironjaw.GROVE_ARMOR_RIDGE_ANGLE, Color(0, 0, 0, .78))
	_stamp(canvas, at, size, Ironjaw.GROVE_ARMOR_RIDGE_ANGLE, RIDGE, Color.WHITE)

static func paint_visible_ridge(canvas, run, visible: Rect2):
	var center = Ironjaw.GROVE_ARMOR_RIDGE
	var distance = Vector2(run.pos).distance_to(center)
	if distance >= 418.0 or not visible.grow(206.0).has_point(center): return
	var surface: Vector2 = run.clip_to_cave(run.pos, center)
	var local = (surface - center).rotated(-Ironjaw.GROVE_ARMOR_RIDGE_ANGLE) / Ironjaw.GROVE_ARMOR_RIDGE_RADII
	if local.length_squared() > 1.50: return
	var size = Ironjaw.GROVE_ARMOR_RIDGE_RADII * Vector2(2.16, 2.33) * canvas.zoom
	var light = .66 * (1.0 - smoothstep(326.0, 418.0, distance))
	_stamp(canvas, canvas.world(center), size, Ironjaw.GROVE_ARMOR_RIDGE_ANGLE, RIDGE, Color("c5e7d8", light))

static func paint_enemy(canvas, enemy: Dictionary, elapsed: float, tint: Color):
	var shield_source: bool = enemy.room_skill == "grove_shield_source"
	var at: Vector2 = canvas.world(enemy.pos)
	var zoom: float = canvas.zoom
	var size = (Vector2(64, 54) if shield_source else RAM_SIZE) * zoom
	var pulse = 1.0 + .026 * sin(elapsed * 7.0) if shield_source else 1.0
	if enemy.room_skill == "grove_ram":
		if enemy.windup: size *= Vector2(.90, 1.14)
		elif enemy.charge > 0.0: size *= Vector2(1.13, .89)
	Art.stamp(canvas, "shadow", at + Vector2(0, 8) * zoom, size * .88, enemy.angle, Color(0, 0, 0, .68))
	at += Vector2.UP * float(enemy.get("drill_lift", 0.0)) * zoom
	_stamp(canvas, at, size * pulse, enemy.angle + float(enemy.get("drill_tilt", 0.0)),
		SOURCE if shield_source else GUARD, Color.WHITE.lerp(tint, .27))

static func paint_ram(canvas, enemy: Dictionary, elapsed: float, shell_fall: float, tint: Color):
	var at: Vector2 = canvas.world(enemy.pos)
	var zoom: float = canvas.zoom
	var lift := Vector2.UP * float(enemy.get("drill_lift", 0.0)) * zoom
	at += lift
	var label = ExpeditionText.text("晶甲冲锋虫")
	var bar = Rect2(at - Vector2(32, enemy.radius + 28) * zoom, Vector2(64, 6) * zoom)
	if enemy.ram_armor > 0.0:
		paint_enemy(canvas, enemy, elapsed, tint)
		var armor = Rect2(bar.position + Vector2.UP * 10.0 * zoom, Vector2(64, 7) * zoom)
		canvas.draw_rect(armor.grow(zoom), Color("26232b"))
		armor.size.x *= enemy.ram_armor / enemy.ram_armor_max
		canvas.draw_rect(armor, Catalog.ELEMENT_COLORS[enemy.element].lerp(Color.WHITE, .28))
		for notch in range(1, 5):
			var edge = armor.position + Vector2.RIGHT * bar.size.x * notch / 5.0
			canvas.draw_line(edge, edge + Vector2.DOWN * armor.size.y, Color("26232b"), zoom)
	else:
		var age: float = elapsed - enemy.ram_broke_at
		var split = clampf(age / shell_fall, 0.0, 1.0)
		var shake = sin(age * 36.0) * (1.0 - split) * .13
		_ram_body(canvas, at - lift, enemy.angle + shake, Vector2(71, 62) * zoom, Color.WHITE.lerp(tint, .30),
			lift, float(enemy.get("drill_tilt", 0.0)))
		if split < 1.0:
			label = ExpeditionText.text("破甲")
			var half = Vector2(RAM_SIZE.x, RAM_SIZE.y * .5)
			for side in [-1, 1]:
				var region = Rect2(GUARD.position, GUARD.size * Vector2(1.0, .5))
				if side > 0: region.position.y += region.size.y
				var offset = Vector2(-split * 13.0, side * (half.y * .5 + split * 31.0))
				_stamp(canvas, at + offset.rotated(enemy.angle) * zoom, half * zoom,
					enemy.angle + side * split * .48, region, Color(Color.WHITE, 1.0 - smoothstep(.36, 1.0, split)))
		elif enemy.recover > 0.0:
			label = ExpeditionText.text("弱点暴露")
	canvas.draw_rect(bar.grow(zoom), Color("242126"))
	bar.size.x *= clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
	canvas.draw_rect(bar, Color("ff6989"))
	_ram_label(canvas, at, label, 1.0)

static func paint_fallen_ram(canvas, effect: Dictionary):
	var age: float = effect.total - effect.life
	var topple = smoothstep(0.0, .36, age)
	var alpha = 1.0 - smoothstep(effect.total * .60, effect.total, age)
	var at: Vector2 = canvas.world(effect.pos)
	var zoom: float = canvas.zoom
	var drift = Vector2.from_angle(effect.angle) * (-9.0 * topple) * zoom
	var size = Vector2(71, 62).lerp(Vector2(76, 36), topple) * zoom
	_ram_body(canvas, at + drift, effect.angle + .84 * topple, size, Color(Color.WHITE.lerp(Color("ae9189"), topple), alpha))
	_ram_label(canvas, at, ExpeditionText.text("已击败"), alpha)

static func _ram_body(canvas, at: Vector2, angle: float, size: Vector2, tint: Color,
		lift := Vector2.ZERO, tilt := 0.0):
	Art.stamp(canvas, "shadow", at + Vector2.DOWN * 5.0 * canvas.zoom, size, angle, Color(0, 0, 0, tint.a * .68))
	canvas.draw_set_transform(at + lift, angle + PI * .5 + tilt)
	var local_size = Vector2(size.y, size.x)
	canvas.draw_texture_rect(Brood.texture("enemy_beetle"), Rect2(-local_size * .5, local_size), false, tint)
	canvas.draw_set_transform(Vector2.ZERO)

static func _ram_label(canvas, at: Vector2, label: String, alpha: float):
	var start = at + Vector2(-80, 58.0 * canvas.zoom)
	canvas.draw_string_outline(UI.font(), start, label, HORIZONTAL_ALIGNMENT_CENTER, 160, 19, 4, Color(.10, .08, .10, alpha))
	canvas.draw_string(UI.font(), start, label, HORIZONTAL_ALIGNMENT_CENTER, 160, 19, Color(RAM_CAPTION, alpha))

static func paint_link(canvas, from: Vector2, to: Vector2, elapsed: float):
	var start: Vector2 = canvas.world(from)
	var finish: Vector2 = canvas.world(to)
	var zoom: float = canvas.zoom
	var beat = .5 + .5 * sin(elapsed * 5.3)
	canvas.draw_line(start, finish, Color(CRYSTAL_LIGHT, .22 + beat * .09), 11.0 * zoom, true)
	canvas.draw_line(start, finish, Color("d4ffe9", .75 + beat * .17), 2.5 * zoom, true)
	Art.stamp(canvas, "haze", start, Vector2.ONE * (46.0 + beat * 9.0) * zoom, 0.0, Color(CRYSTAL_LIGHT, .59))
	for index in 4:
		var phase = fposmod(elapsed * 1.55 + index * .25, 1.0)
		var at = start.lerp(finish, phase)
		Art.stamp(canvas, "glint", at, Vector2(20.0, 8.0) * zoom, start.angle_to_point(finish), Color("eeffe5", .84))

static func _stamp(canvas: CanvasItem, at: Vector2, size: Vector2, angle: float, region: Rect2, tint: Color):
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect_region(ATLAS, Rect2(-size * .5, size), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)
