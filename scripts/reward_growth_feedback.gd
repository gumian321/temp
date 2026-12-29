extends RefCounted
## Preview normal auto-fusion on an isolated body; never grant a reward here.
const Evolution=preload("res://scripts/combat_evolution.gd")
const Feedback=preload("res://scripts/weapon_feedback.gd")

static func preview(player,reward:Dictionary)->Dictionary:
	if reward.get("class")!="BlockReward" or not player.has_method("auto_equip_pending"):return {}
	# An existing reserve can contain unrelated placements. Keep its description
	# conservative instead of attributing those operations to this card.
	if not player.pending.is_empty():return {"deferred":true,"amount":player.reward_module_count(reward)}
	var body=load("res://scripts/chain_centipede.gd").new(player.db)
	body.character_id=player.character_id;body.character_config=player.character_config.duplicate(true)
	body.character_reset_serial=player.character_reset_serial;body.feedback_next_uid=player.feedback_next_uid
	body.parts=player.parts.duplicate(true);body.pending=[];body.levels=player.levels.duplicate(true);body.stats=player.stats.duplicate(true)
	body.supply_growth=player.supply_growth;body.hq_weapon=player.hq_weapon
	body.fragment_recovery.groups=player.detached_fragments.duplicate(true)
	var previous:Dictionary={}
	for part in player.parts:previous[int(part.feedback_uid)]=int(part.get("fusion_level",1))
	for i in player.reward_module_count(reward):body.pending.append(reward.blockCore)
	var result=body.auto_equip_pending()
	var tier=0
	for part in body.parts.slice(1):
		if part.id==reward.blockCore and float(part.hp)>0 and int(part.get("fusion_level",1))>int(previous.get(int(part.feedback_uid),1)):tier=maxi(tier,int(part.fusion_level))
	result.upgrade_tier=tier;result.body_delta=body.parts.size()-player.parts.size();result.deferred=false
	var core:Dictionary=player.db.asset(reward.blockCore)
	var family=Feedback.family(core) if core.has("coreProjectile") else ("mine" if core.get("class","") in ["MinesCore","MineSpawnerCore"] else "")
	if core.get("class","")=="DroneCore" and player.db.asset(core.get("coreDrone","")).get("class","")=="ProjectileDrone":family="drone"
	result.shape=Evolution.description(family,tier,player.db.language=="Chinese (simplified)") if tier>0 and not family.is_empty() else ""
	return result

static func short_text(db,result:Dictionary,compact:bool)->String:
	if result.is_empty() or result.get("deferred",false):return db.ui("AUTO EQUIP / MERGE","自动安装 / 合成")
	if int(result.get("upgrade_tier",0))>1:return db.ui("MERGE TO TIER %d","合成至%d阶")%int(result.upgrade_tier)
	if int(result.get("remaining",0))>0:return db.ui("KEEP %d IN RESERVE","暂存%d个")%int(result.remaining)
	var count=maxi(1,int(result.get("body_delta",1)))
	return (db.ui("+%d MODULE","+%d  模块") if compact else db.ui("+%d SEGMENT","+%d  体节"))%count

static func detail_text(db,result:Dictionary)->String:
	if result.is_empty() or result.get("deferred",false):return db.ui("Automatically equips. Matching modules of the same tier merge first.","自动安装；相同元素、相同阶数优先二合一。")
	if int(result.get("merged",0))<=0:return db.ui("Automatically installs in an available slot. Remaining copies stay in reserve.","自动装入空闲挂点；无法安装的器官保留在库存。")
	var text=db.ui("Triggers %d merge(s), reaching tier %d.","本次触发%d次合成，升至%d阶。")%[int(result.merged),int(result.upgrade_tier)]
	if int(result.body_delta)<0:text+=" "+db.ui("Frees %d slot(s).","腾出%d个挂点。")%(-int(result.body_delta))
	if not str(result.get("shape","")).is_empty():text+="\n"+db.ui("Next attack: ","下一次攻击：")+str(result.shape)
	return text
