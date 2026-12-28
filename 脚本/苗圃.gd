extends "res://脚本/农活.gd"
## 林带和苗圃：挖坑、放苗、扶直、填土、浇水，树就留在那儿，一天天往高里长。冬天不栽树，给老杨树刷白。
const STEP := 3.6
const WORDS := ["按住　挖树坑","把树苗放进坑里","扶直","按住　填土踩实","浇定根水",""]
const BARE := 8              ## 等着刷白的老树
const MULCH := Vector3(15.7,0,-5.92)
const ADULT := 12.0          ## 栽下多少天长成
const CISTERN := Vector3(21.2,0,3.2)

var boss: Person
var pits := []               # [节点, 按得着的地方, 现在摆的样子]
var _white := []             # [白灰那截, 按得着的地方]
var _cistern_water: MeshInstance3D
var _bucket_ripple := 8.0
var _coop_tree := -1

func build() -> void:
	reach = 34
	var s := Shaper.new(971)
	s.box(-21,0,-14.5,21,0.02,-6,Shaper.SOIL,Color("8a7454"),{ny=null})
	Dress.headland(s,Rect2(-21,-5.2,43,2.0),0.035)
	Dress.headland(s,Rect2(14.6,-2.8,2.5,14.3),0.034)
	Dress.headland(s,Rect2(-17.5,0,32,1.1),0.033)
	Dress.track(self,Rect2(-20.7,-5.06,42.3,1.71),0.036,Color("9e8d6d"),Vector4(0.86,0.18,1,0))
	# 苗床：一畦一畦的小杨树
	for r in 4:
		var z := 2.0+r*2.6
		s.box(-14,0,z-0.6,14,0.14,z+0.6,Shaper.SOIL,Color("6d5239"),{ny=null})
		Dress.raised_bed(s,Vector3(0,0,z),14.04,0.63)
		Dress.marker(s,Vector3(14.35,0,z),Color("54724a"))
	var trees := Shaper.new(972)
	for r in 4: for i in 22: Art._sapling(trees,Vector3(-13.4+i*1.27,0.12,2.0+r*2.6+trees.rnd(-0.1,0.1)),trees.rnd(0.9,1.5))
	var foliage := put(trees,"树苗床",75)
	Dress.wind(foliage,0.12,1.45)
	# 起好的苗，根上裹着土球
	for i in 6:
		s.at(17.5+0.5*(i%3),0,-3.2+0.6*(i/3),i*1.1)
		Art._load(s,"树苗")
		s.pop()
	Art.rack(s,-19.5,-3.6,PI/2,["铁锹","铁锹","刷子"])
	_cistern(s)
	for i in 2:
		s.at(19.4,0,2.6+i*0.6)
		Art._load(s,"桶")
		s.pop()
	s.at(-19.4,0,-1.4)
	Art._load(s,"灰桶")
	s.pop()
	# 看苗的小棚
	for x: float in [-19.0,-15.6]: for z: float in [1.0,3.6]: s.solid_box(x-0.06,0,z-0.06,x+0.06,2.3,z+0.06,Shaper.WOOD,Art.WOOD)
	s.solid_box(-19.3,2.3,0.7,-15.3,2.38,3.9,Shaper.STRAW,Art.STRAW)
	s.solid_box(-18.6,0,2.6,-16.4,0.45,3.0,Shaper.WOOD,Art.WOOD)
	for z in [1.25,2.1,3.12]:
		s.tube(Vector3(-19.25,2.39,z),Vector3(-15.42,2.39,z),0.029,0.029,7,Shaper.GREY_WOOD,Art.WOOD)
	var bench := Vector3(-17.5,0,2.78)
	for i in 4:
		s.tube(bench+Vector3(i*0.35-0.55,0.45,0),bench+Vector3(i*0.35-0.55,0.67,0),0.12,0.15,12,Shaper.SOIL,s.vary(Color("71593f"),0.12),true)
	# 东边起苗工作台靠外布置，水窖与苗床端头之间还能推车。
	s.at(20.5,0,8.4)
	Dress.headland(s,Rect2(-1.65,-1.42,3.3,2.68),0.035,Color("94856b"))
	for x: float in [-1.42,1.42]:
		for z: float in [-1.1,0.9]:
			s.solid_box(x-0.045,0,z-0.045,x+0.045,2.4,z+0.045,Shaper.GREY_WOOD,Color("6d654f"))
		s.tube(Vector3(x,2.29,-1.21),Vector3(x,2.44,1.04),0.032,0.032,7,Shaper.GREY_WOOD,Art.WOOD)
	for i in 14:
		var x := -1.62+i*0.25
		s.slope(Vector3(x,2.29,-1.25),Vector3(0.15,0,0),Vector3(0,0.16,2.4),s.vary(Color("77715a"),0.11),0.035,Shaper.GREY_WOOD,false)
	for x: float in [-1.17,1.17]:
		s.solid_box(x-0.056,0,-0.81,x+0.056,0.76,-0.28,Shaper.WOOD,Art.WOOD)
	s.solid_box(-1.28,0.75,-0.91,1.28,0.82,-0.17,Shaper.PLANK,Color("8d7859"))
	for i in 7:
		var at := Vector3(-1.04+i*0.33,0.82,-0.55)
		s.lathe(at,[[0.09,0],[0.13,0.21],[0.11,0.22],[0.101,0.16],[0.0,0.15]],10,Shaper.SOIL,s.vary(Color("694a39"),0.13))
		if i%2==0: Art._sapling(s,at+Vector3.UP*0.16,s.rnd(0.33,0.53))
	s.pop()
	var edge := Shaper.quick(975)
	Dress.verge(edge,Rect2(-14.4,11.1,28.5,1.4),130)
	Dress.verge(edge,Rect2(22.48,0.5,1.2,12.0),67)
	Dress.wind(put(edge,"苗圃田埂野草",65,false),0.027,0.47)
	# 备料箱靠田间走道，窄檐遮雨，朝走道一侧敞开。
	Dress.headland(s,Rect2(MULCH.x-1.29,MULCH.z-0.83,2.58,1.92),0.036,Color("a18b67"))
	for dx in [-1.04,1.04]:
		var x: float = MULCH.x+dx
		s.solid_box(x-0.065,0,MULCH.z-0.68,x+0.065,1.65,MULCH.z-0.55,Shaper.GREY_WOOD,Art.WOOD)
		s.solid_box(x-0.06,0,MULCH.z+0.42,x+0.06,1.90,MULCH.z+0.53,Shaper.GREY_WOOD,Art.WOOD)
	s.slope(MULCH+Vector3(-1.21,1.91,0.63),Vector3(2.42,0,0),Vector3(0,-0.29,-1.48),Color("68766a"),0.048,Shaper.CORRUGATED)
	s.tube(MULCH+Vector3(-1.17,1.89,0.62),MULCH+Vector3(1.17,1.89,0.62),0.04,0.04,10,Shaper.METAL,Dress.STEEL)
	Dress.lamp(self,MULCH+Vector3(0,1.72,0.21),3.5,0.56)
	# 叶屑和松针放在木箱里，素材从田间走道取用。
	s.solid_box(MULCH.x-0.66,0,MULCH.z-0.33,MULCH.x+0.66,0.13,MULCH.z+0.33,Shaper.GREY_WOOD,Art.WOOD)
	for x in [-0.68,0.59]:
		s.solid_box(MULCH.x+x,0.13,MULCH.z-0.33,MULCH.x+x+0.09,0.56,MULCH.z+0.33,Shaper.GREY_WOOD,Art.WOOD)
	s.box(MULCH.x-0.66,0.12,MULCH.z-0.33,MULCH.x+0.66,0.52,MULCH.z-0.27,Shaper.PLANK,Art.WOOD)
	s.box(MULCH.x-0.66,0.15,MULCH.z+0.27,MULCH.x+0.66,0.39,MULCH.z+0.33,Shaper.PLANK,Art.WOOD)
	for i in 20:
		var at := MULCH+Vector3(s.rnd(-0.51,0.51),s.rnd(0.26,0.41),s.rnd(-0.18,0.18))
		s.ell(at,Vector3(0.14,0.08,0.10),6,4,Shaper.STRAW,s.vary(Color("917442"),0.18))
	put(s,"苗圃")
	plaque("树盘覆盖料",MULCH+Vector3(0,0.31,0.346),0.13,0.95,Color("587053"))
	spot(MULCH+Vector3(0,0.04,0.23),Vector3(1.42,0.74,0.60),_mulch_words,_take_mulch)
	plaque("林带补植",Vector3(-18.45,1.27,-4.68),0.2,1.24,Color("4a6747"))
	plaque("杨树苗床",Vector3(-17.3,2.03,3.65),0.2,1.38,Color("4a6747"))
	spot(Vector3(18,0,-2.9),Vector3(1.6,1.6,1.2),func() -> String: return "抱一棵带土球的杨树苗" if farm.empty() else "把树苗放回去" if farm.holds("树苗") else "",func() -> void:
		if farm.empty(): farm.take_load("树苗")
		else: farm.clear())
	spot(Vector3(-19.4,0,-4.1),Vector3(0.7,1.4,0.9),func() -> String: return "拿铁锹" if farm.empty() else "把%s靠回架上"%farm.hand.title if farm.hand.kind in ["铁锹","锄头","刷子"] else "",func() -> void:
		if farm.empty(): farm.take_tool("铁锹")
		else: farm.clear())
	spot(Vector3(-19.4,0,-3.1),Vector3(0.7,1.4,0.7),func() -> String: return "拿刷子，蘸石灰水" if farm.empty() else "",func() -> void: farm.take_tool("刷子"))
	spot(Vector3(20.6,0,3.0),Vector3(2.8,1.0,2.0),func() -> String: return "打一桶水" if farm.empty() else "把桶放下" if farm.holds("桶") else "",func() -> void:
		if farm.empty():
			if farm.take_load("桶","一桶水"):
				_bucket_ripple = 0.0
				Foley.play(self,Foley.WATER,-8.0,1.0,Vector3(20.6,0.5,3))
		else: farm.clear())
	for i in Book.PITS:
		var at := _pit(i)
		var n := Node3D.new()
		add_child(n)
		n.position = at
		var h := spot(at,Vector3(1.0,1.0,1.0),_pit_words.bind(i),_pit_use.bind(i))
		pits.append([n,h,-1])
	# 靠东一排老杨树
	for i in BARE:
		var at := Vector3(24.5+(i%2)*2.6,0,-12+i*3.4)
		var tree: Node3D = load("res://物件/杨树%d.tscn"%(1+i%3)).instantiate()
		add_child(tree)
		tree.position = at
		tree.rotation.y = i*1.7
		var coat := Art.show(Art.kept("刷白",func(w: Shaper) -> void: w.tube(Vector3(0,0,0),Vector3(0,1.15,0),0.215,0.185,14,Shaper.PLASTER,Color("eceae0"))),70)
		add_child(coat)
		coat.position = at
		_white.append([coat,null])
		_white[i][1] = spot(at,Vector3(0.75,1.6,0.75),_white_words.bind(i),_white_use.bind(i))
	refresh()

