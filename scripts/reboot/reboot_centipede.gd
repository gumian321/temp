extends RefCounted
## 编号 47「千足」纯蜈蚣体节控制器：
## 直接复用工程原版 120Hz 固定子步 `centipede_motion.gd`（临界阻尼转向 + 洞穴沿轨迹蛇行 + 窄道倒车），
## 叠加头/躯/尾位置专精、邻接共振、蜕壳冲刺与百足盘绕。

const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Motion = preload("res://scripts/centipede_motion.gd")
const Treasure = preload("res://scripts/reboot/reboot_treasure.gd")

const HEAD_RADIUS := 30.0
const BODY_SPACING := 58.0
const SEGMENT_RADIUS := 26.0

var head := Vector2.ZERO
var facing := Vector2.RIGHT
var velocity := Vector2.ZERO
var input_velocity := Vector2.ZERO
var engine_power := 285.0
var body_spacing := BODY_SPACING
var terrain = null
var history: Array = []
var motion := Motion.new()

var segments: Array[Dictionary] = []
var reserve: Array[Dictionary] = []
var auto_assembly := true
var salve_bonus := 0.0
var segment_positions: Array[Vector2] = []
var segment_angles: Array[float] = []
var tail_pos := Vector2.ZERO
var tail_angle := 0.0

var hp := 120.0
var max_hp := 120.0
var invuln_timer := 0.0
var hit_flash := 0.0
var move_distance := 0.0
var walk_phase := 0.0

# 蜕壳冲刺 (Molt Dash)
var dash_charges := 2
var dash_max_charges := 2
var dash_recharge_timer := 0.0
var dash_cooldown := 2.35
var dash_timer := 0.0
var dash_duration := 0.22
var dash_dir := Vector2.RIGHT
var dash_speed := 860.0
var was_dashing := false

# 百足盘绕 (Hundred-Foot Coil)
var coil_charge := 0.0
var coil_max := 100.0
var coil_timer := 0.0
var coil_duration := 2.6
var coil_angle := 0.0
var coil_spin := 1.0
var coil_center := Vector2.ZERO
var coil_pulse_pending := false
var coil_strangle_timer := 0.0

# 局内统计与被动加成缓存
var passives := {}
var active_ranks := {}
var temp_shield := 0.0
var temp_shield_max := 0.0
var stats := {}
var treasure := Treasure.new()
var meta_bonuses := {}

func setup(start_pos: Vector2, starter_weapon_id: String, meta: Dictionary = {}, cave_ref = null):
	meta_bonuses = meta.duplicate(true)
	terrain = cave_ref
	head = start_pos
	facing = Vector2.RIGHT
	velocity = Vector2.ZERO
	input_velocity = Vector2.ZERO
	move_distance = 0.0
	walk_phase = 0.0
	invuln_timer = 0.0
	hit_flash = 0.0
	dash_timer = 0.0
	was_dashing = false
	coil_timer = 0.0
	coil_charge = 35.0
	coil_pulse_pending = false
	coil_strangle_timer = 0.0
	passives.clear()
	active_ranks.clear()
	temp_shield = 0.0
	temp_shield_max = 0.0
	segments.clear()
	reserve.clear()
	auto_assembly = true
	salve_bonus = 0.0
	treasure = Treasure.new()
	segment_positions.clear()
	segment_angles.clear()
	motion.reset()
	_init_history()
	add_or_upgrade_weapon(starter_weapon_id)
	recompute_stats(true)
	dash_charges = dash_max_charges
	dash_recharge_timer = 0.0
	settle_at_entrance()

func _init_history():
	history.clear()
	if terrain != null and terrain.has_method("initial_trail"):
		history = terrain.initial_trail(head, facing)
	if history.size() < 2:
		history = [head, head - facing * 4.0]
		for i in range(2, 160):
			history.append(head - facing * (float(i) * 4.0))

