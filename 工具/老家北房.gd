extends SceneTree
## 53238–53371。按现有18米面宽估算各开间，局部坐标与东院相同。
## Godot --headless --script res://工具/老家北房.gd
const S := preload("res://工具/造型.gd")
const WHITE := Color("eceae2")
const FRAME := Color("49413c")
const TEAL := Color("169da6")
const RED := Color("b82d25")
const IRON := Color("3e3938")
const PINK := Color("eaa2af")
const GOLD := Color("cc934f")
const WOOD := Color("965f39")
var house := Node3D.new()
var s := S.new(53256)

func _initialize() -> void:
	_shell()
	_bedroom()
	_kitchen()
	_kang()
	_lounge()
	_yard()
	var west_builder := s
	s = S.new(53289)
	_pantry()
	s = west_builder
	var err := _save("北房与东院")
	if err == OK:
		_west()
		err = _save("西院棚架")
	house.free()
	quit(err)

func _part(title: String) -> void:
	house.add_child(s.build(title))
	s = S.new(53325 + house.get_child_count())

func _own(n: Node) -> void:
	for child in n.get_children():
		child.owner = house
		_own(child)

func _save(title: String) -> int:
	house.name = title
	_own(house)
	var packed := PackedScene.new()
	var err := packed.pack(house)
	if err == OK:
		err = ResourceSaver.save(packed, "res://场景/%s.scn" % title, ResourceSaver.FLAG_COMPRESS)
	for child in house.get_children(): child.free()
	return err

func _rod(a: Vector3, b: Vector3, r := 0.022, c := WHITE) -> void:
	s.tube(a,b,r,r,10,S.METAL,c,true)

func _pot(p: Vector3, r: float, h: float, c: Color) -> void:
	s.lathe(p,[[0,0],[r*0.75,0],[r,h],[r*0.89,h],[r*0.68,0.015],[0,0.015]],20,S.GLOSS,c)

func _radiator(x: float, z: float, count: int) -> void:
	for y in [0.33,0.79]:
		_rod(Vector3(x,y,z),Vector3(x+count*0.085,y,z),0.035)
	for i in count:
		var a := x+i*0.085
		s.box(a,0.29,z-0.05,a+0.068,0.83,z+0.05,S.PAINT,WHITE)

# 乳白铁框、腰板和上亮窗，洞口单独留出。
func _screen(a: float, b: float, z: float, panes: int, base := 1.02) -> void:
	s.col(a,0.18,z-0.03,b,2.85,z+0.03)
	s.box(a,0.18,z-0.025,b,base,z+0.025,S.PAINT,Color("dcdad1"))
	for i in panes+1:
		var x := lerpf(a,b,float(i)/panes)
		s.box(x-0.018,0.18,z-0.04,x+0.018,2.85,z+0.04,S.METAL,WHITE)
	for y in [base,2.23,2.82]:
		s.box(a,y-0.02,z-0.04,b,y+0.02,z+0.04,S.METAL,WHITE)
	s.glass(Vector3(a,base,z),Vector3(b,base,z),Vector3(b,2.85,z),Vector3(a,2.85,z),Vector3.BACK)

func _shell() -> void:
	s.solid_box(0,0,-14,18,0.18,-8,S.FLOOR_TILE,Color("a39d90"))
	s.solid_box(0.13,0,-8,17.87,0.15,-6.75,S.CONCRETE,S.C.conc)
	s.solid_box(0.15,2.85,-13.85,17.85,2.95,-8.15,S.PLASTER,WHITE)
	s.wall_x(-0.15,18.15,-14,0.3,0,3.2,[],S.BRICK,S.C.brick,{pz=[S.PLASTER,WHITE]})
	for x in [0,18]:
		s.wall_z(-13.85,-8.15,x,0.3,0,3.2,[],S.BRICK,S.C.brick,{"px" if x==0 else "nx":[S.PLASTER,WHITE]})
	s.wall_z(-13.85,-8.15,12.45,0.18,0.18,2.85,[],S.PLASTER,WHITE)
	var holes := [[0.6,4.04,0.94,2.57],[4.83,5.91,0.94,2.57],[6,7,0.18,2.3],[7.09,8.08,0.94,2.57],[8.84,12.04,0.94,2.57],[12.85,13.85,0.18,2.3],[14.05,17.46,0.94,2.57]]
	# 墙洞比门框外沿小一厘米、比窗台面低一厘米：洞壁藏进框里，不和框贴在同一个面上闪。
	var cuts := holes.map(func(q): return [q[0]-0.05,q[1]+0.05,0.12,2.35] if q[2]<0.5 else [q[0],q[1],0.93,q[3]])
	s.wall_x(-0.15,18.15,-8,0.3,0,3.2,cuts,S.PLASTER,WHITE,{pz=[S.FACADE,Color("d8c9ae")]})
	for i in [0,1,3,4,6]:
		var curtain := TEAL if i==0 else Color("d7ae86") if i==4 else Color.TRANSPARENT
		var panes := 3 if i in [0,4,6] else 1
		# 中门两侧窗洞距门框仅 3 厘米，窗台和滴水边一起留出 1 厘米。
		var overhang := 0.02 if i in [1,3] else 0.06
		_window_trim(holes[i][0],holes[i][1],panes,overhang)
		s.window_s(holes[i][0],holes[i][1],0.94,2.57,-8,FRAME,panes,curtain,overhang)
	for x in [6.0,12.85]:
		for a in [x-0.06,x+1]:
			s.solid_box(a,0.1,-8.12,a+0.06,2.36,-7.84,S.METAL,FRAME)
		s.solid_box(x,2.3,-8.12,x+1,2.36,-7.84,S.METAL,FRAME)
		# 过门石：盖住墙根和屋里地砖的接缝，比地砖高出一点，门扇底下还留着缝。
		s.box(x-0.05,0.1,-8.16,x+1.05,0.188,-7.835,S.CONCRETE,Color("b9b4a8"))
		s.col(x-0.05,0,-8.15,x+1.05,0.18,-7.85)
		s.decal(Vector3(x+0.5,2.61,-7.841),0.92,0.21,S.AT.couplet_top)
	for x in [4.44,8.46,12.43]:
		s.decal(Vector3(x,1.74,-7.841),0.23,1.73,S.AT.couplet_r if x>6 else S.AT.couplet_l)
	_facade()
	for i in 90:
		var x := i*0.2
		# 筒瓦的卷边、陶制瓦当和中心凸花
		var clay := Color("aa5934") if i%5 else Color("99512e")
		var tip := Vector3(x,3.07,-7.32)
		s.tube(tip,Vector3(x,3.18,-7.78),0.071,0.066,14,S.GLOSS,clay,true)
		s.tube(tip,tip+Vector3.BACK*0.025,0.078,0.076,16,S.GLOSS,WOOD,true)
		s.tube(tip+Vector3.BACK*0.025,tip+Vector3.BACK*0.032,0.061,0.059,16,S.GLOSS,GOLD,true)
		s.ell(tip+Vector3.BACK*0.032,Vector3(0.031,0.031,0.014),10,5,S.GLOSS,clay)
	# 西卧室与灶房相隔玻璃，另一侧是炕屋的白墙。
	s.at(4.45,0,0,-PI/2)
	_screen(-13.85,-13.36,0,1,0.82)
	_screen(-12.4,-11.5,0,2)
	s.solid_box(-13.36,2.19,-0.03,-12.4,2.24,0.03,S.PAINT,WHITE)
	s.glass(Vector3(-13.36,2.24,0),Vector3(-12.4,2.24,0),Vector3(-12.4,2.85,0),Vector3(-13.36,2.85,0),Vector3.BACK)
	_screen(-10.6,-8.15,0,3)
	s.solid_box(-11.5,2.2,-0.03,-10.6,2.85,0.03,S.PAINT,WHITE)
	s.pop()
	s.wall_z(-13.85,-8.15,8.45,0.13,0.18,2.85,[[-11.5,-10.5,0.18,2.3]],S.PLASTER,WHITE)
	var leaf := S.new()
	leaf.leaf_glass(1,2.12,WHITE,true)
	var door := leaf.build_door("炕屋门",1,2.12,92)
	door.position = Vector3(8.45,0.18,-11.5)
	door.rotation.y = -PI/2
	door.is_open = true
	door.hinge = 0.05
	door.gap = 0.008
	house.add_child(door)
	_part("瓷砖门脸与玻璃隔断")