func _cistern(s: Shaper) -> void:
	s.at(CISTERN.x,0,CISTERN.z)
	Dress.headland(s,Rect2(-2.09,-1.44,3.54,2.9),0.035,Color("97886d"))
	s.box(-1.17,0,-1.17,1.17,0.2,1.17,Shaper.CONCRETE,Color("6c6d57"),{ny=null})
	for side: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO))
		s.solid_box(-1.21,0,0.992,1.21,0.65,1.21,Shaper.BRICK,Color("927b63"))
		s.box(-1.02,0.21,0.984,1.02,0.535,0.994,Shaper.CONCRETE,Color("595c47"))
		s.box(-1.22,0.643,0.968,1.22,0.718,1.227,Shaper.CONCRETE,Color("a5a092"))
		s.pop()
		s.solid_box(-0.987,0,side*1.1-0.106,0.987,0.65,side*1.1+0.106,Shaper.BRICK,Color("887159"))
		s.box(-0.983,0.21,side*0.991-0.005,0.983,0.535,side*0.991+0.005,Shaper.CONCRETE,Color("595c47"))
		s.box(-0.982,0.643,side*1.1-0.132,0.982,0.718,side*1.1+0.132,Shaper.CONCRETE,Color("a5a092"))
	# 靠内侧的溢流管和低矮搁桶踏板让取水方向清楚。
	s.path([Vector3(0.81,0.25,-1.24),Vector3(0.81,0.48,-1.24),Vector3(0.81,0.63,-1.12),Vector3(0.81,0.63,-0.85)],0.047,11,Shaper.SATIN_STEEL,Color("737b72"))
	for i in 5:
		var z := -0.51+i*0.21
		s.box(-1.82,0.035,z,-1.22,0.084,z+0.18,Shaper.GREY_WOOD,s.vary(Color("82735b"),0.12))
	s.pop()
	_cistern_water = Dress.trough_water(self,CISTERN+Vector3.UP*0.515,Vector2(2.0,2.0),Color("52685c"),Vector2(-0.56,-0.16))

