extends SceneTree
## Native render fixtures, separate from the normal ten-minute progression runs.
const ROUTES=["shotgun","flak","sniper","emp","flame","rocket","nuke","sonic","blackhole","mine","mine_spawner","drone_bay","toxin","boneblade","parasite"]
const UI=preload("res://scripts/game_ui.gd")
const OUTPUT="res://artifacts/skills15-20261107/gallery/"
var game
var checks:Array=[]
var cases:Array=[]
func source_fingerprints()->Dictionary:
	var result:Dictionary={}
	var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://artifacts/skills15-20261107/source-before.json"))
	for path in manifest:result[path]=FileAccess.get_sha256("res://"+path)
	return result
class Board extends Node2D:
	var pictures:Array=[]
	func _draw():
		draw_rect(Rect2(0,0,1360,1320),Color("202126"))
		for row in pictures.size():
			var pair=pictures[row]
			draw_texture_rect(pair[0],Rect2(30,20+row*430,640,400),false)
			draw_texture_rect(pair[1],Rect2(690,20+row*430,640,400),false)
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"passed":ok,"name":label})
	if not ok:printerr("FAIL: ",label)
func core_for(key:String)->Dictionary:
	var cards=game.db.kind("BlockReward").filter(func(r):
		var variant=game.db.armament_variant(r)
		return {"drone_unit":"drone_bay","mine_unit":"mine"}.get(variant,variant)==key)
	return game.db.asset(cards[0].blockCore)
func setup_case(key:String,tier:int):
	game.start_run();game.set_process(false);game.audio_system.shutdown()
	game.combat.terrain.enabled=false
	game.combat.enemies.clear();game.combat.patrols.clear();game.combat.bullets.clear();game.combat.effects.clear();game.combat.drones.clear()
	game.ui.visible=false;game.tactical_radar.visible=false;game.tutorials.visible=false;game.performance_overlay.visible=false;game.popup_text.visible=false
	game.player.parts[0].cooldown=100000
	var core=core_for(key);game.player.append_segment(core.id);game.player.parts[1].fusion_level=tier;game.player.refresh_upgrades();game.player.refresh_positions()
	for part in game.player.parts:part.angle=0.0
	var origin=game.player.weapon_origin(1)
	for row in 3:
		for column in 4:
			var enemy=game.combat.spawn(game.db.pool["250"],origin+Vector2(190+column*45,-100+row*100))
			enemy.hp=100000;enemy.max_hp=enemy.hp;enemy.guns=[];enemy.components=[];enemy.mission_controlled=true
			enemy.movement={"enginePower":0.0,"rotEngineModifier":0.0}
	game.combat.refresh_spatial();game.camera=origin+Vector2(80,0);game.center=Vector2(480,300);game.zoom=1.05
	game.sync_camera_layers()
	return core
func score(key:String)->int:
	var result=game.combat.bullets.size()+game.combat.effects.size()+game.combat.mutation_weapons.shots.size()
	if key in ["mine","mine_spawner"]:result+=game.combat.special.mines.size()*3
	if key=="drone_bay":result+=game.combat.drones.filter(func(d):return d.data.get("class")=="ProjectileDrone" and not d.docked).size()*3
	if key=="blackhole":result+=game.combat.special.black_holes.size()*5
	if key=="toxin":result+=game.combat.mutation_weapons.pools.size()*5
	if key=="parasite":result+=game.combat.mutation_weapons.larvae.size()*3
	return result
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(2);return
	DirAccess.make_dir_recursive_absolute(OUTPUT);root.size=Vector2i(960,600)
	var sources_at_start=source_fingerprints()
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame;game.set_process(false);game.test_mode=true;game.save.fresh()
	var caption_layer=CanvasLayer.new();root.add_child(caption_layer)
	var caption=Label.new();caption_layer.add_child(caption);caption.position=Vector2(24,14);caption.add_theme_font_override("font",UI.font());caption.add_theme_font_size_override("font_size",28);caption.add_theme_color_override("font_color",UI.TEXT)
	var disclosure=Label.new();caption_layer.add_child(disclosure);disclosure.position=Vector2(24,563);disclosure.text="真实攻击渲染靶场 · 固定器官与耐久目标";disclosure.add_theme_font_override("font",UI.font());disclosure.add_theme_font_size_override("font_size",18)
	var pairs:Array=[]
	for key in ROUTES:
		var pair:Array=[]
		for tier in [1,4]:
			var core=setup_case(key,tier);caption.text=game.db.title(core)+" · "+str(tier)+"阶"
			var best_score=-1;var best_image:Image;var selected_frame=0
			for frame in (210 if key in ["mine","mine_spawner","drone_bay"] else 100):
				game.player.step(1.0/60,Vector2.ZERO,false)
				if key=="mine_spawner":game.player.velocity=Vector2.RIGHT*90 # Staged movement readiness, not a progression run.
				game.combat.step(1.0/60,game.player.weapon_origin(1)+Vector2(400,0),false)
				game.test_time+=1.0/60;game.run.elapsed+=1.0/60;game.combat.audio_events.clear()
				game.sync_camera_layers();game.insect_layer.sync(game,1.0/60);game.queue_redraw()
				await process_frame;await RenderingServer.frame_post_draw
				var current=score(key)
				if frame>=6 and current>best_score:
					best_score=current;selected_frame=frame;best_image=root.get_texture().get_image()
			var path=OUTPUT+key+"-tier"+str(tier)+".png"
			check(best_image!=null and not best_image.is_empty() and best_score>0,"Native attack/contact output is visible: %s tier%d"%[key,tier])
			if best_image!=null:best_image.save_png(path);pair.append(ImageTexture.create_from_image(best_image))
			cases.append({"route":key,"tier":tier,"capture":path,"selected_frame":selected_frame,"visible_activity_score":best_score,"shots_fired":game.combat.statistics.get("stat_BulletsFired",0),"scope":"Disclosed real-combat render fixture; not income, survival or FPS evidence."})
		pairs.append(pair)
	game.cursor_system.shutdown();game.particle_effects.clear();game.queue_free();caption_layer.queue_free();await process_frame;await process_frame
	var board_view=SubViewport.new();board_view.size=Vector2i(1360,1320);board_view.world_2d=World2D.new();board_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(board_view)
	var board=Board.new();board_view.add_child(board)
	for sheet in 5:
		board.pictures=pairs.slice(sheet*3,sheet*3+3);board.queue_redraw()
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		var comparison=board_view.get_texture().get_image()
		check(comparison.get_size()==Vector2i(1360,1320),"All three comparison rows fit the offscreen sheet: %d"%(sheet+1))
		comparison.save_png(OUTPUT+"comparison-%02d.png"%(sheet+1))
	board_view.queue_free();await process_frame
	check(source_fingerprints()==sources_at_start,"Native gallery uses one unchanged runtime source version")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"cases":cases,"source_sha256":sources_at_start,"scope":"All fifteen remaining organs at tiers one and four; native main-scene art, real combat/trails/contacts. Staged gear and durable targets, no performance acceptance."}
	FileAccess.open(OUTPUT+"visuals.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify({"passed":report.passed,"cases":cases.size(),"failures":checks.filter(func(c):return not c.passed)}));quit(0 if report.passed else 1)
