extends "res://脚本/农活.gd"
## 菜地和大棚北边的大田：西边玉米，东边油葵。春天点种，夏天锄草，秋天掰玉米、拧葵盘，冬天歇地。
## 一季的活是一季的：马婶和小武天天在干，你来了从哪垄下手都行，干一片记一片的钱，找场部老田领。
## 原点在两块地南头的地头上，顺着大棚西边的土路走到底。每四棵一小片，账在 农场账.gd 的 field 里：0 没干，1 刚点的种，2 干完了。
const LANDS := {
	"玉米": {"box":Rect2(-36,-24,34,24),"dx":0.85,"dz":0.5,"hold":0.7},
	"油葵": {"box":Rect2(2,-28,70,20),"dx":1.05,"dz":0.7,"hold":0.9}}
const MODEL := {"玉米":["玉米","玉米"],"油葵":["向日葵","葵盘"]}
const CELL := 4              ## 几棵算一片
const LOT := 8               ## 点种、锄草，几片算一件
const FULL := 16             ## 背篓装几个
const TALL := [0.22,0.75,1.0,0.0]
const CART := Vector3(3.6,0,3.4)
const JOB := ["点种","锄草","秋收","歇地"]

var lands := {}              # 名字 -> {box, nx, nz, rows（垄数）, n（一垄几片）, mm, spots, weeds, base, spot}
var crew: Array[Person] = []
var orders: Array[Dictionary] = []
var _crew_stamp := -1
var _load: MeshInstance3D

