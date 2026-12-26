extends "res://脚本/单位.gd"
## 望山路环卫班：派出所北边、跟隔壁地块当中那块空地。班房敞着门，院里停着三轮车、压缩箱，早上烧一个火桶。
## 坐标是院子自己的：+Z 朝望山路，x 往南，院子占 x -9 到 9、z -10 到 10，人行道在 z 12.6 到 16.6。
## 应聘、换装、派活、结账在 岗位.gd，几样活在 环卫活计.gd，手里的家伙在 手上动作/扫铲.gd，地上的叶子和雪在 落物.gd。
const Police := preload("res://脚本/派出所.gd")
const Work := preload("res://脚本/环卫活计.gd")
const Litter := preload("res://脚本/落物.gd")
const Tool := preload("res://脚本/手上动作/扫铲.gd")
const Cart := preload("res://脚本/环卫三轮.gd")
const NAME := "望山路环卫班"
const HALF := Vector2(9,10)
const G := 0.16
const LANE := 14.7         # 人行道当中
const BEAT := 46.0         # 玩家那段：院门往两头各这么远
const BAY := Transform3D(Basis(Vector3(0,0,1),Vector3.UP,Vector3(-1,0,0)),Vector3(0.6,G,5.2))   # 三轮车头朝马路
const DOCK := Rect2(3.0,-5.7,4.6,4.4)          # 压缩箱跟前的黄框
const BINS := [Vector3(-12.2,0.1,11.7),Vector3(11.5,0.1,11.7),Vector3(20.5,0.1,11.7)]
const STOOLS := [Vector3(-3.6,G,1.6),Vector3(-5.6,G,3.0),Vector3(-3.4,G,3.9)]
const FIRE := Vector3(-4.4,G,2.8)
const ORANGE := Color("e8641c")
const GREEN := Color("3d7a55")
## 问什么、怎么回
const ASK := ["来应聘的？以前干过没有？","那就好说。","能学就行，不难，肯弯腰就成。","早上四点半开工，底薪四十五，一件二十来块，当天结现钱。先扫一小段我看看？"]
const NO_TRIAL := "这会儿门口干净着呢，过会儿再来"
const PITCH := "扫街、倒桶，下雪天铲雪撒盐。底薪四十五，一件二十来块，当天结。满十八就行，不看学历"
## 同事：[名字, 女, 年纪, 种子, 从哪扫到哪]
const MATES := [["桂兰姐",true,47,61,Vector2(50,92)],["老薛",false,58,62,Vector2(-84,-50)]]
const CHAT := {
	"桂兰姐":["扫帚别抬太高，贴着地推，灰就不扬","秋天最累，扫完一回头又落一地","攒够一堆就铲走，风一来白干","我闺女今年考高中，早上我出门她还睡着呢"],
	"老薛":["我扫这条街十一年了，哪棵树先掉叶子我都知道","捡着东西就送隔壁派出所，别往兜里揣","冬天先扫公交站，那儿等车的人多","桶别推太快，轮子卡缝里能把你带一跟头"]}

var litter := Litter.new()
var tool := Tool.new()
var trike: CharacterBody3D
var bins: Array[Bin] = []
var pushing: Bin           # 正推着的桶
var slots: Array[Node3D] = []   # 地上的黄格子，头一个孩子是「绿桶放这儿」的牌子
var mates := []            # [Walker, 资料, 状态, …]，见 Mate
var twist := ""            # 眼下这件活的变数
var _twist := {}
var _passer: Errands.Walker
var _boards: Array[Node3D] = []
var _recall: StaticBody3D
var _flames: Array[Node3D] = []
var _ram: MeshInstance3D
var _bits: Array[MeshInstance3D] = []
var _press := -1.0
var _was := 0
var _porridge: Node3D
var _ate := -1
var _slow := 0.0
var _shift := -1           # 桶是哪个半天满的
var _last := ""
var _frames := {}          # 有向边 -> 它在院子坐标里的摆放
var _step := 0.0

class Mate:
	var w := Errands.Walker.new()
	var title := ""
	var lane := Vector2.ZERO
	var state := "不在"      # 不在、歇、走、扫、收
	var seat := Vector3.ZERO
	var way: Array = []
	var goal := ""
	var dir := 1.0
	var t := 0.0
	var line := 0
	var broom := MeshInstance3D.new()

## 街边的绿桶：对准按 E 推着走，再按放下
class Bin extends StaticBody3D:
	var unit
	var full := true: set = set_full
	var spot := Vector3.ZERO       # 归哪个格子，院子坐标
	var slot := 0                  # 那个格子排第几
	var state := "地"              # 地、手、倒
	var t := 0.0
	var tilt := 0.0
	var skin := Node3D.new()
	var heap: MeshInstance3D
	func set_full(v: bool) -> void:
		full = v
		if heap: heap.visible = v
	func home() -> bool: return state=="地" and Vector2(position.x-spot.x,position.z-spot.z).length()<0.05
	func busy() -> bool: return state=="倒"
	func prompt() -> String:
		if state=="手":
			if near_home(): return "把桶放回格子里"
			return "放下桶" if full else "放下桶　黄格子在%s"%unit.toward(unit.free_slot(self).spot)
		return "推着%s走"%("满桶" if full else "空桶")
	func gap(at: Vector3) -> float: return Vector2(position.x-at.x,position.z-at.z).length()
	func near_home() -> bool: return gap(unit.free_slot(self).spot)<1.3
	func use() -> void:
		if state=="地": unit.grab(self)
		elif state=="手": unit.release()
	func send_home() -> void:
		if unit.pushing==self: unit.release()
		state = "地"
		tilt = 0
		skin.transform = Transform3D.IDENTITY
		position = spot
		rotation = Vector3.ZERO
		collision_layer = 3

func _init() -> void:
	name = NAME
	boss = "秦班长"
	gate = Vector3(0.6,0,HALF.y+1)
	transform = Police.SITE*Transform3D(Basis.IDENTITY,Vector3(-36.5,0,9))

# ───────── 搭起来 ─────────
func build() -> void:
	process_physics_priority = 5
	_yard()
	_hut()
	_box()
	_street_bins()
	trike = Cart.make()
	trike.transform = BAY
	add_child(trike)
	trike.initial_transform = BAY
	trike.allowed = func() -> String: return "" if post.duty else "三轮车是班里的，换上工服才能骑"
	var rack := Spot.make(trike,Vector3(-1.52,0.35,0),Vector3(0.62,1.15,1.35),"",_rack)
	rack.words = _rack_words
	_people()
	_marks()
	add_child(litter)
	add_child(tool)
	tool.build()
	for i in 2:
		var b := _board()
		b.hide()
		add_child(b)
		_boards.append(b)
	if world: _changed()

