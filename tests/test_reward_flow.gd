extends "res://tests/test_centipede_scene.gd"
func settle():
    for i in 4:await process_frame
func offer_fixture(kind:String)->Dictionary:
    for reward in game.db.kind(kind):
        if game.run.can_reward(reward):return reward
    return {}
func pack_with(reward:Dictionary):
    game.run.rewards.enqueue(true);game.run.offers=[reward,reward,reward]
func execute():
    root.size=Vector2i(1440,900)
    game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
    game.set_process(false);game.save.fresh();game.save.state.settings.skip_boss=true;game.start_run();await settle()
    check(game.battle_hud.build_button.is_visible_in_tree(),"Assembly button is available before the first installation")
    for reward in game.db.kind("PercentBasicReward"):game.save.state.unlocked.append(reward.id)
    var module=offer_fixture("BlockReward");var stat=offer_fixture("PercentBasicReward")
    check(not module.is_empty() and not stat.is_empty(),"Use eligible real source reward definitions")
    pack_with(module);var before=game.run.elapsed;game.show_pause();game._process(.1);await settle()
    check(game.screen=="pause" and game.run.elapsed==before,"Reward queue respects explicit pause")
    game.show_game();game._process(.1);await settle()
    check(game.screen=="rewards" and game.reward_ui.buttons.size()==3,"An earned pack still opens three choices")
    for i in 20:game._process(.1)
    check(game.run.elapsed==before,"Combat timer pauses during reward selection")
    await capture("reward-flow-01-choice")
    var token=game.reward_epoch;game.choose_reward(module,token);game.choose_reward(module,token);await settle()
    check(game.run.packs==0 and game.run.opened==1 and game.player.pending.is_empty() and game.player.parts.size()==2,"Duplicate input installs exactly one earned module")
    check(game.screen=="game" and not game.reward_flow_active,"Reward selection returns to combat without an equipment panel")
    game._process(0);await settle()
    check(game.battle_hud.build_button.is_visible_in_tree() and not game.tutorials.has_node("BodyAssemblyGuide"),"First installation keeps the assembly button visible without an installation card")
    game.save.state.tutorials.BodyAssemblyGuide=1
    game.show_pause();await settle()
    game.show_game();await settle()
    check(game.battle_hud.build_button.is_visible_in_tree(),"Returning from pause restores the button with a legacy guide flag")
    await capture("reward-flow-02-auto-installed")
    await click_at(game.battle_hud.build_button.get_global_rect().get_center());await settle();before=game.run.elapsed
    check(game.screen=="build" and not game.reward_flow_active,"Explicit E entry opens manual equipment")
    for i in 10:game._process(.1)
    check(game.run.elapsed==before,"Manual equipment keeps combat paused")
    await click_at(game.build_ui.return_button.get_global_rect().get_center());await settle()
    check(game.screen=="game","Picture close control returns to combat")
    game._process(0);await settle()
    check(game.battle_hud.build_button.is_visible_in_tree(),"Returning from equipment restores the assembly button")
    for i in 3:game.run.rewards.enqueue(true)
    game.run.offers=[module,module,module];game._process(.01);await settle();before=game.run.elapsed
    for i in 3:
        game.run.offers=[module,module,module];game.choose_reward(module,game.reward_epoch);await settle()
        check(game.run.packs==2-i and game.player.pending.is_empty(),"Queue auto-equips each selection once: "+str(i))
        check(game.screen==("game" if i==2 else "rewards"),"Queue never navigates to equipment: "+str(i))
    check(game.player.parts.size()==2 and game.player.parts[1].fusion_level==3,"Four matching copies combine into one third-tier module")
    check(game.run.elapsed==before,"Queued choices do not advance combat")
    for i in 6:game.run.rewards.enqueue(true)
    game.run.offers=[stat,stat,stat];game.show_rewards();await settle()
    var offers=game.run.offers.duplicate(true);game.postpone_rewards();await settle()
    for i in 10:game._process(.016)
    check(game.screen=="game" and game.run.packs==6 and game.run.offers==offers,"Postponing retains packs and choices without reopening")
    game.show_build();await settle()
    check(game.screen=="build" and game.run.packs==6,"E opens equipment directly even with unclaimed packs")
    await click_at(game.build_ui.reward_button.get_global_rect().get_center());await settle();before=game.run.elapsed
    for i in 6:
        game.run.offers=[stat,stat,stat];game.choose_reward(stat,game.reward_epoch);await settle()
    check(game.screen=="game" and game.run.packs==0 and game.run.elapsed==before,"Stat rewards apply immediately and finish the queue")
    while game.player.parts.size()<61:
        game.player.append_segment(module.blockCore);game.player.parts[-1].fusion_level=4
    var target=game.player.parts[1];target.fusion_level=1;game.player.refresh_upgrades()
    pack_with(module);game.show_rewards();await settle()
    check(game.run.can_reward(module),"A mergeable reward remains available at full capacity")
    game.choose_reward(module,game.reward_epoch);await settle()
    check(game.screen=="game" and game.player.parts.size()==61 and target.fusion_level==2,"Full-capacity reward merges in place without replacement")
    pack_with(module);game.show_rewards();await settle();target.fusion_level=4;game.player.refresh_upgrades()
    token=game.reward_epoch;var packs=game.run.packs;game.choose_reward(module,token);await settle()
    check(game.run.packs==packs and game.player.pending.is_empty(),"Stale nonmergeable full-capacity choice consumes nothing")
    game.show_rewards();await settle()
    check(game.reward_ui.buttons.all(func(button):return button.disabled),"Unavailable full-capacity choices remain disabled")
    await capture("reward-flow-03-full")
    game.postpone_rewards();await settle();game._process(.01)
    check(game.screen=="game" and game.run.packs==packs,"Unavailable rewards can be postponed without discarding the pack")
    game.show_rewards();await settle();game.player.parts[0].hp=0;game.choose_reward(module,game.reward_epoch);game._process(.01);await settle()
    check(game.screen=="result" and game.run.packs==packs,"Death closes reward selection without consuming a choice")
    game.start_run();await settle()
    game.combat.loot.clear()
    game.combat.loot.append({"position":game.player.head,"value":11,"pack":false,"cave_ore":true,"delivered":true})
    game._process(.01);await settle()
    check(game.screen=="game" and game.run.scraps==11,"Opening crystal deposits below twelve do not interrupt combat")
    game.combat.loot.append({"position":game.player.head,"value":29,"pack":false,"cave_ore":true,"delivered":true})
    game._process(.01);await settle()
    check(game.screen=="rewards" and game.run.packs==1 and game.run.scraps==28 and game.run.collected_scraps==40,"A rich vein funds one choice and banks all surplus crystals")
    game.choose_reward(game.run.offers[0],game.reward_epoch);await settle()
    game._process(.05);await settle()
    check(game.screen=="game" and game.run.scraps==28,"Taking the first crystal reward returns to combat during the cooldown")
    game.run.step(game.run.next_crystal_reward_at-game.run.elapsed-.01)
    check(game.run.packs==0,"The next crystal choice waits for nine seconds of combat")
    game._process(.02);await settle()
    check(game.screen=="rewards" and game.run.packs==1 and game.run.scraps==10,"The next crystal choice spends eighteen banked crystals")
    game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
    var report={"checks":checks,"captures":captures,"passed":checks.all(func(c):return c.passed)}
    FileAccess.open("res://artifacts/reward-flow-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
    print(JSON.stringify(report));quit(0 if report.passed else 1)
