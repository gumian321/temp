extends RefCounted
## 只有生命值确实下降才浮出红字，短时间连续受伤合并。吸收量仅在血条边闪金。
const Art = preload("res://scripts/reboot/reboot_maw_art.gd")
const HOLD := 0.76
var hurt_at := -100.0
var lost := 0.0
var previous_hp := 0.0
var after_hp := 0.0
var incoming := Vector2.LEFT
var block_at := -100.0
var blocked := 0.0
var killed_at := -100.0
var chain := 0

func hurt(t: float, before: float, hp: float, direction: Vector2):
	if hp >= before:
		return
	if t - hurt_at > 0.36:
		lost = 0.0
		previous_hp = before
	else:
		previous_hp = maxf(previous_hp, before)
	lost += before - hp
	after_hp = maxf(hp, 0.0)
	hurt_at = t
	incoming = direction.normalized() if not direction.is_zero_approx() else Vector2.LEFT

func block(t: float, value: float):
	if value <= 0.0:
		return
	blocked = (blocked if t - block_at < 0.32 else 0.0) + value
	block_at = t

func killed(t: float):
	chain = 1 if t - killed_at > 1.10 else chain + 1
	killed_at = t

func trail_hp(t: float, current: float) -> float:
	return lerpf(maxf(previous_hp,current), current, smoothstep(0.26,0.78,t-hurt_at))

func draw(c: CanvasItem, head: Vector2, font: Font, t: float):
	var age := t - hurt_at
	# 伤口与来袭方向绑定，砸中瞬间向内收，数字留在头顶的同一位置并配深炭底衬与方向裂弧。
	if age >= 0.0 and age < HOLD:
		var recoil := smoothstep(0.0, 0.15, age)
		var alpha := 1.0 - smoothstep(0.43, HOLD, age)
		var px := roundi(29.0 + 10.0 * (1.0 - recoil))
		var label := "−%d" % maxi(1, roundi(lost))
		var at := head - Vector2(66, 54 + 17 * recoil + 15 * age)
		if age < 0.36:
			var slash_a := 1.0 - smoothstep(0.08, 0.36, age)
			var dir_ang := incoming.angle()
			var arc_r := 46.0 - 9.0 * recoil
			c.draw_arc(head, arc_r, dir_ang - 0.78, dir_ang + 0.78, 18, Color(0.09, 0.02, 0.02, 0.74 * slash_a), 7.0, true)
			c.draw_arc(head, arc_r, dir_ang - 0.66, dir_ang + 0.66, 16, Color(1.0, 0.34, 0.24, 0.92 * slash_a), 2.8, true)
			var flank := head + incoming * (59.0 - recoil * 19.0)
			Art.stamp(c, 13, flank, 65.0 + 18.0 * recoil, dir_ang, Color(1.55, 1.15, 1.0, 1.0 - smoothstep(0.1, 0.33, age)))
			Art.stamp(c, 12, head, 82.0 + 10.0 * recoil, dir_ang - 0.36, Color(1.6, 1.1, 1.0, 0.93 * (1.0 - smoothstep(0.03, 0.25, age))))
		var pill := Rect2(at.x + 28.0, at.y - float(px) * 0.82, 76.0, float(px) + 8.0)
		c.draw_rect(pill, Color(0.06, 0.025, 0.025, 0.56 * alpha))
		c.draw_line(Vector2(pill.position.x + 8.0, pill.end.y - 1.0), Vector2(pill.end.x - 8.0, pill.end.y - 1.0), Color(0.92, 0.32, 0.24, 0.68 * alpha), 1.6, true)
		c.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, 132, px, 8, Color(0.11, 0.025, 0.02, alpha))
		c.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, 132, px, Color(Color("#ff6d59") if age > 0.10 else Color("#fff3da"), alpha))
	elif t - block_at < 0.24:
		var b_age := t - block_at
		var b_fade := 1.0 - smoothstep(0.0, 0.24, b_age)
		var ring_r := 34.0 + 112.0 * b_age
		c.draw_arc(head, ring_r, 0.0, TAU, 24, Color(0.09, 0.07, 0.03, 0.55 * b_fade), 4.8, true)
		c.draw_arc(head, ring_r, 0.0, TAU, 24, Color(1.0, 0.84, 0.42, 0.88 * b_fade), 2.0, true)
		Art.stamp(c, 10, head, 48.0 + 176.0 * b_age, b_age * 1.4, Color(1.0, 0.82, 0.42, 0.88 * b_fade))
