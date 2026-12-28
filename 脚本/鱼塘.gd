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
const LANDING := Vector3(19.4,TOP,D+1.26)
const LIVE_TANK := Vector3(W-1.5,0,-D-5.0)
const AERATOR := Vector3(12.7,0.81,-D+0.22)
var _paddles: MeshInstance3D
var _aerator_handle: StaticBody3D
var _aerator_label: Label3D
var _spray_in := 0.0

var boss: Person
var net := ""                # 空、"拉"、"捞"
var _pull := START           # 网拉到哪儿了
var _netting := ImmediateMesh.new()
var _net_node: MeshInstance3D
var _rope: StaticBody3D
var _edge: StaticBody3D
var _scoop: StaticBody3D
var _tank: StaticBody3D
var _basket_spot: StaticBody3D
var _landing_basket: MeshInstance3D
var _live_fish: Array[MeshInstance3D] = []
var _catch_day := -1
var _left := 0
var _kept := 0
var _jumps := []             # 蹦起来的鱼：[节点, 起点, 秒, 往哪边]
var _rings: Array[MeshInstance3D] = []
var _ring := 0
var _ice: StaticBody3D
var _pond_water := ShaderMaterial.new()
var _holes := []
var _feed_t := 0.0
var _crew_timer := 0.0
var _crew_carry: MeshInstance3D
var _crew_way := 0
var _crew_day := -1

