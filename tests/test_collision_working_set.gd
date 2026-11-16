extends SceneTree
const World=preload("res://scripts/cave_world.gd")
var checks:Array=[]
var comparisons=0
var readiness_example:Dictionary={}

func _initialize():call_deferred("execute")
func check(value:bool,label:String):
	checks.append({"passed":value,"label":label})
	if not value:push_error(label)
func fixture(geometry_limit:int,row_limit:int,seed_value:int=20261020):
	var world=World.new()
	world.geometry_capacity=geometry_limit;world.collision_row_capacity=row_limit
	world.reset_cave(true,seed_value)
	return world
func edge_signature(edges:Array)->Array:
	var result:Array=[]
	for edge in edges:result.append([edge.a,edge.b,edge.delta,edge.length_squared,edge.normal,edge.bounds,edge.cell])
	return result
func exact_shape(reference,candidate,cell:Vector2i)->bool:
	var expected=reference.cell_shape(cell);var actual=candidate.cell_shape(cell)
	comparisons+=1
	return var_to_bytes(expected)==var_to_bytes(actual) and actual.pieces is Array and actual.size()==2
func exact_physics(reference,candidate,point:Vector2,finish:Vector2,radius:float)->bool:
	# Evaluate all three operations even after a mismatch so both worlds receive
	# the same subsequent calls and the report captures a complete workload.
	var blocked_equal=reference.wall_blocked(point,radius)==candidate.wall_blocked(point,radius)
	var hit_equal=reference.wall_hit(point,finish,radius)==candidate.wall_hit(point,finish,radius)
	var move_equal=reference.move(point,finish,radius)==candidate.move(point,finish,radius)
	comparisons+=3
	return blocked_equal and hit_equal and move_equal
func physical_state_equal(reference,candidate)->bool:
	var union_chunks:Dictionary={}
	for key in reference.chunks:union_chunks[key]=true
	for key in candidate.chunks:union_chunks[key]=true
	for key in union_chunks:reference.chunk_at(key);candidate.chunk_at(key)
	return reference.chunks==candidate.chunks and reference.revision==candidate.revision and reference.removed_count==candidate.removed_count and reference.ore_total==candidate.ore_total and reference.events==candidate.events and reference.loot_events==candidate.loot_events