func _yard() -> void:
	var s := Shaper.quick()
	s.solid_box(-HALF.x,-0.3,-HALF.y,HALF.x,G,HALF.y,Shaper.CONCRETE,Color("9d9c95"))
	s.box(-3.4,0.02,HALF.y,4.6,0.13,12.7,Shaper.CONCRETE,Color("93928b"))
	# 两边和后头的矮墙
	for q in [[-9,-10,-8.8,10],[8.8,-10,9,10],[-9,-10,9,-9.8]]:
		s.solid_box(q[0],G,q[1],q[2],1.25,q[3],Shaper.BRICK,Color("a7694f"))
		s.box(q[0]-0.04,1.25,q[1]-0.04,q[2]+0.04,1.33,q[3]+0.04,Shaper.CONCRETE,Color("c9c6bc"))
	for q in [[-9,-3.6],[4.8,9]]:   # 临街两段矮栏杆，当中敞着
		s.solid_box(q[0],G,9.82,q[1],0.5,10,Shaper.BRICK,Color("a7694f"))
		s.box(q[0],0.98,9.88,q[1],1.02,9.94,Shaper.PAINT,ORANGE)
		s.col(q[0],0.5,9.86,q[1],1.02,9.96)
		var n := roundi((q[1]-q[0])/0.3)
		for k in n+1: s.box(lerpf(q[0],q[1]-0.03,k/float(n)),0.5,9.89,lerpf(q[0],q[1]-0.03,k/float(n))+0.03,1.0,9.93,Shaper.PAINT,WHITE)
	# 车位、压缩箱前的黄框
	for q in [[-0.5,2.9,-0.42,7.4],[1.62,2.9,1.7,7.4],[-0.5,2.9,1.7,2.98]]: s.box(q[0],G,q[1],q[2],G+0.006,q[3],Shaper.PLAIN,WHITE)
	var d := DOCK
	for q in [[d.position.x,d.position.y,d.end.x,d.position.y+0.1],[d.position.x,d.end.y-0.1,d.end.x,d.end.y],[d.position.x,d.position.y,d.position.x+0.1,d.end.y],[d.end.x-0.1,d.position.y,d.end.x,d.end.y]]:
		s.box(q[0],G,q[1],q[2],G+0.007,q[3],Shaper.PLAIN,Color("e9b93a"))
	# 火桶和三只小凳
	s.lathe(FIRE,[[0.27,0],[0.29,0.02],[0.28,0.3],[0.3,0.32],[0.28,0.34],[0.28,0.62],[0.3,0.64],[0.28,0.66],[0.28,0.84],[0.25,0.84],[0.25,0.55],[0,0.5]],18,Shaper.METAL,Color("6d4a35"))
	s.col(FIRE.x-0.28,G,FIRE.z-0.28,FIRE.x+0.28,G+0.84,FIRE.z+0.28)
	for p: Vector3 in STOOLS:
		s.box(p.x-0.19,G+0.36,p.z-0.15,p.x+0.19,G+0.4,p.z+0.15,Shaper.WOOD,Color("a87a4c"))
		for x: float in [-0.16,0.13]:
			for z: float in [-0.12,0.09]: s.box(p.x+x,G,p.z+z,p.x+x+0.03,G+0.36,p.z+z+0.03,Shaper.WOOD,Color("8d6440"))
	# 门口的告示板
	for x: float in [-7.9,-5.1]: s.solid_box(x-0.04,G,9.3,x+0.04,2.3,9.38,Shaper.PAINT,DARK)
	s.solid_box(-7.9,0.95,9.3,-5.1,2.15,9.37,Shaper.PAINT,GREEN)
	s.box(-8.1,2.26,9.12,-4.9,2.31,9.62,Shaper.PAINT,DARK)
	s.box(-7.78,1.05,9.37,-6.62,2.05,9.374,Shaper.PLAIN,Color("f0eee4"))
	# 水龙头和拖把池
	s.solid_box(7.6,G,2.6,8.7,0.62,3.4,Shaper.CONCRETE,Color("b7b5ac"))
	s.box(7.72,0.45,2.72,8.58,0.625,3.28,Shaper.PLAIN,Color("5c6a70"))
	s.path([Vector3(8.75,1.1,3),Vector3(8.4,1.1,3),Vector3(8.4,1.0,3)],0.018,6,Shaper.CHROME,STEEL)
	_done(s,"院子")
	_word("今天谁扫哪段\n南头　桂兰姐\n院门两边　新来的\n北头　老薛",Vector3(-7.2,1.56,9.385),0.12,DARK)
	_word("环卫公告",Vector3(-6.5,2.09,9.385),0.08)
	_red_paper(Transform3D(Basis.IDENTITY,Vector3(-5.86,1.55,9.385)),"招 环 卫 工","早四点半到晚七点\n底薪 45　一件 20 来块\n满十八　不看学历　当天结\n进院找秦班长")
	for i in 3:
		var f := MeshInstance3D.new()
		var flame := Shaper.quick()
		flame.lathe(Vector3.ZERO,[[0.0,0],[0.1,0.1],[0.07,0.26],[0.0,0.46]],7,Shaper.GLOW,[Color("ff9a35"),Color("ffc04a"),Color("ff7a28")][i])
		f.mesh = flame.mesh()
		f.position = FIRE+Vector3(cos(i*2.1)*0.1,0.6,sin(i*2.1)*0.1)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		_flames.append(f)
	var glow := OmniLight3D.new()
	glow.position = FIRE+Vector3.UP*1.1
	glow.omni_range = 6
	glow.light_color = Color("ff9a4a")
	glow.light_energy = 1.6
	add_child(glow)
	_flames.append(glow)

