extends SceneTree
const DB=preload("res://scripts/source_db.gd")
const Body=preload("res://scripts/grid_centipede.gd")
const Battle=preload("res://scripts/combat.gd")
const Soft=preload("res://scripts/soft_insect.gd")
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func fixture(db,optimized:bool)->Dictionary:
	var player=Body.new(db);var battle=Battle.new(db,player)
	battle.use_contact_feedback_index=optimized
	var targets:Array=[]
	for i in 75:
		var e=battle.spawn(db.pool["250"],Vector2(100+i%9*30,i/9*25))
		e.guns=[];e.hp=1000000.0;e.max_hp=e.hp
		targets.append(e)
	return {"battle":battle,"targets":targets}
func execute():
	var db=DB.new();var original=fixture(db,false);var optimized=fixture(db,true)
	var families=["gatling","flame","tesla","cannon","rocket","flak"]
	var identical=true
	for frame in 24:
		for f in [original,optimized]:
			for e in f.targets:e.fx_cooldown=maxf(0,float(e.get("fx_cooldown",0))-.016)
			for effect in f.battle.effects:effect.life-=.016
			f.battle.effects=f.battle.effects.filter(func(effect):return effect.life>0)
		for hit in 65:
			for f in [original,optimized]:
				var family=families[(frame+hit)%families.size()]
				var enemy=f.targets[(hit*7+frame)%75]
				var b={"data":{"class":"BasicProjectile"},"fx_family":family,"damage":float((hit%9)+1),"shield_damage":7.0,"position":Vector2.ZERO,"previous":Vector2.ZERO,"origin":Vector2.ZERO,"velocity":Vector2.RIGHT,"friendly":hit%4!=0,"radius":4.0}
				f.battle.impact_feedback(enemy,b,hit%5==0)
				if hit%13==0:f.battle.effects.append({"kind":"muzzle","position":Vector2.ZERO,"life":.1})
				if hit%17==0:f.battle.effects=f.battle.effects.filter(func(effect):return effect.kind!="muzzle")
			identical=identical and original.battle.effects==optimized.battle.effects and original.battle.audio_events==optimized.battle.audio_events
	check(identical,"1,560 mixed impacts retain exact order, age, grouping, cap replacement and audio across array rebuilds")
	var soft_identical=true
	for species in ["grub","beetle","moth","sac","mantis","queen"]:
		var a={"uid":1,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.17,"hp":100.0,"max_hp":100.0,"radius":20.0,"brood_species":species}
		var b=a.duplicate(true)
		for frame in 180:
			var key=families[frame%families.size()]
			for target in [a,b]:
				Soft.use_early_impact_gate=is_same(target,b)
				Soft.impact(target,Vector2(sin(frame*.1)*12,cos(frame*.1)*12),Vector2.RIGHT.rotated(frame*.03),float(frame%7+1),key)
				Soft.step(target,1.0/60)
			soft_identical=soft_identical and a.soft_body==b.soft_body
	Soft.use_early_impact_gate=true
	check(soft_identical,"1,080 six-species hit/recovery steps preserve every spring, impulse, cue and clock")
	var left_path=OS.get_environment("RBPEW_DENSE60_COMPARE_BASE")
	var right_path=OS.get_environment("RBPEW_DENSE60_COMPARE_NEW")
	var raster:Dictionary={}
	if left_path.is_empty():left_path="res://artifacts/dense60-20261106/baseline.png"
	if right_path.is_empty():right_path="res://artifacts/dense60-20261106/contact-quads.png"
	if FileAccess.file_exists(left_path) and FileAccess.file_exists(right_path):
		var a=Image.load_from_file(left_path);var b=Image.load_from_file(right_path)
		a.convert(Image.FORMAT_RGBA8);b.convert(Image.FORMAT_RGBA8)
		var aa=a.get_data();var bb=b.get_data()
		var maximum=0;var changed=0;var above=0
		for pixel in aa.size()/4:
			var delta=0
			for c in 4:delta=maxi(delta,absi(int(aa[pixel*4+c])-int(bb[pixel*4+c])))
			maximum=maxi(maximum,delta)
			if delta>0:changed+=1
			if delta>3:above+=1
		raster={"max_channel_error":maximum,"changed_pixels":changed,"pixels_over_3":above}
		# Floating-point GPU placement/color rounding can accumulate where
		# translucent pieces overlap; missing art exceeds this bound by far.
		check(maximum<=4 and above<=maxi(1,int(aa.size()/4*.0001)),"Whole native frame stays within 4/255 per channel and 0.01% high-error pixels")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"raster":raster}
	DirAccess.make_dir_recursive_absolute("res://artifacts/dense60-20261106")
	FileAccess.open("res://artifacts/dense60-20261106/equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
