extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/chain_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
const Whip=preload("res://scripts/flame_whip.gd")
const Marker=preload("res://scripts/boss_direction.gd")
var checks:Array=[]
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func _initialize():
	var db=DB.new()
	for fps in [30,60,120]:
		for offset in [Vector2(3,0),Vector2(0,90),Vector2(-170,50),Vector2(270,-80)]:
			var body=Body.new(db);var battle=Battle.new(db,body)
			battle.drones.resize(1)
			var d=battle.drones[0];d.angle=PI;d.speed=300;d.docked=false;d.ping=0
			var drop={"position":offset,"value":5,"pack":false};battle.loot.append(drop)
			var carried=false
			var facing_correctly = true
			var direct_flight = true
			for frame in fps*12:
				# Returning collector must intercept a moving home, too.
				body.parts[0].position=Vector2(frame*40.0/fps,0)
				var before: Vector2 = d.position
				battle.step_drones(1.0/fps)
				if not d.docked and not d.target.is_empty():
					if d.carrying:
						direct_flight = direct_flight and Vector2(d.position).is_equal_approx(before.move_toward(body.parts[0].position,d.speed/fps))
					else:
						var forward = before.direction_to(drop.position)
						if not forward.is_zero_approx():
							facing_correctly = facing_correctly and Vector2.from_angle(d.angle).dot(forward) > .999
				carried=carried or drop.get("carried",false)
				if drop.get("delivered",false):break
			check(facing_correctly and direct_flight,"Collector faces the crystal outbound and flies straight home during the loaded turn: %d FPS %s"%[fps,offset])
			check(carried and drop.get("delivered",false),"Collector arrives and returns without orbiting: %d FPS %s"%[fps,offset])
			for frame in fps:battle.step_drones(1.0/fps)
			check(not drop.has("reserved_by") and not drop.get("carried",false),"Delivered crystal is never re-reserved while waiting for run collection")
	var body=Body.new(db);var battle=Battle.new(db,body)
	var drop={"position":Vector2(100,0),"value":1,"pack":false};battle.loot.append(drop)
	for d in battle.drones:d.ping=0
	battle.step_drones(.01)
	var owners=battle.drones.filter(func(d):return not d.target.is_empty())
	check(owners.size()==1,"Only one collector reserves a crystal")
	if not owners.is_empty():
		battle.loot.clear();battle.step_drones(.01)
		check(owners[0].target.is_empty() and not drop.has("reserved_by"),"Disappeared crystal releases its reservation")
	for fps in [30,60,120]:
		check_pickup_turn(db,fps)
		body=Body.new(db);battle=Battle.new(db,body);battle.drones.resize(1)
		var collector: Dictionary = battle.drones[0]
		collector.ping=0.0
		drop={"position":Vector2(-260,0),"value":20,"pack":false}
		battle.loot.append(drop)
		var carried = false
		for frame in fps*5:
			body.parts[0].position=Vector2(192.0*frame/fps,0)
			battle.step_drones(1.0/fps)
			if drop.get("carried",false):
				carried=true
				body.parts[0].stun=1.0
			if drop.get("delivered",false):break
		check(carried and drop.get("delivered",false) and collector.docked and collector.position==body.parts[0].position,
			"Loaded collector catches a full-speed stunned owner and docks on the delivery tick at %d FPS"%fps)
	var state={}
	var root=Vector2(40,50)
	var points:PackedVector2Array
	for i in 60:points=Whip.advance(state,root,Vector2.RIGHT,280,1.0/60)
	var old=points.duplicate()
	var curved=false
	for p in points:curved=curved or absf(p.y-root.y)>10
	check(points[0]==root and curved,"Continuous whip has an anchored root and a visibly curved body")
	for i in 12:points=Whip.advance(state,root+Vector2(i,0),Vector2.from_angle(i*.04),280,1.0/60)
	check(points[-1].distance_to(old[-1])>10,"Whip tip responds to turning with delayed flexible motion")
	var bounded=true
	var axis=Vector2.from_angle(11*.04);var anchor=root+Vector2(11,0)
	for p in points:
		var delta=p-anchor
		bounded=bounded and delta.dot(axis)>=-.01 and delta.dot(axis)<=280.01 and absf(delta.dot(axis.orthogonal()))<=delta.dot(axis)*.181+.01
	check(bounded,"Soft curve stays in the original damage corridor")
	for level in 4:check(Body.Flagella.fusion_count(level+1)==level*2,"Fusion adds two strands at every tier: "+str(level+1))
	for size in [Vector2(1280,720),Vector2(1440,900),Vector2(1920,1080)]:
		for axis_dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1),Vector2(-1,-1)]:
			var pose=Marker.layout(size,size*.5+axis_dir*9000)
			check(not pose.is_empty() and Rect2(Vector2.ZERO,size).has_point(pose.point) and not Rect2(size-Vector2(230,260),Vector2(230,260)).has_point(pose.point),"Boss pointer remains inside screen and outside radar: %s %s"%[size,axis_dir])
		check(Marker.layout(size,size*.5).is_empty(),"Onscreen boss does not get a redundant direction arrow")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	FileAccess.open("res://artifacts/playtest-polish-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)

func check_pickup_turn(db,fps: int):
	for distance in [15.0,180.0]:
		var body = Body.new(db)
		var battle = Battle.new(db,body)
		battle.drones.resize(1)
		var drone: Dictionary = battle.drones[0]
		drone.position = body.parts[0].position + Vector2.RIGHT * distance
		drone.mode = "pickup"
		drone.docked = false
		drone.speed = 300.0
		var drop = {"position":drone.position+Vector2(8,0),"value":5,"pack":false,"reserved_by":drone.uid}
		drone.target = drop
		battle.loot.append(drop)
		var dt = 1.0/fps
		battle.step_drones(dt)
		var turn = absf(angle_difference(0.0,drone.angle))
		var turn_frames = roundi(Battle.COLLECTOR_HALF_TURN_SECONDS*fps)
		var average_step = PI/turn_frames
		check(drone.carrying and turn>.01 and turn<average_step,"Pickup eases into the half-turn at %d FPS"%fps)
		if distance<20.0:
			battle.step_drones(dt)
			check(drop.get("delivered",false) and drone.docked and not drone.has("pickup_turn_elapsed"),"Nearby pickup docks before the turn finishes at %d FPS"%fps)
		else:
			var before_finish: float = drone.angle
			for frame in range(1,turn_frames):
				before_finish = drone.angle
				battle.step_drones(dt)
			var last_step = absf(angle_difference(before_finish,drone.angle))
			check(last_step>.01 and last_step<average_step,"The loaded half-turn eases out at %d FPS"%fps)
			check(drone.carrying and absf(angle_difference(drone.angle,PI))<.001,"The loaded half-turn completes in 100 ms at %d FPS"%fps)
