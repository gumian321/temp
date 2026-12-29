extends "res://scripts/open_mine/mine_p1_weapons.gd"

const P1Chapter = preload("res://scripts/open_mine/mine_p1_chapter.gd")
const StageData = preload("res://scripts/open_mine/mine_stages.gd")
const Work = preload("res://scripts/open_mine/mine_p1_work.gd")
const ROCK_STAMINA := [1.0,1.8,2.4,3.0]
const SUPPLY_CACHE := Vector2(2176, -664)
const COPPER_PICKUP_TIME := 1.6
const STAMINA_RECOVERY_DELAY := .75
const STAMINA_RECOVERY_RATE := 12.0
const DRILL_RESTART_STAMINA := 20.0

var stamina := 100.0
var stamina_recovery_at := 0.0
var drill_exhausted := false
var copper_pickup_at := -INF
var copper_pickup_amount := 0
var dash_deadline := 0.0
var last_dash_cooldown := .65
var molt_revive_used := false
var death_serial := 0
var last_settled_death := 0
var supplying := false
var reservations := {}
var receipts := {}
var stone_feast := {"cells":0, "paid":0.0}
var shrapnel_cells := 0
var breach_until := -INF
var sever_until := -INF
var sliding := 0.0
var volt_returned := false
var sound_events: Array[Dictionary] = []
var checkpoint_due := false
var committing_site := {}
var work: Work
var _impact_sources := {}
var _impact_clock := -INF
var _impact_group: Variant

func open_mine(source, saved: Dictionary = {}, _v5_m1 := false, _v5_m2 := false, _v5_m3 := false):
	var profile: Dictionary = saved.get("p1", {})
	talents = Talents.new(profile)
	next_item_uid = profile.get("next_item_uid", 1)
	pair_preferences = profile.get("link_preferences", []).duplicate(true)
	active_edges = profile.get("active_links", []).duplicate(true)
	receipts = profile.get("receipts", {}).duplicate()
	reservations = profile.get("reservations", {}).duplicate()
	stone_feast = profile.get("stone_feast", stone_feast).duplicate()
	shrapnel_cells = profile.get("shrapnel_cells", 0)
	sockets = profile.get("sockets", {}).duplicate()
	rune_inventory = profile.get("rune_inventory", {}).duplicate()
	var local: Dictionary = saved.get("districts", {}).get(saved.get("district", 0), {})
	var state_data: Dictionary = local.get("player_state", {})
	var clock: float = saved.get("elapsed", 0.0)
	stamina = clampf(state_data.get("stamina", max_stamina()), 0.0, max_stamina())
	molt_revive_used = state_data.get("molt_revive_used", false)
	death_serial = state_data.get("death_serial", 0)
	last_settled_death = state_data.get("last_settled_death", 0)
	dash_deadline = clock + state_data.get("cooldowns", {}).get("dash", 0.0)
	var status: Dictionary = state_data.get("combat_status", {})
	if combat_overhaul:
		stamina_recovery_at = clock + clampf(status.get("stamina_recovery", 0.0), 0.0, STAMINA_RECOVERY_DELAY)
		drill_exhausted = stamina <= 0.0 or (stamina < DRILL_RESTART_STAMINA and status.get("drill_exhausted", false))
	breach_until = clock + status.get("breach", 0.0)
	sever_until = clock + status.get("sever", 0.0)
	last_damage_at = clock - status.get("since_attack", 4.0)
	invulnerable = status.get("invulnerable", 0.0)
	body_dodge_until = clock + status.get("body_dodge", 0.0)
	work = _make_work()
	super.open_mine(source, saved, true, true, true)
	next_xp = xp_to_next(level)
	for item in reserve: ensure_item(item)
	_register_finds()
	for group in body.detached_fragments:
		for part in group.parts: part.max_hp = Body.organ_max_health(part.fusion_level) * body.organ_health_scale
	cave.excavation_listener = _on_excavation
	cave.ore_yield_modifier = _double_yield
	_after_mine_loaded()
	_update_local_state(false)

func _make_work() -> Work:
	return Work.new(self)

func _after_mine_loaded():
	if district == 1:
		cave.sites.append({"id":"rift_supply", "kind":"supply", "title":"轨旁补给箱", "pos":SUPPLY_CACHE})

func _make_chapter(local: Dictionary, profile: Dictionary) -> Chapter:
	cave.p1_rules = true
	return P1Chapter.new(self, local, profile)

