extends SceneTree
## Native Compatibility resize/readback smoke. Run with --render-thread separate.
var checks:Array=[]
class ThreadProbe extends RefCounted:
	var mutex=Mutex.new()
	var thread_id=0
	func capture():
		mutex.lock();thread_id=OS.get_thread_caller_id();mutex.unlock()
	func read()->int:
		mutex.lock();var result=thread_id;mutex.unlock();return result
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"passed":ok,"label":label})
	if not ok:push_error(label)

func execute():
	var sandbox=OS.get_environment("RBPEW_TEST_SANDBOX").replace("\\","/").to_lower().trim_suffix("/")+"/"
	var user_directory=OS.get_user_data_dir().replace("\\","/").to_lower().trim_suffix("/")+"/"
	if sandbox=="/" or not user_directory.begins_with(sandbox):
		printerr("Resize smoke requires the isolated run_checks user directory");quit(2);return
	if DisplayServer.get_name()=="headless":
		printerr("Resize smoke requires a native rendered window");quit(2);return
	var requested_thread=OS.get_environment("RBPEW_TEST_RENDER_THREAD")
	var renderer=RenderingServer.get_current_rendering_method()
	check(requested_thread in ["safe","separate"],"Engine command line explicitly requests the tested rendering mode")
	check(renderer=="gl_compatibility","Actual renderer is Compatibility")
	var probe=ThreadProbe.new();RenderingServer.call_on_render_thread(probe.capture)
	root.size=Vector2i(1440,900)
	print("RENDER_THREAD_STAGE=load_main")
	var game=load("res://main.tscn").instantiate()
	print("RENDER_THREAD_STAGE=attach_main")
	root.add_child(game);await process_frame;await RenderingServer.frame_post_draw
	check(game.screen=="home" and game.ui.visible,"Title screen and its fonts draw before battle starts")
	print("RENDER_THREAD_STAGE=start_battle")
	game.save.path="user://render-thread-resize-isolated.json"
	game.save.fresh()
	game.selected_mission=game.db.named("Survival Mission")
	game.start_run()
	print("RENDER_THREAD_STAGE=await_battle_frame")
	await process_frame;await RenderingServer.frame_post_draw
	print("RENDER_THREAD_STAGE=battle_ready")
	check(game.screen=="game" and game.combat!=null and game.charcoal_terrain!=null,"Normal battle and production render layers are initialized")
	var first_frame=Engine.get_frames_drawn()
	var sizes:Array[Vector2i]=[Vector2i(1440,900),Vector2i(1280,800),Vector2i(1600,1000),Vector2i(1920,1080)]
	var images:Array=[]
	var screen_switches=0
	for resize_index in 120:
		print("RENDER_THREAD_STAGE=resize_",resize_index)
		if resize_index==60:game.show_menu();screen_switches+=1
		elif resize_index==90:game.start_run();screen_switches+=1
		var requested:Vector2i=sizes[resize_index%sizes.size()]
		root.size=requested
		game.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		var valid=image!=null and not image.is_empty() and image.get_width()>0 and image.get_height()>0
		images.append({"resize":resize_index,"requested":requested,"window":root.size,"width":image.get_width() if image!=null else 0,"height":image.get_height() if image!=null else 0,"valid":valid})
		check(valid,"Rendered image remains readable after resize %d"%resize_index)
	var final_image=root.get_texture().get_image()
	check(final_image!=null and not final_image.is_empty() and final_image.get_width()>0 and final_image.get_height()>0,"Final viewport image has nonzero dimensions")
	var frames_drawn=Engine.get_frames_drawn()-first_frame
	check(frames_drawn>=120,"Renderer completed at least one frame for each resize request")
	check(screen_switches==2 and game.screen=="game" and game.ui.visible,"Battle, title and a second battle keep rendering through native resizes")
	check(game.centipede_body_batch.enabled and game.cave_terrain.use_detail_batch and game.soft_organs.use_gpu,"Production drawing batches remain enabled")
	check(probe.read()>0 and (probe.read()!=OS.get_main_thread_id() if requested_thread=="separate" else probe.read()==OS.get_main_thread_id()),"Native callback confirms the renderer actually uses the requested thread")
	game.set_process(false)
	game.cursor_system.shutdown();game.audio_system.shutdown()
	game.queue_free();await process_frame;await RenderingServer.frame_post_draw
	var report={"passed":checks.all(func(row):return row.passed),"checks":checks,"renderer":renderer,"requested_render_thread":requested_thread,"main_thread":OS.get_main_thread_id(),"render_thread":probe.read(),"resize_requests":120,"screen_switches":screen_switches,"frames_drawn":frames_drawn,"image_checks":images,"scope":"Native Compatibility with the real main scene, title/battle/restart, production batches enabled,120 window size requests and viewport readback. Actual thread IDs are checked. No system input or pointer warp; no FPS claim."}
	FileAccess.open("res://artifacts/render-thread-resize-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	FileAccess.open("res://artifacts/render-thread-resize-"+requested_thread+"-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