func _table(x: float, z: float, w: float, d: float, h: float, c: Color) -> void:
	s.at(x,0,z)
	s.box(-w/2,h-0.055,-d/2,w/2,h,d/2,S.PAINT,c)
	for a in [-1,1]:
		for b in [-1,1]:
			var p := Vector3(a*(w/2-0.05),0.18,b*(d/2-0.05))
			_rod(p,p+Vector3.UP*(h-0.2),0.028,FRAME)
	s.col(-w/2,0.18,-d/2,w/2,h,d/2)
	s.pop()

func _bottles(x: float, y: float, z: float, n: int) -> void:
	for i in n:
		var p := Vector3(x+i*0.115,y,z+s.rnd(-0.05,0.05))
		var h := s.rnd(0.11,0.24)
		s.lathe(p,[[0.046,0],[0.046,h*0.76],[0.022,h],[0.022,h+0.02]],10,S.GLOSS,[Color("683426"),Color("365331"),GOLD,WHITE][i%4])
		_rod(p+Vector3.UP*h,p+Vector3.UP*(h+0.035),0.027,RED)
		_rod(p+Vector3.UP*h*0.23,p+Vector3.UP*h*0.58,0.047,WHITE if i%2 else RED)

func _blankets(x: float, z: float, y: float) -> void:
	for i in 3:
		s.ell(Vector3(x,y+0.083+i*0.146,z),Vector3(0.5,0.12,0.37),14,7,S.QUILT,[RED,PINK,Color("9e3949")][i],0.05)
	s.decal(Vector3(x,y+0.499,z),0.38,0.38,S.AT.flower,"u")

func _bedroom() -> void:
	s.col(0.22,0.18,-10.47,2.92,0.8,-8.39)
	s.box(0.22,0.18,-10.47,2.92,0.75,-8.39,S.WOOD,WOOD)
	s.box(0.21,0.75,-10.48,2.93,0.8,-8.38,S.QUILT,Color("ddbc79"))
	s.decal(Vector3(1.56,0.804,-9.43),2.65,2.04,S.AT.quilt,"u")
	_blankets(0.89,-8.88,0.81)
	_radiator(2.95,-8.24,14)
	_table(3.62,-9.28,1.12,0.91,0.94,TEAL)
	_pot(Vector3(3.51,0.94,-9.36),0.19,0.11,WHITE)
	_table(3.6,-10.02,0.37,0.37,0.6,GOLD)
	s.solid_box(0.28,0.18,-12.04,3.97,2.17,-11.54,S.WOOD,WOOD)
	for i in 6:
		var x := 0.3+i*0.61
		s.box(x,0.23,-11.55,x+0.59,2.14,-11.49,S.WOOD,Color("c49763"))
		var a := x+(0.51 if i%2==0 else 0.08)
		_rod(Vector3(a,0.98,-11.46),Vector3(a,1.23,-11.46),0.016,IRON)
	for i in 4:
		s.box(0.42+i*0.57,2.17,-12.01,0.94+i*0.57,s.rnd(2.35,2.58),-11.58,S.PLAIN,Color("b19875"))
	_pot(Vector3(3.35,2.17,-11.78),0.32,0.2,RED)
	s.decal(Vector3(0.158,1.76,-10.33),1.15,0.77,S.AT.picture,"e")
	s.decal(Vector3(0.158,1.85,-11.23),0.45,0.6,S.AT.calendar,"e")
	_rod(Vector3(0.2,2.45,-8.63),Vector3(4.48,2.45,-8.63),0.064,FRAME)
	for i in 3:
		s.ell(Vector3(2.51,0.85+i*0.066,-9.1),Vector3(0.29,0.067,0.4),10,6,S.CLOTH,[FRAME,Color("323949"),IRON][i],0.17)
	_rod(Vector3(3.96,0.94,-9.05),Vector3(3.96,1.22,-9.05),0.078,S.C.steel)
	_rod(Vector3(3.96,1.22,-9.05),Vector3(3.96,1.27,-9.05),0.07,IRON)
	_part("西间花被与衣柜")