func snapshot() -> Dictionary:
	_register_finds()
	var saved := super.snapshot()
	saved.version = 3
	saved.erase("link_preferences")
	saved.erase("active_links")
	saved.districts[district].player_state = _player_state()
	saved.p1 = {
		"talents":talents.ranks.duplicate(), "talent_points":talents.points, "next_item_uid":next_item_uid,
		"link_preferences":pair_preferences.duplicate(true), "active_links":active_edges.duplicate(true),
		"stone_feast":stone_feast.duplicate(), "shrapnel_cells":shrapnel_cells, "receipts":receipts.duplicate(),
		"reservations":reservations.duplicate(), "sockets":sockets.duplicate(), "rune_inventory":rune_inventory.duplicate(),
	}
	return saved

func _player_state() -> Dictionary:
	var data := {
		"stamina":stamina, "elapsed":elapsed,"position":pos, "facing":facing, "body_history":PackedVector2Array(body.history),
		"hp":hp, "cooldowns":{"dash":maxf(0.0,dash_deadline-elapsed), "sonar":maxf(0.0,chapter.sonar_ready-elapsed)},
		"molt_revive_used":molt_revive_used, "death_serial":death_serial, "last_settled_death":last_settled_death,
		"combat_status":{"breach":maxf(0.0, breach_until - elapsed), "sever":maxf(0.0, sever_until - elapsed),
			"invulnerable":invulnerable, "body_dodge":maxf(0.0,body_dodge_until-elapsed),
			"since_attack":maxf(0.0, elapsed - last_damage_at)},
	}
	if combat_overhaul:
		data.combat_status.stamina_recovery = maxf(0.0, stamina_recovery_at - elapsed)
		data.combat_status.drill_exhausted = drill_exhausted
	return data

func travel() -> Dictionary:
	if district == 0 and chapter.shaft_site().is_empty(): return {}
	if district == 1:
		if not at_camp(): return {}
		if chapter.encounters.cargo_carried(): chapter.encounters.on_departure()
	else:
		complete_objective("shaft", "深入白晶裂谷", "井道贯通", 40, 1)
		chapter.milestones.shaft = true
	return _travel_to(1 - district, Land.CAMP if district == 0 else CompactLand.DEEP_SHAFT)

func _travel_to(next: int, entry: Vector2) -> Dictionary:
	var saved := snapshot().duplicate(true)
	var origin: Dictionary = saved.districts[district]
	var destination: Dictionary = saved.districts.get(next, {"exploration":{}})
	var from_state: Dictionary = origin.player_state
	var to_state: Dictionary = destination.get("player_state", {})
	var travel_state := from_state.duplicate(true)
	travel_state.elapsed = to_state.get("elapsed", 0.0)
	travel_state.cooldowns.sonar = to_state.get("cooldowns", {}).get("sonar", 0.0)
	travel_state.position = entry
	travel_state.body_history = PackedVector2Array()
	destination.player_state = travel_state
	destination.exploration.carried = int(origin.exploration.carried)
	destination.exploration.sonar_ready = travel_state.elapsed + travel_state.cooldowns.sonar
	origin.exploration.carried = 0
	saved.districts[next] = destination
	saved.district = next
	saved.elapsed = travel_state.elapsed
	saved.pos = travel_state.position
	saved.erase("history")
	return saved

func stage_id() -> String:
	return StageData.P1_IDS[district]

func rescue() -> Dictionary:
	chapter.settle_death()
	var saved := snapshot()
	var player: Dictionary = saved.districts[district].player_state
	saved.erase("history")
	saved.pos = cave.site_by_id(last_dock).get("pos", Land.CAMP)
	saved.hp = max_hp
	player.stamina = max_stamina()
	player.molt_revive_used = false
	player.combat_status = {}
	player.cooldowns.dash = 0.0
	if saved.organs.is_empty() and reserve.is_empty():
		saved.organs = [{"id":"nest", "weapon_id":"nest", "rank":1, "item_uid":next_item_uid}]
		saved.p1.next_item_uid = next_item_uid + 1
	return saved

func _register_finds():
	for item: Dictionary in finds:
		if item.kind == "rune": continue
		if item.kind in ["acid","crystal","pod"]:
			if not item.has("work_id"): item.work_id = "find_%d" % mint_item()
		else: ensure_item(item)

func max_stamina() -> float:
	return 100.0 + 20.0 * talents.rank("jaw_stamina")

