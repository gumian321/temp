extends RefCounted
const CombatArt=preload("res://scripts/combat_art.gd")
## Replace the remaining factory/crate placeholders with biological world props.
const Wet=preload("res://scripts/viscous_projectiles.gd")
const COLORS=[Color("b9b7ae"),Color("54bdce"),Color("b681d1"),Color("e0b364")]
const GeometryBatch=preload("res://scripts/pod_geometry_batch.gd")
static var use_geometry_batch=OS.get_environment("RBPEW_ENABLE_POD_GEOMETRY_BATCH")!="0" and OS.get_environment("RBPEW_LEGACY_POD_GEOMETRY_BATCH")!="1"

static func pod(canvas,at:Vector2,size:float,clock:float,accent:Color,reward:bool=false):
	if not canvas.get_viewport_rect().grow(size).has_point(at):return
	if use_geometry_batch and GeometryBatch.paint(canvas,at,size,clock,accent,reward):return
	var breathing=1.0+sin(clock*2.2+at.x*.01)*.025
	CombatArt.stamp(canvas,"shadow",at+Vector2(0,size*.3),Vector2(size*.8,size*.3),0,Color(1,1,1,.48))
	CombatArt.stamp(canvas,"pod",at,Vector2(size*.95,size*.98)*breathing)
	if reward:CombatArt.stamp(canvas,"glint",at,Vector2.ONE*size*.32,0,accent)

static func container(canvas,actor:Dictionary,at:Vector2,zoom:float,clock:float):
	var rarity=clampi(int(actor.get("unit",{}).get("containerRarity",0)),0,3)
	pod(canvas,at,maxf(46,float(actor.radius)*3.3)*zoom,clock,COLORS[rarity])

static func loot(canvas,drop:Dictionary,zoom:float,clock:float):
	if drop.get("delivered",false):return
	var at:Vector2=canvas.world(drop.position)
	var carried=bool(drop.get("carried",false))
	at+=Vector2(0,10 if carried else -2-sin(clock*2.5+at.x*.03)*2)
	pod(canvas,at,(28 if carried else 44)*zoom,clock,Color("ff508d"),true)

static func nest(canvas,position:Vector2,zoom:float,clock:float,friendly:bool=false):
	var at:Vector2=canvas.world(position)
	if not canvas.get_viewport_rect().grow(160*zoom).has_point(at):return
	var color=Color("6ac8c7") if friendly else Color("f46b95")
	for i in 5:
		var offset=Vector2.from_angle(i*TAU/5)*43*zoom
		pod(canvas,at+offset,65*zoom,clock+i,color)
	pod(canvas,at,92*zoom,clock,color,true)
