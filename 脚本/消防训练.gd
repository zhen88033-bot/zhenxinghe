extends Node3D
## 训练场上计时的项目：爬训练塔敲钟、跑道折返跑，加上油盆，成绩记在车库墙上的白板上，跟着存档走。
const Sound := preload("res://脚本/东院生气.gd")
const TOWER := Vector3(-15,0.14,-32)
const HIGH := 12.0
const LANE := -22.5
const LINE := 14.0       # 起跑线
const TURN := -36.3      # 折返杆
const ROPE := Vector2(-11.95,-32)
const NAMES := {"tower":"登塔敲钟","run":"折返跑","pan":"扑灭油盆"}

var station: Node3D
var climbing := -1.0
var running := -1.0
var turned := false
var _board: Label3D
var _bell: AudioStreamPlayer3D

## 存档里的成绩对不对
static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	for k in d:
		if k in NAMES:
			if not d[k] is float or not is_finite(d[k]) or d[k]<=0 or d[k]>100000: return false
		elif k in ["fires","rescues"]:
			if not d[k] is int or d[k]<0 or d[k]>1000000: return false
		else: return false
	return true

func setup(at: Node3D) -> void:
	station = at
	name = "训练项目"
	_tower()
	_lane()
	_wall()
	_bell = AudioStreamPlayer3D.new()
	var rate := 16000
	var out := PackedFloat32Array()
	for i in int(rate*1.6):
		var t := float(i)/rate
		out.append(exp(-t*3.2)*(sin(TAU*620*t)+0.6*sin(TAU*1490*t)*exp(-t*3)+0.4*sin(TAU*2630*t)*exp(-t*6)))
	_bell.stream = Sound._pack(out,rate)
	_bell.unit_size = 12
	_bell.max_distance = 120
	_bell.position = TOWER+Vector3(0,HIGH+1.6,-1.7)
	add_child(_bell)

