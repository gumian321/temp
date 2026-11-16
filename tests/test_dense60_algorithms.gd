extends SceneTree
const Soft=preload("res://scripts/soft_insect.gd")
const Rig=preload("res://scripts/soft_insect_rig.gd")
const Evolution=preload("res://scripts/combat_evolution.gd")
class Terrain extends RefCounted:
	var blocked:Dictionary={}
	func ray_clear(_at,to):return not blocked.has(to)
class Battle extends RefCounted:
	var enemies:Array=[]
	var terrain=Terrain.new()
	var cave=false
	func target_candidates(_at,_reach):return enemies
	func cave_enabled():return cave
	func target_position(e):return e.position
func _initialize():call_deferred("execute")
func transforms(node:Node,result:Array):
	if node is Node2D:result.append(node.transform)
	for child in node.get_children():transforms(child,result)
func execute():
	var random=RandomNumberGenerator.new();random.seed=20261106
	var battle=Battle.new();var evolution=Evolution.new(battle);var target_equal=true
	for trial in 1200:
		battle.enemies.clear();battle.terrain.blocked.clear();battle.cave=trial%2==0
		var excluded:Dictionary={}
		for i in 48:
			var position=Vector2(random.randi_range(-5,5),random.randi_range(-5,5))*35
			battle.enemies.append({"uid":i+1,"position":position,"hp":0 if i%13==0 else 100,"damageable":i%9!=0,"role":"friendly" if i%11==0 else "enemy","warp":1 if i%17==0 else 0})
			if i%7==0:excluded[i+1]=true
			if i%5==0:battle.terrain.blocked[position]=true
		var at=Vector2(random.randi_range(-2,2),random.randi_range(-2,2))*35
		evolution.use_unique_nearest=false;var old=evolution.pick_target(at,180,excluded)
		evolution.use_unique_nearest=true;var current=evolution.pick_target(at,180,excluded)
		target_equal=target_equal and old.get("uid",-1)==current.get("uid",-1)
	var pose_equal=true;var pose_checks=0
	for species in ["grub","beetle","moth","sac","mantis","queen"]:
		var actor={"uid":4,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.17,"hp":100.0,"max_hp":100.0,"radius":20.0,"brood_species":species}
		Soft.prepare(actor)
		var old=Rig.new();root.add_child(old);old.setup(actor.duplicate(true));old.use_pose_row_cache=false;old.use_attachment_cache=false
		var current=Rig.new();root.add_child(current);current.setup(actor.duplicate(true));current.use_pose_row_cache=true;current.use_attachment_cache=true
		for frame in 180:
			for rig in [old,current]:
				var e=rig.entity;e.position+=Vector2.from_angle(frame*.03)*.7;e.angle+=.017
				Soft.use_struggle_gate=rig==current
				if frame%31==0:Soft.impact(e,e.position+Vector2(5,3),Vector2.RIGHT.rotated(frame*.11),6,"tesla")
				if frame%43==0:Soft.pull(e,Vector2.LEFT.rotated(frame*.02),90,1.0/60)
				Soft.step(e,1.0/60);rig.pose(1.0/60,frame>=174,frame%60>40)
			var a=[];var b=[];transforms(old,a);transforms(current,b)
			pose_equal=pose_equal and a==b and old.entity.soft_body==current.entity.soft_body;pose_checks+=1
		old.free();current.free()
	Soft.use_struggle_gate=true
	var passed=target_equal and pose_equal
	print(JSON.stringify({"passed":passed,"target_trials":1200,"exact_target_order":target_equal,"pose_trials":pose_checks,"exact_bone_and_state_values":pose_equal}))
	if not passed:printerr("ERROR: Optimized target selection or pose differs")
	quit(0 if passed else 1)
