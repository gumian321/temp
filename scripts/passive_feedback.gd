extends RefCounted
const CombatArt=preload("res://scripts/combat_art.gd")
## Read-only passive presentation. Identity comes from stable part UIDs, never slots.
const UI=preload("res://scripts/game_ui.gd")
const MUTATION_BUFF=preload("res://assets/ui_field/mutation_buff.png")
const AttackShaders=preload("res://scripts/attack_shader_layer.gd")
const INK=Color("24475c")
const TEAL=Color("4caeac")
const GOLD=Color("d6a54b")
const REPAIR=Color("69b69c")
const PURPLE=Color("9690ce")
const MAX_LINKS=72
const MAX_PULSES=24
var textures:Dictionary={}
var clock=0.0
var draw_count=0
var enemy_shield_states:Dictionary={}
var transitions:Dictionary={}
var seen_events=0
var living=preload("res://scripts/living_passive_layer.gd").new()
var use_render_snapshots=OS.get_environment("RBPEW_LEGACY_PASSIVE_RENDER_SNAPSHOT")!="1" and OS.get_environment("RBPEW_LEGACY_PASSIVE_PRESENTATION")!="1"
var render_upgrade_targets:Dictionary={}
var draw_audit_skip=""

func prepare_render_upgrades(player):
 # Build the ordered inverse once per draw, rather than scanning every reward
 # for every module. Rebuild from live metadata, so reordering, debug edits and
 # replacing a reward's targets cannot leave stale presentation behind.
 render_upgrade_targets.clear()
 var ordinal=0
 for id in player.levels:
  var reward:Dictionary=player.db.asset(id)
  var seen:Dictionary={}
  for target in reward.get("coresList",[]):
   if seen.has(target):continue
   seen[target]=true
   if not render_upgrade_targets.has(target):render_upgrade_targets[target]=[]
   render_upgrade_targets[target].append([ordinal,int(player.levels[id])])
  ordinal+=1

func render_upgrade_rank(part_id:String,core_id:String)->int:
 var left:Array=render_upgrade_targets.get(part_id,[])
 var right:Array=[] if part_id==core_id else render_upgrade_targets.get(core_id,[])
 var total=0;var a=0;var b=0
 # Merge by reward ordinal: HQ base/effective cores can both be targeted by
 # one reward, but the original membership test counts that reward once.
 while a<left.size() or b<right.size():
  if b>=right.size() or (a<left.size() and int(left[a][0])<int(right[b][0])):
   total+=int(left[a][1]);a+=1
  elif a>=left.size() or int(right[b][0])<int(left[a][0]):
   total+=int(right[b][1]);b+=1
  else:
   total+=int(left[a][1]);a+=1;b+=1
 return total

func render_snapshot(player,index:int,core:Dictionary)->Dictionary:
 # Only fields read by this painter are constructed. In particular, ordinary
 # guns need neither a complete chip inventory nor a zero-valued shield bonus.
 # Damage, adjacency, links and pulses are still read live every draw.
 var p:Dictionary=player.parts[index]
 var active=p.hp>0 and p.stun<=0
 var base_capacity=float(core.get("maxShieldHealth",0))
 var capacity=base_capacity*(1+player.upgrade_bonus(core.id,"ShieldHealthPercent")) if base_capacity!=0 else 0.0
 var state={"uid":p.feedback_uid,"position":p.position,"alive":p.hp>0,"active":active,"reinforced":bool(p.wall),"cloaked":bool(p.get("cloaked",false)),"shield":float(p.shield) if core.get("class")=="ShieldCore" else 0.0,"shield_capacity":capacity,"repair_targets":[],"chip_links":[],"pulses":p.get("feedback_pulses",{}).duplicate(),"upgrade_rank":render_upgrade_rank(str(p.id),str(core.id))}
 if active and core.get("class")=="RepairCore":
  for other in player.adjacent_part_indices(index,true):
   if player.parts[other].hp>0 and player.parts[other].hp<player.parts[other].max_hp:state.repair_targets.append(other)
 if p.hp>0 and core.has("coreChip"):
  var chip_type=int(player.db.asset(core.coreChip).chipType)
  for other in player.adjacent_part_indices(index):
   if player.parts[other].hp>0 and player.chips(other).has(chip_type):state.chip_links.append(other)
 return state

