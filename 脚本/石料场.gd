extends "res://脚本/单位.gd"
## 苍岚山石料场：山脚挖进去的一个坑。后墙是一层层台阶，放炮塌下来的毛石堆在西边，破碎机在东边，出来的石子从料斗漏进车里，过了磅上路。
## 坐标是场子自己的：+Z 朝南往山外，x 往东，原点在坑底当中，坑底 x -60 到 60、z -50 到 62，大门在 z 56，公路在 z 130。山怎么挖的在 矿坑地形.gd。
## 应聘、换装、派活、结账在 岗位.gd，几样活在 石料场活计.gd。
const Work := preload("res://脚本/石料场活计.gd")
const Pit := preload("res://脚本/矿坑地形.gd")
const Tipper := preload("res://脚本/自卸车.gd")
const Bulk := preload("res://脚本/大宗货.gd")
const Supply := preload("res://脚本/供货链账.gd")
const Loader := preload("res://脚本/装载机.gd")
const Hose := preload("res://脚本/水枪.gd")
const Fire := preload("res://脚本/火场.gd")
const Street := preload("res://脚本/街上.gd")
const Sound := preload("res://脚本/东院生气.gd")
const Mine := preload("res://脚本/矿区陈设.gd")
const Equipment := preload("res://脚本/矿区设备.gd")
const Scenery := preload("res://脚本/矿区场景.gd")
const Detail := preload("res://脚本/矿区近景.gd")
const MiningCrew := preload("res://脚本/矿区班组.gd")
const NAME := "苍岚山石料场"
const G := 0.12                            # 院里铺平的地方
const YELLOW := Color("e8b21f")
const RED := Color("c8352a")
const STONE := [Color("a9a398"),Color("8f897e"),Color("bdb6a8")]
const PILE := Vector3(-28,0,-22)           # 毛石堆，装载机从这儿铲
const PILE_HALF := Vector2(10,9)
const PARK := Transform3D(Basis.IDENTITY,Vector3(-30,0.02,12))
const BAY := Vector3(3,0,-21)              # 等着装的车停这儿
const CHUTE := Vector3(30,0,0)             # 料斗底下
const LEVEL := 0.05                        # 公路面
const SCALE := Vector3(8,G,34)             # 地磅当中
const BUTTONS := Vector3(11.4,G,34)
const HOUSE := Rect2(13,30,6,8)            # 磅房
const HOSE := Vector3(-12,0,8)             # 水枪桩
const FUSE := Vector3(-14,0,1.5)           # 老郑的起爆箱
const LINE := -10.0                        # 警戒线
const POSTS := [Vector3(-42,0,LINE),Vector3(-15,0,LINE),Vector3(16,0,LINE),Vector3(38,0,LINE)]
const FACE := Rect2(-34,-54,56,12)         # 炮眼打在这一段后墙
const GRID := Vector2(-6,-6)               # 洒水的地面格子从哪儿起，一格两米
const COLS := 10
const ROWS := 14
const ASK := ["来找活的？矿上的活干过没有？","那规矩你懂，先戴帽子后进场。","能学。头一条：先戴帽子后进场。","早七点到晚六点，底薪四十五，一件二十来块，当天结现钱。先干一样我看看？"]
const NO_TRIAL := "这会儿没有能让你上手的，过会儿再来"
const PITCH := "洒水压灰、过磅、拉警戒线，干熟了开装载机。底薪四十五，一件二十来块，当天结。满十八就行，不看学历"
const SKILLED := 4                         # 干够几件才让上装载机
## 工友：[名字, 女, 年纪, 种子, 站哪儿, 朝哪]
const MATES := [["大奎",false,34,71,Vector3(-26,0,15.5),PI*0.9],["姚姐",true,41,72,Vector3(15.2,G,32.2),PI*0.5],["老郑",false,55,73,Vector3(-15.2,0,2.6),PI]]
const CHAT := {
	"大奎":["斗别举着跑，重心一高，拐弯就翻","铲石头得贴着地拱，光使蛮劲，后轮要翘起来的","装车先装前头，再装后头，车才走得稳","我媳妇说我睡觉都在扳操纵杆"],
	"姚姐":["牌子上是净重，车皮我都扣过了","门上写多少就是多少，多一两也不让走","上个月拦下一个超五吨的，后来他还专门回来谢我","石子大多拉去东篱水泥厂，两个钟头到"],
	"老郑":["放炮这行，胆大的干不长","响完得等烟散，还得数炮，少一声都不能进去","年轻时候一天放三回，如今两三天才一回","石头裂没裂，听声就知道"]}

class Haul:
	var body                   # 自卸车.gd
	var stage := ""            # 来、装、等磅、磅、走、退
	var t := 0.0
	var mine := false          # 是活里要用的，不走自动的那一套
	var stuck := 0.0
	var ghost                  # 上了公路，车流里的替身，街车看见了会让
	var supply_ref := ""
	var supply_id := -1
	var supply_legal := false
	var supply_departed := false

var flow: Node3D              # 街上.gd，公路上的车流
var loader: CharacterBody3D
var gun := Hose.new()
var hauls: Array[Haul] = []
var weighing                   # 正在过磅的那件活
var blasting := false
var mates := []
var mine_crew := MiningCrew.new()
var _stone := MeshInstance3D.new()
var _spoil: Array[Node3D] = []
var _cells := PackedFloat32Array()   # 0 干，1 透
var _dusty := MultiMeshInstance3D.new()
var _board: Label3D
var _lights := {}
var _gravel: CPUParticles3D
var _smoke: CPUParticles3D
var _wheel: MeshInstance3D
var _belt: Array[Node3D] = []
var _noise := {}
var _tape: Array[MeshInstance3D] = []
var _tape_on := 0
var _tape_held := false
var _hiker: Errands.Walker
var _hiker_way: Array = []
var _driver: Errands.Walker
var _next := 4.0
var _made := 0
var _last := ""
var _slow := 0.0
var _step := 0.0
var _told := ""
var _warned := -99.0
var _shake := 0.0
var _crusher_dust: CPUParticles3D
var _crusher_status: Label3D
var _route_lamp: OmniLight3D
var _hopper_flood: SpotLight3D
var _plant_flood: SpotLight3D

func _init() -> void:
	name = NAME
	boss = "贺矿长"
	shift = Vector2(6.5,18.5)
	gate = Vector3(4,0,118)
	doorway = 9.0
	position = Pit.SITE+Vector3.UP*Pit.LEVEL
	_cells.resize(COLS*ROWS)

# ───────── 搭起来 ─────────
func build() -> void:
	process_physics_priority = 5
	_yard()
	_house()
	_plant()
	_work_routes()
	_piles()
	_cordon_posts()
	loader = Loader.make()
	loader.transform = PARK
	add_child(loader)
	loader.initial_transform = PARK
	loader.moved = _loader_moved
	loader.allowed = func() -> String:
		if not post.duty: return "装载机是场里的，换上工服才能开"
		if post.row().count<SKILLED: return "大奎：先干熟了再说，这家伙一斗七八吨，不是闹着玩的"
		return "" if not blasting else "要放炮了，先别动车"
	gun.station = self
	add_child(gun)
	gun.build()
	_people()
	mine_crew.setup(self,"B1",Vector3(22.0,G,46.0))
	_marks()
	_dusts()
	_sounds()
	if world: _changed()

func _work_routes() -> void:
	var s := Shaper.quick()
	Mine.walkway(s,Vector3(12.8,0.076,55.1),Vector3(12.8,0.076,40.3),1.45,Color("676f65"))
	Mine.walkway(s,Vector3(12.8,0.076,40.3),Vector3(16.5,0.076,40.3),1.45,Color("676f65"))
	Mine.walkway(s,Vector3(52.9,0.075,24),Vector3(52.9,0.075,-28),1.7,Color("686f66"))
	Mine.rail(s,Vector3(51.55,0.07,-28),Vector3(51.55,0.07,12))
	Mine.mast(s,Vector3(50,0.07,21),6.6,Color("ffe0af"))
	_route_lamp = _lamp(Vector3(50,6.4,21.54),23,6.5)
	_route_lamp.distance_fade_begin = 95
	_route_lamp.hide()
	_lamps.erase(_route_lamp)
	s.solid_box(19.5,0.07,10.9,19.7,2.0,11.09,Shaper.METAL,STEEL)
	s.solid_box(22.9,0.07,10.9,23.1,2.0,11.09,Shaper.METAL,STEEL)
	s.box(19.43,1.32,10.96,23.17,2.6,11.10,Shaper.CORRUGATED,Color("314e48"))
	s.box(19.43,1.32,11.10,23.17,1.41,11.13,Shaper.PAINT,YELLOW)
	_done(s,"磅房人行引导与破碎工区")
	_word("破碎 · 筛分 · 装车",Vector3(21.3,2.29,11.14),0.28)
	_crusher_status = _word("设备待机",Vector3(21.3,1.77,11.14),0.20)
	_crusher_dust = Mine.dust(Vector3(43.1,7.1,-34.2),Color("c6b9a4"))
	_crusher_dust.visibility_range_end = 125
	add_child(_crusher_dust)

