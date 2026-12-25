extends "res://脚本/小学楼.gd"
## 360 地图 5bbf8de630b9e38b 的中心转至新华广场米制坐标。
## Esri World Imagery 19级 424815–424817 / 196888–196891，按屋顶、跑道和树带校正。
## 操场活动参考 360 快资讯 96ce48b967d0f71d4 足球公开课、内蒙古新闻网 030394141 开学典礼。
## 正面、校界和邻楼按用户提供的运动会实景图。校门、后楼和室内布局仍为推定。
const RED := Color("a85f4e")
const TURF := Color("597956")
const EDGE := Color("315565")
const Live := preload("res://脚本/校园动静.gd")

func contains_local(p: Vector3) -> bool:
	if p.y < -1 or p.y > 21: return false
	return Rect2(-52,-22,111,69).has_point(Vector2(p.x,p.z)) or Rect2(-52,-58,63,36).has_point(Vector2(p.x,p.z)) or Rect2(-59,-10,7,8).has_point(Vector2(p.x,p.z))

func _ready() -> void:
	var city := get_parent() as City
	city.clear_site(transform.translated_local(Vector3(-10,0,10)),Vector2(92,105))
	# 补出西侧小巷直通南边的既有街道。
	city.clear_site(transform.translated_local(Vector3(-57,0,109)),Vector2(40,32))
	var s := Shaper.new(89)
	s.solid_box(-62,-0.1,-64,-52,0.045,130,Shaper.SLAB,Color("898780"))
	for z in range(-57,128,9):
		if abs(z+6)<8: continue
		s.solid_box(-66,0,z-1.6,-62,0.32,z+1.6,Shaper.CONCRETE,TRIM)
		s.box(-65.8,0.32,z-1.4,-62.2,0.35,z+1.4,Shaper.SOIL,Color("644f3c"))
		_tree(s,-64,z)
	s.solid_box(-52,-0.1,-22,59,0.06,47,Shaper.SLAB,Color("9d958a"))
	s.solid_box(-52,-0.1,-58,11,0.06,-22,Shaper.SLAB,Color("9d958a"))
	_fence(s,-52,-58,48,true)
	_wall(s,-52,-58,11,-58)
	_wall(s,11,-58,11,-22)
	_wall(s,11,-22,59,-22)
	_wall(s,59,-22,59,47)
	_fence(s,-52,-2,49,true)
	_gate(s)
	primary_desks = true
	lined = true
	facade_color = Color("86a9c4")
	_block(-15,-12,66,14,5,"教学楼",0,true)
	_block(-20,-40,54,14,3,"综合楼")
	_front(s)
	_grounds(s)
	_neighbours(s)
	_toilets(s)
	# 实景中的旗台在两个门厅之间，留出西门横向通道。
	s.at(-39,0,13)
	s.solid_box(20.4,0.06,-17.6,25.6,0.22,-14.4,Shaper.QUARTZ,Color("a39a8c"))
	s.solid_box(20.9,0.22,-17.1,25.1,0.38,-14.9,Shaper.QUARTZ,Color("8d4a40"))
	for x: float in [21.0,25.0]:   # 汉白玉栏杆
		for z: float in [-17.0,-16,-15.0]: s.tube(Vector3(x,0.38,z),Vector3(x,1.05,z),0.055,0.055,10,Shaper.QUARTZ,WHITE,true)
		s.box(x-0.04,0.86,-17.0,x+0.04,0.94,-15.0,Shaper.QUARTZ,WHITE)
	s.col(22.9,0.35,-16.1,23.1,15,-15.9)
	s.tube(Vector3(23,0.35,-16),Vector3(23,15,-16),0.09,0.05,12,Shaper.CHROME,WHITE)
	s.ell(Vector3(23,15.1,-16),Vector3.ONE*0.13,12,8,Shaper.CHROME,Color("e2b74c"))
	s.pop()
	for z in range(2,46,7):
		_tree(s,-50.4,z,1.75)
		if z < 14: _tree(s,51,z)
	_field(s)
	add_child(s.build("晨华校园"))
	_life()
	var middle := Shaper.new(90)
	_south(middle)
	add_child(middle.build("相邻初中"))