## 班房：x -8.6 到 -2.4，z -9.4 到 -4.4，门朝院子
func _hut() -> void:
	var s := Shaper.quick()
	s.solid_box(-8.6,0,-9.4,-2.4,G+0.02,-4.4,Shaper.FLOOR_TILE,Color("c9c5b8"))
	s.wall_x(-8.6,-2.4,-4.4,0.18,G,3.0,[[-7.9,-5.7,1.1,2.4],[-4.9,-3.7,G,2.45]],Shaper.PLASTER,Color("efece2"))
	s.wall_x(-8.6,-2.4,-9.4,0.18,G,3.0,[],Shaper.PLASTER,Color("efece2"))
	for x: float in [-8.6,-2.4]: s.wall_z(-9.4,-4.4,x,0.18,G,3.0,[],Shaper.PLASTER,Color("efece2"))
	s.solid_box(-8.9,3.0,-9.7,-2.1,3.16,-3.6,Shaper.CONCRETE,Color("d9d5ca"))
	s.box(-8.94,2.82,-3.62,-2.06,3.3,-3.52,Shaper.PAINT,ORANGE)
	s.box(-8.7,G,-4.33,-4.95,0.6,-4.29,Shaper.PAINT,ORANGE)
	s.box(-3.65,G,-4.33,-2.3,0.6,-4.29,Shaper.PAINT,ORANGE)
	s.glass(Vector3(-7.9,1.1,-4.4),Vector3(-5.7,1.1,-4.4),Vector3(-5.7,2.4,-4.4),Vector3(-7.9,2.4,-4.4),Vector3.BACK)
	s.col(-7.9,1.1,-4.45,-5.7,2.4,-4.35)
	for x: float in [-7.93,-6.83,-5.73]: s.box(x,1.1,-4.48,x+0.06,2.4,-4.3,Shaper.CHROME,STEEL)
	for y: float in [1.07,2.38]: s.box(-7.93,y,-4.48,-5.67,y+0.06,-4.3,Shaper.CHROME,STEEL)
	# 更衣柜一排
	for i in 5:
		var x := -8.4+i*0.62
		s.solid_box(x,G,-9.28,x+0.6,G+1.85,-8.78,Shaper.PAINT,Color("8fa7a0"))
		s.box(x+0.02,G+0.06,-8.78,x+0.58,G+1.8,-8.765,Shaper.PAINT,Color("9db5ae"))
		s.box(x+0.47,G+0.95,-8.765,x+0.5,G+1.1,-8.745,Shaper.CHROME,STEEL)
		for k in 3: s.box(x+0.14,G+1.5+k*0.06,-8.765,x+0.46,G+1.52+k*0.06,-8.76,Shaper.PLAIN,Color("6f867f"))
	# 桌子、暖壶、碗
	s.solid_box(-4.4,G+0.68,-8.9,-2.7,G+0.74,-7.6,Shaper.WOOD,Color("a87a4c"))
	for x: float in [-4.32,-2.84]:
		for z: float in [-8.82,-7.74]: s.box(x,G,z,x+0.06,G+0.68,z+0.06,Shaper.WOOD,Color("8d6440"))
	s.col(-4.4,G,-8.9,-2.7,G+0.7,-7.6)
	s.lathe(Vector3(-2.95,G+0.74,-8.6),[[0.075,0],[0.08,0.02],[0.08,0.26],[0.045,0.33],[0.03,0.36],[0.032,0.4],[0,0.41]],16,Shaper.GLOSS,Color("c23a30"))
	for k in 3: s.lathe(Vector3(-3.3-k*0.02,G+0.74+k*0.035,-8.65),[[0.03,0],[0.065,0.05],[0.06,0.05],[0,0.015]],14,Shaper.GLOSS,Color("e9eef0"))
	# 长凳、墙上的钩子和雨衣
	s.solid_box(-8.4,G+0.4,-6.4,-8.0,G+0.45,-4.8,Shaper.WOOD,Color("a87a4c"))
	for z: float in [-6.3,-4.95]: s.box(-8.36,G,z,-8.04,G+0.4,z+0.05,Shaper.WOOD,Color("8d6440"))
	for k in 3:
		s.box(-2.52,1.75,-6.9+k*0.55,-2.47,1.8,-6.86+k*0.55,Shaper.CHROME,STEEL)
		s.box(-2.62,0.85,-7.08+k*0.55,-2.5,1.76,-6.68+k*0.55,Shaper.CLOTH,[ORANGE,Color("e9c62f"),ORANGE][k])
	Parts.lit(s,-6.4,2.94,-7.1,-4.6,2.98,-6.9,Color("fff0d2"),1.5)
	# 门外墙根的扫帚架
	for x: float in [-8.1,-6.2]: s.box(x,0.75,-4.31,x+0.04,0.8,-4.1,Shaper.METAL,DARK)
	s.box(-8.1,0.75,-4.14,-6.16,0.79,-4.1,Shaper.METAL,DARK)
	_done(s,"班房")
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = Tool.model("扫帚" if i<3 else "铁锹")
		mi.transform = Transform3D(Basis.from_euler(Vector3(0.1,0.3*i,0)),Vector3(-7.95+i*0.52,G,-3.98))
		mi.visibility_range_end = 70
		add_child(mi)
	_word("望 山 路 环 卫 班",Vector3(-5.5,3.06,-3.5),0.34)
	_word("更衣柜",Vector3(-6.85,G+2.05,-9.29),0.16,DARK)
	_word("弯得下腰\n抬得起头",Vector3(-2.51,2.3,-8.2),0.2,ORANGE,-PI/2)
	_lamp(Vector3(-5.5,2.6,-6.9),6.5,1.4)
	_lamp(Vector3(-5.5,2.75,-3.2),9,1.6)
	_porridge = Node3D.new()
	add_child(_porridge)
	_porridge.position = Vector3(-3.75,G+0.74,-8.0)
	s = Shaper.quick()
	s.lathe(Vector3.ZERO,[[0.035,0],[0.08,0.065],[0.075,0.065],[0.068,0.05],[0,0.05]],18,Shaper.GLOSS,Color("e9eef0"))
	s.lathe(Vector3.ZERO,[[0.069,0.051],[0,0.053]],18,Shaper.GLOSS,Color("ecd9a0"))
	s.lathe(Vector3(0.2,0,0.02),[[0.05,0],[0.08,0.012],[0,0.01]],14,Shaper.GLOSS,Color("e9eef0"))
	s.ell(Vector3(0.2,0.045,0.02),Vector3(0.06,0.04,0.055),12,6,Shaper.PLAIN,Color("f1e8d6"))
	_porridge.add_child(s.build("热粥"))
	_porridge.hide()

func _box() -> void:
	var s := Shaper.quick()
	var a := 3.0
	var b := 7.6
	s.solid_box(a,G,-9.6,b,G+0.35,-6.2,Shaper.PAINT,DARK)
	s.solid_box(a,G+0.35,-9.6,b,2.35,-8.2,Shaper.PAINT,GREEN)     # 压缩机头
	for x: float in [a,b-0.14]: s.solid_box(x,G+0.35,-8.2,x+0.14,1.55,-6.2,Shaper.PAINT,GREEN)
	s.solid_box(a,G+0.35,-6.32,b,1.12,-6.2,Shaper.PAINT,GREEN)
	s.box(a-0.02,1.12,-6.34,b+0.02,1.18,-6.18,Shaper.PAINT,Color("e9b93a"))
	for i in 8: s.box(a+0.3+i*0.55,1.75,-8.2,a+0.55+i*0.55,1.95,-8.19,Shaper.PLAIN,Color("e9b93a") if i%2 else DARK)
	for x: float in [a+0.6,b-0.7]: s.tube(Vector3(x,1.35,-8.3),Vector3(x,1.35,-7.3),0.07,0.07,10,Shaper.CHROME,STEEL,true)
	# 把手的立柱
	s.solid_box(2.35,G,-6.3,2.65,1.05,-6.05,Shaper.PAINT,Color("e9b93a"))
	s.tube(Vector3(2.5,1.05,-6.17),Vector3(2.5,1.4,-6.05),0.018,0.018,8,Shaper.METAL,DARK,true)
	s.ell(Vector3(2.5,1.42,-6.04),Vector3.ONE*0.045,10,6,Shaper.GLOSS,Color("c4231c"))
	_done(s,"压缩箱")
	_word("垃圾压缩箱　手别伸进去",Vector3((a+b)/2,1.55,-8.185),0.17)
	s = Shaper.quick()
	s.box(-2.12,0,-0.06,2.12,0.95,0.06,Shaper.METAL,Color("7a8488"))
	_ram = s.build("推板")
	_ram.position = Vector3((a+b)/2,G+0.4,-7.9)
	add_child(_ram)
	for i in 12:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.22,0.13,0.2)*(0.8+0.5*fposmod(i*0.37,1.0))
		mi.mesh = box
		mi.material_override = StandardMaterial3D.new()
		mi.material_override.albedo_color = [Color("8d6334"),Color("e4e0d4"),Color("2f3336"),Color("a8752c")][i%4]
		mi.hide()
		add_child(mi)
		_bits.append(mi)

