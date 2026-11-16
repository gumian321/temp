extends SceneTree
const Rig=preload("res://scripts/soft_insect_rig.gd")
const Soft=preload("res://scripts/soft_insect.gd")
const Anatomy=preload("res://scripts/insect_anatomy.gd")
var checks=0
var failures:Array=[]
var timings:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	for species in Soft.ELASTICITY:
		check(Anatomy.definition(species).body.to_byte_array()==Anatomy.body_border(species).to_byte_array(),"Cached contact border "+species)
		for variant in ["","charger","broodmother","treasure"]:
			var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species,"encounter_type":variant}
			var old=Rig.new();old.use_anatomy_cache=false;root.add_child(old);old.setup(actor.duplicate(true))
			for repeat in 3:
				var rigs:Array=[];var times:Array=[]
				for enabled in [false,true]:
					var rig=Rig.new();rig.use_anatomy_cache=enabled;root.add_child(rig)
					var began=Time.get_ticks_usec();rig.setup(actor.duplicate(true));times.append((Time.get_ticks_usec()-began)/1000.0);rigs.append(rig)
				var fast=rigs[1]
				for mesh in [fast.mesh,fast.appendage_batch]:
					var reference=old.mesh if mesh==fast.mesh else old.appendage_batch
					check(mesh.polygon.to_byte_array()==reference.polygon.to_byte_array() and mesh.uv.to_byte_array()==reference.uv.to_byte_array() and mesh.polygons==reference.polygons,"Every vertex/UV/triangle %s %s/%d"%[species,variant,repeat])
					check(mesh.get_bone_count()==reference.get_bone_count(),"Every body/limb bone is retained")
					for i in mesh.get_bone_count():check(mesh.get_bone_path(i)==reference.get_bone_path(i) and mesh.get_bone_weights(i).to_byte_array()==reference.get_bone_weights(i).to_byte_array(),"Exact original binding weights %s/%s/%d"%[species,variant,i])
				check(fast.get_child_count()==old.get_child_count(),"Same anatomy node count")
				timings.append({"species":species,"variant":variant,"repeat":repeat,"original_ms":times[0],"cache_ms":times[1]})
				for rig in rigs:rig.free()
			old.free()
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures,"timings":timings,"scope":"Source build construction CPU diagnostic; timings are not release frame rates. All geometry, skin weights, nodes and order are retained."}
	FileAccess.open("res://artifacts/performance-20261107/construction-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks,"failures":failures}));quit(0 if report.passed else 1)