func build() -> void:
	reach = 34
	var s := Shaper.new(981)
	# 塘埂：里外两面坡、顶上能走
	var rings := [[W+3.6,D+3.6,0.0],[W+2.0,D+2.0,TOP],[W+0.6,D+0.6,TOP],[W-0.8,D-0.8,0.0]]
	for k in 3:
		var c: Color = [Color("857b59"),Color("978366"),Color("5d5940")][k]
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
	_pond_water.shader = preload("res://着色器/农场塘水.gdshader")
	_pond_water.set_shader_parameter("ripple_tex",Dress.GRAIN)
	_pond_water.set_shader_parameter("half_size",plane.size*0.5)
	plane.material = _pond_water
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
	# 蒲草只布在内坡的几个草丛，空出木台、拉网线与捞鱼口。
	for patch in [Vector2(-14,-8.9),Vector2(-7,-9.1),Vector2(6,-9.2),Vector2(-9,9.18),Vector2(2,9.12),Vector2(20.45,-2.9)]:
		for i in 28:
			var at := Vector3(patch.x+g.rnd(-1.4,1.4),LEVEL-0.12,patch.y+g.rnd(-0.35,0.35))
			var tall := g.rnd(0.5,0.98)
			for j in 3: g.blade(at,g.rnd(0,TAU),tall,0.021,0.65,0.43,g.vary(Color("77864a"),0.19),0.31,3)
			if i%4==0:
				g.tube(at,at+Vector3.UP*tall,0.01,0.009,5,Shaper.LEAF,Color("697244"))
				g.tube(at+Vector3.UP*tall,at+Vector3.UP*(tall+0.17),0.027,0.023,7,Shaper.WOOD,Color("664b2d"),true)
	var rushes := put(g,"蒲草与岸草",75,false)
	Dress.wind(rushes,LEVEL-0.12,0.98)
	var shore := Shaper.quick(984)
	for z: float in [-1,1]:
		for x in [-18.2,-10.0,3.0,8.1,16.2]:
			for i in 12:
				var at := Vector3(x+shore.rnd(-1.4,1.4),LEVEL+shore.rnd(-0.02,0.11),z*(D+shore.rnd(-0.24,0.38)))
				var span := shore.rnd(0.12,0.38)
				shore.ell(at,Vector3(span,span*0.58,span*0.76),7,5,Shaper.CONCRETE,shore.vary(Color("7c7964"),0.24),0.022)
	put(shore,"护坡散石",75)
	var p := Shaper.new(983)
	_dock(p)
	for side: float in [-1,1]: Dress.dock_edge(p,-D-1.96,side)
	for x in [-9.7,-7.6]:
		Dress.headland(p,Rect2(x-0.85,-D-6.9,1.69,3.07),0.048)
	for i in 7:
		var x := -10.0+i*0.49
		p.box(x,0,-D-4.05,x+0.36,0.04,-D-3.28,Shaper.SLAB,p.vary(Color("a19c85"),0.1),{ny=null})
	p.at(-12,0,-D-6.6)
	p.wall_x(-2.2,2.2,1.6,0.2,0,2.4,[[-0.5,0.5,0,2.0]],Shaper.BRICK,Shaper.C.brick2)
	p.wall_x(-2.2,2.2,-1.6,0.2,0,2.4,[],Shaper.BRICK,Shaper.C.brick2)
	for x: float in [-2.1,2.1]: p.wall_z(-1.5,1.5,x,0.2,0,2.4,[],Shaper.BRICK,Shaper.C.brick2)
	p.slope(Vector3(-2.49,2.41,2.17),Vector3(4.98,0,0),Vector3(0,0.44,-4.03),Color("5e7883"),0.08,Shaper.CORRUGATED)
	p.tube(Vector3(-2.47,2.42,2.17),Vector3(2.47,2.42,2.17),0.058,0.058,9,Shaper.SATIN_STEEL,Color("747d77"))
	p.path([Vector3(2.29,2.42,2.17),Vector3(2.22,2.23,1.74),Vector3(2.22,0.24,1.74),Vector3(2.33,0.13,1.85)],0.044,9,Shaper.SATIN_STEEL,Color("7c8882"))
	p.pop()
	for i in 3:
		p.at(-8.8+0.5*i,0,-D-5.0,i*0.8)
		Art._load(p,"食桶")
		p.pop()
	Art.rack(p,-6.2,-D-5.2,0,["抄网","冰镩","抄网"])
	# 蓝桶用木垫压在清理台上。拉网的塘埂到暂养桶之间留着搬筐的空面。
	Dress.headland(p,Rect2(LIVE_TANK.x-2.4,LIVE_TANK.z-1.7,4.8,4.5),0.045,Color("9e967d"))
	for x in [-0.79,0.79]:
		p.box(LIVE_TANK.x+x-0.12,0.045,LIVE_TANK.z-1.03,LIVE_TANK.x+x+0.12,0.094,LIVE_TANK.z+1.03,Shaper.GREY_WOOD,Color("766454"))
	for i in 8:
		var d := i*0.34
		p.box(LIVE_TANK.x-1.46+d,0.047,LIVE_TANK.z+1.49,LIVE_TANK.x-1.24+d,0.078,LIVE_TANK.z+2.42,Shaper.GREY_WOOD,p.vary(Color("86765a"),0.12))
	var light_at := LIVE_TANK+Vector3(-1.66,0,-0.2)
	p.solid_box(light_at.x-0.082,0,light_at.z-0.082,light_at.x+0.082,2.78,light_at.z+0.082,Shaper.GREY_WOOD,Color("73624d"))
	p.tube(light_at+Vector3(0,2.69,0),light_at+Vector3(0.65,2.69,0),0.038,0.038,8,Shaper.METAL,Dress.STEEL)
	Dress.lamp(self,light_at+Vector3(0.69,2.61,0),5.4,0.91)
	# 装活鱼的大桶
	p.lathe(Vector3(W-1.5,0,-D-5.0),[[0.0,0.02],[0.85,0.02],[0.9,1.0],[0.96,1.0],[0.96,0.96],[0.93,0.0],[0.0,0.0]],24,Shaper.GLOSS,Color("3f7fae"))
	p.tube(Vector3(W-1.5,0.7,-D-5.0),Vector3(W-1.5,0.78,-D-5.0),0.88,0.88,24,Shaper.GLOSS,Color("4f7480"),true)
	p.col(W-2.35,0,-D-5.85,W-0.65,1.0,-D-4.15)
	put(p,"塘边",0)
	_intake()
	plaque("活鱼暂养",LIVE_TANK+Vector3(0,0.60,0.956),0.16,0.96,Color("375c66"))
	Dress.lamp(self,Vector3(-12,2.31,-D-4.35),5.35,0.86)
	_build_aerator()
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
	_landing_station()
	_tank = spot(LIVE_TANK+Vector3(0,0.94,0),Vector3(1.76,0.43,1.76),_tank_words,_tank_use)
	for i in 4:
		var fish := Art.show(Art.fish(),35)
		fish.scale = Vector3.ONE*0.91
		add_child(fish)
		fish.hide()
		_live_fish.append(fish)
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

