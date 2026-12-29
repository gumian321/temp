extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const ExpeditionText = preload("res://scripts/rogue/expedition_text.gd")

const MAX_BOLUSES := 5
const OVERSTUFFED_COUNT := 4
const MAX_MEAL_BUFFER := 3
const MEAL_BUFFER_TTL := 14.0
const MAX_SWALLOW_PER_DASH := 3
const MAX_SWALLOW_PER_CHOMP := 3
const DASH_SWALLOW_REACH := 66.0
const DASH_SWALLOW_FORWARD := 30.0
const CARCASS_LIFE := 6.5
const CARCASS_PULL_RADIUS := 105.0
const CARCASS_DASH_PULL_RADIUS := 165.0
const CARCASS_EAT_RADIUS := 42.0
const MAX_CARCASSES := 28
const CHOMP_COOLDOWN := 0.85
const CHOMP_REACH := 118.0
const CHOMP_COS := 0.42
const CHOMP_LUNGE := 36.0
const CRACKED_DURATION := 3.5
const CRACKED_THRESHOLD_BONUS := 0.25
const BOSS_BITE_ICD := 2.2
const SPIT_SPEED := 720.0
const SPIT_MAX_LIFE := 1.15
const DIGEST_BUFF_DURATION := 1.65
const MAX_TAIL_PAYLOADS := 18
const MAX_LARVAE := 16

const TRAITS := {
	"flesh": {
		"name": "丰肉", "color": Color("ff6f78"), "threshold": 1.0,
		"damage_mult": 1.35, "haste_mult": 1.0, "heal": 3.0, "repair": 0.0, "shield": 0.0,
	},
	"frenzy": {
		"name": "疾镰", "color": Color("6cebb1"), "threshold": 1.0,
		"damage_mult": 1.12, "haste_mult": 2.0, "heal": 1.5, "repair": 0.0, "shield": 0.0,
	},
	"volley": {
		"name": "翅囊", "color": Color("c48cff"), "threshold": 0.85,
		"damage_mult": 1.10, "haste_mult": 1.15, "heal": 1.5, "repair": 0.0, "shield": 0.0,
	},
	"chitin": {
		"name": "硬甲", "color": Color("e5be73"), "threshold": 0.65,
		"damage_mult": 1.08, "haste_mult": 1.0, "heal": 1.0, "repair": 0.18, "shield": 3.5,
	},
	"egg": {
		"name": "鲜卵", "color": Color("9de67c"), "threshold": 1.0,
		"damage_mult": 1.25, "haste_mult": 1.10, "heal": 6.0, "repair": 0.08, "shield": 0.0,
	},
	"apex": {
		"name": "霸主", "color": Color("ff9e52"), "threshold": 0.45,
		"damage_mult": 1.45, "haste_mult": 1.70, "heal": 6.0, "repair": 0.25, "shield": 4.0,
	},
	"boss_chunk": {
		"name": "首领肉", "color": Color("ffcf68"), "threshold": 1.0,
		"damage_mult": 1.50, "haste_mult": 1.75, "heal": 8.0, "repair": 0.25, "shield": 4.0,
	},
}

const RECIPES := {
	"blood_feast": {"title": "鲜血盛宴", "color": Color("ff5c72"), "summary": "回血修节 · 震退"},
	"mantis_overdrive": {"title": "螳螂狂潮", "color": Color("68f0b8"), "summary": "全节攻速 +45%"},
	"chitin_bastion": {"title": "甲壳堡垒", "color": Color("f0c670"), "summary": "护盾 · 全节减伤"},
	"omnivore_medley": {"title": "杂食狂欢", "color": Color("b6e97d"), "summary": "幼体群袭 · 伤害 +25%"},
	"thermal_boil": {"title": "毒焰蒸腾", "color": Color("ff884d"), "summary": "全身蒸汽爆震"},
	"tempest_surge": {"title": "雷风裂空", "color": Color("7be0ff"), "summary": "首尾连锁落雷"},
	"soul_collapse": {"title": "圣骸湮灭", "color": Color("dfc2ff"), "summary": "引力坍缩破盾"},
	"apex_devourer": {"title": "霸主饕餮", "color": Color("ffd86b"), "summary": "巨颚吞噬 · 全伤 +35%"},
}

var boluses: Array[Dictionary] = []
var meal_buffer: Array[Dictionary] = []
var carcasses: Array[Dictionary] = []
var tail_payloads: Array[Dictionary] = []
var spit_orbs: Array[Dictionary] = []
var larvae: Array[Dictionary] = []
var audio_events: Array[Dictionary] = []

var temp_shield := 0.0
var temp_shield_max := 0.0
var chomp_cooldown := 0.0
var dash_swallow_count := 0
var boss_bite_until: Dictionary = {}
var element_recipe_cd: Dictionary = {}
var frenzy_speed_until := -INF
var overdrive_until := -INF
var bastion_until := -INF
var omnivore_until := -INF
var apex_until := -INF
var lightened_until := -INF
var apex_spit_charged := false
var mouth_surge := 0.0
var last_recipe_id := ""
var last_recipe_until := -INF
var _bolus_serial := 0
var _was_dashing := false

func reset() -> void:
	boluses.clear()
	meal_buffer.clear()
	carcasses.clear()
	tail_payloads.clear()
	spit_orbs.clear()
	larvae.clear()
	audio_events.clear()
	temp_shield = 0.0
	temp_shield_max = 0.0
	chomp_cooldown = 0.0
	dash_swallow_count = 0
	boss_bite_until.clear()
	element_recipe_cd.clear()
	frenzy_speed_until = -INF
	overdrive_until = -INF
	bastion_until = -INF
	omnivore_until = -INF
	apex_until = -INF
	lightened_until = -INF
	apex_spit_charged = false
	mouth_surge = 0.0
	last_recipe_id = ""
	last_recipe_until = -INF
	_bolus_serial = 0
	_was_dashing = false

func is_overstuffed() -> bool:
	return boluses.size() >= OVERSTUFFED_COUNT

func has_apex(run) -> bool:
	return run != null and run.elapsed < apex_until

func has_overdrive(run) -> bool:
	return run != null and run.elapsed < overdrive_until

func has_bastion(run) -> bool:
	return run != null and run.elapsed < bastion_until

func has_omnivore(run) -> bool:
	return run != null and run.elapsed < omnivore_until

func jaw_scale(run) -> float:
	var scale := 1.0
	if has_apex(run): scale = 1.35
	if mouth_surge > 0.0: scale = maxf(scale, 1.0 + mouth_surge * 0.28)
	return scale

