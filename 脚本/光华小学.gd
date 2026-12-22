extends "res://脚本/校园.gd"
## 360 地图 5bbf8de630b9e38b 的中心转至新华广场米制坐标。
## Esri World Imagery 19级 424815–424817 / 196888–196891，按屋顶、跑道和树带校正。
## 操场活动参考 360 快资讯 96ce48b967d0f71d4 足球公开课、内蒙古新闻网 030394141 开学典礼。
## 正面、校界和邻楼按用户提供的运动会实景图。校门、后楼和室内布局仍为推定。
const RED := Color("b57768")
const TURF := Color("597956")
const EDGE := Color("315565")
const Trees := preload("res://脚本/树木.gd")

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
	s.solid_box(-52,-0.1,-22,59,0.06,47,Shaper.SLAB,Color("c1b9ac"))
	s.solid_box(-52,-0.1,-58,11,0.06,-22,Shaper.SLAB,TILE)
	_fence(s,-52,-58,48,true)
	_wall(s,-52,-58,11,-58)
	_wall(s,11,-58,11,-22)
	_wall(s,11,-22,59,-22)
	_wall(s,59,-22,59,47)
	_fence(s,-52,-2,49,true)
	_gate(s)
	primary_desks = true
	lined = true
	facade_color = Color("9cbdd7")
	_block(-15,-12,66,14,5,"教学楼",0,true)
	_block(-20,-40,54,14,3,"综合楼")
	_front(s)
	_neighbours(s)
	_toilets(s)
	# 实景中的旗台在两个门厅之间，留出西门横向通道。
	s.at(-39,0,13)
	s.solid_box(20.7,0.06,-17.3,25.3,0.38,-14.7,Shaper.PLAIN,Color("793f39"))
	s.col(22.9,0.35,-16.1,23.1,18,-15.9)
	s.tube(Vector3(23,0.35,-16),Vector3(23,18,-16),0.105,0.06,10,Shaper.METAL,WHITE)
	s.at(0,5,0)
	s.box(23,10.9,-16.03,25.7,12.7,-15.97,Shaper.CLOTH,Color("da3126"))
	_flag_stars(s)
	s.pop()
	s.pop()
	for z in range(2,46,7):
		_poplar(s,-50,z)
		if z < 14 or z > 34: _tree(s,51,z)
	_field(s)
	add_child(s.build("光华校园"))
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
		var paint := WHITE if i in [4,5,6] else facade_color
		if door and i in [5,17]:
			s.solid_box(x-1.5,2.7,-0.24,x+1.5,3.6,0,Shaper.PLAIN,paint)
			for side in [-1,1]:
				s.solid_box(x+side*1.38-0.12,0,-0.24,x+side*1.38+0.12,2.7,0.12,Shaper.METAL,FRAME)
			continue
		s.wall_x(x-1.5,x+1.5,-0.12,0.24,0,3.6,[[x-1.14,x+1.14,0.88,2.91]],Shaper.PLAIN,paint)
		s.window_s(x-1.14,x+1.14,0.88,2.91,-0.09,WHITE,2)
		s.box(x-1.14,2.39,-0.05,x+1.14,2.91,0,Shaper.PLAIN,Color("526e85"))
		s.box(x-1.14,2.36,0,x+1.14,2.42,0.04,Shaper.METAL,WHITE)
		s.box(x-1.16,0.76,0,x+1.16,0.86,0.15,Shaper.PLAIN,FRAME)