func _kitchen() -> void:
	_screen(4.5,5.97,-11.78,2)
	_screen(7.02,8.38,-11.78,2)
	s.solid_box(5.97,2.24,-11.82,7.02,2.85,-11.75,S.PAINT,WHITE)
	# 双锅灶、灶眼、铁锅盖和排烟弯管
	s.at(7.91,0,-12.84,-PI/2)
	s.at(-5.48,0,13.355)
	s.solid_box(4.58,0.18,-13.8,6.38,0.99,-12.91,S.WALL_TILE,WHITE)
	_stove()
	s.pop()
	s.pop()
	# 北墙切菜台，靠门留出侧窗
	s.solid_box(4.55,0.18,-13.82,7.38,0.92,-13.43,S.WOOD,WOOD)
	s.box(4.54,0.92,-13.84,7.4,0.96,-13.41,S.QUARTZ,WHITE)
	s.box(5.18,0.96,-13.79,5.92,0.99,-13.42,S.WOOD,GOLD)
	_pot(Vector3(5.56,0.99,-13.61),0.19,0.09,S.C.steel)
	_pot(Vector3(6.12,0.96,-13.61),0.18,0.12,PINK)
	_pot(Vector3(4.79,0.96,-13.65),0.11,0.08,Color("ffcb46"))
	# 前屋的黑铁炉和通到隔壁的炉筒
	s.solid_box(7.44,0.18,-11.72,8.08,0.83,-11.31,S.METAL,IRON)
	s.box(7.38,0.83,-11.73,8.14,0.88,-11.29,S.METAL,FRAME)
	s.path([Vector3(7.9,0.88,-11.57),Vector3(7.9,2.27,-11.57),Vector3(8.02,2.4,-11.57),Vector3(8.47,2.4,-11.57)],0.068,12,S.METAL,IRON)
	s.lathe(Vector3(7.66,0.88,-11.494),[[0.13,0],[0.17,0.07],[0.14,0.18],[0.06,0.21],[0,0.21]],18,S.CHROME,WHITE)
	s.path([Vector3(7.52,1,-11.494),Vector3(7.57,1.21,-11.494),Vector3(7.77,1.21,-11.494),Vector3(7.81,1,-11.494)],0.015,6,S.METAL,IRON)
	_radiator(7.16,-8.26,13)
	for i in 2:
		var z := -10.15+i*0.91
		s.solid_box(7.75,0.18,z,8.34,1.01,z+0.9,S.WOOD,GOLD)
		for j in 2:
			var d := z+j*0.44
			s.box(7.722,0.23,d+0.018,7.75,0.793,d+0.43,S.PLANK,WOOD)
			s.box(7.721,0.81,d+0.018,7.75,0.993,d+0.43,S.WOOD,WOOD)
			for y in [0.71,0.91]:
				_rod(Vector3(7.698,y,d+0.15),Vector3(7.698,y,d+0.3),0.012,IRON)
		_bottles(7.99,1.06,z+0.11,2)
		s.box(7.71,1.01,z,8.37,1.06,z+0.9,S.WOOD,WOOD)
		_pot(Vector3(8,1.06,z+0.45),0.23,0.16,WHITE)
	s.solid_box(4.54,0.18,-9.96,5.13,1,-8.49,S.WOOD,WHITE)
	for y in [1,1.37,1.74,2.11]:
		s.box(4.51,y,-9.98,5.14,y+0.04,-8.48,S.WOOD,WHITE)
		for i in 5: _pot(Vector3(4.9,y+0.04,-9.8+i*0.28),0.108,0.1,WHITE if i%2 else TEAL)
	for z in [-9.97,-8.52]:
		s.box(4.53,1,z,5.13,2.11,z+0.04,S.WOOD,WHITE)
	_pot(Vector3(5.46,0.18,-9.73),0.27,0.21,RED)
	for i in 23:
		s.ell(Vector3(5.46+s.rnd(-0.16,0.16),s.rnd(0.34,0.45),-9.73+s.rnd(-0.14,0.14)),Vector3(0.067,0.05,0.056),7,4,S.PLAIN,GOLD,0.12)
	# 墙上的圆案板和灶边抹布
	_rod(Vector3(5.38,1.18,-11.83),Vector3(5.38,1.18,-11.9),0.24,WOOD)
	_rod(Vector3(5.19,1.38,-11.68),Vector3(5.86,1.38,-11.68),0.014)
	for i in 3:
		var a := 5.2+i*0.224
		s.box(a,0.98+0.065*i,-11.7,a+0.18,1.396,-11.65,S.CLOTH,[TEAL,WOOD,PINK][i])
	_pot(Vector3(5.43,0.18,-11.38),0.22,0.33,S.C.blue)
	_rod(Vector3(5.18,0.74,-11.44),Vector3(5.75,0.74,-11.44),0.018,FRAME)
	for x in [5.21,5.72]: _rod(Vector3(x,0.18,-11.44),Vector3(x,0.76,-11.44),0.018,FRAME)
	_pot(Vector3(5.46,0.74,-11.44),0.26,0.12,PINK)
	# 南侧绿柜朝北，给门边暖气留空
	s.col(4.96,0.18,-12.32,5.93,1,-11.84)
	s.at(5.93,0,-11.84,PI)
	s.push(Transform3D(Basis.from_scale(Vector3(0.58,1,0.72)),Vector3.ZERO))
	s.at(-6.69,0,13.82)
	s.box(6.72,0.18,-13.8,8.36,0.95,-13.18,S.PAINT,Color("92c4a0"))
	s.box(6.69,0.95,-13.82,8.37,1,-13.15,S.QUARTZ,FRAME)
	_bottles(6.84,1,-13.62,11)
	_pot(Vector3(7.71,1,-13.34),0.17,0.13,WHITE)
	for i in 3:
		var a := 6.75+i*0.53
		s.box(a,0.23,-13.18,a+0.5,0.91,-13.155,S.PAINT,Color("b0d7bd"))
		_rod(Vector3(a+0.15,0.83,-13.12),Vector3(a+0.35,0.83,-13.12),0.013,IRON)
		s.decal(Vector3(a+0.25,0.54,-13.148),0.28,0.28,S.AT.flower)
	for i in 7:
		var p := Vector3(7.11+i*0.115,1.06,-13.27)
		_pot(p-Vector3.UP*0.06,0.056,0.13,TEAL if i%2 else GOLD)
		_rod(p+Vector3.UP*0.07,p+Vector3.UP*0.094,0.057,IRON)
	s.pop()
	s.pop()
	s.pop()
	_part("前屋铁炉与后厨双锅灶")

