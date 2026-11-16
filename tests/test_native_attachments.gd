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
	check(Math.ready(),"Native attachment kernel loads")
	var rng=RandomNumberGenerator.new();rng.seed=2026110715
	for species in Soft.ELASTICITY:
		var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species}
		var rig=Rig.new();root.add_child(rig);rig.setup(actor)
		var items=rig.legs+rig.wings+rig.feelers
		for frame in 60:
			var expected=PackedVector2Array();var before:Array=[]
			for bone in rig.bones:
				bone.position=Vector2(rng.randf_range(-2,2),rng.randf_range(-2,2));bone.rotation=rng.randf_range(-PI,PI);before.append(bone.transform)
			for item in items:expected.append(rig._attachment(item))
			check(Math.compute(15,[rig.bones,rig.legs,rig.wings,rig.feelers])==[1],"Native update handled "+species)
			for i in items.size():check(items[i].node.position==expected[i],"Exact weighted rotating hinge %s %d/%d"%[species,frame,i])
			for i in rig.bones.size():check(rig.bones[i].transform==before[i],"Source bone is unchanged %s %d/%d"%[species,frame,i])
		var bad=items[-1];var saved=bad.rest_displacements;bad.rest_displacements=PackedVector2Array()
		var positions=items.map(func(item):return item.node.position)
		check(Math.compute(15,[rig.bones,rig.legs,rig.wings,rig.feelers]).is_empty() and items.map(func(item):return item.node.position)==positions,"Malformed final hinge leaves every earlier hinge untouched "+species)
		bad.rest_displacements=saved;rig.free()
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-next-20261107")
	FileAccess.open("res://artifacts/performance-next-20261107/attachment-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
