extends "res://scripts/open_mine/mine_p3_run.gd"

const Act2 = preload("res://scripts/open_mine/mine_act2_stages.gd")
const Act2Chapter = preload("res://scripts/open_mine/mine_p4_chapter.gd")
const Act2Work = preload("res://scripts/open_mine/mine_p4_work.gd")
const Armory = preload("res://scripts/open_mine/mine_armory.gd")
const FORMS := ["centipede","spider"]

var form_id := "centipede"
var armory := Armory.new()
var hazards_ready := 0.0

func open_mine(source, saved: Dictionary = {}, _v5_m1 := false, _v5_m2 := false, _v5_m3 := false):
	form_id = saved.get("character_id","centipede")
	armory = Armory.new(saved.get("armory",{}))
	bag.merge({"venom_gland":0,"iron_marrow":0,"overclock_core":0},true)
	super.open_mine(source,saved)

func save_edition() -> String:
	return "act1_p4"

func _mine_weapon_cap(spec: Dictionary, saved: Dictionary) -> int:
	return Stages.rank_cap(save_edition(),saved.get("chapter",{}).get("milestones",{}),spec.act)

func _make_mine_body(source) -> Body:
	var next := PlaytestBody.new(form_id,cave,source)
	next.organ_health_scale = 1.0 + .25 * talents.rank("tough_links")
	next.preserve_spider_fragments = true
	return next

func _restore_mine_organ(part: Dictionary):
	super._restore_mine_organ(part)
	if part.has("integrity") and body.parts.back().get("item_uid") == part.get("item_uid"):
		body.parts.back().hp = body.parts.back().max_hp * part.integrity

func _save_fragment(part: Dictionary) -> Dictionary:
	return super._save_fragment(part).merged({"mount":part.segment})

func _make_chapter(local: Dictionary, profile: Dictionary) -> Chapter:
	var model := Act2Chapter.new(self,local,profile)
	cave.ancient_gate_breached.connect(model.ancient_gate_opened)
	return model

func _make_work() -> Work:
	return Act2Work.new(self)

func _after_mine_loaded():
	super._after_mine_loaded()
	if cave.spec.act == 2 and not chapter.milestones.has("act2_armory"):
		chapter.open_armory()
		refresh_links()

func link_recipes() -> Array:
	var inherited := super.link_recipes()
	if chapter == null or not chapter.milestones.has("act2_armory"): return inherited
	return inherited + Catalog.MINE_ACT2_LINKS

func role_for(part: Dictionary, parts: Array) -> String:
	if form_id != "spider": return super.role_for(part,parts)
	if part not in parts: return ""
	var leg: int = body.spider_leg_for_mount(part.segment)
	var depth: int = body.spider_depth_for_mount(part.segment)
	if depth == 0: return "vanguard"
	for other: Dictionary in parts:
		if body.spider_leg_for_mount(other.segment) == leg and int(other.segment) > int(part.segment):
			return "resonance"
	return "tail"

func rank_damage_multiplier(rank: int) -> float:
	return Act2Chapter.OVERCLOCK_MULTIPLIER if rank == 5 else super.rank_damage_multiplier(rank)

func combined_organ_rank(first: int, second: int) -> int:
	# Five requires an overclock core, including after returning to a copper floor.
	if first + second > Stages.ACT_CAPS[1]: return 0
	return super.combined_organ_rank(first,second)

func merge_rank_error() -> String:
	if weapon_level_cap == 5: return "相加合并最高四阶，五阶需在营地超频。"
	return super.merge_rank_error()

func travel() -> Dictionary:
	if cave.spec.act < 2: return super.travel()
	if not chapter.finish_shaft(): return {}
	return _lift_to(Stages.ids(save_edition()).find(cave.spec.next_stage))

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	saved.character_id = form_id
	saved.unlocked_forms = FORMS if chapter.milestones.has("act2_armory") else ["centipede"]
	saved.armory = armory.snapshot()
	return saved

func can_use_armory() -> bool:
	return chapter.milestones.has("act2_armory") and state == "paused" and at_camp()

func _site_exposed(site: Dictionary) -> bool:
	return cave.spec.act != 2 or site.kind != "molt" or chapter.molt_unsealed(site)

func is_looted(site: Dictionary) -> bool:
	if site.kind == "seam": return chapter.events.get(site.id,{}).has("sample")
	return super.is_looted(site)

func _configure_resident(enemy: Dictionary, habitat: Dictionary, prior: Dictionary):
	super._configure_resident(enemy,habitat,prior)
	if cave.spec.act != 2: return
	match habitat.get("kind",""):
		"magma_lord":
			if enemy.kind != "elite": return
			_assign_first_room_skill(enemy,"stone_charge")
			enemy.merge({"max_hp":Act2.ELITE_HP,"damage":25.0,"speed":118.0,"radius":37.0,
				"element":"fire","title":"熔岩领主","species":"beetle","charge_damage":31.0,
				"charge_speed":685.0,"charge_windup":1.12,"charge_recovery":1.65,"wall_recovery":2.3,
				"mine_post":habitat.pos,"rig_raider":false,"frontal_armor":true,"front_damage_factor":.48,
				"molten_lord":true},true)
		_:
			if cave.spec.theme == "venom": enemy.element = "water"
			elif enemy.kind in ["guard","elite"]: enemy.element = "earth"
	enemy.hp = minf(enemy.max_hp,prior.get("hp",enemy.max_hp))

func _record_kill(enemy: Dictionary):
	super._record_kill(enemy)
	if enemy.get("molten_lord",false): chapter.defeat_molten_lord(enemy.pos)

func _update_director(dt: float):
	super._update_director(dt)
	if cave.spec.act != 2 or elapsed < hazards_ready: return
	hazards_ready = elapsed + .48
	for hazard: Dictionary in cave.spec.get("hazards",[]):
		if pos.distance_squared_to(hazard.pos) > float(hazard.radius)**2 or not line_clear(pos,hazard.pos): continue
		var strength: float = chapter.hazard_strength(hazard)
		if strength <= 0.0: continue
		hurt(float(hazard.dps)*.48*strength,hazard.pos)
		stamina = maxf(0.0,stamina - 1.5*strength)

func _update_nests(dt: float):
	if cave.spec.get("boss_kind",-1) == 2:
		for i in range(nests.size()-1,-1,-1):
			var sac: Dictionary = nests[i]
			if not sac.has("mine_sac") or sac.hp > 0.0: continue
			chapter.encounters.sac_broken(sac)
			nests.remove_at(i)
	super._update_nests(dt)

func lock_hint() -> Dictionary:
	if cave.spec.act == 2 and chapter.acid_level < 3:
		var face: Dictionary = cave.wall_hit(pos,pos+facing*18.0,body.collision_radius(0))
		if not face.is_empty() and cave.rock_tier(face.cell) == 3 and cave.locked_gate_at(face.cell).is_empty():
			return {"title":"三级玄武岩","detail":"开采孢雾地缝的毒晶，在营地升级三级溶酸／热能。"}
	return super.lock_hint()
