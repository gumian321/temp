extends RefCounted
## Continuous terrain survey. Residency in the combat cache never reveals a map.
const CELL=24.0
const CHUNK=16
const UNKNOWN=Color("171a17")
const ROCK=Color("2b2e29")
const PASSAGE=Color("b9b9ac")
const UNSCOUTED=Color("494e43")
const EXPLORE_STEP=96.0
const REVEAL_RADIUS=960.0
const FLASHLIGHT_STEP = 60.0
const FLASHLIGHT_REACH = 400.0
const CLOSE_REACH = 186.0
const SURVEY_MOVE = 38.0
const SURVEY_TURN_DOT = .96
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")

class Survey extends RefCounted:
	var identity:Array=[]
	var layout
	var originals:Dictionary={}
	var explored:Dictionary={}
	var version=0
	var last_cell=Vector2i.MAX
	var previous=Vector2.INF
	var samples=0
	var flashlight: bool
	var grid_step: float
	var previous_facing = Vector2.ZERO
	var previous_revision = -1
	var previous_organ_positions = PackedVector2Array()
	var previous_organ_revision = -1

	func _init(use_flashlight: bool = false):
		flashlight = use_flashlight
		grid_step = FLASHLIGHT_STEP if flashlight else EXPLORE_STEP

	func observe(game, terrain = null):
		var world=game.charcoal_terrain.world if terrain==null else terrain
		var key=[world.get_instance_id(),game.player.get_instance_id(),world.seed_value,world.enabled]
		if key!=identity:
			identity=key;originals.clear();explored.clear();version=0;last_cell=Vector2i.MAX;previous=Vector2.INF;samples=0
			previous_organ_positions.clear();previous_organ_revision=-1
			# A separate generator keeps even room/pit lookup caches out of gameplay.
			var generator: Script = world.get_script()
			layout = generator.new(world.stage) if flashlight else generator.new()
			layout.seed_value=world.seed_value;layout.enabled=world.enabled
		var head=Vector2(game.player.head)
		if flashlight:
			_observe_flashlight(world, head, game.player.facing)
			_observe_organs(world, game.player.parts)
			return
		var cell=Vector2i((head/EXPLORE_STEP).floor())
		if cell==last_cell:return
		if previous.is_finite() and previous.distance_to(head)<REVEAL_RADIUS*2:
			var steps=maxi(1,ceili(previous.distance_to(head)/(EXPLORE_STEP*2)))
			for i in range(1,steps):reveal(previous.lerp(head,float(i)/steps))
		reveal(head);last_cell=cell;previous=head;version+=1

	func _observe_flashlight(world, head: Vector2, facing: Vector2):
		if previous_revision == world.revision and previous.distance_squared_to(head) < SURVEY_MOVE * SURVEY_MOVE \
			and previous_facing.dot(facing) > SURVEY_TURN_DOT: return
		previous = head
		previous_facing = facing
		previous_revision = world.revision
		if _mark_light(world, head, facing, FLASHLIGHT_REACH, CLOSE_REACH): version += 1

	func _observe_organs(world, parts: Array):
		var changed = false
		if previous_organ_revision != world.revision or previous_organ_positions.size() != maxi(0, parts.size() - 1):
			previous_organ_positions.resize(maxi(0, parts.size() - 1))
			previous_organ_positions.fill(Vector2.INF)
			previous_organ_revision = world.revision
		for i in range(1, parts.size()):
			var part: Dictionary = parts[i]
			var at: Vector2 = part.position
			if part.hp <= 0.0 or at.distance_squared_to(previous_organ_positions[i - 1]) < SURVEY_MOVE * SURVEY_MOVE: continue
			previous_organ_positions[i - 1] = at
			if _mark_light(world, at, Vector2.ZERO, Ironjaw.ORGAN_SIGHT, Ironjaw.ORGAN_SIGHT): changed = true
		if changed: version += 1

	func _mark_light(world, origin: Vector2, facing: Vector2, reach: float, close_reach: float) -> bool:
		if world.wall_blocked(origin): return false
		var bounds = Rect2(origin, Vector2.ZERO).grow(reach)
		var low = Vector2i((bounds.position / grid_step).floor())
		var high = Vector2i((bounds.end / grid_step).floor())
		var frontier = reach - grid_step
		var changed = false
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var cell = Vector2i(x, y)
				var known = float(explored.get(cell, 0.0))
				if known == 1.0: continue
				var point = (Vector2(cell) + Vector2.ONE * .5) * grid_step
				var offset = point - origin
				var distance = offset.length_squared()
				if distance > reach * reach: continue
				if distance > close_reach * close_reach and offset.dot(facing) < .77 * sqrt(distance): continue
				var exposure = 1.0 if distance <= frontier * frontier else .75
				if known >= exposure: continue
				if not world.wall_hit(origin, point).is_empty(): continue
				explored[cell] = exposure
				changed = true
		return changed

	func reveal(point:Vector2):
		var low=Vector2i(((point-Vector2.ONE*REVEAL_RADIUS)/EXPLORE_STEP).floor())
		var high=Vector2i(((point+Vector2.ONE*REVEAL_RADIUS)/EXPLORE_STEP).floor())
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key=Vector2i(x,y)
				var distance=((Vector2(key)+Vector2.ONE*.5)*EXPLORE_STEP).distance_to(point)
				var value=clampf((REVEAL_RADIUS-distance)/240.0,0,1)
				if value>float(explored.get(key,0)):explored[key]=value
	func exposure(point:Vector2)->float:
		return revealed(explored,point,grid_step)
	func charted(point: Vector2) -> bool:
		return not flashlight or exposure(point) >= .55
	func snapshot(area:Rect2)->Dictionary:
		# The interpolation samples four corners. Capture their local values
		# once so a survey job never copies the whole expedition history.
		var low=Vector2i((area.position/grid_step-Vector2.ONE*.5).floor())
		var high=Vector2i((area.end/grid_step-Vector2.ONE*.5).floor())+Vector2i.ONE
		var result:Dictionary={}
		if flashlight:
			for key: Vector2i in explored:
				if key.x >= low.x and key.x <= high.x and key.y >= low.y and key.y <= high.y:
					result[key] = explored[key]
			return result
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key=Vector2i(x,y)
				if explored.has(key):result[key]=explored[key]
		return result
	static func revealed(data:Dictionary,point:Vector2,step:float=EXPLORE_STEP)->float:
		var coordinate=point/step-Vector2.ONE*.5
		var low=Vector2i(coordinate.floor());var weight=coordinate-Vector2(low)
		return lerpf(lerpf(float(data.get(low,0)),float(data.get(low+Vector2i.RIGHT,0)),weight.x),lerpf(float(data.get(low+Vector2i.DOWN,0)),float(data.get(low+Vector2i.ONE,0)),weight.x),weight.y)
	func solid(world,cell:Vector2i)->bool:
		var chunk:Dictionary=world.chunks.get(world.chunk_id(cell),{})
		if not chunk.is_empty():return chunk.solid[world.cell_index(cell)]!=0
		if not originals.has(cell):
			if originals.size()>=98304:
				var oldest=originals.keys()
				for i in 8192:originals.erase(oldest[i])
			originals[cell]=layout.original_solid(cell);samples+=1
		return bool(originals[cell])

