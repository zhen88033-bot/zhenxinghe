extends Node3D
## 一块能种的地，一格一格的：抡锄头翻起垄，弯腰下种，提闸让水顺着垄沟淌过去，长熟了一窝一窝收。
## 露地和棚里的地都用它。原点在西北角，x 向东、z 向南，水从北头进。账在 农场账.gd 的 plots 里，每格四个数。
const Book := preload("res://脚本/农场账.gd")
const Art := preload("res://脚本/农场造型.gd")
const Carry := preload("res://脚本/搬货.gd")
const PX := 1.15
const PZ := 0.95
const FLOW := 0.62           ## 水头一秒淌几格
const FULL := {"大白菜":0.95,"土豆":1.0,"大葱":1.0,"番茄":1.0,"茄子":1.0,"辣椒":1.0,"玉米":1.0}

var area                     # 菜地.gd 或 大棚.gd
var farm
var player: Player
var key := ""
var n := Vector2i.ZERO
var indoor := false
var water := func() -> String: return ""   ## 开闸时问一句有没有水，空的就是有
var front := -1.0            # 水头到了第几格，-1 闸关着
var _over := 0.0
var _ridges := MultiMeshInstance3D.new()
var _plants := []
var _state := []             # 每格现在摆的是什么，变了才换
var _ground: StaticBody3D
var _furrows: Array[MeshInstance3D] = []
var _gate: MeshInstance3D
var _split := 0
var _split_lever: Node3D
var _split_labels: Array[Label3D] = []
const BRANCHES := ["全田","西半","东半"]
var _paper: Node3D

