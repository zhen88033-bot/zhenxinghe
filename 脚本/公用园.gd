extends "res://脚本/站房.gd"
const Detail := preload("res://脚本/公用设施细部.gd")
## 枕川公用事业园：城南「沧海物流园」那块空壳地。大门、门卫照旧由 小区.gd 搭，进门一条直道：
##   西边供电所（供电所.gd），再往西换热站和一排家属平房；东边自来水厂（自来水厂.gd），后头一台风机、两排光伏板。
## 这里管园子的地面、换热站、平房、风机和光伏，都不招工，谁来都能搭把手（活在 公用园搭手.gd）。
## 坐标是园子的：原点在大门当中，+Z 朝马路。地是个梯形，西头深 36 米，东头深 150 米。
const Help := preload("res://脚本/公用园搭手.gd")
const Climb := preload("res://脚本/爬梯.gd")
const NAME := "枕川公用事业园"
const SITE := Transform3D(Basis(Vector3.UP,-0.53206288726748),Vector3(-2390.0087890625,0,3395.37841796875))
const LOT := [Vector2(-116,-0.7),Vector2(76.5,-0.7),Vector2(76.5,-148),Vector2(-116,-35)]
# 平房四户，一户 7.6 米宽、7 米深，门朝 +Z
const ROW := Vector3(-97,0,-27)
const WIDE := 7.6
const DEEP := 7.0
const HOMES := ["一号　老周家","二号　小贺家","三号　鲍奶奶家","四号　阿茹娜家"]
const HEAT := Rect2(-112,-19,11,9)    # 换热站
const MILL := Vector3(52,0,-100)      # 风机
const TOP := 26.0                     # 检修平台多高
const HUB := 29.5
const PANELS := 8
const ARRAY := Vector3(14,F,-80)

class Home:
	var o := Vector3.ZERO             # 门脸左下角
	var temp := 20.0
	var warm := 1.0                   # 暖气片热几成
	var air := false                  # 片里有气
	var window := false               # 窗户敞着
	var leak := -1                    # 哪个接头漏气：0 表后、1 软管头、2 灶具头
	var foam := [0.0,0.0,0.0]         # 抹了几成肥皂水
	var tap: Node3D                   # 放气阀
	var gas: Node3D                   # 灶前阀
	var pane: Node3D
	var bubbles := []
	var drip: MeshInstance3D
	var meter: Label3D

var travel: Travel
var climb := Climb.new()
var help := Help.new()
var homes: Array[Home] = []
var main_: Node3D                     # 换热站供水阀
var supply: Node3D
var panels := []                      # [互动, 灰, 擦了几成]
var bolts := []                       # [互动, 螺母]
var watts: Label3D
var spin := 1.0                       # 风机转多快
var braked := false
var _rotor := Node3D.new()
var _wind: AudioStreamPlayer3D
var _cups: MeshInstance3D
var _beacon: MeshInstance3D

func _init() -> void:
	name = NAME
	transform = SITE
	gate = Vector3(0,0,0.5)
	centre = Vector3(-20,0,-45)
	post.free()      # 这几处不招工
	folk = [["田师傅",false,"热力工",54,431,Vector3(-104.5,F,-9.0),PI,[]],
		["祝姐",true,"燃气工",38,432,Vector3(-66.5,F,-17.5),PI*0.6,[]],
		["郝工",false,"电力工",35,433,MILL+Vector3(-4.2,F,5.4),PI*0.9,[]],
		["老周",false,"","",0,Vector3.ZERO,0.0,[]],["小贺",true,"","",0,Vector3.ZERO,0.0,[]],["鲍奶奶",true,"","",0,Vector3.ZERO,0.0,[]],["阿茹娜",true,"","",0,Vector3.ZERO,0.0,[]]]
	var who := [["老周",false,"出租车司机",47,441],["小贺",true,"护士",29,442],["鲍奶奶",true,"会计",66,443],["阿茹娜",true,"小学老师",36,444]]
	var chat := [["跑了一天车，回来脚往暖气片上一搁，舒坦","上礼拜停电，我摸黑下的面条"],["夜班回来最怕屋里冷锅冷灶","我们科里老接煤气中毒的，窗户可得留条缝"],["暖气片上烤个馒头片，比啥都香","这水龙头里的水，比我年轻那阵清多了"],["后头那大风车，我闺女天天数它转几圈","孩子写作业，灯一灭就嚷嚷"]]
	for i in 4: folk[3+i] = [who[i][0],who[i][1],who[i][2],who[i][3],who[i][4],ROW+Vector3(i*WIDE+3.4,F,-3.2),PI,chat[i]]

static func lot() -> Array:
	var p := PackedVector2Array()
	for q in LOT: p.append(q)
	return [p]

## 赶在地图、小区记下这些地方之前换名字
static func settle(places: Array) -> void:
	for p: Dictionary in places:
		if p.k=="厂房" and p.has("gx") and Vector2(p.gx-SITE.origin.x,p.gz-SITE.origin.z).length()<3: p.n = NAME

## 门口人行道上要空出来干活的地方，市区坐标
func spots() -> Array[Vector2]:
	var r: Array[Vector2] = []
	for x: float in [-50,-39,-26,-10,14,27,50,68]:
		var v := transform*Vector3(x,0,2.5)
		r.append(Vector2(v.x,v.z))
	return r

