extends SceneTree
## Exact production MissionDirector dispatch comparison. No scene, terrain,
## rendering or frame-rate claim: only the pure gate-key memo differs.
const Mission=preload("res://scripts/mission_director.gd")
var checks:Array=[]
var differences:Array=[]
var comparisons=0

class Source extends RefCounted:
	var stores={"AIDataStore":{"spawningPauseAfterBoss":5.0}}
	func component(_prefab:String,_type:String)->Dictionary:return {}
	func packed(value)->Array:return value if value is Array else []

class Player extends RefCounted:
	var head=Vector2(17,-29)

class Combat extends RefCounted:
	var enemies:Array=[]
	var destroyed:Array=[]
	var next_uid=1
	var mission_target=Vector2.ZERO

class Session extends RefCounted:
	var db=Source.new()
	var player=Player.new()
	var combat=Combat.new()
	var objective={"objectivePrefab":"test_endless"}
	var configuration={"bossSpawningRadius":100,"IsAIBossSpawnerPlayerTargeting":false}
	var mode={"class":"EndlessModeManager","bossesSpawnPercent":[-.25,.8,.25,1.3],"endlessBossFleet":{"BossFleetWaves":[{"BossFleetWaves":[10,20]},{"BossFleetWaves":[30]}],"PrefabToAddAfterMaxWaves":40}}
	var rng=RandomNumberGenerator.new()
	var heat=0.0
	var elapsed=0.0
	var finished=false
	var dispatches:Array=[]
	func pending_fleet(_group:String)->bool:return false
	func spawn_fleet(types,radius:float,objective_boss:bool=false,point=null,group:String=""):
		var positions:Array=[]
		for type in db.packed(types):
			var at=player.head+Vector2.from_angle(rng.randf()*TAU)*radius*48
			if point is Vector2:at=point
			positions.append(at)
			combat.enemies.append({"uid":combat.next_uid,"hp":1.0,"group":group,"kind":"AIBossUnit","prefab_type":int(type),"position":at,"objective":objective_boss})
			combat.next_uid+=1
		dispatches.append({"types":types.duplicate(true),"radius":radius,"objective_boss":objective_boss,"point":point,"group":group,"positions":positions,"heat":heat,"time":elapsed,"rng":rng.state})

func _initialize():call_deferred("execute")
func check(value:bool,label:String):
	checks.append({"passed":value,"label":label})
	if not value:push_error(label)
func same(expected,actual,label:String):
	comparisons+=1
	if expected!=actual and differences.size()<12:differences.append({"label":label,"expected":str(expected),"actual":str(actual)})
func fixture(optimized:bool)->Dictionary:
	var run=Session.new();run.rng.seed=20261027
	var director=Mission.new(run);director.use_endless_gate_keys=optimized
	return {"run":run,"director":director}
func state(lane:Dictionary)->Dictionary:
	var run=lane.run;var director=lane.director
	return {"dispatches":run.dispatches,"actors":run.combat.enemies,"destroyed":run.combat.destroyed,"next_uid":run.combat.next_uid,"mission_target":run.combat.mission_target,"mode":run.mode,"gates":director.gates,"endless_wave":director.endless_wave,"boss_pause":director.boss_pause,"events":director.event_log,"delayed":director.delayed,"rng":run.rng.state}.duplicate(true)

func execute():
	var unit=fixture(true).director
	var unit_ok=true
	for pair in [Vector2i.ZERO,Vector2i(1,2),Vector2i(0x7fffffff,0x7fffffff),Vector2i(-1,2)]:
		var expected="endless_%d_%d" % [pair.x,pair.y]
		unit_ok=unit_ok and unit.endless_gate_key(pair.x,pair.y)==expected and unit.endless_gate_key(pair.x,pair.y)==expected
	for pair in [[2147483648,0],[0,2147483648],[-2147483649,1],[1,-2147483649]]:
		var before=unit.endless_gate_keys.size()
		unit_ok=unit_ok and unit.endless_gate_key(pair[0],pair[1])=="endless_%d_%d" % pair and unit.endless_gate_keys.size()==before
	check(unit_ok,"Cold/warm keys and signed-32-bit fallback match original formatting exactly")
	for i in range(Mission.ENDLESS_GATE_KEY_LIMIT+100):
		same("endless_%d_%d" % [i,7],unit.endless_gate_key(i,7),"bounded key %d" % i)
	check(unit.endless_gate_keys.size()==Mission.ENDLESS_GATE_KEY_LIMIT,"Memo is bounded at 2048 entries and still formats uncached keys")
	var raw=fixture(false);var candidate=fixture(true)
	var heats=[-.5,0.0,.25,.250000001,.8,.800000001,4.9,1.1,0.0,5.0,5.000000001,8.75,2.0,9.5,9.5]
	for frame in heats.size():
		for lane in [raw,candidate]:
			var run=lane.run;var director=lane.director
			run.heat=heats[frame];run.elapsed=float(frame)*.37
			if frame==5:run.mode.bossesSpawnPercent.reverse()
			if frame==8:run.mode.bossesSpawnPercent.append(-.1)
			if frame==9:director.gates.erase("endless_0_0");director.gates["endless_100_0"]=false
			if frame==10:director.gates.clear()
			if frame==11:
				run.mode.bossesSpawnPercent=[.5,-.2,1.5]
				run.mode.endlessBossFleet.PrefabToAddAfterMaxWaves=50
			if frame==12:run.combat.destroyed.append({"kind":"AIBossUnit","group":"already_absent"})
			if frame==13:director.gates={"endless_9_0":false,"unrelated":true}
			if frame==14:director.delayed.append({"remaining":.01,"types":[99],"name":"delayed_probe"})
			# Production step retains threshold strictness, loop ordering, mutation
			# side effects, destruction callbacks and the delayed-event phase.
			director.step(float([1.0/60,.023,.05][frame%3]))
		same(state(raw),state(candidate),"Complete dispatch/actor/gate/RNG state frame %d" % frame)
	check(candidate.run.dispatches.size()>30,"Skipped rounds, reopened gates and growing wave payloads exercise actual dispatches")
	check(not candidate.director.endless_gate_keys.is_empty() and raw.director.endless_gate_keys.is_empty(),"Only optimized production dispatch populates the memo")
	check(differences.is_empty(),"Every per-frame payload, dispatch order, generated position, RNG and mission side effect matches exactly")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"comparisons":comparisons,"differences":differences,"dispatches":candidate.run.dispatches.size(),"scope":"Production MissionDirector.step with independent deterministic run stubs; only spawn materialization is replaced by recorded actors. Covers strict thresholds, unsorted/out-of-round percentages, heat jumps/regressions, live percentage mutation, gate erasure/clear/replacement, growing payloads, delayed dispatch phase, destruction callbacks and RNG. Direct key tests cover bounded memo and integer fallback. No full-game FPS claim."}
	FileAccess.open("res://artifacts/endless-gate-keys-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report));quit(0 if report.passed else 1)
