extends RefCounted
## The original hit cutouts and particle equations, animated in the vertex shader.
const Art=preload("res://scripts/combat_art.gd")
const Feedback=preload("res://scripts/weapon_feedback.gd")
const MAX_CONTACTS=128
const PRIMARY={"rocket":"larva_impact","drone":"larva_impact","parasite":"parasite_impact","gatling":"slime_impact","shotgun":"slime_impact","cannon":"slime_impact","flame":"slime_impact","toxin":"slime_impact","boneblade":"slash","rail":"skill_discharge","tesla":"skill_discharge","emp":"skill_wrap","sonic":"sonic_wave","blackhole":"skill_void_b"}
var data:Image
var texture:ImageTexture
var meta:ImageTexture
var families:Dictionary={}
var entries:Dictionary={}
var free_slots:Array[int]=[]
var groups:Array=[]
var active=-1
var run=0
var dirty=false
var mesh:ArrayMesh
func sheet(key:String)->int:
	Art.texture(key)
	return ["combat_fx","world_details","skill_links","skill_accents"].find(Art.entries[key].sheet)
func uv_rect(key:String)->Vector4:
	var p=Art.texture(key);var size=p.atlas.get_size()
	var a=p.region.position/size;var b=(p.region.position+p.region.size)/size
	return Vector4(a.x,a.y,b.x,b.y)
func setup(material:ShaderMaterial):
	data=Image.create(12,MAX_CONTACTS,false,Image.FORMAT_RGBAF);texture=ImageTexture.create_from_image(data)
	material.set_shader_parameter("contact_data",texture)
	var keys=Feedback.PROFILES.keys();keys.append("shield")
	var table=Image.create(4,keys.size(),false,Image.FORMAT_RGBAF)
	for i in keys.size():
		var key:String=keys[i];families[key]=i
		var primary="shield_impact" if key=="shield" else PRIMARY.get(key,"impact")
		var rect=uv_rect(primary)
		table.set_pixel(0,i,Color(rect.x,rect.y,rect.z,rect.y));table.set_pixel(1,i,Color(rect.z,rect.w,rect.x,rect.w))
		var shell=key in ["rocket","drone","parasite","flak","nuke","mine","boneblade"]
		var electric=key in ["rail","tesla","emp","sonic","blackhole","shield"]
		var shell_impact=key in ["nuke","mine","flak"]
		table.set_pixel(2,i,Color(sheet(primary),int(shell),int(electric),int(shell_impact)))
		var pigment=Feedback.profile(key).color.lerp(Color("e8e4d8"),.24)
		if key=="shield":pigment=Color("92d9e2")
		table.set_pixel(3,i,pigment)
	meta=ImageTexture.create_from_image(table);material.set_shader_parameter("contact_meta",meta)
	for pair in [["fx","combat_fx"],["details","world_details"],["links","skill_links"],["accents","skill_accents"]]:material.set_shader_parameter("contact_"+pair[0],Art.SHEETS[pair[1]])
	for key in ["streak","shard","glint","crescent","sonic_wave"]:material.set_shader_parameter("contact_"+("sonic" if key=="sonic_wave" else key),uv_rect(key))
	material.set_shader_parameter("contact_fixed_sheets",Vector4(sheet("streak"),sheet("shard"),sheet("glint"),sheet("crescent")))
	material.set_shader_parameter("contact_sonic_sheet",float(sheet("sonic_wave")))
	for pair in [["paper","e8e4d8"],["enemy_pigment","ed869e"],["enemy_tint","ffb1c3"]]:
		var color=Color(pair[1]);material.set_shader_parameter("contact_"+pair[0],Vector4(color.r,color.g,color.b,color.a))
	for i in range(MAX_CONTACTS-1,-1,-1):free_slots.append(i)
	mesh=make_mesh()
func make_mesh()->ArrayMesh:
	var points=PackedVector3Array();var uv=PackedVector2Array();var indices=PackedInt32Array()
	for role in 9:
		var first=points.size()
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			points.append(Vector3(corner.x,corner.y,0));uv.append(Vector2(corner.x,role*2+corner.y))
		for index in Art.polygon_quad_indices:indices.append(first+index)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	var result=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return result
func begin_frame():
	run=0;active=-1
	for entry in entries.values():entry.used=false
	for group in groups:group.count=0
func interrupt(painter):
	active=-1;painter.contact_open=false
