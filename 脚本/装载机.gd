extends DriveVehicle
## 石料场的装载机：真开，前轮转向。Q 举斗，C 落斗，按住 R 翻斗。斗贴着地扎进石堆就装上，举过车厢沿再翻才倒得进去。
## 车头朝 +X，坐在驾驶室当中。
const Tipper := preload("res://脚本/自卸车.gd")
const YELLOW := Color("e8b21f")
const DARK := Color("2b2e31")
const PIVOT := Vector3(0.75,1.55,0)        # 大臂根
const REACH := 2.75                        # 大臂多长
const LOW := -0.42                         # 斗贴地时大臂往下多少弧度
const HIGH := 0.72
const FULL := 7.5                          # 一斗几吨

var lift := 0.15                           # 0 贴地，1 举到顶
var tip := 0.0                             # 0 端平，1 翻到底
var load_t := 0.0
var allowed := Callable()                  # 不让开时返回为什么
var moved := Callable()                    # 斗动过、车动过，石料场.gd 接着管装和倒
var boulder := false                       # 斗里是块大石头
var _arm := Node3D.new()
var _bucket := Node3D.new()
var _heap := MeshInstance3D.new()
var _rock := MeshInstance3D.new()

static func make() -> CharacterBody3D:
	var c: CharacterBody3D = load("res://脚本/装载机.gd").new()
	c._build()
	return c

