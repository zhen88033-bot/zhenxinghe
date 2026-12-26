extends "res://脚本/农活.gd"
## 鱼塘：撒料看鱼抢食；跟于叔一人一头拉大网，沿着塘埂走到东头，收了网拿抄网一条条捞。冬天封了冰，凿眼增氧，别让鱼闷着。
const W := 21.0              ## 水面半长
const D := 9.5               ## 水面半宽
const LEVEL := 0.42
const TOP := 0.72
const START := -17.0
const END := 16.0
const FEEDS := 5
const HOLES := 5
const HAUL := 8

var boss: Person
var net := ""                # 空、"拉"、"捞"
var _pull := START           # 网拉到哪儿了
var _netting := ImmediateMesh.new()
var _net_node: MeshInstance3D
var _rope: StaticBody3D
var _edge: StaticBody3D
var _scoop: StaticBody3D
var _tank: StaticBody3D
var _left := 0
var _kept := 0
var _jumps := []             # 蹦起来的鱼：[节点, 起点, 秒, 往哪边]
var _rings: Array[MeshInstance3D] = []
var _ring := 0
var _ice: StaticBody3D
var _holes := []
var _feed_t := 0.0

func build() -> void:
	reach = 34
	var s := Shaper.new(981)
	var c := Color("8a7452")
	# 塘埂：里外两面坡、顶上能走
	var rings := [[W+3.6,D+3.6,0.0],[W+2.0,D+2.0,TOP],[W+0.6,D+0.6,TOP],[W-0.8,D-0.8,0.0]]
	for k in 3:
		var a: Array = rings[k]
		var b: Array = rings[k+1]
		for e: float in [-1,1]:
			var nz := Vector3(0,1,0) if k==1 else Vector3(0,1,e*(1 if k==0 else -1)).normalized()
			s.quad(Vector3(-a[0],a[2],e*a[1]),Vector3(a[0],a[2],e*a[1]),Vector3(b[0],b[2],e*b[1]),Vector3(-b[0],b[2],e*b[1]),nz,Shaper.SOIL,c)
			var nx := Vector3(0,1,0) if k==1 else Vector3(e*(1 if k==0 else -1),1,0).normalized()
			s.quad(Vector3(e*a[0],a[2],-a[1]),Vector3(e*a[0],a[2],a[1]),Vector3(e*b[0],b[2],b[1]),Vector3(e*b[0],b[2],-b[1]),nx,Shaper.SOIL,c)
	s.box(-W,0,-D,W,0.02,D,Shaper.SOIL,Color("4a4030"),{ny=null})
	var bank := MeshInstance3D.new()
	bank.name = "塘埂"
	bank.mesh = s.mesh()
	add_child(bank)
	var solid := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = bank.mesh.create_trimesh_shape()
	(cs.shape as ConcavePolygonShape3D).backface_collision = true
	solid.add_child(cs)
	bank.add_child(solid)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(W*2+0.4,D*2+0.4)
	plane.material = load("res://资源/水面.tres")
	water.mesh = plane
	water.position.y = LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# 埂上的草、伸进水里的木台、料房、增氧的水车
	var g := Shaper.new(982)
	for i in 260:
		var side := i%4
		var u := g.rnd(-1,1)
		var o := Vector3(u*(W+1.4),TOP-0.02,(D+0.55)*(1 if side==0 else -1)) if side<2 else Vector3((W+0.55)*(1 if side==2 else -1),TOP-0.02,u*(D+1.2))
		for k in 3: g.blade(o+Vector3(g.rnd(-0.1,0.1),0,g.rnd(-0.1,0.1)),g.rnd(0,TAU),g.rnd(0.2,0.55),0.013,1.2,0.4,g.vary(Color("7f8f4a"),0.2),0.4,2)
	put(g,"塘边草",60,false)
	var p := Shaper.new(983)
	for i in 14: p.solid_box(-1.0,TOP+0.02,-D-2.2+i*0.42,1.0,TOP+0.08,-D-1.82+i*0.42,Shaper.GREY_WOOD,p.vary(Color("8a7458"),0.12))
	for x: float in [-0.9,0.9]: for z: float in [-D-0.4,-D+1.4,-D+3.4]: p.tube(Vector3(x,0,z),Vector3(x,TOP+0.5,z),0.06,0.055,8,Shaper.GREY_WOOD,Color("7a6448"),true)
	p.at(-12,0,-D-6.6)
	p.wall_x(-2.2,2.2,1.6,0.2,0,2.4,[[-0.5,0.5,0,2.0]],Shaper.BRICK,Shaper.C.brick2)
	p.wall_x(-2.2,2.2,-1.6,0.2,0,2.4,[],Shaper.BRICK,Shaper.C.brick2)
	for x: float in [-2.1,2.1]: p.wall_z(-1.5,1.5,x,0.2,0,2.4,[],Shaper.BRICK,Shaper.C.brick2)
	p.solid_box(-2.5,2.4,-1.9,2.5,2.52,2.4,Shaper.METAL,Color("4d7fa8"))
	p.pop()
	for i in 3:
		p.at(-8.8+0.5*i,0,-D-5.0,i*0.8)
		Art._load(p,"食桶")
		p.pop()
	Art.rack(p,-6.2,-D-5.2,0,["抄网","冰镩","抄网"])
	# 装活鱼的大桶
	p.lathe(Vector3(W-1.5,0,-D-5.0),[[0.0,0.02],[0.85,0.02],[0.9,1.0],[0.96,1.0],[0.96,0.96],[0.93,0.0],[0.0,0.0]],24,Shaper.GLOSS,Color("3f7fae"))
	p.tube(Vector3(W-1.5,0.7,-D-5.0),Vector3(W-1.5,0.78,-D-5.0),0.88,0.88,24,Shaper.GLOSS,Color("4f7480"),true)
	p.col(W-2.35,0,-D-5.85,W-0.65,1.0,-D-4.15)
	put(p,"塘边",0)
	plaque("水深危险",Vector3(-10.75,1.55,-D-4.84),0.26,1.25,Color("a83226"))
	spot(Vector3(-8.3,0,-D-5.0),Vector3(1.7,0.7,0.8),func() -> String: return "提一桶鱼食" if farm.empty() and not farm.frozen() else "把桶放回去" if farm.holds("食桶") else "",func() -> void:
		if farm.empty(): farm.take_load("食桶","鱼食")
		else: farm.clear())
	spot(Vector3(-6.65,0,-D-5.0),Vector3(0.5,1.4,0.7),func() -> String: return "拿抄网" if farm.empty() else "把抄网靠回去" if farm.holds("抄网") else "",func() -> void:
		if farm.empty(): farm.take_tool("抄网")
		else: farm.clear())
	spot(Vector3(-6.1,0,-D-5.0),Vector3(0.45,1.4,0.7),func() -> String: return "拿冰镩" if farm.empty() else "把冰镩靠回去" if farm.holds("冰镩") else "",func() -> void:
		if farm.empty(): farm.take_tool("冰镩")
		else: farm.clear())
	_edge = spot(Vector3(0,TOP-0.2,-D+3.4),Vector3(2.4,1.2,0.5),func() -> String: return ("撒一把鱼食（%d/%d）"%[today().get("喂",0),FEEDS] if today().get("喂",0)<FEEDS else "喂够了，再撒要浑水") if farm.holds("食桶") else "",_feed)
	_net_node = MeshInstance3D.new()
	_net_node.mesh = _netting
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_net_node.material_override = mat
	_net_node.custom_aabb = AABB(Vector3(-W-4,-1,-D-4),Vector3(W*2+8,4,D*2+8))
	add_child(_net_node)
	_rope = spot(Vector3(START,TOP,D+1.3),Vector3(1.1,0.8,1.1),func() -> String: return "攥住网绳，跟于叔一起拉" if net=="" and farm.empty() and _can_net() else "",_grab)
	_scoop = spot(Vector3(END+2.0,0.2,D-2.2),Vector3(3.4,1.3,4.2),func() -> String: return "" if net!="捞" else "捞！还有 %d 条"%_left if farm.holds("抄网") else "鱼都兜在这儿了　去北边架上拿抄网",_dip)
	_tank = spot(Vector3(W-1.5,0,-D-5.0),Vector3(2.0,1.3,2.0),func() -> String: return "",func() -> void: pass)
	for i in 14:
		var r := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.9
		torus.outer_radius = 1.0
		torus.rings = 24
		torus.ring_segments = 4
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.75,0.86,0.9,0.5)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		torus.material = rm
		r.mesh = torus
		r.hide()
		r.set_meta("t",9.0)
		add_child(r)
		_rings.append(r)
	_ice = StaticBody3D.new()
	var ics := CollisionShape3D.new()
	ics.shape = BoxShape3D.new()
	ics.shape.size = Vector3(W*2+0.4,0.3,D*2+0.4)
	ics.position.y = LEVEL-0.15
	_ice.add_child(ics)
	add_child(_ice)
	for i in HOLES:
		var at := Vector3(-15+7.4*i,LEVEL,3.2*sin(i*2.3))
		var m := Art.show(Art.kept("冰眼",func(w: Shaper) -> void:
			w.tube(Vector3(0,0.002,0),Vector3(0,0.008,0),0.34,0.34,14,Shaper.GLOSS,Color("16242a"),true)
			for k in 18: w.ell(Vector3(cos(k*0.349)*0.42,0.03,sin(k*0.349)*0.42),Vector3(0.07,0.045,0.06),5,4,Shaper.GLOSS,w.vary(Color("cfe0e8"),0.08),0.01)),60)
		add_child(m)
		m.position = at
		var flag := Art.show(Art.kept("冰眼桩",func(w: Shaper) -> void:
			w.box(-0.015,0,-0.015,0.015,0.6,0.015,Shaper.WOOD,Art.WOOD)
			w.box(0.015,0.44,-0.004,0.2,0.58,0.004,Shaper.CLOTH,Color("c8322a"))),90)
		add_child(flag)
		flag.position = at+Vector3(0.6,0,0)
		_holes.append([m,flag,null])
		_holes[i][2] = spot(at-Vector3(0,0.05,0),Vector3(1.0,0.5,1.0),_hole_words.bind(i),_hole_use.bind(i))
	refresh()

