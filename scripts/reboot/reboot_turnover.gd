extends RefCounted
## 俯视下绕头尾轴翻身。局部 x 向前、y 向侧、z 向背，长度以躯干长为单位。
## 普通虫和猎物共用投影、腹节和收腿时序，不改变活体的碰撞、击杀或战利品。
const PLATES = preload("res://assets/reboot/ventral.svg")
const STERNITE := 0
const CHEST := 1
const FACE := 2
const RIDGE := 3
const FEMUR := 4
const SHIN := 5
const HOOK := 6
const PALP := 7
const FINGER := 8
const MASK := 9
const FEELER := 10
const TIP := 11
const SPIDER := 12
const WING_CASE := 13
const WAIST := 14
const COLLAR := 15
var abdomen := STERNITE
var pigment := Color.WHITE

var side: float
var girth: float
var length: float
var ribs: int
var u := 0.0
var roll := 0.0
var c := 1.0
var s := 0.0
var toss := 0.0
var lift := 0.0
var flinch := 0.0
var fade := 1.0
var impact := 0.0
var belly := 0.0
var turn := 0.0
var twitch := 0.0

func _init(direction:float, breadth:=0.43, size:=1.0, count:=5):
	side=direction
	girth=breadth
	length=size
	ribs=count

func pose(age:float):
	u=clampf(age,0.0,1.0)
	# 一侧足先失支，压壳，蹬地。落背后只反弹一次，留出静止的腹面。
	var rise := clampf((u-0.042)/0.346,0.0,1.0)
	var rebound := clampf((u-0.388)/0.136,0.0,1.0)
	flinch = smoothstep(0,0.043,u)*(1.0-smoothstep(0.043,0.17,u))
	impact = sin(rebound*PI) if rebound<1.0 else 0.0
	toss = 1.0-(1.0-clampf(u/0.41,0.0,1.0))**2
	lift = 4.0*rise*(1.0-rise)+0.18*impact
	roll = side*(PI*smoothstep(0.0,1.0,rise)-0.148*flinch+0.228*impact)
	c = cos(roll)
	s = sin(roll)
	turn = side*(0.235*toss+0.14*lift-0.067*impact)
	belly = 1.0-smoothstep(-0.75,0.18,c)
	twitch = smoothstep(0.36,0.427,u)*(1.0-smoothstep(0.46,0.695,u))
	fade = 1.0-smoothstep(0.706,1.0,u)

static func tile(g:CanvasItem, mat:Transform2D, id:int, p:Vector2, dim:Vector2, a:float, color:Color, pivot:=Vector2(0.5,0.5)):
	if color.a<0.005 or absf(dim.y)<0.001: return
	var box := Rect2(Vector2(id%4,id>>2)*256.0,Vector2.ONE*256.0)
	var size := dim.abs()
	g.draw_set_transform_matrix(mat*Transform2D(a,dim.sign(),0.0,p))
	g.draw_texture_rect_region(PLATES,Rect2(-pivot*size,size),box,color)

static func link(g:CanvasItem, mat:Transform2D, id:int, a:Vector2, b:Vector2, thickness:float, col:Color):
	var span := b-a
	if span.length_squared()<0.00001: return
	tile(g,mat,id,a,Vector2(span.length()*1.23,thickness),span.angle(),col,Vector2(0.094,0.5))

func project(xy:Vector2,z:float) -> Vector2:
	return Vector2(xy.x,xy.y*c-z*s)

func above(flank:float) -> bool:
	return flank*s-0.23*c>0.0

# 近侧股节扫过壳缘，胫节迟半拍再收，腿尖在腹前松开两下。
# 同一帧的髋、膝、跗节分别投影，侧立时腹面和背面不会同时缩成一条线。
func leg(hip:Vector2,knee:Vector2,toe:Vector2,flank:float,f:float,order:int) -> PackedVector2Array:
	var delay := (0.035 if flank*side<0.0 else 0.0)+0.041*(0.5-f)
	var v := u-delay
	var reach := smoothstep(0.0,0.108,v)*(1.0-smoothstep(0.118,0.31,v))
	var fold := smoothstep(0.136,0.419,v)
	var close := smoothstep(0.198,0.456,v)
	var spasm := twitch*sin((v-0.43)*51.0+order*1.7+0.53*flank)
	var spread := (toe-hip).length()
	var axis := 1.0 if f>0.0 else -1.0
	var hip_x := hip.x*0.87
	if abdomen==SPIDER: hip_x=0.16+f*0.30
	var root := hip.lerp(Vector2(hip_x,flank*girth*0.306),fold)
	var knuckle := knee+Vector2(0.058*axis,0.075*flank)*reach
	var foot := toe+Vector2(0.091*axis,0.126*flank)*reach
	var bend := clampf(spread*0.46,0.124,0.228)
	if abdomen==SPIDER: bend=clampf(0.09+0.36*spread,0.231,0.347)
	# 膝向两端扇开，胫节折向腹板，末端跗钩再贴着腹面向尾侧蜷曲。
	var sweep := (1.49*f+0.075*flank)*bend
	var arch := bend*(0.86-0.46*absf(f))+0.052*spasm
	var curl := 0.118 if abdomen==SPIDER else (0.044 if ribs>=8 else 0.098)
	knuckle = knuckle.lerp(root+Vector2(sweep,flank*arch),fold)
	foot = foot.lerp(root+Vector2(-curl+0.033*spasm,flank*(-0.019+0.058*spasm)),close)
	# 背甲过侧缘时，蹬空的腿转到轮廓外。两侧错开，足尖比膝多伸一截。
	var kick := smoothstep(0.043,0.166,v)*(1.0-smoothstep(0.223,0.38,v))
	var reach_z := kick*clampf(spread,0.25,0.55)*(0.81+0.23*flank*side+0.15*f)
	var h := project(root,-girth*0.255)
	var k := project(knuckle,-0.064-0.33*reach_z-fold*(0.111+0.19*spread))
	var tip := project(foot,-0.124-0.72*reach_z-close*(0.13+0.34*spread)+0.081*spasm)
	var claw := tip+(tip-k).normalized().rotated(flank*(1.06*close-0.32))*(0.067+0.031*close)
	return PackedVector2Array([h,k,tip,claw])

