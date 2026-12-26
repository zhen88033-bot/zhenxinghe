extends "res://脚本/单位.gd"
## 万民会堂剧场：万民会堂地铁口东北边，公交站后头。前厅、观众厅、台口大幕、台上、后台，一间屋一直走通。
## 坐标是会堂自己的：+Z 朝马路，x 往东；占 x -14 到 14、z -14 到 14。观众厅的中线在 x -2，东边一条过道通后台。
## 台上摆什么、谁检票进来坐在哪儿、灯追没追上人，都是真的。应聘到领钱在 岗位.gd，三样活在 剧场活计.gd。
const Work := preload("res://脚本/剧场活计.gd")
const Guests := preload("res://脚本/客人.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const NAME := "万民会堂剧场"
const HALF := Vector2(14,14)
const SITE := Transform3D(Basis(Vector3(0.96287,0,-0.26996),Vector3.UP,Vector3(0.26996,0,0.96287)),Vector3(761.79,0,-251.73))
const F := 0.3             # 前厅、观众厅地面
const S := 1.2             # 台面
const CX := -2.0
const HIGH := 8.6
const OPEN := Vector2(-8.5,4.5)               # 台口从哪到哪
const RED := Color("8f1f22")
const GOLD := Color("d2a24a")
const STONE := Color("b3a994")
const PALE := Color("c2b9a6")    # 柱子和檐口
const WOOD := Color("8a5a35")
const NO_TRIAL := "台上正合成呢，过会儿再来"
const ASK := ["来当助理的？后台待过没有？","那你知道规矩，台上不乱跑。","手脚轻、眼睛尖就行。","上午十点到晚上十点，底薪四十五，一件二十来块，当天结现钱。先搬一件景到台上我看看？"]
const PITCH := "搬景、检票、拉幕、打追光。底薪四十五，一件二十来块，当天结。念过研修班的头三件每件多二十"
const SHOWS := [["月城夜话",["城墙","月亮","石鼓"]],["牧歌远行",["蒙古包","篝火","勒勒车"]],["老街灯火",["门板","灯箱","长凳"]]]
const MARKS := [Vector3(-5.6,S,-9.4),Vector3(-2.0,S,-10.6),Vector3(1.7,S,-9.4)]
const STORE := [Vector3(8.6,S,-10.8),Vector3(10.6,S,-11.2),Vector3(12.6,S,-10.8)]
const ROWS := [-1.4,-0.2,1.0,2.2,3.4,4.6]
const BLOCKS := [[-12.6,8],[-5.45,12],[4.35,9]]   # 每排三段：头一把椅子在哪儿，几把
const LINE := [Vector3(-6.9,F,9.5),Vector3(-6.9,F,10.4),Vector3(-6.9,F,11.3),Vector3(-6.7,F,12.2),Vector3(-5.8,F,12.8),Vector3(-4.8,F,12.9)]
const ROPE := Vector3(5.0,S,-4.55)
const LAMP := Vector3(-2.0,F+0.15,6.35)
const TUNES := [[0,4,7,9,7,4,2,0],[0,2,4,7,9,12,9,7],[7,4,2,4,0,2,4,0]]

var tool := Carry.new()
var sets: Array[Prop] = []
var audience: Array[Guest] = []
var opened := 0.0          # 大幕拉开几成
var beam := false          # 正把着追光灯
var aim := Vector3(CX,S+1.1,-6.8)
var singer := Errands.Walker.new()
var singing := false
var _song := 0.0
var _note_at := 0.0
var _notes := 0
var _curtains: Array[Node3D] = []
var _rope: StaticBody3D
var _lamp_spot: StaticBody3D
var _head := Node3D.new()
var _light := SpotLight3D.new()
var _cone := MeshInstance3D.new()
var _house: Array[OmniLight3D] = []
var _stage: Array[OmniLight3D] = []
var _probe := ReflectionProbe.new()
var _dim := 1.0
var _porch: OmniLight3D   # 门廊的灯，天黑才开
var _tape: Array[Node3D] = []
var _bill: Array[Label3D] = []
var _plan: Label3D
var _gate: StaticBody3D
var _slow := 0.0
var _turn := 0
var _round := 0            # 今天第几场，换戏用
var _pluck := AudioStreamPlayer3D.new()
var _claps := AudioStreamPlayer3D.new()
var _clap := 0.0
static var _shapes := {}

## 一件布景
class Prop extends StaticBody3D:
	var unit
	var title := ""
	var mark := -1         # 摆在几号位上，-1 不在位上
	func prompt() -> String: return "搬「%s」"%title
	func use() -> void: unit.lift(self)

class Guest:
	var w := Errands.Walker.new()
	var state := "来"      # 来、排、进、坐、走
	var way: Array = []
	var seat := Vector3.ZERO
	var good := true       # 票对不对
	var ticket := ""
	var spot: StaticBody3D
	var paper := MeshInstance3D.new()

func _init() -> void:
	name = NAME
	transform = SITE
	boss = "郝师傅"
	shift = Vector2(9.5,23.0)
	gate = Vector3(0,0,HALF.y+2)

func footprint() -> Array: return [transform.origin.x,transform.origin.z,14.3,14.3,transform.basis.get_euler().y,0.0,HIGH]

func _floor(p: Vector3) -> float:
	if absf(p.x)>14 or p.z<-14: return 0.12
	if p.z>14.05: return 0.12 if p.z>15.3 else 0.21 if p.z>14.7 else F
	if p.z<-4 or p.z<-3.2 and p.x>OPEN.x and p.x<OPEN.y: return S
	if p.x>9.9 and p.z<-1.9: return F+0.15*(1+floorf((-1.9-p.z)/0.35))
	if absf(p.x-LAMP.x)<1.2 and p.z>5.5 and p.z<7.95: return LAMP.y
	return F

func inside(p: Vector3) -> bool: return absf(p.x)<14 and absf(p.z)<14.2 and p.y>-1 and p.y<HIGH

func show_now() -> Array: return SHOWS[posmod(world.day_night.date+_round,3)]

# ───────── 搭起来 ─────────
func build() -> void:
	process_physics_priority = 7   # 追光要等镜头动完
	_shell()
	_lobby()
	_hall()
	_backstage()
	_chief(_person(false,"剧场助理",55,93),Vector3(12.95,F,2.1),PI/2)
	add_child(tool)
	tool.build()
	singer.actor = _person(true,"开美容院的",33,58)
	singer.at = Vector3(CX,S,-6.8)
	singer.actor.hide()
	for q in [_pluck,_claps]:
		q.unit_size = 12
		q.max_distance = 60
		q.max_polyphony = 6
		add_child(q)
	_pluck.position = Vector3(CX,S+1.4,-6.8)
	_claps.position = Vector3(CX,2,2)
	_claps.volume_db = -8
	_pluck.stream = _string()
	_claps.stream = _noise()
	_place_name(HALF)
	if world: _changed()

# 拨一下弦；一片掌声
static func _string() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	var ring := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 73: ring.append(rng.randf_range(-1,1))
	for i in 15000:
		var k := i%73
		out.append(ring[k]*0.8*minf(1,(15000-i)/2000.0))
		ring[k] = (ring[k]+ring[(k+1)%73])*0.4985
	return load("res://脚本/东院生气.gd")._pack(out,16000,false)

static func _noise() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(12000)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 60:
		var at := rng.randi_range(0,11000)
		for i in 500: if at+i<12000: out[at+i] += rng.randf_range(-1,1)*exp(-i/70.0)*0.25
	return load("res://脚本/东院生气.gd")._pack(out,16000,false)

func _shell() -> void:
	var s := Shaper.quick()
	s.solid_box(-14.2,-0.3,-14.2,14.2,F,14.2,Shaper.QUARTZ,Color("b9b2a4"))
	s.solid_box(-14.2,-0.3,14.2,14.2,0.12,17.6,Shaper.SLAB,Color("b3aea2"))
	s.solid_box(-9,0.12,14.2,9,0.21,15.3,Shaper.QUARTZ,STONE)
	s.solid_box(-9,0.21,14.2,9,F,14.7,Shaper.QUARTZ,STONE)
	for x: float in [-14,14]: s.wall_z(-14,14,x,0.3,F,HIGH,[],Shaper.PLASTER,STONE)
	s.wall_x(-14,14,-14,0.3,F,HIGH+2,[],Shaper.PLASTER,STONE)
	s.wall_x(-14,14,14,0.3,F,HIGH,[[-7.4,-4.2,F,3.2],[-1.6,1.6,F,3.2],[4.2,7.4,F,3.2]],Shaper.PLASTER,STONE)
	s.solid_box(-14.3,HIGH,-14.3,14.3,HIGH+0.3,14.3,Shaper.CONCRETE,Color("c9c2b2"))
	# 台上头高出一截
	s.solid_box(-14.2,HIGH+0.3,-14.2,14.2,HIGH+3.2,-4.2,Shaper.PLASTER,STONE.darkened(0.04))
	s.box(-14.4,HIGH+3.2,-14.4,14.4,HIGH+3.4,-4.0,Shaper.CONCRETE,WHITE)
	# 正面六根方柱、檐口
	for x: float in [-13.2,-8.4,-3.0,3.0,8.4,13.2]: s.solid_box(x-0.4,F-0.18,14.1,x+0.4,6.9,14.9,Shaper.QUARTZ,PALE)
	s.solid_box(-14.4,6.9,14.0,14.4,HIGH+0.5,15.3,Shaper.QUARTZ,PALE)
	s.box(-14.5,6.7,13.9,14.5,6.92,15.4,Shaper.QUARTZ,GOLD)
	s.box(-14.5,HIGH+0.5,13.9,14.5,HIGH+0.66,15.4,Shaper.QUARTZ,GOLD)
	for i in 5:   # 二层长窗
		var x: float = [-10.8,-5.7,0,5.7,10.8][i]
		s.box(x-1.5,3.9,14.15,x+1.5,6.3,14.18,Shaper.GLOSS,Color("38505f"))
		for k in 4: s.box(x-1.5+k-0.03,3.9,14.18,x-1.5+k+0.03,6.3,14.22,Shaper.CHROME,GOLD)
	for side: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.UP,side*PI/2),Vector3(side*14.15,0,0)))
		for k in 5: s.box(-11.5+k*5,3.2,0,-9.7+k*5,6.6,0.03,Shaper.GLOSS,Color("38505f"))
		s.pop()
	# 门：两边的玻璃门关着，当中敞开
	for q in [[-7.4,-4.2],[4.2,7.4]]:
		s.glass(Vector3(q[0],F,14),Vector3(q[1],F,14),Vector3(q[1],3.2,14),Vector3(q[0],3.2,14),Vector3.BACK)
		s.col(q[0],F,13.95,q[1],3.2,14.05)
		for k in 3: s.box(lerpf(q[0],q[1]-0.08,k/2.0),F,13.93,lerpf(q[0],q[1]-0.08,k/2.0)+0.08,3.2,14.07,Shaper.CHROME,GOLD)
	# 海报栏
	for x: float in [-11.0,11.0]:
		s.box(x-1.15,1.1,14.15,x+1.15,3.3,14.2,Shaper.PAINT,DARK)
		s.box(x-1.05,1.2,14.2,x+1.05,3.2,14.21,Shaper.PLAIN,Color("a49c88") if x<0 else Color("50302a"))
	_done(s,"会堂")
	var title := Parts.letters("万 民 会 堂",1.25,RED,900)
	title.name = "招牌"
	title.position = Vector3(0,8.0,15.36)
	add_child(title)
	_bill.append(_word("",Vector3(-11,2.2,14.22),0.2,RED))
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*1.25),Vector3(11,2.2,14.225)),"招剧场助理","上午十点到晚十点\n底薪 45　一件 20 来块\n满十八　手脚轻　当天结\n进门右手过道找郝师傅",Color("8a1a14"))
	_porch = _lamp(Vector3(0,3.4,15.8),11,2.0)
	_gate = StaticBody3D.new()
	_gate.name = "夜门"
	s = Shaper.quick()
	for q in [[-1.6,0],[0,1.6]]:
		s.glass(Vector3(q[0],F,14),Vector3(q[1],F,14),Vector3(q[1],3.2,14),Vector3(q[0],3.2,14),Vector3.BACK)
		for x: float in [q[0],q[1]-0.08]: s.box(x,F,13.93,x+0.08,3.2,14.07,Shaper.CHROME,GOLD)
	_gate.add_child(s.build("门扇"))
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(3.2,2.9,0.12)
	cs.position = Vector3(0,F+1.45,14)
	_gate.add_child(cs)
	add_child(_gate)