func _landing_station() -> void:
	var s := Shaper.quick(991)
	s.at(LANDING.x,LANDING.y,LANDING.z)
	for i in 6:
		var z := -0.67+i*0.221
		s.box(-0.72,0,z,0.72,0.055,z+0.206,Shaper.GREY_WOOD,s.vary(Color("7f6848"),0.12))
	for x in [-0.67,0.67]:
		s.box(x-0.06,-0.15,-0.66,x+0.06,0.025,0.68,Shaper.GREY_WOOD,Art.WOOD)
	s.pop()
	put(s,"收网落鱼台",65)
	var guide := Shaper.quick(992)
	guide.solid_box(-0.06,0,-0.04,0.06,1.31,0.04,Shaper.GREY_WOOD,Color("75634c"))
	put(guide,"收网牌桩",70).position = LANDING+Vector3(-0.95,0,-0.57)
	plaque("收网落鱼台",LANDING+Vector3(-0.95,1.05,-0.51),0.14,1.06,Color("587264"))
	_landing_basket = Art.show(_wet_basket(),55)
	_landing_basket.position = LANDING+Vector3.UP*0.06
	add_child(_landing_basket)
	_basket_spot = spot(LANDING+Vector3.UP*0.06,Vector3(0.86,0.55,0.59),_landing_words,_carry_catch)

static func _wet_basket() -> Mesh:
	return Art.kept("收网活鱼筐",func(s: Shaper) -> void:
		s.lathe(Vector3.ZERO,[[0,0],[0.34,0],[0.40,0.26],[0.39,0.30],[0.35,0.30],[0.32,0.035],[0,0.035]],24,Shaper.WOOD,Color("7c5c41"))
		for y in [0.05,0.21,0.28]:
			var r: float = lerpf(0.34,0.40,y/0.28)
			s.tube(Vector3(0,y,0),Vector3(0,y+0.024,0),r+0.017,r+0.017,24,Shaper.METAL,Color("676a5c"))
		for x in [-0.38,0.38]:
			s.path([Vector3(x,0.21,-0.12),Vector3(x*1.22,0.23,-0.12),Vector3(x*1.22,0.23,0.12),Vector3(x,0.21,0.12)],0.023,7,Shaper.STRAW,Dress.CREAM)
		s.tube(Vector3(0,0.082,0),Vector3(0,0.088,0),0.32,0.32,23,Shaper.GLOSS,Color("45656a"),true)
		for i in 3:
			var p := Vector3(-0.13+i*0.13,0.088,0.038*sin(i*2.0))
			s.ell(p,Vector3(0.046,0.068,0.135),10,6,Shaper.GLOSS,Color("9a9c78"))
			s.ell(p+Vector3(0,0.0,-0.12),Vector3(0.034,0.025,0.077),7,5,Shaper.GLOSS,Color("6f775d")))

func _catch_waiting() -> bool:
	return not farm.frozen() and today().get("网",false) and not today().get("活鱼入桶",false)

func _landing_words() -> String:
	return "抱起活鱼筐" if _catch_waiting() and farm.empty() and not _catch_on_ground() else ""