func build() -> void:
	reach = 60
	var s := Shaper.new(971)
	for key in LANDS:
		var b: Rect2 = LANDS[key].box
		s.box(b.position.x-1,0,b.position.y-1,b.end.x+1,0.03,b.end.y+1,Shaper.SOIL,Color("7a6246"),{ny=null})
	# 从农场路上来的土路，地头一溜
	s.box(-1.3,0,1.2,1.3,0.024,49,Shaper.SOIL,Color("9c8763"),{ny=null})
	s.box(-30,0,1.2,14,0.022,5.4,Shaper.SOIL,Color("94805e"),{ny=null})
	s.box(-1.3,0,-9,1.3,0.022,1.2,Shaper.SOIL,Color("94805e"),{ny=null})
	Dress.track(self,Rect2(-1.29,5.42,2.58,43.54),0.025,Color("9c8b6d"),Vector4(1.45,0.22,0,0))
	Dress.track(self,Rect2(-1.29,-9.0,2.58,10.18),0.025,Color("928064"),Vector4(1.45,0.22,0,0))
	Dress.headland(s,Rect2(-13,1.6,22,3.78),0.038,Color("a18c69"))
	for x in [-12.8,8.8]:
		Dress.marker(s,Vector3(x,0,5.24),Color("577650"))
	# 拖斗装货面用枕木压住松土，进出方向靠外沿的木桩标示。
	for i in 7:
		var z := 2.0+i*0.47
		s.box(2.08,0,z,5.14,0.049,z+0.23,Shaper.GREY_WOOD,s.vary(Color("82735c"),0.12))
	# 停在地头的拖斗
	s.at(CART.x,0,CART.z)
	s.solid_box(-0.95,0.62,-1.7,0.95,0.7,1.7,Shaper.METAL,Color("3f6f8a"))
	for x: float in [-0.95,0.9]: s.solid_box(x,0.7,-1.7,x+0.05,1.18,1.7,Shaper.PAINT,Color("4a7f9c"))
	for z: float in [-1.7,1.65]: s.solid_box(-0.95,0.7,z,0.95,1.18,z+0.05,Shaper.PAINT,Color("4a7f9c"))
	for x: float in [-1.05,0.85]: for z: float in [-0.75,0.75]: s.tube(Vector3(x,0.36,z),Vector3(x+0.2,0.36,z),0.36,0.36,18,Shaper.PLAIN,Color("1c1c1e"),true)
	s.tube(Vector3(0,0.6,-1.7),Vector3(0,0.45,-2.9),0.05,0.05,8,Shaper.METAL,Art.IRON,true)
	s.box(-0.05,0,-2.8,0.05,0.42,-2.7,Shaper.METAL,Art.IRON)
	s.pop()
	Art.rack(s,-3.0,4.6,PI,["点播器","锄头","点播器"])
	# 倒扣的背篓
	for i in 3:
		s.at(-5.0-0.62*i,0,4.4)
		_basket(s,"",0)
		s.pop()
	put(s,"大田",0)
	var edge := Shaper.quick(977)
	for strip in [Rect2(-38.2,-24.6,0.82,23.9),Rect2(-34.4,0.62,19.5,0.45),
			Rect2(2.2,-7.28,42.7,0.49),Rect2(5.6,5.37,15.0,0.67)]:
		Dress.verge(edge,strip,roundi(maxf(strip.size.x,strip.size.y)*4.2))
	Dress.wind(put(edge,"大田地头留草",88,false),0.027,0.47)
	plaque("玉米地",Vector3(-11.5,1.06,4.85),0.19,0.94,Color("536945"))
	plaque("油葵地",Vector3(8.4,1.06,4.85),0.19,0.94,Color("706436"))
	var signs := Shaper.quick()
	for x in [-11.5,8.4]: signs.solid_box(x-0.055,0,4.77,x+0.055,1.3,4.87,Shaper.GREY_WOOD,Art.WOOD)
	put(signs,"作物牌桩",55)
	_load = MeshInstance3D.new()
	_load.visibility_range_end = 80
	add_child(_load)
	_load.position = CART+Vector3(0,0.7,0)
	plaque("大田　短工随到随干",Vector3(1.7,1.5,46.5),0.26,2.4,Color("3f6a4a"),Color("f4ecd8"),-PI/2)
	plaque("大田　短工随到随干",Vector3(1.75,1.5,46.5),0.26,2.4,Color("3f6a4a"),Color("f4ecd8"),PI/2)
	var post := Shaper.new(972)
	for e: float in [-1.05,1.05]: post.solid_box(1.66,0,46.5+e-0.05,1.76,1.85,46.5+e+0.05,Shaper.GREY_WOOD,Color("7a5c3c"))
	put(post,"大田牌桩",120)
	for key in LANDS: _land(key)
	spot(Vector3(-3.0,0,4.6),Vector3(1.7,1.4,0.7),_rack_words,_rack_use)
	spot(Vector3(-5.6,0,4.4),Vector3(1.9,0.6,0.7),func() -> String: return "" if farm.season()!=2 else "背上一个背篓" if farm.empty() else "把背篓扣回去" if farm.holds("背篓") and farm.hand.n==0 else "",func() -> void:
		if farm.empty(): farm.take({kind="背篓",title="空背篓",mesh=pack("",0),two=true,n=0,what=""})
		else: farm.clear())
	spot(CART+Vector3(0,0.5,0),Vector3(2.3,0.95,3.7),func() -> String: return "倒进拖斗（%d 个）"%farm.hand.n if farm.holds("背篓") and farm.hand.n>0 else "",_dump)
	refresh()