func _lobby() -> void:
	var s := Shaper.quick()
	s.box(-13.85,F,8.35,13.85,F+0.012,13.85,Shaper.FLOOR_TILE,Color("cfc4ad"))
	s.box(-1.4,F+0.012,8.4,1.4,F+0.02,13.8,Shaper.CLOTH,RED)
	s.solid_box(-13.9,4.5,8.3,13.9,4.6,13.9,Shaper.PLASTER,Color("efe8d8"))
	s.wall_x(-13.85,13.85,8.2,0.24,F,HIGH,[[-8.0,-5.8,F,2.9],[1.7,3.9,F,2.9],[10.9,12.5,F,2.6]],Shaper.PLASTER,Color("e6dcc6"))
	for q in [[-8.0,-5.8],[1.7,3.9]]:
		for x: float in q: s.box(x-0.07,F,8.05,x+0.07,3.0,8.35,Shaper.WOOD,WOOD)
		s.box(q[0]-0.07,2.9,8.05,q[1]+0.07,3.06,8.35,Shaper.WOOD,WOOD)
	for x: float in [10.9,12.5]: s.box(x-0.05,F,8.05,x+0.05,2.65,8.35,Shaper.PAINT,DARK)
	# 售票口
	s.solid_box(-13.85,F,10.2,-12.4,1.15,13.2,Shaper.WOOD,WOOD)
	s.box(-13.85,1.15,10.1,-12.3,1.2,13.3,Shaper.QUARTZ,STONE)
	s.glass(Vector3(-12.6,1.2,10.2),Vector3(-12.6,1.2,13.2),Vector3(-12.6,2.4,13.2),Vector3(-12.6,2.4,10.2),Vector3.RIGHT)
	s.box(-13.0,2.4,10.1,-12.3,2.95,13.3,Shaper.PAINT,RED)
	# 检票口的金柱子和红绳
	for z: float in [8.9,10.4,11.9]:
		for x: float in [-7.75,-6.05]:
			s.lathe(Vector3(x,F,z),[[0.16,0],[0.16,0.03],[0.03,0.05],[0.03,0.92],[0.05,0.95],[0,1.0]],12,Shaper.CHROME,GOLD)
			if z<11: s.path([Vector3(x,1.2,z),Vector3(x,1.02,z+0.75),Vector3(x,1.2,z+1.5)],0.02,6,Shaper.CLOTH,RED)
	# 沙发
	for x: float in [6.4,8.6]:
		s.solid_box(x-0.9,F,12.7,x+0.9,0.72,13.5,Shaper.CLOTH,RED)
		s.solid_box(x-0.9,0.72,13.3,x+0.9,1.15,13.6,Shaper.CLOTH,RED.darkened(0.1))
	for x: float in [-9.5,-3.2,3.2,9.5]: Parts.lit(s,x-0.45,4.44,10.7,x+0.45,4.5,11.6,Color("ffe9c4"),1.8)
	_done(s,"前厅",140)
	_word("检票口",Vector3(-6.9,3.25,8.36),0.24,RED)
	_word("出口",Vector3(2.8,3.25,8.36),0.24,Color("2f7a4a"))
	_word("后台　闲人免进",Vector3(11.7,2.85,8.36),0.17,RED)
	_word("售票　换票",Vector3(-12.28,2.62,11.7),0.26,Color("ffe9a8"),PI/2)
	_bill.append(_word("",Vector3(-9.6,2.0,8.36),0.15,DARK))
	for x: float in [-7,0,8]: _lamp(Vector3(x,4.0,11.2),7.5,1.7)
	Spot.make(self,Vector3(11,1.1,14.22),Vector3(2.2,2.1,0.14),"",func() -> void:
		if post.hiring(): post.say("红纸上写着：招剧场助理。上午十点到晚十点，底薪 45，一件 20 来块，当天结。进门右手那条过道找郝师傅",5)).words = func() -> String: return "看看招工的红纸" if post.hiring() else "空着的海报栏"

