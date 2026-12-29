extends Control
## 标题标本。每片背甲、每条腿及两根触须分别由关节带动，并在页岩板上投下爪尖收敛影、背甲剪影与标本针穿刺裂痕。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")
const Props = preload("res://scripts/reboot/reboot_props.gd")
const UI = preload("res://scripts/game_ui.gd")
const STONE = preload("res://assets/reboot/folio/ink_slate.png")
const GOLD := Color("ebc383")
const PAPER := Color("e8e4d8")
const MUTED := Color("a9aca2")
const REST := [
	Vector2(221,326), Vector2(263,265), Vector2(324,230), Vector2(394,228),
	Vector2(458,254), Vector2(514,295), Vector2(576,316), Vector2(637,306),
	Vector2(689,271), Vector2(716,223), Vector2(710,171), Vector2(678,132),
	Vector2(638,106), Vector2(618,76), Vector2(631,49), Vector2(664,39),
	Vector2(700,43), Vector2(731,54), Vector2(761,61), Vector2(787,59),
]
const WIDTHS := [151, 145, 140, 139, 138, 135, 133, 129, 121, 111, 101, 91, 84, 74, 65, 57, 52, 47, 42, 35]
const MIDDLE := Vector2(0.5, 0.5)
var joints := PackedVector2Array()
var clock := 0.0
var turn := 0.0
var listening := 0.0
var pin_tap := 0.0

func _init():
	name = "TitleSpecimen"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	joints.resize(REST.size())
	_pose()

func _process(dt: float):
	if not is_visible_in_tree():
		return
	var previous := floori(clock * 48.0)
	clock += dt
	var cursor := get_local_mouse_position()
	var near := 1.0 - smoothstep(80.0, 340.0, cursor.distance_to(REST[0]))
	var offset := angle_difference(2.21, REST[0].angle_to_point(cursor))
	turn = lerpf(turn, clampf(offset, -1.2, 1.2) * near, 1.0 - exp(-6.5 * dt))
	listening = lerpf(listening, near, 1.0 - exp(-8.0 * dt))
	pin_tap = lerpf(pin_tap, 1.0 - smoothstep(16, 104, cursor.distance_to(Vector2(545,483))), 1.0 - exp(-8.0 * dt))
	if previous != floori(clock * 48.0):
		_pose()
		queue_redraw()

func _pose():
	for i in REST.size():
		var f := float(i) / (REST.size() - 1)
		var wave := sin(clock * 2.4 - i * 0.51)
		var nudge := 0.8 + 0.8 * cos(f * TAU)
		joints[i] = REST[i] + Vector2((3.4 + 1.5 * nudge) * wave, (3.3 + 2.9 * nudge) * sin(clock * 1.83 - 0.62 * i))
	joints[0] += Vector2.from_angle(2.21 + turn) * (9.0 * listening + 3.5 * sin(clock * 3.4))
	joints[0].x -= 4.0 * turn

func _tangent(pts, i: int) -> float:
	return pts[mini(i + 1, REST.size() - 1)].angle_to_point(pts[maxi(0, i - 1)])

func _tile(id: String, pivot: Vector2, at: Vector2, angle: float, measure: Vector2, tint: Color = Color.WHITE):
	draw_set_transform(at, angle, Vector2(1, signf(measure.y)))
	var extent := measure.abs()
	draw_texture_rect(Folio.texture(id), Rect2(-pivot * extent, extent), false, tint)

# 锚定两端，画原画上的轴套到轴套，尖端落在页岩上。
func _link(id: String, a: Vector2, b: Vector2, start: Vector2, end: Vector2, mirror: float, thickness: float, color: Color):
	var axis := (end - start) * Vector2(1, mirror * thickness)
	var scale_factor := a.distance_to(b) / axis.length()
	draw_set_transform(a, a.angle_to_point(b) - axis.angle(), Vector2(1, mirror * thickness) * scale_factor)
	var tex := Folio.texture(id)
	draw_texture_rect(tex, Rect2(-start, tex.get_size()), false, color)

