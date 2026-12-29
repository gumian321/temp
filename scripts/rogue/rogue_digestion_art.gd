extends RefCounted

const CombatArt = preload("res://scripts/combat_art.gd")
const Digestion = preload("res://scripts/rogue/rogue_digestion.gd")

static func paint_ground_layer(canvas, run, visible_world: Rect2) -> void:
	if run == null or run.digestion == null: return
	var zoom: float = canvas.zoom
	var elapsed: float = run.elapsed
	for meat in run.digestion.carcasses:
		var pos: Vector2 = meat.pos
		if not visible_world.grow(50.0).has_point(pos): continue
		var at: Vector2 = canvas.world(pos)
		var life_frac := clampf(float(meat.life) / maxf(0.1, float(meat.total)), 0.0, 1.0)
		var blink := 1.0 if float(meat.life) > 1.5 else (0.45 + 0.55 * absf(sin(elapsed * 16.0)))
		var bob := sin(elapsed * 9.0 + float(meat.uid)) * 2.2 * zoom
		var col: Color = meat.color
		var r := clampf(float(meat.radius) * 0.72, 10.0, 18.0) * zoom
		# Soft appetizing ground glow + bobbing fresh bug morsel.
		CombatArt.circle(canvas, at, r * 1.48, Color(col, 0.22 * blink))
		canvas.draw_arc(at, r * (1.28 + 0.10 * sin(elapsed * 10.0 + float(meat.uid))), 0.0, TAU, 16, Color(col.lightened(0.25), 0.72 * blink), 1.7 * zoom, true)
		var center := at + Vector2(0.0, bob)
		CombatArt.circle(canvas, center, r * 0.82, Color("201a17", 0.92 * blink))
		CombatArt.circle(canvas, center, r * 0.64, Color(col, 0.88 * blink))
		CombatArt.circle(canvas, center + Vector2(-r * 0.22, -r * 0.22), r * 0.24, Color(Color.WHITE, 0.75 * blink))
		# Tiny bite-indicator ticks on top/bottom so players immediately recognize edible drops.
		var tick_r := r * 1.15 * (0.95 + 0.08 * life_frac)
		canvas.draw_arc(at, tick_r, -PI * 0.72, -PI * 0.28, 6, Color("ffe39c", 0.80 * blink), 1.6 * zoom, true)
		canvas.draw_arc(at, tick_r, PI * 0.28, PI * 0.72, 6, Color("ffe39c", 0.80 * blink), 1.6 * zoom, true)
	for item in run.digestion.tail_payloads:
		var pos: Vector2 = item.pos
		if not visible_world.grow(80.0).has_point(pos): continue
		var at: Vector2 = canvas.world(pos)
		var pulse := 0.88 + 0.12 * sin(elapsed * 8.0 + pos.x * 0.05)
		var armed: bool = float(item.arm) <= 0.0
		var color: Color = item.color
		var r: float = float(item.radius) * zoom
		canvas.draw_arc(at, r * 0.72 * pulse, 0.0, TAU, 24, Color(color, 0.26 if armed else 0.12), 1.6 * zoom, true)
		if str(item.kind) == "acid_cyst":
			CombatArt.circle(canvas, at, 13.5 * pulse * zoom, Color(color, 0.78))
			CombatArt.circle(canvas, at, 8.0 * pulse * zoom, Color(color.lightened(0.35), 0.90))
			CombatArt.circle(canvas, at + Vector2(-3.0, -3.0) * zoom, 3.2 * zoom, Color(Color.WHITE, 0.65))
		else:
			CombatArt.circle(canvas, at, 14.5 * zoom, Color("2a231c", 0.92))
			canvas.draw_arc(at, 13.5 * zoom, 0.0, TAU, 8, Color(color, 0.92), 2.8 * zoom, true)
			CombatArt.circle(canvas, at, 5.5 * pulse * zoom, Color(color.lightened(0.30), 0.92))

