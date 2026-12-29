extends RefCounted
## 元素印记附在命中的目标上，按战斗时钟过期。反应伤害不会再次留下印记。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const SOURCES := {
	"arc":"arc", "fire":"fire", "water":"water",
	"venom":"venom", "needle":"venom", "spore":"venom",
	"lance":"bone", "blood_corridor":"bone", "cleave":"bone", "saw":"bone", "shard":"bone", "bone":"bone",
	"swarm":"swarm", "wasp":"swarm", "pin":"swarm",
}
const BURST_ART := {
	"fungus": "combust",
	"parasite": "bloom",
	"conductive_net": "shock",
	"pin_storm": "crown",
}
const WINDOW := 1.8
const LOCK := 0.82
const MAX_LARVAE := 16
var larvae: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var counts := {}
var counters := 0
var next_label := 0.0

func clear():
	larvae.clear()
	pending.clear()
	counts.clear()
	counters = 0
	next_label = 0.0

static func active(e: Dictionary, family: String, now: float) -> bool:
	return (family == "water" and e.kind == "dew_slime") or (family == "venom" and e.poison_timer > 0.0) or float(e.get("marks", {}).get(family, -1.0)) > now

static func ignite(e: Dictionary, damage: float, duration: float):
	e.burn_s = maxf(float(e.get("burn_s", 0.0)), duration)
	e.burn_dps = maxf(float(e.get("burn_dps", 0.0)), damage)

# 先记印记，直接攻击全部结算完再统一引爆，不在死亡回调里递归扩散。
func mark(e: Dictionary, source: String, damage: float, run) -> float:
	var family: String = SOURCES.get(source, "")
	if family.is_empty():
		return damage
	var now: float = run.elapsed
	if not e.has("marks"):
		e.marks = {}
		e.locks = {}
	e.marks[family] = now + WINDOW
	if family == "fire":
		ignite(e, 3.0 + damage * 0.16, 1.8)
	var counter: Dictionary = Catalog.COUNTERS.get(e.kind, {})
	if counter.get("family") == family:
		damage *= 1.35
		if float(e.locks.get("counter", -1.0)) <= now:
			e.locks.counter = now + 1.0
			counters += 1
			match family:
				"water":
					e.quenched = true
					e.front_armor = 0.0
					run.weapons._burst("steam", e.pos, 47.0, 0.40)
				"bone": e.armor_shred = maxf(e.armor_shred, 2.25)
				"swarm":
					e.pinned_timer = maxf(float(e.get("pinned_timer", 0.0)), 1.35)
					e.armor_shred = maxf(float(e.get("armor_shred", 0.0)), 2.5)
					run.weapons._burst("crown", e.pos, 46.0, 0.34)
				"fire":
					pending.append({"key":"fungus", "pos":e.pos, "power":damage * 0.72, "victim":e})
			if now >= next_label and "ink" not in run:
				run.add_floater(e.pos + Vector2(0, -34), counter.text, Catalog.family_color(family), true)
				next_label = now + 0.30
	var all_rx := Catalog.all_reactions()
	var lv_num := maxi(1, int(run.get("level")) if "level" in run else 1)
	var dmg_mult := float(run.centipede.stats.get("damage", 1.0)) if run.centipede != null else 1.0
	var max_cap := (85.0 + float(lv_num - 1) * 28.0) * dmg_mult
	var base_bonus := 8.0 + float(lv_num - 1) * 3.5
	for key in all_rx:
		var pair: Array = all_rx[key].pair
		if family not in pair or float(e.locks.get(key, -1.0)) > now:
			continue
		var other: String = pair[1] if family == pair[0] else pair[0]
		if not active(e, other, now):
			continue
		e.locks[key] = now + LOCK
		var rx_power := clampf(damage * 0.58 + base_bonus, 12.0, maxf(75.0, max_cap))
		pending.append({"key":key, "pos":e.pos, "victim":e, "power":rx_power})
	return damage

