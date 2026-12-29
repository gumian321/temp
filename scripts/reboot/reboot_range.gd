extends "res://scripts/reboot/reboot_run.gd"
## 试招使用正式武器、右键招式、动作与伤害结算。独立矿室不发放战役战利品，也不绑定存档。
const EVOLVED := Catalog.MAX_WEAPON_LEVEL + 1
const FORMATIONS := ["虫潮", "列阵", "重甲", "克制"]
const TOUR_SECONDS := 5.0

class Room extends Terrain:
	func _build_layout(_which: int):
		bounds = Rect2(-1120, -800, 2240, 1600)
		_add_room(Vector2.ZERO, Vector2(442, 307))

	# 让长队伍沿宽弧展开，末节不会像战役入口的螺旋那样绕回头部。
	func initial_trail(origin: Vector2, forward: Vector2) -> Array[Vector2]:
		const NECK := 145.0
		const RADIUS := 85.0
		var trail: Array[Vector2] = []
		var side := forward.rotated(PI * 0.5)
		for i in 181:
			var d := i * 4.0
			var angle := clampf((d - NECK) / RADIUS, 0.0, PI)
			var x := -minf(d, NECK) - RADIUS * sin(angle) + maxf(0.0, d - NECK - PI * RADIUS)
			trail.append(origin + forward * x + side * RADIUS * (1.0 - cos(angle)))
		return trail

	# 保留墙面，反弹轨迹可以反复观察。
	func can_excavate(_cell: Vector2i) -> bool:
		return false
	func carve_circle(_center: Vector2, _radius: float, _source := "blast", _hard := false) -> int:
		return 0

class Targets extends Enemies:
	func _step_normal_enemy(e: Dictionary, dt: float, run):
		if e.get("fixed", false):
			e.angle = Vector2(e.pos).angle_to_point(run.centipede.head)
			return
		super._step_normal_enemy(e, dt, run)

var ids := Catalog.WEAPONS.keys()
var weapon_index := 0
var stage := Catalog.MAX_WEAPON_LEVEL
var active_stage := 1
var formation := 0
var passive_id := ""
var passive_level := 1
var touring := false
var speed := 1.0
var next_wave := 0.0
var wave := 0
var hits := 0
var damage := 0.0
var show_damage := false
var loadout: Array[Dictionary] = []
var combining := false
var slot := 0

func _init():
	cave = Room.new(4709)
	cave.bite_paused = true
	centipede = Centipede.new()
	weapons = Weapons.new()
	enemy_mgr = Targets.new()
	merchant_present = false
	active = true
	reset_preview()

# 搭配只记录选择，不把冷却、轨迹或召唤物引用带进下一次重放。
static func piece(id: String, rank: int) -> Dictionary:
	var info := Catalog.weapon_info(id)
	return {"id": id, "family": info.family, "level": mini(rank, Catalog.MAX_WEAPON_LEVEL),
		"evolved": info.evolve_id if rank == EVOLVED else ""}

func edit_pieces() -> Array[Dictionary]:
	if not loadout.is_empty():
		return loadout.duplicate(true)
	var initial: Array[Dictionary] = [piece(ids[weapon_index], stage)]
	return initial

func apply_loadout(pieces: Array[Dictionary], selected: int) -> bool:
	if pieces.is_empty() or pieces.size() > Catalog.MAX_SEGMENTS:
		return false
	loadout = pieces.duplicate(true)
	slot = clampi(selected, 0, loadout.size() - 1)
	combining = true
	touring = false
	return true

func reset_preview():
	var pieces: Array[Dictionary] = [piece(ids[weapon_index], stage)]
	if combining:
		pieces = loadout
	centipede.setup(Vector2.ZERO, pieces[0].id, {}, cave)
	if not passive_id.is_empty():
		for _i in passive_level:
			centipede.add_passive(passive_id)
	for i in pieces.size():
		var item := pieces[i]
		if i > 0:
			centipede.segments.append(centipede._new_segment(item.id))
		var seg := centipede.segments[i]
		seg.level = item.level
		centipede.active_ranks[seg.id] = active_stage
		if item.evolved != "":
			var catalyst: String = Catalog.weapon_info(item.id).evolve_passive
			if not centipede.passives.has(catalyst):
				centipede.add_passive(catalyst)
			centipede.evolve_segment(i)
		seg.cooldown = 0.12
	if pieces.size() > 1:
		centipede.settle_at_entrance()
	centipede.coil_charge = centipede.coil_max
	actives.reset()
	actives.selected_id = pieces[slot if combining else 0].id
	hitstop_timer = 0.0
	last_attack_origin = Vector2.INF
	weapons.clear()
	enemy_mgr.clear()
	# 禁用战役波次和限时首领，靶子只由下方阵型逻辑补充。
	enemy_mgr.boss_defeated = true
	floaters.clear()
	sonar_waves.clear()
	gems.clear()
	xp = 0
	announcement = ""
	announcement_timer = 0.0
	paused = false
	elapsed = 0.0
	kills = 0
	hits = 0
	damage = 0.0
	wave = 0
	_spawn_wave()

