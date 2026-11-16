extends "res://tests/test_generated_combat_art.gd"
class CountedFX extends "res://scripts/weapon_fx.gd":
	var submitted:Array=[]
	func paint_effect(_canvas,effect:Dictionary,_zoom:float):submitted.append(effect)
func run():
	DirAccess.make_dir_recursive_absolute("res://artifacts/contact-feedback-20261030")
	var db=DB.new();var battle=Battle.new(db,Body.new(db));var fx=FX.new()
	for key in Feedback.PROFILES:
		battle.effects.clear();battle.viscous_contact_count=0
		var enemy=target_in(battle,Vector2(400,300));var projectile=shot(key,Vector2(360,300))
		battle.hit_enemy(enemy,projectile)
		var hit=battle.effects.filter(func(e):return e.kind=="hit")[0]
		var a=Probe.new();var before=hit.duplicate(true);fx.paint_effect(a,hit,.55)
		check(a.sources.size()>=5 and a.sources.all(func(source):return source!=null),"Small textured moving burst for every family: "+key)
		check(hit==before,"Painting does not mutate damage or contact state: "+key)
		hit.life=hit.fx_duration*.55;var b=Probe.new();fx.paint_effect(b,hit,.55)
		check(a.bounds!=b.bounds,"Fragments travel and fade after the projectile is gone: "+key)
	battle.effects.clear()
	var enemy=target_in(battle,Vector2(400,300));var projectile=shot("rocket",Vector2(360,300));var rng=battle.rng.state
	battle.hit_enemy(enemy,projectile)
	var hit=battle.effects.filter(func(e):return e.kind=="hit")[0]
	hit.life-=.03;hit.erase("fresh_contact");var life=hit.life
	battle.hit_enemy(enemy,projectile)
	var hits=battle.effects.filter(func(e):return e.kind=="hit")
	check(hits.size()==1 and is_equal_approx(hits[0].life,life),"Rapid same-volley hits never reset fragment animation to age zero")
	hits[0].life=hits[0].fx_duration-.1
	battle.hit_enemy(enemy,projectile)
	hits=battle.effects.filter(func(e):return e.kind=="hit")
	check(hits.size()==2 and hits[0].life<hits[1].life,"Sustained fire emits a fresh burst while the previous one completes")
	check(enemy.hp==9979 and battle.rng.state==rng,"All damage is retained without consuming gameplay RNG")
	var counted=CountedFX.new();counted.use_mine_batches=false
	var crowded:Array=[]
	for i in 200:crowded.append({"kind":"explosion","position":Vector2(400,300),"friendly":true})
	crowded.append(hits[1]);counted.paint(Probe.new(),{"effects":crowded,"special":{"mines":[],"black_holes":[]}},0,1)
	check(counted.submitted.has(hits[1]) and counted.submitted.size()==FX.MAX_TRANSIENTS,"Contact survives saturated explosion budget without raising the transient cap")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	FileAccess.open("res://artifacts/contact-feedback-20261030/logic.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size()}));quit(0 if report.passed else 1)