func stamina_ratio() -> float:
	return clampf(stamina / max_stamina(), 0.0, 1.0)

func stamina_dig_mult() -> float:
	var ratio := stamina_ratio()
	if ratio >= .50: return 1.0
	if ratio >= .20: return lerpf(.65, 1.0, (ratio - .20) / .30)
	return lerpf([.30,.40,.50,.65][talents.rank("sharp_jaw")], .65, ratio / .20)

func _double_yield(nuggets: int) -> int:
	return nuggets * (2 if nuggets > 0 and talents.rank("rich_nose") > 0 and loot_rng.randf() < .15 * talents.rank("rich_nose") else 1)

func _greed_stacks() -> int:
	return mini(6, floori(chapter.carried / 10.0)) if talents.rank("greed_overload") else 0

func _low_berserk() -> bool:
	return talents.rank("low_berserk") > 0 and stamina_ratio() <= .30

func _overclocked() -> bool:
	return talents.rank("high_overclock") > 0 and stamina_ratio() >= .70

func recover_stamina(amount: float):
	stamina = minf(max_stamina(), stamina + amount)
	if stamina >= DRILL_RESTART_STAMINA: drill_exhausted = false

func _on_excavation(source: String, opened: Array[Dictionary]):
	if source not in ["bite","blast"]: return
	if talents.rank("breach_fury"): breach_until = elapsed + 4.0
	opened.sort_custom(func(a, b): return a.cell.y < b.cell.y if a.cell.y != b.cell.y else a.cell.x < b.cell.x)
	if visual_event.has_connections() and not opened.is_empty():
		var tint := Color("#f3c380")
		var hard := false
		for rock: Dictionary in opened:
			if rock.ore or rock.tier > 0: hard = true
			if rock.tier == 2: tint = Color("#94def1")
			if rock.tier >= 3: tint = Color("#ff9b5d")
		var effect: StringName = &"blast_rock" if source == "blast" else (&"hard_rock" if hard else &"dig_rock")
		emit_visual(effect, cave.mining_surface, cave.mining_normal, tint, opened.size())
	var scale := 1.0 - .05 * _greed_stacks()
	if talents.rank("compact_core") and live_parts().size() <= 5: scale *= .80
	for rock: Dictionary in opened:
		if rock.ore: grant_xp(2.0)
		if source != "bite": continue
		var price: float = .7 if rock.ore else ROCK_STAMINA[clampi(rock.tier,0,3)]
		var paid := minf(stamina, price * scale)
		stamina -= paid
		if talents.rank("stone_feast"):
			stone_feast.cells += 1
			stone_feast.paid += paid
			if stone_feast.cells == 10:
				recover_stamina(minf(5.0, stone_feast.paid * .5))
				_recover(3.0)
				stone_feast = {"cells":0,"paid":0.0}
		if talents.rank("shrapnel_dig"):
			shrapnel_cells += 1
			if shrapnel_cells == 3:
				shrapnel_cells = 0
				for ray in [-.22,0.0,.22]:
					projectile(pos, facing.rotated(ray) * 520.0, 18.0, "blade", 3, .42, false, "lance", 36, "p1_shrapnel")

func spawn_pod(at: Vector2):
	var spot: Vector2 = cave.safe_position(at, 6.0) if cave.wall_blocked(at, 6.0) else at
	finds.append({"kind":"pod", "pos":spot, "work_id":"pod_%d" % mint_item()})
	checkpoint_due = true

func _collect_finds():
	_register_finds()
	super._collect_finds()

func _collect_pods():
	for index in range(finds.size()-1,-1,-1):
		var item: Dictionary = finds[index]
		if item.kind != "pod" or pos.distance_squared_to(item.pos) > 38.0 ** 2 or not line_clear(pos,item.pos): continue
		recover_stamina(25.0)
		_recover(12.0)
		emit_fx("ring", item.pos, Vector2.ZERO, 45.0, Color("#a7ecab"), .48)
		sound_events.append({"kind":"supply","pos":item.pos})
		finds.remove_at(index)
		checkpoint_due = true

func _auto_collect_find(item: Dictionary) -> bool:
	return item.kind not in ["acid","crystal","pod"]

func _copper_pickup_xp(_amount: float) -> float:
	return 0.0

func _collect_copper(amount: int):
	super._collect_copper(amount)
	if elapsed - copper_pickup_at >= COPPER_PICKUP_TIME: copper_pickup_amount = 0
	copper_pickup_at = elapsed
	copper_pickup_amount += amount