func _leg_ik(i: int, side: float) -> Dictionary:
	var w := float(WIDTHS[i])
	var theta := _tangent(REST, i)
	var normal := Vector2.from_angle(theta + side * PI * 0.5)
	var drive := Vector2.from_angle(theta)
	var lift := pow(maxf(0.0, sin(clock * 2.06 - i * 0.66 + side * 1.57)), 6.0)
	var rest: Vector2 = REST[i]
	var fan := clampf(0.34 - i * 0.065, -0.25, 0.32)
	var hip := joints[i] + normal * (0.342 * w)
	var contact := rest + (normal * (1.08 - lift * 0.085) + drive * (fan + lift * 0.08)) * w
	var ankle := contact - Vector2.from_angle(theta + side * (1.64 + 0.12 * lift)) * w * 0.308
	var delta := ankle - hip
	var radius := 0.31 * w
	var extension := sqrt(maxf(0.0, radius * radius - 0.25 * delta.length_squared()))
	var knee := hip.lerp(ankle, 0.5) + delta.normalized().orthogonal() * (extension * side)
	return {"hip": hip, "knee": knee, "ankle": ankle, "contact": contact, "lift": lift, "normal": normal}

func _leg_shadow(i: int, side: float) -> void:
	var ik: Dictionary = _leg_ik(i, side)
	var lift: float = ik.lift
	var hip_s: Vector2 = Vector2(ik.hip) + Vector2(8.0, 13.0)
	var knee_s: Vector2 = Vector2(ik.knee) + Vector2(6.0, 10.0) + Vector2(3.5, 5.5) * lift
	var ankle_s: Vector2 = Vector2(ik.ankle) + Vector2(3.0, 4.8) + Vector2(2.0, 3.5) * lift
	var tip_s: Vector2 = Vector2(ik.contact) + Vector2(1.0, 1.8) + Vector2(2.5, 4.0) * lift
	var sh := Color(0.015, 0.015, 0.015, 0.44 - 0.14 * lift)
	draw_line(hip_s, knee_s, sh, 6.2, true)
	draw_line(knee_s, ankle_s, sh, 4.6, true)
	draw_line(ankle_s, tip_s, sh, 2.8, true)
	draw_circle(tip_s, 4.4 * (1.0 - 0.32 * lift), Color(0.01, 0.01, 0.01, 0.54 * (1.0 - 0.35 * lift)))

func _leg(i: int, side: float):
	var ik: Dictionary = _leg_ik(i, side)
	var normal: Vector2 = ik.normal
	var shade := 0.66 if normal.y < 0 else 0.99
	var fg := Color(shade * 1.01, shade * 0.99, shade * 0.95, 1.0)
	_link("claw", ik.ankle, ik.contact, Vector2(24,40), Vector2(246,125), side, 0.92, fg)
	_link("shin", ik.knee, ik.ankle, Vector2(24,35), Vector2(267,73), side, 1.28, fg)
	_link("femur", ik.hip, ik.knee, Vector2(34,59), Vector2(270,69), side, 1.02, fg)

func _antenna(base: Vector2, heading: float, side: float, shadow := false):
	var at := base
	var length := 184.0 if side > 0.0 else 211.0
	var sh_col := Color(0.015, 0.015, 0.015, 0.46)
	for k in 12:
		var v := k / 11.0
		var offset := sin(clock * 2.45 - v * 2.28 + side * 1.03)
		var ang := heading + side * (1.03 - 1.26 * v * v) + 0.20 * offset + turn * 0.15
		var thick := lerpf(11.0, 2.6, v)
		var link := length / 12.0
		var base_part := k < 4
		var tex := Folio.texture("antenna" if base_part else "whip")
		var crop := tex.region
		var run := 4 if base_part else 8
		crop.size.x /= run
		crop.position.x += (k if base_part else k-4) * crop.size.x
		var draw_at := at + (Vector2(lerpf(9.0, 3.0, v), lerpf(14.0, 5.0, v)) if shadow else Vector2.ZERO)
		draw_set_transform(draw_at, ang)
		draw_texture_rect_region(tex.atlas, Rect2(-0.75,-thick * 0.5,link + 1.5,thick), crop, sh_col if shadow else Color.WHITE)
		at += Vector2.from_angle(ang) * link

