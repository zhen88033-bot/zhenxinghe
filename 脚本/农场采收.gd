extends "res://脚本/农活.gd"
## 保留首批八组序号。新鱼笼分布于东西塘埂，笼绳朝水面。
const BANK := [0,-20,-16,-12,-8,-4,4,8]
var sites := []
var handles := []
var docks := []
var batches := []
var stamp := -1
var winter := false

func build() -> void:
	var models := {}
	for group in Book.HARVEST_GROUPS:
		for source in Book.HARVEST:
			var row: Array = source.duplicate()
			var column := group%2
			var line := (group%8)/2
			var yaw := 0.0
			# 先按品种分到走道两侧，再按原组号分内外列；存档序号不变。
			var offset := 1.75+column*1.55
			match row[0]:
				"菜地","苗圃","羊圈":
					var block := _block(row[0],group>=8)
					var side := -1 if row[2] in ["黄瓜","红枣","蜂蜜"] else 1
					var z: float = (1.5-line)*block.pitch
					row[1] = block.center+Vector3(side*offset,0,z if row[0]=="菜地" else -z)
				"鱼塘":
					if group<8:
						row[1] += Vector3(BANK[group],0,0)
					else:
						var side := 1 if column else -1
						yaw = side*PI/2
						row[1] = Vector3(side*21.93,0.72,-5.5+line*4.0+(0.75 if row[2]=="鲫鱼" else -0.75))
			row.append(yaw)
			sites.append(row)
	for i in sites.size():
		var row: Array = sites[i]
		var at: Vector3 = farm.areas[row[0]].position+row[1]
		var kind: String = row[2]
		var h: float = {"黄瓜":1.75,"红枣":1.9,"蜂蜜":1.12,"蜂蜡":1.12}.get(kind,0.62)
		# 重复设施共享网格和碰撞形状，各自保留拾取范围和剩余产物。
		if not models.has(kind):
			var s := Shaper.new(8347+i)
			match kind:
				"黄瓜","菠菜": _bed(s,kind=="黄瓜")
				"红枣": _tree(s)
				"香菇": _logs(s)
				"蜂蜜","蜂蜡": _hive(s,kind=="蜂蜜")
				_: _trap(s)
			models[kind] = put(s,kind+"采收点",75)
			models[kind].position = at
		else:
			var copy: Node3D = models[kind].duplicate(0)
			add_child(copy)
			copy.position = at
			copy.rotation.y = row[5]
		var groups := []
		for j in row[4]:
			var mesh := Art.kept(["待采",kind,j],func(w: Shaper) -> void: _produce(w,kind,j))
			var m := Art.show(mesh,32)
			add_child(m)
			m.position = at
			m.rotation.y = row[5]
			groups.append(m)
		batches.append(groups)
		var handle := spot(at,Vector3(1.25,h,0.85),_words.bind(i,at),_start.bind(i,at+Vector3.UP*h*0.7))
		handle.rotation.y = row[5]
		handles.append(handle)

	for second in [false,true]:
		for zone in ["菜地","苗圃","羊圈"]:
			_lanes(zone,_block(zone,second))

	var pond: Vector3 = farm.areas["鱼塘"].position
	for x in [-11,11]:
		_station(pond+Vector3(x,0,14.3),"塘边收鲜")
	for side in [-1,1]:
		_station(pond+Vector3(27*side,0,1),"东埂" if side>0 else "西埂",side)
	_roads()

# 货台原位保留，避免旧档地面筐失去对应货位。南蜂场第一排后撤，让出横向装车道。
func _block(zone: String, second: bool) -> Dictionary:
	var x := 12.05
	var z := -10.5 if second else 1.5
	var pitch := 3.0
	var title := "北瓜菜区" if second else "瓜菜区"
	if zone=="苗圃":
		x = -9.25 if second else -18.25
		z = 18.5 if second else 11.5
		title = "南菌果区" if second else "林下菌果"
	elif zone=="羊圈":
		x = -18
		z = 25.5 if second else 11.5
		if second: pitch = 2.45
		title = "南蜂场" if second else "养蜂区"
	var center := Vector3(x,0,z)
	var north := zone=="菜地" and second
	var rack := center+Vector3(-1.55,0,-6.95 if north else 6.95)
	if zone=="羊圈" and second: center.z += 0.9
	return {center=center,pitch=pitch,title=title,rack=rack,north=north}