func _loot_reach_bonus(kind: String) -> float:
	return [0.0,45.0,90.0,140.0][talents.rank("keen_feeler")] if kind == "ore" else 0.0

func _drop_experience(_enemy: Dictionary):
	pass

static func xp_to_next(current: int) -> float:
	return 35.0 + 20.0 * current + 5.0 * current * current

func grant_xp(amount: float):
	xp += amount
	while xp >= next_xp: _level_up()

func _level_up():
	xp -= next_xp
	level += 1
	next_xp = xp_to_next(level)
	talents.points += 1
	announce("升到 %d 级 · 按 K 分配天赋", 3.2, [level])
	checkpoint_due = true

func _rebuild_growth():
	power = 1.0
	_base_health_bonus = [0.0,20.0,45.0,75.0][talents.rank("thick_shell")]
	_update_max_health()
	if body != null:
		body.organ_health_scale = 1.0 + .25 * talents.rank("tough_links")
		body.refresh_upgrades()

func learn_talent(branch: int, index: int) -> bool:
	var before := max_stamina()
	if not talents.learn(branch, index): return false
	recover_stamina(max_stamina() - before)
	_rebuild_growth()
	refresh_links()
	return true

func wash_talents() -> bool:
	if talents.ranks.is_empty() or not at_camp() or available_bank() < 15: return false
	currency -= 15
	talents.reset()
	stamina = minf(stamina, max_stamina())
	stone_feast = {"cells":0,"paid":0.0}
	shrapnel_cells = 0
	breach_until = -INF
	sever_until = -INF
	_rebuild_growth()
	refresh_links()
	return true

func _on_dash_started():
	volt_returned = false
	var reduced := talents.rank("light_dash") > 0
	last_dash_cooldown = .65 * (.75 if reduced else 1.0) * (2.0 if stamina <= 0.0 else 1.0)
	dash_deadline = elapsed + last_dash_cooldown
	stamina = maxf(0.0, stamina - (3.0 if reduced else 6.0))
	if combat_overhaul: stamina_recovery_at = elapsed + STAMINA_RECOVERY_DELAY
	if talents.rank("static_dash"):
		_cast_chain(3, 4, 24.0)

func walk_speed_factor(axis: Vector2) -> float:
	var clear := _open_tunnel(axis)
	var counter_speed := 1.18 if combat_actions != null and elapsed < combat_actions.speed_until else 1.0
	return ([1.0,1.25,1.45,1.65][talents.rank("tunnel_slide")] if clear else 1.0) * (1.35 if elapsed < sever_until else 1.0) * counter_speed

func _open_tunnel(axis: Vector2) -> bool:
	if axis.is_zero_approx(): return false
	var ahead: Vector2 = pos + axis.normalized() * 72.0
	return cave.wall_hit(pos, ahead, body.collision_radius(0) + 2.0).is_empty()

func _move_body(dt: float, axis: Vector2):
	var digging := talents.rank("sharp_jaw")
	cave.bite_rate = (1.0 + .15 * digging) * stamina_dig_mult()
	cave.bite_depth = .72 if stamina_ratio() < .20 else 1.0
	var start: Vector2 = pos
	var dashing: bool = dash_left > 0.0
	if dashing and talents.rank("blast_dash") and stamina_ratio() + .000001 >= .20 and last_blast_dash != int(metric.dash_count):
		var previous: int = cave.removed_count
		cave.blast_upgrade = 1
		var at: Vector2 = cave.dash_excavate(pos, dash_axis, body.collision_radius(0), Body.DASH_SPEED * dt)
		if at.is_finite() and cave.removed_count > previous:
			last_blast_dash = int(metric.dash_count)
			stamina = maxf(0.0, stamina - 12.0)
			emit_fx("burst", at, Vector2.ZERO, 104.0, Color("#ffbc81"), .30)
			emit_fx("ring", at, Vector2.ZERO, 87.0, Color("#f5d5a5"), .36)
			for enemy: Dictionary in enemies:
				var offset: Vector2 = enemy.pos - at
				if enemy.hp > 0.0 and offset.dot(dash_axis) >= 0.0 and offset.length_squared() <= 120.0 ** 2:
					enemy.prism_frozen_until = maxf(enemy.get("prism_frozen_until", 0.0), elapsed + 1.2)
	if combat_overhaul:
		if stamina <= 0.0: drill_exhausted = true
		elif stamina >= DRILL_RESTART_STAMINA: drill_exhausted = false
	cave.bite_paused = combat_overhaul and drill_exhausted
	var was_sliding := not dashing and _open_tunnel(axis)
	super._move_body(dt, axis)
	if combat_overhaul and cave.mining_active:
		stamina_recovery_at = elapsed + STAMINA_RECOVERY_DELAY
		if stamina <= 0.0: drill_exhausted = true
	if dashing and talents.rank("volt_eel"):
		for enemy: Dictionary in enemies:
			var closest := Geometry2D.get_closest_point_to_segment(enemy.pos, start, pos)
			if enemy.hp <= 0.0 or closest.distance_to(enemy.pos) > float(enemy.radius) + 18.0 or not line_clear(closest, enemy.pos): continue
			enemy.conduct = maxf(enemy.conduct, 4.0)
			if not volt_returned:
				volt_returned = true
				dash_deadline = elapsed + maxf(0.0, dash_deadline - elapsed) * .5
	if was_sliding and not pos.is_equal_approx(start):
		var previous := sliding
		sliding += dt
		if talents.rank("volt_eel"): recover_stamina(4.0 * minf(sliding - previous, maxf(0.0, sliding - .6)))
	else: sliding = 0.0

