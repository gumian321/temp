extends SceneTree
const Budget=preload("res://scripts/far_motion_budget.gd")
class FakeDB extends RefCounted:
	var calls=0
	var cores={"short":{"turretRange":2},"long":{"turretRange":100}}
	func asset(id)->Dictionary:calls+=1;return cores.get(str(id),{"turretRange":1})
	func range_units(value)->float:return float(value)
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"passed":ok,"label":label})
	if not ok:push_error(label)
func actor(uid:int=3)->Dictionary:
	return {"uid":uid,"position":Vector2(6000,0),"hp":100.0,"kind":"AISwarmingUnit","radius":15.0,"parent":0,"mission_controlled":false,"role":"","stun":0.0,"warp":0.0,"guns":[]}
func begin(budget,actors:Array,db,dt:float=.02):budget.begin_frame(Vector2.ZERO,Vector2(1000,600),1.0,actors,db,dt)
func test_period(selected_period:int):
	var db=FakeDB.new();var budget=Budget.new();budget.period=selected_period
	var e=actor(selected_period);var before=e.duplicate(true);var total=0.0
	for frame in 30:begin(budget,[e],db);total+=budget.consume(e,.02)
	check(absf(total-.6)<1e-12 and budget.stats().steps==30/selected_period and budget.stats().skips==30-30/selected_period and budget.stats().period==selected_period,"Stable far actor integrates all time at period %d"%selected_period)
	check(e==before,"Budget never writes actor state")
	budget.reset();e=actor(selected_period);total=0.0
	for frame in selected_period:begin(budget,[e],db,.1);total+=budget.consume(e,.1)
	check(absf(total-selected_period*.1)<1e-12 and budget.stats().steps==1 and budget.stats().entries==0,"Period %d supports the complete accumulated ordinary-delta bound without capping time"%selected_period)
	budget.reset();var cohort:Array=[];var winners:Array=[];var expected_winners:Array=[]
	for index in selected_period:cohort.append(actor(selected_period+index));expected_winners.append(1)
	for frame in selected_period:
		begin(budget,cohort,db);var count=0
		for unit in cohort:
			if budget.consume(unit,.02)>0:count+=1
		winners.append(count)
	check(winners==expected_winners,"UID cohorts spread updates across all %d frames"%selected_period)
	for override in [{"position":Vector2(500,300)},{"parent":1},{"mission_controlled":true},{"target_mission":true},{"role":"friendly"},{"kind":"Asteroid"},{"stun":.1},{"warp":.1},{"hp":0.0},{"despawn":true},{"knockback_velocity":Vector2.ZERO},{"insect_control":0},{"kind":"AIBossUnit","active":true},{"kind":"AIBossUnit","boost_left":.1},{"position":Vector2(INF,0)},{"ground_radius":NAN},{"movement":{"movingBackSpeedPercent":NAN}},{"kind":"AIPatrolUnit","moving_speed":NAN},{"movement":"invalid"}]:
		budget.reset();e=actor();begin(budget,[e],db);budget.consume(e,.02);e.merge(override,true);begin(budget,[e],db)
		check(budget.consume(e,.02)==.02 and budget.stats().entries==0,"Near/unsafe transition keeps current dt and drops pending time")
	budget.reset();e=actor();begin(budget,[e],db);budget.consume(e,.02)
	budget.begin_frame(Vector2.ZERO,Vector2.ZERO,1.0,[e],db,.02)
	check(budget.consume(e,.02)==.02 and not budget.stats().view_valid and budget.stats().entries==0,"Invalid view falls through and clears pending")
	for dt in [0.0,-.1,INF,NAN,.100001,.3]:
		begin(budget,[e],db,dt);var result=budget.consume(e,dt)
		check((is_nan(result) if is_nan(dt) else result==dt) and budget.stats().entries==0,"Invalid delta is passed through without accumulating")
	budget.reset();e=actor();e.position=Vector2(5000,0);var armed=actor(4);armed.guns=[{"id":"long","offset":Vector2(30,40)}];armed.range_modifier=.5
	var duplicate=actor(5);duplicate.guns=[{"id":"long"}];db.calls=0;begin(budget,[e,armed,duplicate],db)
	check(db.calls==1 and budget.stats().max_weapon_reach==7250 and budget.consume(e,.02)==.02,"Unique core reach includes live modifier and gun offset, keeping weapon-range actors on full movement")
	for point in [Vector2(828,0),Vector2(0,628),Vector2(828,628)]:
		budget.reset();e=actor();e.position=point;begin(budget,[e],db)
		check(budget.consume(e,.02)==.02,"Actual viewport edge/corner plus root/attached-art padding retains ordinary updates")
	budget.reset();e=actor();e.position=Vector2(900,0);begin(budget,[e],db)
	check(budget.consume(e,.02)==0,"A point beyond the padded actual viewport can be remote without a circumscribed view circle")
	budget.reset();e=actor();e.position=Vector2(1163,0);e.ground_radius=300;begin(budget,[e],db)
	check(budget.consume(e,.02)==.02,"A large root footprint expands the view guard enough to enclose its attached children")
	budget.reset();e=actor();e.position=Vector2(1578,0)
	budget.begin_frame(Vector2.ZERO,Vector2(1000,600),.5,[e],db,.02)
	check(budget.consume(e,.02)==.02,"Zoom converts both the viewport and 250px art padding to world units")
	budget.reset();e=actor();e.position=Vector2(2000,0)
	budget.begin_frame(Vector2.ZERO,Vector2(1000,600),1.0,[e],db,.02,Vector2(1200,0))
	check(budget.consume(e,.02)==.02,"The camera and head-centered viewport union protects interpolation toward the player")
	armed=actor(4);armed.guns=[{"id":"long","offset":Vector2.ZERO}]
	for point in [Vector2(8878,0),Vector2(8900,0)]:
		budget.reset();e=actor();e.position=point
		budget.begin_frame(Vector2.ZERO,Vector2(1000,600),1.0,[e,armed],db,.02,Vector2(4000,0))
		var consumed=budget.consume(e,.02)
		check(consumed==(.02 if point.x==8878 else 0.0),"Weapon reach is measured from the actual head and includes root radius plus current travel margin")
	budget.reset();e=actor()
	budget.begin_frame(Vector2.ZERO,Vector2(1000,600),1.0,[e],db,.02,Vector2.ZERO,Rect2(5900,-40,200,80))
	check(budget.consume(e,.02)==.02,"Offscreen physical player hull bounds protect remote-looking roots")
	budget.reset();e=actor();e.position=Vector2(1000,0)
	begin(budget,[e],db);var deferred=budget.consume(e,.02,5000)
	begin(budget,[e],db);var protected_dt=budget.consume(e,.02,5000)
	check(deferred==0 and protected_dt==.02 and budget.stats().entries==0,"Every tick rechecks the growing pending-time travel guard and safely drops pending time when near")
	budget.reset();e=actor();e.position=Vector2(900,0);e.kind="AIPatrolUnit";e.moving_speed=5000
	begin(budget,[e],db)
	check(budget.consume(e,.02,0)==.02,"Patrol momentum is included even when the current drive speed hint is zero")
	budget.reset();e=actor();e.position=Vector2(1000,0);e.movement={"movingBackSpeedPercent":-2.0}
	begin(budget,[e],db)
	check(budget.consume(e,.02,5000)==.02,"Reverse movement modifiers conservatively scale the absolute travel bound")
	budget.reset();e=actor();begin(budget,[e],db)
	check(budget.consume(e,.02,NAN)==.02 and budget.stats().entries==0,"A nonfinite speed hint uses unchanged current dt")
	for pending_dt in [selected_period*Budget.MAX_FRAME_DT-.01,NAN]:
		budget.reset();e=actor();budget._pending[e.uid]={"dt":pending_dt,"frame":0};begin(budget,[e],db)
		check(budget.consume(e,.02)==.02 and budget.stats().entries==0,"Excessive or invalid accumulated time uses full unchanged current dt without a clock cap")
	for hulls in [Rect2(Vector2(NAN,0),Vector2.ONE),Rect2(0,0,-1,2)]:
		budget.reset();e=actor();budget.begin_frame(Vector2.ZERO,Vector2(1000,600),1.0,[e],db,.02,Vector2.ZERO,hulls)
		check(budget.consume(e,.02)==.02 and not budget.stats().view_valid,"Unsafe protected hull bounds disable deferred movement")
	budget.reset();e=actor();budget.begin_frame(Vector2.ZERO,Vector2(1000,600),1.0,[e],db,.02,Vector2(NAN,0))
	check(budget.stats().view_valid and budget.consume(e,.02)==0,"An unavailable head conservatively falls back to the validated camera")
	budget.reset();var many:Array=[]
	for i in range(Budget.MAX_ENTRIES+20):many.append(actor((i+1)*3))
	begin(budget,many,db)
	for unit in many:budget.consume(unit,.02)
	check(budget.stats().entries<=Budget.MAX_ENTRIES,"Pending entries stay bounded")
	for frame in 60:begin(budget,[],db)
	check(budget.stats().entries==0,"Periodic live-UID pruning drops removed actors")
	budget.reset();check(budget.frame_index==0 and budget.stats().entries==0 and budget.stats().steps==0,"Reset clears frame counter, pending time and counters")

func execute():
	var previous=OS.get_environment("RBPEW_FAR_MOTION_PERIOD")
	for configured in ["","3","6","0","4","6.0","invalid"]:
		OS.set_environment("RBPEW_FAR_MOTION_PERIOD",configured)
		var configured_budget=Budget.new()
		check(configured_budget.period==(3 if configured=="3" else 6),"Constructor only accepts explicit period3 or6 environment values")
	OS.set_environment("RBPEW_FAR_MOTION_PERIOD",previous)
	for selected_period in [3,6]:test_period(selected_period)
	var report={"passed":checks.all(func(row):return row.passed),"checks":checks,"scope":"Movement-budget eligibility, actual viewport/head union, root/child padding, head-relative weapon reach, offscreen physical player hulls, accumulated-travel guards, patrol/reverse speed bounds, unsafe inputs, UID staggering, time accumulation, transition reset, bounded cache and actor immutability. Remote trajectories are intentionally coarser; no full battle or visual/FPS assertion."}
	FileAccess.open("res://artifacts/far-motion-budget-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report));quit(0 if report.passed else 1)
