extends RefCounted
## 三分钟模式的摄食与体节脉冲。
const EnemyRig = preload("res://scripts/reboot/reboot_enemy_rig.gd")
const Enemies = preload("res://scripts/reboot/reboot_enemies.gd")
const INTAKE_SECONDS := 0.24
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")

static func _draw_intake(c: CanvasItem, cent, bolus: Dictionary, u: float, axis: Vector2):
	var start: Vector2 = bolus.from_at
	var mouth: Vector2 = cent.head + axis * 42.0
	var pull := smoothstep(0.0, 0.75, u)
	var close := smoothstep(0.66, 1.0, u)
	var at := start.lerp(mouth, pull).lerp(cent.head, close)
	var col: Color = bolus.color
	if at.distance_squared_to(mouth) > 16.0 * 16.0:
		Cels.once(c, Cels.THREAD, u, (mouth + at) * 0.5, Vector2(at.distance_to(mouth), 16), at.angle_to_point(mouth), Color(col, 0.89))
	# 吸入时也不让地上的残肢重新出现，活吞仍显示整只猎物。
	if bolus.live:
		var kind: String = bolus.kind
		var width := 32.0
		if EnemyRig.BODIES.has(kind):
			width = float(Enemies.ARCHETYPES[kind].radius) * float(EnemyRig.BODIES[kind][2])
		var angle := lerp_angle(start.angle_to_point(cent.head), axis.angle() + PI, pull)
		var span := maxf(1.0, width * (1.0 - 0.42 * pull) * (1.0 - close))
		if not Folio.REGIONS.has(kind):
			kind = "boss_chunk"
		Parts.fit(c, kind, at, span, u * 2.0, angle, Color(Color.WHITE, 1.0 - close))
	if u > 0.55:
		Cels.once(c, Cels.SHARDS, (u - 0.55) / 0.45, mouth, Vector2.ONE * 44.0, 0.0, Color(1, 1, 1, 0.85))

static func draw_body_bulges(c: CanvasItem, run, t: float) -> void:
	if run == null or run.digestion == null: return
	var dig = run.digestion
	var cent = run.centipede
	for i in cent.segments.size():
		var pos: Vector2 = cent.segment_positions[i]
		var angle: float = cent.segment_angles[i]
		var buff: Dictionary = cent.segments[i].get("digest_buff", {})
		if float(buff.get("until", -INF)) > t:
			var remaining := clampf((float(buff.until) - t) / 1.75, 0.0, 1.0)
			var color: Color = buff.color
			Parts.fit(c, "wings", pos, 66 + 4 * sin(t * 9 + i), t * 3.2 + i, angle + PI * 0.5, Color(color, 0.20 + 0.30 * remaining))
	if dig.boluses.is_empty(): return
	var spine: Array[Vector2] = [cent.head]
	for p: Vector2 in cent.segment_positions:
		spine.append(p)
	# tail_pos 与末节中心重合，画到尾甲末端才能看到最后一段移动。
	spine.append(cent.tail_pos - Vector2.from_angle(cent.tail_angle) * 36.0)
	var max_idx := spine.size() - 1
	for bolus in dig.boluses:
		var age := float(bolus.progress) * float(bolus.duration)
		if age < INTAKE_SECONDS:
			_draw_intake(c, cent, bolus, age / INTAKE_SECONDS, cent.facing)
			continue
		var p := inverse_lerp(INTAKE_SECONDS, float(bolus.duration), age)
		var f_idx := p * float(max_idx)
		var low := clampi(floori(f_idx), 0, max_idx)
		var high := clampi(low + 1, 0, max_idx)
		var at := spine[low].lerp(spine[high], f_idx - float(low))
		var span := (28.0 if str(bolus.trait) in ["apex", "boss_chunk"] else 22.0) * (1.0 + 0.10 * sin(t * 12.0 + float(bolus.uid)))
		var axis := spine[low].angle_to_point(spine[high])
		var b_col := Color(bolus.color)
		c.draw_circle(at, span * 0.56, Color(0.06, 0.05, 0.04, 0.58))
		c.draw_arc(at, span * 0.52, 0.0, TAU, 16, Color(b_col, 0.45), 1.8, true)
		Parts.fit(c, "cocoon", at, span, t * 1.7, axis + 0.88, b_col.lerp(Color.WHITE, 0.23))
