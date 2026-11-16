extends SceneTree
const World=preload("res://scripts/cave_world.gd")
const Accelerator=preload("res://scripts/cave_sweep_accelerator.gd")
func make_accelerator():return Accelerator.new()
func extra_valid(_accelerator)->bool:return true
func report_path()->String:return "res://artifacts/native-pack-locals-report.json"
func _initialize():call_deferred("execute")
func execute():
	var source=FileAccess.open("res://artifacts/native-sweep-fixture.bin",FileAccess.READ)
	if source==null:push_error("Original native sweep fixture missing");quit(2);return
	var fixture=source.get_var(false);source.close()
	var accelerator=make_accelerator()
	if not accelerator.ready():push_error("Native kernel unavailable");quit(2);return
	var differences=0;var comparisons=0;var groups=0
	for group in fixture.groups:
		var expected:PackedFloat64Array=group.edges
		var edges:Array=[]
		for i in range(0,expected.size(),13):
			var edge=World.ContourEdge.new(Vector2(expected[i],expected[i+1]),Vector2i.ZERO)
			edge.b=Vector2(expected[i+2],expected[i+3]);edge.delta=Vector2(expected[i+4],expected[i+5])
			edge.normal=Vector2(expected[i+6],expected[i+7]);edge.length_squared=expected[i+8]
			edge.bounds=Rect2(expected[i+9],expected[i+10],expected[i+11],expected[i+12]);edges.append(edge)
		var entry:Dictionary={}
		var actual=accelerator._pack(edges,entry)
		if actual.to_byte_array()!=expected.to_byte_array():differences+=1
		var packed_count=accelerator._packs
		if accelerator._pack(edges,entry).to_byte_array()!=expected.to_byte_array() or accelerator._packs!=packed_count:differences+=1
		for i in group.queries.size():
			var query:PackedFloat64Array=group.queries[i]
			var result=accelerator.scan(edges,entry,Vector2(query[0],query[1]),Vector2(query[2],query[3]),query[4],Rect2(query[5],query[6],query[7],query[8]))
			comparisons+=1
			if result!=group.expected[i]:differences+=1
		groups+=1
	var invalid=World.ContourEdge.new(Vector2.ZERO,Vector2i.ZERO)
	invalid.b=Vector2.ONE;invalid.delta=Vector2.ONE;invalid.normal=Vector2.UP;invalid.length_squared=2;invalid.bounds=Rect2(Vector2.ZERO,Vector2.ONE)
	for field in ["length_squared","bounds","a"]:
		var original=invalid.get(field)
		invalid.set(field,INF if field=="length_squared" else (Rect2(0,0,-1,1) if field=="bounds" else Vector2(NAN,0)))
		if not accelerator._pack([invalid],{}).is_empty():differences+=1
		invalid.set(field,original)
	var report={"passed":differences==0 and comparisons>1000 and extra_valid(accelerator),"groups":groups,"comparisons":comparisons,"differences":differences,"native":accelerator.stats(),"scope":"Original preexisting tangent/corner/tie and captured terrain fixture: packed bytes, hot reuse, native first contact index/time and invalid-data rejection; no timing/FPS claim"}
	FileAccess.open(report_path(),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
