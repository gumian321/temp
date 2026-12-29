extends "res://scripts/open_mine/mine_p3_encounters.gd"

const DRILL_HEALTH := 260.0
const SAC_HEALTH := [235.0,285.0,335.0]
const SAC_BREAK_TIME := 3.3

var sac_phase := 0
var _saved_sacs: Array = []
var _saved_clouds: Array = []

func _init(owner, chapter, local: Dictionary):
	super(owner,chapter,local)
	sac_phase = local.get("sac_phase",0)
	_saved_sacs = local.get("poison_sacs",[]).duplicate(true)
	_saved_clouds = local.get("witch_clouds",[]).duplicate(true)

func _witch() -> bool:
	return r.cave.spec.get("boss_kind",-1) == 2

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	if not _witch(): return saved
	saved.sac_phase = sac_phase
	saved.poison_sacs = r.nests.filter(func(sac): return sac.has("mine_sac") and sac.hp > 0.0).duplicate(true)
	for sac: Dictionary in saved.poison_sacs: sac.erase("damage_numbers")
	saved.witch_clouds = r.zones.filter(func(zone): return zone.get("boss_hazard") == "witch").duplicate(true)
	return saved

func restore():
	super.restore()
	if _witch() and not r.boss.is_empty():
		for sac: Dictionary in _saved_sacs:
			if r.combat_overhaul:
				sac.hp = CombatProfile.restored_hp(sac, float(SAC_HEALTH[clampi(sac_phase - 1, 0, 2)]), CombatProfile.WEAVER_SAC_HP)
				sac.max_hp = CombatProfile.WEAVER_SAC_HP
				sac.mine_sac_owner = r.boss.uid
				sac.mine_sac_phase = sac_phase
			r.uid += 1
			sac.uid = r.uid
			r.nests.append(sac)
		r.zones.append_array(_saved_clouds)
	_saved_sacs.clear()
	_saved_clouds.clear()

func _start_boss():
	super._start_boss()
	if not _witch(): return
	r.boss.merge({"grove_witch":true,"speed":114.0,"radius":55.0,"visual_extent":218.0,
		"attack_scale":.92,"damage":20.0},true)
	if r.combat_overhaul:
		var scale: Vector2 = r.mine_enemy_scale()
		r.boss.attack_scale *= scale.y
		r.boss.damage *= scale.y

func tick(dt: float):
	super.tick(dt)
	if not _witch() or r.boss.is_empty() or r.boss.hp <= 0.0: return
	if r.boss.phase > sac_phase: _raise_sacs(r.boss)

func _raise_sacs(actor: Dictionary):
	sac_phase = actor.phase
	r.nests = r.nests.filter(func(sac): return not sac.has("mine_sac"))
	var center: Vector2 = r.cave.den_site().pos
	var anchors := [Vector2(-226,-170),Vector2(225,165),Vector2(238,-158)]
	var count := mini(sac_phase+1,3)
	for i in count:
		var at: Vector2 = r.clip_to_cave(center,center+anchors[(i+sac_phase-1)%3],23.0)
		if r.cave.wall_blocked(at,23.0): at = r.cave.safe_position(at,23.0)
		var health: float = CombatProfile.WEAVER_SAC_HP if r.combat_overhaul else SAC_HEALTH[sac_phase-1]
		r.uid += 1
		var sac := {"uid":r.uid,"mine_sac":true,"kind":"nest","pos":at,"hp":health,"max_hp":health,
			"radius":26.0,"left":INF,"poison":0.0,"angle":float(i)*1.7}
		if r.combat_overhaul:
			sac.merge({"mine_sac_owner":actor.uid,"mine_sac_phase":sac_phase,"mine_sac_slot":i})
		r.nests.append(sac)
		r.emit_fx("ring",at,Vector2.ZERO,49.0,Color("#d5ec8f"),.65)
	r.checkpoint_due = true