func _carry_catch() -> void:
	if _landing_words().is_empty(): return
	if farm.take({kind="活鱼筐",title="活鱼筐",mesh=_wet_basket(),two=true,day=farm.day.date}):
		_show_landing()
		farm.say("沿塘埂把鱼送到北岸蓝色暂养桶")

func _catch_on_ground() -> bool:
	for drop in farm.drops:
		if drop[0].kind=="活鱼筐" and drop[0].day==farm.day.date: return true
	return false

func _expire_catch() -> void:
	_catch_day = farm.day.date
	for drop in farm.drops.duplicate():
		if drop[0].kind=="活鱼筐" and (drop[0].day!=_catch_day or farm.frozen()):
			farm._drop_gone(drop)
	if farm.holds("活鱼筐") and (farm.hand.day!=_catch_day or farm.frozen()): farm.clear()

func _show_landing() -> void:
	_landing_basket.visible = (_catch_waiting() or _kept>0 and net=="捞") and not farm.holds("活鱼筐") and not _catch_on_ground()
	_basket_spot.collision_layer = 2 if _landing_basket.visible and _catch_waiting() else 0

func _tank_words() -> String:
	if _catch_waiting() and farm.holds("活鱼筐") and farm.hand.day==farm.day.date:
		return farm.bar("倒鱼进暂养桶") if farm.holding(_tank) else "按住　倒鱼进暂养桶"
	return "活鱼已经入桶" if today().get("活鱼入桶",false) and farm.empty() else ""

func _tank_use() -> void:
	if not _catch_waiting() or not farm.holds("活鱼筐") or farm.hand.day!=farm.day.date: return
	var valid := func() -> bool: return _catch_waiting() and farm.holds("活鱼筐") and farm.hand.day==farm.day.date
	farm.hold(_tank,1.6,func() -> void:
		# 一网八条已有一条交给玩家；暂养桶实际收到其余七条。
		if not Book.publish(player.life,"farm_fish","fish",HAUL-1,"fish_tank",floori(farm.now())): return
		today()["活鱼入桶"] = true
		farm.clear()
		_show_landing()
		Foley.play(self,Foley.SPLASH,-5.0,1.0,LIVE_TANK)
		farm.owe("于叔","把活鱼送进暂养桶",0.7),Callable(),0.6,valid)

func _dock(s: Shaper) -> void:
	var start := -D-2.2
	for x: float in [-0.67,0.67]:
		s.box(x-0.075,TOP-0.13,start,x+0.075,TOP+0.02,start+5.86,Shaper.GREY_WOOD,Color("75604a"))
	for i in 14:
		var z := start+i*0.42
		var top := TOP+0.08+s.rnd(-0.009,0.009)
		var half := s.rnd(0.96,1.0)
		var tint := s.vary(Color("a18a6b") if i%4==0 else Color("897459"),0.17)
		s.solid_box(-half,TOP+0.02,z,half,top,z+s.rnd(0.37,0.407),Shaper.GREY_WOOD,tint)
		for x: float in [-0.67,0.67]:
			s.tube(Vector3(x,top,z+0.23),Vector3(x,top+0.005,z+0.23),0.023,0.022,8,Shaper.METAL,Color("59554c"),true)
	for x: float in [-0.88,0.88]:
		for z: float in [-D-0.4,-D+1.4,-D+3.4]:
			s.tube(Vector3(x,0,z),Vector3(x,LEVEL+0.095,z),0.078,0.071,10,Shaper.GREY_WOOD,Color("4e5545"))
			s.tube(Vector3(x,LEVEL+0.094,z),Vector3(x,TOP+0.49,z),0.071,0.064,10,Shaper.GREY_WOOD,Color("80664c"),true)
		for z: float in [-D+0.02,-D+2.02]:
			s.tube(Vector3(x,LEVEL-0.08,z),Vector3(x,TOP-0.02,z+1.38),0.044,0.044,7,Shaper.GREY_WOOD,Color("604f3c"))