func shell(g:CanvasItem, mat:Transform2D, col:Color):
	if u<0.001 or (c>0.99 and s*side<0.0): return
	var edge := smoothstep(0.09,0.75,absf(s))
	var tone := Color(col,col.a*maxf(edge,belly))
	if tone.a<0.005: return
	var light := tone.lerp(Color(0.63,0.50,0.42,tone.a),0.33*(1.0-belly))
	var span := 0.605*length/ribs
	var front := length*0.094
	var height := girth*(0.59+0.41*absf(c))
	var seam := s*girth*0.235
	# 侧面保留有厚度的暗色边甲。腹甲从相反的一边卷上来。
	var hide := Color(pigment*tone,tone.a)
	if abdomen==WING_CASE:
		tile(g,mat,WING_CASE,Vector2(-0.20*length,-seam*0.33),Vector2(0.76*length,height*1.32),0,hide)
	if abdomen in [SPIDER,WAIST]:
		var bulb:=Vector2(-0.244*length,seam*0.76)
		var span_y:=height*(1.17 if abdomen==SPIDER else 1.0)
		if edge>0.0:
			tile(g,mat,RIDGE,bulb,Vector2(length*0.67,span_y),0,Color(tone,tone.a*edge))
		if belly>0.0:
			tile(g,mat,abdomen,bulb,Vector2(length*0.695,span_y),0,Color(light.lerp(hide,0.33),light.a*belly))
	else:
		_bands(g,mat,front,span,height,edge,seam,light,tone)
	var chest := Vector2(length*0.169,0)
	var head := Vector2(length*(0.376-0.046*belly),-side*0.036*twitch)
	if edge>0:
		tile(g,mat,RIDGE,chest,Vector2(length*0.40,height),0,Color(tone,tone.a*edge))
		tile(g,mat,RIDGE,head,Vector2(length*0.26,height*0.75),0,Color(tone,tone.a*edge))
	if belly>0:
		var ventral := Color(light,light.a*belly)
		var plate:=COLLAR if abdomen==WING_CASE else CHEST
		tile(g,mat,plate,chest+Vector2(0,seam),Vector2(length*0.378,height*1.055),0,ventral)
		tile(g,mat,FACE,head+Vector2(0,seam),Vector2(length*0.30,height*0.78),-0.085*side*belly,ventral)
		for flank:float in [-1.0,1.0]:
			var base := head+Vector2(0.054,seam+flank*height*0.146)
			var tilt := flank*(0.49+0.61*belly+0.165*spasm_at(flank))
			if abdomen==SPIDER:
				tile(g,mat,HOOK,base,Vector2(0.141,-flank*0.10),tilt*0.36,ventral,Vector2(0.1,0.5))
			else:
				tile(g,mat,FEELER,base,Vector2(0.206,flank*0.105),tilt,ventral,Vector2(0.1,0.5))
	g.draw_set_transform_matrix(mat)

func _bands(g:CanvasItem,mat:Transform2D,front:float,span:float,height:float,edge:float,seam:float,light:Color,tone:Color):
	for j in range(ribs,-1,-1):
		var f := float(j)/ribs
		var breadth := height*(1.0-0.52*f*f+0.074*sin(f*PI))
		var p := Vector2(front-span*j,seam*f*0.42)
		if edge>0.0 or j==0:
			tile(g,mat,RIDGE,p,Vector2(1.92*span,breadth),0,Color(tone,tone.a*(1.0 if not j else edge)))
		if belly>0:
			tile(g,mat,TIP if j==ribs else STERNITE,p+Vector2(0,seam),Vector2(1.64*span,breadth*(0.69+0.41*belly)),0,Color(light,light.a*belly))

func spasm_at(flank:float) -> float:
	return twitch*sin(55.0*u+flank)
