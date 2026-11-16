extends SceneTree
const Memo=preload("res://scripts/navigation_path_memo.gd")
const World=preload("res://scripts/cave_world.gd")
var checks:Array=[]
var comparisons=0

func _initialize():call_deferred("execute")
func check(value:bool,label:String):
	checks.append({"passed":value,"label":label})
	if not value:push_error(label)
func grid_fixture()->AStarGrid2D:
	var grid=AStarGrid2D.new();grid.region=Rect2i(-12,-12,25,25)
	grid.cell_size=Vector2(48,48);grid.offset=Vector2(24,24)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE;grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in range(-12,13):
		if y!=3:grid.set_point_solid(Vector2i(0,y),true)
	return grid
func compare(memo,grid,start:Vector2i,goal:Vector2i)->bool:
	comparisons+=1
	return memo.path(grid,start,goal)==grid.get_point_path(start,goal)

func execute():
	var memo=Memo.new();var grid=grid_fixture();var rng=RandomNumberGenerator.new();rng.seed=20261028
	var exact=true
	for i in 160:
		var start=Vector2i(rng.randi_range(-12,-1),rng.randi_range(-12,12));var goal=Vector2i(rng.randi_range(1,12),rng.randi_range(-12,12))
		exact=exact and compare(memo,grid,start,goal) and compare(memo,grid,start,goal)
	check(exact and memo.hits>0,"Repeated complete native paths preserve every point, tie and array order")
	var start=Vector2i(-8,-8);var goal=Vector2i(8,8)
	var first=memo.path(grid,start,goal);var original=first.duplicate()
	if not first.is_empty():first[0]=Vector2(9999,9999);first.remove_at(first.size()-1)
	check(memo.path(grid,start,goal)==original,"Mutating a returned path cannot poison the shared untrimmed result")
	grid.set_point_solid(Vector2i(0,3),true);memo.touch(grid)
	check(compare(memo,grid,start,goal) and memo.path(grid,start,goal).is_empty(),"Topology touch invalidates a formerly reachable path and caches the exact empty result")
	var hits=memo.hits
	var empty=memo.path(grid,start,goal);empty.append(Vector2.ONE)
	check(memo.path(grid,start,goal).is_empty() and memo.hits==hits+2,"No-route entries are real cache hits with independently owned empty arrays")
	grid.set_point_solid(Vector2i(0,3),false);memo.touch(grid)
	check(compare(memo,grid,start,goal) and not memo.path(grid,start,goal).is_empty(),"Opening a route cannot reuse an older empty result")
	grid.set_point_weight_scale(Vector2i(-4,-4),20.0);memo.touch(grid)
	check(compare(memo,grid,start,goal),"An explicit weight mutation touch preserves the original native route")
	for change in ["offset","cell_size","region","diagonal","compute","estimate","jumping"]:
		match change:
			"offset":grid.offset+=Vector2(7,9);grid.update();memo.touch(grid)
			"cell_size":grid.cell_size=Vector2(32,40);grid.update();memo.touch(grid)
			"region":grid.region=Rect2i(-14,-14,29,29);grid.update();memo.touch(grid)
			"diagonal":grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
			"compute":grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_EUCLIDEAN
			"estimate":grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_EUCLIDEAN
			"jumping":grid.jumping_enabled=true
		check(compare(memo,grid,start,goal),"Grid configuration changes invalidate cached points: "+change)
	var retained=weakref(grid);grid=null
	check(retained.get_ref()==null,"Memo weak identity guards never retain a grid object")
	grid=grid_fixture()
	check(compare(memo,grid,start,goal),"A replacement grid uses its own identity and original native path")
	memo.clear()
	for i in 150:compare(memo,grid,Vector2i(-12+i%12,-12+i/12),goal)
	var entry:Dictionary=memo.grids[grid.get_instance_id()]
	check(entry.paths.size()==Memo.MAX_PATHS and entry.order.size()==Memo.MAX_PATHS,"Per-grid path storage is bounded by a128-pair FIFO")
	for i in 20:
		var other=grid_fixture();compare(memo,other,start,goal)
	check(memo.grids.size()==Memo.MAX_GRIDS and memo.order.size()==Memo.MAX_GRIDS,"Weak grid metadata is bounded by a12-grid FIFO")
	memo.clear();check(memo.grids.is_empty() and memo.order.is_empty() and memo.hits==0 and memo.misses==0,"Explicit reset releases entries, FIFO state and counters")
	# Exercise the production preparation/invalidation hooks without changing
	# navigation budgets, serials, tickets, actor state or the simulation clock.
	var world=World.new();world.use_shared_nav_paths=true;world.reset_cave(true)
	var data=world.navigation(Vector2.ZERO,28)
	world.prepare_navigation(data,Vector2.ZERO,Vector2(96,48),1)
	var from_id=world.nearest_nav(Vector2i.ZERO,data);var to_id=world.nearest_nav(Vector2i(2,1),data)
	if from_id.x!=2147483647 and to_id.x!=2147483647:
		world.nav_path_memo.path(data.grid,from_id,to_id)
		var before=world.nav_path_memo.invalidations
		world.invalidate_navigation(Vector2.ZERO,100)
		check(world.nav_path_memo.invalidations>before and compare(world.nav_path_memo,data.grid,from_id,to_id),"Production grid writes invalidate the helper before later exact path queries")
	else:check(false,"Production navigation fixture contains prepared endpoints")
	world.reset_cave(true,7);check(world.nav_path_memo.grids.is_empty(),"World reset clears shared path metadata")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"exact_comparisons":comparisons,"scope":"Opt-in complete built-in point-path memo only, including no-route, caller mutation, topology/configuration invalidation, weak grid identity, FIFO limits and production preparation hooks. No cadence, navigation budget, actor or FPS claim."}
	FileAccess.open("res://artifacts/navigation-path-memo-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