func _land(key: String) -> void:
	var c: Dictionary = LANDS[key]
	var b: Rect2 = c.box
	var q := {key=key,box=b,nx=int(b.size.x/c.dx),nz=int(b.size.y/c.dz),dx=c.dx,dz=c.dz,hold=c.hold,base=[],shown=[]}
	q.n = q.nz/CELL
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(MODEL[key][0])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://资源/网格/物件_%s1.res"%MODEL[key][0])
	mm.instance_count = q.nx*q.nz
	for i in mm.instance_count:
		var at := Vector3(b.position.x+(i%q.nx+0.5)*c.dx+rng.randf_range(-0.08,0.08),0.02,b.position.y+(i/q.nx+0.5)*c.dz+rng.randf_range(-0.06,0.06))
		q.base.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.88,1.1)),at))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(b.position.x-1,0,b.position.y-1),Vector3(b.size.x+2,3.2,b.size.y+2))
	n.visibility_range_end = 210
	add_child(n)
	q.node = n
	var w := MultiMesh.new()
	w.transform_format = MultiMesh.TRANSFORM_3D
	w.mesh = Art.kept("一窝杂草",func(s: Shaper) -> void:
		for i in 34: s.blade(Vector3(s.rnd(-0.24,0.24),0,s.rnd(-0.8,0.8)),s.rnd(0,TAU),s.rnd(0.22,0.5),0.02,s.rnd(0.2,0.7),0.4,s.vary(Color("4a6f28"),0.2),0.2,2)
		for i in 9:                              # 开黄花的蒲公英
			var o := Vector3(s.rnd(-0.22,0.22),0,s.rnd(-0.8,0.8))
			for k in 5: s.leaf(o,Vector3(cos(k*1.26+i),0.45,sin(k*1.26+i)),0.2,0.06,s.vary(Color("55802e"),0.15),0.2,1)
			var h: float = s.rnd(0.2,0.34)
			s.tube(o,o+Vector3(0,h,0),0.004,0.004,4,Shaper.LEAF,Color("6f9040"))
			s.ell(o+Vector3(0,h,0),Vector3(0.03,0.014,0.03),7,4,Shaper.LEAF,Color("f0c422")))
	w.instance_count = q.nx*q.n
	var g := MultiMeshInstance3D.new()
	g.multimesh = w
	g.custom_aabb = n.custom_aabb
	g.visibility_range_end = 90
	add_child(g)
	q.weeds = g
	for i in q.nx*q.n: q.shown.append(-1)
	q.spot = spot(Vector3(b.get_center().x,0,b.get_center().y),Vector3(b.size.x,0.14,b.size.y),_words.bind(key),_use.bind(key))
	q.spot.set_meta("田",true)
	lands[key] = q

func staff() -> void:
	for i in 2:
		var q := person(["马婶","小武"][i],i==0,"农工" if i==0 else "搬家师傅",[51,24][i],Vector3(-4+i*8,0.03,-2),0,func() -> String: return "跟%s说话"%["马婶","小武"][i],func() -> void: farm.say("%s：%s"%[["马婶","小武"][i],hint()],6))
		q.shift = Vector2(7,18)
		q.here = func() -> bool: return farm.season()!=3
		q.idle = func(p: Person, t: float) -> void:
			p.actor.head.rotation.x = -0.5
			for k in 2: p.actor.reach(k,Vector3((k*2-1)*0.13,0.85+0.16*sin(t*2.2+k*0.5+i),-0.42))
		crew.append(q)
		orders.append({"stage":"待命","key":"","id":-1,"time":0.0,"load":0,"prop":null,"wait":false})

func hint() -> String:
	return ["架子上有点播器，顺着垄一窝窝点，点完四棵自己就埋上土了","草比苗长得欢。架子上拿把锄头，见草就锄","背个背篓下地，掰满了倒进地头拖斗。葵盘一拧就下来","地歇着呢，开春再来"][farm.season()]

# ───────── 账 ─────────
## 一季一本，换了季就从头来。头一回来的时候，马婶他们已经干了些日子
func field() -> Dictionary:
	var d := book()
	var stamp: int = farm.day.next_season_day()
	if d.field.get("stamp",-1)!=stamp:
		var gone := clampi(91-(stamp-farm.day.date),0,91)
		d.field = {"stamp":stamp,"crew":0.0}
		for key in lands: d.field[key] = _blank(key)
		if farm.season()!=3: _crew_work(d.field,gone*Book.CREW)
	return d.field

func _blank(key: String) -> PackedByteArray:
	var a := PackedByteArray()
	a.resize(lands[key].nx*lands[key].n)
	return a

