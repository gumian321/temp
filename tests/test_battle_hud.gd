extends "res://tests/test_centipede_scene.gd"
var geometry:Array=[]
func settle():
 for i in 4:await process_frame
func shot(tag:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var path="res://artifacts/hud-"+tag+".png"
 check(root.get_texture().get_image().save_png(path)==OK,"Capture "+tag);captures.append(path)
func verify_assembly_layout(h):
 var encounter=game.run.encounters
 var old_event=[encounter.phase,encounter.event_type,encounter.notice_left]
 encounter.phase="warning";encounter.event_type="treasure";encounter.notice_left=0
 var cases=[[1440,900,"Chinese (simplified)",KEY_E],[800,600,"Chinese (simplified)",KEY_E],[960,600,"English",KEY_BACKSPACE],[800,600,"English",KEY_BACKSPACE],[1100,720,"English",KEY_BACKSPACE]]
 for i in cases.size():
  var scenario=cases[i];root.size=Vector2i(scenario[0],scenario[1]);game.db.language=scenario[2]
  game.save.state.settings.bindings.build=scenario[3];game.tutorials.refresh_language();h.refresh();await settle()
  var viewport=root.get_visible_rect()
  var button_rect=h.build_button.get_global_rect()
  var good=h.build_button.is_visible_in_tree() and viewport.encloses(button_rect)
  var font=h.build_button.get_theme_font("font");var px=h.build_button.get_theme_font_size("font_size")
  good=good and font.get_string_size(h.build_button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=h.build_button.size.x-h.build_button.get_theme_stylebox("normal").get_minimum_size().x+1
  var fields=[h.mission,h.health,h.timer,h.streak,h.buffs,h.build_button,h.encounter_label,h.supplies,h.radar_label]
  for a in range(fields.size()):
   for b in range(a+1,fields.size()):
    if fields[a].visible and fields[b].visible:good=good and not fields[a].get_global_rect().intersects(fields[b].get_global_rect())
  good=good and not button_rect.intersects(h.skill_panel_rect()) and not button_rect.intersects(game.tactical_radar.map_bounds())
  check(good,"Readable assembly button avoids other HUD at "+str(scenario));await shot("assembly-button-"+str(i))
 game.db.language=game.db.DEFAULT_LANGUAGE;game.save.state.settings.bindings.erase("build");game.controls.apply();game.tutorials.refresh_language()
 encounter.phase=old_event[0];encounter.event_type=old_event[1];encounter.notice_left=old_event[2]
 root.size=Vector2i(1440,900);h.refresh();await settle()
func execute():
 root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1440,900)
 game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
 game.set_process(false);game.save.fresh();game.save.state.settings.skip_boss=true;game.test_mode=false
 for i in 3:
  game.begin_run()
  while game.deployment_active:await process_frame
  game.set_process(false);await settle()
  check(game.screen=="game","Start/restart %d enters combat without confirmation"%i)
  var before=game.run.elapsed;game._process(.016)
  check(game.run.elapsed>before and game.screen=="game","First frame advances without tip input")
 var h=game.battle_hud
 check(h.build_button.text=="[E] 调整身体" and h.build_button.tooltip_text.contains("战斗暂停"),"Persistent armory button names its action and explains paused combat")
 game.save.state.settings.bindings.build=KEY_BACKSPACE;game.controls.apply();game.tutorials.refresh_bindings();h.refresh()
 check(h.build_button.text.contains("[Backspace]"),"Assembly button follows a rebound assembly key")
 game.joy_ui=true;game.tutorials.refresh_bindings(true);h.refresh()
 check(h.build_button.text=="[B] 调整身体","Assembly button follows controller input")
 game.joy_ui=false;game.save.state.settings.bindings.erase("build");game.controls.apply();game.tutorials.refresh_bindings();h.refresh()
 for instrument in [h.health,h.fuel]:
  check(instrument.icon is TextureRect and instrument.icon.texture is AtlasTexture,"Instrument uses generated raster artwork: "+instrument.glyph)
 check(h.fuel.bar.value==0 and not h.fuel.visible,"Zero fuel capacity hides the irrelevant instrument")
 var max_health:float=game.player.parts[0].max_hp
 check(h.health.amount.text=="%d / %d"%[max_health,max_health] and h.health.bar.value==1,"Initial health uses real maximum")
 check(h.instrument_backings().size()==2 and not h.buffs.visible and not h.streak.visible,"Only health and clock backings are present before combat starts")
 game.combat.hurt_player(0,max_health*.25,0);game._process(.016)
 check(is_equal_approx(h.health.bar.value,.75),"Damage refreshes remaining health in the real loop")
 game.player.install_module(game.db.named("Core_FuelTank").id,1,4)
 game.player.fuel=game.player.max_fuel*.5;h.refresh()
 check(is_equal_approx(h.fuel.bar.value,.5) and h.fuel.amount.text.contains("50%"),"Fuel reports half of actual tank capacity")
 game.run.heat=.42;game.run.elapsed=65;h.refresh()
 check(h.timer.text.contains("12:55"),"Countdown remains text with remaining time")
 game.selected_mission=game.db.named("Endless Mission");h.refresh()
 check(h.timer.text.contains("01:05") and h.timer.tooltip_text.contains("已进行"),"Endless shows elapsed text, not a countdown bar")
 game.selected_mission=game.db.named("Survival Mission")
 game.player.install_module(game.db.named("Core_Gun_Cannon").id,2,4)
 game.run.packs=2;game.run.scraps=37;h.refresh()
 check(h.supplies.packs.text=="×2","The lower supply notice still shows earned packs")
 for dimensions in [Vector2i(1440,900),Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size=dimensions;await settle();game.queue_redraw();await settle()
  var viewport=root.get_visible_rect();var good=true
  var controls=[h.mission,h.health,h.fuel,h.timer]
  var area=0.0
  for control in controls:
   if not control.visible:continue
   var rect=control.get_global_rect()
   if not viewport.encloses(rect) or rect.end.y>100:print("HUD geometry outside band: ",control.name," ",rect)
   good=good and viewport.encloses(rect) and rect.end.y<=100
   area+=rect.get_area()
   for child in control.get_children():
    if (child is Label or child is TextureRect) and child.visible:
     if not rect.encloses(child.get_global_rect()):print("HUD child overflow: ",control.name," ",rect," child ",child.get_global_rect())
     good=good and viewport.encloses(child.get_global_rect()) and rect.encloses(child.get_global_rect())
  for left in range(controls.size()):
   for right in range(left+1,controls.size()):
    if controls[left].visible and controls[right].visible:
     if controls[left].get_global_rect().intersects(controls[right].get_global_rect()):print("HUD overlap: ",controls[left].name," ",controls[left].get_global_rect()," and ",controls[right].name," ",controls[right].get_global_rect())
     good=good and not controls[left].get_global_rect().intersects(controls[right].get_global_rect())
  good=good and area<viewport.get_area()*.06
  var backing_area=0.0
  for rect in h.instrument_backings():
   good=good and viewport.encloses(rect) and rect.end.y<=100
   backing_area+=rect.get_area()
  good=good and backing_area<=viewport.get_area()*.12
  var central_battlefield=Rect2(viewport.size*Vector2(.2,.2),viewport.size*Vector2(.6,.6))
  for rect in h.instrument_backings():
   good=good and not rect.intersects(central_battlefield)
  good=good and h.build_button.size.y<=44
  good=good and viewport.encloses(h.build_button.get_global_rect()) and not h.build_button.get_global_rect().intersects(h.skill_panel_rect())
  good=good and viewport.encloses(h.keys.get_global_rect()) and viewport.encloses(h.radar_label.get_global_rect())
  check(good,"Controls stay within 100px edge band and under 6%; dark backing stays under 12% and clears central combat at "+str(dimensions))
  geometry.append({"window":[dimensions.x,dimensions.y],"passed":good,"occupied_area":area,"fraction":area/viewport.get_area()})
  await shot("%dx%d"%[dimensions.x,dimensions.y])
 await verify_assembly_layout(h)
 for fraction in [1.0,.1,0.0]:
  game.player.parts[0].hp=game.player.parts[0].max_hp*fraction
  game.player.fuel=game.player.max_fuel*fraction
  h.refresh()
  check(is_equal_approx(h.health.bar.value,fraction) and is_equal_approx(h.fuel.bar.value,fraction),"Armor and fuel remain accurate at "+str(fraction))
  check(h.health.warning==(fraction<=.25) and h.fuel.warning==(fraction<=.25),"Low/empty resource warnings at "+str(fraction))
  await shot("state-"+str(roundi(fraction*100)))
 root.size=Vector2i(1440,900);await settle()
 game.run.packs=0;game.run.rewards.queue.clear()
 await click_at(h.build_button.get_global_rect().get_center());check(game.screen=="build","E build button remains clickable")
 game.show_game();await settle();check(game.battle_hud!=h and game.battle_hud.health.amount.text=="0 / %d"%max_health,"Returning rebuilds HUD with current values")
 game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
 var report={"checks":checks,"geometry":geometry,"captures":captures,"passed":checks.all(func(c):return c.passed)}
 FileAccess.open("res://artifacts/battle-hud-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report));quit(0 if report.passed else 1)
