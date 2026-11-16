extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/chain_centipede.gd")
const Growth=preload("res://scripts/reward_growth_feedback.gd")
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"passed":ok,"name":label})
	if not ok:printerr("FAIL: ",label)
func execute():
	var db=DB.new()
	for character in ["centipede","spider"]:
		for family in preload("res://scripts/reward_pacing.gd").OFFENSIVE:
			var reward=db.kind("BlockReward").filter(func(r):return db.armament_variant(r)==family or (family=="drone_bay" and db.armament_variant(r)=="drone_unit") or (family=="mine" and db.armament_variant(r)=="mine_unit"))[0]
			var id=str(reward.blockCore)
			for tier in [0,1,2,3,4]:
				var body=Body.new(db);body.configure_character(character)
				if tier>0:
					for stage in range(1,tier+1):body.append_segment(id);body.parts[-1].fusion_level=stage
					body.refresh_upgrades()
				var before=body.parts.duplicate(true);var before_events=body.feedback_events.duplicate(true);var before_uid=body.feedback_next_uid
				var preview=Growth.preview(body,reward)
				check(body.parts==before and body.pending.is_empty() and body.feedback_events==before_events and body.feedback_next_uid==before_uid,"Preview never mutates body, inventory, identity or feedback: %s %s tier%d"%[character,family,tier])
				body.pending.append(id);var actual=body.auto_equip_pending()
				check(preview.installed==actual.installed and preview.merged==actual.merged and preview.remaining==actual.remaining and preview.body_delta==body.parts.size()-before.size(),"Displayed placement/fusion agrees with real auto-equipment: %s %s tier%d"%[character,family,tier])
				if tier==3:check(preview.upgrade_tier==4 and not preview.shape.is_empty(),"Three-tier cascade previews the real four-tier attack: "+family)
			var completed=Body.new(db);completed.configure_character(character);completed.append_segment(id);completed.parts[-1].fusion_level=4;completed.append_segment(id);completed.refresh_upgrades()
			check(Growth.preview(completed,reward).upgrade_tier==2,"An existing four-tier organ does not exaggerate a separate two-tier merge: "+family)
		var support=db.named("Reward_Block_Repair")
		if support.is_empty():support=db.kind("BlockReward").filter(func(r):return db.asset(r.blockCore).get("class")=="RepairCore")[0]
		var body=Body.new(db);body.configure_character(character);body.append_segment(support.blockCore)
		var info=Growth.preview(body,support)
		check(info.upgrade_tier==2 and info.shape.is_empty(),"Support fusion does not advertise an attack or extra wasps: "+character)
		body.pending.append(db.named("Core_Gun_Cannon").id)
		check(Growth.preview(body,support).deferred,"Existing inventory uses a conservative description: "+character)
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	DirAccess.make_dir_recursive_absolute("res://artifacts/growth-20261106")
	FileAccess.open("res://artifacts/growth-20261106/feedback-tests.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