func setup(owner:Node):
 var atlas_path="res://assets/ui_overhaul/passive_effects_atlas.png"
 if ResourceLoader.exists(atlas_path):
  var sheet=load(atlas_path)
  var regions=[Rect2(46,22,452,462),Rect2(564,22,409,460),Rect2(1039,30,451,440),Rect2(37,514,463,463),Rect2(531,517,475,460),Rect2(1035,517,478,470)]
  var keys=["shield","armor","repair","chip","boost","cloak"]
  for i in keys.size():
   var texture=AtlasTexture.new();texture.atlas=sheet;texture.region=regions[i];texture.filter_clip=true;textures[keys[i]]=texture
 living.setup(owner,textures)

func reset():
 clock=0;seen_events=0
 living.hide()
 enemy_shield_states.clear()
 render_upgrade_targets.clear()
 transitions.clear()

func tick(game,dt:float):
 if game.screen!="game":living.hide()
 if game.player==null:return
 if game.player.has_method("take_feedback_events"):
  seen_events+=game.player.take_feedback_events().size()
 if game.screen=="game":
  clock+=dt
  update_transitions(game.player,dt)

static func status_text(db,status:String)->String:
 match status:
  "pending_module":return db.ui("IN RESERVE · Open Armory and place the new segment","待装配 · 打开身体装配，放入新体节")
  "pending_charge":return db.ui("CHARGE READY · Select a segment in Armory to use it","次数已到账 · 在身体装配中选择体节后使用")
  "dormant":return db.ui("UPGRADE STORED · Activates when a matching module is installed","升级已储备 · 装上对应模块后生效")
 return db.ui("ACTIVE · Applied to matching equipment","已生效 · 已应用于对应装备")

func overlay(canvas,key:String,at:Vector2,extent:Vector2,angle:float,alpha:float):
 if not textures.has(key):return
 CombatArt.flush_ordered(canvas)
 canvas.draw_set_transform(at,angle)
 canvas.draw_texture_rect(textures[key],Rect2(-extent*.5,extent),false,Color(1,1,1,alpha))
 canvas.draw_set_transform(Vector2.ZERO)