func _hall() -> void:
	var s := Shaper.quick()
	s.box(-13.85,F,-3.9,9.8,F+0.012,8.08,Shaper.CLOTH,Color("5b2426"))
	s.wall_z(-4,8.2,9.9,0.2,F,HIGH,[],Shaper.PLASTER,Color("c9b28c"))
	# 木墙裙、金线
	for q in [[-13.84,-13.78],[9.74,9.8]]:
		s.box(q[0],F,-3.9,q[1],1.7,8.08,Shaper.WOOD,WOOD)
		s.box(q[0]-0.01,1.7,-3.9,q[1]+0.01,1.76,8.08,Shaper.CHROME,GOLD)
	# 台口
	s.wall_x(-13.85,13.85,-4,0.3,F,HIGH,[[OPEN.x,OPEN.y,F,6.4],[10.1,13.75,F,3.5]],Shaper.PLASTER,Color("c9b28c"))
	for x: float in [OPEN.x-0.3,OPEN.y]: s.box(x,S,-3.86,x+0.3,6.7,-3.72,Shaper.CHROME,GOLD)
	s.box(OPEN.x-0.3,6.4,-3.86,OPEN.y+0.3,6.7,-3.72,Shaper.CHROME,GOLD)
	s.solid_box(-13.85,F,-13.85,13.85,S,-4.0,Shaper.PLANK,Color("6f4a2c"))
	s.solid_box(OPEN.x,F,-4.0,OPEN.y,S,-3.2,Shaper.PLANK,Color("6f4a2c"))
	s.box(OPEN.x,F,-3.2,OPEN.y,S-0.04,-3.17,Shaper.WOOD,WOOD)
	for k in 5: s.solid_box(3.3,F,-3.2+k*0.3,4.5,S-0.15*(k+1),-2.9+k*0.3,Shaper.WOOD,WOOD)
	# 幕前横幔
	for k in 40: s.box(lerpf(OPEN.x,OPEN.y,k/40.0),5.6-0.12*absf(sin(k*PI/8)),-4.3+0.03*(k%2),lerpf(OPEN.x,OPEN.y,(k+1)/40.0),6.6,-4.24+0.03*(k%2),Shaper.CLOTH,RED if k%2 else RED.darkened(0.12))
	# 追光灯的台子
	s.solid_box(LAMP.x-1.2,F,5.5,LAMP.x+1.2,LAMP.y,7.95,Shaper.PAINT,DARK)
	s.box(LAMP.x-1.2,LAMP.y,5.5,LAMP.x+1.2,LAMP.y+0.01,5.56,Shaper.PLAIN,Color("e9b93a"))
	for k in 3: s.tube(LAMP+Vector3(0,0.7,0),LAMP+Vector3(cos(k*TAU/3)*0.32,0,sin(k*TAU/3)*0.32),0.018,0.018,8,Shaper.METAL,DARK,true)
	s.tube(LAMP+Vector3(0,0.65,0),LAMP+Vector3(0,1.12,0),0.025,0.025,10,Shaper.METAL,STEEL,true)
	s.col(LAMP.x-0.2,LAMP.y,LAMP.z-0.2,LAMP.x+0.2,LAMP.y+1.3,LAMP.z+0.2)
	for x: float in [-10,-6,-2,2,6]:
		for z: float in [0,5]: Parts.lit(s,x-0.3,HIGH-0.06,z-0.3,x+0.3,HIGH-0.02,z+0.3,Color("ffe0ae"),1.3)
	_done(s,"观众厅",150)
	# 椅子：一把模型，批量摆
	s = Shaper.quick()
	s.box(-0.25,0.36,-0.24,0.25,0.46,0.22,Shaper.CLOTH,RED)
	s.push(Transform3D(Basis(Vector3.RIGHT,0.16),Vector3(0,0.42,0.22)))
	s.box(-0.25,0,0,0.25,0.55,0.07,Shaper.CLOTH,RED)
	s.box(-0.25,0,0.07,0.25,0.56,0.085,Shaper.WOOD,WOOD)
	s.pop()
	for x: float in [-0.29,0.25]:
		s.box(x,0,-0.12,x+0.04,0.62,0.12,Shaper.PAINT,DARK)
		s.box(x-0.01,0.62,-0.22,x+0.05,0.66,0.2,Shaper.WOOD,WOOD)
	var spots := []
	for z: float in ROWS:
		for q in BLOCKS:
			for i in q[1]: spots.append(Vector3(q[0]+i*0.58,F,z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = s.mesh()
	mm.instance_count = spots.size()
	for i in spots.size(): mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,spots[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "座椅"
	mi.multimesh = mm
	mi.visibility_range_end = 90
	add_child(mi)
	var c := Shaper.quick()
	for z: float in ROWS:
		for q in BLOCKS: c.col(q[0]-0.3,F,z-0.05,q[0]+(q[1]-1)*0.58+0.3,F+0.95,z+0.3)
	c.box(0,-0.2,0,0.01,-0.19,0.01,Shaper.PLAIN,DARK)
	_done(c,"座椅碰撞")
	# 大幕：两扇，各自往边上收
	for side: float in [-1,1]:
		var n := Node3D.new()
		n.position = Vector3(CX+side*6.6,S,-4.5)
		s = Shaper.quick()
		for k in 34:
			var a := -side*6.6*k/34.0
			var b := -side*6.6*(k+1)/34.0
			var za := 0.09*(1 if k%2 else -1)
			for face: float in [-1,1]:
				var p := [Vector3(a,0.02,za),Vector3(b,0.02,-za),Vector3(b,5.4,-za),Vector3(a,5.4,za)]
				if face<0: p.reverse()
				s.quad(p[0],p[1],p[2],p[3],Vector3(0.45*(1 if k%2 else -1),0,face).normalized(),Shaper.CLOTH,RED.darkened(0.1*(k%2)))
			s.box(minf(a,b),0.02,-0.1,maxf(a,b),0.16,0.1,Shaper.CLOTH,GOLD)
		n.add_child(s.build("幕"))
		add_child(n)
		_curtains.append(n)
	# 灯头：能转，光柱挂在它上头
	add_child(_head)
	_head.position = LAMP+Vector3(0,1.25,0)
	s = Shaper.quick()
	s.push(Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3.ZERO))
	s.lathe(Vector3(0,-0.3,0),[[0,0],[0.1,0.01],[0.12,0.1],[0.12,0.45],[0.15,0.62],[0.13,0.62],[0.1,0.5],[0,0.5]],16,Shaper.METAL,DARK)
	s.pop()
	for x: float in [-0.1,0.1]: s.tube(Vector3(x,-0.05,0.2),Vector3(x*1.6,-0.08,0.42),0.014,0.014,8,Shaper.METAL,STEEL,true)
	_head.add_child(s.build("灯头"))
	_light.spot_range = 26
	_light.spot_angle = 4.2
	_light.spot_attenuation = 0.4
	_light.light_energy = 26
	_light.light_color = Color("fff4dc")
	_light.position = Vector3(0,0,-0.35)
	_light.hide()
	_head.add_child(_light)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.1
	cone.bottom_radius = 0.95
	cone.height = 12.6
	cone.radial_segments = 24
	cone.cap_top = false
	cone.cap_bottom = false
	_cone.mesh = cone
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1,0.94,0.8,0.03)
	_cone.material_override = m
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.rotation.x = PI/2
	_cone.position = Vector3(0,0,-6.6)
	_cone.hide()
	_head.add_child(_cone)
	_lamp_spot = Spot.make(self,LAMP+Vector3(0,0.85,0),Vector3(0.6,0.7,0.8),"",_grab_lamp)
	_lamp_spot.words = func() -> String: return "松开追光灯" if beam else "把住追光灯"
	for x: float in [-9,-2,5]:
		for z: float in [-0.5,5]: _house.append(_lamp(Vector3(x,6.8,z),10,1.6))
	for x: float in [-6.5,-2,2.5]: _stage.append(_lamp(Vector3(x,5.4,-7.5),8,1.5))
	# 屋里自己的环境光，开演时压暗
	_probe.position = Vector3(0,4.4,-1.2)
	_probe.size = Vector3(27.6,8.4,25.4)
	_probe.interior = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.ambient_color = Color("ffe6c4")
	_probe.ambient_color_energy = 0.42
	_probe.intensity = 0.3
	_probe.max_distance = 20
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.add_to_group("自管灯")
	add_child(_probe)

func _backstage() -> void:
	var s := Shaper.quick()
	# 过道：右手一排更衣柜，郝师傅的桌子，几级台阶上后台
	s.box(10.02,F,-1.9,13.85,F+0.012,8.08,Shaper.FLOOR_TILE,Color("a9a69c"))
	s.solid_box(9.9,3.6,-4,13.9,3.7,8.2,Shaper.PLASTER,Color("d8d2c4"))
	for k in 6: s.solid_box(10.0,F,-2.25-k*0.35,13.85,F+0.15*(k+1),-1.9-k*0.35,Shaper.CONCRETE,Color("8f8a80"))
	for k in 6: s.box(10.0,F+0.15*(k+1),-1.94-k*0.35,13.85,F+0.15*(k+1)+0.006,-1.9-k*0.35,Shaper.PLAIN,Color("e9b93a"))
	for i in 5:
		var z := 4.4+i*0.68
		s.solid_box(13.3,F,z,13.84,2.15,z+0.66,Shaper.PAINT,Color("5a5f66"))
		s.box(13.285,F+0.06,z+0.03,13.3,2.1,z+0.63,Shaper.PAINT,Color("6b7178"))
		s.box(13.265,1.2,z+0.5,13.285,1.35,z+0.54,Shaper.CHROME,STEEL)
	s.solid_box(11.75,F+0.7,1.4,12.45,F+0.75,2.8,Shaper.WOOD,WOOD)
	for z: float in [1.45,2.7]:
		for x: float in [11.8,12.36]: s.box(x,F,z,x+0.05,F+0.7,z+0.05,Shaper.WOOD,WOOD)
	s.col(11.75,F,1.4,12.45,F+0.72,2.8)
	s.lathe(Vector3(12.95,F,2.1),[[0.2,0],[0.16,0.38],[0.19,0.42],[0,0.43]],14,Shaper.PLAIN,Color("6d4a35"))
	s.box(11.95,F+0.75,1.75,12.25,F+0.765,2.2,Shaper.PLAIN,Color("f1ede0"))
	for z: float in [6.5,1.0]: Parts.lit(s,11.6,3.54,z-0.5,12.2,3.58,z+0.5,Color("fff0d2"),1.7)
	# 天幕、侧幕
	s.box(-10.6,S,-12.7,6.6,7.6,-12.6,Shaper.PLAIN,Color("2c4468"))
	for z: float in [-6.4,-9.0]:
		for q in [[-10.6,-8.9],[4.9,6.4]]:
			for face: float in [-1,1]:
				var p := [Vector3(q[0],S+0.02,z),Vector3(q[1],S+0.02,z),Vector3(q[1],7.4,z),Vector3(q[0],7.4,z)]
				if face<0: p.reverse()
				s.quad(p[0],p[1],p[2],p[3],Vector3(0,0,face),Shaper.CLOTH,Color("1b1b20"))
	# 存景的地方：靠墙的架子、绳、灯架
	for z: float in [-13.4,-12.9]:
		for x: float in [7.6,10.4,13.2]: s.box(x,S,z,x+0.06,4.2,z+0.06,Shaper.METAL,Color("6b7780"))
	for y: float in [2.6,3.6]: s.box(7.6,y,-13.4,13.26,y+0.05,-12.84,Shaper.PLANK,WOOD)
	for i in 6: s.box(7.8+i*0.9,2.65,-13.3,8.4+i*0.9,2.95+0.12*(i%3),-12.95,Shaper.PLAIN,[Color("8d4a3a"),Color("4d6b7a"),Color("b98f5f")][i%3])
	s.tube(ROPE+Vector3(0,0.1,0.25),ROPE+Vector3(0,5.2,0.25),0.018,0.018,8,Shaper.CLOTH,Color("d8c9a0"))
	s.tube(ROPE+Vector3(0.12,0.1,0.25),ROPE+Vector3(0.12,5.2,0.25),0.018,0.018,8,Shaper.CLOTH,Color("d8c9a0"))
	s.box(ROPE.x-0.1,S,ROPE.z+0.16,ROPE.x+0.22,S+0.14,ROPE.z+0.36,Shaper.METAL,DARK)
	_done(s,"后台",120)
	_word("更衣柜",Vector3(13.27,2.35,6.1),0.15,DARK,-PI/2)
	_word("大幕",ROPE+Vector3(0.06,1.75,0.36),0.14,WHITE,PI)
	_plan = _word("",Vector3(13.83,S+1.5,-6.5),0.15,DARK,-PI/2)
	s = Shaper.quick()
	s.box(13.835,S+0.85,-7.6,13.85,S+2.15,-5.4,Shaper.PLAIN,Color("f1ede0"))
	_done(s,"景图",60)
	_lamp(Vector3(11.9,3.2,5),6.5,1.5)
	_lamp(Vector3(11.9,3.2,0.6),6,1.4)
	_lamp(Vector3(10.3,5.2,-9),8.5,1.6)
	var locker := Spot.make(self,Vector3(13.45,F,6.1),Vector3(0.8,1.9,3.4),"",post.locker)
	locker.words = post.locker_words
	_rope = Spot.make(self,ROPE+Vector3(0.06,0.6,0.22),Vector3(0.6,1.7,0.5),"",func() -> void: _held = _rope)
	_rope.words = func() -> String:
		if not post.duty: return "拉大幕的绳子"
		return "按住，把大幕拉开" if _want_open() else "按住，把大幕合上"
	for i in 3:   # 台上贴的号位
		var n := Node3D.new()
		s = Shaper.quick()
		for q in [[-0.5,-0.03,0.5,0.03],[-0.03,-0.5,0.03,0.5]]: s.box(q[0],0,q[1],q[2],0.006,q[3],Shaper.PLAIN,Color("f4e24a"))
		n.add_child(s.build("胶带"))
		add_child(n)
		n.position = MARKS[i]
		var l := _word(str(i+1),Vector3(0.28,0.012,0.28),0.34,Color("f4e24a"),0,n)
		l.rotation.x = -PI/2
		n.hide()
		_tape.append(n)

# ───────── 布景 ─────────
static func _glow(s: Shaper, q: Array, n: Vector3, c: Color, k: float) -> void:
	var u := Vector2(k,0)
	s.quad(q[0],q[1],q[2],q[3],n,Shaper.GLOW,c,PackedVector2Array([u,u,u,u]))

static func scenery(title: String) -> Mesh:
	if _shapes.has(title): return _shapes[title]
	var s := Shaper.quick()
	var frame := func(w: float) -> void:   # 景片背后的撑脚
		for x: float in [-w/2+0.1,w/2-0.16]: s.box(x,0,-0.34,x+0.06,0.05,0.05,Shaper.WOOD,WOOD)
	match title:
		"城墙":
			s.box(-0.95,0.04,-0.03,0.95,1.2,0.03,Shaper.PLAIN,Color("8a8378"))
			for i in 5: s.box(-0.95+i*0.4,1.2,-0.03,-0.71+i*0.4,1.42,0.03,Shaper.PLAIN,Color("8a8378"))
			for j in 6: for i in 5: s.box(-0.93+i*0.38+0.12*(j%2),0.08+j*0.19,0.03,-0.6+i*0.38+0.12*(j%2),0.24+j*0.19,0.036,Shaper.PLAIN,Color("9c9588").darkened(0.05*((i+j)%3)))
			frame.call(1.9)
		"月亮":
			var c := Vector3(0,1.35,0)
			for i in 32:
				var a := c+Vector3(cos(i*TAU/32),sin(i*TAU/32),0)*0.6
				var b := c+Vector3(cos((i+1)*TAU/32),sin((i+1)*TAU/32),0)*0.6
				var back := Vector3(0,0,-0.05)
				_glow(s,[c,a,b,c],Vector3.BACK,Color("ffe9a6"),1.3)
				s.quad(a+back,b+back,b,a,(a+b)/2-c,Shaper.PLAIN,Color("e2c77e"))
				s.quad(c+back,b+back,a+back,c+back,Vector3.FORWARD,Shaper.WOOD,WOOD)
			s.box(-0.03,0,-0.06,0.03,1.3,-0.03,Shaper.METAL,DARK)
			frame.call(0.9)
		"石鼓":
			s.lathe(Vector3.ZERO,[[0.24,0],[0.34,0.14],[0.36,0.26],[0.34,0.38],[0.24,0.5],[0,0.5]],22,Shaper.CONCRETE,Color("a39d90"))
		"蒙古包":
			s.box(-0.85,0.04,-0.03,0.85,0.78,0.03,Shaper.PLAIN,Color("f0ece0"))
			for i in 7:
				var w := 0.95*cos(i*0.2)
				s.box(-w,0.78+i*0.09,-0.03,w,0.87+i*0.09,0.03,Shaper.PLAIN,Color("f0ece0") if i%3 else Color("3f6fae"))
			s.box(-0.25,0.04,0.03,0.25,0.72,0.04,Shaper.PLAIN,Color("b5452f"))
			s.box(-0.85,0.64,0.03,0.85,0.7,0.036,Shaper.PLAIN,Color("3f6fae"))
			frame.call(1.7)
		"篝火":
			for i in 5: s.tube(Vector3(cos(i*1.257)*0.34,0.05,sin(i*1.257)*0.34),Vector3(-cos(i*1.257)*0.06,0.36,-sin(i*1.257)*0.06),0.05,0.04,8,Shaper.WOOD,Color("6b4228"),true)
			for i in 6:   # 绸子做的火苗
				var out := Vector3(cos(i*TAU/6),0,sin(i*TAU/6))
				var w := out.cross(Vector3.UP)*0.1
				var tip := out*0.03+Vector3.UP*(0.62+0.14*(i%2))
				for face: float in [-1,1]:
					var q := [out*0.13-w+Vector3.UP*0.2,out*0.13+w+Vector3.UP*0.2,out*0.09+w*0.6+Vector3.UP*0.42,out*0.09-w*0.6+Vector3.UP*0.42]
					var r := [q[3],q[2],tip,tip]
					if face<0:
						q.reverse()
						r.reverse()
					_glow(s,q,out*face,Color("ff8a2c"),1.4)
					_glow(s,r,out*face,Color("ffc04a"),1.4)
		"勒勒车":
			for z: float in [-0.32,0.32]:
				s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,0.42,z)))
				for i in 20:
					var a := i*TAU/20
					var b := (i+1)*TAU/20
					s.tube(Vector3(cos(a)*0.4,0,sin(a)*0.4),Vector3(cos(b)*0.4,0,sin(b)*0.4),0.03,0.03,6,Shaper.WOOD,Color("7a4e2c"))
				for i in 8: s.tube(Vector3.ZERO,Vector3(cos(i*TAU/8)*0.39,0,sin(i*TAU/8)*0.39),0.02,0.016,6,Shaper.WOOD,Color("8d5e38"))
				s.pop()
			s.box(-0.6,0.5,-0.26,0.6,0.56,0.26,Shaper.WOOD,Color("8d5e38"))
			for z: float in [-0.24,0.2]: s.box(0.6,0.5,z,1.1,0.54,z+0.04,Shaper.WOOD,Color("8d5e38"))
			for i in 5: s.box(-0.58+i*0.28,0.56,-0.25,-0.54+i*0.28,0.86,-0.22,Shaper.WOOD,Color("8d5e38"))
		"门板":
			for i in 4: s.box(-0.8+i*0.4,0.04,-0.03,-0.42+i*0.4,1.75,0.03,Shaper.WOOD,Color("7d4a2b").darkened(0.06*(i%2)))
			for y: float in [0.3,1.45]: s.box(-0.8,y,0.03,0.78,y+0.08,0.045,Shaper.WOOD,Color("5f3820"))
			for x: float in [-0.08,0.04]: s.lathe(Vector3(x+0.02,0.92,0.05),[[0.04,0],[0.02,0.03],[0,0.03]],10,Shaper.CHROME,GOLD)
			frame.call(1.6)
		"灯箱":
			s.box(-0.27,0.3,-0.12,0.27,1.5,0.12,Shaper.PAINT,DARK)
			for z: float in [-0.125,0.121]: Parts.lit(s,-0.23,0.34,z,0.23,1.46,z+0.004,Color("ffcf7a"),1.3)
			s.box(-0.2,0,-0.2,0.2,0.04,0.2,Shaper.METAL,DARK)
			s.box(-0.03,0.04,-0.03,0.03,0.3,0.03,Shaper.METAL,DARK)
			for i in 3: s.box(-0.1,0.5+i*0.32,0.125,0.1,0.7+i*0.32,0.13,Shaper.PLAIN,RED)
		"长凳":
			s.box(-0.7,0.4,-0.15,0.7,0.46,0.15,Shaper.WOOD,Color("a87a4c"))
			for x: float in [-0.6,0.54]:
				for z: float in [-0.13,0.08]: s.box(x,0,z,x+0.06,0.4,z+0.05,Shaper.WOOD,Color("8d6440"))
	_shapes[title] = s.mesh()
	return _shapes[title]

