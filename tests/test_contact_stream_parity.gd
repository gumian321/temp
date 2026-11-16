extends SceneTree
const Layer=preload("res://scripts/attack_shader_layer.gd")
const FX=preload("res://scripts/weapon_fx.gd")
const Feedback=preload("res://scripts/weapon_feedback.gd")
class Canvas extends Node2D:
	func world(at):return at
func _initialize():call_deferred("execute")
func execute():
	DirAccess.make_dir_recursive_absolute("res://artifacts/dense60-20261106")
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native parity requires --render");quit(2);return
	root.size=Vector2i(1440,900)
	var canvas=Canvas.new();canvas.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;root.add_child(canvas)
	var layer=Layer.new();layer.attach(canvas);var fx=FX.new()
	var pictures:Array[Image]=[]
	for accelerated in [false,true]:
		layer.use_contact_stream=accelerated;layer.begin_frame(0)
		var i=0
		for family in Feedback.PROFILES:
			for progress in [.1,.5,.8]:
				var effect={"kind":"shield_hit" if i%11==0 else "hit","position":Vector2(60+(i%12)*116,80+(i/12)*160),"radius":16.0,"life":1.0-progress,"fx_duration":1.0,"fx_family":family,"friendly":i%2==0,"target_id":i+1,"visual_id":i+1,"direction":Vector2(-.6,.2),"normal":Vector2(.7,.3)}
				fx.paint_effect(layer.foreground_painter,effect,1.0);i+=1
		layer.end_frame();await process_frame;await RenderingServer.frame_post_draw
		pictures.append(root.get_texture().get_image())
	var a=pictures[0].get_data();var b=pictures[1].get_data();var maximum=0;var changed=0;var above=0;var peaks=[]
	var low=Vector2i(1440,900);var high=Vector2i.ZERO
	for pixel in a.size()/4:
		var error=0
		for c in 4:error=maxi(error,absi(int(a[pixel*4+c])-int(b[pixel*4+c])))
		if error>maximum:peaks.append({"at":[pixel%1440,pixel/1440],"old":[a[pixel*4],a[pixel*4+1],a[pixel*4+2]],"new":[b[pixel*4],b[pixel*4+1],b[pixel*4+2]],"error":error})
		maximum=maxi(maximum,error)
		if error>0:changed+=1
		if error>3:
			above+=1;var at=Vector2i(pixel%1440,pixel/1440);low=low.min(at);high=high.max(at)
	for i in 2:pictures[i].save_png("res://artifacts/dense60-20261106/contact-grid-"+str(i)+".png")
	var passed=maximum<=3 and above==0
	print(JSON.stringify({"passed":passed,"max_channel_error":maximum,"changed_pixels":changed,"pixels_over_3":above,"bounds":[low.x,low.y,high.x,high.y],"peaks":peaks}))
	if not passed:printerr("ERROR: GPU contact artwork differs beyond three channel levels")
	canvas.queue_free();await process_frame;await process_frame;quit(0 if passed else 1)