func movement_speed_mult(run) -> float:
	if run == null: return 1.0
	var mult := 1.0
	if is_overstuffed():
		var slow := maxf(0.03, 0.10 - run.passive_strength("stride") * 0.015)
		mult *= 1.0 - slow
	if run.elapsed < lightened_until: mult *= 1.20
	if run.elapsed < frenzy_speed_until: mult *= 1.14
	return mult

func global_damage_mult(run) -> float:
	if run == null: return 1.0
	var mult := 1.0
	if has_omnivore(run): mult *= 1.25
	if has_apex(run): mult *= 1.35
	return mult

func part_haste_mult(run, part: Dictionary) -> float:
	if run == null: return 1.0
	var mult := 1.45 if has_overdrive(run) else 1.0
	if not part.is_empty():
		var buff: Dictionary = part.get("digest_buff", {})
		if not buff.is_empty() and float(buff.get("until", -INF)) > run.elapsed:
			mult *= float(buff.get("haste_mult", 1.0))
	return mult

func part_damage_mult(run, part: Dictionary) -> float:
	if run == null: return 1.0
	var mult := global_damage_mult(run)
	if not part.is_empty():
		var buff: Dictionary = part.get("digest_buff", {})
		if not buff.is_empty() and float(buff.get("until", -INF)) > run.elapsed:
			mult *= float(buff.get("damage_mult", 1.0))
	return mult

func part_element_override(run, part: Dictionary) -> String:
	if run == null or part.is_empty(): return ""
	var buff: Dictionary = part.get("digest_buff", {})
	if buff.is_empty() or float(buff.get("until", -INF)) <= run.elapsed: return ""
	var element: String = str(buff.get("element", "neutral"))
	return "" if element == "neutral" else element

func part_damage_taken_mult(run, part: Dictionary) -> float:
	if run == null: return 1.0
	var mult := 0.50 if has_bastion(run) else 1.0
	if not part.is_empty() and float(part.get("digest_shield_until", -INF)) > run.elapsed:
		mult *= 0.55
	return mult

func on_organ_hit(run, part: Dictionary, source: Vector2) -> void:
	if run == null or not has_bastion(run) or not source.is_finite(): return
	var power := _digestion_power(run) * 0.55
	var origin: Vector2 = part.get("position", run.pos)
	for enemy in run.nearby(origin, 72.0):
		if run.line_clear(origin, enemy.pos):
			run.deal(enemy, power, "blade", true, "earth", origin)
			enemy.knock += origin.direction_to(enemy.pos) * 140.0

func absorb_head_shield(amount: float) -> float:
	if temp_shield <= 0.0 or amount <= 0.0: return amount
	var absorbed := minf(temp_shield, amount)
	temp_shield = maxf(0.0, temp_shield - absorbed)
	if temp_shield <= 0.01:
		temp_shield = 0.0
		temp_shield_max = 0.0
	return maxf(0.0, amount - absorbed)

func classify_enemy(enemy: Dictionary) -> Dictionary:
	var kind: String = str(enemy.get("kind", "grunt"))
	var room_skill: String = str(enemy.get("room_skill", ""))
	var element: String = str(enemy.get("element", "neutral"))
	var trait_id := "flesh"
	if kind == "boss":
		trait_id = "boss_chunk"
	elif kind == "elite" or room_skill in ["brood_keeper", "hatchery_web", "grove_spore", "grove_shield_source"]:
		trait_id = "apex"
	elif kind == "guard" or room_skill in ["grove_shell", "grove_ram", "stone_charge", "grove_gate_guard"]:
		trait_id = "chitin"
	elif kind == "shooter" or room_skill == "needle_wing":
		trait_id = "volley"
	elif kind == "runner" or room_skill == "pounce":
		trait_id = "frenzy"
	else:
		trait_id = "flesh"
	var spec: Dictionary = TRAITS[trait_id]
	var color: Color = Catalog.ELEMENT_COLORS.get(element, spec.color) if element != "neutral" else spec.color
	return {
		"trait": trait_id,
		"element": element,
		"color": color,
		"species": str(enemy.get("species", "grub")),
	}

func swallow_threshold(run, enemy: Dictionary) -> float:
	var kind: String = str(enemy.get("kind", "grunt"))
	if kind == "boss": return 0.0
	var info := classify_enemy(enemy)
	var base: float = float(TRAITS[info.trait].threshold)
	if info.trait == "chitin" and float(enemy.get("recover", 0.0)) > 0.0:
		base = maxf(base, 0.80)
	if run != null:
		if float(enemy.get("cracked_until", -INF)) > run.elapsed:
			base += CRACKED_THRESHOLD_BONUS
		if float(enemy.get("bleed", 0.0)) > 0.0 and run.lv("hemorrhage") > 0:
			base += 0.15
		if has_apex(run):
			base += 0.15
	return clampf(base, 0.20, 1.0)

func is_edible(run, enemy: Dictionary) -> bool:
	if enemy.is_empty() or float(enemy.get("hp", 0.0)) <= 0.0 or enemy.get("dead", false): return false
	if str(enemy.get("kind", "")) == "boss": return false
	if enemy.get("emerging", 0.0) > 0.0 or enemy.get("burrowed", false): return false
	if float(enemy.get("ram_armor", 0.0)) > 0.0: return false
	var ratio: float = float(enemy.hp) / maxf(1.0, float(enemy.max_hp))
	return ratio <= swallow_threshold(run, enemy) + 0.0001

func is_nest_edible(nest: Dictionary) -> bool:
	if nest.is_empty() or float(nest.get("hp", 0.0)) <= 0.0: return false
	var max_hp: float = maxf(1.0, float(nest.get("max_hp", nest.hp)))
	return float(nest.hp) / max_hp <= float(TRAITS.egg.threshold) + 0.0001

func can_bite_boss(run, boss: Dictionary) -> bool:
	if run == null or boss.is_empty() or float(boss.get("hp", 0.0)) <= 0.0: return false
	if boss.get("burrowed", false) or float(boss.get("emerging", 0.0)) > 0.0: return false
	if boss.has("plates") and run.major_player_withdrawn(): return false
	var open: bool = Boss.shell_open(boss) or float(boss.get("recover", 0.0)) > 0.0 or not boss.has("plates")
	if not open: return false
	return run.elapsed >= float(boss_bite_until.get(int(boss.uid), -INF))

