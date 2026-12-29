extends Control
## Compact screen-printed instruments matching the combat reference.
const UI=preload("res://scripts/game_ui.gd")
const Print=preload("res://scripts/hud_print_art.gd")
const Guide=preload("res://scripts/field_guide.gd")
const Passive=preload("res://scripts/passive_feedback.gd")
const Compact=preload("res://scripts/compact_canvas.gd")
const Radar=preload("res://scripts/tactical_radar.gd")
const SwarmBoss=preload("res://scripts/rogue/rogue_boss.gd")
const GearArt=preload("res://scripts/rogue/rogue_gear_art.gd")
const CombatArt=preload("res://scripts/combat_art.gd")
const RogueCatalog=preload("res://scripts/rogue/rogue_catalog.gd")
const PassiveHint=preload("res://scripts/rogue/rogue_passive_hint.gd")
const BossDirection=preload("res://scripts/boss_direction.gd")
const GoalArrow=preload("res://assets/rogue_warnings/chevron.png")
const INK=Color("efede4")
const QUIET=Color("aba9a3")
const PAPER=Color("080808")
const TEAL=Color("ff1764")
const AMBER=Color("d7d3c7")
const ALERT=Color("ff6c89")
const LIFE_FILL=Color("27654f")
const LIFE_LOW=Color("873849")
const LIFE_TEXT=Color("fff6e8")
const PHASE_HEALTH_COLORS=[Color("d99b52"),Color("c54a62"),Color("a86cdd")]
var game
var health
var fuel
var mission:Label
var timer:Label
var build_button:Button
var radar_label:Label
var keys:Label
var skill_icon:TextureRect
var skill_label:Label
var skill_state_icon:TextureRect
var skill_status:Label
var plaque:StyleBoxFlat
var streak:StreakBadge
var buffs:BuffStrip
var aura_strip: AuraStrip
var passive_hint: PassiveHint
var passive_targets: Control
var passive_buttons: Dictionary = {}
var encounter_label:Label
var encounter_icon:TextureRect
var supplies
var escort_title:Label
var escort_status:Label
var escort_progress=0.0
var escort_phase=1
var escort_phases=3
var escort_color=PHASE_HEALTH_COLORS[0]
var grove_hit_panel: Panel
var grove_hit_label: Label
var major_boss_bar=false
var goal_bubble:GoalBubble
var portal_hint:Label
var link_label:Label
var live_fills:Control
var use_live_fills=false
var use_submission_order=OS.get_environment("RBPEW_LEGACY_HUD_SUBMISSION_ORDER")!="1"
var last_map_mode=false
var cave_swarm=false
var campaign_hud=false
var gear_tray_layout=false