func _spawn_wave():
	var multi := centipede.segments.size() > 1
	var close_range := centipede.segments.any(func(seg): return seg.id in ["acid_trail", "arc_orb", "pincer_cleave"])
	match formation:
		0:
			for i in 10:
				var a := TAU * float(i) / 10.0 + float(wave) * 0.41
				var p := Vector2(cos(a) * 288.0, sin(a) * 210.0)
				if wave == 0 and i == 5:
					p = Vector2(-120, -80) if multi else Vector2(-120, 0)
				enemy_mgr.spawn_enemy("nail_crawler" if i % 4 == 0 else "shard_larva", p, 1.8)
		1:
			# 保留存活靶的生命和异常状态，只补空位。短程武器的第一列贴近武器节。
			var scale_hp := 12.0 * centipede.segments.size()
			var occupied := {}
			for e in enemy_mgr.enemies:
				occupied[e.pos] = true
			for col in 4:
				for row in 3:
					var p := Vector2(90 + col * 85, (row - 1) * 83)
					if close_range and col == 0:
						if multi:
							p = [Vector2(-157, -83), Vector2(-115, 85), Vector2(0, 85)][row]
						else:
							p = [Vector2(-60, -78), Vector2(-135, 0), Vector2(-60, 78)][row]
					if not occupied.has(p):
						enemy_mgr.spawn_enemy("shard_larva", p, scale_hp, {"fixed":true})
		2:
			var p := Vector2(130, 0)
			if close_range:
				p = Vector2(-108, 85) if multi else Vector2(-60, -85)
			enemy_mgr.spawn_enemy("ram_colossus", p, 16.0, {"fixed":true, "angle":p.angle_to_point(centipede.head)})
		3:
			var occupied := {}
			for e in enemy_mgr.enemies:
				occupied[e.pos] = true
			for col in 4:
				var kind: String = ["ember_shell","dew_slime","spore_colony","nail_crawler"][col]
				for row in 3:
					var p := Vector2(76 + col * 82, (row - 1) * 93)
					if row == 1 and col == 0:
						p = Vector2(-70, -83)
					if not occupied.has(p):
						enemy_mgr.spawn_enemy(kind, p, 5.0 * centipede.segments.size(), {"fixed":true})
	next_wave = 1.65
	wave += 1

func step(dt: float, intent: Vector2):
	if paused:
		return
	super.step(dt, intent)
	next_wave -= dt
	var count := enemy_mgr.enemies.size()
	var refill := (formation == 0 and count <= 13) or (formation in [1,3] and count < 12)
	if count == 0 or (next_wave <= 0.0 and refill):
		_spawn_wave()
	if not centipede.is_coiling():
		centipede.coil_charge = centipede.coil_max
	if not centipede.is_dashing():
		centipede.dash_charges = centipede.dash_max_charges

func damage_enemy(e: Dictionary, amount: float, source := "", knockback := 0.0, armor_mult := 1.0, show_number := true, is_active_skill := false) -> bool:
	var before := float(e.hp)
	var died := super.damage_enemy(e, amount, source, 0.0 if e.get("fixed", false) else knockback, armor_mult, show_damage and show_number, is_active_skill)
	if before > 0.0 and float(e.hp) < before:
		if source not in ["venom_dot", "burn_dot"]:
			hits += 1
		damage += before - maxf(0.0, e.hp)
	return died

func _on_enemy_died(e: Dictionary):
	kills += 1
	enemy_mgr.on_enemy_killed(e, self)
	if centipede.passives.has("magnet_feelers"):
		spawn_gem(e.pos, 1)

func add_floater(pos: Vector2, text: String, color: Color, player_feedback := false):
	if not show_damage:
		return
	super.add_floater(pos, text, color, player_feedback)

func hit_player(_amount: float, _from: Vector2, _source := "other"):
	pass

func gain_xp(amount: float):
	# 拾晶触须仍能吸附并计数，不弹升级选牌。
	xp += amount