func _tower() -> void:
	var s := Shaper.new(31)
	s.at(TOWER.x,TOWER.y,TOWER.z)
	# 直梯：离墙半尺，一直伸过塔顶好抓手
	for x: float in [-0.24,0.24]:
		s.tube(Vector3(x,0,2.95),Vector3(x,HIGH+1.15,2.95),0.028,0.028,8,Shaper.METAL,Color("f0c02e"))
		for f in 4: s.tube(Vector3(x,f*3.0+2.92,2.95),Vector3(x,f*3.0+2.92,2.68),0.02,0.02,6,Shaper.METAL,Color("a9adad"))
	for k in 41: s.tube(Vector3(-0.24,0.3+k*0.3,2.95),Vector3(0.24,0.3+k*0.3,2.95),0.016,0.016,6,Shaper.METAL,Color("f0c02e"))
	# 塔顶：楼板、护栏（南边留给直梯，东边留给滑绳）
	s.col(-2.7,HIGH-0.15,-2.7,2.7,HIGH,2.7)
	for q in [[-2.6,2.6,-0.45,2.6],[0.45,2.6,2.6,2.6],[-2.6,-2.6,2.6,-2.6],[-2.6,-2.6,-2.6,2.6],[2.6,-2.6,2.6,-0.5],[2.6,0.5,2.6,2.6]]:
		var a := Vector3(q[0],HIGH,q[1])
		var b := Vector3(q[2],HIGH,q[3])
		for y: float in [0.55,1.1]: s.tube(a+Vector3.UP*y,b+Vector3.UP*y,0.028,0.028,8,Shaper.PAINT,Color("f0c02e"))
		var n := maxi(1,roundi(a.distance_to(b)/1.3))
		for k in n+1: s.tube(a.lerp(b,float(k)/n),a.lerp(b,float(k)/n)+Vector3.UP*1.1,0.028,0.028,8,Shaper.PAINT,Color("f0c02e"))
		s.col(minf(a.x,b.x)-0.04,HIGH,minf(a.z,b.z)-0.04,maxf(a.x,b.x)+0.04,HIGH+1.15,maxf(a.z,b.z)+0.04)
	s.box(-2.55,HIGH,-2.55,2.55,HIGH+0.012,2.55,Shaper.CONCRETE,Color("8f938f"))
	s.box(-0.45,HIGH+0.012,2.25,0.45,HIGH+0.018,2.55,Shaper.PLAIN,Color("f0c02e"))
	s.box(2.25,HIGH+0.012,-0.5,2.55,HIGH+0.018,0.5,Shaper.PLAIN,Color("f0c02e"))
	# 钟架和铜钟
	for x: float in [-0.5,0.5]: s.tube(Vector3(x,HIGH,-1.7),Vector3(x,HIGH+2.0,-1.7),0.035,0.035,8,Shaper.PAINT,Color("98221b"))
	s.tube(Vector3(-0.58,HIGH+2.0,-1.7),Vector3(0.58,HIGH+2.0,-1.7),0.04,0.04,8,Shaper.PAINT,Color("98221b"),true)
	s.lathe(Vector3(0,HIGH+1.42,-1.7),[[0.25,0],[0.235,0.03],[0.18,0.16],[0.15,0.34],[0.09,0.44],[0.02,0.47],[0.02,0.58]],24,Shaper.CHROME,Color("c79a3a"))
	s.path([Vector3(0,HIGH+1.5,-1.7),Vector3(0,HIGH+1.2,-1.68),Vector3(0.02,HIGH+0.95,-1.68)],0.012,6,Shaper.CLOTH,Color("d8d2c2"))
	s.ell(Vector3(0.02,HIGH+0.93,-1.68),Vector3(0.03,0.045,0.03),10,6,Shaper.CLOTH,Color("c4231c"))
	# 滑绳：吊臂、绳子、地上的垫子
	s.tube(Vector3(2.6,HIGH,0.62),Vector3(2.6,HIGH+2.3,0.62),0.05,0.05,10,Shaper.PAINT,Color("98221b"))
	s.tube(Vector3(2.6,HIGH+2.3,0.62),Vector3(ROPE.x-TOWER.x,HIGH+2.3,0),0.045,0.045,10,Shaper.PAINT,Color("98221b"),true)
	s.tube(Vector3(ROPE.x-TOWER.x,0.05,0),Vector3(ROPE.x-TOWER.x,HIGH+2.3,0),0.022,0.022,8,Shaper.CLOTH,Color("d8d2c2"))
	s.lathe(Vector3(ROPE.x-TOWER.x+0.2,0,0),[[0.95,0.0],[0.95,0.05],[0,0.07]],24,Shaper.CLOTH,Color("2c4a78"))
	s.pop()
	add_child(s.build("塔顶"))
	station._handle(station,TOWER+Vector3(0,0,2.95),Vector3(0.7,2.2,0.3),func() -> String: return "爬训练塔，爬到顶敲钟计时",_climb.bind(false))
	station._handle(station,TOWER+Vector3(0,HIGH+0.02,2.95),Vector3(0.7,1.15,0.3),func() -> String: return "顺梯子爬下去",_climb.bind(true))
	station._handle(station,TOWER+Vector3(0,HIGH+0.8,-1.7),Vector3(0.6,1.2,0.5),func() -> String: return "敲钟",_ring)
	station._handle(station,Vector3(ROPE.x,TOWER.y+HIGH,ROPE.y),Vector3(0.5,2.1,0.6),func() -> String: return "抱住绳子滑下去",func() -> void: station._grab(Vector2(ROPE.x+0.42,ROPE.y)))

func _climb(high: bool) -> void:
	var foot := TOWER+Vector3(0,0,3.42)
	if station.climb.start(foot,HIGH,0.0,Vector3.UP,TOWER+Vector3(0,HIGH+0.04,1.85),high): climbing = -1.0 if high else 0.0

func _ring() -> void:
	_bell.play()
	if climbing>0:
		record("tower",climbing)
		climbing = -1.0

