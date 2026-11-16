extends "res://tests/test_centipede_scene.gd"
func settle():
 for i in 4:await process_frame
func shot(tag:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var path="res://artifacts/reward-progress-"+tag+".png"
 check(root.get_texture().get_image().save_png(path)==OK,"Capture "+tag);captures.append(path)
func execute():
 root.size=Vector2i(1440,900)
 game=load("res://main.tscn").instantiate();root.add_child(game);await settle();game.set_process(false)
 game.save.fresh();game.save.state.settings.skip_boss=true;game.start_run()
 var upgrades=game.db.kind("TurretLevelUpReward").slice(0,3)
 for r in upgrades:game.save.state.unlocked.append(r.id)
 var cap=int(game.db.stores.PlayerDataStore.get("levelUpsAllowed",3))
 game.player.levels[upgrades[1].id]=cap-1;game.player.levels[upgrades[2].id]=cap
 game.run.rewards.enqueue(true);game.run.offers=upgrades;game.show_rewards();await settle()
 check(game.reward_ui.faces[2].get_child(game.reward_ui.faces[2].get_child_count()-1).get_child(0).text=="已满级","Capped card explicitly says max level")
 check(game.reward_ui.progress_labels.size()==3,"Every evolution card has bottom-right progress")
 check(game.reward_ui.progress_labels[0].text=="0/%d"%cap,"Zero acquired level truthful")
 check(game.reward_ui.progress_labels[1].text=="%d/%d"%[cap-1,cap],"Current level uses actual cap")
 check(game.reward_ui.progress_labels[2].text=="%d/%d"%[cap,cap] and game.reward_ui.buttons[2].disabled,"Capped level displayed and unavailable")
 for i in 3:
  check(game.reward_ui.buttons[i].get_global_rect().encloses(game.reward_ui.progress_labels[i].get_global_rect()),"Badge stays inside card %d"%i)
 await shot("levels")
 var selected=upgrades[1];check(game.run.take_reward(selected),"Acquire next real upgrade")
 check(game.reward_ui.progress_info(selected).text=="%d/%d"%[cap,cap],"Badge source reflects selection immediately")
 game.run.rewards.enqueue(true)
 var armor=game.db.named("Reward_Count_WallCores_2")
 var charge=game.db.named("Reward_Count_DuplicateBuild_1")
 var module=game.db.kind("BlockReward")[0];var stat=game.db.kind("PercentBasicReward")[0]
 for r in [armor,module,stat]:game.save.state.unlocked.append(r.id)
 game.player.actions.duplicate=7;game.player.change_stat(int(stat.rewardType),.2)
 check(game.player.append_segment(game.db.named("Core_Shield").id),"One living module is available for reinforcement")
 game.run.offers=[armor,module,stat];game.show_rewards();await settle()
 check(game.reward_ui.progress_info(charge).text=="已存 7","Uncapped charge still shows its stored quantity")
 check(game.reward_ui.progress_labels[0].text=="目标 1" and not game.reward_ui.buttons[0].disabled,"Armor shows the actual number of available targets")
 check(game.reward_ui.reward_title(armor)=="全身加固" and game.reward_ui.effect_labels[0].text=="加固全部体节","Armor card displays the immediate effect without a multiplier")
 check(game.reward_ui.progress_labels[1]==null and game.reward_ui.buttons[1].tooltip_text.contains("1 / 60"),"Module card keeps the slot count in its tooltip only")
 check(game.reward_ui.progress_labels[2].text.contains("+20%"),"Stat counter shows actual accumulated attribute")
 var stat_art=game.reward_ui.reward_art(stat)
 var stat_source=stat_art.atlas if stat_art is AtlasTexture else stat_art
 check(stat_source!=null and stat_source.resource_path.begins_with("res://assets/ui_field/"),"Stat art uses the shared field icon assets")
 check(not game.reward_ui.reward_title(stat).is_empty(),"Stat card has meaningful title")
 for cursed in game.db.kind("CrusedReward"):check(game.reward_ui.reward_art(cursed)!=null,"Curse uses generated evolution icon")
 await shot("nonlevels")
 game.db.language="English";game.show_rewards();await settle()
 for i in [0,2]:check(game.reward_ui.buttons[i].get_global_rect().encloses(game.reward_ui.progress_labels[i].get_global_rect()),"English badge inside card %d"%i)
 await click_at(game.reward_ui.buttons[0].get_global_rect().get_center());await settle()
 check(game.player.parts[1].wall and game.screen=="game" and game.run.packs==0,"Clicking the armor card immediately reinforces the module and resumes combat")
 game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
 var report={"checks":checks,"captures":captures,"passed":checks.all(func(c):return c.passed)}
 FileAccess.open("res://artifacts/reward-progress-badges-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report));quit(0 if report.passed else 1)
