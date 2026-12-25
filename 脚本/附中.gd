extends "res://脚本/附中院子.gd"
## 大学西街校区，原点为 OSM way 1133683992 西北角。+X 沿街向东，+Z 进校。
const Lively := preload("res://脚本/高中动静.gd")
var hands: Array[Node3D] = []
@onready var day: DayNight = get_node("../../昼夜")

func _ready() -> void:
	var city := get_parent() as City
	city.clear_site(transform.translated_local(Vector3(162,0,110)), Vector2(177,128))
	city.clear_site(transform.translated_local(Vector3(220,0,255)), Vector2(112,42))
	facade_color = RED
	trim = STONE
	turf = [Color("5a7848"),Color("64824f")]
	hedge = Color("476538")
	lined = true
	flag_top = 12.0
	moving.middle = Vector3(165,0,130)
	moving.pupil = "高中生"
	moving.bell = Vector3(218,16,73)
	moving.tower = Vector3(247,22,27)
	moving.fountain = POND+Vector3.UP*0.98
	_queue_rooms("教学楼",11,16)
	_queue_rooms("南教学楼",9,16)
	_queue_halls()
	_queue_storeys("教学楼",94,16,5,true,true)
	_queue_storeys("南教学楼",96,16,5,true,false)
	var crew := WorkerThreadPool.add_group_task(_work,_jobs.size()+_storeys.size(),-1,true)
	# 分几块做网格：站在一处时，身后和远处那几块不用画
	var s := Shaper.new(1960)
	s.solid_box(3,-0.1,0,321,Y,229,Shaper.SLAB,PAVING)
	s.solid_box(122,-0.1,229,318,Y,280,Shaper.SLAB,PAVING)
	s.solid_box(187,-0.1,-17,245,Y,0,Shaper.SLAB,PAVING)
	var fence := [Vector2(190,0),Vector2(3,0),Vector2(3,229),Vector2(122,229),
		Vector2(122,280),Vector2(318,280),Vector2(321,0),Vector2(236,0)]
	for i in fence.size()-1:
		_wall(s,fence[i].x,fence[i].y,fence[i+1].x,fence[i+1].y)
	_clock(s)
	_halls(s)
	var parts := [["前院",_entrance],["运动场",_sports],["中庭",_courtyard],["花园",_garden],["菜园",_plots]]
	var drawn := []
	for q in parts:
		var part := Shaper.new(hash(q[0])&0xffff)
		q[1].call(part)
		drawn.append(part)
	while Shaper.Cover.busy and not WorkerThreadPool.is_group_task_completed(crew):
		Shaper.Cover.tick()
		OS.delay_usec(500)
	WorkerThreadPool.wait_for_group_task_completion(crew)
	_place_jobs()
	_academic(s)
	# 进城时复制到教学楼的房间由场景管理，未挂到树上的原型在这里释放。
	for prototype in _rooms.values():
		if not prototype.get_parent(): prototype.free()
	_rooms.clear()
	if _night: _night.free()
	add_child(s.build("星河高级中学校园"))
	for i in parts.size(): add_child(drawn[i].build(parts[i][0]))
	_drawn.clear()
	_start_motion(city)

## 教学楼每层的外墙、楼板、楼梯也放到线程里画，_make 直接取画好的
var _storeys := []
func _queue_storeys(title: String, w: float, d: float, floors: int, through: bool, terrace: bool) -> void:
	for i in floors:
		if i > (2 if terrace else 1) and i < floors-1: continue
		var s := Shaper.new()
		_drawn[[title, i]] = s
		_storeys.append(_draw_storey.bind(s, w, d, i, floors, title, through, terrace))

func _work(i: int) -> void:
	if i < _jobs.size(): _draw_job(i)
	else: _storeys[i-_jobs.size()].call()

func _start_motion(city: City) -> void:
	var m := Lively.new()
	add_child(m)
	m.setup(self, city, moving)

