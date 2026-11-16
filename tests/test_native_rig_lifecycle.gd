extends SceneTree
const Rig=preload("res://scripts/soft_insect_rig.gd")
const Soft=preload("res://scripts/soft_insect.gd")
var checks=0
var failures:Array=[]
var fast
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func upload():
	if is_instance_valid(fast) and fast.is_inside_tree() and fast.direct_palette!=null:fast.direct_palette.sync()
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(1);return
	var viewports:Array=[]
	for i in 2:
		var viewport=SubViewport.new();viewport.size=Vector2i(400,400);viewport.transparent_bg=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(viewport);viewports.append(viewport)
	RenderingServer.frame_pre_draw.connect(upload)
	for species in Soft.ELASTICITY:
		var actors:Array=[];var rigs:Array=[]
		for i in 2:
			var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species};Soft.prepare(actor);actors.append(actor)
			var rig=Rig.new();viewports[i].add_child(rig);rig.setup(actor);rig.use_direct_palette=i==1;rig.use_native_body_pose=i==1;rig.use_native_attachments=i==1;rig.position=Vector2(200,200);rig.scale=Vector2.ONE*110;rigs.append(rig)
		fast=rigs[1]
		for frame in 96:
			for i in 2:
				var rig=rigs[i];var actor=actors[i]
				if frame==40:viewports[i].remove_child(rig)
				if frame==43:viewports[i].add_child(rig)
				if frame==52:rig.set_appendage_batch_enabled(false)
				if frame==56:rig.set_appendage_batch_enabled(true)
				if frame==65:
					actor=actor.duplicate(true);actor.uid=91;actor.position=Vector2.ZERO;actor.angle=-.71;actor.erase("soft_body");Soft.prepare(actor);actors[i]=actor;rig.reuse(actor);rig.scale=Vector2.ONE*110
				actor.position+=Vector2(1.5,.4);actor.angle+=.025
				if frame in [3,16,70]:Soft.impact(actor,actor.position+Vector2(9,-4),Vector2(-1,.3),32)
				if frame in [10,11,12]:Soft.pull(actor,Vector2(.3,.8),150,1.0/60)
				Soft.step(actor,1.0/60)
				rig.pose(1.0/60,frame>=80,frame>=14 and frame<30)
			await process_frame;await RenderingServer.frame_post_draw
			var old=viewports[0].get_texture().get_image();var current=viewports[1].get_texture().get_image()
			var maximum=float(old.compute_image_metrics(current,false).get("max",1e10))
			check(maximum<=3,"First-frame skin/pool/compact/toggle/death image %s frame%d error%s"%[species,frame,maximum])
			if maximum>3:
				old.save_png("res://artifacts/performance-20261107/lifecycle-old.png");current.save_png("res://artifacts/performance-20261107/lifecycle-new.png")
				break
		check(fast.native_attachment_calls>0,"Native attachment path actually handled "+species)
		for rig in rigs:rig.free()
		fast=null;await process_frame
	RenderingServer.frame_pre_draw.disconnect(upload)
	for viewport in viewports:viewport.queue_free()
	await process_frame;await process_frame
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	FileAccess.open("res://artifacts/performance-20261107/rig-lifecycle.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
