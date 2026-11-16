extends SceneTree
const World=preload("res://scripts/cave_world.gd")
const Contours=preload("res://scripts/cave_contour_mesh.gd")
var checks:Array=[]
var comparisons=0

class MaskWorld extends "res://scripts/cave_world.gd":
	var mask=0
	var anchor=Vector2i(16,-16)
	func solid(cell:Vector2i)->bool:
		var offset=cell-anchor+Vector2i.ONE
		return offset.x>=0 and offset.x<3 and offset.y>=0 and offset.y<3 and (mask&(1<<(offset.y*3+offset.x)))!=0

class FilledWorld extends "res://scripts/cave_world.gd":
	func original_solid(_cell:Vector2i)->bool:return true

func _initialize():call_deferred("execute")
func check(value:bool,label:String):
	checks.append({"passed":value,"label":label})
	if not value:push_error(label)
func shape_equal(expected:Dictionary,actual:Dictionary)->bool:
	comparisons+=1
	return var_to_bytes(expected)==var_to_bytes(actual) and actual.pieces is Array and actual.size()==2
func edge_signature(edges:Array)->Array:
	var result:Array=[]
	for edge in edges:result.append([edge.a,edge.b,edge.delta,edge.length_squared,edge.normal,edge.bounds,edge.cell])
	return result
func bounded(world)->bool:
	if world.geometry.size()>12000:return false
	for entry in world.geometry.values():
		if entry.pieces==null and (not entry.has("_lazy_source") or not entry.has("_lazy_corners")):return false
	return true