# ───────── 绿桶 ─────────
func _street_bins() -> void:
	var s := Shaper.quick()
	for side: float in [-1,1]:   # 上大下小的桶身
		s.quad(Vector3(side*0.23,0.07,0.2*side),Vector3(side*0.23,0.07,-0.2*side),Vector3(side*0.29,0.95,-0.33*side),Vector3(side*0.29,0.95,0.33*side),Vector3(side,0.05,0).normalized(),Shaper.PLAIN,GREEN)
		s.quad(Vector3(-side*0.23,0.07,side*0.2),Vector3(side*0.23,0.07,side*0.2),Vector3(side*0.29,0.95,side*0.33),Vector3(-side*0.29,0.95,side*0.33),Vector3(0,0.1,side).normalized(),Shaper.PLAIN,GREEN)
		s.tube(Vector3(side*0.24,0.1,-0.24),Vector3(side*0.3,0.1,-0.24),0.1,0.1,14,Shaper.PLAIN,DARK,true)
	s.box(-0.32,0.92,-0.36,0.32,0.97,0.36,Shaper.PLAIN,GREEN.darkened(0.15))
	s.box(-0.26,0.968,-0.3,0.26,0.972,0.3,Shaper.PLAIN,Color("1b2420"))
	s.tube(Vector3(-0.26,1.0,-0.42),Vector3(0.26,1.0,-0.42),0.018,0.018,8,Shaper.PLAIN,GREEN.darkened(0.2),true)
	for x: float in [-0.26,0.24]: s.box(x,0.94,-0.43,x+0.02,1.01,-0.34,Shaper.PLAIN,GREEN.darkened(0.2))
	s.box(-0.13,0.5,0.262,0.13,0.72,0.3,Shaper.PLAIN,WHITE)
	var shell := s.mesh()
	s = Shaper.quick()
	for q in [[-0.1,1.02,0.06,0.2,"2b2f33"],[0.13,1.0,-0.1,0.17,"3b4046"],[-0.04,1.13,-0.12,0.14,"d9d5c8"],[0.12,1.08,0.17,0.1,"b8432f"]]:
		s.ell(Vector3(q[0],q[1],q[2]),Vector3(q[3],q[3]*0.72,q[3]*0.9),10,6,Shaper.GLOSS,Color(q[4]))
	s.box(-0.24,0.95,0.12,-0.02,1.16,0.16,Shaper.PLAIN,Color("b98f5f"))
	var rubbish := s.mesh()
	s = Shaper.quick()   # 地上画的格子
	for q in [[-0.55,-0.6,0.55,-0.5],[-0.55,0.5,0.55,0.6],[-0.55,-0.6,-0.45,0.6],[0.45,-0.6,0.55,0.6]]: s.box(q[0],0,q[1],q[2],0.008,q[3],Shaper.PLAIN,Color("e9b93a"))
	var square := s.mesh()
	for at: Vector3 in BINS:
		var b := Bin.new()
		b.unit = self
		b.spot = at
		b.slot = bins.size()
		b.name = "绿桶"
		b.collision_layer = 3
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.62,1.15,0.76)
		cs.shape = box
		cs.position.y = 0.58
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = shell
		b.skin.add_child(mi)
		b.heap = MeshInstance3D.new()
		b.heap.mesh = rubbish
		b.skin.add_child(b.heap)
		b.add_child(b.skin)
		add_child(b)
		b.position = at
		for q in [mi,b.heap]: q.visibility_range_end = 130
		bins.append(b)
		var mark := MeshInstance3D.new()
		mark.mesh = square
		mark.position = at
		mark.visibility_range_end = 50
		add_child(mark)
		mark.add_child(_slot_sign())
		slots.append(mark)

## 格子空着时立在后头的牌子：四面都写字，从人行道两头、马路上都认得出来
func _slot_sign() -> Node3D:
	var n := Node3D.new()
	var s := Shaper.quick()
	s.lathe(Vector3(0,0,-0.85),[[0.17,0],[0.17,0.05],[0.03,0.07],[0,0.07]],16,Shaper.PAINT,DARK)
	s.tube(Vector3(0,0.05,-0.85),Vector3(0,1.5,-0.85),0.022,0.022,10,Shaper.METAL,STEEL,true)
	s.box(-0.3,1.5,-1.15,0.3,2.05,-0.55,Shaper.PLAIN,Color("f2c51f"))
	for y: float in [1.47,2.05]: s.box(-0.32,y,-1.17,0.32,y+0.03,-0.53,Shaper.PLAIN,GREEN)
	for k in 4: s.box(-0.38,0,-0.4+k*0.23,0.38,0.008,-0.3+k*0.23,Shaper.PLAIN,Color("e9b93a"))   # 空格子里的黄杠
	n.add_child(s.build("牌子"))
	for k in 4:
		var yaw := k*PI/2
		var l := _word("绿桶\n放这儿",Vector3(sin(yaw)*0.33,1.79,-0.85+cos(yaw)*0.33),0.17,Color("241d12"),yaw,n)
		l.outline_size = 8   # 描粗些，远处也认得出
		l.outline_modulate = l.modulate
	n.hide()
	return n

## 黄线贴着步道的砖面画。砖面比踩着的碰撞面高，每段又错开一点，得照脚下那段步道的模型来
func _lay(q: Node3D) -> void:
	var top := -INF
	for root: Node3D in litter.streets().active.values():
		for part in [["步道",0.21,4.4,0.063],["门前",4.4,6.5,0.05]]:   # 从哪铺到哪、面有多高，见 街边造型.gd
			var walk := root.get_node_or_null(part[0]) as Node3D
			if not walk: continue
			var v := walk.to_local(q.global_position)
			if v.x<0 or v.x>1 or v.z<part[1] or v.z>part[2]: continue
			v.y = part[3]
			top = maxf(top,to_local(walk.to_global(v)).y)
	if top>-INF: q.position.y = top+0.004

## 推着的桶能放哪格：空着的里头挑最近的，几只桶一个样，不认死哪只归哪格
func free_slot(b: Bin) -> Bin:
	var best := b
	for q in bins: if not q.home() and b.gap(q.spot)<b.gap(best.spot): best = q
	return best

