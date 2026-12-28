extends Node3D
## 两个实体候车厅接入一座可步行的岛式站台。独立售票机、检票机和候车信息屏。
const Line := preload("res://脚本/铁路线路.gd")
const Carry := preload("res://脚本/搬货.gd")
const P := Shaper.PLAIN
const SLAB := Shaper.SLAB
const METAL := Shaper.METAL
const INK := Color("263d53")
const ICE := Color("e2e5e2")
const STEEL := Color("929ea4")
const GOLD := Color("f2c230")
var railway
var index := 0
var depth: float
var platform: Node3D
var platform_center: Vector3
var kiosks: Array[Vector3] = []
var gate: Vector3
var boards: Array[Label3D] = []
var ticket_view: Label3D
var ticket_receipt: Node3D
var gate_status: Label3D
var people: Array[Node3D] = []
var wander := 0.0

func build(owner, id: int, routes: Array) -> void:
	railway = owner
	index = id
	depth = 22.0 if id==0 else 38.0
	name = Line.NAMES[id]+"客运"
	transform = Transform3D(Basis(Vector3.UP,Line.YAWS[id]),Line.HALLS[id])
	var a: Transform3D = routes[0].frame(routes[0].stops[id])
	var b: Transform3D = routes[1].frame(routes[1].stops[id])
	var mid := (a.origin+b.origin)*.5
	platform_center = to_local(railway.to_global(mid))
	platform = Node3D.new()
	platform.name = "岛式站台"
	add_child(platform)
	platform.transform = transform.affine_inverse()*Transform3D(a.basis,mid)
	platform.position.y = 0.0
	make_platform()
	make_hall()
	make_bridge()

func box(s: Shaper, at: Vector3, size: Vector3, tone: Color, solid := false) -> void:
	var a := at-size/2
	var b := at+size/2
	if solid: s.solid_box(a.x,a.y,a.z,b.x,b.y,b.z,METAL if tone==STEEL else P,tone)
	else: s.box(a.x,a.y,a.z,b.x,b.y,b.z,P,tone)

func make_platform() -> void:
	var s := Shaper.quick(693+index)
	# 窄岛两侧是实际双线；板端斜坡、侧边黄线、可见列车车门。
	var a: Transform3D = railway.trains[0].route.frame(railway.trains[0].route.stops[index])
	var b: Transform3D = railway.trains[1].route.frame(railway.trains[1].route.stops[index])
	var width := minf(1.6,absf((a.origin-b.origin).dot(a.basis.z))*.5-1.40)
	box(s,Vector3(0,.45,0),Vector3(72,.9,width*2),Color("a8a7a1"),true)
	for side in [-1,1]:
		box(s,Vector3(0,.91,side*(width-.19)),Vector3(72,.025,.12),GOLD)
		box(s,Vector3(0,.68,side*width),Vector3(72,.09,.045),ICE)
		for x in range(-34,35,2): box(s,Vector3(x,.92,side*(width-.37)),Vector3(.10,.025,.10),GOLD)
	# 北侧短雨棚，楼梯和车门处特意留空。
	for x in [-31,-19,19,31]:
		box(s,Vector3(x,2.85,0),Vector3(.20,3.9,.20),STEEL,true)
	for side in [-1,1]:
		box(s,Vector3(side*25,4.83,0),Vector3(22,.18,width*2-.15),ICE,true)
		box(s,Vector3(side*25,4.63,0),Vector3(22,.13,.26),INK)
	for x in [-27,-21,23,29]:
		box(s,Vector3(x,1.15,0),Vector3(2.0,.49,.50),INK,true)
		box(s,Vector3(x,1.46,0),Vector3(2.0,.12,.55),STEEL)
	for x in [-14,14]:
		box(s,Vector3(x,2.55,0),Vector3(.10,1.85,.10),STEEL)
		box(s,Vector3(x,3.42,0),Vector3(3.7,.66,.13),INK)
		Carry.text(platform,"1 高铁  ·  2 普速",Vector3(x,3.42,.078),.25,Color.WHITE,0.0,60)
		Carry.text(platform,"1 高铁  ·  2 普速",Vector3(x,3.42,-.078),.25,Color.WHITE,PI,60)
	platform.add_child(s.build("实体岛式站台"))
	Carry.text(platform,Line.NAMES[index],Vector3(-24,3.4,.1),.34,Color.WHITE)
	for x in [-17,19]:
		var person := preload("res://脚本/旅人.gd").new()
		person.grown("会计",true,35,35+int(x),false)
		platform.add_child(person)
		person.position = Vector3(x,.92,0)
		person.pose.call_deferred(PI/2,0,0,false,false)
		people.append(person)

