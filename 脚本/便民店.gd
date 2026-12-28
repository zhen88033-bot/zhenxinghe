extends "res://脚本/单位.gd"
## 星华广场便民店：广场东边长椅里头一间小店，门朝中轴。
## 坐标是店自己的：+Z 朝中轴（广场的西边），x 往南；店占 x -6 到 6、z -4 到 4，z -2 以后是库房。
## 货架上的东西一件是一件：客人拿走就少一件，你码上去就多一件。应聘到领钱在 岗位.gd，三样活在 便民店活计.gd。
const ShopCareer:=preload("res://脚本/店员职业.gd")
const Work := preload("res://脚本/便民店活计.gd")
const Guests := preload("res://脚本/客人.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const NAME := "星华广场便民店"
const HALF := Vector2(6,4)
## 相对广场：长椅在 x 53 那一排，店在它里头
const SITE := Transform3D(Basis(Vector3(0,0,1),Vector3.UP,Vector3(-1,0,0)),Vector3(42,0.16,8))
const F := 0.03
const TALL := 3.3
const TEAL := Color("2f8f8a")
const CREAM := Color("efece2")
const CAP := 8             # 一层摆几件
const PACE := 0.24         # 码一件几秒
const NO_TRIAL := "这会儿货都满着，过会儿再来"
const ASK := ["来应聘的？以前站过柜台没有？","那上手快。","没事，会数数就行。","早上七点到晚上十点，来了就有底薪四十五，活一件二十来块，当天结现钱。先把两箱货码了我看看？"]
const PITCH := "理货、收银，有人叫就给广场上送一趟。底薪四十五，一件二十来块，当天结。念过研修班的头三件每件多二十"
## 货：价钱、装起来什么形状、两样颜色
const GOODS := {
	"矿泉水":[2,"瓶","a9d6ea","2f6fb5"], "橙汁":[5,"瓶","f0962e","e9572b"], "酸奶":[6,"盒","f4f1ea","5b8fc4"],
	"锅巴":[7,"袋","e0a93a","b5382a"], "瓜子":[8,"袋","c23b31","f0d27a"], "奶片":[10,"袋","f2f4f5","3f86c4"],
	"纸巾":[4,"包","dfe9f2","7fb6d8"], "香皂":[6,"盒","f0c9d4","c25b86"], "电池":[12,"盒","2b2f33","d9b23f"],
	"泡面":[5,"桶","d9412f","f2e2b4"], "火腿肠":[3,"袋","c9524a","f0c24b"], "面包":[8,"袋","d9a866","f4ead2"]}
## 四组货架：底边当中在哪儿、面朝哪边、三层从下往上摆什么
const RACKS := [
	[Vector3(-5.55,0,0.9),PI/2,3.0,["矿泉水","橙汁","酸奶"],"饮料"],
	[Vector3(-2.3,0,0.78),0.0,2.8,["锅巴","瓜子","奶片"],"零食"],
	[Vector3(-2.3,0,0.42),PI,2.8,["纸巾","香皂","电池"],"日用"],
	[Vector3(-2.6,0,-1.72),0.0,3.6,["泡面","火腿肠","面包"],"方便食品"]]
## 客人站在哪儿够得着那组货架，和怎么走过去
const REACH := [[Vector3(-1.2,0,2.4),Vector3(-4.6,0,2.3),Vector3(-4.75,0,0.9)],[Vector3(-0.6,0,2.4),Vector3(-2.3,0,1.6)],[Vector3(0,0,2.2),Vector3(0,0,-0.6),Vector3(-2.3,0,-0.4)],[Vector3(0,0,2.2),Vector3(0,0,-0.8),Vector3(-2.6,0,-0.95)]]
const TILL := Vector3(4.5,0.95,0.95)          # 收银机
const COUNTER := Rect2(2.4,0.6,3.45,0.7)
const PAY := Vector3(3.5,0,1.95)              # 客人付钱站哪儿
const CAGE := Vector3(-0.6,0,-3.45)           # 放空纸箱的笼子
const BAG := Vector3(2.8,0.95,0.95)           # 打好的袋子放这儿
## 广场上几张长椅，相对本店：坐的地方、人朝哪边。见 新华广场.gd 的 _lamps
const BENCHES := [Vector3(-48.5,0,-10.6),Vector3(-29.5,0,-10.6),Vector3(27.5,0,-10.6),Vector3(46.5,0,-10.6)]

var tool := Carry.new()
var stock := {}            # 货架上现在有几件
var boxes: Array[Box] = [] # 库房里的箱子
var shoppers: Array[Shopper] = []
var laid: Array[Thing] = []        # 柜台上等着扫的
var _rows := {}            # 货名 -> MultiMeshInstance3D
var _spots := {}           # 货名 -> 货架上那一层
var _tags := {}
var _screen: Label3D
var _shutter: StaticBody3D
var _bag: Node3D
var _bag_spot: StaticBody3D
var _till: StaticBody3D
var _clock := 0.0
var _slow := 0.0
var _last := ""
var _day := -1
var _beep := AudioStreamPlayer3D.new()
var _strips: Array[OmniLight3D] = []
static var _shapes := {}

## 库房里的一箱货：抱走，到货架跟前一件件码
class Box extends StaticBody3D:
	var unit
	var good := ""
	var left := 0
	var flat := false
	var skin := Node3D.new()
	func prompt() -> String: return "抱起这个空纸箱" if flat else "搬这箱%s（%d 件）"%[good,left]
	func use() -> void: unit.lift(self)

## 柜台上客人放下的一件东西
class Thing extends StaticBody3D:
	var unit
	var good := ""
	var owner_: Shopper
	var done := false
	func prompt() -> String: return "扫 %s　¥%d"%[good,GOODS[good][0]]
	func use() -> void: unit.scan(self)

class Shopper:
	var w := Errands.Walker.new()
	var state := "来"      # 来、拿、排、付、走
	var way: Array = []
	var list: Array = []   # 要买什么
	var got: Array = []
	var t := 0.0
	var paid := 0
	var short := 0         # 钱差几块
	var spot: StaticBody3D

func _init() -> void:
	name = NAME
	boss = "周姐"
	radio = "手机里"
	shift = Vector2(6.5,23.0)
	gate = Vector3(0,0,HALF.y+1.5)

func _floor(p: Vector3) -> float: return F if absf(p.x)<HALF.x+0.2 and absf(p.z)<HALF.y+0.1 else 0.0

# ───────── 搭起来 ─────────
func build() -> void:
	process_physics_priority = 5
	_shell()
	_inside()
	for i in RACKS.size(): _rack(i)
	_chief(_person(true,"超市收银员",46,71),Vector3(5.35,F,-1.0),PI)
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*0.86),Vector3(1.95,1.55,4.16)),"招 店 员","早七点到晚十点\n底薪 45　一件 20 来块\n满十八　会数数　当天结\n进店找周姐")
	add_child(tool)
	tool.build()
	_beep.stream = _tone()
	_beep.unit_size = 3
	_beep.max_distance = 25
	_beep.volume_db = -14
	add_child(_beep)
	for g in GOODS: stock[g] = CAP
	_place_name(HALF)
	if world: _changed()