func link(owner_travel: Travel, owner_hud) -> void:
	world = owner_travel
	travel = owner_travel
	player = travel.player
	hud = owner_hud
	hud.atlas.places[NAME] = hud.atlas._city+door()
	# 用各处能站人的入口定位，风机导航到梯脚，家属院导航到门前。
	var stops := {"城南换热站":Vector3(HEAT.get_center().x,0,HEAT.end.y+1),
		"公用园家属院":ROW+Vector3(WIDE*2,0,2),"城南光伏场":ARRAY+Vector3(0,0,2),
		"城南风机":MILL+Vector3(0,0,2.28)}
	for title in stops:
		hud.atlas.places[title] = hud.atlas._city+hud.atlas.flat(transform*stops[title])
	tool.player = player
	add_child(help)
	help.setup(self)

# ───────── 外头 ─────────
func build() -> void:
	process_physics_priority = 5
	var s := Shaper.quick()
	# 地面：直道、西边的横道、两边院子
	s.solid_box(-4.5,-0.3,-96,4.5,F,-0.6,Shaper.CONCRETE,Color("77766f"))
	s.box(-5,-0.3,-0.6,5,F-0.02,2,Shaper.CONCRETE,Color("7f7e78"))
	s.solid_box(-115,-0.3,-5.6,-4.5,F,-0.8,Shaper.CONCRETE,Color("83827b"))
	s.solid_box(4.5,-0.3,-9.6,76,F,-0.8,Shaper.CONCRETE,Color("8c8b85"))
	s.solid_box(-59,-0.3,-51,-4.5,F,-5.6,Shaper.CONCRETE,Color("8c8b85"))
	s.solid_box(-115,-0.3,-34.5,-59,F,-5.6,Shaper.SLAB,Color("a39f94"))
	s.solid_box(4.5,-0.3,-32,76,F,-9.6,Shaper.CONCRETE,Color("8c8b85"))
	s.solid_box(4.5,-0.3,-36,13,F,-32,Shaper.CONCRETE,Color("8c8b85"))
	for k in 16: s.box(-0.08,F,-8-k*5.6,0.08,F+0.005,-5-k*5.6,Shaper.PLAIN,Color("e4e2d8"))
	# 路牌
	for q in [[-7,-7.5]]:
		for x: float in [-1.5,1.4]: s.solid_box(q[0]+x,F,q[1],q[0]+x+0.1,2.5,q[1]+0.1,Shaper.METAL,DARK)
		s.solid_box(q[0]-1.6,1.1,q[1]+0.02,q[0]+1.6,2.5,q[1]+0.12,Shaper.PAINT,Color("2f5573"))
	_heat_house(s)
	Detail.heat(s)
	_row(s)
	_mill(s)
	_array(s)
	_cups = Detail.weather_mast(self,s,Vector3(36,F,-83))
	_beacon = lamp(MILL+Vector3(0,HUB+1.62,-2.4),0.22,self)
	tone(_beacon,Color("ff391d"),3.5)
	_done(s,"公用园")
	_word("← 供电所　换热站　家属院\n→ 自来水厂\n↑ 风机　光伏",Vector3(-7,1.8,-7.37),0.26)
	_word("供 水",Vector3(-108.77,3.1,-14.89),0.13)
	_word("回 水",Vector3(-108.77,2.8,-14.89),0.13)
	_word("换 热 站",Vector3(-106.5,3.95,-9.6),0.55)
	for i in 4: _word(HOMES[i],ROW+Vector3(i*WIDE+1.75,2.55,0.15),0.2,DARK)
	_word("员工家属院",Vector3(-62.2,2.9,-15.9),0.3,Color("f6cc83"),PI/2)
	_word("旋转的风叶底下别久站",Vector3(MILL.x,1.7,MILL.z+3.06),0.2,DARK)
	for q in [Vector3(-3.5,5,-20),Vector3(3.5,5,-48),Vector3(-3.5,5,-76),Vector3(-84,4.6,-14),Vector3(-64,4.6,-10)]:
		s = Shaper.quick()
		s.solid_box(-0.07,F,-0.07,0.07,5,0.07,Shaper.METAL,DARK)
		s.box(-0.35,5,-0.12,0.35,5.1,0.12,Shaper.METAL,DARK)
		Parts.lit(s,-0.3,4.95,-0.09,0.3,5.0,0.09,Color("ffe2b4"),1.8)
		var post_ := s.build("院灯")
		post_.position = Vector3(q.x,0,q.z)
		add_child(post_)
		_light(q-Vector3(0,0.3,0),14,2.2,true)
	_turning()
	climb.station = self
	add_child(climb)
	_setup_tool()
	_place_name(Vector2(76,40))
	get_node(String(name)).position = Vector3(-20,4.5,-41)