## 马婶他们从最西头一垄一垄往东干，留两成给短工
func _crew_work(f: Dictionary, much: float) -> void:
	f.crew += much
	while f.crew>=1:
		f.crew -= 1.0
		var at := next_cell(f)
		if at.is_empty(): return
		var a: PackedByteArray = f[at[0]]
		a[at[1]] = 2
		f[at[0]] = a

## 他们接下来干哪片：[哪块地, 第几片]
func next_cell(f: Dictionary) -> Array:
	for key in lands:
		var a: PackedByteArray = f[key]
		for i in int(a.size()*0.8): if a[i]==0: return [key,i]
	return []

func pass_time(h: float) -> void:
	if farm.season()<0: return
	var f := field()
	var hour: float = farm.day.hour
	if farm.season()!=3 and (h>5 or hour>=7 and hour<18):
		var much := h*Book.CREW/(24.0 if h>5 else 11.0)
		# 人走远或时间跳过数小时仍按账推进；在眼前则由工人走到那片、真的做完才记账。
		if near and h<=5 and crew.any(func(q): return q.present()):
			f.crew = minf(f.crew+much,100.0)
		else: _crew_work(f,much)
	if farm.awake: _draw_all()

func refresh() -> void:
	if farm.season()<0 or lands.size()<2: return
	var f := field()
	for key in lands:                         # 昨天点的种，今天出苗了
		var a: PackedByteArray = f[key]
		if f.get("day",-1)!=farm.day.date: for i in a.size(): if a[i]==1: a[i] = 2
		f[key] = a
	f.day = farm.day.date
	_draw_all()
	_show_load()

# ───────── 地里的活 ─────────
func looking(key: String) -> int:
	var q: Dictionary = lands[key]
	if player.target!=q.spot: return -1
	var p := to_local(player.ray.get_collision_point()-player.ray.global_basis.z*0.02)
	var x := clampi(floori((p.x-q.box.position.x)/q.dx),0,q.nx-1)
	var z := clampi(floori((p.z-q.box.position.y)/(q.dz*CELL)),0,q.n-1)
	return x*q.n+z

func middle(key: String, i: int) -> Vector3:
	var q: Dictionary = lands[key]
	return Vector3(q.box.position.x+(i/q.n+0.5)*q.dx,0.05,q.box.position.y+(i%q.n+0.5)*q.dz*CELL)

func _tool_() -> String: return ["点播器","锄头","背篓",""][farm.season()]
func _doing(key: String) -> String: return "点种" if farm.season()==0 else "锄草" if farm.season()==1 else "掰玉米" if key=="玉米" else "拧葵盘"

func _words(key: String) -> String:
	var i := looking(key)
	if i<0: return " "
	if farm.season()==3: return "地歇着，开春再种"
	var spot_: Node3D = lands[key].spot
	if farm.holding(spot_): return farm.bar(_doing(key))
	if field()[key][i]>0: return ["点过了，等着出苗","锄干净了","收过了"][farm.season()]
	if not farm.holds(_tool_()): return ["该点种了　地头架子上有点播器","该锄草了　地头架子上有锄头","熟透了　地头拿个背篓来收"][farm.season()]
	if farm.season()==2:
		if farm.hand.n>=FULL: return "背篓满了，倒进地头拖斗"
		if farm.hand.n>0 and farm.hand.what!=MODEL[key][1]: return "背篓里装的是%s，先倒了再收"%farm.hand.what
		return "按住　%s（%d/%d）"%[_doing(key),farm.hand.n,FULL]
	return "按住　"+_doing(key)

func _use(key: String) -> void:
	var i := looking(key)
	if i<0 or farm.season()==3 or field()[key][i]>0: return
	if not farm.holds(_tool_()): return farm.say(["空手点不了，点播器在地头架子上","空手薅不过来，锄头在地头架子上","掰下来没处放，地头有背篓"][farm.season()])
	if farm.season()==2 and (farm.hand.n>=FULL or farm.hand.n>0 and farm.hand.what!=MODEL[key][1]): return
	farm.hold(lands[key].spot,lands[key].hold,_finish.bind(key,i),func(k: int) -> void:
		Foley.play(player,[Foley.WOOD,Foley.DIG,Foley.SNIP][farm.season()],-11.0,1.0+0.05*(k%3)),0.4,func() -> bool: return looking(key)==i)