func tick(run, dt: float, dash_active: bool, dash_started: bool, devour_pressed: bool, aim_dir: Vector2) -> void:
	if run == null or dt < 0.0: return
	var haste_factor: float = 1.0 + float(run.passive_strength("haste")) * 0.08
	chomp_cooldown = maxf(0.0, chomp_cooldown - dt * haste_factor)
	mouth_surge = maxf(0.0, mouth_surge - dt * 2.8)
	if run.elapsed >= bastion_until and temp_shield > 0.0:
		temp_shield = maxf(0.0, temp_shield - dt * 4.0)
		if temp_shield <= 0.01:
			temp_shield = 0.0
			temp_shield_max = 0.0
	if dash_started:
		dash_swallow_count = 0
		if has_overdrive(run):
			_emit_overdrive_dash_slice(run)
	if dash_active and not _was_dashing:
		dash_swallow_count = 0
	_was_dashing = dash_active
	if dash_active and dash_swallow_count < MAX_SWALLOW_PER_DASH:
		_try_dash_swallow(run)
	if devour_pressed:
		trigger_devour_action(run, aim_dir)
	_step_carcasses(run, dt, dash_active)
	_expire_meal_buffer(run)
	_step_boluses(run, dt)
	_step_spit_orbs(run, dt)
	_step_tail_payloads(run, dt)
	_step_larvae(run, dt)

func trigger_devour_action(run, aim_dir: Vector2) -> String:
	if run == null or run.state != "running": return ""
	var direction := aim_dir.normalized() if not aim_dir.is_zero_approx() else Vector2(run.facing).normalized()
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	if not boluses.is_empty():
		_fire_regurgitate_spit(run, direction)
		return "spit"
	if chomp_cooldown > 0.0: return ""
	_execute_ironjaw_chomp(run, direction)
	return "chomp"

func _try_dash_swallow(run) -> void:
	var heading: Vector2 = Vector2(run.dash_axis).normalized()
	if heading.is_zero_approx(): heading = Vector2(run.facing).normalized()
	var probe: Vector2 = Vector2(run.pos) + heading * DASH_SWALLOW_FORWARD
	var swallowed_any := false
	for enemy in run.nearby(probe, DASH_SWALLOW_REACH, 48.0):
		if dash_swallow_count >= MAX_SWALLOW_PER_DASH or boluses.size() >= MAX_BOLUSES: break
		if not run.line_clear(run.pos, enemy.pos): continue
		if enemy.kind == "boss":
			if can_bite_boss(run, enemy):
				_bite_boss_chunk(run, enemy, heading)
				dash_swallow_count += 1
				swallowed_any = true
			continue
		if is_edible(run, enemy):
			_swallow_enemy(run, enemy, heading)
			dash_swallow_count += 1
			swallowed_any = true
	if dash_swallow_count < MAX_SWALLOW_PER_DASH and boluses.size() < MAX_BOLUSES:
		for i in range(run.nests.size() - 1, -1, -1):
			if dash_swallow_count >= MAX_SWALLOW_PER_DASH or boluses.size() >= MAX_BOLUSES: break
			var nest: Dictionary = run.nests[i]
			if not is_nest_edible(nest): continue
			if probe.distance_to(nest.pos) > DASH_SWALLOW_REACH + 24.0: continue
			if not run.line_clear(run.pos, nest.pos): continue
			_swallow_nest(run, nest, heading)
			dash_swallow_count += 1
			swallowed_any = true
	if swallowed_any:
		run.invulnerable = maxf(run.invulnerable, 0.22)
		run.body_dodge_until = maxf(run.body_dodge_until, run.elapsed + 0.22)

func _execute_ironjaw_chomp(run, direction: Vector2) -> void:
	chomp_cooldown = CHOMP_COOLDOWN
	mouth_surge = 1.0
	var lunge_dist: float = CHOMP_LUNGE * (1.0 + float(run.passive_strength("stride")) * 0.10)
	if run.body != null:
		run.body.facing = direction
		run.body.move_head(run.pos + direction * lunge_dist)
		run.pos = run.body.head
		run.facing = direction
		run.body.refresh_positions()
	else:
		run.facing = direction
		run.pos = run.clip_to_cave(run.pos, run.pos + direction * lunge_dist)
	var jaw_reach := CHOMP_REACH * jaw_scale(run)
	var bite_center: Vector2 = Vector2(run.pos) + direction * (jaw_reach * 0.48)
	var bite_color: Color = Color("ffd86b") if has_apex(run) else Color("ff936e")
	run.emit_fx("jaw_open", bite_center, bite_center + direction * 24.0, jaw_reach * 0.56, bite_color, 0.11)
	run.emit_fx("jaw_snap", bite_center, bite_center + direction * 28.0, jaw_reach * 0.64, bite_color, 0.24)
	_push_audio("chomp", run.pos, 0.92)
	var chomp_damage := _digestion_power(run) * (1.55 if has_apex(run) else 1.15)
	var swallowed_now := 0
	var candidates: Array = run.nearby(run.pos, jaw_reach, 48.0)
	for enemy in candidates:
		if float(enemy.hp) <= 0.0: continue
		var offset: Vector2 = Vector2(enemy.pos) - Vector2(run.pos)
		var dist := offset.length()
		if dist > jaw_reach + float(enemy.radius): continue
		if dist > 26.0 and offset.normalized().dot(direction) < CHOMP_COS: continue
		if not run.line_clear(run.pos, enemy.pos): continue
		if enemy.kind == "boss":
			if can_bite_boss(run, enemy):
				_bite_boss_chunk(run, enemy, direction)
				swallowed_now += 1
			else:
				run.deal(enemy, chomp_damage, "blade", true, "earth", run.pos)
			continue
		if swallowed_now < MAX_SWALLOW_PER_CHOMP and boluses.size() < MAX_BOLUSES and is_edible(run, enemy):
			_swallow_enemy(run, enemy, direction)
			swallowed_now += 1
			continue
		run.deal(enemy, chomp_damage, "blade", true, "earth", run.pos)
		enemy.cracked_until = run.elapsed + CRACKED_DURATION
		enemy.knock += direction * 110.0
		if swallowed_now < MAX_SWALLOW_PER_CHOMP and boluses.size() < MAX_BOLUSES and is_edible(run, enemy):
			_swallow_enemy(run, enemy, direction)
			swallowed_now += 1
	for i in range(run.nests.size() - 1, -1, -1):
		var nest: Dictionary = run.nests[i]
		var offset: Vector2 = Vector2(nest.pos) - Vector2(run.pos)
		var dist := offset.length()
		if dist > jaw_reach + 26.0: continue
		if dist > 26.0 and offset.normalized().dot(direction) < CHOMP_COS: continue
		if not run.line_clear(run.pos, nest.pos): continue
		if swallowed_now < MAX_SWALLOW_PER_CHOMP and boluses.size() < MAX_BOLUSES and is_nest_edible(nest):
			_swallow_nest(run, nest, direction)
			swallowed_now += 1
		else:
			run.damage_nest(nest, chomp_damage * 1.35, true)
			if swallowed_now < MAX_SWALLOW_PER_CHOMP and boluses.size() < MAX_BOLUSES and is_nest_edible(nest):
				_swallow_nest(run, nest, direction)
				swallowed_now += 1
	if swallowed_now > 0:
		run.invulnerable = maxf(run.invulnerable, 0.22)
		run.body_dodge_until = maxf(run.body_dodge_until, run.elapsed + 0.22)
	# Also snap up any fresh bug carcasses within chomp cone.
	for i in range(carcasses.size() - 1, -1, -1):
		if swallowed_now >= MAX_SWALLOW_PER_CHOMP or boluses.size() >= MAX_BOLUSES: break
		var meat: Dictionary = carcasses[i]
		var offset: Vector2 = Vector2(meat.pos) - Vector2(run.pos)
		if offset.length() > jaw_reach + 38.0: continue
		if offset.length() > 30.0 and offset.normalized().dot(direction) < 0.25: continue
		carcasses.remove_at(i)
		_ingest_bolus(run, str(meat.trait), str(meat.element), meat.color, str(meat.species), meat.pos, false)
		swallowed_now += 1