var survey=Survey.new()
var image:Image
var texture:ImageTexture
var cells=Vector2i.ZERO
var origin=Vector2i.ZERO
var stride=1
var signature:Array=[]
var next_check=0
var builds=0
var known=0
var ready=false
var job:Dictionary={}
var max_slice_us=0

func prepare(game,large:bool,level:int=1,terrain=null):
	var world=game.charcoal_terrain.world if terrain==null else terrain
	survey.observe(game,world)
	var dimensions=Vector2i(256,128) if large else Vector2i(96,80)
	var step=clampi(level,1,4) if large else 1
	var focus=Vector2i((game.player.head/(CELL*CHUNK)).floor())*CHUNK
	var start=focus-dimensions*step/2
	var anchor=[survey.identity.duplicate(),start,dimensions,step]
	var stamp=[anchor,world.revision,survey.version]
	if not signature.is_empty() and signature[0][0]!=survey.identity:ready=false
	if not job.is_empty():
		if job.anchor==anchor:return
		job.clear()
	if signature==stamp:return
	var now=Time.get_ticks_msec()
	if ready and now<next_check and origin==start and cells==dimensions and stride==step:return
	var pixels=Image.create(dimensions.x,dimensions.y,false,Image.FORMAT_RGBA8)
	pixels.fill(Color(0,0,0,1))
	var pits:Array=[]
	var area=Rect2(Vector2(start)*CELL,Vector2(dimensions)*CELL*step)
	for pit in survey.layout.nearby(area):
		var polygon=PackedVector2Array()
		for point in pit.polygon:polygon.append((point-area.position)/(CELL*step)-Vector2.ONE*.5)
		var bounds=Rect2(polygon[0],Vector2.ZERO)
		for point in polygon:bounds=bounds.expand(point)
		var low=Vector2i(bounds.position.floor()).clamp(Vector2i.ZERO,dimensions)
		var high=Vector2i(bounds.end.ceil()).clamp(Vector2i.ZERO,dimensions)
		if high.x>low.x and high.y>low.y:pits.append({"polygon":polygon,"low":low,"high":high,"cursor":low})
	job={"anchor":anchor,"stamp":stamp,"world":world,"start":start,"size":dimensions,"step":step,"pixels":pixels,"cursor":0,"explored":survey.snapshot(area),"pits":pits,"pit_index":0,"known":0}

