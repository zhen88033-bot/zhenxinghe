extends "res://脚本/农活.gd"
## 两座日光温室，坐北朝南。一号棚是段姨的番茄，换上工装来干：早晚卷放草帘，挑红的摘，端到案子上分大小。
## 二号棚空着往外包，冬天露地冻住了，就数这儿能种。
const Patch := preload("res://脚本/田.gd")
const Hire := preload("res://脚本/农场招工.gd")
const HALF := 14.0
const BACK := -21.0          ## 二号棚往北多远
const ROWS := 9
const DEEP := 4
const CRATE := 12
const TABLE := Vector3(9.6,0,-0.6)

var patch := Patch.new()
var boss: Person
var job := Hire.new()
var mats := 1.0              # 草帘卷起来几成
var _mats := []              # 每座棚：[八段草帘, 卷着的那一卷]
var _winch: StaticBody3D
var _crank: Node3D
var _crank2: Node3D
var _fruits := []            # [节点, 按得着的地方, 熟没熟]
var _day := -1
var _npc_pick := []
var _npc_phase := ""
var _npc_timer := 0.0
var _npc_day := -1
var _npc_box: MeshInstance3D
var _sort := {}              # 案子上的一箱：{left, big, right, hits, node}
var _piles := [[],[]]
var _grade_note: Label3D
var _measure: StaticBody3D
const CUP_POS := Vector3(0,0.83,0.11)

## 棚膜的弧：k 从后墙顶 0 到南边地面 1
static func arc(k: float) -> Vector2:
	var a := k*1.5
	return Vector2(-2.6+6.7*sin(a)/sin(1.5),0.05+3.35*cos(a)+0.55*sin(k*PI)*(1-k))

func build() -> void:
	reach = 34
	job.setup(self,"农场大棚","大棚工","段姨",{"ask":["来干活的？棚里待过没有？","那你知道，棚里闷，活倒不重。","没事，都是手上的活。","先摘一箱试试？"],
		"pitch":"摘番茄、分大小、早晚卷草帘。底薪四十五，干一件另算一件，当天结",
		"trial":"东头拿个果箱，挑红透的摘几个，端到案子上分个大小我看看"})
	farm.jobs["大棚"] = job
	for i in 2: _shell(i*BACK,i)
	_inside()
	patch.name = "二号棚的地"
	add_child(patch)
	patch.position = Vector3(-9.2,0.02,BACK-0.75)
	patch.setup(self,"棚",true)
	# 卷帘的绞盘，在一号棚西头外面
	var s := Shaper.new(941)
	s.solid_box(-0.3,0,-0.25,0.3,0.16,0.25,Shaper.CONCRETE,Art.CONC)
	s.box(-0.07,0.16,-0.07,0.07,1.05,0.07,Shaper.METAL,Color("3f6f8a"))
	s.box(-0.16,0.85,-0.13,0.16,1.18,0.13,Shaper.METAL,Color("3f6f8a"))
	var m := put(s,"绞盘",90)
	m.position = Vector3(-HALF-1.6,0,4.9)
	_crank = Node3D.new()
	m.add_child(_crank)
	_crank.position = Vector3(0,1.02,0.16)
	_crank.add_child(Art.show(Art.kept("摇把",func(w: Shaper) -> void:
		w.tube(Vector3.ZERO,Vector3(0,0,0.08),0.03,0.03,10,Shaper.METAL,Art.IRON,true)
		w.box(-0.018,0,0.05,0.018,0.34,0.08,Shaper.METAL,Art.IRON)
		w.tube(Vector3(0,0.32,0.06),Vector3(0,0.32,0.24),0.02,0.02,8,Shaper.WOOD,Art.WOOD,true)),50))
	_winch = spot(m.position+Vector3(0,0.3,0.1),Vector3(0.8,1.2,0.8),_winch_words,_winch_use)
	plaque("一号棚",Vector3(-HALF-0.2,2.55,-0.9),0.3,1.2,Color("2f5f46"),Color("f6e6b8"),-PI/2)
	plaque("二号棚　出包",Vector3(-HALF-0.2,2.55,BACK-0.9),0.26,1.8,Color("2f5f46"),Color("f6e6b8"),-PI/2)
	refresh()