func _clock(s: Shaper) -> void:
	s.at(247,0,27)
	s.solid_box(-2.8,0,-2.8,2.8,25,2.8,Shaper.BRICK,RED)
	s.solid_box(-3.5,0,-3.5,3.5,0.3,3.5,Shaper.QUARTZ,Color("a59d91"))
	for i in 4:
		s.at(0,0,0,i*PI/2)
		for side in [-1,1]:
			var x: float = side*2.45
			s.box(x-0.48,0.3,2.8,x+0.48,19,3.15,Shaper.PLASTER,STONE)
			s.box(x-0.35,25,2.1,x+0.35,28,2.8,Shaper.BRICK,RED)
		# 中间一条竖长的楼梯间玻璃窗，横梃分格，夜里透光
		s.at(0,0,0)
		_curtain(s,-1.5,1.5,3,18,2.82,1.0,1.5)
		s.pop()
		s.box(-1.75,18,2.8,1.75,18.3,3.05,Shaper.PLASTER,STONE)
		s.box(-1.75,2.7,2.8,1.75,3,3.1,Shaper.PLASTER,STONE)
		s.box(-3.0,19,2.8,3.0,19.4,3.25,Shaper.PLASTER,STONE)
		s.box(-3.0,24.7,2.8,3.0,25.1,3.15,Shaper.PLASTER,STONE)
		s.tube(Vector3(0,22,2.8),Vector3(0,22,2.89),2.62,2.62,48,Shaper.SATIN_STEEL,GILT,true)
		_dial(s)
		for j in 12:
			var v := Vector3(sin(j*PI/6),cos(j*PI/6),0)
			s.tube(Vector3(0,22,2.94)+v*1.8,Vector3(0,22,2.94)+v*2.26,0.09,0.09,6,Shaper.PLAIN,DARK)
		s.pop()
		var face := Node3D.new()
		face.position = Vector3(247,22,27)
		face.rotation.y = i*PI/2
		add_child(face)
		for j in 2:
			var hand := Shaper.new()
			hand.box(-0.09,-0.25,3+j*0.08,0.09,1.35+j*0.57,3.07+j*0.08,Shaper.PLAIN,GLASS)
			var needle := hand.build("时针" if j==0 else "分针")
			face.add_child(needle)
			hands.append(needle)
	# 钟亭：铜钟挂在梁下，四坡铜绿顶，尖上一颗球
	s.lathe(Vector3(0,25.7,0),[[0.82,0.0],[0.76,0.12],[0.56,0.5],[0.46,0.95],[0.3,1.2],[0.0,1.26]],20,Shaper.METAL,Color("8a6a3c"))
	s.box(-2.4,27.2,-0.12,2.4,27.45,0.12,Shaper.WOOD,Color("5d4330"))
	s.tube(Vector3(0,26.9,0),Vector3(0,27.3,0),0.06,0.06,8,Shaper.METAL,DARK)
	s.box(-3.1,28,-3.1,3.1,28.5,3.1,Shaper.PLASTER,STONE)
	for i in 4:
		s.at(0,0,0,i*PI/2)
		s.quad(Vector3(-3.2,28.5,3.2),Vector3(3.2,28.5,3.2),Vector3(0.12,31.2,0.12),Vector3(-0.12,31.2,0.12),Vector3(0,0.75,0.66),Shaper.CORRUGATED,Color("5d7f76"))
		s.pop()
	s.tube(Vector3(0,31,0),Vector3(0,32.2,0),0.06,0.03,8,Shaper.SATIN_STEEL,GILT)
	s.ell(Vector3(0,31.5,0),Vector3.ONE*0.22,14,9,Shaper.SATIN_STEEL,GILT)
	s.pop()
	_dial_glow()

## 表盘是乳白的；天黑后盖上一层发光的，由 初中动静.gd 当“夜廊”一样开到十点
func _dial(s: Shaper) -> void:
	s.tube(Vector3(0,22,2.89),Vector3(0,22,2.91),2.42,2.42,48,Shaper.PAINT,Color("e6e2d6"),true)

func _dial_glow() -> void:
	var s := Shaper.new()
	var u := Vector2(0.85,1)
	for k in 4:
		s.at(0,0,0,k*PI/2)
		for i in 48:
			var a := Vector3(sin(i*TAU/48),cos(i*TAU/48),0)*2.4
			var b := Vector3(sin((i+1)*TAU/48),cos((i+1)*TAU/48),0)*2.4
			s.quad(Vector3(0,0,2.92),Vector3(0,0,2.92)+a,Vector3(0,0,2.92)+b,Vector3(0,0,2.92),Vector3.BACK,Shaper.GLOW,Color("fff1cf"),PackedVector2Array([u,u,u,u]))
		s.pop()
	var glow := s.build("夜廊")
	glow.position = Vector3(247,22,27)
	glow.visible = false
	add_child(glow,true)

func _process(_dt: float) -> void:
	for i in hands.size():
		hands[i].rotation.z = -TAU*day.hour/(12 if i%2==0 else 1)