const WIDTH := {"城墙":1.9,"月亮":1.2,"石鼓":0.7,"蒙古包":1.9,"篝火":0.8,"勒勒车":1.6,"门板":1.6,"灯箱":0.6,"长凳":1.4}

## 换一台戏的景：旧的收走，新的靠在后台
func bring(titles: Array) -> void:
	strike()
	for i in titles.size():
		var p := Prop.new()
		p.unit = self
		p.title = titles[i]
		p.collision_layer = 2
		p.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(WIDTH[p.title],1.3,0.5)
		cs.position.y = 0.65
		p.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = scenery(p.title)
		p.add_child(mi)
		add_child(p)
		p.position = STORE[i]
		sets.append(p)

func strike() -> void:
	if tool.thing is Prop: tool.free_hands()
	for p in sets: p.queue_free()
	sets.clear()

func lift(p: Prop) -> void:
	if hands_full(): return
	if not post.duty and not post.trying:
		post.say("台上的东西别乱动")
		return
	p.mark = -1
	p.collision_layer = 0
	var wide: float = WIDTH[p.title]
	tool.hold = Vector3(0.72 if wide>1 else 0.0,-1.3 if wide>1 else -1.05,1.0)
	tool.turn = 1.35 if wide>1 else 0.0   # 大片子侧过来抱，不挡路
	tool.grip = 0.2
	tool.lift = 0.55
	tool.take(p,func() -> String:
		var m := near_mark()
		return "放到 %d 号位"%(m+1) if m>=0 else "把「%s」放下"%p.title,_set_down,_set_down,0.75)

