extends RefCounted

const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const CombatProfile = preload("res://scripts/open_mine/mine_combat_profile.gd")
const TITLES := ["铁颚冲锋兽", "巢母育卵者"]
const DEFENSE_TIME := 20.0
const CARGO_LIGHT_RADIUS := 184.0
const RESTART_TIME := 105.0
const LEGACY_DRILL_ROSTERS := [
	["guard","runner","runner"],
	["guard","runner","runner","runner"],
	["guard","runner","runner","runner"],
	["guard","runner","runner","runner","runner"]
]
const BOSS_FIELDS := ["pos","hp","phase","turn","speed","angle","attack_angle","attack_clock","windup","recover",
	"charge","charge_dir","charge_hit","charge_organs","egg_round","guarded_eggs","mine_vulnerable","emerging"]

var _run: WeakRef
var _chapter: WeakRef
var r:
	get: return _run.get_ref()
var chapters:
	get: return _chapter.get_ref()
var drill := {}
var cargo := {}
var _boss_saved := {}
var _cargo_clock := 0.0
var _cargo_serial := 0

func _init(owner, chapter, local: Dictionary):
	_run = weakref(owner)
	_chapter = weakref(chapter)
	drill = local.get("drill", {}).duplicate()
	cargo = local.get("cargo", {}).duplicate()
	_boss_saved = local.get("boss", {}).duplicate(true)
	_cargo_clock = local.get("cargo_clock", 0.0)
	if r.combat_overhaul and local.has("cargo_wait_left"):
		_cargo_clock = r.elapsed + float(local.cargo_wait_left)
	_cargo_serial = local.get("cargo_serial", 0)

func snapshot() -> Dictionary:
	var encounter := {}
	if not r.boss.is_empty() and r.boss.get("mine_boss", false) and r.boss.hp > 0.0:
		var data := {}
		for field: String in BOSS_FIELDS:
			if r.boss.has(field): data[field] = r.boss[field]
		if r.combat_overhaul:
			data.max_hp = r.boss.max_hp
			data.mine_rock_left = r.boss.get("mine_rock_left", 0.0)
			var hit_items := {}
			for part: Dictionary in r.body.parts.slice(1):
				if r.boss.get("charge_organs", {}).has(part.feedback_uid):
					hit_items[part.item_uid] = true
			data.charge_items = hit_items
			data.erase("charge_organs")
		var brood: Array = []
		for enemy: Dictionary in r.enemies:
			if enemy.get("boss_brood",false) and enemy.hp > 0.0:
				var young := {"pos":enemy.pos, "hp":enemy.hp}
				if r.combat_overhaul: young.max_hp = enemy.max_hp
				brood.append(young)
		var rules: Array = r.warnings.filter(func(warning): return warning.owner == r.boss.uid).duplicate(true)
		for warning: Dictionary in rules: warning.erase("combat_key")
		var eggs: Array = r.nests.filter(func(egg): return egg.get("queen_uid",-1) == r.boss.uid).duplicate(true)
		for egg: Dictionary in eggs: egg.erase("damage_numbers")
		encounter = {"actor":data, "warnings":rules, "eggs":eggs, "brood":brood}
	var saved := {"drill":drill.duplicate(true), "cargo":cargo.duplicate(), "boss":encounter,
		"cargo_clock":_cargo_clock, "cargo_serial":_cargo_serial}
	if r.combat_overhaul:
		saved.cargo_wait_left = maxf(0.0, _cargo_clock - r.elapsed)
		saved.erase("cargo_clock")
		if not drill.is_empty(): saved.drill.rosters = _active_drill_rosters().duplicate(true)
	return saved