func _update_director(dt: float):
	super._update_director(dt)
	_collect_pods()
	chapter.advance_scan()
	_update_mine_objectives()
	var dock := nearby_dock(145.0)
	if not dock.is_empty():
		last_dock = dock.id
		var need_supply: bool = stamina < max_stamina() or hp < max_hp
		recover_stamina(max_stamina() * dt)
		_recover(max_hp * dt)
		molt_revive_used = false
		if need_supply and not supplying:
			emit_fx("ring", dock.pos, Vector2.ZERO, 82.0, Color("#b0dbad"), .75)
			sound_events.append({"kind":"supply", "pos":dock.pos})
		supplying = need_supply
	else:
		supplying = false
		if combat_overhaul and stamina < max_stamina():
			var resting_seconds := clampf(elapsed - stamina_recovery_at, 0.0, dt)
			recover_stamina(STAMINA_RECOVERY_RATE * resting_seconds)
		if elapsed - last_damage_at >= 4.0 and talents.rank("regen_sap"):
			var repair := 2.0 * talents.rank("regen_sap") * dt
			_recover(repair)
			for part: Dictionary in live_parts(): part.hp = minf(part.max_hp, part.hp + repair * part.max_hp / max_hp)

func _update_mine_objectives():
	for id in ["drill_mid","drill_outer"]:
		if chapter.events.get(id, {}).get("won",false):
			complete_objective(id, "失落钻机守卫", "钻机捷径已贯通", 55)
	if district == 0 and chapter.milestones.has("linked") and (chapter.repaired("station_mid") or chapter.encounters.drill_won()):
		complete_objective("mid_ready", "中层立足", "邻接联动已就绪", 40)

func _update_local_state(collect_finds := true):
	super._update_local_state(collect_finds)
	for site: Dictionary in cave.sites:
		if not _rewards_room_discovery(site) or not charted_sites.has(site.id): continue
		var reach: float = minf(136.0, site.get("extent", Vector2(124.0,124.0)).x)
		if pos.distance_squared_to(site.pos) <= reach * reach and line_clear(pos,site.pos):
			reward_once("room:" + site.id, 25)

func _rewards_room_discovery(site: Dictionary) -> bool:
	return site.kind not in ["camp","station","supply"]

func reward_once(id: String, xp_amount: int, points := 0) -> bool:
	var key := "%s/%s" % [stage_id(), id]
	if receipts.has(key): return false
	receipts[key] = true
	talents.points += points
	grant_xp(xp_amount)
	checkpoint_due = true
	return true

func objective_received(id: String) -> bool:
	return receipts.has("%s/objective:%s" % [stage_id(),id])

func on_mine_deposit(amount: int):
	if chapter.deposited >= 15 and district == 0 and not objective_received("deposit"):
		complete_objective("deposit", "带回铜矿", "+%d 铜入库" % amount, 40)
	else: show_handoff("卸矿入库", "+%d 铜" % amount)

func on_cargo_delivered():
	complete_objective("cargo","招财大晶核撤离","晶心 ×3 · 三阶昼光桩 · 24 铜",120)

