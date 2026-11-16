extends SceneTree
## Collision, culling and raster provenance for every weapon feedback family.
const Art=preload("res://scripts/combat_art.gd")
const FX=preload("res://scripts/weapon_fx.gd")
const Feedback=preload("res://scripts/weapon_feedback.gd")
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/grid_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
var checks:Array=[]
class Probe extends RefCounted:
	var sources:Array=[]
	var bounds:Array=[]
	func world(point:Vector2)->Vector2:return point
	func get_viewport_rect()->Rect2:return Rect2(0,0,1440,900)
	func draw_set_transform(_at:Vector2,_rotation:float=0.0,_scale:Vector2=Vector2.ONE):pass
	func draw_texture_rect(source:Texture2D,rect:Rect2,_tile:bool,_tint:Color=Color.WHITE):sources.append(source);bounds.append(rect)
	func draw_polygon(points,colors,uv=PackedVector2Array(),texture=null):
		sources.append(texture)
		var rect=Rect2(points[0],Vector2.ZERO)
		for point in points:rect=rect.expand(point)
		bounds.append(rect)
	func draw_triangle_array(_indices,_points,_colors,_uv=PackedVector2Array(),texture=null):sources.append(texture)
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func _initialize():call_deferred("run")
func target_in(battle,at:Vector2)->Dictionary:
	var enemy=battle.spawn(battle.db.pool["250"],at)
	enemy.kind="ContainerObject";enemy.unit={};enemy.guns=[];enemy.warp=0;enemy.hp=10000;enemy.max_hp=10000;enemy.radius=22;enemy.mission_controlled=true
	return enemy
func shot(key:String,at:Vector2=Vector2.ZERO)->Dictionary:
	return {"data":{"class":"BasicProjectile"},"position":at,"previous":at,"origin":at,"velocity":Vector2(1200,0),"direction":Vector2.RIGHT,"damage":7.0,"shield_damage":7.0,"radius":4.0,"life":2.0,"age":0.0,"friendly":true,"hit":[],"pierce":1,"chips":{},"fx_family":key}
func run():
	Art.texture("impact")
	check(Art.entries.size()==53,"Four ImageGen atlases register all 53 combat sprites")
	for key in Art.entries:
		var texture=Art.texture(key);var image=texture.get_image()
		check(texture.atlas in Art.SHEETS.values() and not image.is_empty() and image.get_format()==Image.FORMAT_RGBA8,"Generated RGBA sprite loads: "+key)
	var fx=FX.new();var db=DB.new()
	for key in Feedback.PROFILES:
		for dt in [1.0/60.0,.1,.3]:
			var body=Body.new(db);var battle=Battle.new(db,body);var enemy=target_in(battle,Vector2(100,0))
			var bullet=shot(key);battle.bullets.append(bullet)
			for frame in 24:
				battle.step(dt,Vector2(1000,0),false,false)
				if enemy.hp<10000:break
			var hits=battle.effects.filter(func(event):return event.kind=="hit" and event.fx_family==key)
			check(enemy.hp==9993 and bullet.life<=0 and hits.size()==1,"Swept hit retains visible contact after bullet disposal: %s / %.3fs"%[key,dt])
			if hits.is_empty():continue
			check(hits[0].life>0 and absf(Vector2(hits[0].position).distance_to(enemy.position)-enemy.radius)<.01,"Contact survives the birth tick at the true surface: %s / %.3fs"%[key,dt])
			var probe=Probe.new();var before=hits[0].duplicate(true);fx.paint_effect(probe,hits[0],.4)
			check(not probe.sources.is_empty() and probe.sources.all(func(source):return source!=null) and probe.bounds[0].size.x>=20 and hits[0]==before,"Generated contact remains legible at 40% zoom without simulation writes: "+key)
	# Mixed fire must retain the slow pale larva's own contact during a rapid volley.
	var battle=Battle.new(db,Body.new(db));var enemy=target_in(battle,Vector2(100,0))
	var rng=battle.rng.state
	for key in ["gatling","rocket","drone","parasite","emp"]:battle.hit_enemy(enemy,shot(key))
	var families=battle.effects.filter(func(event):return event.kind=="hit").map(func(event):return event.fx_family)
	check(families.size()==5 and "rocket" in families and enemy.hp==9965,"Mixed weapon cooldowns cannot suppress larva, drone, parasite or EMP impacts")
	check(battle.rng.state==rng,"New contact presentation consumes no gameplay RNG")
	for i in 90:
		var other=target_in(battle,Vector2(100,i*80));battle.impact_feedback(other,shot("rocket",Vector2(0,i*80)))
	var latest=battle.effects.filter(func(event):return event.kind=="hit")
	check(latest.size()==48 and latest.any(func(event):return event.target_id==enemy.uid+90),"Full contact budget replaces an old cue and preserves the newest hit")
	battle.effects.clear();battle.viscous_contact_count=0
	var bounded=true
	for tick in 3:
		for i in 32:
			var other=target_in(battle,Vector2(100,20000+tick*3000+i*80));battle.impact_feedback(other,shot("rocket",Vector2(0,other.position.y)))
		battle.step(1.0/60.0,Vector2.RIGHT,false,false)
		bounded=bounded and battle.effects.filter(func(event):return event.kind in ["viscous_contact","egg_burst"]).size()<=24 and battle.viscous_contact_count<=24
	check(bounded,"Birth-frame retention still counts every live organic attachment toward the 24-slot cap")
	var shield_shot=shot("rocket");shield_shot.friendly=false
	battle.effects.clear();battle.impact_feedback(enemy,shield_shot,true,Vector2(100,0),80)
	check(battle.effects.back().kind=="shield_hit" and not battle.effects.back().friendly,"Hostile shield contacts retain their distinct generated impact")
	# The optimized enemy-bullet mesh must bind pixels, including retained instances.
	var compiler=preload("res://scripts/retained_hostile_geometry.gd").new()
	preload("res://scripts/insect_projectiles.gd").paint_hostile_cue(compiler,Vector2.ZERO,0,{"size":Vector2(24,16)})
	var mesh=compiler.make_mesh();var arrays=mesh.surface_get_arrays(0)
	check(compiler.valid and mesh.get_meta(&"generated_texture")==Art.SHEETS.world_details and arrays[Mesh.ARRAY_TEX_UV].size()==4,"Retained hostile projectile mesh samples the generated crimson cell sprite")
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"families":Feedback.PROFILES.keys(),"timesteps":[1.0/60.0,.1,.3]}
	FileAccess.open("res://artifacts/generated-combat-art-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