func _shell(z: float, i: int) -> void:
	var s := Shaper.new(942)
	s.at(0,0,z)
	s.box(-HALF,0,-4.0,HALF,0.02,4.1,Shaper.SOIL,Color("86704f"),{ny=null})
	# 厚后墙、两头山墙，西头开门
	s.solid_box(-HALF,0,-4.1,HALF,2.75,-3.4,Shaper.BRICK,Shaper.C.brick,{pz=[Shaper.PLASTER,Color("e6e2d4")]})
	for x: float in [-HALF,HALF]:
		var gap := x<0
		for k in 10:
			var a := arc(k/10.0)
			var b := arc((k+1)/10.0)
			var low := 0.0
			var za := a.x
			var zb := b.x
			if gap and zb>-1.5 and za<-0.3: low = 2.12
			s.hexa([Vector3(x-0.12,low,za),Vector3(x+0.12,low,za),Vector3(x+0.12,low,zb),Vector3(x-0.12,low,zb),Vector3(x-0.12,maxf(a.y,low+0.01),za),Vector3(x+0.12,maxf(a.y,low+0.01),za),Vector3(x+0.12,maxf(b.y,low+0.01),zb),Vector3(x-0.12,maxf(b.y,low+0.01),zb)],Shaper.PLASTER,Color("d8d2c0"))
			s.col(x-0.12,low,za,x+0.12,maxf(minf(a.y,b.y),low+0.05),zb)
		s.solid_box(x-0.12,0,-3.4,x+0.12,3.3,-2.6,Shaper.PLASTER,Color("d8d2c0"))
	# 后坡、脊
	s.quad(Vector3(-HALF,2.75,-4.1),Vector3(HALF,2.75,-4.1),Vector3(HALF,3.42,-2.6),Vector3(-HALF,3.42,-2.6),Vector3(0,0.9,-0.4).normalized(),Shaper.STRAW,Color("a98f5c"))
	s.quad(Vector3(-HALF,2.7,-3.6),Vector3(HALF,2.7,-3.6),Vector3(HALF,3.36,-2.6),Vector3(-HALF,3.36,-2.6),Vector3(0,-0.9,0.4).normalized(),Shaper.PLANK,Color("a08460"))
	s.tube(Vector3(-HALF,3.42,-2.6),Vector3(HALF,3.42,-2.6),0.05,0.05,8,Shaper.METAL,Art.IRON)
	# 钢骨架
	for j in 15:
		var x := -HALF+j*2.0
		var pts := []
		for k in 13:
			var a := arc(k/12.0)
			pts.append(Vector3(x,a.y-0.04,a.x))
		s.path(pts,0.022,6,Shaper.METAL,Color("9aa4a8"))
	for k: float in [0.28,0.52,0.76]: s.tube(Vector3(-HALF,arc(k).y-0.05,arc(k).x),Vector3(HALF,arc(k).y-0.05,arc(k).x),0.014,0.014,5,Shaper.METAL,Color("9aa4a8"))
	# 压膜槽和斜拉撑，膜面固定在每道拱管上。
	var sill := arc(0.97)
	s.tube(Vector3(-HALF,sill.y+0.02,sill.x),Vector3(HALF,sill.y+0.02,sill.x),0.03,0.03,9,Shaper.SATIN_STEEL,Color("8c9290"))
	for side: float in [-1,1]:
		for a in [arc(0.3),arc(0.72)]:
			s.tube(Vector3(side*(HALF-0.16),a.y-0.06,a.x),Vector3(side*(HALF-2.0),a.y-0.38,a.x+0.16),0.018,0.018,7,Shaper.SATIN_STEEL,Color("858e8d"))
	# 南脚排水带通到棚外，棚西出入口保持原宽。
	s.box(-13.5,0,4.22,13.88,0.042,4.79,Shaper.CONCRETE,Color("988e78"),{ny=null})
	s.box(-13.5,0.041,4.42,13.88,0.044,4.64,Shaper.SOIL,Color("594f3e"),{ny=null})
	for j in 14:
		var x := -13.93+j*2.0
		s.box(x,0,4.13,x+0.15,0.27,4.38,Shaper.CONCRETE,Color("a19c8e"))
	s.col(-HALF,0,3.2,HALF,1.3,4.15)
	s.box(-HALF,0,4.05,HALF,0.16,4.2,Shaper.CONCRETE,Art.CONC)
	s.pop()
	put(s,"棚架%d"%i)
	# 薄膜
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for span in 56:
		for k in 16:
			for corner: Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]:
				var uv := Vector2((span+corner.x)/56.0,(k+corner.y)/16.0)
				var a := arc(uv.y)
				var b := arc(minf(1,uv.y+0.02))
				var c := arc(maxf(0,uv.y-0.02))
				st.set_normal(Vector3(0,b.x-c.x,c.y-b.y).normalized())
				st.set_uv(uv)
				st.add_vertex(Vector3(lerpf(-HALF,HALF,uv.x),a.y,a.x+z))
	var film := MeshInstance3D.new()
	film.name = "温室薄膜"
	film.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://着色器/大棚薄膜.gdshader")
	mat.set_shader_parameter("film_tex",Dress.GRAIN)
	film.material_override = mat
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.custom_aabb = film.get_aabb().grow(0.11)
	add_child(film)
	# 草帘：八段，从南边往上卷
	var parts := []
	for k in 8:
		var q := Shaper.new(943)
		var a := arc(0.06+k*0.108)
		var b := arc(0.06+(k+1)*0.108)
		var up := Vector3(0,b.x-a.x,-(b.y-a.y)).normalized()*0.07
		for j in 14:
			var x := -HALF+0.06+j*2.0
			var c := q.vary(Color("b39a5e"),0.12)
			q.quad(Vector3(x,a.y,a.x)+up,Vector3(x+1.88,a.y,a.x)+up,Vector3(x+1.88,b.y,b.x)+up,Vector3(x,b.y,b.x)+up,up.normalized(),Shaper.STRAW,c)
		var p := q.build("草帘")
		add_child(p)
		p.position.z = z
		parts.append(p)
	var r := Shaper.new(944)
	for j in 14: r.tube(Vector3(-HALF+0.06+j*2.0,0,0),Vector3(-HALF+1.94+j*2.0,0,0),1,1,12,Shaper.STRAW,r.vary(Color("b39a5e"),0.12),true)
	var roll := r.build("草帘卷")
	add_child(roll)
	_mats.append([parts,roll,z])
	_place_mats()