func settle_at_entrance():
	var needed := float(segments.size() + 2) * body_spacing
	var length := 0.0
	for i in range(1, history.size()):
		length += Vector2(history[i - 1]).distance_to(Vector2(history[i]))
	if length < needed and history.size() > 2:
		var spiral := history.duplicate()
		var index := spiral.size() - 1
		var direction := -1
		while length < needed:
			index += direction
			var next_pt: Vector2 = spiral[index]
			length += Vector2(history.back()).distance_to(next_pt)
			history.append(next_pt)
			if index == 0 or index == spiral.size() - 1:
				direction = -direction
	motion.ensure_length(self)
	var trail := motion.cave_trail(self)
	for i in mini(trail.size(), motion.centers.size()):
		motion.centers[i] = Vector2(trail[i].point)
		var ang := Vector2(trail[i].direction).angle()
		motion.spine[i] = ang
		motion.route[i] = ang
		motion.orientations[i] = ang
	_sync_poses_from_motion()

# === 原版 centipede_motion.gd & centipede_legs.gd 兼容适配接口 ===
func segment_count() -> int:
	return segments.size()

# 同名、同级的体节也可能完全同值，换位后只能按实体查找。
func mounted_index(seg: Dictionary) -> int:
	for i in segments.size():
		if is_same(segments[i], seg):
			return i
	return -1

func segment_pose(index: int) -> Dictionary:
	if index <= 0 or index > segment_positions.size():
		return {"point": head, "direction": facing}
	return {"point": segment_positions[index - 1], "direction": Vector2.from_angle(segment_angles[index - 1])}

func ground_position(start: Vector2, desired: Vector2, radius: float) -> Vector2:
	if terrain == null or not terrain.has_method("move"):
		return desired
	return terrain.move(start, desired, radius)

func move_head(desired: Vector2):
	head = ground_position(head, desired, HEAD_RADIUS)

func path_sample(distance: float) -> Dictionary:
	var previous := head
	var rem := distance
	for pt in history:
		var p: Vector2 = pt
		var seg_len := previous.distance_to(p)
		if seg_len >= rem and seg_len > 0.001:
			return {"point": previous.lerp(p, rem / seg_len), "direction": (previous - p).normalized()}
		rem -= seg_len
		previous = p
	return {"point": previous - facing * rem, "direction": facing}

func recompute_stats(heal_delta: bool = false):
	var old_max := max_hp
	var vit_meta := float(meta_bonuses.get("vitality", 0)) * 20.0
	var might_meta := float(meta_bonuses.get("might", 0)) * 0.08
	var bite_meta := float(meta_bonuses.get("bite", 0))
	var mag_meta := float(meta_bonuses.get("magnet", 0)) * 45.0
	var dash_meta := float(meta_bonuses.get("dash", 0))

	var bonus_hp := 0.0
	var armor := 0.0
	var crit := 0.06
	var dmg := 1.0 + might_meta + treasure.power * 0.01
	var haste := 1.0 + treasure.haste * 0.01
	var area := 1.0
	var duration := 1.0
	var extra_proj := 0
	var speed_mult := 1.0
	var dash_rate := 1.0
	var magnet := 115.0 + mag_meta
	var xp_gain := 1.0
	var regen := 0.25
	var coil_rate := 1.0

	for pid in passives:
		var lv := int(passives[pid])
		if lv <= 0:
			continue
		var info := Catalog.passive_info(str(pid))
		var per: Dictionary = info.get("per_level", {})
		bonus_hp += float(per.get("max_hp", 0.0)) * lv
		armor += float(per.get("armor", 0.0)) * lv
		crit += float(per.get("crit", 0.0)) * lv
		dmg += float(per.get("damage", 0.0)) * lv
		haste += float(per.get("haste", 0.0)) * lv
		area += float(per.get("area", 0.0)) * lv
		duration += float(per.get("duration", 0.0)) * lv
		if per.has("projectile_step"):
			extra_proj += int((lv + 1) / 2)
			dmg += float(per.damage_per_pair) * int(lv / 2)
		speed_mult += float(per.get("speed", 0.0)) * lv
		dash_rate += float(per.get("dash_rate", 0.0)) * lv
		magnet += float(per.get("magnet", 0.0)) * lv
		xp_gain += float(per.get("xp_gain", 0.0)) * lv
		regen += float(per.get("regen", 0.0)) * lv
		coil_rate += float(per.get("coil_rate", 0.0)) * lv

	max_hp = 120.0 + vit_meta + bonus_hp + salve_bonus + treasure.life
	if heal_delta:
		hp = max_hp
	elif max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	else:
		hp = minf(hp, max_hp)

	dash_max_charges = 2 + (1 if int(dash_meta) >= 4 else 0)
	dash_cooldown = maxf(0.85, 2.35 * pow(0.88, dash_meta) / maxf(0.5, dash_rate))

	stats = {
		"damage": dmg,
		"crit": clampf(crit, 0.0, 0.85),
		"haste": haste,
		"area": area,
		"duration": duration,
		"extra_proj": extra_proj,
		"speed": 285.0 * speed_mult,
		"dash_rate": dash_rate,
		"armor": clampf(armor, 0.0, 0.60),
		"magnet": magnet,
		"xp_gain": xp_gain,
		"regen": regen,
		"coil_rate": coil_rate,
		"bite_power": 1.0 + bite_meta * 0.35,
		"can_break_hard_gate": int(bite_meta) >= 2,
		"copper_bonus": 1.0 + float(meta_bonuses.get("magnet", 0)) * 0.10,
	}