func make_hall() -> void:
	var s := Shaper.quick(815+index)
	var dest: String = Line.NAMES[1-index]
	for id in 2:
		var x: float = -3.9 if id==0 else 3.9
		var at := Vector3(x,0,depth-4.6)
		kiosks.append(at)
		box(s,at+Vector3(0,.95,0),Vector3(1.04,1.9,.62),INK,true)
		box(s,at+Vector3(0,1.35,.33),Vector3(.83,.68,.045),Color("537c99"))
		box(s,at+Vector3(0,.72,.33),Vector3(.67,.11,.05),STEEL)
		box(s,at+Vector3(0,2.12,0),Vector3(2.45,.44,.14),INK)
		var kind := "高铁" if id==0 else "普速"
		Carry.text(self,kind+" 售票机",at+Vector3(0,2.12,.09),.23,Color.WHITE)
		Carry.text(self,dest+"\n¥"+str(railway.FARES[id]),at+Vector3(0,1.35,.36),.16,Color.WHITE)
		Carry.handle(self,at+Vector3(0,0,.44),Vector3(1.05,1.95,.52),func(): return "购买 %s → %s 车票"%[kind,dest],func(): railway.buy(index,id))
	# 候车信息屏和票据预览（真实状态随购票及检票改变）。
	box(s,Vector3(0,3.35,depth-11),Vector3(10.0,1.70,.16),INK)
	box(s,Vector3(-4.6,1.32,depth-11),Vector3(.15,2.65,.15),STEEL)
	box(s,Vector3(4.6,1.32,depth-11),Vector3(.15,2.65,.15),STEEL)
	Carry.text(self,"铁路客运 · 列车动态",Vector3(0,3.92,depth-10.90),.30,Color("f1eac1"))
	for id in 2: boards.append(Carry.text(self,"",Vector3(0,3.38-id*.49,depth-10.89),.25,Color("9df1d0")))
	box(s,Vector3(-3.9,1.2,depth-7.0),Vector3(1.2,.18,.58),STEEL,true)
	ticket_view = Carry.text(self,"尚未购票",Vector3(-3.9,1.72,depth-6.65),.17,Color("f6ebba"))
	var paper := Shaper.quick(43)
	box(paper,Vector3.ZERO,Vector3(.36,.016,.19),Color("f9e8bc"))
	box(paper,Vector3(-.12,.012,0),Vector3(.07,.008,.17),Color("8ab5bb"))
	for i in 6: box(paper,Vector3(.04+i*.018,.014,-.02),Vector3(.007,.008,.07),INK)
	ticket_receipt = paper.build("打印车票样张")
	add_child(ticket_receipt)
	ticket_receipt.position = Vector3(-3.9,1.304,depth-7.0)
	ticket_receipt.hide()
	# 闸机位于后门中心通道，显示本车票的核验结果。
	gate = Vector3(0,0,-depth+15.5)
	for side in [-1,1]:
		box(s,gate+Vector3(side*1.3,.55,0),Vector3(.78,1.1,1.2),STEEL,true)
		box(s,gate+Vector3(side*1.3,1.12,0),Vector3(.58,.06,.42),INK)
		box(s,gate+Vector3(side*1.3,1.18,.15),Vector3(.28,.06,.18),Color("67d9af"))
	box(s,gate+Vector3(0,2.85,0),Vector3(4.7,.54,.14),INK)
	Carry.text(self,"检票口 · 站台通道",gate+Vector3(0,2.85,.09),.27,Color.WHITE)
	Carry.handle(self,gate+Vector3(-1.3,0,.56),Vector3(.90,1.35,.8),func(): return "刷票检票（不需要时可直接离开）",func(): railway.check_ticket(index))
	Carry.handle(self,gate+Vector3(1.3,0,.56),Vector3(.90,1.35,.8),func(): return "退未登车的车票",func(): railway.refund(index))
	gate_status = Carry.text(self,"检票",gate+Vector3(-1.3,1.40,.35),.18,Color.WHITE)
	Carry.text(self,"退票",gate+Vector3(1.3,1.40,.35),.18,Color.WHITE)
	add_child(s.build("售票候车与检票"))