func show_handoff(done: String, reward: String):
	report_task("progress",done,reward)

func complete_objective(id: String, title: String, reward: String, amount: int, points := 0):
	var before := talents.points
	if not reward_once("objective:" + id,amount,points): return
	var results := PackedStringArray()
	if not reward.is_empty(): results.append(ExpeditionText.text(reward))
	if amount > 0: results.append("+%d XP" % amount)
	if talents.points > before: results.append(ExpeditionText.text("天赋点 +%d") % (talents.points-before))
	report_task("complete",title," · ".join(results),chapter.task_followup(id))

func _record_kill(enemy: Dictionary):
	super._record_kill(enemy)
	if enemy.get("sac_spawned", false): return
	if enemy.get("mine_boss", false):
		reward_once("boss:" + chapter.encounters.TITLES[district], 220, 2)
		complete_objective("boss", chapter.encounters.TITLES[district], "霸主已击败", 40, int(district == 1))
	elif enemy.kind == "elite" and enemy.has("room_enemy"):
		reward_once("elite:%s:%d" % [enemy.room_enemy, enemy.get("resident_index",0)], 60, 1)
	elif enemy.get("room_enemy") == "v5_drill" and not chapter.encounters.drill.is_empty():
		var id: String = chapter.encounters.drill.id
		if not chapter.events.get(id, {}).get("won", false):
			reward_once("crew:%s:%d" % [id,enemy.get("resident_index",0)], 18 if enemy.kind == "guard" else 5)
	elif enemy.kind == "guard" or enemy.get("tail_biter", false):
		grant_xp(18)
	else: grant_xp(5)
	if talents.rank("blood_feast"):
		recover_stamina(4.0)
		_recover(2.0)
	if talents.rank("vanguard_edge") and enemy.get("p1_last_role") == "vanguard": recover_stamina(3.0)

func nearby_dock(radius := 118.0) -> Dictionary:
	var closest := radius * radius
	var dock := {}
	for site: Dictionary in cave.sites:
		if not chapter.dock_available(site): continue
		var distance: float = pos.distance_squared_to(site.pos)
		if distance <= closest and line_clear(pos, site.pos):
			closest = distance
			dock = site
	return dock

func site_in_reach(site: Dictionary, radius := 118.0) -> bool:
	return not site.is_empty() and pos.distance_squared_to(site.pos) <= radius * radius and line_clear(pos,site.pos)

func at_camp() -> bool:
	return site_in_reach(cave.site_by_id("camp"))

func nearby_site(include_scenery: bool = false) -> Dictionary:
	if not committing_site.is_empty() and not include_scenery: return committing_site
	return super.nearby_site(include_scenery)

func at_board() -> bool:
	return not nearby_dock().is_empty()

func available_bank(except := "") -> int:
	var available: int = currency
	for id in reservations:
		if id != except: available -= int(reservations[id])
	return maxi(0, available)

func settle_material(item: Dictionary) -> bool:
	var index := finds.find(item)
	if index < 0: return false
	finds.remove_at(index)
	if item.kind == "acid":
		bag.acid += 1
		if chapter.acid_level == 0 and not chapter.milestones.has("acid_sac"):
			currency += 10
			reservations.acid_i = 10
			chapter.milestones.acid_sac = true
		show_handoff("剥离完整酸囊", "酸囊 ×1")
	else:
		bag.crystal += 1
		show_handoff("剥离精英巢心", "晶心 ×1")
	return true

func open_supply() -> bool:
	if not reward_once("rift_supply", 0): return false
	currency += 25
	if not chapter.repaired("station_outer"): reservations.deep_station = 25
	flags.opened_rift_supply = true
	show_handoff("轨旁补给箱", "深层中转站储备 25 铜")
	return true

func _weapon_frequency(part: Dictionary) -> float:
	var role := role_for(part, live_parts()) if not part.is_empty() else ""
	var rate := 1.0 + .08 * talents.rank("haste_nerve") + role_rate(role) \
		+ (.45 if elapsed < breach_until else 0.0) + (.30 if _overclocked() else 0.0)
	rate += _rune_cadence(part)
	return rate * .60 if not part.is_empty() and role.is_empty() else rate

func _rune_cadence(_part: Dictionary) -> float:
	return 0.0

