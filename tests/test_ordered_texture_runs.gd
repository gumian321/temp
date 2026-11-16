extends "res://tests/test_retained_barrage.gd"
const Art=preload("res://scripts/combat_art.gd")
class DenseBoard extends Board:
	func _draw():
		super._draw()
		# Multiple overlapping families include native rectangles, indexed arcs,
		# ribbons and transform changes in the same retained painter streams.
		for i in 96:
			var at=Vector2(-180+i%12*31,-100+i/12*27)
			var family=FAMILIES[i%FAMILIES.size()]
			var effect={"kind":["hit","explosion","emp","mine_arm"][i%4],"fx_family":family,"position":at,"direction":Vector2.from_angle(i*.31),"life":.13,"fx_duration":.3,"radius":12.0,"friendly":i%3!=0}
			fx.paint_effect(self,effect,zoom)
		layer.end_frame()
func execute():
	if DisplayServer.get_name()=="headless":push_error("Native renderer required");quit(1);return
	root.size=Vector2i(1440,900)
	var board=DenseBoard.new();root.add_child(board);board.retained=true
	for i in 240:
		var at=Vector2(-300+i%20*30,-180+i/20*32)
		var shot={"position":at,"previous":at-Vector2(6,0),"origin":at-Vector2(70,0),"velocity":Vector2.from_angle(i*.37)*600,"radius":4.0+float(i%3),"friendly":i%2==0,"fx_family":FAMILIES[i%FAMILIES.size()],"data":{},"age":.2}
		var trail=Trails.make_state(shot,0)
		for j in 10:Trails.record(trail,at-Vector2(54-j*6,sin(j*.5+i)*8),j/60.0)
		Trails.record(trail,at,.2);shot.projectile_trail=trail;board.shots.append(shot)
	var state=board.shots.duplicate(true);var rows=[]
	for zoom in [.5,1.0,1.65]:
		board.zoom=zoom;Art.use_ordered_runs=false
		var before=await picture(board);var old_draws=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		Art.use_ordered_runs=true
		var after=await picture(board);var new_draws=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var a=before.get_data();var b=after.get_data();var maximum=0;var changed=0
		for i in a.size():
			var delta=absi(int(a[i])-int(b[i]));maximum=maxi(maximum,delta)
			if delta:changed+=1
		rows.append({"zoom":zoom,"baseline_draws":old_draws,"ordered_draws":new_draws,"maximum_channel_error":maximum,"changed_channels":changed})
		check(maximum<=3,"Dense overlapping projectile trails and effects preserve pixels: "+str(zoom))
		check(new_draws<=old_draws,"Ordered runs preserve or reduce submissions: "+str(zoom))
		if maximum>3:before.save_png("res://artifacts/ordered-before-%s.png"%zoom);after.save_png("res://artifacts/ordered-after-%s.png"%zoom)
	check(state==board.shots,"Triangle aggregation preserves simulation and trail history")
	var result={"passed":checks.all(func(c):return c.passed),"checks":checks,"rows":rows,"scope":"240 mixed curved projectiles and 96 overlapping effects, original family materials and native texture rectangle boundaries, three zooms."}
	FileAccess.open("res://artifacts/ordered-texture-report.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"));print(JSON.stringify(result));board.queue_free();await process_frame;quit(0 if result.passed else 1)
