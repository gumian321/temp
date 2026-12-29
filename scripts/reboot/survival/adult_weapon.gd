extends RefCounted
## 完全变态只在锻成时定型。同一组材料换序，造型、招式和伤害不变。
## 第一因子决定骨架与动作，第二因子决定活动翼片和命中特性，种差改变比例。
const Data = preload("res://scripts/reboot/survival/survival_evo_data.gd")
const Forms = Data.Forms
enum { SPIDER, MANTIS, TORTOISE, DRAGON, CANNON, ABYSS, WHEEL, MOTHER, MOTH, MIRROR,
	HARPOON, SCYTHE, POD, LANCE, SHIELD, EEL }
const FAMILY := ["回潮锚","斩岳镰","孵火莲","鸣晶枪","覆鳞盾","食髓鳗"]
const PREFIX := [
	["澜牙","沉渊","涡心","卷浪","逆流","缚魂"],
	["裂牙","铁脊","刃翅","剔骨","赤钢","裂壳"],
	["瘴心","烬壳","焚花","孢云","熔蜡","蚀骨"],
	["雷纹","极光","弧闪","虹鳞","紫电","烁晶"],
	["雪脊","霜翅","寒晶","冰魄","冻甲","冬鳞"],
	["血瞳","猩红","蠕心","沸髓","赤斑","寄魂"]]
const FINISH := ["逆潮归葬","裂岳回锋","千蕊连葬","长虹贯日","极冬推城","饕餮夜行"]
const EXTRA := ["","牵引","切甲","灼烧","跳电","凝霜","汲血"]
const ACTION := [
	"蛛足张网，蛛腹甩出后落雷回砸","镰臂探出钩回，双刃交错斩首",
	"玄甲向外撑开，挡弹后扇射冰棘","足爪沿直线连踏三次，末击翻起骨脊",
	"炮膛后坐，熔弹抛射后分裂引爆","巨颚潜入虫群，聚拢后连续吞咬",
	"轮刃离轴回旋，在远端绞杀后折返","腹囊收缩，吐出缝针穿行并孵虫",
	"双翼展振，循弧线掠过并引爆墨痕","折镜聚合成角，前刺后向两侧折光",
	"锚爪射出张开，回收时拖拽沿线猎物","长柄扬起，月刃横扫整片扇面",
	"花萼张开，抛出火种在落点连爆","晶片收拢，蓄能后沿枪尖贯穿",
	"鳞片层层翻起，向前推开虫群并碎冰","伸颈扑咬，合颚抽取生命"]
const REACH := [314,374,244,436,446,375,392,424,415,505,405,292,455,509,300,365]
const SOUNDS := ["arc","cleave","coil","rock","fireball","pin","blade","pin","jet","laser","pin","cleave","fireball","laser","coil","cleave"]
var root: int
var secret: int
var kind: int
var title: String
var ult: String
var tint: Color
var main: int
var nerve: int
var variant: int
var span: float
var breadth: float
var rake: float
var reach: float
var excess:=0
var strength:=1.0
var damage_scale:=1.0
var size:=1.0

func _init(seq: Array):
	root=seq[0]
	secret=Data.secret(seq)
	var parts:=seq.duplicate()
	parts.sort()
	var votes:=[0,0,0,0,0,0,0]
	for id in parts:
		votes[Data.MAIN[id]]+=3
		votes[Data.SUB[id]]+=1
	# 同分时沿材料自身的因子顺序破平局，避免总是偏向编号小的因子。
	var order: Array=[]
	for id in parts:
		for tag in [Data.MAIN[id],Data.SUB[id]]:
			if tag not in order: order.append(tag)
	main=_dominant(order,votes)
	order.erase(main)
	nerve=_dominant(order,votes)
	if secret>=0:
		kind=secret
		title=Forms.NAMES[kind]
		ult=Data.ULT[kind]
		tint=Forms.COLORS[kind]
		span=1.0
		breadth=1.0
		rake=0.0
	else:
		# 组合数编号 C(a,1)+C(b,2)+C(c,3) 恰好覆盖 0..4059。
		# 3989 与 6×11×9×11 互素，打散相邻配方后仍能让四项造型参数唯一。
		var a: int=parts[0]-1
		var b: int=parts[1]-1
		var c: int=parts[2]-1
		var index:=a+b*(b-1)/2+c*(c-1)*(c-2)/6
		var key:=(index*3989+1)%(6*11*9*11)
		variant=key%6
		span=0.89+0.022*(key/6%11)
		breadth=0.84+0.04*(key/66%9)
		rake=0.033*(key/594-5)
		kind=HARPOON+main-1
		title=PREFIX[nerve-1][variant]+FAMILY[main-1]
		ult=FINISH[main-1]
		tint=Data.HUE[nerve].lerp(Data.HUE[main],0.26)
	reach=REACH[kind]*span

static func _dominant(order: Array,votes: Array) -> int:
	var best: int=order[0]
	for tag in order:
		if votes[tag]>votes[best]: best=tag
	return best

func refresh(gear,seq: Array):
	excess=0
	strength=0.0
	size=0.0
	for n in seq:
		excess+=maxi(0,gear.grade[n]-6)
		strength+=gear.attack_scale[n]
		size+=gear.size_scale[n]
	strength/=3.0
	size=clampf(size/(3.0*1.18*Data.base_size(6)),1.0,1.38)

func description() -> String:
	if secret>=0: return ACTION[kind]+"。常驻 · "+Data.DOMAIN[secret]
	return ACTION[kind]+"。附带"+EXTRA[nerve]

# 试装覆盖六个骨架，包含设计对照用的尾锤、双梭和骨弦弩。
static func sample(n: int) -> Array:
	if n==5: return [7,19]
	var a: int=Data.NEXT[n]
	var b:=1+posmod(n+10,30)
	while b==a or b==n or Data.secret([n,a,b])>=0: b=1+b%30
	return [a,b]