func _head(shadow := false):
	var home := joints[0]
	var heading := _tangent(joints, 0) + 0.06 * sin(clock * 2.15) + turn * 0.25
	var snap := pow(maxf(0.0, sin(clock * 3.6)), 10.0)
	var sh_off := Vector2(10.0, 16.0) if shadow else Vector2.ZERO
	var tint := Color(0.015, 0.015, 0.015, 0.52) if shadow else Color(1.03, 1.01, 0.97, 1.0)
	for side in [-1.0, 1.0]:
		_antenna(home + Vector2(36, 46 * side).rotated(heading), heading, side, shadow)
		var socket := home + Vector2(51, 24 * side).rotated(heading) + sh_off
		var spread := 0.25 + 0.051 * sin(clock * 3.15 + side * 0.55) - snap * 0.20
		var jaw_size := Vector2(86, -side * 59)
		if shadow:
			_tile("tusk", MawArt.TUSK_HINGE, socket, heading + side * spread, jaw_size, tint)
		else:
			MawArt.tusk(self, socket, heading + side * spread, jaw_size, clock, tint)
	_tile("diadem", MIDDLE, home + sh_off, heading, Vector2(163, 149), tint)

func _plate_id(i: int, tail: int) -> String:
	var id := "backplate" if i % 4 == 0 else "shieldplate"
	if i == 1: id = "neckplate"
	elif i == tail: id = "tailplate"
	elif i > 13: id = "shortplate"
	return id

func _draw_cavern_stage() -> void:
	# 幽窟暖光标本灯池（无矩形外框，让页岩自然浮现于深穴微光之中）
	var lamp := Vector2(456.0, 336.0)
	var breathe: float = 1.0 + 0.035 * sin(clock * 1.45)
	draw_set_transform(lamp, -0.08, Vector2(1.0, 0.56) * breathe)
	draw_circle(Vector2.ZERO, 430.0, Color("241d14", 0.14))
	draw_circle(Vector2.ZERO, 320.0, Color("382b1b", 0.16))
	draw_circle(Vector2.ZERO, 210.0, Color("4f3b23", 0.15))
	draw_set_transform(Vector2.ZERO)
	# 暗影边缘极淡的岩层化石木刻底纹，融入洞穴暗部
	Folio.fit(self, "ammonite", Vector2(118.0, 456.0), 148.0, -0.36, Color(PAPER, 0.035))
	Folio.fit(self, "shale", Vector2(804.0, 152.0), 164.0, 0.22, Color(PAPER, 0.032))

func _draw_dust_motes(foreground: bool) -> void:
	var start_idx: int = 12 if foreground else 0
	var end_idx: int = 22 if foreground else 12
	for k in range(start_idx, end_idx):
		var fk := float(k)
		var base_x: float = 74.0 + fposmod(fk * 137.4, 760.0)
		var base_y: float = 56.0 + fposmod(fk * 89.7, 492.0)
		var drift := Vector2(
			sin(clock * (0.42 + fposmod(fk * 0.07, 0.31)) + fk * 1.7) * (14.0 + fposmod(fk * 3.1, 12.0)),
			cos(clock * (0.34 + fposmod(fk * 0.05, 0.27)) + fk * 2.3) * (10.0 + fposmod(fk * 2.4, 9.0)) - sin(clock * 0.22 + fk) * 6.0
		)
		var pulse: float = 0.5 + 0.5 * sin(clock * (1.3 + fposmod(fk * 0.19, 0.9)) + fk * 2.9)
		var rad: float = (1.9 if (k % 3 == 0) else 1.3) * (0.85 + 0.30 * pulse)
		var col: Color = GOLD if (k % 2 == 0) else PAPER
		var alpha: float = (0.10 + 0.22 * pulse) if foreground else (0.06 + 0.13 * pulse)
		var at := Vector2(base_x, base_y) + drift
		draw_circle(at, rad * 2.1, Color(col, alpha * 0.24))
		draw_circle(at, rad, Color(col, alpha))