func staff() -> void:
	boss = person("于叔",false,"卖羊肉的",50,Vector3(-3.0,0.02,-D-5.0),0,func() -> String: return boss_words("于叔"),func() -> void:
		if settle(boss): return
		if farm.frozen(): farm.say("于叔：塘封了冰，鱼在底下憋得慌。拿冰镩把插红旗那几处凿开，透透气",6)
		elif not _can_net(): farm.say("于叔：今天拉过网了，让鱼缓缓。料桶在那边，上木台撒去" if today().get("网",false) else "于叔：拉网得趁早上六点到下午五点",5)
		else: farm.say("于叔：你去南边塘埂西头攥住网绳，我拽北边，咱俩一齐往东走",6))

func _can_net() -> bool: return not farm.frozen() and not today().get("网",false) and boss.actor!=null and farm.day.hour>=6 and farm.day.hour<17

# ───────── 喂鱼 ─────────
func _feed() -> void:
	var t := today()
	if not farm.holds("食桶") or t.get("喂",0)>=FEEDS or _feed_t>0: return
	t["喂"] = t.get("喂",0)+1
	_feed_t = 1.0
	var at := Vector3(randf_range(-2.5,2.5),LEVEL,-D+randf_range(5,7.5))
	for i in 5: _splash(at+Vector3(randf_range(-1.3,1.3),0,randf_range(-1.3,1.3)),i<3,i*0.18)
	Foley.play(self,Foley.SPLASH,-6.0,1.0,at)
	if t["喂"]==FEEDS:
		farm.clear()
		farm.owe("于叔","喂完鱼",0.9)