static func paint_edible_markers(canvas, run, visible_world: Rect2) -> void:
	if run == null or run.digestion == null or run.training: return
	var digestion = run.digestion
	var zoom: float = canvas.zoom
	var elapsed: float = run.elapsed
	var pinch := 0.5 + 0.5 * sin(elapsed * 11.0)
	for enemy in run.enemies:
		if float(enemy.hp) <= 0.0 or not visible_world.grow(48.0).has_point(enemy.pos): continue
		if enemy.kind == "boss":
			if digestion.can_bite_boss(run, enemy):
				_paint_jaw_lock(canvas, canvas.world(enemy.pos), (float(enemy.radius) + 14.0) * zoom,
					Color("ffd86b"), pinch, zoom, true)
			continue
		if digestion.is_edible(run, enemy):
			var info: Dictionary = digestion.classify_enemy(enemy)
			var is_small: bool = info.trait in ["flesh", "frenzy"]
			if is_small and Vector2(run.pos).distance_squared_to(enemy.pos) > 280.0 * 280.0: continue
			var tint: Color = Color("ffd86b") if info.trait == "apex" else Color("ff8e53").lerp(info.color, 0.35)
			_paint_jaw_lock(canvas, canvas.world(enemy.pos), (float(enemy.radius) + 8.0) * zoom,
				tint, pinch, zoom, info.trait == "apex")
		elif float(enemy.get("cracked_until", -INF)) > elapsed:
			var at: Vector2 = canvas.world(enemy.pos)
			var r: float = (float(enemy.radius) + 5.0) * zoom
			canvas.draw_arc(at, r, -0.5, 0.5, 8, Color("ffcf7d", 0.72), 1.8 * zoom, true)
			canvas.draw_arc(at, r, PI - 0.5, PI + 0.5, 8, Color("ffcf7d", 0.72), 1.8 * zoom, true)
	for nest in run.nests:
		if not visible_world.grow(40.0).has_point(nest.pos): continue
		if digestion.is_nest_edible(nest):
			_paint_jaw_lock(canvas, canvas.world(nest.pos), 30.0 * zoom, Digestion.TRAITS.egg.color, pinch, zoom, false)

static func _paint_jaw_lock(canvas, at: Vector2, radius: float, color: Color, pinch: float, zoom: float, heavy: bool) -> void:
	var spread := radius * lerpf(1.06, 0.90, pinch)
	var width := (2.8 if heavy else 2.0) * maxf(0.85, zoom)
	var alpha := 0.88 if heavy else 0.78
	canvas.draw_arc(at, spread, -PI * 0.78, -PI * 0.22, 10, Color(color, alpha), width, true)
	canvas.draw_arc(at, spread, PI * 0.22, PI * 0.78, 10, Color(color, alpha), width, true)
	# Twin bite fangs pointing inward at top/bottom of the reticle.
	var fang := (6.5 if heavy else 4.8) * zoom
	for sign_y in [-1.0, 1.0]:
		var tip := at + Vector2(0.0, sign_y * (spread - fang))
		var left := at + Vector2(-fang * 0.58, sign_y * (spread + 1.5 * zoom))
		var right := at + Vector2(fang * 0.58, sign_y * (spread + 1.5 * zoom))
		canvas.draw_line(left, tip, Color(color.lightened(0.25), alpha), width * 0.85, true)
		canvas.draw_line(right, tip, Color(color.lightened(0.25), alpha), width * 0.85, true)