func _yard() -> void:
	var s := Shaper.quick()
	# 地磅：一块钢板压在坑上，两头斜坡
	s.solid_box(SCALE.x-1.75,-0.3,SCALE.z-7,SCALE.x+1.75,G,SCALE.z+7,Shaper.METAL,Color("6f757a"))
	for x: float in [-1.75,1.6]: s.box(SCALE.x+x,G,SCALE.z-7,SCALE.x+x+0.15,G+0.05,SCALE.z+7,Shaper.PLAIN,YELLOW)
	for k in 6: s.box(SCALE.x-1.6,G,SCALE.z-6+k*2.4,SCALE.x+1.6,G+0.004,SCALE.z-5.95+k*2.4,Shaper.METAL,DARK)
	for d: float in [-1,1]:
		var a := SCALE.z+d*7
		var b := SCALE.z+d*9.5
		var up := Vector3(0,1,-d*0.05).normalized()
		s.quad(Vector3(SCALE.x-1.75*d,G,a),Vector3(SCALE.x+1.75*d,G,a),Vector3(SCALE.x+1.75*d,0.01,b),Vector3(SCALE.x-1.75*d,0.01,b),up,Shaper.CONCRETE,Color("8f8c84"))
	# 灯桩：两个按钮，头上红绿灯
	s.solid_box(BUTTONS.x+0.35,0,BUTTONS.z-0.4,BUTTONS.x+0.55,G+1.35,BUTTONS.z+0.4,Shaper.PAINT,YELLOW)
	s.tube(Vector3(BUTTONS.x+0.45,G+1.3,BUTTONS.z),Vector3(BUTTONS.x+0.45,3.5,BUTTONS.z),0.05,0.05,10,Shaper.METAL,DARK,true)
	s.box(BUTTONS.x+0.25,2.6,BUTTONS.z-0.2,BUTTONS.x+0.65,3.55,BUTTONS.z+0.2,Shaper.PAINT,DARK)
	# 大门：两根柱子、门头、抬着的栏杆、门口的规矩牌
	for x: float in [-7.5,15.5]: s.solid_box(x-0.5,0,55.5,x+0.5,5.6,56.5,Shaper.CONCRETE,Color("b9b2a2"))
	s.box(-8,5.6,55.4,16,6.9,56.6,Shaper.PAINT,Color("355a48"))
	for q in [[-60,-8],[16,60]]:   # 两边的铁丝网
		var n := int((q[1]-q[0])/4)
		for k in n+1:
			var x := lerpf(q[0],q[1],k/float(n))
			s.box(x-0.05,0,55.95,x+0.05,2.1,56.05,Shaper.CONCRETE,Color("a9a69c"))
		for y: float in [0.5,1.0,1.5,2.0]: s.box(q[0],y,55.99,q[1],y+0.02,56.01,Shaper.METAL,STEEL)
		s.col(q[0],0,55.95,q[1],2.1,56.05)
	for x: float in [17.2,20.8]: s.solid_box(x-0.05,0,57.4,x+0.05,2.6,57.5,Shaper.PAINT,DARK)
	s.solid_box(17.2,1.0,57.42,20.8,2.5,57.48,Shaper.PAINT,Color("355a48"))
	for x: float in [-13.8,-10.2]: s.solid_box(x-0.05,0,57.4,x+0.05,2.6,57.5,Shaper.PAINT,DARK)
	s.solid_box(-13.8,0.9,57.42,-10.2,2.5,57.48,Shaper.PAINT,YELLOW)
	# 水桩：黄桩子、盘着的水带、水箱
	s.solid_box(HOSE.x-0.15,0,HOSE.z-0.15,HOSE.x+0.15,1.25,HOSE.z+0.15,Shaper.PAINT,YELLOW)
	s.tube(Vector3(HOSE.x+0.15,0.8,HOSE.z),Vector3(HOSE.x+0.4,0.8,HOSE.z),0.32,0.32,18,Shaper.PLAIN,Color("a63a28"),true)
	s.solid_box(HOSE.x-3.4,0,HOSE.z-1.2,HOSE.x-0.8,0.3,HOSE.z+1.2,Shaper.CONCRETE,Color("8f8c84"))
	s.tube(Vector3(HOSE.x-2.1,0.3,HOSE.z),Vector3(HOSE.x-2.1,2.5,HOSE.z),1.05,1.05,22,Shaper.PAINT,Color("3d78a8"),true)
	s.col(HOSE.x-3.1,0.3,HOSE.z-1,HOSE.x-1.1,2.5,HOSE.z+1)
	# 起爆箱
	s.solid_box(FUSE.x-0.35,0,FUSE.z-0.25,FUSE.x+0.35,0.6,FUSE.z+0.25,Shaper.WOOD,Color("a87a4c"))
	s.box(FUSE.x-0.2,0.6,FUSE.z-0.14,FUSE.x+0.2,0.82,FUSE.z+0.14,Shaper.PAINT,RED)
	# 装载机的车位
	for q in [[-33.6,9.8,-26,9.92],[-33.6,14.1,-26,14.22],[-33.6,9.8,-33.48,14.22]]: s.box(q[0],0.01,q[1],q[2],0.03,q[3],Shaper.PLAIN,WHITE)
	_done(s,"场子")
	_word("苍 岚 山 石 料 场",Vector3(4,6.25,56.63),0.8)
	_word("进场必须戴安全帽",Vector3(-12,2.05,57.5),0.3,DARK)
	_word("放炮时听哨，退到警戒线外\n车辆先行，人走两边",Vector3(-12,1.4,57.5),0.17,DARK)
	_word("按绿灯放行\n按红灯退回",Vector3(BUTTONS.x+0.34,G+0.62,BUTTONS.z),0.13,DARK,-PI/2)
	_red_paper(Transform3D(Basis.IDENTITY,Vector3(19,1.76,57.5)),"招 小 工","早七点到晚六点\n底薪 45　一件 20 来块\n满十八　不看学历　当天结\n进门右手磅房找贺矿长")
	for q in [["绿",Color("35c46a"),2.85],["红",Color("e2402f"),3.3]]:
		var mi := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.13
		ball.height = 0.26
		mi.mesh = ball
		mi.position = Vector3(BUTTONS.x+0.24,q[2],BUTTONS.z)
		var m := StandardMaterial3D.new()
		m.albedo_color = q[1].darkened(0.6)
		m.emission = q[1]
		mi.material_override = m
		add_child(mi)
		_lights[q[0]] = m

