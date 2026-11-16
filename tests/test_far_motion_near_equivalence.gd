extends "res://tests/test_enemy_core_frame.gd"
func execute():
	var references:Array=[];var differences:Array=[];var total=0;var far_stats={}
	for terrain_enabled in [false,true]:
		references.clear()
		for optimized in [false,true]:
			preload("res://scripts/projectile_trails.gd").next_visual_id=0
			var db=DB.new();var body=Body.new(db);var battle=Battle.new(db,body)
			battle.use_far_motion=optimized
			if terrain_enabled:battle.terrain=NudgeWorld.new()
			battle.configure_motion_view(Vector2.ZERO,Vector2(1440,900),1.0)
			for part in body.parts:part.hp=1000000;part.max_hp=1000000
			for i in 8:
				var e=battle.spawn(db.pool["250"],Vector2(100+i*51,90+i*19))
				e.kind="AISwarmingUnit";e.components=[];e.unit={"canBeStunned":true};e.warp=0;e.hp=1000000;e.max_hp=1000000;e.guns=[gun(str(db.named("Core_Gun_Gatling").id),0)];e.stop_distance=0
			for tick in 120:
				var dt:float=[0.0,1.0/120,1.0/60,1.0/30,.009,.04][tick%6]
				battle.step(dt,Vector2(500,0),false,false)
				var state=snapshot(battle,body)
				if not optimized:references.append(state.duplicate(true))
				else:
					total+=1
					if state!=references[tick] and differences.size()<12:differences.append({"terrain":terrain_enabled,"tick":tick})
			if optimized:far_stats=battle.far_motion.stats()
	check(differences.is_empty(),"Visible/near motion, weapons, feedback, controls, collisions and gameplay RNG remain exactly equal")
	check(int(far_stats.get("skips",0))==0,"Near actors never enter deferred movement")
	var db=DB.new();var body=Body.new(db);var battle=Battle.new(db,body)
	battle.use_far_motion=true;battle.configure_motion_view(Vector2.ZERO,Vector2(1440,900),1.0)
	var e=battle.spawn(db.pool["250"],Vector2(6000,6000));e.kind="AISwarmingUnit";e.components=[];e.unit={"canBeStunned":true};e.warp=0;e.hp=1000000;e.max_hp=1000000;e.guns=[gun(str(db.named("Core_Gun_Gatling").id),10)];e.stop_distance=0
	var initial_age=float(e.age);var initial_cooldown=float(e.guns[0].cooldown)
	for tick in 30:battle.step(1.0/60,Vector2.ZERO,false,false)
	var stats=battle.far_motion.stats()
	check(int(stats.get("skips",0))>0,"A genuinely remote actor exercises deferred root movement")
	check(absf(float(e.age)-initial_age-.5)<1e-8 and absf(float(e.guns[0].cooldown)-initial_cooldown+.5)<1e-8,"Remote ages and gun cooldowns still advance on every ordinary tick")
	battle.far_motion.reset();body.parts[0].position=e.position
	for tick in 6:battle.step(1.0/60,Vector2.ZERO,false,false)
	check(int(battle.far_motion.stats().get("skips",0))==0,"An offscreen player hull expands the protected movement region")
	var passed=checks.all(func(c):return c.passed)
	print(JSON.stringify({"passed":passed,"checks":checks,"comparisons":total,"differences":differences,"remote":stats,"scope":"Exact near-field full-state/RNG comparison; remote movement cadence intentionally coarser while age/weapon clocks remain full-rate."}));quit(0 if passed else 1)