func sac_broken(sac: Dictionary):
	if not _witch() or r.boss.is_empty() or r.boss.hp <= 0.0: return
	if r.combat_overhaul:
		if sac.get("mine_sac_owner") != r.boss.uid or sac.get("mine_sac_phase") != r.boss.phase or sac.get("mine_sac_settled",false):
			return
		sac.mine_sac_settled = true
		r.boss.charge = 0.0
	var at: Vector2 = sac.pos
	r.warnings = r.warnings.filter(func(warning): return warning.owner != r.boss.uid)
	r.boss.windup = 0.0
	r.boss.mine_vulnerable = maxf(r.boss.mine_vulnerable, SAC_BREAK_TIME)
	Boss.begin_recovery(r.boss,maxf(r.boss.recover, SAC_BREAK_TIME))
	r._boss_weakness_supply(at)
	r.emit_fx("burst",at,Vector2.ZERO,82.0,Color("#ddf298"),.70)
	r.emit_fx("armor_change",r.boss.pos,Vector2.ZERO,78.0,Color("#ddf298"),.60)
	r.announce("护毒囊破裂 · 疫巫进入破绽",2.2)
	r.checkpoint_due = true

func boss_defeated(actor: Dictionary):
	super.boss_defeated(actor)
	if not _witch(): return
	r.zones = r.zones.filter(func(zone): return zone.get("boss_hazard") != "witch")

func drill_action(site: Dictionary) -> String:
	if site.id == "root_drill" and not r.cave.open_gates.has(r.cave.spec.drill_gate): return ""
	return super.drill_action(site)

func start_drill(site: Dictionary) -> bool:
	if not super.start_drill(site): return false
	if site.id == "root_drill":
		drill.integrity = DRILL_HEALTH
		r.checkpoint_due = true
	return true

func _tick_drill(dt: float):
	if drill.id == "root_drill":
		var site: Dictionary = r.cave.site_by_id(drill.id)
		for enemy: Dictionary in r.enemies:
			if enemy.get("room_enemy") != "v5_drill" or enemy.hp <= 0.0: continue
			if Vector2(enemy.pos).distance_squared_to(site.pos) <= 65.0**2:
				var heavy: bool = enemy.kind == "guard" or enemy.get("mine_named","") == "root_elite"
				drill.integrity -= dt * (15.0 if heavy else 7.0)
		if drill.integrity <= 0.0:
			_remove_group("v5_drill")
			drill.clear()
			r.announce("钻机停摆 · 清场后可长按 F 重新启动",3.5)
			r.checkpoint_due = true
			return
	super._tick_drill(dt)

func _spawn_wave(wave: int):
	super._spawn_wave(wave)
	if drill.id != "root_drill" or r.combat_overhaul: return
	for enemy: Dictionary in r.enemies:
		if enemy.get("room_enemy") != "v5_drill" or int(enemy.resident_index) / 8 != wave: continue
		enemy.max_hp = 438.0 if enemy.kind == "guard" else 94.0
		enemy.hp = minf(enemy.max_hp,r.residents.get("v5_drill",{}).get(enemy.resident_index,{}).get("hp",enemy.max_hp))
		enemy.damage = 18
		enemy.title = "根甲守卫" if enemy.kind == "guard" else "毒窟猎虫"

func _finish_drill(site: Dictionary, first: bool):
	if site.id != "root_drill":
		super._finish_drill(site,first)
		return
	chapters.carried += 42 if first else 20
	if first:
		r.bag.crystal += 2
		r.cave.open_drill_shortcut(site)
		r.finds.append({"kind":"magma_lob","rank":3,"pos":site.pos})
		r.emit_fx("burst",site.shortcut[-1],Vector2.ZERO,116.0,Color("#ffd695"),.72)
		chapters.refresh_goals("三阶熔滴囊 · 42 铜 · 晶心 ×2")
	else:
		r.show_handoff("钻机再次采铜","+20 铜")
	r.checkpoint_due = true

func on_death():
	super.on_death()
	if drill.get("id") != "root_drill": return
	drill.clear()
	_remove_group("v5_drill")
