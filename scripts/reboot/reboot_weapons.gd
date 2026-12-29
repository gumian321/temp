extends RefCounted
## 六系武器、蜕变与元素连携，战役和试验场共用。

const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Reactions = preload("res://scripts/reboot/reboot_reactions.gd")
const Elements = preload("res://scripts/reboot/reboot_elements.gd")

var reactions := Reactions.new()
var elements := Elements.new()

var projectiles: Array[Dictionary] = []
var pools: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var pins: Array[Dictionary] = []
var sentries: Array[Dictionary] = []
var slash_arcs: Array[Dictionary] = []
var decoys: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var orb_angle := 0.0
var active_firing_segment: Dictionary = {}

func clear():
	reactions.clear()
	elements.fields.clear()
	projectiles.clear()
	pools.clear()
	beams.clear()
	pins.clear()
	sentries.clear()
	slash_arcs.clear()
	decoys.clear()
	bursts.clear()
	sparks.clear()
	orb_angle = 0.0

func spawn_decoy(pos: Vector2, angle: float, base_dmg: float):
	decoys.append({
		"pos": pos,
		"angle": angle,
		"life": 1.55,
		"max_life": 1.55,
		"radius": 132.0,
		"damage": base_dmg * 2.4,
	})

func spawn_coil_shockwave(center: Vector2, damage: float, run):
	bursts.append({"pos": center, "radius": 230.0, "life": 0.35, "max_life": 0.35, "color": Color("#9ef7ff")})
	if "last_attack_origin" in run:
		run.last_attack_origin = center
	run.damage_enemies_in_radius(center, 230.0, damage, "coil", 320.0, false)
	run.clear_enemy_bullets_in_radius(center, 220.0)
	if run.cave != null:
		run.cave.carve_circle(center, 150.0, "blast", false)

static func _skill_value(run, wid: String, field: String, fallback: float) -> float:
	if run != null and run.has_method("skill_config"):
		var cfg: Dictionary = run.skill_config(wid)
		if cfg.has(field):
			return float(cfg[field])
	return fallback

func _weapon_origin(cent, index: int) -> Vector2:
	return cent.segment_positions[index]

static func _can_chain_charge(fam_a: String, fam_b: String) -> bool:
	if fam_a.is_empty() or fam_b.is_empty():
		return false
	if fam_a == fam_b:
		return true
	var all_rx := Catalog.all_reactions()
	for key in all_rx:
		var pair: Array = all_rx[key].pair
		if fam_a in pair and fam_b in pair:
			return true
	return false

static func _segment_bend(cent, index: int) -> float:
	if index < 0 or index >= cent.segment_angles.size():
		return 0.0
	var cur := float(cent.segment_angles[index])
	var prev := float(cent.facing.angle()) if index == 0 else float(cent.segment_angles[index - 1])
	var bend := absf(wrapf(prev - cur, -PI, PI))
	if index + 1 < cent.segment_angles.size():
		bend = maxf(bend, absf(wrapf(cur - float(cent.segment_angles[index + 1]), -PI, PI)))
	return clampf(bend / 0.52, 0.0, 1.0)

func update(dt: float, run):
	var cent = run.centipede
	orb_angle += dt * (3.8 if not cent.is_coiling() else 7.4)
	for e in run.enemy_mgr.enemies:
		if e.has("hunter_mark_until"):
			e.hunter_mark = maxf(0.0, float(e.hunter_mark_until) - float(run.elapsed))

	# 1. 更新每个体节的自动开火与环绕雷卫
	for i in cent.segments.size():
		var seg: Dictionary = cent.segments[i]
		var zone: String = cent.segment_zone(i)
		var origin := _weapon_origin(cent, i)
		var prev_pos: Vector2 = seg.get("prev_pos", origin)
		seg.seg_speed = origin.distance_to(prev_pos) / maxf(dt, 0.001) if dt > 0.0 else 0.0
		seg.prev_pos = origin
		seg.bend_factor = _segment_bend(cent, i)
		if cent.has_method("is_segment_overheated") and cent.is_segment_overheated(i):
			if seg.has("orb_positions"):
				seg.orb_positions.clear()
			continue
		var res_bonus: float = cent.adjacent_resonance_bonus(i)
		var haste: float = float(cent.stats.get("haste", 1.0)) * (1.0 + res_bonus)
		if zone == "mid" and float(seg.bend_factor) > 0.05:
			haste *= 1.0 + 0.26 * float(seg.bend_factor)
		if cent.is_coiling():
			haste *= 2.25
		if seg.id == "arc_orb":
			_update_arc_orb(i, seg, origin, zone, haste, dt, run)
			continue
		seg.cooldown = float(seg.get("cooldown", 0.0)) - dt * haste
		if seg.cooldown <= 0.0:
			active_firing_segment = seg
			var fired := _fire_segment(i, seg, origin, zone, run)
			active_firing_segment = {}
			if fired:
				if i + 1 < cent.segments.size():
					var next_seg: Dictionary = cent.segments[i + 1]
					if _can_chain_charge(str(seg.family), str(next_seg.family)):
						next_seg.cooldown = maxf(0.0, float(next_seg.get("cooldown", 0.0)) * 0.78)
						next_seg.pulse = maxf(float(next_seg.get("pulse", 0.0)), 0.65)
			var base_cd := _skill_value(run, str(seg.id), "cooldown", float(Catalog.weapon_info(str(seg.id)).get("cooldown", 1.0)))
			if not str(seg.get("evolved", "")).is_empty():
				base_cd *= 0.72
			seg.cooldown = base_cd if fired else 0.16

	# 2. 更新所有飞行弹幕
	elements.step(dt, run)
	_update_projectiles(dt, run)
	_update_pools(dt, run)
	_update_pins(dt, run)
	_update_sentries(dt, run)
	_update_decoys(dt, run)
	reactions.resolve(run)
	_decay_visuals(dt, cent)

