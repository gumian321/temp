extends "res://scripts/open_mine/mine_act1_run.gd"

const DeepChapter = preload("res://scripts/open_mine/mine_p3_chapter.gd")
const DeepWork = preload("res://scripts/open_mine/mine_p3_work.gd")
const Runes = preload("res://scripts/open_mine/mine_runes.gd")

var rune_kills := {}
var codex := {}
var rune_breach_until := 0.0
var pillar_shock_at := -INF

func open_mine(source, saved: Dictionary = {}, _v5_m1 := false, _v5_m2 := false, _v5_m3 := false):
	var profile: Dictionary = saved.get("p1",{})
	rune_kills = profile.get("rune_kills",{}).duplicate()
	codex = profile.get("codex",{}).duplicate()
	super.open_mine(source,saved)
	var state_data: Dictionary = saved.get("districts",{}).get(district,{}).get("player_state",{})
	rune_breach_until = elapsed + state_data.get("combat_status",{}).get("rune_breach",0.0)

func save_edition() -> String:
	return "act1_p3"

func link_recipes() -> Array:
	return M1_LINKS + RIFT_LINKS if district >= 3 or districts.has(3) else M1_LINKS

func _make_chapter(local: Dictionary, profile: Dictionary) -> Chapter:
	var model := DeepChapter.new(self,local,profile)
	cave.ancient_gate_breached.connect(model.ancient_gate_opened)
	return model

func _make_work() -> Work:
	return DeepWork.new(self)

func travel() -> Dictionary:
	if district == 0: return super.travel()
	if district in [1,2] and chapter.finish_shaft(): return _lift_to(district+1)
	return {}

func _lift_to(index: int) -> Dictionary:
	chapter.encounters.on_departure()
	return super._lift_to(index)

func launch_mutation() -> Dictionary:
	if not at_camp() or not unlocked_floor(4): return {}
	if district != 4: return _lift_to(4)
	if not chapter.stage_cleared(): return {}
	var saved := snapshot().duplicate(true)
	var player: Dictionary = saved.districts[4].player_state
	var pouch: int = chapter.carried
	var seed := (randi() & 0x7fffffff)
	if seed == cave.layout_seed: seed = (seed+1) & 0x7fffffff
	player.elapsed = 0.0
	player.position = Vector2.ZERO
	player.body_history = PackedVector2Array()
	player.cooldowns = {"dash":0.0,"sonar":0.0}
	player.combat_status = {}
	saved.districts[4] = {"layout_seed":seed,"exploration":{"carried":pouch},"player_state":player}
	saved.layout_seed = seed
	saved.elapsed = 0.0
	saved.pos = Vector2.ZERO
	saved.erase("history")
	return saved

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	saved.p1.rune_kills = rune_kills.duplicate()
	saved.p1.codex = codex.duplicate()
	return saved

func _player_state() -> Dictionary:
	var saved := super._player_state()
	saved.combat_status.rune_breach = maxf(0.0,rune_breach_until-elapsed)
	return saved

func note_codex(id: String):
	if codex.has(id): return
	codex[id] = true
	checkpoint_due = true

func reward_once(id: String, xp_amount: int, points := 0) -> bool:
	if district == 4 and id.begins_with("room:"):
		id += ":%d" % cave.layout_seed
	return super.reward_once(id,xp_amount,points)

func _update_mine_objectives():
	chapter.tick_field()

func _record_kill(enemy: Dictionary):
	if enemy.get("mine_boss",false):
		chapter.encounters.boss_defeated(enemy)
		return
	if enemy.has("room_enemy"):
		var key: String = enemy.get("species","")
		if not key.is_empty(): note_codex("creature:" + key)
	super._record_kill(enemy)

func _register_organs_in_codex():
	for part: Dictionary in body.parts.slice(1): note_codex("weapon:" + part.id)

func _after_mine_loaded():
	super._after_mine_loaded()
	_register_organs_in_codex()

func _collect_copper(amount: int):
	super._collect_copper(amount)
	if district == 2: chapter.note_collapse_ore()

func on_cargo_delivered():
	chapter.refresh_goals("晶心 ×3 · 三阶昼光桩 · 24 铜")

func mine_charge_collided(actor: Dictionary, hit: Dictionary):
	if actor.get("mine_boss",false):
		cave.crack_charge_wall(hit,actor.charge_dir,enemy_footprint(actor))
		chapter.encounters.boss_vulnerability(actor,3.1,hit.position)
	else:
		super.mine_charge_collided(actor,hit)

func lock_hint() -> Dictionary:
	var result := super.lock_hint()
	if not result.is_empty():
		if result.title == "塌方铁闸":
			result.detail = chapter.detail_for(cave.site_by_id("blast_gate"))
		return result
	if district >= 2 and chapter.excavation_lock_ahead() == CompactLand.ExcavationLock.DEEP_CRYSTAL:
		return {"title":"深层晶壁","detail":"浅晶洞的晶心可在营地解锁二级溶酸。"}
	if district == 2 and cave.collapse_sealed:
		var face: Dictionary = cave.wall_hit(pos,pos+facing*18.0,body.collision_radius(0))
		if not face.is_empty() and cave._collapsed_at(cave.cell_center(face.cell)):
			return {"title":"塌封的晶窖","detail":"已挖的铜矿随你撤离。"}
	return {}