func _pit(i: int) -> Vector3: return Vector3(-19+(i%11)*STEP,0.02,-12.6+4.2*(i/11))

func staff() -> void:
	boss = person("林师傅",false,"开修车铺的",55,Vector3(-16.6,0.02,-1.2),0,func() -> String: return boss_words("林师傅"),func() -> void:
		if settle(boss): return
		if farm.frozen(): farm.say("林师傅：天冷不栽树。东头那排老杨树该刷白了，刷子蘸上石灰水，刷到一人高，防冻防虫",6)
		elif book().trees.all(func(t): return t[0]>=5): farm.say("林师傅：林带栽满了，过几天你再来看，准比你高",5)
		else: farm.say("林师傅：桩子标好的地方，先拿锹挖坑，再抱苗放进去，扶直了填土，最后浇一桶水",6))

func pass_time(_h: float) -> void:
	for i in pits.size(): if book().trees[i][0]>=5: _show(i)

func _mulch_words() -> String:
	if farm.frozen(): return ""
	if farm.empty(): return "抱一捆树盘覆盖料"
	return "把覆盖料放回箱中" if farm.holds("覆盖料") else ""

func _take_mulch() -> void:
	if farm.frozen(): return
	if farm.empty(): farm.take({kind="覆盖料",title="树盘覆盖料",mesh=Art.load_mesh("草"),two=true})
	elif farm.holds("覆盖料"): farm.clear()