func restore():
	if not _boss_saved.is_empty() and not defeated():
		_start_boss()
		var prior: Dictionary = _boss_saved.actor
		var maximum: float = r.boss.max_hp
		r.boss.merge(prior,true)
		r.boss.windup = float(r.boss.windup)
		if r.combat_overhaul:
			r.boss.max_hp = maximum
			r.boss.hp = CombatProfile.restored_hp(prior, _legacy_boss_health(_boss_kind()), maximum)
			if prior.has("charge_items"):
				r.boss.charge_organs = {}
				for part: Dictionary in r.body.parts.slice(1):
					if prior.charge_items.has(part.item_uid): r.boss.charge_organs[part.feedback_uid] = true
				r.boss.erase("charge_items")
			if not prior.has("mine_rock_left") and r.boss.has("mine_rock_recovery"):
				r.boss.mine_rock_left = r.boss.mine_vulnerable
		for saved: Dictionary in _boss_saved.warnings:
			var warning := saved.duplicate()
			warning.owner = r.boss.uid
			warning.erase("combat_key")
			r.warnings.append(warning)
		for saved: Dictionary in _boss_saved.eggs:
			var egg := saved.duplicate()
			r.uid += 1
			egg.uid = r.uid
			egg.queen_uid = r.boss.uid
			if r.combat_overhaul:
				egg.mine_egg_slot = egg.get("mine_egg_slot", r.boss.get("mine_egg_serial", 0))
				r.boss.mine_egg_serial = maxi(r.boss.get("mine_egg_serial", 0), int(egg.mine_egg_slot) + 1)
			r.nests.append(egg)
		for saved: Dictionary in _boss_saved.get("brood",[]):
			var young := _new_brood_runner(saved.pos,"v5_queen_brood")
			young.hp = CombatProfile.restored_hp(saved, 48.0, young.max_hp) if r.combat_overhaul else saved.hp
	_boss_saved.clear()
	if not drill.is_empty():
		for wave in int(drill.wave): _spawn_wave(wave)
	if cargo_carried():
		for key in r.residents.get("v5_cargo",{}):
			if not r.combat_overhaul and not key is int: continue
			var entry = r.residents.v5_cargo[key]
			if not entry is Dictionary: continue
			var slot: int = key if key is int else int(entry.get("slot", -1))
			if slot >= 0 and not entry.get("dead",false) and entry.has("pos"): _cargo_attacker(slot,entry.pos)

func defeated() -> bool:
	return chapters.milestones.has("queen" if r.district == 1 else "jaw")

func tick(dt: float):
	var site: Dictionary = r.cave.den_site()
	if not site.is_empty() and _boss_unsealed() and not defeated() and r.boss.is_empty() and r.pos.distance_squared_to(site.pos) < 455.0 ** 2 and r.line_clear(r.pos,site.pos):
		_start_boss()
		if _boss_kind() == 2: r.announce("疫巫 · 织疫者现身",4.0)
		else: r.announce("巢母现身" if _boss_kind() == 1 else "铁颚冲锋兽苏醒", 4.0)
	if not drill.is_empty(): _tick_drill(dt)
	if cargo_carried(): _tick_cargo()

func _boss_unsealed() -> bool:
	return true

func _boss_kind() -> int:
	return 1 if r.district == 1 else 0

func _boss_health(kind: int) -> float:
	return _legacy_boss_health(kind)

func _legacy_boss_health(kind: int) -> float:
	return 10400.0 if kind == 1 else 5200.0

func _start_boss():
	var site: Dictionary = r.cave.den_site()
	var at: Vector2 = site.pos
	if r.cave.wall_blocked(at,58.0): at = r.cave.safe_position(at,58.0)
	r.uid += 1
	var kind := _boss_kind()
	var actor := Boss.create(kind,at,0.0,r.uid)
	var health := _boss_health(kind)
	actor.merge({"mine_boss":true, "mine_vulnerable":0.0, "anchor":site.pos,
		"hp":health, "max_hp":health, "emerging":.6, "radius":51.0 if kind == 1 else 48.0,
		"visual_extent":194.0 if kind == 1 else 190.0,
		"speed":94.0 if kind == 1 else 112.0, "damage":16.0, "attack_scale":.78,
		"attack_clock":1.55, "charge_speed":660.0, "charge_recovery":.9,
		"hatchery_queen":kind == 1, "egg_round":0, "guarded_eggs":0},true)
	if r.combat_overhaul:
		var scale: Vector2 = r.mine_enemy_scale()
		actor.damage *= scale.y
		actor.attack_scale *= scale.y
		if kind == 1: actor.mine_egg_rules = true
		if kind == 0:
			actor.merge({"mine_front_factor":.35, "mine_flank_factor":.70,
				"mine_rock_recovery":3.1, "mine_rock_factor":1.75, "mine_rock_left":0.0})
	r.boss = actor
	r.enemies.append(actor)