func spawn_carcass(run, enemy: Dictionary) -> void:
	if run == null or enemy.is_empty(): return
	if str(enemy.get("kind", "")) == "boss": return
	if enemy.get("swallowed", false): return
	var info := classify_enemy(enemy)
	while carcasses.size() >= MAX_CARCASSES:
		carcasses.pop_front()
	carcasses.append({
		"pos": Vector2(enemy.pos),
		"trait": info.trait,
		"element": info.element,
		"color": info.color,
		"species": info.species,
		"radius": maxf(13.0, float(enemy.get("radius", 15.0))),
		"angle": float(enemy.get("angle", 0.0)),
		"life": CARCASS_LIFE,
		"total": CARCASS_LIFE,
		"uid": int(enemy.get("uid", 0)),
	})

func _step_carcasses(run, dt: float, dash_active: bool) -> void:
	if carcasses.is_empty(): return
	var head_at: Vector2 = Vector2(run.pos)
	var can_eat: bool = boluses.size() < MAX_BOLUSES or dash_active
	var pull_r := CARCASS_DASH_PULL_RADIUS if dash_active else CARCASS_PULL_RADIUS
	var pull_speed := 760.0 if dash_active else 420.0
	for i in range(carcasses.size() - 1, -1, -1):
		var meat: Dictionary = carcasses[i]
		meat.life = float(meat.life) - dt
		if float(meat.life) <= 0.0:
			carcasses.remove_at(i)
			continue
		if not can_eat: continue
		var pos_at: Vector2 = Vector2(meat.pos)
		var dist := pos_at.distance_to(head_at)
		if dist <= pull_r and run.line_clear(head_at, pos_at):
			pos_at = pos_at.move_toward(head_at, pull_speed * dt)
			meat.pos = pos_at
			dist = pos_at.distance_to(head_at)
		if dist <= CARCASS_EAT_RADIUS:
			carcasses.remove_at(i)
			run.emit_fx("jaw_snap", pos_at, head_at, maxf(28.0, float(meat.radius) * 1.7), meat.color, 0.20)
			_ingest_bolus(run, str(meat.trait), str(meat.element), meat.color, str(meat.species), pos_at, false)
			can_eat = boluses.size() < MAX_BOLUSES or dash_active

func _swallow_enemy(run, enemy: Dictionary, direction: Vector2) -> void:
	var info := classify_enemy(enemy)
	enemy.swallowed = true
	var remaining := maxf(1.0, float(enemy.hp))
	enemy.hp = 0.0
	run.damage_done += remaining
	run.emit_fx("jaw_snap", enemy.pos, Vector2(enemy.pos) + direction * 24.0, maxf(34.0, float(enemy.radius) * 2.1), info.color, 0.26)
	_ingest_bolus(run, info.trait, info.element, info.color, info.species, enemy.pos, true)

func _swallow_nest(run, nest: Dictionary, direction: Vector2) -> void:
	var at: Vector2 = nest.pos
	run.damage_nest(nest, maxf(999.0, float(nest.hp) + 10.0), true)
	run.emit_fx("jaw_snap", at, at + direction * 24.0, 44.0, TRAITS.egg.color, 0.26)
	_ingest_bolus(run, "egg", "neutral", TRAITS.egg.color, "egg", at, true)

func _bite_boss_chunk(run, boss: Dictionary, direction: Vector2) -> void:
	boss_bite_until[int(boss.uid)] = run.elapsed + BOSS_BITE_ICD
	var chunk_damage := _digestion_power(run) * (2.6 if has_apex(run) else 2.1)
	var element: String = str(boss.get("element", "neutral"))
	run.deal(boss, chunk_damage, "blade", true, "earth", run.pos)
	var color: Color = Catalog.ELEMENT_COLORS.get(element, TRAITS.boss_chunk.color) if element != "neutral" else TRAITS.boss_chunk.color
	var bite_at: Vector2 = Vector2(run.pos).lerp(boss.pos, 0.65)
	run.emit_fx("jaw_snap", bite_at, bite_at + direction * 34.0, 62.0, color, 0.30)
	run.emit_fx("armor_change", bite_at, Vector2.ZERO, 44.0, color, 0.35)
	_ingest_bolus(run, "boss_chunk", element, color, "boss", bite_at, true)

func _ingest_bolus(run, trait_id: String, element: String, color: Color, species: String, from_at: Vector2, live_kill: bool = true) -> void:
	mouth_surge = 1.0 if live_kill else 0.82
	_bolus_serial += 1
	run.metric.swallowed = int(run.metric.get("swallowed", 0)) + 1
	var spec: Dictionary = TRAITS[trait_id]
	var salve_scale: float = 1.0 + float(run.passive_strength("salve")) * 0.10
	var heal_amount: float = (float(spec.heal) + (2.0 if live_kill else 0.0)) * salve_scale
	if heal_amount > 0.0:
		run._recover(heal_amount)
	if trait_id == "frenzy":
		frenzy_speed_until = maxf(frenzy_speed_until, run.elapsed + 1.8)
	var segs: int = _track_count(run)
	var haste_speed: float = 1.0 + float(run.passive_strength("haste")) * 0.05
	var duration: float = clampf(2.6 + float(segs) * 0.28, 3.0, 6.2) / haste_speed
	var bolus := {
		"uid": _bolus_serial,
		"trait": trait_id,
		"element": element,
		"color": color,
		"species": species,
		"progress": 0.0,
		"duration": duration,
		"last_slot": -1,
		"power": _digestion_power(run) * (1.20 if live_kill else 1.0),
	}
	if boluses.size() >= MAX_BOLUSES:
		var oldest: Dictionary = boluses.pop_front()
		_emit_tail_payload(run, oldest)
	boluses.append(bolus)
	meal_buffer.append({
		"trait": trait_id,
		"element": element,
		"color": color,
		"expires": run.elapsed + MEAL_BUFFER_TTL,
	})
	while meal_buffer.size() > MAX_MEAL_BUFFER:
		meal_buffer.pop_front()
	_push_audio("gulp", from_at, 0.85)
	_apply_slot_pulse(run, bolus, 0)
	bolus.last_slot = 0
	_evaluate_recipes(run, trait_id)

