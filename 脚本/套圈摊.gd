extends Node3D
## 套圈：在摊前买五个圈，对准了一个一个往外扔。圈是真的飞出去的，落在奖品上才算。摊子原点在柜台前沿的地面，圈往 -Z 扔。
const Spot := preload("res://脚本/人生互动.gd")
const Ride := preload("res://脚本/游乐设施.gd")
const TOP := 0.16
const PRICE := 5
const RING := 0.17
const PRIZES := ["小羊玩偶","铁皮青蛙","搪瓷缸子","泡泡机","小马挂件","奶皮子糖"]

class Ring:
	var node: MeshInstance3D
	var v := Vector3.ZERO
	var live := true
	var rest := 0.0

var park: Node3D
var left := 0
var won := 0
var prizes := []       # [节点, 位置, 高, 名字]
var flying: Array[Ring] = []
var _hoop: Mesh
var _cool := 0.0

func build() -> void:
	var s := Shaper.quick()
	s.solid_box(-2.6,0,-0.55,2.6,TOP+0.78,-0.05,Shaper.PAINT,Ride.TEAL)
	s.box(-2.7,TOP+0.78,-0.62,2.7,TOP+0.84,0.02,Shaper.WOOD,Color("d9a866"))
	for x: float in [-2.65,2.65]:
		s.solid_box(x-0.06,0,-5.4,x+0.06,TOP+0.7,-0.5,Shaper.PAINT,Ride.TEAL)
		for z: float in [-5.4,-0.3]: s.tube(Vector3(x,0,z),Vector3(x,3.1,z),0.06,0.06,8,Shaper.PAINT,Ride.CREAM)
	s.solid_box(-2.65,0,-5.5,2.65,3.1,-5.36,Shaper.PAINT,Color("f6d9a2"))
	for i in 14:
		var x := -2.9+i*5.8/14
		var c := Ride.RED if i%2 else Ride.CREAM
		s.quad(Vector3(x,3.3,-5.7),Vector3(x+5.8/14,3.3,-5.7),Vector3(x+5.8/14,2.85,0.5),Vector3(x,2.85,0.5),Vector3(0,1,0.07),Shaper.CLOTH,c)
		s.quad(Vector3(x,2.85,0.5),Vector3(x+5.8/14,2.85,0.5),Vector3(x+5.8/14,2.55,0.52),Vector3(x,2.55,0.52),Vector3.BACK,Shaper.CLOTH,c)
	s.box(-2.6,0,-5.36,2.6,TOP+0.12,-0.55,Shaper.CLOTH,Color("7d3345"))
	add_child(s.build("套圈摊"))
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = "套圈　5 个 ¥%d　套中就归你"%PRICE
	l.font_size = 72
	l.pixel_size = 0.0038
	l.modulate = Color("fff0b8")
	l.outline_modulate = Color("6b2333")
	l.outline_size = 14
	l.position = Vector3(0,2.7,0.56)
	l.visibility_range_end = 45
	add_child(l)
	s = Shaper.quick()
	for k in 24:
		var a := k*TAU/24
		var b := (k+1)*TAU/24
		s.tube(Vector3(cos(a),0,sin(a))*RING,Vector3(cos(b),0,sin(b))*RING,0.014,0.014,6,Shaper.PAINT,Ride.GOLD)
	_hoop = s.mesh()
	Spot.make(self,Vector3(0,TOP+0.6,-0.3),Vector3(1.6,0.9,0.7),"买五个圈 ¥%d"%PRICE,buy)
	for i in 5:
		var pile := MeshInstance3D.new()
		pile.mesh = _hoop
		pile.position = Vector3(0.05*(i%2),TOP+0.86+i*0.028,-0.3)
		add_child(pile)
	_stock()

func _stock() -> void:
	for q in prizes: q[0].queue_free()
	prizes.clear()
	for row in 3:
		for i in 4+row%2:
			var kind := (row*2+i)%PRIZES.size()
			var node := MeshInstance3D.new()
			node.mesh = _prize(kind)
			node.position = Vector3((i-(3+row%2)/2.0)*0.95,TOP+0.12,-1.7-row*1.05)
			add_child(node)
			prizes.append([node,node.position,[0.34,0.2,0.2,0.3,0.32,0.22][kind],PRIZES[kind]])