func _zone_multipliers(zone: String) -> Dictionary:
	match zone:
		"front":
			return {"range": 1.20, "rock_mult": 2.0, "armor_mult": 1.5, "extra_proj": 0, "area": 1.0, "duration": 1.0, "trail_dmg": 1.0}
		"mid":
			return {"range": 1.0, "rock_mult": 1.0, "armor_mult": 1.0, "extra_proj": 1, "area": 1.18, "duration": 1.0, "trail_dmg": 1.0}
		"tail":
			return {"range": 1.05, "rock_mult": 1.0, "armor_mult": 1.0, "extra_proj": 0, "area": 1.0, "duration": 1.40, "trail_dmg": 1.25}
	return {"range": 1.0, "rock_mult": 1.0, "armor_mult": 1.0, "extra_proj": 0, "area": 1.0, "duration": 1.0, "trail_dmg": 1.0}

func _aim_direction(index: int, origin: Vector2, zone: String, run) -> Vector2:
	var cent = run.centipede
	if cent.is_coiling():
		var out: Vector2 = origin - cent.coil_center
		if out.length_squared() > 1.0:
			return out.normalized()
	var target: Dictionary = run.find_target(origin, 640.0 * (1.2 if zone == "front" else 1.0), false)
	if not target.is_empty():
		var d: Vector2 = Vector2(target.pos) - origin
		if d.length_squared() > 1.0:
			return d.normalized()
	if zone == "front":
		return cent.facing.normalized()
	if zone == "tail":
		return -cent.facing.normalized()
	var side := 1.0 if index % 2 == 0 else -1.0
	return Vector2.from_angle(cent.segment_angles[index] + side * PI * 0.5)

func _compute_damage(base: float, level: int, evolved: bool, cent, zone_mult: Dictionary, is_trail: bool = false) -> float:
	var dmg := Catalog.level_damage(base, level) * float(cent.stats.get("damage", 1.0))
	if evolved:
		dmg *= 1.75
	if is_trail:
		dmg *= float(zone_mult.trail_dmg)
	return dmg