func execute():
	var keys=["RBPEW_ENABLE_COLLISION_WORKING_SET","RBPEW_LEGACY_COLLISION_WORKING_SET","RBPEW_GEOMETRY_CAPACITY","RBPEW_COLLISION_ROW_CAPACITY"]
	var previous:Dictionary={}
	for key in keys:previous[key]=OS.get_environment(key);OS.set_environment(key,"")
	var world=World.new()
	check(not world.use_collision_working_set and world.geometry_capacity==12000 and world.collision_row_capacity==2048,"Production defaults retain12000 geometry and2048 row capacities after healthy-AI retests")
	OS.set_environment(keys[0],"0");OS.set_environment(keys[2],"128");OS.set_environment(keys[3],"128");world=World.new()
	check(world.geometry_capacity==12000 and world.collision_row_capacity==2048,"Capacity overrides cannot enable the experiment implicitly")
	OS.set_environment(keys[0],"1");OS.set_environment(keys[2],"");OS.set_environment(keys[3],"");world=World.new()
	check(world.use_collision_working_set and world.geometry_capacity==12000 and world.collision_row_capacity==8192,"Enabled row working set retains the production geometry budget")
	OS.set_environment(keys[2],"12000");world=World.new()
	check(world.geometry_capacity==12000 and world.collision_row_capacity==8192,"Geometry override isolates row-only capacity experiments")
	OS.set_environment(keys[2],"32768");OS.set_environment(keys[3],"2048");world=World.new()
	check(world.geometry_capacity==32768 and world.collision_row_capacity==2048,"Row override isolates geometry-only capacity experiments")
	OS.set_environment(keys[2],"999999999");OS.set_environment(keys[3],"0");world=World.new()
	check(world.geometry_capacity==32768 and world.collision_row_capacity==128,"Environment overrides clamp to bounded capacities compatible with128-entry eviction batches")
	OS.set_environment(keys[1],"1");world=World.new()
	check(not world.use_collision_working_set and world.geometry_capacity==12000 and world.collision_row_capacity==2048,"Legacy override restores both original capacities")
	for key in keys:OS.set_environment(key,previous[key])

	var exact=true;var bounded=true;var evicted=true;var state_equal=true
	var rng=RandomNumberGenerator.new();rng.seed=20261027
	# Force both eviction paths with small limits, then independently vary each
	# capacity. The production builders and128-entry FIFO batches are unchanged.
	for limits in [[512,128],[128,512],[512,512]]:
		for seed_value in [20261020,-43]:
			var reference=fixture(128,128,seed_value);var candidate=fixture(limits[0],limits[1],seed_value)
			for pass_index in 2:
				for i in 700:
					var cell=Vector2i(i%100-50,i/100-3)
					var expected=reference.cell_outline(cell);var actual=candidate.cell_outline(cell)
					exact=expected==actual and exact;comparisons+=1
					if i%7==0:exact=exact_shape(reference,candidate,cell) and exact
					var y=cell.y;var left=cell.x-1;var right=cell.x+1+i%3
					var expected_edges=edge_signature(reference.collision_row(y,left,right));var actual_edges=edge_signature(candidate.collision_row(y,left,right))
					exact=expected_edges==actual_edges and exact;comparisons+=1
					bounded=bounded and reference.geometry.size()<=128 and reference.collision_rows.size()<=128 and candidate.geometry.size()<=limits[0] and candidate.collision_rows.size()<=limits[1]
				await process_frame
			for i in 48:
				var point=Vector2(rng.randf_range(-1600,1600),rng.randf_range(-1000,1000))
				var finish=point+Vector2.from_angle(rng.randf_range(-PI,PI))*[.001,8.0,16.0,32.0,128.0,1024.0][i%6]
				exact=exact_physics(reference,candidate,point,finish,[0.0,15.0,63.999,64.0,128.25,512.0][i%6]) and exact
			# Repeated real digging warms and invalidates geometry, fragment rows,
			# sweep neighborhoods, recovery and material witnesses together.
			var first=reference.wall_hit(Vector2.ZERO,Vector2(1000,0),28)
			var head:Vector2=first.position+first.normal*.4
			for tick in 60:
				for active in [reference,candidate]:active.dig(head,Vector2.RIGHT,Vector2.RIGHT,28,1.0/60)
				var finish=head+Vector2.RIGHT*2.2
				var moved=reference.move(head,finish,28);var candidate_moved=candidate.move(head,finish,28)
				exact=moved==candidate_moved and exact;comparisons+=1;head=moved
				if tick%10==9:
					for x in range(12,22):exact=exact_shape(reference,candidate,Vector2i(x,0)) and exact
			state_equal=physical_state_equal(reference,candidate) and reference.removed_count>0 and state_equal
			evicted=reference.geometry_evictions>0 and reference.collision_row_evictions>0 and evicted
			for active in [reference,candidate]:active.reset_cave(false,seed_value+1)
			bounded=active_empty(reference) and active_empty(candidate) and bounded
			await process_frame
	check(exact,"Independent geometry-only, row-only and combined capacity changes preserve exact serialized shapes, ordered edges, overlap bools, hit dictionaries and movement")
	check(bounded and evicted,"Both production FIFO eviction paths remain bounded under repeated wrap and reset clears all entries/counters")
	check(state_equal,"Real excavation preserves physical chunks, revisions, removed cells, ore, event and loot order across different capacities")

	# Cache residency is intentionally observable to navigation. Record the
	# limitation explicitly instead of claiming full simulation equivalence.
	var reference=fixture(128,128);var candidate=fixture(512,128)
	var anchor=Vector2i(16,0)
	for active in [reference,candidate]:active.cell_outline(anchor)
	for i in 128:
		var cell=Vector2i(40+i%32,10+i/32)
		reference.cell_outline(cell);candidate.cell_outline(cell)
	var point=(Vector2(anchor)+Vector2.ONE*.5)*World.CELL
	readiness_example={"point":point,"reference":reference.visibility_ready(point,point,0),"candidate":candidate.visibility_ready(point,point,0)}
	check(not readiness_example.reference and readiness_example.candidate,"A retained geometry cell can intentionally make visibility_ready true earlier; capacity changes do not promise identical route readiness")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"exact_comparisons":comparisons,"readiness_example":readiness_example,"scope":"Opt-in bounded capacity configuration, exact geometry/contact/movement and real excavation differential at forced eviction limits. Geometry residency gates visibility readiness; retaining rows can also change geometry access/eviction order. Route timing and whole-simulation equality are intentionally not asserted. No FPS claim or player saves."}
	FileAccess.open("res://artifacts/collision-working-set-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)

func active_empty(world)->bool:
	return world.geometry.is_empty() and world.collision_rows.is_empty() and world.geometry_evictions==0 and world.collision_row_evictions==0
