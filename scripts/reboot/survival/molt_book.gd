extends RefCounted
## 三个位置分别对应一项器官动作。任意两件可先共生，第三件接上完整动作。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const TRIOS := [
	[5,7,9], [23,3,1], [26,14,6], [21,13,11], [28,8,16],
	[30,17,12], [15,24,4], [29,19,18], [27,22,25], [10,2,20]
]
const NAMES := ["雷狱蛛王","断首螳皇","霜棘玄甲","撼地龙足","熔巢重炮","噬髓深渊","磁暴绞轮","缝骨虫母","蚀墨灯蛾","千镜撞角"]
const FORMS := ["未成形","共生","蜕变","完全变态"]
const COLORS := [
	Color("#ffcf76"), Color("#e5ed8a"), Color("#8adaed"), Color("#ffa581"), Color("#ff915c"),
	Color("#f097af"), Color("#a5caff"), Color("#e0acff"), Color("#baeb82"), Color("#9feadf")
]
# 下标依次为前两件、首尾、后两件。名称要说清缺一件时仍然能做什么。
const PAIRS := [
	["缚星锤 · 收网重砸","落雷锤 · 砸地引雷","雷丝网 · 收网放电"],
	["钩镰剪 · 勾回剪杀","钳刃剪 · 锁住斩断","捕猎钳 · 回钩擒拿"],
	["霜羽伞 · 寒棘齐射","反刺盾 · 挡弹反击","冰盾翼 · 冰封消弹"],
	["鸣鼓足 · 踏出回声","犁地足 · 落脚起刺","裂土鼓 · 骨脊震波"],
	["流火炮 · 留下火路","孢子炮 · 二次炸裂","蜡孢囊 · 铺蜡埋雷"],
	["砂鲸口 · 流砂吞咬","饮血颚 · 张口吸髓","血砂斗 · 聚怪抽血"],
	["磁锯 · 牵引绞碎","风锯 · 回旋扫刃","磁刃扇 · 聚拢横切"],
	["缝骨弩 · 缚足横钉","育卵针 · 钉住孵虫","虫巢弩 · 破体放虫"],
	["毒墨帚 · 弧形蚀痕","引魂墨 · 引虫过墨","沫灯 · 聚虫入酸"],
	["耀光角 · 撞出棱光","幻光节 · 分身折射","双影角 · 交叉冲撞"]
]
const ACTIONS := [
	"丝网拖拢虫群，尾锤下砸，再沿网线放电", "拖钩收线，双钳锁住猎物，剪刃合拢处决",
	"展盾吞弹，霜翼冰封，伞棘扇射", "连踏地面，骨犁掀起尖刺，回音鼓再震一次",
	"炮弹越过蜡路，落地炸裂，孢雷跟着引爆", "流砂聚怪，渊喉吞噬残血，汲髓针回血",
	"双极吸住小虫，刀扇随锯轮往返绞杀", "缝针定住一排虫，弩钉横穿，幼虫追咬",
	"明灯引虫入墨，酸沫沿弧形墨痕腐蚀", "空蜕与撞角交叉突袭，撞点向外折射棱光"
]
const FINISH := [
	"雷电分叉，收网后追加第二记重锤", "双刃回剪，斩杀线提高，重敌额外受创",
	"碎冰再爆，挡下的弹越多反击越强", "三连踏，最后一脚掀起整排骨脊",
	"孢雷扩散，回燃引爆整条蜡路", "巨口二次合拢，吸血溢出转为护盾",
	"锯轮停在落点切割，再沿原路收回", "活体弩架增多，第二批幼虫扑向重敌",
	"酸墨连爆，熄灯时引爆全部墨痕", "镜影增至三道，棱光向两翼再折射"
]
const INTERVAL := [2.80,2.45,4.15,2.95,3.0,3.70,2.85,3.1,3.2,2.7]
const SURGE_CD := 6.0
const GUARD_CD := 6.0

static func group_of(n: int) -> int:
	for i in TRIOS.size():
		if n in TRIOS[i]: return i
	return -1

static func partners(n: int) -> Array:
	var others: Array = TRIOS[group_of(n)].duplicate()
	others.erase(n)
	return others

static func pair(i: int, mask: int) -> String:
	return PAIRS[i][{3:0,5:1,6:2}.get(mask,0)]

static func duo_name(n: int, other: int) -> String:
	var i := group_of(n)
	var group: Array = TRIOS[i]
	return pair(i,(1<<group.find(n)) | (1<<group.find(other)))

static func recipe(i: int) -> String:
	var labels := PackedStringArray()
	for n in TRIOS[i]: labels.append(Book.name_of(n))
	return " ＋ ".join(labels)