func _place_mats() -> void:
	for q in _mats:
		var edge := lerpf(0.924,0.06,mats)
		for k in 8: q[0][k].visible = 0.06+(k+0.5)*0.108<edge
		var a := arc(edge)
		var fat := lerpf(0.1,0.25,mats)
		q[1].position = Vector3(0,a.y+fat,a.x+q[2])
		q[1].scale = Vector3(1,fat,fat)

func _inside() -> void:
	var s := Shaper.new(945)
	for r in ROWS:
		var x := -10.6+r*2.0
		s.box(x-0.3,0,-2.7,x+0.3,0.16,2.6,Shaper.SOIL,Color("6d5239"),{ny=null})
		for side: float in [-1,1]:
			var edge := x+side*0.286
			s.box(edge-0.026,0.04,-2.71,edge+0.026,0.16,2.59,Shaper.GREY_WOOD,Color("625440"))
		for d in DEEP: s.tube(Vector3(x,0.1,-2.2+d*1.35),Vector3(x,2.0+0.3*sin(d),-2.2+d*1.35),0.004,0.004,3,Shaper.PLAIN,Color("e8e4d8"))
		s.tube(Vector3(x,2.35,-2.6),Vector3(x,1.9,2.2),0.006,0.006,4,Shaper.METAL,Art.IRON)
	# 分拣的案子、空果箱、挂工装的钩子
	s.at(TABLE.x,0,TABLE.z)
	s.solid_box(-1.1,0.743,-0.45,1.1,0.8,0.45,Shaper.PLANK,Color("927957"))
	for x: float in [-0.99,0.99]:
		for z: float in [-0.37,0.37]:
			s.solid_box(x-0.045,0,z-0.045,x+0.045,0.743,z+0.045,Shaper.WOOD,Color("80694d"))
			s.box(x-0.051,0,z-0.052,x+0.051,0.087,z+0.052,Shaper.METAL,Color("666b63"))
	for z: float in [-0.38,0.38]:
		s.box(-1.0,0.63,z-0.043,1.0,0.745,z+0.043,Shaper.WOOD,Color("816a4b"))
		s.box(-0.98,0.21,z-0.028,0.98,0.263,z+0.028,Shaper.GREY_WOOD,Color("78654e"))
	for i in 7:
		var z := -0.354+i*0.109
		s.box(-0.94,0.26,z,0.94,0.291,z+0.076,Shaper.GREY_WOOD,s.vary(Color("8c795d"),0.13))
	s.pop()
	for e: float in [-1,1]:
		s.box(TABLE.x+e*0.75-0.3,0.8,TABLE.z-0.34,TABLE.x+e*0.75+0.3,0.83,TABLE.z+0.34,Shaper.PLASTER,Color("5d86a0") if e<0 else Color("b98a4e"))
		for q in [[-0.3,-0.34,0.3,-0.31],[-0.3,0.31,0.3,0.34],[-0.3,-0.34,-0.27,0.34],[0.27,-0.34,0.3,0.34]]: s.box(TABLE.x+e*0.75+q[0],0.83,TABLE.z+q[1],TABLE.x+e*0.75+q[2],1.02,TABLE.z+q[3],Shaper.PLASTER,Color("5d86a0") if e<0 else Color("b98a4e"))
	s.box(-12.8,1.5,-3.4,-11.2,1.58,-3.34,Shaper.WOOD,Art.WOOD)
	for i in 3:
		s.box(-12.6+i*0.5,1.42,-3.34,-12.57+i*0.5,1.5,-3.22,Shaper.METAL,Art.IRON)
		s.box(-12.78+i*0.5,0.75,-3.33,-12.4+i*0.5,1.46,-3.2,Shaper.CLOTH,Color("5c7a56"))
	# 预留东西两端卸货区和朝南的通行走道。
	s.box(-13.7,0,2.51,13.65,0.044,3.3,Shaper.SLAB,Color("a29a81"),{ny=null})
	s.box(8.2,0,-1.9,12.5,0.053,2.52,Shaper.FLOOR_TILE,Color("a9ae99"),{ny=null})
	Dress.drain(s,Vector3(8.28,0.051,2.19),4.06)
	# 支管藏在苗床端头，软管从总管三通落到每一畦。
	s.tube(Vector3(-11.13,0.13,-2.78),Vector3(5.74,0.13,-2.78),0.035,0.035,10,Shaper.METAL,Color("4c534f"))
	for r in ROWS:
		var x := -10.6+r*2.0
		s.tube(Vector3(x-0.24,0.13,-2.78),Vector3(x-0.24,0.19,-2.64),0.027,0.023,8,Shaper.SATIN_STEEL,Color("777e70"))
		s.path([Vector3(x-0.24,0.18,-2.7),Vector3(x-0.24,0.18,2.48),Vector3(x-0.24,0.07,2.59)],0.021,7,Shaper.PLAIN,Color("333839"))
		for d in DEEP:
			var z := -2.2+d*1.35
			s.tube(Vector3(x-0.244,0.181,z-0.027),Vector3(x-0.244,0.181,z+0.027),0.027,0.027,8,Shaper.PLAIN,Color("494c44"))
	for x in [-10.5,-3.5,3.5,10.0]:
		Dress.lamp(self,Vector3(x,2.48,-0.84),4.8,0.62)
	var m := s.build("棚里")
	m.mesh = Art.indoor(m.mesh)
	m.visibility_range_end = 60
	add_child(m)
	var leaf := [1,2,3,4].map(func(i): return Art.indoor(load("res://资源/网格/物件_番茄%d.res"%i)))
	for r in ROWS: for d in DEEP:
		var i := r*DEEP+d
		var at := Vector3(-10.6+r*2.0,0.13,-2.2+d*1.35)
		var p := Art.show(leaf[i%4],55)
		add_child(p)
		p.position = at
		p.rotation.y = i*2.4
		p.scale = Vector3(1.25,1.75,1.25)
		for k in 2:
			var f := MeshInstance3D.new()
			f.visibility_range_end = 32
			add_child(f)
			f.position = at+Vector3((0.3 if k else -0.3),0.62+0.27*((i+k)%3),0.1*sin(i*3.0+k))
			f.scale = Vector3.ONE*1.25
			var id := _fruits.size()
			_fruits.append([f,null,false])
			_fruits[id][1] = spot(f.position-Vector3(0,0.1,0),Vector3(0.24,0.2,0.24),_fruit_words.bind(id),_pick.bind(id))
	for i in 5:
		var c := Art.show(_crate_mesh(0),40)
		add_child(c)
		c.position = Vector3(10.6+0.62*(i%2),0.03+0.22*(i/2),1.5)
	spot(Vector3(10.9,0,1.5),Vector3(1.3,0.8,0.7),func() -> String: return "" if not farm.on("大棚") else "拿个果箱" if farm.empty() else "把空箱摞回去" if farm.holds("果箱") and farm.hand.n==0 else "",func() -> void:
		if farm.empty(): farm.take({kind="果箱",title="果箱",mesh=_crate_mesh(0),two=true,n=0,weights=[],day=farm.day.date})
		else: farm.clear())
	spot(Vector3(-12.1,0.6,-3.2),Vector3(1.7,1.1,0.4),func() -> String: return job.post.locker_words() if farm.duty=="大棚" or not job.post.hiring() else "段姨的工装　先跟她谈",func() -> void: farm.wear("大棚"))
	for e in 2: spot(TABLE+Vector3(-0.75+1.5*e,0.8,0),Vector3(0.62,0.42,0.7),_bin_words.bind(e),_bin.bind(e))
	spot(TABLE+Vector3(0,0.8,0),Vector3(0.7,0.4,0.8),func() -> String: return "把这箱倒上案子" if farm.holds("果箱") and farm.hand.n>0 and _sort.is_empty() else "",_pour)
	_sorting_gauge()
	sign_("大",TABLE+Vector3(-0.75,0.93,0.345),0.14,Color.WHITE,0,14)
	sign_("小",TABLE+Vector3(0.75,0.93,0.345),0.14,Color.WHITE,0,14)

