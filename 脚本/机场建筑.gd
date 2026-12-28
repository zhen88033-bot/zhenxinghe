extends RefCounted
## 真实可步行航站楼与廊桥；坐标为机场局部，外门向 +Z。
const BLUE := Color("45738a")
const INK := Color("263d50")
const PALE := Color("dfe9e6")
const TEAL := Color("257f77")
const FLOOR := .12
const GATE_X := 25.0
const WALK_Z := -23.0
const DOCK := Vector3(74,.26,-23)
const Parts := preload("res://脚本/楼房细部.gd")
static func block(s: Shaper,p: Vector3,size: Vector3,c: Color,solid:=false,mat:=Shaper.INDUSTRIAL_PAINT) -> void:
	var a:=p-size*.5; var b:=p+size*.5
	if solid: s.solid_box(a.x,a.y,a.z,b.x,b.y,b.z,mat,c)
	else: s.box(a.x,a.y,a.z,b.x,b.y,b.z,mat,c)
static func label(parent: Node3D,title:String,at:Vector3,h:float,yaw:=0.0,color:=Color.WHITE) -> Label3D:
	var l:=Label3D.new()
	l.font=preload("res://资源/字体.tres")
	l.text=title
	l.font_size=64
	l.pixel_size=h/64.0
	l.outline_size=1
	l.modulate=color
	l.shaded=true
	l.position=at
	l.rotation.y=yaw
	l.visibility_range_end=100
	parent.add_child(l)
	return l
static func glass_x(s: Shaper,a:float,b:float,z:float,y0:float,y1:float) -> void:
	s.glass(Vector3(a,y0,z),Vector3(b,y0,z),Vector3(b,y1,z),Vector3(a,y1,z),Vector3.BACK)
	s.col(a,y0,z-.06,b,y1,z+.06)
static func desk(s: Shaper,x:float,z:float,tint:Color) -> void:
	block(s,Vector3(x,.52,z),Vector3(4.6,.8,1.08),tint,true)
	block(s,Vector3(x,.98,z),Vector3(4.8,.13,1.20),PALE,true,Shaper.INDUSTRIAL_STEEL)
	for dx in [-1.55,1.55]:
		block(s,Vector3(x+dx,1.18,z-.24),Vector3(.48,.33,.12),INK)
		block(s,Vector3(x+dx,1.19,z-.17),Vector3(.41,.22,.016),Color("708fa4"))
	block(s,Vector3(x,1.07,z+.15),Vector3(.54,.025,.29),Color("ede6cf"))
static func bench(s: Shaper,x:float,z:float) -> void:
	for i in 3:
		var xx:=x+i*.7
		block(s,Vector3(xx,.45,z),Vector3(.63,.14,.58),BLUE,true,Shaper.CLOTH)
		block(s,Vector3(xx,.80,z-.27),Vector3(.63,.56,.13),BLUE,true,Shaper.CLOTH)
	for dx in [0.,1.4]: block(s,Vector3(x+dx,.22,z),Vector3(.11,.44,.44),Color("7f969c"),true,Shaper.INDUSTRIAL_STEEL)