func _build() -> void:
	name = "装载机"
	model = "装载机"
	collision_layer = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	max_speed = 6.5
	back_speed = 4.5
	acceleration = 2.4
	braking = 8.0
	grip = 3.2
	chase = 3.2
	lamp_position = Vector3(1.0,2.6,0)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var box := BoxShape3D.new()
	box.size = Vector3(4.5,2.5,2.4)
	cs.shape = box
	cs.position = Vector3(-0.25,1.6,0)
	add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = load("res://资源/声音/engine.wav")
	sound.position = Vector3(-1.6,1.4,0)
	add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	add_child(frame)
	var s := Shaper.quick()
	s.box(-2.45,0.95,-0.85,-0.55,1.95,0.85,Shaper.CAR_PAINT,YELLOW)
	s.box(-2.5,0.6,-0.95,-2.2,1.35,0.95,Shaper.METAL,DARK)
	s.box(-2.3,1.95,-0.5,-1.0,2.0,0.5,Shaper.METAL,DARK)
	for k in 6: s.box(-2.46,1.1+k*0.12,-0.6,-2.44,1.15+k*0.12,0.6,Shaper.PLAIN,DARK)
	s.tube(Vector3(-1.3,1.95,0.55),Vector3(-1.3,2.7,0.55),0.06,0.06,10,Shaper.METAL,DARK,true)
	s.box(-0.6,0.75,-0.5,1.5,1.2,0.5,Shaper.METAL,YELLOW.darkened(0.15))
	for z: float in [-0.42,0.3]: s.box(0.55,1.1,z,0.95,1.75,z+0.12,Shaper.METAL,YELLOW)
	# 驾驶室：四根柱子、顶、地板、座椅
	s.box(-0.75,1.2,-0.75,0.55,1.3,0.75,Shaper.METAL,DARK)
	for x: float in [-0.72,0.46]:
		for z: float in [-0.74,0.66]: s.box(x,1.3,z,x+0.08,3.0,z+0.08,Shaper.METAL,DARK)
	s.box(-0.85,3.0,-0.85,0.7,3.1,0.85,Shaper.CAR_PAINT,YELLOW)
	s.box(-0.72,1.3,-0.74,0.54,1.75,-0.7,Shaper.CAR_PAINT,YELLOW)
	s.box(-0.72,1.3,0.7,0.54,1.75,0.74,Shaper.CAR_PAINT,YELLOW)
	s.box(-0.55,1.3,-0.25,-0.1,1.7,0.25,Shaper.CLOTH,DARK)
	s.box(-0.62,1.7,-0.25,-0.5,2.3,0.25,Shaper.CLOTH,DARK)
	s.tube(Vector3(0.45,1.3,0),Vector3(0.25,1.95,0),0.03,0.03,8,Shaper.METAL,DARK,true)
	s.ell(Vector3(-0.2,3.16,0),Vector3(0.1,0.09,0.1),10,6,Shaper.GLOSS,Color("ff9a2c"))
	for x: float in [1.5,-1.5]: s.tube(Vector3(x,0.72,-0.8),Vector3(x,0.72,0.8),0.14,0.14,10,Shaper.METAL,DARK,true)
	for z: float in [-1.36,0.82]: s.box(-2.15,1.5,z,-0.8,1.56,z+0.54,Shaper.METAL,DARK)
	# 防护顶架上的双工作灯
	for side: float in [-1,1]:
		var p := Vector3(0.67,3.04,side*0.62)
		s.tube(p-Vector3.RIGHT*0.11,p+Vector3.RIGHT*0.065,0.088,0.105,12,Shaper.METAL,DARK,true)
		s.tube(p+Vector3.RIGHT*0.065,p+Vector3.RIGHT*0.083,0.084,0.071,12,Shaper.CHROME,Color("b3bdc4"),true,Shaper.GLOSS,Color("fff2bf"))
	var body := MeshInstance3D.new()
	body.name = "车身"
	body.mesh = s.mesh()
	frame.add_child(body)
	s = Shaper.quick()
	s.tube(Vector3(0,0,-0.27),Vector3(0,0,0.27),0.72,0.72,24,Shaper.PLAIN,Color("222224"),true)
	s.tube(Vector3(0,0,-0.29),Vector3(0,0,0.29),0.36,0.36,16,Shaper.METAL,YELLOW,true)
	for k in 14: s.box(cos(k*TAU/14)*0.71-0.05,sin(k*TAU/14)*0.71-0.05,-0.26,cos(k*TAU/14)*0.71+0.05,sin(k*TAU/14)*0.71+0.05,0.26,Shaper.PLAIN,Color("1a1a1b"))
	for d: float in [-1,1]:
		var n := Vector3.BACK*d
		s.tube(n*0.29,n*0.304,0.295,0.28,24,Shaper.METAL,DARK,true)
		s.tube(n*0.30,n*0.365,0.155,0.125,16,Shaper.METAL,YELLOW,true)
		for j in 8:
			var p := n*0.302+Vector3(cos(j*PI/4),sin(j*PI/4),0)*0.215
			s.tube(p,p+n*0.034,0.032,0.032,6,Shaper.CHROME,Color("aeb4be"),true)
	var tyre := s.mesh()
	for i in 4:
		var hub := Node3D.new()
		hub.name = "转向%d"%i
		hub.position = Vector3(1.5 if i<2 else -1.5,0.72,0.98 if i%2 else -0.98)
		frame.add_child(hub)
		var w := MeshInstance3D.new()
		w.name = ["左前轮","右前轮","左后轮","右后轮"][i]
		w.mesh = tyre
		hub.add_child(w)
	# 大臂和斗
	_arm.position = PIVOT
	frame.add_child(_arm)
	s = Shaper.quick()
	for z: float in [-0.56,0.42]: s.box(-0.1,-0.13,z,REACH,0.13,z+0.14,Shaper.METAL,YELLOW)
	s.box(1.5,-0.09,-0.45,1.7,0.09,0.45,Shaper.METAL,YELLOW)
	for z: float in [-0.3,0.24]: s.tube(Vector3(0.1,0.24,z),Vector3(1.7,0.18,z),0.05,0.05,8,Shaper.CHROME,Color("c9ced0"),true)
	var arm := MeshInstance3D.new()
	arm.mesh = s.mesh()
	_arm.add_child(arm)
	_bucket.position = Vector3(REACH,0,0)
	_arm.add_child(_bucket)
	s = Shaper.quick()   # 斗口朝 +X，斗底在 y -0.42
	s.box(0,-0.42,-1.32,1.12,-0.36,1.32,Shaper.METAL,Color("8c8577"))
	s.box(-0.06,-0.42,-1.32,0,0.55,1.32,Shaper.METAL,YELLOW)
	for z: float in [-1.35,1.29]: s.hexa([Vector3(0,-0.42,z),Vector3(1.1,-0.42,z),Vector3(1.1,-0.42,z+0.06),Vector3(0,-0.42,z+0.06),Vector3(0,0.55,z),Vector3(0.45,0.4,z),Vector3(0.45,0.4,z+0.06),Vector3(0,0.55,z+0.06)],Shaper.METAL,YELLOW)
	for k in 7: s.box(1.1,-0.42,-1.26+k*0.4,1.28,-0.37,-1.16+k*0.4,Shaper.METAL,Color("d5d2c8"))
	var bucket := MeshInstance3D.new()
	bucket.mesh = s.mesh()
	_bucket.add_child(bucket)
	_heap.mesh = Tipper.mound(Vector2(0.55,1.24),0.95,[Color("a9a398"),Color("8f897e"),Color("bdb6a8")],9,12)
	_heap.position = Vector3(0.5,-0.36,0)
	_bucket.add_child(_heap)
	s = Shaper.quick()
	s.ell(Vector3(0.5,0.25,0),Vector3(0.75,0.62,0.95),9,5,Shaper.CONCRETE,Color("8f877b"))
	_rock.mesh = s.mesh()
	_rock.hide()
	_bucket.add_child(_rock)
	var eye_ := Marker3D.new()
	eye_.name = "眼睛"
	eye_.position = Vector3(-0.12,2.5,0)
	frame.add_child(eye_)
	_pose()