func _track_count(run) -> int:
	if run == null or run.body == null: return 1
	if run.body.character_id == "spider": return 8
	return maxi(1, run.body.segment_count())

func _step_boluses(run, dt: float) -> void:
	if boluses.is_empty(): return
	var tracks := _track_count(run)
	for i in range(boluses.size() - 1, -1, -1):
		var bolus: Dictionary = boluses[i]
		bolus.progress = float(bolus.progress) + dt / maxf(0.8, float(bolus.duration))
		var slot := clampi(floori(float(bolus.progress) * float(tracks)), 0, tracks - 1)
		if slot != int(bolus.last_slot):
			bolus.last_slot = slot
			_apply_slot_pulse(run, bolus, slot)
		if float(bolus.progress) >= 1.0:
			boluses.remove_at(i)
			_emit_tail_payload(run, bolus)

func _apply_slot_pulse(run, bolus: Dictionary, slot: int) -> void:
	if run == null or run.body == null: return
	var spec: Dictionary = TRAITS[bolus.trait]
	var targets: Array[Dictionary] = []
	if run.body.character_id == "spider":
		for idx in run.body.spider_leg_indices(slot):
			var part: Dictionary = run.body.parts[idx]
			if float(part.hp) > 0.0: targets.append(part)
	else:
		var target_seg := slot + 1
		for i in range(1, run.body.parts.size()):
			var part: Dictionary = run.body.parts[i]
			if int(part.segment) == target_seg and float(part.hp) > 0.0:
				targets.append(part)
				break
	for part in targets:
		part.digest_buff = {
			"trait": bolus.trait,
			"element": bolus.element,
			"color": bolus.color,
			"damage_mult": float(spec.damage_mult),
			"haste_mult": float(spec.haste_mult),
			"extra_volley": bolus.trait == "volley" or bolus.trait == "apex" or bolus.trait == "boss_chunk",
			"until": run.elapsed + DIGEST_BUFF_DURATION,
		}
		var repair_frac := float(spec.repair)
		if repair_frac > 0.0 and float(part.hp) < float(part.max_hp):
			var gain := minf(float(part.max_hp) - float(part.hp), float(part.max_hp) * repair_frac)
			part.hp = float(part.hp) + gain
			if gain > 0.5:
				run.emit_fx("ring", part.position, Vector2.ZERO, 24.0, Color("9de67c"), 0.25)
		var shield_dur := float(spec.shield)
		if shield_dur > 0.0:
			part.digest_shield_until = maxf(float(part.get("digest_shield_until", -INF)), run.elapsed + shield_dur)
		run.emit_fx("ring", part.position, Vector2.ZERO, 22.0, bolus.color, 0.20)

func on_part_fired(run, part: Dictionary) -> void:
	if run == null or part.is_empty(): return
	var buff: Dictionary = part.get("digest_buff", {})
	if buff.is_empty() or float(buff.get("until", -INF)) <= run.elapsed: return
	if not buff.get("extra_volley", false): return
	var origin: Vector2 = part.get("position", run.pos)
	var elem: String = str(buff.get("element", "neutral"))
	var source: String = elem if elem != "neutral" else "nest"
	var dmg := _digestion_power(run) * 0.52
	var base_dir: Vector2 = Vector2.from_angle(float(part.get("body_angle", Vector2(run.facing).angle())))
	var victim: Dictionary = run.target(origin, 540.0)
	if not victim.is_empty(): base_dir = origin.direction_to(victim.pos)
	for side in [-1, 1]:
		var dir := base_dir.rotated(float(side) * 0.24)
		run.projectile(origin, dir * 560.0, dmg, "brood", 1, 1.35, true, "thorn", 44.0, source)

func _tail_origin(run) -> Vector2:
	if run == null or run.body == null: return run.pos if run != null else Vector2.ZERO
	if run.body.character_id == "spider":
		return Vector2(run.pos) - Vector2(run.facing).normalized() * 34.0
	var count: int = run.body.segment_count()
	if count <= 0: return Vector2(run.pos) - Vector2(run.facing).normalized() * 24.0
	var pose: Dictionary = run.body.segment_pose(count)
	return Vector2(pose.point)

func _tail_direction(run) -> Vector2:
	if run == null or run.body == null: return -Vector2(run.facing).normalized()
	if run.body.character_id == "spider" or run.body.segment_count() <= 0:
		return -Vector2(run.facing).normalized()
	var pose: Dictionary = run.body.segment_pose(run.body.segment_count())
	return -Vector2(pose.direction).normalized()

func _emit_tail_payload(run, bolus: Dictionary) -> void:
	var at := _tail_origin(run)
	var back := _tail_direction(run)
	var elem: String = str(bolus.element)
	var color: Color = bolus.color
	var pwr: float = maxf(float(bolus.power), _digestion_power(run))
	match str(bolus.trait):
		"flesh":
			_spawn_tail_payload("acid_cyst", at, 54.0, pwr * 1.15, elem if elem != "neutral" else "water", color)
		"frenzy":
			frenzy_speed_until = maxf(frenzy_speed_until, run.elapsed + 1.5)
			run.emit_fx("ring", at, Vector2.ZERO, 88.0, color, 0.28)
			var src := elem if elem != "neutral" else "wind"
			for enemy in run.nearby(at, 96.0):
				if run.line_clear(at, enemy.pos):
					run.deal(enemy, pwr * 1.15, "blade", true, src, at)
					enemy.knock += at.direction_to(enemy.pos) * 165.0
		"volley":
			var src := elem if elem != "neutral" else "undead"
			for k in 6:
				var spread := (float(k) - 2.5) * 0.22
				run.projectile(at, back.rotated(spread) * 520.0, pwr * 0.62, "brood", 1, 1.55, true, "thorn", 48.0, src)
			run.emit_fx("ring", at, Vector2.ZERO, 44.0, color, 0.24)
		"chitin":
			_spawn_tail_payload("chitin_mine", at, 68.0, pwr * 1.35, elem if elem != "neutral" else "earth", color)
			_repair_lowest_organ(run, 0.14)
		"egg":
			_spawn_larvae(run, at, 2, pwr * 0.85, elem, color)
		"apex", "boss_chunk":
			_spawn_larvae(run, at, 3, pwr * 1.05, elem, color)
			if str(bolus.trait) == "boss_chunk":
				run.blast(at, 118.0, pwr * 1.65, "blade", elem if elem != "neutral" else "fire")

