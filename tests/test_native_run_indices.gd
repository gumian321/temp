extends SceneTree
const Math=preload("res://scripts/combat_math_accelerator.gd")
const Runs=preload("res://scripts/ordered_texture_run.gd")
var checks=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	check(Math.ready(),"Native index kernel loads")
	var before=Runs.new();var after=Runs.new()
	for sample in 180:
		var points=PackedVector2Array();var indices=PackedInt32Array();var colors=PackedColorArray();var uvs=PackedVector2Array()
		for i in 3+sample%24:points.append(Vector2(sample,i));uvs.append(Vector2(i*.01,.4));colors.append(Color(i*.01,.4,.8,.6))
		for i in range(1,points.size()-1):indices.append_array(PackedInt32Array([0,i,i+1]))
		Runs.use_native_indices=false;before.append(indices,points,colors,uvs,null)
		Runs.use_native_indices=true;after.append(indices,points,colors,uvs,null)
		check(before.points.to_byte_array()==after.points.to_byte_array() and before.colors.to_byte_array()==after.colors.to_byte_array() and before.uvs.to_byte_array()==after.uvs.to_byte_array() and before.indices.to_byte_array()==after.indices.to_byte_array(),"Adjacent ordered submissions preserve every vertex and shifted index %d"%sample)
	# Reset before the scheduled flush: the recorder deliberately has no RID.
	before.reset();after.reset()
	check(Math.compute(13,[PackedInt32Array([-1]),0]).is_empty(),"Invalid index requests original append")
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-next-20261107")
	FileAccess.open("res://artifacts/performance-next-20261107/run-index-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
