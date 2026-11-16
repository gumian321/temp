extends SceneTree
const Rig=preload("res://scripts/soft_insect_rig.gd")
const Soft=preload("res://scripts/soft_insect.gd")
var checks:Array=[]
var differences:Array=[]
func check(ok:bool,name:String):
	checks.append({"passed":ok,"name":name})
	if not ok:printerr("FAIL: ",name)
func _initialize():call_deferred("execute")
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(1);return
	root.size=Vector2i(640,480)
	root.content_scale_size=root.size
	var black=Image.create(1,1,false,Image.FORMAT_RGB8);black.fill(Color.BLACK)
	var one=Image.create(1,1,false,Image.FORMAT_RGB8);one.fill(Color(1.0/255,0,0))
	var calibration=black.compute_image_metrics(one,false)
	check(float(calibration.get("max",0))>0,"Native image metric reports a one-channel difference")
	var metric_scale=1.0/float(calibration.get("max",1e-10))
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-20261107")
	for species in Soft.ELASTICITY:
		var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species}
		Soft.prepare(actor)
		var other=actor.duplicate(true)
		var old=Rig.new();root.add_child(old);old.setup(actor);old.use_direct_palette=false;old.use_native_body_pose=false;old.use_native_attachments=false
		var fast=Rig.new();root.add_child(fast);fast.setup(other);fast.use_direct_palette=true;fast.use_native_body_pose=true
		old.position=Vector2(320,240);fast.position=old.position;old.scale=Vector2.ONE*105;fast.scale=old.scale
		old.visible=true;fast.visible=false
		await process_frame;await RenderingServer.frame_post_draw
		for frame in 36:
			for e in [actor,other]:
				e.position+=Vector2(1.5,.4);e.angle+=.025
				if frame in [3,16]:Soft.impact(e,e.position+Vector2(9,-4),Vector2(-1,.3),32)
				if frame in [10,11,12]:Soft.pull(e,Vector2(.3,.8),150,1.0/60)
				Soft.step(e,1.0/60)
			old.pose(1.0/60,false,false);fast.pose(1.0/60,false,false)
			check(fast.direct_palette!=null and fast.direct_palette.prepared,"Direct palette prepares "+species)
			check(fast.native_attachment_calls>0,"Native attachment path actually handled "+species)
			if fast.direct_palette==null or not fast.direct_palette.prepared:quit(1);return
			for i in old.bones.size():check(old.bones[i].transform==fast.bones[i].transform,"Unchanged body bone %s %d/%d"%[species,frame,i])
			for i in old.legs.size():
				check(old.legs[i].node.transform==fast.legs[i].node.transform and old.legs[i].lower.transform==fast.legs[i].lower.transform,"Unchanged rigid leg %s %d/%d"%[species,frame,i])
			old.visible=true;fast.visible=false
			await process_frame;await RenderingServer.frame_post_draw
			var original=root.get_texture().get_image()
			old.visible=false;fast.visible=true
			fast.direct_palette.sync()
			await process_frame;await RenderingServer.frame_post_draw
			fast.direct_palette.sync()
			await process_frame;await RenderingServer.frame_post_draw
			var optimized=root.get_texture().get_image()
			check(fast.direct_palette.native_uploads>0,"Complete palette uses the native bulk upload")
			for skin_index in fast.direct_palette.skins.size():
				var skin=fast.direct_palette.skins[skin_index]
				var reference=old.skeleton if skin_index==0 else old.limb_skeleton
				for i in skin.originals.size():
					check(RenderingServer.skeleton_bone_get_transform_2d(reference.get_skeleton(),i)==RenderingServer.skeleton_bone_get_transform_2d(skin.rid,i),"Uploaded skin matrix %s %d/%d/%d"%[species,frame,skin_index,i])
			var metrics=original.compute_image_metrics(optimized,false)
			var maximum=float(metrics.get("max",1e10))*metric_scale
			var changed=1 if maximum>3.01 else 0
			if frame in [0,3,16,35]:differences.append({"species":species,"frame":frame,"channels_over_3":changed,"maximum_error":maximum})
			check(changed==0,"Full original/direct skin image %s frame%d"%[species,frame])
			if changed>0:
				original.save_png("res://artifacts/performance-20261107/palette-old.png");optimized.save_png("res://artifacts/performance-20261107/palette-new.png")
				print(JSON.stringify({"failed_species":species,"frame":frame,"changed":changed,"maximum":maximum}));break
		old.queue_free();fast.queue_free();await process_frame;await process_frame
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"differences":differences}
	FileAccess.open("res://artifacts/performance-20261107/palette-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"differences":differences}));quit(0 if report.passed else 1)
