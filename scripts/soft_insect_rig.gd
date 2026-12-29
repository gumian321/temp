extends Node2D
## Elastic torso + rigid articulated appendages. Combat owns the spring clock.
const Soft=preload("res://scripts/soft_insect.gd")
const Brood=preload("res://scripts/brood_theme.gd")
const Anatomy=preload("res://scripts/insect_anatomy.gd")
const HitFX=preload("res://scripts/insect_hit_fx.gd")
const HitShader=preload("res://shaders/insect_hit.gdshader")
const AppendageBatch=preload("res://scripts/rig_appendage_batch.gd")
var appendage_batch:Polygon2D
var batch_appendages=true
var entity:Dictionary
var mesh:Polygon2D
var skeleton:Skeleton2D
var limb_skeleton:Skeleton2D
var bones:Array[Bone2D]=[]
var legs:Array=[]
var wings:Array=[]
var feelers:Array=[]
var aspect=Vector2.ONE
var death_age=0.0
var death_rest_scale=Vector2.ONE
var gait=0.0
var previous_position=Vector2.ZERO
var previous_angle=0.0
var art:Texture2D
var rest_points:PackedVector2Array
var hit_material:ShaderMaterial
var hit_fx:Node2D
var visual_offset=Vector2.ZERO
var visual_angle=0.0
var walk_amount=0.0
var gait_speed=0.0
var display_heading=0.0
var compact_pose=false
var pose_visibility_ready=false
var last_hit_flash=-1.0
var last_pressure=-1.0
var last_contact_uv=Vector2.INF
var last_tint=Color(-1,-1,-1,-1)
var anatomy_detached=false
var use_compact_tree_cache=OS.get_environment("RBPEW_LEGACY_COMPACT_TREE")!="1"
var compact_stable_time=0.0
var anatomy_key:Array=[]
var use_pose_row_cache=OS.get_environment("RBPEW_LEGACY_POSE_ROWS")!="1"
var use_attachment_cache=OS.get_environment("RBPEW_LEGACY_ATTACHMENT_CACHE")!="1"
const NativeMath=preload("res://scripts/combat_math_accelerator.gd")
var use_native_body_pose=OS.get_environment("RBPEW_LEGACY_NATIVE_BODY_POSE")!="1"
var use_native_attachments=OS.get_environment("RBPEW_LEGACY_NATIVE_ATTACHMENTS")!="1"
var native_attachment_calls=0
const Palette=preload("res://scripts/rig_palette_batch.gd")
var use_direct_palette=OS.get_environment("RBPEW_ENABLE_DIRECT_RIG_PALETTE")=="1"
var direct_palette
var compact_sprite:Sprite2D
static var compact_material:ShaderMaterial
var use_anatomy_cache=OS.get_environment("RBPEW_LEGACY_RIG_BINDING_CACHE")!="1"
static var binding_cache:Dictionary={}
static var skin_weight_cache:Dictionary={}
static var leg_cutout_cache:Dictionary={}
static var hinge_cutout_cache:Dictionary={}
const STRIDE={"grub":1.0,"beetle":1.15,"moth":1.3,"sac":1.0,"mantis":1.3,"queen":1.1}
@export var preview_species=""