static func build(port: Node3D) -> void:
	var s:=Shaper.quick(219)
	# 室内地砖、两侧公共入口及中央大门，不再是一整块实心模型。
	block(s,Vector3(0,.035,-24),Vector3(94,.17,30),Color("bcc6c4"),true,Shaper.FLOOR_TILE)
	block(s,Vector3(0,.04,-5.5),Vector3(96,.12,7.5),Color("a4aeab"),false,Shaper.INDUSTRIAL_FLOOR)
	var door_x := [-29.0,0.,29.0]
	var gaps := [[-47.,-32.],[-26.,-3.],[3.,26.],[32.,47.]]
	for q in gaps:
		block(s,Vector3((q[0]+q[1])*.5,.45,-9),Vector3(q[1]-q[0],.66,.22),BLUE,true)
		glass_x(s,q[0],q[1],-9,.78,5.15)
	for x in door_x:
		block(s,Vector3(x,3.1,-9),Vector3(6.,.28,.32),BLUE)
		glass_x(s,x-3,x+3,-9,3.25,5.15)
		block(s,Vector3(x,3.45,-6.9),Vector3(7.9,.20,4.9),Color("9dabaf"))
		for dx in [-3.7,3.7]: block(s,Vector3(x+dx,1.78,-5.25),Vector3(.19,3.3,.19),Color("9aaeb6"),true,Shaper.INDUSTRIAL_STEEL)
	# 站厅后墙观景带：透明玻璃和完整实体碰撞。
	block(s,Vector3(0,.58,-39),Vector3(94,.92,.24),BLUE,true)
	glass_x(s,-47,47,-39,1.04,5.2)
	block(s,Vector3(-47,3.25,-24),Vector3(.26,6.25,30),PALE,true)
	# 东侧墙留廊桥口（Z=-23 附近）。
	for q in [[-39.,-24.6],[-21.4,-9.]]:
		block(s,Vector3(47,3.25,(q[0]+q[1])*.5),Vector3(.26,6.25,q[1]-q[0]),PALE,true)
	block(s,Vector3(47,4.62,WALK_Z),Vector3(.26,3.12,3.2),PALE,true)
	for x in range(-45,46,5):
		for z in [-9.,-39.]: block(s,Vector3(x,2.73,z),Vector3(.17,5.28,.29),Color("849da6"),false,Shaper.INDUSTRIAL_STEEL)
	block(s,Vector3(0,5.78,-24),Vector3(95,.96,30.5),PALE,true,Shaper.INDUSTRIAL_STEEL)
	block(s,Vector3(0,6.3,-24),Vector3(101,.40,33.2),Color("eef2ed"),false,Shaper.CORRUGATED)
	block(s,Vector3(0,5.58,-8.85),Vector3(95,.48,.34),INK)
	# 值机和票务柜台、行李周转台、公共座椅，独立留有足够站位。
	desk(s,-17,-15.8,BLUE)
	desk(s,-17,-24.2,TEAL)
	block(s,Vector3(-24.8,.62,-24.2),Vector3(4.4,.96,1.8),Color("71838a"),true,Shaper.INDUSTRIAL_STEEL)
	block(s,Vector3(-24.8,1.14,-24.2),Vector3(4.2,.08,1.62),INK)
	for i in 3: block(s,Vector3(-26.2+i*1.25,1.45,-24.2),Vector3(.67,.54,.38),[Color("986b4b"),Color("3d5365"),Color("867c57")][i])
	for x in [1.,5.2,9.4,13.6]:
		for z in [-30.6,-34.2]: bench(s,x,z)
	# 公共候机区沿轴线铺设导向带，只有东侧登机口门禁区受票据控制。
	for z in range(-34,-10): block(s,Vector3(21,.127,z),Vector3(.17,.008,.45),TEAL)
	for q in [[-39.,-24.5],[-21.5,-9.]]:
		block(s,Vector3(GATE_X,1.06,(q[0]+q[1])*.5),Vector3(.18,1.88,q[1]-q[0]),Color("b7c5c8"),true,Shaper.INDUSTRIAL_STEEL)
		block(s,Vector3(GATE_X,2.08,(q[0]+q[1])*.5),Vector3(.22,.09,q[1]-q[0]),TEAL)
	block(s,Vector3(23.8,.57,-25.4),Vector3(.64,.90,.78),BLUE,true)
	block(s,Vector3(23.8,1.1,-25.4),Vector3(.64,.15,.75),INK)
	# 廊桥保持和机舱相同的地板，真实静态碰撞及防护边墙。
	block(s,Vector3(59.47,.17,WALK_Z),Vector3(25.06,.18,3.2),Color("a6b4b3"),true,Shaper.INDUSTRIAL_FLOOR)
	for z in [WALK_Z-1.54,WALK_Z+1.54]:
		block(s,Vector3(59.42,.70,z),Vector3(24.9,.88,.13),BLUE,true)
		glass_x(s,47.05,71.88,z,1.14,2.68)
	block(s,Vector3(59.42,2.77,WALK_Z),Vector3(24.9,.17,3.2),Color("dfe7e3"),true,Shaper.CORRUGATED)
	for x in range(49,72,4):
		for z in [WALK_Z-1.5,WALK_Z+1.5]: block(s,Vector3(x,1.49,z),Vector3(.10,2.46,.12),Color("94a8ad"),false,Shaper.INDUSTRIAL_STEEL)
	for x in [-38.,-19.,0.,19.,38.]:
		for z in [-15.,-27.,-36.]: Parts.lit(s,x-1,5.24,z-.12,x+1,5.30,z+.12,Color("f6f7ef"),1.6)
	var mesh:=s.build("可步行的素塔航站楼及廊桥")
	port.add_child(mesh)
	# 室外无限地面与站厅地砖有极小高差。实测远郊坐标下直接台阶会卡住，
	# 三处入口增加真正薄坡板，用旋转碰撞体连续接上地板，而非修改玩家坐标。
	for x in door_x:
		var ramp:=StaticBody3D.new()
		ramp.name="入口无障碍坡板"
		ramp.position=Vector3(x,-.018,-8.02)
		ramp.rotation.x=.10
		ramp.collision_layer=1|32
		var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(5.95,.08,2.24);c.shape=shape;ramp.add_child(c)
		var m:=MeshInstance3D.new();var slab:=BoxMesh.new();slab.size=shape.size
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color("adb9b8");slab.material=mat;m.mesh=slab;ramp.add_child(m)
		port.add_child(ramp)
	for x in [-22.,0.,22.]:
		for z in [-16.,-32.]:
			var l:=OmniLight3D.new()
			l.position=Vector3(x,4.6,z)
			l.omni_range=20.0
			l.light_energy=.75
			l.light_color=Color("fff5e5")
			l.distance_fade_enabled=true
			l.distance_fade_begin=70
			port.add_child(l)
	label(port,"枕川素塔机场  ZCS",Vector3(0,5.8,-8.64),.62)
	label(port,"售  票   ·   同址观光往返",Vector3(-17,2.22,-15.17),.28,0,INK)
	label(port,"值  机   ·   旅行文件核对",Vector3(-17,2.22,-23.57),.28,0,INK)
	label(port,"行李周转展示",Vector3(-24.8,2.05,-23.28),.22,0,INK)
	label(port,"候  机  区   /   可自由进出公共大厅",Vector3(8,3.5,-35.8),.31,0,INK)
	label(port,"A 01    登机 / 到达",Vector3(25.05,2.75,WALK_Z),.27,-PI/2,INK)
	label(port,"观光往返 · 登机廊桥",Vector3(48.2,2.60,WALK_Z),.20,-PI/2,INK)