func setup(owner_area, title: String, inside: bool) -> void:
	area = owner_area
	farm = area.farm
	player = area.player
	key = title
	indoor = inside
	n = Book.SIZE[key]
	var w := n.x*PX
	var l := n.y*PZ
	var s := Shaper.new(921)
	s.box(-0.25,0,-0.2,w+0.25,0.035,l+0.2,Shaper.SOIL,Color("7c6448"),{ny=null})
	for i in 60: s.ell(Vector3(s.rnd(0,w),0.035,s.rnd(0,l)),Vector3(s.rnd(0.02,0.06),0.02,s.rnd(0.02,0.05)),5,3,Shaper.SOIL,s.vary(Color("6e573d"),0.15))
	# 北头的水渠和闸
	for z: float in [-1.0,-0.42]: s.box(-1.6,0,z-0.06,w+0.3,0.26,z+0.06,Shaper.CONCRETE,Art.CONC)
	s.col(-1.6,0,-1.06,w+0.3,0.26,-0.36)
	s.box(-1.6,0.02,-0.94,w+0.3,0.05,-0.48,Shaper.CONCRETE,Shaper.dim(Art.CONC,0.7))
	for i in n.x+2:
		var x := i*PX-1.15
		for z: float in [-1.0,-0.42]:
			s.box(x-0.009,0.22,z-0.061,x+0.009,0.262,z+0.061,Shaper.CONCRETE,Color("6b6556"))
		if i>=2:
			var at := Vector3(x,0.052,-0.50)
			s.ell(at,Vector3(0.13,0.013,0.076),7,4,Shaper.SOIL,Color("5d5240"))
	for z: float in [-1.02,-0.4]: s.box(-0.72,0,z-0.05,-0.6,0.95,z+0.05,Shaper.CONCRETE,Art.CONC)
	s.box(-0.74,0.92,-1.1,-0.58,1.0,-0.32,Shaper.METAL,Art.IRON)
	var m := s.build("地")
	if indoor: m.mesh = Art.indoor(m.mesh)
	m.visibility_range_end = 130
	add_child(m)
	_gate = MeshInstance3D.new()
	_gate.mesh = Art.kept("闸板",func(g: Shaper) -> void:
		g.box(-0.02,0,-0.27,0.02,0.36,0.27,Shaper.METAL,Color("b0572e"))
		g.tube(Vector3(0,0.36,0),Vector3(0,1.05,0),0.014,0.014,7,Shaper.METAL,Art.IRON,true)
		g.box(-0.016,1.03,-0.14,0.016,1.07,0.14,Shaper.METAL,Art.IRON))
	add_child(_gate)
	_gate.position = Vector3(-0.66,0.04,-0.71)
	area.spot(Vector3(-0.66,0.25,-0.71),Vector3(0.55,1.0,0.75),func() -> String: return "" if not mine() else "落闸，把水关了" if front>=0 else "提闸放水",_valve,self)
	# 支渠闸沿用原主闸供水，可在开水前只选要浇的一半。
	var split := Shaper.quick(923)
	split.box(-0.35,0,-0.29,0.35,0.16,0.29,Shaper.CONCRETE,Art.CONC)
	split.box(-0.27,0.16,-0.14,0.27,0.58,0.14,Shaper.PAINT,Color("406462"))
	split.box(-0.32,0.55,-0.16,0.32,0.62,0.17,Shaper.METAL,Art.IRON)
	var controller := split.build("分水闸")
	add_child(controller)
	controller.position = Vector3(w*0.5,0.05,-0.72)
	for side: float in [-1,1]:
		_split_labels.append(Carry.text(controller,BRANCHES[0],Vector3(0,0.38,side*0.15),0.12,Color("f2e7cf"),PI if side<0 else 0,18))
	var lever := Shaper.quick(924)
	lever.tube(Vector3.ZERO,Vector3(0,0.25,0),0.018,0.018,8,Shaper.METAL,Art.IRON,true)
	lever.ell(Vector3(0,0.26,0),Vector3(0.05,0.044,0.04),8,5,Shaper.PAINT,Color("a66d37"))
	_split_lever = lever.build("分水手柄")
	controller.add_child(_split_lever)
	_split_lever.position = Vector3(0,0.61,0.04)
	area.spot(Vector3(0,0.21,0.08),Vector3(0.75,0.92,0.51),_split_words,_split_use,controller)
	# 垄
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Art.kept("一格垄",_ridge)
	if indoor: mm.mesh = Art.indoor(mm.mesh)
	mm.instance_count = n.x*n.y
	_ridges.multimesh = mm
	_ridges.custom_aabb = AABB(Vector3.ZERO,Vector3(w,0.4,l))
	_ridges.visibility_range_end = 110
	add_child(_ridges)
	for i in n.x*n.y:
		mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),middle(i)))
		mm.set_instance_color(i,Color.WHITE)
		_plants.append(null)
		_state.append(-1)
	# 垄沟里的水
	var furrow_water := ShaderMaterial.new()
	furrow_water.shader = preload("res://着色器/渠水.gdshader")
	var header_water := furrow_water.duplicate() as ShaderMaterial
	header_water.set_shader_parameter("travel",Vector2.RIGHT)
	for i in n.x+2:
		var q := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.4,1) if i<=n.x else Vector2(w+0.9,0.46)
		plane.material = furrow_water if i<=n.x else header_water
		q.mesh = plane
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visibility_range_end = 70
		q.hide()
		add_child(q)
		_furrows.append(q)
	_furrows[-1].position = Vector3(w/2-0.2,0.17,-0.71)
	# 一整块地只有一个按得着的面，按到哪格算哪格
	_ground = area.spot(Vector3(w/2,0.0,l/2),Vector3(w,0.16,l),_words,_use,self)
	_ground.set_meta("田",true)
	# 地头木桩和那张契
	_paper = Node3D.new()
	add_child(_paper)
	_paper.position = Vector3(-0.9,0,l*0.5)
	_paper.rotation.y = -PI/2
	var b := Shaper.new(922)
	b.solid_box(-0.05,0,-0.05,0.05,1.3,0.05,Shaper.GREY_WOOD,Color("7a5c3c"))
	b.box(-0.32,0.85,0.05,0.32,1.42,0.075,Shaper.PLANK,Color("8a6a48"))
	b.box(-0.26,0.9,0.076,0.26,1.38,0.08,Shaper.PLAIN,Color("efe6cc"))
	_paper.add_child(b.build("木桩"))
	_paper.set_meta("字",Carry.text(_paper,"",Vector3(0,1.14,0.086),0.075,Color("8a2a20"),0,16))
	area.spot(Vector3(0,0.8,0.06),Vector3(0.75,0.7,0.25),_lease_words,_lease,_paper)