func advance(budget_us:int=1500)->bool:
	if job.is_empty():return false
	var started=Time.get_ticks_usec()
	var total=int(job.size.x*job.size.y)
	while job.cursor<total:
		var index=int(job.cursor)
		var pixel=Vector2i(index%int(job.size.x),index/int(job.size.x))
		var cell=Vector2i(job.start)+pixel*int(job.step)+Vector2i.ONE*(int(job.step)/2)
		var point=(Vector2(cell)+Vector2.ONE*.5)*CELL
		var exposure=Survey.revealed(job.explored,point,survey.grid_step)
		var wall=(survey.flashlight and exposure<=0.0) or (bool(job.world.enabled) and survey.solid(job.world,cell))
		job.pixels.set_pixel(pixel.x,pixel.y,Color(0 if wall else 1,exposure,0,1))
		if exposure>.5:job.known+=1
		job.cursor+=1
		if job.cursor%8==0 and Time.get_ticks_usec()-started>=budget_us:
			max_slice_us=maxi(max_slice_us,Time.get_ticks_usec()-started);return false
	while job.pit_index<job.pits.size():
		var pit:Dictionary=job.pits[job.pit_index]
		var cursor=Vector2i(pit.cursor)
		if Geometry2D.is_point_in_polygon(Vector2(cursor),pit.polygon):
			var value=job.pixels.get_pixel(cursor.x,cursor.y);value.b=1;job.pixels.set_pixel(cursor.x,cursor.y,value)
		cursor.x+=1
		if cursor.x>=pit.high.x:cursor.x=pit.low.x;cursor.y+=1
		pit.cursor=cursor
		if cursor.y>=pit.high.y:job.pit_index+=1
		if Time.get_ticks_usec()-started>=budget_us:
			max_slice_us=maxi(max_slice_us,Time.get_ticks_usec()-started);return false
	origin=job.start;cells=job.size;stride=job.step;image=job.pixels;signature=job.stamp;known=job.known
	if texture==null or texture.get_size()!=Vector2(cells):texture=ImageTexture.create_from_image(image)
	else:texture.update(image)
	ready=true;builds+=1;next_check=Time.get_ticks_msec()+250;job.clear()
	max_slice_us=maxi(max_slice_us,Time.get_ticks_usec()-started)
	return true

func world_rect()->Rect2:
	return Rect2(Vector2(origin)*CELL,Vector2(cells)*CELL*stride)

func project(point:Vector2,rect:Rect2)->Vector2:
	return rect.position+(point-world_rect().position)/world_rect().size*rect.size