func _fire_segment(index: int, seg: Dictionary, origin: Vector2, zone: String, run) -> bool:
	var cent = run.centipede
	var wid := str(seg.id)
	var lv := int(seg.level)
	var evo := not str(seg.get("evolved", "")).is_empty()
	var info := Catalog.weapon_info(wid)
	var zm := _zone_multipliers(zone)
	var area := float(cent.stats.get("area", 1.0)) * float(zm.area)
	var dur := float(cent.stats.get("duration", 1.0)) * float(zm.duration)
	var bonus_p := int(cent.stats.get("extra_proj", 0)) + int(zm.extra_proj)
	var color := Catalog.weapon_color(seg)
	var aim := _aim_direction(index, origin, zone, run)
	var raw_dmg := _skill_value(run, wid, "damage", float(info.get("damage", 20.0)))
	var base_dmg: float = _compute_damage(raw_dmg, lv, evo, cent, zm, zone == "tail")
	if zone == "mid" and float(seg.get("bend_factor", 0.0)) > 0.05:
		base_dmg *= 1.0 + 0.15 * float(seg.bend_factor)
	elif zone == "tail":
		base_dmg *= 1.0 + clampf(float(seg.get("seg_speed", 0.0)) / 420.0, 0.0, 1.0) * 0.35
	seg.pulse = 1.0

	match wid:
		"magma_spray", "fireball", "fire_pillar", "water_jet", "whirlpool", "bubble_prison":
			return elements.cast(run, seg, origin, aim, base_dmg, area, dur, float(zm.range), bonus_p, zone)
		"spine_lance":
			var count := int(info.count) + (1 if lv >= 2 else 0) + (1 if lv >= 4 else 0) + bonus_p + (3 if evo else 0)
			var pierce := int(info.pierce) + (1 if lv >= 2 else 0) + (2 if lv >= 4 else 0) + (4 if evo else 0)
			var spd := float(info.speed) * (1.15 if lv >= 3 else 1.0) * (1.2 if evo else 1.0)
			var spread := 0.14 if count <= 4 else 0.10
			for k in count:
				var off := (float(k) - float(count - 1) * 0.5) * spread
				var dir := aim.rotated(off)
				projectiles.append({
					"kind": "lance",
					"art": "lance_e" if evo else "lance",
					"pos": origin,
					"vel": dir * spd,
					"radius": 9.0 * area,
					"damage": base_dmg,
					"pierce": pierce,
					"bounces": 0,
					"life": 1.15 * float(zm.range),
					"color": color,
					"hit_ids": {},
					"rock_carve": true,
					"rock_radius": (38.0 if evo else 20.0) * sqrt(float(zm.rock_mult)),
					"crit_shatter": evo,
					"shatter_on_end": lv >= 5 or evo,
					"armor_mult": float(zm.armor_mult),
					"zone": zone,
					"origin": origin,
				})
			run.play_sfx("lance")
			return true

		"saw_wheel":
			var count := int(info.count) + (1 if lv >= 2 else 0) + (1 if lv >= 5 else 0) + bonus_p + (2 if evo else 0)
			var bounces := int(info.bounces) + (1 if lv >= 2 else 0) + (2 if lv >= 4 else 0) + (4 if evo else 0)
			var spd := float(info.speed) * (1.18 if evo else 1.0)
			for k in count:
				var off := (float(k) - float(count - 1) * 0.5) * 0.36
				projectiles.append({
					"kind": "saw",
					"art": "saw_e" if evo else "saw",
					"pos": origin,
					"vel": aim.rotated(off) * spd,
					"radius": (25.0 if evo else (23.4 if lv >= 3 else 18.0)) * area,
					"damage": base_dmg,
					"pierce": 99,
					"bounces": bounces,
					"life": 3.4 * dur,
					"color": color,
					"hit_ids": {},
					"spin": 0.0,
					"bounce_bonus": 0.20 if lv >= 4 else 0.12,
					"shock_on_bounce": lv >= 5 or evo,
					"armor_mult": float(zm.armor_mult),
					"zone": zone,
					"origin": origin,
				})
			run.play_sfx("blade")
			return true

		"pincer_cleave":
			var rad := float(info.radius) * (1.22 if lv >= 2 else 1.0) * (1.30 if lv >= 5 else 1.0) * area * (1.35 if evo else 1.0)
			var sweeps := (2 if (lv >= 4 or evo) else 1) + mini(bonus_p, 2)
			for s in sweeps:
				var dir := aim if s == 0 else (-aim if s == 1 else aim.rotated(PI * 0.5 * (1.0 if s == 2 else -1.0)))
				slash_arcs.append({
					"owner": seg,
					"pos": origin,
					"angle": dir.angle(),
					"radius": rad,
					"arc": 1.85 if not evo else 2.45,
					"art": "cleave_e" if evo else "cleave",
					"life": 0.39,
					"max_life": 0.39,
					"color": color,
				})
				var half_angle := 1.225 if evo else 1.05
				var cleared: int = run.clear_enemy_bullets_in_arc(origin, dir, rad, half_angle)
				if cleared > 0 and (lv >= 5 or evo):
					cent.heal(float(cleared) * 2.0)
				deal_arc_damage(run, origin, dir, rad, half_angle, base_dmg, "cleave", 260.0 if lv >= 2 else 210.0, float(zm.armor_mult) * 1.4, zone)
				if run.cave != null:
					var carve_pt := origin + dir * (rad * 0.65)
					run.cave.carve_circle(carve_pt, rad * (0.35 if lv >= 3 else 0.29) * float(zm.rock_mult), "blast", evo)
			run.play_sfx("cleave")
			return true

		"arc_chain":
			var chains := 1 + (1 if lv >= 3 else 0) + (1 if lv >= 5 else 0) + bonus_p + (2 if evo else 0)
			var jumps := int(info.jumps) + (2 if lv >= 2 else 0) + (2 if lv >= 4 else 0) + (4 if evo else 0)
			var starts := {}
			var reach := (820.0 if evo else 560.0) * float(zm.range)
			var jump_radius := (340.0 if lv >= 4 else 260.0) * area
			for c in chains:
				var cur_pos := origin
				var visited := {}
				var pts: Array[Vector2] = [origin]
				var cur_target: Dictionary = run.find_target_excluding(origin, reach, starts)
				if cur_target.is_empty():
					if c == 0:
						return false
					cur_target = run.find_target(origin, reach, false)
					if cur_target.is_empty():
						break
				starts[cur_target.uid] = true
				for j in jumps:
					if cur_target.is_empty():
						break
					visited[cur_target.uid] = true
					var tpos: Vector2 = cur_target.pos
					pts.append(tpos)
					deal_damage(run, cur_target, base_dmg, "arc", 40.0, float(zm.armor_mult), cur_pos, zone)
					cur_pos = tpos
					cur_target = run.find_target_excluding(cur_pos, jump_radius, visited)
				if pts.size() >= 2:
					beams.append({"owner": seg, "pts": pts, "life": 0.32, "max_life": 0.32, "art": "bolt_e" if evo else "bolt"})
					if lv >= 5 or evo:
						var end_p: Vector2 = pts[pts.size() - 1]
						_burst("thunder" if evo else "shock", end_p, 92.0 * area, 0.35)
						deal_radius_damage(run, end_p, 92.0 * area, base_dmg * 0.85, "arc", 90.0, origin, zone)
			run.play_sfx("arc")
			return true

		"prism_beam":
			var rays := 1 + (1 if lv >= 4 else 0) + bonus_p + (1 if evo else 0)
			var splits := 2 + (1 if lv >= 2 else 0) + (2 if lv >= 5 else 0) + (2 if evo else 0)
			var beam_len := 620.0 * float(zm.range) * (1.18 if lv >= 3 else 1.0) * (1.25 if evo else 1.0)
			var beam_width := (22.0 if evo else (18.0 if lv >= 2 else 14.0)) * area
			for r in rays:
				var off := (float(r) - float(rays - 1) * 0.5) * 0.22
				var dir := aim.rotated(off)
				var end_pt := origin + dir * beam_len
				var hit_enemies: Array = run.enemies_along_segment(origin, end_pt, beam_width)
				var path: Array[Vector2] = [origin, end_pt]
				beams.append({"owner": seg, "pts": path, "life": 0.34, "max_life": 0.34, "art": "prism_e" if evo else "prism", "width": beam_width})
				if hit_enemies.is_empty():
					continue
				var pivot: Vector2 = hit_enemies[0].pos
				# 发射端移动时，主束仍经过分光点，穿透段和分支留在命中处。
				path.insert(1, pivot)
				for e in hit_enemies:
					deal_damage(run, e, base_dmg, "arc", 35.0, float(zm.armor_mult), origin, zone)
				for s in splits:
					var sa := dir.angle() + (float(s) - float(splits - 1) * 0.5) * 0.52
					var s_end := pivot + Vector2.from_angle(sa) * (270.0 * area)
					beams.append({"pts": [pivot, s_end], "life": 0.28, "max_life": 0.28, "art": "prism_e" if evo else "prism", "width": 9.0 if evo else 7.0, "split": true})
					for se in run.enemies_along_segment(pivot, s_end, 14.0 * area):
						if se.uid == hit_enemies[0].uid:
							continue
						deal_damage(run, se, base_dmg * 0.65, "arc", 20.0, 1.0, pivot, zone)
				if lv >= 5 or evo:
					_burst("nova", pivot, 84.0 * area, 0.33, evo)
					deal_radius_damage(run, pivot, 84.0 * area, base_dmg * 0.6, "arc", 60.0, pivot, zone)
			run.play_sfx("laser")
			return true

		"acid_trail":
			var count := (2 if lv >= 4 else 1) + (1 if evo else 0) + bonus_p
			var rad := float(info.radius) * (1.22 if lv >= 2 else 1.0) * (1.30 if lv >= 5 else 1.0) * area * (1.30 if evo else 1.0)
			var pool_dur := (float(info.duration) + (1.2 if lv >= 2 else 0.0)) * dur * (1.35 if evo else 1.0)
			for k in count:
				var p := origin + Vector2.from_angle(randf() * TAU) * (float(k) * 34.0)
				pools.append({
					"pos": p,
					"radius": rad,
					"damage": base_dmg,
					"life": pool_dur,
					"max_life": pool_dur,
					"tick": 0.0,
					"color": color,
					"spread_on_kill": lv >= 5 or evo,
					"chain_pools": evo,
					"slow": 0.35 if lv >= 4 else 0.48,
					"zone": zone,
				})
			return true

		"spore_pod":
			var count := int(info.count) + (1 if lv >= 2 else 0) + (1 if lv >= 4 else 0) + (2 if lv >= 5 else 0) + bonus_p + (2 if evo else 0)
			for k in count:
				var a := aim.angle() + (float(k) - float(count - 1) * 0.5) * 0.42
				projectiles.append({
					"kind": "spore",
					"art": "pod_e" if evo else "pod",
					"pos": origin,
					"vel": Vector2.from_angle(a) * float(info.speed),
					"radius": (13.0 if not evo else 18.0) * area,
					"damage": base_dmg,
					"pierce": 1,
					"bounces": 0,
					"life": 2.4 * dur,
					"color": color,
					"hit_ids": {},
					"homing": 4.2,
					"blast_radius": (112.0 if evo else (91.2 if lv >= 2 else 76.0)) * area,
					"toxic": lv >= 3,
					"split_count": (2 if lv < 4 else 3) + (2 if evo else 0),
					"leave_pool": lv >= 5 or evo,
					"armor_mult": 1.0,
					"zone": zone,
					"origin": origin,
				})
			run.play_sfx("spore")
			return true

		"venom_needles":
			var count := int(info.count) + (3 if lv >= 2 else 0) + (3 if lv >= 4 else 0) + (4 if lv >= 5 else 0) + bonus_p * 2 + (6 if evo else 0)
			var pierce := 1 + (1 if lv >= 4 else 0) + (2 if evo else 0)
			var base_a := aim.angle()
			for k in count:
				var a := base_a + TAU * float(k) / float(maxi(count, 1))
				projectiles.append({
					"kind": "needle",
					"art": "dart_e" if evo else "dart",
					"pos": origin,
					"vel": Vector2.from_angle(a) * float(info.speed),
					"radius": 6.5 * area,
					"damage": base_dmg,
					"pierce": pierce,
					"bounces": 0,
					"life": 0.92 * float(zm.range),
					"color": color,
					"hit_ids": {},
					"apply_poison": 4.5 * dur,
					"plague_steps": run.enemy_mgr.MAX_ENEMIES if evo else (2 if lv >= 5 else 1),
					"plague_radius": (118.0 if lv >= 2 else 95.0) * area,
					"armor_mult": 1.0,
					"zone": zone,
					"origin": origin,
				})
			run.play_sfx("needle")
			return true

		"hunter_wasp":
			var count := int(info.count) + (1 if lv >= 2 else 0) + (2 if lv >= 4 else 0) + (2 if lv >= 5 else 0) + bonus_p + (4 if evo else 0)
			for k in count:
				var a := aim.angle() + randf_range(-0.9, 0.9)
				projectiles.append({
					"kind": "wasp",
					"art": "wasp_e" if evo else "wasp",
					"pos": origin,
					"vel": Vector2.from_angle(a) * float(info.speed) * (1.2 if lv >= 3 or evo else 1.0),
					"radius": 10.0 * area,
					"damage": base_dmg,
					"pierce": (3 if lv >= 5 else 1) + (3 if evo else 0),
					"bounces": 0,
					"life": 2.6 * dur,
					"color": color,
					"hit_ids": {},
					"homing": 7.5,
					"prioritize_elite": true,
					"elite_mult": 1.25 if lv >= 2 else 1.0,
					"mark": lv >= 4,
					"retarget": lv >= 5,
					"reach": 520.0 * float(zm.range),
					"armor_mult": 1.25,
					"zone": zone,
					"origin": origin,
				})
			run.play_sfx("swarm")
			return true

		"specimen_pin":
			var count := int(info.count) + (1 if lv >= 2 else 0) + (1 if lv >= 4 else 0) + (2 if lv >= 5 else 0) + bonus_p + (4 if evo else 0)
			var rad := float(info.radius) * (1.20 if lv >= 2 else 1.0) * area * (1.28 if evo else 1.0)
			var used := {}
			for k in count:
				var t: Dictionary = run.find_target_excluding(origin, 540.0 * float(zm.range), used)
				var drop_pos: Vector2 = t.pos if not t.is_empty() else (origin + Vector2.from_angle(randf() * TAU) * randf_range(90.0, 260.0))
				if not t.is_empty():
					used[t.uid] = true
				pins.append({
					"pos": drop_pos,
					"radius": rad,
					"damage": base_dmg,
					"delay": 0.24,
					"stay": (1.15 if lv < 3 else 1.55) * dur,
					"hold": (1.0 if lv < 3 else 1.5) * dur,
					"shred": lv >= 4,
					"landed": false,
					"color": color,
					"ring_burst": lv >= 5 or evo,
					"evolved": evo,
					"zone": zone,
				})
			run.play_sfx("pin")
			return true

		"bone_sentry":
			var max_s := 2 + (1 if lv >= 4 else 0) + (2 if evo else 0)
			# 同名武器可分别挂载，部署上限属于各自的实体。
			var owned := 0
			for i in range(sentries.size() - 1, -1, -1):
				if is_same(sentries[i].owner, seg):
					owned += 1
					if owned >= max_s:
						_expire_sentry(i)
			sentries.append({
				"owner": seg,
				"art": "choir_e" if evo else "choir",
				"pos": origin,
				"life": (float(info.duration) + (2.0 if lv >= 2 else 0.0)) * dur,
				"max_life": (float(info.duration) + (2.0 if lv >= 2 else 0.0)) * dur,
				"tick": 0.15,
				"interval": 0.42 if evo else 0.62,
				"shots": 3 + (2 if lv >= 2 else 0) + (3 if evo else 0) + bonus_p,
				"reach": (570.0 if lv >= 3 else 460.0) * float(zm.range),
				"damage": base_dmg,
				"color": color,
				"explode_end": lv >= 5 or evo,
				"area": area,
				"zone": zone,
			})
			return true
	return false