func make_bridge() -> void:
	var s := Shaper.quick(162+index)
	# 从候车厅后门步行上天桥，跨越第一条轨道，沿岛式站台纵向楼梯下降。
	# 平台局部中点使用真实双线距离，不会把几何压在轨道上。
	var y := 5.05
	var z0 := -depth+11.8
	var start := z0-12.6
	var top := platform_center.z
	for i in 18:
		var h := (i+1)*y/18.0
		box(s,Vector3(0,h/2-.06,z0-(i+.5)*.65),Vector3(3.1,h,.66),Color("a6adb0"))
		for side in [-1,1]: box(s,Vector3(side*1.53,h+.6,z0-(i+.5)*.65),Vector3(.075,1.2,.66),STEEL,true)
	var lo := minf(start,top)
	var hi := maxf(start,top)
	box(s,Vector3(0,y-.14,(lo-.75+hi-2.0)/2),Vector3(3.1,.28,hi-lo-1.25),Color("a6adb0"),true)
	for side in [-1,1]:
		var edge := lo+2.0 if side>0 else lo-.75
		box(s,Vector3(side*1.53,y+.6,(edge+hi+.75)/2),Vector3(.08,1.2,hi+.75-edge),STEEL,true)
	add_child(s.build("跨线天桥和上行梯"))
	# 连续坡面消除不同年龄玩家跨阶能力的差异，视觉下方保留结构踏带。
	ramp(self,Vector3(0,.08,z0),Vector3(0,y+.34,z0-12.6),3.02,false)
	ramp(self,Vector3(0,y+.34,z0-12.6),Vector3(0,y,z0-14.6),3.02,false)
	# 天桥到站台的另一段，沿实际站台轴向。行走高度与列车门槛齐平。
	var stair := Shaper.quick(271+index)
	box(stair,Vector3(0,y-.14,0),Vector3(3.0,.28,2.75),Color("a6adb0"),true)
	for i in 16:
		var h := lerpf(y,.9,(i+1)/16.0)
		var x := 1.5+(i+.5)*.68
		box(stair,Vector3(x,h-.24,0),Vector3(.69,.28,1.36),Color("a6adb0"))
		for side in [-1,1]: box(stair,Vector3(x,h+.51,side*.68),Vector3(.69,1.03,.075),STEEL,true)
	for x in [-.9,1.1]: box(stair,Vector3(x,y/2,0),Vector3(.16,y,.16),STEEL,true)
	platform.add_child(stair.build("下行站台梯"))
	ramp(platform,Vector3(1.5,y,0),Vector3(12.38,.9,0),1.34,true)
	Carry.text(self,"站台  ↑",Vector3(0,2.55,z0+1),.28,Color.WHITE)
	Carry.text(platform,"出站  ↑",Vector3(13.5,2.3,.13),.25,Color.WHITE,PI/2)

func ramp(parent: Node3D, a: Vector3, b: Vector3, width: float, along_x: bool) -> void:
	var node := StaticBody3D.new()
	node.name = "连续坡面"
	parent.add_child(node)
	var length := a.distance_to(b)
	var angle := atan2(b.y-a.y,Vector2(a.x-b.x,a.z-b.z).length())
	node.rotation = Vector3(angle,0,0) if not along_x else Vector3(0,0,angle)
	node.position = (a+b)*.5-node.basis.y*.10
	var size := Vector3(length+.10,.20,width) if along_x else Vector3(width,.20,length+.10)
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("a1a9ac")
	material.roughness = .87
	var face := MeshInstance3D.new()
	face.mesh = mesh
	face.material_override = material
	node.add_child(face)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	node.add_child(cs)

func tick(dt: float) -> void:
	for id in 2: boards[id].text = railway.trains[id].caption()
	var t: Dictionary = railway.ticket()
	ticket_view.text = "尚未购票" if t.is_empty() else "%s · %s"%[railway.trains[int(t.track)].kind,{"paid":"待检票","checked":"已检票","aboard":"乘车中","used":"已使用"}.get(t.state,"")]
	ticket_receipt.visible = not t.is_empty() and t.origin==index and t.state in ["paid","checked"]
	gate_status.text = "已检票" if not t.is_empty() and t.origin==index and t.state=="checked" else "检票"
	wander += dt
	# 站台旅客根据到站状态从候车区移动到相应车门附近，不穿越站台边缘。
	for i in people.size():
		var person := people[i]
		var train = railway.trains[i]
		var target := Vector3(-8.4 if i==0 else -11.0,.92,0) if train.station==index else Vector3(-17 if i==0 else 19,.92,0)
		var delta: Vector3 = target-person.position
		if delta.length()>.08:
			person.position = person.position.move_toward(target,dt*1.25)
			person.pose(atan2(delta.x,delta.z),0,wander*3,false,false,false,false,false,delta.normalized()*1.25)
		else: person.pose(0,0,0,false,false)