func _kang() -> void:
	s.solid_box(8.57,0.18,-13.79,12.3,0.78,-11.93,S.WALL_TILE,WHITE)
	s.box(8.55,0.78,-13.8,12.31,0.83,-11.91,S.WOOD,WOOD)
	s.decal(Vector3(9.61,0.834,-12.83),1.98,1.75,S.AT.quilt2,"u")
	_blankets(11.69,-13.31,0.84)
	s.box(8.53,0.83,-13.85,12.35,1.48,-13.83,S.PAINT,Color("bdd3cc"))
	s.solid_box(11.72,0.18,-11.91,12.33,0.89,-8.96,S.PAINT,RED)
	s.box(11.68,0.89,-11.92,12.34,0.94,-8.94,S.GLOSS,RED)
	s.box(11.94,0.94,-10.68,12.07,1.03,-9.97,S.PLAIN,IRON)
	s.box(11.98,1.02,-10.98,12.05,1.83,-9.63,S.PLAIN,S.C.black)
	s.box(11.965,1.06,-10.94,11.98,1.79,-9.67,S.GLOSS,Color("19222b"))
	s.decal(Vector3(12.35,1.92,-11.53),0.97,0.66,S.AT.picture,"w")
	s.decal(Vector3(12.35,2.01,-9.27),0.45,0.62,S.AT.calendar,"w")
	s.decal(Vector3(8.525,1.88,-9.45),1.7,0.41,S.AT.plaque,"e")
	_rod(Vector3(8.48,2.4,-11.57),Vector3(12.36,2.4,-11.57),0.067,S.C.steel)
	_radiator(9.13,-8.25,28)
	_table(10.22,-9.48,1.25,0.78,0.91,TEAL)
	s.box(9.58,0.67,-9.89,10.86,0.93,-9.86,S.CLOTH,TEAL)
	_bottles(9.84,0.91,-9.27,3)
	_pot(Vector3(10.56,0.91,-9.54),0.14,0.09,WHITE)
	_table(11.24,-9.6,0.36,0.42,0.59,WOOD)
	s.solid_box(8.61,0.18,-10.16,9.42,0.61,-8.41,S.METAL,S.C.blue)
	s.box(8.6,0.61,-10.17,9.44,0.71,-8.39,S.QUILT,WHITE)
	s.ell(Vector3(9.01,0.77,-8.68),Vector3(0.37,0.1,0.2),12,6,S.CLOTH,PINK)
	for z in [-10.14,-8.44]:
		s.path([Vector3(8.64,0.57,z),Vector3(8.64,0.94,z),Vector3(9.4,0.94,z),Vector3(9.4,0.57,z)],0.027,8,S.METAL,S.C.blue)
	for i in 5:
		var z := -11.85+i*0.57
		s.box(11.698,0.23,z,11.72,0.83,z+0.55,S.PAINT,Color("a81f19"))
		_rod(Vector3(11.67,0.72,z+0.21),Vector3(11.67,0.72,z+0.35),0.012,GOLD)
	for i in 2:
		s.ell(Vector3(9.1+i*0.75,0.92,-13.48),Vector3(0.34,0.11,0.21),12,6,S.QUILT,PINK if i else WHITE)
	s.decal(Vector3(9.24,2.05,-13.82),0.51,0.51,S.AT.fu,"s",PI/4)
	_rod(Vector3(10.8,2.02,-13.79),Vector3(11.7,2.02,-13.79),0.019,WOOD)
	for i in 3:
		var a := 10.97+i*0.27
		s.ell(Vector3(a,1.65,-13.69),Vector3(0.157,0.44,0.079),10,7,S.CLOTH,[RED,FRAME,Color("8a2e28")][i],0.16)
	_part("炕屋红柜与蓝铁床")

func _sofa(x: float,z: float,yaw: float,n: int) -> void:
	s.at(x,0,z,yaw)
	var w := n*0.4
	s.solid_box(-w-0.1,0.18,-0.4,w+0.1,0.48,0.42,S.WOOD,FRAME)
	var cream := Color("e3c6a3")
	for i in n:
		var a := -w+0.4+i*0.8
		s.box(a-0.395,0.48,-0.33,a+0.395,0.63,0.45,S.CLOTH,cream)
		s.box(a-0.394,0.57,-0.415,a+0.394,1.023,-0.195,S.CLOTH,cream)
		s.ell(Vector3(a,0.83,-0.3),Vector3(0.45,0.31,0.148),14,9,S.CLOTH,cream)
	for a in [-w,w]:
		s.ell(Vector3(a,0.58,0),Vector3(0.135,0.27,0.46),12,7,S.CLOTH,cream)
	s.pop()

func _lounge() -> void:
	s.box(12.55,0.181,-13.84,17.84,0.19,-8.16,S.FLOOR_TILE,WHITE)
	for x in [14.25,15.99]:
		s.wall_z(-13.85,-11.41,x,0.06,0.18,2.85,[],S.WALL_TILE,WHITE)
	for x in [12.56,14.29,16.03]:
		_screen(x+0.83,x+1.67,-11.41,1,0.43)
		s.solid_box(x,2.25,-11.44,x+0.83,2.85,-11.38,S.PAINT,WHITE)
		for y in [0.7,1.13,1.56,1.99]:
			s.decal(Vector3(x+1.22,y,-11.36),0.18,0.18,S.AT.flower)
	for x in [14.33,16.07]:
		s.solid_box(x+0.73,0.18,-13.69,x+1.61,0.57,-11.59,S.PAINT,WHITE)
		s.box(x+0.72,0.57,-13.71,x+1.62,0.68,-11.58,S.QUILT,PINK if x<15 else WHITE)
		_radiator(x+0.74,-13.76,10)
		s.ell(Vector3(x+1.16,0.73,-13.36),Vector3(0.39,0.086,0.23),12,6,S.QUILT,PINK)
	# 洗浴间
	s.solid_box(12.6,0.18,-13.76,13.46,0.94,-13.24,S.GLOSS,FRAME)
	_pot(Vector3(13.01,0.94,-13.51),0.24,0.108,WHITE)
	s.box(12.62,1.21,-13.84,13.45,1.99,-13.8,S.CHROME,S.C.steel)
	_rod(Vector3(13.91,2.18,-13.52),Vector3(13.91,2.18,-12.62),0.25)
	s.path([Vector3(13.98,2,-13),Vector3(14.12,1.04,-13),Vector3(14.12,0.75,-13.43),Vector3(14.12,1.79,-13.65)],0.016,8,S.CHROME,S.C.steel)
	s.solid_box(13.56,0.18,-12.22,14.18,1.09,-11.59,S.GLOSS,WHITE)
	_rod(Vector3(13.87,1.09,-11.91),Vector3(13.87,1.12,-11.91),0.26,FRAME)
	_pot(Vector3(13.85,0.19,-12.56),0.19,0.3,S.C.blue)
	_part("洗浴间与两间小卧室")
	for i in 86:
		var x := 14+i*0.044
		var z := -8.38+0.045*sin(i*1.57)
		s.quad(Vector3(x,0.64,z),Vector3(x+0.044,0.64,-8.38+0.045*sin((i+1)*1.57)),Vector3(x+0.044,2.74,-8.38+0.045*sin((i+1)*1.57)),Vector3(x,2.74,z),Vector3.FORWARD,S.CLOTH,TEAL.lightened(0.07*(i%3)))
	for i in 17:
		var x := 14.11+0.215*i
		var p := Vector3(x,s.rnd(1.38,1.93),-8.436)
		_rod(Vector3(x+0.08,0.68,-8.436),p,0.005)
		for j in 9:
			_rod(p,p+Vector3(cos(j*0.698),sin(j*0.698),0)*0.084,0.008)
	_sofa(15.47,-8.96,PI,3)
	_sofa(17.31,-9.94,-PI/2,2)
	_table(15.66,-10.04,1.33,0.63,0.65,GOLD)
	_pot(Vector3(15.58,0.65,-10.06),0.17,0.095,RED)
	for i in 8:
		s.ell(Vector3(15.58+s.rnd(-0.12,0.12),0.764,-10+s.rnd(-0.12,0.06)),Vector3.ONE*0.057,9,5,S.GLOSS,GOLD if i%2 else S.C.green)
	s.decal(Vector3(17.84,1.84,-10.15),0.68,0.88,S.AT.calendar,"w")
	_pot(Vector3(14.13,0.19,-11.1),0.165,0.27,RED)
	for i in 4:
		var p := Vector3(14.13,0.42,-11.1)
		var q := p+Vector3(s.rnd(-0.14,0.14),s.rnd(0.5,1.63),0)
		_rod(p,q,0.018,S.C.green)
		for j in 6: s.leaf(p.lerp(q,0.3+j*0.13),Vector3(1 if j%2 else -1,0.6,-0.1).normalized(),0.21,0.065,S.C.leaf,0)
	s.box(14.21,0.191,-10.61,16.82,0.204,-9.47,S.QUILT,Color("edc4c6"))
	s.box(14.25,0.204,-10.57,16.78,0.207,-9.51,S.CLOTH,Color("f4d8d7"))
	_rod(Vector3(12.58,2.24,-9.82),Vector3(12.94,2.24,-9.82),0.14,WHITE)
	s.box(12.54,2.1,-10.31,12.83,2.44,-9.33,S.GLOSS,WHITE)
	s.box(12.83,2.12,-10.21,12.84,2.16,-9.42,S.PLAIN,FRAME)
	s.decal(Vector3(12.552,1.62,-9.82),0.88,0.59,S.AT.picture,"e")
	_part("蓝花帘客厅")