func _finish(key: String, i: int) -> void:
	var f := field()
	var a: PackedByteArray = f[key]
	if a[i]>0: return
	a[i] = 1 if farm.season()==0 else 2
	f[key] = a
	draw(key,i,a[i])
	if farm.season()==2:
		farm.hand.n += 2
		farm.hand.what = MODEL[key][1]
		farm.hand.title = "一背篓"+farm.hand.what
		farm.hand.mesh = pack(farm.hand.what,farm.hand.n)
		farm.hand.node.mesh = farm.hand.mesh
		return
	var t := today()
	t["大田"] = t.get("大田",0)+1
	if t["大田"]%LOT==0: farm.owe("老田","%s干了一片"%_doing(key),0.5,1.0)
	elif t["大田"]%LOT==LOT-2: farm.say("再来两窝就够一件",2)

func _dump() -> void:
	var n: int = farm.hand.n
	var what: String = farm.hand.what
	if n<=0: return
	farm.hand.n = 0
	farm.hand.what = ""
	farm.hand.title = "空背篓"
	farm.hand.mesh = pack("",0)
	farm.hand.node.mesh = farm.hand.mesh
	var t := today()
	t["斗"] = mini(t.get("斗",0)+n,100000)
	Foley.play(self,Foley.BLOCKS,-8.0,0.7,CART)
	_show_load()
	farm.owe("老田","%d 个%s倒进拖斗"%[n,what],0.9*n/FULL,1.0)

func _rack_words() -> String:
	if farm.empty(): return "" if farm.season()>1 or farm.season()<0 else "拿"+_tool_()
	return "把%s挂回去"%farm.hand.title if farm.hand.kind in ["点播器","锄头"] else ""

func _rack_use() -> void:
	if farm.empty(): farm.take_tool(_tool_())
	else: farm.clear()

# ───────── 摆出来 ─────────
func _draw_all() -> void:
	var f := field()
	for key in lands:
		var cells: PackedByteArray = f[key]
		for i in cells.size(): draw(key,i,cells[i])

func draw(key: String, i: int, done: int) -> void:
	var q: Dictionary = lands[key]
	var s: int = farm.season()
	var look: int = done+10*s
	if q.shown[i]==look: return
	q.shown[i] = look
	var tall: float = TALL[s]
	if s==0: tall = [0.0,0.07,0.22][done]
	elif s==2 and done: tall = 0.13             # 收过剩一截茬
	for k in CELL:
		var id: int = (i%q.n*CELL+k)*q.nx+i/q.n
		var t: Transform3D = q.base[id]
		if s==2 and done: t.basis = t.basis.scaled(Vector3(0.45,1,0.45))
		t.basis = Basis.from_scale(Vector3(minf(1,tall*4) if s==0 else 1.0,tall,minf(1,tall*4) if s==0 else 1.0))*t.basis
		q.node.multimesh.set_instance_transform(id,t)
	q.weeds.multimesh.set_instance_transform(i,weed_transform(key,i))

func weed_transform(key: String, i: int) -> Transform3D:
	var weed: bool = lands[key].shown[i]==10  # 夏天、还没锄过
	return Transform3D(Basis(Vector3.UP,0.2*sin(i*2.1)).scaled(Vector3.ONE if weed else Vector3.ZERO),middle(key,i))

func _show_load() -> void:
	var n: int = mini(today().get("斗",0),160)
	_load.visible = n>0
	if n<=0: return
	var step := ceili(n/16.0)
	_load.mesh = Art.kept(["拖斗里的",step],func(s: Shaper) -> void:
		var y := 0.04*step
		s.box(-0.88,0,-1.6,0.88,y,1.6,Shaper.PLAIN,Color("9c8038"))
		for i in 70: Art.item(s,"玉米",Vector3(s.rnd(-0.78,0.78),y+0.03,s.rnd(-1.5,1.5)),s.rnd(0,TAU)))