func _intake() -> void:
	# 进水管顺着东端内坡伸进塘里，检修盖留在塘埂边缘。
	var s := Shaper.quick(988)
	var x := W+0.33
	var z := -D+1.48
	s.box(x-0.15,0.49,z-0.44,x+0.66,TOP+0.105,z+0.45,Shaper.CONCRETE,Color("918e7c"))
	s.box(x-0.07,TOP+0.104,z-0.35,x+0.59,TOP+0.132,z+0.35,Shaper.METAL,Color("737c70"))
	for i in 6:
		var stripe := z-0.293+i*0.105
		s.box(x,TOP+0.132,stripe,x+0.49,TOP+0.146,stripe+0.036,Shaper.SATIN_STEEL,Color("899184"))
	var mouth := Vector3(W-1.03,LEVEL+0.075,z)
	s.path([Vector3(x+0.22,TOP+0.03,z),Vector3(x-0.19,LEVEL+0.51,z),mouth+Vector3(0.32,0,0),mouth],0.112,13,Shaper.PAINT,Color("6b7971"))
	s.tube(mouth+Vector3(0.18,0,0),mouth+Vector3(0.21,0,0),0.14,0.14,14,Shaper.SATIN_STEEL,Color("7e887b"))
	s.tube(mouth,mouth-Vector3(0.014,0,0),0.122,0.122,15,Shaper.METAL,Color("5e6860"),true)
	s.tube(mouth-Vector3(0.014,0,0),mouth-Vector3(0.02,0,0),0.086,0.086,14,Shaper.PLAIN,Color("333b36"),true)
	for i in 5:
		var cross := mouth+Vector3(-0.022,(i-2)*0.031,0)
		s.tube(cross-Vector3(0,0,0.065),cross+Vector3(0,0,0.065),0.006,0.006,5,Shaper.SATIN_STEEL,Color("747c72"))
	for i in 26:
		var at := Vector3(s.rnd(W-1.54,W+0.25),s.rnd(LEVEL-0.04,LEVEL+0.095),z+s.rnd(-0.91,0.88))
		var r := s.rnd(0.073,0.20)
		s.ell(at,Vector3(r,r*0.62,r*0.82),7,5,Shaper.CONCRETE,s.vary(Color("707465"),0.20),0.018)
	put(s,"东塘进水口",62)

func _build_aerator() -> void:
	var s := Shaper.quick(986)
	s.at(AERATOR.x,0,AERATOR.z)
	for x: float in [-0.76,0.76]:
		s.tube(Vector3(x,0.43,-0.69),Vector3(x,0.43,0.66),0.18,0.18,14,Shaper.PAINT,Color("537c83"),true)
		s.box(x-0.055,0.55,-0.05,x+0.055,0.86,0.05,Shaper.SATIN_STEEL,Art.IRON)
	s.tube(Vector3(-0.86,0.81,0),Vector3(0.86,0.81,0),0.045,0.045,12,Shaper.SATIN_STEEL,Art.IRON,true)
	s.box(0.62,0.75,-0.13,0.89,1.0,0.13,Shaper.PAINT,Color("3e6471"))
	s.pop()
	var panel := Vector3(AERATOR.x+0.9,TOP,AERATOR.z-1.95)
	s.at(panel.x,panel.y,panel.z)
	s.solid_box(-0.06,0,-0.06,0.06,1.03,0.06,Shaper.GREY_WOOD,Art.WOOD)
	s.box(-0.25,0.66,-0.125,0.25,1.2,0.125,Shaper.PAINT,Color("486664"))
	s.box(-0.27,1.2,-0.145,0.27,1.24,0.145,Shaper.METAL,Dress.STEEL)
	s.pop()
	put(s,"鱼塘增氧水车",75)
	_aerator_label = sign_("水车停",panel+Vector3(0,0.96,-0.133),0.112,Color("f1dfb2"),PI,20)
	_aerator_handle = spot(panel+Vector3(0,0.55,-0.13),Vector3(0.65,0.85,0.36),_aerator_words,_toggle_aerator)
	var paddles := Shaper.quick(987)
	for i in 8:
		paddles.push(Transform3D(Basis(Vector3.RIGHT,i*TAU/8),Vector3.ZERO))
		for x: float in [-0.48,0.48]:
			paddles.tube(Vector3(x,0,0),Vector3(x,0.47,0),0.024,0.019,7,Shaper.SATIN_STEEL,Art.IRON)
		paddles.box(-0.56,0.43,-0.016,0.56,0.58,0.018,Shaper.PAINT,Color("3e766c"))
		paddles.pop()
	_paddles = put(paddles,"水车叶片",64)
	_paddles.position = AERATOR