func _update_arc_orb(index: int, seg: Dictionary, origin: Vector2, zone: String, haste: float, dt: float, run):
	var cent = run.centipede
	var lv := int(seg.level)
	var evo := not str(seg.get("evolved", "")).is_empty()
	var info := Catalog.weapon_info("arc_orb")
	var zm := _zone_multipliers(zone)
	var area := float(cent.stats.get("area", 1.0)) * float(zm.area)
	var count := int(info.count) + (1 if lv >= 2 else 0) + (1 if lv >= 4 else 0) + (2 if lv >= 5 else 0) + int(cent.stats.get("extra_proj", 0)) + int(zm.extra_proj)
	var orbit_r := float(info.radius) * (1.22 if lv >= 3 else 1.0) * area * (1.25 if evo else 1.0)
	var raw_dmg := _skill_value(run, "arc_orb", "damage", float(info.damage))
	var base_cd := _skill_value(run, "arc_orb", "cooldown", float(info.cooldown))
	var dmg := _compute_damage(raw_dmg, lv, evo, cent, zm, zone == "tail")
	if zone == "mid" and float(seg.get("bend_factor", 0.0)) > 0.05:
		dmg *= 1.0 + 0.15 * float(seg.bend_factor)
	elif zone == "tail":
		dmg *= 1.0 + clampf(float(seg.get("seg_speed", 0.0)) / 420.0, 0.0, 1.0) * 0.35
	seg.orb_positions = []
	for k in count:
		var a := orb_angle * (1.25 if lv >= 2 else 1.0) + float(index) * 0.9 + TAU * float(k) / float(count)
		var pos := origin + Vector2.from_angle(a) * orbit_r
		seg.orb_positions.append(pos)
	seg.cooldown = float(seg.get("cooldown", 0.0)) - dt * haste
	if seg.cooldown <= 0.0:
		seg.cooldown = maxf(0.08, base_cd * (0.55 if evo else 0.75))
		active_firing_segment = seg
		for pos: Vector2 in seg.orb_positions:
			deal_radius_damage(run, pos, (36.0 if evo else (32.0 if lv >= 4 else 26.0)) * area, dmg, "arc", 85.0, pos, zone)
		active_firing_segment = {}
		seg.orb_ticks = int(seg.get("orb_ticks", 0)) + 1
		if int(seg.orb_ticks) % 3 == 0 and index + 1 < cent.segments.size():
			var next_seg: Dictionary = cent.segments[index + 1]
			if _can_chain_charge(str(seg.family), str(next_seg.family)):
				next_seg.cooldown = maxf(0.0, float(next_seg.get("cooldown", 0.0)) * 0.78)
	if lv >= 5:
		var period := 1.0 if evo else 1.5
		seg.pulse_cd = float(seg.get("pulse_cd", period)) - dt
		if float(seg.pulse_cd) <= 0.00001:
			seg.pulse_cd = float(seg.pulse_cd) + period
			_burst("shock", origin, orbit_r * 1.15, 0.36, evo)
			deal_radius_damage(run, origin, orbit_r * 1.15, dmg * 0.75, "arc", 110.0, origin, zone)

