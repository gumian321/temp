extends "res://tests/test_reward_pacing.gd"
func execute():
	db=DB.new()
	var start=fixture(114,true);var opening_tesla=db.named("Reward_Block_Gun_Tesla")
	start.run.rewards.enqueue(true);start.run.offers=[opening_tesla]
	check(start.run.take_reward(opening_tesla),"A genuine first organ establishes the opening route")
	start.player.auto_equip_pending();start.run.rewards.enqueue(true)
	var second=start.run.roll_rewards()
	check(second.size()==3 and second[0].get("blockCore","")==opening_tesla.blockCore and second.slice(1).any(func(r):return r.get("class")=="BlockReward" and start.run.rewards.pacing.variant(r)!= "tesla"),"The next ordinary supply can make the first two-tier organ while retaining a new route")
	check(start.run.take_reward(second[0]),"The first fusion material is a normal selectable reward")
	start.player.auto_equip_pending()
	check(int(start.player.parts[1].fusion_level)==2 and start.run.rewards.pacing.growth_candidate(start.run.rewards.candidates(db.stores.RewardDataStore.allRewardPacksList),start.run.rewards.pacing.context(),[]).is_empty(),"The opening guarantee stops once its actual two-tier fusion succeeds")
	var f=fixture(724,true);var tesla=db.named("Reward_Block_Gun_Tesla");var cannon=db.named("Reward_Block_Gun_Cannon")
	f.player.append_segment(tesla.blockCore);f.run.rewards.pacing.record_choice(tesla);f.run.opened=3
	f.run.rewards.pacing.history=[["organ:tesla"],["organ:tesla"]]
	f.run.rewards.enqueue(true);var cards=f.run.roll_rewards()
	check(cards.size()==3 and cards[0].get("class")=="BlockReward" and cards[0].blockCore==tesla.blockCore,"A three-hand material drought can return the selected organ despite offer anti-repeat")
	check(cards.map(func(r):return f.run.rewards.pacing.family(r)).size()==3 and cards.filter(func(r):return f.run.rewards.pacing.variant(r)=="tesla").size()==1,"The material choice leaves two distinct alternatives")
	var stamp=f.run.rewards.pacing.last_growth_hand;var state=f.run.rng.state
	for i in 8:f.run.roll_rewards()
	check(f.run.rng.state==state and f.run.rewards.pacing.last_growth_hand==stamp,"Reopening the same reward never advances the material schedule")
	f.player.append_segment(cannon.blockCore);f.run.rewards.pacing.record_choice(cannon)
	check(f.run.rewards.pacing.focus_variant=="cannon","Choosing another offensive organ changes the material direction")
	var upgrade=db.catalog.values().filter(func(r):return "LevelUp" in str(r.get("class","")) and f.run.rewards.pacing.variant(r)=="tesla")[0]
	f.run.rewards.pacing.record_choice(upgrade)
	check(f.run.rewards.pacing.focus_variant=="cannon","A backup weapon upgrade does not hijack the chosen organ direction")
	f.run.opened+=3
	for part in f.player.parts.slice(1):
		if part.id==cannon.blockCore:part.fusion_level=4
	f.player.refresh_upgrades()
	var pool=f.run.rewards.candidates(db.stores.RewardDataStore.allRewardPacksList)
	check(f.run.rewards.pacing.growth_candidate(pool,f.run.rewards.pacing.context(),[]).is_empty(),"A completed four-tier route releases its guaranteed-material slot")
	for part in f.player.parts.slice(1):
		if part.id==cannon.blockCore:part.fusion_level=1
	var unlocked=f.save.state.unlocked.duplicate()
	f.save.state.disabled=db.kind("BlockReward").filter(func(r):return r.blockCore==cannon.blockCore).map(func(r):return r.id)
	check(f.run.rewards.pacing.growth_candidate(pool,f.run.rewards.pacing.context(),[]).is_empty() and f.save.state.unlocked==unlocked,"Material continuity respects excluded cards without changing permanent unlocks")
	var opening=fixture(925);var seen:Dictionary={}
	for hand in 6:
		opening.run.rewards.enqueue(true);var options=opening.run.roll_rewards()
		for reward in options:
			if reward.get("class")=="BlockReward":seen[opening.run.rewards.pacing.variant(reward)]=true
		opening.run.rewards.recycle()
	check(["tesla","gatling","cannon"].all(func(key):return seen.has(key)),"The three starter routes are discoverable through genuine opening hands")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	DirAccess.make_dir_recursive_absolute("res://artifacts/growth-20261106")
	FileAccess.open("res://artifacts/growth-20261106/pacing-tests.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
