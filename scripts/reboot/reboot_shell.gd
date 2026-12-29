extends RefCounted
## 战场、试招和装配共用一套标本级头冠、三节步足、凹槽鞍座与双钩尾铗。保留脚尖落点与触须的物理解算。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")
const Legs = preload("res://scripts/centipede_legs.gd")
const Flagella = preload("res://scripts/flagella.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Charcoal = preload("res://scripts/charcoal_art.gd")

const MIDDLE := Vector2(0.5, 0.5)

static func _tile(c: CanvasItem, id: String, pivot: Vector2, at: Vector2, angle: float, measure: Vector2, tint: Color):
	if tint.a <= 0.001:
		return
	var extent := measure.abs()
	if extent.x <= 0.01 or extent.y <= 0.01:
		return
	c.draw_set_transform(at, angle, Vector2(signf(measure.x) if measure.x != 0.0 else 1.0, signf(measure.y) if measure.y != 0.0 else 1.0))
	c.draw_texture_rect(Folio.texture(id), Rect2(-pivot * extent, extent), false, tint)

static func _limb_link(c: CanvasItem, id: String, a: Vector2, b: Vector2, start: Vector2, end: Vector2, mirror: float, thickness: float, tint: Color):
	var dist := a.distance_to(b)
	if dist < 0.25 or tint.a <= 0.001:
		return
	var axis := (end - start) * Vector2(1.0, mirror * thickness)
	var factor := dist / axis.length()
	c.draw_set_transform(a, a.angle_to_point(b) - axis.angle(), Vector2(1.0, mirror * thickness) * factor)
	var tex := Folio.texture(id)
	c.draw_texture_rect(tex, Rect2(-start, tex.get_size()), false, tint)

static func segment(c: CanvasItem, at: Vector2, angle: float, zoom: float, phase: float,
		poses: Array = [], tint := Color.WHITE):
	var femur_col := tint * Color(0.66, 0.61, 0.54, 1.0)
	var shin_col := tint * Color(0.84, 0.78, 0.68, 1.0)
	var claw_col := tint * Color(0.99, 0.93, 0.82, 1.0)
	for leg in (Legs.resting(phase) if poses.is_empty() else poses):
		var side := float(leg.side)
		var hip_w := at + Vector2(leg.root).rotated(angle) * zoom
		var knee_w := at + Vector2(leg.knee).rotated(angle) * zoom
		var foot_w := at + Vector2(leg.foot).rotated(angle) * zoom
		var lower_dir := knee_w.direction_to(foot_w)
		var ankle_w := knee_w.lerp(foot_w, 0.54) + lower_dir.orthogonal() * (side * 2.8 * zoom)
		_limb_link(c, "claw", ankle_w, foot_w, Vector2(24, 40), Vector2(246, 125), side, 1.02, claw_col)
		_limb_link(c, "shin", knee_w, ankle_w, Vector2(24, 35), Vector2(267, 73), side, 1.30, shin_col)
		_limb_link(c, "femur", hip_w, knee_w, Vector2(34, 59), Vector2(270, 69), side, 1.05, femur_col)

	var plate_id := "backplate" if posmod(roundi(phase * 1.3), 3) == 0 else "shieldplate"
	var shimmy := 0.024 * sin(phase * 0.82)
	_tile(c, plate_id, MIDDLE, at, angle + shimmy, Vector2(56.0, 58.0) * zoom, tint * Color(0.97, 0.91, 0.81, 1.0))
	c.draw_set_transform(Vector2.ZERO)
	Parts.paint(c, "saddle", at, Vector2(59.0, 53.0) * zoom, phase * 0.41, angle, tint * Color(0.94, 0.88, 0.78, 1.0), 0.66)

	# 暗炭深凹挂载杯座 + 黄铜甲缘铆钉，让浅色武器雕版在虫背与装配盘上清晰浮出。
	var sock_a := tint.a * (0.42 if tint.a < 0.5 else 0.95)
	if sock_a > 0.01:
		c.draw_circle(at, 20.2 * zoom, Color(0.58, 0.49, 0.35, 0.56 * sock_a))
		c.draw_circle(at, 18.4 * zoom, Color(0.086, 0.082, 0.074, 0.94 * sock_a))
		c.draw_arc(at, 17.3 * zoom, PI * 0.70, PI * 1.72, 16, Color(0.025, 0.022, 0.020, 0.82 * sock_a), 2.1 * zoom, true)
		c.draw_arc(at, 18.6 * zoom, -PI * 0.26, PI * 0.68, 16, Color(0.88, 0.75, 0.50, 0.64 * sock_a), 1.45 * zoom, true)
		for k in 4:
			var pin_at := at + Vector2.from_angle(angle + float(k) * PI * 0.5 + PI * 0.25) * (19.0 * zoom)
			c.draw_circle(pin_at, 1.3 * zoom, Color(0.86, 0.74, 0.49, 0.72 * sock_a))

static func head(c: CanvasItem, at: Vector2, angle: float, zoom: float, t: float, feelers: Array,
		activity := 0.0, tint := Color.WHITE, jaw_scale := 1.0, digging := Vector2.ZERO):
	at += Vector2.from_angle(angle) * digging.y * zoom
	var strands := Flagella.resting(t) if feelers.is_empty() else feelers
	var root_tint := tint * Color(0.96, 0.89, 0.77, 1.0)
	var tip_tint := tint * Color(0.82, 0.72, 0.56, 0.92)
	for pts in strands:
		var n_pts: int = pts.size()
		for k in range(n_pts - 1):
			var a_pt := at + Vector2(pts[k]).rotated(angle) * zoom
			var b_pt := at + Vector2(pts[k + 1]).rotated(angle) * zoom
			var seg_len := a_pt.distance_to(b_pt)
			if seg_len < 0.15:
				continue
			var v := float(k) / float(maxi(1, n_pts - 2))
			var thick := lerpf(6.2, 1.8, v) * zoom
			var base_part := k < 4
			var tex := Folio.texture("antenna" if base_part else "whip")
			var crop := tex.region
			var slices := 4 if base_part else 8
			crop.size.x /= float(slices)
			var idx := k if base_part else mini(7, int(float(k - 4) * 8.0 / float(maxi(1, n_pts - 5))))
			crop.position.x += float(idx) * crop.size.x
			c.draw_set_transform(a_pt, a_pt.angle_to_point(b_pt))
			c.draw_texture_rect_region(tex.atlas, Rect2(-0.6 * zoom, -thick * 0.5, seg_len + 1.2 * zoom, thick), crop, root_tint.lerp(tip_tint, v))

	var jaw_open := 0.14 + (0.5 + 0.5 * sin(t * lerpf(3.5, 19.0, activity))) * lerpf(0.11, 0.39, activity)
	if not digging.is_zero_approx():
		jaw_open = 0.22 + digging.x
	for side: float in [-1.0, 1.0]:
		var palp_at: Vector2 = at + Vector2(18.0, side * 7.2).rotated(angle) * zoom
		_tile(c, "claw", Vector2(0.10, 0.34), palp_at, angle + side * (jaw_open * 0.62 - 0.16),
			Vector2(21.0, -side * 12.5) * zoom * jaw_scale, tint * Color(0.76, 0.70, 0.60, 1.0))
		var socket: Vector2 = at + Vector2(21.5, side * 11.2).rotated(angle) * zoom
		MawArt.tusk(c, socket, angle + side * jaw_open, Vector2(39.0, -side * 26.5) * zoom * jaw_scale, t, tint)

	var forward := Vector2.from_angle(angle)
	_tile(c, "neckplate", MIDDLE, at - forward * (13.0 * zoom), angle, Vector2(50.0, 52.0) * zoom, tint * Color(0.85, 0.79, 0.70, 1.0))
	_tile(c, "diadem", MIDDLE, at + forward * (2.2 * zoom), angle + 0.016 * sin(t * 4.1), Vector2(64.0, 59.0) * zoom, tint * Color(1.0, 0.96, 0.87, 1.0))
	c.draw_set_transform(Vector2.ZERO)

static func tail(c: CanvasItem, at: Vector2, angle: float, zoom: float, head_only := false, tint := Color.WHITE, t := 0.0):
	var forward := Vector2.from_angle(angle)
	var base := at - forward * ((48.0 if head_only else 36.0) * zoom)
	var ortho := forward.orthogonal()
	for side: float in [-1.0, 1.0]:
		var spread: float = 0.35 + 0.10 * sin(t * 3.7 + side * 0.25)
		var hook_at: Vector2 = base - forward * (6.0 * zoom) + ortho * (side * 5.2 * zoom)
		_tile(c, "tailhook", Vector2(0.115, 0.60), hook_at, angle + PI - side * spread,
			Vector2(44.0, side * 19.0) * zoom, tint * Color(0.95, 0.88, 0.76, 1.0))
	_tile(c, "tailplate", MIDDLE, base + forward * (4.5 * zoom), angle, Vector2(45.0, 41.0) * zoom, tint * Color(0.94, 0.89, 0.79, 1.0))
	c.draw_set_transform(Vector2.ZERO)