# 背包和身体存放同一种实体。移动时保留冷却、等级和蜕变，只改变所在位置。
func _new_segment(wid: String) -> Dictionary:
	return {
		"id": wid, "family": Catalog.weapon_info(wid).family,
		"level": 1, "evolved": "", "cooldown": 0.15, "pulse": 0.0,
		"overheat": 0.0,
	}

func is_segment_overheated(idx: int) -> bool:
	if idx < 0 or idx >= segments.size():
		return false
	return float(segments[idx].get("overheat", 0.0)) > 0.0

func overheat_segment(idx: int, duration: float = 2.5):
	if idx < 0 or idx >= segments.size() or duration <= 0.0:
		return
	segments[idx].overheat = maxf(float(segments[idx].get("overheat", 0.0)), duration)
	segments[idx].pulse = 1.0

func overheat_segments_along(a: Vector2, b: Vector2, radius: float, hit_set: Dictionary, max_hits: int = 2, duration: float = 2.2) -> int:
	var triggered := 0
	var reach2 := (radius + SEGMENT_RADIUS) * (radius + SEGMENT_RADIUS)
	for i in segment_positions.size():
		if hit_set.size() >= max_hits:
			break
		if hit_set.has(i):
			continue
		var sp: Vector2 = segment_positions[i]
		var nearest := Geometry2D.get_closest_point_to_segment(sp, a, b) if not a.is_equal_approx(b) else a
		if nearest.distance_squared_to(sp) <= reach2:
			hit_set[i] = true
			overheat_segment(i, duration)
			triggered += 1
	return triggered

func _auto_slot(seg: Dictionary) -> int:
	for i in segments.size():
		if segments[i].family == seg.family:
			return i + 1
	match Catalog.weapon_info(seg.id).preferred_zone:
		"front": return 0
		"mid": return segments.size() - 1 if segments.size() >= 2 else segments.size()
	return segments.size()

func _insert_segment(seg: Dictionary, slot: int):
	segments.insert(slot, seg)
	var prev_len := motion.centers.size()
	motion.ensure_length(self)
	if motion.centers.size() > prev_len:
		var trail := motion.cave_trail(self)
		for idx in range(prev_len, mini(trail.size(), motion.centers.size())):
			motion.centers[idx] = Vector2(trail[idx].point)
			var ang := Vector2(trail[idx].direction).angle()
			motion.spine[idx] = ang
			motion.route[idx] = ang
			motion.orientations[idx] = ang
	_sync_poses_from_motion()

func upgrade_target(wid: String) -> int:
	var best := -1
	for i in segments.size():
		var seg := segments[i]
		if seg.id != wid or not str(seg.evolved).is_empty() or int(seg.level) >= Catalog.MAX_WEAPON_LEVEL:
			continue
		if best < 0 or int(seg.level) > int(segments[best].level):
			best = i
	return best