func near_mark() -> int:
	if not _tape[0].visible: return -1
	var at := to_local(player.global_position+tool.ahead()*0.9)
	for i in 3: if Vector2(at.x-MARKS[i].x,at.z-MARKS[i].z).length()<1.1: return i
	return -1

func _set_down() -> void:
	var m := near_mark()
	var p = tool.free_hands()
	if not is_instance_valid(p) or not p is Prop: return
	if m>=0 and sets.any(func(q): return q.mark==m): m = -1
	p.mark = m
	p.collision_layer = 2
	if m>=0:
		p.transform = Transform3D(Basis.IDENTITY,MARKS[m])
		return
	var at := to_local(player.global_position+tool.ahead()*0.8)
	p.transform = Transform3D(Basis(Vector3.UP,player.facing()-global_rotation.y+PI),Vector3(at.x,_floor(at),at.z))

func tapes(on: bool) -> void:
	for n in _tape: n.visible = on
	var titles: Array = show_now()[1]
	_plan.text = "景图　《%s》\n1 号位　%s\n2 号位　%s\n3 号位　%s"%[show_now()[0],titles[0],titles[1],titles[2]]

## 没摆齐就开演：同事赶着摆好
func dress() -> void:
	var titles: Array = show_now()[1]
	if sets.is_empty() or sets[0].title!=titles[0]: bring(titles)
	for i in 3:
		sets[i].mark = i
		sets[i].transform = Transform3D(Basis.IDENTITY,MARKS[i])