func _attack_damage_factor(enemy: Dictionary, source: String, _family: String) -> float:
	var parts := live_parts()
	var head := source in ["p1_head","p1_heavy"]
	var damage := 1.0 + .07 * _greed_stacks() + (.35 if _low_berserk() else 0.0)
	if head:
		damage += [0.0,.25,.50,.80][talents.rank("heavy_head")]
	elif not casting_part.is_empty():
		damage += _capacity_damage(parts) + role_damage(role_for(casting_part, parts))
		damage += .12 * active_edges.size() * talents.rank("link_amp")
		damage += _rune_damage(casting_part,enemy)
	return damage * (1.25 if combat_actions == null and elapsed < float(enemy.get("p1_sonar_until", 0.0)) else 1.0)

func _rune_damage(_part: Dictionary, _enemy: Dictionary) -> float:
	return 0.0

func _attack_crit_chance(base: float, source: String) -> float:
	if source in ["p1_head","p1_heavy"] and elapsed < breach_until: return 1.0
	return base + .10 * talents.rank("sharp_eyes") + (.25 if _overclocked() else 0.0)

func _armor_piercing_attack(source: String) -> bool:
	return source in ["p1_heavy","p1_shrapnel"]

func _attack_landed(enemy: Dictionary, damage: float, source: String, family: String):
	if damage <= 0.0: return
	if family == "dot":
		if enemy.hp <= 0.0 and enemy.get("p1_bleed_until",0.0) > elapsed: enemy.p1_last_role = "tail"
		return
	last_damage_at = elapsed
	var role := role_for(casting_part, live_parts())
	enemy.p1_last_role = role
	if role == "tail" and talents.rank("venom_tail") and source not in ["p1_head","p1_heavy"]:
		enemy.bleed = maxf(enemy.bleed, 3.0)
		enemy.p1_bleed_until = elapsed + 3.0

func _cast_head(direction: Vector2, stage: int, aimed: bool = false):
	var start := shots.size()
	super._cast_head(direction, stage, aimed)
	for i in range(start, shots.size()):
		shots[i].source_weapon = "p1_head"
	if talents.rank("heavy_head") == 3 and start < shots.size():
		var damage: float = shots[start].damage
		for side in [-1.0,1.0]:
			var shot := projectile(pos, direction.rotated(.20 * side) * 612.0, damage, "blade", 2, 1.2, false, "core", 60, "p1_heavy")
			shot.head_stage = stage
			shot.impact_scale = 1.0

func _damage_taken_scale() -> float:
	return super._damage_taken_scale() * (1.0 - .06 * talents.rank("thick_shell")) * (.75 if _low_berserk() else 1.0)

func _record_impact(source: Vector2):
	last_damage_at = elapsed
	if work.target.is_empty(): return
	if _impact_group is Dictionary:
		if _impact_group.has("p1_work_hit"): return
		_impact_group.p1_work_hit = true
		work.struck()
		return
	if _impact_clock != elapsed:
		_impact_sources.clear()
		_impact_clock = elapsed
	if _impact_sources.has(source): return
	_impact_sources[source] = true
	work.struck()

func _begin_damage_group(hits: Dictionary):
	_impact_group = hits

func _end_damage_group():
	_impact_group = null

func hurt(amount: float, source: Vector2 = Vector2.INF):
	var before: float = hp
	super.hurt(amount, source)
	if hp < before:
		_record_impact(source)
		emit_visual(&"hurt", pos, pos.direction_to(source) if source.is_finite() else Vector2.ZERO,
			Color.WHITE, roundi(clampf((before - hp) / max_hp, 0.0, 1.0) * 100.0))

func _hurt_organ(part: Dictionary, amount: float, source: Vector2 = Vector2.INF) -> bool:
	var before: float = part.hp
	var hit := super._hurt_organ(part, amount, source)
	if part.hp < before:
		part.p1_hurt_at = elapsed
		_record_impact(source)
	return hit

func _before_death():
	if combat_actions != null: combat_actions.clear_transient()
	if molt_revive_used or not talents.rank("molt_revive"): return
	molt_revive_used = true
	hp = max_hp * .5
	stamina = max_stamina() * .5
	invulnerable = maxf(invulnerable, 1.4)
	body_dodge_until = elapsed + 1.4
	_counter_wave(170.0, 0.0)
	announce("蜕壳免死 · 回补半血与颚能", 3.1)
	checkpoint_due = true