func _logs(x: float,z: float,rows: int) -> void:
	for j in rows:
		for i in 7-j:
			var p := Vector3(x+(i+j*0.5)*0.205,0.11+j*0.174,z)
			s.tube(p,p+Vector3(s.rnd(-0.05,0.05),0,s.rnd(0.86,1.18)),0.1,s.rnd(0.08,0.11),16,S.BARK,s.vary(Color("664833"),0.24),true,S.END_GRAIN,s.vary(Color("c49660"),0.24))
	s.col(x-0.1,0,z,x+1.33,rows*0.18,z+1.02)

func _yard() -> void:
	_courtyard()
	s.box(5.74,0,-6.75,8.2,0.029,-5.3,S.YARD_BRICK,Color("8c5a48"))
	_logs(1.3,-6.65,6)
	_logs(2.86,-6.67,4)
	for i in 5:
		_pot(Vector3(7.23+i*0.36,0.15,-7.65),0.162,0.31,[GOLD,RED,IRON,WHITE,TEAL][i])
	# 靠东墙的顶棚、长梯、晾线和杂粮袋
	s.slope(Vector3(14.83,2.46,-7.38),Vector3(3.02,0,0),Vector3(0,-0.26,2.16),Color("789391"),0.04,S.CORRUGATED)
	for x in [14.94,17.65]:
		_rod(Vector3(x,0,-5.37),Vector3(x,2.25,-5.37),0.042,FRAME)
		s.col(x-0.05,0,-5.42,x+0.05,2.25,-5.32)
	for i in 5:
		s.ell(Vector3(15.28+i*0.51,0.54,-7.05),Vector3(0.26,0.43,0.28),10,6,S.CLOTH,GOLD if i%2 else WHITE,0.1)
	s.col(15,0.15,-7.34,17.65,0.95,-6.78)
	for x in [14.13,14.65]:
		_rod(Vector3(x,0,-5.76),Vector3(x,3.95,-7.77),0.029,IRON)
	for i in 12:
		var a := Vector3(14.13,0.21+i*0.31,-5.87-i*0.158)
		_rod(a,a+Vector3.RIGHT*0.52,0.018,IRON)
	s.col(14.09,0,-6.98,14.69,2.4,-5.79)
	for z in [-4.8,-2.7]:
		s.path([Vector3(0.1,2.85,z),Vector3(9,2.55,z),Vector3(17.75,2.85,z)],0.009,5,S.METAL,IRON)
		for x in [0.2,17.72]:
			_rod(Vector3(x,1.95,z),Vector3(x,2.89,z),0.025,IRON)
	_rod(Vector3(9.58,0,3.35),Vector3(9.58,0.031,3.35),0.41,FRAME)
	for i in 7:
		var a := Vector3(9.34,0.034,3.08+0.09*i)
		_rod(a,a+Vector3.RIGHT*0.48,0.009,S.C.steel)
	var car := MeshInstance3D.new()
	car.name = "白色家轿"
	car.mesh = preload("res://脚本/街景造型.gd").car(WHITE,false)
	car.position = Vector3(13.76,0,1.1)
	car.rotation.y = PI
	house.add_child(car)
	s.col(12.87,0,-1,14.65,1.46,3.2)
	# 右窗外的卫星锅及馈源支架
	_rod(Vector3(12.48,1.89,-7.88),Vector3(12.48,2.24,-7.53),0.032,FRAME)
	s.ell(Vector3(12.48,2.27,-7.51),Vector3(0.32,0.31,0.056),18,8,S.PAINT,WHITE)
	for x in [12.27,12.69]:
		_rod(Vector3(x,2.1,-7.49),Vector3(12.48,2.34,-7.16),0.009,FRAME)
	_rod(Vector3(12.48,2.34,-7.16),Vector3(12.48,2.34,-7.09),0.042,IRON)
	_part("东院柴垛与东墙小棚")

func _west() -> void:
	# 从共墙门望进去，左手边为黄色框架，右侧保留沿墙通往住房的小路。
	var yellow := Color("cc9f33")
	for i in 7:
		var x := -4.49+i*0.68
		s.solid_box(x,0,9.96,x+0.05,2.64,10.02,S.PAINT,yellow)
		if i<6 and i!=3:
			s.box(x,0.06,9.98,x+0.68,0.69,10.01,S.METAL,Color("39433f"))
			s.glass(Vector3(x,0.69,10),Vector3(x+0.68,0.69,10),Vector3(x+0.68,2.52,10),Vector3(x,2.52,10),Vector3.FORWARD)
	for y in [0.68,2.06,2.52]:
		s.box(-4.51,y,9.93,-2.45,y+0.06,10.04,S.PAINT,yellow)
		s.box(-1.77,y,9.93,-0.32,y+0.06,10.04,S.PAINT,yellow)
	s.box(-2.45,2.06,9.93,-1.77,2.58,10.04,S.PAINT,yellow)
	s.col(-4.51,0,9.93,-2.41,2.56,10.04)
	s.col(-1.77,0,9.93,-0.32,2.56,10.04)
	_logs(-3.88,10.87,6)
	_logs(-2.25,10.95,5)
	# 木料堆旁的锯马、劈柴和旧板材
	_logs(-1.55,3.56,5)
	_logs(-1.69,4.86,4)
	for z in [3.88,4.87]:
		for k in [-1,1]:
			s.tube(Vector3(-2.63+0.41*k,0,z),Vector3(-2.63-0.18*k,1.04,z),0.047,0.046,6,S.WOOD,WOOD)
	s.box(-2.72,0.68,3.55,-2.55,0.8,5.18,S.WOOD,FRAME)
	s.col(-3.02,0,3.75,-2.24,0.97,5.02)
	for i in 10:
		s.box(-1.39,0.91+i*0.037,3.38,-1.16,0.944+i*0.037,5.32+s.rnd(0,0.6),S.WOOD,s.vary(WOOD,0.2))
	# 鸡网外低矮的遮棚和水桶
	s.slope(Vector3(-13.93,1.54,-2.22),Vector3(3.94,0,0),Vector3(0,-0.25,1.51),Color("a7aba3"),0.04,S.CORRUGATED)
	for x in [-13.8,-10.12]:
		_rod(Vector3(x,0,-0.85),Vector3(x,1.35,-0.85),0.05,WOOD)
		_pot(Vector3(x,0,-0.43),0.18,0.35,S.C.steel)
	for i in 12:
		var a := Vector3(-16.45+s.rnd(0,0.48),0,0.06+i*0.158)
		s.tube(a,a+Vector3(-0.76,s.rnd(1.34,2.2),0.16),0.048,0.036,6,S.WOOD,s.vary(WOOD,0.27))
	s.col(-16.91,0,0,-16,1.6,1.93)
	_part("黄框柴棚与锯马鸡棚")