# 图 5、7、10。22 个竖向窗格，西入口上方为白色通高框，东入口为浅色雨棚。
func _facade(s: Shaper, w: float, door: bool) -> void:
	if w != 66 or s.xf.basis.z.z < 0:
		super._facade(s,w,door)
		return
	for i in 22:
		var x := -31.5+i*3
		var paint := CHALK if i in [4,5,6] else facade_color
		if door and i in [5,17]:
			s.solid_box(x-1.5,2.7,-0.24,x+1.5,3.6,0,Shaper.PAINT,paint)
			for side in [-1,1]:
				s.solid_box(x+side*1.38-0.12,0,-0.24,x+side*1.38+0.12,2.7,0.12,Shaper.METAL,FRAME)
			continue
		s.window_s(x-1.14,x+1.14,0.95,2.96,-0.09,CHALK,2)
		_spandrel(s,x,3.0,paint)
		_lining(s,x-1.5,x+1.5,x-1.2,x+1.2)
		s.col(x-1.5,0,-0.24,x+1.5,3.6,0)
	_belt(s,w)

func _front(s: Shaper) -> void:
	for i in 23:
		var x := -48.0+i*3
		var tint := CHALK if i%2 == 1 or i in [4,6] else Color("6d8fab")
		s.box(x-0.2,0.1,-12,x+0.2,18.5,-11.55,Shaper.PAINT,tint)
	for x in [-48,-39,-27]:
		s.box(x-0.38,18.3,-12.4,x+0.38,21.7,-11.55,Shaper.PAINT,CHALK)
		s.box(x-0.38,21,-18,x+0.38,21.7,-12.4,Shaper.PAINT,CHALK)
	# 走廊中段的楼名牌嵌在窗下。
	s.box(-17.1,2.76,-11.94,-12.9,3.48,-11.82,Shaper.PAINT,facade_color)
	s.box(-48.4,21,-12.45,-26.6,21.8,-11.5,Shaper.PAINT,CHALK)
	for x in [-31.5,4.5]:
		s.box(x-4.6,2.85,-11.98,x+4.6,4.04,-9.7,Shaper.PAINT,CHALK)
		if x < 0: s.box(x-4.3,2.95,-9.7,x+4.3,3.93,-9.62,Shaper.PAINT,Color("273446"))
		for side in [-1,1]:
			var a: float = x+side*4.28
			s.solid_box(a-0.22,0.06,-10.5,a+0.22,2.85,-10,Shaper.PAINT,CHALK)
		_light(self,Vector3(x,2.65,-10.6),6)
	for i in 4:
		var x := -13.5+i*6
		for dx in [-0.83,0.83]:
			s.box(x+dx-0.045,18.3,-12.44,x+dx+0.045,21.2,-12.35,Shaper.METAL,FRAME)
		_sign(Vector3(x,20.35,-12.21),"星河小学"[i],2.2,Color("bb263b"))

func _fence(s: Shaper,x: float,z: float,length: int,west: bool) -> void:
	s.at(x,0,z,-PI/2 if west else 0.0)
	var tint := Color("263439") if west else TRIM
	s.col(0,0,-0.09,length,2.3,0.09)
	for y in [0.18,1.78,2.06]:
		s.box(0,y,-0.05,length,y+0.065,0.05,Shaper.METAL,tint)
	for i in length*5:
		var a := i*0.2
		var r := 0.06 if i%15==0 else 0.019
		s.box(a-r,0,-r,a+r,2.24+0.12*cos(a*PI),r,Shaper.METAL,tint)
	s.pop()


func _gate(s: Shaper) -> void:
	s.at(-52,0,-6,-PI/2)
	for side in [-1,1]:
		var x: float = side*4
		s.solid_box(x-0.55,0,-0.62,x+0.55,4.8,0.62,Shaper.BRICK,RED)
		s.box(x-0.65,4.8,-0.72,x+0.65,5,0.72,Shaper.PLAIN,TRIM)
		for j in 6:
			s.box(x-side*(0.56+j*0.12)-0.04,0.1,-0.08,x-side*(0.56+j*0.12)+0.04,1.45,0.08,Shaper.METAL,FRAME)
		s.col(x-1.3,0,-0.1,x+1.3,1.45,0.1)
	s.solid_box(-5.2,3.35,-0.8,5.2,4.66,0.8,Shaper.PLAIN,EDGE)
	s.box(-5.4,4.66,-0.95,5.4,4.8,0.95,Shaper.PLAIN,TRIM)
	s.pop()
	_sign(Vector3(-52.83,4,-6),"星河小学",0.61,GOLD)
	get_child(-1).rotation.y = -PI/2
	_light(self,Vector3(-52,3,-6),8)

