extends SceneTree
## A process-frame capture must contain the completed new drawing, not the old one.
class Journal extends RefCounted:
	func write(_row:Dictionary):pass
class Canvas extends Node2D:
	var run={"elapsed":123.0}
	var runtime_log=Journal.new()
	var pigment=Color.RED
	func _draw():draw_rect(Rect2(Vector2.ZERO,get_viewport_rect().size),pigment)
func _initialize():call_deferred("execute")
func execute():
	root.size=Vector2i(320,180)
	var canvas=Canvas.new();root.add_child(canvas)
	var pilot=preload("res://scripts/conservative_pilot.gd").new();root.add_child(pilot);pilot.game=canvas
	pilot.folder=OS.get_user_data_dir();var path=pilot.folder.path_join("complete-frame.png")
	for i in 3:await process_frame
	canvas.pigment=Color.BLUE;canvas.queue_redraw();pilot.capture("complete-frame")
	var premature=FileAccess.file_exists(path)
	for i in 3:await process_frame
	var picture=Image.load_from_file(path)
	var passed=not premature and not picture.is_empty() and picture.get_pixel(160,90).b>.99 and picture.get_pixel(160,90).r<.01 and canvas.run.elapsed==123.0
	print(JSON.stringify({"passed":passed,"scope":"Native deferred screenshot readback includes the completed new drawing and does not advance simulation time."}))
	pilot.queue_free();canvas.queue_free();await process_frame;quit(0 if passed else 1)
