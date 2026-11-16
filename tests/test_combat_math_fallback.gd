extends SceneTree
const Math=preload("res://scripts/combat_math_accelerator.gd")
const Soft=preload("res://scripts/soft_insect.gd")
const Art=preload("res://scripts/combat_art.gd")
const Trails=preload("res://scripts/projectile_trails.gd")
const Rig=preload("res://scripts/soft_insect_rig.gd")
const Runs=preload("res://scripts/ordered_texture_run.gd")
class Recorder extends RefCounted:
	var geometry:Array=[]
	func draw_triangle_array(indices,points,colors,uvs,_texture):geometry=[indices,points,colors,uvs]
var checks=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	Math.ready();var retained=Math.kernel;Math.kernel=null;Math.attempted=true
	check(not Math.ready(),"Explicitly unavailable native module")
	for species in Soft.ELASTICITY:
		var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species}
		Soft.prepare(actor);var other=actor.duplicate(true)
		var old=Rig.new();var fast=Rig.new()
		for rig in [old,fast]:root.add_child(rig)
		old.use_native_body_pose=false;old.use_native_attachments=false;old.setup(actor);fast.setup(other)
		for frame in 24:
			for target in [actor,other]:
				target.position+=Vector2(1.5,.4);target.angle+=.025
				if frame==2:Soft.impact(target,target.position+Vector2(9,-4),Vector2(-1,.3),32)
				if frame==8:target.knockback_velocity=Vector2(210,30);Soft.begin_push(target)
			Soft.use_native_full_step=false;Soft.use_native_lattice=false;Soft.step(actor,1.0/60)
			Soft.use_native_full_step=true;Soft.use_native_lattice=true;Soft.step(other,1.0/60)
			old.pose(1.0/60);fast.pose(1.0/60)
			check(var_to_bytes(actor.soft_body)==var_to_bytes(other.soft_body),"Complete spring fallback "+species)
			for i in old.bones.size():check(old.bones[i].transform==fast.bones[i].transform,"Complete body fallback "+species)
			for i in old.legs.size():check(old.legs[i].node.transform==fast.legs[i].node.transform and old.legs[i].lower.transform==fast.legs[i].lower.transform,"Complete limb fallback "+species)
		check(fast.native_attachment_calls==0,"Unavailable module keeps original hinge path "+species)
		old.free();fast.free()
	var state=Trails.make_state({"position":Vector2(50,80),"previous":Vector2(30,60),"age":.1},.01)
	Trails.record(state,Vector2(60,70),.12)
	Trails.use_native_path=false;var original=Trails.path(state)
	Trails.use_native_path=true;check(var_to_bytes(original)==var_to_bytes(Trails.path(state)),"Original full clipped trail fallback")
	var points=PackedVector2Array([Vector2.ZERO,Vector2(50,15),Vector2(32,80),Vector2(70,70)])
	var before=Recorder.new();var after=Recorder.new()
	Art.use_native_strokes=false;Art.stroke(before,"nerve",points,3,Color.WHITE)
	Art.use_native_strokes=true;Art.stroke(after,"nerve",points,3,Color.WHITE)
	check(var_to_bytes(before.geometry)==var_to_bytes(after.geometry),"All textured stroke geometry falls back")
	var left=Runs.new();var right=Runs.new()
	var indices=PackedInt32Array([0,1,2,0,2,3,1,2,3,1,3,0]);var colors=PackedColorArray([Color.WHITE])
	for i in 3:
		Runs.use_native_indices=false;left.append(indices,points,colors,points,null)
		Runs.use_native_indices=true;right.append(indices,points,colors,points,null)
	check(left.indices==right.indices and left.points==right.points and left.colors==right.colors and left.uvs==right.uvs,"Ordered batches retain all arrays without a native module")
	left.reset();right.reset();Math.kernel=retained
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-next-20261107")
	FileAccess.open("res://artifacts/performance-next-20261107/fallback-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