static func _tone() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for i in 1400: out.append(sin(i*TAU*1760/16000.0)*minf(1,i/60.0)*minf(1,(1400-i)/300.0)*0.7)
	return load("res://脚本/东院生气.gd")._pack(out,16000,false)

func _shell() -> void:
	var s := Shaper.quick()
	s.solid_box(-6.1,-0.2,-4.1,6.1,F,4.1,Shaper.FLOOR_TILE,Color("dcd8cc"))
	s.wall_x(-6,6,-4,0.2,F,TALL,[],Shaper.PLASTER,CREAM)
	for x: float in [-6,6]: s.wall_z(-4,4,x,0.2,F,TALL,[],Shaper.PLASTER,CREAM)
	# 临街：两边大玻璃，当中敞着的门
	s.wall_x(-6,6,4,0.2,F,TALL,[[-5.6,-1.5,0.55,2.7],[-1.1,1.1,F,2.6],[1.5,5.6,0.55,2.7]],Shaper.PLASTER,CREAM)
	for q in [[-5.6,-1.5],[1.5,5.6]]:
		s.glass(Vector3(q[0],0.55,4),Vector3(q[1],0.55,4),Vector3(q[1],2.7,4),Vector3(q[0],2.7,4),Vector3.BACK)
		s.col(q[0],0.55,3.95,q[1],2.7,4.05)
		for k in 4:
			var x := lerpf(q[0],q[1]-0.06,k/3.0)
			s.box(x,0.55,3.94,x+0.06,2.7,4.08,Shaper.CHROME,STEEL)
		s.box(q[0],0.5,3.9,q[1],0.57,4.12,Shaper.CHROME,STEEL)
	s.box(-6.12,F,4.1,-1.1,0.5,4.13,Shaper.PAINT,TEAL)
	s.box(1.1,F,4.1,6.12,0.5,4.13,Shaper.PAINT,TEAL)
	# 顶、招牌、雨棚
	s.solid_box(-6.3,TALL,-4.3,6.3,TALL+0.16,4.9,Shaper.CONCRETE,Color("d6d2c7"))
	s.box(-6.32,TALL-0.12,4.5,6.32,TALL+0.78,4.92,Shaper.PAINT,TEAL)
	s.box(-6.34,TALL+0.78,4.46,6.34,TALL+0.84,4.96,Shaper.PAINT,Color("f0c24b"))
	for k in 5: Parts.lit(s,-5+k*2.4,TALL-0.02,4.2,-4.4+k*2.4,TALL,4.4,Color("fff0d2"),1.6)
	s.solid_box(-4.4,TALL+0.16,-3,-3.2,TALL+0.85,-1.8,Shaper.GLOSS,Color("dcdcd4"))   # 空调外机
	# 门口：两张塑料凳，一摞水
	for x: float in [2.6,3.5]:
		s.lathe(Vector3(x,0,4.75),[[0.19,0],[0.15,0.4],[0.17,0.43],[0,0.44]],12,Shaper.PLAIN,Color("c8412f"))
		s.col(x-0.16,0,4.6,x+0.16,0.43,4.9)
	for j in 3: for i in 2: s.box(-5.2+i*0.62,j*0.27,4.35,-4.62+i*0.62,j*0.27+0.25,4.75,Shaper.GLOSS,Color("9fcfe6") if (i+j)%2 else Color("8ac2de"))
	s.col(-5.2,0,4.35,-4.0,0.8,4.75)
	_done(s,"店面")
	var title := Parts.letters("星华广场便民店",0.52,Color("fff6df"),500)
	title.name = "招牌"
	title.position = Vector3(0,TALL+0.33,4.94)
	add_child(title)
	_word("矿泉水　冰棍　纸巾　电池",Vector3(-3.55,2.84,4.115),0.17,TEAL.darkened(0.3))
	_word("早七点到夜里十一点",Vector3(4.5,TALL+0.33,4.94),0.2,Color("fff6df"))
	for x: float in [-3.4,0.6,4.2]: _strips.append(_lamp(Vector3(x,2.9,1.0),5.5,1.5))
	_strips.append(_lamp(Vector3(0,2.7,-3),5,1.1))
	_strips.append(_lamp(Vector3(0,2.9,5.2),7,1.3))
	# 夜里拉下来的卷帘
	_shutter = StaticBody3D.new()
	_shutter.name = "卷帘"
	s = Shaper.quick()
	for k in 13: s.box(-1.12,F+k*0.2,4.06,1.12,F+k*0.2+0.18,4.1,Shaper.METAL,Color("a9adb0"))
	_shutter.add_child(s.build("帘"))
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(2.3,2.7,0.12)
	cs.position = Vector3(0,1.35,4.08)
	_shutter.add_child(cs)
	add_child(_shutter)