func paint(canvas,player,combat,zoom:float,shield_sources=null):
 if not player.has_method("passive_state"):return
 draw_count=0
 living.begin(clock)
 living.set_viewport(canvas.get_viewport_rect().size)
 if use_render_snapshots:prepare_render_upgrades(player)
 var links=0
 for i in player.parts.size():
  var core:Dictionary={}
  var state:Dictionary
  if use_render_snapshots:
   if player.parts[i].hp<=0:continue
   core=player.effective_core(i)
   state=render_snapshot(player,i,core)
  else:state=player.passive_state(i)
  if not state.get("alive",false):continue
  var at:Vector2=canvas.world(state.position)
  var cull_margin=maxf(240.0,combat.shield_range(i)*zoom if float(state.get("shield_capacity",0))>0 else 0.0)
  if not canvas.get_viewport_rect().grow(cull_margin).has_point(at):continue
  var origin:Vector2=canvas.world(player.weapon_origin(i))
  var radius=maxf(18,player.module_size(i)*.5+5)*zoom
  var pulses:Dictionary=state.get("pulses",{})
  var angle=float(player.parts[i].angle)
  if core.is_empty():core=player.effective_core(i)
  if state.get("reinforced",false) or core.get("class")=="WallCore":
   # Two inset flanks leave the weapon face unobscured, unlike a generic ring.
   living.add(1,origin,Vector2.ONE*radius*2.25,angle,Color(1,0,1,.85))
   for side in [-1,1]:
    var points=PackedVector2Array()
    for v in [Vector2(-.65,side*.8),Vector2(-.3,side*1.04),Vector2(.38,side*1.04),Vector2(.7,side*.75)]:points.append(origin+v.rotated(angle)*radius)
    CombatArt.polyline(canvas,points,Color(INK,.85),3*zoom,true)
    CombatArt.polyline(canvas,points,Color(GOLD,.86),1.3*zoom,true)
  if float(state.get("shield_capacity",0))>0:
   var reach:float=combat.shield_range(i)*zoom
   var strength=clampf(float(state.shield)/maxf(1,float(state.shield_capacity)),0,1)
   var breaking=float(pulses.get("shield_break",0))
   if (strength>0 and state.get("active",false)) or breaking>0:
    var contact:Vector2=player.parts[i].get("feedback_shield_contact",state.position+Vector2.RIGHT*combat.shield_range(i))
    var contact_uv=(canvas.world(contact)-at)/maxf(1,reach)*.94
    shield_instance(canvas,at,reach,Color(strength,clampf(float(pulses.get("shield_recharge",0)),0,1),0,1),Color(contact_uv.x,contact_uv.y,float(pulses.get("shield_hit",0)),breaking))
  var transition:Dictionary=transitions.get(int(state.uid),{"cloak":0.0,"boost":0.0})
  var cloak_blend=float(transition.cloak)
  if cloak_blend>0:
   living.add(5,origin,Vector2.ONE*radius*2.4,angle,Color(1,0,1,.9*cloak_blend))
   for strand in 3:
    var offset=(strand-1)*radius*.7
    CombatArt.line(canvas,origin+Vector2(-radius,offset+sin(clock*2+strand)*3*zoom),origin+Vector2(radius,offset),Color(PURPLE,.24*cloak_blend),1.5*zoom,true)
  if core.has("coreChip"):
   var chip_type=int(player.db.asset(core.coreChip).get("chipType",0))
   living.add(3,origin,Vector2.ONE*radius*2.2,angle,Color(1,0,clampf(float(pulses.get("chip_trigger",0))*4.5,0,1),.8 if state.active else .25),Color(chip_type,0,0,0))
  for target in state.get("chip_links",[]):
   if links>=MAX_LINKS or int(target)<0 or int(target)>=player.parts.size():break
   links+=1
   var end:Vector2=canvas.world(player.parts[int(target)].position)
   var strength=.22 if float(pulses.get("chip_trigger",0))<=0 else .7
   for n in 5:CombatArt.line(canvas,at.lerp(end,n/5.0),at.lerp(end,(n+.48)/5.0),Color(GOLD,strength),1.3*zoom,true)
   CombatArt.circle(canvas,end,2.1*zoom,Color(GOLD,strength),true,-1,true)
  if float(pulses.get("healed",0))>0 and draw_count<MAX_PULSES:
   draw_count+=1
   living.add(2,origin,Vector2.ONE*radius*2.5,0,Color(1,0,minf(1,pulses.healed*2),1),Color(float(i)*.13,0,0,0))
   for stitch in (0 if draw_audit_skip=="healed_stitches" else 3):
    var p=origin+Vector2((stitch-1)*8,-radius-4)*zoom
    CombatArt.line(canvas,p-Vector2(0,4)*zoom,p+Vector2(0,4)*zoom,Color(REPAIR,minf(1,pulses.healed*2)),2*zoom,true)
    CombatArt.line(canvas,p-Vector2(3,0)*zoom,p+Vector2(3,0)*zoom,Color(REPAIR,minf(1,pulses.healed*2)),2*zoom,true)
  for kind in ["upgrade","reward","installed","reinforced","chip_trigger"]:
   var remaining=float(pulses.get(kind,0))
   if remaining<=0 or draw_count>=MAX_PULSES:continue
   draw_count+=1
   var color=GOLD if kind in ["reinforced","chip_trigger"] else TEAL
   var fade=minf(1,remaining*2)
   if kind in ["upgrade","reward","installed"]:
    living.add(3,origin,Vector2.ONE*radius*2.45,angle,Color(1,0,fade,fade*.8),Color(6,0,0,0))
   # Chip source uses the instanced circuit-packet shader above.
   # Four compact acquisition brackets, only on the actual affected module.
   for corner in 4:
    var a=PI/4+corner*PI/2
    var p=origin+Vector2.from_angle(a)*(radius+7*zoom*(1-fade))
    CombatArt.line(canvas,p,p+Vector2.from_angle(a+2.35)*6*zoom,Color(color,fade*.8),2*zoom,true)
    CombatArt.line(canvas,p,p+Vector2.from_angle(a-2.35)*6*zoom,Color(color,fade*.8),2*zoom,true)
  var total_level=int(state.get("upgrade_rank",0))
  if not use_render_snapshots:
   for id in state.get("upgrades",[]):total_level+=int(player.levels.get(id,0))
  if total_level!=0 and draw_audit_skip!="upgrade_marks":
   for level in mini(3,total_level):
    var mark=origin+Vector2((level-1)*6,radius/zoom+6)*zoom
    CombatArt.polyline(canvas,PackedVector2Array([mark+Vector2(-2,2)*zoom,mark,mark+Vector2(2,2)*zoom]),Color(TEAL,.68),1.5*zoom,true)
  if core.get("class")=="RepairCore" and state.active:
   living.add(2,origin,Vector2.ONE*radius*2.2,angle,Color(1,0,.35 if state.repair_targets.is_empty() else .8,.8),Color(float(i)*.13,0,0,0))
  if core.get("class")=="PackCore":
   living.add(1,origin,Vector2.ONE*radius*2.1,angle,Color(1,0,1,.65),Color(1,0,0,0))
  if player.get("coil_rig")!=null and player.coil_rig.engaged():
   var blend=clampf(player.coil_rig.elapsed/player.coil_rig.duration(),0,1)
   if player.coil_rig.phase=="exit":blend=1-blend
   living.add(1,origin,Vector2.ONE*radius*2.4,angle,Color(1,0,1,blend),Color(2,0,0,0))
  if core.get("class")=="FuelCore" and state.get("active",false):
   var fill=clampf(player.fuel/maxf(1,player.max_fuel),0,1)
   living.add(4,origin,Vector2.ONE*radius*2.25,angle,Color(fill,0,.15+.85*float(transition.boost),.7))
   var base=origin+Vector2(-12,radius/zoom+12)*zoom
   for pip in (0 if draw_audit_skip=="fuel_pips" else 5):
    CombatArt.line(canvas,base+Vector2(pip*6,0)*zoom,base+Vector2(pip*6,4)*zoom,Color(GOLD if player.boost else TEAL,.7 if fill>pip*.2 else .15),2*zoom,true)
  if float(pulses.get("mine_deploy",0))>0 and draw_count<MAX_PULSES:
   draw_count+=1
   var fade=minf(1,float(pulses.mine_deploy)*3)
   for seed in 3:
    var spot=origin+Vector2.from_angle(angle+PI+(seed-1)*.4)*(radius+8*zoom*(1-fade))
    CombatArt.circle(canvas,spot,2.4*zoom,Color(GOLD,fade),true,-1,true)
  if i==0 and float(transition.boost)>0:
   living.add(4,at,Vector2(90,62)*zoom,player.facing.angle(),Color(1,0,float(transition.boost),float(transition.boost)))

 if draw_audit_skip!="enemy_shields":paint_enemy_shields(canvas,combat,zoom,shield_sources)
 living.finish()

 # Actual drone modes, carried salvage and source-linked upgrade ranks.
 for drone in combat.drones:
  if drone.get("docked",false):continue
  var owner=int(drone.get("owner",-1))
  if owner<0 or owner>=player.parts.size() or player.parts[owner].hp<=0:continue
  var at:Vector2=canvas.world(drone.position)
  if not canvas.get_viewport_rect().grow(30).has_point(at):continue
  var mode=str(drone.get("mode","return"))
  if mode=="carry" and drone.get("carrying",false) and drone.get("target",{}).get("pack",false):
   var diamond=PackedVector2Array([at+Vector2(0,7)*zoom,at+Vector2(3,10)*zoom,at+Vector2(0,13)*zoom,at+Vector2(-3,10)*zoom])
   CombatArt.polygon(canvas,diamond,Color(GOLD,.85))
  elif mode=="repair" and player.parts[owner].stun<=0 and not drone.get("target",{}).is_empty() and drone.target.get("feedback_pulses",{}).has("healed") and Vector2(drone.position).distance_to(drone.target.position)<=float(drone.data.get("droneActionRange",0))*48:
   paint_repair_tether(canvas,drone,zoom)
  var level=0
  for id in player.levels:
   if drone.data.id in player.db.asset(id).get("dronesList",[]):level+=int(player.levels[id])
  for pip in (0 if draw_audit_skip=="drone_pips" else mini(3,level)):CombatArt.circle(canvas,at+Vector2((pip-1)*4,-12)*zoom,1.3*zoom,Color(TEAL,.85),true,-1,true)

