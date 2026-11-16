extends RefCounted
## Six effect modes share an ordered instance stream; original nodes allow fallback.
const CombatArt=preload("res://scripts/combat_art.gd")
const SHADER=preload("res://shaders/living_passive.gdshader")
const KEYS=["shield","armor","repair","chip","boost","cloak"]
const LIMITS=[32,96,48,48,48,96]
var nodes:Array=[]
var counts:Array=[0,0,0,0,0,0]
var material_count=0
var instance_count=0
var viewport_size=Vector2(-1,-1)
var simulation_time=-INF
var visible_counts:Array=[0,0,0,0,0,0]
var use_combined=OS.get_environment("RBPEW_ENABLE_COMBINED_LIVING_PASSIVES")!="0"
var combined
var use_cached_submission=OS.get_environment("RBPEW_LEGACY_PASSIVE_RENDER_SNAPSHOT")!="1" and OS.get_environment("RBPEW_LEGACY_PASSIVE_PRESENTATION")!="1"

func invalidate_submission_cache():
 viewport_size=Vector2(-1,-1);simulation_time=-INF;visible_counts.fill(-1)

func setup(owner:Node,textures:Dictionary):
 for mode in KEYS.size():
  var node=MultiMeshInstance2D.new()
  node.name="LivingPassive_"+KEYS[mode]
  node.z_index=2
  node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
  var mesh=QuadMesh.new();mesh.size=Vector2.ONE
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_2D;mm.use_colors=true;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=LIMITS[mode];mm.visible_instance_count=0
  node.multimesh=mm
  var material=ShaderMaterial.new();material.shader=SHADER;material.set_shader_parameter("effect_mode",mode)
  var art_key=["membrane","armor_fragment","root","electric","speed_trail","ring"][mode]
  var texture:AtlasTexture=CombatArt.texture(art_key)
  node.texture=texture.atlas
  material.set_shader_parameter("atlas_rect",CombatArt.region(art_key))
  node.material=material;owner.add_child(node);nodes.append(node);material_count+=1

func begin(time:float):
 if combined==null and use_combined:
  combined=preload("res://scripts/living_passive_instance_batch.gd").new();combined.setup(nodes,LIMITS)
 if combined!=null:
  var changed=combined.active!=use_combined
  combined.enable(nodes,use_combined)
  if changed:viewport_size=Vector2(-1,-1);simulation_time=-INF;visible_counts.fill(-1)
  if use_combined:combined.uniforms(time,viewport_size)
 instance_count=0
 for i in nodes.size():
  counts[i]=0
  if not use_combined and (not use_cached_submission or simulation_time!=time):nodes[i].material.set_shader_parameter("sim_time",time)
 simulation_time=time

func add(mode:int,at:Vector2,extent:Vector2,angle:float,state:Color,event:Color=Color(0,0,0,0))->bool:
 if mode>=nodes.size() or counts[mode]>=LIMITS[mode]:return false
 var index:int=counts[mode];counts[mode]+=1;instance_count+=1
 if use_combined:
  combined.add(mode,index,at,extent,angle,state,event);return true
 var mm:MultiMesh=nodes[mode].multimesh
 mm.set_instance_transform_2d(index,Transform2D(angle,extent,0.0,at))
 mm.set_instance_color(index,state);mm.set_instance_custom_data(index,event)
 return true

func finish():
 if use_combined:
  combined.finish(counts);return
 for i in nodes.size():
  if not use_cached_submission or visible_counts[i]!=counts[i]:
   nodes[i].multimesh.visible_instance_count=counts[i];visible_counts[i]=counts[i]

func hide():
 if combined!=null:combined.instances.visible_instance_count=0
 for i in nodes.size():
  if not use_cached_submission or visible_counts[i]!=0:nodes[i].multimesh.visible_instance_count=0;visible_counts[i]=0

func set_viewport(size:Vector2):
 if use_cached_submission and viewport_size==size:return
 viewport_size=size
 if combined!=null and use_combined:combined.uniforms(simulation_time,size)
 else:
  for node in nodes:node.material.set_shader_parameter("viewport_size",size)