func book() -> Array: return farm.book().plots[key]
func cells() -> PackedFloat32Array: return book()[1]
func mine() -> bool: return book()[0]>=farm.day.date
func middle(i: int) -> Vector3: return Vector3((i%n.x+0.5)*PX,0.03,(i/n.x+0.5)*PZ)

# ───────── 包地 ─────────
func _lease_words() -> String:
	if mine() and book()[0]-farm.day.date>5: return "契上按着你的手印　还有 %d 天"%(book()[0]-farm.day.date)
	if mine(): return farm.bar("按住　续租按手印") if farm.holding(_paper.get_child(2)) else "剩%d天 · 续租¥%d，再延长%d天"%[book()[0]-farm.day.date,Book.RENT[key],Book.TERM]
	return farm.bar("按住　按手印") if farm.holding(_paper.get_child(2)) else "包下这块地　¥%d，%d 天"%[Book.RENT[key],Book.TERM]

func _lease() -> void:
	if mine() and book()[0]-farm.day.date>5: return
	if player.life.data.cash<Book.RENT[key]: return farm.say("钱不够，包这块地要 ¥%d"%Book.RENT[key])
	var spot: StaticBody3D = _paper.get_child(2)
	farm.hold(spot,1.0,func() -> void:
		if player.life.data.cash<Book.RENT[key] or mine() and book()[0]-farm.day.date>5: return
		var old:bool=mine()
		player.life.data.cash -= Book.RENT[key]
		book()[0] = (book()[0] if old else farm.day.date)+Book.TERM
		Book.Biz.lease(player.life,farm.book(),key,farm.day.date,Book.RENT[key])
		Foley.play(player,Foley.PAPER)
		farm.say("续约已付 ¥%d，原期限再加%d天"%[Book.RENT[key],Book.TERM] if old else "手印按下了，这块地归你种 %d 天"%Book.TERM)
		show_paper())

func show_paper() -> void:
	(_paper.get_meta("字") as Label3D).text = "此地已包\n至期归还" if mine() else "此地出包\n¥%d / %d 天\n按手印为凭"%[Book.RENT[key],Book.TERM]

# ───────── 地里的活 ─────────
func looking() -> int:
	if player.target!=_ground: return -1
	var p := to_local(player.ray.get_collision_point()-player.ray.global_basis.z*0.02)
	var c := Vector2i(clampi(floori(p.x/PX),0,n.x-1),clampi(floori(p.z/PZ),0,n.y-1))
	return c.y*n.x+c.x

func _words() -> String:
	if not mine(): return ""
	var i := looking()
	if i<0: return " "
	var a := cells()
	var crop := int(a[i*4+1])
	if farm.holding(_ground): return farm.bar("抡锄头" if farm.holds("锄头") else "弯腰收")
	if crop>0:
		var name_: String = Book.CROPS[crop-1][0]
		if farm.holds("肥料"):
			if a[i*4+2]>=1:return "已经成熟，放下肥料再收"
			if Book.Biz.fertilized(farm.book(),key,i):return "这一茬已施肥"
			if a[i*4+3]<=0:return "旱着，先浇水再施肥"
			if a[i*4+2]>=.95:return "快熟了，不再施肥"
			return "施肥 · 还剩%d次"%farm.hand.n
		if a[i*4+2]>=1: return "刨土豆　要用锄头" if name_=="土豆" and not farm.holds("锄头") else "收%s"%name_
		if a[i*4+3]<=0: return "%s旱着，不长了　该浇水"%name_
		if farm.frozen() and not indoor: return "%s冻住了，开春才长"%name_
		return "%s长了 %d 成"%[name_,floori(a[i*4+2]*10)]
	if farm.holds("肥料"):return "只有已经播种的作物才施肥"
	if a[i*4]<=0: return "翻地起垄" if farm.holds("锄头") else "生地　拿锄头来翻"
	if farm.holds("种子"): return "种%s　还剩 %d 窝"%[Book.CROPS[farm.hand.crop][0],farm.hand.n]
	return "垄起好了　拿种子来下种"