func resolve(run):
	if pending.is_empty():
		return
	var all_rx := Catalog.all_reactions()
	var occupied := {}
	for event in pending:
		var key: String = event.key
		var p: Vector2 = event.pos
		var target: Dictionary = event.victim
		var power: float = event.power
		var cell := Vector3i(floori(p.x / 86.0), floori(p.y / 86.0), key.hash())
		# 同一小片内重合的爆破合并，单体熔刃仍逐一结算。
		if key in ["steam","combust","diffuse","fungus","parasite","pin_storm"] and occupied.has(cell):
			continue
		if key != "fungus":
			counts[key] = int(counts.get(key, 0)) + 1
			var info: Dictionary = all_rx[key]
			if run.elapsed >= next_label and "ink" not in run:
				run.add_floater(p + Vector2(0, -39), info.name, info.color, true)
				next_label = run.elapsed + 0.28
		if not occupied.has(cell) and occupied.size() < 22:
			var size := 54.0 if key in ["molten","conduct","magnetic","conductive_net"] else 102.0
			run.weapons._burst(BURST_ART.get(key, key), p, size, 0.42)
		occupied[cell] = true
		if "last_attack_origin" in run:
			run.last_attack_origin = p
		match key:
			"steam":
				for enemy in run.enemies_in_radius(p, 95.0):
					enemy.armor_shred = maxf(enemy.armor_shred, 2.4)
					run.damage_enemy(enemy, power, "reaction", 60.0)
			"diffuse":
				for enemy in run.enemies_in_radius(p, 132.0):
					run.enemy_mgr.apply_poison(enemy, 3.0, maxf(power * 0.42, target.poison_dps * 0.72))
			"molten":
				ignite(target, power * 0.72, 3.0)
				run.damage_enemy(target, power, "reaction")
			"conduct":
				var pts: Array[Vector2] = [p]
				run.damage_enemy(target, power, "reaction")
				for enemy in run.enemies_in_radius(p, 195.0):
					if enemy.uid == target.uid or not active(enemy, "water", run.elapsed):
						continue
					pts.append(enemy.pos)
					run.damage_enemy(enemy, power * 0.8, "reaction")
					if pts.size() == 4:
						break
				_link(pts, run)
			"magnetic":
				var axis := Vector2(run.centipede.head).direction_to(p)
				if axis.is_zero_approx():
					axis = Vector2.RIGHT
				var pts: Array[Vector2] = [p - axis * 50, p + axis * 135]
				_link(pts, run)
				for enemy in run.enemies_along_segment(pts[0], pts[1], 13.0):
					run.damage_enemy(enemy, power, "reaction", 0.0, 1.5)
			"parasite":
				for enemy in run.enemies_in_radius(p, 114.0):
					run.enemy_mgr.apply_poison(enemy, 3.6, maxf(power * 0.48, float(target.get("poison_dps", 0.0)) * 0.80))
					run.damage_enemy(enemy, power * 1.12, "reaction", 52.0)
				_spawn_larvae(run, p, 2, power * 0.65, "venom", all_rx[key].color)
			"conductive_net":
				var net_pts: Array[Vector2] = [p]
				run.damage_enemy(target, power, "reaction")
				if str(target.get("tier", "")) != "boss":
					target.pinned_timer = maxf(float(target.get("pinned_timer", 0.0)), 0.90)
				for enemy in run.enemies_in_radius(p, 185.0):
					if enemy.uid == target.uid:
						continue
					net_pts.append(enemy.pos)
					if str(enemy.get("tier", "")) != "boss":
						enemy.pinned_timer = maxf(float(enemy.get("pinned_timer", 0.0)), 0.85)
					run.damage_enemy(enemy, power * 0.88, "reaction", 30.0)
					if net_pts.size() == 5:
						break
				_link(net_pts, run)
			"pin_storm":
				for enemy in run.enemies_in_radius(p, 108.0):
					enemy.armor_shred = maxf(float(enemy.get("armor_shred", 0.0)), 3.2)
					run.damage_enemy(enemy, power * 1.08, "reaction", 70.0, 1.5)
				run.weapons._spawn_bone_shatter(p, power * 0.55, all_rx[key].color)
			"fungus", "combust":
				var spots: Array[Vector2] = [p]
				for enemy in run.enemies_in_radius(p, 136.0):
					if key == "fungus":
						ignite(enemy, power * 0.5, 1.8)
					elif enemy.uid != target.uid and active(enemy, "venom", run.elapsed) and spots.size() < 3:
						spots.append(enemy.pos)
						run.weapons._burst("combust", enemy.pos, 65.0, 0.34)
				for i in spots.size():
					run.damage_enemies_in_radius(spots[i], 94.0 if i == 0 else 64.0, power * (1.18 if i == 0 else 0.62), "reaction", 46.0)
	pending.clear()

func _link(pts: Array[Vector2], run):
	if pts.size() > 1 and run.weapons.beams.size() < 80:
		run.weapons.beams.append({"pts":pts, "art":"bolt", "life":0.22, "max_life":0.22})

func _spawn_larvae(run, at: Vector2, count: int, damage: float, family: String, color: Color) -> void:
	for i in count:
		while larvae.size() >= MAX_LARVAE:
			larvae.pop_front()
		var angle := float(i) * TAU / float(maxi(1, count)) + float(run.elapsed)
		larvae.append({
			"pos": at + Vector2.from_angle(angle) * 16.0,
			"vel": Vector2.from_angle(angle) * 280.0,
			"damage": damage,
			"family": family,
			"color": color,
			"bites": 2,
			"life": 5.5,
			"hit_cd": 0.0,
			"last_uid": -1,
		})

func step_larvae(run, dt: float) -> void:
	for i in range(larvae.size() - 1, -1, -1):
		var bug: Dictionary = larvae[i]
		bug.life = float(bug.life) - dt
		bug.hit_cd = maxf(0.0, float(bug.hit_cd) - dt)
		if float(bug.life) <= 0.0 or int(bug.bites) <= 0:
			larvae.remove_at(i)
			continue
		var exclude := {int(bug.last_uid): true} if float(bug.hit_cd) > 0.0 else {}
		var target: Dictionary = run.find_target_excluding(bug.pos, 540.0, exclude, true)
		var desired: Vector2 = Vector2(bug.vel).normalized()
		if not target.is_empty():
			desired = Vector2(bug.pos).direction_to(Vector2(target.pos))
		var vel: Vector2 = Vector2(bug.vel).lerp(desired * 500.0, clampf(dt * 9.0, 0.0, 1.0))
		bug.vel = vel
		var next: Vector2 = Vector2(bug.pos) + vel * dt
		if run.cave != null and run.cave.wall_blocked(next, 6.0):
			bug.vel = -vel * 0.7
			next = Vector2(bug.pos)
		bug.pos = next
		if float(bug.hit_cd) <= 0.0:
			for e in run.enemies_in_radius(bug.pos, 26.0):
				var src: String = str(bug.family) if not str(bug.family).is_empty() else "bone"
				run.damage_enemy(e, float(bug.damage), src, 70.0)
				run.weapons.bursts.append({"pos": e.pos, "radius": 26.0, "life": 0.16, "max_life": 0.16, "color": bug.color})
				bug.bites = int(bug.bites) - 1
				bug.hit_cd = 0.22
				bug.last_uid = int(e.uid)
				bug.vel = -Vector2(bug.vel).normalized() * 340.0
				break