func _spawn_tail_payload(kind: String, at: Vector2, radius: float, damage: float, element: String, color: Color) -> void:
	while tail_payloads.size() >= MAX_TAIL_PAYLOADS:
		tail_payloads.pop_front()
	tail_payloads.append({
		"kind": kind,
		"pos": at,
		"radius": radius,
		"damage": damage,
		"element": element,
		"color": color,
		"life": 9.0,
		"total": 9.0,
		"arm": 0.25,
	})

func _spawn_larvae(run, at: Vector2, count: int, damage: float, element: String, color: Color) -> void:
	for i in count:
		while larvae.size() >= MAX_LARVAE:
			larvae.pop_front()
		var angle: float = float(i) * TAU / float(maxi(1, count)) + float(run.elapsed)
		larvae.append({
			"pos": at + Vector2.from_angle(angle) * 14.0,
			"vel": Vector2.from_angle(angle) * 260.0,
			"damage": damage,
			"element": element,
			"color": color,
			"bites": 2,
			"life": 5.5,
			"hit_cd": 0.0,
			"last_uid": -1,
		})

func _fire_regurgitate_spit(run, direction: Vector2) -> void:
	var count := boluses.size()
	if count <= 0: return
	var overstuffed := is_overstuffed()
	var apex_boost := apex_spit_charged or has_apex(run)
	apex_spit_charged = false
	var traits_present: Dictionary = {}
	var elements_present: Array[String] = []
	var avg_power := 0.0
	var tint := Color("a8ec8c")
	for bolus in boluses:
		traits_present[bolus.trait] = int(traits_present.get(bolus.trait, 0)) + 1
		var elem: String = str(bolus.element)
		if elem != "neutral" and elem not in elements_present:
			elements_present.append(elem)
		avg_power += float(bolus.power)
		tint = tint.lerp(bolus.color, 0.55)
	avg_power /= float(count)
	boluses.clear()
	run.metric.spits = int(run.metric.get("spits", 0)) + 1
	mouth_surge = 1.0
	if overstuffed:
		lightened_until = maxf(lightened_until, run.elapsed + 2.0)
	var scale := (1.0 + 0.55 * float(count - 1)) * (1.45 if overstuffed else 1.0) * (1.60 if apex_boost else 1.0)
	var radius := (74.0 + float(count) * 18.0) * (1.35 if overstuffed else 1.0)
	spit_orbs.append({
		"pos": Vector2(run.pos) + direction * 26.0,
		"vel": direction * (SPIT_SPEED * (1.15 if overstuffed else 1.0)),
		"radius": radius,
		"orb_radius": 14.0 + float(count) * 3.5,
		"damage": avg_power * 1.45 * scale,
		"count": count,
		"overstuffed": overstuffed,
		"traits": traits_present,
		"elements": elements_present,
		"color": Color("ff9e52") if overstuffed else tint,
		"life": SPIT_MAX_LIFE,
		"total": SPIT_MAX_LIFE,
	})
	run.emit_fx("jaw_open", Vector2(run.pos) + direction * 22.0, Vector2(run.pos) + direction * 48.0, 46.0, tint, 0.16)
	_push_audio("spit", run.pos, 1.0 if overstuffed else 0.82)

func _step_spit_orbs(run, dt: float) -> void:
	for i in range(spit_orbs.size() - 1, -1, -1):
		var orb: Dictionary = spit_orbs[i]
		orb.life = float(orb.life) - dt
		var prev: Vector2 = orb.pos
		var next: Vector2 = prev + Vector2(orb.vel) * dt
		var wall_hit: bool = not bool(run.line_clear(prev, next))
		if wall_hit:
			next = run.clip_to_cave(prev, next, 8.0)
		orb.pos = next
		var hit_enemy := false
		for enemy in run.nearby(next, float(orb.orb_radius) + 12.0):
			if run.line_clear(prev, enemy.pos):
				hit_enemy = true
				break
		if wall_hit or hit_enemy or float(orb.life) <= 0.0:
			_detonate_spit(run, orb)
			spit_orbs.remove_at(i)

func _detonate_spit(run, orb: Dictionary) -> void:
	var at: Vector2 = orb.pos
	var radius: float = float(orb.radius)
	var damage: float = float(orb.damage)
	var traits_map: Dictionary = orb.traits
	var elements: Array = orb.elements
	var primary_elem: String = str(elements[0]) if not elements.is_empty() else "water"
	run.blast(at, radius, damage, "plague", primary_elem)
	run.emit_fx("ring", at, Vector2.ZERO, radius * 1.08, orb.color, 0.36)
	if elements.size() > 1:
		for k in range(1, elements.size()):
			run.blast(at, radius * 0.85, damage * 0.42, "storm", str(elements[k]))
	if traits_map.has("flesh") or orb.overstuffed or run.lv("infection") > 0:
		run.add_pool(at, clampi(int(orb.count), 1, 4), 4.2)
	if traits_map.has("volley") or traits_map.has("frenzy"):
		var spines := 4 + int(orb.count) * 2
		for n in spines:
			var angle: float = float(n) * TAU / float(spines) + float(run.elapsed)
			run.projectile(at, Vector2.from_angle(angle) * 540.0, damage * 0.24, "brood", 1, 1.35, true, "thorn", 44.0, primary_elem)
	if traits_map.has("chitin"):
		for enemy in run.nearby(at, radius * 1.1):
			enemy.knock += at.direction_to(enemy.pos) * 260.0
			enemy.cracked_until = maxf(float(enemy.get("cracked_until", -INF)), run.elapsed + CRACKED_DURATION)
		_repair_lowest_organ(run, 0.20)
	if traits_map.has("egg") or traits_map.has("apex") or traits_map.has("boss_chunk"):
		_spawn_larvae(run, at, mini(4, 1 + int(orb.count)), damage * 0.28, primary_elem, orb.color)
	_push_audio("chomp", at, 1.0 if orb.overstuffed else 0.78)

func _step_tail_payloads(run, dt: float) -> void:
	for i in range(tail_payloads.size() - 1, -1, -1):
		var item: Dictionary = tail_payloads[i]
		item.life = float(item.life) - dt
		item.arm = maxf(0.0, float(item.arm) - dt)
		var triggered := float(item.life) <= 0.0
		if not triggered and float(item.arm) <= 0.0:
			if not run.nearby(item.pos, float(item.radius) * 0.85).is_empty():
				triggered = true
		if triggered:
			var at: Vector2 = item.pos
			var radius: float = float(item.radius) * 1.45
			if str(item.kind) == "acid_cyst":
				run.blast(at, radius, float(item.damage), "plague", str(item.element))
				run.add_pool(at, 1, 3.0)
			else:
				run.blast(at, radius, float(item.damage), "blade", str(item.element))
				for enemy in run.nearby(at, radius):
					enemy.knock += at.direction_to(enemy.pos) * 230.0
			tail_payloads.remove_at(i)