func _inside() -> void:
	var s := Shaper.quick()
	# 隔出库房，门洞在 x 0.5 到 1.8
	s.wall_x(-5.9,5.9,-2,0.12,F,TALL,[[0.5,1.8,F,2.4]],Shaper.PLASTER,CREAM)
	s.box(0.44,F,-2.08,0.5,2.46,-1.92,Shaper.PAINT,TEAL)
	s.box(1.8,F,-2.08,1.86,2.46,-1.92,Shaper.PAINT,TEAL)
	for k in 6: Parts.lit(s,-4.6+k*1.9,TALL-0.05,0.9,-3.4+k*1.9,TALL-0.01,1.1,Color("fff6e6"),2.0)
	# 柜台
	var c := COUNTER
	s.solid_box(c.position.x,F,c.position.y,c.end.x,0.92,c.end.y,Shaper.PAINT,TEAL)
	s.box(c.position.x-0.04,0.92,c.position.y-0.04,c.end.x,0.95,c.end.y+0.04,Shaper.QUARTZ,Color("e6e2d6"))
	s.box(c.position.x,0.2,c.end.y,c.end.x,0.26,c.end.y+0.01,Shaper.PLAIN,Color("f0c24b"))
	# 收银机：屏幕朝里
	var t := TILL
	s.box(t.x-0.2,0.95,t.z-0.18,t.x+0.2,1.07,t.z+0.2,Shaper.GLOSS,DARK)
	s.push(Transform3D(Basis(Vector3.RIGHT,0.2),Vector3(t.x,1.24,t.z+0.05)))
	s.box(-0.19,-0.15,-0.015,0.19,0.15,0.015,Shaper.GLOSS,DARK)
	s.pop()
	# 柜台后头的架子
	s.solid_box(2.3,F,-1.93,4.7,2.0,-1.62,Shaper.WOOD,Color("a87a4c"))
	for y: float in [0.5,0.95,1.4]:
		for i in 9: s.box(2.42+i*0.25,y,-1.62,2.6+i*0.25,y+0.24+0.06*(i%2),-1.56,Shaper.GLOSS,Color.from_hsv(fposmod(i*0.37+y,1),0.5,0.75))
	# 周姐的凳子
	s.lathe(Vector3(5.35,F,-1.0),[[0.2,0],[0.16,0.38],[0.19,0.42],[0,0.43]],14,Shaper.PLAIN,Color("4b6f9a"))
	# 库房：更衣柜、货架、纸箱笼
	for i in 3:
		var x := 3.6+i*0.72
		s.solid_box(x,F,-3.88,x+0.7,1.95,-3.4,Shaper.PAINT,Color("8fa7a0"))
		s.box(x+0.03,0.1,-3.4,x+0.67,1.9,-3.385,Shaper.PAINT,Color("a3bbb4"))
		s.box(x+0.56,1.0,-3.385,x+0.6,1.15,-3.365,Shaper.CHROME,STEEL)
	for x: float in [-5.8,-3.7,-1.6]:
		for z: float in [-3.86,-3.3]: s.box(x,F,z,x+0.05,2.3,z+0.05,Shaper.METAL,Color("6b7780"))
	for y: float in [1.15,2.0]: s.solid_box(-5.8,y,-3.88,-1.55,y+0.04,-3.25,Shaper.METAL,Color("8a959c"))
	for i in 7: s.box(-5.6+i*0.58,1.19,-3.8,-5.12+i*0.58,1.19+0.3+0.08*(i%3),-3.35,Shaper.PLAIN,Color("b98f5f").darkened(0.06*(i%3)))
	var g := CAGE
	for q in [[-0.35,-0.35],[0.35,-0.35],[-0.35,0.35],[0.35,0.35]]: s.box(g.x+q[0]-0.02,F,g.z+q[1]-0.02,g.x+q[0]+0.02,1.0,g.z+q[1]+0.02,Shaper.METAL,Color("6b7780"))
	for y: float in [0.35,0.65,0.97]:
		for z: float in [-0.35,0.35]: s.box(g.x-0.35,y,g.z+z-0.01,g.x+0.35,y+0.02,g.z+z+0.01,Shaper.METAL,Color("6b7780"))
	for i in 4: s.box(g.x-0.26+i*0.12,F,g.z-0.28,g.x-0.23+i*0.12,0.75+0.05*(i%2),g.z+0.28,Shaper.PLAIN,Color("b98f5f"))
	s.col(g.x-0.36,F,g.z-0.36,g.x+0.36,1.0,g.z+0.36)
	_done(s,"店里",120)
	_word("库房",Vector3(1.15,2.62,-1.93),0.17,DARK)
	_word("更衣柜",Vector3(4.65,2.1,-3.87),0.15,DARK)
	_word("空纸箱压扁放这儿",Vector3(g.x,1.3,-3.88),0.1,DARK)
	_screen = _word("",Vector3(t.x,1.25,t.z+0.02),0.052,Color("9df0c4"),PI)
	_screen.rotation.x = -0.2
	_till = Spot.make(self,Vector3(t.x,0.95,t.z),Vector3(0.45,0.5,0.42),"",_take_money)
	_till.words = _till_words
	var locker := Spot.make(self,Vector3(4.65,F,-3.65),Vector3(2.2,1.9,0.6),"",post.locker)
	locker.words = post.locker_words
	Spot.make(self,Vector3(1.95,1.1,4.16),Vector3(1.0,1.0,0.14),"看看招工的红纸",func() -> void:
		if post.hiring(): post.say("红纸上写着：招店员。早七点到晚十点，底薪 45，一件 20 来块，当天结。进店找周姐",5)).words = func() -> String: return "看看招工的红纸" if post.hiring() else "玻璃擦得挺亮"
	var cage := Spot.make(self,Vector3(g.x,F,g.z),Vector3(0.8,1.1,0.8),"",_bin_box)
	cage.words = func() -> String: return "把空纸箱压扁放进去" if tool.thing is Box and tool.thing.flat else "放空纸箱的笼子"
	# 送货的袋子
	_bag = Node3D.new()
	s = Shaper.quick()
	s.lathe(Vector3.ZERO,[[0.11,0],[0.15,0.04],[0.16,0.18],[0.09,0.27],[0,0.26]],12,Shaper.GLOSS,Color("f2f2ee"))
	for x: float in [-0.05,0.05]: s.path([Vector3(x,0.25,0.03),Vector3(x*1.6,0.37,0.02),Vector3(x*1.6,0.37,-0.02),Vector3(x,0.25,-0.03)],0.008,6,Shaper.GLOSS,Color("f2f2ee"))
	_bag.add_child(s.build("袋子"))
	add_child(_bag)
	_bag.hide()
	_bag_spot = Spot.make(_bag,Vector3.ZERO,Vector3(0.36,0.42,0.36),"拎上这袋，给人送去",func() -> void:
		if post.piece is Work.Deliver: post.piece.pick())
	_bag_spot.collision_layer = 0