func _plan(title: String, level: int, slot: int, _floors: int, _span: float) -> String:
	if title == "教学楼" or level == 0: return "教室"
	if level == 1: return ["阅览室","阅览室","美术室","音乐室"][slot%4]
	return "实验室" if slot < 2 else "微机室"

func _name_room(block: Node3D, at: Vector3, title: String, level: int, slot: int, kind: String) -> void:
	var grade := level if title == "教学楼" else 5
	var words := "%s年级（%d）班"%["一二三四五六"[grade],slot+1] if kind == "教室" else kind
	_label(block,at+Vector3(0,2.12,0.14),words,0.15)


func _field(s: Shaper) -> void:
	s.at(3,0.065,23)
	# 两段直道与两个半圆拼接，内场与跑道分层。
	for layer in 2:
		var r := 21.5-layer*5
		var h := 0.01+layer*0.01
		var color := RED if layer == 0 else TURF
		var mat := Shaper.TRACK if layer == 0 else Shaper.LAWN
		s.box(-21,-0.01,-r,21,h,r,mat,color)
		for x in [-21,21]:
			s.tube(Vector3(x,0,0),Vector3(x,h+0.002,0),r,r,72,mat,color,true)
	for i in 6:
		var r := 16.5+i*0.97
		var line := []
		for side in [1,-1]:
			for j in 41:
				var a := PI*j/40-PI/2
				line.append(Vector3(side*(21+r*cos(a)),0.021,side*r*sin(a)))
		line.append(line[0])
		s.path(line,0.044,5,Shaper.PLAIN,WHITE)
	for x in range(-27,28,6):
		s.box(x-1.5,0.021,-14.9,x+1.5,0.023,14.9,Shaper.LAWN,TURF.lightened(0.046))
	for z in [-15,15]:
		s.box(-29,0.024,z-0.06,29,0.034,z+0.06,Shaper.PLAIN,WHITE)
	for x in [-29,0,29]:
		s.box(x-0.06,0.022,-15,x+0.06,0.034,15,Shaper.PLAIN,WHITE)
	var circle := []
	for i in 49:
		circle.append(Vector3(5*cos(i*TAU/48),0.035,5*sin(i*TAU/48)))
	s.path(circle,0.055,6,Shaper.PLAIN,WHITE)
	for side in [-1,1]:
		s.at(side*29,0.03,0,side*PI/2)
		s.box(-7,0,-6,7,0.015,-5.88,Shaper.PLAIN,WHITE)
		for x in [-7,7]:
			s.box(x-0.06,0,-6,x+0.06,0.015,0,Shaper.PLAIN,WHITE)
		for x in [-2.5,2.5]:
			s.solid_box(x-0.06,0,-0.06,x+0.06,2.1,0.06,Shaper.METAL,WHITE)
			s.tube(Vector3(x,2,0),Vector3(x,0,1.4),0.04,0.04,6,Shaper.METAL,WHITE)
		s.box(-2.55,2,-0.05,2.55,2.12,0.05,Shaper.METAL,WHITE)
		for i in 21:
			var x := i*0.25-2.5
			s.tube(Vector3(x,2,0),Vector3(x,0,1.4),0.012,0.012,4,Shaper.PLAIN,TRIM)
		for i in 9:
			s.box(-2.5,2-i*0.25,i*0.175,2.5,2.02-i*0.25,i*0.175+0.02,Shaper.PLAIN,TRIM)
		s.pop()
	s.pop()

# ───────── 前院、后院、活动场 ─────────
var _lights_at := PackedVector3Array()

