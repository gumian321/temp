extends "res://tests/test_ui_small_windows.gd"
## Real reference-state captures and bilingual layout for the combat controls.
const OUT="res://artifacts/battle-hud-20261103-qa/"
var layouts:Array=[]

func capture(tag:String):
 if DisplayServer.get_name()=="headless":return
 game.tactical_radar.queue_redraw();game.queue_redraw();await settle()
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(OUT+tag+".png")==OK,"Capture live scene: "+tag)

func click_assembly():
 var at=game.battle_hud.build_button.get_global_rect().get_center()
 var motion=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;Input.parse_input_event(motion);await process_frame
 var event=InputEventMouseButton.new();event.position=at;event.global_position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;Input.parse_input_event(event);await process_frame
 event=event.duplicate();event.pressed=false;Input.parse_input_event(event);await settle()

func execute():
 DirAccess.make_dir_recursive_absolute(OUT)
 root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1440,900)
 game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
 game.set_process(false);game.test_mode=true;game.save.fresh();game.save.state.settings.skip_boss=true
 game.start_run();game.set_process(false)
 game.tutorials.visible=true
 for key in ["Core_Gun_Cannon","Core_FuelTank"]:game.player.append_segment(game.db.named(key).id)
 game.passive_fx.tick(game,0)
 var max_health:float=game.player.parts[0].max_hp
 game.player.parts[0].hp=max_health*.75;game.player.parts[0].stun=1000;game.player.fuel=game.player.max_fuel*.5
 game.run.heat=.42;game.run.elapsed=65;game.run.packs=2;game.run.scraps=37
 game.combat.character_abilities.cooldown=0
 var encounter=game.run.encounters
 var target=encounter.spawn_special("treasure",game.player.head+Vector2(560,180))
 target.age=0;encounter.phase="active";encounter.event_type="treasure";encounter.event_left=24;encounter.notice_left=0
 var h=game.battle_hud;h.refresh();await settle()
 var map=game.tactical_radar.mini;map.next_check=0;map.prepare(game,false)
 var deadline=Time.get_ticks_msec()+15000
 while not map.job.is_empty() and Time.get_ticks_msec()<deadline:map.advance(3000);await process_frame
 check(map.ready,"Actual minimap is ready for the reference-state preview")
 check(h.health.amount.text=="%d / %d"%[max_health*.75,max_health] and is_equal_approx(h.health.bar.value,.75),"Reference health is real player damage")
 check(h.fuel.amount.text=="50%" and h.timer.text=="12:55","Fuel and clock retain actual values")
 check(h.encounter_label.text=="补给 14s","Timed supply banner uses the living target's remaining lifetime")
 target.age=6.2;h.refresh();check(h.encounter_label.text=="补给 8s","Timed supply countdown follows actual target age")
 target.age=0;h.refresh()
 var curse=game.db.kind("CrusedReward").filter(func(reward):return int(reward.buffRewardType)==11 and int(reward.debuffRewardType)==3)[0]
 game.save.state.unlocked.append(curse.id)
 game.run.offers=[curse,game.db.kind("MainCoreTurretReward")[0],game.db.kind("PercentBasicReward")[0]]
 game.show_rewards();await settle()
 check(game.reward_ui.reward_art(curse)==preload("res://scripts/passive_feedback.gd").MUTATION_BUFF,"Card uses the generated buff sprite")
 await capture("reward")
 check(game.run.take_reward(curse),"Take the movement and range trade-off through the run reward path")
 game.show_game();h=game.battle_hud;await settle()
 var momentum=game.combat.momentum
 momentum.chain=7;momentum.remaining=momentum.CHAIN_WINDOW
 h.refresh()
 check(h.streak.title=="连杀" and h.streak.count=="×7" and h.streak.impact>.9,"A kill refreshes the centered streak and triggers its impact")
 check(h.buffs.entries.size()==2 and h.buffs.entries[0].value=="-20%" and h.buffs.entries[1].value=="+20%","Right rail shows the real positive and negative trade-off")
 await capture("chain")
 momentum.chain=18;momentum.burst_left=momentum.BURST_DURATION;h.refresh()
 check(h.streak.burst and h.buffs.entries[0].value=="6s","Overdrive adds a timed buff beside the permanent modifiers")
 await capture("overdrive-full")
 momentum.burst_left=momentum.BURST_DURATION*.42;h.refresh()
 check(is_equal_approx(h.streak.fill,.42),"The overdrive timer still reflects remaining combat time")
 await capture("overdrive-partial")
 momentum.burst_left=momentum.BURST_DURATION;h.refresh()
 for language in ["Chinese (simplified)","English"]:
  game.db.language=language;game.save.state.settings.bindings.build=KEY_BACKSPACE;game.tutorials.refresh_language()
  for dimensions in [Vector2i(800,600),Vector2i(960,600),Vector2i(1280,720),Vector2i(1440,900),Vector2i(1920,1080)]:
   root.size=dimensions;await settle();h.refresh();await settle()
   var view=root.get_visible_rect();var assembly=h.build_button.get_global_rect();var skill=h.skill_panel_rect();var radar=game.tactical_radar.map_bounds()
   var good=view.encloses(assembly) and view.encloses(skill) and view.encloses(radar) and not assembly.intersects(skill) and not assembly.intersects(radar) and not radar.intersects(skill)
   good=good and h.build_button.is_visible_in_tree() and h.build_button.text.contains("[Backspace]")
   check(good,"Assembly button, long binding, ability and map fit without overlap: "+language+str(dimensions))
   var streak_rect=h.streak.get_global_rect();var buff_rect=h.buffs.get_global_rect()
   check(view.encloses(streak_rect) and view.encloses(buff_rect) and is_equal_approx(streak_rect.get_center().x,view.get_center().x) and not streak_rect.intersects(buff_rect) and not buff_rect.intersects(radar),"Centered streak and right-side buffs clear each other and the map")
   check(skill.get_area()<=294*50 and radar.get_area()<=146*146,"Compact lower instruments reserve the battlefield: "+str(dimensions))
   layouts.append({"language":language,"size":str(dimensions),"assembly":str(assembly),"skill":str(skill),"map":str(radar),"passed":good})
   if dimensions in [Vector2i(800,600),Vector2i(1440,900)]:await capture(("zh-" if language.begins_with("Chinese") else "en-")+str(dimensions.x))
 game.db.language=game.db.DEFAULT_LANGUAGE;game.save.state.settings.bindings.erase("build");game.controls.apply();game.tutorials.refresh_language()
 var real_stats=game.player.stats.duplicate()
 for id in [2,3,10,11,12,13,14,15,16,17]:game.player.stats[str(id)]=.2
 root.size=Vector2i(800,450);await settle();h.refresh();await settle()
 check(h.buffs.columns==2 and h.buffs.entries.size()==11 and h.buffs.get_global_rect().end.y<game.tactical_radar.map_bounds().position.y,"A full buff list wraps into two columns above the minimap on a short display")
 game.player.stats=real_stats
 root.size=Vector2i(1440,900);await settle();h.refresh();await settle();await capture("battle")
 game.combat.character_abilities.cooldown=5.4;h.refresh();await settle()
 check(h.skill_status.text=="5.4s" and h.skill_state_icon.texture==preload("res://scripts/game_ui.gd").icon_texture("timer"),"Real cooldown replaces the ready state")
 await capture("cooldown")
 game.radar_mode=true;h.refresh();await settle()
 check(not h.skill_status.visible and not h.build_button.visible and not h.streak.visible and not h.buffs.visible,"Map mode hides action controls and combat feedback")
 game.radar_mode=false;h.refresh();await settle()
 check(h.build_button.is_visible_in_tree() and h.skill_status.visible,"Closing the map restores current controls")
 momentum.step(momentum.BURST_DURATION);h.refresh()
 check(not h.streak.visible and h.buffs.entries.size()==2,"An expired chain clears the center and drops only the timed modifier")
 await click_assembly();check(game.screen=="build","The assembly button opens equipment by mouse")
 game.show_menu();await create_timer(.85).timeout;await settle();check(game.panel.scale.x<=.921,"Roomy menu keeps compact scale")
 await capture("home")
 game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
 var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"layouts":layouts}
 FileAccess.open(OUT+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
 print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"failed":checks.filter(func(c):return not c.passed)}));quit(0 if report.passed else 1)