func _lanes(zone: String, block: Dictionary) -> void:
	var s := Shaper.new(1743)
	var area: Vector3 = farm.areas[zone].position
	var at: Vector3 = area+block.center
	var pitch: float = block.pitch
	var half := 1.5*pitch
	var lo := -half-1.45
	var hi := half+1.45
	if block.north: lo = block.rack.z-block.center.z
	else: hi = block.rack.z-block.center.z
	# 从空筐架与货台中间穿进去，每两垄间有横向步道。
	Dress.headland(s,Rect2(-0.99,lo,1.98,hi-lo),0.035,Color("b9a483"))
	for side: int in [-1,1]:
		var x := side*2.525
		for j in 4:
			var z := j*pitch-half
			Dress.headland(s,Rect2(x-1.59,z-0.68,3.18,1.36),0.029,Color("796348" if zone!="羊圈" else "9b875c"))
			if j<3:
				Dress.headland(s,Rect2(x-1.57,z+pitch*0.5-0.42,3.14,0.84),0.026,Color("a69170"))
		if zone=="羊圈":
			_flowers(s,side*4.28,half)
		elif zone=="苗圃" and side==1:
			_shade(s,x,half)
		else:
			_edge(s,side*4.22,half)
	put(s,block.title+"田间步道",74).position = at
	_station(area+block.rack,block.title,1,block.north)

# 地边木栏分段留口，端头和中间可以横穿。
func _edge(s: Shaper, x: float, half: float) -> void:
	for sign_z in [-1,1]:
		var z: float = sign_z*(half-0.9)
		for end in [-1,1]:
			var p: float = z+end*1.55
			s.solid_box(x-0.045,0,p-0.045,x+0.045,0.77,p+0.045,Shaper.GREY_WOOD,Art.WOOD)
		for y in [0.28,0.6]:
			s.box(x-0.034,y,z-1.58,x+0.034,y+0.08,z+1.58,Shaper.PLANK,Color("997950"))
		Dress.verge(s,Rect2(x-0.16,z-1.45,0.32,2.9),17)

func _flowers(s: Shaper, x: float, half: float) -> void:
	for j in 4:
		var z := lerpf(-half,half,j/3.0)
		Dress.verge(s,Rect2(x-0.32,z-1,0.64,2),32)
		for k in 32:
			var base := Vector3(x+s.rnd(-0.3,0.3),0.03,z+s.rnd(-1,1))
			var tip := base+Vector3(0,s.rnd(0.32,0.68),0)
			s.tube(base,tip,0.008,0.005,4,Shaper.LEAF,Color("678544"))
			s.leaf(base,Vector3(0.3,1,0.4),0.25,0.085,Color("72944a"),0,2)
			s.ell(tip,Vector3(0.075,0.036,0.075),6,4,Shaper.LEAF,Color("ffbf29" if k%3 else "fff3c7"))

# 菌木一侧搭疏竹帘，留出采摘面。
func _shade(s: Shaper, x: float, half: float) -> void:
	for dx in [-1.62,1.62]:
		for i in 4:
			var z := lerpf(-half,half,i/3.0)
			s.solid_box(x+dx-0.044,0,z-0.044,x+dx+0.044,2.36,z+0.044,Shaper.WOOD,Art.WOOD)
		s.box(x+dx-0.045,2.28,-half-0.6,x+dx+0.045,2.38,half+0.6,Shaper.GREY_WOOD,Art.WOOD)
	for i in 46:
		var z := lerpf(-half-0.55,half+0.55,i/45.0)
		s.box(x-1.72,2.38,z-0.052,x+1.72,2.42,z+0.052,Shaper.STRAW,s.vary(Color("a18a59"),0.13))