func _sorting_gauge() -> void:
	var s := Shaper.quick(946)
	# 中间为比径杯，后侧是刻度架，分好的两箱在左右。
	s.box(-0.28,0,-0.23,0.28,0.035,0.17,Shaper.GREY_WOOD,Color("7b5a3d"))
	s.lathe(Vector3.ZERO,[[0,0.022],[0.050,0.022],[0.058,0.07],[0.088,0.07],[0.081,0.013],[0,0.013]],24,Shaper.SATIN_STEEL,Color("9bafa8"))
	for x: float in [-0.245,0.245]:
		s.box(x-0.025,0.02,-0.19,x+0.025,0.43,-0.14,Shaper.METAL,Dress.STEEL)
	s.box(-0.27,0.28,-0.19,0.27,0.43,-0.135,Shaper.PAINT,Color("3b6053"))
	for i in 5:
		var x := -0.12+i*0.06
		s.box(x,0.29,-0.134,x+0.006,0.317,-0.13,Shaper.PAINT,Dress.CREAM)
	var gauge := put(s,"番茄比径杯",45)
	gauge.position = TABLE+CUP_POS
	_grade_note = Carry.text(gauge,"番茄比径杯",Vector3(0,0.375,-0.127),0.081,Color("f6eacc"),0,18)
	_measure = spot(TABLE+Vector3(0,1.215,0.09),Vector3(0.40,0.20,0.49),_measure_words,_measure_fruit)

