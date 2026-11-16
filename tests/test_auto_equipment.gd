extends SceneTree
const Player=preload("res://scripts/chain_centipede.gd")
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,title:String):
	checks.append({"name":title,"passed":ok})
	if not ok:push_error(title)
func execute():
	var db=preload("res://scripts/source_db.gd").new()
	var id=str(db.named("Core_Gun_Gatling").id)
	var other=str(db.named("Core_Gun_Cannon").id)
	for character in ["centipede","spider"]:
		var player=Player.new(db);player.configure_character(character)
		player.pending=[id,other]
		var result=player.auto_equip_pending()
		check(result.installed==2 and player.pending.is_empty() and player.parts.size()==3,"Distinct rewards install in free mounts: "+character)
		if character=="spider":check(player.parts[1].segment==1 and player.parts[2].segment==2,"Automatic spider mounting balances legs")
		var receiver:Dictionary=player.parts[1];var uid=int(receiver.feedback_uid);var mount=int(receiver.segment)
		player.pending=[id];result=player.auto_equip_pending()
		check(result.merged==1 and result.installed==0 and player.parts.size()==3 and receiver.fusion_level==2,"Incoming matching reward merges before growing: "+character)
		check(receiver.feedback_uid==uid and receiver.segment==mount,"Merge preserves receiving module identity and mount: "+character)
		player.configure_character(character)
		for tier in [1,2,3]:
			player.append_segment(id);player.parts[-1].fusion_level=tier
		player.refresh_upgrades();receiver=player.parts[1];uid=int(receiver.feedback_uid)
		player.pending=[id];result=player.auto_equip_pending()
		check(result.merged==3 and player.parts.size()==2 and receiver.fusion_level==4 and receiver.feedback_uid==uid,"Reward cascades through equal tiers to four while retaining target identity: "+character)
		player.pending=[id];player.auto_equip_pending()
		check(player.parts.size()==3 and receiver.fusion_level==4 and player.parts[-1].fusion_level==1,"Maximum tier remains intact and the next copy gets a free mount: "+character)
		player.configure_character(character);player.append_segment(id);receiver=player.parts[1]
		player.character_config.slot_cap=1
		check(player.can_auto_equip(id) and not player.can_auto_equip(other),"Full capacity accepts a merge but rejects a distinct weapon: "+character)
		player.pending=[other,id];result=player.auto_equip_pending()
		check(result.merged==1 and player.pending==[other] and receiver.fusion_level==2,"Available pair takes priority over a blocked reserve: "+character)
		check(player.parts.size()==2 and receiver.id==id,"Unplaceable reserve never replaces the equipped weapon: "+character)
		receiver.hp=0;player.pending=[id];result=player.auto_equip_pending()
		check(player.pending==[id] and receiver.hp==0 and result.merged==0,"Destroyed mounts are never consumed or revived by automatic fusion: "+character)
	check(not Player.new(db).can_auto_equip("missing-core"),"Invalid equipment cannot be accepted")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	FileAccess.open("res://artifacts/auto-equipment-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
