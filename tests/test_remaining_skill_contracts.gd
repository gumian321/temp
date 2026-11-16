extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/chain_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
var checks:Array=[]
func check(ok:bool,label:String):
	checks.append({"passed":ok,"name":label})
	if not ok:printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	DirAccess.make_dir_recursive_absolute("res://artifacts/skills15-20261107")
	var db=DB.new()
	for character in ["centipede","spider"]:
		var player=Body.new(db);player.configure_character(character)
		var ui=preload("res://scripts/reward_choice.gd").new();ui.game={"db":db,"player":player}
		for reward in db.kind("BlockReward").filter(func(r):return int(r.get("coresCount",1))>1):
			check(ui.reward_title(reward).ends_with("×"+str(player.reward_module_count(reward))),"Card title matches the actual single-module rule: %s %s"%[character,reward.name])
		ui.free()
	var player=Body.new(db);var flame=db.named("Core_Gun_Flame Thrower");player.append_segment(flame.id)
	var battle=Battle.new(db,player);var origin=player.weapon_origin(1)
	var enemy=battle.spawn(db.pool["250"],origin+Vector2(120,0));enemy.hp=1000;enemy.max_hp=1000;enemy.mission_controlled=true
	var shield=db.named("Core_Shield")
	enemy.guns=[{"id":shield.id,"shield":float(shield.maxShieldHealth),"shield_delay":0.0}]
	var shield_before=float(enemy.guns[0].shield)
	battle.special.continuous(flame,origin,Vector2.RIGHT,true,{},0,.1,"player:1")
	check(enemy.hp<1000 and float(enemy.guns[0].shield)==shield_before,"Friendly heated breath bypasses shields as its existing description promises")
	var hp=float(enemy.hp)
	battle.hit_enemy(enemy,{"position":origin,"previous":origin,"velocity":Vector2.RIGHT,"data":{"class":"BasicProjectile"},"damage":10.0,"shield_damage":10.0,"friendly":true,"chips":{},"pierce":1,"hit":[]})
	check(enemy.hp==hp and float(enemy.guns[0].shield)<shield_before,"Ordinary projectiles still hit the protecting shield")
	var sparse_damage:Array=[]
	for tier in range(1,5):
		var solo=Body.new(db);solo.append_segment(flame.id);solo.parts[1].fusion_level=tier;solo.refresh_upgrades()
		var combat=Battle.new(db,solo);var at=solo.weapon_origin(1)
		var victim=combat.spawn(db.pool["250"],at+Vector2(120,0));victim.hp=10000;victim.max_hp=10000;victim.guns=[];victim.components=[]
		combat.special.continuous(flame,at,Vector2.RIGHT,true,{},solo.attack_boost(1,flame),.1,"player:1")
		sparse_damage.append(10000.0-victim.hp)
		if tier>1:check(sparse_damage[-1]>=sparse_damage[-2],"An on-axis target does not lose flame damage after fusion: tier%d"%tier)
	var save=preload("res://scripts/save_store.gd").new(db,"user://late-growth.json",false)
	var body=Body.new(db);var gun=db.named("Reward_Block_Gun_Tesla");body.append_segment(gun.blockCore)
	var combat=Battle.new(db,body);var run=preload("res://scripts/run_state.gd").new(db,save,body,combat,db.named("Survival Mission"),0)
	run.opened=12;run.elapsed=240;run.rewards.pacing.record_choice(gun)
	var available=run.rewards.candidates(db.stores.RewardDataStore.allRewardPacksList)
	check(not run.rewards.pacing.growth_candidate(available,run.rewards.pacing.context(),[]).is_empty(),"A late route switch can obtain its first fusion material in the next ordinary supply")
	var opening_body=Body.new(db);var opening_battle=Battle.new(db,opening_body)
	var opening_save=preload("res://scripts/save_store.gd").new(db,"user://opening-variety.json",false)
	opening_save.state.unlocked=db.catalog.values().filter(func(r):return str(r.get("class","")).ends_with("Reward") and not r.get("retired",false)).map(func(r):return r.id)
	var opening_run=preload("res://scripts/run_state.gd").new(db,opening_save,opening_body,opening_battle,db.named("Survival Mission"),0)
	opening_run.rewards.enqueue(true);var options=opening_run.roll_rewards()
	var has_starter=options.any(func(r):return r.get("class")=="BlockReward" and opening_run.rewards.pacing.variant(r) in opening_run.rewards.pacing.OPENING_ROUTES)
	var has_other=options.any(func(r):return r.get("class")=="BlockReward" and opening_run.rewards.pacing.variant(r) in opening_run.rewards.pacing.OFFENSIVE and opening_run.rewards.pacing.variant(r) not in opening_run.rewards.pacing.OPENING_ROUTES)
	check(has_starter and has_other,"A researched profile sees a familiar starter and a different unlocked route in its shuffled first hand")
	var pilot=preload("res://scripts/conservative_pilot.gd").new();pilot.game={"db":db,"player":body,"run":run,"combat":combat};pilot.route_variant="tesla"
	var off_route=db.named("Reward_Block_Gun_Cannon");run.offers=[off_route]
	if pilot.has_method("preferred_reward"):
		check(pilot.preferred_reward(run.offers).is_empty(),"A focused external pilot recycles an off-route-only pack instead of accidentally changing the tested route")
	else:check(false,"The focused pilot requires a shared recycle-aware choice policy")
	pilot.free()
	var starter=Body.new(db);var starter_combat=Battle.new(db,starter)
	var starter_run=preload("res://scripts/run_state.gd").new(db,save,starter,starter_combat,db.named("Survival Mission"),0)
	var starter_pilot=preload("res://scripts/conservative_pilot.gd").new();starter_pilot.game={"db":db,"player":starter,"run":starter_run,"combat":starter_combat};starter_pilot.route_variant="nuke"
	check(starter_pilot.preferred_reward([db.named("Reward_Block_Shield"),gun]).get("id","")==gun.id,"A rare-route external pilot acquires its first available attacker before stacking support")
	starter_pilot.free()
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"sparse_flame_damage":sparse_damage}
	FileAccess.open("res://artifacts/skills15-20261107/contracts.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"failures":checks.filter(func(c):return not c.passed)}));quit(0 if report.passed else 1)