static func paint_body_bulges(canvas, run) -> void:
	if run == null or run.digestion == null or run.body == null: return
	var digestion = run.digestion
	var player = run.body
	var zoom: float = canvas.zoom
	var elapsed: float = run.elapsed
	# 1. Active weapon segment overclock & chitin shield halos.
	for i in range(1, player.parts.size()):
		var part: Dictionary = player.parts[i]
		if float(part.hp) <= 0.0: continue
		var at: Vector2 = canvas.world(part.position)
		var buff: Dictionary = part.get("digest_buff", {})
		if not buff.is_empty() and float(buff.get("until", -INF)) > elapsed:
			var remain := clampf((float(buff.until) - elapsed) / Digestion.DIGEST_BUFF_DURATION, 0.0, 1.0)
			var col: Color = buff.get("color", Color("ffd86b"))
			var r := (23.0 + 3.0 * sin(elapsed * 16.0 + float(i))) * zoom
			canvas.draw_arc(at, r, 0.0, TAU, 24, Color(col, 0.35 + 0.45 * remain), 3.0 * zoom, true)
			CombatArt.circle(canvas, at, r * 0.65, Color(col, 0.16 * remain))
		if digestion.has_bastion(run) or float(part.get("digest_shield_until", -INF)) > elapsed:
			canvas.draw_arc(at, 27.0 * zoom, 0.0, TAU, 8, Color("f0c670", 0.65), 2.1 * zoom, true)
	# 2. Head Temp Shield & Apex Devourer aura.
	var head_at: Vector2 = canvas.world(run.pos)
	if digestion.temp_shield > 0.0:
		var frac := clampf(digestion.temp_shield / maxf(1.0, digestion.temp_shield_max), 0.0, 1.0)
		canvas.draw_arc(head_at, 36.0 * zoom, -PI * 0.5, -PI * 0.5 + TAU * frac, 28, Color("f5cf76", 0.86), 3.4 * zoom, true)
		CombatArt.circle(canvas, head_at, 34.0 * zoom, Color("f5cf76", 0.10))
	if digestion.has_apex(run):
		var pulse := 0.88 + 0.12 * sin(elapsed * 12.0)
		canvas.draw_arc(head_at, 41.0 * pulse * zoom, 0.0, TAU, 28, Color("ffd86b", 0.55), 2.2 * zoom, true)
	# 3. Traveling living boluses (Centipede spine vs Spider abdomen + legs).
	if digestion.boluses.is_empty(): return
	if player.character_id == "spider":
		_paint_spider_bulges(canvas, run, player, digestion, zoom, elapsed)
	else:
		_paint_centipede_bulges(canvas, player, digestion, zoom, elapsed)

static func _paint_centipede_bulges(canvas, player, digestion, zoom: float, elapsed: float) -> void:
	var count: int = player.segment_count()
	for bolus in digestion.boluses:
		var p: float = clampf(float(bolus.progress), 0.0, 1.0)
		var world_pos: Vector2
		if count <= 0:
			world_pos = Vector2(player.head) - Vector2(player.facing).normalized() * (14.0 + p * 16.0)
		else:
			var f_idx := p * float(count)
			var low := clampi(floori(f_idx), 0, count)
			var high := clampi(low + 1, 0, count)
			var t := f_idx - float(low)
			var p0: Vector2 = Vector2(player.segment_pose(low).point)
			var p1: Vector2 = Vector2(player.segment_pose(high).point)
			world_pos = p0.lerp(p1, t)
		var at: Vector2 = canvas.world(world_pos)
		var col: Color = bolus.color
		var beat := 1.0 + 0.15 * sin(elapsed * 15.0 + float(bolus.uid) * 1.7)
		var outer := (22.0 if str(bolus.trait) in ["apex", "boss_chunk"] else 17.5) * beat * zoom
		CombatArt.circle(canvas, at, outer * 1.25, Color(col, 0.24))
		CombatArt.circle(canvas, at, outer, Color(col, 0.72))
		CombatArt.circle(canvas, at, outer * 0.55, Color(col.lightened(0.45), 0.90))
		CombatArt.circle(canvas, at + Vector2(-outer * 0.24, -outer * 0.24), outer * 0.22, Color(Color.WHITE, 0.65))

