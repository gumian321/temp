extends SceneTree
const World=preload("res://scripts/cave_world.gd")
const Budget=preload("res://scripts/far_motion_budget.gd")
class Catalog extends RefCounted:
	func asset(_id):return {}
	func range_units(value):return float(value)
class QueuedWorld extends World:
	var preparations=0
	var data:Dictionary={}
	func visibility_ready(_origin:Vector2,_target:Vector2,_radius:float)->bool:return false
	func clear_segment(_origin:Vector2,_target:Vector2,_radius:float=0.0)->bool:return true
	func prepare_navigation(_data:Dictionary,_origin:Vector2,_target:Vector2,_margin:int)->bool:
		preparations+=1
		return preparations>=4
	func navigation(_target:Vector2,_radius:float)->Dictionary:
		if data.is_empty():
			var grid=AStarGrid2D.new();grid.region=Rect2i(-40,-40,81,81)
			grid.cell_size=Vector2.ONE*NAV_STEP;grid.offset=Vector2.ONE*NAV_STEP*.5;grid.update()
			data={"grid":grid,"region":grid.region}
		return data
func _initialize():call_deferred("execute")
func simulate(guarded:bool)->Dictionary:
	var world=QueuedWorld.new();world.reset_cave(true)
	var budget=Budget.new();budget.use_pending_navigation_guard=guarded
	var db=Catalog.new();var actors:Array=[]
	for i in 12:
		actors.append({"uid":i+1,"kind":"AISwarmingUnit","role":"","position":Vector2(1200+i*20,0),"radius":15.0,"hp":100.0,"guns":[],"movement":{"enginePower":2.0}})
	var routes=0
	for frame in 180:
		world.begin_navigation_frame(1.0/60)
		budget.begin_frame(Vector2.ZERO,Vector2(1440,900),1.0,actors,db,1.0/60)
		for actor in actors:
			var dt=budget.consume(actor,1.0/60,96.0)
			if dt==0:continue
			var direction=world.direction(actor.position,Vector2.ZERO,15.0,actor)
			if not direction.is_zero_approx():routes+=1;actor.position+=direction*96.0*dt
	var closest=INF
	for actor in actors:closest=minf(closest,actor.position.x)
	return {"preparations":world.preparations,"moving_updates":routes,"closest_x":closest,"waiting":world.nav_waiting.size()}
func execute():
	var legacy=simulate(false);var guarded=simulate(true)
	var world=World.new();world.reset_cave(true)
	var orphan={"cave_ticket":999}
	world.direction(Vector2(3000,0),Vector2.ZERO,15.0,orphan)
	var passed=legacy.preparations==1 and legacy.moving_updates==0 and guarded.preparations>=4 and guarded.moving_updates>100 and guarded.closest_x<1100 and not orphan.has("cave_ticket")
	print(JSON.stringify({"passed":passed,"legacy":legacy,"guarded":guarded,"orphan_released":not orphan.has("cave_ticket"),"scope":"Production cave FIFO/expiry and far-motion scheduler with twelve staggered cohorts. Only grid preparation geometry is replaced by a deterministic four-visit fixture; routes use real AStarGrid2D. Verifies pending requests make progress instead of expiring before their next cohort."}))
	quit(0 if passed else 1)