func _heat_house(s: Shaper) -> void:
	var a := HEAT.position
	var b := HEAT.end
	s.solid_box(a.x,-0.3,a.y,b.x,F+0.01,b.y,Shaper.FLOOR_TILE,Color("b9b5a8"))
	s.wall_x(a.x,b.x,b.y,0.24,F,3.6,[[a.x+3.6,a.x+7.4,F,2.8],[a.x+8.4,a.x+10.4,1.1,2.4]],Shaper.BRICK,Color("a7694f"))
	s.wall_x(a.x,b.x,a.y,0.24,F,3.6,[],Shaper.BRICK,Color("a7694f"))
	for x: float in [a.x,b.x]: s.wall_z(a.y,b.y,x,0.24,F,3.6,[],Shaper.BRICK,Color("a7694f"))
	s.glass(Vector3(a.x+8.4,1.1,b.y),Vector3(a.x+10.4,1.1,b.y),Vector3(a.x+10.4,2.4,b.y),Vector3(a.x+8.4,2.4,b.y),Vector3.BACK)
	s.col(a.x+8.4,1.1,b.y-0.05,a.x+10.4,2.4,b.y+0.05)
	s.solid_box(a.x-0.3,3.6,a.y-0.3,b.x+0.3,3.8,b.y+0.3,Shaper.CONCRETE,Color("cfccc2"))
	s.box(a.x-0.32,3.55,b.y+0.28,b.x+0.32,4.3,b.y+0.38,Shaper.PAINT,Color("b0452f"))
	# 板式换热器、循环泵、红蓝管子
	for x: float in [a.x+2.0,a.x+4.6]:
		s.solid_box(x-0.5,F,a.y+1.6,x+0.5,F+0.2,a.y+3.6,Shaper.CONCRETE,Color("a5a39a"))
		s.solid_box(x-0.42,F+0.2,a.y+1.7,x+0.42,F+1.9,a.y+1.8,Shaper.PAINT,Color("2f6fa8"))
		s.solid_box(x-0.42,F+0.2,a.y+3.3,x+0.42,F+1.9,a.y+3.4,Shaper.PAINT,Color("2f6fa8"))
		for k in 14: s.box(x-0.36,F+0.3,a.y+1.84+k*0.104,x+0.36,F+1.8,a.y+1.9+k*0.104,Shaper.CHROME,Color("c9ced0"))
		for q in [[-0.24,1.6,"c8352a"],[0.24,1.6,"2f6fa8"],[-0.24,0.45,"2f6fa8"],[0.24,0.45,"c8352a"]]: s.path([Vector3(x+q[0],F+q[1],a.y+3.4),Vector3(x+q[0],F+q[1],a.y+3.9),Vector3(x+q[0],3.1 if q[1]>1 else 2.8,a.y+3.9)],0.07,10,Shaper.PAINT,Color(q[2]))
	for q in [[3.1,"c8352a"],[2.8,"2f6fa8"]]: s.tube(Vector3(a.x+0.3,q[0],a.y+3.9),Vector3(b.x-0.3,q[0],a.y+3.9),0.09,0.09,12,Shaper.PAINT,Color(q[1]),true)
	for x: float in [a.x+7.4,a.x+9.4]:
		s.solid_box(x-0.6,F,a.y+1.4,x+0.6,F+0.3,a.y+2.4,Shaper.CONCRETE,Color("a5a39a"))
		s.tube(Vector3(x-0.5,F+0.65,a.y+1.9),Vector3(x+0.3,F+0.65,a.y+1.9),0.27,0.27,18,Shaper.PAINT,Color("2f7a6a"),true)
		s.tube(Vector3(x+0.35,F+0.65,a.y+1.9),Vector3(x+0.55,F+0.65,a.y+1.9),0.34,0.34,18,Shaper.PAINT,Color("2f6fa8"),true)
		s.path([Vector3(x+0.45,F+0.9,a.y+1.9),Vector3(x+0.45,2.8,a.y+1.9),Vector3(x+0.45,2.8,a.y+3.9)],0.07,10,Shaper.PAINT,Color("2f6fa8"))
	# 供水总阀的管子立在门里正对面
	s.path([Vector3(a.x+5.8,3.1,a.y+3.9),Vector3(a.x+5.8,3.1,a.y+5.2),Vector3(a.x+5.8,F,a.y+5.2)],0.09,12,Shaper.PAINT,Color("c8352a"))
	Parts.lit(s,a.x+4,3.45,a.y+5.6,a.x+7,3.5,a.y+5.8,Color("fff4e0"),1.6)

