extends SceneTree
## Exercise the H5 actor entry point with the original up-facing insect art.
const Renderer=preload("res://scripts/compact_battle_canvas.gd")
const Brood=preload("res://scripts/brood_theme.gd")

class RecordingPainter extends RefCounted:
	var calls:Array=[]
	func module_art(texture:Texture2D,at:Vector2,bounds:Vector2,angle:float=0.0,tint:Color=Color.WHITE):
		calls.append({"texture":texture,"at":at,"bounds":bounds,"angle":angle,"tint":tint})

class Source extends RefCounted:
	var texture=GradientTexture2D.new()
	func asset(_id:String)->Dictionary:return {}
	func core_sprite(_core:Dictionary)->Texture2D:return texture

class Game extends RefCounted:
	var db=Source.new()
	func world(point:Vector2)->Vector2:return point

var failures:Array=[]
var checks=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);printerr("FAIL: ",label)

func _initialize():
	var renderer=Renderer.new()
	var recording=RecordingPainter.new()
	renderer.painter=recording
	renderer.game=Game.new()
	var cases:Array=[]
	for species in Brood.SPECIES:cases.append({"species":species,"encounter":""})
	for kind in ["charger","broodmother","treasure"]:cases.append({"species":"queen","encounter":kind})
	var view=Rect2(-300,-300,600,600)
	for entry in cases:
		for direction in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
			var actor={"uid":0,"kind":"AISwarmingUnit","position":Vector2.ZERO,"radius":18.0,
				"angle":direction.angle(),"brood_species":entry.species,"guns":[]}
			if not entry.encounter.is_empty():actor.encounter_type=entry.encounter
			var before=actor.duplicate(true)
			recording.calls.clear()
			renderer.paint_actor(actor,view,1.0,0.0)
			check(recording.calls.size()==1,"Each insect keeps one body submission")
			if recording.calls.is_empty():continue
			var body:Dictionary=recording.calls[0]
			check(body.texture!=null,"The original species or encounter texture is present")
			check(Vector2.UP.rotated(body.angle).dot(direction)>.99999,"Body faces its movement direction")
			recording.calls.clear()
			renderer.paint_actor(actor,view,1.0,.43)
			var sway=angle_difference(float(actor.angle)+PI*.5,float(recording.calls[0].angle))
			check(absf(sway)<=.03501,"Idle sway stays within its original angular bound")
			check(actor==before,"Presentation leaves simulation state intact")
	# Weapon angles and local mounts have their own coordinate convention.
	var gun={"id":"test","angle":.7,"offset":Vector2(12,-8),"organ_pulse":0.0}
	var actor={"uid":0,"kind":"AISwarmingUnit","position":Vector2.ZERO,"radius":18.0,
		"angle":PI*.5,"brood_species":"grub","guns":[gun]}
	recording.calls.clear()
	renderer.paint_actor(actor,view,1.0,0.0)
	check(recording.calls.size()==2,"Body and mounted weapon are both drawn")
	check(is_equal_approx(recording.calls[1].angle,gun.angle+PI*.5),"Weapon heading follows its own aim")
	check(recording.calls[1].at.is_equal_approx(Vector2(gun.offset).rotated(actor.angle)),"Mount position follows the actor angle")
	renderer.free()
	print(JSON.stringify({"passed":failures.is_empty(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
