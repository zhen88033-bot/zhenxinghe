extends "res://脚本/农活.gd"
## 两列四排，塘边沿南埂一字排开，留出拉网的路。
const BANK := [0,-20,-16,-12,-8,-4,4,8]
var sites := []
var batches := []
var stamp := -1
var winter := false

func build() -> void:
	var models := {}
	for group in Book.HARVEST_GROUPS:
		for source in Book.HARVEST:
			var row: Array = source.duplicate()
			var column := group%2
			var line := group/2
			match row[0]:
				"菜地": row[1] += Vector3(4*column,0,-3*line)
				"苗圃": row[1] += Vector3(-4.5*column,0,3*line)
				"羊圈": row[1] += Vector3(-4*column,0,3*line)
				"鱼塘": row[1] += Vector3(BANK[group],0,0)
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
		var groups := []
		for j in row[4]:
			var mesh := Art.kept(["待采",kind,j],func(w: Shaper) -> void: _produce(w,kind,j))
			var m := Art.show(mesh,32)
			add_child(m)
			m.position = at
			groups.append(m)
		batches.append(groups)
		spot(at,Vector3(1.25,h,0.85),_words.bind(i,at),_pick.bind(i,at+Vector3.UP*h*0.7))

	_lanes("菜地",Vector3(12.05,0,1.5),"瓜菜区")
	_lanes("苗圃",Vector3(-18.25,0,11.5),"林下菌果")
	_lanes("羊圈",Vector3(-18,0,11.5),"养蜂区")
	for x in [-11,11]:
		_station(farm.areas["鱼塘"].position+Vector3(x,0,14.3),"塘边收鲜")

func _lanes(zone: String, center: Vector3, title: String) -> void:
	var s := Shaper.new(1743)
	var at: Vector3 = farm.areas[zone].position+center
	Dress.headland(s,Rect2(-0.68,-5.6,1.36,12.8),0.034,Color("b09b78"))
	for j in 4:
		for side in [-1,1]:
			var x: float = side*2.02
			var z := j*3.0-4.5
			Dress.headland(s,Rect2(x-1.55,z-0.65,3.1,1.3),0.025,Color("887252" if zone!="羊圈" else "988764"))
			if zone=="羊圈":
				for k in 16:
					var base := Vector3(x+s.rnd(-1.4,1.4),0.03,z-0.64)
					var tip := base+Vector3(0,s.rnd(0.22,0.48),0)
					s.tube(base,tip,0.007,0.005,4,Shaper.LEAF,Color("678544"))
					s.leaf(base,Vector3(0.3,1,0.4),0.23,0.075,Color("72944a"),0,2)
					s.ell(tip,Vector3(0.055,0.032,0.055),6,4,Shaper.LEAF,Color("ffca37" if k%3 else "fff3c7"))
	put(s,title+"作业道",65).position = at
	_station(at+Vector3(-1.55,0,6.95),title)

func _station(at: Vector3, title: String) -> void:
	var s := Shaper.new(225)
	for x in [-0.8,0.8]:
		s.solid_box(x-0.05,0,-0.32,x+0.05,1.45,-0.22,Shaper.WOOD,Art.WOOD)
	s.solid_box(-0.94,0,-0.37,0.94,0.14,0.42,Shaper.PLANK,Art.WOOD)
	s.box(-1.05,1.45,-0.51,1.05,1.53,0.52,Shaper.CORRUGATED,Color("546d60"))
	put(s,title+"筐架",55).position = at
	plaque(title+" · 取筐",at+Vector3(0,1.19,-0.18),0.16,1.56,Color("395848"))
	for x in [-0.46,0.35]:
		for j in 4:
			var m := Art.show(Art.basket("",0),36)
			add_child(m)
			m.position = at+Vector3(x,0.14+j*0.115,0.08)
	spot(at,Vector3(1.85,1.15,0.87),_basket_words,_basket)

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
	return "%s%s · 还剩%d份"%[row[3],row[2],left]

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
