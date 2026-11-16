extends SceneTree
const Run=preload("res://scripts/rogue/rogue_run.gd")
const Catalog=preload("res://scripts/rogue/rogue_catalog.gd")
var failed=false
func _initialize():call_deferred("run_tests")

func draft(run, family:String):
	var best=0;var score=-INF
	for i in run.choices.size():
		var id:String=run.choices[i]
		var card:Dictionary=Catalog.CARDS.get(id,{"family":"neutral","kind":"bonus"})
		var value=1.0
		if card.family==family:value+=22
		if card.kind=="active":value+=15 if run.lv(id)>0 else 12
		if id=="vitality":value+=36 if run.hp<run.max_hp*.65 else 9
		if id=="haste":value+=11
		if id=="magnet" and run.level<10:value+=12
		if id=="stride":value+=8
		if value>score:score=value;best=i
	return run.choose(best)

func movement(run)->Dictionary:
	var goal=Vector2.from_angle(run.elapsed*.22)
	var closest=INF
	for drop in run.loot:
		if drop.kind == "heal" and run.hp >= run.max_hp: continue
		var distance=run.pos.distance_squared_to(drop.pos)
		if drop.kind=="heal" and run.hp<run.max_hp*.7:distance*=.2
		if distance<closest:closest=distance;goal=(Vector2(drop.pos)-run.pos).normalized()
	var force=goal*.8
	var danger=0.0
	for enemy in run.nearby(run.pos,155):
		var delta=run.pos-Vector2(enemy.pos)
		var gap=maxf(10,delta.length()-enemy.radius)
		force+=delta.normalized()*pow(85/gap,2)*.8
		if gap<58:danger+=1
	for shot in run.enemy_shots:
		var future=Vector2(shot.pos)+Vector2(shot.velocity)*.18
		var delta=run.pos-future
		if delta.length()<100:force+=delta.normalized()*3;danger+=.5
	for warning in run.warnings:
		var delta=run.pos-Vector2(warning.pos)
		if warning.kind=="charge":
			delta=run.pos-Geometry2D.get_closest_point_to_segment(run.pos,warning.pos,warning.end)
			if delta.length()<warning.radius*.8:force+=delta.normalized()*5+Vector2(warning.end-warning.pos).normalized().orthogonal();danger+=1
		elif warning.kind in ["slam","pool"] and delta.length()<warning.radius+60:force+=delta.normalized()*4;danger+=1
		elif warning.kind=="ring" and delta.length()>warning.inner-30 and delta.length()<warning.radius+45:force+=delta.normalized()*4;danger+=1
	for zone in run.zones:
		if zone.hostile and run.pos.distance_to(zone.pos)<zone.radius+50:force+=(run.pos-Vector2(zone.pos)).normalized()*4;danger+=1
	return {"move":force.normalized(),"dash":danger>=1.5}

func run_tests():
	var reports=[]
	for family in Catalog.FAMILIES:
		var run=Run.new();run.start(76112,"centipede",false)
		run.equip_card(Catalog.STARTERS[family],1)
		var input={"move":Vector2.RIGHT,"dash":false}
		var choices_ok=true
		var started=Time.get_ticks_usec()
		for frame in 12000:
			if run.state=="choice":
				if not draft(run,family):choices_ok=false;break
			if run.state=="dead":break
			if frame%4==0:input=movement(run)
			run.tick(.05,input.move,input.dash)
		var report={"family":family,"elapsed":snappedf(run.elapsed,.1),"state":run.state,"level":run.level,"kills":run.kills,"boss_kills":run.boss_kills,"hp":snappedf(run.hp,.1),"build":run.build,"density":run.enemies.size(),"max_density":run.metric.max_enemies,"max_shots":run.metric.max_shots,"route_points":Catalog.points(run.build,family),"all_spawns_outside":run.metric.spawned==run.metric.outside_spawns,"sim_wall_seconds":snappedf((Time.get_ticks_usec()-started)/1000000.0,.01)}
		reports.append(report);print("ROGUE_PROGRESS=",JSON.stringify(report))
		if not choices_ok or not report.all_spawns_outside or run.metric.casts.is_empty():failed=true
		# A run may end naturally, but it must reach meaningful decisions before combat defeats it.
		if run.level<5 or run.kills<25:failed=true;printerr("FAIL: route failed to develop before death: ",family)
	print("ROGUE_PROGRESS_PASSED=",not failed)
	quit(1 if failed else 0)