# ───────── 检票 ─────────
func day_words(off := 0) -> String:
	var d := Time.get_datetime_dict_from_unix_time((world.day_night.date+off)*86400)
	return "%d月%d日"%[d.month,d.day]

func guest(i: int, wrong: int) -> Guest:
	var g := Guest.new()
	g.w.actor = Guests.make(i,self)
	g.w.at = Vector3(-12-i%3,0.12,19)
	g.way = [Vector3(-6,0,17.4),Vector3(0,0,16),Vector3(0,0,13.2)]
	g.seat = Vector3(BLOCKS[1][0]+(1+i%10)*0.58,F,ROWS[(i/5)%2])
	var row := (i/5)%2+1
	var seat := roundi((g.seat.x-BLOCKS[0][0])/0.58)+1
	g.good = wrong==0
	g.ticket = "%s《%s》%d排%d座"%[day_words(-1) if wrong==1 else day_words(),SHOWS[posmod(world.day_night.date+_round+1,3)][0] if wrong==2 else show_now()[0],row,seat]
	var s := Shaper.quick()
	s.box(-0.09,-0.045,-0.002,0.09,0.045,0.002,Shaper.PLAIN,Color("f4e3c0"))
	s.box(0.05,-0.045,-0.003,0.054,0.045,0.003,Shaper.PLAIN,RED)
	g.paper.mesh = s.mesh()
	add_child(g.paper)
	g.paper.hide()
	g.spot = Spot.make(g.w.actor,Vector3.ZERO,Vector3(0.8,1.8,0.8),"",_look_ticket.bind(g))
	g.spot.words = func() -> String: return "看看他的票" if g==head_of_line() else "请他排一下队" if g.state in ["来","排"] else "观众"
	audience.append(g)
	return g