func can_receive_weapon(wid: String) -> bool:
	return Catalog.WEAPONS.has(wid) and (reserve.size() < Catalog.RESERVE_CAPACITY or
		(auto_assembly and (segments.size() < Catalog.MAX_SEGMENTS or upgrade_target(wid) >= 0)))

func receive_weapon(wid: String) -> Dictionary:
	if auto_assembly:
		var result := add_or_upgrade_weapon(wid)
		if result.action != "full":
			return result
	if not can_receive_weapon(wid):
		return {"action": "full", "index": -1, "segment": {}}
	var seg := _new_segment(wid)
	reserve.append(seg)
	return {"action": "reserve", "index": reserve.size() - 1, "segment": seg}

func add_or_upgrade_weapon(weapon_id: String) -> Dictionary:
	var index := upgrade_target(weapon_id)
	if index >= 0:
		var seg := segments[index]
		seg.level += 1
		return {"action": "upgrade", "index": index, "segment": seg}
	if segments.size() >= Catalog.MAX_SEGMENTS or not Catalog.WEAPONS.has(weapon_id):
		return {"action": "full", "index": -1, "segment": {}}
	var new_seg := _new_segment(weapon_id)
	index = _auto_slot(new_seg)
	_insert_segment(new_seg, index)
	return {"action": "add", "index": index, "segment": new_seg}

# gap 的索引是取下源体节前的缝隙编号，0 在头后，size 在尾端。
func can_place(source: String, index: int, target: String, slot: int) -> bool:
	if source not in ["body", "bag"] or target not in ["body", "bag", "gap"]:
		return false
	var items := segments if source == "body" else reserve
	if index < 0 or index >= items.size() or slot < 0:
		return false
	if target == "gap":
		if slot > segments.size():
			return false
		if source == "body":
			return slot != index and slot != index + 1
		return segments.size() < Catalog.MAX_SEGMENTS
	var dest := segments if target == "body" else reserve
	if target == "bag" and slot >= reserve.size():
		return source == "body" and segments.size() > 1 and slot < Catalog.RESERVE_CAPACITY
	if slot >= dest.size() or (source == target and index == slot) or (source == "body" and target == "bag"):
		return false
	var a := items[index]
	var b := dest[slot]
	return a.id == b.id and a.evolved == "" and b.evolved == "" and maxi(a.level, b.level) < Catalog.MAX_WEAPON_LEVEL

func place(source: String, index: int, target: String, slot: int) -> int:
	if not can_place(source, index, target, slot):
		return -1
	if target == "gap":
		if source == "body":
			var to := slot - int(slot > index)
			move_segment(index, to)
			return to
		_insert_segment(reserve.pop_at(index), slot)
		return slot
	if target == "bag" and source == "body":
		var stowed: Dictionary = segments.pop_at(index)
		stowed.erase("orb_positions")
		reserve.append(stowed)
		refresh_segment_poses()
		return reserve.size() - 1
	var items := segments if source == "body" else reserve
	var dest := segments if target == "body" else reserve
	var kept := dest[slot]
	kept.level = maxi(kept.level, items[index].level) + 1
	items.remove_at(index)
	if source == "body":
		refresh_segment_poses()
	return slot - int(source == target and index < slot)

# 身体和背包都满时也能换装，不借用临时空位，不触发同名合成。
func exchange_weapon(bag_index: int, body_index: int) -> bool:
	if bag_index < 0 or bag_index >= reserve.size() or body_index < 0 or body_index >= segments.size():
		return false
	var old := segments[body_index]
	old.erase("orb_positions")
	segments[body_index] = reserve[bag_index]
	reserve[bag_index] = old
	return true

func assemble_reserve():
	var i := 0
	while i < reserve.size():
		var seg := reserve[i]
		var other := upgrade_target(seg.id)
		if other >= 0 and place("bag", i, "body", other) >= 0:
			continue
		if place("bag", i, "gap", _auto_slot(seg)) < 0:
			i += 1

