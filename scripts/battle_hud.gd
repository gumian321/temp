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
const GoalArrow=preload("res://assets/rogue_warnings/chevron.png")
const INK=Color("efede4")
const QUIET=Color("aba9a3")
const PAPER=Color("080808")
const TEAL=Color("ff1764")
const AMBER=Color("d7d3c7")
const ALERT=Color("ff6c89")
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
var encounter_label:Label
var encounter_icon:TextureRect
var supplies
var escort_title:Label
var escort_status:Label
var escort_progress=0.0
var major_boss_bar=false
var goal_label:Label
var goal_arrow:TextureRect
var live_fills:Control
var use_live_fills=false
var use_submission_order=OS.get_environment("RBPEW_LEGACY_HUD_SUBMISSION_ORDER")!="1"
var last_map_mode=false
var cave_swarm=false
var gear_tray_layout=false

class Meter extends Control:
 var amount:Label
 var bar:ProgressBar
 var glyph="armor"
 var accent=TEAL
 var warning=false
 var danger_low=true
 var icon:TextureRect
 var live_fills:CanvasItem
 func _init(symbol:String,tint:Color,dimensions:Vector2):
  glyph=symbol;accent=tint;custom_minimum_size=dimensions;size=dimensions;mouse_filter=MOUSE_FILTER_PASS
  amount=Label.new();amount.mouse_filter=MOUSE_FILTER_IGNORE;amount.add_theme_font_size_override("font_size",17);amount.add_theme_color_override("font_color",INK);add_child(amount)
  bar=ProgressBar.new();bar.min_value=0;bar.max_value=1;bar.step=.001;bar.visible=false;add_child(bar)
  if glyph=="armor":amount.position=Vector2(42,0);amount.size=Vector2(size.x-42,26);amount.add_theme_font_size_override("font_size",18)
  elif glyph=="fuel":amount.position=Vector2(20,0);amount.size=Vector2(size.x-20,16);amount.add_theme_font_size_override("font_size",12);amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  amount.size.y=0
  icon=TextureRect.new();icon.mouse_filter=MOUSE_FILTER_IGNORE;icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  icon.texture=UI.icon_texture("health" if glyph=="armor" else glyph);icon.material=UI.icon_material()
  if glyph=="armor":icon.position=Vector2(0,0);icon.size=Vector2(34,33)
  else:icon.size=Vector2(14,14)
  add_child(icon)
 func _draw():
  if live_fills!=null:return
  paint_tracks(self,Vector2.ZERO)
 func paint_tracks(canvas:CanvasItem,offset:Vector2,factor:Color=Color.WHITE):
  var tint=(ALERT if warning else accent)*factor
  if glyph=="armor":
   track(canvas,Rect2(offset+Vector2(46,28),Vector2(size.x-54,5)),tint,12,factor)
  elif glyph=="fuel":track(canvas,Rect2(offset+Vector2(20,7),Vector2(size.x-68,3)),tint,0,factor)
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
  warning=danger_low and bar.value<=.25
  var text_color=ALERT if warning else INK
  if amount.get_theme_color("font_color")!=text_color:amount.add_theme_color_override("font_color",text_color)
  if bar.value!=previous_fill or warning!=previous_warning:
   if live_fills!=null:live_fills.queue_redraw()
   else:queue_redraw()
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
 const WIDTH = 64.0
 const HEADER = 25.0
 const GAP = 6.0
 const ICON = 42.0
 var db
 var ranks: Dictionary = {}
 var ids: Array = []
 var icon_size = ICON

 func reading(auras: Dictionary, show_strip: bool) -> bool:
  var changed = ranks != auras
  if changed:
   ranks = auras
   ids = ranks.keys()
   accessibility_name = "光环 %d" % ids.size()
  visible = show_strip and not ids.is_empty()
  return changed

 func layout(right: float, bottom: float):
  var count = maxi(1, ids.size())
  var ideal_height = HEADER + count * ICON + (count - 1) * GAP
  var top = clampf(bottom - ideal_height, 16.0, 144.0)
  icon_size = clampf((bottom - top - HEADER - (count - 1) * GAP) / count, 1.0, ICON)
  position = Vector2(right - WIDTH, top)
  size = Vector2(WIDTH, HEADER + count * icon_size + (count - 1) * GAP)
  queue_redraw()

 func _get_tooltip(at: Vector2) -> String:
  if at.y < HEADER: return "当前生效的光环 %d 种" % ids.size()
  var index = floori((at.y - HEADER) / (icon_size + GAP))
  if index < 0 or index >= ids.size(): return ""
  var id: String = ids[index]
  var rank: int = ranks[id]
  return "%s · %d 阶\n%s" % [GearArt.Catalog.name_of(id), rank, GearArt.Catalog.effect(id, rank)]

 func _draw():
  draw_string(UI.font(), Vector2(0, 17), "光环 %d" % ids.size(),
   HORIZONTAL_ALIGNMENT_CENTER, WIDTH, 15, INK)
  for i in ids.size():
   var center = Vector2(WIDTH * .5, HEADER + icon_size * .5 + i * (icon_size + GAP))
   GearArt.organ_badge(self, db, ids[i], center, icon_size)

