extends SceneTree
## Controlled combat bench. Gear/targets are staged here; not a growth/survival run.
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/chain_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
const Feedback=preload("res://scripts/weapon_feedback.gd")
const ROUTES=["shotgun","flak","sniper","emp","flame","rocket","nuke","sonic","blackhole","mine","mine_spawner","drone_bay","toxin","boneblade","parasite"]
var checks:Array=[]
func check(ok:bool,label:String):
	checks.append({"passed":ok,"name":label})
	if not ok:printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func core_for(db,key:String)->Dictionary:
	var cards=db.kind("BlockReward").filter(func(r):
		var variant=db.armament_variant(r)
		return {"drone_unit":"drone_bay","mine_unit":"mine"}.get(variant,variant)==key)
	return db.asset(cards[0].blockCore)
func fixture(db,key:String,tier:int)->Dictionary:
	var core=core_for(db,key);var player=Body.new(db);player.append_segment(core.id)
	player.parts[1].fusion_level=tier;player.refresh_upgrades();player.parts[0].cooldown=100000
	var battle=Battle.new(db,player);battle.rng.seed=71107
	var origin=player.weapon_origin(1);var targets:Array=[]
	for ring in [48.0,96.0,144.0,188.0,232.0]:
		for index in 8:
			var target=battle.spawn(db.pool["250"],origin+Vector2.from_angle(index*TAU/8)*ring)
			target.hp=1000000.0;target.max_hp=target.hp;target.guns=[];target.mission_controlled=true
			target.components=[];target.moving_speed=0.0;target.rotation_speed=0.0;target.heat_speed=0.0
			target.movement={"enginePower":0.0,"rotEngineModifier":0.0}
			target.unit=target.unit.duplicate(true)
			for field in ["movementSpeed","moveSpeed","rotationSpeed"]:target.unit[field]=0.0
			targets.append(target)
	return {"player":player,"battle":battle,"core":core,"targets":targets,"origin":origin}
func execute():
	DirAccess.make_dir_recursive_absolute("res://artifacts/skills15-20261107")
	var db=DB.new();var rows:Array=[];var before=JSON.stringify(db.catalog)
	for key in ROUTES:
		var route_rows:Array=[]
		for tier in range(1,5):
			var f=fixture(db,key,tier);var maximum_shots=0;var maximum_mines=0;var maximum_drones=0
			for frame in 480:
				f.player.step(1.0/60,Vector2.ZERO,false)
				if key=="mine_spawner":f.player.velocity=Vector2.RIGHT*90 # Readiness input for this staged bench only.
				f.battle.step(1.0/60,f.origin+Vector2.RIGHT*500,false)
				maximum_shots=maxi(maximum_shots,f.battle.bullets.size()+f.battle.mutation_weapons.shots.size())
				maximum_mines=maxi(maximum_mines,f.battle.special.mines.size());maximum_drones=maxi(maximum_drones,f.battle.drones.size())
			var damage=0.0;var victims=0
			for enemy in f.targets:
				damage+=enemy.max_hp-enemy.hp
				if enemy.hp<enemy.max_hp:victims+=1
			check(damage>0,"A real %s tier%d attack damages staged hostile targets"%[key,tier])
			route_rows.append({"tier":tier,"damage":damage,"victims":victims,"max_projectiles":maximum_shots,"max_mines":maximum_mines,"max_drones":maximum_drones})
			await process_frame
		rows.append({"route":key,"tiers":route_rows})
		for index in range(1,4):check(route_rows[index].damage>=route_rows[index-1].damage,"Each fusion preserves staged throughput: %s tier%d"%[key,index+1])
		check(route_rows[3].damage>route_rows[0].damage,"Fourth-tier %s improves eight-second combat throughput"%key)
	check(before==JSON.stringify(db.catalog),"All combat benches leave shared weapon definitions unchanged")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"routes":rows,"scope":"Staged default body with exactly one selected organ; 40 durable stationary hostile targets without suicide triggers and eight seconds of real Combat.step per tier. Head weapon disabled. Confirms actual damage/coverage/summons; not normal rewards, ten-minute survival or FPS."}
	FileAccess.open("res://artifacts/skills15-20261107/damage-bench.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"failures":checks.filter(func(c):return not c.passed)}));quit(0 if report.passed else 1)
