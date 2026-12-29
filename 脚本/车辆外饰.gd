extends RefCounted
## 预制车的固定外饰。车头朝 +X，门和转向轮沿用各自的活动节点。
const INK := Color("171e29")
const STEEL := Color("a7b6c3")
static var meshes := {}

static func fit(frame: Node3D, kind: String) -> void:
	if not meshes.has(kind):
		var s := Shaper.quick()
		match kind:
			"三轮车","环卫三轮车": _trike(s)
			"皮卡": _pickup(s)
			"跑车","流星超跑","逐日超跑": _sport(s,kind)
			"破晓喷气超跑": _jet(s)
			_: return
		meshes[kind] = s.mesh()
	var detail := MeshInstance3D.new()
	detail.name = "外饰"
	detail.mesh = meshes[kind]
	frame.add_child(detail)

static func _trike(s: Shaper) -> void:
	for d: float in [-1,1]:
		var z := d*0.623
		for i in 4:
			var x := -1.41+i*0.37
			s.box(x,0.68,z-0.005,x+0.29,0.735,z+0.005,Shaper.GLOSS,Color("f4e8c8"))
			s.box(x,0.68,z-0.007,x+0.115,0.735,z+0.007,Shaper.GLOSS,Color("bc3426"))
		s.path([Vector3(-1.39,0.61,z),Vector3(-1.32,0.48,z),Vector3(-1.19,0.48,z),Vector3(-1.12,0.61,z)],0.019,8,Shaper.METAL,STEEL)
		s.box(-1.12,0.13,d*0.5-0.095,-1.095,0.53,d*0.5+0.095,Shaper.PLAIN,INK)
		s.box(-1.126,0.16,d*0.5-0.08,-1.119,0.19,d*0.5+0.08,Shaper.GLOSS,Color("dd4428"))

static func _pickup(s: Shaper) -> void:
	# 护杠在牌照和灯碗外侧，轮眉沿原轮拱。
	s.path([Vector3(2.24,0.37,-0.50),Vector3(2.39,0.48,-0.50),Vector3(2.39,0.78,-0.45),Vector3(2.37,0.85,-0.36),Vector3(2.37,0.85,0.36),Vector3(2.39,0.78,0.45),Vector3(2.39,0.48,0.50),Vector3(2.24,0.37,0.50)],0.036,12,Shaper.METAL,INK)
	for d: float in [-1,1]:
		for x: float in [-1.34,1.34]:
			var arc := []
			for i in 23:
				var a := lerpf(0.29,PI-0.29,i/22.0)
				arc.append(Vector3(x+0.441*cos(a),0.35+0.441*sin(a),d*(0.914+0.022*sin(a))))
			s.path(arc,0.037,8,Shaper.PLAIN,INK)
			for i in [2,6,11,16,20]:
				var p: Vector3 = arc[i]
				s.tube(p,p+Vector3.BACK*d*0.041,0.014,0.012,8,Shaper.CHROME,STEEL,true)
		s.path([Vector3(-0.80,1.78,d*0.76),Vector3(-1.42,1.19,d*0.82),Vector3(-2.08,1.19,d*0.82)],0.029,10,Shaper.METAL,INK)

static func _sport(s: Shaper, kind: String) -> void:
	var accent: Color = {"跑车":Color("d9ad63"),"流星超跑":Color("e0f3ff"),"逐日超跑":Color("ff7815")}[kind]
	var span := 0.94 if kind=="跑车" else 1.01
	for d: float in [-1,1]:
		# 前分流板，从车头中线逐渐向翼子板收回
		var edge := []
		for i in 17:
			var u := i/16.0
			edge.append(Vector3(2.20-0.45*pow(u,3),0.184+0.027*pow(u,4),d*span*u))
		for i in 16:
			var a: Vector3 = edge[i]
			var b: Vector3 = edge[i+1]
			var back := Vector3.LEFT*(0.34-0.23*pow(i/15.0,3))
			s.quad(a,b,b+back,a+back,Vector3.UP,Shaper.PLAIN,INK)
		s.path(edge,0.026,8,Shaper.PLAIN,INK)
		for i in edge.size(): edge[i]+=Vector3(0.023,0.007,d*0.014*i/16)
		s.path(edge,0.009,6,Shaper.GLOSS,accent)
		var z := d*0.94
		s.box(-0.91,0.172,z-0.06,0.88,0.223,z+0.06,Shaper.PLAIN,INK)
		s.path([Vector3(-0.88,0.223,d*0.984),Vector3(-0.70,0.201,d*1.002),Vector3(0.85,0.201,d*1.002)],0.014,6,Shaper.GLOSS,accent)
		for i in 3:
			var fin := d*(0.14+i*0.19)
			s.box(-2.185,0.144,fin-0.012,-1.76,0.28,fin+0.012,Shaper.PLAIN,INK)
		if kind=="逐日超跑":
			for i in 2:
				s.path([Vector3(1.69,0.32+i*0.08,d*0.89),Vector3(1.8,0.27+i*0.08,d*0.99),Vector3(1.97,0.25+i*0.08,d*0.81)],0.022,6,Shaper.PLAIN,INK)

static func _jet(s: Shaper) -> void:
	for d: float in [-1,1]:
		var pts := [Vector3(2.56,0.733,d*0.78),Vector3(2.93,0.562,d*0.55),Vector3(3.24,0.419,d*0.34)]
		s.path(pts,0.056,8,Shaper.PLAIN,INK)
		for i in pts.size(): pts[i]+=Vector3(0.023,0.045,0)
		s.path(pts,0.018,8,Shaper.GLOSS,Color("59e3ff"))
		for i in 3:
			var z := d*(0.32+0.103*i)
			s.box(1.88,0.761,z-0.028,2.24,0.783,z+0.028,Shaper.PLAIN,INK)