func prompt() -> String: return "开装载机"

func use() -> void:
	var why: String = allowed.call() if allowed.is_valid() else ""
	if why=="": super()
	else: (get_tree().get_first_node_in_group("玩家") as Player).notice.emit(why)

## 场里的车，不算玩家自己的
func _life_state() -> Dictionary: return {}
func apply_paint(_blue: bool) -> void: pass
func mount(p: Player, smooth := true) -> void:
	var own: String = p.life.data.car
	var had: bool = p.life.data.fleet.has(model)
	super(p,smooth)
	p.life.data.car = own
	if not had: p.life.data.fleet.erase(model)

func _turn_wheels() -> void:
	for i in 2: get_node("车架/转向%d"%i).rotation.y = steer

func drive(gas: float, turn: float, brake: bool, dt: float, boost := false) -> void:
	super(gas,turn,brake,dt,boost)
	fuel = 100
	condition = 100
	if rider:
		var up: float = rider._key(KEY_Q)-rider._key(KEY_C)
		lift = clampf(lift+up*dt*0.42,0,1)
		tip = move_toward(tip,1.0 if rider._key(KEY_R)>0 else 0.0,dt*1.5)
	_pose()
	if moved.is_valid(): moved.call(gas,dt)

func _pose() -> void:
	var a := lerpf(LOW,HIGH,lift)
	_arm.rotation.z = a
	_bucket.rotation.z = -a+lerpf(0.28*smoothstep(0.03,0.2,lift),-1.05,tip)   # 离了地就往后收一点，端着不洒
	_heap.visible = load_t>0.1 and not boulder
	_heap.scale = Vector3(1,clampf(load_t/FULL,0.12,1.1),1)
	_rock.visible = boulder

## 斗尖在哪，世界坐标
func lip() -> Vector3: return _bucket.to_global(Vector3(1.1,-0.4,0))
## 料从哪儿落下去
func mouth() -> Vector3: return _bucket.to_global(Vector3(0.9,-0.1,0))
func low() -> bool: return lift<0.12 and tip<0.15

func park(at: Transform3D) -> void:
	super(at)
	lift = 0.15
	tip = 0
	load_t = 0
	boulder = false
	_pose()