func boss_vulnerability(actor: Dictionary, duration: float, location: Vector2, force_reward := false):
	if actor.mine_vulnerable <= 0.0 or force_reward:
		var at: Vector2 = r.clip_to_cave(actor.pos, location, 4.0)
		r.add_loot(at, 10.0 if actor.boss_kind == 1 else 7.0, "crystal_ore", 4)
		r._boss_weakness_supply(at)
	if r.combat_overhaul: duration = maxf(duration, actor.mine_vulnerable)
	actor.mine_vulnerable = duration
	actor.windup = 0.0
	Boss.begin_recovery(actor,duration)
	r.emit_fx("armor_change", actor.pos, Vector2.ZERO, float(actor.radius) + 20, Color("#a6f0da"), .52)

func queen_egg_break(queen: Dictionary, egg: Dictionary):
	var at: Vector2 = egg.pos
	if r.combat_overhaul:
		for warning: Dictionary in r.warnings:
			if warning.owner == queen.uid and warning.kind != "egg": warning.mine_cancelled = true
		queen.charge = 0.0
		boss_vulnerability(queen, 3.5, at, true)
		queen.hp = maxf(0.0, queen.hp - queen.max_hp * .05)
	else:
		boss_vulnerability(queen, 4.25, at, r._each_queen_egg_is_weakness())
		r.deal(queen, 148.0, "dot", false)
	r.emit_fx("boss_shockwave", at, Vector2.ZERO, 180.0, Color("#d8acf8"), .72)
	r.emit_fx("ring", queen.pos, Vector2.ZERO, 126.0, Color("#f8d5ff"), .62)
	for enemy: Dictionary in r.enemies:
		if enemy.uid == queen.uid or enemy.hp <= 0.0 or not enemy.get("boss_brood", false): continue
		if at.distance_squared_to(enemy.pos) < 192.0 ** 2 and r.line_clear(at,enemy.pos):
			r.deal(enemy, 95.0, "dot", false, "", Vector2.INF, false)

func boss_defeated(actor: Dictionary):
	var id := "queen" if actor.boss_kind == 1 else "jaw"
	if chapters.milestones.has(id): return
	chapters.milestones[id] = true
	r.cave.shaft_unlocked = true
	if id == "queen":
		r.announce("深渊征服 · 两层首领已击败", 6.5)
	else:
		r.add_loot(actor.pos, 24.0, "ore")
		r.announce("铁颚已击败 · 凿开废井，终极融合已解锁", 7.0)

func drill_won() -> bool:
	return chapters.events.get("drill_mid",{}).get("won",false) or chapters.events.get("drill_outer",{}).get("won",false)

func drill_action(site: Dictionary) -> String:
	if not drill.is_empty(): return ""
	var record: Dictionary = chapters.events.get(site.id,{})
	if float(record.get("ready",0.0)) > r.elapsed: return ""
	return "重启钻机" if record.get("won",false) else "启动钻机"

func drill_detail(site: Dictionary) -> String:
	if drill.get("id") == site.id: return ExpeditionText.text("守卫钻机 · 剩余 %d 秒") % ceili(drill.left)
	if chapters.events.get(site.id,{}).get("won",false): return "捷径已炸通，钻机可再次开机采铜。"
	return "启动会惊动虫群，守住 20 秒可破开硬岩捷径。"

func start_drill(site: Dictionary) -> bool:
	if site.get("kind") != "drill" or drill_action(site).is_empty() or r.nearby_site().get("id") != site.id: return false
	drill = {"id":site.id, "left":DEFENSE_TIME, "wave":0}
	if r.combat_overhaul:
		var roster: Array = CombatProfile.IRONJAW_DRILL if site.id == "drill_mid" and r.district == 2 else LEGACY_DRILL_ROSTERS
		drill.rosters = roster.duplicate(true)
	_remove_group("v5_drill")
	r.report_task("accepted",site.title,"守住钻机，20 秒后结算。")
	return true

func _tick_drill(dt: float):
	var site: Dictionary = r.cave.site_by_id(drill.id)
	if r.pos.distance_squared_to(site.pos) > 330.0 ** 2: return
	drill.left = maxf(0.0,float(drill.left) - dt)
	var passed := DEFENSE_TIME - float(drill.left)
	if drill.wave < _active_drill_rosters().size() and passed >= float(drill.wave) * 5.0:
		_spawn_wave(drill.wave)
		drill.wave += 1
	if drill.left > 0.0: return
	var record: Dictionary = chapters.events.get(site.id,{})
	var first: bool = not record.get("won",false)
	chapters.events[site.id] = {"won":true, "ready":r.elapsed + RESTART_TIME}
	drill.clear()
	_remove_group("v5_drill")
	_finish_drill(site,first)

