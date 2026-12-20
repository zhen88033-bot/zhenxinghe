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
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint)
	material.roughness = .62
	if tint in ["80e6eb","fff3b0"]:
		material.emission_enabled = true
		material.emission = Color(tint)
	part.material_override = material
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