func _row(s: Shaper) -> void:
	var o := ROW
	var wide := WIDE*4
	var fabrics := [Color("648779"),Color("6387a8"),Color("b07b53"),Color("997374")]
	s.solid_box(o.x,-0.3,o.z-DEEP,o.x+wide,F+0.01,o.z,Shaper.TERRAZZO,Color("b5ab98"))
	var holes := []
	for i in 4: holes.append_array([[o.x+i*WIDE+1.2,o.x+i*WIDE+2.3,F,2.3],[o.x+i*WIDE+3.6,o.x+i*WIDE+6.4,0.95,2.3]])
	s.wall_x(o.x,o.x+wide,o.z,0.24,F,3.0,holes,Shaper.BRICK,Color("a7694f"))
	s.wall_x(o.x,o.x+wide,o.z-DEEP,0.24,F,3.0,[],Shaper.BRICK,Color("a7694f"))
	for i in 5: s.wall_z(o.z-DEEP+0.1,o.z-0.1,o.x+i*WIDE,0.2,F,3.0,[],Shaper.PLASTER,Color("efe9da"))
	s.solid_box(o.x-0.2,3.0,o.z-DEEP-0.2,o.x+wide+0.2,3.1,o.z+0.2,Shaper.PLASTER,Color("efe9da"))
	s.gable(o.x-0.3,o.x+wide+0.3,o.z+0.6,3.1,o.z-DEEP/2,4.7,o.z-DEEP-0.6,3.1,Color("7d4a3a"))
	for i in 4:
		var x := o.x+i*WIDE
		# 门扇敞着靠墙
		s.box(x+0.14,F,o.z-1.3,x+0.2,2.25,o.z-0.2,Shaper.WOOD,Color("7d5233"))
		# 右半扇窗是死的，左半扇会动，见 Home.pane
		s.glass(Vector3(x+5.0,0.95,o.z),Vector3(x+6.4,0.95,o.z),Vector3(x+6.4,2.3,o.z),Vector3(x+5.0,2.3,o.z),Vector3.BACK)
		s.col(x+3.6,0.95,o.z-0.05,x+6.4,2.3,o.z+0.05)
		for q in [x+3.6,x+4.97,x+6.34]: s.box(q,0.95,o.z-0.07,q+0.06,2.3,o.z+0.07,Shaper.WOOD,Color("e9e6da"))
		Detail.home(s,x,o.z-DEEP,fabrics[i])
		# 灶台靠后墙左边：台面、灶、表和黄管子
		s.solid_box(x+0.3,F,o.z-DEEP+0.12,x+3.2,F+0.8,o.z-DEEP+0.75,Shaper.PAINT,Color("dfe6e4"))
		s.box(x+0.28,F+0.8,o.z-DEEP+0.12,x+3.22,F+0.84,o.z-DEEP+0.78,Shaper.TERRAZZO,Color("8f8a7d"))
		s.box(x+1.8,F+0.84,o.z-DEEP+0.2,x+2.55,F+0.92,o.z-DEEP+0.66,Shaper.GLOSS,Color("2b2e31"))
		for k in 2: s.lathe(Vector3(x+2.0+k*0.36,F+0.92,o.z-DEEP+0.43),[[0.1,0],[0.1,0.02],[0.05,0.03],[0,0.03]],14,Shaper.METAL,Color("5d6165"))
		s.lathe(Vector3(x+2.0,F+0.95,o.z-DEEP+0.43),[[0.09,0],[0.13,0.06],[0.13,0.14],[0,0.16]],16,Shaper.CHROME,Color("d5d8da"))
		s.box(x+0.45,1.5,o.z-DEEP+0.13,x+0.75,1.95,o.z-DEEP+0.33,Shaper.PAINT,Color("e4e2d8"))
		s.box(x+0.5,1.72,o.z-DEEP+0.33,x+0.7,1.84,o.z-DEEP+0.335,Shaper.PLAIN,Color("1c1d1f"))
		s.path([Vector3(x+0.7,1.5,o.z-DEEP+0.23),Vector3(x+0.7,1.25,o.z-DEEP+0.23),Vector3(x+1.3,1.25,o.z-DEEP+0.23)],0.018,8,Shaper.PAINT,WARN)
		s.path([Vector3(x+1.3,1.25,o.z-DEEP+0.23),Vector3(x+1.5,1.1,o.z-DEEP+0.32),Vector3(x+1.7,F+0.92,o.z-DEEP+0.3),Vector3(x+1.82,F+0.9,o.z-DEEP+0.32)],0.013,8,Shaper.PLAIN,Color("d98a2c"))
		# 桌子、床、柜子
		s.solid_box(x+4.6,F,o.z-DEEP+0.15,x+7.3,F+0.45,o.z-DEEP+2.1,Shaper.WOOD,Color("8d6440"))
		s.box(x+4.65,F+0.45,o.z-DEEP+0.2,x+7.25,F+0.6,o.z-DEEP+2.05,Shaper.CLOTH,[Color("b0524a"),Color("5f86a8"),Color("a8743c"),Color("6f8f5f")][i])
		s.box(x+6.6,F+0.6,o.z-DEEP+0.4,x+7.15,F+0.72,o.z-DEEP+1.8,Shaper.CLOTH,Color("efe9da"))
		s.solid_box(x+6.6,F,o.z-3.9,x+7.4,F+1.8,o.z-2.8,Shaper.WOOD,Color("a87a4c"))
		s.solid_box(x+4.4,F+0.68,o.z-3.4,x+5.6,F+0.72,o.z-2.6,Shaper.WOOD,Color("a87a4c"))
		for q in [[4.45,-3.35],[5.5,-3.35],[4.45,-2.7],[5.5,-2.7]]: s.box(x+q[0],F,o.z+q[1],x+q[0]+0.05,F+0.68,o.z+q[1]+0.05,Shaper.WOOD,Color("8d6440"))
		s.lathe(Vector3(x+4.8,F+0.72,o.z-3.0),[[0.05,0],[0.05,0.1],[0,0.1]],14,Shaper.GLOSS,Color("e9ecec"))
		# 暖气片在窗户底下
		for k in 14: s.box(x+3.9+k*0.16,F+0.14,o.z-0.36,x+4.02+k*0.16,F+0.74,o.z-0.22,Shaper.PAINT,Color("eceae2"))
		s.path([Vector3(x+6.1,F+0.68,o.z-0.29),Vector3(x+6.5,F+0.68,o.z-0.29),Vector3(x+6.5,F,o.z-0.29)],0.022,8,Shaper.PAINT,Color("eceae2"))
		s.path([Vector3(x+3.9,F+0.2,o.z-0.29),Vector3(x+3.7,F+0.2,o.z-0.29),Vector3(x+3.7,F,o.z-0.29)],0.022,8,Shaper.PAINT,Color("eceae2"))
		Parts.lit(s,x+3.6,2.86,o.z-3.6,x+4.0,2.95,o.z-3.2,Color("ffe6bf"),1.5)
	# 院子里：晾衣绳、长凳、一棵枣树、调压箱
	for x: float in [-92,-84]: s.solid_box(x-0.04,F,-20.04,x+0.04,2.1,-19.96,Shaper.METAL,STEEL)
	s.tube(Vector3(-92,2.05,-20),Vector3(-84,2.05,-20),0.008,0.008,4,Shaper.PLAIN,DARK)
	for k in 5: s.box(-91+k*1.4,1.15,-20.01,-90.1+k*1.4,2.05,-19.99,Shaper.CLOTH,[Color("5f86a8"),Color("efe9da"),Color("b0524a"),Color("8fa86f"),Color("d9b04f")][k])
	s.solid_box(-79,F+0.4,-23.5,-76.6,F+0.46,-23.0,Shaper.WOOD,Color("a87a4c"))
	for x: float in [-78.8,-77]: s.box(x,F,-23.45,x+0.08,F+0.4,-23.05,Shaper.WOOD,Color("8d6440"))
	s.solid_box(-63.6,F,-19.4,-62.4,1.6,-18.4,Shaper.PAINT,WARN)
	s.box(-63.62,1.6,-19.42,-62.38,1.7,-18.38,Shaper.PAINT,DARK)
	s.path([Vector3(-63,0.4,-19.4),Vector3(-63,0.4,-20.2),Vector3(-63,F-0.05,-20.2)],0.05,8,Shaper.PAINT,WARN)