func enqueue(painter,effect:Dictionary,at:Vector2,progress:float,fade:float,zoom:float)->bool:
	var id=int(effect.get("visual_id",0))
	if id<=0 or painter.batch.trace or painter.current_transform!=Transform2D.IDENTITY:return false
	var entry:Dictionary=entries.get(id,{})
	if entry.is_empty():
		if free_slots.is_empty():return false
		entry={"slot":free_slots.pop_back(),"signature":[],"used":false};entries[id]=entry
	entry.used=true
	var key=str(effect.get("fx_family","impact"));var shielded=effect.kind=="shield_hit"
	var family=int(families.get("shield" if shielded else key,families.impact))
	var axis=Vector2(effect.get("direction",Vector2.RIGHT)).normalized()
	var normal=Vector2(effect.get("normal",-axis)).normalized()
	if normal.length_squared()<.001:normal=Vector2.LEFT
	var origin:Vector2=effect.position
	var seed=origin.x*.017+origin.y*.031+float(effect.get("target_id",0))*.73
	var size=maxf(44.0 if key in ["rocket","drone","parasite"] else 34.0,float(effect.radius)*2.8*zoom)
	var extent=clampf(float(effect.radius)*2.4*zoom,18,46)
	var slot=int(entry.slot)
	data.set_pixel(0,slot,Color(at.x,at.y,progress,fade))
	data.set_pixel(1,slot,Color(size,extent,zoom,fade*(1.0-smoothstep(.18,.68,progress))))
	var signature=[normal,axis,seed,family,bool(effect.get("friendly",true))]
	if entry.signature!=signature:
		entry.signature=signature
		var primary_basis=Vector2.RIGHT.rotated(axis.angle())
		var seed_basis=Vector2.RIGHT.rotated(seed)
		var electric_basis=Vector2.RIGHT.rotated(normal.angle()+PI)
		data.set_pixel(2,slot,Color(primary_basis.x,primary_basis.y,normal.x,normal.y))
		data.set_pixel(3,slot,Color(seed_basis.x,seed_basis.y,electric_basis.x,electric_basis.y))
		data.set_pixel(4,slot,Color(family,1 if effect.get("friendly",true) else 0,1 if key=="sonic" and not shielded else 0,0))
		var shell=not shielded and key in ["rocket","drone","parasite","flak","nuke","mine","boneblade"]
		var count=4 if shell else 3
		var angles=Color(0,0,0,0)
		for i in 4:
			var spread=lerpf(-1.2,1.2,float(i)/maxi(1,count-1))+sin(seed+i*2.7)*.16
			var direction=normal.rotated(spread)
			data.set_pixel(5+i,slot,Color(direction.x,direction.y,.45+.3*sin(seed+i*4.1)**2,sin(seed+i)))
			angles[i]=direction.angle()
		data.set_pixel(9,slot,angles)
		var first=normal.rotated(-.65+sin(seed)*.12);var second=normal.rotated(.65+sin(seed)*.12)
		data.set_pixel(10,slot,Color(first.x,first.y,second.x,second.y))
		first=Vector2.RIGHT.rotated(seed);second=Vector2.RIGHT.rotated(seed+1)
		data.set_pixel(11,slot,Color(first.x,first.y,second.x,second.y))
	dirty=true
	if active<0:
		if run>=groups.size():
			var instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.use_custom_data=true;instances.mesh=mesh
			instances.instance_count=MAX_CONTACTS;instances.visible_instance_count=0
			for i in MAX_CONTACTS:instances.set_instance_transform_2d(i,Transform2D.IDENTITY)
			instances.custom_aabb=AABB(Vector3(-100000,-100000,0),Vector3(200000,200000,1))
			groups.append({"instances":instances,"count":0,"visible":0})
		active=run;run+=1
		painter.draw_multimesh(groups[active].instances,null,false,false,true)
	var group:Dictionary=groups[active]
	if group.count>=MAX_CONTACTS:return false
	group.instances.set_instance_custom_data(group.count,Color(slot,0,-81,0));group.count+=1
	painter.contact_open=true
	return true
func end_frame():
	if dirty:texture.update(data);dirty=false
	for group in groups:
		if group.count!=group.visible:group.instances.visible_instance_count=group.count;group.visible=group.count
	for id in entries.keys():
		if entries[id].used:continue
		free_slots.append(int(entries[id].slot));entries.erase(id)
func dispose():
	groups.clear();entries.clear();texture=null;data=null;meta=null;mesh=null