func _update_projectiles(dt: float, run):
	var i := projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = projectiles[i]
		p.life = float(p.life) - dt
		if float(p.life) <= 0.0:
			if p.kind == "fireball":
				elements.detonate(p, run)
			if p.get("shatter_on_end", false):
				_spawn_bone_shatter(p.pos, float(p.damage) * 0.55, p.color)
			projectiles.remove_at(i)
			i -= 1
			continue

		if p.has("homing"):
			var target: Dictionary = run.find_target_excluding(p.pos, float(p.get("reach", 520.0)), p.hit_ids, bool(p.get("prioritize_elite", false)))
			if not target.is_empty():
				var spd := Vector2(p.vel).length()
				var desired := Vector2(p.pos).angle_to_point(target.pos)
				var angle := rotate_toward(Vector2(p.vel).angle(), desired, dt * float(p.homing))
				p.vel = Vector2.from_angle(angle) * spd

		if p.kind == "saw":
			p.spin = float(p.get("spin", 0.0)) + dt * 16.0

		var old_pos: Vector2 = p.pos
		var next_pos: Vector2 = old_pos + Vector2(p.vel) * dt
		var remove := false

		# 矿洞岩壁交互（锯轮反弹 / 骨矛破软壁）
		if run.cave != null:
			var hit: Dictionary = run.cave.wall_hit(old_pos, next_pos, maxf(4.0, float(p.radius) * 0.55))
			if not hit.is_empty():
				var normal: Vector2 = Vector2(hit.normal).normalized()
				if int(p.bounces) > 0:
					p.bounces = int(p.bounces) - 1
					p.vel = Vector2(p.vel).bounce(normal) * 1.08
					p.damage = float(p.damage) * (1.0 + float(p.get("bounce_bonus", 0.15)))
					p.hit_ids.clear()
					next_pos = Vector2(hit.position) + normal * 8.0
					_burst("spark", next_pos, 54.0 if p.get("shock_on_bounce", false) else 31.0, 0.23)
					if p.get("shock_on_bounce", false):
						deal_radius_damage(run, next_pos, 64.0, float(p.damage) * 0.5, "bone", 80.0, next_pos, str(p.get("zone", "")))
						run.cave.carve_circle(next_pos, 32.0, "bite", false)
				else:
					if p.kind == "fireball":
						p.pos = hit.position
						elements.detonate(p, run)
					if p.kind in ["lance", "saw"]:
						_spark("spark", hit.position, 32.0)
					var carved := false
					if p.get("rock_carve", false):
						carved = run.cave.carve_circle(Vector2(hit.position), float(p.rock_radius), "bite", false) > 0
					if carved or p.get("shatter_on_end", false):
						_spawn_bone_shatter(Vector2(hit.position) + normal * 10.0, float(p.damage) * 0.55, p.color)
					remove = true

		p.pos = next_pos
		if not remove:
			run.enemy_mgr.damage_pins_in_radius(p.pos, float(p.radius) + 10.0, float(p.damage) * 0.85, run)
			var hits: Array = run.enemies_along_segment(old_pos, p.pos, float(p.radius) + 12.0)
			for e in hits:
				if float(e.hp) <= 0.0 or p.hit_ids.has(e.uid):
					continue
				p.hit_ids[e.uid] = true
				if p.kind == "fireball":
					p.pos = e.pos
					elements.detonate(p, run)
					remove = true
					break
				if p.kind != "spore" and p.kind != "shard":
					var contact := "spark"
					if p.kind == "needle":
						contact = "pulse" if p.get("art") == "quill" else "splash"
					_spark(contact, e.pos, 23.0 if p.kind == "needle" else 34.0, p.art.ends_with("_e") or p.get("evolved", false))
				var dmg := float(p.damage)
				if p.get("prioritize_elite", false) and e.get("tier", "fodder") in ["elite", "boss"]:
					dmg *= float(p.get("elite_mult", 1.3))
				if float(p.get("apply_poison", 0.0)) > 0.0:
					run.enemy_mgr.apply_poison(e, p.apply_poison, dmg * 0.45, int(p.get("plague_steps", 0)), float(p.get("plague_radius", 0.0)))
				var source := "blood_corridor" if p.get("crit_shatter", false) else str(p.kind)
				if p.art == "quill":
					source = "swarm"
				var killed: bool = deal_damage(run, e, dmg, source, 55.0, float(p.get("armor_mult", 1.0)), old_pos, str(p.get("zone", "")))
				if p.get("mark", false) and not killed:
					e.wasp_mark = 2.0
				if p.kind == "spore":
					_detonate_spore(p, run)
					remove = true
					break
				p.pierce = int(p.pierce) - 1
				if int(p.pierce) <= 0:
					if p.get("shatter_on_end", false):
						_spawn_bone_shatter(p.pos, float(p.damage) * 0.5, p.color)
					remove = true
					break
				if killed and p.get("retarget", false):
					var next: Dictionary = run.find_target_excluding(p.pos, p.reach, p.hit_ids, true)
					if not next.is_empty():
						p.vel = Vector2(p.pos).direction_to(next.pos) * Vector2(p.vel).length()
						break

		if remove:
			projectiles.remove_at(i)
		i -= 1