func _mill(s: Shaper) -> void:
	s.solid_box(MILL.x-5,-0.3,MILL.z-4,MILL.x+5,F,MILL.z+9,Shaper.CONCRETE,Color("a5a39a"))
	s.solid_box(4.5,-0.3,-97,MILL.x-5,F,-92.5,Shaper.CONCRETE,Color("77766f"))
	s.lathe(MILL,[[2.6,F],[2.6,0.4],[1.75,0.4],[1.6,TOP],[1.35,HUB-1.0]],32,Shaper.PAINT,Color("eef0ee"))
	for k in 6:
		s.at(MILL.x,0,MILL.z,k*TAU/12)
		s.col(-1.65,0,-0.45,1.65,HUB-1,0.45)
		s.pop()
	# 平台一圈，梯子口在 +Z
	var ring := 3.0
	for k in 24:
		var a := Vector2.from_angle(k*TAU/24)
		var b := Vector2.from_angle((k+1)*TAU/24)
		var y := TOP
		s.quad(MILL+Vector3(a.x*1.5,y,a.y*1.5),MILL+Vector3(b.x*1.5,y,b.y*1.5),MILL+Vector3(b.x*ring,y,b.y*ring),MILL+Vector3(a.x*ring,y,a.y*ring),Vector3.UP,Shaper.METAL,STEEL)
		s.quad(MILL+Vector3(a.x*1.5,y-0.1,a.y*1.5),MILL+Vector3(b.x*1.5,y-0.1,b.y*1.5),MILL+Vector3(b.x*ring,y-0.1,b.y*ring),MILL+Vector3(a.x*ring,y-0.1,a.y*ring),Vector3.DOWN,Shaper.METAL,STEEL)
		s.tube(MILL+Vector3(a.x*ring,y-0.05,a.y*ring),MILL+Vector3(b.x*ring,y-0.05,b.y*ring),0.07,0.07,6,Shaper.METAL,WARN)
		for h: float in [0.55,1.1]: s.tube(MILL+Vector3(a.x*ring,y+h,a.y*ring),MILL+Vector3(b.x*ring,y+h,b.y*ring),0.025,0.025,6,Shaper.PAINT,WARN)
		s.tube(MILL+Vector3(a.x*ring,y,a.y*ring),MILL+Vector3(a.x*ring,y+1.1,a.y*ring),0.022,0.022,6,Shaper.PAINT,WARN)
		s.at(MILL.x,0,MILL.z,(k+0.5)*TAU/24)
		s.col(-0.45,y,ring-0.03,0.45,y+1.3,ring+0.06)
		s.pop()
	s.col(MILL.x-ring,TOP-0.12,MILL.z-ring,MILL.x+ring,TOP,MILL.z+ring)
	# 直梯贴在塔筒 +Z 面
	for x: float in [-0.24,0.24]: s.box(MILL.x+x-0.03,F+0.4,MILL.z+1.76,MILL.x+x+0.03,TOP,MILL.z+1.82,Shaper.METAL,STEEL)
	for k in int(TOP/0.3)-1: s.tube(MILL+Vector3(-0.24,0.7+k*0.3,1.79),MILL+Vector3(0.24,0.7+k*0.3,1.79),0.014,0.014,6,Shaper.METAL,STEEL)
	# 塔节接缝、底部色带及机舱散热格栅
	for y: float in [0.42,1.12,1.5,8,16,24]:
		var radius := 1.77-0.15*y/TOP
		s.lathe(MILL,[[radius,y],[radius,y+(0.63 if y<1 else 0.12)]],32,Shaper.INDUSTRIAL_PAINT,Color("368b94") if y<2 else STEEL)
	for side: float in [-1,1]:
		for k in 8:
			var z := MILL.z-3.24+k*0.23
			s.box(MILL.x+side*1.31-0.025,HUB-0.52,z,MILL.x+side*1.31+0.025,HUB+0.65,z+0.13,Shaper.METAL,DARK)
	# 机舱
	s.box(MILL.x-1.3,HUB-1.1,MILL.z-3.6,MILL.x+1.3,HUB+1.2,MILL.z+2.2,Shaper.PAINT,Color("eef0ee"))
	s.box(MILL.x-0.9,HUB+1.2,MILL.z-3.2,MILL.x+0.9,HUB+1.4,MILL.z-1.0,Shaper.PAINT,Color("d9dcda"))
	# 警示牌、箱变
	for x: float in [-1.3,1.2]: s.box(MILL.x+x,F,MILL.z+3,MILL.x+x+0.08,1.3,MILL.z+3.05,Shaper.METAL,DARK)
	s.box(MILL.x-1.4,1.3,MILL.z+3,MILL.x+1.4,2.1,MILL.z+3.05,Shaper.PAINT,WARN)
	s.solid_box(MILL.x+2.6,F,MILL.z+4,MILL.x+4.4,2.2,MILL.z+6,Shaper.PAINT,Color("5e7f73"))