## 从人站的地方看，院子坐标 at 在哪边、多远
func toward(at: Vector3) -> String:
	var v := to_global(at)-player.global_position
	var side: String = ["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(Vector2(v.x,v.z).angle()/(PI/4)),8)]
	return "%s边 %d 米"%[side,maxi(1,roundi(Vector2(v.x,v.z).length()))]

func grab(b: Bin) -> void:
	if pushing or player.riding: return
	if tool.kind!="": tool.take("")
	pushing = b
	b.state = "手"
	b.collision_layer = 0
	player.spare = b
	player.stride = 0.8

func release() -> void:
	var b := pushing
	if b==null: return
	pushing = null
	player.stride = 1.0
	if player.spare==b: player.spare = null
	if b.state!="手": return
	b.state = "地"
	b.collision_layer = 3
	if b.near_home():
		var other := free_slot(b)   # 放进了别的空格，就跟那只桶换格子
		var mine_ := [b.spot,b.slot]
		b.spot = other.spot
		b.slot = other.slot
		other.spot = mine_[0]
		other.slot = mine_[1]
		b.position = b.spot
		b.rotation = Vector3.ZERO
	else: b.position.y = _floor(b.position)

func _floor(p: Vector3) -> float:
	var from := to_global(p+Vector3.UP*1.2)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*2.6,1 | DriveVehicle.ROAD_MASK,[player.get_rid(),trike.get_rid()]+bins.map(func(b): return b.get_rid())))
	return to_local(hit.position).y if hit else p.y

func _tick_bins(dt: float) -> void:
	if pushing:
		var b := pushing
		if player.riding or player.flying or player.held or player.locked or not world.in_city: release()
		else:
			var at := to_local(player.global_position+tool.ahead()*0.78)
			b.position = Vector3(at.x,lerpf(b.position.y,_floor(at),0.3),at.z)
			b.global_rotation = Vector3(0,player.facing()+PI,0)
			b.tilt = move_toward(b.tilt,0.32,dt*2)
	for b in bins:
		slots[b.slot].get_child(0).visible = not b.home()
		if b.state=="地": b.tilt = move_toward(b.tilt,0,dt*3)
		if b.state!="倒":
			b.skin.transform = Transform3D(Basis(Vector3.RIGHT,-b.tilt),Vector3(0,0.03*b.tilt,0))
			continue
		b.t += dt/2.2
		var up := smoothstep(0,0.4,b.t)*(1.0-smoothstep(0.72,1.0,b.t))
		var spin := smoothstep(0.22,0.5,b.t)*(1.0-smoothstep(0.66,0.9,b.t))
		if b.t>0.52 and b.full:
			b.full = false
			trike.fill(30)
		# 桶的 +Z 对着车斗，提起来往前翻
		var base: Transform3D = trike.transform*Transform3D(Basis(Vector3.UP,PI/2),Vector3(-2.02,0.05,0))
		b.transform = base*Transform3D(Basis(Vector3.RIGHT,spin*2.25),Vector3(0,up*1.12,up*0.12))
		b.skin.transform = Transform3D.IDENTITY
		if b.t>=1:
			b.state = "地"
			b.collision_layer = 3
			b.rotation = Vector3(0,b.rotation.y,0)
			b.position.y = _floor(b.position)
			if post.piece is Work.Bins: post.boss_says(post.piece.step(),7)

# ───────── 车尾的家伙 ─────────
func _rack_words() -> String:
	if pushing: return "把桶挂上车尾，举起来倒" if pushing.full else "这桶已经空了，推回黄格子，在%s"%toward(free_slot(pushing).spot)
	if tool.carried: return "把这一锹倒进车斗"
	if not post.duty and not post.trying:   # 试工完了、半路不干了，手里的家伙还得能放回来
		return "车后头插着扫帚和铁锹" if tool.kind=="" else "把%s放回车上"%tool.kind
	match tool.kind:
		"": return "拿扫帚"
		"扫帚": return "放下扫帚，换铁锹"
		"铁锹": return "放下铁锹，提上盐桶" if world.day_night.weather_mode==6 else "把铁锹插回去"
		_: return "把盐桶放回车上"

func _rack() -> void:
	if pushing:
		if not pushing.full: return
		var b := pushing
		b.state = "倒"
		b.t = 0
		release()
		return
	if tool.carried:
		trike.fill(tool.carried.size(),tool.carried.count(Litter.SNOW)*2>tool.carried.size())
		tool.carried = []
		return
	if not post.duty and not post.trying:
		if tool.kind=="": post.say("班里的家伙，应聘上了才好动" if post.hiring() else "先去屋里柜子换上工服，再来拿家伙")
		else:
			tool.take("")
			hud._help(8)
		return
	match tool.kind:
		"": if not hands_full(): tool.take("扫帚")
		"扫帚": tool.take("铁锹")
		"铁锹": tool.take("盐桶" if world.day_night.weather_mode==6 else "")
		_: tool.take("")
	hud._help(8)

# ───────── 压缩箱 ─────────
func docked() -> bool:
	return absf(trike.speed)<0.4 and DOCK.grow(0.5).has_point(Vector2(trike.position.x,trike.position.z))

func pressing() -> bool: return _press>=0

func _lever_words() -> String:
	if _press>=0: return "正压着呢"
	if trike.cargo_count<=0: return "压缩箱的把手　车斗是空的"
	return "扳把手，把车斗里的翻进压缩箱" if docked() else "压缩箱的把手　三轮车得停进黄框里"

func _lever() -> void:
	if _press>=0 or trike.cargo_count<=0 or not docked() or not post.duty: return
	if player.riding==trike: return
	_press = 0.0
	_was = trike.cargo_count

func _tick_press(dt: float) -> void:
	if _press<0: return
	_press += dt
	var k := clampf(_press/2.4,0,1)
	trike.cargo_count = roundi(_was*(1.0-k))
	trike.show_cargo()
	var bed: Vector3 = trike.transform*Vector3(-0.8,1.1,0)
	for i in _bits.size():
		var u := fposmod(_press*1.1+i/12.0,1.0)
		_bits[i].visible = _press<2.4
		_bits[i].position = bed.lerp(Vector3(5.3+sin(i*2.0)*1.2,1.0,-7.2),u)+Vector3.UP*sin(u*PI)*1.1
		_bits[i].rotation = Vector3(u*7+i,i,u*5)
	_ram.position.z = -7.9+1.35*sin(clampf((_press-2.2)/1.8,0,1)*PI)
	if _press>4.0: _press = -1.0

