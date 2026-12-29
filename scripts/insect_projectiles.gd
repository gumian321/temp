extends RefCounted
const CombatArt=preload("res://scripts/combat_art.gd")
## Generated organic bodies. Internal source weapon IDs remain compatible with saves.
const AttackShaders = preload("res://scripts/attack_shader_layer.gd")
const ATLAS_PATH = "res://assets/ui_overhaul/insect_projectiles_atlas.png"
const Viscous = preload("res://scripts/viscous_projectiles.gd")
const Feedback = preload("res://scripts/weapon_feedback.gd")
const INK = Color("213b6e")
const DANGER = Color("d82746")
const DANGER_EDGE = Color("64172f")
const SEPARATION = Color("fffaf0")
const REGIONS = [Rect2(22,181,424,183),Rect2(466,145,359,230),Rect2(872,133,364,257),Rect2(19,480,384,300),Rect2(409,441,419,346),Rect2(857,447,383,364),Rect2(27,886,403,240),Rect2(448,902,336,227),Rect2(796,879,444,270)]
const CELLS = {"gatling":0,"shotgun":1,"cannon":2,"flak":3,"rocket":4,"nuke":5,"emp":6,"blackhole":7,"sonic":8,"rail":0,"tesla":6,"flame":2,"drone":0,"mine":5,"impact":0}
const SIZES = {"gatling":Vector2(19,9),"shotgun":Vector2(22,15),"cannon":Vector2(27,22),"flak":Vector2(25,21),"rocket":Vector2(34,27),"nuke":Vector2(41,34),"emp":Vector2(27,18),"blackhole":Vector2(28,25),"sonic":Vector2(30,19)}
static var textures: Dictionary = {}
static var atlas: Texture2D
static var use_hostile_draw_cues=OS.get_environment("RBPEW_LEGACY_HOSTILE_DRAW_CUES")!="1"
static var hostile_draw_cues:Dictionary={}
# Exact pixel-sized shells preserve the original constant-width outlines.
# Keep a bounded cache because zoom transitions can produce many unique sizes.
static var hostile_shells: Dictionary = {}
static var unit_shell = PackedVector2Array()
const MAX_SHELL_CACHE = 128

static func family(bullet: Dictionary) -> String:
	var key = str(bullet.fx_family) if bullet.has("fx_family") else Feedback.family(bullet.get("data",{}))
	return key if CELLS.has(key) else "gatling"

static func angle(bullet: Dictionary) -> float:
	var direction = Vector2(bullet.get("velocity",Vector2.ZERO))
	if direction.length_squared()<0.0001: direction=Vector2(bullet.get("direction",Vector2.RIGHT))
	return direction.angle()

static func load_atlas(force_raw: bool = false) -> Texture2D:
	var source:Texture2D
	var config=ConfigFile.new()
	if not force_raw and config.load(ATLAS_PATH+".import")==OK:
		var imported=str(config.get_value("remap","path",""))
		if not imported.is_empty() and FileAccess.file_exists(imported):source=load(ATLAS_PATH)
	if source==null and FileAccess.file_exists(ATLAS_PATH):
		var raw=Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
		if raw!=null and not raw.is_empty():
			raw.generate_mipmaps()
			source=ImageTexture.create_from_image(raw)
	if source==null and not FileAccess.file_exists(ATLAS_PATH) and ResourceLoader.exists(ATLAS_PATH):source=load(ATLAS_PATH)
	return source

static func texture(key: String) -> Texture2D:
	var cell = int(CELLS.get(key,0))
	if textures.has(cell):return textures[cell]
	if atlas==null:atlas=load_atlas()
	# Failed loads are never cached, so a fresh import can recover immediately.
	if atlas==null:return null
	var result=AtlasTexture.new()
	result.atlas=atlas;result.region=REGIONS[cell];result.filter_clip=true
	textures[cell]=result
	return result

static func paint(canvas, bullet: Dictionary, zoom: float, time: float = 0.0):
	var key=family(bullet)
	canvas=AttackShaders.route(canvas,key,not bool(bullet.get("friendly",true)))
	var at:Vector2=canvas.world(bullet.position)
	var heading=angle(bullet)
	var hostile=not bool(bullet.get("friendly",true))
	var size:Vector2=SIZES.get(key,Vector2(22,13))
	if key=="sonic" and not hostile:
		CombatArt.stamp(canvas,"sonic_wave",at,size*zoom,heading+PI)
		CombatArt.flush_ordered(canvas)
		return
	size*=zoom*clampf(float(bullet.get("radius",4.0))/4.0,1.0,2.0)
	if hostile:
		var cue=hostile_draw_cue(bullet,key,zoom) if use_hostile_draw_cues else hostile_geometry(bullet,zoom)
		size=cue.size
		var visual_id=int(bullet.get("projectile_trail",{}).get("visual_id",0))
		if canvas is AttackShaders.Painter and canvas.owner_layer!=null and canvas.owner_layer.paint_retained_projectile(canvas,visual_id,cue,at,heading,paint_hostile_cue):return
		if canvas is AttackShaders.Painter and canvas.owner_layer!=null and canvas.owner_layer.use_flight_batch and canvas.owner_layer.batch_flights_this_frame:canvas.owner_layer.flight_batch.interrupt(canvas)
		paint_hostile_cue(canvas,at,heading,cue)
		return
	if not hostile:
		var kind=Viscous.family(bullet,key)
		var wet_size=size*wet_pose(bullet,kind,time)
		# Closed body-only art deforms on the velocity axis. Flight trails are
		# separate world-space strips owned by projectile_trails.gd.
		if not kind.is_empty() and Viscous.stamp(canvas,kind,at,wet_size,heading):return
		if key in Viscous.SPECIAL_BODY_KEYS and Viscous.stamp(canvas,key,at,size,heading):return
	var source=texture(key)
	canvas.draw_set_transform(at,heading)
	if source!=null:
		var native_size=source.get_size()
		var fit=minf(size.x/native_size.x,size.y/native_size.y)
		var extent=native_size*fit
		canvas.draw_texture_rect(source,Rect2(-extent/2,extent),false,Color("ff9aa9") if hostile else Color.WHITE)
	else:
		CombatArt.stamp(canvas,"hostile" if hostile else "streak",Vector2.ZERO,size,0,Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO)