## 磅房：x 13 到 19，z 30 到 38，窗朝地磅，门朝南
func _house() -> void:
	var s := Shaper.quick()
	var a := HOUSE.position
	var b := HOUSE.end
	var wall := Color("e6e0d0")
	s.solid_box(a.x,0,a.y,b.x,G,b.y,Shaper.FLOOR_TILE,Color("bdb8aa"))
	s.wall_z(a.y,b.y,a.x,0.2,G,3.1,[[32.4,35.6,1.05,2.4]],Shaper.PLASTER,wall)
	s.wall_z(a.y,b.y,b.x,0.2,G,3.1,[],Shaper.PLASTER,wall)
	s.wall_x(a.x,b.x,a.y,0.2,G,3.1,[],Shaper.PLASTER,wall)
	s.wall_x(a.x,b.x,b.y,0.2,G,3.1,[[14.2,15.6,G,2.4],[16.4,18.4,1.05,2.4]],Shaper.PLASTER,wall)
	s.solid_box(a.x-0.4,3.1,a.y-0.4,b.x+0.4,3.28,b.y+1.3,Shaper.CORRUGATED,Color("5a7f9a"))
	s.glass(Vector3(a.x,1.05,32.4),Vector3(a.x,1.05,35.6),Vector3(a.x,2.4,35.6),Vector3(a.x,2.4,32.4),Vector3.LEFT)
	s.glass(Vector3(16.4,1.05,b.y),Vector3(18.4,1.05,b.y),Vector3(18.4,2.4,b.y),Vector3(16.4,2.4,b.y),Vector3.BACK)
	s.col(a.x-0.05,1.05,32.4,a.x+0.05,2.4,35.6)
	s.col(16.4,1.05,b.y-0.05,18.4,2.4,b.y+0.05)
	# 窗下的磅台、矿长的桌椅
	s.solid_box(13.2,G+0.7,32.4,13.9,G+0.76,35.6,Shaper.WOOD,Color("a87a4c"))
	for z: float in [32.5,35.4]: s.box(13.25,G,z,13.85,G+0.7,z+0.08,Shaper.WOOD,Color("8d6440"))
	s.box(13.3,G+0.76,33.7,13.7,G+1.05,34.3,Shaper.PAINT,DARK)
	s.solid_box(16.3,G+0.7,34.2,17.9,G+0.76,35.0,Shaper.WOOD,Color("a87a4c"))
	for x: float in [16.35,17.75]: s.box(x,G,34.25,x+0.1,G+0.7,34.95,Shaper.WOOD,Color("8d6440"))
	s.box(16.9,G+0.36,33.3,17.3,G+0.42,33.7,Shaper.WOOD,Color("8d6440"))
	for q in [[16.92,33.32],[17.22,33.32],[16.92,33.62],[17.22,33.62]]: s.box(q[0],G,q[1],q[0]+0.05,G+0.36,q[1]+0.05,Shaper.WOOD,Color("8d6440"))
	s.lathe(Vector3(17.6,G+0.76,34.5),[[0.05,0],[0.055,0.12],[0.05,0.12],[0,0.1]],14,Shaper.GLOSS,Color("e9eef0"))
	s.box(16.5,G+0.76,34.4,16.8,G+0.79,34.8,Shaper.PLAIN,Color("e8e4d4"))
	# 更衣柜，柜顶一排安全帽
	for i in 4:
		var z := 35.4+i*0.62
		s.solid_box(18.35,G,z,18.85,G+1.85,z+0.6,Shaper.PAINT,Color("8fa7a0"))
		s.box(18.335,G+0.06,z+0.02,18.35,G+1.8,z+0.58,Shaper.PAINT,Color("9db5ae"))
		s.ell(Vector3(18.6,G+1.86,z+0.3),Vector3(0.15,0.14,0.13),14,6,Shaper.GLOSS,YELLOW if i!=1 else RED)
	Parts.lit(s,15,3.02,33.9,17,3.06,34.1,Color("fff0d2"),1.5)
	# 房顶朝外的大牌子
	s.solid_box(a.x-0.35,3.35,31.6,a.x-0.15,4.5,36.4,Shaper.PAINT,Color("15181a"))
	_done(s,"磅房")
	_word("地 磅 房",Vector3(16,3.0,b.y+1.32),0.3)
	_word("安全是回家的路",Vector3(16,2.4,a.y+0.12),0.28,RED)
	_board = _word("",Vector3(a.x-0.36,3.92,34),0.62,Color("ff5a3c"),-PI/2)
	_board.shaded = false
	_lamp(Vector3(16,2.7,34),7,1.4)
	_lamp(Vector3(16,2.8,39),9,1.5)

## 破碎机、斜皮带、料斗、成品堆
func _plant() -> void:
	var s := Shaper.quick()
	var rust := Color("9a6a3c")
	var frame := Color("56707f")
	# 进料的土台和颚式破碎机
	s.solid_box(38,0,-40,50,3.4,-30,Shaper.CONCRETE,Color("8f887b"))
	s.solid_box(40.5,3.4,-38,47.5,6.6,-31.5,Shaper.METAL,frame)
	s.hexa([Vector3(41.5,6.6,-37),Vector3(46.5,6.6,-37),Vector3(46.5,6.6,-32.5),Vector3(41.5,6.6,-32.5),Vector3(40.5,8.2,-38),Vector3(47.5,8.2,-38),Vector3(47.5,8.2,-31.5),Vector3(40.5,8.2,-31.5)],Shaper.METAL,rust)
	s.tube(Vector3(40.3,5.2,-34.8),Vector3(39.7,5.2,-34.8),1.35,1.35,24,Shaper.METAL,Color("b03a2c"),true)
	# 料斗：四条腿，车从底下过
	for x: float in [-2.6,2.6]:
		for z: float in [-2.4,2.4]: s.solid_box(CHUTE.x+x-0.15,0,CHUTE.z+z-0.15,CHUTE.x+x+0.15,5.4,CHUTE.z+z+0.15,Shaper.METAL,frame)
	s.hexa([Vector3(CHUTE.x-0.6,4.1,-0.6),Vector3(CHUTE.x+0.6,4.1,-0.6),Vector3(CHUTE.x+0.6,4.1,0.6),Vector3(CHUTE.x-0.6,4.1,0.6),Vector3(CHUTE.x-2.8,6.6,-2.6),Vector3(CHUTE.x+2.8,6.6,-2.6),Vector3(CHUTE.x+2.8,6.6,2.6),Vector3(CHUTE.x-2.8,6.6,2.6)],Shaper.METAL,rust)
	s.solid_box(CHUTE.x-2.8,6.6,-2.6,CHUTE.x+2.8,8.2,2.6,Shaper.METAL,rust)
	for x: float in [-2.6,2.6]:
		for z: float in [-2.4,2.4]:
			var p := CHUTE+Vector3(x,0,z)
			s.box(p.x-0.34,0.02,p.z-0.34,p.x+0.34,0.21,p.z+0.34,Shaper.CONCRETE,Color("948674"))
			s.tube(p+Vector3(0,3.15,0),p+Vector3(0,5.55,-z*0.77),0.074,0.074,8,Shaper.METAL,frame)
		for j in 7:
			var z := -2.37+j*0.79
			s.box(CHUTE.x+x-0.22,6.63,z-0.04,CHUTE.x+x+0.22,8.18,z+0.04,Shaper.PAINT,rust.darkened(0.28))
	for x: float in [-1.7,-0.85,0,0.85,1.7]:
		s.box(CHUTE.x+x-0.28,7.04,2.603,CHUTE.x+x+0.28,7.27,2.616,Shaper.PAINT,YELLOW)
	_belt_frame(s,Vector3(42.5,3.2,-31),Vector3(CHUTE.x+1,8.9,-1),frame)
	_belt_frame(s,Vector3(46.5,3.2,-31),Vector3(50,7.6,-14),frame)
	Scenery.quarry(s)
	Equipment.hopper(s,CHUTE)
	_wheel = Equipment.flywheel()
	add_child(_wheel)
	Equipment.sock(self,s,Vector3(38.78,9.84,-32.58))
	Detail.quarry(s)
	Scenery.paving(self,"破碎工区硬化地面",Vector3(37.1,0.042,-12.6),Vector2(27.5,28.0),
		[Color("9c9585"),Color("756b5d"),Vector2(5.5,4.0),0.55])
	Detail.tracks(self,[Vector3(16,0.049,1.5),Vector3(24,0.049,0.03),Vector3(30,0.049,0),
		Vector3(37,0.049,0.5),Vector3(41.1,0.049,3.7),Vector3(42,0.049,7.9),
		Vector3(40.1,0.049,13.9),Vector3(35,0.049,17.3),Vector3(24.4,0.049,18.42),Vector3(16.0,0.049,19.3)],4.1,Color("625747"))
	var lamp_at := CHUTE+Vector3(-3.13,6.29,1.98)
	Mine.light_head(s,lamp_at,Color("ffe2ae"))
	_hopper_flood = Scenery.flood(self,lamp_at-Vector3.UP*0.08,CHUTE+Vector3(0,0,1.5),Color("ffe2ae"),13,4.8)
	_plant_flood = Scenery.flood(self,Vector3(39.5,8.38,-32.1),Vector3(43.5,3.0,-27.4),Color("ffdfb3"),22,5.8)
	_done(s,"破碎机")
	_word("人离远点　石头不长眼",Vector3(44,5.4,-31.44),0.5)
	for q in [[Vector3(42.5,3.4,-31),Vector3(CHUTE.x+1,9.1,-1)],[Vector3(46.5,3.4,-31),Vector3(50,7.8,-14)]]:
		var lumps := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Tipper.mound(Vector2(0.3,0.34),0.24,STONE,3,6)
		mm.instance_count = 40
		lumps.multimesh = mm
		lumps.visibility_range_end = 160
		lumps.set_meta("路",q)
		add_child(lumps)
		_belt.append(lumps)
	_gravel = _pour(Color("b0a99b"),70,0.75)
	_gravel.position = CHUTE+Vector3(0,4.0,0)
	add_child(_gravel)