static func pack(what: String, n: int) -> Mesh: return Art.kept(["背篓",what,n],func(s: Shaper) -> void: _basket(s,what,n))

static func _basket(s: Shaper, what: String, n: int) -> void:
	s.lathe(Vector3.ZERO,[[0.0,0.02],[0.16,0.02],[0.27,0.42],[0.29,0.42],[0.18,0.0],[0.0,0.0]],16,Shaper.STRAW,Art.WICKER)
	for k in 7: s.tube(Vector3(0,0.03+k*0.055,0),Vector3(0,0.05+k*0.055,0),0.18+k*0.0155,0.183+k*0.0155,16,Shaper.STRAW,Shaper.dim(Art.WICKER,0.82 if k%2 else 1.05))
	if n<=0: return
	var y := 0.06+0.3*n/FULL
	s.tube(Vector3(0,0.03,0),Vector3(0,y,0),0.16,0.17+0.07*n/FULL,14,Shaper.PLAIN,Color("6d5a30"),true)
	for i in n:
		var a := i*2.4
		var r := 0.2*sqrt((i+0.5)/n)
		var o := Vector3(cos(a)*r,y+0.03,sin(a)*r)
		if what=="玉米": Art.item(s,"玉米",o,a)
		else:
			s.push(Transform3D(Basis.from_euler(Vector3(0.4*sin(a),a,0.5*cos(a*1.7))),o+Vector3.UP*0.02))
			s.tube(Vector3(0,-0.015,0),Vector3(0,0.012,0),0.085,0.095,12,Shaper.LEAF,Color("7f9a45"),true)
			s.tube(Vector3(0,0.012,0),Vector3(0,0.018,0),0.08,0.078,12,Shaper.SOIL,Color("33281e"),true)
			s.pop()


# ───────── 马婶和小武：锁定公用田片，亲自操作；秋收后抱篓送回拖斗 ─────────
func _reserved() -> Array:
	var cells := []
	for o in orders:
		if o.stage in ["去田片","干活"]: cells.append([o.key,o.id])
	return cells

func _crew_cell(f: Dictionary) -> Array:
	var busy := _reserved()
	for key in lands:
		var cells: PackedByteArray = f[key]
		for i in int(cells.size()*0.8):
			if cells[i]!=0 or [key,i] in busy: continue
			if farm.holding(lands[key].spot) and looking(key)==i: continue
			return [key,i]
	return []

func _reset_order(i: int) -> void:
	var o: Dictionary = orders[i]
	o.stage = "待命"
	o.id = -1
	o.key = ""
	o.load = 0
	o.time = 0.5
	o.wait = false
	crew[i].speed = 0
	if is_instance_valid(o.prop): o.prop.hide()

func _crew_walk(q: Person,o: Dictionary,to: Vector3,dt: float) -> bool:
	var gap := mine()-q.at
	var toward := to-q.at
	o.wait = absf(gap.y)<1.3 and Vector2(gap.x,gap.z).length()<0.85 and gap.dot(toward)>0
	if o.wait:
		q.speed = 0
		pose(q)
		return false
	return walk(q,to,1.12,dt)