static func flight_stamp(bullet:Dictionary,zoom:float,time:float)->Dictionary:
	if not bool(bullet.get("friendly",true)):return {}
	var key=family(bullet)
	if key=="sonic":
		return {"source":CombatArt.texture("sonic_wave"),"size":SIZES.sonic*zoom,"heading":angle(bullet)+PI}
	var size:Vector2=SIZES.get(key,Vector2(22,13))*zoom*clampf(float(bullet.get("radius",4.0))/4.0,1.0,2.0)
	var kind=Viscous.family(bullet,key)
	var source:Texture2D
	if not kind.is_empty():
		source=Viscous.texture(kind)
		if source==null:return {}
		size*=wet_pose(bullet,kind,time)
	if source==null and key in Viscous.SPECIAL_BODY_KEYS:source=Viscous.texture(key)
	if source==null:
		source=texture(key)
		if source!=null:
			var native_size=source.get_size();size=native_size*minf(size.x/native_size.x,size.y/native_size.y)
	if not source is AtlasTexture or source.margin!=Rect2():return {}
	return {"source":source,"size":size,"heading":angle(bullet)}

static func wet_pose(bullet:Dictionary,kind:String,time:float)->Vector2:
	var pose=Viscous.pose(bullet,kind,time)
	var speed=Vector2(bullet.get("velocity",Vector2.ZERO)).length()
	# Smooth speed response has no start/stop threshold or state to reset.
	# High-speed mucus forms a narrow jet; eggs and larvae retain their anatomy.
	var strain=speed/(speed+320.0)
	if kind=="mucus":return pose*Vector2(1.0+strain*0.88,1.0-strain*0.31)
	if kind=="egg":return pose*Vector2(1.0+strain*0.20,1.0-strain*0.10)
	if kind=="larva":return pose*Vector2(1.0+strain*0.15,1.0-strain*0.07)
	return pose

static func hostile_draw_cue(bullet:Dictionary,key:String,zoom:float)->Dictionary:
	# Bodies consume only size; real curved flight trails own direction/length.
	# Cache by exact inputs, never quantize a zoom or a growing radius.
	var scale_factor=1.0 if key=="sonic" else clampf(float(bullet.get("radius",4))/4.0,1,2)
	var cached=hostile_draw_cues.get(key)
	if cached!=null and cached.zoom==zoom and cached.scale==scale_factor:return cached.cue
	var native:Vector2=SIZES.get(key,Vector2(22,13))
	var cue={"size":(native*zoom*scale_factor).max(Vector2(22,14))}
	cue.make_read_only()
	hostile_draw_cues[key]={"zoom":zoom,"scale":scale_factor,"cue":cue}
	return cue

static func hostile_geometry(bullet:Dictionary,zoom:float)->Dictionary:
	var key:=family(bullet)
	var native:Vector2=SIZES.get(key,Vector2(22,13))
	var scale_factor=1.0 if key=="sonic" else clampf(float(bullet.get("radius",4))/4.0,1,2)
	# A legibility floor survives camera zoom-out; it never changes collision size.
	var size=(native*zoom*scale_factor).max(Vector2(22,14))
	var speed=Vector2(bullet.get("velocity",Vector2.ZERO)).length()
	var travelled=Vector2(bullet.position).distance_to(bullet.get("origin",bullet.get("previous",bullet.position)))
	return {"size":size,"tail":minf(clampf(speed*zoom*0.035,14,34),travelled*zoom),"axis":Vector2.from_angle(angle(bullet))}

static func paint_hostile_cue(canvas,at:Vector2,heading:float,cue:Dictionary):
	# The sprite vertices below are already in canvas coordinates. A previous
	# trail/body may have left a local transform on a reused Painter.
	canvas.draw_set_transform(Vector2.ZERO)
	CombatArt.stamp(canvas,"hostile",at,Vector2(cue.size)*Vector2(1.15,1.20),heading)

static func hostile_shell(size:Vector2)->Dictionary:
	if hostile_shells.has(size):return hostile_shells[size]
	if unit_shell.is_empty():
		var anchors=PackedVector2Array([Vector2(.57,0),Vector2(.19,-.49),Vector2(-.32,-.42),Vector2(-.52,0),Vector2(-.32,.42),Vector2(.19,.49)])
		for i in anchors.size():
			for step in 4:
				unit_shell.append(anchors[i].cubic_interpolate(anchors[(i+1)%6],anchors[(i+5)%6],anchors[(i+2)%6],step/4.0))
	var shell=PackedVector2Array();shell.resize(unit_shell.size())
	for i in unit_shell.size():shell[i]=unit_shell[i]*size
	var border=shell.duplicate();border.append(shell[0])
	var membrane=PackedVector2Array();membrane.resize(shell.size())
	for i in shell.size():membrane[i]=shell[i]*.77
	var result={"shell":shell,"border":border,"membrane":membrane}
	if hostile_shells.size()>=MAX_SHELL_CACHE:hostile_shells.clear()
	hostile_shells[size]=result
	return result