func _step_larvae(run, dt: float) -> void:
	for i in range(larvae.size() - 1, -1, -1):
		var bug: Dictionary = larvae[i]
		bug.life = float(bug.life) - dt
		bug.hit_cd = maxf(0.0, float(bug.hit_cd) - dt)
		if float(bug.life) <= 0.0 or int(bug.bites) <= 0:
			larvae.remove_at(i)
			continue
		var exclude := {int(bug.last_uid): true} if float(bug.hit_cd) > 0.0 else {}
		var target_enemy: Dictionary = run.target(bug.pos, 520.0, exclude, true)
		var desired: Vector2 = Vector2(bug.vel).normalized()
		if not target_enemy.is_empty():
			desired = Vector2(bug.pos).direction_to(target_enemy.pos)
		var vel: Vector2 = Vector2(bug.vel).lerp(desired * 480.0, clampf(dt * 9.0, 0.0, 1.0))
		bug.vel = vel
		var next: Vector2 = Vector2(bug.pos) + vel * dt
		if not run.line_clear(bug.pos, next):
			bug.vel = -vel * 0.7
			next = run.clip_to_cave(bug.pos, next, 6.0)
		bug.pos = next
		if float(bug.hit_cd) <= 0.0:
			for enemy in run.nearby(bug.pos, 26.0):
				var src: String = str(bug.element) if str(bug.element) != "neutral" else "undead"
				run.deal(enemy, float(bug.damage), "brood", true, src, bug.pos)
				enemy.bleed = maxf(float(enemy.bleed), 2.5)
				enemy.mark = maxf(float(enemy.mark), 2.5)
				run.emit_fx("impact", enemy.pos, Vector2.ZERO, 22.0, bug.color, 0.18)
				bug.bites = int(bug.bites) - 1
				bug.hit_cd = 0.22
				bug.last_uid = int(enemy.uid)
				bug.vel = -Vector2(bug.vel).normalized() * 320.0
				break

func _expire_meal_buffer(run) -> void:
	for i in range(meal_buffer.size() - 1, -1, -1):
		if float(meal_buffer[i].expires) <= run.elapsed:
			meal_buffer.remove_at(i)

func _evaluate_recipes(run, latest_trait: String) -> void:
	# 1. Apex Devourer: eating apex or boss_chunk with >= 3 boluses in stomach.
	if latest_trait in ["apex", "boss_chunk"] and boluses.size() >= 3:
		_trigger_recipe(run, "apex_devourer")
		return
	# 2. Elemental Digestion Reactions (checked across active boluses + recent buffer).
	var elements: Dictionary = {}
	var traits_active: Dictionary = {}
	for b in boluses:
		if str(b.element) != "neutral": elements[b.element] = true
		traits_active[b.trait] = int(traits_active.get(b.trait, 0)) + 1
	for m in meal_buffer:
		if str(m.element) != "neutral": elements[m.element] = true
		traits_active[m.trait] = int(traits_active.get(m.trait, 0)) + 1
	if elements.has("fire") and (elements.has("water") or traits_active.has("flesh")) and _elem_recipe_ready(run, "thermal_boil"):
		element_recipe_cd["thermal_boil"] = run.elapsed + 2.5
		_trigger_recipe(run, "thermal_boil")
		return
	if elements.has("wind") and (elements.has("earth") or traits_active.has("frenzy")) and _elem_recipe_ready(run, "tempest_surge"):
		element_recipe_cd["tempest_surge"] = run.elapsed + 2.5
		_trigger_recipe(run, "tempest_surge")
		return
	if elements.has("holy") and (elements.has("undead") or traits_active.has("apex") or traits_active.has("boss_chunk")) and _elem_recipe_ready(run, "soul_collapse"):
		element_recipe_cd["soul_collapse"] = run.elapsed + 2.5
		_trigger_recipe(run, "soul_collapse")
		return
	# 3. Species Recipes from the 3-meal buffer (apex/boss_chunk act as wildcards).
	var counts: Dictionary = {}
	var wildcards := 0
	for m in meal_buffer:
		var t: String = str(m.trait)
		if t in ["apex", "boss_chunk"]:
			wildcards += 1
		else:
			counts[t] = int(counts.get(t, 0)) + 1
	if int(counts.get("flesh", 0)) + wildcards >= 3 and int(counts.get("flesh", 0)) >= 2:
		meal_buffer.clear()
		_trigger_recipe(run, "blood_feast")
		return
	if int(counts.get("frenzy", 0)) + wildcards >= 2 and int(counts.get("frenzy", 0)) >= 1 and meal_buffer.size() >= 2:
		meal_buffer.clear()
		_trigger_recipe(run, "mantis_overdrive")
		return
	if int(counts.get("chitin", 0)) + wildcards >= 2 and int(counts.get("chitin", 0)) >= 1 and meal_buffer.size() >= 2:
		meal_buffer.clear()
		_trigger_recipe(run, "chitin_bastion")
		return
	if meal_buffer.size() >= 3 and counts.size() + wildcards >= 3:
		meal_buffer.clear()
		_trigger_recipe(run, "omnivore_medley")

func _elem_recipe_ready(run, recipe_id: String) -> bool:
	return run.elapsed >= float(element_recipe_cd.get(recipe_id, -INF))