func _belt_frame(s: Shaper, a: Vector3, b: Vector3, tint: Color) -> void:
	var d := b-a
	var flat := Vector2(d.x,d.z).length()
	s.push(Transform3D(Basis(Vector3.UP,atan2(d.x,d.z))*Basis(Vector3.RIGHT,-atan2(d.y,flat)),a))
	var long := d.length()
	s.box(-0.5,0,0,0.5,0.06,long,Shaper.PLAIN,Color("26282a"))
	for x: float in [-0.62,0.54]:
		s.box(x,-0.3,0,x+0.08,0.12,long,Shaper.METAL,tint)
		for j in range(1,floori(long/2.1)):
			var z := j*2.1
			s.path([Vector3(x,-0.27,z-0.85),Vector3(x,0.09,z),Vector3(x,-0.27,z+0.85)],0.035,6,Shaper.METAL,tint.lightened(0.26))
	s.box(0.63,-0.22,0,1.10,-0.13,long,Shaper.SATIN_STEEL,tint.darkened(0.2))
	Mine.rail(s,Vector3(1.08,-0.12,0.35),Vector3(1.08,-0.12,long-0.35))
	s.pop()
	var n := int(flat/8)
	for k in range(1,n+1):
		var p := a.lerp(b,k/float(n+1))
		for x: float in [-0.55,0.55]: s.solid_box(p.x+x-0.08,0,p.z-0.08,p.x+x+0.08,p.y-0.2,p.z+0.08,Shaper.METAL,tint)

func _pour(tint: Color, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.11,0.09,0.12)
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 1
	box.material = m
	p.mesh = box
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.4,0.1,0.4)
	p.direction = Vector3.DOWN
	p.initial_velocity_min = 1
	p.initial_velocity_max = 2.4
	p.spread = 8
	p.angle_max = 360
	p.emitting = false
	return p

func _mound(half: Vector2, h: float, seed_: int, at: Vector3, solid := 1.8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Tipper.mound(half,h,STONE,seed_,26)
	mi.position = at
	mi.visibility_range_end = 900
	add_child(mi)
	_block(mi,half-Vector2.ONE*solid,h)
	return mi

## 石堆的碰撞往里收一圈，装载机的斗才拱得进去；三层台子，人爬不上顶也能踩上边
func _block(mi: Node3D, half: Vector2, h: float) -> void:
	var body := StaticBody3D.new()
	mi.add_child(body)
	for k in 3:
		var cs := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = 1.0
		c.height = h/3
		cs.shape = c
		cs.position.y = h/3*(k+0.5)
		c.radius = minf(half.x,half.y)*(1.0-k*0.3)
		body.add_child(cs)
	for x: float in [-1,1]:
		if half.x-half.y<0.5: continue
		var cs := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = half.y*0.8
		c.height = h*0.5
		cs.shape = c
		cs.position = Vector3(x*(half.x-half.y),h*0.25,0)
		body.add_child(cs)

func _piles() -> void:
	_stone = _mound(PILE_HALF,4.2,21,PILE)
	_mound(Vector2(8,8),5.4,22,Vector3(50,0,-12),1.0)
	_mound(Vector2(5,5),3.0,23,Vector3(50,0,28),1.0)
	_mound(Vector2(6,5),3.2,24,Vector3(-48,0,34),1.0)
	# 后墙根的塌石，放一炮多一层
	for i in 3:
		var mi := _mound(Vector2(11,5.5),2.4+i*0.5,30+i,Vector3(-20+i*17,0,-47+i%2),0.8)
		_spoil.append(mi)
	var s := Shaper.quick()   # 散着的大块
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var x := rng.randf_range(-56,36)
		var z := rng.randf_range(-44,-36)
		var r := rng.randf_range(0.25,0.95)
		s.ell(Vector3(x,r*0.45,z),Vector3(r,r*0.75,r*rng.randf_range(0.7,1.2)),7,4,Shaper.CONCRETE,Pit.ROCK[i%4])
		if r>0.5: s.col(x-r*0.7,0,z-r*0.7,x+r*0.7,r,z+r*0.7)
	_done(s,"散石",400)

func _cordon_posts() -> void:
	var s := Shaper.quick()
	s.tube(Vector3(0,0,0),Vector3(0,1.15,0),0.045,0.045,10,Shaper.PAINT,RED,true)
	for y: float in [0.3,0.7]: s.tube(Vector3(0,y,0),Vector3(0,y+0.16,0),0.047,0.047,10,Shaper.PAINT,WHITE)
	s.lathe(Vector3.ZERO,[[0.24,0],[0.22,0.07],[0.05,0.1]],14,Shaper.PLAIN,DARK)
	s.quad(Vector3(0,1.5,0),Vector3(0.42,1.42,0),Vector3(0.42,1.18,0),Vector3(0,1.14,0),Vector3.BACK,Shaper.CLOTH,RED)
	s.quad(Vector3(0.42,1.5-0.08,0),Vector3(0,1.5,0),Vector3(0,1.14,0),Vector3(0.42,1.18,0),Vector3.FORWARD,Shaper.CLOTH,RED)
	s.tube(Vector3(0,1.15,0),Vector3(0,1.55,0),0.015,0.015,6,Shaper.METAL,DARK,true)
	var mesh := s.mesh()
	for i in POSTS.size():
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = POSTS[i]
		add_child(mi)
		var spot := Spot.make(self,POSTS[i],Vector3(0.7,1.7,0.7),"",_post_used.bind(i))
		spot.words = _post_words.bind(i)
		var band := MeshInstance3D.new()
		band.hide()
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(band)
		_tape.append(band)
	var m := StandardMaterial3D.new()
	m.albedo_color = RED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var unit_band := QuadMesh.new()
	unit_band.size = Vector2(1,0.09)
	unit_band.material = m
	for b in _tape: b.mesh = unit_band

func _dusts() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := PlaneMesh.new()
	q.size = Vector2(3.1,3.1)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Fire.soft()
	m.roughness = 0.9
	m.render_priority = 1
	q.material = m
	mm.mesh = q
	mm.instance_count = COLS*ROWS
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,cell_at(Vector2i(i%COLS,i/COLS))+Vector3.UP*(0.035+0.0004*(i%7))))
		mm.set_instance_color(i,Color(0,0,0,0))
	_dusty.multimesh = mm
	_dusty.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dusty.visibility_range_end = 130
	add_child(_dusty)
	_smoke = Fire.puff(Color(0.74,0.69,0.6,0.8),110,5.5,5.0,3.0)
	_smoke.mesh.material.billboard_keep_scale = true   # 不然没冒出来的那几团会露成黑圈
	_smoke.one_shot = true
	_smoke.explosiveness = 0.85
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_smoke.emission_box_extents = Vector3(FACE.size.x/2,3,3)
	_smoke.position = Vector3(FACE.get_center().x,3,-46)
	_smoke.emitting = false
	add_child(_smoke)

# ───────── 声音 ─────────
func _sounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var boom := PackedFloat32Array()
	var low := 0.0
	for i in 22050*3:
		var t := i/22050.0
		low = lerpf(low,rng.randf_range(-1,1),0.06)
		boom.append(clampf((low*4.2*exp(-t*1.5)+sin(TAU*(46-9*t)*t)*exp(-t*3.2)*0.8+low*2.0*exp(-absf(t-1.1)*4)*0.5),-1,1))
	var pipe := PackedFloat32Array()
	for i in int(22050*2.4):
		var t := i/22050.0
		var on := fposmod(t,0.8)<0.55
		pipe.append(sin(TAU*2350*t+4*sin(TAU*28*t))*0.45*float(on))
	var grind := PackedFloat32Array()
	low = 0
	for i in 22050*2:
		low = lerpf(low,rng.randf_range(-1,1),0.2)
		grind.append(low*(0.5+0.4*sin(TAU*4*i/22050.0)))
	for q in [["炮",boom,40.0,1400.0,6.0,false],["哨",pipe,12.0,260.0,0.0,false],["碎石",grind,7.0,170.0,-9.0,true]]:
		var p := AudioStreamPlayer3D.new()
		p.stream = Sound._pack(q[1],22050,q[5])
		p.unit_size = q[2]
		p.max_distance = q[3]
		p.volume_db = q[4]
		p.position = {"炮":Vector3(-6,4,-48),"哨":FUSE+Vector3.UP*1.6,"碎石":Vector3(44,5,-34)}[q[0]]
		add_child(p)
		_noise[q[0]] = p

