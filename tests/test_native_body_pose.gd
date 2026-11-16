extends SceneTree
const Rig=preload("res://scripts/soft_insect_rig.gd")
const Soft=preload("res://scripts/soft_insect.gd")
const Math=preload("res://scripts/combat_math_accelerator.gd")
var checks=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	check(Math.ready(),"Native body math loads")
	var rng=RandomNumberGenerator.new();rng.seed=202611071
	for species in Soft.ELASTICITY:
		var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species}
		Soft.prepare(actor)
		var old=Rig.new();var fast=Rig.new()
		for rig in [old,fast]:
			rig.aspect=Vector2(.71,.91);rig.rest_points=actor.soft_body.rest
			for i in 15:
				var bone=Bone2D.new();bone.set_autocalculate_length_and_angle(false);rig.add_child(bone);rig.bones.append(bone)
		old.use_native_body_pose=false;fast.use_native_body_pose=true
		for frame in 240:
			var state:Dictionary=actor.soft_body.duplicate(true)
			var offsets:PackedVector2Array=state.offset
			for i in 15:offsets[i]=Vector2(rng.randf_range(-.2,.2),rng.randf_range(-.2,.2))
			state.offset=offsets;state.shock=rng.randf();state.direction=Vector2.from_angle(rng.randf_range(-PI,PI))
			if frame%4 in [1,3]:
				state.push_direction=Vector2.from_angle(rng.randf_range(-PI,PI));state.push_strain=rng.randf_range(-.24,.28);state.push_softness=rng.randf();state.push_bend=rng.randf_range(-.2,.2);state.push_age=rng.randf_range(0,10)
			if frame%4 in [2,3]:
				state.pull_direction=Vector2.from_angle(rng.randf_range(-PI,PI));state.pull_strain=rng.randf_range(-.28,.70);state.pull_softness=rng.randf();state.pull_bend=rng.randf_range(-.2,.2);state.pull_age=rng.randf_range(0,10)
			for rig in [old,fast]:
				rig.gait=float(frame)*.31;rig.walk_amount=float(frame%7)/6;rig.death_age=0.0 if frame%3==0 else float(frame%29)/100;rig.display_heading=float(frame)*.013;rig.visual_angle=sin(frame)*.08
			var push_bend=float(state.get("push_bend",0))*float(state.get("push_softness",1));var pull_bend=float(state.get("pull_bend",0))*float(state.get("pull_softness",1))
			old.pose_body(state,frame*.71,species,push_bend,pull_bend);fast.pose_body(state,frame*.71,species,push_bend,pull_bend)
			for i in 15:check(old.bones[i].position==fast.bones[i].position and old.bones[i].rotation==fast.bones[i].rotation,"Exact body pose %s frame%d bone%d"%[species,frame,i])
		old.free();fast.free()
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	FileAccess.open("res://artifacts/performance-20261107/body-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