func _use() -> void:
	var i := looking()
	if i<0 or not mine(): return
	var a := cells()
	var crop := int(a[i*4+1])
	var same := func() -> bool: return looking()==i
	if crop>0:
		if farm.holds("肥料"):
			_fertilize(i)
			return
		if a[i*4+2]<1: return
		if Book.CROPS[crop-1][0]=="土豆":
			if not farm.holds("锄头"): return farm.say("土豆埋在土里，得拿锄头刨")
			farm.hold(_ground,1.1,_reap.bind(i),_dig,0.55,same)
		else: farm.hold(_ground,0.45,_reap.bind(i),Callable(),0.6,same)
	elif a[i*4]<=0:
		if not farm.holds("锄头"): return farm.say("空手翻不动，场部架子上有锄头")
		if farm.frozen() and not indoor: return farm.say("地冻得梆硬，锄头弹回来了　等开春，或者种棚里的")
		farm.hold(_ground,1.2,_till.bind(i),_dig,0.6,same)
	elif farm.holds("种子"): _plant(i)

func _dig(k: int) -> void: Foley.play(player,Foley.DIG,-8.0,1.0+0.04*(k%3))

func _till(i: int) -> void:
	if not mine() or i<0 or i>=n.x*n.y or not farm.holds("锄头"): return
	var a := cells()
	if a[i*4]>0 or a[i*4+1]>0: return
	a[i*4] = 1
	book()[1] = a
	draw(i)
	if player.life.data.enabled: player.life.change(3,-0.4)

func _plant(i: int) -> void:
	if not mine() or not farm.holds("种子") or farm.hand.n<=0 or i<0 or i>=n.x*n.y: return
	if farm.frozen() and not indoor: return farm.say("这天气下种，出不来苗")
	var a := cells()
	if a[i*4]<=0 or a[i*4+1]>0: return
	a[i*4+1] = farm.hand.crop+1
	a[i*4+2] = 0
	book()[1] = a
	Book.Biz.plant(player.life,farm.book(),key,i,farm.day.date)
	Foley.play(player,Foley.PAPER,-14.0,0.8)
	farm._swing = 0.4
	farm.hand.n -= 1
	farm.hand.title = "%s种（%d 窝）"%[Book.CROPS[farm.hand.crop][0],farm.hand.n]
	if farm.hand.n<=0: farm.clear()
	draw(i)

func _fertilize(i:int)->void:
	if not mine() or not farm.holds("肥料") or farm.hand.n<=0 or i<0 or i>=n.x*n.y:return
	var a:=cells()
	if a[i*4+1]<=0 or a[i*4+2]>=.95:return
	if farm.frozen() and not indoor or a[i*4+3]<=0:return farm.say("先让作物有水、有生长条件再施肥。")
	if not Book.Biz.fertilize(player.life,farm.book(),key,i,farm.day.date):return farm.say("这一茬已经施过肥。")
	# 游戏化一次有限生长增量，不能直接催熟，也不增收成份数。
	a[i*4+2]=minf(.95,a[i*4+2]+.10)
	book()[1]=a
	farm.hand.n-=1
	farm.hand.title="肥料袋（%d次）"%farm.hand.n
	if farm.hand.n<=0:farm.clear()
	Foley.play(player,Foley.CLOTH,-12.0,1.0)
	farm._swing=.45
	var s:=Shaper.quick(930)
	for j in 9:
		var v:=Vector3(.13*cos(j*2.4),.075,.13*sin(j*2.4))
		s.ell(v,Vector3(.02,.014,.02),6,4,Shaper.SOIL,Color("9d8258"))
	var granules:=s.build("施肥颗粒反馈")
	add_child(granules);granules.position=middle(i)
	var tw:=create_tween()
	tw.tween_interval(2.0);tw.tween_callback(granules.queue_free)
	draw(i)