func whistle() -> void: _noise["哨"].play()
func ding() -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://资源/声音/ding.wav")
	p.position = BUTTONS+Vector3.UP*2
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

# ───────── 人 ─────────
func _people() -> void:
	_chief(_person(false,"石料场工",50,70),Vector3(17.1,G,33.5),PI)
	for q in MATES:
		var w := Errands.Walker.new()
		w.actor = _person(q[1],"石料场工",q[2],q[3])
		w.at = q[4]
		w.yaw = q[5]
		w.actor.position = w.at
		w.actor.hide()
		var title: String = q[0]
		var turn := [0]
		var s := Spot.make(w.actor,Vector3(0,0.2,0),Vector3(0.8,1.6,0.8),"",func() -> void:
			if title=="老郑" and post.piece is Work.Cordon:
				post.piece.report()
				return
			post.say(title+"："+CHAT[title][turn[0]%4])
			turn[0] += 1)
		s.words = func() -> String: return "跟老郑说：线里没人了" if title=="老郑" and post.piece is Work.Cordon and post.piece.stage=="清" else "跟%s搭句话"%title
		w.actor.set_meta("spot",s)
		mates.append([w,q])

func _idle(a: Node3D, t: float) -> void:
	a.head.rotation.x = -0.3
	a.reach(1,Vector3(0.14+0.05*sin(t*2.2),0.98,-0.42))

func _tick_mates(dt: float) -> void:
	var here := to_local(player.global_position)
	for m in mates:
		var w: Errands.Walker = m[0]
		var on := boss_in()
		w.actor.visible = on
		w.actor.get_meta("spot").collision_layer = 2 if on else 0
		if not on: continue
		var to := here-w.at
		var yaw: float = m[1][5]
		if to.length()<3.2: yaw = atan2(-to.x,-to.z)
		w.yaw = lerp_angle(w.yaw,yaw,1-exp(-dt*4))
		_pose(w)
		if m[1][0]=="老郑" and blasting: w.actor.reach(1,Vector3(0.1,0.85,-0.45))
		if m[1][0]=="姚姐" and not blasting and here.distance_to(w.at)>2.6:
			# 原磅房工友关注车流和记录，但不替玩家放行。
			var watching: bool = hauls.any(func(h): return h.stage=="等磅")
			w.actor.head.rotation.x = -0.30 if watching else 0.0
			w.actor.reach(1,Vector3(0.15,1.05+0.04*sin(Time.get_ticks_msec()*0.003),-0.40))

# ───────── 要对准按的地方 ─────────
func _marks() -> void:
	var locker := Spot.make(self,Vector3(18.55,G,36.6),Vector3(0.7,1.9,2.5),"",post.locker)
	locker.words = post.locker_words
	var paper := Spot.make(self,Vector3(19,1.0,57.5),Vector3(3.6,1.5,0.2),"",func() -> void:
		if post.hiring(): post.say("红纸上写着：招小工。早七点到晚六点，底薪 45，一件 20 来块，满十八，当天结。进门右手磅房找贺矿长"+("" if boss_in() else "　（这会儿收工了，早上再来）"),6)
		else: post.say("你已经是场里的人了。早七点开工，先戴帽子后进场",4))
	paper.words = func() -> String: return "看看招工的红纸" if post.hiring() else "看看门口的牌子"
	var hook := Spot.make(self,HOSE+Vector3(0.1,0.3,0),Vector3(0.9,1.1,0.9),"",_hose)
	hook.words = func() -> String: return "把水枪挂回去" if gun.kind!="" else "摘下水枪"
	for q in [["绿",true,-0.2],["红",false,0.2]]:
		var cap := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.075
		c.bottom_radius = 0.085
		c.height = 0.06
		cap.mesh = c
		cap.rotation.z = PI/2
		cap.position = Vector3(BUTTONS.x+0.33,G+1.1,BUTTONS.z+q[2])
		cap.material_override = StandardMaterial3D.new()
		cap.material_override.albedo_color = Color("35c46a") if q[1] else Color("e2402f")
		add_child(cap)
		var yes: bool = q[1]
		var b := Spot.make(self,Vector3(BUTTONS.x+0.36,G+0.95,BUTTONS.z+q[2]),Vector3(0.2,0.3,0.36),"",func() -> void: _judge(yes))
		b.words = func() -> String: return "按绿灯，放行" if yes else "按红灯，退回去卸"
	var recall := Spot.make(self,PARK.origin+Vector3(0,0,-0.4),Vector3(3.0,1.0,2.4),"请大奎把装载机开回来",func() -> void:
		loader.park(PARK)
		post.say("大奎把装载机开回来了"))
	set_meta("叫车",recall)
	_place_name(Vector2(60,62))

func _judge(yes: bool) -> void:
	_light("绿" if yes else "红")
	if weighing: weighing.judge(yes)
	else: post.say("灯亮了一下，秤上没车")

func _light(which: String) -> void:
	for k in _lights: _lights[k].emission_enabled = k==which

func board(words: String) -> void:
	_board.text = words
	if words!="": _light("")

# ───────── 接上世界 ─────────
func link(travel: Travel, owner_hud) -> void:
	flow = travel.get_node("街上")
	link_post("石料场工",travel,owner_hud)
	mine_crew.link(player)
	player.life.restored.connect(_restore_supply_hauls)

func geared(on: bool) -> void:
	if on: return
	put_hose()
	if player.riding==loader: loader.release()

func astray() -> bool: return player.riding!=loader and loader.position.distance_to(PARK.origin)>4

## 岗位.gd 找第一件活
func trial() -> Work.Piece:
	if _soaked(): return _weigh(1,true)
	return _spray(true)

## 下雨下雪、上冻，用不着洒水
func _soaked() -> bool: return world.day_night.weather_mode in [3,4] or world.day_night.climate.y>0.4 or world.day_night.climate.w>0.3

func _spray(trying: bool) -> Work.Spray:
	var p := Work.Spray.new()
	p.unit = self
	p.trial = trying
	p.zone = Rect2i(0,8,5,5) if trying else Rect2i(0,[0,5][post.row().count%2],COLS,8)
	p.title = "试工" if trying else "洒水压灰"
	p.brief = "看见院里那根黄桩子没有？摘下水枪，把桩子跟前发白的那片路浇透，别扬灰" if trying else "车一过全是灰。拿水枪把院子当中发白的那片路浇透"
	if not trying: p.twist = ["起风","过车",""][posmod(hash([post.today(),post.row().count]),3)]
	return p

func _weigh(many: int, trying := false) -> Work.Weigh:
	var p := Work.Weigh.new()
	p.unit = self
	p.many = many
	p.trial = trying
	p.title = "试工" if trying else "过磅"
	p.brief = "站到磅房窗外的灯桩边上。车上来看牌子上的净重，对门上的限载：没超按绿灯，超了按红灯"
	if not trying: p.twist = ["站人","说情",""][posmod(hash([post.today(),post.row().count,"磅"]),3)]
	return p

func _load() -> Work.Load:
	var p := Work.Load.new()
	p.unit = self
	p.title = "装车"
	p.twist = "大石头" if posmod(post.row().count,3)==1 else ""
	p.brief = "有辆车等着装毛石。上装载机，从西边石堆铲，倒进车厢里，两三斗就够"
	return p

func _cordon() -> Work.Cordon:
	var p := Work.Cordon.new()
	p.unit = self
	p.title = "放炮警戒"
	p.twist = "闯入" if posmod(post.today(),3)!=1 else ""
	p.brief = "老郑要放炮。警戒带挂在西头第一根红桩上，往东拉到底，看清楚线里没人，再跟他说"
	return p

