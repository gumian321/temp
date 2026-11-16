extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/chain_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
const Evolution=preload("res://scripts/combat_evolution.gd")
const Feedback=preload("res://scripts/weapon_feedback.gd")
const Pressure=preload("res://scripts/swarm_pressure.gd")
var checks:Array=[]
var samples:Array=[]
var db
const CORES={"gatling":"Core_Gun_Gatling","shotgun":"Core_Gun_Shotgun","cannon":"Core_Gun_Cannon","flak":"Core_Gun_Flak","rail":"Core_Gun_Sniper","tesla":"Core_Gun_Tesla","emp":"Core_Gun_EMP","rocket":"Core_Gun_Rocket","nuke":"Core_Gun_Nuke","sonic":"Core_Gun_SonicWave","blackhole":"Core_Gun_BlackHoler"}
class Wall extends RefCounted:
	var enabled=true
	func dig():pass
	func ray_clear(start:Vector2,end:Vector2)->bool:return (start.x<90)==(end.x<90)
	func wall_hit(_start:Vector2,_end:Vector2,_radius:float=0)->Dictionary:return {}

func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func fixture(key:String,tier:int)->Dictionary:
	var core=db.named(CORES[key]) if CORES.has(key) else db.asset("expanded_"+key+"_core")
	var player=Body.new(db)
	player.add_piece(core.id,player.next_segment_cell())
	player.parts[1].fusion_level=tier
	player.refresh_upgrades()
	for part in player.parts:part.cooldown=10000.0
	var battle=Battle.new(db,player)
	battle.drones.clear()
	return {"player":player,"battle":battle,"core":core,"origin":player.weapon_origin(1)}
func shoot(f:Dictionary):
	f.battle.fire(f.core,f.origin,Vector2.RIGHT,true,{},f.player.attack_boost(1,f.core),false,0,1,"player:1")
func flush(f:Dictionary,seconds:float):
	for frame in ceili(seconds*120):f.battle.evolution.step(1.0/120,true)
func enemy(f:Dictionary,at:Vector2)->Dictionary:
	var e=f.battle.spawn(db.pool["250"],at)
	e.hp=1000000.0;e.max_hp=e.hp;e.guns=[];e.mission_controlled=true
	return e
