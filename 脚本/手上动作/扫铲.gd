extends Node3D
## 手里的扫帚、铁锹、盐桶。扫帚按住 E（或左键）往前推，边走边扫，松手成堆；铁锹对着堆按 E 铲起来，到车斗跟前倒掉；盐桶按住撒。
## 不占准星：眼前有别的能按的先按别的（见 玩家.gd 的 spare）。人随时能放下。
## 地上的东西归 脚本/落物.gd 管，这里只管手。
const Sound := preload("res://脚本/东院生气.gd")
const Passer := preload("res://脚本/沿街居民.gd")
const FULL := 34           # 一锹最多铲几样
const FRONT := 1.12        # 扫帚头在脚前多远
const STROKE := 0.62       # 扫一下几秒
const ORANGE := Color("e8641c")

var player: Player
var litter                 # 落物.gd
var kind := ""             # ""、扫帚、铁锹、盐桶
var carried := []             # 锹上铲着的，每样是哪种
var strokes := 0           # 扫了多少下
var salted := Callable()   # 撒到哪儿，告诉干活的那边
var _on := false           # 正按着
var _phase := 0.0
var _lift := 0.0           # 锹抬起来几成
var _dig := 0.0            # 往前铲一下的动作
var _sprinkle := 0.0
var _parts := {}
var _heap := MeshInstance3D.new()
var _noise := AudioStreamPlayer3D.new()
static var _swish: AudioStreamWAV

func build() -> void:
	name = "扫铲"
	process_physics_priority = 6   # 人动完了再摆手里的东西
	for title in ["扫帚","铁锹","盐桶"]:
		var mi := MeshInstance3D.new()
		mi.name = title
		mi.mesh = model(title)
		add_child(mi)
		mi.hide()
		_parts[title] = mi
	add_child(_heap)
	_heap.hide()
	if not _swish: _swish = _rustle()
	_noise.stream = _swish
	_noise.unit_size = 3
	_noise.max_distance = 35
	_noise.volume_db = -9
	add_child(_noise)

static func _rustle() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var out := PackedFloat32Array()
	var low := 0.0
	var n := 7000
	for i in n:   # 沙——的一声，中间重两头轻
		var raw := rng.randf_range(-1,1)
		low = lerpf(low,raw,0.35)
		out.append((raw-low)*pow(sin(PI*i/n),1.6)*(0.7+0.3*sin(i*0.02)))
	return Sound._pack(out,16000,false)

## 头在原点，把往 +Y 伸，正面朝 -Z
static func model(title: String) -> Mesh:
	var s := Shaper.quick()
	match title:
		"扫帚":   # 竹枝扎的大扫帚
			s.tube(Vector3(0,0.34,0),Vector3(0,1.62,0),0.016,0.013,8,Shaper.WOOD,Color("b98f55"),true)
			for k in 3: s.tube(Vector3(0,0.42+k*0.07,0),Vector3(0,0.445+k*0.07,0),0.028-k*0.002,0.028-k*0.002,10,Shaper.PLAIN,Color("4f6b4a"),true)
			for i in 46:
				var a := i*2.399
				var r := sqrt((i+0.5)/46.0)
				var tip := Vector3(cos(a)*r*0.3,0.015+0.05*absf(sin(i*3.1)),sin(a)*r*0.1)
				s.tube(Vector3(cos(a)*r*0.02,0.52,sin(a)*r*0.02),tip.lerp(Vector3(0,0.4,0),0.25)+Vector3(0,0.03,0),0.005,0.004,4,Shaper.PLAIN,Color("9a7a43"))
				s.tube(tip.lerp(Vector3(0,0.4,0),0.25)+Vector3(0,0.03,0),tip,0.004,0.002,4,Shaper.PLAIN,Color("b59355") if i%3 else Color("7d6334"))
		"铁锹":
			s.tube(Vector3(0,0.3,0.02),Vector3(0,1.42,0.05),0.017,0.017,8,Shaper.WOOD,Color("a97b46"),true)
			s.tube(Vector3(-0.07,1.44,0.05),Vector3(0.07,1.44,0.05),0.015,0.015,8,Shaper.WOOD,Color("a97b46"),true)
			s.tube(Vector3(0,0.2,0.012),Vector3(0,0.42,0.022),0.024,0.02,10,Shaper.METAL,Color("5e6468"),true)
			for side: float in [-1,1]:   # 两边翘起来的平头锹
				s.quad(Vector3(0,0,0),Vector3(side*0.15,0,-0.03),Vector3(side*0.15,0.27,-0.05),Vector3(0,0.29,0),Vector3(-side*0.2,0,-1).normalized(),Shaper.METAL,Color("868d91"))
				s.quad(Vector3(side*0.15,0,-0.03),Vector3(0,0,0),Vector3(0,0.29,0),Vector3(side*0.15,0.27,-0.05),Vector3(side*0.2,0,1).normalized(),Shaper.METAL,Color("4d5357"))
		"盐桶":
			s.lathe(Vector3.ZERO,[[0,0.01],[0.11,0],[0.145,0.27],[0.152,0.28],[0.138,0.28],[0.13,0.22],[0,0.23]],20,Shaper.PLAIN,ORANGE)
			s.ell(Vector3(0,0.225,0),Vector3(0.125,0.03,0.125),14,5,Shaper.PLAIN,Color("f4f5f6"))
			s.path([Vector3(-0.145,0.26,0),Vector3(-0.1,0.42,0),Vector3(0,0.47,0),Vector3(0.1,0.42,0),Vector3(0.145,0.26,0)],0.006,6,Shaper.METAL,Color("70777b"))
	return s.mesh()

