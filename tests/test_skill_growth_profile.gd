extends SceneTree
## Buy research through normal prices/prerequisites in an isolated copied profile.
func _initialize():call_deferred("execute")
func execute():
	var db=preload("res://scripts/source_db.gd").new()
	var save=preload("res://scripts/save_store.gd").new(db,"user://skills-profile.json",false)
	save.state=JSON.parse_string(FileAccess.get_file_as_string("res://artifacts/skills15-20261107/profile-original.json"))
	var initial_meta=int(save.state.meta);var purchased:Array=[]
	# This existing profile has earned enough currency. No debug unlock or grants.
	for pass_index in 30:
		var changed=false
		for node in db.research:
			for index in node.nodeRewardsList.size():
				if node.nodeRewardsList[index] in save.state.unlocked:continue
				var price=save.research_price(node,index)
				if save.unlock_research(node,index):
					purchased.append({"reward":node.nodeRewardsList[index],"price":price});changed=true
		if not changed:break
	var routes:Array=[];var legal=true
	var pacing=preload("res://scripts/reward_pacing.gd")
	for route in pacing.OFFENSIVE:
		var matches=db.kind("BlockReward").filter(func(r):
			var key=db.armament_variant(r)
			return {"drone_unit":"drone_bay","mine_unit":"mine"}.get(key,key)==route)
		var acquired=matches.any(func(r):return save.available(r.id))
		legal=legal and acquired
		routes.append({"variant":route,"title":db.title(matches[0]),"available":acquired})
	var output="res://artifacts/skills15-20261107/"
	FileAccess.open(output+"profile-ready.json",FileAccess.WRITE).store_string(JSON.stringify(save.state))
	var report={"passed":legal,"initial_meta":initial_meta,"remaining_meta":save.state.meta,"purchased":purchased,"routes":routes,"scope":"Copied existing progress; normal research purchases spend existing currency and obey prerequisite checks. No injected battle equipment or debug unlock."}
	FileAccess.open(output+"research-profile.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if legal else 1)
