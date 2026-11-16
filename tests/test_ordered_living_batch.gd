extends SceneTree
const Living=preload("res://scripts/living_passive_layer.gd")
var layer
var owner_node:Node2D
var checks:Array=[]
var rows:Array=[]
func _initialize():call_deferred("execute")
func check(value:bool,label:String):
	checks.append({"passed":value,"label":label})
	if not value:printerr("ERROR: ",label)
func picture(enabled:bool,time:float,counts:Array)->Dictionary:
	layer.use_combined=enabled;layer.begin(time);layer.set_viewport(root.get_visible_rect().size)
	for mode in 6:
		for i in counts[mode]:
			var at=Vector2(330+i*21+mode*11,230+mode*9+i*4)
			layer.add(mode,at,Vector2(155,127),mode*.21,Color(.73,.21,.6,.84),Color(.2,-.13,.11,.39))
	layer.finish()
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	return {"image":root.get_texture().get_image(),"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(1);return
	root.size=Vector2i(960,600)
	owner_node=Node2D.new();root.add_child(owner_node)
	layer=Living.new();layer.setup(owner_node,{})
	for sample in 4:
		var counts=[[2,3,2,2,2,3],[1,1,1,1,1,1],[0,0,0,0,0,1],[1,0,0,0,0,0]][sample]
		var before=await picture(false,.417+sample*.73,counts)
		var after=await picture(true,.417+sample*.73,counts)
		var a=before.image.get_data();var b=after.image.get_data();var maximum=0;var changed=0
		for i in a.size():
			var error=absi(int(a[i])-int(b[i]));maximum=maxi(maximum,error)
			if error:changed+=1
		rows.append({"sample":sample,"counts":counts,"baseline_draws":before.draws,"combined_draws":after.draws,"maximum_channel_error":maximum,"changed_channels":changed})
		check(maximum<=2,"Same six sprite layers, overlap, tint and phase: %d"%sample)
		check(after.draws<=before.draws,"No extra draw submissions: %d"%sample)
		if maximum>2:before.image.save_png("res://artifacts/living-original-%d.png"%sample);after.image.save_png("res://artifacts/living-combined-%d.png"%sample)
	layer.hide()
	for i in 4:await process_frame
	check(layer.combined.instances.visible_instance_count==0,"Hide clears the combined stream")
	var last=await picture(true,4.9,[0,1,0,0,1,0])
	check(layer.instance_count==2,"Reappearance retains every requested effect")
	owner_node.queue_free();await process_frame
	var result={"passed":checks.all(func(c):return c.passed),"checks":checks,"rows":rows,"scope":"Actual native pixel comparison of all six overlapping modes, shrinking/reappearing counts and shared atlas sampling."}
	FileAccess.open("res://artifacts/ordered-living-report.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"));print(JSON.stringify(result));quit(0 if result.passed else 1)
