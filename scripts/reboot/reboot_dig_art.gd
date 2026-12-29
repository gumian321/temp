extends RefCounted
## 接触时壁面渗出岩粉，收颚后剥下的岩片从虫头两侧飞出。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const CombatArt = preload("res://scripts/combat_art.gd")
const FLAKES := [
	Rect2(25, 691, 91, 104), Rect2(164, 648, 63, 54), Rect2(218, 685, 52, 46),
	Rect2(237, 721, 63, 97), Rect2(102, 799, 67, 85), Rect2(208, 842, 68, 60),
]

static func face(c: CanvasItem, cave):
	var load_amount := float(cave.jaw_load)
	if load_amount > 0.0:
		var at: Vector2 = cave.jaw_contact + cave.jaw_axis * 14.0
		var angle: float = cave.jaw_axis.angle()
		var span := Vector2(28, 41) + Vector2(36, 48) * load_amount
		Folio.stamp(c, "dust", at, span, angle, Color("#e6cea3", 0.56 * load_amount))
	var age := float(cave.chip_clock - cave.struck_at)
	if age >= 0.25:
		return
	var p: Vector2 = cave.struck_point
	var axis: Vector2 = cave.struck_axis
	var scale := 1.65 if cave.struck_dash else 1.0
	var tone := Color("#ffbc65") if cave.struck_ore else Color("#ead7b6")
	var flare := 1.0 - smoothstep(0.018, 0.104, age)
	if flare > 0.0:
		Folio.stamp(c, "chips", p + axis * 21.0, Vector2(42, 50) * scale, axis.angle() + PI * 0.5, Color(tone, 0.90 * flare))
	var u := age / 0.25
	for side: float in [-1.0, 1.0]:
		var out := axis.rotated(side * 1.94)
		var at := p + out * (19.0 + 45.0 * (2.0 - u) * u) * scale
		var size := Vector2(56, 26) * (0.68 + u) * scale
		Folio.stamp(c, "dust", at, size, (-out).angle(), Color(tone, 0.52 * (1.0 - u)))

static func flake(c: CanvasItem, chip: Dictionary, age: float, alpha: float):
	# 石片在地面投影上减速，第一次落地后再短跳一下，阴影留在投影处。
	var slide := age * (1.0 - age * 1.14)
	var base: Vector2 = chip.pos + chip.v * slide
	var lift := float(chip.lift)
	var height := age * (lift - 640.0 * age)
	if height < 0.0:
		var bounce := age - lift / 640.0
		height = maxf(0.0, bounce * (0.33 * lift - 640.0 * bounce))
	var src: Rect2 = FLAKES[int(chip.angle) % FLAKES.size()]
	var size := src.size * (float(chip.size) * 3.65 / maxf(src.size.x, src.size.y))
	var ink := Color(chip.color).lerp(Color.WHITE, 0.31)
	var turn := float(chip.angle) + slide * float(chip.spin) * 2.4
	CombatArt.stamp(c, "shadow", base, size * Vector2(1.12, 0.62), turn, Color(0, 0, 0, 0.54 * alpha))
	c.draw_set_transform(base - Vector2(0.0, height), turn)
	c.draw_texture_rect_region(Folio.TRACES, Rect2(-size * 0.5, size), src, Color(ink, alpha))
	c.draw_set_transform(Vector2.ZERO)