func _mulched(i: int) -> bool:
	return (int(book()["树盘覆盖"]) & (1<<i))!=0

func _can_mulch(i: int) -> bool:
	var t: Array = book().trees[i]
	return not farm.frozen() and t[0]==5 and farm.now()-t[1]<24.0*ADULT/2.0 and not _mulched(i)

func _cover_pit(i: int) -> void:
	if not _can_mulch(i) or not farm.holds("覆盖料"): return
	farm.clear()
	book()["树盘覆盖"] = int(book()["树盘覆盖"]) | (1<<i)
	_show(i)
	Foley.play(self,Foley.SWEEP,-12.0,1.1,_pit(i))
	farm.owe("林师傅","给幼树铺好树盘覆盖",0.45)

static func _mulch_ring(s: Shaper) -> void:
	for k in 48:
		var a := k*2.39996
		var r := s.rnd(0.19,0.58)
		var at := Vector3(cos(a)*r,0.055+0.029*(1.0-r),sin(a)*r)
		s.ell(at,Vector3(0.087,0.037,0.077),5,3,Shaper.STRAW,s.vary(Color("9b804b"),0.21))

# ───────── 栽树 ─────────
func _pit_words(i: int) -> String:
	var t: Array = book().trees[i]
	if t[0]>=5:
		if farm.holds("覆盖料") and _can_mulch(i): return farm.bar("铺树盘") if farm.holding(pits[i][1]) else "按住　给幼树铺树盘"
		if not farm.empty(): return ""
		var d := floori((farm.now()-t[1])/24.0)
		var state := "今天刚栽下" if d<1 else "栽下 %d 天了"%d
		if _mulched(i): state += " · 已铺树盘"
		return "你栽的杨树　"+state
	if farm.frozen(): return "地冻住了，开春再栽"
	match t[0]:
		0,3:
			if not farm.holds("铁锹"): return "树坑桩　拿铁锹来挖" if t[0]==0 else "扶正了　拿铁锹填土"
			return farm.bar(["挖坑","","","填土"][t[0]]) if farm.holding(pits[i][1]) else WORDS[t[0]]
		1: return WORDS[1] if farm.holds("树苗") else "坑挖好了　去东头抱棵树苗"
		2:
			if not farm.empty(): return "腾出两只手来扶"
			return farm.bar("扶稳树苗") if farm.holding(pits[i][1]) else "扶直　苗歪时按住扶稳"
		4: return WORDS[4] if farm.holds("桶") else "土填好了　去打桶水来浇"
	return ""