func _reap(i: int) -> void:
	if not mine() or i<0 or i>=n.x*n.y: return
	var a := cells()
	if a[i*4+1]<=0 or a[i*4+2]<1:return
	var what: String = Book.CROPS[int(a[i*4+1])-1][3]
	if what=="土豆" and not farm.holds("锄头"):return
	var at: Vector3 = farm.to_local(to_global(middle(i)+Vector3.UP*0.3))
	var id:=Book.Biz.cycle(farm.book(),key,i)
	if not farm.stow(what,at,14.0,id): return farm.say("地头没有能装%s的筐，去拿个空的来"%what)
	Foley.play(player,Foley.SNIP if what!="土豆" else Foley.DIG,-9.0)
	a[i*4+1] = 0
	a[i*4+2] = 0
	a[i*4] = 0      # 收完垄就塌了，下一茬重新翻
	book()[1] = a
	Book.Biz.harvest(player.life,farm.book(),key,i,farm.day.date,id)
	draw(i)

# ───────── 水 ─────────
func _split_words() -> String:
	if not mine() or not farm.empty(): return ""
	if front>=0: return "分水闸：%s　落主闸后再拨"%BRANCHES[_split]
	return "分水闸：%s　拨到%s"%[BRANCHES[_split],BRANCHES[(_split+1)%BRANCHES.size()]]

func _split_use() -> void:
	if not mine() or not farm.empty() or front>=0: return
	_split = (_split+1)%BRANCHES.size()
	for label in _split_labels: label.text = BRANCHES[_split]
	_split_lever.rotation.z = 0.0 if _split==0 else 0.62 if _split==1 else -0.62
	Foley.play(self,Foley.WRENCH,-10.0,1.05,_split_lever.get_parent().position)

func _valve() -> void:
	if not mine():return
	Foley.play(self,Foley.WRENCH,-8.0,1.0,_gate.position)
	if front>=0:
		shut()
		return
	var why: String = water.call()
	if why: return farm.say(why,5)
	front = 0
	_over = 0
	farm.say("%s放水　顺着垄沟往南头淌"%BRANCHES[_split])

func shut() -> void:
	front = -1
	_gate.position.y = 0.04
	for q in _furrows: q.hide()

func tick(dt: float) -> void:
	if front<0: return
	if not mine():
		shut()
		return
	_gate.position.y = move_toward(_gate.position.y,0.42,dt)
	var old := floori(front)
	front = minf(front+dt*FLOW,n.y)
	_furrows[-1].show()
	var middle_col := n.x/2
	var first := middle_col if _split==2 else 0
	var last := middle_col if _split==1 else n.x
	for i in range(first,last+1):
		var q := _furrows[i]
		var len := clampf(front-0.25*absf(sin(i*7.3)),0.01,n.y)*PZ
		q.show()
		q.scale.z = len+0.4
		q.position = Vector3(i*PX,0.049,len/2-0.2)
	if floori(front)!=old:
		Foley.play(player,Foley.WATER,-14.0)
		var a := cells()
		for row in range(old,floori(front)):
			for x in range(first,last):
				var i:=row*n.x+x
				# 只确认水实际流过有苗、且需要补水的格；反复拨闸或雨水自动生长不算。
				if a[i*4+1]>0 and a[i*4+3]<Book.WATERED*.5:
					Book.Biz.care(player.life,farm.book(),key,i,farm.day.date)
				a[i*4+3] = Book.WATERED
		book()[1] = a
		for row in range(old,floori(front)):
			for x in range(first,last): draw(row*n.x+x)
	if front>=n.y:
		if _over==0: farm.say("浇透了，把闸落下来")
		_over += dt
		if _over>25:
			shut()
			farm.say("水都漫上路了，老田跑过来把闸落了：浇完可得关啊",4)

# ───────── 摆出来 ─────────
func refresh() -> void:
	show_paper()
	for i in n.x*n.y: draw(i)

