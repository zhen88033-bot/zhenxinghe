extends Node3D
## 医院的楼梯和电梯：每层都停的真电梯、旁边一部手术专梯、能一层层走上去的楼梯间。附属医院和别的医院共用。
## 坐标：朝走廊的那面墙是 z=0，人从 +Z 进来；占 x 0 到 W、往里 D 米。y 就是楼的高度，levels 是每层地面。
const Art := preload("res://脚本/医院陈设.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Block := preload("res://脚本/住宅楼.gd")
const LAYER := 1<<13
const W := 7.4
const D := 5.9
const LX := 4.35          ## 客梯在哪
const BX := 6.4           ## 手术专梯
const DOOR := [.45,1.5]   ## 楼梯间的门
const Z0 := -1.5          ## 梯段从哪起、到哪完
const Z1 := -4.3
const BACK := -5.6
const MIDX := 1.5
const STONE := Color("c9c2b2")
const STEEL := Color("b9bfc2")

var levels: Array[float] = []
var names: Array[String] = []
var tint: Color
var lift: Lift
var light := preload("res://脚本/室内光.gd").new()
var world: Travel
var windows := false      ## 楼梯间背后临着外头，开窗
var _doors: Array[MeshInstance3D] = []
var _open: Array[float] = []

func setup(floors: Array[float],titles: Array[String],hue: Color,travel: Travel,glazed := false) -> void:
	levels = floors
	names = titles
	tint = hue
	world = travel
	windows = glazed
	name = "楼梯电梯"
	add_child(light)
	light.room(AABB(Vector3(-.1,levels[0]-.2,BACK-.2),Vector3(W+.2,levels[-1]-levels[0]+3.4,-BACK+.3)),Vector3(MIDX,levels[0]+1.6,-.9),.36,.36,.3)
	var s := Shaper.quick(77)
	for i in levels.size(): _storey(s,i)
	var top := levels[-1]+3.1
	var low := levels[0]-.3
	for x: float in [0.0,2.9]: s.solid_box(x,low,BACK,x+.1,top,-.24,Shaper.PAINT,Color("eceae0"))
	var holes := []
	if windows: for i in levels.size()-1: holes.append(_mid(i))
	var y := low
	for h: float in holes:
		s.solid_box(0,y,BACK-.1,3.0,h+.55,BACK,Shaper.PAINT,Color("eceae0"))
		for q in [[0.0,.5],[2.5,3.0]]: s.solid_box(q[0],h+.55,BACK-.1,q[1],h+2.2,BACK,Shaper.PAINT,Color("eceae0"))
		s.glass(Vector3(.5,h+.55,BACK-.05),Vector3(2.5,h+.55,BACK-.05),Vector3(2.5,h+2.2,BACK-.05),Vector3(.5,h+2.2,BACK-.05),Vector3.BACK)
		s.col(.5,h+.55,BACK-.08,2.5,h+2.2,BACK-.02)
		for x: float in [.5,1.5,2.5]: s.box(x-.03,h+.55,BACK-.11,x+.03,h+2.2,BACK+.02,Shaper.GLOSS,Art.DARK)
		y = h+2.2
	s.solid_box(0,y,BACK-.1,3.0,top,BACK,Shaper.PAINT,Color("eceae0"))
	Parts.lit(s,.1,top,BACK,2.9,top+.05,-.24,Color("f1f0ea"),.4)
	s.col(0,top,BACK,W,top+.1,0)
	for x: float in [3.0,W-.05]: s.solid_box(x,low,-2.35,x+.05,top,-.24,Shaper.CONCRETE,Color("8f8d86"))   # 井道
	s.solid_box(3.0,low,-2.4,W,top,-2.35,Shaper.CONCRETE,Color("8f8d86"))
	var mi := s.build("楼梯间")
	_quiet(mi)
	add_child(mi)
	var leaf := Shaper.quick()
	_leaf(leaf)
	var mesh := leaf.mesh()
	for i in levels.size():
		var d := MeshInstance3D.new()
		d.name = "防火门%d" % (i+1)
		d.mesh = mesh
		d.position = Vector3(DOOR[0],levels[i],-.2)
		d.visibility_range_end = 40
		_quiet(d)
		add_child(d)
		_doors.append(d)
		_open.append(0.0)
		_signs(i)
		_lamp(Vector3(MIDX,levels[i]+2.75,-.85))
		if i+1<levels.size(): _lamp(Vector3(MIDX,_mid(i)+2.3,-4.9))
	_lift()

func _mid(i: int) -> float: return (levels[i]+levels[i+1])/2

func _quiet(node: Node) -> void:
	for g in [node]+node.find_children("*","GeometryInstance3D",true,false):
		if not g is GeometryInstance3D: continue
		g.layers = LAYER
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _lamp(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_energy = .75
	l.omni_range = 5.5
	l.light_color = Color("fff0d8")
	l.light_specular = .2
	l.light_cull_mask = LAYER
	l.distance_fade_enabled = true
	l.distance_fade_begin = 13
	l.distance_fade_length = 4
	l.add_to_group("自管灯")
	add_child(l)

func _label(at: Vector3,yaw: float,words: String,size: float,ink: Color,far := 22.0) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 72
	l.outline_size = 0
	l.pixel_size = size/72
	l.modulate = ink
	l.position = at
	l.rotation.y = yaw
	l.layers = LAYER
	l.visibility_range_end = far
	add_child(l)
	return l

# ───────── 一层 ─────────
func _storey(s: Shaper,i: int) -> void:
	var y := levels[i]
	var last := i==levels.size()-1
	var low := y-.3
	var high := (levels[-1]+3.1) if last else levels[i+1]-.3
	# 朝走廊的墙：木皮和石材，两部电梯、一扇防火门
	s.wall_x(0,W,-.12,.24,low,high,[[DOOR[0],DOOR[1],y,y+2.12],[LX-.47,LX+.47,y,y+2.12]],Shaper.PAINT,Color("f1efe7"))
	for q in [[1.62,LX-.62],[LX+.62,BX-.62],[BX+.62,W]]: s.box(q[0],y,0,q[1],minf(high,y+2.86),.012,Shaper.VENEER,Art.OAK.lightened(.05))
	for q in [[1.62,LX-.57],[LX+.57,BX-.57],[BX+.57,W],[0.0,DOOR[0]-.06]]: s.box(q[0],y,.012,q[1],y+.12,.03,Shaper.GLOSS,Color("7c878a"))
	for x: float in [LX,BX]:
		for q in [[-.6,0.0,-.47,2.24],[.47,0.0,.6,2.24],[-.6,2.12,.6,2.24]]: s.box(x+q[0],y+q[1],-.02,x+q[2],y+q[3],.04,Shaper.CHROME,STEEL)
		s.box(x-.22,y+2.3,.0,x+.22,y+2.48,.03,Shaper.GLOSS,Color("20232a"))
	for k: float in [-1.0,1.0]: s.box(minf(BX,BX+k*.465),y,-.01,maxf(BX,BX+k*.465),y+2.12,.0,Shaper.CHROME,STEEL.darkened(.1))
	s.box(BX-.006,y,0,BX+.006,y+2.12,.006,Shaper.PLAIN,Art.DARK)
	s.box(LX+.42+.25,y+.9,.01,LX+.42+.41,y+1.2,.02,Shaper.CHROME,STEEL)
	# 楼梯间的门套、绿色的安全出口灯
	for x: float in [DOOR[0]-.03,DOOR[1]+.03]: s.box(x-.035,y,-.25,x+.035,y+2.16,.02,Shaper.GLOSS,Color("9aa5a6"))
	s.box(DOOR[0]-.065,y+2.12,-.25,DOOR[1]+.065,y+2.18,.02,Shaper.GLOSS,Color("9aa5a6"))
	Parts.lit(s,.7,y+2.28,.0,1.25,y+2.5,.05,Color("1f9a5a"),1.0,Shaper.SCREEN)
	# 楼梯间里
	var under := BACK if i==0 else Z0
	s.solid_box(.1,y-.2,under,2.9,y,-.24,Shaper.TERRAZZO,STONE)
	s.box(.1,y,-.26,2.9,y+.1,-.24,Shaper.PAINT,tint.darkened(.1))
	for x in [[.1,.112],[2.888,2.9]]: s.box(x[0],y,Z0,x[1],y+1.2,-.24,Shaper.PAINT,tint.lerp(Color("e9efe9"),.62))
	Parts.lit(s,1.1,minf(high-.02,y+3.05),-1.0,1.9,minf(high+.02,y+3.09),-.75,Color("fff3dc"),1.7)
	if last:   # 到顶了，往上的那半边拦住
		s.solid_box(MIDX+.03,y,Z0-.06,2.9,y+1.05,Z0+.02,Shaper.PAINT,Color("e6e4da"))
		s.box(MIDX,y+1.05,Z0-.08,2.9,y+1.1,Z0+.04,Shaper.VENEER,Art.OAK)
		return
	_flights(s,y,levels[i+1])

func _flights(s: Shaper,y0: float,y1: float) -> void:
	var n := maxi(8,roundi((y1-y0)/2/.17))
	var rise := (y1-y0)/2/n
	var run := (Z0-Z1)/n
	var half := (y0+y1)/2
	for i in n:
		var a := Z0-i*run
		var ya := y0+(i+1)*rise
		s.box(MIDX+.04,ya-rise,a-run-.02,2.9,ya,a,Shaper.TERRAZZO,STONE)
		s.box(MIDX+.08,ya,a-.05,2.86,ya+.003,a-.02,Shaper.PAINT,Color("e0b23c") if i in [0,n-1] else Color("5a5c58"))
		var b := Z1+i*run
		var yb := half+(i+1)*rise
		s.box(.1,yb-rise,b,MIDX-.04,yb,b+run+.02,Shaper.TERRAZZO,STONE)
		s.box(.14,yb,b+.02,MIDX-.08,yb+.003,b+.05,Shaper.PAINT,Color("e0b23c") if i in [0,n-1] else Color("5a5c58"))
	s.solid_box(.1,half-.18,BACK,2.9,half,Z1,Shaper.TERRAZZO,STONE)
	for x in [[.1,.112],[2.888,2.9]]: s.box(x[0],half,BACK,x[1],half+1.2,Z1,Shaper.PAINT,tint.lerp(Color("e9efe9"),.62))
	for q in [[MIDX+.04,2.9,Z0,y0,Z1,half],[.1,MIDX-.04,Z1,half,Z0,y1]]:
		var p0 := Vector3((q[0]+q[1])/2,q[3],q[2])
		var p1 := Vector3((q[0]+q[1])/2,q[5],q[4])
		var d := p1-p0
		var basis := Basis.looking_at(-d.normalized(),Vector3.UP)
		var up := basis.y
		s.solids.append([Transform3D(basis,(p0+p1)/2-up*.06),Vector3(q[1]-q[0],.12,d.length()+.1)])
		var low := -up*.2
		s.quad(Vector3(q[0],p0.y,p0.z)+low,Vector3(q[1],p0.y,p0.z)+low,Vector3(q[1],p1.y,p1.z)+low,Vector3(q[0],p1.y,p1.z)+low,-up,Shaper.PAINT,Color("eeece4"))
		var x: float = MIDX+.03 if q[0]>1 else MIDX-.03
		s.quad(Vector3(x,p0.y,p0.z)+low,Vector3(x,p1.y,p1.z)+low,Vector3(x,p1.y,p1.z),Vector3(x,p0.y,p0.z),Vector3(-1 if x>MIDX else 1,0,0),Shaper.PAINT,Color("eeece4"))
		var side := Color("dfe3df")
		var wall: float = 2.84 if q[0]>1 else .16   # 靠墙的扶手
		s.path([Vector3(wall,p0.y+.92,p0.z),Vector3(wall,p1.y+.92,p1.z)],.024,8,Shaper.VENEER,Art.OAK)
		for j in 8:   # 栏杆
			var o := p0.lerp(p1,(j+.5)/8.0)
			s.tube(Vector3(x,o.y,o.z),Vector3(x,o.y+.95,o.z),.011,.011,6,Shaper.GLOSS,side)
		s.path([Vector3(x,p0.y+.95,p0.z),Vector3(x,p1.y+.95,p1.z)],.028,10,Shaper.VENEER,Art.OAK)
	s.col(MIDX-.03,y0+.4,Z1,MIDX+.03,y1+1.0,Z0)   # 梯井别掉下去

func _leaf(s: Shaper) -> void:   # 防火门，轴在原点
	var w: float = DOOR[1]-DOOR[0]
	s.box(.01,.01,-.025,w-.01,2.11,.025,Shaper.METAL,Color("a8b8b4"))
	s.box(w*.5,1.1,-.03,w*.5+.28,1.75,.03,Shaper.GLOSS,Color("7f9aa2"))
	for z: float in [-.06,.05]: s.box(.1,.95,z,w-.1,.99,z+.012,Shaper.CHROME,STEEL)
	s.box(.01,.01,-.03,w-.01,.28,.03,Shaper.METAL,STEEL)

func _signs(i: int) -> void:
	var y := levels[i]
	_label(Vector3(2.62,y+1.78,.02),0,str(i+1),1.0,tint.darkened(.15),30)
	_label(Vector3(2.62,y+1.16,.02),0,names[i].replace(" · ","\n"),.15,Color("4a4a44"),18)
	var list := PackedStringArray()   # 两部电梯中间的楼层牌
	for n in range(levels.size()-1,-1,-1): list.append("%d 层　%s" % [n+1,names[n]])
	_label(Vector3((LX+BX)/2,y+2.02,.02),0,"\n".join(list),minf(.052,1.3/list.size()*.74),Color("3a3a36"),9)
	_label(Vector3(.975,y+2.39,.056),0,"安全出口",.13,Color.WHITE,24)
	_label(Vector3(BX,y+2.39,.034),0,"手术专用",.09,Color("ff9a5c"),16)
	_label(Vector3(MIDX,y+1.75,-.232),PI,"%d 层" % (i+1),.34,tint.darkened(.1),12)
	if i+1<levels.size() and not windows: _label(Vector3(MIDX,_mid(i)+1.7,BACK+.02),0,"↖ %d 层　　%d 层 ↗" % [i+2,i+1],.2,tint.darkened(.1),12)
	elif i+1<levels.size(): _label(Vector3(MIDX,_mid(i)+2.4,BACK+.02),0,"↖ %d 层　　%d 层 ↗" % [i+2,i+1],.16,tint.darkened(.1),12)

# ───────── 电梯：零件和住宅楼、写字楼的是同一套 ─────────
func _lift() -> void:
	var parts := Block.new()
	lift = Lift.new()
	parts.lift = lift
	lift.name = "电梯"
	lift.position = Vector3(LX,0,-1.115)
	lift.rotation.y = PI
	var numbers: Array[int] = []
	for i in levels.size(): numbers.append(i+1)
	lift.stops = levels.duplicate()
	lift.floors = numbers
	lift.floor_height = (levels[-1]-levels[0])/maxf(1,levels.size()-1)
	lift.max_speed = 4.0
	lift.acceleration = 1.5
	var car: StaticBody3D = parts._solid("轿厢",1,[[-.9,-.1,-.86,.9,0,.8],[-.9,2.3,-.86,.9,2.4,.8],[-.9,0,.75,.9,2.3,.85],[-.95,0,-.8,-.85,2.3,.8],
		[.85,0,-.8,.95,2.3,.8],[-.9,0,-.78,-.47,2.3,-.74],[.47,0,-.78,.9,2.3,-.74]])
	lift.add_child(car)
	for part in ["轿厢","轿厢灯"]:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://资源/网格/城家_%s.res" % part)
		car.add_child(mi)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,2.1,.05)
	lamp.light_color = Color("fff4e2")
	lamp.omni_range = 3.2
	lamp.light_cull_mask = LAYER
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20
	lamp.add_to_group("自管灯")
	car.add_child(lamp)
	car.add_child(parts._lift_doors("轿门",-.80,"轿门"))
	car.add_child(parts._sound("运行声","lift",-9))
	car.add_child(parts._sound("到站声","ding",-8))
	car.add_child(parts._screen(Vector3(.828,1.8,-.53),-PI/2,78))
	car.add_child(parts._screen(Vector3(0,2.2,-.733),0,78,"楼层显示2"))
	var plate := Shaper.new()
	plate.box(.825,.62,-.68,.84,1.66,-.36,Shaper.CHROME,Color("c4c8ca"))
	car.add_child(plate.build("按键板"))
	var gap := minf(.095,.94/ceilf(numbers.size()/3.0))
	for i in numbers.size():
		parts._button(car,"按钮%d" % numbers[i],"按 %d 层　%s" % [numbers[i],names[i]],i,Vector3(.823,.68+i/3*gap,-.43-i%3*.095),-PI/2,str(numbers[i]))
		if gap<.09: car.get_node("按钮%d" % numbers[i]).scale = Vector3(1,gap/.09,1)
	for i in numbers.size():
		var hall: Node3D = parts._lift_doors("层门%d" % numbers[i],-.845,"层门1")
		hall.position.y = levels[i]
		lift.add_child(hall)
		hall.add_child(parts._screen(Vector3(0,2.39,-1.15),PI,110))
		parts._button(hall,"叫梯","叫电梯",i,Vector3(-.75,1.05,-1.14),PI,"▲" if i==0 else "▼")
	parts.lift = null
	parts.gate.free()
	parts.free()
	add_child(lift)
	_quiet(lift)

# ───────── 几层 ─────────
## 高 y（楼的坐标）算在哪层，从 0 数；楼梯走到半层平台就算上面那层
func storey_at(y: float) -> int:
	var best := 0
	for i in levels.size(): if y>=levels[i]-(levels[i]-levels[i-1])/2-.05 if i else true: best = i
	return best

func holds(p: Vector3) -> bool:
	var o := transform.affine_inverse()*p
	return o.x>-.1 and o.x<W+.1 and o.z<.1 and o.z>-D and o.y>levels[0]-.5 and o.y<levels[-1]+3

func _process(dt: float) -> void:
	if world==null: return
	var you := to_local(world.player.global_position)
	for i in _doors.size():
		var want: bool = absf(you.y-levels[i])<1.2 and absf(you.x-.97)<1.1 and absf(you.z+.12)<1.5
		if _open[i]==float(want): continue
		_open[i] = move_toward(_open[i],float(want),dt*2.2)
		_doors[i].rotation.y = smoothstep(0,1,_open[i])*1.5

## 读档落在电梯井里：轿厢送到最近的一层，人站上去
func settle(at: Vector3) -> void:
	var o := to_local(at)
	if absf(o.x-LX)>1.0 or o.z>0 or o.z< -2.2: return
	var best := 0
	for i in levels.size(): if absf(levels[i]-o.y)<absf(levels[best]-o.y): best = i
	lift.restore(Vector3(0,best,-1))
	world.player.global_position = to_global(Vector3(o.x,levels[best]+.05,o.z))
	lift._hold = lift.hold_seconds
