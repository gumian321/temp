extends RefCounted
## Cache generated pod quads; retain the existing submission and resource bounds.
const CombatArt=preload("res://scripts/combat_art.gd")
const MAX_TEMPLATES=128
static var templates:Dictionary={}
static var builds=0
static func mesh_for(size:float)->ArrayMesh:
	if templates.has(size):return templates[size]
	var result=CombatArt.mesh("pod",Vector2(size*.95,size*.98))
	if templates.size()>=MAX_TEMPLATES:templates.erase(templates.keys()[0])
	templates[size]=result;builds+=1;return result
static func paint(canvas,at:Vector2,size:float,clock:float,accent:Color,reward:bool)->bool:
	if not canvas is CanvasItem or not is_finite(size) or size<=0:return false
	var breathing=1.0+sin(clock*2.2+at.x*.01)*.025
	CombatArt.stamp(canvas,"shadow",at+Vector2(0,size*.3),Vector2(size*.8,size*.3),0,Color(1,1,1,.48))
	var mesh=mesh_for(size)
	var epoch=Engine.get_process_frames()
	if canvas.get_meta(&"pod_mesh_epoch",-1)!=epoch:canvas.set_meta(&"pod_mesh_epoch",epoch);canvas.set_meta(&"pod_mesh_draw_refs",{})
	var retained:Dictionary=canvas.get_meta(&"pod_mesh_draw_refs");retained[mesh.get_rid()]=mesh
	canvas.draw_mesh(mesh,mesh.get_meta(&"generated_texture"),Transform2D(0.0,Vector2.ONE*breathing,0,at))
	if reward:CombatArt.stamp(canvas,"glint",at,Vector2.ONE*size*.32,0,accent)
	return true
