extends SceneTree
const Pilot=preload("res://scripts/conservative_pilot.gd")
const World=preload("res://scripts/cave_world.gd")
class Host extends Node2D:
	var motions:Array=[]
	func _input(event):
		if event is InputEventMouseMotion:motions.append(event.position)
func _initialize():call_deferred("execute")
func execute():
	var host=Host.new();root.add_child(host)
	await process_frame
	var pilot=Pilot.new();pilot.game=host
	host.motions.clear();pilot.park_pointer()
	var world=World.new()
	var checks={"game_receives_local_pointer_event":host.motions.size()==1 and host.motions[0]==root.get_visible_rect().size*.5,"pilot_does_not_call_system_warp":not FileAccess.get_file_as_string("res://scripts/conservative_pilot.gd").contains("Input.warp_mouse"),"normal_nav_wall_budget":world.nav_prepare_limit_usec==1200,"normal_spawn_prewarm_uses_wall_budget":world.replay_spawn_prewarm_cells==0}
	var passed=checks.values().all(func(value):return value)
	print(JSON.stringify({"passed":passed,"checks":checks,"scope":"Checks local viewport event delivery and absence of system-warp API; OS pointer position is not readable reliably in this sandbox. Normal production work budgets remain unchanged."}))
	pilot.free();host.queue_free();quit(0 if passed else 1)