func _lane() -> void:
	var s := Shaper.new(32)
	var y := TOWER.y
	for z: float in [LINE,TURN+1.2]: s.box(-24,y+0.012,z-0.05,-21,y+0.018,z+0.05,Shaper.PLAIN,Color("e8e4da"))
	for q in [[-20.6,LINE,"2f5573"],[LANE,TURN,"c4231c"]]:
		s.lathe(Vector3(q[0],y,q[1]),[[0.24,0],[0.22,0.05],[0.04,0.07]],18,Shaper.PLAIN,Color("33393d"))
		s.tube(Vector3(q[0],y,q[1]),Vector3(q[0],y+1.5,q[1]),0.03,0.03,10,Shaper.PAINT,Color("e8e4da"))
		s.tube(Vector3(q[0],y+0.95,q[1]),Vector3(q[0],y+1.4,q[1]),0.034,0.034,10,Shaper.PAINT,Color(q[2]))
		s.ell(Vector3(q[0],y+1.54,q[1]),Vector3(0.07,0.07,0.07),12,8,Shaper.GLOSS,Color(q[2]))
	s.col(LANE-0.05,y,TURN-0.05,LANE+0.05,y+1.5,TURN+0.05)
	add_child(s.build("跑道杆"))
	station._handle(station,Vector3(-20.6,y,LINE),Vector3(0.5,1.6,0.5),func() -> String: return "不跑了" if running>=0 else "折返跑：摸到那头的红杆再跑回来",_dash)

func _dash() -> void:
	if running>=0:
		running = -1.0
		return
	if station.player.baby: return
	running = 0.0
	turned = false
	_bell.play()
	station._say("跑！按住 Shift，摸到那头的红杆再跑回白线")

func _wall() -> void:
	var s := Shaper.new(33)
	s.box(1.84,1.15,-6.6,1.9,2.95,-3.4,Shaper.METAL,Color("a9adad"))
	s.box(1.83,1.2,-6.55,1.845,2.9,-3.45,Shaper.PAINT,Color("eef0ec"))
	s.box(1.78,1.12,-5.6,1.86,1.16,-4.4,Shaper.METAL,Color("a9adad"))
	for i in 3: s.tube(Vector3(1.81,1.18,-5.4+i*0.25),Vector3(1.81,1.18,-5.26+i*0.25),0.012,0.012,8,Shaper.PLAIN,[Color("c4231c"),Color("2456d8"),Color("23262b")][i],true)
	s.at(0,0,0)
	s.pop()
	add_child(s.build("成绩板"))
	_board = Label3D.new()
	_board.font = preload("res://资源/字体.tres")
	_board.font_size = 48
	_board.pixel_size = 0.0036
	_board.outline_size = 0
	_board.modulate = Color("23303a")
	_board.shaded = true
	_board.double_sided = false
	_board.line_spacing = 14
	_board.position = Vector3(1.825,2.05,-5.0)
	_board.rotation.y = -PI/2
	_board.visibility_range_end = 30
	add_child(_board)
	write()

func _log() -> Dictionary:
	if not station.player: return {}
	var d: Dictionary = station.player.life.data
	if not d.has("firehouse"): d.firehouse = {}
	return d.firehouse

func write() -> void:
	var d := _log()
	var lines := ["我的成绩"]
	for k in NAMES: lines.append("%s　%s"%[NAMES[k],"%.1f 秒"%d[k] if d.has(k) else "还没练过"])
	lines.append("扑火 %d 场　救援 %d 次"%[d.get("fires",0),d.get("rescues",0)])
	_board.text = "\n".join(lines)

func count(what: String) -> void:
	var d := _log()
	d[what] = int(d.get(what,0))+1
	write()

func record(what: String, time: float) -> void:
	var d := _log()
	var best: float = d.get(what,INF)
	if time<best: d[what] = time
	write()
	station._say("%s：%.1f 秒%s"%[NAMES[what],time,"，新纪录，写到车库的白板上了" if best<INF and time<best else "，记到车库的白板上了" if best==INF else "，最好是 %.1f 秒"%best])

func tick(dt: float, here: Vector3) -> void:
	if climbing>=0:
		climbing += dt
		if not station.climb.on and here.y<TOWER.y+HIGH-1: climbing = -1.0   # 半道下来了
	if running<0: return
	running += dt
	var p: Player = station.player
	if p.riding or p.flying or p.held or p.locked or absf(here.x-LANE)>5 or here.z<TURN-3 or here.z>LINE+6 or running>180:
		running = -1.0
		station._say("离开跑道了，这趟不算")
	elif not turned and Vector2(here.x-LANE,here.z-TURN).length()<1.3:
		turned = true
		_bell.play()
		station._say("摸到了，往回跑！")
	elif turned and here.z>=LINE:
		_bell.play()
		record("run",running)
		running = -1.0

func reset() -> void:
	climbing = -1.0
	running = -1.0
	if station: write()
