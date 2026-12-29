extends "res://scripts/open_mine/mine_p1_run.gd"

const Stages = preload("res://scripts/open_mine/mine_stages.gd")
const Act1Land = preload("res://scripts/open_mine/mine_act1_terrain.gd")
const Act1Chapter = preload("res://scripts/open_mine/mine_act1_chapter.gd")
const Act1Work = preload("res://scripts/open_mine/mine_act1_work.gd")

var shell_spark_at := 0.0
var _act_rank_cap := 4

func open_mine(source, saved: Dictionary = {}, _v5_m1 := false, _v5_m2 := false, _v5_m3 := false):
	var index: int = saved.get("district",0)
	var spec := Stages.stage(index)
	_act_rank_cap = _mine_weapon_cap(spec,saved)
	super.open_mine(source,saved)

func max_combat_rank() -> int:
	return _act_rank_cap

func _mine_weapon_cap(spec: Dictionary, _saved: Dictionary) -> int:
	return Stages.ACT_CAPS[spec.act]

func _make_compact_terrain(seed_hint: int, floor_index: int, _chapters: bool) -> CompactLand:
	return Act1Land.new(seed_hint, floor_index, combat_overhaul)

func _make_chapter(local: Dictionary, profile: Dictionary) -> Chapter:
	var model := Act1Chapter.new(self,local,profile)
	cave.ancient_gate_breached.connect(model.ancient_gate_opened)
	return model

func _make_work() -> Work:
	return Act1Work.new(self)

func _after_mine_loaded():
	chapter.restore_field()

func stage_id() -> String:
	return cave.spec.id

func mine_title() -> String:
	return ExpeditionText.text(cave.spec.title)

func mine_lamp_radius() -> float:
	return cave.spec.get("beacon_reach",620.0)

func _rewards_room_discovery(site: Dictionary) -> bool:
	return site.get("discover",false)

func _habitat_enabled(habitat: Dictionary) -> bool:
	if not super._habitat_enabled(habitat): return false
	var gate: String = habitat.get("requires_gate","")
	var objective: String = habitat.get("requires_objective","")
	return (gate.is_empty() or cave.open_gates.has(gate)) and (objective.is_empty() or objective_received(objective))

func _configure_resident(enemy: Dictionary, habitat: Dictionary, prior: Dictionary):
	var scale: Dictionary = cave.spec.get("legacy_enemy_scale", cave.spec.enemy_scale)
	var hp_seed: float = enemy.max_hp
	if district > 0: hp_seed /= 1.45
	enemy.max_hp = hp_seed * scale.hp
	enemy.damage *= scale.dmg
	if enemy.kind == "guard":
		enemy.mine_post = habitat.pos
		enemy.rig_raider = false
	if habitat.id == "acid_warden" and enemy.kind == "elite":
		_assign_first_room_skill(enemy,"stone_charge")
		enemy.merge({"max_hp":455.0,"damage":18.0,"speed":111.0,"radius":32.0,
			"charge_damage":25.0,"charge_speed":610.0,"charge_windup":1.1,"charge_recovery":1.3,
			"title":"酸甲巨虫","species":"beetle","acid_bearer":true,"acid_ready":elapsed+.85,
			"mine_post":habitat.pos,"rig_raider":false,"frontal_armor":true,"front_damage_factor":.52},true)
	enemy.hp = minf(enemy.max_hp,prior.get("hp",enemy.max_hp))

func _enemy_drops_allowed(enemy: Dictionary) -> bool:
	return not enemy.has("act1_ironback") and super._enemy_drops_allowed(enemy)

func _record_kill(enemy: Dictionary):
	if enemy.has("act1_ironback"):
		chapter.ironback_killed(enemy)
		return
	super._record_kill(enemy)
	if enemy.get("room_enemy") == "acid_warden" and enemy.kind == "elite": chapter.defeat_warden()

func mine_charge_collided(actor: Dictionary, hit: Dictionary):
	if actor.get("mine_breach",false):
		cave.breach_ancient_gate(hit,"ironback",enemy_footprint(actor))

func _update_mine_objectives():
	chapter.tick_ironback()

func _update_local_state(collect_finds := true):
	super._update_local_state(collect_finds)
	if not combat_overhaul or district != 1 or chapter.acid_level > 0 or chapter.events.has("white_shell_seen"):
		return
	if pos.distance_squared_to(cave.spec.white_shell_approach) > Land.SIGHT_RADIUS ** 2: return
	var east := Vector2(pos).direction_to(cave.rail_points[-1])
	for direction: Vector2 in [Vector2.RIGHT, east]:
		var face: Dictionary = cave.wall_hit(pos, pos + direction * Land.SIGHT_RADIUS)
		if not face.is_empty() and cave.excavation_lock(face.cell) == CompactLand.ExcavationLock.WHITE_SHELL:
			chapter.discover_white_shell()
			return

func _move_body(dt: float, axis: Vector2):
	super._move_body(dt,axis)
	if district != 1 or chapter.acid_level > 0 or axis.is_zero_approx() or elapsed < shell_spark_at: return
	if chapter.excavation_lock_ahead() != CompactLand.ExcavationLock.WHITE_SHELL: return
	shell_spark_at = elapsed+.33
	emit_fx("impact",pos+facing*body.collision_radius(0),Vector2.ZERO,23.0,Color("#ffd0a0"),.19)
	chapter.discover_white_shell()

func lock_hint() -> Dictionary:
	var face: Dictionary = cave.wall_hit(pos,pos+facing*18.0,body.collision_radius(0))
	if face.is_empty(): return {}
	var structure: Dictionary = cave.locked_gate_at(face.cell)
	if not structure.is_empty(): return {"title":structure.title,"detail":structure.hint}
	if district == 1 and cave.excavation_lock(face.cell) == CompactLand.ExcavationLock.WHITE_SHELL:
		var detail: String = chapter.lead().detail if combat_overhaul else "需要一级溶酸。顺营地西侧的绿色酸痕找酸甲虫巢。"
		return {"title":"白壳硬岩","detail":detail}
	return {}

func on_mine_deposit(amount: int):
	if not chapter.refresh_goals(ExpeditionText.text("+%d 铜入库") % amount):
		show_handoff("卸矿入库", ExpeditionText.text("+%d 铜") % amount)

func travel() -> Dictionary:
	if not chapter.finish_shaft(): return {}
	if district == 1: return {}
	return _lift_to(1)

func unlocked_floor(index: int) -> bool:
	if index == 0: return true
	var ids := Stages.ids(save_edition())
	return index > 0 and index < ids.size() and chapter.milestones.has("unlocked:" + ids[index])

func select_floor(index: int) -> Dictionary:
	if not Stages.playable(index,save_edition()) or index == district or not at_camp() or not unlocked_floor(index): return {}
	return _lift_to(index)

func _lift_to(index: int) -> Dictionary:
	var next := _travel_to(index, Land.CAMP)
	var local: Dictionary = next.districts[index]
	local.layout_seed = local.get("layout_seed",hash(Vector2i(cave.layout_seed,index)) & 0x7fffffff)
	next.layout_seed = local.layout_seed
	return next

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	saved.edition = save_edition()
	saved.districts[district].layout_seed = cave.layout_seed
	saved.districts[district].layout_version = cave.spec.layout_version
	return saved

func save_edition() -> String:
	return "act1"