func draw(i: int) -> void:
	var a := cells()
	var crop := int(a[i*4+1])
	var grown := a[i*4+2]
	var step := 6 if grown>=1 else floori(grown*6)
	var look := int(a[i*4])+2*int(a[i*4+3]>0)+4*crop+64*step
	if _state[i]==look: return
	_state[i] = look
	var mm := _ridges.multimesh
	mm.set_instance_transform(i,Transform3D(Basis.IDENTITY if a[i*4]>0 else Basis.from_scale(Vector3.ZERO),middle(i)))
	var soil := 0.88+0.12*absf(sin(float(i)*2.41))
	mm.set_instance_color(i,Color(0.66*soil,0.62*soil,0.56*soil) if a[i*4+3]>0 else Color(soil,soil,soil))
	if _plants[i]:
		_plants[i].queue_free()
		_plants[i] = null
	if crop==0: return
	var c: Array = Book.CROPS[crop-1]
	var p := Node3D.new()
	add_child(p)
	_plants[i] = p
	p.position = middle(i)+Vector3.UP*0.13
	p.rotation.y = i*2.4
	var small: float = [0.12,0.26,0.44,0.62,0.8,0.92,1.0][step]
	var mesh: Mesh = Art.kept(["棚葱"],_leek) if c[4]=="葱" else load("res://资源/网格/物件_%s%d.res"%[c[4],1+i%int(c[5])])
	if indoor: mesh = Art.indoor(mesh)
	var m := Art.show(mesh,75)
	m.scale = Vector3.ONE*small*FULL[c[0]]
	p.add_child(m)
	if step==6:   # 熟了：地面上看得见果子
		for k in {"大白菜":0,"土豆":1,"大葱":0,"玉米":0}.get(c[0],3):
			var f := Art.show(Art.one(c[3]),30)
			f.position = Vector3(cos(k*2.1+i)*0.16,0.03 if c[0]=="土豆" else 0.2+0.13*k,sin(k*2.1+i)*0.16)
			p.add_child(f)

static func _ridge(s: Shaper) -> void:
	# 一格两端的截面一致，接成垄后只有掘开的地方露出断面。
	var section := [Vector2(-0.43,0),Vector2(-0.31,0.061),Vector2(-0.19,0.137),Vector2(-0.08,0.176),
		Vector2(0.09,0.168),Vector2(0.21,0.121),Vector2(0.33,0.042),Vector2(0.43,0)]
	var rings: Array[Vector3] = []
	for r in 5:
		var z := lerpf(-PZ*0.5,PZ*0.5,r/4.0)
		var bend := sin(r*PI/4.0)
		for i in section.size():
			var q: Vector2 = section[i]
			rings.append(Vector3(q.x+bend*0.023,q.y+bend*sin(i*2.3+r)*0.019,z))
	var count := section.size()
	for r in 4:
		for i in count-1:
			var a := r*count+i
			var left: Vector2 = section[maxi(0,i-1)]
			var right: Vector2 = section[i+1]
			var delta := right-left
			var normal := Vector3(-delta.y,delta.x,0).normalized()
			delta = section[mini(i+2,count-1)]-section[i]
			var next := Vector3(-delta.y,delta.x,0).normalized()
			var color := s.vary(Color("806045") if i in [2,3,4] else Color("6e523a"),0.07)
			s.patch(rings[a],rings[a+count],rings[a+count+1],rings[a+1],normal,normal,next,next,color,Shaper.SOIL)
	for side: float in [-1,1]:
		for i in count-1:
			var a: Vector2 = section[i]
			var b: Vector2 = section[i+1]
			var z := side*PZ*0.5
			s.quad(Vector3(a.x,0,z),Vector3(b.x,0,z),Vector3(b.x,b.y,z),Vector3(a.x,a.y,z),Vector3(0,0,side),Shaper.SOIL,Color("6f543e"))
	for i in 15:
		var x := s.rnd(-0.35,0.35)
		var y := 0.177-0.168*pow(absf(x)/0.43,1.6)
		var span := s.rnd(0.012,0.047)
		s.ell(Vector3(x,y-0.02,s.rnd(-0.44,0.44)),Vector3(span,span*0.54,span*0.84),6,3,Shaper.SOIL,s.vary(Color("805e42"),0.17))

static func _leek(s: Shaper) -> void:
	for i in 5:
		var o := Vector3(0,0,-0.34+i*0.17)
		s.tube(o,o+Vector3(0,0.16,0),0.014,0.013,6,Shaper.GLOSS,Color("e8ead8"))
		for k in 4: s.blade(o+Vector3(0,0.14,0),k*1.57+i,0.42,0.02,1.3,0.35,s.vary(Color("6f9a52"),0.12),0.3,3)
