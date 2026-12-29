extends CanvasLayer
const UI=preload("res://scripts/game_ui.gd")
const Print=preload("res://scripts/hud_print_art.gd")
var cards:Dictionary={}
var prompts:Dictionary={}
var keys:Dictionary={}
var joystick=false
var db
var save
var view:Control
var config:Dictionary
var shown:Dictionary={}
var elapsed=0.0
var started=false
var movement_shown=false
var radar_shown=false
var fuel_shown=false
func setup(source,store):
 db=source;save=store;layer=4;config=db.scene_config.TutorialMenuController
 view=Control.new();view.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(view)
 build_cards()

func build_cards():
 UI.protect(view);view.theme=UI.theme();view.scale=Vector2.ONE;view.position=Vector2.ZERO
 var index=0
 for key in ["move","shoot","boost","radar","build","run"]:
  var node=Control.new();node.mouse_filter=Control.MOUSE_FILTER_IGNORE;node.hide();view.add_child(node)
  node.position=Vector2(0,index*82);node.size=Vector2(320,72);node.pivot_offset=Vector2.ZERO
  var backing=Panel.new();backing.size=node.size;backing.mouse_filter=Control.MOUSE_FILTER_IGNORE;backing.add_theme_stylebox_override("panel",Print.skin("health"));node.add_child(backing)
  UI.icon(node,{'move':'next','shoot':'target','boost':'play','radar':'target','build':'gear','run':'play'}[key],Vector2(31,20),28)
  keys[key]=UI.label(node,"",Vector2(68,9),17,UI.AMBER)
  prompts[key]=UI.label(node,"",Vector2(68,35),12,UI.MUTED)
  prompts[key].autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;prompts[key].clip_text=true;prompts[key].max_lines_visible=2;prompts[key].size=Vector2(218,30)
  cards[key]=node;index+=1
 refresh_bindings()
func _process(_dt:float):
 if view==null:return
 view.visible=get_parent().get("screen")=="game"
 if not view.visible:return
 var visible_cards=cards.values().filter(func(card):return card.visible)
 if visible_cards.is_empty():return
 var top=200.0
 var hud=get_parent().get("battle_hud")
 if is_instance_valid(hud) and hud.escort_title.visible:top=272
 var extent=get_viewport().get_visible_rect().size
 var height=visible_cards.size()*82.0-10
 var bottom=extent.y-118
 var factor=minf(1,minf((extent.x-48)/320.0,maxf(72,bottom-top)/height))
 view.scale=Vector2.ONE*factor;view.position=Vector2(24,top)
 for i in visible_cards.size():visible_cards[i].position=Vector2(0,i*82)
func refresh_bindings(using_joy:bool=false):
 joystick=using_joy
 var input=load('res://scripts/input_system.gd')
 for key in keys:
  var binding="W A S D" if key=='move' else (db.ui("MOUSE","鼠标") if key=='shoot' else UI.key_label(int(save.state.settings.bindings.get(key,input.DEFAULTS.get(key,KEY_SPACE))),db.language.begins_with("Chinese")))
  if joystick:binding={'move':'L','shoot':'R / RT','boost':'LT','radar':'A','build':'B','run':'RT'}[key]
  keys[key].text=binding
  prompts[key].text=db.text({'move':'Tutorial_Move','shoot':'Tutorial_Shoot','boost':'Tutorial_Boost','radar':'Tutorial_Radar','build':'Tutorial_Build','run':'Tutorial_Run'}[key])
func refresh_language():
 # Change existing labels in place so visible tips, tweens and counters survive.
 refresh_bindings(joystick)
func reset_run():
 elapsed=0;started=false;movement_shown=false;radar_shown=false;fuel_shown=false
 for timer in shown.values():if is_instance_valid(timer):timer.kill()
 shown.clear()
 for card in cards.values():card.hide()
func tick(dt:float,playing:bool,player,_run):
 if not playing:return
 elapsed+=dt
 if elapsed>=2 and not movement_shown:movement_shown=true;show_tip('move');show_tip('shoot')
 if elapsed>=22 and not radar_shown:radar_shown=true;show_tip('radar')
 if player.max_fuel>0 and not fuel_shown:fuel_shown=true;show_tip('boost')
func show_tip(key:String):
 if not cards.has(key) or shown.has(key):return
 var name=key.capitalize()+'Tutorial'
 var count=int(save.state.tutorials.get(name,0))+1;save.state.tutorials[name]=count;save.save()
 # Source ShowTutorial field is unused; the executable gate is the per-save count.
 if count>int(config.tutorialShowCount):return
 var node=cards[key]
 node.visible=true;node.scale=Vector2.ONE;node.modulate.a=0
 var tween=create_tween();shown[key]=tween
 var duration=[0.25,0.5,1.0,1.5,3.0,6.0][int(config.tutorialTweenDuration)]
 duration=minf(duration,.32)
 tween.tween_property(node,'modulate:a',1.0,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
 tween.tween_interval(float(config.tutorialOnScreenDuration))
 tween.tween_property(node,'modulate:a',0.0,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
 tween.tween_callback(func():node.visible=false;shown.erase(key))
