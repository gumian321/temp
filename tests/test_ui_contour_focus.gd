extends "res://tests/test_ui_small_windows.gd"
## Actual menu focus/hover contours and localized, rebound ability keycaps.
const UI=preload("res://scripts/game_ui.gd")
const OUT="res://artifacts/ui-edge-fixes-20261103/"
var audited:Array=[]
var pixel_samples:Array=[]

func pause_ui(seconds:float=.5):
 await create_timer(seconds).timeout;await settle()

func pointer(at:Vector2):
 var event=InputEventMouseMotion.new();event.position=at;event.global_position=at;Input.parse_input_event(event);await settle()

func key(code:int):
 var focus=root.gui_get_focus_owner()
 if focus!=null:focus.release_focus()
 var event=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true;Input.parse_input_event(event);await process_frame
 event=event.duplicate();event.pressed=false;Input.parse_input_event(event);await settle()

func capture(tag:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(OUT+tag+".png")==OK,"Capture real UI: "+tag)

func audit_styles(tag:String):
 var buttons:Array=[];game.collect_focus_buttons(game.panel,buttons)
 var printed=0;var good=true
 for button in buttons:
  var effect=button.get_meta(&"ui_interaction",null)
  if not is_instance_valid(effect):continue
  if effect.has_printed_skin():
   printed+=1;good=good and button.get_theme_stylebox("focus") is StyleBoxEmpty
  else:
   var focus=button.get_theme_stylebox("focus")
   if focus is StyleBoxFlat:good=good and not focus.draw_center and focus.shadow_size==0
 audited.append({"screen":tag,"buttons":buttons.size(),"printed":printed,"passed":good})
 check(good,"Focus preserves art silhouettes and has no filled shadow box: "+tag)

func verify_focus_pixels(button:Button):
 if DisplayServer.get_name()=="headless":return
 await pointer(Vector2(3,3));button.release_focus();await pause_ui(.35)
 await RenderingServer.frame_post_draw
 var plain=root.get_texture().get_image()
 var skin=button.get_theme_stylebox("normal")
 var mask=skin.texture.get_image()
 var rect=button.get_global_rect()
 button.grab_focus();await pause_ui(.35);await RenderingServer.frame_post_draw
 var focused=root.get_texture().get_image()
 var outside=0;var changed=0;var inside_changed=0
 for y in range(int(rect.size.y)):
  for x in range(int(rect.size.x)):
   var uv=Vector2((x+.5)/rect.size.x,(y+.5)/rect.size.y)
   var mx=clampi(int(uv.x*mask.get_width()),2,mask.get_width()-3)
   var my=clampi(int(uv.y*mask.get_height()),2,mask.get_height()-3)
   var at=Vector2i(rect.position)+Vector2i(x,y)
   var delta=plain.get_pixelv(at)-focused.get_pixelv(at)
   var difference=maxf(absf(delta.r),maxf(absf(delta.g),absf(delta.b)))
   if mask.get_pixel(mx,my).a<.001 and mask.get_pixel(mx-2,my).a<.001 and mask.get_pixel(mx+2,my).a<.001 and mask.get_pixel(mx,my-2).a<.001 and mask.get_pixel(mx,my+2).a<.001:
    outside+=1
    if difference>.005:changed+=1
   elif difference>.025:inside_changed+=1
 var good=outside>100 and changed<4 and inside_changed>3
 pixel_samples.append({"outside_pixels":outside,"outside_changed":changed,"inside_changed":inside_changed,"passed":good})
 check(good,"Keyboard focus stays inside the actual printed silhouette and remains visible")

func execute():
 DirAccess.make_dir_recursive_absolute(OUT)
 root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1440,900)
 game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
 game.set_process(false);game.test_mode=true;game.save.fresh();game.save.state.settings.skip_boss=true;game.save.state.meta=10025
 game.start_run();game.set_process(false)
 for screen in ["home","characters","missions","research","codex","options","controls","changelog","game","build","pause","rewards","research-detail","manual","result"]:
  await show_case(screen);await pause_ui(1.3 if screen=="result" else .7)
  audit_styles(screen)
 game.show_menu();await pause_ui(1.1)
 var buttons:Array=[];game.collect_focus_buttons(game.panel,buttons)
 var deploy=buttons.filter(func(b):return b.text=="出击")[0]
 await verify_focus_pixels(deploy);await capture("home-focus")
 await pointer(deploy.get_global_rect().get_center());await pause_ui(.3);await capture("home-hover")
 check(deploy.focus_mode!=Control.FOCUS_NONE and root.gui_get_focus_owner()==deploy,"Corrected home art retains actual keyboard focus")
 game.show_missions();await pause_ui(.8)
 var view=game.mission_ui
 var good=true
 for row in view.rows:
  for state in ["normal","hover","pressed","hover_pressed"]:
   var skin=row.get_theme_stylebox(state)
   good=good and skin is StyleBoxFlat and skin.bg_color.a==0 and skin.border_width_top==0 and skin.border_width_right==0
 check(good,"All six illustrated mission tiles remain open in every pointer and selected state")
 view.rows[0].grab_focus();await pointer(view.rows[0].get_global_rect().get_center());await pause_ui(.3);await capture("mission-focus")
 for size in [Vector2i(800,600),Vector2i(1920,1080)]:
  root.size=size;await settle();audit_styles("missions-"+str(size))
 root.size=Vector2i(1440,900);await settle();game.show_game();game.tutorials.visible=true;await pause_ui(.4)
 var h=game.battle_hud
 game.joy_ui=false;game.save.state.settings.bindings.erase("character_skill");game.controls.apply();h.refresh()
 check(h.skill_label.text=="空格" and h.skill_icon.tooltip_text.contains("空格"),"Chinese combat keycap and tooltip show 空格")
 game.show_controls();await pause_ui(.5);buttons.clear();game.collect_focus_buttons(game.panel,buttons)
 check(buttons.any(func(b):return b.tooltip_text=="角色技能" and b.text.contains("空格")),"Controls page uses the same Chinese key caption")
 game.show_game();await pause_ui(.4);h=game.battle_hud;h.refresh()
 await capture("skill-chinese")
 game.combat.character_abilities.cooldown=0
 game.save.state.settings.bindings.character_skill=KEY_F;game.controls.apply();h.refresh()
 check(h.skill_label.text=="F","Rebound skill key replaces the localized default")
 await key(KEY_F);h.refresh();check(game.combat.character_abilities.cooldown>0,"Actual rebound key still activates the skill")
 game.joy_ui=true;h.refresh();check(h.skill_label.text=="Y","Controller keeps its physical Y button caption")
 game.joy_ui=false;game.save.state.settings.bindings.erase("character_skill");game.controls.apply();game.db.language="English";h.refresh()
 check(h.skill_label.text=="Space","English mode retains the English keyboard name")
 game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
 var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"screens":audited,"pixel_samples":pixel_samples}
 FileAccess.open(OUT+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
 print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"failed":checks.filter(func(c):return not c.passed),"pixels":pixel_samples}));quit(0 if report.passed else 1)
