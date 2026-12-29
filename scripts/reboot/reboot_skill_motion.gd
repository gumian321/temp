extends RefCounted
## 地裂、火流和粒子分层绘制。每个实例对应一个发射源，全部使用战斗时钟。
const Cels := preload("res://scripts/reboot/reboot_frames.gd")
const Folio := preload("res://scripts/reboot/reboot_folio.gd")
const FIRE := preload("res://shaders/reboot_fire.gdshader")
const FISSURE := preload("res://shaders/reboot_fissure.gdshader")
const SLATE := preload("res://assets/reboot/folio/ink_fissures.png")
const PILLAR_ECHO := 0.36
const CHIPS := [
	Rect2(29,1044,192,156), Rect2(274,1034,101,177), Rect2(433,1038,160,164),
	Rect2(668,1023,103,185), Rect2(830,1067,182,118), Rect2(1065,1042,163,163),
]
const MOTES := preload("res://shaders/reboot_motes.gdshader")
const PARTICLES := 32
enum Mode { SPRAY, ERUPT, JET, WHIRL, PEARL, TRAIL, BLAST, POOL, CUT, ARC, ORBIT, PRISM, PIN, CHOIR }
const ORANGE := Color("#ff8620")
const SUN := Color("#ffb528")
const CORAL := Color("#ff4854")
const VENOM := Color("#9cca35")
const JADE := Color("#5dfb99")
const WATER := Color("#6ae4ff")
const ICE := Color("#9afff8")
const LILAC := Color("#d29bff")
const GOLD := Color("#ffc047")

class Batch extends MultiMeshInstance2D:
	var count := 0
	var ink := ShaderMaterial.new()

	func _init(label: String, shader: Shader, mesh: Mesh, capacity: int):
		name = label
		ink.shader = shader
		material = ink
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_2D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = mesh
		multimesh.instance_count = capacity
		multimesh.visible_instance_count = 0

	func put(pose: Transform2D, tint: Color, data: Color):
		if count >= multimesh.instance_count:
			return
		multimesh.set_instance_transform_2d(count, pose)
		multimesh.set_instance_color(count, tint)
		multimesh.set_instance_custom_data(count, data)
		count += 1

	func finish(t: float):
		multimesh.visible_instance_count = count
		if count > 0:
			ink.set_shader_parameter("seconds", t)

var fissures: Batch
var fire: Batch
var motes: Batch
var crowded := 0.0
var bounds: Rect2

func _init():
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	fissures = Batch.new("Fissures", FISSURE, quad, 96)
	fissures.texture = SLATE
	fissures.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fire = Batch.new("FlameStreams", FIRE, quad, 96)
	fire.ink.set_shader_parameter("cels", Cels.CLIPS[Cels.FIRE].sheet)
	fire.ink.set_shader_parameter("strips", Cels.fire_regions())
	motes = Batch.new("SkillParticles", MOTES, _particle_mesh(), 180)
	motes.ink.set_shader_parameter("flecks", Folio.TRIM)
	motes.ink.set_shader_parameter("samples", _boxes(["stroke", "droplet", "splinter", "coal"]))

static func _boxes(names: Array) -> PackedVector4Array:
	var strips := PackedVector4Array()
	for key in names:
		var src: Rect2 = Folio.REGIONS[key]
		strips.append(Vector4(src.position.x, src.position.y, src.size.x, src.size.y))
	return strips