func _splash(at: Vector3, fish: bool, late := 0.0) -> void:
	var r := _rings[_ring]
	_ring = (_ring+1)%_rings.size()
	r.position = at+Vector3.UP*0.01
	r.set_meta("t",-late)
	if fish:
		var f := Art.show(Art.fish(),50)
		add_child(f)
		f.hide()
		f.scale = Vector3.ONE*1.5
		_jumps.append([f,at,-late,randf()*TAU])

# ───────── 拉网 ─────────
func _grab() -> void:
	if net!="" or not farm.empty() or not _can_net(): return
	if not farm.take({kind="网绳",title="网绳",mesh=Art.kept("网绳",func(s: Shaper) -> void:
		s.path([Vector3(-0.25,0.16,-0.1),Vector3(0.0,0.2,0.0),Vector3(0.25,0.16,0.1)],0.02,8,Shaper.STRAW,Color("d8cfa8"))),two=true}): return
	net = "拉"
	_pull = START
	boss.set_meta("回",false)
	farm.say("于叔：走！别太快，跟我齐着",3)

func _tick_net(dt: float) -> void:
	if net=="拉":
		if not farm.holds("网绳"):
			net = ""
			_netting.clear_surfaces()
			farm.say("于叔：哎，绳子怎么撒了？来，从西头再起一网",3)
			return
		var me := mine()
		var want := clampf(me.x,_pull,END)
		if absf(me.z-(D+1.3))>3.2: want = _pull      # 下了塘埂，网就不走了
		_pull = move_toward(_pull,want,dt*2.0)
		walk(boss,Vector3(_pull,TOP,-D-1.3),2.2,dt)
		if fmod(farm.clock,1.7)<dt: _splash(Vector3(_pull+randf_range(0.5,3),LEVEL,randf_range(-D,D)*0.8),randf()<0.6)
		if _pull>=END-0.2:
			net = "捞"
			_left = HAUL
			_kept = 0
			farm.clear()
			farm.say("于叔：兜住了！网别松，拿抄网捞",4)
		_draw_net(Vector3(_pull,TOP+0.35,-D-1.1),Vector3(maxf(_pull,minf(me.x,END)),TOP+0.35,D+1.1),6.0)
	elif net=="捞":
		_draw_net(Vector3(END,TOP+0.35,-D-1.1),Vector3(END,TOP+0.35,D+1.1),2.5)
		if fmod(farm.clock,0.7)<dt: _splash(Vector3(END+randf_range(1,3.4),LEVEL,randf_range(D-4,D-0.8)),true)
	elif boss.actor and boss.present() and boss.at.distance_to(boss.home)>0.2:
		var to := boss.home
		if boss.at.z>-D-3.2: to = Vector3(boss.at.x,0.02,-D-4.0)
		walk(boss,to,1.5,dt)
	else: boss.speed = 0

