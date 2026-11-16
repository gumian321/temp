extends RefCounted
## Frame-local indices into the existing effect order. No effect is omitted.
var source:Array=[]
var scanned=0
var contacts:Array[int]=[]
var groups:Dictionary={}
static func key(target:int,family:String,shielded:bool,friendly:bool)->Vector4i:
	return Vector4i(target,hash(family)&0x7fffffff,int(shielded),int(friendly))
func invalidate():
	source=[];scanned=0;contacts.clear();groups.clear()
func prepare(effects:Array):
	if not is_same(source,effects) or effects.size()<scanned:
		invalidate();source=effects
	for index in range(scanned,effects.size()):
		var effect:Dictionary=effects[index]
		if effect.kind not in ["hit","shield_hit"]:continue
		contacts.append(index)
		var token=key(int(effect.get("target_id",-1)),str(effect.get("fx_family","")),effect.kind=="shield_hit",bool(effect.get("friendly",true)))
		if not groups.has(token):groups[token]=[]
		groups[token].append(index)
	scanned=effects.size()
func matching(effects:Array,effect:Dictionary,coalesce:bool,maximum_age:float,contact:Vector2,size:float)->int:
	if not coalesce:return -1
	var token=key(int(effect.target_id),str(effect.fx_family),effect.kind=="shield_hit",bool(effect.friendly))
	var result=-1
	for index in groups.get(token,[]):
		var old:Dictionary=effects[index]
		var age=float(old.get("fx_duration",old.life))-float(old.life)
		if age<maximum_age and old.kind==effect.kind and old.get("target_id",-1)==effect.target_id and old.get("fx_family","")==effect.fx_family and old.get("friendly",true)==effect.friendly and Vector2(old.position).distance_squared_to(contact)<=maxf(8,size)*maxf(8,size):result=index
	return result
func oldest(effects:Array)->int:
	var result=-1;var shortest=INF
	for index in contacts:
		if float(effects[index].life)<shortest:shortest=float(effects[index].life);result=index
	return result