func _pantry() -> void:
	# 门轴在南边，朝后洞洞内开，门扇贴着左手的隔墙。
	var leaf := S.new()
	var paint := Color("d9d1bc")
	leaf.box(0,0,-0.03,0.96,1.36,0.03,S.PAINT,paint)
	for x in [0,0.89]:
		leaf.box(x,1.36,-0.03,x+0.07,2,0.03,S.PAINT,paint)
	leaf.box(0.07,1.92,-0.03,0.89,2,0.03,S.PAINT,paint)
	leaf.glass(Vector3(0.07,1.36,0),Vector3(0.89,1.36,0),Vector3(0.89,1.92,0),Vector3(0.07,1.92,0),Vector3.BACK)
	for side in [-1,1]:
		leaf.path([Vector3(0.87,0.91,0),Vector3(0.87,0.91,side*0.085),Vector3(0.73,0.91,side*0.085)],0.018,8,S.CHROME,IRON)
	var door := leaf.build_door("后洞洞门",0.96,2,90)
	door.position = Vector3(4.45,0.18,-12.4)
	door.rotation.y = PI/2
	door.hinge = 0.05
	door.gap = 0.02
	house.add_child(door)
	s.at(4.45,0,0,-PI/2)
	_radiator(-12.34,0.125,6)
	for i in 14:
		var z := -12.395+i*0.041
		s.box(z,0.86,0.05,z+0.041,1.43,0.066,S.CLOTH,paint if i%2 else WHITE)
	for i in 4:
		s.decal(Vector3(-12.32+i*0.134,1.06,0.068),0.12,0.12,S.AT.flower)
	_bottles(-12.24,0.83,0.13,3)
	s.pop()
	for i in 6:
		s.ell(Vector3(4.68,1.07,-12.36+i*0.023),Vector3(0.046,0.46,0.024),8,6,S.CLOTH,Color("c85628"),0.1)
	# 高窗下的灰墙，错缝旧砖地面与顶上的小检修口
	s.solid_box(0.15,0.18,-12.16,4.42,2.28,-12.06,S.PLASTER,Color("aaa9a3"))
	s.glass(Vector3(0.15,2.28,-12.11),Vector3(4.41,2.28,-12.11),Vector3(4.41,2.85,-12.11),Vector3(0.15,2.85,-12.11),Vector3.BACK)
	s.col(0.15,2.28,-12.14,4.41,2.85,-12.08)
	for i in 6:
		var post := 0.15+i*0.845
		s.box(post,2.28,-12.14,post+0.03,2.85,-12.08,S.METAL,FRAME)
	s.box(0.16,0.18,-13.849,4.41,2.85,-13.835,S.PLASTER,Color("9c9da3"))
	s.box(0.15,0.18,-13.84,0.16,2.85,-12.16,S.PLASTER,Color("969592"))
	for i in 11:
		for j in 11+i%2:
			var x := 0.16+j*0.39-(i%2)*0.195
			var z := -13.835+i*0.152
			s.box(maxf(0.16,x),0.18,z,minf(4.41,x+0.386),0.19,z+0.149,S.CONCRETE,s.vary(Color("796958"),0.14))
	s.box(0.16,2.83,-13.84,4.42,2.85,-12.15,S.PLASTER,Color("797775"))
	s.box(1.19,2.789,-13.51,1.75,2.83,-12.96,S.WOOD,FRAME)
	s.box(1.23,2.787,-13.47,1.71,2.79,-13,S.PLAIN,Color("191717"))
	# 尽头三门冰箱，蓝色能效贴、指示灯、明线
	s.solid_box(0.18,0.19,-13.24,0.85,1.99,-12.5,S.METAL,S.C.steel)
	for span in [[0.23,0.7],[0.715,1.01],[1.025,1.98]]:
		s.box(0.85,span[0],-13.24,0.91,span[1],-12.5,S.GLOSS,Color("d7e5e6"))
	s.box(0.91,1.69,-13.23,0.915,1.975,-13.11,S.PAINT,WHITE)
	for y in [1.79,1.93]:
		s.box(0.915,y,-13.23,0.918,y+0.04,-13.11,S.PAINT,S.C.blue)
	s.ell(Vector3(0.89,1.85,-13.25),Vector3.ONE*0.012,8,4,S.GLOW,RED)
	s.path([Vector3(3.95,2.32,-12.17),Vector3(2.3,2.15,-12.18),Vector3(1.18,2.12,-12.47),Vector3(0.84,2.08,-13.23),Vector3(0.83,0.25,-13.28)],0.008,5,S.METAL,IRON)
	s.ell(Vector3(0.55,2.06,-12.89),Vector3(0.23,0.08,0.3),12,6,S.CLOTH,paint,0.19)
	# 左边木挂板、毛巾和成袋的粮菜
	s.box(1.06,0.61,-12.21,2.5,1.77,-12.16,S.WOOD,WOOD)
	for i in 18:
		var y := 0.7+i*0.057
		s.box(1.12,y,-12.24,2.44,y+0.023,-12.21,S.WOOD,FRAME)
	for i in 7:
		s.ell(Vector3(1.65+i*0.041,1.13,-12.28),Vector3(0.04,0.31,0.05),8,6,S.CLOTH,GOLD,0.12)
	for i in 7:
		var x := 1.19+i*0.34
		var h := s.rnd(0.17,0.31)
		var c: Color = [paint,WHITE,RED,GOLD,Color("797046"),paint,Color("ad926c")][i]
		s.ell(Vector3(x,0.19+h,-12.39),Vector3(0.19,h,0.21),11,8,S.CLOTH,c,0.16)
		s.ell(Vector3(x,0.19+2*h,-12.39),Vector3(0.066,0.07,0.061),7,5,S.CLOTH,c,0.27)
	s.col(1,0.19,-12.6,3.42,0.66,-12.16)
	# 右手陶缸上搭白案板，搪瓷盘、蓝盆、碗和擀面杖
	for x in [1.82,2.56,3.24,3.92]:
		s.lathe(Vector3(x,0.19,-13.53),[[0.2,0],[0.29,0.45],[0.27,0.62],[0.29,0.66],[0.25,0.66],[0.24,0.45],[0,0.45]],24,S.GLOSS,Color("493328"))
		_rod(Vector3(x,0.84,-13.53),Vector3(x,0.856,-13.53),0.29,WOOD)
		_rod(Vector3(x,0.857,-13.53),Vector3(x,0.859,-13.53),0.25,Color("201e14"))
	s.col(1.54,0.19,-13.83,4.21,0.86,-13.24)
	s.box(2.19,0.86,-13.79,3.69,0.893,-13.24,S.QUARTZ,paint)
	_pot(Vector3(2.67,0.893,-13.5),0.282,0.04,TEAL)
	_pot(Vector3(2.68,0.911,-13.39),0.139,0.112,Color("1048ed"))
	for x in [2.53,2.79,3.09]:
		_pot(Vector3(x,0.913 if x<3 else 0.893,-13.6),0.1,0.064,WHITE)
	_rod(Vector3(3.23,0.92,-13.47),Vector3(3.68,0.92,-13.58),0.026,WOOD)
	for i in 3:
		s.ell(Vector3(0.6,0.37+i*0.32,-13.54),Vector3(0.29,0.18,0.23),11,6,S.CLOTH,RED if i==1 else paint,0.16)
	s.at(1.33,0.49,-13.59)
	s.push(Transform3D(Basis(Vector3.RIGHT,1.34),Vector3.ZERO))
	s.lathe(Vector3.ZERO,[[0,0],[0.22,0],[0.31,0.14],[0.296,0.14],[0.21,0.012],[0,0.012]],24,S.CHROME,S.C.steel)
	s.pop()
	s.pop()
	_part("后洞洞")