func next_piece() -> Work.Piece:
	var kinds := ["过磅"]
	if not _soaked(): kinds.append("洒水")
	if post.row().count>=SKILLED: kinds.append_array(["装车","装车"])
	# 一天放一炮；风大不放
	if _last!="" and get_meta("炮日",-1)!=post.today() and world.day_night.climate.x<1.5: kinds = ["放炮"]
	var rest := kinds.filter(func(k): return k!=_last)
	if rest.is_empty(): rest = kinds
	_last = rest[posmod(hash([post.today(),post.row().count]),rest.size())]
	match _last:
		"洒水": return _spray(false)
		"装车": return _load()
		"放炮":
			set_meta("炮日",post.today())   # 派过就算，半路走开老郑自己收尾
			return _cordon()
		_: return _weigh(3)

# ───────── 水 ─────────
func _hose() -> void:
	if gun.kind!="":
		put_hose()
		return
	if not post.duty and not post.trying:
		post.say("场里的水枪，应聘上了才好动")
		return
	if player.baby or player.full!="": return
	gun.take("水带",func() -> Vector3: return global_transform*(HOSE+Vector3(0.4,0.8,0)))

func put_hose() -> void:
	if gun.kind!="": gun.drop()
	if _told!="":
		if player.full==_told: player.full = ""
		_told = ""

func _tick_hose(dt: float) -> void:
	if gun.kind!="":
		if player.locked or player.flying or player.held or player.riding or not world.in_city: put_hose()
		elif to_global(HOSE).distance_to(player.global_position)>gun.LENGTH:
			put_hose()
			post.say("水带拉到头了，脱了手，自己卷回去了")
	var hook: Vector3 = to_global(HOSE+Vector3(0.1,0.85,0))-player.eye()
	var free: bool = gun.kind!="" and hook.length()<2.6 and (-player.cam.global_basis.z).dot(hook.normalized())>0.85
	if gun.kind!="" or gun.flying(): gun.tick(dt,not free)
	if gun.kind!="" and not free:
		_told = gun.words()
		player.full = _told
	elif _told!="":
		if player.full==_told: player.full = ""
		_told = ""

static func cell_at(c: Vector2i) -> Vector3: return Vector3(GRID.x+c.x*2+1,0,GRID.y+c.y*2+1)

func _paint(i: int) -> void:
	var w := _cells[i]
	var piece = post.piece if post.piece is Work.Spray else null
	var asked: bool = piece and piece.zone.has_point(Vector2i(i%COLS,i/COLS))
	var tone := Color("e2d8bd",0.62*(1.0-w)) if asked and w<0.5 else Color(0.16,0.13,0.1,0.6*w)
	_dusty.multimesh.set_instance_color(i,tone)

func _each(zone: Rect2i, act: Callable) -> void:
	for y in range(zone.position.y,zone.end.y):
		for x in range(zone.position.x,zone.end.x): act.call(y*COLS+x)

func dry_out(zone: Rect2i) -> void:
	_each(zone,func(i: int) -> void:
		_cells[i] = 0
		_paint(i))
func dust_off() -> void:
	var was = post.piece
	for i in _cells.size():
		_dusty.multimesh.set_instance_color(i,Color(0.16,0.13,0.1,0.6*_cells[i]))
	if was==null: return
func wetness(zone: Rect2i) -> float:
	var n := [0]
	_each(zone,func(i: int) -> void: n[0] += int(_cells[i]>=0.5))
	return n[0]/float(zone.get_area())

## 一颗水珠落地，浇湿那一片。水枪.gd 每颗水珠每步都问
func wet(_a: Vector3, b: Vector3, power: float) -> bool:
	var q := to_local(b)
	if q.y>0.08: return false
	var c := Vector2i(((Vector2(q.x,q.z)-GRID)/2).floor())
	if c.x<-1 or c.y<-1 or c.x>COLS or c.y>ROWS: return false
	for y in range(maxi(0,c.y-1),mini(ROWS,c.y+2)):
		for x in range(maxi(0,c.x-1),mini(COLS,c.x+2)):
			var mid := cell_at(Vector2i(x,y))
			var far := Vector2(mid.x-q.x,mid.z-q.z).length()
			if far>1.9: continue
			var i := y*COLS+x
			_cells[i] = minf(1,_cells[i]+power*2.2*(1.0-far*0.35))
			_paint(i)
	return true

# ───────── 车 ─────────
func _lane(to: String) -> Array:
	# 车从公路南头来，靠右走，拐进大门；出去也靠右
	var way := Pit.ROAD.slice(18,26).map(func(p: Vector2) -> Vector2: return p-Vector2(position.x,position.z))
	way.reverse()
	var enter: Array = _beside(way,2.8)+[Vector3(-4,LEVEL,132.4),Vector3(5,LEVEL,128),Vector3(9,LEVEL,118),Vector3(5,0,98),Vector3(1.5,0,80),Vector3(1.5,0,58)]
	way.reverse()
	var leave: Array = [Vector3(8,G,28),SCALE,Vector3(8,G,41),Vector3(8,0,47),Vector3(8,0,58),Vector3(7,0,80),Vector3(2,0,102),Vector3(-1.5,LEVEL,117),Vector3(-8,LEVEL,127)]+_beside(way,2.8)
	match to:
		"料斗": return enter+[Vector3(1,0,42),Vector3(1,0,26),Vector3(5,0,10),Vector3(16,0,1.5),Vector3(24,0,0),CHUTE,Vector3(37,0,0.5),Vector3(42,0,5),Vector3(42,0,12),Vector3(36,0,17),Vector3(24,0,18.5),Vector3(14,0,19.5),Vector3(8.8,0,23)]+leave
		"石堆": return enter+[Vector3(1,0,42),Vector3(1.5,0,20),Vector3(3,0,0),Vector3(3,0,-14),BAY,Vector3(4,0,-27),Vector3(9,0,-32),Vector3(16,0,-31),Vector3(19,0,-24),Vector3(17,0,-10),Vector3(12,0,6),Vector3(8.4,0,19),Vector3(8,0,24)]+leave
		"装好的": return [Vector3(42,0,5),Vector3(42,0,12),Vector3(36,0,17),Vector3(24,0,18.5),Vector3(14,0,19.5),Vector3(8.8,0,23)]+leave
	return []

## 贴着折线右手边 off 米走
func _beside(way: Array, off: float) -> Array:
	var r := []
	for i in way.size():
		var d: Vector2 = (way[mini(i+1,way.size()-1)]-way[maxi(0,i-1)]).normalized()
		var p: Vector2 = way[i]+Vector2(-d.y,d.x)*off
		r.append(Vector3(p.x,LEVEL,p.y))
	return r

func _haul(cap: float, amount: float, lane: String) -> Haul:
	var h := Haul.new()
	h.body = Tipper.make(_made,cap,["赵师傅","小孟","老边","康师傅"][_made%4])
	_made += 1
	add_child(h.body)
	h.body.load_t = amount
	h.body.route(_lane(lane))
	hauls.append(h)
	return h

func _drop(h: Haul) -> void:
	hauls.erase(h)
	if h.ghost:
		flow.guests.erase(h.ghost)
		h.ghost.queue_free()
	h.body.queue_free()

func send_loaded(cap: float, amount: float) -> Haul:
	var h := _haul(cap,amount,"装好的")
	h.mine = true
	h.stage = "等磅"
	h.body.goal = h.body.offset(Vector3(20,0,19))
	return h

func send_empty() -> Haul:
	var h := _haul(25,0,"石堆")
	h.mine = true
	h.stage = "装"
	h.body.along = h.body.offset(Vector3(1.5,0,80))   # 已经到大门口了
	h.body.goal = h.body.offset(BAY)
	h.body._place()
	return h

## 车流里的替身：开上公路才有，进了场就收
func _ghost(h: Haul) -> void:
	var out: bool = h.body.position.z>104
	if out and h.ghost==null:
		h.ghost = Street.Actor.new()
		h.ghost.edge = -1
		h.ghost.name = "石料车"
		h.ghost.kind = "car"
		h.ghost.half = Tipper.HALF.y
		h.ghost.wide = Tipper.HALF.x
		flow.add_child(h.ghost)
		flow.guests.append(h.ghost)
	elif not out and h.ghost:
		flow.guests.erase(h.ghost)
		h.ghost.queue_free()
		h.ghost = null
	if h.ghost==null: return
	h.ghost.position = h.body.global_position+world.origin()
	h.ghost.rotation.y = h.body.global_rotation.y
	h.ghost.speed = h.body.speed