func _academic(s: Shaper) -> void:
	_block(218,77,94,16,5,"教学楼",PI,true,true)
	_block(220,180,96,16,5,"南教学楼",0,true)
	_wing(s,302,93,16,71,5,false)
	# 教学楼两头的配楼只做露在外面的部分，不占教室。
	for x in [172,268]:
		_wing(s,x,67.1,16,19.2,5)
		_wing(s,x,111,16,35,5)
	_wing(s,167.4,85.1,6.8,16.8,5,false)
	_wing(s,270.6,85.1,10.8,16.8,5,false)
	_wing(s,162,22,64,14,4)
	_wing(s,281,22,50,14,4)
	_wing(s,145,251,36,30,3)
	# 白色外框与跨过入口的红砖门廊
	s.box(165,18.4,74,271,19.3,94,Shaper.PLASTER,STONE,{py = [Shaper.CONCRETE,Color("7e7d78")]})
	_roof(s,218,19.3,85,103,16.5)
	_roof(s,220,18.46,172,96,16)
	for q in [[172.0,-1.0],[268.0,1.0]]: _gable_wall(s,q[0]+q[1]*0.09,164,180,5,q[1])
	_corridor_glow(218,77,94,5,PI)
	_corridor_glow(220,180,96,5)
	for side in [-1,1]:
		var x: float = 218+side*51
		s.solid_box(x-1,0,75,x+1,18.5,94,Shaper.PLASTER,STONE)
		x = 218+side*13
		s.solid_box(x-1,0,73,x+1,16,77,Shaper.BRICK,RED)
		for e in [x-1.06,x+1.0]: s.box(e,0,72.94,e+0.06,14,73.0,Shaper.PLASTER,STONE)
		s.box(x-1.12,0,72.88,x+1.12,0.7,77,Shaper.CONCRETE,PLINTH)
	s.box(204,14,73,232,16,77,Shaper.BRICK,RED)
	s.box(203.7,16,72.7,232.3,16.4,77,Shaper.PLASTER,STONE)
	for i in 5: Detail.lit(s,206.6+i*5.2,13.965,74.4,208.6+i*5.2,13.99,74.9,Color("fff0d2"),-2.2)
	_north(Vector3(218,15,72.94),"敦品　砺学　养志　创新",1.22)
	_front_steps(s)
	# 科创中心的环形顶架，主体在 附中场馆.gd
	s.at(220,0,130)
	for i in 48:
		var p := Vector3(18,16,0).rotated(Vector3.UP,i*TAU/48)
		s.tube(p,p.rotated(Vector3.UP,TAU/48),0.4,0.4,8,Shaper.PAINT,TRIM)
		# 环内侧一圈灯带，天黑亮起来
		var a := p*Vector3(0.977,1,0.977)
		var b := a.rotated(Vector3.UP,TAU/48)
		s.quad(a-Vector3.UP*0.09,b-Vector3.UP*0.09,b+Vector3.UP*0.09,a+Vector3.UP*0.09,-(p*Vector3(1,0,1)).normalized(),Shaper.GLOW,Color("cfe4ff"),PackedVector2Array([Vector2(1.8,1),Vector2(1.8,1),Vector2(1.8,1),Vector2(1.8,1)]))
		if i%2==0:
			s.tube(p,Vector3(p.x*0.46,15,p.z*0.46),0.2,0.2,8,Shaper.PAINT,TRIM)
	s.pop()
	_north(Vector3(220,10.5,122.8),"S T E A M",1.45,WHITE)
	_north(Vector3(220,7.5,122.8),"科创教育中心",1.03,WHITE)

# 正面大台阶通二层，平台下仍可从两侧进入首层。
func _front_steps(s: Shaper) -> void:
	s.at(218,0,77)
	s.solid_box(-11,3.32,-5,11,3.695,0,Shaper.CONCRETE,STONE)
	s.at(0,1.895,-9)
	s.push(Transform3D(Basis(Vector3.RIGHT,-atan2(3.6,8)),Vector3.ZERO))
	s.col(-10,-0.25,-4.39,10,0,4.39)
	for x in [-9.8,9.8]:
		s.solid_box(x-0.2,-0.3,-4.39,x+0.2,0.9,4.39,Shaper.BRICK,RED)
		s.box(x-0.25,0.9,-4.39,x+0.25,1,4.39,Shaper.PLAIN,STONE)
	s.pop()
	s.pop()
	for i in 20:
		var z := -13+i*0.4
		var y := 0.095+0.18*(i+1)
		s.box(-10,0,z,10,y,z+0.4,Shaper.CONCRETE,STONE)
		s.box(-9.6,y-0.04,z-0.01,9.6,y+0.005,z+0.04,Shaper.PLAIN,FRAME)
	s.col(-10,0,-5.2,10,3.35,-5)
	for x in [-10.5,10.5]:
		s.solid_box(x-0.25,3.69,-5,x+0.25,4.65,0,Shaper.BRICK,RED)
		s.solid_box(x-0.35,0,-4.9,x+0.35,3.35,-4.2,Shaper.CONCRETE,STONE)
	s.pop()
