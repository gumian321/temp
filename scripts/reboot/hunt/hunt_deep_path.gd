extends RefCounted
## 深层十猎的命中、敌方预警、指针预览和笔触沿同一条轨迹。参数 u 是一段动作的进度。
const STEP := 0.245
const SHEAR_OPEN := 0.19
const SHEAR_CLOSE := 0.345
const THROW := 0.24
const POLE := 0.26
const FLIP := 0.55
const INK_START := 0.105
const INK_END := 0.55
const FIRE := 0.14
const PEAK := 0.42
const BURST := 0.70
const COVER := 0.15
const DROP := 1.05
const STITCH := 0.135
const BITE_AT := 0.52

static func landing(p: Vector2, q: Vector2, index: int) -> Vector2:
	return p.lerp(q,float(index+1)/3.0)

static func split_angle(age: float, manual: bool) -> float:
	var k:=1.0 if manual else 0.73
	return (0.96 if manual else 0.62)*smoothstep(0.0,SHEAR_OPEN*k,age)*(1.0-smoothstep(SHEAR_OPEN*k,SHEAR_CLOSE*k,age))

# 刃口在剪切段严格跟随战斗扇面。前半拍厚刃先支住，合轴后两刃交错走完余程。
static func scissor_arm(age: float,manual: bool,side: float) -> float:
	var k:=1.0 if manual else 0.73
	var phase:=age/k
	if phase<0: return 0.0
	if phase<SHEAR_OPEN:
		var delay:=0.052 if side<0 else 0.0
		var open_by:=SHEAR_OPEN if side<0 else 0.102
		return side*(0.96 if manual else 0.62)*smoothstep(delay,open_by,phase)
	var pass_by:=smoothstep(SHEAR_CLOSE,SHEAR_CLOSE+0.038,phase)
	var unwind:=smoothstep(SHEAR_CLOSE+0.071,SHEAR_CLOSE+0.156,phase)
	return side*(split_angle(age,manual)-(0.39 if side<0 else 0.20)*pass_by*(1.0-unwind))

static func leaf(p: Vector2, d: Vector2, length: float, u: float, side: float) -> Vector2:
	var a := PI*0.91*u
	return p+(d*(0.53+0.47*cos(a))+d.orthogonal()*side*0.77*sin(a))*length

static func pole(q: Vector2, d: Vector2, width: float, u: float, side: float) -> Vector2:
	return q+(d.orthogonal()*cos(u*PI)+d*0.65*sin(u*PI))*width*side

static func brush(p: Vector2, d: Vector2, length: float, u: float, reverse: bool, bend:=1.0) -> Vector2:
	var v := 1.0-u if reverse else u
	return p+d*v*length+d.orthogonal()*length*bend*(0.205 if reverse else -0.205)*sin(v*TAU)

static func cinder(q: Vector2, d: Vector2, i: int) -> Vector2:
	return q+d.rotated((i-2)*0.53)*(147.0+37.0*cos(i*PI))

# 六个弹扣按持续时间从中央向两侧唤起，与挡了几发无关。
# 六根伞肋各管一扇。两肋中间的来弹只选一根，不把形变摊给整片伞面。
static func rib_index(direction: Vector2, offset: Vector2) -> int:
	return clampi(floori((direction.angle_to(offset)+PI*0.5)*6.0/PI),0,5)

static func raise_quill(age: float, i: int) -> float:
	var t:=0.15+float([5,3,1,0,2,4][i])*0.113
	return smoothstep(t,t+0.137,age)*(1.0-smoothstep(DROP-0.075,DROP,age))

static func petal(d: Vector2, i: int) -> Vector2:
	return d.rotated(i*TAU/6)

static func arch(p: Vector2, q: Vector2, u: float, height: float) -> Vector2:
	return p.lerp(q,u)-Vector2(0,4.0*height*u*(1.0-u))