func _ready():
	if preview_species.is_empty():
		set_process(false);set_process_unhandled_input(false)
		return
	entity={"uid":1,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":-PI/2,"hp":100.0,"max_hp":100.0,"radius":50.0,"brood_species":preview_species}
	Soft.prepare(entity)
	rest_points=entity.soft_body.rest
	mesh=get_node("SkinMesh");skeleton=mesh.get_node("Skeleton2D")
	hit_material=mesh.material
	hit_fx=get_node("HitFX");hit_fx.setup(entity.soft_body)
	limb_skeleton=get_node("Appendages")
	art=Brood.texture("enemy_"+preview_species).atlas
	aspect=art.get_size()/maxf(art.get_width(),art.get_height())
	for bone in skeleton.get_children():bones.append(bone)
	_bind_appendages()
	_setup_appendage_batch()

func _process(dt:float):
	if preview_species.is_empty():return
	var direction=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	entity.position+=direction*40*dt
	Soft.step(entity,dt);pose(dt)

func _unhandled_input(event:InputEvent):
	if preview_species.is_empty():return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var local=get_local_mouse_position()
		if local.length()<1.4:Soft.impact(entity,entity.position+local*Brood.extent(entity)*.5,-local.normalized(),40)

func local_uv(uv:Vector2)->Vector2:return (uv*2-Vector2.ONE)*aspect

func _new_bone(parent:Node,bone_name:String,p:Vector2,angle:float,length:float)->Bone2D:
	var bone=Bone2D.new();bone.name=bone_name;bone.position=p;bone.rotation=angle
	bone.rest=Transform2D(angle,p);bone.set_autocalculate_length_and_angle(false);bone.length=length
	parent.add_child(bone)
	return bone

func _cutout(parent:Node,region:PackedVector2Array,pivot:Vector2,angle:float):
	if region.size()<3:return
	var piece=Polygon2D.new();piece.name="RigidCutout"
	var points=PackedVector2Array();var uvs=PackedVector2Array()
	for uv in region:
		points.append((local_uv(uv)-pivot).rotated(-angle));uvs.append(uv*art.get_size())
	piece.polygon=points;piece.uv=uvs;piece.texture=art
	piece.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.material=hit_material
	parent.add_child(piece)

func _joint_cap(parent:Node,pivot:Vector2,angle:float,radius:float):
	var uvs=PackedVector2Array()
	for i in range(12):uvs.append(((pivot+Vector2.from_angle(i*TAU/12)*radius)/aspect+Vector2.ONE)*.5)
	_cutout(parent,uvs,pivot,angle)
	parent.get_child(parent.get_child_count()-1).name="JointCap"

func _skin_weights(p:Vector2)->Array:
	var species=Brood.species(entity)
	if not skin_weight_cache.has(species):skin_weight_cache[species]={}
	var cached:Dictionary=skin_weight_cache[species]
	if cached.has(p):return cached[p]
	var nearest:Array=[]
	for i in rest_points.size():nearest.append({"index":i,"distance":p.distance_squared_to(rest_points[i])})
	nearest.sort_custom(func(a,b):return a.distance<b.distance)
	var total=0.0;var result:Array=[]
	for j in range(4):total+=1.0/pow(.035+float(nearest[j].distance),2)
	for j in range(4):result.append(Vector2(nearest[j].index,(1.0/pow(.035+float(nearest[j].distance),2))/total))
	cached[p]=result
	return result

static func actor_art(actor:Dictionary)->Texture2D:
	var source=preload("res://scripts/encounter_art.gd").actor_texture(actor)
	return source if source!=null else Brood.texture("enemy_"+Brood.species(actor)).atlas

static func reuse_key(actor:Dictionary)->Array:return [Brood.species(actor),actor_art(actor).get_rid()]

func body_binding(species:String)->Dictionary:
	var geometry=Anatomy.body_geometry(species)
	# Packed arrays copy on write. Keep an independent key container because
	# geometry's triangle Array can be replaced by editor/diagnostic callers.
	var key=[species,aspect,art.get_size(),rest_points,geometry.vertices,geometry.triangles]
	if use_anatomy_cache and binding_cache.has(key):return binding_cache[key]
	var vertices=PackedVector2Array();var uvs=PackedVector2Array();var weights:Array[PackedFloat32Array]=[]
	for i in bones.size():
		var row=PackedFloat32Array();row.resize(geometry.vertices.size());weights.append(row)
	for v in geometry.vertices.size():
		var uv:Vector2=geometry.vertices[v]
		vertices.append(local_uv(uv));uvs.append(uv*art.get_size())
		for influence in _skin_weights(uv*2-Vector2.ONE):weights[int(influence.x)][v]=influence.y
	var binding={"vertices":vertices,"uvs":uvs,"triangles":geometry.triangles,"weights":weights}
	if use_anatomy_cache:
		if binding_cache.size()>=16:binding_cache.erase(binding_cache.keys()[0])
		binding_cache[key.duplicate(true)]=binding
	return binding

func setup(actor:Dictionary):
	entity=actor;Soft.prepare(entity)
	rest_points=entity.soft_body.rest
	var species=Brood.species(entity)
	art=actor_art(entity);anatomy_key=[species,art.get_rid()]
	aspect=art.get_size()/maxf(art.get_width(),art.get_height())
	var anatomy:Dictionary=Anatomy.definition(species)
	hit_material=ShaderMaterial.new();hit_material.shader=HitShader;hit_material.resource_local_to_scene=true
	limb_skeleton=Skeleton2D.new();limb_skeleton.name="Appendages";add_child(limb_skeleton)
	mesh=Polygon2D.new();mesh.name="SkinMesh";add_child(mesh)
	mesh.texture=art;mesh.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;mesh.material=hit_material
	skeleton=Skeleton2D.new();skeleton.name="Skeleton2D";mesh.add_child(skeleton);mesh.skeleton=NodePath("Skeleton2D")
	for i in rest_points.size():bones.append(_new_bone(skeleton,"SoftBone%02d"%i,rest_points[i]*aspect,0,.12))
	var binding=body_binding(species)
	mesh.polygon=binding.vertices;mesh.uv=binding.uvs;mesh.polygons=binding.triangles
	for i in bones.size():mesh.add_bone(NodePath(bones[i].name),binding.weights[i])
	for side in [-1,1]:
		for row in anatomy.legs.size():_build_leg(anatomy.legs[row],anatomy.body,side,row)
		_build_hinge("Feeler",anatomy.antenna_root,anatomy.antenna,anatomy.body,side)
		for wing in anatomy.wings:_build_hinge("Wing",wing.root,wing.region,anatomy.body,side)
	hit_fx=HitFX.new();hit_fx.name="HitFX";add_child(hit_fx);hit_fx.setup(entity.soft_body)
	_bind_appendages()
	_setup_appendage_batch()
	compact_sprite=Sprite2D.new();compact_sprite.name="DistantInsect";compact_sprite.texture=art
	compact_sprite.scale=Vector2.ONE*2.0/maxf(art.get_width(),art.get_height())
	compact_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if compact_material==null:
		compact_material=ShaderMaterial.new();compact_material.shader=preload("res://shaders/distant_insect.gdshader")
	compact_sprite.material=compact_material;compact_sprite.visible=false;add_child(compact_sprite)

func reuse(actor:Dictionary):
	if direct_palette!=null:direct_palette.dispose();direct_palette=null
	# Same artwork, geometry and bone hierarchy. Reset every presentation state
	# that a newly constructed rig starts with; simulation stays on the new actor.
	set_anatomy_parked(false)
	entity=actor;Soft.prepare(entity);rest_points=entity.soft_body.rest
	death_age=0;death_rest_scale=Vector2.ONE;gait=0;walk_amount=0;gait_speed=0
	visual_offset=Vector2.ZERO;visual_angle=0;compact_pose=false;compact_stable_time=0
	pose_visibility_ready=false;last_hit_flash=-1;last_pressure=-1;last_contact_uv=Vector2.INF;last_tint=Color(-1,-1,-1,-1)
	modulate=Color.WHITE;rotation=0;scale=Vector2.ONE
	mesh.transform=Transform2D.IDENTITY;limb_skeleton.transform=Transform2D.IDENTITY;hit_fx.transform=Transform2D.IDENTITY
	for bone in bones:bone.transform=bone.rest
	reset_limb_rest(limb_skeleton)
	legs.clear();wings.clear();feelers.clear();_bind_appendages()
	hit_fx.setup(entity.soft_body);hit_fx.visible=false
	set_appendage_batch_enabled(true)
	compact_sprite.visible=false;compact_sprite.position=Vector2.ZERO;compact_sprite.self_modulate=Color.WHITE

func reset_limb_rest(node:Node):
	for child in node.get_children():
		if child is Bone2D:child.transform=child.rest
		reset_limb_rest(child)

func _flipped(p:Vector2,side:int)->Vector2:return p if side<0 else Vector2(1-p.x,p.y)
func _flipped_polygon(p:PackedVector2Array,side:int)->PackedVector2Array:return p if side<0 else Anatomy.mirror(p)

func _build_leg(data:Dictionary,body:PackedVector2Array,side:int,row:int):
	var shift:Vector2=data.shift;shift.x*= -side
	var hip=local_uv(_flipped(data.hip,side));var knee=local_uv(_flipped(data.knee,side));var tip=local_uv(_flipped(data.foot,side))
	var first_angle=(knee-hip).angle();var first_length=hip.distance_to(knee)
	var upper=_new_bone(limb_skeleton,"Leg%s%d"%["L" if side<0 else "R",row],hip+shift*2*aspect,first_angle,first_length)
	upper.z_index=0
	upper.set_meta("type","leg");upper.set_meta("side",side);upper.set_meta("row",row)
	upper.set_meta("anchor",hip+shift*2*aspect);upper.set_meta("source_tip",tip+shift*2*aspect)
	var end=knee
	if data.has("wrist"):end=local_uv(_flipped(data.wrist,side))
	else:end=tip
	var second_angle=(end-knee).angle();var second_length=knee.distance_to(end)
	var lower=_new_bone(upper,"Knee",Vector2(first_length,0),second_angle-first_angle,second_length)
	var foot_parent:Node=lower;var last_length=second_length
	if data.has("parts"):
		var wrist=_new_bone(lower,"Wrist",Vector2(second_length,0),(tip-end).angle()-second_angle,end.distance_to(tip))
		foot_parent=wrist;last_length=end.distance_to(tip)
		var parents=[upper,lower,wrist];var pivots=[hip,knee,end];var angles=[first_angle,second_angle,(tip-end).angle()]
		for j in range(3):_cutout(parents[j],_flipped_polygon(data.parts[j],side),pivots[j],angles[j])
	else:
		var key=Brood.species(entity)+":"+str(row)
		if not leg_cutout_cache.has(key):
			var halves=Anatomy.split_leg(data.region,data.knee,data.foot)
			var clipped_halves=[[],[]]
			for j in range(2):
				for part in halves[j]:clipped_halves[j].append_array(Geometry2D.clip_polygons(part,body))
			leg_cutout_cache[key]=clipped_halves
		for j in range(2):
			for clipped in leg_cutout_cache[key][j]:
				_cutout(upper if j==0 else lower,_flipped_polygon(clipped,side),hip if j==0 else knee,first_angle if j==0 else second_angle)
	var foot=Node2D.new();foot.name="Foot";foot.position=Vector2(last_length,0);foot_parent.add_child(foot)
	_joint_cap(upper,hip,first_angle,minf(.034,first_length*.26))
	_joint_cap(lower,knee,second_angle,minf(.031,minf(first_length,second_length)*.24))
	upper.set_meta("bend",signf((tip-hip).cross(knee-hip)))

func _build_hinge(kind:String,pivot:Vector2,region:PackedVector2Array,body:PackedVector2Array,side:int):
	var p=local_uv(_flipped(pivot,side))
	var hinge=_new_bone(limb_skeleton,kind+("L" if side<0 else "R"),p,0,.15)
	hinge.z_index=0
	hinge.set_meta("type",kind);hinge.set_meta("side",side);hinge.set_meta("anchor",p)
	var key=Brood.species(entity)+":"+kind+":"+str(pivot)
	if not hinge_cutout_cache.has(key):hinge_cutout_cache[key]=Geometry2D.clip_polygons(region,body)
	for clipped in hinge_cutout_cache[key]:_cutout(hinge,_flipped_polygon(clipped,side),p,0)

func _bind_appendages():
	previous_position=entity.position;previous_angle=float(entity.angle)+PI/2;display_heading=previous_angle
	for node in limb_skeleton.get_children():
		if not node is Bone2D or not node.has_meta("anchor"):continue
		var anchor:Vector2=node.get_meta("anchor")
		var item={"node":node,"anchor":anchor,"weights":_skin_weights(anchor/aspect),"side":int(node.get_meta("side"))}
		var offsets:PackedVector2Array=[]
		for influence in item.weights:offsets.append(Vector2(anchor)-rest_points[int(influence.x)]*aspect)
		item.rest_displacements=offsets
		match node.get_meta("type"):
			"leg":
				item.lower=node.get_node("Knee");item.row=int(node.get_meta("row"))
				item.wrist=item.lower.get_node_or_null("Wrist")
				item.foot=(item.wrist if item.wrist!=null else item.lower).get_node("Foot")
				item.l1=node.length;item.l2=item.lower.length
				item.bend=float(node.get_meta("bend"));item.rest_tip=anchor.lerp(node.get_meta("source_tip"),.90)
				item.world_foot=_to_world(item.rest_tip);item.swing=false;item.swing_u=0.0;item.swing_start=item.world_foot;item.swing_end=item.world_foot
				legs.append(item)
			"Wing":wings.append(item)
			"Feeler":feelers.append(item)

func _to_world(p:Vector2)->Vector2:return Vector2(entity.position)+(p+visual_offset).rotated(display_heading+visual_angle)*Brood.extent(entity)*.5
func _from_world(p:Vector2)->Vector2:return (p-Vector2(entity.position)).rotated(-display_heading-visual_angle)/(Brood.extent(entity)*.5)-visual_offset

func _attachment(item:Dictionary)->Vector2:
	var result=Vector2.ZERO
	var column=0
	for influence in item.weights:
		var i=int(influence.x)
		var offset:Vector2=item.rest_displacements[column] if use_attachment_cache else Vector2(item.anchor)-rest_points[i]*aspect
		result+=(bones[i].position+offset.rotated(bones[i].rotation))*influence.y
		column+=1
	return result

func _pose_leg(item:Dictionary,moving:bool,travel:Vector2,dt:float,attachment_ready:bool=false):
	var upper:Bone2D=item.node;var lower:Bone2D=item.lower
	if not attachment_ready:upper.position=_attachment(item)
	var group=(item.row+(1 if item.side>0 else 0))%2
	var phase=fposmod(gait+group*PI,TAU)/TAU
	if death_age>0 or item.wrist!=null:
		# Sickle arms are a three-link FK chain; death folds each joint without scaling.
		var fold=clampf(death_age/.28,0,1)
		var stride=sin(gait+group*PI)*.43*walk_amount+sin(float(entity.soft_body.pose_clock)*3.5+group*PI)*.085*(1-walk_amount)
		stride+=float(entity.soft_body.shock)*.18
		stride+=Soft.struggle(entity.soft_body,item.row*1.7+item.side)*.24
		upper.rotation=upper.rest.get_rotation()+item.side*(stride+fold*.55)
		lower.rotation=lower.rest.get_rotation()+item.side*(-stride*1.8+fold*.8)
		if item.wrist!=null:item.wrist.rotation=item.wrist.rest.get_rotation()+item.side*(stride*1.3+fold*.3)
		return
	if (moving and phase<.5) or (not moving and item.swing):
		if not item.swing:
			item.swing=true;item.swing_start=item.world_foot
			item.swing_end=_to_world(item.rest_tip)+travel.normalized()*Brood.extent(entity)*STRIDE[Brood.species(entity)]*.125
		var u=phase*2 if moving else minf(1,item.swing_u+dt*7)
		item.swing_u=u
		var smooth=u*u*(3-2*u)
		var lift=minf(.16,(item.l1+item.l2)*.30)
		item.world_foot=Vector2(item.swing_start).lerp(item.swing_end,smooth)+Vector2(-item.side*lift,-.035).rotated(display_heading)*Brood.extent(entity)*.5*sin(u*PI)
		if not moving and u>=1:item.swing=false
	elif item.swing:
		item.world_foot=item.swing_end;item.swing=false
	# Keep stance feet on the ground; solve angles with fixed segment lengths.
	var target=_from_world(item.world_foot)-upper.position
	var struggle=Soft.struggle(entity.soft_body,item.row*1.7+item.side)
	target+=Vector2(item.side*.08,-.10)*struggle
	var distance=clampf(target.length(),absf(item.l1-item.l2)+.001,item.l1+item.l2-.001)
	var along=target.angle()
	var bend=acos(clampf((item.l1*item.l1+distance*distance-item.l2*item.l2)/(2*item.l1*distance),-1,1))
	upper.rotation=rotate_toward(upper.rotation,along+item.bend*bend,9.0*maxf(dt,0))
	var knee=upper.position+Vector2.from_angle(upper.rotation)*item.l1
	var reachable=upper.position+Vector2.from_angle(along)*distance
	lower.rotation=rotate_toward(lower.rotation,(reachable-knee).angle()-upper.rotation,12.0*maxf(dt,0))

func pose(dt:float,dying:bool=false,compact:bool=false):
	if mesh==null:return
	compact=compact and not dying
	compact_stable_time=compact_stable_time+maxf(0,dt) if compact else 0.0
	set_anatomy_parked(compact and use_compact_tree_cache and compact_stable_time>=.2)
	var changed_detail=compact_pose!=compact
	compact_pose=compact
	if compact_sprite!=null and (changed_detail or not pose_visibility_ready):
		compact_sprite.visible=compact;mesh.visible=not compact;limb_skeleton.visible=not compact;hit_fx.visible=not compact
		pose_visibility_ready=true
	var state:Dictionary=entity.soft_body
	if dying:
		if death_age==0.0:death_rest_scale=scale
		death_age+=dt;Soft.step(entity,dt)
		# Brief pressure swell followed by a quick rupture, without a white flash.
		scale=death_rest_scale*(1.0+0.24*sin(clampf(death_age/0.09,0,1)*PI))
	var t=float(state.pose_clock)+int(entity.get("uid",0))*1.37
	var species=Brood.species(entity)
	var travel:Vector2=Vector2(entity.position)-previous_position
	var turn=angle_difference(previous_angle,float(entity.angle)+PI/2)
	# Derive a bounded cycle rate from world speed, not a per-frame distance cap.
	# Tiny sprites previously took 10-20 strides per second and vibrated at 2x that rate.
	var span=maxf(1.0,Brood.extent(entity)*.5)
	var relocated=travel.length()>span*4.0
	var measured=(travel.length()+absf(turn)*span*.12)/maxf(dt,.0001) if dt>0 and not relocated else 0.0
	var target_rate=clampf(measured/(span*STRIDE[species]),0.0,2.8)
	target_rate*=Soft.Knockback.drive_factor(entity)
	target_rate*=1.0-clampf(absf(float(state.get("pull_strain",0)))*2,0,0.8)
	var held=dying or float(state.hold)>0
	if held:target_rate=0.0
	var response=1.0-exp(-12.0*maxf(dt,0))
	var cycle_advance=target_rate*maxf(dt,0)+(gait_speed-target_rate)*response/12.0
	gait_speed=lerpf(gait_speed,target_rate,response)
	var moving=dt>0 and gait_speed>.04 and not held
	walk_amount=move_toward(walk_amount,clampf(gait_speed,0,1) if moving else 0.0,dt*6)
	if moving:gait+=maxf(0,cycle_advance)*TAU
	display_heading=lerp_angle(display_heading,float(entity.angle)+PI/2,1.0-exp(-14.0*maxf(dt,0)))
	visual_offset=Vector2(state.recoil)+Vector2(sin(gait)*.009,cos(gait*2)*.014)*walk_amount
	visual_angle=float(state.lean)+sin(gait)*.018*walk_amount
	var push_bend=float(state.get("push_bend",0))*float(state.get("push_softness",1))
	visual_angle+=push_bend*0.55
	var pull_bend=float(state.get("pull_bend",0))*float(state.get("pull_softness",1))
	visual_angle+=pull_bend*.4
	if relocated or (changed_detail and not compact):
		for item in legs:item.world_foot=_to_world(item.rest_tip);item.swing=false;item.swing_u=0.0
	mesh.position=visual_offset;limb_skeleton.position=visual_offset;hit_fx.position=visual_offset
	rotation=display_heading+visual_angle
	if compact:
		# The original full-resolution insect art remains intact at small sizes.
		# One shared material animates its extremities without a hidden skeleton
		# uploading thousands of unchanged bones. Color carries per-instance gait.
		compact_sprite.position=visual_offset
		compact_sprite.self_modulate=Color(fposmod(gait,TAU)/TAU,walk_amount,0,1)
		previous_position=entity.position;previous_angle=float(entity.angle)+PI/2
		return
	mesh.scale=Vector2.ONE
	if use_direct_palette and preview_species.is_empty() and batch_appendages:
		if direct_palette==null:direct_palette=Palette.new(self)
		direct_palette.prepare()
	pose_body(state,t,species,push_bend,pull_bend)
	var attachments_ready=false
	if use_native_attachments and use_attachment_cache:
		attachments_ready=NativeMath.compute(15,[bones,legs,wings,feelers])==[1]
		if attachments_ready:native_attachment_calls+=1
	for item in legs:_pose_leg(item,moving,travel,dt,attachments_ready)
	for item in wings:
		if not attachments_ready:item.node.position=_attachment(item)
		var flap=sin(t*27)
		item.node.rotation=item.side*(.40*flap+float(state.shock)*.16+clampf(death_age/.28,0,1)*.55)
		item.node.rotation+=push_bend*0.85
		item.node.rotation+=Soft.struggle(state,item.side)*.24
		# Foreshortening of one rigid wing plane, with no soft vertex weights.
		item.node.scale=Vector2(.57+.43*cos(t*27),1)
	for item in feelers:
		if not attachments_ready:item.node.position=_attachment(item)
		item.node.rotation=item.side*(sin(t*3.3+item.side*.6)*.14+float(state.shock)*.21)
		item.node.rotation+=push_bend*1.4
		item.node.rotation+=Soft.struggle(state,item.side*1.5)*.32
	previous_position=entity.position;previous_angle=float(entity.angle)+PI/2
	var flash=clampf(float(state.flash)/.16,0,1)
	var flash_amount=flash*flash
	if flash_amount!=last_hit_flash:hit_material.set_shader_parameter("hit_flash",flash_amount);last_hit_flash=flash_amount
	if float(state.shock)!=last_pressure:hit_material.set_shader_parameter("pressure",state.shock);last_pressure=float(state.shock)
	var contact_uv=(Vector2(state.contact)/aspect+Vector2.ONE)*.5
	if contact_uv!=last_contact_uv:hit_material.set_shader_parameter("contact_uv",contact_uv);last_contact_uv=contact_uv
	hit_fx.pose()
	var tint=Color.WHITE
	if entity.get("role","")=="friendly":tint=tint.lerp(Color(.75,1,.9),.35)
	if tint!=last_tint:mesh.modulate=tint;limb_skeleton.modulate=tint;last_tint=tint
	modulate.a=1-clampf((death_age-.055)/.095,0,1)

func pose_body(state:Dictionary,t:float,species:String,push_bend:float,pull_bend:float):
	if use_native_body_pose and use_pose_row_cache:
		var pushing:Array=[state.push_direction,state.push_strain,state.push_softness,state.push_bend,state.push_age] if state.has("push_strain") else []
		var pulling:Array=[state.pull_direction,state.pull_strain,state.pull_softness,state.pull_bend,state.pull_age] if state.has("pull_strain") else []
		var baked=NativeMath.compute(6,[rest_points,state.offset,aspect,t,gait,walk_amount,death_age,state.direction,state.shock,push_bend,pull_bend,species=="beetle",pushing,pulling,display_heading+visual_angle,bones])
		if baked==[1]:return
		if baked.size()==2:
			for i in bones.size():bones[i].position=baked[0][i];bones[i].rotation=baked[1][i]
			return
	var push:Vector2=state.direction;var side=push.orthogonal()
	var squeeze=minf(.26,float(state.shock)*.20)
	var center=Vector2(0,rest_points[7].y)*aspect
	var has_push=state.has("push_strain");var has_pull=state.has("pull_strain")
	var row_sway:Vector2;var row_spin=0.0
	var softness=0.0
	for i in bones.size():
		var rest:Vector2=rest_points[i]
		# All three vertices of a lattice row share y and the same oscillators.
		# Reuse only when that equality holds, retaining the old arithmetic.
		if not use_pose_row_cache or i%3==0 or rest.y!=rest_points[i-1].y:
			var belly=smoothstep(.10,.5,(i/3)/4.0)
			softness=lerpf(.22,1.0,belly)
			row_sway=Vector2(sin(t*4.2-rest.y*3.2)*.038,cos(t*3.7-rest.y*2.8)*.027)*belly
			row_sway+=Vector2(sin(gait-rest.y*4.0)*.025,cos(gait*2-rest.y*3.5)*.018)*belly*walk_amount
			if species=="beetle":row_sway*=.65
			row_spin=sin(t*4.5-rest.y*3.5)*.032+sin(gait-rest.y*3.5)*.025*walk_amount
		var collapse=Vector2(rest.x*.18,-rest.y*.42)*clampf(death_age/.28,0,1)*softness
		var p=(rest+Vector2(state.offset[i])*softness+row_sway+collapse)*aspect
		var delta=p-center
		var base_position=p-push*delta.dot(push)*squeeze*softness+side*delta.dot(side)*squeeze*.30*softness
		var deformed=base_position
		if has_push:deformed=Soft.push_deform(state,deformed,center,softness,display_heading+visual_angle)
		if has_pull:deformed=Soft.pull_deform(state,deformed,center,softness,display_heading+visual_angle)
		bones[i].position=base_position+(deformed-base_position).limit_length(.44 if has_pull else .32) if has_push or has_pull else base_position
		bones[i].rotation=(row_spin+float(state.offset[i].x)*.25)*softness
		if push_bend!=0:bones[i].rotation+=push_bend*softness*0.6
		if pull_bend!=0:bones[i].rotation+=pull_bend*softness*sin(rest.y*3)*.7

func _setup_appendage_batch():
	if not batch_appendages:return
	appendage_batch=AppendageBatch.new();appendage_batch.name="BatchedAppendages"
	limb_skeleton.add_child(appendage_batch)
	if not appendage_batch.setup(self):
		appendage_batch.queue_free();appendage_batch=null

func set_appendage_batch_enabled(enabled:bool):
	if not enabled and direct_palette!=null:direct_palette.dispose();direct_palette=null
	# Also used by native A/B checks on the exact same animated rig.
	batch_appendages=enabled
	if appendage_batch==null and enabled:_setup_appendage_batch()
	if appendage_batch==null:return
	appendage_batch.set_enabled(enabled)

func set_anatomy_parked(parked:bool):
	if anatomy_detached==parked:return
	# Hidden Bone2D trees otherwise inherit every moving parent transform.
	# Retain the exact rig, feet and materials outside the SceneTree until needed.
	for node in [limb_skeleton,mesh,hit_fx]:
		if not is_instance_valid(node):continue
		if parked:
			if node.get_parent()==self:remove_child(node)
		elif node.get_parent()==null:add_child(node)
	anatomy_detached=parked
	if direct_palette!=null:direct_palette.tree_changed()

func _notification(what):
	if what==NOTIFICATION_PREDELETE and direct_palette!=null:direct_palette.dispose(false);direct_palette=null
	if what==NOTIFICATION_PREDELETE and anatomy_detached:
		for node in [limb_skeleton,mesh,hit_fx]:
			if is_instance_valid(node) and node.get_parent()==null:node.free()