func _lean(i: int) -> float: return 0.34*sin(farm.clock*1.9+i)

func _pit_use(i: int) -> void:
	var t: Array = book().trees[i]
	if farm.frozen(): return
	var h: StaticBody3D = pits[i][1]
	if t[0]>=5:
		if _can_mulch(i) and farm.holds("覆盖料"):
			farm.hold(h,1.6,_cover_pit.bind(i))
		return
	var dig := func(_k: int) -> void: Foley.play(player,Foley.DIG,-9.0,0.87)
	match t[0]:
		0:
			if farm.holds("铁锹"): farm.hold(h,2.6,_step.bind(i),dig,0.65)
		1:
			if not farm.holds("树苗"): return
			farm.clear()
			_step(i)
		2:
			if not farm.empty(): return farm.say("腾出两只手来扶")
			t[2] = clampf(_lean(i),-1,1)
			if absf(t[2])<=0.1: _steady(i)
			else: farm.hold(h,1.25,_steady.bind(i))
		3:
			if farm.holds("铁锹"): farm.hold(h,2.0,_step.bind(i),dig,0.65)
		4:
			if not farm.holds("桶"): return
			farm.clear()
			Foley.play(player,Foley.SPLASH,-7.0)
			t[1] = maxf(0,farm.now())
			_step(i)
			farm.owe("林师傅","栽活一棵杨树",1.5)

func _steady(i: int) -> void:
	book().trees[i][2] = 0.0
	_step(i)

func _step(i: int) -> void:
	book().trees[i][0] += 1
	_show(i)

func tick(_dt: float) -> void:
	if _bucket_ripple<8.0:
		_bucket_ripple = minf(8.0,_bucket_ripple+_dt)
		_cistern_water.set_instance_shader_parameter("disturbance",_bucket_ripple)
	for i in pits.size():
		var p: Array = pits[i]
		if p[2]==2:
			var sapling: Node3D = p[0].get_node("苗")
			var target := 0.0 if farm.holding(p[1]) else _lean(i)
			sapling.rotation.z = move_toward(sapling.rotation.z,target,_dt*1.25)

func refresh() -> void:
	for i in pits.size(): _show(i)
	var got: Array = today().get("刷",[])
	for i in _white.size():
		_white[i][0].visible = i in got
		_white[i][1].collision_layer = 2 if farm.frozen() else 0