# ───────── 货 ─────────
static func shape(good: String) -> Mesh:
	if _shapes.has(good): return _shapes[good]
	var q: Array = GOODS[good]
	var a := Color(q[2])
	var b := Color(q[3])
	var s := Shaper.quick()
	match q[1]:
		"瓶":
			s.lathe(Vector3.ZERO,[[0.03,0],[0.034,0.01],[0.034,0.15],[0.014,0.2],[0.014,0.205]],12,Shaper.GLOSS,a)
			s.lathe(Vector3(0,0.2,0),[[0.017,0],[0.017,0.02],[0,0.021]],10,Shaper.PLAIN,b)
			s.lathe(Vector3(0,0.06,0),[[0.0348,0],[0.0348,0.06]],12,Shaper.PLAIN,b)
		"盒":
			s.box(-0.045,0,-0.035,0.045,0.13,0.035,Shaper.PLAIN,a)
			s.box(-0.046,0.03,-0.036,0.046,0.08,0.036,Shaper.PLAIN,b)
		"袋":
			for side: float in [-1,1]:   # 枕头包：四边压扁，当中鼓
				var o := [Vector3(-0.068*side,0.018,0),Vector3(0.068*side,0.018,0),Vector3(0.068*side,0.182,0),Vector3(-0.068*side,0.182,0)]
				var n := [Vector3(-0.044*side,0.05,0.036*side),Vector3(0.044*side,0.05,0.036*side),Vector3(0.044*side,0.15,0.036*side),Vector3(-0.044*side,0.15,0.036*side)]
				s.quad(n[0],n[1],n[2],n[3],Vector3(0,0,side),Shaper.GLOSS,b)
				for i in 4:
					var j := (i+1)%4
					s.quad(o[i],o[j],n[j],n[i],((o[j]-o[i]).cross(n[i]-o[i])).normalized(),Shaper.GLOSS,a)
			for y: float in [0.0,0.18]: s.box(-0.07,y,-0.004,0.07,y+0.02,0.004,Shaper.GLOSS,a.darkened(0.15))
		"包":
			s.box(-0.07,0,-0.045,0.07,0.075,0.045,Shaper.CLOTH,a)
			s.box(-0.05,0.076,-0.025,0.05,0.079,0.025,Shaper.PLAIN,b)
			s.box(-0.071,0.02,-0.046,0.071,0.045,0.046,Shaper.PLAIN,b)
		"桶":
			s.lathe(Vector3.ZERO,[[0.045,0],[0.062,0.105],[0.066,0.11],[0,0.112]],14,Shaper.PLAIN,a)
			s.lathe(Vector3(0,0.035,0),[[0.0525,0],[0.0585,0.04]],14,Shaper.PLAIN,b)
	_shapes[good] = s.mesh()
	return _shapes[good]