# 53350：灶台坐标沿用双锅灶的局部变换，背墙在 z=-13.825。
func _stove() -> void:
	var soot := Color("342e29")
	s.box(4.59,0.99,-13.814,6.37,2.84,-13.793,S.WALL_TILE,WHITE)
	s.box(4.58,0.99,-13.81,6.38,1.013,-12.905,S.WALL_TILE,Color("e4d9c4"))
	s.decal(Vector3(5.5,1.32,-13.786),0.83,0.49,S.AT.picture)
	for x in [5.04,5.9]:
		s.box(x-0.118,0.48,-12.91,x+0.118,0.693,-12.873,S.METAL,soot)
		s.box(x-0.092,0.504,-12.874,x+0.092,0.665,-12.85,S.METAL,FRAME)
		_rod(Vector3(x-0.056,0.58,-12.843),Vector3(x+0.08,0.59,-12.843),0.014,IRON)
		s.box(x-0.13,0.195,-12.91,x+0.13,0.41,-12.889,S.PAINT,WHITE)
		var p := Vector3(x,1.013,-13.35)
		s.lathe(p,[[0.29,0],[0.354,0.038],[0.369,0.066],[0.342,0.071]],56,S.METAL,soot)
		s.lathe(p,[[0.35,0.07],[0.35,0.083],[0.31,0.092],[0.29,0.119],[0.21,0.146],[0.1,0.164],[0,0.164]],64,S.SATIN_STEEL,Color("bdc2c3"))
		for radius in [0.316,0.338]:
			s.lathe(p,[[radius-0.003,0.087],[radius,0.096],[radius+0.004,0.088]],56,S.SATIN_STEEL,S.C.steel)
		s.lathe(p,[[0.066,0.164],[0.061,0.174],[0.025,0.18]],28,S.METAL,FRAME)
		for j in 5:
			var u: float = x-0.061+j*0.028
			s.box(u,0.523,-12.851,u+0.012,0.56,-12.846,S.PLAIN,Color("120f0c"))
		for y in [0.53,0.638]:
			_rod(Vector3(x-0.095,y-0.022,-12.85),Vector3(x-0.095,y+0.022,-12.85),0.011,S.C.steel)
		_rod(p+Vector3.UP*0.16,p+Vector3.UP*0.2,0.019,IRON)
		_rod(p+Vector3.UP*0.2,p+Vector3.UP*0.222,0.045,soot)
	s.box(5.31,0.41,-12.91,5.65,0.732,-12.883,S.METAL,soot)
	s.box(5.34,0.43,-12.882,5.62,0.698,-12.872,S.PLAIN,Color("151311"))
	s.box(5.58,0.54,-12.87,5.615,0.676,-12.852,S.METAL,GOLD)
	# 灶边压条、铰链和烟罩的进风格栅。
	s.box(4.58,0.977,-12.907,6.38,1.011,-12.895,S.SATIN_STEEL,S.C.steel)
	for y in [0.483,0.656]:
		s.box(5.322,y,-12.875,5.407,y+0.032,-12.861,S.METAL,FRAME)
		_rod(Vector3(5.343,y-0.011,-12.859),Vector3(5.343,y+0.043,-12.859),0.009,S.C.steel)
	for i in 19:
		var u := 5.178+i*0.019
		s.box(u,1.672,-13.361,u+0.01,1.726,-13.356,S.METAL,IRON)
	_pot(Vector3(5.47,1.014,-13.12),0.078,0.048,WHITE)
	_pot(Vector3(5.47,1.014,-13.57),0.101,0.138,FRAME)
	s.box(5.13,1.64,-13.79,5.91,1.77,-13.36,S.METAL,S.C.steel)
	s.box(5.09,1.753,-13.79,5.95,1.78,-13.33,S.CHROME,S.C.steel)
	for i in 4:
		var x := 5.71+i*0.042
		_rod(Vector3(x,1.71,-13.36),Vector3(x,1.71,-13.35),0.012,RED if i==3 else IRON)
	# 软管两头分别接风罩和墙孔，沿曲线做环形压纹。
	var a := Vector3(5.52,1.77,-13.61)
	var b := Vector3(5.07,2.66,-13.81)
	var last := a
	for i in range(1,65):
		var p := a.bezier_interpolate(Vector3(5.52,2.09,-13.46),Vector3(5.06,1.87,-13.46),b,i/64.0)
		s.tube(last,p,0.089,0.089,24,S.SATIN_STEEL,S.C.steel)
		if i%2==0: s.tube(last,p,0.094,0.094,24,S.METAL,Color("87847e"))
		last = p
	s.box(6.08,1.98,-13.794,6.17,2.1,-13.767,S.PAINT,WHITE)
	s.path([Vector3(6.125,2.04,-13.76),Vector3(6.118,1.58,-13.74),Vector3(6.07,1.54,-13.71),Vector3(5.89,1.69,-13.56)],0.006,6,S.METAL,IRON)