func add_passive(passive_id: String) -> int:
	var cur := int(passives.get(passive_id, 0))
	if cur >= Catalog.MAX_PASSIVE_LEVEL:
		return cur
	if cur == 0 and passives.size() >= Catalog.MAX_PASSIVES:
		return 0
	passives[passive_id] = cur + 1
	recompute_stats(false)
	return cur + 1

# 按体节顺序选招，同类共用等级与冷却，取已装配中最强的一节。
func active_segments() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var positions := {}
	for seg in segments:
		if not positions.has(seg.id):
			positions[seg.id] = result.size()
			result.append(seg)
			continue
		var i := int(positions[seg.id])
		if (not str(seg.evolved).is_empty() and str(result[i].evolved).is_empty()) or int(seg.level) > int(result[i].level):
			result[i] = seg
	return result

func active_rank(wid: String) -> int:
	return int(active_ranks.get(wid, 1))

func upgrade_active(wid: String) -> bool:
	if active_rank(wid) >= Catalog.MAX_ACTIVE_LEVEL:
		return false
	for seg in segments:
		if seg.id == wid:
			active_ranks[wid] = active_rank(wid) + 1
			return true
	return false

func add_temp_shield(amount: float, limit_ratio: float = 0.34):
	if amount <= 0.0 or temp_shield >= max_hp * limit_ratio:
		return
	temp_shield = minf(max_hp * limit_ratio, temp_shield + amount)
	temp_shield_max = maxf(temp_shield, temp_shield_max)

func absorb_shield(amount: float) -> float:
	var absorbed := minf(temp_shield, maxf(0.0, amount))
	temp_shield -= absorbed
	if temp_shield <= 0.01:
		temp_shield = 0.0
		temp_shield_max = 0.0
	return amount - absorbed

func evolve_segment(index: int) -> String:
	if index < 0 or index >= segments.size():
		return ""
	var seg := segments[index]
	if not Catalog.can_evolve(seg, passives):
		return ""
	var info := Catalog.weapon_info(str(seg.id))
	var evo_id := str(info.get("evolve_id", ""))
	if evo_id.is_empty():
		return ""
	seg.evolved = evo_id
	seg.pulse = 1.0
	return evo_id

func evolvable_indices() -> Array[int]:
	var result: Array[int] = []
	for i in segments.size():
		if Catalog.can_evolve(segments[i], passives):
			result.append(i)
	return result