func _array(s: Shaper) -> void:
	# 从主路进观测台、再到组件区的铺装步道
	s.solid_box(4.5,-0.3,-71.9,16,F,-67.5,Shaper.SLAB,Color("a59f90"))
	s.box(8,0,-72.1,16,F,-71.85,Shaper.CONCRETE,STEEL)
	s.solid_box(8,-0.3,-92.5,40,F,-72,Shaper.INDUSTRIAL_ASPHALT,Color("817f78"))
	var cells := PlaneMesh.new()
	cells.size = Vector2(4.48,1.6)
	var coating := ShaderMaterial.new()
	coating.shader = preload("res://着色器/光伏电池.gdshader")
	cells.material = coating
	for z: float in [-86,-82.3,-78.6]:
		s.box(10,F,z,34,F+0.009,z+0.085,Shaper.PLAIN,WARN)
	for x: float in [10,33.9]:
		s.box(x,F,-86,x+0.1,F+0.009,-78.6,Shaper.PLAIN,WARN)
	for i in PANELS:
		var p := _panel_at(i)
		Detail.solar(self,s,p,cells)
		s.push(Transform3D(Basis(Vector3.RIGHT,0.5),p))
		s.box(-2.3,-0.05,-0.85,2.3,0.0,0.85,Shaper.CHROME,STEEL)
		s.box(-2.24,0.0,-0.8,2.24,0.015,0.8,Shaper.GLOSS,Color("1d3152"))
		for dx: float in [-1.12,0,1.12]:
			s.box(dx-0.014,0.015,-0.8,dx+0.014,0.02,0.8,Shaper.SATIN_STEEL,STEEL)
		s.pop()
		for x: float in [-1.8,1.8]:
			s.solid_box(p.x+x-0.05,F,p.z-0.65,p.x+x+0.05,p.y+0.28,p.z-0.55,Shaper.METAL,STEEL)
			s.box(p.x+x-0.05,F,p.z+0.5,p.x+x+0.05,p.y-0.3,p.z+0.6,Shaper.METAL,STEEL)
		s.col(p.x-2.3,F,p.z-0.75,p.x+2.3,p.y+0.1,p.z+0.6)
	s.solid_box(9,F,-74.4,9.12,2.4,-73.2,Shaper.PAINT,DARK)

func _panel_at(i: int) -> Vector3: return ARRAY+Vector3((i%4)*5.4,1.05,-(i/4)*4.6)

func _turning() -> void:
	_rotor.position = MILL+Vector3(0,HUB,-4.2)   # 叶片在背着梯子那面
	add_child(_rotor)
	var s := Shaper.quick()
	s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3.ZERO))
	s.lathe(Vector3(0,-0.4,0),[[0.95,0],[0.95,0.6],[0.7,1.2],[0,1.6]],20,Shaper.PAINT,Color("eef0ee"))
	s.pop()
	for k in 3:
		s.push(Transform3D(Basis(Vector3.BACK,k*TAU/3),Vector3.ZERO))
		var at := [[0.6,0.36,0.34],[2.5,0.75,0.22],[7,0.5,0.12],[11.6,0.25,0.07],[13.5,0.14,0.05]]
		for j in at.size()-1:
			var a: Array = at[j]
			var b: Array = at[j+1]
			s.hexa([Vector3(-a[1],a[0],-a[2]),Vector3(a[1]*0.7,a[0],0),Vector3(a[1]*0.7,a[0],a[2]*0.4),Vector3(-a[1],a[0],a[2]*0.6),Vector3(-b[1],b[0],-b[2]),Vector3(b[1]*0.7,b[0],0),Vector3(b[1]*0.7,b[0],b[2]*0.4),Vector3(-b[1],b[0],b[2]*0.6)],Shaper.PAINT,Color("eef0ee") if j<3 else Color("d2452f"))
		s.pop()
	var mi := s.build("风叶")
	mi.rotation.y = PI
	_rotor.add_child(mi)