# 西门进来是一条石板主路，教学楼前一溜花池；东北角是活动场，两栋楼之间是带廊架、菜园的小花园，东南角是看台
func _grounds(s: Shaper) -> void:
	var pale := Color("b9ab98")
	var dark := Color("80766b")
	s.box(-51.6,0.06,-7.4,33,0.072,-4.6,Shaper.SLAB,pale)
	for z: float in [-7.55,-4.6]: s.box(-51.6,0.06,z,33,0.08,z+0.15,Shaper.KERB,dark)
	for x: float in [-31.5,4.5]: s.box(x-1.8,0.06,-9.6,x+1.8,0.073,-7.55,Shaper.SLAB,pale)
	for q in [[-46.5,-37.5],[-25.6,-20.5],[-9.8,-1.4],[10.6,17.4]]: _planter(s,q[0],-11.2,q[1],-10.2)
	# 活动场
	s.box(20,0.06,-21,58.2,0.075,-8,Shaper.TRACK,Color("4f8a86"))
	s.box(40.5,0.075,-20.4,57.6,0.082,-8.6,Shaper.TRACK,Color("a85f4e"))
	var o := 0.088
	for line in [[Vector3(41,0,-20),Vector3(57,0,-20),Vector3(57,0,-9),Vector3(41,0,-9),Vector3(41,0,-20)],[Vector3(46.6,0,-20),Vector3(46.6,0,-14.4),Vector3(51.4,0,-14.4),Vector3(51.4,0,-20)]]: _stripe(s,line,0.06,o)
	var arc := []
	for i in 25: arc.append(Vector3(49+6.2*cos(PI*i/24),0,-19.4+6.2*sin(PI*i/24)))
	_stripe(s,arc,0.06,o)
	s.at(49,0.08,-20.4)
	s.solid_box(-0.1,0,-0.25,0.1,2.9,-0.05,Shaper.PAINT,BRIGHT[3])
	s.box(-0.08,2.7,-0.1,0.08,2.86,0.95,Shaper.PAINT,BRIGHT[3])
	s.box(-0.9,2.45,0.95,0.9,3.5,1.02,Shaper.GLOSS,WHITE)
	_stripe_ring(s,Vector3(0,2.6,1.27))
	s.pop()
	for x: float in [35.6]: for z: float in [-18.6,-14.6,-10.6]: _ping_pong(s,x,z)
	# 跳房子：一到九格
	for i in 9:
		var x := 22.0+floorf(i/3.0)*1.65+(0.0 if i%3==0 else 0.82)
		var z := -9.3+(0.0 if i%3==0 else (-0.42 if i%3==1 else 0.42))
		s.box(x-0.38,0.075,z-0.38,x+0.38,0.084,z+0.38,Shaper.PAINT,BRIGHT[i%4])
		_label(self,Vector3(x,0.095,z),str(i+1),0.4)
		(get_child(-1) as Label3D).rotation = Vector3(-PI/2,-PI/2,0)
	s.at(30,0.05,-15)
	Make.slide(s)
	s.pop()
	# 两栋楼之间的小花园
	s.box(-51,0.06,-39.4,10,0.066,-26.4,Shaper.LAWN,Color("5c7a4d"))
	for q in [[-51,-33.9,10,-32.1],[-16.9,-39.6,-13.1,-26.2],[-21.7,-39.6,-18.3,-32.1]]: s.box(q[0],0.066,q[1],q[2],0.078,q[3],Shaper.SLAB,Color("b3a48f"))
	for q in [[-12.4,-31.3,-5,-30.1],[-3,-31.3,4,-30.1],[-31,-31.3,-23,-30.1],[-12.4,-36,-5,-34.8],[-3,-36,4,-34.8]]: _planter(s,q[0],q[1],q[2],q[3])
	for q in [[-8,-28.4],[2,-28.4],[-27,-28.4],[-8.5,-37.7],[3,-37.7],[-46.5,-37.3],[-47.5,-28.6]]: _tree(s,q[0],q[1])
	for x: float in [-9.5,-1.0,-26.0]: _bench(s,x,-29.4,0.0)
	_pergola(s,-40,-29.4)
	# 菜园：四畦，畦头插着班牌
	for i in 4:
		var x := -36.0+i*3.3
		s.solid_box(x-1.2,0.06,-38.9,x+1.2,0.3,-35.1,Shaper.WOOD,Color("8a6440"))
		s.box(x-1.1,0.3,-38.8,x+1.1,0.34,-35.2,Shaper.SOIL,Shaper.C.soil)
		for r in 3:
			for c in 7:
				var at := Vector3(x-0.7+r*0.7,0.33,-38.5+c*0.5)
				for k in 7:
					var a := k*2.4
					if i%2==0: s.leaf(at,Vector3(cos(a),0.8,sin(a)),0.26,0.15,Color("6f9a4a"),0.1,1)
					else: s.blade(at,a,0.55,0.03,1.35,0.25,Color("5b8a3c"),0.2,2)
		s.box(x-0.02,0.3,-35.05,x+0.02,0.85,-35.01,Shaper.WOOD,OAK)
		s.box(x-0.3,0.66,-35.01,x+0.3,0.95,-34.98,Shaper.PAINT,JADE)
		_label(self,Vector3(x,0.8,-34.96),["二年级 白菜","三年级 小葱","四年级 生菜","五年级 韭菜"][i],0.11)
	_stand(s,52.4,40.5,9,-PI/2)
	for q in [[-46,46],[50,2.4],[-44,2.4]]: _lights_at.append(_flood(s,q[0],q[1],atan2(3-q[0],23-q[1])))
	for q in [[-46,-8.6],[-36,-3.4],[-22,-3.4],[-8,-3.4],[10,-3.4],[22,-6.4],[38.6,-7.2],[-24.2,-33],[-3,-33],[-44,-31]]: _lights_at.append(_lantern(s,q[0],q[1]))
	for q in [[-49.6,-2.9],[19,-10.5],[-22.8,-28.0],[47.5,33.4]]:
		s.at(q[0],0.06,q[1],PI/2)
		Make.bin(s)
		s.pop()