func swap_segments(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= segments.size() or b >= segments.size() or a == b:
		return false
	var tmp := segments[a]
	segments[a] = segments[b]
	segments[b] = tmp
	return true

func move_segment(from_index: int, to_index: int) -> bool:
	if from_index < 0 or from_index >= segments.size() or to_index < 0 or to_index >= segments.size() or from_index == to_index:
		return false
	var seg: Dictionary = segments.pop_at(from_index)
	segments.insert(to_index, seg)
	return true

func segment_zone(index: int) -> String:
	return Catalog.zone_for_slot(index, segments.size())

func adjacent_resonance_bonus(index: int) -> float:
	if index < 0 or index >= segments.size():
		return 0.0
	var fam := str(segments[index].family)
	var links := 0
	if index > 0 and str(segments[index - 1].family) == fam:
		links += 1
	if index + 1 < segments.size() and str(segments[index + 1].family) == fam:
		links += 1
	return float(links) * 0.15

func resonance_pairs() -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	for i in range(segments.size() - 1):
		if str(segments[i].family) == str(segments[i + 1].family):
			pairs.append(Vector2i(i, i + 1))
	return pairs

func is_dashing() -> bool:
	return dash_timer > 0.0

func is_coiling() -> bool:
	return coil_timer > 0.0

func can_dash() -> bool:
	return dash_charges > 0 and dash_timer <= 0.0

func try_dash(intent: Vector2) -> Dictionary:
	if not can_dash():
		return {}
	dash_charges -= 1
	dash_timer = dash_duration
	invuln_timer = maxf(invuln_timer, dash_duration + 0.14)
	dash_dir = intent.normalized() if intent.length_squared() > 0.01 else facing.normalized()
	if dash_dir.is_zero_approx():
		dash_dir = Vector2.RIGHT
	facing = dash_dir
	return {
		"decoy_pos": head,
		"decoy_angle": facing.angle(),
		"dir": dash_dir,
	}

func can_coil() -> bool:
	return coil_charge >= coil_max and coil_timer <= 0.0

func try_coil() -> bool:
	if not can_coil():
		return false
	coil_charge = 0.0
	coil_timer = coil_duration
	var ring_r := clampf(68.0 + float(segments.size()) * 7.5, 76.0, 124.0)
	var side := facing.normalized().orthogonal()
	coil_spin = 1.0
	var cand_a := head + side * ring_r
	var cand_b := head - side * ring_r
	if terrain != null and terrain.has_method("wall_blocked"):
		if terrain.wall_blocked(cand_a, HEAD_RADIUS) and not terrain.wall_blocked(cand_b, HEAD_RADIUS):
			coil_spin = -1.0
			coil_center = ground_position(head, cand_b, HEAD_RADIUS)
		else:
			coil_center = ground_position(head, cand_a, HEAD_RADIUS)
	else:
		coil_center = cand_a
	coil_angle = (head - coil_center).angle()
	coil_pulse_pending = true
	coil_strangle_timer = 0.0
	invuln_timer = maxf(invuln_timer, 0.35)
	return true

func consume_coil_pulse() -> bool:
	if not coil_pulse_pending:
		return false
	coil_pulse_pending = false
	return true

func coil_enclosure_center() -> Vector2:
	if segment_positions.is_empty():
		return coil_center if coil_timer > 0.0 else head
	var sum := head
	for sp: Vector2 in segment_positions:
		sum += sp
	var centroid := sum / float(segment_positions.size() + 1)
	return centroid.lerp(coil_center, 0.38) if coil_timer > 0.0 else centroid

func add_coil_charge(amount: float):
	if coil_timer > 0.0:
		return
	coil_charge = minf(coil_max, coil_charge + amount * float(stats.get("coil_rate", 1.0)))

func take_damage(raw_amount: float) -> float:
	if invuln_timer > 0.0 or hp <= 0.0:
		return 0.0
	var factor := 1.0 - float(stats.get("armor", 0.0))
	if coil_timer > 0.0:
		factor *= 0.50
	var dealt := maxf(1.0, raw_amount * factor)
	hp = maxf(0.0, hp - dealt)
	invuln_timer = 0.32
	hit_flash = 0.25
	return dealt

func heal(amount: float):
	if hp <= 0.0 or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)