func _spawn_bone_shatter(pos: Vector2, damage: float, color: Color):
	for k in 5:
		var a := TAU * float(k) / 5.0 + randf() * 0.4
		projectiles.append({
			"kind": "shard",
			"art": "chip",
			"pos": pos,
			"vel": Vector2.from_angle(a) * 480.0,
			"radius": 6.0,
			"damage": damage,
			"pierce": 2,
			"bounces": 0,
			"life": 0.34,
			"color": color,
			"hit_ids": {},
			"armor_mult": 1.0,
		})

func _detonate_spore(p: Dictionary, run):
	var brad := float(p.get("blast_radius", 80.0))
	var evo: bool = p.art == "pod_e"
	var p_zone := str(p.get("zone", ""))
	_burst("bloom" if evo else "splash", p.pos, brad, 0.39 if evo else 0.28, evo)
	for e in run.enemies_in_radius(p.pos, brad):
		if p.toxic:
			run.enemy_mgr.apply_poison(e, 4.0, float(p.damage) * 0.38)
		deal_damage(run, e, float(p.damage) * 0.85, "venom", 65.0, 1.0, p.pos, p_zone)
	if p.get("leave_pool", false):
		pools.append({
			"pos": p.pos,
			"radius": brad * 0.85,
			"damage": float(p.damage) * 0.38,
			"life": 3.0,
			"max_life": 3.0,
			"tick": 0.0,
			"color": p.color,
			"spread_on_kill": false,
			"evolved": evo,
			"zone": p_zone,
		})
	var splits := int(p.get("split_count", 0))
	if splits > 0:
		for k in splits:
			var a := TAU * float(k) / float(splits) + randf() * 0.5
			projectiles.append({
				"kind": "needle",
				"art": "dart_e" if evo else "dart",
				"pos": p.pos,
				"vel": Vector2.from_angle(a) * 320.0,
				"radius": 7.0,
				"damage": float(p.damage) * 0.55,
				"pierce": 1,
				"bounces": 0,
				"life": 0.45,
				"color": p.color,
				"hit_ids": {},
				"apply_poison": 3.0 if p.toxic else 0.0,
				"armor_mult": 1.0,
			})

