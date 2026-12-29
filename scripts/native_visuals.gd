extends RefCounted
const AttackShaders=preload("res://scripts/attack_shader_layer.gd")
const Trails=preload("res://scripts/projectile_trails.gd")
const SkillArt=preload("res://scripts/skill_effect_art.gd")
const Ink=preload("res://scripts/blue_ink.gd")
const Crystals=preload("res://scripts/crystal_loot.gd")
const Objects=preload("res://scripts/organic_world_objects.gd")

func paint_drones(canvas,battle,elapsed:float,zoom:float,db):
 var layer=canvas.get_meta(&"attack_shader_layer",null) if canvas is Node2D else null
 var view:Rect2=canvas.get_viewport_rect().grow(220*zoom)
 for drones in [battle.drones,battle.enemy_drones]:
  for drone:Dictionary in drones:
   if drone.get("docked",false) or not view.has_point(canvas.world(drone.position)):continue
   var family=Trails.actor_family(drone)
   var angle=db.Armaments.drone_rotation(drone)
   var bounds=Vector2.ONE*(clampf(32.0*zoom,21.0,48.0) if family=="scrap_drone" else 18.0*zoom)
   var source:Texture2D=db.sprite(drone.data.get("droneSprite",""))
   var hostile=not bool(drone.get("friendly",true))
   var state:Dictionary=drone.get("flight_trail",{})
   if layer!=null and layer.use_flight_batch and layer.flight_batch.use_actor_batch and not layer.trace_commands:
    var origin:Vector2=layer.flight_origin if layer.flight_projection_ready else canvas.world(Vector2.ZERO)
    var scale_factor:float=layer.flight_scale if layer.flight_projection_ready else origin.distance_to(canvas.world(Vector2.RIGHT))
    if layer.flight_batch.supports_actor(source,zoom,scale_factor) and not state.is_empty():
     var painter=AttackShaders.route(canvas,family,hostile)
     var mesh=Trails.prepare_gpu_mesh(state,zoom,scale_factor)
     var extent=Ink.fitted_size(source,bounds)
     var body={"source":source,"size":extent,"heading":angle,"screen_extent":extent,"screen_transform":Transform2D(angle,canvas.world(drone.position))}
     if layer.flight_batch.enqueue_actor(painter,state,mesh,origin,scale_factor,body,zoom):continue
   trail(canvas,drone,drone.data.get("dronePrefab",0),elapsed,zoom,hostile)
   canvas.skill_module_art(family,source,canvas.world(drone.position),bounds,angle,hostile)

func paint_ground_packs(canvas,battle,elapsed:float,zoom:float):
 for drop:Dictionary in battle.loot:
  if drop.pack and not drop.get("carried",false):Objects.loot(canvas,drop,zoom,elapsed)

func paint_pickups(canvas,battle,elapsed:float,zoom:float,radar:Rect2):
 var view:Rect2=canvas.get_viewport_rect().grow(70)
 for drop:Dictionary in battle.loot:
  if drop.pack and not drop.get("carried",false):continue
  var point:Vector2=canvas.world(drop.position)
  if not view.has_point(point) or radar.has_point(point):continue
  if drop.pack:Objects.loot(canvas,drop,zoom,elapsed)
  else:Crystals.paint(canvas,drop,elapsed,zoom)

func trail(canvas,entity:Dictionary,prefab,elapsed:float,zoom:float,hostile:bool=false):
 var state:Dictionary=entity.get('flight_trail',{})
 if state.is_empty():return
 var painter=AttackShaders.route(canvas,Trails.actor_family(entity),hostile)
 Trails.paint(painter,state,zoom,elapsed)
func beam(canvas,effect:Dictionary,elapsed:float,zoom:float):
 var start=canvas.world(effect.position);var end=canvas.world(effect.end)
 var friendly=bool(effect.get('friendly',true))
 var duration=maxf(.001,float(effect.get("fx_duration",.32)))
 var progress=clampf(1.0-float(effect.life)/duration,0.0,1.0)
 SkillArt.beam(AttackShaders.route(canvas,'tesla',not friendly),start,end,zoom,progress,elapsed,"tesla",friendly)
