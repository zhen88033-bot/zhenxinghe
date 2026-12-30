extends Node3D
## 生活道具共用旅人的局部坐标，原点是手掌握持点。
var items := {}  # 已经做出来的

func _piece(parent: Node3D, at: Vector3, size: Vector3, tint: String, round_shape := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if round_shape:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 18
		cylinder.height = 1
		part.mesh = cylinder
	else:
		part.mesh = BoxMesh.new()
	part.material_override = DetailMat.paint(tint,DetailMat.PAINT,false,0.0,1.0 if tint in ["80e6eb","fff3b0"] else 0.0)
	parent.add_child(part)
	part.position = at
	part.scale = size
	return part

func _item(title: String) -> Node3D:
	var n := Node3D.new()
	n.name = title
	add_child(n)
	items[title] = n
	n.hide()
	return n

func put(title: String, at: Vector3, angles := Vector3.ZERO) -> void:
	var n: Node3D = items[title] if items.has(title) else _make(title)
	n.show()
	n.position = at
	n.rotation = angles

func clear() -> void:
	for item in items.values(): item.hide()

## 每个路人都带着这一套，用到哪件才做哪件；全做好藏着的话，一个人就多一百多个节点跟着走
func _make(title: String) -> Node3D:
	var n := _item(title)
	match title:
		"水瓶":
			_piece(n,Vector3.ZERO,Vector3(.083,.19,.083),"4194b6",true)
			_piece(n,Vector3(0,.105,0),Vector3(.065,.026,.065),"99d7e5",true)
			_piece(n,Vector3(0,.134,0),Vector3(.036,.04,.036),"84c7d5",true)
			_piece(n,Vector3(0,.025,0),Vector3(.086,.06,.086),"e5d4aa",true)
			_piece(n,Vector3(0,.045,0),Vector3(.087,.012,.087),"279a88",true)
		"奶瓶":
			_piece(n,Vector3.ZERO,Vector3(.058,.13,.058),"f4efe2",true)
			_piece(n,Vector3(0,.075,0),Vector3(.062,.026,.062),"e59a9a",true)
			_piece(n,Vector3(0,.1,0),Vector3(.022,.034,.022),"d9b48a",true)
			for i in 3: _piece(n,Vector3(0,-.035+.026*i,.027),Vector3(.022,.004,.006),"5b8fb0")
		"尿布":
			_piece(n,Vector3.ZERO,Vector3(.2,.018,.15),"f7f6f0")
			_piece(n,Vector3(0,.012,.05),Vector3(.24,.012,.035),"a9d3e6")
		"便当":
			_piece(n,Vector3.ZERO,Vector3(.26,.065,.18),"993c27")
			_piece(n,Vector3(0,.034,0),Vector3(.27,.014,.19),"e8a65d")
			_piece(n,Vector3(-.05,.045,0),Vector3(.135,.018,.155),"dfc69a")
			for i in 6:
				_piece(n,Vector3(.04+.046*(i%2),.058,.047*(i/2-1)),Vector3(.04,.03,.04),"72ac51" if i%2 else "eb863d",true)
		"筷子":
			for side in [-1,1]:
				_piece(n,Vector3(-.055,0,side*.011),Vector3(.255,.009,.009),"d4a66b").rotation.y = side*-.05
			_piece(n,Vector3(-.17,0,0),Vector3(.04,.036,.038),"f1ac54",true)
		"手机":
			var real: Node3D = preload("res://脚本/手机机身.gd").other()
			real.scale = Vector3.ONE*1.08
			n.add_child(real)
		"包裹":
			_piece(n,Vector3.ZERO,Vector3(.44,.29,.3),"bf8852")
			_piece(n,Vector3.ZERO,Vector3(.065,.293,.303),"e8bb77")
			_piece(n,Vector3(-.113,.148,0),Vector3(.12,.004,.14),"fcf4dd")
			for i in 10:
				_piece(n,Vector3(-.155+.009*i,.151,.03),Vector3(.003+.003*(i%2),.002,.055),"29353e")
		"折叠外套":
			var s := Shaper.quick()
			var fabric := Color("365b79")
			var cuts := preload("res://工具/家居造型.gd")
			cuts.soft_box(s,-.17,-.13,-.035,.17,.12,.035,.018,Shaper.CLOTH,fabric)
			for side in [-1,1]:
				var x: float = side*.105
				cuts.soft_box(s,x-.052,-.12,-.055,x+.052,.105,-.03,.011,Shaper.CLOTH,fabric.lightened(.08))
			s.box(-.004,-.124,-.04,.004,.105,-.036,Shaper.METAL,Color("d2b580"))
			cuts.soft_box(s,-.079,.08,-.05,.079,.137,.038,.01,Shaper.CLOTH,fabric.darkened(.24))
			n.add_child(s.build("衣领和袖口"))
		"毛巾":
			_piece(n,Vector3.ZERO,Vector3(.29,.17,.036),"217f76")
			for side in [-1,1]:
				_piece(n,Vector3(side*.112,0,0),Vector3(.013,.173,.039),"f6f5df")
		# 给小娃娃洗澡、喂饭
		"水盆":
			_piece(n,Vector3.ZERO,Vector3(.27,.09,.27),"e9e2cf",true)
			_piece(n,Vector3(0,.04,0),Vector3(.285,.014,.285),"5b8fb0",true)
			_piece(n,Vector3(0,.044,0),Vector3(.25,.008,.25),"9fd0dc",true)
		"水瓢":
			_piece(n,Vector3.ZERO,Vector3(.1,.055,.1),"e0a24a",true)
			_piece(n,Vector3(0,.026,0),Vector3(.088,.006,.088),"9fd0dc",true)
			_piece(n,Vector3(0,.012,.1),Vector3(.022,.016,.11),"e0a24a")
		"水线":
			_piece(n,Vector3(0,.5,0),Vector3(.010,1,.010),"b4dfe8",true)
			_piece(n,Vector3(.005,.5,.003),Vector3(.005,1,.005),"d9f0f4",true)
		"澡巾":
			_piece(n,Vector3.ZERO,Vector3(.085,.026,.07),"f2cf6a",true)
			_piece(n,Vector3(0,-.014,0),Vector3(.087,.007,.072),"7fb38a",true)
		"小勺":   # 勺头朝 -Z，饭盛在上头
			_piece(n,Vector3(0,0,.07),Vector3(.011,.008,.12),"f0a64a")
			_piece(n,Vector3(0,-.002,-.012),Vector3(.034,.01,.05),"f6c67c",true)
		"水花":
			for i in 10:
				_piece(n,Vector3(sin(i*4.1)*.14,-.025*i,cos(i*2.7)*.06),Vector3(.012,.029,.012),"80e6eb",true)
		# 做饭：锅铲、手里的炒锅、茶杯和热气
		"锅铲":
			_piece(n,Vector3(0,.12,0),Vector3(.022,.24,.022),"6a4630",true)
			_piece(n,Vector3(0,-.03,0),Vector3(.012,.1,.012),"b4b8bb",true)
			_piece(n,Vector3(0,-.1,.015),Vector3(.085,.07,.006),"b4b8bb").rotation.x = .5
		"炒锅":
			_piece(n,Vector3.ZERO,Vector3(.32,.07,.32),"26241f",true)
			_piece(n,Vector3(0,.038,0),Vector3(.25,.012,.25),"d8963d",true)
			for i in 5:
				_piece(n,Vector3(sin(i*2.3)*.07,.05,cos(i*1.7)*.07),Vector3(.035,.02,.035),"72ac51" if i%2 else "eb863d",true)
			_piece(n,Vector3(.26,.03,0),Vector3(.2,.025,.03),"3a2a20").rotation.z = .2
		"茶杯":
			_piece(n,Vector3.ZERO,Vector3(.07,.085,.07),"f2ead8",true)
			_piece(n,Vector3(0,.037,0),Vector3(.058,.006,.058),"b5732d",true)
			_piece(n,Vector3(.045,0,0),Vector3(.02,.05,.012),"f2ead8")
		"热气":
			for i in 7:
				_piece(n,Vector3(sin(i*2.1)*.06,.06*i,cos(i*1.3)*.05),Vector3(.03+.006*i,.03,.03+.006*i),"f4f6f8",true)
		# 家里：摊开的书、扫帚、浇花的喷壶
		"书":
			for side in [-1,1]:
				_piece(n,Vector3(side*.075,0,0),Vector3(.15,.014,.21),"35608a").rotation.z = side*.22
				_piece(n,Vector3(side*.074,.012,0),Vector3(.14,.014,.195),"f3efe2").rotation.z = side*.22
		"扫帚":
			_piece(n,Vector3(0,-.25,0),Vector3(.022,1.05,.022),"b98a55",true)
			_piece(n,Vector3(0,-.86,0),Vector3(.3,.2,.05),"c9a45c")
			_piece(n,Vector3(0,-.76,0),Vector3(.2,.05,.055),"9a3b3b")
		"喷壶":
			_piece(n,Vector3(0,-.09,0),Vector3(.13,.15,.13),"5a8fc0",true)
			_piece(n,Vector3(0,-.06,-.13),Vector3(.022,.17,.022),"4a7cab",true).rotation.x = -.9
			_piece(n,Vector3(0,.02,.03),Vector3(.02,.02,.12),"4a7cab")
		# 钓鱼：竿沿 +Y 伸出，原点在握把。线是单位长度，按需拉伸。
		"鱼竿":
			_piece(n,Vector3(0,.1,0),Vector3(.034,.26,.034),"a8643a",true)
			_piece(n,Vector3(0,.02,0),Vector3(.06,.05,.06),"2f3438",true)
			_piece(n,Vector3(0,1.15,0),Vector3(.014,1.9,.014),"283a46",true)
			_piece(n,Vector3(.03,.05,0),Vector3(.05,.05,.05),"b4b8bb",true).rotation.z = PI/2
		"鱼线":
			_piece(n,Vector3(0,.5,0),Vector3(.004,1,.004),"e9eef0",true)
		"浮漂":
			_piece(n,Vector3(0,.04,0),Vector3(.07,.08,.07),"f0f0e8",true)
			_piece(n,Vector3(0,.11,0),Vector3(.045,.07,.045),"e3402e",true)
		"鱼":
			_piece(n,Vector3.ZERO,Vector3(.06,.24,.035),"9fb6c0",true)
			_piece(n,Vector3(0,-.14,0),Vector3(.075,.05,.012),"7c949f").rotation.z = PI/4
			_piece(n,Vector3(0,.06,.016),Vector3(.012,.012,.006),"1b2231",true).rotation.x = PI/2
	return n

## 线从 a 拉到 b，两点都在旅人的局部坐标里。
func stretch(title: String, a: Vector3, b: Vector3) -> void:
	var n: Node3D = items[title] if items.has(title) else _make(title)
	var dir := b - a
	if dir.length() < .001:
		n.hide()
		return
	n.show()
	n.position = a
	n.basis = Basis(Quaternion(Vector3.UP,dir.normalized()))*Basis.from_scale(Vector3(1,dir.length(),1))
