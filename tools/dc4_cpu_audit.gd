extends "res://tools/dc4_render_audit.gd"
## Isolate rendering and buffer rebuild CPU from changing AI/navigation work.
var clock
func execute():
	get_tree().paused=true;game.performance_overlay.set_process(false)
	var terrain=game.cave_terrain
	var chunk=game.charcoal_terrain.world.chunk_at(terrain.visible_chunks[terrain.visible_chunks.size()/2])
	var index=-1
	for i in chunk.solid.size():
		if chunk.solid[i]>0:index=i;break
	var measurements=[]
	for workload in ["static","fuel","cracks"]:
		for enabled in [false,true,true,false]:
			mode(enabled)
			var cpu=[];var wall=[];var draws=[]
			for frame in 105:
				var start:int=clock.call(&"thread_cpu_usec")
				var began=Time.get_ticks_usec()
				if workload=="fuel":game.battle_hud.fuel.reading(50+frame%40,100,"%d%%"%(50+frame%40))
				if workload=="cracks" and frame%10==0 and index>=0:
					chunk.damage[index]=1+(frame/10)%2;chunk.damage_version+=1;terrain.sync()
				game.queue_redraw()
				await RenderingServer.frame_post_draw
				var finish:int=clock.call(&"thread_cpu_usec")
				if frame>=15:
					cpu.append(float(finish-start)/1000);wall.append(float(Time.get_ticks_usec()-began)/1000)
					draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				await get_tree().process_frame
			var row={"workload":workload,"enabled":enabled,"frames":cpu.size(),"main_thread_cpu_mean_ms":mean(cpu),"wall_mean_ms":mean(wall),"draw_calls_mean":mean(draws)}
			measurements.append(row);print("DC4_RENDER_CPU=",JSON.stringify(row))
	var result={"passed":clock!=null,"rows":measurements,"scope":"Paused actual late-game fixture, same retained actors/artwork, forced main redraw. ABBA of production cache/cave switches. Static, changing fuel, and crack-buffer refresh workloads. Main-thread GetThreadTimes includes rendering work; this is not gameplay FPS."}
	FileAccess.open(folder.path_join("dc4-render-cpu.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	FileAccess.open(folder.path_join("replay-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"passed":result.passed,"frame":{},"counts":{"actors":game.combat.enemies.size(),"parts":game.player.parts.size()}}))
	game.cursor_system.shutdown();game.audio_system.shutdown();get_tree().quit(0 if result.passed else 1)