# 每一小片的 x 保存粒子序号，UV 保存四个角。顶点着色器根据序号分配速度、形状和寿命。
static func _particle_mesh() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in PARTICLES:
		for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			vertices.append(Vector2(i,0))
			uv.append(corner)
		for k in [0,1,2,0,2,3]:
			indices.append(i * 4 + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.custom_aabb = AABB(Vector3(-1536,-1536,-1), Vector3(3072,3072,2))
	return result

func _emit(mode: Mode, evo: bool, pos: Vector2, angle: float, span: float, width: float, phase: float, tint: Color, alpha := 1.0):
	if alpha < 0.025:
		return
	var data := Color((int(mode)*2+int(evo))/32.0, span/1536.0, width/512.0, phase)
	motes.put(Transform2D(angle, pos), Color(tint, alpha * (1.0 - 0.52*crowded)), data)

static func _fault_angle(p: Vector2) -> float:
	return (Cels.phase(p) - 0.5) * 1.26

static func _pulse_time(f: Dictionary, age: float) -> float:
	return age - f.delay - (PILLAR_ECHO if f.triggered == 2 else 0.0)

# 裂口朝两端蔓延，到喷发时才完全张开。余火在岩层消失前先冷却。
static func fissure_state(f: Dictionary, age: float) -> Vector4:
	var ready := clampf(age / f.delay, 0.0, 1.0)
	var elapsed: float = age - f.delay
	var pulse := _pulse_time(f, age)
	var split := 0.21 + 0.79 * smoothstep(0.0, 0.94, ready)
	var opened := 0.16 + 0.31 * ready + 0.53 * smoothstep(-0.035, 0.045, elapsed)
	var heat := 0.24 + 0.58 * ready + 0.18 * smoothstep(0.0, 0.05, pulse)
	heat *= 1.0 - 0.92 * smoothstep(0.13, 0.43, pulse)
	return Vector4(split, opened, heat, smoothstep(0.0, 0.14, f.life))

# 同一目标的连发只掀开一处岩层。取各次喷发的最大值，避免后来的预兆盖住岩浆。
func _collect_fissure(sites: Dictionary, f: Dictionary, age: float):
	var p: Vector2 = f.pos
	if not bounds.grow(f.radius).has_point(p):
		return
	var state := fissure_state(f, age)
	if sites.has(p):
		var site: Dictionary = sites[p]
		site.state = state.max(site.state)
		site.radius = maxf(site.radius, f.radius)
		site.evo = site.evo or f.evo
	else:
		sites[p] = {"state": state, "radius": f.radius, "evo": f.evo}

func _paint_fissures(sites: Dictionary, opacity: float):
	for p: Vector2 in sites:
		var site: Dictionary = sites[p]
		var span: Vector2 = Vector2(2.23, 1.15 if site.evo else 0.96) * site.radius
		if hash(p) & 1:
			span.x = -span.x
		var pose := Transform2D(_fault_angle(p), span, 0.0, p)
		var s: Vector4 = site.state
		fissures.put(pose, Color(float(site.evo), 0.0, 0.0, opacity), Color(s.x, s.y, s.z, s.w))

# 石片起点沿断面分布，水平抛出后在屏幕竖直方向受重力，二次喷发换一组碎石。
static func draw_slate(c: CanvasItem, f: Dictionary, age: float, alpha: float):
	var echo: bool = f.triggered == 2
	var t := _pulse_time(f, age)
	if t < -0.08 or t >= 0.41:
		return
	var axis := Vector2.from_angle(_fault_angle(f.pos))
	var variant := Cels.phase(f.pos) + (0.37 if echo else 0.0)
	var r: float = f.radius
	for i in (6 if f.evo else 4):
		var side := 1.0 if i % 2 else -1.0
		var n := fposmod(variant + i * 0.618, 1.0)
		var u := maxf(0.0, (t - n * 0.032) / (0.23 + n * 0.13))
		if u >= 1.0:
			continue
		var foot: Vector2 = f.pos + axis * side * r * (0.17 + 0.32 * n + u * (0.80 - 0.24 * n))
		var pos := foot + Vector2.UP * r * (1.48 + 1.49 * n) * u * (1.0 - u)
		var src: Rect2 = CHIPS[(i + int(variant * 6.0)) % CHIPS.size()]
		var size := src.size * (r * (0.09 + 0.11 * n) / maxf(src.size.x, src.size.y))
		var fade := alpha * smoothstep(-0.08, -0.01, t) * (1.0 - smoothstep(0.86, 1.0, u))
		var rect := Rect2(-size * 0.5, size)
		c.draw_set_transform(foot + Vector2(0, 2), 0.0, Vector2(1.10, 0.43))
		c.draw_texture_rect_region(SLATE, rect, src, Color(0, 0, 0, fade * 0.54))
		c.draw_set_transform(pos, side * (n + u * (2.1 + 2.9 * n)))
		c.draw_texture_rect_region(SLATE, rect, src, Color(0.93, 0.78, 0.63, fade))
	c.draw_set_transform(Vector2.ZERO)

func _plume(f: Dictionary, age: float, opacity: float):
	var vertical: bool = f.kind == "pillar"
	var evo: bool = f.evo
	var axis: Vector2
	var length: float
	var height: float
	var phase: float
	var alpha := opacity
	if vertical:
		if age < f.delay:
			return
		var echo: bool = f.triggered == 2
		var duration: float = f.max_life - f.delay
		if evo and f.zone != "active":
			duration = duration - PILLAR_ECHO if echo else PILLAR_ECHO
		phase = clampf(_pulse_time(f, age) / maxf(0.01, duration), 0.0, 1.0)
		var growth := (0.12 + 0.88*smoothstep(0.0,0.24,phase)) * (1.0 - 0.93*smoothstep(0.36,1.0,phase))
		axis = Vector2.UP
		length = f.radius * (3.02 if echo else (2.22 if evo else 1.38)) * growth
		# 火舌收回时同步收窄根部，留出炭化的裂口。
		height = f.radius * (1.28 if evo else 0.94) * sqrt(growth)
		alpha *= (0.98 if evo else 0.86) * (1.0 - smoothstep(0.60, 0.90, phase))
		_emit(Mode.ERUPT, evo, f.pos, 0, f.radius*(2.66 if evo else 1.46),f.radius,phase,SUN if evo else ORANGE,opacity)
	else:
		axis = Vector2.from_angle(f.sweep)
		length = f.span
		height = tan(f.width) * length
		phase = age / f.max_life
		alpha *= (0.95 if evo else 0.82) * smoothstep(0.0,0.115,f.life)
		_emit(Mode.SPRAY,evo,f.pos,f.sweep,length,height,phase,SUN if evo else ORANGE,alpha)
	if length < 1.0 or alpha < 0.01:
		return
	var id := int(vertical)*2+int(evo)
	var seed_value := fposmod(f.pos.x*0.032 + f.pos.y*0.08,1.0) if vertical else fposmod(f.angle,TAU)/TAU
	var offset := minf(height*0.16, length*0.18) if vertical else 0.0
	var pose := Transform2D(axis * length, axis.orthogonal() * (2.0*height), f.pos + axis * (length*0.5-offset))
	fire.put(pose, Color(Color.WHITE, alpha), Color(id/4.0,0.0,phase,seed_value))

func sync(run, view: Rect2, fx):
	fissures.count = 0
	fire.count = 0
	motes.count = 0
	crowded = fx.crowding
	bounds = view.grow(130.0)
	var w = run.weapons
	var fields: Array = w.elements.fields
	var opacity := (1.0 - smoothstep(4,18,fields.size()) * 0.36) * (1.0 - 0.21 * crowded)
	var sites := {}
	for f: Dictionary in fields:
		var age: float = f.max_life - f.life
		var fade := smoothstep(0.0,0.14,f.life)*opacity
		match f.kind:
			"flame","pillar":
				if f.kind == "pillar":
					_collect_fissure(sites, f, age)
				_plume(f,age,opacity)
			"jet": _emit(Mode.JET,f.evo,f.pos,Vector2(f.axis).angle(),f.span,f.width,age/f.max_life,ICE if f.evo else WATER,fade)
			"vortex": _emit(Mode.WHIRL,f.evo,f.pos,0,f.radius,0,age/f.max_life,ICE if f.evo else WATER,fade)
			"bubble":
				var p: Vector2 = f.pos - Vector2(0,fx.lift(f.target,run.elapsed))
				_emit(Mode.PEARL,f.evo,p,0,f.size,0,age/f.max_life,LILAC if f.evo else WATER,fade)
	_paint_fissures(sites, opacity)
	fissures.finish(run.elapsed)
	fire.finish(run.elapsed)
	_impacts(w)
	_electric(run.centipede, w.beams)
	_deployed(w, fx)
	_trails(w.projectiles)
	motes.finish(run.elapsed)

# Trails share one particle shader but vary their length, spread and colour.
const TRAILS := {
	"lance":[46.0, 7.0, ORANGE], "lance_e":[108.0, 13.0, CORAL],
	"saw":[59.0, 23.0, ORANGE], "saw_e":[107.0, 40.0, SUN],
	"dart":[33.0, 7.0, VENOM], "dart_e":[69.0, 18.0, JADE],
	"pod":[36.0, 13.0, VENOM], "pod_e":[74.0, 26.0, Color("#e688ff")],
	"wasp":[41.0, 9.0, GOLD], "wasp_e":[83.0, 18.0, SUN],
	"quill":[42.0, 14.0, LILAC],
	"fireball":[74.0, 19.0, ORANGE], "fireball_e":[131.0, 38.0, SUN],
}
const IMPACTS := {
	"flare":ORANGE, "flare_e":SUN, "crown":GOLD, "bloom":LILAC,
	"splash":JADE, "thunder":ICE, "nova":LILAC, "shock":WATER,
	"foam":ICE, "combust":ORANGE, "molten":SUN, "magnetic":LILAC,
}

func _trails(shots: Array):
	for p: Dictionary in shots:
		if motes.count >= motes.multimesh.instance_count:
			break
		if not bounds.has_point(p.pos) or not TRAILS.has(p.art):
			continue
		var art: String = p.art
		var data: Array = TRAILS[art]
		var evo: bool = art.ends_with("_e") or p.get("evolved",false)
		var angle := Vector2(p.vel).angle()
		var scale := 1.0
		if p.kind == "fireball" and p.split == 0:
			scale = 0.51
		if art == "quill" and evo:
			scale = 1.65
		_emit(Mode.TRAIL,evo,p.pos,angle,data[0]*scale,data[1]*scale,fposmod(angle,TAU)/TAU,data[2],0.97 if evo else 0.74)

func _impacts(w):
	var cells := {}
	for b: Dictionary in w.bursts:
		if not IMPACTS.has(b.get("art","")) or not bounds.has_point(b.pos):
			continue
		var cell := Vector2i((Vector2(b.pos)/lerpf(46.0,82.0,crowded)).round())
		if cells.has(cell):
			continue
		cells[cell] = true
		var evo: bool = b.get("evolved", false) or b.art in ["flare_e","thunder","bloom"]
		var progress := 1.0 - float(b.life)/float(b.max_life)
		var angle := fposmod(b.pos.x*0.17 + b.pos.y*0.24,TAU)
		var alpha := 0.48 if b.art in ["crown","thunder"] else 0.90
		_emit(Mode.BLAST,evo,b.pos,angle,b.radius,0,progress,IMPACTS[b.art],alpha)
	for sl: Dictionary in w.slash_arcs:
		var evo: bool = sl.art == "cleave_e"
		_emit(Mode.CUT,evo,sl.pos,sl.angle,sl.radius,sl.arc*0.5,1.0-sl.life/sl.max_life,CORAL if evo else GOLD)

func _electric(cent, beams: Array):
	for seg: Dictionary in cent.segments:
		if seg.has("orb_positions"):
			var boosted: bool = seg.evolved != ""
			for p: Vector2 in seg.orb_positions:
				_emit(Mode.ORBIT,boosted,p,0,24 if boosted else 16,0,0,LILAC if boosted else WATER)
	var count := 0
	for beam: Dictionary in beams:
		var evo: bool = beam.art.ends_with("_e")
		var prism := beam.has("width")
		if beam.get("split",false):
			continue
		var pts: Array = beam.pts
		var progress := 1.0 - float(beam.life)/float(beam.max_life)
		for i in pts.size()-1:
			if count >= 22:
				return
			var dir: Vector2 = Vector2(pts[i+1])-Vector2(pts[i])
			if prism:
				_emit(Mode.PRISM,evo,pts[i],dir.angle(),dir.length(),beam.width*2.4,progress,LILAC if evo else ICE)
			else:
				_emit(Mode.ARC,evo,pts[i],dir.angle(),dir.length(),22.0,progress,ICE,0.60)
			count += 1

func _deployed(w, fx):
	for pool: Dictionary in fx.visible_pools:
		var evo: bool = fx._evolved_pool(pool)
		var seed_value := fposmod(pool.pos.x*0.371 + pool.pos.y*0.122,1.0)
		_emit(Mode.POOL,evo,pool.pos,0,pool.radius,0,seed_value,JADE if evo else VENOM,smoothstep(0.0,0.45,pool.life))
	for pin: Dictionary in w.pins:
		if pin.landed and bounds.has_point(pin.pos):
			_emit(Mode.PIN,pin.evolved,pin.pos,0,21.0,76.0,0,GOLD,smoothstep(0.0,0.23,pin.stay))
	for post: Dictionary in w.sentries:
		if bounds.has_point(post.pos):
			_emit(Mode.CHOIR,post.art=="choir_e",post.pos,0,43.0,87.0,0,LILAC,smoothstep(0.0,0.26,post.life))