func _aerator_words() -> String:
	if not farm.empty(): return ""
	if farm.frozen(): return "塘面结冰　水车停用"
	return "停下增氧水车" if today().get("增氧",false) else "启动增氧水车"

func _toggle_aerator() -> void:
	if not farm.empty() or farm.frozen(): return
	today()["增氧"] = not today().get("增氧",false)
	Foley.play(self,Foley.WRENCH,-8.0,1.0,_aerator_handle.position)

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
	_scatter_feed()
	if t["喂"]==FEEDS:
		farm.clear()
		farm.owe("于叔","喂完鱼",0.9)

func _scatter_feed() -> void:
	var t := today()
	t["喂"] = t.get("喂",0)+1
	_feed_t = 1.0
	var at := Vector3(randf_range(-2.5,2.5),LEVEL,-D+randf_range(5,7.5))
	for i in 5: _splash(at+Vector3(randf_range(-1.3,1.3),0,randf_range(-1.3,1.3)),i<3,i*0.18)
	Foley.play(self,Foley.SPLASH,-6.0,1.0,at)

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
	farm.toss("鲤鱼",from,farm.to_local(to_global(LANDING+Vector3.UP*0.16)))
	_show_landing()
	if _left<=0:
		net = ""
		_netting.clear_surfaces()
		today()["网"] = true
		_show_landing()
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
	_pond_water.set_shader_parameter("frozen",cold)
	_ice.collision_layer = 1 if cold else 0
	_expire_catch()
	_show_landing()
	for i in _holes.size():
		_holes[i][0].visible = cold and i in today().get("冰",[])
		_holes[i][1].visible = cold
		_holes[i][2].collision_layer = 2 if cold else 0

func leave() -> void:
	if is_instance_valid(_crew_carry): _crew_carry.hide()
	if net!="":
		net = ""
		_netting.clear_surfaces()
		if farm.holds("网绳"): farm.clear()
	_show_landing()
	if boss:
		boss.at = boss.home
		boss.speed = 0
	player.stride = 1.0

func tick(dt: float) -> void:
	_feed_t = maxf(0,_feed_t-dt)
	var aerating: bool = not farm.frozen() and today().get("增氧",false)
	_aerator_label.text = "水车转" if aerating else "水车停"
	if aerating:
		_paddles.rotation.x -= dt*3.8
		_spray_in -= dt
		if _spray_in<=0:
			_spray_in = 0.24
			_splash(Vector3(AERATOR.x+randf_range(-0.6,0.6),LEVEL,AERATOR.z+randf_range(0.5,1.45)),false)
	_crew_net(dt)
	if not net.begins_with("工友"): _tick_net(dt)
	if _catch_day!=farm.day.date: _expire_catch()
	_show_landing()
	var stocked: bool = today().get("活鱼入桶",false) and not farm.frozen()
	for i in _live_fish.size():
		var fish := _live_fish[i]
		fish.visible = stocked
		if stocked:
			var phi: float = farm.clock*(0.88+0.09*i)+i*TAU/4
			var radius := 0.47+0.057*i
			fish.position = LIVE_TANK+Vector3(radius*cos(phi),0.785+0.027*sin(phi*3),radius*sin(phi))
			fish.rotation.y = PI-phi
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