## 农场局部坐标。菜地接既有大田土路，另外几区外侧行车，避开鸡舍和塘埂拉网线。
const APPROACHES := [
	Rect2(-136.6,2.6,3.4,46.8),Rect2(-59.55,2.6,3.4,56.15),
	Rect2(38.3,2.6,3.4,50.5),Rect2(106.3,2.6,3.4,50.5)]
const CROSSINGS := [
	Rect2(-66,-10.35,10,3.4),Rect2(-66,-42.1,10,3.4),
	Rect2(-135,39.65,10.8,3.4),Rect2(-135,46.1,20.5,3.4),
	Rect2(-57.85,41.2,9.85,2.65),Rect2(-57.85,55.35,9.85,3.4),
	Rect2(40,49.7,68,3.4),Rect2(40,36.2,8.8,3.4),Rect2(99.2,36.2,8.8,3.4)]

func _roads() -> void:
	for rect: Rect2 in APPROACHES:
		Dress.track(self,rect,0.043,Color("988464"),Vector4(1.36,0.32,0,0.4))
	for rect: Rect2 in CROSSINGS:
		Dress.track(self,rect,0.046,Color("a18c6e"),Vector4(1.36,0.32,1,0.4))

func _station(at: Vector3, title: String, side := 1, north := false) -> void:
	var s := Shaper.new(225)
	for x in [-0.8,0.8]:
		s.solid_box(x-0.05,0,-0.32,x+0.05,1.45,-0.22,Shaper.WOOD,Art.WOOD)
	s.solid_box(-0.94,0,-0.37,0.94,0.14,0.42,Shaper.PLANK,Art.WOOD)
	# 取筐和交货共用雨棚，后侧立柱不占正面搬运空间。
	var mid := 1.56*side
	var bay := -2.95 if north else (2.1 if title=="养蜂区" else 2.9)
	Dress.headland(s,Rect2(mid-3.02,-1.05,6.04,2.35),0.048,Color("98836a"))
	for e in [-1,1]:
		var x: float = mid+2.72*e
		s.solid_box(x-0.065,0,-0.86,x+0.065,2.44,-0.73,Shaper.WOOD,Art.WOOD)
		s.tube(Vector3(x,1.6,-0.8),Vector3(x,2.31,0.61),0.048,0.048,6,Shaper.WOOD,Art.WOOD)
		s.box(x-0.06,2.29,-0.96,x+0.06,2.38,1.1,Shaper.WOOD,Art.WOOD)
		for dz in [-1,1]:
			var z: float = bay+dz*1.06
			s.box(x-0.045,0.05,minf(z,z-dz*0.62),x+0.045,0.058,maxf(z,z-dz*0.62),Shaper.PAINT,Dress.CREAM)
			s.box(minf(x,x-e*0.82),0.05,z-0.045,maxf(x,x-e*0.82),0.058,z+0.045,Shaper.PAINT,Dress.CREAM)
	s.box(mid-2.87,2.36,-0.89,mid+2.87,2.46,-0.72,Shaper.WOOD,Art.WOOD)
	s.slope(Vector3(mid-3.04,2.48,-1.04),Vector3(6.08,0,0),Vector3(0,-0.11,2.3),Color("45665d"),0.065,Shaper.CORRUGATED,false)
	s.box(mid-3.05,2.29,1.21,mid+3.05,2.41,1.3,Shaper.PAINT,Color("d1b983"))
	for dx in [-0.46,0.46]:
		s.tube(Vector3(mid+dx,2.22,0.2),Vector3(mid+dx,2.45,0.2),0.018,0.018,5,Shaper.METAL,Dress.STEEL)
	Dress.lamp(self,at+Vector3(mid,2.07,0.2),5.4,0.7)
	put(s,title+"筐架",55).position = at
	plaque(title+" · 取筐",at+Vector3(0,1.19,-0.18),0.16,1.56,Color("395848"))
	for x in [-0.46,0.35]:
		for j in 4:
			var m := Art.show(Art.basket("",0),36)
			add_child(m)
			m.position = at+Vector3(x,0.14+j*0.115,0.08)
	spot(at,Vector3(1.85,1.15,0.87),_basket_words,_basket)
	_dock(at+Vector3(side*3.12,0,0))