func _finish_drill(site: Dictionary, first: bool):
	chapters.carried += (32 if first else 18) + r.district * 10
	if first:
		r.cave.open_drill_shortcut(site)
		var gear := "lance" if site.id == "drill_mid" else "blade"
		if r.district == 1: gear = "chain" if site.id == "drill_mid" else "mirror_ray"
		r.finds.append({"kind":gear,"rank":2,"pos":site.pos})
		r.emit_fx("burst",site.shortcut[-1],Vector2.ZERO,116.0,Color("#ffd695"),.72)
		r.announce("守机成功 · 捷径已炸通，掉落二阶武器", 4.5)
	else: r.announce("钻机采铜完成", 3.0)

func _active_drill_rosters() -> Array:
	return drill.get("rosters", LEGACY_DRILL_ROSTERS) if r.combat_overhaul else LEGACY_DRILL_ROSTERS

func _spawn_wave(wave: int):
	var site: Dictionary = r.cave.site_by_id(drill.id)
	var roster: Array = _active_drill_rosters()[wave]
	for i in roster.size():
		var axis := Vector2.from_angle(float(i) * TAU / roster.size() + float(wave) * 1.4)
		var at: Vector2 = r.clip_to_cave(site.pos,site.pos + axis * (116.0 + i * 9.0),20.0)
		r._contract_enemy("v5_drill",wave*8+i,roster[i],at)
	for enemy: Dictionary in r.enemies:
		if enemy.get("room_enemy") == "v5_drill":
			enemy.mine_goal = site.pos

func cargo_carried() -> bool:
	return cargo.get("status") == "carried"

func start_cargo(site: Dictionary) -> bool:
	if site.get("id") != "crystal_core" or not cargo.is_empty() or r.nearby_site().get("id") != site.id: return false
	cargo = {"status":"carried"}
	if r.combat_overhaul and r.district == 3: cargo.tactical_waves = true
	_cargo_clock = 0.0
	_cargo_serial = 0
	r.announce("晶核挂在尾端 · 前往深层中转站", 4.0)
	return true

func cargo_position() -> Vector2:
	var tail: Dictionary = r.body.parts.back()
	var at: Vector2 = tail.get("position",r.pos)
	var axis: Vector2 = Vector2.from_angle(tail.get("angle", r.facing.angle())) if r.body.parts.size()>1 else r.facing
	return r.clip_to_cave(at,at - axis * 59.0,16.0)

func cargo_lights(point: Vector2) -> bool:
	if not cargo_carried(): return false
	var at := cargo_position()
	return at.distance_squared_to(point) <= CARGO_LIGHT_RADIUS ** 2 and r.line_clear(at,point)

func _tick_cargo():
	if r.elapsed < _cargo_clock: return
	_cargo_clock = r.elapsed + 3.6
	var at := cargo_position()
	if cargo.get("tactical_waves", false) and r.combat_overhaul:
		var alive: int = r.enemies.filter(func(enemy): return enemy.hp > 0.0 and enemy.get("room_enemy") == "v5_cargo").size()
		var wave := CombatProfile.RIFT_CARGO
		if alive + wave.size() > 8: return
		var points: Array[Vector2] = r.tactics.spawn_points(at, wave.size(), [144.0, 190.0, 235.0, 280.0], {}, true)
		if points.size() != wave.size(): return
		for i in points.size():
			_cargo_attacker(_cargo_serial, points[i], wave[i], true)
			_cargo_serial += 1
		return
	if r.enemies.filter(func(enemy): return enemy.get("room_enemy") == "v5_cargo").size() >= 8: return
	for i in 2:
		var angle: float = r.facing.angle() + (.80 if i == 0 else -.80)
		var reach := 210.0 + 18.0 * i
		var position: Vector2 = r.clip_to_cave(at,at + Vector2.from_angle(angle) * reach,16.0)
		if position.distance_squared_to(r.pos) < 100.0 ** 2: continue
		_cargo_attacker(_cargo_serial,position)
		_cargo_serial += 1