func _dip() -> void:
	if net!="捞" or not farm.holds("抄网") or _feed_t>0: return
	_feed_t = 0.7
	farm._swing = 1.0
	_left -= 1
	_kept += 1
	Foley.play(self,Foley.SPLASH,-5.0,1.1,_scoop.position)
	var from: Vector3 = farm.to_local(to_global(Vector3(END+2,LEVEL,D-1.8)))
	farm.toss("鲤鱼",from,farm.to_local(to_global(Vector3(W-1.5,0.8,-D-5.0))))
	if _left<=0:
		net = ""
		_netting.clear_surfaces()
		today()["网"] = true
		var shelf: Dictionary = player.life.data.pantry
		var old: int = shelf.get("鲤鱼",{"liang":0}).liang
		shelf["鲤鱼"] = {"liang":mini(999,old+18),"fresh":1.0}
		farm.owe("于叔","一网 %d 条。于叔塞给你一条大的，带回家炖"%HAUL,2.8)

## 网：北头在于叔手里，南头在你手里，中间往后兜着
func _draw_net(a: Vector3, b: Vector3, bag: float) -> void:
	_netting.clear_surfaces()
	var pts := []
	for i in 33:
		var k := i/32.0
		var p := a.lerp(b,k)
		p.x -= sin(k*PI)*bag
		p.y = lerpf(LEVEL+0.05,p.y,pow(absf(k*2-1),8))
		pts.append(p)
	_netting.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i+1]
		var line := func(u: Vector3, v: Vector3, w: float, c: Color) -> void:
			var up := Vector3.UP*w
			for m: Vector3 in [u-up,v-up,v+up,u-up,v+up,u+up]:
				_netting.surface_set_color(c)
				_netting.surface_add_vertex(m)
		line.call(p,q,0.018,Color("d8cfa8"))
		line.call(p-Vector3.UP*0.3,q-Vector3.UP*0.3,0.006,Color("4f7f6a"))
		if i%2==0:   # 浮子
			for r in 2:
				var side := Vector3(0.09,0,0) if r==0 else Vector3(0,0,0.09)
				var m := (p+q)/2+Vector3.UP*0.03
				for v: Vector3 in [m-side-Vector3.UP*0.06,m+side-Vector3.UP*0.06,m+side+Vector3.UP*0.06,m-side-Vector3.UP*0.06,m+side+Vector3.UP*0.06,m-side+Vector3.UP*0.06]:
					_netting.surface_set_color(Color("e8e2d0") if i%4 else Color("c8322a"))
					_netting.surface_add_vertex(v)
	_netting.surface_end()