func _counter_wave(radius: float, damage: float):
	emit_fx("ring", pos, Vector2.ZERO, radius, Color("#a8edcf"), .62)
	for enemy: Dictionary in enemies:
		if enemy.hp <= 0.0 or pos.distance_squared_to(enemy.pos) > radius * radius or not line_clear(pos,enemy.pos): continue
		enemy.knock += pos.direction_to(enemy.pos) * 340.0
		if damage > 0.0: deal(enemy, damage, "blade", false, "p1_counter")

func _sever_destroyed_organs():
	var before: int = body.parts.size()
	var at := Vector2.INF
	if visual_event.has_connections():
		for index in range(1, before):
			if body.parts[index].hp > 0.0: continue
			at = body.parts[index].position
			break
	super._sever_destroyed_organs()
	if body.parts.size() == before: return
	if at.is_finite(): emit_visual(&"sever", at, Vector2.ZERO, Color("#ff9e84"))
	checkpoint_due = true
	if not talents.rank("sever_counter"): return
	sever_until = elapsed + 3.0
	invulnerable = maxf(invulnerable,3.0)
	body_dodge_until = elapsed + 3.0
	_counter_wave(140.0, 45.0)

func _on_fragments_recovered():
	checkpoint_due = true
	if not talents.rank("sever_counter"): return
	_recover(max_hp * .4)
	recover_stamina(max_stamina() * .5)
	var victim: Dictionary = _head_attack_target() if combat_overhaul else target(pos, 480)
	if not victim.is_empty(): _cast_head(pos.direction_to(victim.pos), head_volley_stage())
	for part: Dictionary in live_parts():
		var clock: float = part.get("weapon_clock", 0.0)
		casting_part = part
		if part.id in Catalog.ACTIVES:
			part.weapon_clock = 0.0
			_tick_mounted_weapon(part, 0.0, 1.0, false)
		elif part.id in Catalog.FUSED and (combat_overhaul or not target(cast_origin(part.id), 650).is_empty()):
			_cast_fusion(part.id)
		part.weapon_clock = clock
	casting_part = {}

func _detached_attackers() -> Array:
	var organs := []
	if not talents.rank("tail_turret"): return organs
	for group in body.detached_fragments:
		for part: Dictionary in group.parts:
			if part.hp > 0.0: organs.append(part)
	return organs

func _tick_mounted_weapon(part: Dictionary, dt: float, haste: float, dash_started: bool):
	if _combat_has_link(part.id, "lance_blade") and part.id == "blade":
		part.bone_clock = float(part.get("bone_clock", 0.0)) - dt * haste
		if part.bone_clock <= 0.0:
			part.bone_clock = ACTIVE_CADENCE.blade
			_follow_bone_mark(cast_origin("blade"), pattern_rank("blade"))
	super._tick_mounted_weapon(part, dt, haste, dash_started)

func _uses_global_bone_follow() -> bool:
	return false

func _link_reach(_recipe: String) -> float:
	return 1.25 if talents.rank("link_amp") else 1.0

func _set_bone_mark(enemy: Dictionary, until: float, volley: int):
	var key := _link_effect_key("lance_blade")
	if key.is_empty(): return
	var marks: Dictionary = enemy.get("p1_bone_marks", {})
	if until > elapsed: marks[key] = {"until":until,"volley":volley}
	else: marks.erase(key)
	enemy.p1_bone_marks = marks

func _bone_mark(enemy: Dictionary) -> Dictionary:
	return enemy.get("p1_bone_marks", {}).get(_link_effect_key("lance_blade"), {})

func _accept_link_zone(_shot: Dictionary, zone: Dictionary) -> bool:
	var pool := _combat_partner("pool_spore", "pool")
	return not pool.is_empty() and pool.feedback_uid == zone.get("mount_uid", -1)

func _set_thorn_charge(damage: float):
	casting_part.p1_thorn_charge = damage

func _use_thorn_charge(recipe: String, consume: bool) -> float:
	var nest := _combat_partner(recipe, "nest")
	var damage: float = nest.get("p1_thorn_charge", 0.0)
	if consume: nest.erase("p1_thorn_charge")
	return damage

func move_actor(enemy: Dictionary, direction: Vector2, speed: float, dt: float):
	var slow := .80 if elapsed < float(enemy.get("p1_bleed_until",0.0)) else 1.0
	super.move_actor(enemy, direction, speed * slow, dt)

func _boss_weakness_supply(at: Vector2):
	spawn_pod(at)

func _each_queen_egg_is_weakness() -> bool:
	return true

func _legacy_blast_enabled() -> bool:
	return false