func can_refit() -> bool:
	return state == "paused" and at_board() and chapter.milestones.has("ultimate_fusion")

func fuse_edge(recipe: String, first: int, second: int, main: int) -> bool:
	if not super.fuse_edge(recipe,first,second,main): return false
	note_codex("weapon:" + Catalog.LINKS[recipe].fusion)
	return true

func drop_rune(id: String, at: Vector2):
	if not Runes.DATA.has(id): return
	var spot: Vector2 = cave.safe_position(at,8.0) if cave.wall_blocked(at,8.0) else at
	finds.append({"kind":"rune","rune_id":id,"pos":spot})
	checkpoint_due = true

func _collect_finds():
	for index in range(finds.size()-1,-1,-1):
		var item: Dictionary = finds[index]
		if item.kind != "rune" or pos.distance_squared_to(item.pos) > 68.0**2 or not line_clear(pos,item.pos): continue
		var id: String = item.rune_id
		rune_inventory[id] = int(rune_inventory.get(id,0))+1
		note_codex("rune:" + id)
		finds.remove_at(index)
		announce("拾到%s · 按 E 镶嵌",3.4,[Runes.DATA[id].title])
		checkpoint_due = true
	super._collect_finds()

func rune_of(part: Dictionary) -> String:
	return sockets.get(part.get("item_uid",-1),"")

func can_equip_rune(part: Dictionary, id: String) -> bool:
	return (state == "paused" and not part.is_empty() and part.hp > 0.0 and Runes.DATA.has(id)
		and rune_inventory.get(id,0) > 0 and rune_of(part) != id)

func equip_rune(item_uid: int, id: String) -> bool:
	var part := part_with_uid(item_uid)
	if not can_equip_rune(part,id): return false
	release_socket(item_uid)
	sockets[item_uid] = id
	part.mine_light_bonus = 160.0 if id == "tail_lamp" else 0.0
	rune_inventory[id] -= 1
	if rune_inventory[id] == 0: rune_inventory.erase(id)
	note_codex("rune:" + id)
	checkpoint_due = true
	return true

func release_socket(item_uid: int):
	super.release_socket(item_uid)
	rune_kills.erase(item_uid)
	var part := part_with_uid(item_uid)
	if not part.is_empty(): part.erase("mine_light_bonus")

func _sync_attached_organs():
	super._sync_attached_organs()
	for part: Dictionary in body.parts.slice(1):
		part.mine_light_bonus = 160.0 if rune_of(part) == "tail_lamp" else 0.0

func _on_excavation(source: String, opened: Array[Dictionary]):
	super._on_excavation(source,opened)
	if source in ["bite","blast"] and not opened.is_empty():
		rune_breach_until = elapsed+3.0
		chapter.note_boss_breach(opened)

func _rune_cadence(part: Dictionary) -> float:
	return .60 if elapsed < rune_breach_until and rune_of(part) == "breach_fire" else 0.0

func _rune_damage(part: Dictionary, enemy: Dictionary) -> float:
	match rune_of(part):
		"ore_overload": return .09*mini(5,floori(chapter.carried/10.0))
		"low_fury": return .50 if stamina_ratio() <= .35 else 0.0
		"armor_break":
			return .30 if enemy.kind in ["boss","guard"] or enemy.get("frontal_armor",false) else 0.0
	return 0.0

func _attack_crit_chance(base: float, source: String) -> float:
	return super._attack_crit_chance(base+(.20 if rune_of(casting_part) == "tail_lamp" else 0.0),source)

func _rune_preview_multiplier(part: Dictionary) -> float:
	return 1.20 if rune_of(part) == "tail_lamp" else 1.0

func _rune_merge_notes(part: Dictionary, donor: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	var keep := rune_of(part)
	var returned := rune_of(donor)
	if not keep.is_empty(): notes.append("主件保留%s" % Runes.DATA[keep].title)
	if not returned.is_empty(): notes.append("副件%s退回晶石库存" % Runes.DATA[returned].title)
	return notes

func _attack_landed(enemy: Dictionary, damage: float, source: String, family: String):
	super._attack_landed(enemy,damage,source,family)
	if damage <= 0.0: return
	var id: int = casting_part.get("item_uid",-1)
	if apply_rune_kill(enemy,id if family != "dot" else enemy.get("rune_status_owner",id)): return
	if id > 0 and enemy.hp > 0.0 and family in ["plague","blade"]:
		enemy.rune_status_owner = id

func apply_rune_kill(enemy: Dictionary, item_uid: int) -> bool:
	if enemy.hp > 0.0 or enemy.kind == "nest": return false
	if sockets.get(item_uid) != "life_siphon": return false
	var kills: int = int(rune_kills.get(item_uid,0))+1
	rune_kills[item_uid] = kills % 3
	if kills == 3: recover_stamina(2.0)
	return true