func _cargo_attacker(index: int, at: Vector2, role := "", announce_spawn := false):
	var record: Dictionary = r._resident_prior(r.residents.get("v5_cargo", {}), index)
	if role.is_empty(): role = record.get("role", "guard" if index % 5 == 0 else "runner")
	r._contract_enemy("v5_cargo",index,role,at)
	for enemy: Dictionary in r.enemies:
		if enemy.get("room_enemy") == "v5_cargo" and enemy.get("resident_index") == index:
			enemy.mine_goal = cargo_position()
			if announce_spawn:
				enemy.emerging = .65
				r.emit_fx("ring", enemy.pos, Vector2.ZERO, 43.0, Color("#ffad64"), .65)

func deliver_cargo(site: Dictionary) -> bool:
	if not cargo_carried() or site.get("id") != "station_outer" or not chapters.repaired(site.id): return false
	if r.nearby_site().get("id") != site.id: return false
	cargo.status = "delivered"
	r.bag.crystal += 3
	r.currency += 24
	r.finds.append({"kind":"sun_lance","rank":3,"pos":site.pos})
	_remove_group("v5_cargo")
	r.announce("大晶核已交付 · 晶心 +3，获得三阶昼光桩", 4.5)
	return true

func on_death():
	on_departure()
	if not drill.is_empty():
		drill.clear()
		_remove_group("v5_drill")

func on_departure():
	if cargo_carried():
		cargo.clear()
		_remove_group("v5_cargo")

func _remove_group(key: String):
	var removed := {}
	for enemy: Dictionary in r.enemies:
		if enemy.get("room_enemy") == key: removed[enemy.uid] = true
	r.enemies = r.enemies.filter(func(enemy): return not removed.has(enemy.uid))
	r.warnings = r.warnings.filter(func(warning): return not removed.has(warning.owner))
	if r.combat_overhaul: r.zones = r.zones.filter(func(zone): return zone.get("mine_web_group","") != key)
	r.residents.erase(key)

func tick_clusters():
	if not _cluster_stage(): return
	for core: Dictionary in r.nests.duplicate():
		var key: String = core.get("mine_cluster","")
		if key.is_empty() or core.hp > 0.0: continue
		r.nests.erase(core)
		chapters.events[key] = {"broken":true}
		r.add_loot(core.pos, 14, "ore")
		r.emit_fx("burst",core.pos,Vector2.ZERO,79.0,Color("#ade9ea"),.46)
		spawn_brood(core.pos,3,"v5_cluster_" + key)
	for site: Dictionary in r.cave.sites:
		if not _cluster_site(site) or r.pos.distance_squared_to(site.pos) > 325.0 ** 2 or not r.line_clear(r.pos,site.pos): continue
		var key: String = site.id + "_cluster"
		if chapters.events.get(key,{}).get("broken",false) or r.nests.any(func(core): return core.get("mine_cluster","") == key): continue
		var at: Vector2 = r.clip_to_cave(site.pos,site.pos + Vector2(66,-32),23.0)
		r.uid += 1
		r.nests.append({"uid":r.uid,"kind":"nest","pos":at,"radius":24.0,"hp":86.0,"left":INF,"total":1.0,"mine_cluster":key})

func _cluster_stage() -> bool:
	return r.district == 1

func _cluster_site(site: Dictionary) -> bool:
	return site.kind == "crystal"

func spawn_brood(at: Vector2, count: int, group: String):
	for i in count:
		var offset := Vector2.from_angle(i * TAU / float(count) + r.elapsed) * 39.0
		var position: Vector2 = r.clip_to_cave(at,at + offset,14.0)
		_new_brood_runner(position,group)

func _new_brood_runner(position: Vector2, group: String) -> Dictionary:
	var enemy: Dictionary = r.spawn_enemy("runner",false,0.0,true,position)
	enemy.room_enemy = group
	enemy.resident_index = enemy.uid
	enemy.emerging = .22
	enemy.hp = 48.0
	enemy.max_hp = 48.0
	enemy.damage = 8.0
	if r.combat_overhaul: r._apply_combat_resident(enemy, "runner", {})
	if group == "v5_queen_brood": enemy.boss_brood = true
	return enemy