func _stripe_ring(s: Shaper, o: Vector3) -> void:
	var ring := []
	for i in 17: ring.append(o+Vector3(0.23*cos(TAU*i/16),0,0.23*sin(TAU*i/16)))
	s.path(ring,0.018,6,Shaper.METAL,BRIGHT[0])
	for i in 8:
		var a := TAU*i/8
		for k: float in [-0.2,0.2]: s.tube(o+Vector3(0.23*cos(a),0,0.23*sin(a)),o+Vector3(0.13*cos(a+k*2),-0.38,0.13*sin(a+k*2)),0.006,0.006,3,Shaper.CLOTH,WHITE)

# 紫藤廊架，下面一排长凳
func _pergola(s: Shaper, x: float, z: float) -> void:
	s.at(x,0.06,z)
	for i in 4:
		for k: float in [-1.1,1.1]: s.solid_box(-4.5+i*3-0.11,0,k-0.11,-4.5+i*3+0.11,2.6,k+0.11,Shaper.PAINT,WHITE)
	for k: float in [-1.1,1.1]: s.box(-5.1,2.6,k-0.07,5.1,2.78,k+0.07,Shaper.WOOD,Color("8c5f3c"))
	for i in 18: s.box(-4.95+i*0.58,2.78,-1.6,-4.87+i*0.58,2.9,1.6,Shaper.WOOD,Color("8c5f3c"))
	for i in 3200:
		var p := Vector3(s.rnd(-4.9,4.9),s.rnd(2.8,3.12),s.rnd(-1.5,1.5))
		s.leaf(p,Vector3(s.rnd(-1,1),s.rnd(-0.5,0.4),s.rnd(-1,1)),s.rnd(0.19,0.28),s.rnd(0.1,0.14),s.vary(Color("557d3b"),0.2),0.2,1)
	for i in 60:
		var p := Vector3(s.rnd(-4.7,4.7),2.72,s.rnd(-1.4,1.4))
		s.tube(p,p-Vector3.UP*s.rnd(0.25,0.45),0.055,0.012,6,Shaper.LEAF,s.vary(Color("9a7cc0"),0.15))
	s.pop()
	for i in 3: _bench(s,x-3+i*3,z-0.75,0.0)

