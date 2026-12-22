extends Node3D
## 生活道具共用旅人的局部坐标，原点是手掌握持点。
var items := {}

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
	var n: Node3D = items[title]
	n.show()
	n.position = at
	n.rotation = angles

func clear() -> void:
	for item in items.values(): item.hide()

func _ready() -> void:
	var bottle := _item("水瓶")
	_piece(bottle,Vector3.ZERO,Vector3(.083,.19,.083),"4194b6",true)
	_piece(bottle,Vector3(0,.105,0),Vector3(.065,.026,.065),"99d7e5",true)
	_piece(bottle,Vector3(0,.134,0),Vector3(.036,.04,.036),"84c7d5",true)
	_piece(bottle,Vector3(0,.025,0),Vector3(.086,.06,.086),"e5d4aa",true)
	_piece(bottle,Vector3(0,.045,0),Vector3(.087,.012,.087),"279a88",true)
	var milk := _item("奶瓶")
	_piece(milk,Vector3.ZERO,Vector3(.058,.13,.058),"f4efe2",true)
	_piece(milk,Vector3(0,.075,0),Vector3(.062,.026,.062),"e59a9a",true)
	_piece(milk,Vector3(0,.1,0),Vector3(.022,.034,.022),"d9b48a",true)
	for i in 3: _piece(milk,Vector3(0,-.035+.026*i,.027),Vector3(.022,.004,.006),"5b8fb0")
	var diaper := _item("尿布")
	_piece(diaper,Vector3.ZERO,Vector3(.2,.018,.15),"f7f6f0")
	_piece(diaper,Vector3(0,.012,.05),Vector3(.24,.012,.035),"a9d3e6")
	var box := _item("便当")
	_piece(box,Vector3.ZERO,Vector3(.26,.065,.18),"993c27")
	_piece(box,Vector3(0,.034,0),Vector3(.27,.014,.19),"e8a65d")
	_piece(box,Vector3(-.05,.045,0),Vector3(.135,.018,.155),"dfc69a")
	for i in 6:
		_piece(box,Vector3(.04+.046*(i%2),.058,.047*(i/2-1)),Vector3(.04,.03,.04),"72ac51" if i%2 else "eb863d",true)
	var sticks := _item("筷子")
	for side in [-1,1]:
		_piece(sticks,Vector3(-.055,0,side*.011),Vector3(.255,.009,.009),"d4a66b").rotation.y = side*-.05
	_piece(sticks,Vector3(-.17,0,0),Vector3(.04,.036,.038),"f1ac54",true)
	var phone := _item("手机")
	_piece(phone,Vector3.ZERO,Vector3(.085,.166,.015),"1b2231")
	_piece(phone,Vector3(0,0,.009),Vector3(.075,.145,.004),"276181")
	_piece(phone,Vector3(0,.029,.012),Vector3(.041,.004,.041),"80e6eb",true).rotation.x = PI/2
	for side in [-1,1]:
		_piece(phone,Vector3(.022*side,-.05,.012),Vector3(.015,.004,.015),"6bce85" if side>0 else "e95c44",true).rotation.x = PI/2
	var parcel := _item("包裹")
	_piece(parcel,Vector3.ZERO,Vector3(.44,.29,.3),"bf8852")
	_piece(parcel,Vector3.ZERO,Vector3(.065,.293,.303),"e8bb77")
	_piece(parcel,Vector3(-.113,.148,0),Vector3(.12,.004,.14),"fcf4dd")
	for i in 10:
		_piece(parcel,Vector3(-.155+.009*i,.151,.03),Vector3(.003+.003*(i%2),.002,.055),"29353e")
	var towel := _item("毛巾")
	_piece(towel,Vector3.ZERO,Vector3(.29,.17,.036),"217f76")
	for side in [-1,1]:
		_piece(towel,Vector3(side*.112,0,0),Vector3(.013,.173,.039),"f6f5df")
	var drops := _item("水花")
	for i in 10:
		_piece(drops,Vector3(sin(i*4.1)*.14,-.025*i,cos(i*2.7)*.06),Vector3(.012,.029,.012),"80e6eb",true)
	# 做饭：锅铲、手里的炒锅、茶杯和热气
	var spatula := _item("锅铲")
	_piece(spatula,Vector3(0,.12,0),Vector3(.022,.24,.022),"6a4630",true)
	_piece(spatula,Vector3(0,-.03,0),Vector3(.012,.1,.012),"b4b8bb",true)
	_piece(spatula,Vector3(0,-.1,.015),Vector3(.085,.07,.006),"b4b8bb").rotation.x = .5
	var wok := _item("炒锅")
	_piece(wok,Vector3.ZERO,Vector3(.32,.07,.32),"26241f",true)
	_piece(wok,Vector3(0,.038,0),Vector3(.25,.012,.25),"d8963d",true)
	for i in 5:
		_piece(wok,Vector3(sin(i*2.3)*.07,.05,cos(i*1.7)*.07),Vector3(.035,.02,.035),"72ac51" if i%2 else "eb863d",true)
	_piece(wok,Vector3(.26,.03,0),Vector3(.2,.025,.03),"3a2a20").rotation.z = .2
	var cup := _item("茶杯")
	_piece(cup,Vector3.ZERO,Vector3(.07,.085,.07),"f2ead8",true)
	_piece(cup,Vector3(0,.037,0),Vector3(.058,.006,.058),"b5732d",true)
	_piece(cup,Vector3(.045,0,0),Vector3(.02,.05,.012),"f2ead8")
	var steam := _item("热气")
	for i in 7:
		_piece(steam,Vector3(sin(i*2.1)*.06,.06*i,cos(i*1.3)*.05),Vector3(.03+.006*i,.03,.03+.006*i),"f4f6f8",true)
	# 家里：摊开的书、扫帚、浇花的喷壶
	var book := _item("书")
	for side in [-1,1]:
		_piece(book,Vector3(side*.075,0,0),Vector3(.15,.014,.21),"35608a").rotation.z = side*.22
		_piece(book,Vector3(side*.074,.012,0),Vector3(.14,.014,.195),"f3efe2").rotation.z = side*.22
	var broom := _item("扫帚")
	_piece(broom,Vector3(0,-.25,0),Vector3(.022,1.05,.022),"b98a55",true)
	_piece(broom,Vector3(0,-.86,0),Vector3(.3,.2,.05),"c9a45c")
	_piece(broom,Vector3(0,-.76,0),Vector3(.2,.05,.055),"9a3b3b")
	var can := _item("喷壶")
	_piece(can,Vector3(0,-.09,0),Vector3(.13,.15,.13),"5a8fc0",true)
	_piece(can,Vector3(0,-.06,-.13),Vector3(.022,.17,.022),"4a7cab",true).rotation.x = -.9
	_piece(can,Vector3(0,.02,.03),Vector3(.02,.02,.12),"4a7cab")
	# 钓鱼：竿沿 +Y 伸出，原点在握把。线是单位长度，按需拉伸。
	var rod := _item("鱼竿")
	_piece(rod,Vector3(0,.1,0),Vector3(.034,.26,.034),"a8643a",true)
	_piece(rod,Vector3(0,.02,0),Vector3(.06,.05,.06),"2f3438",true)
	_piece(rod,Vector3(0,1.15,0),Vector3(.014,1.9,.014),"283a46",true)
	_piece(rod,Vector3(.03,.05,0),Vector3(.05,.05,.05),"b4b8bb",true).rotation.z = PI/2
	var line := _item("鱼线")
	_piece(line,Vector3(0,.5,0),Vector3(.004,1,.004),"e9eef0",true)
	var float_ := _item("浮漂")
	_piece(float_,Vector3(0,.04,0),Vector3(.07,.08,.07),"f0f0e8",true)
	_piece(float_,Vector3(0,.11,0),Vector3(.045,.07,.045),"e3402e",true)
	var fish := _item("鱼")
	_piece(fish,Vector3.ZERO,Vector3(.06,.24,.035),"9fb6c0",true)
	_piece(fish,Vector3(0,-.14,0),Vector3(.075,.05,.012),"7c949f").rotation.z = PI/4
	_piece(fish,Vector3(0,.06,.016),Vector3(.012,.012,.006),"1b2231",true).rotation.x = PI/2

## 线从 a 拉到 b，两点都在旅人的局部坐标里。
func stretch(title: String, a: Vector3, b: Vector3) -> void:
	var n: Node3D = items[title]
	var dir := b - a
	if dir.length() < .001:
		n.hide()
		return
	n.show()
	n.position = a
	n.basis = Basis(Quaternion(Vector3.UP,dir.normalized()))*Basis.from_scale(Vector3(1,dir.length(),1))
