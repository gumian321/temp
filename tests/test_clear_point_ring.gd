extends SceneTree
const World=preload("res://scripts/cave_world.gd")
var checks:Array=[]
func check(value:bool,label:String):checks.append({"passed":value,"label":label})
func _initialize():call_deferred("execute")
func entries(world)->int:
	var count=0
	for bucket in world.clear_points.values():count+=bucket.size()
	return count
func execute():
	var ring=World.new();ring.use_clear_point_ring=true;ring.clear_point_capacity=128;ring.reset_cave(true)
	for i in 400:ring.store_clear_point(Vector2(i,0),15.000000001 if i%2==0 else 15.000000002)
	var fifo=true
	for i in 400:
		var radius=15.000000001 if i%2==0 else 15.000000002
		var found=ring.clear_points.has(radius) and ring.clear_points[radius].has(Vector2(i,0))
		fifo=fifo and found==(i>=272)
	check(fifo and ring.clear_point_count==128 and entries(ring)==128 and ring.clear_point_ring.size()==128,"Repeated FIFO wrap preserves newest128 exact radius/point pairs")
	var cursor=ring.clear_point_cursor
	for i in 10:ring.store_clear_point(Vector2(399,0),15.000000002)
	check(cursor==ring.clear_point_cursor and entries(ring)==128,"Duplicate stores do not evict or increment entries")
	ring.clear_points.clear();ring.clear_point_count=0;ring.store_clear_point(Vector2.ZERO,1.0)
	check(entries(ring)==1 and ring.clear_point_ring.size()==1 and ring.clear_point_cursor==0,"Existing public cache clear resynchronizes FIFO")
	ring.use_clear_point_ring=false;ring.store_clear_point(Vector2.ONE,2.0)
	check(entries(ring)==1 and ring.clear_point_ring.is_empty(),"Disabling FIFO clears stale ordering and returns to original storage")
	ring.use_clear_point_ring=true;ring.store_clear_point(Vector2.ZERO,3.0)
	ring.reset_cave(true,111)
	check(ring.clear_points.is_empty() and ring.clear_point_count==0 and ring.clear_point_ring.is_empty() and ring.clear_point_cursor==0,"World reset clears FIFO and exact footprint map")
	var reference=World.new();reference.use_clearance_cache=false;reference.reset_cave(true)
	var candidate=World.new();candidate.use_clear_point_ring=true;candidate.clear_point_capacity=128;candidate.reset_cave(true)
	var rng=RandomNumberGenerator.new();rng.seed=20261027
	var queries:Array=[]
	for i in 1200:queries.append([Vector2(rng.randf_range(-450,1100),rng.randf_range(-400,450)),[0.0,15.0,27.0,48.0,15.000000001,15.000000002][i%6]])
	var differences=0;var comparisons=0
	for stage in 2:
		for repeat in 2:
			for query in queries:
				comparisons+=1
				if reference.wall_blocked_uncached(query[0],query[1])!=candidate.wall_blocked_uncached(query[0],query[1]):differences+=1
		var hit=reference.wall_hit(Vector2.ZERO,Vector2(1000,0),28)
		var head:Vector2=hit.position+hit.normal*.4
		for tick in 120:
			for world in [reference,candidate]:world.dig(head,Vector2.RIGHT,Vector2.RIGHT,28,1.0/60)
			var finish=head+Vector2.RIGHT*2.2
			var actual=candidate.move(head,finish,28);head=reference.move(head,finish,28)
			comparisons+=1
			if actual!=head:differences+=1
	check(differences==0 and reference.removed_count>0 and reference.removed_count==candidate.removed_count,"Exact collision and movement before/after real excavation match cache-disabled reference")
	check(candidate.clear_point_count<=128 and entries(candidate)==candidate.clear_point_count,"Production queries stay bounded through eviction and digging")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"comparisons":comparisons,"differences":differences,"scope":"Exact footprints, FIFO lifecycle and physical queries only; no FPS claim"}
	FileAccess.open("res://artifacts/clear-point-ring-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