func _rack(i: int) -> void:
	var q: Array = RACKS[i]
	var n := Node3D.new()
	add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP,q[1]),q[0]+Vector3.UP*F)
	var long: float = q[2]
	var s := Shaper.quick()
	var cold := i==0
	var tint := Color("dfe5e6") if cold else Color("e9e6dc")
	s.solid_box(-long/2,0,-0.16,long/2,0.28,0.24,Shaper.PAINT,tint.darkened(0.1))
	s.solid_box(-long/2,0,-0.2,long/2,1.9 if cold or i==3 else 1.62,-0.16,Shaper.PAINT,tint)
	for x: float in [-long/2-0.03,long/2]: s.solid_box(x,0,-0.2,x+0.03,1.9 if cold or i==3 else 1.62,0.22,Shaper.PAINT,tint)
	for k in 3:
		var y := 0.28+k*0.44
		s.box(-long/2,y,-0.16,long/2,y+0.025,0.22,Shaper.PAINT,tint)
		s.box(-long/2,y-0.02,0.22,long/2,y+0.035,0.23,Shaper.PLAIN,TEAL)
	if cold: Parts.lit(s,-long/2,1.82,-0.1,long/2,1.86,0.1,Color("dff4ff"),1.8)
	var body := s.build("货架")
	body.visibility_range_end = 90
	n.add_child(body)
	_word(q[4],Vector3(0,1.78 if cold or i==3 else 1.5,-0.155),0.13,TEAL.darkened(0.25),0,n)
	for k in 3:
		var good: String = q[3][k]
		var y := 0.305+k*0.44
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shape(good)
		mm.instance_count = CAP*2
		for j in CAP:   # 前后两件算一件的样子：前头那件、后头那件一起少
			var x := (j+0.5)/CAP*(long-0.16)-(long-0.16)/2
			for d in 2: mm.set_instance_transform(j*2+d,Transform3D(Basis(Vector3.UP,0.06*sin(j*5.0+d)).scaled(Vector3.ONE*1.5),Vector3(x,y,0.1-d*0.16)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 60
		n.add_child(mi)
		_rows[good] = mi
		_tags[good] = _word("%s　%d 元"%[good,GOODS[good][0]],Vector3(0,y-0.0175,0.232),0.05,WHITE,0,n)
		var spot := Spot.make(n,Vector3(0,y,0.03),Vector3(long-0.05,0.4,0.36),"",Callable())
		spot.words = _shelf_words.bind(good)
		spot.action = _shelf.bind(good,spot)
		_spots[good] = spot

func _show(good: String) -> void: _rows[good].multimesh.visible_instance_count = stock[good]*2

func _shelf_words(good: String) -> String:
	var b = tool.thing
	if b is Box:
		if b.flat: return "空纸箱放回库房门里的笼子"
		if b.good!=good: return "这层是%s，你抱的是%s"%[good,b.good]
		return "这层码满了" if stock[good]>=CAP else "按住，把%s码上去（还差 %d 件）"%[good,CAP-stock[good]]
	if post.duty: return "%s　还有 %d 件"%[good,stock[good]]
	return "%s卖完了"%good if stock[good]<1 else "拿一件%s　¥%d"%[good,GOODS[good][0]]

func _shelf(good: String, spot: Node3D) -> void:
	var b = tool.thing
	if b is Box:
		if b.good==good and not b.flat: _held = spot
		return
	if post.duty or stock[good]<1: return
	# 不上班的时候就是个顾客：水和吃的放进随身，别的用不上
	var kind := "water" if good in ["矿泉水","橙汁","酸奶"] else "food" if good in ["泡面","火腿肠","面包","锅巴"] else ""
	if kind=="":
		post.say("%s家里还有，先不买了"%good)
		return
	var d: Dictionary = player.life.data
	if d[kind]>=9: post.say("身上装不下了")
	elif d.cash<GOODS[good][0]: post.say("钱不够")
	else:
		d.cash -= GOODS[good][0]
		d[kind] += 1
		stock[good] -= 1
		_show(good)
		post.say("买了一件%s，¥%d 放在柜台上　周姐：慢走啊"%[good,GOODS[good][0]])

# ───────── 理货 ─────────
## 最缺的几样，各来一箱
func short_of(n: int) -> Array:
	var names := stock.keys()
	names.sort_custom(func(a,b): return stock[a]<stock[b] or stock[a]==stock[b] and a<b)
	return names.slice(0,n).filter(func(g): return stock[g]<=CAP-3)

func add_box(good: String, i: int) -> Box:
	var b := Box.new()
	b.unit = self
	b.good = good
	b.left = CAP-stock[good]
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(0.6,0.5,0.55)
	cs.position.y = 0.25
	b.add_child(cs)
	b.add_child(b.skin)
	_draw_box(b)
	add_child(b)
	b.position = Vector3(-5.2+i*0.85,F,-2.75)
	boxes.append(b)
	return b

func _draw_box(b: Box) -> void:
	for c in b.skin.get_children(): c.queue_free()
	var s := Shaper.quick()
	var card := Color("b98f5f")
	if b.flat: s.box(-0.32,0,-0.02,0.32,0.5,0.02,Shaper.PLAIN,card)
	else:
		s.box(-0.24,0,-0.17,0.24,0.02,0.17,Shaper.PLAIN,card.darkened(0.2))
		for z: float in [-0.17,0.155]: s.box(-0.24,0,z,0.24,0.3,z+0.015,Shaper.PLAIN,card)
		for x: float in [-0.24,0.225]: s.box(x,0,-0.17,x+0.015,0.3,0.17,Shaper.PLAIN,card.darkened(0.08))
		for z: float in [-1,1]:   # 掀开的盖
			s.push(Transform3D(Basis(Vector3.RIGHT,z*0.9),Vector3(0,0.3,z*0.165)))
			s.box(-0.24,-0.01,0 if z>0 else -0.13,0.24,0.0,0.13 if z>0 else 0,Shaper.PLAIN,card.lightened(0.06))
			s.pop()
	b.skin.add_child(s.build("纸箱"))
	if b.flat: return
	for side: float in [-1,1]: _word(b.good,Vector3(0,0.15,side*0.172),0.1,Color("4a2f1a"),0.0 if side>0 else PI,b.skin)
	for i in mini(b.left,8):
		var mi := MeshInstance3D.new()
		mi.mesh = shape(b.good)
		mi.position = Vector3(-0.16+(i%4)*0.105,0.05,-0.07+(i/4)*0.14)
		mi.scale = Vector3.ONE*1.25
		b.skin.add_child(mi)

func lift(b: Box) -> void:
	if hands_full(): return
	b.collision_layer = 0
	tool.hold = Vector3(0,-0.68,0.62)
	tool.turn = 0
	tool.grip = 0.25
	tool.take(b,func() -> String: return "把箱子放下",_set_down,_set_down)

func _set_down() -> void:
	var b = tool.free_hands()
	if not is_instance_valid(b) or not b is Box: return
	var at := to_local(player.global_position+tool.ahead()*0.7)
	b.transform = Transform3D(Basis(Vector3.UP,player.facing()-global_rotation.y),Vector3(at.x,_floor(at),at.z))
	b.collision_layer = 2

func _bin_box() -> void:
	var b = tool.thing
	if not b is Box or not b.flat: return
	if post.piece is Work.Stock:ShopCareer.job(self,"理货",b.good)
	tool.free_hands()
	boxes.erase(b)
	b.queue_free()

func clear_boxes() -> void:
	if tool.thing is Box: tool.free_hands()
	for b in boxes: if is_instance_valid(b): b.queue_free()
	boxes.clear()

func _tick_shelf(dt: float) -> void:
	var b = tool.thing
	if not b is Box or b.flat or not holding(_spots[b.good]): return
	_clock -= dt
	if _clock>0: return
	_clock = PACE
	if stock[b.good]>=CAP or b.left<=0: return
	stock[b.good] += 1
	b.left -= 1
	_show(b.good)
	if b.left<=0: b.flat = true
	_draw_box(b)

# ───────── 顾客 ─────────
func shopper(i: int, count: int, kid := false) -> Shopper:
	var c := Shopper.new()
	if kid:
		c.w.actor = Actor.new()
		c.w.actor.gear = false
		c.w.actor.classmate({k=9,s="男"})
		add_child(c.w.actor)
		c.w.actor.scale = Vector3.ONE*0.68
	else: c.w.actor = Guests.make(i,self)
	c.w.at = Vector3(randf_range(-3,3),0,HALF.y+8+i%3)
	c.spot = Spot.make(c.w.actor,Vector3.ZERO,Vector3(0.7,1.8,0.7),"",func() -> void: post.say("顾客：我先看看"))
	c.spot.words = func() -> String: return "跟客人打个招呼"
	var names := stock.keys().filter(func(g): return stock[g]>0)
	names.shuffle()
	c.list = names.slice(0,count)
	c.short = 2 if kid else 0
	_next_good(c)
	shoppers.append(c)
	return c

# 去拿单子上的下一样，拿齐了去排队
func _next_good(c: Shopper) -> void:
	var from_shop := c.got.size()>0
	while c.list and stock[c.list[0]]<1: c.list.pop_front()
	if c.list.is_empty():
		c.state = "排"
		c.way = [Vector3(0,0,-0.6) if c.w.at.z<0 else Vector3(-0.6,0,2.4),Vector3(0.4,0,2.4)]
		return
	c.state = "来"
	var i := RACKS.find_custom(func(q): return c.list[0] in q[3])
	if not from_shop: c.way = [Vector3(0,0,5),Vector3(0,0,3)]
	elif c.w.at.z<0.3: c.way = [Vector3(0,0,-0.6),Vector3(0,0,2.3)]
	else: c.way = [Vector3(-1.0,0,2.4)]
	c.way = c.way+REACH[i]

func _queue_at(i: int) -> Vector3: return PAY+Vector3(-i*0.95,0,0.35*mini(i,1))

func _tick_shopper(c: Shopper, dt: float) -> void:
	var a: Node3D = c.w.actor
	match c.state:
		"来":
			if _go(c.w,c.way[0],1.25,dt): c.way.pop_front()
			if c.way.is_empty():
				c.state = "拿"
				c.t = 1.1
			_pose(c.w)
		"拿":
			c.t -= dt
			var i := RACKS.find_custom(func(q): return c.list[0] in q[3])
			c.w.yaw = lerp_angle(c.w.yaw,RACKS[i][1],1-exp(-dt*8))
			c.w.speed = 0
			_pose(c.w)
			a.reach(1,Vector3(0.12,0.75+0.4*RACKS[i][3].find(c.list[0]),-0.5))
			if c.t<=0:
				var good: String = c.list.pop_front()
				if stock[good]>0:
					stock[good] -= 1
					_show(good)
					c.got.append(good)
				_next_good(c)
		"排":
			if c.way:
				if _go(c.w,c.way[0],1.2,dt): c.way.pop_front()
				_pose(c.w)
				return
			var line := shoppers.filter(func(q): return q.state in ["付","排"] and q.way.is_empty())
			line.sort_custom(func(p,q): return p.state=="付" and q.state!="付" or p.state==q.state and p.w.at.x>q.w.at.x)
			var i := line.find(c)
			if _go(c.w,_queue_at(i),1.1,dt):
				c.w.yaw = lerp_angle(c.w.yaw,0.0,1-exp(-dt*8))   # 面朝柜台里头
				if i==0:
					c.state = "付"
					_lay(c)
			_pose(c.w)
		"付":
			c.w.speed = 0
			c.w.yaw = lerp_angle(c.w.yaw,0.0,1-exp(-dt*8))
			_pose(c.w)
			if c.paid>0:   # 手里递着钱
				a.reach(1,Vector3(0.1,1.12,-0.55))
		"走":
			if _go(c.w,c.way[0],1.3,dt): c.way.pop_front()
			_pose(c.w)
			if c.got: a.reach(1,Vector3(0.3,0.75,-0.05))
			if c.way.is_empty(): c.state = "没了"

func _lay(c: Shopper) -> void:
	for k in c.got.size():
		var t := Thing.new()
		t.unit = self
		t.good = c.got[k]
		t.owner_ = c
		t.collision_layer = 2
		t.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(0.22,0.34,0.3)
		cs.position.y = 0.15
		t.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = shape(t.good)
		mi.scale = Vector3.ONE*1.5
		t.add_child(mi)
		add_child(t)
		t.position = Vector3(2.75+k*0.3,0.95,0.98)
		laid.append(t)
	_total()

func _total() -> void:
	var sum := 0
	var rows := ""
	for t in laid:
		if not t.done: continue
		sum += GOODS[t.good][0]
		rows += "%s  %d\n"%[t.good,GOODS[t.good][0]]
	_screen.text = rows+"合计 ¥%d"%sum if laid else "欢迎光临"

## 站在柜台里头才算在收银
func behind() -> bool:
	var p := to_local(player.global_position)
	return p.x>2.0 and p.x<6 and p.z<COUNTER.position.y+0.1 and p.z>-2 and absf(p.y)<1.5

func scan(t: Thing) -> void:
	if not behind():
		post.say("绕到柜台里头去扫")
		return
	if t.done: return
	t.done = true
	t.collision_layer = 0
	_beep.position = TILL
	_beep.play()
	t.position = Vector3(5.1+laid.filter(func(q): return q.done).size()*0.15,0.95,1.0)
	_total()
	if laid.all(func(q): return q.done):
		var c := t.owner_
		var sum := bill()
		c.paid = [5,10,20,50,100].filter(func(n): return n>=sum)[0]
		if c.short: c.paid = sum-c.short
		post.say("顾客：给，¥%d"%c.paid if not c.short else "小孩把兜翻了个遍，掏出 ¥%d"%c.paid)

func bill() -> int: return laid.reduce(func(n,t): return n+GOODS[t.good][0],0)

func paying() -> Shopper:
	for c in shoppers: if c.state=="付" and c.paid>0: return c
	return null

func _till_words() -> String:
	var c := paying()
	if c: return "接过 ¥%d，应收 ¥%d"%[c.paid,bill()]
	return "收银机　还有东西没扫" if laid else "收银机"

func _take_money() -> void:
	var c := paying()
	if c==null: return
	if not behind():
		post.say("绕到柜台里头来收")
		return
	var sum := bill()
	var near := func() -> bool: return behind() and c.state=="付"
	if c.short:
		hud.asks.ask("小孩","一共 ¥%d，我只有 ¥%d，还差 ¥%d……"%[sum,c.paid,c.short],["差的我替你垫上","那得放回一样"],func(i: int) -> void:
			if i==0 and player.life.data.cash>=c.short:
				player.life.data.cash -= c.short
				if player.life.data.enabled: player.life.change(5,8)
				post.say("小孩：谢谢！　周姐看见了，没说话，笑了笑")
			else:
				var t: Thing = laid[-1]
				stock[t.good] = mini(CAP,stock[t.good]+1)
				_show(t.good)
				c.got.erase(t.good)
				post.say("小孩把%s放回了柜台：那我下回再买"%t.good)
			_leave(c),near)
		return
	var right: int = c.paid-sum
	var answers := [right,right+[1,2,5][sum%3],maxi(0,right-[2,1,3][sum%3])]
	if answers[2]==right: answers[2] = right+10
	answers.sort()
	hud.asks.ask("顾客","应收 ¥%d，给了 ¥%d"%[sum,c.paid],answers.map(func(n): return "找 ¥%d"%n if n else "正好，不用找"),func(i: int) -> void:
		if answers[i]!=right:
			post.say("顾客数了数：这找得不对吧？" if answers[i]<right else "顾客：你多找了，再算算")
			return
		post.say("顾客：谢谢啊")
		_leave(c),near)

func _leave(c: Shopper) -> void:
	if post.piece is Work.Till and c.state=="付" and not c.got.is_empty():ShopCareer.job(self,"收银",str(post.piece.served))
	c.state = "走"
	c.paid = 0
	c.way = [Vector3(1.2,0,2.7),Vector3(0,0,3.4),Vector3(0,0,5.5),Vector3(-6+randf()*12,0,HALF.y+26)]
	for t in laid: t.queue_free()
	laid.clear()
	_total()
	if post.piece is Work.Till: post.piece.served += 1

func send_away() -> void:
	for t in laid: t.queue_free()
	laid.clear()
	_total()
	for c in shoppers:
		if c.state in ["走","没了"]: continue
		for g in c.got: stock[g] = mini(CAP,stock[g]+1)
		c.got.clear()
		c.paid = 0
		c.state = "走"
		c.way = [Vector3(0.2,0,2.6),Vector3(0,0,5.5),Vector3(-6+randf()*12,0,HALF.y+26)]
	for g in stock: _show(g)

# ───────── 派活 ─────────
func link(travel: Travel, owner_hud) -> void:
	player = travel.player
	tool.player = player
	Guests.warm()
	link_post("广场店员",travel,owner_hud)

func geared(on: bool) -> void:
	if on: return
	if tool.thing: _set_down()

func _piece(kind) -> Work.Piece:
	var p = kind.new()
	p.unit = self
	return p

func trial() -> Work.Piece:
	var p := _piece(Work.Stock)
	p.trial = true
	p.names = short_of(2)
	if p.names.size()<2:   # 不巧都满着，就当刚卖掉两样
		for g in ["矿泉水","泡面"]:
			stock[g] = mini(stock[g],3)
			_show(g)
		p.names = short_of(2)
	return p

func next_piece() -> Work.Piece:
	var gone := short_of(3)
	var p: Work.Piece
	if gone.size()>=2 and _last!="货":
		_last = "货"
		p = _piece(Work.Stock)
		p.names = gone
	elif _last!="收":
		_last = "收"
		p = _piece(Work.Till)
	else:
		_last = "送"
		p = _piece(Work.Deliver)
	return p

func _exit_tree() -> void: Guests.finish()

# ───────── 每一步 ─────────
func open_now() -> bool: return world.day_night.hour>=7 and world.day_night.hour<23

func inside(p: Vector3) -> bool: return absf(p.x)<HALF.x and absf(p.z)<HALF.y and p.y>-1 and p.y<TALL

func _idle(a: Node3D, t: float) -> void:   # 拨计算器记账
	a.head.rotation.x = -0.4
	a.reach(0,Vector3(-0.1,0.98,-0.38))
	a.reach(1,Vector3(0.1+0.03*sin(t*5),1.0+0.02*absf(sin(t*7)),-0.38))

func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var near := world.in_city and Vector2(here.x,here.z).length()<AWAKE
	if near!=_awake:
		_awake = near
		if not near:
			chief.actor.hide()
			for c in shoppers: c.w.actor.queue_free()
			shoppers.clear()
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		_refresh(here)
	if not near: return
	_tick_chief(dt)
	_tick_shelf(dt)
	for c in shoppers: _tick_shopper(c,dt)
	for c in shoppers.filter(func(q): return q.state=="没了"):
		c.w.actor.queue_free()
		shoppers.erase(c)

func _refresh(here: Vector3) -> void:
	post.remind()
	var h: float = world.day_night.hour
	var shut := not open_now() and not inside(here)
	_shutter.visible = shut
	_shutter.get_child(1).disabled = not shut
	for l in _strips: l.visible = open_now()
	if _day!=world.day_night.date:   # 一早架上缺多少，按日子来
		_day = world.day_night.date
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_day,"便民店"])
		if not post.piece: for g in stock: stock[g] = rng.randi_range(2,CAP)
		for g in stock: _show(g)
		_total()
	# 没人上班时，周姐自己照应：客人不进来排队，货也慢慢补上
	if h>=7 and not post.duty and not post.trying and randf()<0.02:
		var g: String = stock.keys().pick_random()
		stock[g] = mini(CAP,stock[g]+1)
		_show(g)
