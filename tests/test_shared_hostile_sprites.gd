extends "res://tests/test_retained_barrage.gd"
func execute():
	if DisplayServer.get_name()=="headless":push_error("Native renderer required");quit(1);return
	root.size=Vector2i(1440,900)
	var board=Board.new();root.add_child(board);board.retained=true
	for i in 240:
		var at=Vector2(-310+(i%20)*30,-190+(i/20)*32)
		var shot={"position":at,"previous":at-Vector2(6,0),"origin":at-Vector2(70,0),"velocity":Vector2.from_angle(i*.37)*600,"radius":4.0+float(i%3),"friendly":false,"fx_family":FAMILIES[i%FAMILIES.size()],"data":{},"age":.2}
		shot.projectile_trail=Trails.make_state(shot,0);board.shots.append(shot)
	var state=board.shots.duplicate(true);var rows=[]
	for zoom in [.5,1.0,1.65]:
		board.zoom=zoom;board.layer.use_shared_sprite_material=false
		board.layer.set_occlusion(Rect2(700,400,90,110) if zoom==1.0 else Rect2())
		var before=await picture(board);var old_draws=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		board.layer.use_shared_sprite_material=true
		var after=await picture(board);var new_draws=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var a=before.get_data();var b=after.get_data();var maximum=0;var changed=0
		for i in a.size():
			var delta=absi(int(a[i])-int(b[i]));maximum=maxi(maximum,delta)
			if delta:changed+=1
		rows.append({"zoom":zoom,"baseline_draws":old_draws,"shared_draws":new_draws,"maximum_channel_error":maximum,"changed_channels":changed,"retained":board.layer.retained_projectiles.size()})
		check(maximum<=3,"Original hostile images, transformations and atlas clipping: "+str(zoom))
		check(new_draws<=old_draws,"Shared sprite material never adds submissions: "+str(zoom))
		if maximum>3:before.save_png("res://artifacts/shared-hostile-before-%s.png"%zoom);after.save_png("res://artifacts/shared-hostile-after-%s.png"%zoom)
	check(state==board.shots,"Sharing sprite material preserves all projectile simulation fields")
	var result={"passed":checks.all(func(c):return c.passed),"checks":checks,"rows":rows,"scope":"240 retained hostile projectiles, nine source families, identical scene and three zooms. Shared material applies only to compiled native sprite rectangles."}
	FileAccess.open("res://artifacts/shared-hostile-report.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"));print(JSON.stringify(result));board.queue_free();await process_frame;quit(0 if result.passed else 1)
