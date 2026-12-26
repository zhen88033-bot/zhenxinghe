extends Node3D
## 幼儿园里会动的：两架秋千、跷跷板、三只摇摇乐、转椅、兔子、风车、蝴蝶，还有能浇的菜。
## 全都自己走过去玩：坐上秋千按 W 顺着劲儿荡，跷跷板到底了蹬一下，转椅越推越快。视线随便转，想下来随时按 E。
## 小朋友也坐同样的座位（见 幼儿园日常.gd、人生幼儿园.gd），坐着人的位子轮不到你。坐标和 幼儿园造型.gd 一致。
const Art := preload("res://脚本/幼儿园造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const ROPE := 2.03
const CHUTE := Vector3(24.1,1.56,9)
const BOTTOM := Vector3(20.6,0.2,9)

class Seat:
	var kind := ""
	var holder: Node3D       # 跟着谁动
	var at: Transform3D      # 座面，-Z 朝前
	var step: Vector3        # 上下的地方，园子坐标
	var guest: Node3D        # 坐着的小朋友
	var seen := 0.0          # 小朋友最近一次坐着是什么时候，走了就空出来
	var spot: StaticBody3D
	func frame() -> Transform3D: return holder.global_transform*at

var garden                   # 幼儿园.gd
var player: Player
var seats: Array[Seat] = []
var mine: Seat               # 玩家坐着的
var friend := Callable()     # 玩家坐上跷跷板，喊个小朋友来坐另一头
var clock := 0.0
var _swings := []            # [轴, 角度, 角速度]
var _board: Node3D
var _tilt := 0.24
var _tip := 0.0
var _rest := 0.0
var _riders := []            # [身子, 角度, 角速度]
var _wheel: Node3D
var _turn := 0.0
var _slide := -1.0
var _slide_spot: StaticBody3D
var _rabbits := []           # [身子, 从哪, 到哪, 蹦到几成, 歇多久]
var _rotors: Array[Node3D] = []
var _flies := []
var _crops: Array[Node3D] = []
var _can: Node3D
var _drops: CPUParticles3D
var _pour := -1.0
var _bed := 0
var _since := 0.0
var _where := Vector3.ZERO
static var _shapes := {}     # 配色 + 名字 -> 网格

func setup(owner_garden) -> void:
	garden = owner_garden
	name = "玩具"
	player = garden.city.travel.player if garden.city.travel else null
	var p: Array = garden.paint().p
	for i in 2:
		var x := 6.55+i*1.9
		var pivot := _node(Vector3(x,2.51,21))
		_part(pivot,"秋千%d"%i,func(s: Shaper) -> void:
			for k: float in [-0.24,0.24]:
				s.tube(Vector3(k,0,0),Vector3(k,-ROPE,0),0.012,0.012,6,Shaper.CHROME,Art.STEEL)
				s.tube(Vector3(k,-0.95,0),Vector3(k,-1.35,0),0.022,0.022,8,Shaper.GLOSS,p[2])
				s.tube(Vector3(k,-0.05,0),Vector3(k,0.05,0),0.035,0.035,10,Shaper.METAL,Art.DARK,true)
			for j in 5:
				var a := (j-2)*0.24
				s.box(-0.27,-ROPE-0.03+0.05*(1-cos(a*1.6)),(j-2)*0.072-0.036,0.27,-ROPE+0.05*(1-cos(a*1.6)),(j-2)*0.072+0.036,Shaper.GLOSS,p[i]))
		_swings.append([pivot,0.0,0.0])
		_seat("秋千",pivot,Transform3D(Basis.IDENTITY,Vector3(0,-ROPE,0)),Vector3(x,0.08,18.9 if i else 23.2),"坐上秋千")
	_board = _node(Vector3(14.4,0.56,19))
	_part(_board,"跷跷板",func(s: Shaper) -> void:
		s.box(-1.65,-0.04,-0.13,1.65,0.03,0.13,Shaper.GLOSS,p[1])
		for k: float in [-1.0,1.0]:
			s.box(k*1.35-0.2,0.03,-0.17,k*1.35+0.2,0.07,0.17,Shaper.GLOSS,p[0] if k<0 else p[3])
			s.tube(Vector3(k*0.98,0.03,0),Vector3(k*0.98,0.33,0),0.02,0.02,8,Shaper.CHROME,Art.STEEL)
			s.tube(Vector3(k*0.98,0.33,-0.2),Vector3(k*0.98,0.33,0.2),0.022,0.022,8,Shaper.GLOSS,Art.DARK,true))
	for k: float in [-1.0,1.0]:
		_seat("跷跷板",_board,Transform3D(Basis(Vector3.UP,PI/2 if k>0 else -PI/2),Vector3(k*1.35,0.07,0)),Vector3(14.4+k*2.05,0.08,19.5),"坐上跷跷板")
	for i in 3: _rider(i,p)
	_wheel = _node(Vector3(20.4,0.06,20.8))
	_part(_wheel,"转椅",func(s: Shaper) -> void:
		s.tube(Vector3.ZERO,Vector3(0,0.12,0),0.3,0.3,16,Shaper.METAL,Art.DARK)
		s.tube(Vector3(0,0.12,0),Vector3(0,0.17,0),1.4,1.4,36,Shaper.GLOSS,p[3],true)
		for i in 8: Art.ring(s,Vector3(0,0.174,0),Vector3.UP,0.25,1.36,i*TAU/8,(i+1)*TAU/8,p[i%4],Shaper.GLOSS,5)
		s.tube(Vector3(0,0.17,0),Vector3(0,0.95,0),0.05,0.05,12,Shaper.CHROME,Art.STEEL)
		s.lathe(Vector3(0,0.9,0),[[0.05,0.0],[0.3,0.03],[0.3,0.07],[0.0,0.1]],20,Shaper.GLOSS,p[1])
		for i in 4:
			s.at(0,0,0,i*TAU/4)
			s.box(-0.24,0.42,0.68,0.24,0.47,1.02,Shaper.GLOSS,p[i])
			for k: float in [-0.2,0.2]:
				s.tube(Vector3(k,0.17,0.86),Vector3(k,0.42,0.86),0.022,0.022,8,Shaper.CHROME,Art.STEEL)
				s.tube(Vector3(k,0.45,1.02),Vector3(k,0.82,1.1),0.02,0.02,8,Shaper.CHROME,Art.STEEL)
			s.box(-0.24,0.66,1.07,0.24,0.84,1.1,Shaper.GLOSS,p[i])
			s.pop())
	for i in 4:
		var turn := Basis(Vector3.UP,i*TAU/4)
		_seat("转椅",_wheel,Transform3D(turn,turn*Vector3(0,0.47,0.85)),Vector3(20.4,0.08,20.8)+Basis(Vector3.UP,i*TAU/4+0.4)*Vector3(0,0,2.0),"坐上转椅")
	_slide_spot = Spot.make(self,Vector3(24.5,1.5,9),Vector3(0.9,0.9,1.1),"坐上滑道滑下去",slide)
	_rabbit_pen(p)
	_spin(p)
	_veg(p)

func _node(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	return n

func _part(parent: Node3D, key: String, draw: Callable, far := 90.0) -> MeshInstance3D:
	var id := key+str(garden.theme)
	if not _shapes.has(id):
		var s := Shaper.quick(absi(hash(key)))
		draw.call(s)
		_shapes[id] = s.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _shapes[id]
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi

func _seat(kind: String, holder: Node3D, at: Transform3D, step: Vector3, words: String) -> void:
	var q := Seat.new()
	q.kind = kind
	q.holder = holder
	q.at = at
	q.step = step
	q.spot = Spot.make(holder,at.origin-Vector3.UP*0.1,Vector3(0.5,0.75,0.5),words,board.bind(q))
	q.spot.words = func() -> String: return "" if mine else "有小朋友坐着" if q.guest else words+" · W 使劲"
	seats.append(q)

## 小鸭、小马、小恐龙
func _rider(i: int, p: Array) -> void:
	var body := _node(Vector3(12.8+i*1.8,0.09,23.8))
	_part(body,"摇摇乐%d"%i,func(s: Shaper) -> void:
		var c: Color = [p[1],p[0],p[2]][i]
		var last := Vector3(0.1,0,0)
		for j in 40:   # 大弹簧
			var a := (j+1)*TAU*4.0/40
			var q := Vector3(cos(a)*0.1,(j+1)*0.0085,sin(a)*0.1)
			s.tube(last,q,0.018,0.018,6,Shaper.METAL,Art.DARK)
			last = q
		s.ell(Vector3(0,0.5,0.02),Vector3(0.16,0.17,0.42),18,12,Shaper.GLOSS,c)
		s.box(-0.14,0.62,-0.06,0.14,0.66,0.26,Shaper.GLOSS,Art.WHITE)
		s.ell(Vector3(0,0.84,-0.4),Vector3(0.14,0.15,0.16),16,10,Shaper.GLOSS,c)
		s.tube(Vector3(0,0.55,-0.3),Vector3(0,0.8,-0.38),0.11,0.09,12,Shaper.GLOSS,c)
		s.tube(Vector3(-0.24,0.78,-0.28),Vector3(0.24,0.78,-0.28),0.018,0.018,8,Shaper.GLOSS,Art.DARK,true)
		for k: float in [-1.0,1.0]:
			s.ell(Vector3(k*0.11,0.89,-0.49),Vector3(0.022,0.03,0.022),8,6,Shaper.GLOSS,Color("201d1c"))
			s.box(minf(k*0.14,k*0.28),0.3,-0.06,maxf(k*0.14,k*0.28),0.33,0.08,Shaper.GLOSS,Art.DARK)
			match i:
				0: s.ell(Vector3(k*0.17,0.52,0.08),Vector3(0.04,0.11,0.2),12,8,Shaper.GLOSS,c.darkened(0.12))
				1: s.ell(Vector3(k*0.07,1.02,-0.36),Vector3(0.03,0.07,0.03),8,6,Shaper.GLOSS,c)
				2: for e in 4: s.ell(Vector3(0,0.66+0.05*e if e<2 else 0.93+0.03*(e-2),0.3-e*0.2),Vector3(0.02,0.07,0.06),8,6,Shaper.GLOSS,p[1])
		if i==0: s.ell(Vector3(0,0.81,-0.57),Vector3(0.09,0.025,0.09),12,6,Shaper.GLOSS,Color("e2762c"))
		else: s.ell(Vector3(0,0.79,-0.53),Vector3(0.09,0.08,0.1),12,8,Shaper.GLOSS,c.lightened(0.25)))
	_riders.append([body,0.0,0.0])
	_seat("摇摇乐",body,Transform3D(Basis.IDENTITY,Vector3(0,0.66,0.1)),Vector3(12.8+i*1.8,0.08,22.7),["坐上小鸭","坐上小马","坐上小恐龙"][i])

func _rabbit_pen(p: Array) -> void:
	for i in 2:
		var body := _node(Art.HUTCH+Vector3(-0.6+i*0.7,0.1,-0.5+i*0.9))
		var c := Color("efe9df") if i==0 else Color("a98a6c")
		_part(body,"兔子%d"%i,func(s: Shaper) -> void:
			s.ell(Vector3(0,0.12,0.04),Vector3(0.085,0.105,0.14),14,10,Shaper.WOOL,c)
			s.ell(Vector3(0,0.2,-0.11),Vector3(0.06,0.062,0.075),12,9,Shaper.WOOL,c)
			s.ell(Vector3(0,0.12,0.18),Vector3.ONE*0.04,8,6,Shaper.WOOL,Art.WHITE)
			s.ell(Vector3(0,0.19,-0.183),Vector3(0.012,0.009,0.008),6,5,Shaper.PLAIN,Color("d98a8a"))
			for k: float in [-1.0,1.0]:
				s.tube(Vector3(k*0.025,0.24,-0.09),Vector3(k*0.045,0.37,-0.05),0.018,0.012,8,Shaper.WOOL,c,true)
				s.ell(Vector3(k*0.05,0.215,-0.14),Vector3(0.009,0.012,0.01),7,5,Shaper.GLOSS,Color("231815"))
				s.ell(Vector3(k*0.055,0.03,-0.07),Vector3(0.026,0.03,0.045),8,6,Shaper.WOOL,c)
				s.ell(Vector3(k*0.07,0.03,0.09),Vector3(0.03,0.032,0.07),8,6,Shaper.WOOL,c),35)
		_rabbits.append([body,body.position,body.position,1.0,1.0+i])
		Spot.make(body,Vector3.ZERO,Vector3(0.4,0.42,0.45),"摸摸小兔子",_pet.bind(i))
	_part(_node(Art.HUTCH+Vector3(-1.1,0.1,0.8)),"食盆",func(s: Shaper) -> void:
		s.lathe(Vector3.ZERO,[[0.08,0.0],[0.13,0.05],[0.12,0.05],[0.07,0.02],[0.0,0.02]],14,Shaper.GLOSS,p[3])
		for i in 5: s.leaf(Vector3(0,0.03,0),Vector3(cos(i*2.4),0.6,sin(i*2.4)),0.12,0.05,Art.LEAFY,0.0,1),35)

func _spin(p: Array) -> void:
	for i in Art.PINWHEELS.size():
		var at: Vector3 = Art.PINWHEELS[i]
		_part(_node(at),"风车杆",func(s: Shaper) -> void: s.tube(Vector3(0,0.05,0),Vector3(0,1.0,0),0.014,0.012,8,Shaper.PAINT,Art.WHITE),60)
		var rotor := _node(at+Vector3(0,1.0,-0.04))
		_part(rotor,"风车%d"%(i%4),func(s: Shaper) -> void:
			for k in 6:
				s.push(Transform3D(Basis(Vector3.BACK,k*TAU/6),Vector3.ZERO))
				var c: Color = p[(i+k)%4]
				for v: Vector3 in [Vector3.ZERO,Vector3(0.25,0.03,0),Vector3(0.17,0.16,-0.06)]: s.v(v,Vector3(0.1,-0.35,-1).normalized(),c,Shaper.CLOTH)
				for v: Vector3 in [Vector3.ZERO,Vector3(0.17,0.16,-0.06),Vector3(0.07,0.12,-0.02)]: s.v(v,Vector3(-0.2,0.3,-1).normalized(),c.lightened(0.18),Shaper.CLOTH)
				s.pop()
			s.ell(Vector3(0,0,-0.03),Vector3.ONE*0.025,8,6,Shaper.GLOSS,Color("e8c04a")),60)
		_rotors.append(rotor)
	for i in 5:   # 蝴蝶，两片翅膀
		var body := _node(Vector3(28+i,0.9,23))
		var wings := []
		for k: float in [-1.0,1.0]:
			var wing := Node3D.new()
			body.add_child(wing)
			_part(wing,"翅膀%d%d"%[i%3,int(k)],func(s: Shaper) -> void:
				var c := Color(["f2e6b8","e89a4a","8fb4dc"][i%3])
				s.quad(Vector3(0,0,-0.02),Vector3(k*0.06,0,-0.06),Vector3(k*0.075,0,0.0),Vector3(0,0,0.02),Vector3.UP,Shaper.CLOTH,c)
				s.quad(Vector3(0,0,0.0),Vector3(k*0.05,0,0.01),Vector3(k*0.045,0,0.055),Vector3(0,0,0.03),Vector3.UP,Shaper.CLOTH,c.darkened(0.15)),30)
			wings.append(wing)
		_flies.append([body,wings])

## 三畦小苗。提起壶浇一浇，苗当场挺起来一点
func _veg(p: Array) -> void:
	for i in 3:
		var c: Vector3 = Art.BEDS[i]
		var crop := _node(Vector3(c.x,0.36,c.z))
		_part(crop,"小苗%d"%i,func(s: Shaper) -> void:
			for j in 5:
				for k: float in [-0.5,0.02,0.52]: 
					for e in 4: s.leaf(Vector3(k,0.02,-1.25+j*0.62),Vector3(cos(e*1.7+j),0.9,sin(e*1.7+j)),0.12,0.05,s.vary(Art.LEAFY.lightened(0.12),0.2),0.15,1),45)
		_crops.append(crop)
		Spot.make(self,Vector3(c.x,0.12,c.z),Vector3(1.5,0.75,3.8),["给白菜浇水","给西红柿浇水","给小葱浇水"][i],water.bind(i))
	_can = _node(Vector3(25.5,0.1,21.8))
	_part(_can,"水壶",func(s: Shaper) -> void:
		s.lathe(Vector3.ZERO,[[0.0,0.0],[0.11,0.0],[0.12,0.2],[0.09,0.22]],16,Shaper.GLOSS,p[3])
		s.tube(Vector3(0,0.05,-0.1),Vector3(0,0.25,-0.33),0.022,0.018,8,Shaper.GLOSS,p[3])
		s.tube(Vector3(0,0.24,-0.32),Vector3(0,0.28,-0.37),0.02,0.055,12,Shaper.GLOSS,p[1],true)
		s.path([Vector3(0,0.2,0.1),Vector3(0,0.32,0.14),Vector3(0,0.33,0.02),Vector3(0,0.22,-0.05)],0.014,8,Shaper.GLOSS,p[1]),45)
	_drops = CPUParticles3D.new()
	_drops.emitting = false
	_drops.amount = 60
	_drops.lifetime = 0.5
	_drops.direction = Vector3(0,-0.2,-1)
	_drops.spread = 14
	_drops.initial_velocity_min = 1.0
	_drops.initial_velocity_max = 1.5
	_drops.gravity = Vector3(0,-7,0)
	var drop := SphereMesh.new()
	drop.radius = 0.008
	drop.height = 0.03
	drop.radial_segments = 5
	drop.rings = 3
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.7,0.85,0.95,0.7)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.1
	drop.material = wet
	_drops.mesh = drop
	_drops.position = Vector3(0,0.27,-0.37)
	_can.add_child(_drops)

func say(words: String) -> void:
	garden.city.travel.notice.emit(words)

func _pet(i: int) -> void:
	var r: Array = _rabbits[i]
	if r[3]<1.0: return
	r[4] = 3.0   # 眯着眼让你摸一会儿
	r[0].set_meta("摸",1.6)
	say(["小白兔竖起耳朵，在你手心里蹭了蹭","小灰兔眯起眼，乖乖让你摸"][i])

func water(i: int) -> void:
	if _pour>=0.0: return
	_bed = i
	_pour = 0.0
	_drops.emitting = true

func _pouring(dt: float) -> void:
	if _pour<0.0: return
	_pour += dt
	var c: Vector3 = Art.BEDS[_bed]
	var side := -1.0
	if player: side = signf(garden.to_local(player.global_position).x-c.x)
	if side==0.0: side = -1.0
	var u := clampf(_pour/2.4,0,1)
	_can.position = Vector3(c.x+side*0.62,0.95+0.03*sin(_pour*6),c.z+lerpf(-1.4,1.4,u))
	if _pour >= .2 and _pour - dt < .2: Foley.play(_can, Foley.WATER, -10.0, .9)
	_can.rotation = Vector3(-0.75*smoothstep(0,0.12,u)*smoothstep(1,0.9,u),side*PI/2,0)
	if _pour>2.4:
		_pour = -1.0
		_drops.emitting = false
		_can.position = Vector3(25.5,0.1,21.8)
		_can.rotation = Vector3.ZERO
		var crop := _crops[_bed]
		var tall := minf(crop.scale.y+0.22,1.9)
		create_tween().tween_property(crop,"scale",Vector3(minf(1.15,0.9+tall*0.13),tall,minf(1.0,0.9+tall*0.06)),1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		say(["小白菜喝饱了水，叶子挺起来了","西红柿苗又蹿高了一截","小葱绿油油的"][_bed])

# ───────── 坐上去 ─────────
## 空着的座位，kinds 不给就都算
func free_seat(kinds := []) -> Seat:
	var open: Array = seats.filter(func(q: Seat) -> bool: return q!=mine and not q.guest and (kinds.is_empty() or q.kind in kinds))
	return open.pick_random() if open else null

## 小朋友坐在上面，每帧叫一次；不叫了座位自己空出来
func put(a: Node3D, q: Seat) -> bool:
	if q==mine or q.guest and q.guest!=a: return false
	q.guest = a
	q.seen = clock
	var f := q.frame()
	a.sit(0.0,0.05)
	a.global_transform = f.orthonormalized()*Transform3D(Basis.from_scale(Vector3.ONE*a.scale.x),Vector3(0,-0.78*a.scale.x,0.04))
	return true

func board(q: Seat) -> void:
	if not player or player.locked or player.held or player.riding or player.flying or q.guest: return
	mine = q
	_since = 0.0
	player.held = true
	player.velocity = Vector3.ZERO
	player.glide = player.eye()-_eye()
	var turn: Vector3 = q.frame().basis.get_euler()
	player.look_to(turn.y,0)
	_where = garden.to_local(player.global_position)
	say({"秋千":"顺着劲儿按 W 荡高，按 S 慢下来，E 跳下来","跷跷板":"落到底了按 W 蹬一下，E 下来","摇摇乐":"按 W、S 前后摇，E 下来","转椅":"按住 W 越转越快，E 下来"}[q.kind])
	if q.kind=="跷跷板" and friend.is_valid():
		var other := seats[2] if q==seats[3] else seats[3]
		if not other.guest: friend.call(other)

func _eye() -> Vector3:
	var f := mine.frame()
	return f.origin+Vector3.UP*player._cam_y*0.47

func leave() -> void:
	if not mine: return
	var to: Vector3 = garden.to_global(mine.step+Vector3.UP*0.05)
	var from := player.eye()
	_drop()
	player.global_position = to
	player._slip = from-player.eye()

func _drop() -> void:
	mine = null
	_slide = -1.0
	player.held = false
	player.glide = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.hint.emit("")

func slide() -> void:
	if not player or player.locked or player.held or player.riding or player.flying: return
	_slide = 0.0
	player.held = true
	player.glide = Vector3.ZERO
	player.look_to(garden.global_rotation.y+PI/2,-0.25)

func _unhandled_key_input(e: InputEvent) -> void:
	if not mine or not e.pressed or e.echo or get_tree().paused or player.locked: return
	if player.secondary_keys.get(e.physical_keycode,e.physical_keycode)!=KEY_E or _since<0.3: return
	leave()
	get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if player and (mine or _slide>=0.0): _drop()

func _physics_process(dt: float) -> void:
	if not player: return
	if mine:
		_since += dt
		if player.locked or player.flying or not player.held or garden.to_local(player.global_position).distance_to(_where)>4.0:
			_drop()
			return
		var before := mine.frame().basis.get_euler().y
		_move(dt)
		var turn := angle_difference(before,mine.frame().basis.get_euler().y) if mine.kind=="转椅" else 0.0
		player.carried(_eye(),turn,dt)
		player.hint.emit("E  下来")
		_where = garden.to_local(player.global_position)
		var body: Node3D = player._avatar
		if player.third_person and not player.baby and player._boom>0.65:
			body.show()
			body.sit(0)
			var k: float = body.global_basis.get_scale().x
			body.global_transform = mine.frame().orthonormalized()*Transform3D(Basis.from_scale(Vector3.ONE*k),Vector3(0,-0.78*k,0.04))
		return
	if _slide>=0.0:
		_slide += dt
		var u := clampf(_slide/1.3,0,1)
		var feet := CHUTE.lerp(BOTTOM,u*u)
		player.carried(garden.to_global(feet+Vector3.UP*player._cam_y*0.5),0.0,dt)
		if u>=1.0:
			_drop()
			player.global_position = garden.to_global(BOTTOM+Vector3(-0.5,0,0))
	_move(dt)

func _push() -> float: return player._key(KEY_W)+player._key(KEY_UP)-player._key(KEY_S)-player._key(KEY_DOWN)

func _move(dt: float) -> void:
	clock += dt
	for q in seats: if q.guest and (not is_instance_valid(q.guest) or clock-q.seen>0.25): q.guest = null
	var wind: float = garden.wind()
	for i in 2:   # 秋千：单摆，坐着的人顺着方向加一把劲
		var w: Array = _swings[i]
		var q := seats[i]
		var push := 0.0
		if q==mine: push = clampf(_push(),-1,1)
		elif q.guest: push = 1.0 if absf(w[1])+absf(w[2])*0.45<0.5 else 0.0
		w[2] += -9.8/ROPE*sin(w[1])*dt
		if push>0.0: w[2] += dt*1.05*(signf(w[2]) if absf(w[2])>0.02 else 1.0)*(1.0 if absf(w[1])+absf(w[2])*0.45<1.0 else 0.0)
		elif push<0.0: w[2] *= exp(-dt*2.2)
		if not q.guest and q!=mine: w[2] += dt*0.05*wind*sin(clock*1.1+i)
		w[2] *= exp(-dt*(0.10 if push>0.0 else 0.16))
		w[1] += w[2]*dt
		w[0].rotation.x = -w[1]
	# 跷跷板：重的一头落下去，落到底的蹬一下就换过来。_tilt 为正是 -x 那头低
	var left := seats[2]
	var right := seats[3]
	var weigh := (1.0 if left.guest or left==mine else 0.0)-(1.0 if right.guest or right==mine else 0.0)
	if weigh==0.0: weigh = 0.35*(signf(_tilt) if left.guest or left==mine else 1.0)   # 两头一样重就停在哪头低歪向哪头，不会悬在半空
	_tip += weigh*1.6*dt
	_tip *= exp(-dt*0.7)
	_tilt += _tip*dt
	if absf(_tilt)>=0.24:
		if absf(_tip)>0.05 and signf(_tip)==signf(_tilt): _tip *= -0.18
		_tilt = clampf(_tilt,-0.24,0.24)
		var low := left if _tilt>0 else right
		_rest += dt
		if low==mine and _push()>0.0 or low.guest and _rest>0.45 and (right.guest or right==mine) and (left.guest or left==mine):
			_tip = -signf(_tilt)*(1.0 if low.guest else 1.15)
			_rest = 0.0
	_board.rotation.z = _tilt
	for i in 3:
		var w: Array = _riders[i]
		var q := seats[4+i]
		var push := 0.0
		if q==mine: push = clampf(_push(),-1,1)*7.0
		elif q.guest: push = 5.0*sin(clock*5.2+i)
		w[2] += (-34.0*w[1]-1.9*w[2]+push)*dt
		w[1] += w[2]*dt
		w[0].rotation.x = -w[1]
	var riding := seats.slice(7).any(func(q: Seat) -> bool: return q.guest!=null)
	if mine and mine.kind=="转椅": _turn += clampf(_push(),-1,1)*1.1*dt
	elif riding: _turn = move_toward(_turn,0.9,dt*0.35)
	_turn = clampf(_turn*exp(-dt*0.16),0.0,2.6)
	_wheel.rotation.y += _turn*dt
	_pouring(dt)

func _process(dt: float) -> void:
	var wind: float = garden.wind()
	for i in _rotors.size(): _rotors[i].rotation.z += dt*(2.0+wind*3.5)*(1.0+0.6*sin(clock*0.7+i*1.3))
	for i in 2:
		var r: Array = _rabbits[i]
		var body: Node3D = r[0]
		var patted: float = body.get_meta("摸",0.0)
		body.set_meta("摸",maxf(0,patted-dt))
		body.scale = Vector3(1,1.0-0.12*sin(minf(patted,1.0)*PI),1)*(1.0+0.012*sin(clock*5+i))
		if r[3]<1.0:
			r[3] = minf(1.0,r[3]+dt*2.6)
			body.position = (r[1] as Vector3).lerp(r[2],r[3])+Vector3.UP*0.13*sin(r[3]*PI)
			continue
		r[4] -= dt
		if r[4]>0.0: continue
		r[4] = randf_range(0.5,3.0)
		r[1] = body.position
		var to := body.position+Vector3.RIGHT.rotated(Vector3.UP,randf()*TAU)*randf_range(0.2,0.45)
		to.x = clampf(to.x,Art.HUTCH.x-1.3,Art.HUTCH.x+0.3)
		to.z = clampf(to.z,Art.HUTCH.z-1.0,Art.HUTCH.z+1.0)
		r[2] = to
		r[3] = 0.0
		var d: Vector3 = to-r[1]
		if d.length()>0.02: body.rotation.y = atan2(-d.x,-d.z)
	var out: bool = garden.fine_day()
	for i in _flies.size():
		var body: Node3D = _flies[i][0]
		body.visible = out
		if not out: continue
		var u := clock*0.35+i*2.1
		var next := Vector3(29.6+3.6*sin(u*1.3+i),0.95+0.35*sin(u*3.1+i),22.8+2.3*sin(u*0.9+i*0.7))
		var d := next-body.position
		if d.length()>0.001: body.rotation.y = atan2(-d.x,-d.z)
		body.position = next
		for k in 2: _flies[i][1][k].rotation.z = (1.0 if k else -1.0)*(0.2+0.9*absf(sin(clock*13+i)))
