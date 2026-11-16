extends SceneTree
const Budget=preload("res://scripts/far_motion_budget.gd")
class Catalog extends RefCounted:
	var cores={"a":{"turretRange":4.0},"b":{"turretRange":8.0}}
	func asset(id):return cores[id]
	func range_units(value):return float(value)
func _initialize():call_deferred("execute")
func execute():
	var old=Budget.new();old.use_far_input_locals=false
	var fast=Budget.new();fast.use_far_input_locals=true
	var db=Catalog.new()
	var actors:Array=[]
	for i in 30:
		actors.append({"uid":i+1,"kind":"AISwarmingUnit","position":Vector2(i*600,1400),"radius":30.0,"hp":100.0,"guns":[{"id":"a","offset":Vector2.ZERO}],"movement":{"enginePower":2.0},"role":"","stun":0.0,"warp":0.0,"boost_left":0.0})
	var failures=0;var comparisons=0
	var steps=[1.0/60,1.0/30,0.0,-.01,.1,.101,INF,NAN]
	for frame in 420:
		var dt:float=steps[frame%steps.size()] if frame%11==0 else 1.0/30
		db.cores.a.turretRange=4.0+float(frame%5)
		actors[0].position=Vector2(100,100) if frame%3==0 else Vector2(8000,2000)
		actors[1].guns=[] if frame%4==0 else [{"id":"b","offset":Vector2(8,2)}]
		if frame%5==0:actors[2].erase("guns");actors[3].erase("movement")
		else:actors[2].guns=[];actors[3].movement={"movingBackSpeedPercent":.8}
		actors[4].range_modifier=NAN if frame%17==0 else 0.0
		actors[5].stun=.2 if frame%7==0 else 0.0
		actors[6].parent=1 if frame%9==0 else 0
		var camera=Vector2.INF if frame%19==0 else Vector2.ZERO
		old.begin_frame(camera,Vector2(1440,900),1.0,actors,db,dt)
		fast.begin_frame(camera,Vector2(1440,900),1.0,actors,db,dt)
		for actor in actors:
			var a=old.consume(actor,dt,96.0);var b=fast.consume(actor,dt,96.0)
			if var_to_bytes(a)!=var_to_bytes(b):failures+=1
			comparisons+=1
		if var_to_bytes(old.stats())!=var_to_bytes(fast.stats()):failures+=1
		if frame%61==0:old.reset();fast.reset()
	var passed=failures==0
	print(JSON.stringify({"passed":passed,"comparisons":comparisons,"failures":failures,"scope":"Allocation reuse versus fresh temporaries, live catalog/range edits, missing fields, invalid/zero/negative delta, exclusions, reset/prune and exact returned dt/stat bytes. Actors are read-only to both helpers."}))
	quit(0 if passed else 1)