func paint_repair_tether(canvas,drone:Dictionary,zoom:float):
 var batch_painter=AttackShaders.route(canvas,"repair_drone",not bool(drone.get("friendly",true)))
 if batch_painter is AttackShaders.Painter and batch_painter.owner_layer!=null and not batch_painter.owner_layer.trace_commands:
  if batch_painter.owner_layer.repair_tether_batch.paint(batch_painter,drone,zoom,clock):return
 var start:Vector2=canvas.world(drone.position)
 var end:Vector2=canvas.world(drone.target.position)
 var axis=start.direction_to(end)
 # Working repairers sit on the wound; retain a short feeding neck at contact.
 if start.distance_squared_to(end)<1.0:
  axis=Vector2.from_angle(float(drone.get("angle",0)))
  start=end-axis*9.0*zoom
 var side=axis.orthogonal()
 var points=PackedVector2Array()
 for i in 9:
  var t=float(i)/8.0
  points.append(start.lerp(end,t)+side*sin(t*PI)*sin(clock*7.0-t*5.0)*2.0*zoom)
 var painter=AttackShaders.route(canvas,"repair_drone",not bool(drone.get("friendly",true)))
 CombatArt.polyline(painter,points,Color(INK,.8),3.2*zoom,true)
 CombatArt.polyline(painter,points,Color(REPAIR,.9),1.7*zoom,true)
 CombatArt.circle(painter,end,2.2*zoom,Color(REPAIR,.75),true,-1,true)