# ───────── 人 ─────────
func _people() -> void:
	_chief(_person(false,"环卫工",52,60),STOOLS[0],PI*0.25)
	for q in MATES:
		var m := Mate.new()
		m.title = q[0]
		m.lane = q[4]
		m.w.actor = _person(q[1],"环卫工",q[2],q[3])
		m.seat = STOOLS[mates.size()+1]
		m.w.actor.hide()
		m.broom.mesh = Tool.model("扫帚")
		m.w.actor.add_child(m.broom)
		var talk := Spot.make(m.w.actor,Vector3(0,0.2,0),Vector3(0.8,1.6,0.8),"跟%s搭句话"%q[0],func() -> void:
			m.line += 1
			post.say(m.title+"："+CHAT[m.title][m.line%4]))
		m.w.actor.set_meta("spot",talk)
		mates.append(m)

## 低头扎扫帚
func _idle(a: Node3D, t: float) -> void:
	a.bend(0.0)
	a.head.rotation.x = -0.45
	a.reach(0,Vector3(-0.1,0.98+0.02*sin(t*3),-0.36))
	a.reach(1,Vector3(0.12+0.07*sin(t*3),1.0+0.06*cos(t*3),-0.36))

# ───────── 同事 ─────────
func _duty_at(h: float) -> String:
	if h>=4.5 and h<7.5 or h>=8.0 and h<11.5 or h>=13.0 and h<17.5: return "扫"
	return "歇" if h>=4.2 and h<19.5 else "不在"

func _tick_mate(m: Mate, dt: float, here: Vector3) -> void:
	var want := _duty_at(world.day_night.hour)
	var far := m.w.at.distance_to(here)
	var a: Node3D = m.w.actor
	if m.goal!=want:
		m.goal = want
		m.w.speed = 0
		var mid := (m.lane.x+m.lane.y)/2
		if want=="不在":
			m.way = [Vector3(1.5,G,8),Vector3(1.5,0.1,LANE),Vector3(signf(mid)*150,0.1,LANE)]
			m.state = "走"
		else:
			var end := m.seat if want=="歇" else Vector3(mid,0.1,LANE)
			if m.state=="不在" or far>90 and end.distance_to(here)>60:   # 离得远，直接到位
				m.w.at = end
				m.state = want
			else:
				m.state = "走"
				m.way = [Vector3(m.w.at.x,0.1,LANE),Vector3(1.5,0.1,LANE),Vector3(1.5,G,8),end] if want=="歇" else [Vector3(1.5,G,8),Vector3(1.5,0.1,LANE),end]
	if m.state=="不在" or far>120:
		a.hide()
		a.get_meta("spot").collision_layer = 0
		return
	a.show()
	m.broom.visible = m.state=="走"
	m.broom.transform = Transform3D(Basis.from_euler(Vector3(-0.5,0,0.1)),Vector3(0.27,0.2,0.3))   # 走路时提着
	a.get_meta("spot").collision_layer = 2
	match m.state:
		"走":
			if m.way.is_empty(): m.state = m.goal
			elif _go(m.w,m.way[0],1.35,dt): m.way.pop_front()
			_pose(m.w)
			if m.state=="不在": a.hide()
		"歇":
			m.w.at = m.seat
			a.position = m.seat+Vector3.UP*(0.42-0.83*a.scale.y)
			a.sit(atan2(m.seat.x-FIRE.x,m.seat.z-FIRE.z))
			if _flames[0].visible:   # 伸手烤火
				for i in 2: a.reach(i,Vector3((i*2-1)*0.12,1.0,-0.52))
		"扫": _sweep_along(m,dt)
		"收":
			m.t -= dt
			_pose(m.w)
			a.bend(-0.55)
			for i in 2: a.reach(i,Vector3((i*2-1)*0.14,0.62,-0.5))
			if m.t<=0: m.state = "扫"

func _sweep_along(m: Mate, dt: float) -> void:
	var a: Node3D = m.w.actor
	var end := m.lane.y if m.dir>0 else m.lane.x
	var t := Time.get_ticks_msec()*0.001+m.lane.x
	var z := LANE-0.4+1.1*sin(m.w.at.x*0.35+m.dir)
	if absf(m.w.at.x-end)<0.3: m.dir = -m.dir
	else: _go(m.w,Vector3(m.w.at.x+m.dir*0.8,0,z),0.5,dt)
	var fore := Vector3(-sin(m.w.yaw),0,-cos(m.w.yaw))
	var stroke := sin(t*4.2)
	if stroke>0: litter.sweep(to_global(m.w.at),global_basis*fore,dt,1.0)
	_pose(m.w)
	a.bend(-0.2)
	var head := Vector3(0.05+0.26*stroke,0.03,-0.95)
	var up := (Vector3(0.02+0.05*stroke,1.42,-0.18)-head).normalized()
	m.broom.show()
	m.broom.transform = Transform3D(Basis(up.cross(Vector3.BACK).normalized(),up,up.cross(Vector3.BACK).normalized().cross(up)),head)
	a.reach(0,head+up*1.4)
	a.reach(1,head+up*1.08)
	a.head.rotation.x = -0.3
	m.t -= dt
	if m.t<=0:
		m.t = 1.0
		var h: Array = litter.heap(to_global(m.w.at+fore*1.2))
		if h[1]>=4:   # 地上本来就不多，攒几片就收
			litter.scoop(h[0],60,0.9)
			m.state = "收"
			m.t = 1.8

# ───────── 要对准按的地方 ─────────
func _marks() -> void:
	var locker := Spot.make(self,Vector3(-6.85,G,-9.0),Vector3(3.1,1.9,0.6),"",post.locker)
	locker.words = post.locker_words
	var wall := Spot.make(self,Vector3(-7.15,G,-3.98),Vector3(2.2,1.6,0.6),"",_rack)
	wall.words = _rack_words
	var lever := Spot.make(self,Vector3(2.5,0.7,-6.1),Vector3(0.5,1.0,0.5),"",_lever)
	lever.words = _lever_words
	var paper := Spot.make(self,Vector3(-6.5,0.9,9.42),Vector3(2.9,1.3,0.16),"",_read)
	paper.words = func() -> String: return "看看招工的红纸" if post.hiring() else "看看公告板"
	var bowl := Spot.make(self,Vector3(-3.7,G+0.7,-8.0),Vector3(0.6,0.35,0.5),"",_eat)
	bowl.words = func() -> String: return "喝碗热粥，吃个包子" if _porridge.visible else "桌上空着"
	Spot.make(self,Vector3(-2.95,G+0.72,-8.6),Vector3(0.25,0.5,0.25),"倒杯热水喝",func() -> void:
		if player.life.data.enabled: player.life.change(2,18)
		post.say("喝了杯热水，身上暖和了"))
	for p: Vector3 in STOOLS.slice(1)+[Vector3(-8.2,G+0.05,-5.6)]: _seat(p)
	_recall = Spot.make(self,Vector3(0.6,G,5.2),Vector3(1.6,0.9,2.6),"请同事把三轮车骑回来",func() -> void:
		if not astray(): return
		trike.park(BAY)
		post.say("三轮车骑回来了"))
	_place_name(HALF)