class SupplyNotice extends Control:
 var pack_icon:Control
 var mount_icon:Control
 var packs:Label
 var pending:Label
 var binding:Label
 var coin_flash:Tween
 func _init():
  size=Vector2(252,24);mouse_filter=MOUSE_FILTER_PASS
  pack_icon=UI.icon(self,"loot",Vector2(24,3),18)
  mount_icon=UI.icon(self,"body",Vector2(92,3),18)
  packs=number(Vector2(47,1),Vector2(40,22))
  pending=number(Vector2(115,1),Vector2(32,22))
  binding=number(Vector2(138,1),Vector2(76,22));binding.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 func number(at:Vector2,extent:Vector2)->Label:
  var result=Label.new();result.add_theme_font_size_override("font_size",14);result.add_theme_color_override("font_color",INK)
  result.mouse_filter=MOUSE_FILTER_IGNORE;result.clip_text=true;result.position=at;result.size=extent;add_child(result);return result
 func reading(pack_count:int,pending_count:int,key:String,show_zero:bool=false):
  pack_icon.visible=show_zero or pack_count>0;packs.visible=pack_icon.visible
  mount_icon.visible=pending_count>0;pending.visible=mount_icon.visible
  binding.visible=mount_icon.visible
  if packs.text!="×%d"%pack_count:packs.text="×%d"%pack_count
  if pending.text!="×%d"%pending_count:pending.text="×%d"%pending_count
  if binding.text!="[%s]"%key:binding.text="[%s]"%key
 func flash_coins():
  if is_instance_valid(coin_flash):coin_flash.kill()
  pack_icon.pivot_offset=pack_icon.size*.5
  pack_icon.scale=Vector2.ONE*1.38
  packs.self_modulate=Color("ffd477")
  coin_flash=create_tween().set_parallel(true)
  coin_flash.tween_property(pack_icon,"scale",Vector2.ONE,.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
  coin_flash.tween_property(packs,"self_modulate",Color.WHITE,.42)

class LiveFills extends Control:
 var hud
 func _draw():hud.paint_live_fills(self)

func setup(owner_game, expedition:bool=false):
 game=owner_game;UI.protect(self);theme=UI.theme();plaque=rail_skin()
 cave_swarm=expedition
 texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_IGNORE
 mission=label(self,game.db.title(game.selected_mission),12);mission.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 health=meter("armor",TEAL,Vector2(208,34));health.tooltip_text=tr_text("甲壳耐久","Carapace integrity")
 fuel=meter("fuel",AMBER,Vector2(162,24));fuel.tooltip_text=tr_text("加速能量","Boost energy")
 if cave_swarm:
  health.amount.add_theme_font_size_override("font_size",22)
  health.tooltip_text="头部生命"
  fuel.icon.texture=UI.icon_texture("evolution");fuel.danger_low=false;fuel.tooltip_text="经验进度"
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
 streak=StreakBadge.new();streak.name="KillStreak";streak.size=StreakBadge.EXTENT;streak.mouse_filter=MOUSE_FILTER_IGNORE;streak.hide();add_child(streak)
 buffs=BuffStrip.new();buffs.name="ActiveMutations";buffs.mouse_filter=MOUSE_FILTER_PASS;buffs.hide();add_child(buffs)
 if cave_swarm and game.run.uses_gold():
  aura_strip = AuraStrip.new()
  aura_strip.name = "ActiveAuras"
  aura_strip.db = game.db
  aura_strip.mouse_filter = MOUSE_FILTER_PASS
  aura_strip.hide()
  add_child(aura_strip)
 encounter_label=label(self,"",16)
 encounter_label.add_theme_color_override("font_color",TEAL)
 encounter_icon=UI.icon(self,"threat",Vector2.ZERO,24) as TextureRect;encounter_icon.modulate=TEAL;encounter_icon.hide()
 encounter_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;encounter_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 supplies=SupplyNotice.new();add_child(supplies)
 if cave_swarm:supplies.pack_icon.texture=UI.icon_texture("scrap")
 if cave_swarm and game.run.uses_gold():supplies.pack_icon.texture=UI.icon_texture("gold_coin")
 escort_title=label(self,"",15);escort_status=label(self,"",13)
 for field in [escort_title,escort_status]:
  field.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;field.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;field.visible=false
 escort_title.add_theme_color_override("font_color",Color("83d9c1"))
 if cave_swarm and game.run.has_campaign_goal():
  goal_label=label(self,"",14)
  goal_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  goal_label.hide()
  goal_arrow=TextureRect.new()
  goal_arrow.texture=GoalArrow;goal_arrow.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  goal_arrow.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  goal_arrow.size=Vector2(24,24);goal_arrow.pivot_offset=Vector2(12,12)
  goal_arrow.mouse_filter=MOUSE_FILTER_IGNORE;goal_arrow.hide();add_child(goal_arrow)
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
func meter(symbol:String,tint:Color,dimensions:Vector2):
 var m=Meter.new(symbol,tint,dimensions);add_child(m);return m
func layout_hud():
 mission.position=Vector2(80,20);mission.size=Vector2(160,18)
 health.position=Vector2(38,39);fuel.position=Vector2(80,74)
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
 skill_label.position=skill_bounds.position+Vector2(64,12);skill_label.size=Vector2(skill_bounds.size.x-174,25)
 skill_state_icon.position=skill_bounds.position+Vector2(skill_bounds.size.x-92,15)
 skill_status.position=skill_bounds.position+Vector2(skill_bounds.size.x-66,13);skill_status.size=Vector2(50,24)
 skill_label.clip_text=true;skill_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 keys.position=Vector2(46,size.y-32);keys.size=Vector2(350,20)
 encounter_label.position=Vector2(size.x/2-65,151);encounter_label.size=Vector2(158,26)
 encounter_icon.position=Vector2(size.x/2-88,151)
 if gear_tray_layout:
  var notice=encounter_panel_rect()
  encounter_label.position=notice.position+Vector2(38,6);encounter_label.size=Vector2(notice.size.x-52,26)
  encounter_icon.position=notice.position+Vector2(13,6)
 supplies.position=Vector2(16,size.y-(100 if gear_tray_layout else 94));supplies.size=Vector2(226,24)
 if is_instance_valid(goal_label):
  var goal=goal_panel_rect()
  goal_arrow.position=goal.position+Vector2(9,4)
  goal_label.position=goal.position+Vector2(39,4);goal_label.size=Vector2(goal.size.x-46,24)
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
 var track=Rect2(rect.position+Vector2(16,31),Vector2(rect.size.x-32,11))
 canvas.draw_rect(track.grow(1),Color("9a805a"))
 canvas.draw_rect(track,Color("251d20"))
 var fill=track
 fill.size.x*=clampf(escort_progress,0.0,1.0)
 if fill.size.x>0.0:
  canvas.draw_rect(fill,Color("8e2638"))
  canvas.draw_rect(Rect2(fill.position,Vector2(fill.size.x,2)),Color("d56864"))
 for i in range(1,SwarmBoss.MAJOR_PLATES):
  var x=track.position.x+track.size.x*i/SwarmBoss.MAJOR_PLATES
  var phase_boundary=i%2==0
  var tick=Rect2(Vector2(x-1,track.position.y-(3 if phase_boundary else 0)),Vector2(2,17 if phase_boundary else 11))
  canvas.draw_rect(tick,Color("dac08c") if phase_boundary else Color(.14,.09,.10,.76))
func rail_skin()->StyleBoxFlat:
 return UI.flat_style(Color(Guide.INK,.96),Guide.FAINT,0)
func plate(rect:Rect2,alert:bool=false):
 Print.paint(self,"alert" if alert else "rail",rect)
func instrument_backings()->Array[Rect2]:
 var health_height=65 if cave_swarm and not fuel.visible else 86
 return [Rect2(12,12,262,health_height),Rect2(size.x/2-84,8,168,45)]
func skill_panel_rect()->Rect2:
 var width=minf(294,maxf(240,size.x-540))
 return Rect2((size.x-width)/2,size.y-66,width,50)
func encounter_panel_rect()->Rect2:
 if gear_tray_layout:return Rect2(size.x/2-199,100 if is_instance_valid(goal_label) else 64,398,38)
 return Rect2(size.x/2-109,145,218,38)
func encounter_health_rect()->Rect2:
 if not major_boss_bar:return Rect2(size.x/2-151,194,302,60)
 var width=minf(830.0,size.x*.76)
 return Rect2((size.x-width)*.5,size.y-137,width,52)
func goal_panel_rect()->Rect2:
 return Rect2(size.x/2-148,60,296,32)
func supply_panel_rect()->Rect2:
 return Rect2(supplies.position-Vector2(4,1),Vector2(230 if supplies.pending.visible else 110,27))
func redraw_cache_regions()->Array:
 var areas:Array=instrument_backings()
 if build_button.visible:areas.append(build_button.get_rect())
 if not game.radar_mode:areas.append(skill_panel_rect())
 var radar_bounds=Radar.bounds(size,bool(game.save.state.settings.get("show_fps",false)))
 if not game.radar_mode:areas.append(Rect2(radar_bounds.position-Vector2(0,24),Vector2(radar_bounds.size.x,24)))
 if is_instance_valid(buffs) and buffs.visible:areas.append(buffs.get_rect())
 if is_instance_valid(aura_strip) and aura_strip.visible:areas.append(aura_strip.get_rect())
 if is_instance_valid(encounter_label) and encounter_label.visible:areas.append(encounter_panel_rect())
 if is_instance_valid(goal_label) and goal_label.visible:areas.append(goal_panel_rect())
 if is_instance_valid(supplies) and supplies.visible:areas.append(supply_panel_rect())
 if is_instance_valid(escort_title) and escort_title.visible:areas.append(encounter_health_rect())
 return areas.map(func(rect):return rect.grow(16))
func redraw_cache_color_targets()->Array:
 # These are the mutable tint owners. Font/theme changes already emit draw.
 return [self,health,fuel,skill_icon,skill_state_icon,skill_status]
func _draw():
 if not is_instance_valid(fuel):return
 var panels=instrument_backings()
 Print.paint(self,"health",panels[0]);Print.paint(self,"health",panels[1])
 if not game.radar_mode:
  var skill=skill_panel_rect()
  Print.paint(self,"skill",skill)
  Print.keycap(self,Rect2(skill.position+Vector2(62,12),Vector2(skill.size.x-170,25)))
 if is_instance_valid(encounter_label) and encounter_label.visible:
  plate(encounter_panel_rect(),true)
 if is_instance_valid(goal_label) and goal_label.visible:plate(goal_panel_rect())
 if is_instance_valid(supplies) and supplies.visible:plate(supply_panel_rect())
 if is_instance_valid(escort_title) and escort_title.visible:
  draw_style_box(plaque,encounter_health_rect())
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
 if run.training:mission.text="技能测试场"
 elif run.expedition:mission.text="第 %d 关 · %s"%[run.stage+1,"铁颚洞穴" if run.stage==0 else SwarmBoss.TITLES[run.stage]]
 var map_mode=bool(game.radar_mode)
 var has_gear_tray: bool = run.ground_loot and is_instance_valid(game.get("loot_tray"))
 if is_instance_valid(aura_strip) and aura_strip.reading(run.active_auras, not map_mode):
  var radar_bounds = Radar.bounds(size, bool(game.save.state.settings.get("show_fps", false)))
  aura_strip.layout(size.x - 14, radar_bounds.position.y - 28)
 if gear_tray_layout != has_gear_tray:
  gear_tray_layout = has_gear_tray
  layout_hud()
 if is_instance_valid(goal_label):refresh_campaign_goal(map_mode)
 var old_status=[last_map_mode, encounter_label.visible, supplies.visible, escort_title.visible, escort_progress, escort_status.text]
 last_map_mode=map_mode
 for item in [skill_icon,skill_label,skill_state_icon,skill_status,build_button,radar_label]:item.visible=not map_mode
 radar_label.visible=not map_mode and not run.training
 build_button.visible=not map_mode and not gear_tray_layout
 var build_key=game.binding_label("build","B")
 var build_text="[%s] 调整身体"%build_key
 if build_button.text!=build_text:build_button.text=build_text;layout_hud()
 build_button.tooltip_text="调整身体 [%s] · 打开后战斗暂停"%build_key
 skill_label.text=game.binding_label("character_skill","Y")
 skill_icon.texture=UI.icon_texture("speed")
 skill_icon.tooltip_text="冲刺 · 短暂无敌"
 var ready:bool=run.dash_cd<=0
 skill_status.text="就绪" if ready else "%.1fs"%run.dash_cd
 skill_state_icon.texture=UI.icon_texture("confirm" if ready else "timer")
 skill_state_icon.modulate=TEAL if ready else QUIET
 skill_icon.modulate=Color.WHITE if ready else Color(1,1,1,.45)
 health.reading(run.hp,run.max_hp,"头部 %d / %d"%[ceili(maxf(0,run.hp)),roundi(run.max_hp)])
 fuel.visible=not gold_run
 if not gold_run: fuel.reading(run.xp,run.next_xp,"Lv.%d"%run.level)
 var seconds: int = int(run.stage_time() if run.expedition and not run.training and not run.preview and not run.endless else run.elapsed)
 timer.text="%02d:%02d"%[seconds/60,seconds%60]
 timer.tooltip_text="关内已用时间 · 击杀 %d"%run.kills
 radar_label.text="地图  "+game.binding_label("radar","A")
 var pending: int = 0 if gear_tray_layout else run.reserve.size()
 var money: String = "金币" if gold_run else "矿石"
 supplies.reading(run.currency,pending,build_key,gold_run)
 supplies.visible=not map_mode and (gold_run or run.currency>0 or pending>0)
 supplies.tooltip_text="%s %d · 待装 %d / %d [%s]" % [money,run.currency,pending,run.RESERVE_CAPACITY,build_key] if run.ground_loot else "矿石 %d · 挖矿或出售体节获得"%run.currency
 encounter_label.text=run.announcement if run.announcement_left>0 else ""
 encounter_label.visible=not map_mode and not encounter_label.text.is_empty()
 encounter_icon.visible=encounter_label.visible
 escort_title.visible=not map_mode and not run.boss.is_empty()
 escort_status.visible=escort_title.visible
 if major_boss_bar!=run.boss.has("plates"):
  major_boss_bar=run.boss.has("plates")
  escort_title.add_theme_color_override("font_color",Color("f0e3c4") if major_boss_bar else Color("83d9c1"))
  escort_status.add_theme_color_override("font_color",INK)
  layout_encounter_health()
  queue_redraw()
 if escort_title.visible:
  escort_title.text=run.boss.get("title",SwarmBoss.TITLES[run.boss.boss_kind])
  escort_status.text="狂暴" if run.boss.phase==2 else "巢域封锁"
  if major_boss_bar:
   var opened=SwarmBoss.shell_open(run.boss)
   var armor="破绽" if opened else "甲壳 %d/%d"%[run.boss.plates,SwarmBoss.MAJOR_PLATES]
   if run.major_player_withdrawn():armor="已撤离"
   var phase=SwarmBoss.major_phase(run.boss)
   escort_status.text="第 %d 阶段 · %s · %s"%[phase,SwarmBoss.major_phase_name(run.boss),armor]
   var phase_color=SwarmBoss.PHASE_COLORS[phase-1]
   var text_color=phase_color.lerp(Color.WHITE,.38) if opened else phase_color
   if escort_status.get_theme_color("font_color")!=text_color:escort_status.add_theme_color_override("font_color",text_color)
  escort_progress=maxf(0.0,run.boss.hp)/run.boss.max_hp
 else:escort_progress=0.0
 if old_status!=[map_mode,encounter_label.visible,supplies.visible,escort_title.visible,escort_progress,escort_status.text]:queue_redraw()

func refresh_campaign_goal(map_mode:bool):
 var run=game.run
 var showing=not map_mode and run.has_campaign_goal()
 if goal_label.visible!=showing:
  goal_label.visible=showing
  queue_redraw()
 goal_arrow.visible=showing
 if not showing:return
 var delta:Vector2=run.campaign_goal_position()-run.pos
 var portal=run.has_stage_portal()
 goal_arrow.rotation=delta.angle()
 goal_arrow.modulate=Color("aff0d8") if portal else Color("f6d08d")
 var near=portal and delta.length_squared()<run.PORTAL_RADIUS*run.PORTAL_RADIUS
 goal_arrow.visible=not near
 if near and not run.portal_armed:
  goal_label.text="退开一步后进入黑洞"
 else:
  goal_label.text="%s  ·  %d 米"%[run.campaign_goal_name(),roundi(delta.length()/48.0)]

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