func _measure_words() -> String:
	if _sort.is_empty() or not farm.empty(): return ""
	if _sort.checked: return "比过了　归%s箱"%("大" if _sort.big else "小")
	return "把番茄放进比径杯"

func _measure_fruit() -> void:
	if _sort.is_empty() or _sort.checked or not farm.empty(): return
	_sort.checked = true
	_sort.node.position = TABLE+CUP_POS+Vector3.UP*(0.107 if _sort.big else 0.064)
	_grade_note.text = "卡在杯沿　大" if _sort.big else "落到杯底　小"
	Foley.play(self,Foley.CLOTH,-15.0,1.1,TABLE)

static func _crate_mesh(n: int) -> Mesh:
	return Art.kept(["果箱",n],func(s: Shaper) -> void:
		var c := Color("4f86a8")
		s.box(-0.28,0,-0.19,0.28,0.02,0.19,Shaper.PLASTER,c)
		for q in [[-0.28,-0.19,0.28,-0.17],[-0.28,0.17,0.28,0.19],[-0.28,-0.19,-0.26,0.19],[0.26,-0.19,0.28,0.19]]:
			for y in 3: s.box(q[0],0.02+y*0.07,q[1],q[2],0.075+y*0.07,q[3],Shaper.PLASTER,c)
		for i in n: Art.item(s,"番茄",Vector3(-0.2+0.13*(i%4),0.065+0.06*(i/8),-0.1+0.17*(i/4%2)),i*1.3))