func step(dt: float, intent: Vector2, cave, speed_scale: float = 1.0) -> Dictionary:
	if temp_shield > 0.0:
		absorb_shield(dt * 3.5)
	var events := {"coil_finished": false, "dash_excavate": Vector2.INF}
	terrain = cave
	invuln_timer = maxf(0.0, invuln_timer - dt)
	hit_flash = maxf(0.0, hit_flash - dt)
	if hp > 0.0:
		heal(float(stats.get("regen", 0.0)) * dt)
	if dash_charges < dash_max_charges:
		dash_recharge_timer += dt
		if dash_recharge_timer >= dash_cooldown:
			dash_recharge_timer -= dash_cooldown
			dash_charges += 1
	else:
		dash_recharge_timer = 0.0

	for seg in segments:
		seg.pulse = maxf(0.0, float(seg.get("pulse", 0.0)) - dt * 2.5)
		if float(seg.get("overheat", 0.0)) > 0.0:
			seg.overheat = maxf(0.0, float(seg.get("overheat", 0.0)) - dt)

	var old_head := head
	var base_speed := float(stats.get("speed", 285.0)) * speed_scale

	if coil_timer > 0.0:
		coil_timer -= dt
		var ring_r := clampf(68.0 + float(segments.size()) * 7.5, 76.0, 124.0)
		if intent.length_squared() > 0.01:
			var drift := intent.normalized() * base_speed * 0.42 * dt
			coil_center = ground_position(coil_center, coil_center + drift, HEAD_RADIUS)
		var radial := head - coil_center
		var r_len := radial.length()
		var r_dir := radial / r_len if r_len > 6.0 else -facing.orthogonal() * coil_spin
		var tangent := r_dir.orthogonal() * (-coil_spin)
		var steer_dir := (tangent + r_dir * clampf((ring_r - r_len) * 0.015, -0.45, 0.45)).normalized()
		# 盘绕始终向前高速环切，避免触发窄道倒车导致体节堆叠
		if steer_dir.dot(facing) < 0.15:
			steer_dir = facing.rotated(coil_spin * 1.15).normalized()
		# 盘绕期间保持环形轨迹稳定，仅同步飞石时钟而不乱削走廊岩壁。
		if cave != null and cave.has_method("dig"):
			cave.dig(head, Vector2.ZERO, facing, HEAD_RADIUS, dt)
		motion.step(self, dt, steer_dir, 360.0)
		if head.distance_to(old_head) < 0.8:
			coil_spin = -coil_spin
			coil_center = ground_position(head, head + facing.orthogonal() * (coil_spin * ring_r), HEAD_RADIUS)
		walk_phase += velocity.length() * dt * 0.075
		if coil_timer <= 0.0:
			coil_timer = 0.0
			events.coil_finished = true
		_sync_poses_from_motion()
		return events

	if dash_timer > 0.0:
		was_dashing = true
		dash_timer = maxf(0.0, dash_timer - dt)
		# 冲刺走独立的开凿路径，但飞石寿命和上次咬掘的接触状态仍需每帧更新。
		if cave != null and cave.has_method("dig"):
			cave.dig(head, Vector2.ZERO, facing, HEAD_RADIUS, dt)
		if cave != null and cave.has_method("dash_excavate"):
			var hit_pt: Vector2 = cave.dash_excavate(head, dash_dir, HEAD_RADIUS, dash_speed * dt + 14.0)
			if hit_pt.is_finite():
				events.dash_excavate = hit_pt
		facing = dash_dir
		velocity = dash_dir * dash_speed
		motion.step(self, dt, dash_dir, dash_speed)
	else:
		if was_dashing:
			velocity = velocity.limit_length(base_speed)
			was_dashing = false
		var desired := intent.limit_length()
		# 由实际接触的岩格判定能否咬开。探索阶段的暗脉可以穿过未来的撞柱位置。
		if cave != null and cave.has_method("dig"):
			var bite := desired.normalized() if desired.length_squared() > 0.01 else Vector2.ZERO
			cave.dig(head, bite, facing, HEAD_RADIUS, dt, float(stats.get("bite_power", 1.0)) >= 1.7)
		motion.step(self, dt, desired, base_speed)

	var dist := head.distance_to(old_head)
	if dist > 0.001:
		move_distance += dist
	walk_phase += velocity.length() * dt * 0.075

	_sync_poses_from_motion()
	return events

func refresh_segment_poses():
	motion.ensure_length(self)
	_sync_poses_from_motion()

func _sync_poses_from_motion():
	var posed := motion.poses(self)
	var n := segments.size()
	segment_positions.resize(n)
	segment_angles.resize(n)
	var leader_pos := head
	var leader_ang := facing.angle()
	for i in n:
		var raw_pos: Vector2
		var raw_ang: float
		if i + 1 < posed.size():
			raw_pos = Vector2(posed[i + 1].point)
			raw_ang = Vector2(posed[i + 1].direction).angle()
		else:
			raw_pos = leader_pos - Vector2.from_angle(leader_ang) * body_spacing
			raw_ang = leader_ang
		segment_positions[i] = raw_pos
		segment_angles[i] = raw_ang
		leader_pos = raw_pos
		leader_ang = raw_ang
	if n == 0:
		tail_pos = head
		tail_angle = facing.angle()
	else:
		tail_pos = segment_positions[n - 1]
		tail_angle = segment_angles[n - 1]
