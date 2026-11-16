extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/grid_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
const Math=preload("res://scripts/combat_math_accelerator.gd")
class Walls extends RefCounted:
	var enabled=true
	var rays:Array=[]
	func dig():pass
	func ray_clear(at:Vector2,to:Vector2)->bool:
		rays.append([at,to])
		return (int(to.x)*17+int(to.y)*31)%7 in [0,1,3]
var checks=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	check(Math.ready(),"Native target ranking loads")
	var db=DB.new();var player=Body.new(db);var old=Battle.new(db,player);var fast=Battle.new(db,player)
	old.use_native_target_rank=false;fast.use_native_target_rank=true
	old.terrain=Walls.new();fast.terrain=Walls.new()
	db.catalog["rank-shield"]={"class":"ShieldCore","maxShieldHealth":100.0}
	db.catalog["rank-plain"]={"class":"ProjectileCore"}
	var rng=RandomNumberGenerator.new();rng.seed=202611073
	var actors:Array=[]
	for i in 96:
		actors.append({"uid":i+1,"hp":0.0 if i%13==0 else 100.0,"damageable":i%17!=0,"role":"friendly" if i%19==0 else "","position":Vector2((i%7-3)*40,(i/7-7)*40),"kind":"AISwarmingUnit","max_hp":float(i%7)*20,"warp":.5 if i%23==0 else 0.0,"stun":0.0 if i%4==0 else .5,"guns":[{"id":"rank-shield","shield":100.0 if i%3==0 else 0.0},{"id":"rank-plain"}]})
	old.enemies=actors;fast.enemies=actors
	var radars=["ClosetTargetRadarConfiguration","FurthestRadarConfiguration","BiggestTargetRadarConfiguration","SmallestTargetRadarConfiguration","RandomRadarConfiguration","StunnedRadarConfiguration","UnknownRadarConfiguration"]
	for frame in 1600:
		var radar=radars[frame%radars.size()]
		db.catalog["rank-config"]={"class":radar,"priortizeShield":frame%3!=0}
		old.terrain.enabled=frame%2==0;fast.terrain.enabled=old.terrain.enabled
		old.terrain.rays.clear();fast.terrain.rays.clear()
		var index=frame%actors.size()
		actors[index].hp=0.0 if frame%5==0 else rng.randf_range(1,200)
		actors[index].cloaked=frame%11==0;actors[index].stun=0.0 if frame%3==0 else .5
		actors[index].guns[0].shield=0.0 if frame%4==0 else 50.0
		actors[index].position=Vector2(rng.randi_range(-6,6)*40,rng.randi_range(-6,6)*40)
		var at=Vector2(rng.randi_range(-2,2)*40,rng.randi_range(-2,2)*40);var reach=float(rng.randi_range(1,8))*40
		var core={"radarConfiguration":"rank-config"}
		var a=old.target_for(core,at,reach);var b=fast.target_for(core,at,reach)
		check(a.get("uid",0)==b.get("uid",0),"Same live target including shields and ties frame%d"%frame)
		check(old.terrain.rays==fast.terrain.rays,"Same ordered wall queries frame%d"%frame)
		check(old.rng.state==fast.rng.state,"Same random radar state frame%d"%frame)
	check(Math.compute(7,[]).is_empty(),"Malformed ranking requests the original algorithm")
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	FileAccess.open("res://artifacts/performance-20261107/target-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