static var _shapes := {}
static func _prize(kind: int) -> Mesh:
	if _shapes.has(kind): return _shapes[kind]
	var s := Shaper.quick()
	match kind:
		0:
			s.ell(Vector3(0,0.14,0),Vector3(0.1,0.12,0.1),10,7,Shaper.WOOL,Color("f4efe4"))
			s.ell(Vector3(0,0.28,0.04),Vector3(0.065,0.07,0.06),9,6,Shaper.CLOTH,Color("3a332f"))
		1:
			s.ell(Vector3(0,0.09,0),Vector3(0.1,0.08,0.12),10,7,Shaper.GLOSS,Color("54a83e"))
			for x: float in [-0.045,0.045]: s.ell(Vector3(x,0.17,0.05),Vector3.ONE*0.03,8,5,Shaper.GLOSS,Color("ffe45c"))
		2:
			s.lathe(Vector3.ZERO,[[0,0.01],[0.08,0.01],[0.085,0.19],[0.075,0.19],[0.07,0.03]],16,Shaper.CERAMIC,Color("f4f4ee"))
			s.lathe(Vector3.ZERO,[[0.087,0.18],[0.087,0.195]],16,Shaper.GLOSS,Color("2a5fa8"))
		3:
			s.lathe(Vector3.ZERO,[[0,0.01],[0.07,0.01],[0.07,0.2],[0.03,0.25],[0.03,0.3],[0,0.3]],14,Shaper.GLOSS,Color("e667a0"))
		4:
			s.ell(Vector3(0,0.16,0),Vector3(0.06,0.07,0.11),10,7,Shaper.GLOSS,Color("d68a3c"))
			s.tube(Vector3(0,0.2,0.08),Vector3(0,0.31,0.11),0.035,0.03,8,Shaper.GLOSS,Color("d68a3c"))
			for x: float in [-0.035,0.035]:
				for z: float in [-0.07,0.07]: s.tube(Vector3(x,0,z),Vector3(x,0.12,z),0.015,0.018,6,Shaper.GLOSS,Color("d68a3c"))
		5:
			s.box(-0.09,0,-0.06,0.09,0.2,0.06,Shaper.PAINT,Color("d8412f"))
			s.box(-0.092,0.07,-0.062,0.092,0.14,0.062,Shaper.PAINT,Color("fbe7c4"))
	_shapes[kind] = s.mesh()
	return _shapes[kind]

func buy() -> void:
	if left>0: return
	var why: String = park.pay(PRICE,"套圈")
	if why!="":
		park.travel.notice.emit(why)
		return
	if prizes.size()<7: _stock()
	left = 5
	won = 0
	_cool = 0.3
	park.travel.notice.emit("五个圈到手，抬头瞄远一点，低头扔近一点")

func holding() -> bool: return left>0

func throw() -> void:
	if left<=0 or _cool>0: return
	_cool = 0.45
	left -= 1
	var p: Player = park.player
	var b := p.cam.global_basis
	var r := Ring.new()
	r.node = MeshInstance3D.new()
	r.node.mesh = _hoop
	add_child(r.node)
	r.node.global_position = p.eye()-b.z*0.45+b.x*0.18-Vector3.UP*0.25
	r.v = global_basis.inverse()*(-b.z*4.6+Vector3.UP*1.5)
	flying.append(r)
	Foley.play(p, Foley.CLOTH, -15.0, 1.65)

func tick(dt: float) -> void:
	_cool = maxf(0,_cool-dt)
	var p: Player = park.player
	if left>0:
		var q := to_local(p.global_position)
		if Vector2(q.x,q.z-1).length()>4.0 or p.held or p.riding or p.flying or p.locked:
			left = 0
			p.full = ""
			park.travel.notice.emit("剩下的圈放回摊上了")
		else: p.full = "按 E 扔圈　还剩 %d 个"%left
	elif p.full.begins_with("按 E 扔圈"): p.full = ""
	for r: Ring in flying.duplicate():
		if not r.live:
			r.rest -= dt
			if r.rest<=0:
				r.node.queue_free()
				flying.erase(r)
			continue
		var before := r.node.position
		r.v.y -= 9.8*dt
		r.node.position += r.v*dt
		var now := r.node.position
		for q in prizes:
			var tip: float = q[1].y+q[2]
			if before.y>=tip and now.y<tip:   # 圈正好从奖品头上落下来
				var hit := before.lerp(now,(before.y-tip)/maxf(0.0001,before.y-now.y))
				if Vector2(hit.x-q[1].x,hit.z-q[1].z).length()<RING*0.9:
					_win(q,r)
					break
		if r.live and now.y<TOP+0.14:
			r.node.position.y = TOP+0.14
			if r.v.y < -1.2: Foley.play(r.node, Foley.RING)
			if r.v.y<-1.2: r.v = Vector3(r.v.x*0.4,-r.v.y*0.25,r.v.z*0.4)
			else:
				r.live = false
				r.rest = 6.0

func _win(q: Array, r: Ring) -> void:
	r.live = false
	r.rest = 1.2
	r.v = Vector3.ZERO
	r.node.position = Vector3(q[1].x,TOP+0.14,q[1].z)
	Foley.play(r.node, Foley.RING, -9.0, 1.16)
	won += 1
	prizes.erase(q)
	var node: Node3D = q[0]
	var tw := create_tween()
	tw.tween_property(node,"position",node.position+Vector3(0,1.1,0.9),0.7).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(node.queue_free)
	if park.player.life.data.enabled: park.player.life.change(5,6)
	park.ding(node.global_position)
	park.travel.notice.emit("套中了！%s归你"%q[3])