# 会动的东西、能坐的地方、校园里的灯
func _life() -> void:
	var city := get_parent() as City
	var live := Live.new()
	add_child(live)
	live.setup(city,"星河小学")
	live.flag(Vector3(-16,0.38,-3),13.9)
	live.clock(Vector3(-40.6,19.9,-11.9),0.0,1.0)
	live.bell(Vector3(-15,15,-11))
	live.led(Vector3(-31.5,3.44,-9.6),0.0,0.52)
	live.swing(Vector3(24.6,0.075,-17.2),0.0)
	live.ball(Vector3(3,0.22,23),Rect2(-31,4,68,38),[[Vector3(-26,0,23),-1.0],[Vector3(32,0,23),1.0]])
	live.rope(Vector3(12,0.06,-3.0))
	live.piano(Vector3(-20+15+6-6+0.95+0.2,0.095+3.6+0.7,-43.3-5.35))
	var door := [Vector3(4.5,0.095,-10.5),Vector3(4.5,0.095,-14)]
	for q in [["摇绳",Vector3(9.6,0.06,-3.0)],["摇绳",Vector3(14.4,0.06,-3.0)],["乒乓",Vector3(33.7,0.075,-14.6)],["乒乓",Vector3(37.5,0.075,-14.6)],["追跑",Vector3(17,0.06,-1.2)],["跑步",Vector3(20,0.09,3.4)],["跑步",Vector3(18.5,0.09,3.4)],["拍球",Vector3(47.5,0.09,-13)],["看旗",Vector3(-13.6,0.06,-5.4)],["闲聊",Vector3(27.5,0.075,-10.8)]]:
		live.pupil([q[1],Vector3(minf(q[1].x,22) if q[1].x>22 else q[1].x,0.075,-6.6)]+door,q[0])
	var glow := preload("res://脚本/园灯.gd").new()
	add_child(glow)
	glow.setup(city,_lights_at)
	var rest := preload("res://脚本/公园.gd").new()
	rest.city = city
	add_child(rest)
	for x: float in [-9.5,-1.0,-26.0]: rest.seat_at(Vector3(x,0.48,-29.4),Vector3.BACK,Vector3(1.8,0.95,0.7),"在长椅上坐会儿")
	for i in 3: rest.seat_at(Vector3(-43+i*3,0.48,-30.15),Vector3.BACK,Vector3(1.8,0.95,0.7),"在紫藤架下坐会儿")
	for k in 3: rest.seat_at(Vector3(52.9+k*0.8,0.46+k*0.36,40.5),Vector3.LEFT,Vector3(0.7,0.9,7),"坐在看台上看操场")

func _south(s: Shaper) -> void:
	s.solid_box(-52,-0.1,47,59,0.06,82,Shaper.SLAB,TILE)
	_wall(s,-52,47,-52,59)
	_wall(s,-52,66,-52,82)
	_wall(s,-52,82,59,82)
	_wall(s,59,82,59,47)
	_fence(s,-52,47,111,false)
	# 操场南边的绿篱，隔几步一棵修成圆头的金叶榆
	for i in 86:
		s.at(-50.4+i*1.27,0.02,46.3)
		Make.shrub(s,0.7,0.95,Color("4f7038"),44)
		s.pop()
		if i%7!=3: continue
		s.tube(Vector3(-50.4+i*1.27,0,46.3),Vector3(-50.4+i*1.27,1.9,46.3),0.06,0.045,8,Shaper.BARK,Color("6f6152"))
		s.at(-50.4+i*1.27,1.65,46.3)
		Make.shrub(s,0.95,1.5,Color("8f9a3e"),190)
		s.pop()
	s.at(56,0,68,-PI/2)
	_building(s,0,0,24,18,5,Color("753e43"),true)
	s.pop()
	_building(s,-4,85,42,12,5,Color("753e43"),true)
	s.box(-16,0.06,48,37,0.08,81,Shaper.PLAIN,JADE.darkened(0.12))
	for x in [-2,22]:
		s.at(x,0.08,64.5,PI/2)
		_court(s)
		s.pop()

# 住宅和初中仅建外观，原点为北墙中点。
func _building(s: Shaper,x: float,z: float,w: int,d: int,floors: int,paint: Color,school := false) -> void:
	s.at(x,0,z)
	var r := w*0.5
	var h := floors*3.05
	s.solid_box(-r,0,0,r,h,d,Shaper.PLAIN,paint)
	s.box(-r-0.2,h,-0.2,r+0.2,h+0.24,d+0.2,Shaper.PLAIN,FRAME)
	for side in [0,1]:
		s.at(0,0,d if side else 0,0 if side else PI)
		for i in floors:
			var y := i*3.05
			s.box(-r,y,0,r,y+0.23,0.15,Shaper.PLAIN,WHITE if school else paint.darkened(0.16))
			for j in int(w/3):
				var a := -r+1.5+j*3
				s.box(a-1,y+0.66,0,a+1,y+2.62,0.08,Shaper.PLAIN,TRIM)
				s.box(a-0.94,y+0.73,0.08,a+0.94,y+2.56,0.1,Shaper.PLAIN,Color("334757") if school else Color("66717a"))
				s.box(a-0.04,y+0.7,0.1,a+0.04,y+2.6,0.14,Shaper.PLAIN,TRIM)
		for j in range(0,w+1,3 if school else 9):
			var a := j-r
			s.box(a-0.21,0,0.15,a+0.21,h,0.42,Shaper.PLAIN,WHITE if school else paint.darkened(0.12))
		s.pop()
	for side in [-1,1]:
		s.at(side*r,0,d*0.5,side*PI/2)
		for level in floors:
			var y := level*3.05
			s.box(-d*0.5,y,0,d*0.5,y+0.17,0.09,Shaper.PLAIN,paint.darkened(0.12))
			for a in [-2.6,2.6]:
				s.box(a-0.9,y+0.9,0,a+0.9,y+2.52,0.08,Shaper.PLAIN,TRIM)
				s.box(a-0.82,y+0.98,0.08,a+0.82,y+2.44,0.11,Shaper.PLAIN,GLASS)
				s.box(a-0.04,y+0.98,0.11,a+0.04,y+2.44,0.14,Shaper.PLAIN,TRIM)
		s.pop()
	if floors > 10:
		for j in range(-12,13,6):
			s.box(j-0.33,0,d+0.42,j+0.33,h+1,d+0.7,Shaper.PLAIN,TRIM)
			s.box(j-2,h+0.24,d-4,j+2,h+1.15,d+0.72,Shaper.PLAIN,FRAME)
	if school:
		for j in range(0,w+1,6):
			for depth in [0,d-0.4]:
				s.box(j-r-0.2,h,depth,j-r+0.2,h+1.8,depth+0.4,Shaper.PLAIN,TRIM)
			s.box(j-r-0.2,h+1.6,0,j-r+0.2,h+2,d,Shaper.PLAIN,TRIM)
		s.box(-r,h+1.6,d-0.5,r,h+2,d,Shaper.PLAIN,TRIM)
		s.box(-r,h+1.6,0,r,h+2,0.5,Shaper.PLAIN,TRIM)
	s.pop()

