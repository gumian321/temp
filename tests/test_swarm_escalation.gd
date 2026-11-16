extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/chain_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
const Run=preload("res://scripts/run_state.gd")
const Store=preload("res://scripts/save_store.gd")
const Pressure=preload("res://scripts/swarm_pressure.gd")
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func execute():
	var db=DB.new()
	var save=Store.new(db,"user://swarm-escalation.json",false)
	var player=Body.new(db);var battle=Battle.new(db,player)
	var run=Run.new(db,save,player,battle,db.named("Endless Mission"),0)
	var samples:Array=[];var max_mobile=0;var fodder=0;var first_pack=-1.0
	# Fixed-step route, fresh progression, normal health/damage and actual rewards.
	# No human-play or natural-time rendering/FPS claim.
	for frame in 5400:
		var dt=1.0/30
		var target=battle.nearest(player.head,1000)
		player.step(dt,Vector2.from_angle(run.elapsed*.035),false)
		battle.step(dt,target.get("position",player.head+Vector2.RIGHT*600),false)
		run.step(dt)
		if run.packs>0:
			if first_pack<0:first_pack=run.elapsed
			var offers=run.roll_rewards()
			if not offers.is_empty():
				var selected=offers[0]
				for offer in offers:
					if offer.get("class","")=="BlockReward" and db.asset(offer.get("blockCore","")).has("coreProjectile"):selected=offer;break
				run.take_reward(selected)
				player.auto_equip_pending()
		max_mobile=maxi(max_mobile,run.encounters.mobile_count())
		for e in battle.enemies:
			if e.get("swarm_fodder",false):fodder+=1;break
		if frame%300==0:samples.append({"time":run.elapsed,"mobile":run.encounters.mobile_count(),"nearby":Pressure.local_count(battle,player.head),"kills":battle.kills,"parts":player.parts.size(),"health":player.parts[0].hp,"opened":run.opened})
		battle.audio_events.clear();player.feedback_events.clear()
		if frame%300==0:await process_frame
		if run.finished:break
	check(max_mobile>=10,"Normal spawn rules produce packs rather than isolated opening enemies")
	check(max_mobile<=Pressure.MAX_MOBILE+run.encounters.MAX_SPECIALS,"Normal mobile population stays bounded including encounter births")
	check(fodder>0,"Extra waves create actual independent low-health fodder")
	check(first_pack>0 and first_pack<=20.0,"Dense opening supplies its first real reward within twenty seconds")
	check(battle.kills>=10,"Fresh loadout can kill a group under the denser opening")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"samples":samples,"elapsed":run.elapsed,"finished":run.finished,"kills":battle.kills,"max_mobile":max_mobile,"first_pack":first_pack,"opened":run.opened,"scope":"Fixed-step 180-second maximum route, fresh progression, normal health/damage/rewards and one automatic offensive choice per pack. No cave attached in this mechanism test; not human completion or natural-time FPS."}
	DirAccess.make_dir_recursive_absolute("res://artifacts/combat-escalation-20261106")
	FileAccess.open("res://artifacts/combat-escalation-20261106/swarm.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