func _seat(at: Vector3) -> void:
	var spot := Spot.make(self,at,Vector3(0.5,0.6,0.5),"坐下歇会儿",func() -> void:
		var plaza: Node3D = get_parent().get_node("星华广场实景")
		plaza.sit(plaza.transform.affine_inverse()*(transform*(at+Vector3.UP*0.4)),rotation.y-plaza.rotation.y+PI))
	spot.set_meta("at",at)
	_seats.append(spot)
var _seats: Array[StaticBody3D] = []

func _read() -> void:
	if post.hiring(): post.say("红纸上写着：招环卫工。早四点半到晚七点，底薪 45，一件 20 来块，满十八，当天结。进院找秦班长"+("" if boss_in() else "　（这会儿人都下班了，早上四点半再来）"),6)
	else: post.say("今天的路段：院门两边归你，桂兰姐扫南头，老薛扫北头",4)

func _eat() -> void:
	if not _porridge.visible: return
	_ate = world.day_night.date
	_porridge.hide()
	if player.life.data.enabled:
		player.life.change(1,30)
		player.life.change(2,12)
		player.life.change(5,5)
	post.say("早点铺老板娘端来的小米粥，还冒着热气。喝完手都不凉了")

# ───────── 接上世界 ─────────
func link(travel: Travel, owner_hud) -> void:
	player = travel.player
	tool.player = player
	tool.litter = litter
	litter.beat = mine
	litter.setup(travel)
	link_post("环卫工",travel,owner_hud)

## 换上、脱下工服
func geared(on: bool) -> void:
	if on: return
	if pushing: release()
	if tool.kind!="": tool.take("")
	if player.riding==trike: trike.release()

func astray() -> bool: return player.riding!=trike and trike.position.distance_to(BAY.origin)>6

# ───────── 路段 ─────────
## 有向边 e 的人行道在院子坐标里怎么摆：原点在路中线，x 顺着路，z 往店铺
func frame(e: int) -> Transform3D:
	if _frames.has(e): return _frames[e]
	var flow: Node3D = litter.flow
	var a: Vector2 = flow._start(e)
	var d: Vector2 = flow._direction(e)
	var base: Vector2 = flow.streets.base
	var t := transform.affine_inverse()*Transform3D(Basis(Vector3.UP,-d.angle()),Vector3(a.x-base.x,flow.levels[e>>1][e%2],a.y-base.y))
	_frames[e] = t
	return t

func half(e: int) -> float: return litter.flow.net.widths[e>>1]*0.5
## 沿路 x 米、离路沿 z 米的地方，世界坐标
func spot(e: int, x: float, z: float) -> Vector3: return global_transform*(frame(e)*Vector3(x,0.1,half(e)+z))
func along(e: int, at: Vector3) -> float: return (frame(e).affine_inverse()*to_local(at)).x

var _mine := {}
## 这条边是不是院门前那段、归玩家扫的
func mine(e: int) -> bool:
	if _mine.has(e): return _mine[e]
	var t := frame(e)
	var kerb := t*Vector3(0,0,half(e))
	var ok := absf(t.basis.x.z)<0.15 and kerb.z>13 and kerb.z<20 and t.basis.z.z<0
	if ok:
		var other := t*Vector3(litter.flow._lengths[e>>1],0,half(e))
		ok = minf(kerb.x,other.x)<BEAT-8 and maxf(kerb.x,other.x)>8-BEAT
	_mine[e] = ok
	return ok

## 挑一段最脏的：[边, 从哪到哪]。reach 是离院门多远以内
func _dirtiest(long: float, reach: float) -> Array:
	var best := []
	var most := -1.0
	for e: int in litter.patches:
		if not mine(e): continue
		var q = litter.patches[e]
		var x: float = q.span.x
		while x+long<=q.span.y:
			var mid := frame(e)*Vector3(x+long/2,0,half(e))
			if absf(mid.x)<reach:
				var n: float = litter.count(e,x,x+long)-absf(mid.x)*0.12
				if n>most:
					most = n
					best = [e,Vector2(x,x+long)]
			x += 2.0
	return best

func _sweep(trial: bool) -> Work.Sweep:
	var long := 7.0 if trial else 11.0
	var q := _dirtiest(long,9.0 if trial else BEAT)
	if q.is_empty(): return null
	var p := Work.Sweep.new()
	p.unit = self
	p.e = q[0]
	p.span = q[1]
	p.trial = trial
	p.title = "试工" if trial else "扫街"
	var mid := frame(p.e)*Vector3((p.span.x+p.span.y)/2,0,0)
	var side := "院门口" if absf(mid.x)<8 else "出院门往右" if mid.x<0 else "出院门往左"
	p.brief = "扫帚在三轮车后头插着。门口两块黄牌子当中这一段，扫成堆，铲到车斗里，我看看" if trial else "%s，两块黄牌子当中那段归你%s"%[side,"，雪扫完撒层盐" if world.day_night.weather_mode==6 else "，扫完装车"]
	if not trial:
		var roll: int = posmod(hash([world.day_night.date,post.row().count]),4)
		p.twist = ["钱包","乱扔","起风",""][roll]
		if p.twist=="钱包" and world.city.station.book().get("carry","")!="": p.twist = "乱扔"
	return p

func trial() -> Work.Piece: return _sweep(true)

func next_piece() -> Work.Piece:
	var full := bins.filter(func(b): return b.full)
	var p: Work.Piece
	if trike.cargo_count>=trike.FULL*0.8:
		p = Work.Unload.new()
		p.title = "倒车"
		p.brief = "车斗满了，开回院里，停到压缩箱跟前的黄框里，扳把手倒掉"
	elif full.size()>=2 and _last!="桶":
		p = Work.Bins.new()
		p.todo = full
		p.title = "倒桶"
		p.brief = "街边那 %d 只绿桶满了。车开到跟前，把桶推到车尾挂上倒，倒完推回格子里"%full.size()
		_last = "桶"
	else:
		_last = "扫"
		return _sweep(false)
	p.unit = self
	return p

# ───────── 黄牌子 ─────────
func _board() -> Node3D:
	var n := Node3D.new()
	var s := Shaper.quick()
	for side: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.RIGHT,-side*0.22),Vector3(0,0,side*0.15)))
		s.box(-0.17,0,-0.008,0.17,0.68,0.008,Shaper.PLAIN,Color("f2c51f"))
		s.pop()
	n.add_child(s.build("牌子"))
	for side: float in [-1,1]:
		var l := _word("正在\n清扫",Vector3(0,0.36,side*0.092),0.14,Color("241d12"),0.0,n)
		l.rotation = Vector3(-0.22,0.0 if side>0 else PI,0)
	return n

func boards(e: int, span: Vector2) -> void:
	for i in 2:
		_boards[i].show()
		_boards[i].global_position = spot(e,span[i],2.9)-Vector3.UP*0.03
		_boards[i].rotation.y = PI/2