func update_transitions(player,dt:float):
 var live:Dictionary={}
 for part in player.parts:
  if part.hp<=0:continue
  var uid=int(part.feedback_uid)
  live[uid]=true
  if not transitions.has(uid):transitions[uid]={"cloak":0.0,"boost":0.0}
  var state:Dictionary=transitions[uid]
  state.cloak=move_toward(float(state.cloak),1.0 if part.get("cloaked",false) else 0.0,dt/.18)
  state.boost=move_toward(float(state.boost),1.0 if player.boost else 0.0,dt/.14)
 for uid in transitions.keys():
  if not live.has(uid):transitions.erase(uid)

func shield_instance(canvas,at:Vector2,reach:float,state:Color,event:Color):
 if living.add(0,at,Vector2.ONE*reach*2.12,0,state,event):return
 # Budget overflow retains truthful protection silhouettes, never invisible shields.
 var tint=TEAL if state.b<.5 else Color("ba466b")
 CombatArt.arc(canvas,at,reach,0,TAU,40,Color(tint,.22+state.r*.17),1.2,true)
 CombatArt.arc(canvas,at,reach,clock*.7,clock*.7+.6,12,Color(tint,.55),2,true)
 if event.b>0:
  var angle=Vector2(event.r,event.g).angle()
  CombatArt.arc(canvas,at,reach,angle-.2,angle+.2,10,Color(tint,event.b*3),3,true)

func paint_enemy_shields(canvas,combat,zoom:float,prepared_sources=null):
 var active_keys:Dictionary={}
 if prepared_sources!=null:
  for source in prepared_sources:paint_enemy_shield(canvas,zoom,source.enemy,int(source.index),source.gun,source.core,active_keys)
 else:
  for enemy in combat.enemies:
   if enemy.hp<=0:continue
   for index in enemy.get("guns",[]).size():
    var gun:Dictionary=enemy.guns[index]
    var core:Dictionary=combat.db.asset(gun.id)
    if core.get("class")=="ShieldCore":paint_enemy_shield(canvas,zoom,enemy,index,gun,core,active_keys)
 for key in enemy_shield_states.keys():
  if not active_keys.has(key):enemy_shield_states.erase(key)

func paint_enemy_shield(canvas,zoom:float,enemy:Dictionary,index:int,gun:Dictionary,core:Dictionary,active_keys:Dictionary):
 var key=str(enemy.uid)+":"+str(index)
 active_keys[key]=true
 var capacity=float(core.maxShieldHealth)
 var strength=clampf(float(gun.get("shield",capacity))/maxf(1,capacity),0,1)
 var serial=int(gun.get("feedback_shield_hit_serial",0))
 if not enemy_shield_states.has(key):enemy_shield_states[key]={"serial":0,"hit":-10.0,"break":-10.0,"recharge":-10.0,"strength":strength}
 var history:Dictionary=enemy_shield_states[key]
 if serial!=history.serial:history.hit=clock;history.serial=serial
 if strength<=0 and history.strength>0:history["break"]=clock
 if strength>history.strength:history.recharge=clock
 history.strength=strength
 var breaking=maxf(0,.7-(clock-float(history["break"])))
 if (strength<=0 or enemy.stun>0) and breaking<=0:return
 var at:Vector2=canvas.world(enemy.position)
 var reach=float(core.ShieldRange)*48*zoom
 if not canvas.get_viewport_rect().grow(reach).has_point(at):return
 var contact:Vector2=gun.get("feedback_shield_contact",enemy.position+Vector2.RIGHT*reach/maxf(.01,zoom))
 var contact_uv=(canvas.world(contact)-at)/maxf(1,reach)*.94
 shield_instance(canvas,at,reach,Color(strength,maxf(0,.7-(clock-float(history.recharge))),0 if enemy.get("role","")=="friendly" else 1,1),Color(contact_uv.x,contact_uv.y,maxf(0,.25-(clock-float(history.hit))),breaking))