# ───────── 里头 ─────────
func furnish() -> void:
	var service = preload("res://脚本/公用业务.gd").new()
	service.setup(self,"D2")
	for kind in ["D5","D6"]:
		var district = preload("res://脚本/公用业务.gd").new()
		district.setup(self,kind)
	_wind = AudioStreamPlayer3D.new()
	var a := HEAT.position
	main_ = Valve.make(self,"供水总阀",Vector3(a.x+5.8,F+1.25,a.y+5.36),_inner,0.22,RED)
	main_.rate = 0.13
	main_.put(0.5)
	main_.stuck = func() -> String: return "" if help.piece is Help.Warm and help.piece.stage=="调" else "田师傅：总阀别乱拧，一栋楼的暖气都看它"
	supply = Dial.make("供水温度",Vector3(a.x+6.4,F+1.7,a.y+5.3),_inner,0.0,0.17,Vector2(0.45,0.65))
	for i in 4: homes.append(_home(i))
	# 光伏板
	for i in PANELS:
		var p := _panel_at(i)
		var b := hold_spot(p-Vector3(0,0.6,0),Vector3(4.4,1.3,1.5),func() -> String: return help.piece.panel_words(i) if help.piece is Help.Panels else "光伏板")
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(4.46,0.004,1.58)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		mat.albedo_color = Color(Color("a08c68"),0.12)
		m.material = mat
		mi.mesh = m
		mi.transform = Transform3D(Basis(Vector3.RIGHT,0.5),Vector3(0,0.6,0)+Basis(Vector3.RIGHT,0.5)*Vector3(0,0.024,0))
		b.add_child(mi)
		panels.append([b,mat,1.0])
	watts = _word("",Vector3(9.14,1.7,-73.8),0.28,Color("8ff0b0"),PI/2,_inner)
	# 塔筒法兰上的四颗大螺栓，绕着平台一圈
	for k in 4:
		var ang := PI*0.3+k*PI*0.47
		var out := Vector3(sin(ang),0,cos(ang))
		var at := MILL+Vector3(0,TOP+0.75,0)+out*1.62
		var n := Node3D.new()
		n.position = at
		n.rotation.y = ang
		_inner.add_child(n)
		var s := Shaper.quick()
		s.box(-0.35,-0.25,-0.1,0.35,0.25,0.0,Shaper.PAINT,Color("d9dcda"))
		n.add_child(s.build("法兰"))
		s = Shaper.quick()
		s.tube(Vector3(0,0,0),Vector3(0,0,0.09),0.11,0.11,6,Shaper.METAL,Color("8f979a"),true)
		s.tube(Vector3(0,0,0.09),Vector3(0,0,0.16),0.05,0.05,12,Shaper.CHROME,STEEL,true)
		s.box(-0.012,0.0,0.09,0.012,0.11,0.094,Shaper.PLAIN,RED)
		var nut := s.build("螺母")
		n.add_child(nut)
		var sp := hold_spot(Vector3(0,-0.35,0.12),Vector3(0.6,0.7,0.4),func() -> String: return help.piece.bolt_words(k) if help.piece is Help.Mill else "塔筒的螺栓",n)
		bolts.append([sp,nut])
	var foot := Spot.make(_inner,MILL+Vector3(0,0.5,1.75),Vector3(0.7,1.9,0.3),"",func() -> void: _up(false))
	foot.words = func() -> String: return "爬上风机，二十六米"
	var top := Spot.make(_inner,MILL+Vector3(0,TOP+0.02,1.75),Vector3(0.7,1.2,0.3),"",func() -> void: _up(true))
	top.words = func() -> String: return "顺梯子下去"
	_wind.stream = load("res://资源/声音/engine.wav")
	_wind.pitch_scale = 0.35
	_wind.volume_db = -22
	_wind.max_distance = 70
	_wind.position = MILL+Vector3(0,HUB,0)
	_inner.add_child(_wind)
	_wind.play()
	for i in 4:
		_light(ROW+Vector3(i*WIDE+3.8,2.6,-3.4),6.5,1.2)
		_light(ROW+Vector3(i*WIDE+2.17,1.73,-DEEP+0.56),1.65,0.82).light_color = Color("ffe6bb")
	_light(Vector3(a.x+5.5,3.2,a.y+6),8,1.6)
	help.dress()

func _up(high: bool) -> void:
	if not braked:
		hud.say("郝工：叶片转着呢，可不敢上！　要上去先跟我说，我把闸刹了",4)
		return
	climb.start(MILL+Vector3(0,F+0.4,2.28),TOP-F-0.4,0.0,Vector3.UP,MILL+Vector3(0.9,TOP+0.05,2.35),high)

func _help() -> void: if hud: hud._help(8)

