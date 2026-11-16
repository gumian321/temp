extends "res://tests/test_contact_stream_parity.gd"
const Blast=preload("res://scripts/blast_animation.gd")
func execute():
	DirAccess.make_dir_recursive_absolute("res://artifacts/dense60-20261106")
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native parity requires --render");quit(2);return
	root.size=Vector2i(1440,900)
	var canvas=Canvas.new();canvas.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;root.add_child(canvas)
	var layer=Layer.new();layer.attach(canvas)
	var pictures:Array[Image]=[];var count=0
	for accelerated in [false,true]:
		layer.use_blast_stream=accelerated;layer.begin_frame(0)
		var i=0
		for family in ["cannon","flak","nuke","rocket","mine"]:
			for progress in [.01,.06,.15,.3,.5,.8]:
				for detailed in [false,true]:
					var at=Vector2(60+(i%12)*116,70+(i/12)*150)
					var effect={"kind":"egg_burst" if i%7==0 else "explosion","position":at,"radius":36.0,"fx_family":family,"friendly":i%3!=0,"direction":Vector2(-.6,.2)}
					Blast.paint(Layer.route(canvas,family,not effect.friendly),at,effect,progress,1,Feedback.profile(family).color,detailed);i+=1
		count=layer.blast_stream.count
		layer.end_frame();await process_frame;await RenderingServer.frame_post_draw
		pictures.append(root.get_texture().get_image())
	var a=pictures[0].get_data();var b=pictures[1].get_data();var maximum=0;var changed=0;var above=0
	for pixel in a.size()/4:
		var error=0
		for c in 4:error=maxi(error,absi(int(a[pixel*4+c])-int(b[pixel*4+c])))
		maximum=maxi(maximum,error)
		if error>0:changed+=1
		if error>3:above+=1
	for i in 2:pictures[i].save_png("res://artifacts/dense60-20261106/blast-grid-"+str(i)+".png")
	var passed=maximum<=3 and above==0 and count>300
	print(JSON.stringify({"passed":passed,"pieces":count,"max_channel_error":maximum,"changed_pixels":changed,"pixels_over_3":above}))
	if not passed:printerr("ERROR: Streamed blast artwork differs beyond three channel levels")
	canvas.queue_free();await process_frame;await process_frame;quit(0 if passed else 1)