## 前头有人、有车就停
func _blocked(h: Haul) -> bool:
	var t = h.body
	var here: Vector3 = t.to_local(player.global_position)
	if player.riding!=loader and absf(here.x)<1.7 and here.z<-3.6 and here.z>-4.8-t.speed*1.4-1.0 and absf(here.y)<3: return true
	var l: Vector3 = t.to_local(loader.global_position)
	if absf(l.x)<3.2 and l.z<-4 and l.z>-10.5: return true
	if h.ghost:
		for a in flow._around(h.ghost.position):
			if a==h.ghost: continue
			var v: Vector3 = t.to_local(a.position-world.origin())
			if absf(v.x)<2.4 and v.z<-2 and v.z>-7.0-a.half-t.speed*0.8: return true
	for o in hauls:
		if o==h: continue
		var q: Vector3 = t.to_local(o.body.global_position)
		if absf(q.x)<3.0 and q.z<-2 and q.z>-13: return true
	return false

func _busy_scale(but: Haul) -> bool:
	return hauls.any(func(o): return o!=but and Vector2(o.body.position.x-SCALE.x,o.body.position.z-SCALE.z).length()<9.5)

# 合格磅单对应同一辆实际装料车；还没驶上公路不记成在途。
func authorize_haul(h: Haul,yours: bool) -> bool:
	if h.body.load_t<=0.0 or h.body.load_t>h.body.limit+0.001: return false
	h.supply_legal = true
	if h.supply_ref=="": h.supply_ref = Bulk.stone_ref(player.life,world.day_night,yours)
	if h.supply_id<0:
		h.supply_id = Bulk.prepare_stone(player.life,world.day_night,roundi(h.body.load_t*1000),h.supply_ref)
	return h.supply_id>=0

func _restore_supply_hauls() -> void:
	for old in hauls.duplicate(): _drop(old)
	_resume_supply_hauls()

func _resume_supply_hauls() -> void:
	Bulk.now(player.life,world.day_night)
	for r in Supply.shipments(player.life):
		if r.leg!="stone_raw" or r.stage not in ["reserved","loaded"]: continue
		if hauls.any(func(x): return x.supply_id==r.id): continue
		var h := send_loaded(maxf(30.0,r.qty/1000.0),r.qty/1000.0)
		h.mine = String(r.ref).ends_with(":p")
		h.supply_ref = r.ref
		h.supply_id = r.id
		h.supply_legal = true
		if r.stage=="reserved": Supply.loaded(player.life,r.id)
		h.body.along = h.body.offset(SCALE)
		h.body._place()
		h.body.goal = h.body.length()
		h.stage = "走"

func _tick_hauls(dt: float, seen := true) -> void:
	var h24: float = world.day_night.hour
	var dry := 0.0 if _soaked() else 1.0
	_next -= dt
	if _next<=0 and h24>=7 and h24<17.5 and not blasting and not weighing and hauls.size()<2 and Bulk.stone_need(player.life):
		_next = 45.0
		var h := _haul([30.0,25.0,20.0][_made%3],0,"料斗")
		h.stage = "来"
		h.body.goal = h.body.offset(CHUTE+Vector3(0.3,0,0))
	_gravel.emitting = false
	for h in hauls.duplicate():
		var t = h.body
		_ghost(h)
		t.held = _blocked(h)
		if t.held and h.ghost:   # 跟街车顶上了，谁也不让谁，过一会儿慢慢挪出去
			h.stuck += dt
			if h.stuck>9: t.held = false
			if h.stuck>13: h.stuck = 0.0
		elif not t.held: h.stuck = maxf(0,h.stuck-dt*0.3)
		t.roll(dt,3.2 if t.position.z<70 else 8.0)
		t.hum(seen,dry)
		match h.stage:
			"来":
				if t.there() and t.speed==0: h.stage = "装料"
			"装料":
				_gravel.emitting = seen
				t.load_t += dt*2.1
				if t.load_t>=t.limit-1.2:
					h.stage = "去磅"
					t.goal = t.offset(Vector3(20,0,19))
			"去磅":
				if t.there() and not weighing and not _busy_scale(h):
					h.stage = "自己过"
					t.goal = t.offset(SCALE)
			"自己过":
				if t.there() and t.speed==0:
					h.t += dt
					if h.t>0.5 and _board.text=="" and h.t<1: board("净重 %.2f 吨"%t.load_t)
					if h.t>4.5:
						board("")
						if t.load_t>t.limit+0.001:
							h.stage = "退"
						else:
							authorize_haul(h,h.mine)
							h.stage = "走"
			"等磅":
				if t.there() and not _busy_scale(h):
					h.stage = "磅"
					t.goal = t.offset(SCALE)
			"走":
				if h.supply_legal and h.supply_id<0:
					if not authorize_haul(h,h.mine):
						t.goal = t.along
						continue
				t.goal = t.length()
				if h.supply_legal and not h.supply_departed and t.position.z>=104:
					h.supply_departed = Bulk.depart_stone(player.life,world.day_night,h.supply_id)
				if t.there():
					if h.supply_legal and not h.supply_departed:
						h.supply_departed = Bulk.depart_stone(player.life,world.day_night,h.supply_id)
						if not h.supply_departed: continue
					_drop(h)
			"退":   # 掉头回堆场，绕过磅房东边进去
				t.route([t.position,Vector3(8,0,47),Vector3(10,0,51),Vector3(18,0,52),Vector3(26,0,47),Vector3(28,0,36),Vector3(38,0,30),Vector3(47,0,17),Vector3(47,0,4)])
				h.stage = "卸"
			"卸":
				if t.there():
					t.tilt = minf(1,t.tilt+dt*0.3)
					if t.tilt>0.5: t.load_t -= dt*6
					h.t += dt
					if h.t>3 and to_local(player.global_position).distance_to(t.position)>22 or h.t>16: _drop(h)

func _loader_moved(gas: float, dt: float) -> void:
	var lip := to_local(loader.lip())
	var u := (Vector2(lip.x,lip.z)-Vector2(PILE.x,PILE.z))/PILE_HALF
	var work = post.piece if post.piece is Work.Load else null
	# 斗贴着地扎进石堆，往前拱就装
	if loader.low() and u.length()<0.97 and gas>0.1 and not loader.boulder and loader.load_t<loader.FULL:
		if work and work.twist=="大石头" and not work._told.has("石"):
			work._told["石"] = true
			loader.boulder = true
			loader.load_t = 3.0
			post.say("斗里撬上来一块大石头。这个不能装车，掉个头翻到空地上")
		else: loader.load_t = minf(loader.FULL,loader.load_t+dt*4.2)
	if loader.tip<0.45 or loader.load_t<=0: return
	var out := minf(loader.load_t,dt*9.0)
	var at: Vector3 = loader.mouth()
	for h in hauls:
		if not h.body.over_bed(at): continue
		if loader.boulder:
			if not has_meta("石响"):
				set_meta("石响",true)
				post.boss_says("别往车厢里翻！那块石头能把底砸穿，倒空地上")
			return
		loader.load_t -= out
		h.body.load_t += out
		return
	remove_meta("石响")
	loader.load_t -= out
	if loader.boulder:
		if loader.load_t<=0:
			loader.boulder = false
			post.say("大石头滚到一边去了，接着装")
	elif work and u.length()>1.15: work.spill(out)

# ───────── 秤上的司机 ─────────
func driver_on(h: Haul) -> void:
	driver_off()
	_driver = Errands.Walker.new()
	_driver.actor = _person(false,"货车司机",44,81)
	_driver.at = Vector3(SCALE.x+1.5,G,SCALE.z+4.9)
	_driver.yaw = -PI/2
	var who: String = h.body.driver
	var s := Spot.make(_driver.actor,Vector3.ZERO,Vector3(0.9,1.8,0.9),"叫他从秤上下来",func() -> void:
		if not weighing or not weighing.stander: return
		weighing.stander = false
		post.say("你：师傅，往边上站站，人也算分量！　%s：哟，忘了忘了"%who)
		board("净重 %.2f 吨"%weighing.net())
		_driver.speed = 1)
	_driver.actor.set_meta("spot",s)

func driver_off() -> void:
	if _driver: _driver.actor.queue_free()
	_driver = null

func _tick_driver(dt: float) -> void:
	if _driver==null: return
	if weighing and weighing.stander:
		_driver.speed = 0
		_pose(_driver)
		return
	if _go(_driver,Vector3(10.6,0,40.5),1.4,dt) and not (weighing and weighing.waiting):
		driver_off()
		return
	_pose(_driver)