func _trigger_recipe(run, recipe_id: String) -> void:
	var spec: Dictionary = RECIPES[recipe_id]
	last_recipe_id = recipe_id
	last_recipe_until = run.elapsed + 4.0
	run.metric.recipes = int(run.metric.get("recipes", 0)) + 1
	_push_audio("recipe", run.pos, 0.95)
	run.announce("食谱触发 · %s", 2.6, [spec.title])
	var pwr := _digestion_power(run)
	match recipe_id:
		"blood_feast":
			var salve_scale: float = 1.0 + float(run.passive_strength("salve")) * 0.10
			run._recover(run.max_hp * 0.14 * salve_scale)
			run._repair_organs(14.0 * salve_scale, true)
			run.blast(run.pos, 155.0, pwr * 1.4, "blade", "fire")
			for enemy in run.nearby(run.pos, 165.0):
				enemy.knock += Vector2(run.pos).direction_to(enemy.pos) * 280.0
		"mantis_overdrive":
			overdrive_until = maxf(overdrive_until, run.elapsed + 6.0)
			frenzy_speed_until = maxf(frenzy_speed_until, run.elapsed + 3.0)
			run.emit_fx("ring", run.pos, Vector2.ZERO, 130.0, spec.color, 0.42)
		"chitin_bastion":
			bastion_until = maxf(bastion_until, run.elapsed + 8.0)
			var shield_gain: float = 25.0 * (1.0 + float(run.passive_strength("carapace")) * 0.25)
			temp_shield = minf(run.max_hp * 0.65, temp_shield + shield_gain)
			temp_shield_max = maxf(temp_shield_max, temp_shield)
			run._repair_organs(10.0, true)
			run.emit_fx("armor_change", run.pos, Vector2.ZERO, 68.0, spec.color, 0.45)
		"omnivore_medley":
			omnivore_until = maxf(omnivore_until, run.elapsed + 8.0)
			for b in boluses:
				b.duration = float(b.duration) + 1.2
			_spawn_larvae(run, run.pos, 4, pwr * 0.95, "neutral", spec.color)
			run.emit_fx("ring", run.pos, Vector2.ZERO, 120.0, spec.color, 0.40)
		"thermal_boil":
			var points: Array[Vector2] = [Vector2(run.pos)]
			if run.body != null and run.body.character_id == "centipede":
				for s in range(1, mini(run.body.segment_count(), 12) + 1, 2):
					points.append(Vector2(run.body.segment_pose(s).point))
			for pt in points:
				run.blast(pt, 108.0, pwr * 1.25, "plague", "fire")
				run.blast(pt, 96.0, pwr * 0.75, "plague", "water")
		"tempest_surge":
			var tail_at := _tail_origin(run)
			run._cast_chain(3, 5, pwr * 1.1, run.pos, "wind")
			run._cast_chain(3, 5, pwr * 1.1, tail_at, "earth")
			run.emit_fx("ring", run.pos, Vector2.ZERO, 115.0, spec.color, 0.36)
		"soul_collapse":
			var center: Vector2 = Vector2(run.pos) + Vector2(run.facing).normalized() * 145.0
			center = run.clip_to_cave(run.pos, center, 18.0)
			for enemy in run.nearby(center, 220.0):
				if enemy.kind != "boss":
					enemy.knock += Vector2(enemy.pos).direction_to(center) * 260.0
				if float(enemy.get("ward", 0.0)) > 0.0:
					enemy.ward = maxf(0.0, float(enemy.ward) * 0.35)
			run.blast(center, 150.0, pwr * 1.65, "storm", "holy")
			run.blast(center, 130.0, pwr * 1.15, "brood", "undead")
		"apex_devourer":
			apex_until = maxf(apex_until, run.elapsed + 10.0)
			apex_spit_charged = true
			run.emit_fx("ring", run.pos, Vector2.ZERO, 155.0, spec.color, 0.48)
			run.emit_fx("armor_change", run.pos, Vector2.ZERO, 82.0, spec.color, 0.45)

func _emit_overdrive_dash_slice(run) -> void:
	var axis: Vector2 = Vector2(run.dash_axis).normalized()
	if axis.is_zero_approx(): axis = Vector2(run.facing).normalized()
	var at: Vector2 = Vector2(run.pos) + axis * 56.0
	var pwr := _digestion_power(run) * 0.95
	run.emit_fx("ring", at, Vector2.ZERO, 76.0, RECIPES.mantis_overdrive.color, 0.24)
	for enemy in run.nearby(at, 88.0):
		if run.line_clear(run.pos, enemy.pos):
			run.deal(enemy, pwr, "blade", true, "wind", run.pos)

func _repair_lowest_organ(run, fraction: float) -> void:
	if run == null or run.body == null or not run.body_takes_damage(): return
	var best: Dictionary = {}
	var lowest := 1.0
	for i in range(1, run.body.parts.size()):
		var part: Dictionary = run.body.parts[i]
		if float(part.hp) <= 0.0 or float(part.max_hp) <= 0.0: continue
		var ratio := float(part.hp) / float(part.max_hp)
		if ratio < lowest:
			lowest = ratio
			best = part
	if not best.is_empty():
		best.hp = minf(float(best.max_hp), float(best.hp) + float(best.max_hp) * fraction)

func _digestion_power(run) -> float:
	if run == null: return 24.0
	var chapter_scale := 1.0 + float(run.stage) * 0.55
	var avg_rank := 1.0
	if run.body != null and run.body.parts.size() > 1:
		var total := 0.0
		for i in range(1, run.body.parts.size()):
			total += float(run.body.parts[i].get("fusion_level", 1))
		avg_rank = total / float(run.body.parts.size() - 1)
	var rank_scale := 1.0 + (avg_rank - 1.0) * 0.24
	var health_scale: float = run.campaign_health_scale() if run.uses_gold() else 1.0
	var intensity_scale: float = sqrt(float(run.intensity_rules().health)) if run.campaign_armory else 1.0
	return 24.0 * chapter_scale * rank_scale * health_scale * intensity_scale

func _push_audio(family: String, at: Vector2, strength: float) -> void:
	if audio_events.size() >= 8: audio_events.pop_front()
	audio_events.append({"family": family, "pos": at, "strength": strength})

func consume_audio_events() -> Array[Dictionary]:
	if audio_events.is_empty(): return []
	var copy := audio_events.duplicate()
	audio_events.clear()
	return copy

func hud_state(run) -> Dictionary:
	var active_recipe := ""
	var active_recipe_color := Color("ffd86b")
	var active_recipe_left := 0.0
	if run != null:
		if has_apex(run):
			active_recipe = "apex_devourer"
			active_recipe_left = apex_until - run.elapsed
		elif has_overdrive(run):
			active_recipe = "mantis_overdrive"
			active_recipe_left = overdrive_until - run.elapsed
		elif has_bastion(run):
			active_recipe = "chitin_bastion"
			active_recipe_left = bastion_until - run.elapsed
		elif has_omnivore(run):
			active_recipe = "omnivore_medley"
			active_recipe_left = omnivore_until - run.elapsed
		elif run.elapsed < last_recipe_until and RECIPES.has(last_recipe_id):
			active_recipe = last_recipe_id
			active_recipe_left = last_recipe_until - run.elapsed
		if RECIPES.has(active_recipe):
			active_recipe_color = RECIPES[active_recipe].color
	return {
		"boluses": boluses,
		"capacity": MAX_BOLUSES,
		"overstuffed": is_overstuffed(),
		"meal_buffer": meal_buffer,
		"chomp_cooldown": chomp_cooldown,
		"chomp_max": CHOMP_COOLDOWN,
		"temp_shield": temp_shield,
		"recipe_id": active_recipe,
		"recipe_title": ExpeditionText.text(RECIPES[active_recipe].title) if RECIPES.has(active_recipe) else "",
		"recipe_color": active_recipe_color,
		"recipe_left": maxf(0.0, active_recipe_left),
		"apex_spit": apex_spit_charged or has_apex(run),
	}