static func stat_name(db,key:String)->String:
 if key.is_valid_float():key=str(int(key.to_float()))
 var names={"2":["Weapon rate","武器射速"],"3":["Weapon range","武器射程"],"10":["Head health","头部耐久"],"11":["Move speed","移动速度"],"12":["Boost speed","加速速度"],"13":["Head rate","头部射速"],"14":["Head damage","头部伤害"],"15":["Weapon damage","武器伤害"],"16":["Segment health","体节耐久"],"17":["Head range","头部射程"]}
 var pair=names.get(key,[key,key]);return db.ui(pair[0],pair[1])

static func stat_art(key:int,db)->Texture2D:
 match key:
  10,16:return UI.icon_texture("armor")
  11:return UI.icon_texture("speed")
  12:return UI.icon_texture("fuel")
  2,13:return UI.icon_texture("rate")
  3,17:return UI.icon_texture("range")
  14,15:return db.core_sprite(db.named("Core_Gun_Cannon"))
 return MUTATION_BUFF

static func stat_fragments(db,stats:Dictionary)->PackedStringArray:
 var result=PackedStringArray()
 for key in stats:
  if is_zero_approx(float(stats[key])):continue
  result.append(stat_name(db,str(key))+" %+.0f%%"%(float(stats[key])*100))
 return result

static func upgrade_summary(db,reward:Dictionary)->String:
 if reward.has("mutation_branch"):return preload("res://scripts/mutation_branches.gd").brief(db,reward)
 var fields={"CoreHealthPercent":["Durability","耐久"],"DamagePercent":["Damage","伤害"],"RateOfFirePercent":["Fire rate","射速"],"RangePercent":["Range","射程"],"ShieldHealthPercent":["Shield capacity","护盾容量"],"ShieldRechargeRatePercent":["Shield recharge","护盾回复"],"ShieldRechargeDelayPercent":["Recharge delay","回复延迟"],"ShieldRangePercent":["Shield radius","护盾半径"],"TankCapacityPercent":["Energy capacity","能量容量"],"maxMinesCountPercent":["Mine capacity","地雷上限"],"minesRechargeRatePercent":["Mine reload time","布雷间隔"],"enginePowerPercent":["Swarm speed","虫群速度"],"efficiencyPercent":["Swarm efficiency","虫群效率"],"rangePercent":["Swarm range","虫群范围"]}
 var parts=PackedStringArray()
 for key in fields:
  if not reward.has(key) or is_zero_approx(float(reward[key])):continue
  if reward.get("name")=="Reward_LevelUP_MineSpawner" and key=="maxMinesCountPercent":continue
  if reward.get("name")=="Reward_LevelUP_Gun_FlameThrower" and key=="RateOfFirePercent":continue
  parts.append(db.ui(fields[key][0],fields[key][1])+" %+.0f%%"%(float(reward[key])*100))
 if reward.get("addDronesCount",0)!=0:parts.append(db.ui("Nest companions +%d","巢内虫群 +%d")%int(reward.addDronesCount))
 return " · ".join(parts)

static func action_name(db,action:String)->String:
 var names={"wall":["Reinforce","加固"],"swap":["Swap","交换"],"move":["Move","移动"],"duplicate":["Duplicate","复制"]}
 var pair=names.get(action,[action,action]);return db.ui(pair[0],pair[1])

static func charge_text(db,action:String,count:int)->String:
 return action_name(db,action)+db.ui(" +%d charges · Armory → select segment → use","次数 +%d · 身体装配 → 选中体节 → 使用")%count