## 六个货位直接用地面筐的坐标记账，重载仍可单独抱走。
func _dock(at: Vector3) -> void:
	docks.append(at)
	var s := Shaper.new(472)
	for x in [-0.96,0.96]:
		s.solid_box(x-0.06,0,-0.68,x+0.06,0.96,-0.56,Shaper.WOOD,Art.WOOD)
	s.solid_box(-1.08,0,-0.65,1.08,0.2,0.68,Shaper.PLANK,Art.WOOD)
	for k in 3:
		s.box(-1.03+k*0.68,0.2,-0.61,-0.39+k*0.68,0.211,0.64,Shaper.PLANK,Color("b48b56"))
	put(s,"集货台",55).position = at
	plaque("集货 · 装车",at+Vector3(0,0.92,-0.52),0.17,1.81,Color("8a4a29"))
	spot(at+Vector3(0,0.63,-0.51),Vector3(2,0.55,0.24),_dock_words.bind(at),_dock_use.bind(at))

func _slot(at: Vector3, k: int) -> Vector3:
	return at+Vector3((k%3-1)*0.68,0.22,0.34-0.63*(k/3))

func _stored(at: Vector3) -> Array:
	var packed := []
	for q in book().baskets:
		if q.at!="地" or q.n<=0 or q.pos.distance_squared_to(at)>1.5: continue
		for k in 6:
			if q.pos.is_equal_approx(_slot(at,k)):
				packed.append(q)
				break
	return packed

func _dock_words(at: Vector3) -> String:
	var n := _stored(at).size()
	if farm.hand.has("q"):
		if farm.hand.q.n==0: return ""
		return "放上集货台（%d/6）"%n if n<6 else "集货台已满"
	if not farm.empty(): return ""
	if n==0: return "集货台 · 抱来货筐，停好三轮车后对牌子装车"
	var yard = farm.areas["场部"]
	if yard.trike.global_position.distance_to(to_global(at))>6: return "已集货%d筐 · 三轮车停到6米内"%n
	var count := mini(n,yard.ROOM-yard.aboard().size())
	return "装上三轮车 · %d筐"%count if count>0 else "车斗满了"

func _dock_use(at: Vector3) -> void:
	var packed := _stored(at)
	if farm.hand.has("q"):
		var q: Dictionary = farm.hand.q
		if q.n<=0: return
		for k in 6:
			var pos := _slot(at,k)
			if packed.any(func(other): return other.pos.is_equal_approx(pos)): continue
			farm.clear()
			q.at = "地"
			q.pos = pos
			farm.sync()
			return
		return
	var yard = farm.areas["场部"]
	if not farm.empty() or yard.trike.global_position.distance_to(to_global(at))>6: return
	var count := mini(packed.size(),yard.ROOM-yard.aboard().size())
	if count<=0: return
	for i in count: packed[i].at = "车"
	farm.sync()
	farm.say("装车%d筐，台上还剩%d筐"%[count,packed.size()-count])

func _basket_words() -> String:
	if farm.empty(): return "拿个空筐"
	if farm.hand.has("q") and farm.hand.q.n==0: return "归还空筐"
	return ""

func _basket() -> void:
	if farm.empty(): farm.new_basket()
	elif farm.hand.has("q") and farm.hand.q.n==0: farm.lose(farm.hand.q)