func execute():
	var exact=true;var identity=true;var template_calls=true;var partials=0
	for seed_value in [20261020,7,-43]:
		var raw=MaskWorld.new();var current=MaskWorld.new()
		raw.use_outline_only_geometry=false;current.use_outline_only_geometry=true
		raw.reset_cave(true,seed_value);current.reset_cave(true,seed_value)
		for mask in 512:
			raw.mask=mask;current.mask=mask;raw.geometry.clear();current.geometry.clear()
			var cell:Vector2i=current.anchor
			var expected=raw.cell_shape(cell)
			var outline=current.cell_outline(cell)
			exact=exact and outline==expected.outline;comparisons+=1
			var held:Dictionary=current.geometry[cell]
			if held.pieces==null:partials+=1
			var before=Contours.cache_stats()
			var actual=current.cell_shape(cell)
			template_calls=template_calls and Contours.cache_stats()==before
			identity=identity and is_same(held,actual) and is_same(actual,current.cell_shape(cell))
			exact=exact and shape_equal(expected,actual) and current.cell_outline(cell)==expected.outline
			# Reverse access order must remain a complete immutable shape too.
			current.geometry.clear();actual=current.cell_shape(cell)
			exact=exact and shape_equal(expected,actual) and current.cell_outline(cell)==expected.outline
		await process_frame
	check(exact and partials>0,"All512 masks, empty/full/mixed contours and three seeds match exact serialized public shapes in both access orders")
	check(identity,"Promotion preserves dictionary identity and never exposes private lazy keys through cell_shape")
	check(template_calls,"Promotion projects the stored original template without a second fractured-template lookup")
	var rng=RandomNumberGenerator.new();rng.seed=20261027
	var physics=true
	for seed_value in [20261020,20261026,7]:
		var raw=World.new();var current=World.new();raw.use_outline_only_geometry=false;current.use_outline_only_geometry=true
		for world in [raw,current]:world.reset_cave(true,seed_value)
		for i in 180:
			var cell=Vector2i(rng.randi_range(-80,80),rng.randi_range(-60,60)) if i%3 else Vector2i((i%17-8)*16-1,(i/17-5)*16)
			var y=cell.y;var left=cell.x-1;var right=cell.x+1
			physics=physics and edge_signature(raw.collision_row(y,left,right))==edge_signature(current.collision_row(y,left,right));comparisons+=1
			physics=physics and shape_equal(raw.cell_shape(cell),current.cell_shape(cell))
			if i%6==0:
				var at=(Vector2(cell)+Vector2.ONE*.5)*24;var to=at+Vector2(17,-9);var radius=[0.0,15.0,28.0,67.5,202.798][(i/6)%5]
				physics=physics and raw.wall_blocked(at,radius)==current.wall_blocked(at,radius) and raw.wall_hit(at,to,radius)==current.wall_hit(at,to,radius) and raw.move(at,to,radius)==current.move(at,to,radius);comparisons+=3
		# Exercise the direct row implementation as well as cached fragments.
		for world in [raw,current]:world.use_collision_blocks=false;world.collision_rows.clear()
		physics=physics and edge_signature(raw.collision_row(-16,-20,40))==edge_signature(current.collision_row(-16,-20,40));comparisons+=1
		await process_frame
	check(physics,"Real seeded seam/negative cells, both boundary builders, serialized fills, exact overlaps, first contacts and movement match")
	var raw=World.new();var current=World.new();raw.use_outline_only_geometry=false;current.use_outline_only_geometry=true
	for world in [raw,current]:world.reset_cave(true)
	var first=raw.wall_hit(Vector2.ZERO,Vector2(1000,0),28)
	var head:Vector2=first.position+first.normal*.4
	var distant=Vector2i(-100,-100);current.cell_outline(distant);var retained=current.geometry[distant]
	var mining=true
	for tick in 180:
		# Warm outline-only seam and bite-neighbor entries before each real dig.
		for y in range(-2,3):
			for x in range(13,19):current.cell_outline(Vector2i(x,y));raw.cell_shape(Vector2i(x,y))
		for world in [raw,current]:world.dig(head,Vector2.RIGHT,Vector2.RIGHT,28,1.0/60)
		var desired=head+Vector2.RIGHT*2.2
		var moved=raw.move(head,desired,28)
		mining=mining and moved==current.move(head,desired,28);comparisons+=1;head=moved
		if tick%30==29:
			for y in range(-3,4):
				for x in range(12,20):mining=mining and shape_equal(raw.cell_shape(Vector2i(x,y)),current.cell_shape(Vector2i(x,y)))
	check(mining and raw.removed_count==current.removed_count and current.removed_count>0,"Real repeated excavation invalidates lazy seam/diagonal neighbors and preserves exact shapes/movement")
	check(current.geometry.has(distant) and is_same(retained,current.geometry[distant]),"Local excavation retains a distant lazy entry without rebuilding it")
	# The lazy payload is owned by the sole geometry entry: all public clear/
	# erase, both eviction paths, and reset release it without orphan metadata.
	var full=FilledWorld.new();var legacy=FilledWorld.new();legacy.use_outline_only_geometry=false
	full.reset_cave(true);legacy.reset_cave(true)
	var first_cell=Vector2i(-120,90);full.cell_outline(first_cell);legacy.cell_shape(first_cell);var held:Dictionary=full.geometry[first_cell]
	var capacity=true
	for i in range(1,12160):
		var cell=first_cell+Vector2i(i%160,i/160)
		full.cell_outline(cell);legacy.cell_shape(cell)
		capacity=capacity and full.geometry.size()<=12000
		if i%512==0:
			capacity=capacity and bounded(full) and full.geometry.keys()==legacy.geometry.keys()
			await process_frame
	capacity=capacity and bounded(full) and full.geometry.keys()==legacy.geometry.keys()
	check(capacity and full.geometry_evictions>0 and full.outline_only_promotions==0,"Outline-only and complete builds retain the same12000-entry eviction order with no second cache")
	check(not full.geometry.has(first_cell) and held.pieces==null,"Eviction releases its lazy ownership while caller-held entries remain immutable")
	full.geometry.clear();full.cell_outline(first_cell)
	check(full.geometry.size()==1 and not is_same(held,full.geometry[first_cell]),"Public geometry.clear cannot resurrect an orphan lazy payload")
	full.use_outline_only_geometry=false
	check(shape_equal(legacy.cell_shape(first_cell),full.cell_shape(first_cell)) and full.outline_only_promotions==1,"Disabling the feature safely promotes existing partials through the complete API")
	full.reset_cave(true,42)
	check(full.geometry.is_empty() and full.outline_only_builds==0 and full.outline_only_promotions==0,"Seed reset clears every lazy entry and its counters")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"exact_comparisons":comparisons,"mask_partial_builds":partials,"scope":"Exact outline/fill serialization and identity,512 masks, seeded production geometry, both boundary builders, contacts/movement, real excavation, lazy lifetime,12000-entry eviction and reset. No altered terrain, cadence or FPS claim."}
	FileAccess.open("res://artifacts/outline-only-geometry-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
