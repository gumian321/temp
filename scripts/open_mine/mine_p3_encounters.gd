extends "res://scripts/open_mine/mine_v5_encounters.gd"

func _boss_kind() -> int:
	return r.cave.spec.get("boss_kind",0)

func _boss_unsealed() -> bool:
	return (r.cave.open_gates.has(r.cave.spec.get("boss_unlock_gate",""))
		and chapters.events.has("boss_breach"))

func _boss_health(kind: int) -> float:
	var health: float = CombatProfile.NAMED_HP[r.cave.spec.boss_site] if r.combat_overhaul else r.cave.spec.boss_health
	return _pillar_health(health, kind)

func _legacy_boss_health(kind: int) -> float:
	return _pillar_health(r.cave.spec.boss_health, kind)

func _pillar_health(health: float, kind: int) -> float:
	return roundf(health*(1.0-.12*chapters.pillar_count())) if kind == 1 else health

func _start_boss():
	super._start_boss()
	r.boss.title = r.cave.den_site().title
	if _boss_kind() == 1: r.boss.mine_egg_count = maxi(1,2-chapters.pillar_count())
	r.note_codex("boss:" + r.cave.spec.boss_site)
	r.checkpoint_due = true

func defeated() -> bool:
	return chapters.events.get(r.cave.spec.get("boss_site",""),{}).get("phase") == "defeated"

func boss_defeated(actor: Dictionary):
	if defeated(): return
	chapters.finish_boss(actor)

func boss_vulnerability(actor: Dictionary, duration: float, location: Vector2, _force_reward := false):
	super.boss_vulnerability(actor,duration,location,true)
	r.checkpoint_due = true

func weaken_queen():
	var boss: Dictionary = r.boss
	if boss.is_empty() or boss.boss_kind != 1 or boss.hp <= 0.0: return
	var fraction: float = boss.hp / boss.max_hp
	boss.max_hp = _boss_health(1)
	boss.hp = boss.max_hp * fraction
	boss.mine_egg_count = maxi(1,2-chapters.pillar_count())

func _finish_drill(site: Dictionary, first: bool):
	chapters.carried += 32 if first else 18
	if first:
		r.cave.open_drill_shortcut(site)
		r.finds.append({"kind":"lance","rank":2,"pos":site.pos})
		r.emit_fx("burst",site.shortcut[-1],Vector2.ZERO,116.0,Color("#ffd695"),.72)
		r.complete_objective("drill_first","守住失落钻机","捷径已炸通 · 二阶骨矛",55)
	else:
		r.show_handoff("钻机再次采铜","+18 铜")
	r.checkpoint_due = true

func deliver_cargo(site: Dictionary) -> bool:
	if not super.deliver_cargo(site): return false
	chapters.open_stage_gate("queen_gate","shipment")
	r.checkpoint_due = true
	return true

func on_death():
	on_departure()

func _cluster_stage() -> bool:
	return r.district == 3

func _cluster_site(site: Dictionary) -> bool:
	return site.get("cluster",false)

func tick_clusters():
	chapters.tick_pillars()
	super.tick_clusters()