class Meter extends Control:
 var amount:Label
 var bar:ProgressBar
 var glyph="armor"
 var accent=TEAL
 var warning=false
 var danger_low=true
 var danger_threshold := .25
 var show_trailing := false
 var phase_ticks := PackedFloat32Array()
 var track_rim := Color("829e91")
 var primary=false
 var pressure_caption=false
 var icon:TextureRect
 var live_fills:CanvasItem
 var convoy_tween:Tween
 var trailing_fill := -1.0:
  set(value):
   trailing_fill = value
   redraw_tracks()
 func _init(symbol:String,tint:Color,dimensions:Vector2,primary_health:bool=false):
  glyph=symbol;accent=tint;primary=primary_health;custom_minimum_size=dimensions;size=dimensions;mouse_filter=MOUSE_FILTER_PASS
  amount=Label.new();amount.mouse_filter=MOUSE_FILTER_IGNORE;amount.add_theme_font_size_override("font_size",17);amount.add_theme_color_override("font_color",INK);add_child(amount)
  bar=ProgressBar.new();bar.min_value=0;bar.max_value=1;bar.step=.001;bar.visible=false;add_child(bar)
  if glyph=="armor":amount.position=Vector2(42,0);amount.size=Vector2(size.x-42,26);amount.add_theme_font_size_override("font_size",18)
  elif glyph=="fuel":amount.position=Vector2(20,0);amount.size=Vector2(size.x-20,16);amount.add_theme_font_size_override("font_size",12);amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  amount.size.y=0
  if primary:
   var tube=health_track()
   amount.position=tube.position;amount.size=tube.size
   amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;amount.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
   amount.add_theme_color_override("font_color",LIFE_TEXT)
   amount.add_theme_font_size_override("font_size",20)
   amount.add_theme_color_override("font_outline_color",Color("14111a"))
   amount.add_theme_constant_override("outline_size",2)
   UI.Motion.skip(amount)
  icon=TextureRect.new();icon.mouse_filter=MOUSE_FILTER_IGNORE;icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  icon.texture=UI.icon_texture("health" if glyph=="armor" else glyph);icon.material=UI.icon_material()
  if glyph=="armor":icon.position=Vector2(0,0);icon.size=Vector2(34,33)
  else:icon.size=Vector2(14,14)
  add_child(icon)
 func _draw():
  if live_fills!=null:return
  paint_tracks(self,Vector2.ZERO)
 func health_track()->Rect2:
  return Rect2(39,3,size.x-39,27)
 func paint_tracks(canvas:CanvasItem,offset:Vector2,factor:Color=Color.WHITE):
  var tint=(LIFE_LOW if primary else ALERT) if warning else accent
  if primary:
   var tube=health_track()
   tube.position+=offset
   if has_meta(&"convoy_workshop"):
    get_meta(&"convoy_workshop").paint_life(canvas, tube, bar.value, maxf(bar.value, trailing_fill), tint)
    return
   canvas.draw_rect(tube.grow(2),track_rim*factor)
   canvas.draw_rect(tube.grow(1),Color("131a19")*factor)
   track(canvas,tube,tint*factor,0,factor)
   if show_trailing and trailing_fill > bar.value:
    var start: Vector2 = tube.position + Vector2(tube.size.x * bar.value, 0)
    canvas.draw_rect(Rect2(start, Vector2(tube.size.x * (trailing_fill - bar.value), tube.size.y)), Color("#f1dbad") * factor)
   for fraction in phase_ticks:
    var x: float = tube.position.x + tube.size.x * fraction
    canvas.draw_rect(Rect2(x-1.0,tube.position.y,2.0,6.0),INK*factor)
    canvas.draw_rect(Rect2(x-1.0,tube.end.y-6.0,2.0,6.0),INK*factor)
  elif glyph=="armor":
   track(canvas,Rect2(offset+Vector2(46,28),Vector2(size.x-54,5)),tint*factor,12,factor)
  elif pressure_caption:track(canvas,Rect2(offset+Vector2(20,24),Vector2(size.x-26,3)),tint*factor,0,factor)
  elif glyph=="fuel":track(canvas,Rect2(offset+Vector2(20,7),Vector2(size.x-68,3)),tint*factor,0,factor)
 func track(canvas:CanvasItem,rect:Rect2,tint:Color,divisions:int,factor:Color=Color.WHITE):
  canvas.draw_rect(rect,Color(INK,.15)*factor)
  canvas.draw_rect(Rect2(rect.position,Vector2(rect.size.x*bar.value,rect.size.y)),tint)
  if divisions>0:
   for i in range(1,divisions):
    var x=rect.position.x+rect.size.x*i/divisions
    if canvas==self:canvas.draw_line(Vector2(x,rect.position.y),Vector2(x,rect.end.y),PAPER*factor,1)
    else:canvas.draw_rect(Rect2(x-.5,rect.position.y,1,rect.size.y),PAPER*factor)
 func reading(current:float,limit:float,value:String):
  if amount.text!=value:amount.text=value
  var previous_fill=bar.value
  var previous_warning=warning
  bar.value=clampf(current/limit,0,1) if is_finite(current) and is_finite(limit) and limit>0 else 0
  warning=danger_low and bar.value<=danger_threshold
  var text_color=LIFE_TEXT if primary else (ALERT if warning else INK)
  if amount.get_theme_color("font_color")!=text_color:amount.add_theme_color_override("font_color",text_color)
  if primary and (show_trailing or has_meta(&"convoy_workshop")):
   if trailing_fill < 0.0 or bar.value > previous_fill:
    reset_trail()
   elif bar.value < previous_fill:
    if is_instance_valid(convoy_tween): convoy_tween.kill()
    trailing_fill = maxf(trailing_fill, previous_fill)
    convoy_tween = UI.Motion.animation(self)
    var fade := convoy_tween.tween_property(self, "trailing_fill", bar.value, .38 if show_trailing else .39)
    fade.set_delay(0.0 if show_trailing else .12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
  elif trailing_fill >= 0.0:
   if is_instance_valid(convoy_tween): convoy_tween.kill()
   trailing_fill = -1.0
  if bar.value!=previous_fill or warning!=previous_warning:
   redraw_tracks()

 func reset_trail():
  if is_instance_valid(convoy_tween): convoy_tween.kill()
  trailing_fill = bar.value

 func redraw_tracks():
  if live_fills!=null:live_fills.queue_redraw()
  else:queue_redraw()

class GoalBubble extends Control:
 var portal=false:
  set(value):
   if portal==value:return
   portal=value;queue_redraw()

 func _init():
  size=Vector2.ONE*34;pivot_offset=size*.5;mouse_filter=MOUSE_FILTER_IGNORE;z_index=3

 func _draw():
  var at=size*.5
  var tint=Color("aff0d8") if portal else Color("f6d08d")
  draw_circle(at,20.0,Color(tint,.16),true,-1,true)
  draw_circle(at,16.0,Color("192222"),true,-1,true)
  draw_arc(at,15.0,0,TAU,32,tint,1.6,true)
  draw_texture_rect(GoalArrow,Rect2(at-Vector2.ONE*8,Vector2.ONE*16),false,tint)

class ArmoryButton extends Button:
 func _ready():
  var icon=TextureRect.new();icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.texture=UI.icon_texture("gear");icon.material=UI.icon_material();icon.position=Vector2(26,9);icon.size=Vector2(26,26);icon.mouse_filter=MOUSE_FILTER_IGNORE;add_child(icon)

class StreakBadge extends Control:
 var compact
 const EXTENT=Vector2(298,98)
 var title=""
 var count=""
 var fill=0.0
 var impact=0.0
 var burst=false

 func reading(momentum,db,show_badge:bool):
  visible=show_badge and (momentum.chain>=2 or momentum.burst_left>0)
  if not visible:return
  burst=momentum.burst_left>0
  title=db.ui("OVERDRIVE","狂热") if burst else db.ui("CHAIN","连杀")
  count="×%d"%momentum.chain if momentum.chain>=2 else ""
  fill=momentum.burst_left/momentum.BURST_DURATION if burst else momentum.remaining/momentum.CHAIN_WINDOW
  var since_hit:float=momentum.CHAIN_WINDOW-momentum.remaining if momentum.chain>0 else 10.0
  if burst:since_hit=minf(since_hit,momentum.BURST_DURATION-momentum.burst_left)
  impact=1.0-clampf(since_hit/(.56 if burst else .38),0,1)
  queue_redraw()

 func _draw():
  if compact==null:paint(self)
  else:
   compact.begin(self)
   paint(compact)
   compact.finish()

 func paint(canvas):
  if title.is_empty():return
  var tint=Color("ffc35b") if burst else Color("ff3879")
  var center=Vector2(size.x*.5,45)
  var flash=impact*impact
  var opacity=clampf(fill*10.0,0,1)
  if opacity<=0.0:return
  canvas.draw_set_transform(center)
  var backing=Print.texture("streak_overdrive" if burst else "streak_chain")
  canvas.draw_texture_rect(backing,Rect2(-134,-38.5,268,77),false,Color(Color.WHITE,opacity*(.88+flash*.12)))
  var timer_art=Print.texture("streak_timer")
  var timer_rect=Rect2(-64,42,128,3.5)
  canvas.draw_texture_rect(timer_art,timer_rect,false,Color(tint,opacity*.23))
  var fraction=clampf(fill,0,1)
  var timer_source=Rect2(Vector2.ZERO,timer_art.get_size())
  timer_source.size.x*=fraction
  timer_rect.size.x*=fraction
  canvas.draw_texture_rect_region(timer_art,timer_rect,timer_source,Color(tint,opacity))
  var font=UI.font()
  var text=title if count.is_empty() else count
  var px=28 if count.is_empty() else 36
  var text_width=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
  canvas.draw_set_transform(center+Vector2(0,10 if count.is_empty() else 21),0,Vector2.ONE*(1+flash*.09))
  canvas.draw_string_outline(font,Vector2(-text_width*.5,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(PAPER,opacity))
  canvas.draw_string(font,Vector2(-text_width*.5,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(INK,opacity))
  canvas.draw_set_transform(center)
  if not count.is_empty():canvas.draw_string(font,Vector2(-86,-10),title,HORIZONTAL_ALIGNMENT_CENTER,172,12,Color(tint,opacity))
  canvas.draw_set_transform(Vector2.ZERO)

class BuffStrip extends Control:
 var compact
 const WIDTH=184
 const HEADER=40
 const ROW=29
 const BUFF_COLOR=Color("b1ead0")
 var stats:Dictionary
 var language=""
 var burst_seconds=0
 var title=""
 var entries:Array[Dictionary]=[]
 var columns=1
 var rows=0

 func reading(values:Dictionary,burst:float,db,show_buffs:bool):
  var seconds=ceili(burst)
  if stats!=values or language!=db.language or burst_seconds!=seconds:
   stats=values.duplicate();language=db.language;burst_seconds=seconds
   title=db.ui("MUTATIONS","增益")
   entries.clear()
   var ids=stats.keys()
   ids.sort_custom(func(a,b):return int(a)<int(b))
   for id in ids:
    var value=float(stats[id])
    if is_zero_approx(value):continue
    entries.append({"icon":Passive.stat_art(int(id),db),"label":Passive.stat_name(db,str(id)),"value":"%+.0f%%"%(value*100),"color":BUFF_COLOR if value>0 else ALERT})
   if seconds>0:
    entries.push_front({"icon":UI.icon_texture("rate"),"label":db.ui("Overdrive","狂热"),"value":"%ds"%seconds,"color":Color("ffc35b")})
   queue_redraw()
  visible=show_buffs and not entries.is_empty()

 func layout(right:float,top:float,bottom:float):
  var next_columns=2 if HEADER+ROW*entries.size()>bottom-top else 1
  if columns!=next_columns:columns=next_columns;queue_redraw()
  rows=ceili(float(entries.size())/columns)
  position=Vector2(right-WIDTH,top)
  size=Vector2(WIDTH,HEADER+rows*ROW)

 func _get_tooltip(at:Vector2)->String:
  var row=floori((at.y-HEADER)/ROW)
  if row<0:return title
  var column=floori(at.x/(WIDTH/columns))
  var index=row*columns+column
  if index<0 or index>=entries.size():return ""
  var item=entries[index]
  return "%s  %s"%[item.label,item.value]

 func _draw():
  if compact==null:paint(self)
  else:
   compact.begin(self)
   paint(compact)
   compact.finish()

 func paint(canvas):
  if entries.is_empty():return
  var font=UI.font()
  Print.paint(canvas,"alert",Rect2(0,0,WIDTH,HEADER))
  canvas.draw_texture_rect(Passive.MUTATION_BUFF,Rect2(20,2,37,37),false)
  canvas.draw_string(font,Vector2(62,26),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)
  var width:float=float(WIDTH)/columns
  for i in entries.size():
   var item=entries[i]
   var pos=Vector2((i%columns)*width,HEADER+(i/columns)*ROW)
   canvas.draw_rect(Rect2(pos+Vector2(4,2),Vector2(width-8,ROW-3)),Color(PAPER,.89))
   canvas.draw_rect(Rect2(pos+Vector2(4,4),Vector2(2,ROW-7)),item.color)
   var icon:Texture2D=item.icon
   var icon_size=icon.get_size()
   var extent=icon_size*(21.0/maxf(icon_size.x,icon_size.y))
   canvas.draw_texture_rect(icon,Rect2(pos+Vector2(24,14)-extent*.5,extent),false)
   if columns==1:
    var px=12 if font.get_string_size(item.label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<81 else 10
    canvas.draw_string(font,pos+Vector2(42,19),item.label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
   canvas.draw_string(font,pos+Vector2(width-61,19),item.value,HORIZONTAL_ALIGNMENT_RIGHT,50,14,item.color)

class AuraStrip extends Control:
 const WIDTH = 86.0
 const HEADER = 25.0
 const GAP = 6.0
 const ICON = 42.0
 var db
 var run
 var hint: PassiveHint
 var ranks: Dictionary = {}
 var ids: Array = []
 var buttons: Dictionary = {}
 var icon_size = ICON
 var columns = 1

 func reading(auras: Dictionary, show_strip: bool) -> bool:
  var changed = ranks != auras
  if changed:
   ranks = auras
   ids = ranks.keys()
   accessibility_name = "%s %d" % [ExpeditionText.text("被动") if run.campaign_armory else ExpeditionText.text("光环"), ids.size()]
   sync_buttons()
  visible = show_strip and not ids.is_empty()
  return changed

 func layout(right: float, bottom: float):
  columns = 2 if ids.size() > 6 else 1
  var count = maxi(1, ceili(ids.size() / float(columns)))
  var ideal_height = HEADER + count * ICON + (count - 1) * GAP
  var top = clampf(bottom - ideal_height, 16.0, 144.0)
  icon_size = clampf((bottom - top - HEADER - (count - 1) * GAP) / count, 1.0, ICON)
  position = Vector2(right - WIDTH * columns, top)
  size = Vector2(WIDTH * columns, HEADER + count * icon_size + (count - 1) * GAP)
  for index in ids.size():
   var button: Button = buttons[ids[index]]
   var rect = icon_rect(index)
   button.position = rect.position
   button.size = rect.size
  queue_redraw()

 func icon_rect(index: int) -> Rect2:
  return Rect2(Vector2((index % columns) * WIDTH + (WIDTH - icon_size) * .5,
   HEADER + float(index / columns) * (icon_size + GAP)), Vector2.ONE * icon_size)

 func sync_buttons():
  for id in buttons.keys():
   if ranks.has(id): continue
   remove_child(buttons[id])
   buttons[id].queue_free()
   buttons.erase(id)
  for id in ids:
   if buttons.has(id): continue
   var button = PassiveHint.hit_button(self, "Aura_" + id)
   button.focus_mode = FOCUS_ALL
   button.add_theme_stylebox_override("focus", UI.focus_style())
   button.accessibility_name = RogueCatalog.name_of(id)
   buttons[id] = button
   hint.bind_button(button, describe.bind(id))

 func describe(id: String) -> String:
  return PassiveHint.details(run, id, ranks.get(id, 0))

 func _get_tooltip(at: Vector2) -> String:
  if at.y < HEADER: return ExpeditionText.text("全部被动自动装备，可同时生效。") if run.campaign_armory else ExpeditionText.text("当前生效的光环 %d 种") % ids.size()
  for index in ids.size():
   if icon_rect(index).has_point(at): return describe(ids[index])
  return ""

 func _draw():
  draw_string(UI.font(), Vector2(0, 17), "%s %d" % [ExpeditionText.text("被动") if run.campaign_armory else ExpeditionText.text("光环"), ids.size()],
   HORIZONTAL_ALIGNMENT_CENTER, WIDTH * columns, 15, INK)
  for i in ids.size():
   GearArt.organ_badge(self, db, ids[i], icon_rect(i).get_center(), icon_size)

class SupplyNotice extends Control:
 const COIN_SPRITE=preload("res://assets/ui_field/ironjaw_gold_coin.png")
 const COIN_FLIGHT_TIME=.44
 const GAIN_TIME=.70
 const AMOUNT_WIDTH=40.0
 var pack_icon:Control
 var mount_icon:Control
 var packs:Label
 var pending:Label
 var binding:Label
 var coin_flash:Tween
 var coin_flights:Array[Dictionary]=[]
 var gold_gain=0
 var gain_left=0.0
 var symbol=""
 var gain_tint=Color("ffd477")
 func _init():
  size=Vector2(252,24);mouse_filter=MOUSE_FILTER_PASS
  pack_icon=UI.icon(self,"loot",Vector2(24,3),18)
  mount_icon=UI.icon(self,"body",Vector2(92,3),18)
  packs=number(Vector2(47,1),Vector2(AMOUNT_WIDTH,22))
  pending=number(Vector2(115,1),Vector2(32,22))
  binding=number(Vector2(138,1),Vector2(76,22));binding.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  set_process(false)
 func number(at:Vector2,extent:Vector2)->Label:
  var result=Label.new();result.add_theme_font_size_override("font_size",14);result.add_theme_color_override("font_color",INK)
  result.mouse_filter=MOUSE_FILTER_IGNORE;result.clip_text=true;result.position=at;result.size=extent;add_child(result);return result
 func reading(pack_count:int,pending_count:int,key:String,show_zero:bool=false):
  pack_icon.visible=show_zero or pack_count>0;packs.visible=pack_icon.visible
  mount_icon.visible=pending_count>0;pending.visible=mount_icon.visible
  binding.visible=mount_icon.visible
  var amount=("%s%d"%[symbol,pack_count]) if not symbol.is_empty() else "×%d"%pack_count
  if packs.text!=amount:
   packs.text=amount
   var font_width=packs.get_theme_font("font").get_string_size(amount,HORIZONTAL_ALIGNMENT_LEFT,-1,packs.get_theme_font_size("font_size")).x
   packs.size.x=maxf(AMOUNT_WIDTH,ceilf(font_width)+2.0)
   var extra=packs.size.x-AMOUNT_WIDTH
   mount_icon.position.x=92+extra
   pending.position.x=115+extra
   binding.position.x=138+extra
   size.x=226+extra
  if pending.text!="×%d"%pending_count:pending.text="×%d"%pending_count
  if binding.text!="[%s]"%key:binding.text="[%s]"%key
 func flash_coins():
  if is_instance_valid(coin_flash):coin_flash.kill()
  pack_icon.pivot_offset=pack_icon.size*.5
  pack_icon.scale=Vector2.ONE*1.38
  packs.self_modulate=gain_tint
  coin_flash=create_tween().set_parallel(true)
  coin_flash.tween_property(pack_icon,"scale",Vector2.ONE,.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
  coin_flash.tween_property(packs,"self_modulate",Color.WHITE,.42)
 func receive_coins(amount:int, origin:Vector2):
  if not symbol.is_empty():
   _record_gain(amount)
   set_process(true)
   queue_redraw()
   return
  if coin_flights.size()>=6:
   coin_flights[-1].amount+=amount
  else:
   coin_flights.append({"start":origin-global_position,"age":0.0,"amount":amount})
  set_process(true)
  queue_redraw()
 func _record_gain(amount:int):
  gold_gain=gold_gain+amount if gain_left>0.0 else amount
  gain_left=GAIN_TIME
  flash_coins()
 func _process(dt:float):
  gain_left=maxf(0.0,gain_left-dt)
  var arrived=0
  for i in range(coin_flights.size()-1,-1,-1):
   coin_flights[i].age+=dt
   if coin_flights[i].age<COIN_FLIGHT_TIME:continue
   arrived+=int(coin_flights[i].amount)
   coin_flights.remove_at(i)
  if arrived>0:_record_gain(arrived)
  set_process(not coin_flights.is_empty() or gain_left>0.0)
  queue_redraw()
 func _draw():
  var target=pack_icon.position+pack_icon.size*.5
  for flight in coin_flights:
   var start:Vector2=flight.start
   var bend=start.lerp(target,.46)+Vector2.UP*minf(106.0,start.distance_to(target)*.26)
   var progress=clampf(float(flight.age)/COIN_FLIGHT_TIME,0.0,1.0)
   var at=start.bezier_interpolate(bend,bend,target,progress)
   var tail=start.bezier_interpolate(bend,bend,target,maxf(0.0,progress-.13))
   CombatArt.stamp(self,"streak",tail.lerp(at,.5),Vector2(tail.distance_to(at),11.0),tail.angle_to_point(at),Color("ffd477"))
   GearArt.emblem(self,COIN_SPRITE,at,lerpf(34.0,17.0,progress))
  if gain_left>0.0:
   var fade=clampf(gain_left/.24,0.0,1.0)
   var baseline=Vector2(18.0,-5.0-(1.0-gain_left/GAIN_TIME)*13.0)
   var amount="+%s%d"%[symbol,gold_gain]
   var ink=Color("ffe29a") if symbol.is_empty() else gain_tint
   draw_string_outline(UI.font(),baseline,amount,HORIZONTAL_ALIGNMENT_CENTER,74,22,4,Color(.10,.06,.02,fade))
   draw_string(UI.font(),baseline,amount,HORIZONTAL_ALIGNMENT_CENTER,74,22,Color(ink,fade))

class LiveFills extends Control:
 var hud
 func _draw():hud.paint_live_fills(self)

func setup(owner_game, expedition:bool=false):
 game=owner_game;UI.protect(self);theme=UI.theme();plaque=rail_skin()
 cave_swarm=expedition
 campaign_hud=cave_swarm and game.run.uses_gold()
 texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_IGNORE
 if cave_swarm and game.run.body != null:
  passive_targets = Control.new()
  passive_targets.name = "MountedPassives"
  passive_targets.mouse_filter = MOUSE_FILTER_IGNORE
  add_child(passive_targets)
  passive_hint = PassiveHint.new()
  add_child(passive_hint)
 mission=label(self,game.db.title(game.selected_mission),12);mission.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 mission.visible=not campaign_hud
 health=meter("armor",LIFE_FILL if campaign_hud else TEAL,Vector2(257,34) if campaign_hud else Vector2(208,34),campaign_hud)
 health.tooltip_text=tr_text("甲壳耐久","Carapace integrity")
 fuel=meter("fuel",AMBER,Vector2(284,30) if campaign_hud else Vector2(162,24));fuel.tooltip_text=tr_text("加速能量","Boost energy")
 if campaign_hud:
  fuel.pressure_caption=true
  fuel.amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
  fuel.icon.position.y=4
 if cave_swarm:
  if not campaign_hud:health.amount.add_theme_font_size_override("font_size",22)
  health.tooltip_text=ExpeditionText.text("生命")
  fuel.icon.texture=UI.icon_texture("threat" if campaign_hud else "evolution");fuel.danger_low=false
  fuel.tooltip_text=ExpeditionText.text("附近敌虫、退路和最近受伤决定增援速度") if campaign_hud else ExpeditionText.text("经验进度")
 timer=label(self,"",26);timer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 build_button=ArmoryButton.new();add_child(build_button);build_button.size=Vector2(236,44);build_button.alignment=HORIZONTAL_ALIGNMENT_LEFT;build_button.add_theme_font_size_override("font_size",13);build_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;build_button.pressed.connect(game.show_build)
 for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
  var style=Print.skin("alert" if state in ["hover","pressed","focus","hover_pressed"] else "rail")
  style.content_margin_left=60;style.content_margin_right=24;style.content_margin_top=0;style.content_margin_bottom=0
  build_button.add_theme_stylebox_override(state,style)
 build_button.size=Vector2(236,44)
 radar_label=label(self,tr_text("地图  TAB","MAP  TAB"),10)
 keys=label(self,"",11);keys.hide()
 skill_icon=TextureRect.new();skill_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;skill_icon.texture=UI.icon_texture("coil");skill_icon.material=UI.icon_material();skill_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;skill_icon.mouse_filter=MOUSE_FILTER_PASS;skill_icon.size=Vector2(32,32);add_child(skill_icon)
 skill_label=label(self,"",15);skill_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;skill_label.add_theme_color_override("font_color",PAPER)
 skill_state_icon=UI.icon(self,"confirm",Vector2.ZERO,20) as TextureRect
 skill_state_icon.modulate=TEAL
 skill_state_icon.mouse_filter=MOUSE_FILTER_PASS
 skill_status=label(self,"",14);skill_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
 skill_status.visible=not cave_swarm
 skill_state_icon.visible=not cave_swarm
 streak=StreakBadge.new();streak.name="KillStreak";streak.size=StreakBadge.EXTENT;streak.mouse_filter=MOUSE_FILTER_IGNORE;streak.hide();add_child(streak)
 buffs=BuffStrip.new();buffs.name="ActiveMutations";buffs.mouse_filter=MOUSE_FILTER_PASS;buffs.hide();add_child(buffs)
 if campaign_hud:
  aura_strip = AuraStrip.new()
  aura_strip.name = "ActiveAuras"
  aura_strip.db = game.db
  aura_strip.run = game.run
  aura_strip.hint = passive_hint
  aura_strip.mouse_filter = MOUSE_FILTER_PASS
  aura_strip.hide()
  add_child(aura_strip)
 encounter_label=label(self,"",16)
 if campaign_hud:
  encounter_label.clip_text=true
  encounter_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  encounter_label.add_theme_color_override("font_outline_color",PAPER)
  encounter_label.add_theme_constant_override("outline_size",6)
 else:encounter_label.add_theme_color_override("font_color",TEAL)
 encounter_icon=UI.icon(self,"threat",Vector2.ZERO,24) as TextureRect;encounter_icon.modulate=TEAL;encounter_icon.hide()
 encounter_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;encounter_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 supplies=SupplyNotice.new();add_child(supplies)
 if cave_swarm:supplies.pack_icon.texture=UI.icon_texture("scrap")
 if campaign_hud:
  var money:Dictionary=game.campaign_currency_ui()
  supplies.pack_icon.texture=UI.icon_texture(money.icon)
  supplies.symbol=money.symbol
  if not supplies.symbol.is_empty():
   supplies.gain_tint=money.ink
   supplies.packs.resized.connect(queue_redraw)
 escort_title=label(self,"",15);escort_status=label(self,"",13)
 for field in [escort_title,escort_status]:
  field.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;field.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;field.visible=false
 escort_title.add_theme_color_override("font_color",Color("83d9c1"))
 if cave_swarm:
  link_label=label(self,"",17)
  link_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  link_label.add_theme_color_override("font_outline_color",Color("17161c"))
  link_label.add_theme_constant_override("outline_size",5)
  link_label.hide()
 if cave_swarm and game.run.has_campaign_goal():
  goal_bubble=GoalBubble.new();goal_bubble.name="CampaignGoalBubble";add_child(goal_bubble)
  portal_hint=label(self,ExpeditionText.text("退开后再进入"),16);portal_hint.size=Vector2(232,29)
  portal_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  portal_hint.add_theme_color_override("font_outline_color",PAPER)
  portal_hint.add_theme_constant_override("outline_size",6)
  portal_hint.hide()
 live_fills=LiveFills.new();live_fills.hud=self;live_fills.mouse_filter=MOUSE_FILTER_IGNORE;live_fills.visible=false;add_child(live_fills)
 resized.connect(layout_hud);layout_hud.call_deferred();refresh()
 if use_submission_order:group_submission(self)
func group_submission(node:Node):
 # Instruments, text and icons occupy separate bounds. Keep their artwork
 # while allowing adjacent equal font/icon materials to share submissions.
 if node is Label:node.z_index=1
 elif node is TextureRect and node.material==UI.icon_material():node.z_index=2
 for child in node.get_children():group_submission(child)
func tr_text(zh:String,en:String)->String:return game.db.ui(en,zh)
func label(parent:Node,value:String,px:int)->Label:
 var l=Label.new();l.text=value;l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",INK);l.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(l);return l
func meter(symbol:String,tint:Color,dimensions:Vector2,primary_health:bool=false):
 var m=Meter.new(symbol,tint,dimensions,primary_health);add_child(m);return m
func layout_hud():
 if not is_instance_valid(game):return
 mission.position=Vector2(80,20);mission.size=Vector2(160,18)
 health.position=Vector2(20,14) if campaign_hud else Vector2(38,39)
 fuel.position=Vector2(21,53) if campaign_hud else Vector2(80,74)
 timer.position=Vector2(size.x/2-77,12);timer.size=Vector2(154,38)
 streak.position=Vector2((size.x-streak.size.x)/2,51)
 build_button.size=Vector2(maxf(220,ceilf(build_button.get_minimum_size().x)),44)
 build_button.position=Vector2(16,size.y-62)
 var radar_bounds=Radar.bounds(size,bool(game.save.state.settings.get("show_fps",false)))
 buffs.layout(size.x-18,16,radar_bounds.position.y-28)
 if is_instance_valid(aura_strip): aura_strip.layout(size.x - 14, radar_bounds.position.y - 28)
 radar_label.position=radar_bounds.position+Vector2(8,-19);radar_label.size=Vector2(radar_bounds.size.x-16,16)
 var skill_bounds=skill_panel_rect()
 skill_icon.position=skill_bounds.position+Vector2(24,9)
 var key_bounds=skill_keycap_rect(skill_bounds)
 skill_label.position=key_bounds.position+Vector2(2,0);skill_label.size=key_bounds.size-Vector2(4,0)
 skill_state_icon.position=skill_bounds.position+Vector2(skill_bounds.size.x-92,15)
 skill_status.position=skill_bounds.position+Vector2(skill_bounds.size.x-66,13);skill_status.size=Vector2(50,24)
 skill_label.clip_text=true;skill_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 keys.position=Vector2(46,size.y-32);keys.size=Vector2(350,20)
 encounter_label.position=Vector2(size.x/2-65,151);encounter_label.size=Vector2(158,26)
 encounter_icon.position=Vector2(size.x/2-88,151)
 if gear_tray_layout:
  var notice=encounter_panel_rect()
  var margins=Vector2(0,0) if campaign_hud else Vector2(38,52)
  encounter_label.position=notice.position+Vector2(margins.x,6);encounter_label.size=Vector2(notice.size.x-margins.y,notice.size.y-10)
  encounter_icon.position=notice.position+Vector2(13,6)
 var supply_bottom = 94.0
 if gear_tray_layout: supply_bottom = game.loot_tray.size.y * game.loot_tray.scale.y + 44.0
 supplies.position=Vector2(16,size.y-supply_bottom);supplies.size=Vector2(226+supplies.packs.size.x-SupplyNotice.AMOUNT_WIDTH,28)
 layout_grove_guide()
 if is_instance_valid(link_label):
  link_label.position=Vector2(size.x/2-210,size.y-109);link_label.size=Vector2(420,30)
 layout_encounter_health()
 queue_redraw()
 if is_instance_valid(live_fills):live_fills.queue_redraw()
func layout_encounter_health():
 var rect=encounter_health_rect()
 if major_boss_bar:
  var title_width=floorf((rect.size.x-32)*.43)
  escort_title.position=rect.position+Vector2(16,4);escort_title.size=Vector2(title_width,25)
  escort_status.position=escort_title.position+Vector2(title_width,0)
  escort_status.size=Vector2(rect.size.x-32-title_width,25)
  escort_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
  escort_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  escort_title.add_theme_font_size_override("font_size",18)
 else:
  escort_title.position=rect.position+Vector2(8,5);escort_title.size=Vector2(286,23)
  escort_status.position=rect.position+Vector2(8,28);escort_status.size=Vector2(286,23)
  escort_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  escort_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  escort_title.add_theme_font_size_override("font_size",15)
func cache_live_items()->Array:
 var items:Array=[live_fills,fuel.amount,streak]
 if game.compact_world!=null:
  streak.compact=Compact.new()
  buffs.compact=Compact.new()
  items.append_array([health.amount,timer,skill_status,buffs,encounter_label,escort_title,escort_status])
 return items

func set_live_fill_layer(enabled:bool):
 if use_live_fills==enabled:return
 use_live_fills=enabled;live_fills.visible=enabled;live_fills.queue_redraw();queue_redraw()
 for meter in [health,fuel]:meter.live_fills=live_fills if enabled else null;meter.queue_redraw()
func paint_live_fills(canvas:CanvasItem):
 for meter in [health,fuel]:
  if meter.visible:meter.paint_tracks(canvas,meter.position,meter.modulate*meter.self_modulate)
 if is_instance_valid(escort_title) and escort_title.visible:
  paint_encounter_health(canvas)
func paint_encounter_health(canvas:CanvasItem):
 if not major_boss_bar:
  canvas.draw_rect(Rect2(Vector2(size.x/2-134,246),Vector2(268*escort_progress,2)),ALERT if cave_swarm else Color("83d9c1"))
  return
 var rect=encounter_health_rect()
 var tube=Rect2(rect.position+Vector2(16,31),Vector2(rect.size.x-32,9))
 var ink:Color=escort_color
 canvas.draw_rect(tube.grow(1),ink.lightened(.35))
 canvas.draw_rect(tube,Color("251d24"))
 var fraction=clampf(escort_progress*escort_phases-(escort_phases-escort_phase),0.0,1.0)
 if fraction>0.0:
  tube.size.x*=fraction
  canvas.draw_rect(tube,ink)
  canvas.draw_rect(Rect2(tube.position,Vector2(tube.size.x,2)),ink.lightened(.24))
func rail_skin()->StyleBoxFlat:
 return UI.flat_style(Color(Guide.INK,.96),Guide.FAINT,0)
func plate(rect:Rect2,alert:bool=false):
 if has_meta(&"convoy_workshop"):
  draw_style_box(get_meta(&"convoy_workshop").plaque(true,alert,"instrument"),rect)
  return
 Print.paint(self,"alert" if alert else "rail",rect)
func instrument_backings()->Array[Rect2]:
 var health_height=65 if cave_swarm and not fuel.visible else 86
 var health_panel=health.get_rect() if campaign_hud else Rect2(12,12,262,health_height)
 if campaign_hud and has_meta(&"convoy_workshop"):health_panel=health_panel.grow(5)
 return [health_panel,Rect2(size.x/2-84,8,168,45)]
func skill_panel_rect()->Rect2:
 var width=minf(294,maxf(240,size.x-540))
 if cave_swarm:width-=88
 return Rect2((size.x-width)/2,size.y-66,width,50)
func skill_keycap_rect(panel:Rect2)->Rect2:
 return Rect2(panel.position+Vector2(62,12),Vector2(panel.size.x-(82 if cave_swarm else 170),25))
func encounter_panel_rect()->Rect2:
 if gear_tray_layout:
  var y=encounter_health_rect().end.y+6.0 if major_boss_bar else 57.0
  if campaign_hud:
   var width=minf(748.0,size.x-48.0)
   return Rect2((size.x-width)*.5,y,width,66)
  return Rect2(size.x/2-199,y,398,38)
 return Rect2(size.x/2-109,145,218,38)
func encounter_health_rect()->Rect2:
 if not major_boss_bar:return Rect2(size.x/2-151,194,302,60)
 var width=minf(830.0,size.x*.76)
 return Rect2((size.x-width)*.5,59 if campaign_hud else 99,width,48)
func supply_panel_rect()->Rect2:
 var width=230.0 if supplies.pending.visible else 110.0
 width+=supplies.packs.size.x-SupplyNotice.AMOUNT_WIDTH
 return Rect2(supplies.position-Vector2(4,1),Vector2(width,27))
func redraw_cache_regions()->Array:
 var areas:Array=instrument_backings()
 if build_button.visible:areas.append(build_button.get_rect())
 if not game.radar_mode:areas.append(skill_panel_rect())
 var radar_bounds=Radar.bounds(size,bool(game.save.state.settings.get("show_fps",false)))
 if not game.radar_mode:areas.append(Rect2(radar_bounds.position-Vector2(0,24),Vector2(radar_bounds.size.x,24)))
 if is_instance_valid(buffs) and buffs.visible:areas.append(buffs.get_rect())
 if is_instance_valid(aura_strip) and aura_strip.visible:areas.append(aura_strip.get_rect())
 if is_instance_valid(encounter_label) and encounter_label.visible:areas.append(encounter_panel_rect())
 if is_instance_valid(supplies) and supplies.visible:areas.append(supply_panel_rect())
 if is_instance_valid(grove_hit_panel) and grove_hit_panel.visible: areas.append(grove_hit_panel.get_rect())
 if is_instance_valid(escort_title) and escort_title.visible:areas.append(encounter_health_rect())
 return areas.map(func(rect):return rect.grow(16))
func redraw_cache_color_targets()->Array:
 # These are the mutable tint owners. Font/theme changes already emit draw.
 return [self,health,fuel,skill_icon,skill_state_icon,skill_status]
func _draw():
 if not is_instance_valid(fuel):return
 var panels=instrument_backings()
 var depot = get_meta(&"convoy_workshop") if has_meta(&"convoy_workshop") else null
 if depot!=null:
  for rect in panels: draw_style_box(depot.plaque(true,false,"instrument"),rect)
 elif campaign_hud:draw_style_box(plaque,panels[1])
 else:
  Print.paint(self,"health",panels[0]);Print.paint(self,"health",panels[1])
 if not game.radar_mode:
  var skill=skill_panel_rect()
  if depot!=null:draw_style_box(depot.plaque(true,false,"instrument"),skill)
  else:
   Print.paint(self,"skill",skill)
   Print.keycap(self,skill_keycap_rect(skill))
 if not campaign_hud and is_instance_valid(encounter_label) and encounter_label.visible:
  plate(encounter_panel_rect(),true)
 if is_instance_valid(supplies) and supplies.visible:plate(supply_panel_rect())
 if is_instance_valid(escort_title) and escort_title.visible:
  draw_style_box(depot.plaque(true,true,"instrument") if depot!=null else plaque,encounter_health_rect())
  if not use_live_fills:paint_encounter_health(self)


func refresh():
 if game.run==null:return
 if cave_swarm:
  refresh_swarm()
  return
 var map_mode=bool(game.radar_mode)
 skill_icon.visible=not map_mode;skill_label.visible=not map_mode;skill_state_icon.visible=not map_mode;radar_label.visible=not map_mode
 build_button.visible=not map_mode
 if last_map_mode!=map_mode:last_map_mode=map_mode;queue_redraw()
 var p=game.player;var run=game.run
 mission.text=game.db.title(game.selected_mission)
 refresh_escort({} if map_mode else run.director.escort_brief())
 var ability=game.combat.character_abilities.state()
 var cooldown=float(ability.get("cooldown",0))
 var binding="Y" if game.joy_ui else UI.key_label(int(game.save.state.settings.bindings.get("character_skill",KEY_SPACE)),game.db.language.begins_with("Chinese"))
 var ready=tr_text("就绪","READY") if cooldown<=0 else "%.1fs"%cooldown
 if p.character_id=="beetle":ready+=tr_text("  甲 %d","  ARMOR %d")%roundi(float(ability.armor))
 if p.character_id=="spider" and not ability.threads.is_empty():ready+=tr_text("  丝 %d","  THREADS %d")%ability.threads.size()
 skill_label.text=binding+("  ×%d"%ability.threads.size() if p.character_id=="spider" and not ability.threads.is_empty() else "")
 skill_icon.texture=UI.icon_texture("silk" if p.character_id=="spider" else "coil")
 skill_state_icon.texture=UI.icon_texture("timer" if cooldown>0 else "confirm")
 skill_status.visible=not map_mode
 skill_status.text="%.1fs"%cooldown if cooldown>0 else tr_text("就绪","READY")
 var skill_bounds=skill_panel_rect()
 skill_state_icon.position=skill_bounds.position+Vector2(skill_bounds.size.x-92,15)
 skill_state_icon.tooltip_text=ready
 var skill_color=TEAL if cooldown<=0 else QUIET
 if skill_status.get_theme_color("font_color")!=skill_color:skill_status.add_theme_color_override("font_color",skill_color)
 skill_state_icon.modulate=TEAL if cooldown<=0 else QUIET
 skill_icon.modulate=Color.WHITE if cooldown<=0 else Color(1,1,1,.45)
 skill_icon.tooltip_text=str(p.character_config.skill_name)+" · "+binding+" · "+ready+"\n"+str(p.character_config.passive)+" · "+str(p.character_config.weakness)
 skill_label.tooltip_text=skill_icon.tooltip_text
 health.reading(p.parts[0].hp,p.parts[0].max_hp,"%d / %d"%[maxf(0,p.parts[0].hp),maxf(0,p.parts[0].max_hp)] if p.parts[0].max_hp>0 else "—")
 var percent=roundi(maxf(0,p.fuel)/p.max_fuel*100) if p.max_fuel>0 else 0
 fuel.visible=p.max_fuel>0
 fuel.reading(p.fuel,p.max_fuel,"%d%%"%percent if p.max_fuel>0 else tr_text("未装蜜囊","NO NECTAR SAC"))
 var countdown=bool(game.selected_mission.get("isTimerCountingDown",false))
 var seconds=maxf(0,run.duration-run.elapsed) if countdown else maxf(0,run.elapsed)
 timer.text="%02d:%02d"%[int(seconds)/60,int(seconds)%60]
 timer.tooltip_text=tr_text("剩余时间","Time remaining") if countdown else tr_text("已进行时间","Time elapsed")
 var momentum=game.combat.momentum
 streak.reading(momentum,game.db,not map_mode)
 buffs.reading(p.stats,momentum.burst_left,game.db,not map_mode)
 if buffs.visible:
  var radar_bounds=Radar.bounds(size,bool(game.save.state.settings.get("show_fps",false)))
  buffs.layout(size.x-18,16,radar_bounds.position.y-28)
 var old_status=[encounter_label.visible,supplies.visible]
 var encounter=run.encounters
 var encounter_text=encounter.title(encounter.event_type) if encounter.phase!="quiet" else ""
 if encounter.notice_left>0:
  encounter_text=encounter.notice
 elif encounter.phase=="warning" and encounter.warning_waiting:
  encounter_text=tr_text("待出现","WAITING")
 elif encounter.event_type=="treasure" and encounter.phase=="active":
  var remaining=encounter.TREASURE_LIFETIME
  for target in encounter.live_specials():
   if target.get("encounter_type")=="treasure":remaining=minf(remaining,maxf(0,encounter.TREASURE_LIFETIME-float(target.age)))
  encounter_text=tr_text("补给 %ds","SUPPLY %ds")%ceili(remaining)
 encounter_label.text=encounter_text
 encounter_label.visible=not map_mode and not encounter_text.is_empty()
 encounter_icon.visible=encounter_label.visible
 supplies.visible=not map_mode and (run.packs>0 or not p.pending.is_empty())
 var build_key="B" if game.joy_ui else UI.key_label(int(game.save.state.settings.bindings.get("build",KEY_E)),game.db.language.begins_with("Chinese"))
 supplies.reading(run.packs,p.pending.size(),build_key)
 supplies.tooltip_text=tr_text("补给 ×%d · 待装 %d  [%s]","Supply ×%d · Pending %d  [%s]")%[run.packs,p.pending.size(),build_key]
 var build_text=tr_text("[%s] 调整身体","[%s] Adjust body")%build_key
 if build_button.text!=build_text:build_button.text=build_text;layout_hud()
 build_button.tooltip_text=tr_text("调整身体 [%s] · 打开后战斗暂停","Adjust body [%s] · Combat pauses while open")%build_key
 if old_status!=[encounter_label.visible,supplies.visible]:queue_redraw()

func refresh_swarm():
 var run=game.run
 var gold_run: bool=run.uses_gold()
 if run.training:mission.text=ExpeditionText.text("技能测试场")
 elif run.expedition and not gold_run:mission.text=ExpeditionText.text("第 %d 关 · %s")%[run.stage+1,ExpeditionText.text("铁颚洞穴") if run.stage==0 else ExpeditionText.text(SwarmBoss.TITLES[run.stage])]
 var map_mode=bool(game.radar_mode)
 if is_instance_valid(passive_hint):
  if map_mode: passive_hint.clear()
  else: sync_mounted_passives(run)
 var has_gear_tray: bool = run.ground_loot and is_instance_valid(game.get("loot_tray"))
 var shown_passives: Dictionary = run.active_auras
 if run.campaign_armory:
  shown_passives = {}
  for id in run.equipped_passives(): shown_passives[id] = run.lv(id)
 if is_instance_valid(aura_strip) and aura_strip.reading(shown_passives, not map_mode):
  var radar_bounds = Radar.bounds(size, bool(game.save.state.settings.get("show_fps", false)))
  aura_strip.layout(size.x - 14, radar_bounds.position.y - 28)
 if gear_tray_layout != has_gear_tray:
  gear_tray_layout = has_gear_tray
  layout_hud()
 if is_instance_valid(goal_bubble):refresh_campaign_goal(map_mode)
 var old_status=[last_map_mode, encounter_label.visible, supplies.visible, escort_title.visible, escort_progress, escort_status.text]
 last_map_mode=map_mode
 for item in [skill_icon,skill_label,build_button,radar_label]:item.visible=not map_mode
 radar_label.visible=not map_mode and not run.training
 build_button.visible=not map_mode and not gear_tray_layout
 var build_key=game.binding_label("build","B")
 var build_action := ExpeditionText.text("整备矿车") if has_meta(&"convoy_workshop") else ExpeditionText.text("调整身体")
 var build_text="[%s] %s"%[build_key,build_action]
 if build_button.text!=build_text:build_button.text=build_text;layout_hud()
 build_button.tooltip_text=ExpeditionText.text("%s [%s] · 打开后战斗暂停")%[build_action,build_key]
 skill_label.text=game.binding_label("character_skill","Y")
 skill_icon.texture=UI.icon_texture("speed")
 skill_icon.tooltip_text=ExpeditionText.text("冲刺 · 短暂无敌")
 skill_icon.modulate=Color.WHITE
 health.reading(run.hp,run.max_hp,"%d / %d"%[ceili(maxf(0,run.hp)),roundi(run.max_hp)])
 fuel.visible=true
 if gold_run: fuel.reading(run.pressure,100.0,ExpeditionText.text("虫潮压力 %d   ·   %d 节")%[roundi(run.pressure),run.body.parts.size()-1])
 else: fuel.reading(run.xp,run.next_xp,"Lv.%d"%run.level)
 var seconds: int = int(run.stage_time() if run.expedition and not run.training and not run.preview and not run.endless else run.elapsed)
 timer.text="%02d:%02d"%[seconds/60,seconds%60]
 timer.tooltip_text=ExpeditionText.text("关内已用时间 · 击杀 %d")%run.kills
 radar_label.text=ExpeditionText.text("地图  ")+game.binding_label("radar","A")
 var pending: int = 0 if gear_tray_layout else run.reserve.size()
 var money: String = game.campaign_currency_ui().name if gold_run else ExpeditionText.text("矿石")
 var balance: int = run.available_currency()
 supplies.reading(balance,pending,build_key,gold_run)
 supplies.visible=not map_mode and (gold_run or balance>0 or pending>0)
 supplies.tooltip_text=ExpeditionText.text("%s %d · 背包 %d / %d [%s]") % [money,balance,run.reserve.size(),run.reserve_capacity(),build_key] if run.ground_loot else ExpeditionText.text("矿石 %d · 挖矿或出售体节获得")%balance
 var gate_notice: String = run.first_gate_notice()
 if not gate_notice.is_empty(): encounter_label.text = gate_notice
 else: encounter_label.text = game.db.gear_text(run.announcement) if run.announcement_left > 0 else ""
 refresh_grove_guide(map_mode)
 var clutch_time: float = run.first_hatchery_clutch_remaining()
 if clutch_time > 0.0:
  var aim_hint = ExpeditionText.text("摇杆瞄卵") if game.joy_ui else ExpeditionText.text("按住左键瞄卵")
  encounter_label.text = ExpeditionText.text("孵化 %.1f 秒 · %s") % [clutch_time, aim_hint]
  if run.hatchery_web_slowed: encounter_label.text += ExpeditionText.text(" · 黏网减速")
 elif run.hatchery_web_slowed:
  encounter_label.text = ExpeditionText.text("黏网减速 · 冲刺脱离")
 var molt: float = run.tyrant_molt_time()
 if molt > 0.0:
  encounter_label.text = ExpeditionText.text("换壳 · 火系可破土壳  %.1f 秒") % molt
 encounter_label.visible=not map_mode and not encounter_label.text.is_empty()
 encounter_icon.visible=encounter_label.visible and not campaign_hud
 escort_title.visible=not map_mode and not run.boss.is_empty()
 escort_status.visible=escort_title.visible
 var major:bool=run.boss.has("plates")
 if major_boss_bar!=major:
  major_boss_bar=major
  escort_title.add_theme_color_override("font_color",Color("f0e3c4") if major_boss_bar else Color("83d9c1"))
  escort_status.add_theme_color_override("font_color",INK)
  layout_hud()
 if escort_title.visible:
  escort_title.text=ExpeditionText.text(run.boss.get("title",SwarmBoss.TITLES[run.boss.boss_kind]))
  if has_meta(&"convoy_workshop"):escort_title.text=get_meta(&"convoy_workshop").Nursery.boss_title(run.boss)
  var boss_element:String=run.boss.get("element","neutral")
  if boss_element!="neutral":escort_title.text="[%s] %s" % [ExpeditionText.text(RogueCatalog.ELEMENT_NAMES[boss_element]),escort_title.text]
  escort_status.text=ExpeditionText.text("狂暴") if run.boss.phase==2 else ExpeditionText.text("巢域封锁")
  if major_boss_bar:
   var opened=SwarmBoss.shell_open(run.boss)
   escort_phase=SwarmBoss.major_phase(run.boss)
   var tyrant: bool = run.boss.get("tyrant_molt", false)
   escort_phases = 2 if tyrant else 3
   escort_color = RogueCatalog.ELEMENT_COLORS[boss_element] if tyrant else PHASE_HEALTH_COLORS[escort_phase-1]
   escort_status.text="%d/%d"%[escort_phase, escort_phases]
   if run.major_player_withdrawn():escort_status.text+=ExpeditionText.text("  已撤离")
   elif opened:escort_status.text+=ExpeditionText.text("  破绽")
   var text_color=escort_color.lerp(Color.WHITE,.38) if opened else escort_color
   if escort_status.get_theme_color("font_color")!=text_color:escort_status.add_theme_color_override("font_color",text_color)
  escort_progress=maxf(0.0,run.boss.hp)/run.boss.max_hp
 else:escort_progress=0.0
 refresh_link_feedback(map_mode)
 if old_status!=[map_mode,encounter_label.visible,supplies.visible,escort_title.visible,escort_progress,escort_status.text]:queue_redraw()

func refresh_grove_guide(map_mode: bool):
 var run = game.run
 var hit: String = "" if map_mode else run.grove_hit_guide()
 var showing_hit = not hit.is_empty()
 var entry: String = "" if map_mode or showing_hit else run.grove_entry_guide(game.joy_ui)
 if showing_hit:
  encounter_label.text = ""
 elif not entry.is_empty():
  encounter_label.text = entry
 if showing_hit and not is_instance_valid(grove_hit_panel):
  grove_hit_panel = Panel.new()
  grove_hit_panel.name = "GroveHitGuide"
  grove_hit_panel.size.x = minf(564.0, size.x - 32.0)
  grove_hit_panel.mouse_filter = MOUSE_FILTER_IGNORE
  grove_hit_panel.add_theme_stylebox_override("panel", UI.flat_style(Color("211b17", .96), Color("bc9670"), 6))
  add_child(grove_hit_panel)
  grove_hit_label = label(grove_hit_panel, "", 22)
  grove_hit_label.position = Vector2(12, 7)
  grove_hit_label.clip_text = true
  grove_hit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
  grove_hit_label.size = Vector2(grove_hit_panel.size.x - 24, 74)
  grove_hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  grove_hit_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
 if is_instance_valid(grove_hit_panel):
  grove_hit_panel.visible = showing_hit
  if showing_hit and grove_hit_label.text != hit:
   grove_hit_label.text = hit
   var tint = Color("ffd27c") if run.grove_counter_demonstrated else Color("ffdbb8")
   grove_hit_label.add_theme_color_override("font_color", tint)
 layout_grove_guide()

func layout_grove_guide():
 if is_instance_valid(grove_hit_panel) and grove_hit_panel.visible:
  grove_hit_panel.size.y = grove_hit_label.get_line_height() * maxi(1, grove_hit_label.get_line_count()) + 20
  grove_hit_label.size.y = grove_hit_panel.size.y - 14
  grove_hit_panel.position = Vector2((size.x - grove_hit_panel.size.x) * .5, maxf(108.0, encounter_panel_rect().end.y + 8.0))

func sync_mounted_passives(run):
 var world = game.world_layer
 var extent = Vector2.ONE * world.organ_icon_size(run.body.character_id) * world.zoom
 var attached: Array[String] = []
 for part in run.body.parts:
  var id: String = part.id
  if not PassiveHint.is_passive(id): continue
  attached.append(id)
  if not passive_buttons.has(id):
   var target = PassiveHint.hit_button(passive_targets, "Passive_" + id)
   target.accessibility_name = RogueCatalog.name_of(id)
   passive_buttons[id] = target
   passive_hint.bind_button(target, describe_mounted_passive.bind(id))
  var button: Button = passive_buttons[id]
  button.size = extent
  button.position = world.world(part.position) - extent * .5
 for id in passive_buttons.keys():
  if id in attached: continue
  passive_targets.remove_child(passive_buttons[id])
  passive_buttons[id].queue_free()
  passive_buttons.erase(id)

func describe_mounted_passive(id: String) -> String:
 return PassiveHint.details(game.run, id, game.run.lv(id))

func refresh_link_feedback(map_mode:bool):
 var run=game.run
 var notice:Dictionary=run.link_feedback
 link_label.visible=not map_mode and notice.get("until",0.0)>run.elapsed
 if not link_label.visible:return
 var recipe:String=notice.recipe
 var title:String=ExpeditionText.text(RogueCatalog.LINKS[recipe].title) if RogueCatalog.LINKS.has(recipe) else game.db.gear_name(recipe)
 link_label.text=(ExpeditionText.text("联动 · ") if RogueCatalog.LINKS.has(recipe) else ExpeditionText.text("融合 · "))+title
 link_label.modulate=Color(RogueCatalog.COLORS[notice.family],clampf((notice.until-run.elapsed)/.20,0.0,1.0))

func refresh_campaign_goal(map_mode:bool):
 var run=game.run
 if map_mode or not run.has_campaign_goal():
  goal_bubble.hide();portal_hint.hide()
  return
 var goal:Vector2=run.campaign_goal_position()
 var on_screen:Vector2=game.world_layer.world(goal)
 var pose=BossDirection.layout(size,on_screen)
 var portal:bool=run.has_stage_portal()
 goal_bubble.visible=not pose.is_empty()
 if goal_bubble.visible:
  goal_bubble.position=Vector2(pose.point)-goal_bubble.size*.5
  goal_bubble.rotation=Vector2(pose.direction).angle()
  goal_bubble.scale=Vector2.ONE*(1.0+.06*sin(run.elapsed*5.0))
  goal_bubble.portal=portal
 portal_hint.visible=portal and not run.portal_armed and run.elapsed>=run.portal_opens_at and goal.distance_to(run.pos)<run.PORTAL_RADIUS
 if portal_hint.visible:
  portal_hint.position=(on_screen+Vector2(-portal_hint.size.x*.5,58)).clamp(Vector2.ONE*8,size-portal_hint.size-Vector2.ONE*8)

func refresh_escort(brief:Dictionary):
 var was_visible=escort_title.visible;var previous=escort_progress
 for field in [escort_title,escort_status]:field.visible=not brief.is_empty()
 if brief.is_empty():
  if was_visible:queue_redraw()
  return
 escort_progress=brief.progress
 escort_title.text=tr_text("护航  %d/%d  ·  %d米","ESCORT  %d/%d  ·  %dm")%[brief.alive,brief.total,ceili(brief.distance/48)]
 match brief.state:
  "far":escort_status.text=tr_text("已离队","OUT OF RANGE")
  "regroup","blocked":escort_status.text=tr_text("待领航","REGROUP")
  "ready":escort_status.text=tr_text("已集合","READY")
  "arriving":escort_status.text=tr_text("正抵达","ARRIVING")
  _:escort_status.text=tr_text("跟随中","FOLLOWING")
 if brief.state=="moving" and brief.separation>brief.range*.75:
  escort_status.text=tr_text("虫群落后","BROOD LAGGING")
 if was_visible!=escort_title.visible:queue_redraw()
 if was_visible!=escort_title.visible or not is_equal_approx(previous,escort_progress):
  if use_live_fills:live_fills.queue_redraw()
  elif escort_title.visible:queue_redraw()