func _count(i: int) -> int:
	var picked: Array = today().get("采收",[])
	return picked[i] if i<picked.size() else 0

func refresh() -> void:
	stamp = farm.day.date
	winter = farm.frozen()
	for i in batches.size():
		var n := _count(i)
		for j in batches[i].size(): batches[i][j].visible = not winter and j>=n

func _words(i: int, at: Vector3) -> String:
	var row: Array = sites[i]
	var left: int = row[4]-_count(i)
	if farm.frozen(): return "冬季休采 · "+row[2]
	if left<=0: return row[2]+"今天已收完"
	if not farm.room(row[2],at,6): return "收%s需要空筐 · 附近筐架可取"%row[2]
	return "%s%s · 还剩%d份 · 按住连采"%[row[3],row[2],left]

func _start(i: int, at: Vector3) -> void:
	var before := _count(i)
	_pick(i,at)
	if _count(i)==before: return
	var remaining: int = sites[i][4]-_count(i)
	if remaining<=0: return
	var date: int = farm.day.date
	farm.hold(handles[i],0.42*remaining, _pick.bind(i,at),func(k: int) -> void:
		if k>1: _pick(i,at),0.42,func() -> bool:
		return farm.day.date==date and not farm.frozen() and farm.ready_hands() and not farm.room(sites[i][2],at,6).is_empty())

func _pick(i: int, at: Vector3) -> void:
	if stamp!=farm.day.date or winter!=farm.frozen(): refresh()
	var n := _count(i)
	if winter or n>=batches[i].size(): return
	if not farm.stow(sites[i][2],at,6): return farm.say("拿个空筐，或把同种货的筐放在脚边")
	var picked: Array = today().get("采收",[])
	while picked.size()<sites.size(): picked.append(0)
	picked[i] = n+1
	today()["采收"] = picked
	batches[i][n].hide()

func _produce(s: Shaper, kind: String, j: int) -> void:
	var x := -0.45+j*0.3
	match kind:
		"黄瓜":
			s.push(Transform3D(Basis(Vector3.BACK,1.5),Vector3(x,0.84+0.42*(j%2),0.07)))
			Art.item(s,kind,Vector3.ZERO)
			s.pop()
		"菠菜":
			for k in 3: Art.item(s,kind,Vector3(-0.48+j*0.24,0.19,k*0.23-0.23),j+k)
		"红枣":
			for k in 9: Art.item(s,kind,Vector3(x+s.rnd(-0.09,0.09),1.25+(j%2)*0.37+s.rnd(-0.1,0.1),0.31+s.rnd(-0.05,0.05)))
		"香菇":
			for k in 5: Art.item(s,kind,Vector3(x+s.rnd(-0.08,0.08),0.38,k*0.155-0.31))
		"蜂蜜","蜂蜡":
			for k in 3: Art.item(s,kind,Vector3(-0.28+j*0.23+k*0.09,0.92,0.22-j*0.14))
		_:
			for k in (5 if kind=="大虾" else 1):
				Art.item(s,kind,Vector3(-0.31+j*0.31,0.34,k*0.09-0.16 if kind=="大虾" else 0.0),1.3 if kind=="大虾" else 0.2)

func _bed(s: Shaper, tall: bool) -> void:
	s.solid_box(-0.68,0,-0.45,0.68,0.16,0.45,Shaper.PLANK,Art.WOOD)
	s.box(-0.64,0.16,-0.41,0.64,0.19,0.41,Shaper.SOIL,Color("604330"))
	if not tall: return
	for x in [-0.59,0.59]:
		s.tube(Vector3(x,0,0),Vector3(x,1.86,0),0.035,0.026,7,Shaper.WOOD,Art.WOOD)
	for i in 4:
		var y := 0.5+i*0.42
		s.tube(Vector3(-0.7,y,0),Vector3(0.7,y,0),0.018,0.018,6,Shaper.WOOD,Art.WOOD)
		var x := -0.45+i*0.3
		s.tube(Vector3(x,0.17,0),Vector3(x,1.78,0),0.011,0.008,6,Shaper.LEAF,Color("548337"))
		for k in 13:
			var o := Vector3(x,0.28+0.118*k,0)
			s.leaf(o,Vector3(1 if k%2 else -1,0.34,s.rnd(-1,1)),0.23,0.17,s.vary(Color("518336"),0.25),0,2)
			if k%4==1: s.ell(o+Vector3(0,0,0.06),Vector3.ONE*0.026,6,4,Shaper.PLAIN,Color("ffcc37"))