func boards_away() -> void: for b in _boards: b.hide()

# ───────── 变数 ─────────
func twist_off() -> void:
	if _twist.has("包") and is_instance_valid(_twist["包"]): _twist["包"].queue_free()
	_twist.clear()

func twist_tick(p: Work.Sweep, dt: float) -> void:
	var done := 1.0-p.left()/float(p.total)
	match p.twist:
		"钱包":
			if done<0.4 or _twist.has("包"): return
			var mi := MeshInstance3D.new()
			mi.mesh = world.city.station.errands.thing("钱包")
			add_child(mi)
			mi.global_position = spot(p.e,(p.span.x+p.span.y)/2+1.5,1.3)-Vector3.UP*0.03
			_twist["包"] = mi
			Spot.make(mi,Vector3(0,-0.05,0),Vector3(0.6,0.5,0.6),"捡起扫出来的钱包",func() -> void:
				var b: Dictionary = world.city.station.book()
				if b.get("carry","")!="": return
				b.carry = "钱包"
				mi.hide()
				mi.get_child(0).collision_layer = 0
				post.say("叶子底下扫出个钱包，里头有身份证　隔壁就是派出所，交给报案台",5))
		"起风":
			if _twist.has("风") or world.day_night.climate.y>0.4: return
			var h: Array = litter.heap(tool.front(1.0),2.5)
			_twist["堆"] = _twist.get("堆",0.0)+dt if h[1]>=14 and not tool._on and tool.kind!="" else 0.0
			if _twist["堆"]<5.0: return
			_twist["风"] = true
			litter.gust(h[0],global_basis*Vector3(1,0,0.2),4.0)
			post.say("平地起了一阵风，叶堆给吹散了一片")
		"乱扔":
			if done<0.45 or _twist.has("人") or _passer: return
			_twist["人"] = true
			_stroll_in(p)

# 走过来一个人，随手把纸杯扔在刚扫过的地上。叫住他，他自己会捡
func _stroll_in(p: Work.Sweep) -> void:
	var mid := to_local(spot(p.e,(p.span.x+p.span.y)/2,2.4))
	var from := -1.0 if to_local(player.global_position).x>mid.x else 1.0
	_passer = Errands.Walker.new()
	var a := Actor.new()
	a.gear = false
	a.look = Looks.look(0,"程序员",1,734%4,27,734)
	add_child(a)
	a.scale = Vector3.ONE*a.look.height
	_passer.actor = a
	_passer.at = mid+Vector3(from*34,0,0)
	var s := Spot.make(a,Vector3.ZERO,Vector3(0.9,1.8,0.9),"",_call_back)
	s.words = func() -> String: return "叫住他：杯子掉了" if _twist.get("步","")=="扔了" else "跟他打个招呼"
	_twist.merge({"步":"来","扔":mid,"往":-from,"时":0.0})
	a.props.put("茶杯",Vector3(0.2,1.05,-0.3))

func _call_back() -> void:
	if _twist.get("步","")!="扔了":
		post.say("他摆摆手，接着往前走")
		return
	_twist["步"] = "回头"
	post.say("你：哎，杯子掉了！　他：啊，对不住，对不住……")

func _tick_passer(dt: float) -> void:
	if _passer==null: return
	var step: String = _twist.get("步","走")
	var w := _passer
	var there: Vector3 = _twist.get("扔",w.at)
	match step:
		"来":
			if _go(w,there,1.4,dt):
				_twist["步"] = "扔了"
				_twist["杯"] = litter.drop(to_global(w.at+Vector3(0.3,0,0.3)),Litter.CUP)
				post.say("那人喝完水，随手把纸杯扔在你刚扫过的地上")
		"回头":
			if _go(w,there,1.8,dt):
				_twist["时"] += dt
				if _twist["时"]>1.2:
					litter.scoop(to_global(there+Vector3(0.3,0,0.3)),1,0.5)
					player.life.change(5,4)
					_twist["步"] = "走"
		_: _go(w,w.at+Vector3(_twist.get("往",1.0)*2.0,0,0),1.4,dt)
	_pose(w)
	if step in ["来","回头"]: w.actor.reach(1,Vector3(0.2,1.05,-0.32))
	if step=="回头" and w.speed==0: w.actor.bend(-0.7)
	if step=="来": w.actor.props.put("茶杯",Vector3(0.2,1.08,-0.34))
	var gap := w.at.distance_to(to_local(player.global_position))
	if gap>48 or not _awake:
		w.actor.queue_free()
		_passer = null

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not world: return
	litter.tick(dt)
	var here := to_local(player.global_position)
	var near := world.in_city and Vector2(here.x,here.z).length()<AWAKE
	if near!=_awake:
		_awake = near
		if not near:
			if pushing: release()
			chief.actor.hide()
			for m: Mate in mates:
				m.w.actor.hide()
				m.state = "不在"
				m.goal = ""
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		_refresh(here)
	if not near: return
	_tick_bins(dt)
	_tick_press(dt)
	_step += dt
	if _step<0.015: return
	dt = _step
	_step = 0
	_tick_chief(dt)
	for m: Mate in mates: _tick_mate(m,dt,here)
	_tick_passer(dt)
	if _flames[0].visible:
		var t := Time.get_ticks_msec()*0.001
		for i in 3: _flames[i].scale = Vector3(1,0.8+0.35*sin(t*(7+i*1.7)+i),1)
		_flames[3].light_energy = 1.5+0.25*sin(t*11)

func _refresh(here: Vector3) -> void:
	post.remind()
	var h: float = world.day_night.hour
	var cold := world.day_night.quarter()==3 or world.day_night.quarter()==2 and h<8
	for f in _flames: f.visible = cold and h>=4.2 and h<9.5
	for l in _lamps: l.visible = h<7.2 or h>17.8 and h<20.5
	_porridge.visible = h>=6.5 and h<9 and _ate!=world.day_night.date and post.row().on
	_recall.collision_layer = 2 if astray() and post.duty else 0
	if trike.position.distance_to(BAY.origin)<25 and player.riding!=trike: trike.service()
	for t in trike.hung: trike.hung[t].visible = tool.kind!=t
	for q in slots: if here.distance_to(q.position)<80: _lay(q)
	var half_day: int = world.day_night.date*2+int(h>=12)
	if _shift!=half_day:
		_shift = half_day
		if not post.piece is Work.Bins:
			for b in bins: if b.home(): b.full = true
	# 下了班、人也走远了，同事把车骑回来
	if not post.duty and astray() and trike.position.distance_to(here)>70 and BAY.origin.distance_to(here)>50: trike.park(BAY)
	if post.duty:
		for e: int in litter.patches: if mine(e): litter.settle(e,150)
	for s in _seats:   # 同事坐着的凳子不能再坐
		var at: Vector3 = s.get_meta("at")
		s.collision_layer = 0 if mates.any(func(m): return m.state=="歇" and m.seat==at) else 2