func execute():
	db=DB.new()
	var before=JSON.stringify(db.catalog)
	for key in ["gatling","shotgun","cannon","flak","emp","sonic","blackhole","toxin","boneblade","parasite"]:
		var last_count=0
		for tier in range(1,5):
			var f=fixture(key,tier)
			check(not f.core.is_empty(),"Core exists: "+key)
			shoot(f);flush(f,.5)
			var shots=f.battle.mutation_weapons.shots if f.core.has("mutation_weapon") else f.battle.bullets
			var count=shots.size()
			var expected=int(Evolution.value(key,"lanes",tier))*int(f.core.get("barrageProjectileCount",1))
			check(count==expected,"Actual %s tier %d volley count %d/%d"%[key,tier,count,expected])
			var damage=0.0
			for shot in shots:damage+=float(shot.damage)
			var data=db.asset(f.core.coreProjectile)
			var budget=float(data.projectileDamage.hullDamage)*(1.0+f.player.attack_boost(1,f.core))*int(f.core.get("barrageProjectileCount",1))
			var main_share=1.0-float(Evolution.value(key,"echo_share",tier,0.0))
			check(is_equal_approx(damage,budget*main_share),"Fusion budget is distributed once: %s tier %d"%[key,tier])
			check(count>=last_count,"Attack density grows: %s tier %d"%[key,tier])
			last_count=count
			samples.append({"family":key,"tier":tier,"shots":count,"main_damage_budget":damage})
	for tier in range(1,5):
		var f=fixture("tesla",tier)
		var targets:Array=[]
		for row in 4:
			for col in 6:targets.append(enemy(f,f.origin+Vector2(100+col*40,-72+row*48)))
		shoot(f);flush(f,.6)
		var hit=targets.filter(func(e):return e.hp<e.max_hp)
		var maximum=int(Evolution.value("tesla","targets",tier))
		check(hit.size()==maximum,"Lightning reaches its distinct-target budget at tier %d: %d/%d"%[tier,hit.size(),maximum])
		check(f.battle.statistics.stat_BulletsFired==hit.size(),"Lightning never hits one victim twice per release: tier %d"%tier)
		check(f.battle.evolution.pending.is_empty(),"Lightning propagation terminates: tier %d"%tier)
		var solo=fixture("tesla",tier)
		var target=enemy(solo,solo.origin+Vector2(120,0))
		shoot(solo);flush(solo,.5)
		check(is_equal_approx(target.max_hp-target.hp,20.0*(1.0+solo.player.attack_boost(1,solo.core))),"Sparse lightning retains its single-target fusion damage: tier %d"%tier)
		samples.append({"family":"tesla","tier":tier,"unique_targets":hit.size()})
	var blocked=fixture("tesla",4)
	blocked.origin=Vector2.ZERO
	var front=enemy(blocked,Vector2(60,0));var behind=enemy(blocked,Vector2(120,0))
	blocked.battle.terrain=Wall.new()
	shoot(blocked);flush(blocked,.5)
	samples.append({"family":"wall_probe","front_hp":front.hp,"behind_hp":behind.hp,"cave_enabled":blocked.battle.cave_enabled()})
	check(front.hp<front.max_hp and behind.hp==behind.max_hp,"Lightning roots and propagation respect cave walls")
	var moved=fixture("gatling",4)
	shoot(moved)
	var queued=moved.battle.evolution.pending.size()
	moved.battle.evolution.step(0,true)
	check(moved.battle.evolution.pending.size()==queued,"Paused simulation does not dispatch a volley")
	moved.battle.evolution.step(.1,false)
	check(moved.battle.evolution.pending.size()==queued,"Disabling player weapons freezes queued organ fire")
	moved.player.remove_parts([1]);flush(moved,.5)
	check(moved.battle.bullets.size()==1 and moved.battle.evolution.pending.is_empty(),"Destroyed organs cancel their remaining real shots")
	var reordered=fixture("gatling",4)
	reordered.player.add_piece(reordered.core.id,reordered.player.next_segment_cell())
	reordered.player.parts[2].fusion_level=4
	var uid=int(reordered.player.parts[2].feedback_uid)
	reordered.battle.fire(reordered.core,reordered.player.weapon_origin(2),Vector2.RIGHT,true,{},reordered.player.attack_boost(2,reordered.core),false,0,1,"player:2")
	reordered.player.remove_parts([1]);flush(reordered,.5)
	check(reordered.player.parts[1].feedback_uid==uid and reordered.battle.bullets.size()==5,"Queued volleys follow stable organ identity across index changes")
	var original=db.asset(db.named("Core_Gun_Tesla").coreProjectile)
	check(original.targetPiercingCount==2 and JSON.stringify(db.catalog)==before,"Attack shapes never mutate shared weapon/projectile catalog data")
	var p=fixture("gatling",1)
	var fodder=enemy(p,p.origin+Vector2(180,0))
	var raw=JSON.stringify(fodder.unit)
	var original_unit=fodder.unit
	Pressure.prepare_fodder(fodder)
	check(fodder.hp==450000.0 and fodder.recovery_weight==.25 and JSON.stringify(original_unit)==raw,"Extra fodder has independent health and economy without catalog mutation")
	check(Pressure.target(0)>=4 and Pressure.target(20)==10 and Pressure.target(60)>=20 and Pressure.target(130)>=40 and Pressure.target(360)<=Pressure.MAX_MOBILE,"Swarm pressure grows from opening packs to bounded late waves")
	for tier in range(1,5):
		var rocket=fixture("rocket",tier)
		shoot(rocket)
		for frame in 160:rocket.battle.step(1.0/120,Vector2(900,0),false)
		check(int(rocket.battle.statistics.stat_BulletsFired)==int(rocket.core.barrageProjectileCount)*int(Evolution.value("rocket","lanes",tier)),"Real barrage scheduler emits all rocket groups: tier %d"%tier)
		check(rocket.battle.barrages.is_empty() and rocket.battle.evolution.pending.is_empty(),"Rocket scheduling drains without nested salvos: tier %d"%tier)
		var rail=fixture("rail",tier)
		enemy(rail,rail.origin+Vector2(120,0))
		shoot(rail);flush(rail,.5)
		check(rail.battle.effects.filter(func(fx):return fx.kind=="chain" and fx.fx_family=="rail").size()==int(Evolution.value("rail","lanes",tier)),"Real rail pulses are distinct at tier %d"%tier)
		var flame_core=db.named("Core_Gun_Flame Thrower")
		var flame=fixture("gatling",tier)
		flame.player.parts[1].id=flame_core.id
		flame.battle.special.continuous(flame_core,flame.origin,Vector2.RIGHT,true,{},flame.player.attack_boost(1,flame_core),.1,"player:1")
		check(flame.battle.effects.filter(func(fx):return fx.kind=="flame").size()==int(Evolution.value("flame","lanes",tier)),"Flame has real independently clipped streams: tier %d"%tier)
		var mines=fixture("gatling",tier)
		mines.player.parts[1].id=db.named("Core_MinesField").id
		mines.player.parts[1].cooldown=0
		mines.battle.special.step(.01)
		check(mines.battle.special.mines.size()==int(Evolution.value("mine","reload_count",tier)),"Mine evolution deploys multiple real slots: tier %d"%tier)
		check(mines.battle.special.mine_slots(1).size()==mines.battle.special.mines.size(),"Evolved mine slots are distinct: tier %d"%tier)
		var drones=fixture("gatling",tier)
		var bay=db.named("Core_Drones_Attack")
		drones.player.parts[1].id=bay.id
		drones.battle.ensure_drones(1,bay)
		check(drones.battle.drones.size()==int(bay.DroneCount)+int(Evolution.value("drone","extra",tier,0)),"Wasp evolution creates real extra drones: tier %d"%tier)
	var merged=fixture("gatling",1)
	for extra in 7:merged.player.pending.append(merged.core.id)
	merged.player.auto_equip_pending()
	merged.origin=merged.player.weapon_origin(1)
	shoot(merged);flush(merged,.5)
	check(merged.player.parts.size()==2 and merged.player.parts[1].fusion_level==4 and merged.battle.bullets.size()==5,"Eight real reward modules auto-merge into a five-stream fourth-tier organ")
	var echo=fixture("cannon",4)
	var echo_target=enemy(echo,echo.origin+Vector2(100,0))
	shoot(echo)
	var bomb=echo.battle.bullets[0]
	echo.battle.hit_enemy(echo_target,bomb)
	var first_damage=echo_target.max_hp-echo_target.hp
	var blasts=echo.battle.evolution.pending.filter(func(job):return job.kind=="blast").size()
	flush(echo,.5)
	check(blasts==2 and echo_target.max_hp-echo_target.hp>first_damage,"Cannon aftershocks are delayed real damage")
	check(echo.battle.evolution.pending.is_empty(),"Aftershocks terminate without recursive explosions")
	var chained=fixture("tesla",1)
	var chip_targets:Array=[]
	for i in 8:chip_targets.append(enemy(chained,chained.origin+Vector2(100+i*35,0)))
	chained.battle.fire(chained.core,chained.origin,Vector2.RIGHT,true,{4:2},chained.player.attack_boost(1,chained.core),false,0,1,"player:1")
	flush(chained,.6)
	check(chip_targets.filter(func(e):return e.hp<e.max_hp).size()==5,"Chain chips still extend the real propagation depth and target budget")
	var abandoned=fixture("rocket",4)
	shoot(abandoned);flush(abandoned,.15)
	var fired=int(abandoned.battle.statistics.stat_BulletsFired)
	abandoned.player.remove_parts([1])
	abandoned.battle.step(.25,Vector2(900,0),false)
	check(abandoned.battle.barrages.is_empty() and int(abandoned.battle.statistics.stat_BulletsFired)==fired,"Destroyed organs also cancel their native timed rocket barrages")
	var wall_mines=fixture("gatling",4)
	wall_mines.player.parts[1].id=db.named("Core_MinesField").id
	wall_mines.player.parts[1].cooldown=0
	wall_mines.battle.special.step(.01)
	wall_mines.battle.terrain=Wall.new()
	wall_mines.battle.special.step(.01)
	check(wall_mines.battle.special.mines.all(func(m):return wall_mines.battle.terrain.ray_clear(wall_mines.player.parts[1].position,m.position)),"Moving anchored eggs cannot remain on the other side of a cave wall")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"samples":samples}
	DirAccess.make_dir_recursive_absolute("res://artifacts/combat-escalation-20261106")
	FileAccess.open("res://artifacts/combat-escalation-20261106/mechanics.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"failures":checks.filter(func(c):return not c.passed)}))
	quit(0 if report.passed else 1)