func _draw():
	_draw_cavern_stage()
	_draw_dust_motes(false)
	# 页岩标本台沉降底座投影与暖调顶光
	draw_texture_rect(STONE, Rect2(20, 148, 877, 452), false, Color(0.01, 0.01, 0.01, 0.66))
	draw_texture_rect(STONE, Rect2(10, 132, 877, 452), false, Color(1.26, 1.24, 1.20))

	# 岩石表面菌丛与矿石接触阴影
	for spot in [Vector3(166, 186, 42), Vector3(269, 184, 38), Vector3(791, 258, 30), Vector3(153, 198, 44), Vector3(736, 454, 48)]:
		draw_set_transform(Vector2(spot.x, spot.y), 0.0, Vector2(1.0, 0.44))
		draw_circle(Vector2.ZERO, spot.z, Color(0.01, 0.01, 0.01, 0.46))
	draw_set_transform(Vector2.ZERO)

	var wind := 0.16 * sin(clock * 2.25)
	Props.paint(self, "fern", Vector2(166,141), 134, clock, wind, 0.52)
	Props.paint(self, "fungus", Vector2(269,142), 112, clock + 0.92, 0.0, 0.75)
	Props.paint(self, "fern", Vector2(791,228), 91, clock + 1.8, -wind, 0.47)
	Folio.fit(self, "copperstone", Vector2(153,182), 105, -0.31, Color(0.66,0.65,0.63))
	Folio.fit(self, "slate", Vector2(736,434), 132, 0.38)
	Folio.fit(self, "salt", Vector2(726,442), 61, 0.15, Color(0.68,0.7,0.70))

	# 1. 背甲、尾钩与头颚在页岩上的整体剪影投射（落在步足下方）
	var tail := joints.size() - 1
	var sh_body := Color(0.015, 0.015, 0.015, 0.50)
	var sh_off := Vector2(9.5, 15.5)
	var tail_dir := _tangent(joints, tail)
	for side in [-1.0, 1.0]:
		var spread_s: float = 0.37 + 0.11 * sin(clock * 3.7 + side * 0.24)
		_tile("tailhook", Vector2(0.115,0.60), joints[tail] + Vector2(0, 6 * side).rotated(tail_dir) + sh_off, tail_dir + PI - side * spread_s, Vector2(76, side * 31), sh_body)
	for i in range(tail, 0, -1):
		var sw := float(WIDTHS[i])
		var sspan := 0.94 if i > 13 else 0.97
		var sshimmy := 0.036 * sin(clock * 2.52 - i * 0.55)
		_tile(_plate_id(i, tail), MIDDLE, joints[i] + sh_off, _tangent(joints, i) + sshimmy, Vector2(sw * sspan, sw), sh_body)
	_head(true)
	draw_set_transform(Vector2.ZERO)

	# 2. 38 条步足向落岩爪尖收敛的接触投影
	for i in range(REST.size()-2, 0, -1):
		for side in [-1.0, 1.0]:
			_leg_shadow(i, side)

	# 3. 高度不同的指节交错落地。先绘制所有脚，再用连续的腹膜和背板覆盖髋部。
	for i in range(REST.size()-2, 0, -1):
		for side in [-1.0, 1.0]:
			_leg(i, side)
	for i in range(1, REST.size()):
		var a := joints[i-1]
		var b := joints[i]
		_tile("membrane", MIDDLE, (a + b) * 0.5, b.angle_to_point(a), Vector2(a.distance_to(b) + 18, WIDTHS[i] * 0.70))
	for side in [-1.0, 1.0]:
		var spread: float = 0.37 + 0.11 * sin(clock * 3.7 + side * 0.24)
		_tile("tailhook", Vector2(0.115,0.60), joints[tail] + Vector2(0, 6 * side).rotated(tail_dir), tail_dir + PI - side * spread, Vector2(76, side * 31))
	for i in range(tail, 0, -1):
		var id := _plate_id(i, tail)
		var w := float(WIDTHS[i])
		var span := 0.94 if i > 13 else 0.97
		var shimmy := 0.036 * sin(clock * 2.52 - i * 0.55)
		var u_arch: float = 1.0 - float(i) / float(tail)
		var ridge: float = 0.90 + 0.10 * sin(u_arch * PI * 0.78) + 0.032 * sin(clock * 1.81 - i * 0.47)
		_tile(id, MIDDLE, joints[i], _tangent(joints, i) + shimmy, Vector2(w * span, w), Color(ridge * 1.03, ridge * 1.00, ridge * 0.96))
	_head(false)
	draw_set_transform(Vector2.ZERO)

	# 前景植被与铜矿接触阴影
	for fspot in [Vector3(192, 536, 32), Vector3(792, 456, 42), Vector3(704, 502, 36)]:
		draw_set_transform(Vector2(fspot.x, fspot.y), 0.0, Vector2(1.0, 0.44))
		draw_circle(Vector2.ZERO, fspot.z, Color(0.01, 0.01, 0.01, 0.50))
	draw_set_transform(Vector2.ZERO)
	Props.paint(self, "fern", Vector2(192,506), 91, clock + 2.9, -wind, 0.54)
	Props.paint(self, "fungus", Vector2(792,413), 119, clock + 1.5, 0.0, 0.79)
	Folio.fit(self, "copperstone", Vector2(704,486), 89, 0.29)

	# 黄铜标本针：针尖入岩穿刺裂纹、斜向透视投射阴影与实体铜针
	var pin_head := Vector2(591, 466)
	var pin_ang: float = PI - 0.25 + pin_tap * sin(12.0 * clock) * 0.043
	var pin_dir := Vector2.from_angle(pin_ang)
	var pin_tip: Vector2 = pin_head + pin_dir * (249.0 * 0.88)
	var pin_shadow_head: Vector2 = pin_head + Vector2(11.0, 19.0)
	var pin_perp := (pin_shadow_head - pin_tip).normalized().orthogonal()
	draw_circle(pin_tip, 5.5, Color(0.01, 0.01, 0.01, 0.68))
	for crack_ang in [-0.7, 0.45, 2.35]:
		draw_line(pin_tip, pin_tip + Vector2.from_angle(crack_ang) * 11.0, Color(0.02, 0.02, 0.02, 0.52), 1.3, true)
	draw_arc(pin_tip, 7.5, 0.0, TAU, 20, Color(GOLD, 0.22 + 0.14 * pin_tap), 1.0, true)
	var shaft_sh := PackedVector2Array([
		pin_tip,
		pin_shadow_head + pin_perp * 5.0,
		pin_shadow_head - pin_perp * 5.0,
	])
	draw_colored_polygon(shaft_sh, Color(0.01, 0.01, 0.01, 0.46))
	draw_set_transform(pin_shadow_head, pin_ang - PI, Vector2(0.55, 1.0))
	draw_circle(Vector2.ZERO, 24.0, Color(0.01, 0.01, 0.01, 0.44))
	draw_set_transform(Vector2.ZERO)
	_tile("pinhead", Vector2(0.1,0.5), pin_head, pin_ang, Vector2(249, 66), Color(1.04, 1.01, 0.96))
	draw_set_transform(Vector2.ZERO)
	_draw_dust_motes(true)