# ───────── 冰 ─────────
func _hole_words(i: int) -> String:
	if i in today().get("冰",[]): return "眼凿开了，底下有鱼凑过来换气"
	if not farm.holds("冰镩"): return "插着红旗，该凿个透气的眼　拿冰镩来"
	return farm.bar("凿冰") if farm.holding(_holes[i][2]) else "按住　凿冰眼"

func _hole_use(i: int) -> void:
	if i in today().get("冰",[]) or not farm.holds("冰镩"): return
	farm.hold(_holes[i][2],3.4,func() -> void:
		var t := today()
		if not t.has("冰"): t["冰"] = []
		t["冰"].append(i)
		refresh()
		Foley.play(player,Foley.SPLASH,-6.0)
		farm.owe("于叔","凿开一个冰眼",0.75),func(_k: int) -> void: Foley.play(player,Foley.HIT,-7.0,1.4),0.65)

func refresh() -> void:
	if not _ice: return
	var cold: bool = farm.frozen()
	_ice.collision_layer = 1 if cold else 0
	for i in _holes.size():
		_holes[i][0].visible = cold and i in today().get("冰",[])
		_holes[i][1].visible = cold
		_holes[i][2].collision_layer = 2 if cold else 0

func leave() -> void:
	if net!="":
		net = ""
		_netting.clear_surfaces()
		if farm.holds("网绳"): farm.clear()
	if boss:
		boss.at = boss.home
		boss.speed = 0
	player.stride = 1.0

func tick(dt: float) -> void:
	_feed_t = maxf(0,_feed_t-dt)
	_tick_net(dt)
	for r in _rings:
		var t: float = r.get_meta("t")+dt
		r.set_meta("t",t)
		r.visible = t>0 and t<1.6 and not farm.frozen()
		if r.visible:
			r.scale = Vector3(0.15+t*0.75,0.12,0.15+t*0.75)
			r.transparency = t/1.6
	for j in _jumps.duplicate():
		j[2] += dt
		var k: float = j[2]/0.75
		j[0].visible = k>0
		if k>=1:
			j[0].queue_free()
			_jumps.erase(j)
			continue
		if k<0: continue
		var d := Vector3(cos(j[3]),0,-sin(j[3]))
		j[0].position = j[1]+d*(k-0.5)*0.9+Vector3.UP*(sin(k*PI)*0.65-0.05)
		j[0].rotation = Vector3(0,j[3],lerpf(0.95,-0.95,k))
	# 下水蹚着走，慢
	var p := mine()
	var wet: bool = absf(p.x)<W and absf(p.z)<D and p.y<LEVEL-0.12 and not farm.frozen()
	player.stride = 0.5 if wet else 1.0 if player.stride==0.5 else player.stride
	if wet and Vector2(player.velocity.x,player.velocity.z).length()>0.5 and fmod(farm.clock,0.55)<dt:
		_splash(Vector3(p.x,LEVEL,p.z),false)
		Foley.play(player,Foley.SPLASH,-13.0,1.2)
