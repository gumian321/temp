extends "res://tests/test_reward_pacing.gd"
## Offer-count audit only; this does not simulate battle time or grant income.
const OUTPUT="res://artifacts/growth-20261106/"
const Pilot=preload("res://scripts/conservative_pilot.gd")
func routes()->Array:return ["tesla","gatling","cannon"]
func profiles()->Array:return [false,true]
func seed_count()->int:return 6
func draw_count()->int:return 36
func require_completion()->bool:return false
func audit_name()->String:return "three-routes"
func execute():
	db=DB.new();DirAccess.make_dir_recursive_absolute(OUTPUT)
	var cases:Array=[]
	for route in routes():
		for unlocked in profiles():
			for seed_value in seed_count():
				var f=fixture(61300+seed_value,unlocked);var milestones={};var copies=0;var trace:Array=[]
				var pilot=Pilot.new();pilot.game={"db":db,"player":f.player,"run":f.run,"combat":f.battle};pilot.route_variant=route
				for hand in draw_count():
					f.run.rewards.enqueue(true);var offers=f.run.roll_rewards()
					var chosen:Dictionary={};var highest=-INF
					for reward in offers:
						var value=pilot.reward_score(reward)
						if value>highest:highest=value;chosen=reward
					if chosen.is_empty():break
					if chosen.get("class")=="BlockReward" and f.run.rewards.pacing.variant(chosen)==route:copies+=f.player.reward_module_count(chosen)
					f.run.take_reward(chosen);f.player.auto_equip_pending()
					var tier=0
					for i in range(1,f.player.parts.size()):
						if f.run.rewards.pacing.variant(db.asset(f.player.parts[i].id))==route:tier=maxi(tier,int(f.player.parts[i].get("fusion_level",1)))
					if tier>0 and not milestones.has(str(tier)):milestones[str(tier)]=hand+1
					trace.append({"hand":hand+1,"chosen":chosen.id,"family":f.run.rewards.pacing.variant(chosen),"tier":tier,"parts":f.player.parts.size()-1})
				cases.append({"route":route,"all_unlocked":unlocked,"seed":61300+seed_value,"milestones_hands":milestones,"copies":copies,"trace":trace})
				pilot.free()
	var tag=OS.get_environment("RBPEW_GROWTH_AUDIT_TAG").validate_filename()
	if tag.is_empty():tag="current"
	tag+="-"+audit_name()
	var report={"scope":"Real reward draws using the shared external route-choice policy and legal auto-fusion, per seed; no combat/economy/time simulation. Not a ten-minute survival claim.","hands_per_case":draw_count(),"cases":cases,"passed":not require_completion() or cases.all(func(c):return c.milestones_hands.has("4"))}
	FileAccess.open(OUTPUT+tag+"-offers.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	for route in routes():
		var subset=cases.filter(func(c):return c.route==route)
		print(JSON.stringify({"route":route,"cases":subset.size(),"tier3":subset.filter(func(c):return c.milestones_hands.has("3")).size(),"tier4":subset.filter(func(c):return c.milestones_hands.has("4")).size(),"tier4_hands":subset.map(func(c):return c.milestones_hands.get("4",-1))}))
	if not report.passed:printerr("ERROR: At least one unlocked skill cannot complete its fusion route")
	quit(0 if report.passed else 1)