func staff() -> void:
	boss = person("段姨",true,"菜市场摊贩",46,Vector3(8.0,0.03,-2.1),PI,func() -> String: return job.words(),func() -> void:
		if not settle(boss): job.post.meet())
	boss.idle = func(q: Person, t: float) -> void:
		for i in 2: q.actor.reach(i,Vector3((i*2-1)*0.12,1.15+0.08*sin(t*1.7+i*2),-0.42))
	job.paper(Vector3(-HALF-0.21,1.5,-2.4),-PI/2,"招　工","大棚工　满十八岁\n底薪 45　计件另算\n进棚找段姨")

func hint() -> String:
	if not _sort.is_empty(): return "拿不准就往中间的比径杯里放，卡在杯沿的归大箱"
	if farm.holds("果箱"): return "挑红透的摘，青的留着。摘满一箱端到案子上分大小"
	if _due()!="": return "先去外头把草帘%s，西头那个绞盘"%_due()
	return "东头有空果箱，拿一个去摘红的"

func refresh() -> void:
	patch.refresh()
	if _fruits.is_empty(): return
	var got: Array = today().get("摘",[])
	_day = farm.day.date
	for i in _fruits.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_day,i,"番茄"])
		var ripe := rng.randf()<0.62
		var f: Array = _fruits[i]
		f[2] = ripe
		f[0].scale = Vector3.ONE*(1.45 if _fruit_weight(i,_day)==5 else 1.05)
		f[0].mesh = Art.one("番茄") if ripe else Art.kept("青番茄",func(s: Shaper) -> void: s.ell(Vector3.ZERO,Vector3(0.036,0.032,0.036),9,6,Shaper.GLOSS,Color("93a850")))
		f[0].visible = not i in got and not (_npc_day==_day and i in _npc_pick)
		f[1].collision_layer = 2 if f[0].visible else 0

func leave() -> void:
	_npc_cancel()
	patch.shut()
func pass_time(h: float) -> void:
	var plot: Array = book().plots["棚"]
	plot[1] = Book.grow(plot[1],h,1.0)
	if farm.awake: patch.refresh()

func tick(dt: float) -> void:
	patch.tick(dt)
	if _day!=farm.day.date:
		_npc_cancel()
		if farm.holds("果箱") and farm.hand.get("day",farm.day.date)!=farm.day.date: farm.clear()
		if not _sort.is_empty():
			if is_instance_valid(_sort.get("node")): _sort.node.queue_free()
			_sort = {}
		refresh()
	_npc_harvest(dt)
	if not _sort.is_empty() and _sort.left<=0: _next()
	var want := float(_up())
	if farm.holding(_winch): _crank.rotation.z -= dt*5
	elif mats!=want:
		mats = move_toward(mats,want,dt*0.12)
		_place_mats()

# ───────── 草帘 ─────────
## 这会儿草帘该不该卷着：早上卷、傍晚放，你先动手就算你干的，过了点段姨自己来
func _up() -> bool:
	var h: float = farm.day.hour
	if h<7 or h>=18.5: return false
	if h<9.5: return today().get("卷",false)
	if h>=16.5: return not today().get("放",false)
	return true
func _due() -> String:
	var h: float = farm.day.hour
	if h>=7 and h<9.5 and not today().get("卷",false): return "卷起来"
	if h>=16.5 and h<18.5 and not today().get("放",false): return "放下来"
	return ""

func _winch_words() -> String:
	if _due()=="": return "草帘早上七点到九点半卷，下午四点半到六点半放"
	if not farm.on("大棚"): return "草帘该%s了　先去棚里换工装"%_due()
	return farm.bar("摇绞盘") if farm.holding(_winch) else "按住　把草帘%s"%_due()