func _front(s: Shaper) -> void:
	for i in 23:
		var x := -48.0+i*3
		var tint := WHITE if i%2 == 1 or i in [4,6] else Color("7d9fb9")
		s.box(x-0.2,0.1,-12,x+0.2,18.5,-11.67,Shaper.PLAIN,tint)
	for x in [-48,-39,-27]:
		s.box(x-0.38,18.3,-12.4,x+0.38,21.7,-11.55,Shaper.PLAIN,WHITE)
		s.box(x-0.38,21,-18,x+0.38,21.7,-12.4,Shaper.PLAIN,WHITE)
	# 走廊中段的楼名牌嵌在窗下。
	s.box(-17.1,2.76,-11.94,-12.9,3.48,-11.82,Shaper.PLAIN,facade_color)
	s.box(-48.4,21,-12.45,-26.6,21.8,-11.5,Shaper.PLAIN,WHITE)
	for x in [-31.5,4.5]:
		s.box(x-4.6,2.85,-11.98,x+4.6,4.04,-9.7,Shaper.PLAIN,WHITE)
		if x < 0: s.box(x-4.3,2.95,-9.7,x+4.3,3.93,-9.62,Shaper.PLAIN,Color("273446"))
		for side in [-1,1]:
			var a: float = x+side*4.28
			s.solid_box(a-0.22,0.06,-10.5,a+0.22,2.85,-10,Shaper.PLAIN,WHITE)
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

func _poplar(s: Shaper,x: float,z: float) -> void:
	s.solid_box(x-0.2,0,z-0.2,x+0.2,7,z+0.2,Shaper.WOOD,Color("928877"))
	for i in 9:
		var a := i*2.4
		var h := s.rnd(4.2,6.8)
		s.ell(Vector3(x+cos(a),4+h,z+sin(a)),Vector3(1.1,h,1.1),8,7,Shaper.LEAF,Color("436546").lightened(i*0.026),0.046)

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
	if level == 1: return "阅览室"
	return "实验室" if slot < 2 else "微机室"

func _name_room(block: Node3D, at: Vector3, title: String, level: int, slot: int, kind: String) -> void:
	var grade := level if title == "教学楼" else 5
	var words := "%s年级（%d）班"%["一二三四五六"[grade],slot+1] if kind == "教室" else kind
	_label(block,at+Vector3(0,2.12,0.14),words,0.15)

func _tree(s: Shaper, x: float, z: float) -> void:
	s.col(x-0.2,0,z-0.2,x+0.2,3,z+0.2)
	var size := s.rnd(1.12,1.34)
	Trees.plant(self,s.xf*Transform3D(Basis(Vector3.UP,s.rnd(0,TAU)).scaled(Vector3.ONE*size),Vector3(x,0,z)))

func _flag_stars(s: Shaper) -> void:
	for i in 5:
		var center: Vector2 = [Vector2(5,5),Vector2(10,2),Vector2(12,4),Vector2(12,7),Vector2(10,9)][i]
		var angle := -PI/2 if i == 0 else center.angle_to_point(Vector2(5,5))
		var r := 0.27 if i == 0 else 0.09
		var p := Vector3(23+center.x*0.09,12.7-center.y*0.09,-15.959)
		for j in 5:
			var a := Vector2.from_angle(angle+j*TAU/5)*r
			for side in [-1,1]:
				var b := a.rotated(side*PI/5)*0.382
				for point in [p,p+Vector3(a.x,-a.y,0),p+Vector3(b.x,-b.y,0)]:
					s.v(point,Vector3.BACK,Color.YELLOW,Shaper.CLOTH)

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

func _south(s: Shaper) -> void:
	s.solid_box(-52,-0.1,47,59,0.06,82,Shaper.SLAB,TILE)
	_wall(s,-52,47,-52,59)
	_wall(s,-52,66,-52,82)
	_wall(s,-52,82,59,82)
	_wall(s,59,82,59,47)
	_fence(s,-52,47,111,false)
	for x in range(-51,59,2):
		s.ell(Vector3(x,0.69,46.35),Vector3(1.22,0.57,0.49),8,4,Shaper.LEAF,Color("446234"))
		if (x+51)%8 == 0:
			s.tube(Vector3(x,0,46.35),Vector3(x,2.4,46.35),0.08,0.06,6,Shaper.WOOD,FRAME)
			s.ell(Vector3(x,2.48,46.35),Vector3(1.25,0.65,1.25),9,5,Shaper.LEAF,Color("9fa849"))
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