func _update_pools(dt: float, run):
	while pools.size() > 40:
		pools.pop_front()
	var i := pools.size() - 1
	while i >= 0:
		var pl: Dictionary = pools[i]
		pl.life = float(pl.life) - dt
		if float(pl.life) <= 0.0:
			pools.remove_at(i)
			i -= 1
			continue
		pl.tick = float(pl.tick) - dt
		if float(pl.tick) <= 0.0:
			pl.tick = 0.35
			for e in run.enemies_in_radius(pl.pos, float(pl.radius)):
				if pl.has("group"):
					if float(pl.group.get(e.uid, -1.0)) > run.elapsed or (run.cave != null and not run.cave.wall_hit(pl.pos, e.pos, 1.0).is_empty()):
						continue
					pl.group[e.uid] = run.elapsed + 0.30
				e.slow_timer = maxf(float(e.get("slow_timer", 0.0)), 0.55)
				e.slow_factor = minf(float(e.get("slow_factor", 1.0)), float(pl.get("slow", 0.48)))
				e.armor_shred = maxf(float(e.get("armor_shred", 0.0)), 1.5)
				var died: bool = deal_damage(run, e, float(pl.damage), "venom", 0.0, 1.3, pl.pos, str(pl.get("zone", "")))
				if died and pl.get("spread_on_kill", false) and pools.size() < 40:
					_burst("splash", e.pos, float(pl.radius) * 0.7, 0.39, pl.chain_pools)
					pools.append({
						"pos": e.pos,
						"radius": float(pl.radius) * 0.72,
						"damage": float(pl.damage) * 0.85,
						"life": 2.4,
						"max_life": 2.4,
						"tick": 0.25,
						"color": pl.color,
						"spread_on_kill": pl.chain_pools,
						"chain_pools": pl.chain_pools,
						"slow": pl.slow,
						"zone": str(pl.get("zone", "")),
					})
		i -= 1

func _update_pins(dt: float, run):
	for i in range(pins.size() - 1, -1, -1):
		var pin: Dictionary = pins[i]
		if not pin.landed:
			pin.delay = float(pin.delay) - dt
			if float(pin.delay) > 0.0:
				continue
			pin.landed = true
			_burst("crown", pin.pos, float(pin.radius), 0.33, pin.evolved)
			if not pin.has("group"):
				for e in run.enemies_in_radius(pin.pos, float(pin.radius)):
					if e.get("tier", "fodder") != "boss":
						e.pinned_timer = maxf(float(e.get("pinned_timer", 0.0)), float(pin.hold))
					if pin.shred and e.tier == "elite":
						e.armor_shred = maxf(float(e.get("armor_shred", 0.0)), 2.5)
					deal_damage(run, e, float(pin.damage), "swarm", 25.0, 1.0, pin.pos, str(pin.get("zone", "")))
				continue
		if pin.has("group"):
			for e in run.enemies_in_radius(pin.pos, pin.radius):
				if float(pin.group.get(e.uid, -1.0)) > run.elapsed or e.get("away", false) or run.elapsed < float(e.get("ready_at", -1.0)):
					continue
				if run.cave != null and not run.cave.wall_hit(pin.pos, e.pos, 1.0).is_empty():
					continue
				pin.group[e.uid] = run.elapsed + 0.55
				if e.tier != "boss" and not e.has("shrine"):
					e.pinned_timer = maxf(e.pinned_timer, pin.hold)
				deal_damage(run, e, pin.damage, "swarm", 0.0, 1.25, pin.pos, "active")
		pin.stay = float(pin.stay) - dt
		if float(pin.stay) <= 0.0:
			if pin.evolved and not pin.has("group"):
				_burst("crown", pin.pos, pin.radius, 0.32, true)
				deal_radius_damage(run, pin.pos, pin.radius, float(pin.damage) * 0.65, "swarm", 80.0, pin.pos, str(pin.get("zone", "")))
			if pin.get("ring_burst", false):
				_spawn_bone_shatter(pin.pos, float(pin.damage) * 0.5, pin.color)
			pins.remove_at(i)

func _expire_sentry(index: int):
	var s: Dictionary = sentries.pop_at(index)
	if s.explode_end:
		_burst("pulse", s.pos, 65.0 * float(s.area), 0.28)
		_spawn_bone_shatter(s.pos, float(s.damage) * 1.1, s.color)