func line() -> Array: return audience.filter(func(g): return g.state=="排")
func head_of_line() -> Guest:
	var q := line()
	return q[0] if q and q[0].w.at.distance_to(LINE[0])<0.4 else null

func _look_ticket(g: Guest) -> void:
	if g!=head_of_line(): return
	hud.asks.ask("观众","递过票来，上头印着：%s"%g.ticket,["撕了票，请进","票不对，请去窗口换"],func(i: int) -> void:
		if g.state!="排": return
		if i==0:
			g.state = "进"
			g.way = [Vector3(-6.9,F,7.4),Vector3(-6.9,F,g.seat.z-0.42),Vector3(g.seat.x,F,g.seat.z-0.42)]
			if post.piece is Work.Tickets: post.piece.judged(g,true)
			if not g.good: post.boss_says("刚才放进去那位，票不是这场的！看准日子和戏名",5)
		elif g.good:
			post.say("观众：这就是今天这场呀，你再看看？")
		else:
			_show_out(g)
			post.say("观众：哎哟，拿错了，我去换")
			if post.piece is Work.Tickets: post.piece.judged(g,false)
		,func() -> bool: return g.state=="排" and g.w.at.distance_to(to_local(player.global_position))<3.6)

func _show_out(g: Guest) -> void:
	var at := g.w.at
	g.state = "走"
	g.paper.hide()
	if at.z<8.2: g.way = [Vector3(at.x,F,g.seat.z-0.42),Vector3(2.8,F,g.seat.z-0.42),Vector3(2.8,F,9.4)]
	else: g.way = [Vector3(-4.9,F,at.z)]
	g.way += [Vector3(0,F,12.6),Vector3(0,F,16),Vector3(-6,0.12,17.4),Vector3(-22,0.12,19)]

func empty_house() -> void:
	for g in audience: if g.state!="走": _show_out(g)

func _tick_guest(g: Guest, dt: float) -> void:
	var a: Node3D = g.w.actor
	match g.state:
		"来":
			if _go(g.w,g.way[0],1.3,dt): g.way.pop_front()
			if g.way.is_empty(): g.state = "排"
			_pose(g.w)
		"排":
			var i := line().find(g)
			if _go(g.w,LINE[mini(i,5)],1.1,dt): g.w.yaw = lerp_angle(g.w.yaw,0.0,1-exp(-dt*8))
			_pose(g.w)
			g.paper.visible = i==0 and g.w.speed==0
			if g.paper.visible:
				a.reach(1,Vector3(0.14,1.16,-0.5))
				g.paper.global_transform = Transform3D(a.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-0.5),a.hands[1].global_position+Vector3.UP*0.07)
		"进":
			g.paper.hide()
			if _go(g.w,g.way[0],1.25,dt): g.way.pop_front()
			if g.way.is_empty(): g.state = "坐"
			_pose(g.w)
		"坐":
			g.w.at = g.seat
			a.position = g.seat+Vector3(0,0.46-0.83*a.scale.y,-0.02)
			a.sit(0.0)
			if _clap>0:
				var k := 0.06*absf(sin(Time.get_ticks_msec()*0.012+g.seat.x*3))
				for i in 2: a.reach(i,Vector3((i*2-1)*(0.03+k),1.12,-0.36))
		"走":
			if _go(g.w,g.way[0],1.3,dt): g.way.pop_front()
			_pose(g.w)