func _winch_use() -> void:
	if _due()=="" or not farm.on("大棚"): return
	var up := _due()=="卷起来"
	var from := mats
	farm.hold(_winch,5.0,func() -> void:
		today()["卷" if up else "放"] = true
		mats = float(up)
		_place_mats()
		farm.owe("段姨","草帘%s了"%("卷起来" if up else "放下来"),0.6,1.0),func(k: int) -> void:
		mats = lerpf(from,float(up),minf(1,k/9.0))
		_place_mats()
		Foley.play(self,Foley.LADDER,-9.0,0.8,_winch.position),0.55)

# ───────── 摘、分 ─────────
static func _fruit_weight(i: int,date: int) -> int:
	return 3 if posmod(hash([date,i,"番茄重量"]),2)==0 else 5
func _fruit_words(i: int) -> String:
	if not farm.on("大棚"): return "段姨的番茄　换了工装才好动手"
	if not _fruits[i][2]: return "还青着，留着吧"
	if not farm.holds("果箱"): return "红透了　去拿个果箱来摘"
	return "摘下来（%d/%d）"%[farm.hand.n,CRATE] if farm.hand.n<CRATE else "箱子满了，端到东头案子上"

func _pick(i: int) -> void:
	if not farm.on("大棚") or not farm.holds("果箱") or farm.hand.n>=CRATE: return
	if not _fruits[i][0].visible or i in today().get("摘",[]): return
	if not _fruits[i][2]: return farm.say("段姨：哎，青的别摘，留着长",3)
	var t := today()
	if not t.has("摘"): t["摘"] = []
	t["摘"].append(i)
	_fruits[i][0].hide()
	_fruits[i][1].collision_layer = 0
	farm.hand.n += 1
	farm.hand.get_or_add("weights",[]).append(_fruit_weight(i,_day))
	farm.hand.mesh = _crate_mesh(farm.hand.n)
	farm.hand.node.mesh = farm.hand.mesh
	farm.hand.title = "一箱番茄"
	Foley.play(player,Foley.SNIP,-13.0,1.2)

func _pour() -> void:
	var n: int = farm.hand.n
	var weights: Array=farm.hand.get("weights",[]).duplicate()
	if weights.size()!=n: return farm.say("这箱缺少采摘记录，先留着重新核对。")
	farm.clear()
	_sort = {left=n,all=n,hits=0,node=null,big=false,weights=[],picked=weights}
	for p in _piles:
		for m in p: m.queue_free()
		p.clear()
	Foley.play(self,Foley.BLOCKS,-8.0,0.7,TABLE)
	_next()

func _next() -> void:
	if is_instance_valid(_sort.get("node")): _sort.node.queue_free()
	if _sort.left<=0:
		if not Book.publish_tomatoes(player.life,_sort.weights,"棚","greenhouse_sort",floori(farm.now())):
			_grade_note.text = "待入库"
			return
		var good: float = float(_sort.hits)/_sort.all
		farm.owe("段姨","分好一箱番茄，%d 个里分对 %d 个"%[_sort.all,_sort.hits],1.3*_sort.all/CRATE*lerpf(0.4,1.0,good),1.0)
		_sort = {}
		_grade_note.text = "番茄比径杯"
		return
	_sort.checked = false
	_grade_note.text = "番茄比径杯"
	_sort.liang = _sort.picked[_sort.all-_sort.left]
	_sort.big = _sort.liang==5
	var m := Art.show(Art.one("番茄"),20)
	add_child(m)
	m.position = TABLE+Vector3(0,0.86 if _sort.big else 0.84,-0.23)
	m.scale = Vector3.ONE*(randf_range(1.6,1.85) if _sort.big else randf_range(0.95,1.2))
	_sort.node = m

func _bin_words(e: int) -> String:
	if _sort.is_empty() or _sort.left<=0 or not farm.empty(): return ""
	return "放进%s箱　还剩 %d 个"%["大小"[e],_sort.left]

func _bin(e: int) -> void:
	if _sort.is_empty() or _sort.left<=0 or not farm.empty(): return
	var right: bool = (e==0)==_sort.big
	_sort.hits += int(right)
	_sort.weights.append(_sort.liang)
	_sort.left -= 1
	var m: Node3D = _sort.node
	_sort.node = null
	var p: Array = _piles[e]
	m.position = TABLE+Vector3(-0.75+1.5*e-0.18+0.12*(p.size()%4),0.88+0.07*(p.size()/8),-0.13+0.26*(p.size()/4%2))
	p.append(m)
	Foley.play(self,Foley.CLOTH,-12.0,1.2,TABLE)
	if not right: farm.say("段姨在边上咳了一声：这个放错啦",2)
	_next()