## 一堆落叶或一堆雪：底圆半径 0.5、高 0.5，底在原点。leaf 是叶片多大
static var _heaps := {}
static func heap_mesh(snow: bool, leaf: float) -> Mesh:
	var key := [snow,leaf]
	if _heaps.has(key): return _heaps[key]
	var s := Shaper.quick()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tones := ["dfe5ec","eef2f6","d3dbe4"] if snow else ["d99a2b","b9772a","c8862a","8f5a28","a86a2c","e0b04a"]
	s.lathe(Vector3.ZERO,[[0.47,0],[0.42,0.14],[0.3,0.3],[0.15,0.4],[0,0.43]],14,Shaper.PLAIN,Color(tones[0] if snow else "7d5128"))
	for i in 46 if snow else 230:
		var r := sqrt(rng.randf())
		var a := rng.randf()*TAU
		var at := Vector3(cos(a)*r*0.46,0.45*(1.0-r*r)+rng.randf_range(-0.01,0.03),sin(a)*r*0.46)
		var tone := Color(tones[rng.randi()%tones.size()]) if snow or i%19 else Color("eceae2")
		if snow:
			s.ell(at,Vector3.ONE*rng.randf_range(0.06,0.12),7,4,Shaper.PLAIN,tone)
			continue
		var n := (Vector3(at.x,0.35,at.z)+Vector3(rng.randf_range(-0.3,0.3),0,rng.randf_range(-0.3,0.3))).normalized()
		var u := n.cross(Vector3(cos(a*7),0.1,sin(a*7))).normalized()*leaf*rng.randf_range(0.7,1.2)
		var v := n.cross(u)*0.55
		s.quad(at-u,at-v,at+u,at+v,n,Shaper.PLAIN,tone)
		s.quad(at+v,at+u,at-v,at-u,-n,Shaper.PLAIN,tone.darkened(0.2))
	_heaps[key] = s.mesh()
	return _heaps[key]

func take(what: String) -> void:
	if kind=="铁锹" and what!="铁锹": empty_out()
	kind = what
	_on = false
	_phase = 0
	for t in _parts: _parts[t].visible = t==what
	if what!="": player.spare = self
	elif player and player.spare==self: player.spare = null

## 锹上的东西撒回地上
func empty_out() -> void:
	if carried.is_empty(): return
	litter.spill(front(0.9),carried)
	carried = []

## 路人从眼前过，不抢走手里的活
func over(d: Node3D) -> bool: return d is Passer

func prompt() -> String:
	match kind:
		"扫帚": return "按住扫　边走边推，松手成堆"
		"铁锹":
			if not carried.is_empty(): return "倒回地上　要装车就走到车斗跟前"
			return "铲起这一堆" if litter.heap(front(0.95))[1]>=1 else "跟前没东西可铲"
		"盐桶": return "按住撒盐　边走边撒"
	return ""

## 按下 E 那一下
func use() -> void:
	match kind:
		"扫帚","盐桶": _on = true
		"铁锹":
			if not carried.is_empty():
				empty_out()
				return
			var h: Array = litter.heap(front(0.95))
			if h[1]<1: return
			carried = litter.scoop(h[0],FULL)
			_dig = 1.0
			_noise.pitch_scale = 0.7
			_noise.play()

func pressing() -> bool:
	if player._key(KEY_E)>0: return true
	return player.preferences.get("mouse_use",true) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func ahead() -> Vector3: return Vector3(-sin(player.facing()),0,-cos(player.facing()))
## 脚前 far 米的地面
func front(far: float) -> Vector3: return player.global_position+ahead()*far

