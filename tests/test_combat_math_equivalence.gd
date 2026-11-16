extends SceneTree
const Math=preload("res://scripts/combat_math_accelerator.gd")
const Trails=preload("res://scripts/projectile_trails.gd")
const Soft=preload("res://scripts/soft_insect.gd")
const Stamp=preload("res://scripts/stamp_stream.gd")
const Anatomy=preload("res://scripts/insect_anatomy.gd")
var checks=0
var failures:Array=[]
var failure_count=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failure_count+=1
		if failures.size()<12:failures.append(label);printerr("FAIL: ",label)
func _initialize():call_deferred("execute")
func execute():
	if OS.get_name()!="Windows":
		check(not Math.ready(),"Unsupported platform keeps the original math")
		print(JSON.stringify({"passed":failures.is_empty(),"checks":checks,"native_available":false}));quit(0);return
	check(Math.ready(),"Cached native module loads against the checked Godot ABI")
	Soft.use_native_full_step=false # This suite independently exercises op2.
	if not Math.ready():quit(1);return
	var rng=RandomNumberGenerator.new();rng.seed=20261107
	for case_index in 600:
		var key=["gatling","rocket","cannon","drone","flak"][case_index%5]
		var at=Vector2(rng.randf_range(-9000,9000),rng.randf_range(-9000,9000))
		var state=Trails.make_state({"position":at,"previous":at,"fx_family":key,"friendly":case_index%3!=0,"radius":rng.randf_range(.2,12),"organic_phase":rng.randf_range(-20,20),"age":0.0},0)
		var clock=0.0
		for j in 20:
			clock+=rng.randf_range(.002,.035)
			at+=Vector2(rng.randf_range(-25,25),rng.randf_range(-25,25))
			Trails.record(state,at,clock)
		state.clock+=rng.randf_range(0,.22);state.life=rng.randf_range(0,.16)
		var scale=rng.randf_range(.15,3);var limit=-1.0 if case_index%2==0 else rng.randf_range(1,100)
		Trails.use_native_path=false;var old_path=Trails.path(state,limit)
		Trails.use_native_path=true;var new_path=Trails.path(state,limit)
		check(old_path.points.to_byte_array()==new_path.points.to_byte_array(),"Every clipped path point is bit-identical %d"%case_index)
		check(old_path.ages.to_byte_array()==new_path.ages.to_byte_array(),"Every clipped path age is bit-identical %d"%case_index)
		check(var_to_bytes(old_path.length)==var_to_bytes(new_path.length),"Clipped path float64 length %d"%case_index)
		Trails.use_native_path=false
		Trails.use_native_mesh=false;var original=Trails.build_mesh(state,scale,limit)
		Trails.use_native_mesh=true;var optimized=Trails.build_mesh(state,scale,limit)
		check(original.segments==optimized.segments,"Trail segment count %d"%case_index)
		if original.segments>0 and optimized.segments>0:
			check(original.vertices.to_byte_array()==optimized.vertices.to_byte_array(),"Every trail vertex is bit-identical %d"%case_index)
			check(original.colors.to_byte_array()==optimized.colors.to_byte_array(),"Every trail color/normal is bit-identical %d"%case_index)
			check(original.uv_key==optimized.uv_key,"Trail UV topology %d"%case_index)
	Trails.use_native_path=true
	for species in Soft.ELASTICITY:
		var actor={"uid":17,"kind":"AISwarmingUnit","position":Vector2.ZERO,"angle":.3,"hp":100.0,"max_hp":100.0,"radius":24.0,"brood_species":species}
		Soft.prepare(actor)
		for sample in 600:
			var point=Vector2(rng.randf_range(-1.5,1.5),rng.randf_range(-1.5,1.5));var push=Vector2.from_angle(rng.randf_range(-PI,PI))
			if sample%20==0:point=(Anatomy.body_border(species)[sample%Anatomy.body_border(species).size()]*2-Vector2.ONE)*Vector2(actor.soft_body.aspect)
			Soft.use_native_surface=false;var before=Soft.surface_point(actor.soft_body,point,push,species)
			Soft.use_native_surface=true;var after=Soft.surface_point(actor.soft_body,point,push,species)
			check(before==after,"Exact on-hull contact surface %s sample%d"%[species,sample])
		Soft.impact(actor,Vector2(18,4),Vector2(-1,.2),45)
		var old=actor.duplicate(true);var next=actor.duplicate(true)
		for frame in 220:
			var dt=[1.0/60,.007,.025,.10,0.0][frame%5]
			if frame%31==0:
				Soft.use_native_surface=false
				Soft.impact(old,Vector2(-8,5),Vector2(.2,-1),28)
				Soft.use_native_surface=true
				Soft.impact(next,Vector2(-8,5),Vector2(.2,-1),28)
			if frame%19==0:
				Soft.pull(old,Vector2(.3,.8),140,dt);Soft.pull(next,Vector2(.3,.8),140,dt)
			Soft.use_native_lattice=false;Soft.step(old,dt)
			Soft.use_native_lattice=true;Soft.step(next,dt)
			check(old.soft_body.offset.to_byte_array()==next.soft_body.offset.to_byte_array(),"Lattice offsets: %s frame%d"%[species,frame])
			check(old.soft_body.velocity.to_byte_array()==next.soft_body.velocity.to_byte_array(),"Lattice velocities: %s frame%d"%[species,frame])
			check(JSON.stringify(old.soft_body)==JSON.stringify(next.soft_body),"Full soft state/clocks/constraints: %s frame%d"%[species,frame])
	check(Math.compute(1,[{},1.0,-1.0,false]).is_empty(),"Malformed native trail requests fallback")
	check(Math.compute(2,[]).is_empty(),"Malformed native lattice requests fallback")
	check(Math.compute(11,[{},-1.0]).is_empty(),"Malformed native path requests fallback")
	check(Math.compute(-1,[]).is_empty(),"Unknown kernel requests fallback")
	check_payloads(rng)
	var report={"passed":failures.is_empty(),"checks":checks,"failure_count":failure_count,"failures":failures,"native_available":true}
	DirAccess.make_dir_recursive_absolute("res://artifacts/performance-20261107")
	FileAccess.open("res://artifacts/performance-20261107/math-equivalence.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
func check_payloads(rng:RandomNumberGenerator):
	var writer=Stamp.new();writer.data=Image.create(5,4096,false,Image.FORMAT_RGBAF);writer.data.fill(Color(.1,.2,.3,.4))
	var stamp_image=writer.data.duplicate();var commands:Array=[]
	for i in 600:
		var uv=PackedVector2Array()
		for j in 4:uv.append(Vector2(rng.randf(),rng.randf()))
		var command=[i%349,Vector2(rng.randf_range(-9000,9000),rng.randf_range(-9000,9000)),Vector2(rng.randf_range(1,300),rng.randf_range(1,300)),rng.randf_range(-30,30),Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()),1.0 if i%2==0 else rng.randf(),uv]
		writer.write_payload(command);commands.append(command)
	check(Math.compute(5,[stamp_image,commands])==[commands.size()],"Stamp payload transaction completes")
	check(stamp_image.get_data()==writer.data.get_data(),"All stamp corners, UVs, tint and unused texels are bit-identical")
	var old=Image.create(32,768,false,Image.FORMAT_RGBAF);old.fill(Color(.1,.2,.3,.4));var next=old.duplicate();commands.clear()
	for i in 600:
		var slot=i%367;var segments=i%8;var vertices=PackedVector2Array();var colors=PackedColorArray()
		if segments>0 and i%3!=0:
			for j in (segments+1)*3:vertices.append(Vector2(rng.randf_range(-9000,9000),rng.randf_range(-9000,9000)));colors.append(Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
		var head=Vector2(rng.randf_range(-9000,9000),rng.randf_range(-9000,9000));var friendly=i%2==0
		commands.append([slot,head,segments,friendly,vertices,colors])
		old.set_pixel(0,slot,Color(head.x,head.y,segments,1 if friendly else 0))
		if not vertices.is_empty():
			for j in segments+1:
				var at=vertices[j*3];var encoded=colors[j*3]
				old.set_pixel(4+j*2,slot,Color(at.x,at.y,encoded.r,encoded.g));old.set_pixel(5+j*2,slot,Color(encoded.b,encoded.a,0,0))
	check(Math.compute(4,[next,commands])==[commands.size()],"Flight payload transaction completes")
	check(old.get_data()==next.get_data(),"Flight heads, trails, preserved body fields and unused texels are bit-identical")
	var before=next.get_data();commands.append([-1,Vector2.ZERO,0,true,PackedVector2Array(),PackedColorArray()])
	check(Math.compute(4,[next,commands]).is_empty() and next.get_data()==before,"Malformed payload cannot partially alter the image")