## 工友从当天同一批果实里挑红果、抱到分拣台后一次入库。玩家优先作业，
## 离场未入库的一箱放回原枝，绝不重复计件。
func _npc_cancel() -> void:
	if _npc_day==farm.day.date and not _npc_pick.is_empty():
		for i in _npc_pick:
			_fruits[i][0].show()
			_fruits[i][1].collision_layer = 2
	_npc_pick.clear()
	_npc_phase = ""
	if is_instance_valid(_npc_box): _npc_box.hide()
	if boss: boss.speed = 0

func _npc_harvest(dt: float) -> void:
	if not boss or not boss.actor or not boss.present(): return
	if farm.on("大棚") or farm.holds("果箱") or not _sort.is_empty():
		if not _npc_phase.is_empty(): _npc_cancel()
		return
	if farm.day.hour<14 or farm.day.hour>=18:
		if not _npc_phase.is_empty(): _npc_cancel()
		return
	if today().get("工友果箱",false): return
	if _npc_phase.is_empty():
		_npc_day = farm.day.date
		_npc_phase = "摘"
	if _npc_phase=="摘":
		var i := -1
		for j in _fruits.size():
			if _fruits[j][2] and _fruits[j][0].visible:
				i = j
				break
		if i<0 or _npc_pick.size()>=CRATE:
			if _npc_pick.is_empty(): return
			_npc_phase = "分拣"
			_npc_timer = 0.0
			return
		var to: Vector3 = _fruits[i][0].position
		to.y = 0.03
		to.z += 0.55
		if boss.at.distance_to(to)>0.3:
			walk(boss,to,1.3,dt)
			return
		boss.speed = 0
		_npc_timer += dt
		if _npc_timer<0.8: return
		_npc_timer = 0.0
		# 临时摘下的果仅用实体隐藏，完成入库之前不写存档收成；重载可恢复未交果。
		_npc_pick.append(i)
		if not is_instance_valid(_npc_box):
			_npc_box = Art.show(_crate_mesh(_npc_pick.size()),35)
			boss.actor.add_child(_npc_box)
			_npc_box.position = Vector3(0,0.83,-0.42)
		_npc_box.mesh = _crate_mesh(_npc_pick.size())
		_npc_box.show()
		boss.actor.reach(0,Vector3(-0.2,0.95,-0.43))
		boss.actor.reach(1,Vector3(0.2,0.95,-0.43))
		_fruits[i][0].hide()
		_fruits[i][1].collision_layer = 0
		Foley.play(self,Foley.SNIP,-15.0,1.0,to)
	elif _npc_phase=="分拣":
		var to := TABLE+Vector3(0,0.03,1.0)
		if boss.at.distance_to(to)>0.3:
			walk(boss,to,1.3,dt)
			return
		boss.speed = 0
		_npc_timer += dt
		if _npc_timer<3.0: return
		var weights: Array=[]
		for i in _npc_pick:weights.append(_fruit_weight(i,_npc_day))
		if not Book.publish_tomatoes(player.life,weights,"棚","greenhouse_crew",floori(farm.now())): return
		var t := today()
		if not t.has("摘"): t["摘"] = []
		t["摘"].append_array(_npc_pick)
		t["工友果箱"] = true
		if is_instance_valid(_npc_box): _npc_box.hide()
		_npc_pick.clear()
		_npc_phase = ""
		Foley.play(self,Foley.BLOCKS,-12.0,1.0,TABLE)

func coop_need() -> bool:
	return not farm.on("大棚") and not farm.holding(_winch)

func coop_perform(assisted: bool) -> bool:
	if not coop_need(): return false
	var due := _due()
	if assisted and not due.is_empty():
		var up := due=="卷起来"
		today()["卷" if up else "放"] = true
		mats = float(up)
	else: mats = float(_up())
	_crank.rotation.z -= TAU
	_place_mats()
	Foley.play(self,Foley.LADDER,-11.0,0.8,_winch.position)
	return true
