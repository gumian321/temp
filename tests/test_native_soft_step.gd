extends SceneTree
const Soft=preload("res://scripts/soft_insect.gd")
const Math=preload("res://scripts/combat_math_accelerator.gd")
var checks=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok and failures.size()<15:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func actor_for(species:String)->Dictionary:
	var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species}
	Soft.prepare(actor)
	return actor
func compare_step(old:Dictionary,fast:Dictionary,dt:float,label:String):
	Soft.use_native_full_step=false;Soft.use_native_lattice=false;Soft.step(old,dt)
	Soft.use_native_full_step=true;Soft.use_native_lattice=true;Soft.step(fast,dt)
	check(old.soft_body.offset.to_byte_array()==fast.soft_body.offset.to_byte_array(),label+" offsets")
	check(old.soft_body.velocity.to_byte_array()==fast.soft_body.velocity.to_byte_array(),label+" velocities")
	check(var_to_bytes(old.soft_body)==var_to_bytes(fast.soft_body),label+" complete state, including float64 clocks and feedback")
func execute():
	check(Math.ready(),"Native soft-step kernel loads")
	var start_calls=Soft.native_step_calls
	var start_push_calls=Soft.native_push_step_calls
	for species in Soft.ELASTICITY:
		var old=actor_for(species);var fast=old.duplicate(true)
		for frame in 360:
			var dt=[1.0/60.0,.007,.025,.10,0.0,.2,-.5,.00001,.000010001][frame%9]
			if frame%43==22:
				for actor in [old,fast]:Soft.impact(actor,Vector2(-8,5),Vector2(.2,-1),28)
			compare_step(old,fast,dt,"%s frame%d"%[species,frame])
		# Pull and knockback keep their complete existing solver, then the native
		# common path resumes once those optional states have released.
		for frame in 160:
			if frame<12:
				for actor in [old,fast]:Soft.pull(actor,Vector2(.3,.8),140,1.0/60)
			if frame==40:
				for actor in [old,fast]:actor.knockback_velocity=Vector2(220,-30);Soft.begin_push(actor)
			if frame>40:
				for actor in [old,fast]:actor.knockback_velocity*=.92
			compare_step(old,fast,1.0/60,"%s external force%d"%[species,frame])
		old=actor_for(species);fast=old.duplicate(true)
		for actor in [old,fast]:actor.knockback_velocity=Vector2(420,-50);Soft.begin_push(actor)
		for frame in 260:
			var dt=[1.0/60,.007,.025,.10,0.0][frame%5]
			for actor in [old,fast]:
				actor.knockback_velocity*=.98
				if frame==30:Soft.impact(actor,Vector2(14,-3),Vector2.LEFT,45)
				if frame==100:actor.knockback_velocity=Vector2.ZERO
			compare_step(old,fast,dt,"%s complete push recovery%d"%[species,frame])
		check(not fast.soft_body.has("push_strain"),"Recovered push removes all optional spring fields "+species)
		# Malformed requests must not partially modify a shared state dictionary.
		for field in ["clock","hold","rest","recoil_velocity"]:
			var state=actor_for(species).soft_body;state.lattice_active=true;state[field]="invalid"
			var before=var_to_bytes(state)
			check(Math.compute(10,[state,Soft.ELASTICITY[species],.025,false,true,true,Soft.MAX_OFFSET]).is_empty() and before==var_to_bytes(state),"Atomic fallback "+species+" "+field)
		var pushed=actor_for(species).soft_body;pushed.push_strain=0.1
		var before_push=var_to_bytes(pushed)
		check(Math.compute(10,[pushed,Soft.ELASTICITY[species],.025,true,false,true,Soft.MAX_OFFSET]).is_empty() and before_push==var_to_bytes(pushed),"External force requests GDScript fallback "+species)
	check(Soft.native_step_calls-start_calls>1500,"Native kernel actually handled common updates")
	check(Soft.native_push_step_calls-start_push_calls>500,"Native kernel actually handled pushed updates")
	check(Math.compute(10,[]).is_empty(),"Malformed outer request falls back")
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures,"native_calls":Soft.native_step_calls-start_calls,"native_push_calls":Soft.native_push_step_calls-start_push_calls}
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-next-20261107")
	FileAccess.open("res://artifacts/performance-next-20261107/soft-step-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