static func _paint_spider_bulges(canvas, run, player, digestion, zoom: float, elapsed: float) -> void:
	var abdomen := Vector2(run.pos) - Vector2(run.facing).normalized() * 20.0
	var ab_at: Vector2 = canvas.world(abdomen)
	var swell := (14.0 + float(digestion.boluses.size()) * 2.8) * (1.0 + 0.10 * sin(elapsed * 12.0)) * zoom
	var newest: Dictionary = digestion.boluses.back()
	CombatArt.circle(canvas, ab_at, swell * 1.25, Color(newest.color, 0.28))
	CombatArt.circle(canvas, ab_at, swell, Color(newest.color, 0.65))
	player.spider_rig.ensure(player)
	for bolus in digestion.boluses:
		var leg_idx := clampi(floori(float(bolus.progress) * 8.0), 0, 7)
		if leg_idx >= player.spider_rig.legs.size(): continue
		var leg: Dictionary = player.spider_rig.legs[leg_idx]
		var col: Color = bolus.color
		var p0: Vector2 = canvas.world(leg.connector.a)
		var p1: Vector2 = canvas.world(leg.claw.b)
		var local_t := fmod(float(bolus.progress) * 8.0, 1.0)
		var pulse_pt := p0.lerp(p1, local_t)
		canvas.draw_line(p0, p1, Color(col, 0.45), 3.4 * zoom, true)
		CombatArt.circle(canvas, pulse_pt, 9.5 * zoom, Color(col.lightened(0.35), 0.90))

static func paint_projectiles_and_larvae(canvas, run, visible_world: Rect2) -> void:
	if run == null or run.digestion == null: return
	var zoom: float = canvas.zoom
	var elapsed: float = run.elapsed
	for orb in run.digestion.spit_orbs:
		var pos: Vector2 = orb.pos
		if not visible_world.grow(90.0).has_point(pos): continue
		var at: Vector2 = canvas.world(pos)
		var vel: Vector2 = orb.vel
		var back := -vel.normalized() if not vel.is_zero_approx() else Vector2.LEFT
		var r: float = float(orb.orb_radius) * zoom
		var col: Color = orb.color
		# Viscous trail droplets behind the regurgitated bolus bomb.
		for k in range(1, 5):
			var drop_at := at + back * (r * float(k) * 1.05) + back.orthogonal() * sin(elapsed * 22.0 + float(k) * 1.9) * r * 0.28
			CombatArt.circle(canvas, drop_at, r * (0.68 - float(k) * 0.12), Color(col, 0.58 - float(k) * 0.10))
		CombatArt.circle(canvas, at, r * 1.45, Color(col, 0.28))
		CombatArt.circle(canvas, at, r, Color(col, 0.92))
		CombatArt.circle(canvas, at, r * 0.56, Color(col.lightened(0.5), 0.95))
		if orb.get("overstuffed", false):
			canvas.draw_arc(at, r * 1.35, 0.0, TAU, 16, Color("fff0a6", 0.85), 2.4 * zoom, true)
	for bug in run.digestion.larvae:
		var pos: Vector2 = bug.pos
		if not visible_world.grow(40.0).has_point(pos): continue
		var at: Vector2 = canvas.world(pos)
		var dir: Vector2 = Vector2(bug.vel).normalized() if not Vector2(bug.vel).is_zero_approx() else Vector2.RIGHT
		var side := dir.orthogonal()
		var col: Color = bug.color
		CombatArt.circle(canvas, at - dir * 8.0 * zoom, 5.0 * zoom, Color(col, 0.52))
		CombatArt.circle(canvas, at, 7.2 * zoom, Color(col, 0.92))
		CombatArt.circle(canvas, at + dir * 4.0 * zoom, 4.4 * zoom, Color(col.lightened(0.42), 0.96))
		# Tiny glowing predator mandibles on each larva.
		canvas.draw_line(at + dir * 5.0 * zoom + side * 3.0 * zoom, at + dir * 11.0 * zoom + side * 1.2 * zoom, Color("fff3c4"), 1.6 * zoom, true)
		canvas.draw_line(at + dir * 5.0 * zoom - side * 3.0 * zoom, at + dir * 11.0 * zoom - side * 1.2 * zoom, Color("fff3c4"), 1.6 * zoom, true)
