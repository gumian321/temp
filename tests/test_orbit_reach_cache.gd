extends SceneTree
## Stub inputs exercise production map stepping without a main scene or terrain.
const MapDirector=preload("res://scripts/map_director.gd")
var checks:Array=[]

class StubDB extends RefCounted:
	var range_calls=0
	var catalog={"shared":{"id":"shared","turretRange":1},"dead":{"id":"dead","turretRange":4},"range":{"coresList":["shared"],"RangePercent":0.25}}
	func packed(value)->Array:return [] if value==null else value
	func range_units(value)->float:
		range_calls+=1
		return [5.0,9.0,12.0,15.0,20.0,7.0][clampi(int(value),0,5)]

class StubPlayer extends RefCounted:
	var db
	var head=Vector2.ZERO
	var stats={"17":0.25,"3":0.75}
	var levels={"range":2}
	var bonus_calls=0
	var parts=[{"id":"shared","hp":100,"position":Vector2.ZERO},{"id":"shared","hp":100,"position":Vector2(1800,0)},{"id":"shared","hp":100,"position":Vector2(2100,0)},{"id":"dead","hp":0,"position":Vector2(20000,0)}]
	func _init(source):db=source
	func effective_core(index:int)->Dictionary:return db.catalog[parts[index].id]
	func upgrade_bonus(id:String,field:String)->float:
		bonus_calls+=1
		var value=0.0
		for reward_id in levels:
			var reward:Dictionary=db.catalog[reward_id]
			if id in reward.get("coresList",[]):value+=float(reward.get(field,0))*int(levels[reward_id])
		return value

class StubBattle extends RefCounted:
	var enemies:Array=[]
	var drones:Array=[]
	var bullets:Array=[]
	var special={"black_holes":[]}
	var rng=RandomNumberGenerator.new()
	var loot_rng=RandomNumberGenerator.new()
	var profile_enabled=false
	var diagnostic_profile=false
	var marks:Array=[]
	func _init():rng.seed=7321;loot_rng.seed=1057
	func cave_enabled()->bool:return true
	func reindex_entity_hints():pass
	func move_actor(actor:Dictionary,desired:Vector2):
		actor.position=desired
		actor.move_calls=int(actor.get("move_calls",0))+1
	func mark_phase(label:String,_started:int)->int:
		marks.append(label)
		return Time.get_ticks_usec()

class StubRun extends RefCounted:
	var db=StubDB.new()
	var player=StubPlayer.new(db)
	var combat=StubBattle.new()
	var configuration={"mapEventsList":[]}

func _initialize():call_deferred("execute")

func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: "+label)

func actor(uid:int,at:Vector2)->Dictionary:
	return {"uid":uid,"position":at,"origin":at-Vector2(40,0),"orbit_offset":Vector2(40,0),"orbit_speed":0.14,"angle":0.3,"mission_controlled":true,"role":"enemy","hp":100,"feedback_left":0.0,"stun":0.0}

func fixture(cached:bool)->Dictionary:
	var run=StubRun.new()
	run.combat.enemies=[actor(1,Vector2(300,0)),actor(2,Vector2(4050,0)),actor(3,Vector2(6000,0)),actor(4,Vector2(9000,0))]
	var map=MapDirector.new(run,true)
	map.use_orbit_reach_cache=cached
	map.use_orbit_detail_profile=false
	map.orbit_activity_view=Rect2(-1000,-700,2000,1400)
	return {"run":run,"map":map}

func state(lane:Dictionary)->Dictionary:
	return {"actors":lane.run.combat.enemies.duplicate(true),"rng":lane.run.combat.rng.state,"loot_rng":lane.run.combat.loot_rng.state,"moves":lane.map.orbit_moves,"skips":lane.map.remote_orbit_skips,"observers_total":lane.map.orbit_observers_total,"observers_kept":lane.map.orbit_observers_kept}

func execute():
	var raw=fixture(false);var cached=fixture(true)
	var initial_rng=cached.run.combat.rng.state;var initial_loot_rng=cached.run.combat.loot_rng.state
	var all_equal=true;var saw_moves=false;var saw_skips=false
	for frame in 12:
		for lane in [raw,cached]:
			# Every change must be visible on the immediately following map step.
			if frame==3:lane.run.db.catalog.shared.turretRange=4
			if frame==5:lane.run.player.levels.range=0
			if frame==7:lane.run.player.stats["3"]=-0.5;lane.run.player.stats["17"]=8.0
			if frame==9:lane.run.player.stats["17"]=0.25;lane.run.player.parts[2].hp=0
			if frame==10:lane.run.combat.bullets=[{"position":Vector2(6000,0)}]
			lane.map.step_orbits(float([1.0/60,1.0/30,0.008][frame%3]))
		all_equal=all_equal and state(raw)==state(cached)
		saw_moves=saw_moves or cached.map.orbit_moves>0
		saw_skips=saw_skips or cached.map.remote_orbit_skips>0
		if frame==0:
			check(raw.run.db.range_calls==3 and cached.run.db.range_calls==2,"HQ is separate; duplicate living body range is evaluated once; dead part is ignored")
			check(raw.run.player.bonus_calls==3 and cached.run.player.bonus_calls==2,"Duplicate body cores reuse the scalar upgrade/range result")
			check(not cached.run.combat.enemies[1].has("remote_orbit_elapsed"),"Body stat applies even when HQ has the same core ID")
	check(all_equal,"Complete actor positions, angles, remote cadence, observers and RNG match after every changing-input frame")
	check(saw_moves and saw_skips,"Fixture exercises both movement and remote skips")
	check(cached.run.combat.rng.state==initial_rng and cached.run.combat.loot_rng.state==initial_loot_rng,"Orbit range setup leaves both RNG streams untouched")
	check(raw.run.db.catalog==cached.run.db.catalog,"Cache leaves shared core metadata unchanged")
	check(cached.run.combat.marks.is_empty(),"Detail profiling is disabled by default in the fixture")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"ticks":12,"scope":"Production step_orbits with independent stub inputs; exact actor/cadence/RNG equivalence, no terrain or performance claim"}
	FileAccess.open("res://artifacts/orbit-reach-cache-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
