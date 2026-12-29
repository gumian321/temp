extends RefCounted
## Untrimmed built-in paths only. Actor-specific smoothing and all
## navigation budgets remain with the caller. Cached arrays never escape.
const MAX_GRIDS=12
const MAX_PATHS=128
var grids:Dictionary={}
var order:Array=[]
var cursor=0
var hits=0
var misses=0
var invalidations=0

func clear():
	grids.clear();order.clear();cursor=0;hits=0;misses=0;invalidations=0

func configuration(grid)->Array:
	return [grid.region,grid.offset,grid.cell_size,grid.cell_shape,grid.diagonal_mode,grid.default_compute_heuristic,grid.default_estimate_heuristic,grid.jumping_enabled]

func touch(grid):
	if grid==null:return
	var key=int(grid.get_instance_id())
	if grids.has(key):
		var entry:Dictionary=grids[key]
		if entry.paths.is_empty():return
		if is_same(entry.reference.get_ref(),grid):
			entry.paths.clear();entry.order.clear();entry.cursor=0;invalidations+=1

func path(grid,start:Vector2i,goal:Vector2i,allow_partial:bool=false)->PackedVector2Array:
	# Only the owned built-in solver is pure; script-defined costs may have side effects.
	if grid.get_class()!="AStarGrid2D" or grid.get_script()!=null or grid.is_dirty():
		touch(grid);misses+=1;return grid.get_point_path(start,goal,allow_partial).duplicate()
	var key=int(grid.get_instance_id())
	var config=configuration(grid)
	var entry=grids.get(key)
	if entry==null or not is_same(entry.reference.get_ref(),grid):
		entry={"reference":weakref(grid),"configuration":config,"paths":{},"order":[],"cursor":0}
		if not grids.has(key):
			if order.size()==MAX_GRIDS:
				grids.erase(order[cursor]);order[cursor]=key;cursor=(cursor+1)%MAX_GRIDS
			else:order.append(key)
		grids[key]=entry
	elif entry.configuration!=config:
		entry.paths.clear();entry.order.clear();entry.cursor=0;entry.configuration=config;invalidations+=1
	var query=[start,goal] if allow_partial else Vector4i(start.x,start.y,goal.x,goal.y)
	if entry.paths.has(query):hits+=1;return entry.paths[query].duplicate()
	misses+=1
	var result:PackedVector2Array=grid.get_point_path(start,goal,allow_partial)
	if entry.order.size()==MAX_PATHS:
		entry.paths.erase(entry.order[entry.cursor]);entry.order[entry.cursor]=query;entry.cursor=(int(entry.cursor)+1)%MAX_PATHS
	else:entry.order.append(query)
	entry.paths[query]=result
	return result.duplicate()

func stats()->Dictionary:
	var entries=0
	for entry:Dictionary in grids.values():entries+=entry.paths.size()
	return {"hits":hits,"misses":misses,"invalidations":invalidations,"grids":grids.size(),"entries":entries}