func _neighbours(s: Shaper) -> void:
	var cream := Color("eed99f")
	_building(s,41,-37,42,13,6,cream)
	for z in [-24,6,36,66]:
		_building(s,-78,z,18,13,6,cream)
	for x in [-60,-22,16,54]:
		_building(s,x,-85,30,14,17,Color("908878"))
	s.tube(Vector3(67,0,-15),Vector3(67,29,-15),2,0.93,18,Shaper.BRICK,Color("906f5a"),true)
	s.col(65,0,-17,69,29,-13)
	for z in [8,21,34]:
		s.solid_box(-49.5,0.05,z-2.3,-49.25,2.25,z+2.3,Shaper.METAL,EDGE)
		s.box(-49.25,0.64,z-2.15,-49.2,2.12,z+2.15,Shaper.PLAIN,TRIM)
		for row in 5:
			for col in [-1,1]:
				s.box(-49.2,0.82+row*0.15,z+col-0.8,-49.18,0.87+row*0.15,z+col+0.8,Shaper.PLAIN,FRAME)
		_label(self,Vector3(-49.16,1.83,z),"校园风采",0.35,PI/2)
		s.solid_box(-48,0,z-1.5,-47.4,0.48,z+1.5,Shaper.WOOD,Color("955042"))

func _toilets(s: Shaper) -> void:
	# 东墙内侧两间，入口朝操场，内部尺寸推定。
	s.solid_box(53,0.06,14,58.8,0.11,32,Shaper.FLOOR_TILE,TILE)
	s.solid_box(52.6,3.2,13.6,59,3.52,32.4,Shaper.PLAIN,EDGE)
	for z in [14,23,32]:
		s.solid_box(53,0.1,z-0.1,59,3.2,z+0.1,Shaper.PLAIN,TRIM)
	s.solid_box(58.6,0.1,14,58.8,3.2,32,Shaper.PLAIN,TRIM)
	for z in [18.5,27.5]:
		s.wall_z(z-4.4,z+4.4,53,0.22,0.1,3.2,[[z-1,z+1,0.1,2.45]],Shaper.PLAIN,Color("bcd0d7"))
		s.box(52.8,2.5,z-1.15,52.88,3.1,z+1.15,Shaper.PLAIN,EDGE)
		_label(self,Vector3(52.76,2.8,z),"男卫生间" if z < 23 else "女卫生间",0.31,-PI/2)
		for i in range(-3,4,2):
			s.solid_box(56.5,0.11,z+i-0.05,58.6,2.05,z+i+0.05,Shaper.PLAIN,JADE)
			if i < 3:
				s.solid_box(56.48,0.11,z+i,56.59,2.05,z+i+1.93,Shaper.PLAIN,JADE.lightened(0.15))
		s.solid_box(53.2,0.11,z+2,53.9,0.85,z+4,Shaper.PLAIN,WHITE)
		_light(self,Vector3(55,2.8,z),6)