# ───────── 大幕、追光 ─────────
func _want_open() -> bool: return post.piece.want_open() if post.piece is Work.Show else opened<0.5

func _tick_curtain(dt: float) -> void:
	if post.duty and holding(_rope): opened = move_toward(opened,1.0 if _want_open() else 0.0,dt/3.2)
	for i in 2: _curtains[i].scale.x = lerpf(1.0,0.14,smoothstep(0,1,opened))

func _grab_lamp() -> void:
	if beam:
		drop_lamp()
		return
	if not post.duty:
		post.say("追光灯，烫手，别乱碰")
		return
	beam = true

func drop_lamp() -> void:
	beam = false

func _tick_lamp(dt: float) -> void:
	var p := to_local(player.global_position)
	if beam and (Vector2(p.x-LAMP.x,p.z-LAMP.z).length()>2.0 or player.held or player.riding or player.flying): drop_lamp()
	_light.visible = beam
	_cone.visible = beam and _dim<0.6
	if beam:   # 眼睛看哪儿，灯就打到哪儿
		var from := to_local(player.cam.global_position)
		var d := global_basis.inverse()*(-player.cam.global_basis.z)
		if d.z<-0.1: aim = from+d*((-6.8-from.z)/d.z)
		aim = Vector3(clampf(aim.x,-13,13),clampf(aim.y,S-0.5,7),-6.8)
		var way := aim-_head.position
		_head.basis = _head.basis.slerp(Basis.looking_at(way),1-exp(-dt*16)).orthonormalized()

## 灯圈套没套住人
func lit() -> bool: return beam and singing and Vector2(aim.x-singer.at.x,(aim.y-S-1.0)*0.6).length()<0.85

func sing(on: bool) -> void:
	singing = on
	singer.actor.visible = on
	if on:
		_song = 0.0
		_note_at = 0.0
		_notes = 0

func applause() -> void: _clap = 5.0

func _tick_singer(dt: float) -> void:
	if _clap>0:
		_clap -= dt
		if not _claps.playing: _claps.play()
	if not singing: return
	_song += dt
	var x := CX+4.4*sin(_song*0.33)+1.3*sin(_song*0.81)
	var v := (x-singer.at.x)/maxf(dt,0.001)
	singer.at.x = x
	singer.speed = absf(v)
	singer.phase += dt*singer.speed*2.9
	singer.yaw = lerp_angle(singer.yaw,PI-clampf(v,-1,1)*0.9,1-exp(-dt*4))   # 脸朝台下
	_pose(singer)
	var a: Node3D = singer.actor
	a.reach(1,Vector3(0.05,1.36,-0.26))
	a.reach(0,Vector3(-0.42-0.08*sin(_song*0.9),1.2+0.2*sin(_song*0.7),-0.3))
	_note_at -= dt
	if _note_at<=0:
		var tune: Array = TUNES[posmod(world.day_night.date+_round,3)]
		_pluck.pitch_scale = pow(2.0,(tune[_notes%8]+(12 if _notes%16>11 else 0))/12.0)*0.9
		_pluck.play()
		_notes += 1
		_note_at = 0.42 if _notes%4 else 0.84

# ───────── 派活 ─────────
func link(travel: Travel, owner_hud) -> void:
	player = travel.player
	tool.player = player
	Guests.warm()
	link_post("剧场助理",travel,owner_hud)

func geared(on: bool) -> void:
	if on: return
	drop_lamp()
	if tool.thing: _set_down()
	_turn = 0

func _piece(kind) -> Work.Piece:
	var p = kind.new()
	p.unit = self
	return p

func trial() -> Work.Piece:
	var p := _piece(Work.Scenery)
	p.trial = true
	return p

func next_piece() -> Work.Piece:
	if _turn==3:   # 一场完了换下一台戏
		_turn = 0
		_round += 1
	_turn += 1
	return _piece([Work.Scenery,Work.Tickets,Work.Show][_turn-1])

func _exit_tree() -> void: Guests.finish()

func _idle(a: Node3D, t: float) -> void:   # 翻场记单
	a.head.rotation.x = -0.4
	a.reach(0,Vector3(-0.12,1.02,-0.4))
	a.reach(1,Vector3(0.12+0.06*maxf(0,sin(t*0.8)),1.03,-0.4))

func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var near := world.in_city and Vector2(here.x,here.z).length()<AWAKE
	if near!=_awake:
		_awake = near
		if not near:
			chief.actor.hide()
			drop_lamp()
			clear_house()
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		_refresh(here)
	if not near: return
	_tick_chief(dt)
	for g in audience: _tick_guest(g,dt)
	for g in audience.filter(func(q): return q.state=="走" and q.way.is_empty()): _gone(g)
	_tick_curtain(dt)
	_tick_singer(dt)
	_tick_lamp(dt)
	var want := 0.06 if singing else 1.0
	_dim = move_toward(_dim,want,dt*0.5)
	for l in _house: l.light_energy = 1.6*_dim
	for l in _stage: l.light_energy = lerpf(0.45,1.5,_dim)
	_probe.ambient_color_energy = lerpf(0.08,0.42,_dim)

func _gone(g: Guest) -> void:
	g.w.actor.queue_free()
	g.paper.queue_free()
	audience.erase(g)

func clear_house() -> void:
	for g in audience.duplicate(): _gone(g)

func _refresh(here: Vector3) -> void:
	post.remind()
	var h: float = world.day_night.hour
	var shut := (h<9.5 or h>=23) and not inside(here)
	_gate.visible = shut
	_gate.get_child(1).disabled = not shut
	for l in _lamps: l.visible = h>=9.5 and h<23.5 or inside(here)
	_porch.visible = _porch.visible and (h<6.5 or h>=17.5)
	var title: String = show_now()[0]
	_bill[0].text = "今日演出\n%s\n\n《%s》\n\n晚场　七点半"%[day_words(),title]
	_bill[1].text = "今天放行的票\n%s\n《%s》"%[day_words(),title]
