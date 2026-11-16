extends "res://tests/test_ui_small_windows.gd"
## Real scene acceptance and a reusable preview of every etched organ.
const Art=preload("res://scripts/insect_armaments.gd")
const Branches=preload("res://scripts/mutation_branches.gd")
const Guide=preload("res://scripts/field_guide.gd")
const OUT="res://artifacts/ui-polish-20261030/"
func visible_text(node:Node)->String:
	if node is CanvasItem and not node.is_visible_in_tree():return ""
	var value=str(node.text) if node is Label or node is Button else ""
	for child in node.get_children():value+=visible_text(child)
	return value
class Lineup extends Control:
	var items:Array=[]
	func _draw():
		draw_rect(Rect2(0,0,1440,900),Guide.INK)
		var font=Guide.UI.font()
		draw_string(font,Vector2(60,53),"武装标本 / 黑白刻线 · 局部设色",HORIZONTAL_ALIGNMENT_LEFT,-1,30,Guide.PAPER)
		draw_string(font,Vector2(62,88),"36 种武器与装置 + 6 种进化形态 · 与战斗、装配和奖励共用的实际贴图",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Guide.MUTED)
		for i in items.size():
			var at=Vector2(62+(i%7)*188,112+(i/7)*126)
			var texture:Texture2D=items[i].texture
			var extent=texture.get_size()*minf(80.0/texture.get_width(),80.0/texture.get_height())
			draw_texture_rect(texture,Rect2(at+Vector2(84,44)-extent*.5,extent),false)
			draw_string(font,at+Vector2(0,104),items[i].title,HORIZONTAL_ALIGNMENT_CENTER,168,16,Guide.PAPER)
			draw_line(at+Vector2(0,116),at+Vector2(168,116),Guide.FAINT,1)

func shot(name:String):
	if DisplayServer.get_name()=="headless":return
	game.queue_redraw();await settle();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")

func verify_sprite(texture:AtlasTexture,name:String):
	check(texture.atlas.resource_path.begins_with("res://assets/field_armaments/"),"Etched production atlas: "+name)
	var image=texture.get_image();var mask=BitMap.new();mask.create_from_image_alpha(image,.25)
	var width=image.get_width();var height=image.get_height();var clear=true
	for x in width:clear=clear and not mask.get_bit(x,0) and not mask.get_bit(x,height-1)
	for y in height:clear=clear and not mask.get_bit(0,y) and not mask.get_bit(width-1,y)
	check(clear,"Whole silhouette has a transparent gutter: "+name)

func execute():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
	game.set_process(false);game.test_mode=true;game.save.fresh();game.save.state.meta=1234567
	for screen in ["home","missions","research","codex"]:
		await show_case(screen)
		check(not visible_text(game.panel).contains("RP"),"Currency is named or pictured without RP: "+screen)
		check(not game.panel.find_children("EvolutionBalance","Control",true,false).is_empty(),"Evolution token and balance: "+screen)
	game.start_run();game.set_process(false)
	for name in ["Core_Gun_Gatling","Core_Gun_Cannon","Core_Gun_Tesla","Core_Shield"]:game.player.append_segment(game.db.named(name).id)
	game.player.append_segment("expanded_toxin_core");game.player.append_segment("expanded_boneblade_core");game.player.append_segment("expanded_parasite_core")
	game.performance_overlay.visible=false
	game.show_build_ui();await settle()
	check(not visible_text(game.panel).contains("模块已自动装配") and not game.build_ui.inventory_scroll.visible,"Empty reserve leaves no installation message or tray")
	var buttons:Array=[];game.collect_focus_buttons(game.panel,buttons)
	check(not buttons.any(func(b):return b.tooltip_text=="显示全身"),"Unused fit-body button is removed")
	await shot("equipment")
	game.show_pause();await settle();await shot("pause")
	for key in ["volume","music","sfx"]:
		var slider=game.panel.get_node("Audio_"+key)
		slider.value=.37
		check(is_equal_approx(game.save.state.settings[key],.37),"New pause audio control applies: "+key)
		var reload=load("res://scripts/save_store.gd").new(game.db)
		check(is_equal_approx(reload.state.settings[key],.37),"New pause audio control persists: "+key)
	game.show_game();await settle();await shot("battle")
	var lineup=Lineup.new();lineup.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for key in Art.entries():
		var texture=Art.texture(key);verify_sprite(texture,key)
		lineup.items.append({"texture":texture,"title":str(Art.entries()[key].zh)})
	for key in Branches.DEFINITIONS:
		var texture=Branches.texture(key);verify_sprite(texture,key)
		lineup.items.append({"texture":texture,"title":game.db.title(game.db.asset(Branches.reward_id(key)))})
	var preview=CanvasLayer.new();preview.layer=100;root.add_child(preview);preview.add_child(lineup);await shot("weapons")
	preview.queue_free();await settle()
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	FileAccess.open(OUT+"field-ui.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size()}));quit(0 if report.passed else 1)