func _crew_prop(q: Person,o: Dictionary) -> void:
	if not q.actor: return
	if not is_instance_valid(o.prop):
		var m := MeshInstance3D.new()
		q.actor.add_child(m)
		m.position = Vector3(0.18,0.99,-0.42)
		o.prop = m
	var m: MeshInstance3D = o.prop
	m.visible = q.present() and o.stage!="待命" and farm.season()!=3
	if not m.visible:
		q.handle.collision_layer = 2 if q.present() else 0
		return
	var mesh := pack(MODEL.get(o.key,["",""])[1] if o.load>0 else "",o.load) if farm.season()==2 else Art.tool_mesh(_tool_())
	if m.mesh!=mesh: m.mesh = mesh
	m.scale = Vector3.ONE*0.8
	if farm.season()==2:
		m.position = Vector3(0,0.84,-0.45)
		m.rotation = Vector3.ZERO
		q.actor.reach(0,Vector3(-0.19,1.0,-0.43))
		q.actor.reach(1,Vector3(0.19,1.0,-0.43))
	else:
		m.position = Vector3(0.14,1.02,-0.34)
		m.rotation.x = -0.38+0.27*sin(farm.clock*4.3) if o.stage=="干活" else -0.15
		q.actor.reach(0,Vector3(-0.04,0.95,-0.34))
		q.actor.reach(1,Vector3(0.18,1.14,-0.38))
	if o.stage=="干活": q.actor.head.rotation.x = -0.45
	q.handle.collision_layer = 0 if lands.has(o.key) and farm.holding(lands[o.key].spot) else 2

func _crew_finish(f: Dictionary,q: Person,o: Dictionary) -> void:
	if f.crew<1: return
	var key: String = o.key
	var id: int = o.id
	var a: PackedByteArray = f[key]
	if a[id]!=0 or (farm.holding(lands[key].spot) and looking(key)==id):
		o.stage = "待命"
		o.time = 0.4
		return
	f.crew -= 1.0
	a[id] = 1 if farm.season()==0 else 2
	f[key] = a
	draw(key,id,a[id])
	if farm.season()==2:
		o.load = 2
		f["crew_haul"] = f.get("crew_haul",0)+2
		o.stage = "送拖斗"
	else:
		o.stage = "待命"
		o.time = 0.6

func reset_crew() -> void:
	for i in orders.size(): _reset_order(i)

func _deposit_crew(n: int) -> void:
	var ledger: Dictionary = book().field
	var delivered := mini(n,ledger.get("crew_haul",0))
	if delivered<=0: return
	ledger["crew_haul"] = ledger.get("crew_haul",0)-delivered
	today()["斗"] = mini(today().get("斗",0)+delivered,100000)
	_show_load()

func leave() -> void:
	# 离开视野或读档重建时，已摘未入斗的公用货物按账接续，不消失、不重复计件。
	_deposit_crew(int(book().field.get("crew_haul",0)))
	for i in orders.size(): _reset_order(i)
	_show_load()

func tick(dt: float) -> void:
	var f := field()
	if f.stamp!=_crew_stamp:
		_crew_stamp = f.stamp
		for i in orders.size(): _reset_order(i)
	if farm.season()==3: return
	for i in crew.size():
		var q := crew[i]
		var o: Dictionary = orders[i]
		if not q.present(): continue
		if o.stage in ["去田片","干活"] and (f[o.key][o.id]!=0 or (farm.holding(lands[o.key].spot) and looking(o.key)==o.id)):
			_reset_order(i)
		match o.stage:
			"待命":
				o.time -= dt
				if o.time<=0 and f.crew>=_reserved().size()+1:
					var a := _crew_cell(f)
					if a.size()==2:
						o.key = a[0]
						o.id = a[1]
						o.stage = "去田片"
			"去田片":
				var target: Vector3 = middle(o.key,o.id)+Vector3(lands[o.key].dx*0.48,0,0)
				if _crew_walk(q,o,target,dt):
					o.stage = "干活"
					o.time = 2.1
					q.face = PI/2
					q.yaw = q.face
					pose(q)
			"干活":
				o.time -= dt
				if o.time<=0:
					_crew_finish(f,q,o)
			"送拖斗":
				if _crew_walk(q,o,CART+Vector3(-1.65,0.03,0),dt):
					_deposit_crew(int(o.load))
					Foley.play(self,Foley.BLOCKS,-11.0,0.8,CART)
					_reset_order(i)
		_crew_prop(q,o)
