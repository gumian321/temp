extends SceneTree
const Game=preload("res://scripts/rogue/rogue_game.gd")
const Catalog=preload("res://scripts/rogue/rogue_catalog.gd")
const Boss=preload("res://scripts/rogue/rogue_boss.gd")
var checks:Array=[]
func _initialize():call_deferred("run_tests")
func check(ok:bool,text:String):
	checks.append(ok)
	if not ok:printerr("FAIL: ",text)

func settle():
	await process_frame;await process_frame;await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func run_tests():
	root.size=Vector2i(1440,900)
	var game=Game.new();root.add_child(game)
	await settle()
	check(game.run==null and game.panel.find_child("HomeSpecimen",true,false)!=null and game.panel.find_child("BroodEmblem",true,false)!=null,"legacy home and emblem open by default")
	game.show_characters();await settle()
	check(game.panel.find_child("Choose_centipede",true,false)!=null and game.panel.find_child("Choose_spider",true,false)!=null and game.panel.find_child("CharacterStage",true,false)!=null,"legacy nest has both selectable bodies")
	game.set_process(false)
	if DisplayServer.get_name()!="headless":
		game.start_run("centipede",111)
		for species in ["grub","beetle","moth","sac","mantis","queen"]:
			game.run.enemies.clear();game.run.spawn_enemy()
			var actor=game.run.enemies[-1];actor.pos=Vector2(190,0);actor.species=species;actor.angle=.37
			game.world_layer.use_instance_batches=false;game.world_layer.sync(0);await settle()
			var immediate=root.get_texture().get_image()
			game.world_layer.use_instance_batches=true;game.world_layer.sync(0);await settle()
			var batched=root.get_texture().get_image();var error=0.0;var samples=0;var changed=0
			for y in range(410,500):
				for x in range(860,960):
					var a=immediate.get_pixel(x,y);var b=batched.get_pixel(x,y)
					var delta=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
					error+=delta;samples+=1
					if delta>.03:changed+=1
			check(error/samples<.025 and changed<samples*.20,"instanced original raster matches individual drawing: "+species)
			check(game.world_layer.actor_batches[species].mesh.visible_instance_count==1,"instanced renderer retains the actor")
			print("ROGUE_INSTANCE_QA=",species," mean_rgb_error=",error/samples," changed=",changed)
	for character in ["centipede", "spider"]:
		game.start_run(character,555)
		check(game.battle_hud.get_script().resource_path == "res://scripts/battle_hud.gd", "old combat HUD displays the new run")
		for i in 900:
			if game.run.state=="choice":break
			game.run.tick(1.0/60,Vector2.RIGHT,i==100)
		game.world_layer.sync(.5);await settle()
		check(game.run.state=="choice" and game.run.build.is_empty() and game.run.metric.spawned>10,"normal cave play earns a first choice: "+character)
		if game.run.state!="choice":game.run.open_choice("level")
		game.show_rewards();await settle()
		var buttons=game.reward_ui.buttons
		check(buttons.size()==3,"three clickable choice cards: "+character)
		check(game.reward_ui.get_script().resource_path == "res://scripts/reward_choice.gd", "old reward cards render new organs")
		for tile in buttons:
			check(tile.size.x>200 and tile.get_global_rect().end.x<=root.size.x,"card fits desktop: "+tile.name)
		var first: String = game.run.choices[0]
		game.pick(0);check(game.run.state=="running" and game.screen=="game" and game.run.body.parts.size()==2,"choice resumes with mounted organ: "+character)
		game.run.equip_card("chain" if first!="chain" else "lance",1)
		game.run.open_choice("level");game.show_rewards()
		var guaranteed: String = game.run.choices[0]
		game.show_build();await settle()
		check(game.run.state=="paused" and game.screen=="build" and game.build_ui.body_canvas.get_script().resource_path=="res://scripts/direct_body_canvas.gd","old body canvas pauses from a reward")
		var dragged: Dictionary = game.player.parts[1]
		var destination = 3 if character == "centipede" else 6
		var hotspot = game.build_ui.insert_targets[destination]
		var canvas = game.build_ui.body_canvas
		var payload = {"kind":"mounted","part":dragged}
		var drop_target: Dictionary = canvas.target_at(canvas.world_to_view(hotspot.world),payload)
		game.build_ui.drop(drop_target,payload)
		await settle()
		check(int(dragged.segment)==(2 if character=="centipede" else 6),"the original assembly drop moves the live organ: "+character)
		var mounted = game.player.parts[game.player.module_index(guaranteed)]
		game.build_ui.segment_buttons[int(mounted.segment)].pressed.emit()
		var sell = game.panel.find_child("SellSelectedOrgan",true,false)
		check(sell!=null and not sell.disabled,"selecting an old assembly hotspot enables the sale")
		if sell!=null:sell.pressed.emit()
		game.finish_building();await settle()
		check(game.run.state=="choice" and game.screen=="rewards" and game.run.build.size()==1 and game.run.build.has(game.run.choices[0]),"sale retargets the original reward to the remaining body")
		game.pick(0)
	game.start_run("centipede",777)
	for id in ["chain","lance","spore","hunter","conductor","critical","infection","swarm","haste","vitality"]: game.run.equip_card(id,4)
	game.run.elapsed=480
	for i in 120:
		game.run.spawn_enemy();game.run.enemies[-1].pos=game.run.clip_to_cave(Vector2.ZERO,Vector2.from_angle(i*2.4)*(140+i*3),game.run.enemy_footprint(game.run.enemies[-1]))
	game.run.boss=Boss.create(2,Vector2(260,80),480,9999);game.run.enemies.append(game.run.boss)
	game.run.warn("ring",Vector2(200,0),Vector2.ZERO,220,2.0,9999,110)
	game.run.warn("charge",Vector2(100,160),Vector2(-330,-120),80,2.0,9999)
	game.run.warn("salvo",Vector2(-200,-100),Vector2.ZERO,300,2.0,9999,0,18)
	game.run.spawn_nest(Vector2(-100,180))
	for i in 30:game.run.tick(1.0/60,Vector2.ZERO)
	game.world_layer.sync(.016);game.update_source_hud();await settle()
	check(game.run.shots.size()+game.run.effects.size()>50,"mixed build renders real attacks")
	if DisplayServer.get_name()!="headless":
		var image=root.get_texture().get_image()
		var distinct={}
		for y in range(180,780,12):
			for x in range(40,1400,12):distinct[image.get_pixel(x,y).to_rgba32()]=true
		check(distinct.size()>180,"original textures, enemies, attacks and warning marks produce varied rendered pixels")
		print("ROGUE_RENDER_COLORS=",distinct.size())
	for size in [Vector2i(960,600),Vector2i(720,960)]:
		root.size=size;await settle()
		game.run.open_choice("level");game.show_rewards();await settle()
		var buttons=game.reward_ui.buttons
		check(buttons.size()==3,"responsive choice count")
		for tile in buttons:
			if tile.get_global_rect().end.x>game.get_viewport_rect().size.x+1:print("UI_OVERFLOW=",size," viewport=",game.get_viewport_rect()," card=",tile.get_global_rect())
			check(tile.get_global_rect().end.x<=game.get_viewport_rect().size.x+1 and tile.size.x>160,"small-window cards stay within viewport width")
		game.pick(0)
		game.show_build();await settle()
		for sell in game.panel.find_children("SellSelectedOrgan","Button",true,false):
			check(sell.get_global_rect().end.x<=game.get_viewport_rect().size.x+1,"small-window assembly controls stay reachable")
		game.finish_building()
	root.size=Vector2i(1440,900)
	game.show_pause();await settle()
	check(game.screen=="pause" and game.panel.find_child("Audio_music",true,false)!=null,"old pause screen has its audio sliders")
	game.show_game()
	var event=InputEventKey.new();event.physical_keycode=KEY_TAB;event.pressed=true
	game._input(event)
	var map_deadline=Time.get_ticks_msec()+2500
	while game.radar_mode and not game.tactical_radar.large.ready and Time.get_ticks_msec()<map_deadline:await process_frame
	if not game.tactical_radar.large.ready:print("ROGUE_MAP_STATE=",game.radar_mode," samples=",game.tactical_radar.survey.samples," cursor=",game.tactical_radar.large.job.get("cursor",0))
	check(game.radar_mode and game.tactical_radar.large.ready,"legacy full map loads cave navigation")
	game._input(event)
	game.run.state="dead";game.show_result();await settle();check(game.panel.find_child("RankSeal",true,false)!=null and game.panel.find_child("AgainButton",true,false)!=null,"old field report has a restart path")
	game.run.state="victory";game.show_result();await settle()
	var endless=game.panel.find_child("EndlessButton",true,false)
	check(endless!=null,"victory offers endless play")
	if endless!=null:endless.pressed.emit()
	check(game.run.endless and game.run.state=="running" and game.run.hp==game.run.max_hp,"endless confirmation really resumes the run")
	game.start_run("spider",100);check(game.run.level==1 and game.run.kills==0 and game.run.build.is_empty() and game.run.body.character_id=="spider","new run clears prior build and battle")
	game.queue_free();await settle()
	print("ROGUE_SCENE_CHECKS=",checks.size()," PASSED=",checks.all(func(v):return v))
	quit(0 if checks.all(func(v):return v) else 1)