# ───────── 放炮 ─────────
func inside(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x)<60 and q.z<LINE and q.z>-90

func _post_words(i: int) -> String:
	var c = post.piece if post.piece is Work.Cordon else null
	if c==null: return "警戒桩，放炮时拉线用"
	match c.stage:
		"拿": return "拿上警戒带" if i==0 else "警戒桩"
		"拉": return "把警戒带挂上" if i==c.done else "警戒桩"
		"收": return "把警戒带收了"
	return "警戒桩"

func _post_used(i: int) -> void:
	if post.piece is Work.Cordon: post.piece.post_used(i)
	elif i==0: post.say("红桩上挂着一卷警戒带，放炮时才用")

## 挂好了几根，手里还拿着没有
func tape(n: int, held: bool) -> void:
	_tape_on = n
	_tape_held = held
	_lay_tape()

func tape_away() -> void: tape(0,false)

func _lay_tape() -> void:
	for i in _tape.size():
		var a: Vector3 = POSTS[i]+Vector3.UP*0.95
		var b := a
		var on := false
		if i+1<_tape_on:
			b = POSTS[i+1]+Vector3.UP*0.95
			on = true
		elif i==_tape_on-1 and _tape_held:
			b = to_local(player.global_position)+Vector3.UP*0.9
			on = true
		_tape[i].visible = on and a.distance_to(b)>0.3
		if not _tape[i].visible: continue
		var d := b-a
		_tape[i].transform = Transform3D(Basis(d,Vector3.UP,d.normalized().cross(Vector3.UP).normalized()),(a+b)/2)

func hiker_in() -> void:
	hiker_off()
	_hiker = Errands.Walker.new()
	var a := Actor.new()
	a.gear = false
	a.look = Looks.look(0,"程序员",1,2,29,845)
	add_child(a)
	a.scale = Vector3.ONE*a.look.height
	_hiker.actor = a
	_hiker.at = Vector3(14,0,-27)
	_hiker.yaw = 0.4
	var s := Spot.make(a,Vector3.ZERO,Vector3(0.9,1.8,0.9),"请他出去：这儿要放炮",func() -> void:
		if not _hiker_way.is_empty(): return
		post.say("你：同志，这儿马上放炮，快出去！　他：啊？我就拍个石头……这就走，这就走")
		_hiker_way = [Vector3(21,0,-12),Vector3(20,0,8),Vector3(22,0,26),Vector3(26,0,48),Vector3(14,0,52),Vector3(12,0,66)])
	a.set_meta("spot",s)

func hiker_inside() -> bool: return _hiker!=null and _hiker.at.z<LINE+1

func hiker_off() -> void:
	if _hiker: _hiker.actor.queue_free()
	_hiker = null
	_hiker_way = []

func _tick_hiker(dt: float) -> void:
	if _hiker==null: return
	if not _hiker_way.is_empty() and _go(_hiker,_hiker_way[0],2.4,dt):
		_hiker_way.pop_front()
		if _hiker_way.is_empty():
			hiker_off()
			return
	_pose(_hiker)
	if _hiker_way.is_empty():   # 举着手机拍石头
		for i in 2: _hiker.actor.reach(i,Vector3((i*2-1)*0.07,1.5,-0.38))

## 线里的车都开出来
func clear_zone() -> void:
	blasting = true
	if inside(loader.global_position) and player.riding!=loader:
		loader.park(PARK)
		post.say("大奎把装载机开出来了")

func blast() -> void:
	set_meta("炮日",post.today())
	_noise["炮"].play()
	_smoke.restart()
	_smoke.emitting = true
	_shake = 1.0
	for i in _spoil.size():
		var m := _spoil[i]
		var tw := create_tween()
		tw.tween_interval(0.12*i)
		tw.tween_property(m,"scale",Vector3(1.12,1.45,1.1),1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).from(Vector3(0.9,0.3,0.7))
	for k in 34:   # 崩起来的碎石
		var mi := MeshInstance3D.new()
		mi.mesh = _gravel.mesh
		mi.scale = Vector3.ONE*randf_range(1.5,5.5)
		var from := Vector3(randf_range(FACE.position.x,FACE.end.x),randf_range(2,9),-47)
		var to := Vector3(from.x+randf_range(-6,6),0.1,randf_range(-40,-20))
		var up := randf_range(3,9)
		add_child(mi)
		mi.position = from
		var tw := create_tween()
		tw.tween_method(func(u: float) -> void:
			mi.position = from.lerp(to,u)+Vector3.UP*sin(u*PI)*up
			mi.rotation = Vector3(u*9+k,k,u*7),0.0,1.0,randf_range(1.0,1.9))
		tw.tween_interval(7)
		tw.tween_callback(mi.queue_free)
	if player.life.data.enabled: player.life.change(5,2)

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var near := world.in_city and Vector2(here.x,here.z).length()<AWAKE
	if near!=_awake:
		_awake = near
		if not near:
			put_hose()
			hiker_off()
			driver_off()
			chief.actor.hide()
			for m in mates: m[0].actor.hide()
			_noise["碎石"].stop()
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		_refresh(here)
		if world.in_city: _resume_supply_hauls()
	mine_crew.tick(dt,near)
	# 已有实体车在城内继续运行；离城后在途账由东篱接卸按已验证 ETA 恢复。
	if world.in_city: _tick_hauls(dt,near)
	if not near:
		for h in hauls: h.body.hum(false)
		return
	_tick_hose(dt)
	if _tape_held: _lay_tape()
	_step += dt
	if _step<0.015: return
	dt = _step
	_step = 0
	_tick_chief(dt)
	_tick_mates(dt)
	_tick_hiker(dt)
	_tick_driver(dt)
	if _shake>0:   # 地皮跟着抖一下
		_shake = maxf(0,_shake-dt*1.4)
		player.cam.h_offset = sin(_shake*70)*0.05*_shake
		player.cam.v_offset = cos(_shake*83)*0.05*_shake
	if _crushing(world.day_night.hour):
		_wheel.rotate_x(dt*3.4)
		var t := Time.get_ticks_msec()*0.001
		for b in _belt:
			var q: Array = b.get_meta("路")
			for i in 40: b.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,i*1.7),(q[0] as Vector3).lerp(q[1],fposmod(t*0.05+i/40.0,1.0))))

func _crushing(hour: float) -> bool:
	return _awake and hour>=7 and hour<18 and not blasting

func _refresh(here: Vector3) -> void:
	post.remind()
	var h: float = world.day_night.hour
	for l in _lamps: l.visible = h<7.5 or h>17.3 and h<19.0
	_route_lamp.visible = _awake and (h<7.5 or h>17.3)
	_hopper_flood.visible = _awake and (h<7.5 or h>17.3) and here.distance_to(CHUTE)<85
	_plant_flood.visible = _awake and (h<7.5 or h>17.3) and here.distance_to(_plant_flood.position)<112
	var run := _crushing(h)
	_crusher_dust.emitting = run and not _soaked() and here.distance_to(_crusher_dust.position)<105
	if _awake:
		var loading := hauls.any(func(haul): return haul.stage=="装料")
		var status := "警戒停机" if blasting else ("料斗装车中" if loading else ("皮带运转" if run else "设备待机"))
		if status!=_crusher_status.text:
			_crusher_status.text = status
			_crusher_status.modulate = Color("efb867") if blasting or loading else Color("b8dec4")
	if run!=_noise["碎石"].playing:
		if run: _noise["碎石"].play()
		else: _noise["碎石"].stop()
	if not _awake: return
	get_meta("叫车").collision_layer = 2 if astray() and post.duty else 0
	if not post.duty and astray() and loader.global_position.distance_to(player.global_position)>60: loader.park(PARK)
	for i in _cells.size():   # 慢慢晒干
		if _cells[i]<=0: continue
		_cells[i] = maxf(0,_cells[i]-0.5*(0.0 if post.piece is Work.Spray else 0.02))
		_paint(i)
	# 没戴帽子往坑里走，有人喊
	if not post.duty and not post.trying and boss_in() and absf(here.x)<58 and here.z<18 and here.z>-50 and not player.flying and world.day_night.date*24.0+h-_warned>1.0:
		_warned = world.day_night.date*24.0+h
		post.say("大奎：哎！没戴帽子别往里走，这儿掉石头！",4)
