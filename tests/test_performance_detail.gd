extends SceneTree
## Attribution/ablation only. Disabled subpaths are never acceptance results.
class DetailedRig extends "res://scripts/soft_insect_rig.gd":
	static var costs:Dictionary={}
	static var skip_pose=false
	static func record(key:String,began:int):costs[key]=int(costs.get(key,0))+Time.get_ticks_usec()-began
	func pose(dt:float,dying:bool=false,compact:bool=false):
		if skip_pose and float(entity.soft_body.clock)>1.4:return
		var began=Time.get_ticks_usec();super.pose(dt,dying,compact);record("rig_pose",began)
	func _attachment(item:Dictionary)->Vector2:
		var began=Time.get_ticks_usec();var result=super._attachment(item);record("attachments",began);return result
	func _pose_leg(item:Dictionary,moving:bool,travel:Vector2,dt:float):
		var began=Time.get_ticks_usec();super._pose_leg(item,moving,travel,dt);record("legs",began)
class DetailedLayer extends "res://scripts/soft_insect_layer.gd":
	func acquire(actor:Dictionary):
		var rig=DetailedRig.new();add_child(rig);rig.setup(actor);rig_builds+=1;return rig
class DetailedFlight extends "res://scripts/flight_batch.gd":
	static var costs:Dictionary={}
	func enqueue(painter,state:Dictionary,trail:Dictionary,origin:Vector2,scale_factor:float,body:Dictionary={},kind:String="remnant")->bool:
		var began=Time.get_ticks_usec();var result=super.enqueue(painter,state,trail,origin,scale_factor,body,kind)
		var key="flight_write/"+("friendly" if state.friendly else "hostile")
		costs[key]=int(costs.get(key,0))+Time.get_ticks_usec()-began
		return result
class DetailedFX extends "res://scripts/weapon_fx.gd":
	static var costs:Dictionary={}
	static var skip_hostile_trail=false
	func paint_projectile(canvas,shot:Dictionary,time:float,zoom:float):
		var began=Time.get_ticks_usec()
		if skip_hostile_trail and not shot.friendly:
			if visible(canvas,shot.position):Organic.paint(canvas,shot,zoom,time)
		else:super.paint_projectile(canvas,shot,time,zoom)
		var key="projectile/"+("friendly" if shot.friendly else "hostile")
		costs[key]=int(costs.get(key,0))+Time.get_ticks_usec()-began
class DetailProbe extends "res://scripts/dense_pressure_probe.gd":
	func create_fx(_profile:bool):return DetailedFX.new()
	func setup_detail():
		game.insect_layer.clear();game.insect_layer.queue_free()
		game.insect_layer=DetailedLayer.new();game.add_child(game.insect_layer)
		game.attack_shader_layer.flight_batch.dispose()
		game.attack_shader_layer.flight_batch=DetailedFlight.new()
		game.attack_shader_layer.flight_batch.setup(game.attack_shader_layer.materials)
	func begin_detail():
		DetailedRig.costs.clear();DetailedFlight.costs.clear();DetailedFX.costs.clear()
	func collect_detail()->Dictionary:
		var result=DetailedRig.costs.duplicate()
		result.merge(DetailedFlight.costs);result.merge(DetailedFX.costs)
		return result
func _initialize():call_deferred("execute")
func execute():
	DetailedRig.skip_pose=OS.get_environment("RBPEW_DIAGNOSTIC_SKIP_POSE")=="1"
	DetailedFX.skip_hostile_trail=OS.get_environment("RBPEW_DIAGNOSTIC_SKIP_HOSTILE_TRAILS")=="1"
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	var probe=DetailProbe.new(game);await probe.execute()