func _physics_process(dt: float) -> void:
	if not player or kind=="": return
	if player.riding or player.flying or player.held or player.locked:
		for t in _parts: _parts[t].hide()
		_heap.hide()
		_on = false
		return
	_parts[kind].show()
	var working := _on and pressing()
	if _on and not working:
		_on = false
		if kind=="扫帚": litter.pile(front(1.0))
	if working and kind=="扫帚":
		_phase += dt/STROKE
		if fposmod(_phase,1.0)<dt/STROKE:
			strokes += 1
			_noise.pitch_scale = randf_range(0.88,1.12)
			_noise.global_position = front(FRONT)
			_noise.play()
		if fposmod(_phase,1.0)<0.62: litter.sweep(player.global_position,ahead(),dt)
	elif working and kind=="盐桶":
		_sprinkle -= dt
		_phase += dt*2.2
		if _sprinkle<=0:
			_sprinkle = 0.12
			litter.salt(front(1.1))
			if salted.is_valid(): salted.call(front(1.1))
	_dig = move_toward(_dig,0,dt*2.4)
	_lift = move_toward(_lift,1.0 if carried and _dig<0.45 else 0.0,dt*3.2)
	_hold(working)

# 摆手里的家伙：头落在脚前的地上，把靠在手边。第一人称也露出两只手
func _hold(working: bool) -> void:
	var fore := ahead()
	var right := fore.cross(Vector3.UP)
	var feet := player.global_position
	var from := player.eye()
	var third: bool = player.third_person and player._boom>0.65
	var head: Vector3
	var top: Vector3
	match kind:
		"扫帚":
			var k := fposmod(_phase,1.0) if working else 0.1
			var push := smoothstep(0,0.62,k)*(1.0-smoothstep(0.62,1.0,k))
			var side := sin(_phase*PI)*0.22 if working else 0.12
			head = feet+fore*((0.86 if third else 1.2)+push*0.42)+right*(side if third else side-0.2)+Vector3.UP*(0.02+0.09*smoothstep(0.62,0.8,k)*(1.0-smoothstep(0.85,1.0,k)))
			top = from+fore*(0.12+push*0.12)+right*0.3-Vector3.UP*0.38 if third else from+fore*(0.36+push*0.08)+right*0.44-Vector3.UP*0.32
		"铁锹":
			head = feet+fore*((0.92 if third else 1.15)+0.3*sin(_dig*PI))+right*0.08+Vector3.UP*lerpf(0.04,0.62,_lift)
			top = from+fore*0.02+right*0.34-Vector3.UP*lerpf(0.55,0.62,_lift) if third else from+fore*0.3+right*0.46-Vector3.UP*lerpf(0.4,0.46,_lift)
		"盐桶":
			head = from+fore*(0.42 if third else 0.52)-right*0.24-Vector3.UP*(0.95 if third else 0.86)
			top = head+Vector3.UP
	var up := (top-head).normalized()
	var face := -fore.slide(up).normalized()   # 模型的 +Z 朝着人
	_parts[kind].global_transform = Transform3D(Basis(up.cross(face),up,face),head)
	_heap.visible = not carried.is_empty()
	if _heap.visible:
		var fat := lerpf(0.2,0.4,minf(1,carried.size()/float(FULL)))
		_heap.mesh = heap_mesh(carried.count(3)*2>carried.size(),0.12)
		_heap.global_transform = Transform3D(Basis(right*fat,Vector3.UP*fat*0.7,-fore*fat),head+up*0.12-Vector3.UP*0.02)
	var a: Node3D = player._avatar
	if player.baby: return
	if not third:
		a.visible = true
		a.pose(player.facing(),0,0,false,false,false,false,true)
		a.transform = player.cam.transform.translated_local(Vector3(0.0 if kind=="盐桶" else 0.3,-1.47,0))   # 身子偏右些，别拿胳膊挡住脚前的地
	elif not a.visible: return
	var into := a.global_transform.affine_inverse()
	if kind=="盐桶":
		a.reach(0,into*(head+Vector3.UP*0.46))
		var toss := sin(_phase*PI) if working else 0.0
		a.reach(1,into*(from+fore*(0.4+0.16*toss)+right*(0.16+0.12*toss)-Vector3.UP*0.62))
		return
	var long := head.distance_to(top)
	a.reach(1,into*(head+up*(long*0.97)))
	var shoulder: Vector3 = a.global_transform*(a.body.transform*Vector3(-a.shoulder,1.28,0))
	for k in [0.7,0.76,0.82,0.88]:   # 左手往下握，够不着就往上挪
		var grip: Vector3 = head+up*(long*k)
		a.reach(0,into*grip)
		if grip.distance_to(shoulder)<0.58*a.global_basis.get_scale().y: break