func _tree(s: Shaper) -> void:
	s.tube(Vector3.ZERO,Vector3.UP*1.6,0.105,0.05,9,Shaper.WOOD,Art.WOOD)
	for j in 4:
		var stem := Vector3(-0.45+j*0.3,1.32+(j%2)*0.37,0.31)
		s.tube(Vector3.UP*1.08,stem,0.026,0.012,6,Shaper.WOOD,Art.WOOD)
		for k in 6: s.leaf(stem,Vector3(cos(k),0.6,sin(k)),0.19,0.1,Color("61833a"),0,2)
	for i in 9:
		var tip := Vector3(cos(i*2.4)*0.48,1.22+i*0.11,sin(i*2.4)*0.36)
		s.tube(Vector3.UP*0.73,tip,0.044,0.014,7,Shaper.WOOD,Art.WOOD)
		for k in 26:
			var d := Vector3(s.rnd(-1,1),s.rnd(-0.6,0.8),s.rnd(-1,1))
			s.leaf(tip+d*0.14,d,0.24,0.13,s.vary(Color("61833a"),0.26),0,2)

func _logs(s: Shaper) -> void:
	for x in [-0.48,0.48]: s.solid_box(x-0.06,0,-0.43,x+0.06,0.18,0.43,Shaper.WOOD,Art.WOOD)
	for k in 5:
		var p := Vector3(0,0.28,k*0.16-0.32)
		s.tube(p-Vector3.RIGHT*0.67,p+Vector3.RIGHT*0.67,0.096,0.095,10,Shaper.GREY_WOOD,s.vary(Color("65452e"),0.19),true)

func _hive(s: Shaper, honey: bool) -> void:
	for x in [-0.32,0.32]: s.solid_box(x-0.048,0,-0.3,x+0.048,0.28,0.3,Shaper.WOOD,Art.WOOD)
	for k in 3:
		var y := 0.25+k*0.2
		s.solid_box(-0.42,y,-0.34,0.42,y+0.19,0.34,Shaper.PLANK,Color("ecc367" if honey else "74a69e"))
		s.box(-0.11,y+0.08,0.34,0.11,y+0.12,0.35,Shaper.PLAIN,Color("49372b"))
	s.box(-0.47,0.85,-0.39,0.47,0.92,0.39,Shaper.WOOD,Color("f3e1ae"))
	s.box(-0.37,0.24,0.34,0.37,0.28,0.49,Shaper.WOOD,Art.WOOD)

func _trap(s: Shaper) -> void:
	s.solid_box(-0.53,0,-0.32,0.53,0.3,0.32,Shaper.PLANK,Color("476963"))
	s.box(-0.51,0.3,-0.31,0.51,0.313,0.31,Shaper.GLOSS,Color("729c96"))
	for e in [-1,1]:
		s.box(-0.55,0.29,e*0.32-0.03,0.55,0.36,e*0.32+0.03,Shaper.WOOD,Art.WOOD)
		s.tube(Vector3(e*0.39,0.27,-0.32),Vector3(e*0.39,-0.23,-1.6),0.013,0.013,6,Shaper.STRAW,Art.STRAW)
		s.ell(Vector3(e*0.39,-0.22,-1.6),Vector3(0.09,0.14,0.09),8,6,Shaper.PAINT,Color("e86527"))
