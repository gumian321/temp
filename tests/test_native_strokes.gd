extends SceneTree
const Art=preload("res://scripts/combat_art.gd")
const Math=preload("res://scripts/combat_math_accelerator.gd")
class Recorder extends RefCounted:
	var calls:Array=[]
	func draw_triangle_array(indices,points,colors,uvs,texture):calls.append([indices,points,colors,uvs,texture])
var checks=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	check(Math.ready(),"Native stroke kernel loads")
	var rng=RandomNumberGenerator.new();rng.seed=202611079
	for sample in 600:
		var points=PackedVector2Array();var colors=PackedColorArray();var at=Vector2(rng.randf_range(-20000,20000),rng.randf_range(-20000,20000))
		for i in [0,1,2,3,7,16,64,129][sample%8]:
			if sample%7!=0:at+=Vector2(rng.randf_range(-30,30),rng.randf_range(-30,30))
			points.append(at)
			if sample%3==1 or (sample%3==2 and i<2):colors.append(Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
		var width=rng.randf_range(.00001,30);var color=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
		var before=Recorder.new();var after=Recorder.new()
		Art.use_native_strokes=false;Art.stroke(before,"nerve",points,width,color,colors)
		Art.use_native_strokes=true;Art.stroke(after,"nerve",points,width,color,colors)
		check(before.calls.size()==after.calls.size(),"Same submitted/empty geometry %d"%sample)
		if before.calls.is_empty() or after.calls.is_empty():continue
		for item in 4:check(before.calls[0][item].to_byte_array()==after.calls[0][item].to_byte_array(),"Exact indices, vertices, color or UV %d item%d"%[sample,item])
		check(before.calls[0][4]==after.calls[0][4],"Identical atlas source %d"%sample)
	check(Math.compute(12,[]).is_empty(),"Malformed request requests fallback")
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-next-20261107")
	FileAccess.open("res://artifacts/performance-next-20261107/stroke-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