func _update_sentries(dt: float, run):
	var i := sentries.size() - 1
	while i >= 0:
		var s: Dictionary = sentries[i]
		s.life = float(s.life) - dt
		if float(s.life) <= 0.0:
			_expire_sentry(i)
			i -= 1
			continue
		s.tick = float(s.tick) - dt
		if float(s.tick) <= 0.0:
			# 主动骨哨保留跨帧余量，低帧率下也能完成三轮（强化后四轮）齐射。
			var target := {}
			if s.has("focus"):
				s.tick += s.interval
				target = run.find_target(s.focus, 145.0, false)
			else:
				s.tick = float(s.interval)
			if target.is_empty():
				target = run.find_target(s.pos, float(s.reach), false)
			if not target.is_empty():
				var base_a := (Vector2(target.pos) - Vector2(s.pos)).angle()
				var cnt := int(s.shots)
				for k in cnt:
					var off := (float(k) - float(cnt - 1) * 0.5) * 0.16
					projectiles.append({
						"kind": "needle",
						"art": "quill",
						"evolved": s.art == "choir_e",
						"pos": s.pos,
						"vel": Vector2.from_angle(base_a + off) * 580.0,
						"homing": 4.2,
						"reach": s.reach,
						"radius": 6.5 * float(s.area),
						"damage": float(s.damage),
						"pierce": 2,
						"bounces": 0,
						"life": 0.9,
						"color": s.color,
						"hit_ids": {},
						"armor_mult": 1.0,
						"zone": str(s.get("zone", "")),
						"origin": s.pos,
					})
		i -= 1

func _update_decoys(dt: float, run):
	var i := decoys.size() - 1
	while i >= 0:
		var d: Dictionary = decoys[i]
		d.life = float(d.life) - dt
		if float(d.life) <= 0.0:
			bursts.append({"pos": d.pos, "radius": float(d.radius), "life": 0.28, "max_life": 0.28, "color": Color("#8ff0ff")})
			run.damage_enemies_in_radius(d.pos, float(d.radius), float(d.damage), "molt", 260.0, false)
			decoys.remove_at(i)
		i -= 1

func _burst(art: String, pos: Vector2, radius: float, duration: float, evolved := false):
	bursts.append({"art": art, "pos": pos, "radius": radius, "life": duration, "max_life": duration, "evolved": evolved})

# 高频命中火花独立限量，不挤掉攻击主体，也不参与伤害判定或消耗战斗随机数。
func _spark(art: String, pos: Vector2, radius: float, evolved := false):
	if sparks.size() < 48:
		sparks.append({"art": art, "pos": pos, "radius": radius, "life": 0.18, "max_life": 0.18, "evolved": evolved})

# 水火与全体节效果统一走单体、圆形和扇形命中判定，记录攻击体节坐标并结算猎首印记。
func deal_damage(run, target: Dictionary, amount: float, source: String, knockback := 0.0, armor_mult := 1.0,
		attack_origin := Vector2.INF, seg_zone := "") -> bool:
	if seg_zone == "active" and run.cave != null and attack_origin.is_finite() and not run.cave.wall_hit(attack_origin, target.pos, 1.0).is_empty():
		return false
	if "last_attack_origin" in run and attack_origin.is_finite():
		run.last_attack_origin = attack_origin
	var dmg := amount
	if seg_zone in ["mid", "tail"] and float(target.get("hunter_mark_until", -1.0)) > float(run.elapsed):
		dmg *= 1.18
	var killed: bool = run.damage_enemy(target, dmg, source, knockback, armor_mult, true, seg_zone == "active")
	if seg_zone == "front" and float(target.get("hp", 0.0)) > 0.0:
		target.hunter_mark_until = float(run.elapsed) + 2.8
		target.hunter_mark = 2.8
	return killed

func deal_radius_damage(run, center: Vector2, radius: float, amount: float, source: String, knockback := 0.0,
		attack_origin := Vector2.INF, seg_zone := ""):
	var orig := attack_origin if attack_origin.is_finite() else center
	if "last_attack_origin" in run:
		run.last_attack_origin = orig
	run.enemy_mgr.damage_pins_in_radius(center, radius, amount, run)
	for e in run.enemy_mgr.enemies:
		if float(e.hp) <= 0.0 or e.get("away", false):
			continue
		var rr := radius + float(e.radius)
		if Vector2(e.pos).distance_squared_to(center) <= rr * rr:
			deal_damage(run, e, amount, source, knockback, 1.0, orig, seg_zone)

func deal_arc_damage(run, origin: Vector2, direction: Vector2, radius: float, half_angle: float, amount: float,
		source: String, knockback: float, armor_mult: float, seg_zone := ""):
	if "last_attack_origin" in run:
		run.last_attack_origin = origin
	run.enemy_mgr.damage_pins_in_radius(origin + direction.normalized() * (radius * 0.45), radius * 0.72, amount * 1.25, run)
	var dn := direction.normalized()
	if seg_zone == "active" and run.cave != null:
		run.cave.try_break_alarm_crystal_along(origin, origin + dn * radius, 0.0, half_angle)
	for e in run.enemy_mgr.enemies:
		if float(e.hp) <= 0.0:
			continue
		var dvec := Vector2(e.pos) - origin
		var dist := dvec.length()
		if dist <= radius + float(e.radius):
			if dist < 24.0 or absf(dn.angle_to(dvec / maxf(dist, 0.001))) <= half_angle:
				deal_damage(run, e, amount, source, knockback, armor_mult, origin, seg_zone)

func _decay_visuals(dt: float, cent):
	for arr: Array in [beams, slash_arcs, bursts, sparks]:
		var i: int = arr.size() - 1
		while i >= 0:
			var fx: Dictionary = arr[i]
			fx.life = float(fx.life) - dt
			if float(fx.life) <= 0.0:
				arr.remove_at(i)
			elif fx.has("owner"):
				# 即时伤害已在出招时结算。只更新螯根或光束起点，跳跃与折射点不动。
				var index: int = cent.mounted_index(fx.owner)
				if index < 0:
					arr.remove_at(i)
				elif fx.has("pts"):
					fx.pts[0] = _weapon_origin(cent, index)
				else:
					fx.pos = _weapon_origin(cent, index)
			i -= 1

