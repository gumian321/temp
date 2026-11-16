extends "res://tests/test_enemy_core_frame.gd"
class HullBody extends RefCounted:
	var parts:Array=[]
	var radii:Array=[]
	func collision_radius(index:int)->float:return float(radii[index])
var contact_probes=0
var false_rejections:Array=[]

func original_contact(body,actor:Dictionary)->bool:
	for i in body.parts.size():
		if body.parts[i].hp>0 and not body.parts[i].get("cloaked",false) and actor.position.distance_to(body.parts[i].position)<actor.radius+body.collision_radius(i):return true
	return false

func probe(battle,body,actor:Dictionary,label:String):
	var expected=original_contact(body,actor)
	var possible=battle.could_contact_player(actor)
	contact_probes+=1
	if expected and not possible and false_rejections.size()<12:false_rejections.append({"label":label,"actor":actor.duplicate(true)})

func execute():
	var db=DB.new();var real_body=Body.new(db);var broad=Battle.new(db,real_body)
	broad.use_contact_bounds=true
	var hulls=HullBody.new();broad.player=hulls
	var rng=RandomNumberGenerator.new();rng.seed=20261027
	for set_index in 12:
		hulls.parts.clear();hulls.radii.clear()
		var count=1 if set_index==0 else (60 if set_index%3==0 else 12)
		for i in count:
			hulls.parts.append({"hp":100.0 if i%7!=6 else 0.0,"cloaked":i%5==4,"position":Vector2(rng.randf_range(-32000,32000),rng.randf_range(-32000,32000))})
			hulls.radii.append(rng.randf_range(0,512))
		broad.reset_contact_bounds()
		for i in 1000:
			var part_index=i%count;var at:Vector2=hulls.parts[part_index].position
			var radius:float=[0.0,1.0,15.0,67.5,287.963623046875,512.0][i%6]
			var reach=radius+hulls.collision_radius(part_index)
			var offset=Vector2.from_angle(rng.randf_range(-PI,PI))*([0.0,maxf(0,reach-.001),reach,reach+.001,2048.0][i%5])
			probe(broad,hulls,{"position":at+offset,"radius":radius},"random/near/tangent/long-body")
	for at in [Vector2.ZERO,Vector2(32768,32768),Vector2(-32768,-32768)]:
		for part_radius in [0.0,1.0,512.0]:
			hulls.parts=[{"hp":1.0,"position":at}];hulls.radii=[part_radius];broad.reset_contact_bounds()
			for radius in [0.0,1.0,512.0]:
				for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.ONE.normalized()]:
					for skin in [-.004,0.0,.004,4.0]:probe(broad,hulls,{"position":at+direction*(part_radius+radius+skin),"radius":radius},"coordinate boundary/degenerate/tangent")
	for invalid in [{"position":Vector2(INF,0),"radius":15.0},{"position":Vector2(NAN,0),"radius":15.0},{"position":Vector2(40000,0),"radius":15.0},{"position":Vector2.ZERO,"radius":INF},{"position":Vector2.ZERO,"radius":NAN},{"position":Vector2.ZERO,"radius":-1.0},{"position":Vector2.ZERO,"radius":513.0}]:
		hulls.parts=[{"hp":1.0,"position":Vector2.ZERO}];hulls.radii=[20.0];broad.reset_contact_bounds()
		check(broad.could_contact_player(invalid),"Invalid actor bounds always retain the original narrow test")
	for at in [Vector2(INF,0),Vector2(NAN,0),Vector2(40000,0)]:
		hulls.parts=[{"hp":1.0,"position":at}];hulls.radii=[20.0];broad.reset_contact_bounds()
		check(broad.could_contact_player({"position":Vector2(10000,0),"radius":15.0}),"Invalid live hull positions disable rejection")
	for radius in [-1.0,513.0,INF,NAN]:
		hulls.parts=[{"hp":1.0,"position":Vector2.ZERO}];hulls.radii=[radius];broad.reset_contact_bounds()
		check(broad.could_contact_player({"position":Vector2(10000,0),"radius":15.0}),"Invalid live hull radii disable rejection")
	hulls.parts=[{"hp":0.0,"position":Vector2.ZERO}];hulls.radii=[20.0];broad.reset_contact_bounds()
	check(not broad.could_contact_player({"position":Vector2.ZERO,"radius":15.0}),"No live parts rejects contact")
	hulls.parts=[{"hp":1.0,"cloaked":true,"position":Vector2.ZERO}];broad.reset_contact_bounds()
	check(broad.could_contact_player({"position":Vector2.ZERO,"radius":15.0}),"Cloaked live parts remain conservatively inside the union")
	check(false_rejections.is_empty(),"Broad phase never rejects any original strict-distance contact")
	var comparisons=0;var differences:Array=[];var lanes:Array=[]
	for terrain_enabled in [false,true]:
		var reference:Array=[]
		for optimized in [false,true]:
			db=DB.new();preload("res://scripts/projectile_trails.gd").next_visual_id=0
			var body=Body.new(db);var battle=Battle.new(db,body);battle.use_contact_bounds=optimized;battle.use_far_motion=false
			if terrain_enabled:battle.terrain=NudgeWorld.new()
			for part in body.parts:part.hp=10000000;part.max_hp=10000000
			var actors:Array=[]
			for i in 4:
				var e=battle.spawn(db.pool["250"],Vector2(180+i*55,70+i*20))
				e.kind="AISwarmingUnit";e.unit=e.unit.duplicate(true);e.unit.scrapsCount=0;e.hp=1000000;e.max_hp=1000000;e.warp=0
				e.components=[{"class":"KamikazeTrigger","explosionArea":.5,"explosionDamage":{"hullDamage":2.0,"shieldDamage":2.0}}]
				e.movement={"enginePower":.25,"rotEngineModifier":20.0};e.range_modifier=10.0
				e.angle=Vector2(e.position).direction_to(body.head).angle();e.guns=[gun(str(db.named("Core_Gun_Gatling").id),0)]
				actors.append(e)
			actors[0].position=body.parts[0].position+Vector2(20,0)
			for tick in 150:
				var dt:float=[1.0/120,1.0/60,1.0/30,.009,.04][tick%5]
				if tick==25:body.parts.back().cloaked=true
				if tick==40:body.parts.back().cloaked=false
				if tick==60:actors[1].position=body.parts[0].position+Vector2(10,0)
				if tick==80:actors[2].stun=.08
				if tick==95:body.append_segment(db.named("Core_Gun_Gatling").id)
				battle.step(dt,Vector2(500,0),false,false)
				var state=snapshot(battle,body)
				state.merge({"loot":battle.loot.duplicate(true),"loot_rng":battle.loot_rng.state,"destroyed":battle.destroyed.duplicate(true),"statistics":battle.statistics.duplicate(true)},true)
				if not optimized:reference.append(state)
				else:
					comparisons+=1
					if state!=reference[tick] and differences.size()<12:differences.append({"terrain":terrain_enabled,"tick":tick})
			lanes.append({"terrain":terrain_enabled,"optimized":optimized,"shots":battle.shot_serial,"kills":battle.kills,"checks":battle.contact_bounds_checks,"rejections":battle.contact_bounds_rejections,"builds":battle.contact_bounds_builds})
	check(differences.is_empty(),"Complete battle state, first-contact part order, effects, damage, weapons and RNG match exactly")
	check(lanes.all(func(row):return row.shots>0 and row.kills>0),"All lanes exercise contact deaths and weapons after broad-phase rejections")
	check(lanes.filter(func(row):return row.optimized).all(func(row):return row.rejections>0 and row.builds>0),"Enabled lanes exercise lazy bounds and real rejections")
	var passed=checks.all(func(row):return row.passed)
	var report={"passed":passed,"checks":checks,"contact_probes":contact_probes,"false_rejections":false_rejections,"exact_state_comparisons":comparisons,"differences":differences,"lanes":lanes,"scope":"Conservative Kamikaze player-hull union rejection only; original strict-distance narrow phase and actor order remain unchanged. Random, tangent, degenerate, long-body, bounded/nonfinite fallback and full-state/RNG comparisons. No trajectory, cadence, rendering or performance changes asserted."}
	FileAccess.open("res://artifacts/kamikaze-contact-bounds-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report));quit(0 if passed else 1)
