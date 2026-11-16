extends SceneTree
const FX=preload("res://scripts/particle_effects.gd")
const Legs=preload("res://scripts/centipede_legs.gd")
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
 checks.append({"passed":ok,"label":label})
 if not ok:push_error(label)
func request(key:String,at:Vector2,boost:bool=false)->Dictionary:
 return {"key":key,"position":at,"angle":.37,"active":true,"boost":boost}
func execute():
 var db=load("res://scripts/source_db.gd").new()
 var player=load("res://scripts/centipede.gd").new(db)
 for i in 40:player.append_segment(db.named("Core_Gun_Gatling").id)
 var reference=Legs.new();var culled=Legs.new();var equal=true;var hidden_frames=0
 for frame in 360:
  player.step(1.0/60,Vector2.RIGHT.rotated(frame*.016),false)
  reference.step(player,1.0/60)
  culled.step(player,1.0/60,Rect2(100000,100000,100,100))
  for key in reference.segments:
   var a=reference.segments[key];var b=culled.segments[key]
   equal=equal and a.legs==b.legs and a.phase==b.phase and a.point==b.point
   if b.poses.is_empty():hidden_frames+=1
   if frame%37==0:equal=equal and culled.poses(key)==a.poses
 check(equal and hidden_frames>1000,"Hidden joints skip IK and return to the exact planted-foot pose during turns")
 var before_render=player.parts.duplicate(true)
 for key in culled.segments:culled.poses(key)
 check(player.parts==before_render,"Joint reconstruction changes no player or weapon state")
 var fx=FX.new();root.add_child(fx);fx.setup(db)
 fx.configure_view(Rect2(0,0,640,480))
 var source_presets={}
 for attachments in fx.engine_definitions.values():
  for attachment in attachments:source_presets[str(attachment.key)]=true
 var preset_bounds=true
 for effect in source_presets:
  var spec=fx.persistent_spec(effect)
  preset_bounds=preset_bounds and is_finite(float(spec.radius)) and spec.radius>0 and spec.lifetime>0
 check(preset_bounds and source_presets.size()==109,"All 109 imported engine presets have finite conservative culling bounds")
 var far=request("far",Vector2(20000,20000),true)
 fx.sync_engines([far],.25)
 fx.sync_flames([{"kind":"flame","owner":"far","position":Vector2(20000,20000),"end":Vector2(21000,20000)}],.25)
 check(fx.get_child_count()==0 and fx.engines.far.nodes.is_empty() and fx.flames.far.nodes.is_empty(),"Far engines and flames allocate no particle nodes")
 check(is_equal_approx(fx.engines.far.size,.6),"Hidden boost-size clock continues normally")
 fx.configure_view(Rect2(19700,19700,640,480))
 check(fx.engines.far.nodes.size()==2 and fx.flames.far.nodes.size()==1,"Final camera change restores engines and flames without a gameplay tick")
 var retained=fx.engines.far.nodes.duplicate()+fx.flames.far.nodes.duplicate()
 check(retained.all(func(node):return node.is_inside_tree() and node.visible),"Reentry emitters are attached and visible")
 check(retained.all(func(node):return node.preprocess>0),"First entry after a hidden start prewarms live particles")
 fx.configure_view(Rect2(0,0,640,480))
 check(fx.parked.size()==2 and retained.all(func(node):return node.get_parent()==null and node.process_mode==Node.PROCESS_MODE_DISABLED),"Hidden persistent emitters leave SceneTree and stop all processing")
 for frame in 120:
  fx.sync_engines([far],1.0/60)
  fx.sync_flames([{"kind":"flame","owner":"far","position":far.position,"end":far.position+Vector2(300,0)}],1.0/60)
 fx.configure_view(Rect2(19700,19700,640,480))
 check(fx.engines.far.nodes==retained.slice(0,2) and fx.flames.far.nodes==retained.slice(2),"Cached reentry reuses the same emitters and clears hidden-time debt")
 check(fx.parked.is_empty() and fx.engines.far.hidden_elapsed==0,"Resumed particles have no frozen hidden-time debt")
 fx.sync_engines([],0);fx.sync_flames([],0);await process_frame
 check(fx.engines.is_empty() and fx.flames.is_empty() and fx.get_child_count()==0,"Removed sources release active emitters")
 # The source is outside but its beam crosses the viewport.
 fx.configure_view(Rect2(0,0,640,480))
 fx.sync_flames([{"kind":"flame","owner":"crossing","position":Vector2(-3000,240),"end":Vector2(3000,240)}],.1)
 check(fx.flames.crossing.nodes.size()==1,"A crossing flame remains live with both endpoints outside")
 fx.clear();await process_frame
 # Preserve world-space tail residency after a moving source leaves the view.
 var moving=request("moving",Vector2(320,240))
 fx.sync_engines([moving],.1);moving.position=Vector2(20000,20000)
 fx.sync_engines([moving],.1)
 check(not fx.engines.moving.parked,"Visible world-space tail survives a source moving offscreen")
 for frame in 240:fx.sync_engines([moving],1.0/60)
 check(fx.engines.moving.parked,"Expired old tail no longer keeps a distant emitter active")
 fx.clear();await process_frame
 # More hidden systems than the cache limit must not leak detached nodes.
 var many:Array=[]
 fx.configure_view(Rect2(0,0,640,480))
 for i in 80:many.append(request(str(i),Vector2(320,240)))
 fx.sync_engines(many,.1)
 fx.configure_view(Rect2(40000,40000,640,480))
 check(fx.parked.size()==FX.MAX_PARKED_EFFECTS,"Detached emitter cache is bounded")
 check(fx.engines.size()==80,"Cache eviction retains every live source's logical state")
 fx.configure_view(Rect2(0,0,640,480))
 check(fx.engines.values().all(func(entry):return entry.nodes.size()==2 and not entry.parked),"Evicted sources rebuild normally on reentry")
 var ordered=fx.get_children();var stable=true
 for i in range(1,ordered.size()):stable=stable and int(ordered[i-1].get_meta(&"particle_order"))<int(ordered[i].get_meta(&"particle_order"))
 check(stable,"Reentry preserves the original transparent painter order")
 fx.configure_view(Rect2(40000,40000,640,480))
 var refs:Array=[]
 for entry in fx.engines.values():
  for node in entry.nodes:refs.append(weakref(node))
 fx.queue_free();await process_frame;await process_frame
 check(refs.all(func(ref):return ref.get_ref()==null),"Owner destruction frees detached emitters")
 var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"exact_hidden_leg_frames":hidden_frames}
 DirAccess.make_dir_recursive_absolute("res://artifacts/offscreen-visuals-20261030")
 FileAccess.open("res://artifacts/offscreen-visuals-20261030/logic.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
 print(JSON.stringify(report));quit(0 if report.passed else 1)