## 工友在当日玩家未拉过网时实际沿塘走网、收网，再把鱼送到暂养桶。
## 无玩家赏鱼、无玩家工资；不碰已由玩家捞出而未交的鱼筐。
func _crew_net(dt: float) -> void:
	if net.begins_with("工友") and (_crew_day!=farm.day.date or farm.frozen() or farm.day.hour>=17 or today().get("网",false)):
		net = ""
		_netting.clear_surfaces()
		if is_instance_valid(_crew_carry): _crew_carry.hide()
	var helper: Dictionary = farm.cooperation.sites["鱼塘"]
	if net.is_empty() and helper.phase=="待命" and helper.worker.present() and _can_net() and farm.day.hour>=15 and not farm.holds("网绳") and not farm.holds("抄网"):
		net = "工友起网"
		_crew_day = farm.day.date
		_crew_way = 0
		_pull = START
		_kept = 0
		_crew_timer = 0.0
	if not net.begins_with("工友"): return
	var mate = helper.worker
	if not mate.actor: return
	match net:
		"工友起网":
			var a := Vector3(START,TOP,-D-1.3)
			var bank := [Vector3(-W-2,0.03,-D-2),Vector3(-W-2,TOP,D+1.3),Vector3(START,TOP,D+1.3)]
			var b: Vector3 = bank[_crew_way]
			walk(boss,a,1.6,dt)
			walk(mate,b,1.6,dt)
			if mate.at.distance_to(b)<0.4:
				if _crew_way<bank.size()-1: _crew_way += 1
				elif boss.at.distance_to(a)<0.4: net = "工友拉网"
		"工友拉网":
			_pull = minf(END,_pull+dt*1.1)
			walk(boss,Vector3(_pull,TOP,-D-1.3),1.6,dt)
			walk(mate,Vector3(_pull,TOP,D+1.3),1.6,dt)
			_draw_net(boss.at+Vector3.UP*0.35,mate.at+Vector3.UP*0.35,5.0)
			if _pull>=END-0.2: net = "工友捞鱼"
		"工友捞鱼":
			_crew_timer += dt
			if _crew_timer>=0.8:
				_crew_timer = 0.0
				_kept += 1
				farm.toss("鲤鱼",farm.to_local(to_global(Vector3(END+2,LEVEL,D-1.8))),farm.to_local(to_global(LANDING)))
			if _kept>=HAUL:
				_netting.clear_surfaces()
				net = "工友入桶"
				_crew_way = 0
				if not is_instance_valid(_crew_carry):
					_crew_carry = Art.show(_wet_basket(),35)
					mate.actor.add_child(_crew_carry)
					_crew_carry.position = Vector3(0,0.83,-0.42)
				_crew_carry.show()
		"工友入桶":
			var path := [Vector3(W+2,TOP,D+1.3),Vector3(W+2,0.03,-D-5.0),LIVE_TANK+Vector3(-0.65,0.03,0.0)]
			var to: Vector3 = path[_crew_way]
			walk(mate,to,1.8,dt)
			if mate.at.distance_to(to)>0.4: return
			if _crew_way<path.size()-1:
				_crew_way += 1
				return
			if not Book.publish(player.life,"farm_fish","fish",HAUL,"crew_fish_tank",floori(farm.now())): return
			today()["网"] = true
			today()["活鱼入桶"] = true
			if is_instance_valid(_crew_carry): _crew_carry.hide()
			net = ""
			boss.speed = 0
			mate.speed = 0
			Foley.play(self,Foley.SPLASH,-9.0,1.0,LIVE_TANK)

func coop_need() -> bool:
	return not farm.frozen() and not farm.holds("食桶") and net=="" and today().get("喂",0)<FEEDS and _feed_t<=0

func coop_perform(_assisted: bool) -> bool:
	if not coop_need(): return false
	_scatter_feed()
	return true