# 53266、53268：小方砖墙裙、压边、檐下的线缆和通风孔。
func _window_trim(a: float,b: float,count: int,overhang: float) -> void:
	# 窗台滴水边、压玻璃的嵌条与推窗拉手。避开玻璃和原窗框面。
	s.box(a-overhang,0.901,-7.8,b+overhang,0.937,-7.764,S.CONCRETE,Color("b0a58f"))
	for i in count:
		var l := lerpf(a,b,float(i)/count)+(0.05 if i==0 else 0.025)
		var r := lerpf(a,b,float(i+1)/count)-(0.05 if i==count-1 else 0.025)
		for x in [l,r-0.014]:
			s.box(x,0.99,-8.02,x+0.014,2.52,-7.979,S.METAL,Color("897b6b"))
		for y in [0.99,2.08,2.136,2.506]:
			s.box(l,y,-8.019,r,y+0.014,-7.978,S.METAL,Color("897b6b"))
		var grip := Vector3(r-0.006,1.4,-7.96)
		s.path([grip,grip+Vector3(-0.027,0,0.034),grip+Vector3(-0.027,0.135,0.034),grip+Vector3.UP*0.135],0.009,8,S.METAL,S.C.steel)

func _facade() -> void:
	for span in [[0.01,5.94],[7.06,12.79],[13.91,17.99]]:
		var a: float = span[0]
		var b: float = span[1]
		s.box(a,0.15,-7.849,b,0.85,-7.834,S.CERAMIC,Color("ccc1a9"))
		for i in int((b-a)/0.117):
			var x := a+i*0.117
			s.box(x,0.15,-7.834,x+0.006,0.85,-7.831,S.CONCRETE,FRAME)
		for i in 6:
			var y := 0.16+i*0.116
			s.box(a,y,-7.834,b,y+0.006,-7.829,S.CONCRETE,FRAME)
		s.box(a,0.83,-7.846,b,0.877,-7.796,S.CERAMIC,FRAME)
		s.box(a-0.003,0.15,-7.845,b+0.003,0.24,-7.81,S.CONCRETE,Color("706759"))
	for x in [1.02,5.48,8.02,11.68,16.81]:
		s.box(x,0.49,-7.831,x+0.14,0.59,-7.811,S.METAL,IRON)
		for j in 3:
			s.box(x,0.49+j*0.035,-7.812,x+0.14,0.5+j*0.035,-7.8,S.METAL,FRAME)
	s.box(-0.1,2.907,-7.77,18.1,2.99,-7.39,S.WOOD,Color("754329"))
	s.box(-0.1,2.975,-7.4,18.1,3.016,-7.338,S.WOOD,FRAME)
	for i in 45:
		var x := i*0.4
		s.box(x-0.008,2.842,-7.365,x+0.086,2.921,-7.342,S.WOOD,WOOD)
		_rod(Vector3(x+0.039,2.879,-7.342),Vector3(x+0.039,2.879,-7.336),0.009,IRON)
		s.box(x,2.848,-7.86,x+0.078,2.91,-7.36,S.WOOD,GOLD)
	for i in 6:
		var x := 3.0*i
		s.path([Vector3(x,2.87,-7.8),Vector3(x+1.5,2.765,-7.78),Vector3(x+3,2.87,-7.8)],0.012,6,S.METAL,IRON)

func _courtyard() -> void:
	# 旧砖场分段收边，在井盖附近留出泥地，沿用原有红砖通道。
	for i in 45:
		var z := -6.74+i*0.28
		var edge := 8.9 if z>2.55 and z<4.05 else 10.57
		var x := 0.18+s.rnd(0,0.21)
		s.box(x,0,z,edge-s.rnd(0,0.28),0.016,z+0.279,S.YARD_BRICK,s.vary(Color("8b806f"),0.044))
	# 西墙下堆的细柴和扔在地上的劈柴。
	for i in 68:
		var a := Vector3(s.rnd(0.24,1.53),0.043,s.rnd(-5.46,-3.73))
		var b := Vector3(s.rnd(0.21,0.56),s.rnd(0.54,1.19),s.rnd(-5.38,-4.5))
		var mid := a.lerp(b,0.55)+Vector3(s.rnd(-0.11,0.11),0.065,0)
		s.path([a,mid,b],s.rnd(0.014,0.041),6,S.WOOD,s.vary(FRAME,0.31))
		s.tube(mid,mid+Vector3(0.18,0.25,0.12),0.017,0.006,5,S.WOOD,WOOD)
	# 木屑散落在劈柴旁，用独立随机序列保持原有柴垛位置。
	var chips := RandomNumberGenerator.new()
	chips.seed = 53268
	for i in 105:
		var pos := Vector3(chips.randf_range(0.54,4.1),0.021,chips.randfn(-4.61,0.37))
		var d := Vector3.RIGHT.rotated(Vector3.UP,chips.randf_range(0,TAU))
		s.tube(pos,pos+d*chips.randf_range(0.027,0.123),0.006,0.002,4,S.WOOD,GOLD if i%3 else WOOD,true)
	s.col(0.2,0,-5.44,1.18,0.76,-4.14)
	for i in 13:
		var p := Vector3(s.rnd(1.63,3.69),0.073,s.rnd(-5.37,-4.65))
		s.tube(p,p+Vector3(s.rnd(-0.23,0.24),0,s.rnd(0.18,0.39)),0.055,0.05,6,S.WOOD,FRAME,true,S.WOOD,GOLD)
	# 棚下加斜撑、横档、扎口袋，棚前靠着雪铲。
	for x in [14.94,17.65]:
		_rod(Vector3(x,2.188,-5.37),Vector3(x,2.417,-7.38),0.033,FRAME)
		_rod(Vector3(x,1.72,-5.37),Vector3(x,2.257,-5.96),0.023,FRAME)
	_rod(Vector3(14.86,2.18,-5.37),Vector3(17.77,2.18,-5.37),0.039,FRAME)
	for i in 5:
		var p := Vector3(15.28+i*0.51,0.9,-7.05)
		s.lathe(p,[[0.119,0],[0.046,0.085],[0.094,0.153],[0,0.146]],9,S.CLOTH,GOLD if i%2 else WHITE)
		_rod(p+Vector3.UP*0.071,p+Vector3.UP*0.093,0.059,RED)
	s.box(14.74,0.018,-5.22,15.13,0.354,-5.173,S.PAINT,Color("cccbc0"))
	_rod(Vector3(14.93,0.21,-5.22),Vector3(14.93,1.58,-5.333),0.022,WOOD)
	for i in 4:
		var x := 14.795+i*0.087
		_rod(Vector3(x,0.061,-5.17),Vector3(x,0.325,-5.17),0.009,WHITE)
