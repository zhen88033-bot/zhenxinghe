extends Node3D
## 可自由行走、看窗外、选座的游戏观光客舱。无驾驶舱控制或现实航空技术。
const Art := preload("res://脚本/机场建筑.gd")
const WHITE:=Color("e4e9e5")
const INK:=Color("344954")
const BLUE:=Color("417a92")
const W:=2.20
const L:=11.45
const ROOM:=2.62
const ROWS:=8
var seats: Array[Vector3]=[]
var seat_spots: Array[StaticBody3D]=[]
var door: StaticBody3D
var door_mesh: MeshInstance3D
var status: Label3D
var service
func build(owner_service) -> void:
	service=owner_service
	name="可步行观光客舱"
	var s:=Shaper.quick(105)
	Art.block(s,Vector3(0,-.12,0),Vector3(4.4,.24,23),Color("6d8491"),true,Shaper.INDUSTRIAL_FLOOR)
	# 内外共用一层带真实碰撞的开窗侧壁，不用实心外壳穿进客舱。
	for side in [-1.,1.]:
		var cuts:= [[-L,L]] if side>0 else [[-L,-.75],[.75,L]]
		for q in cuts:
			Art.block(s,Vector3(side*W,.48,(q[0]+q[1])*.5),Vector3(.19,.96,q[1]-q[0]),WHITE,true)
			Art.block(s,Vector3(side*W,2.15,(q[0]+q[1])*.5),Vector3(.19,.94,q[1]-q[0]),WHITE,true)
			Art.block(s,Vector3(side*(W+.103),.70,(q[0]+q[1])*.5),Vector3(.024,.20,q[1]-q[0]),BLUE)
			# 半高透明景窗，看得到真正外景。
			s.glass(Vector3(side*W,.96,q[0]),Vector3(side*W,.96,q[1]),Vector3(side*W,1.68,q[1]),Vector3(side*W,1.68,q[0]),Vector3(side,0,0))
			s.col(side*W-.07,.96,q[0],side*W+.07,1.68,q[1])
		for z in range(-10,11,2):
			if side<0 and z==0: continue
			Art.block(s,Vector3(side*W,1.32,z),Vector3(.16,.76,.13),WHITE)
	# 封闭门顶，前后隔舱，天花和端部外观；客舱没有能操作的飞行控制设备。
	Art.block(s,Vector3(-W,2.38,0),Vector3(.18,.47,1.5),WHITE,true)
	for z in [-L,L]: Art.block(s,Vector3(0,1.31,z),Vector3(4.4,2.62,.18),WHITE,true)
	Art.block(s,Vector3(0,2.58,0),Vector3(4.4,.18,23),WHITE,true)
	for x in [-1.53,1.53]:
		Art.block(s,Vector3(x,2.26,0),Vector3(.90,.36,21.8),Color("c4d1d2"),false)
		for z in range(-10,11,2): Art.block(s,Vector3(x,2.15,z),Vector3(.85,.025,.10),Color("9eaeae"))
	# 外观仅作游戏客机识别：机身两端圆润壳体、翼面、轮子与机尾。无内部控制结构。
	for z in [-13.0,13.0]: s.ell(Vector3(0,1.3,z),Vector3(2.19,1.38,2.5),20,10,Shaper.PAINT,WHITE)
	for side in [-1.,1.]:
		s.hexa([Vector3(side*2.1,-.35,1.3),Vector3(side*8.4,-.35,4.1),Vector3(side*8.4,-.35,5.5),Vector3(side*2.1,-.35,3.4),Vector3(side*2.1,-.15,1.3),Vector3(side*8.4,-.15,4.1),Vector3(side*8.4,-.15,5.5),Vector3(side*2.1,-.15,3.4)],Shaper.PAINT,Color("afc3ca"))
		s.tube(Vector3(side*4.6,-.27,.6),Vector3(side*4.6,-.27,2.9),.56,.56,16,Shaper.PAINT,BLUE,true)
	for x in [-1.15,1.15]: s.ell(Vector3(x,-.18,3.9),Vector3(.18,.36,.36),14,8,Shaper.PLAIN,INK)
	Art.block(s,Vector3(0,2.83,12.3),Vector3(.22,2.4,3.1),BLUE)
	# 交错八排两侧座位；中央通道完整畅通，不占西侧门口。
	for row in ROWS:
		var z: float=[-9.1,-7.0,-4.9,-2.8,2.6,4.7,6.8,8.9][row]
		for side in [-1.,1.]:
			var x: float=side*1.25
			seats.append(Vector3(x,0,z-.35))
			Art.block(s,Vector3(x,.20,z+.10),Vector3(.13,.40,.34),Color("8397a0"),true,Shaper.INDUSTRIAL_STEEL)
			Art.block(s,Vector3(x,.48,z),Vector3(1.25,.16,.59),BLUE,true,Shaper.CLOTH)
			Art.block(s,Vector3(x,.91,z+.25),Vector3(1.25,.76,.13),BLUE,true,Shaper.CLOTH)
			Art.block(s,Vector3(x,1.29,z+.25),Vector3(.56,.13,.14),Color("dfe1d7"),false,Shaper.CLOTH)
			for k in [-.60,.60]: Art.block(s,Vector3(x+k,.69,z),Vector3(.08,.11,.56),Color("bec9c9"),false)
	var m:=s.build("观光机舱实体")
	add_child(m)
	# 活动舱门只在接通廊桥时开放，航行中为可见实体壁。
	door=StaticBody3D.new()
	door.position=Vector3(-W,1.11,0)
	add_child(door)
	var cs:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.18,2.22,1.5)
	cs.shape=shape
	door.add_child(cs)
	door_mesh=MeshInstance3D.new()
	var slab:=BoxMesh.new(); slab.size=shape.size
	var mat:=StandardMaterial3D.new(); mat.albedo_color=WHITE
	slab.material=mat;door_mesh.mesh=slab
	door.add_child(door_mesh)
	for i in seats.size():
		var at:=seats[i]
		var pos:=Vector3(signf(at.x)*.68,.86,at.z+.16)
		var spot:=preload("res://脚本/人生互动.gd").make(self,pos,Vector3(.30,.50,.54),"",service.choose_seat.bind(i))
		spot.words=service.seat_words.bind(i)
		seat_spots.append(spot)
		Art.label(self,"%d%s"%[i/2+1,"A" if i%2==0 else "B"],Vector3(at.x,1.35,at.z+.24),.12,PI,INK)
	status=Art.label(self,"素塔本场观光往返",Vector3(0,1.91,-L+.12),.18,0,INK)
	for z in [-8.,0.,8.]:
		var light:=OmniLight3D.new();light.position=Vector3(0,2.34,z);light.omni_range=7;light.light_energy=.85;light.light_color=Color("fff8ef");light.distance_fade_enabled=true;light.distance_fade_begin=35;add_child(light)
	set_open(true)
func set_open(open: bool) -> void:
	if not is_instance_valid(door): return
	door.collision_layer=0 if open else 1
	door_mesh.visible=not open
func contains(world_at:Vector3,extra:=0.0)->bool:
	var p:=to_local(world_at)
	return absf(p.x)<W+extra and absf(p.z)<L+extra and p.y>-.22-extra and p.y<ROOM+extra
func seat_name(i:int)->String:
	return "%d%s"%[i/2+1,"A" if i%2==0 else "B"]
