extends SceneTree
const FX=preload("res://scripts/weapon_fx.gd")
const Wet=preload("res://scripts/viscous_projectiles.gd")
const Art=preload("res://scripts/insect_projectiles.gd")
const CombatArt=preload("res://scripts/combat_art.gd")
var checks:Array=[]
class Probe extends RefCounted:
	var textures:Array=[]
	var lines=0
	var circles=0
	var transforms=0
	var poses:Array=[]
	var stamps:Array=[]
	var transform_at=Vector2.ZERO
	var transform_heading=0.0
	var polygons=0
	var strips:Array=[]
	func world(p):return p
	func get_viewport_rect():return Rect2(0,0,1440,900)
	func draw_set_transform(at,heading=0):
		transforms+=1
		transform_at=at;transform_heading=heading
		if at!=Vector2.ZERO:poses.append({"position":at,"heading":heading})
	func draw_texture_rect(texture,rect,_tile,color):
		if texture==CombatArt.texture("nerve"):lines+=1;return
		textures.append(texture)
		stamps.append({"texture":texture,"rect":rect,"position":transform_at,"heading":transform_heading,"color":color})
	func draw_polygon(_points,_colors,uvs,texture=null):
		for key in CombatArt.textures:
			var piece=CombatArt.textures[key]
			if texture==piece.atlas and uvs[0].is_equal_approx(piece.region.position/piece.atlas.get_size()):
				if key=="nerve":lines+=1;return
				var rect=Rect2(_points[0],Vector2.ZERO)
				for point in _points:rect=rect.expand(point)
				stamps.append({"texture":piece,"rect":rect})
				textures.append(piece);return
		textures.append(texture)
	func draw_triangle_array(indices,points,_colors,uvs,texture=null):
		if points.size()==4 and texture==CombatArt.SHEETS.skill_links:
			draw_polygon(points,_colors,uvs,texture);return
		lines+=1
		var origin=uvs[0]
		var nerve=CombatArt.texture("nerve")
		if not origin.is_equal_approx(nerve.region.position/nerve.atlas.get_size()):polygons+=1
		strips.append({"indices":indices,"points":points,"uvs":uvs,"texture":texture})
	func draw_line(_a,_b,_c,_d,_e=true):lines+=1
	func draw_polyline(_a,_b,_c,_d=true):lines+=1
	func draw_colored_polygon(_a,_b):lines+=1;polygons+=1
	func draw_circle(_a,_b,_c,_d=true,_e=-1,_f=false):circles+=1
	func draw_arc(_a,_b,_c,_d,_e,_f,_g,_h):lines+=1
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func _initialize():call_deferred("run")
func run():
	var import_config=ConfigFile.new()
	check(import_config.load(Wet.ATLAS_PATH+".import")==OK and bool(import_config.get_value("params","mipmaps/generate",false)),"Imported viscous atlas enables mipmaps for small projectile stability")
	check(Wet.texture("mucus").atlas.get_image().has_mipmaps(),"Runtime viscous atlas retains mip chain after import")
	var fx=FX.new()
	var bullet={"position":Vector2(300,300),"previous":Vector2(240,300),"origin":Vector2(200,300),"velocity":Vector2(600,0),"radius":4,"friendly":true,"fx_family":"cannon","data":{}}
	for key in Wet.CELLS:
		var texture=Wet.texture(key)
		check(texture!=null and texture.get_image().get_used_rect().get_area()>0,"Generated transparent asset resolves: "+key)
		if texture!=null:
			var image=texture.get_image()
			var edge=0.0
			for x in image.get_width():edge=maxf(edge,maxf(image.get_pixel(x,0).a,image.get_pixel(x,image.get_height()-1).a))
			for y in image.get_height():edge=maxf(edge,maxf(image.get_pixel(0,y).a,image.get_pixel(image.get_width()-1,y).a))
			check(edge<0.02,"Generated silhouette has transparent crop margin: "+key)
	check(Wet.family({},"gatling")=="mucus" and Wet.family({},"sonic")=="tongue" and Wet.family({},"rocket")=="larva","Fallback mappings match initialized combat families")
	check(Wet.family({},"emp").is_empty() and Wet.family({},"blackhole").is_empty(),"Special spore families keep their original art")
	var pose_ok=true
	for kind in ["mucus","egg","larva","tongue"]:
		for frame in 120:
			var pose=Wet.pose(bullet,kind,frame/60.0)
			pose_ok=pose_ok and pose.is_finite() and pose.x>0.75 and pose.y>0.75 and pose.x<1.3 and pose.y<1.3
	check(pose_ok,"Cheap deterministic body deformation remains finite and restrained")
	var probe=Probe.new();var before=bullet.duplicate(true)
	fx.paint_projectile(probe,bullet,1.0,1.0)
	check(probe.textures.size()==1 and probe.polygons==1 and probe.circles==0,"Friendly projectile has one standalone body and one independent dynamic trail")
	check(probe.textures[0]==Wet.texture("mucus") and Wet.texture("mucus").atlas!=Wet.texture("wet_trail").atlas,"Actual friendly projectile uses the separate body-only atlas")
	check(bullet==before,"Visual squish never changes gameplay state")
	probe=Probe.new();fx.draw_count=FX.MAX_PROJECTILES;fx.paint_projectile(probe,bullet,1,1)
	check(probe.textures.size()==1,"Exhausted embellishment budget preserves generated body")
	probe=Probe.new();bullet.friendly=false;fx.paint_projectile(probe,bullet,1,.4)
	check(probe.textures==[CombatArt.texture("hostile")] and probe.polygons==1 and probe.circles==0,"Generated hostile body and independent direction trail survive exhausted budget and zoom out")
	probe=Probe.new();bullet.position=Vector2(-2000,-2000);fx.paint_projectile(probe,bullet,1,1)
	check(probe.textures.is_empty() and probe.transforms==0,"Offscreen shots are culled before atlas rendering")
	var event={"position":Vector2(300,300),"kind":"viscous_contact","organic_family":"egg","direction":Vector2.RIGHT,"radius":7,"life":.4,"fx_duration":.72,"friendly":true}
	probe=Probe.new();fx.paint_effect(probe,event,1)
	check(probe.textures.size()==1 and probe.textures[0]==Wet.texture("egg") and probe.circles==0,"Attached egg swells using generated egg without flash")
	event.kind="egg_burst";event.life=.1;probe=Probe.new();fx.paint_effect(probe,event,1)
	var split:Dictionary=probe.strips[0] if probe.strips.size()==1 else {}
	event.life=.06;probe=Probe.new();fx.paint_effect(probe,event,1)
	var dispersed:Dictionary=probe.strips[0] if probe.strips.size()==1 else {}
	check(not split.is_empty() and not dispersed.is_empty() and split.texture==CombatArt.SHEETS.combat_fx
		and split.points.size()>12 and dispersed.points.size()>12 and split.points!=dispersed.points
		and probe.textures.is_empty(),"Egg rupture moves separate pieces in a single atlas submission")
	check(not split.is_empty() and not dispersed.is_empty() and split.uvs!=dispersed.uvs,
		"Pressure streaks expire independently of the shell fragments")
	if not split.is_empty() and not dispersed.is_empty() and split.points.size()>1 and dispersed.points.size()>1:
		var split_edge:Vector2=split.points[1]-split.points[0]
		var dispersed_edge:Vector2=dispersed.points[1]-dispersed.points[0]
		check(split_edge.normalized().dot(dispersed_edge.normalized())<.98,"Shell edges rotate during flight")
	var chain={"position":Vector2(200,200),"end":Vector2(400,200),"kind":"chain","life":.18,"fx_duration":.22,"fx_family":"tesla","friendly":true}
	probe=Probe.new();fx.paint_effect(probe,chain,1)
	check(CombatArt.texture("skill_fork_a") in probe.textures and CombatArt.texture("skill_discharge") in probe.textures
		and probe.lines==0 and probe.strips.is_empty(),"Tesla uses separate illustrated forks and a discharge sprite")
	for key in ["rail","tesla","sonic"]:
		var aligned=true
		var bounded=true
		for progress in [0.0,.25,.6,.7,.9,.99]:
			var start=Vector2(100,100);var finish=Vector2(400,300)
			var duration=.22;var reach=1.0 if progress<.64 else pow((1.0-progress)/.36,.75)
			chain={"position":start,"end":finish,"kind":"chain","life":duration*(1-progress),"fx_duration":duration,"fx_family":key,"friendly":true}
			probe=Probe.new();fx.paint_effect(probe,chain,1)
			bounded=bounded and probe.circles==0 and probe.strips.is_empty() and probe.lines==0
			bounded=bounded and probe.textures.size()<=12 and not probe.textures.is_empty()
			var tip=probe.stamps.filter(func(stamp):return stamp.texture==CombatArt.texture("skill_discharge"))
			if progress<.92:
				aligned=aligned and tip.size()==1 and tip[0].rect.get_center().distance_to(start.lerp(finish,reach))<.001
		check(bounded,key+" beam uses a bounded number of illustrated segments")
		check(aligned,key+" impact sprite stays on the exact contact or retraction endpoint")
	# Continuous secretion is now an anchored soft whip, not a stretched sprite.
	for phase in [0.0,.1,.25,.57,.77,1.0]:
		var start=Vector2(220,180);var axis=Vector2.from_angle(.71);var length=336.0
		var stream={"position":start,"end":start+axis*length,"kind":"flame","life":.14,"fx_duration":.14,"fx_family":"flame","friendly":true}
		var original=stream.duplicate(true)
		probe=Probe.new();fx.clock=phase;fx.paint_effect(probe,stream,1)
		check(probe.textures.is_empty() and probe.strips.size()==1 and probe.strips[0].points.size()==50 and probe.circles==0,"Friendly soft whip places generated stream art along one bounded continuous ribbon")
		check(stream==original,"Whip rendering never changes damage state")
		stream.friendly=false;probe=Probe.new();fx.paint_effect(probe,stream,1)
		check(probe.textures.is_empty() and probe.strips.size()==1 and probe.strips[0].points.size()==50,"Hostile whip uses the same flexible shape with its danger palette")
	check(Art.texture("rocket").region==Art.REGIONS[Art.CELLS.rocket],"Original atlas API retains exact legacy contract")
	var effects:Array=[]
	for i in 300:effects.append(event)
	probe=Probe.new();fx.paint(probe,{"effects":effects,"special":{"black_holes":[],"mines":[]}},1,1)
	check(probe.strips.size()==FX.MAX_TRANSIENTS,"Contact rendering respects existing global transient cap")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks}
	FileAccess.open("res://artifacts/viscous-renderer-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