func _show(i: int) -> void:
	var t: Array = book().trees[i]
	var p: Array = pits[i]
	var n: Node3D = p[0]
	var adult_hours := 24.0*(ADULT-1.5 if _mulched(i) else ADULT)
	var big := clampf((farm.now()-t[1])/adult_hours,0,1) if t[0]>=5 else 0.0
	if p[2]==t[0] and t[0]<5: return
	if p[2]==t[0] and n.has_node("树"):
		n.get_node("树").scale = Vector3.ONE*lerpf(0.2,0.8,big)
		if n.has_node("支杆"): n.get_node("支杆").visible = big<0.5
		_show_mulch(i,n,big)
		return
	p[2] = t[0]
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
	var st: int = t[0]
	n.add_child(Art.show(Art.kept(["树坑",mini(st,4)],func(s: Shaper) -> void:
		if st==0:
			s.box(-0.03,0,-0.03,0.03,0.5,0.03,Shaper.WOOD,Color("b08a5c"))
			s.box(-0.031,0.38,-0.031,0.031,0.5,0.031,Shaper.PLAIN,Color("c8322a"))
			return
		if st<4:   # 坑口一圈翻出来的土，里头是黑的
			s.tube(Vector3(0,0.0,0),Vector3(0,0.012,0),0.36,0.36,16,Shaper.SOIL,Color("33261a"),true)
			for k in 16: s.ell(Vector3(cos(k*0.393)*0.46,0.03,sin(k*0.393)*0.46),Vector3(0.12,0.1,0.12),7,5,Shaper.SOIL,s.vary(Color("6e543a"),0.12),0.02)
			s.ell(Vector3(0.75,0.06,0.2),Vector3(0.28,0.2,0.24),10,6,Shaper.SOIL,Color("6e543a"),0.03)
		else:
			s.ell(Vector3.ZERO,Vector3(0.48,0.1,0.48),14,6,Shaper.SOIL,Color("5d452f" if st>=5 else "6e543a"),0.02)),70))
	if st>=3 and big<0.5:
		n.add_child(Art.show(Art.kept("幼树支杆",func(s: Shaper) -> void:
			for side: float in [-1,1]:
				s.tube(Vector3(side*0.48,0,0.08),Vector3(side*0.12,0.72,0.08),0.035,0.025,8,Shaper.GREY_WOOD,Art.WOOD,true)
				s.tube(Vector3(side*0.16,0.65,0.08),Vector3(0,0.68,0.01),0.019,0.019,7,Shaper.STRAW,Dress.CREAM)),55))
		n.get_child(n.get_child_count()-1).name = "支杆"
	if st in [2,3,4]:
		var m := Art.show(Art.load_mesh("树苗"),90)
		m.name = "苗"
		m.position.y = -0.16
		n.add_child(m)
	elif st>=5:
		var tree := Art.show(load("res://资源/网格/物件_杨树%d.res"%(1+i%4)),160)
		tree.name = "树"
		tree.scale = Vector3.ONE*lerpf(0.2,0.8,big)
		tree.rotation.y = i*2.4
		n.add_child(tree)
		_show_mulch(i,n,big)

func _show_mulch(i: int, n: Node3D, big: float) -> void:
	var cover := n.get_node_or_null("地面覆盖") as MeshInstance3D
	var on := _mulched(i) and big<0.75
	if not on:
		if cover: cover.hide()
		return
	if not cover:
		cover = Art.show(Art.kept("树盘叶屑",_mulch_ring),50)
		cover.name = "地面覆盖"
		n.add_child(cover)
	cover.show()

# ───────── 刷白 ─────────
func _white_words(i: int) -> String:
	if _white[i][0].visible and not farm.holding(_white[i][1]): return "刷过了"
	if not farm.holds("刷子"): return "老杨树　该刷白了，拿刷子来"
	return farm.bar("刷白") if farm.holding(_white[i][1]) else "按住　刷白树干"

func _white_use(i: int) -> void:
	if _white[i][0].visible or not farm.holds("刷子"): return
	var coat: Node3D = _white[i][0]
	farm.hold(_white[i][1],3.2,func() -> void:
		coat.scale.y = 1
		coat.show()
		var t := today()
		if not t.has("刷"): t["刷"] = []
		t["刷"].append(i)
		farm.owe("林师傅","刷白一棵树",0.55),func(_k: int) -> void: Foley.play(player,Foley.SWEEP,-12.0,1.5),0.55)

func coop_need() -> bool:
	if farm.frozen() or farm.holds("覆盖料") or farm.holds("桶"): return false
	for i in pits.size(): if _can_mulch(i): return true
	return false

func coop_path(path: Array) -> Array:
	_coop_tree = -1
	if not coop_need(): return path.duplicate()
	# 走地头通道到最近的待养护幼树，沿树盘边侧进出，避开相邻树坑。
	for i in range(pits.size()-1,-1,-1):
		if not _can_mulch(i): continue
		_coop_tree = i
		var at := _pit(i)
		var x := at.x+1.0
		return [Vector3(16.5,0.03,-4.25),Vector3(x,0.03,-4.25),Vector3(x,0.03,at.z+0.7)]
	return path.duplicate()

func coop_perform(_assisted: bool) -> bool:
	if not coop_need() or _coop_tree<0 or not _can_mulch(_coop_tree): return false
	book()["树盘覆盖"] = int(book()["树盘覆盖"]) | (1<<_coop_tree)
	_show(_coop_tree)
	Foley.play(self,Foley.SWEEP,-10.0,1.1,_pit(_coop_tree))
	_bucket_ripple = 0
	return true