func _home(i: int) -> Home:
	var h := Home.new()
	h.o = ROW+Vector3(i*WIDE,0,0)
	var o := h.o
	h.tap = Valve.make(self,"放气阀",o+Vector3(3.84,F+0.7,-0.42),_inner,0.05,Color("c9a24a"),PI)
	h.tap.rate = 0.9
	h.tap.stuck = func() -> String: return "" if help.piece is Help.Warm and help.piece.stage=="查" else "人家的暖气片，好好的别拧"
	h.gas = Valve.make(self,"灶前阀",o+Vector3(1.3,1.25,-DEEP+0.27),_inner,0.055,WARN)
	h.gas.rate = 1.2
	h.gas.put(1.0)
	h.gas.stuck = func() -> String: return "" if help.piece is Help.Gas and help.piece.homes.has(i) else "别人家的气，别乱动"
	# 三处接头和冒的泡
	for k in 3:
		var at: Vector3 = o+[Vector3(0.7,1.36,-DEEP+0.25),Vector3(1.5,1.06,-DEEP+0.34),Vector3(1.86,F+0.93,-DEEP+0.4)][k]
		var sp := hold_spot(at-Vector3(0,0.09,0),Vector3(0.2,0.18,0.24),func() -> String: return help.piece.joint_words(i,k) if help.piece is Help.Gas else "燃气管接头")
		var many: Array[MeshInstance3D] = []
		for q in 6:
			var b := lamp(Vector3(0.03*cos(q*1.9),0.09+0.02*sin(q*2.7),0.045+0.012*(q%2)),0.016,sp)
			var m: StandardMaterial3D = b.mesh.material
			m.emission_enabled = false
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.95,0.98,1,0.6)
			m.roughness = 0.05
			b.hide()
			many.append(b)
		h.bubbles.append([sp,many])
	# 会开的那半扇窗
	h.pane = Node3D.new()
	h.pane.position = o+Vector3(3.66,0.95,0)
	_inner.add_child(h.pane)
	var s := Shaper.quick()
	s.glass(Vector3(0,0,0),Vector3(1.31,0,0),Vector3(1.31,1.35,0),Vector3(0,1.35,0),Vector3.BACK)
	for q in [[0,0,1.31,0.05],[0,1.3,1.31,1.35],[0,0,0.05,1.35],[1.26,0,1.31,1.35]]: s.box(q[0],q[1],-0.03,q[2],q[3],0.03,Shaper.WOOD,Color("e9e6da"))
	h.pane.add_child(s.build("窗扇"))
	var win := Spot.make(_inner,o+Vector3(4.3,1.0,-0.12),Vector3(1.2,1.2,0.16),"",func() -> void:
		h.window = not h.window
		Foley.play(h.pane,Foley.DOOR,-12,1.4))
	win.words = func() -> String: return "关上窗户" if h.window else "开窗通风"
	h.meter = _word("",o+Vector3(2.75,1.6,-0.16),0.16,Color("c8352a"),PI,_inner)
	s = Shaper.quick()
	s.box(-0.2,-0.13,-0.02,0.2,0.13,0,Shaper.PLAIN,Color("f7f7f2"))
	_put(s,"温度计",o+Vector3(2.75,1.6,-0.125))
	var read := Spot.make(_inner,o+Vector3(2.75,1.42,-0.2),Vector3(0.5,0.4,0.16),"",func() -> void: if help.piece is Help.Warm: help.piece.read(i))
	read.words = func() -> String: return "量量这屋多少度" if help.piece is Help.Warm else "墙上的温度计"
	h.drip = lamp(o+Vector3(3.84,F+0.6,-0.5),0.018,_inner)
	tone(h.drip,Color("7fb8d8"),0.3)
	h.drip.hide()
	return h

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	super(dt)
	if not world: return
	if help.piece: help.tick(dt)  # 瞬间离开园区时也要收工
	climb.tick(dt)
	var gust: float = 0.55+0.6*clampf(world.day_night.climate.x,0,1)
	spin = move_toward(spin,0.0 if braked else gust,dt*0.35)
	_rotor.rotate_z(-spin*dt*1.7)
	if _cups:
		_cups.rotate_y(gust*dt*4.5)
		_beacon.visible = night and Time.get_ticks_msec()%2000<450

func work(dt: float, _here: Vector3) -> void:
	main_.run(dt)
	var winter := warm_season() or help.piece is Help.Warm
	supply.value = lerpf(supply.value,0.1+0.9*main_.open if winter else 0.08,1-exp(-dt*3))
	for h in homes:
		h.tap.run(dt)
		h.gas.run(dt)
		h.pane.rotation.y = lerp_angle(h.pane.rotation.y,1.2 if h.window else 0.0,1-exp(-dt*5))
		var goal := 7.0+(15.0 if winter else 12.0)*h.warm-(6.5 if h.window else 0.0)
		h.temp = lerpf(h.temp,goal,1-exp(-dt*0.5))
		h.meter.text = "%.0f℃"%h.temp
		if h.air and h.tap.open>0.5: h.warm = move_toward(h.warm,0.65,dt*0.12)
		h.drip.visible = h.tap.open>0.5 and (not h.air or h.warm>=0.64)
		if h.drip.visible: h.drip.position.y = F+0.6-0.45*fposmod(Time.get_ticks_msec()*0.002,1.0)
	var got := 0.0
	for q in panels: got += q[2]
	var sun: float = clampf(world.day_night.sun_height/40.0,0,1)
	watts.text = "光伏　%.1f 千瓦\n风机　%d 千瓦"%[got*0.52*sun,roundi(spin*180)]
	_wind.volume_db = lerpf(-40,-20,clampf(spin,0,1))

func warm_season() -> bool: return load("res://脚本/热电厂.gd").heating(world.day_night.date)

func _chat(i: int) -> void:
	if i<3: help.talk(folk[i][0])
	else: super(i)

func busy(a: Node3D, title: String, t: float) -> void:
	if title=="郝工": a.head.rotation.x = 0.35 if fposmod(t*0.1,1.0)<0.5 else 0.0
	a.reach(1,Vector3(0.22,0.98+0.04*sin(t*1.5+a.position.x),-0.32))
