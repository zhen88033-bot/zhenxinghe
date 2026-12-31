extends "res://脚本/校园.gd"
## 小学的教学楼、教室和校园小件，星河小学（光华小学.gd）和全市的实验小学（小学分校.gd）共用。
## 楼的骨架、教室朝向、课桌位置跟 校园.gd 一致，人生课堂.gd 按那些位置找座位；这里换的是外墙、材质、陈设和屋里的光。
const Make := preload("res://脚本/公园造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Trees := preload("res://脚本/树木.gd")
const Glow := preload("res://脚本/室内光.gd")
const MINT_WALL := Color("8fb8a4")
const CHALK := Color("cbc7bb")      ## 户外的白，晒着太阳不发花
const LINEN := Color("e9e6dc")
const PLINTH := Color("8b8378")
const TERRA := Color("c4bfb2")
const BRIGHT := [Color("d8694f"),Color("e3ab3f"),Color("4f9d8c"),Color("4d7fb5")]
var palettes: Array[Color] = []   ## 外墙另备几种颜色，见 repaint()；空的就只有 facade_color
var _level := 0
var _curtains := false
static var _fan_mesh := {}

# ───────── 外墙 ─────────
func _facade(s: Shaper, w: float, door: bool) -> void:
	var n := maxi(1,roundi((w-4)/7.4))
	var pitch := (w-4)/(2*n)
	for side in [-1,1]:
		for i in n:
			var x: float = side*(2+(i+0.5)*pitch)
			s.window_s(x-1.2,x+1.2,0.95,2.96,-0.08,CHALK,2,BRIGHT[(i+_level)%4].lightened(0.45) if _curtains else Color(0,0,0,0))
			_spandrel(s,x,pitch)
			_lining(s,x-pitch/2,x+pitch/2,x-1.2,x+1.2)
		s.col(minf(side*2,side*w/2),0,-0.24,maxf(side*2,side*w/2),3.6,0)
		for i in n+1: _fin(s,side*(2+i*pitch)-side*(0.17 if i==n else 0.0))
	var base := 2.65 if door else 0.0
	s.solid_box(-1.84,base,-0.24,1.84,3.6,0,Shaper.PAINT,facade_color)
	s.box(-1.84,base,-0.26,1.84,3.42,-0.24,Shaper.PAINT,LINEN)
	_belt(s,w)
	if door: _porch(s)

# 吸顶的长灯管，白天也亮着一点
func _lamp(s: Shaper, x: float, y: float, z: float) -> void:
	s.box(x-0.7,y+0.03,z-0.11,x+0.7,y+0.1,z+0.11,Shaper.PAINT,LINEN)
	Parts.lit(s,x-0.67,y,z-0.05,x+0.67,y+0.03,z+0.05,Color("fff6e4"),1.5)

# 一开间外墙：窗下是带线脚的彩板，首层贴石材勒脚
func _spandrel(s: Shaper, x: float, pitch: float, paint := facade_color) -> void:
	var a := x-pitch/2
	var b := x+pitch/2
	s.box(a,0,-0.24,b,0.945,0,Shaper.PAINT,paint)   # 比窗台低半厘米，两个面不叠着
	s.box(a,2.96,-0.24,b,3.6,0,Shaper.PAINT,paint)
	for q in [[a,x-1.2],[x+1.2,b]]: s.box(q[0],0.945,-0.24,q[1],2.96,0,Shaper.PAINT,paint)
	if _level==0:
		s.box(a,0,0,b,0.62,0.045,Shaper.WALL_TILE,PLINTH)
		s.box(a,0.62,0,b,0.68,0.07,Shaper.CONCRETE,CHALK)
	else:
		s.box(x-1.12,0.24,0,x+1.12,0.78,0.035,Shaper.PAINT,paint.darkened(0.14))
		s.box(x-1.04,0.31,0.035,x+1.04,0.71,0.05,Shaper.PAINT,paint.lightened(0.18))
	# 窗上的遮阳板和两根托臂
	s.box(x-1.3,2.99,0,x+1.3,3.05,0.42,Shaper.PAINT,CHALK)
	for k: float in [-1.0,1.0]: s.box(x+k*1.05-0.025,2.86,0,x+k*1.05+0.025,2.99,0.34,Shaper.PAINT,FRAME)

func _lining(s: Shaper, a: float, b: float, u: float, v: float) -> void:
	s.box(a,0,-0.26,b,0.945,-0.24,Shaper.PAINT,MINT_WALL)
	s.box(a,2.96,-0.26,b,3.42,-0.24,Shaper.PAINT,LINEN)
	for q in [[a,u],[v,b]]:
		s.box(q[0],0.945,-0.26,q[1],2.96,-0.24,Shaper.PAINT,LINEN)

func _fin(s: Shaper, x: float) -> void:
	s.box(x-0.16,0,0,x+0.16,3.6,0.24,Shaper.PAINT,CHALK)

func _belt(s: Shaper, w: float) -> void:
	s.box(-w/2,3.36,0,w/2,3.5,0.1,Shaper.PAINT,CHALK)
	for side: float in [-1.0,1.0]:   # 落水管
		s.tube(Vector3(side*(w/2-0.5),0,0.13),Vector3(side*(w/2-0.5),3.6,0.13),0.055,0.055,8,Shaper.PAINT,FRAME)
		s.box(side*(w/2-0.5)-0.09,1.75,0,side*(w/2-0.5)+0.09,1.82,0.2,Shaper.METAL,FRAME)

# 楼门：玻璃雨棚、敞开的玻璃门扇、脚垫和门灯
func _porch(s: Shaper) -> void:
	for x: float in [-1.9,1.9]:
		s.solid_box(x-0.1,0,-0.25,x+0.1,2.65,0.05,Shaper.METAL,FRAME)
		var k := signf(x)
		var hinge := x-k*0.12
		s.glass(Vector3(hinge,0.12,0.1),Vector3(hinge,0.12,1.0),Vector3(hinge,2.45,1.0),Vector3(hinge,2.45,0.1),Vector3.RIGHT)
		for z: float in [0.08,1.0]: s.box(hinge-0.025,0.03,z-0.03,hinge+0.025,2.5,z+0.03,Shaper.PAINT,JADE)
		for y: float in [0.03,1.05,2.46]: s.box(hinge-0.022,y,0.08,hinge+0.022,y+0.08,1.0,Shaper.PAINT,JADE)
	s.box(-2.7,2.7,0,2.7,2.84,1.5,Shaper.PAINT,CHALK)
	s.box(-2.75,2.66,1.5,2.75,2.94,1.58,Shaper.PAINT,JADE)
	Parts.lit(s,-0.9,2.66,0.6,0.9,2.7,0.8,Color("fff0d2"),-1.5)
	s.box(-1.5,0.006,0.2,1.5,0.022,1.3,Shaper.RUG,Color("5d4a44"))

# ───────── 楼 ─────────
## 换一种外墙颜色，i 是 palettes 里第几种
func repaint(i: int) -> void:
	for mi: MeshInstance3D in find_children("外墙*","MeshInstance3D",true,false):
		if mi.has_meta("各色"): mi.mesh = mi.get_meta("各色")[i]

# 一层的外墙：两面带窗的墙和两头的山墙
func _walls(w: float, d: float, door: bool, through: bool) -> Shaper:
	var s := Shaper.new(31)
	_curtains = false
	_facade(s,w,door)
	s.at(0,0,-d,PI)
	_curtains = true
	_facade(s,w,through and door)
	_curtains = false
	s.pop()
	for side: float in [-1.0,1.0]:
		var edge := side*w/2
		s.solid_box(edge-0.09,0,-d,edge+0.09,3.6,0,Shaper.PAINT,facade_color)
		var out := edge+side*0.09
		s.box(minf(out,out+side*0.05),3.36,-d,maxf(out,out+side*0.05),3.5,0,Shaper.PAINT,CHALK)
		if _level==0: s.box(minf(out,out+side*0.045),0,-d,maxf(out,out+side*0.045),0.62,0,Shaper.WALL_TILE,PLINTH)
		for z: float in [-d*0.28,-d*0.5,-d*0.72]: s.box(minf(out,out+side*0.14),0,z-0.16,maxf(out,out+side*0.14),3.6,z+0.16,Shaper.PAINT,CHALK)
		var inner := edge-side*0.11
		s.box(minf(inner,edge-side*0.09),0,-d+0.26,maxf(inner,edge-side*0.09),1.1,-0.26,Shaper.PAINT,MINT_WALL)
		s.box(minf(inner,edge-side*0.09),1.1,-d+0.26,maxf(inner,edge-side*0.09),3.42,-0.26,Shaper.PAINT,LINEN)
	return s

func _wall_node(w: float, d: float, door: bool, through: bool) -> MeshInstance3D:
	var node := _walls(w,d,door,through).build("外墙")
	if palettes.is_empty(): return node
	var own := facade_color
	var all := []
	for paint in palettes:
		if paint==own: all.append(node.mesh)
		else:
			facade_color = paint
			all.append(_walls(w,d,door,through).mesh())
	facade_color = own
	node.set_meta("各色",all)
	return node

func _block(x: float, z: float, w: float, d: float, floors: int, title: String, yaw := 0.0, through := false, _terrace := false) -> void:
	var block := Node3D.new()
	block.name = title
	block.set_meta("building_shell","1层")
	block.position = Vector3(x,0.095,z)
	block.rotation.y = yaw
	add_child(block)
	var count := maxi(1,roundi((w-6)/20))
	var span := (w-6)/(count*2)
	var typical: Node3D
	for i in floors:
		var floor_node: Node3D
		_level = i
		if i>1 and i<floors-1: floor_node = typical.duplicate()
		else:
			floor_node = _storey(w,d,i,floors,count,span,title)
			floor_node.add_child(_wall_node(w,d,i==0,through))
			if i==1: typical = floor_node
		floor_node.name = "%d层"%(i+1)
		floor_node.position.y = i*3.6
		block.add_child(floor_node)
		_light(block,Vector3(0,i*3.6+2.86,-2),7)
		_light(block,Vector3(0,i*3.6+2.86,-11.6),5)
		if i==0: _label(floor_node,Vector3(0,3.06,0.11),title,0.32)
		_label(block,Vector3(2,i*3.6+1.8,-d+0.27),"%d F"%(i+1),0.32)
		for side in [-1,1]:
			for j in count:
				var slot: int = count-j-1 if side<0 else count+j
				var kind := _plan(title,i,slot,floors,span)
				var room := _room(span,d,kind)
				room.position = Vector3(side*(3+(j+0.5)*span),i*3.6,-3.3)
				block.add_child(room)
				_name_room(block,room.position,title,i,slot,kind)
	# 屋里不吃户外的天光：整栋楼一层暖白的环境光，白天透亮，夜里靠灯
	var glow := Glow.new()
	block.add_child(glow)
	glow.lamplight = Color("ffefd6")
	glow.room(AABB(Vector3(-w/2+0.12,0.02,-d+0.27),Vector3(w-0.24,floors*3.6-0.2,d-0.54)),Vector3(-w/2+8,1.7,-1.8),0.85,0.5,0.25)

# 楼板、走廊、楼梯间和走廊里的东西
func _storey(w: float, d: float, i: int, floors: int, count: int, span: float, title: String) -> Node3D:
	var s := Shaper.new(17)
	var under := {ny = [Shaper.PAINT,Color("dddbd2")]}
	for side: float in [-1.0,1.0]:
		var edge := side*w/2
		s.solid_box(minf(edge,side),-0.18,-d,maxf(edge,side),0,0,Shaper.TERRAZZO,TERRA,under)
		for j in count:
			var wall := side*(3+j*span)
			s.solid_box(wall-0.08,0,-d+0.24,wall+0.08,3.42,-3.3,Shaper.PAINT,LINEN)
			_lamp(s,wall+side*span/2,3.32,-1.65)
			_lamp(s,wall+side*(span/2+3.2),3.32,-1.65)
		if i>0:
			var a := side*1.08
			s.solid_box(a-0.04,0,-10.4,a+0.04,1.05,-4,Shaper.METAL,JADE)
		# 走廊地上一道靠右走的绿线，尽头是宣传栏、饮水机和绿植
		s.box(minf(side*2.2,edge-side*0.4),0.002,-1.73,maxf(side*2.2,edge-side*0.4),0.006,-1.67,Shaper.PAINT,JADE)
		_corridor_end(s,edge-side*0.12,side,i)
		_fire_box(s,side*2.5,-0.29)
		for x: float in [6.2,13.6,21.0]:
			if x<w/2-3: _art(s,Vector3(side*(x+3.1),1.55,-3.2),0.0,(i*3+int(x))%5)
	s.solid_box(-1,-0.18,-4,1,0,0,Shaper.TERRAZZO,TERRA,under)
	s.solid_box(-1,-0.18,-d,1,0,-10.4,Shaper.TERRAZZO,TERRA,under)
	_lamp(s,0,3.32,-1.6)
	_lamp(s,0,3.32,-11.6)
	if i==0:
		s.solid_box(-1,-0.18,-10.4,1,0,-4,Shaper.TERRAZZO,TERRA)
		s.box(-2,2.83,0,2,3.32,0.1,Shaper.PAINT,JADE)
	elif i==floors-1: s.solid_box(-1.1,0,-4,1.1,1.05,-3.92,Shaper.METAL,JADE)
	if i<floors-1: _stairs(s)
	else: _roof(s,w,d,title)
	return s.build("楼层")

func _stairs(s: Shaper) -> void:
	# 跟 校园.gd 一样的 20 级和斜面碰撞，踏步换水磨石，带防滑条
	var rise := Vector3(0,3.6,-6.4)
	var along := -rise.normalized()
	s.push(Transform3D(Basis(Vector3.RIGHT,along.cross(Vector3.RIGHT),along),Vector3(0,1.8,-7.2)))
	s.box(-0.985,-0.22,-rise.length()/2,0.985,-0.02,rise.length()/2,Shaper.PAINT,LINEN)
	s.col(-1,-0.22,-rise.length()/2,1,0,rise.length()/2)
	for x: float in [-0.96,0.96]:
		s.box(x-0.045,0.83,-3.68,x+0.045,0.91,3.68,Shaper.WOOD,OAK)
		s.col(x-0.04,-0.17,-3.65,x+0.04,0.91,3.65)
	s.pop()
	for i in 20:
		var z := -4.0-i*0.32
		var y := (i+1)*0.18
		s.box(-0.995,y-0.2,z-0.32,0.995,y,z-0.004,Shaper.TERRAZZO,TERRA)
		s.box(-0.98,y-0.02,z-0.06,0.98,y+0.005,z,Shaper.PAINT,JADE)
		for x: float in [-0.96,0.96]: s.box(x-0.02,y,z-0.18,x+0.02,y+0.94,z-0.14,Shaper.METAL,FRAME)

func _roof(s: Shaper, w: float, d: float, _title: String) -> void:
	s.solid_box(-w/2-0.22,3.42,-d-0.22,w/2+0.22,3.7,0.22,Shaper.PAINT,CHALK,{py = [Shaper.CONCRETE,Color("8f8d86")]})
	for z: float in [-d-0.22,0.02]: s.box(-w/2-0.22,3.7,z,w/2+0.22,4.35,z+0.2,Shaper.PAINT,CHALK)
	for x: float in [-w/2-0.22,w/2+0.02]: s.box(x,3.7,-d-0.02,x+0.2,4.35,0.02,Shaper.PAINT,CHALK)
	s.box(-1.9,3.7,-10.6,1.9,6.1,-3.4,Shaper.PAINT,LINEN)      # 上人屋面的楼梯间
	s.box(-2.1,6.1,-10.8,2.1,6.26,-3.2,Shaper.PAINT,FRAME)
	for i in 5:                                                # 太阳能板和风帽
		var x := 7.0+i*4.2
		if x>w/2-3: break
		s.quad(Vector3(x-1.7,3.95,-4.2),Vector3(x+1.7,3.95,-4.2),Vector3(x+1.7,5.0,-6.3),Vector3(x-1.7,5.0,-6.3),Vector3(0,0.9,0.45),Shaper.GLOSS,Color("22344f"))
		s.box(x-1.7,3.7,-6.34,x+1.7,4.98,-6.3,Shaper.METAL,FRAME)
		s.tube(Vector3(-x,3.7,-5),Vector3(-x,4.4,-5),0.22,0.22,12,Shaper.CHROME,Color("b9bfc2"))
		s.ell(Vector3(-x,4.55,-5),Vector3(0.34,0.24,0.34),12,6,Shaper.CHROME,Color("b9bfc2"))

func _corridor_end(s: Shaper, x: float, side: float, i: int) -> void:
	var a := x-side*0.05
	s.box(minf(x,a),1.05,-2.5,maxf(x,a),2.35,-0.75,Shaper.WOOD,OAK)
	s.box(minf(a,a-side*0.012),1.12,-2.43,maxf(a,a-side*0.012),2.28,-0.82,Shaper.CLOTH,BRIGHT[i%4].darkened(0.2))
	for k in 6:
		var z := -2.3+(k%3)*0.52
		var y := 1.24+(k/3)*0.52
		var b := a-side*0.02
		s.box(minf(a-side*0.012,b),y,z,maxf(a-side*0.012,b),y+0.4,z+0.36,Shaper.PLAIN,[TRIM,Color("f1d9a4"),Color("bfd9e6")][k%3])
	# 花盆
	var o := Vector3(x-side*0.42,0,-0.62)
	s.lathe(o,[[0.13,0.0],[0.2,0.34],[0.22,0.36],[0.17,0.36]],14,Shaper.GLOSS,BRIGHT[(i+1)%4])
	for k in 14: s.leaf(o+Vector3.UP*0.34,Vector3(cos(k*2.4),1.3-k*0.06,sin(k*2.4)),0.62,0.13,Color("4d7f45"),0.0)
	if side>0:   # 饮水机
		s.solid_box(x-0.42,0,-3.12,x-0.02,1.15,-2.66,Shaper.GLOSS,Color("d9dee0"))
		s.box(x-0.44,0.78,-3.04,x-0.42,1.05,-2.74,Shaper.PLAIN,Color("2f3d46"))
		for z: float in [-2.98,-2.8]: s.tube(Vector3(x-0.5,0.74,z),Vector3(x-0.42,0.78,z),0.018,0.018,8,Shaper.CHROME,WHITE)

func _fire_box(s: Shaper, x: float, z: float) -> void:
	s.box(x-0.3,0.3,z-0.18,x+0.3,1.1,z,Shaper.GLOSS,Color("a92b22"))
	s.box(x-0.24,0.36,z-0.19,x+0.24,1.04,z-0.18,Shaper.GLOSS,Color("c9d3d6"))

# 墙上的儿童画：木框、底色，太阳、房子、小山随便一种
func _art(s: Shaper, at: Vector3, yaw: float, kind: int) -> void:
	s.at(at.x,at.y,at.z,yaw)
	s.box(-0.36,-0.27,0,0.36,0.27,0.03,Shaper.WOOD,OAK)
	s.box(-0.32,-0.23,0.03,0.32,0.23,0.034,Shaper.PLAIN,[Color("bfe0ea"),Color("f4e3b8"),Color("d3e6c6"),Color("f0cfc2"),Color("d5cfe8")][kind])
	s.box(-0.32,-0.23,0.034,0.32,-0.1,0.037,Shaper.PLAIN,BRIGHT[(kind+2)%4])
	if kind%2==0:
		s.box(-0.14,-0.1,0.034,0.08,0.06,0.039,Shaper.PLAIN,BRIGHT[kind%4])
		for v: Vector3 in [Vector3(-0.18,0.06,0.039),Vector3(0.12,0.06,0.039),Vector3(-0.03,0.17,0.039)]: s.v(v,Vector3.BACK,BRIGHT[(kind+1)%4],Shaper.PLAIN)
	else:
		for k in 3: s.tube(Vector3(-0.18+k*0.17,0.0,0.034),Vector3(-0.18+k*0.17,0.0,0.039),0.07,0.07,10,Shaper.PLAIN,BRIGHT[(kind+k)%4],true)
	s.tube(Vector3(0.23,0.14,0.034),Vector3(0.23,0.14,0.041),0.05,0.05,12,Shaper.PLAIN,Color("f2b632"),true)
	s.pop()

# ───────── 教室 ─────────
func _room(w: float, d: float, kind: String) -> Node3D:
	var key := [w,d,kind]
	if _rooms.has(key): return _rooms[key].duplicate()
	var s := Shaper.new(53)
	var r := w/2
	var back := -(d-3.3)+0.26
	var mid := -(d-3.3)/2
	var holes := [[-r+0.45,-r+1.85,0,2.35]]
	if w>6: holes.append([r-1.85,r-0.45,0,2.35])
	s.wall_x(-r,r,0,0.16,0,3.42,holes,Shaper.PAINT,LINEN)
	var from := -r+0.08
	for hole in holes+[[r-0.08,r]]:   # 墙裙里外都刷
		for z: float in [-0.092,0.08]: s.box(from,0,z,hole[0]-0.045,1.1,z+0.012,Shaper.PAINT,MINT_WALL)
		s.box(from,1.1,0.08,hole[0]-0.045,1.14,0.1,Shaper.PAINT,JADE)
		s.box(from,1.1,-0.091,hole[0]-0.045,1.14,-0.08,Shaper.PAINT,JADE)   # 比座位表薄，不顶出来
		from = hole[1]+0.045
	for hole in holes:
		for x: float in [hole[0],hole[1]]: s.box(x-0.045,0,-0.1,x+0.045,2.42,0.1,Shaper.VENEER,OAK)
		s.box(hole[0],2.35,-0.1,hole[1],2.42,0.1,Shaper.VENEER,OAK)
		# 门扇往屋里敞着，贴墙
		var x: float = hole[0]+0.06 if hole[0]<0 else hole[1]-0.06
		s.box(x-0.022,0.02,-1.28,x+0.022,2.32,-0.11,Shaper.VENEER,Color("b98852"))
		s.box(x-0.026,1.35,-0.92,x+0.026,1.95,-0.5,Shaper.GLOSS,Color("9db7bd"))
		s.box(x-0.05,1.0,-1.2,x+0.05,1.04,-1.08,Shaper.CHROME,WHITE)
	s.box(-0.84,1.95,0.08,0.84,2.29,0.13,Shaper.PAINT,JADE)
	for side: float in [-1.0,1.0]:   # 两边隔墙的墙裙
		var x := side*(r-0.08)
		s.box(minf(x,x-side*0.012),0,back,maxf(x,x-side*0.012),1.1,-0.1,Shaper.PAINT,MINT_WALL)
	for z: float in [mid-3,mid,mid+3]:
		for x: float in [-r*0.5,r*0.38]: _lamp(s,x,3.32,z)
	for k in 7:   # 窗台下的暖气片
		var x := -1.4+k*0.44
		s.box(x,0.12,back+0.03,x+0.36,0.74,back+0.13,Shaper.PAINT,WHITE)
	match kind:
		"阅览室": _library(s,r,back)
		"美术室": _studio(s,r,mid)
		"音乐室": _music(s,r,mid)
		_: _lecture(s,r,mid,back,kind)
	var node := s.build(kind)
	node.visibility_range_end = 75
	_light(node,Vector3(-r*0.35,2.85,mid),7.5)
	if w>6:
		_fan(node,r,mid)
		if not kind in ["阅览室","美术室","音乐室"]:
			_label(node,Vector3(-r+0.19,1.72,mid),"静夜思\n床前明月光，疑是地上霜。\n举头望明月，低头思故乡。" if kind=="教室" else ("光的折射" if kind=="实验室" else "信息技术"),0.19,PI/2)
		if kind=="教室":
			for q in [["好好学习",-1.75],["天天向上",1.75]]:
				_label(node,Vector3(-r+0.12,2.93,mid-q[1]),q[0],0.34,PI/2)
				(node.get_child(-1) as Label3D).modulate = Color("b5322b")
			_label(node,Vector3(r-0.15,2.18,mid),"我 们 的 校 园",0.2,-PI/2)
	_rooms[key] = node
	return node

func _lecture(s: Shaper, r: float, mid: float, back: float, kind: String) -> void:
	# 讲台一级木台阶、黑板、投影幕、钟
	s.box(-r+0.1,0.87,mid-2.6,-r+0.16,2.51,mid+2.6,Shaper.CHROME,Color("aab2b5"))
	s.box(-r+0.16,0.95,mid-2.52,-r+0.18,2.43,mid+2.52,Shaper.PLAIN,Color("234a3f"))
	for z: float in [mid-1.27,mid+1.25]: s.box(-r+0.18,0.95,z,-r+0.186,2.43,z+0.02,Shaper.METAL,FRAME)
	s.box(-r+0.14,0.86,mid-2.59,-r+0.29,0.91,mid+2.59,Shaper.CHROME,TRIM)
	for k in 5: s.box(-r+0.2,0.91,mid-1.9+k*0.13,-r+0.22,0.93,mid-1.82+k*0.13,Shaper.PLAIN,[WHITE,BRIGHT[0],BRIGHT[1],WHITE,BRIGHT[3]][k])
	s.box(-r+0.19,0.91,mid+1,-r+0.27,0.97,mid+1.18,Shaper.WOOD,OAK)
	s.solid_box(-r+1,0,mid-1,-r+1.68,1,mid+1,Shaper.VENEER,Color("a9794a"))
	s.box(-r+0.95,1,mid-1.05,-r+1.73,1.05,mid+1.05,Shaper.VENEER,Color("6f4b30"))
	s.box(-r+1.68,0.2,mid-0.8,-r+1.7,0.85,mid+0.8,Shaper.PAINT,JADE)
	s.tube(Vector3(-r+0.09,2.94,mid),Vector3(-r+0.15,2.94,mid),0.26,0.26,24,Shaper.PLAIN,FRAME,true)
	s.tube(Vector3(-r+0.15,2.94,mid),Vector3(-r+0.16,2.94,mid),0.225,0.225,24,Shaper.PLAIN,WHITE,true)
	s.box(-r+0.16,2.93,mid-0.012,-r+0.17,3.12,mid+0.012,Shaper.PLAIN,FRAME)
	s.box(-r+0.16,2.93,mid,-r+0.17,2.95,mid+0.13,Shaper.PLAIN,FRAME)
	if primary_desks and kind=="教室":
		for row in 5: for col in 5: _pupil_desk(s,-r+2.55+row*1.3,mid+(col-2)*2.02,row*5+col)
		_class_back(s,r,mid,back)
	else:
		for row in floori((r*2-4.5)/1.3)+1: for col in 3: _desk(s,-r+2.55+row*1.3,mid+(col-1)*2.65,kind)

# 双人课桌：浅木桌面、蓝桌斗、弯管桌腿、一对带靠背的椅子，桌上各有各的书本笔袋
func _pupil_desk(s: Shaper, x: float, z: float, i: int) -> void:
	s.at(x,0,z)
	s.col(-0.3,0,-0.69,0.69,0.8,0.69)
	s.box(-0.3,0.74,-0.69,0.3,0.775,0.69,Shaper.VENEER,Color("d3ac74"))
	s.box(-0.26,0.6,-0.63,0.22,0.74,0.63,Shaper.PAINT,Color("6b94ad"))
	for side: float in [-1.0,1.0]:
		var a := side*0.34
		for k: float in [-0.24,0.24]: s.box(k-0.018,0,side*0.6-0.018,k+0.018,0.6,side*0.6+0.018,Shaper.METAL,FRAME)
		s.box(-0.28,0,side*0.6-0.022,0.28,0.035,side*0.6+0.022,Shaper.METAL,FRAME)
		var seat: Color = BRIGHT[(i+int(side>0))%4].darkened(0.08)
		s.box(0.32,0.43,a-0.2,0.7,0.47,a+0.2,Shaper.PAINT,seat)
		s.box(0.67,0.56,a-0.2,0.7,0.84,a+0.2,Shaper.PAINT,seat)
		for k: float in [-0.17,0.17]:
			s.box(0.36,0,a+k-0.014,0.388,0.43,a+k+0.014,Shaper.METAL,FRAME)
			s.box(0.665,0,a+k-0.014,0.693,0.6,a+k+0.014,Shaper.METAL,FRAME)
		if s.rf()>0.35:
			var tone: Color = BRIGHT[int(s.rf()*4)%4]
			s.box(-0.2,0.775,a-0.13,-0.02,0.8+s.rf()*0.04,a+0.12,Shaper.PLAIN,tone)
			s.box(0.03,0.775,a-0.1,0.21,0.782,a+0.12,Shaper.PLAIN,TRIM)
		if s.rf()>0.5: s.box(-0.26,0.775,a+0.15,-0.06,0.815,a+0.21,Shaper.CLOTH,BRIGHT[(i+2)%4])
		if s.rf()>0.72: s.tube(Vector3(-0.22,0.775,a-0.2),Vector3(-0.22,0.98,a-0.2),0.032,0.032,8,Shaper.GLOSS,Color("8fc0d0"),true)
	s.pop()

# 教室后头：黑板报、一排带格子的书包柜、图书角和绿植
func _class_back(s: Shaper, r: float, mid: float, back: float) -> void:
	var x := r-0.1
	s.box(x-0.05,1.18,mid-2.3,x,2.42,mid+2.3,Shaper.WOOD,OAK)
	s.box(x-0.06,1.25,mid-2.23,x-0.05,2.35,mid+2.23,Shaper.PLAIN,Color("2b5348"))
	for k in 4:   # 报头、花边和几块稿子
		var z := mid-1.98+k*1.02
		s.box(x-0.068,1.34,z,x-0.06,1.98,z+0.86,Shaper.PLAIN,[Color("f3e6bf"),Color("cfe4ea"),Color("f0d0c4"),Color("d7e6c9")][k])
		for j in 6: s.box(x-0.072,1.42+j*0.08,z+0.08,x-0.068,1.435+j*0.08,z+0.78-(j%3)*0.14,Shaper.PLAIN,FRAME)
	for k in 23: s.tube(Vector3(x-0.07,1.29+0.02*sin(k*1.7),mid-2.12+k*0.193),Vector3(x-0.062,1.29+0.02*sin(k*1.7),mid-2.12+k*0.193),0.035,0.035,6,Shaper.PLAIN,BRIGHT[k%4],true)
	var n := 6
	for k in n:
		var z := lerpf(back+0.5,-2.4,k/float(n))
		var e := lerpf(back+0.5,-2.4,(k+1)/float(n))
		s.box(x-0.38,0,z,x,0.92,e,Shaper.VENEER,Color("cfa872"),{nx = null})
		for row in 2:
			s.box(x-0.36,0.06+row*0.43,z+0.03,x-0.35,0.44+row*0.43,e-0.03,Shaper.PLAIN,Color("6d5236"))
			s.box(x-0.39,0.08+row*0.43,z+0.12,x-0.36,0.38+row*0.43,z+0.5,Shaper.CLOTH,BRIGHT[(k*2+row)%4])
		for q in [[z,z+0.03],[e-0.03,e]]: s.box(x-0.385,0,q[0],x-0.38,0.92,q[1],Shaper.VENEER,Color("b88f5a"))
		for y: float in [0.0,0.44,0.89]: s.box(x-0.387,y,z,x-0.385,y+0.045,e,Shaper.VENEER,Color("b88f5a"))
		if k%2==0:
			s.lathe(Vector3(x-0.2,0.935,z+0.6),[[0.06,0.0],[0.09,0.14],[0.07,0.14]],10,Shaper.GLOSS,BRIGHT[k%4])
			for j in 8: s.leaf(Vector3(x-0.2,1.06,z+0.6),Vector3(cos(j*2.4),0.9,sin(j*2.4)),0.24,0.07,Color("55883f"),0.0,1)
		else:
			for j in 9: s.box(x-0.3,0.935,z+0.2+j*0.055,x-0.12,1.1+s.rf()*0.07,z+0.248+j*0.055,Shaper.PLAIN,[BRIGHT[j%4],TRIM][int(j%3==0)])
	s.col(x-0.38,0,back+0.5,x,1.0,-2.4)
	for k in 3: _art(s,Vector3(-2.6+k*1.25,1.72,-0.1),PI,k)

func _library(s: Shaper, r: float, back: float) -> void:
	for side: float in [-1.0,1.0]:
		for j in 4:
			var z := -2.0-j*2.05
			var x := side*(r-0.1)
			s.solid_box(minf(x,x-side*0.36),0,z-0.95,maxf(x,x-side*0.36),2.1,z+0.95,Shaper.VENEER,Color("c0935d"))
			for row in 5:
				s.box(minf(x-side*0.36,x-side*0.375),0.09+row*0.4,z-0.9,maxf(x-side*0.36,x-side*0.375),0.43+row*0.4,z+0.9,Shaper.PLAIN,Color("5f4630"))
				var a := z-0.86
				while a<z+0.8:
					var thick := s.rnd(0.03,0.06)
					s.box(minf(x-side*0.375,x-side*0.41),0.1+row*0.4,a,maxf(x-side*0.375,x-side*0.41),0.1+row*0.4+s.rnd(0.22,0.31),a+thick,Shaper.PLAIN,[BRIGHT[0],BRIGHT[1],BRIGHT[2],BRIGHT[3],TRIM,FRAME][int(s.rf()*5.99)].darkened(0.1))
					a += thick+0.006
	s.box(-r+1.5,0.004,back+1.2,r-1.5,0.016,-1.6,Shaper.RUG,Color("5f8f8a"))
	for z: float in [-3.4,-7.2]:   # 圆桌、坐墩
		for x: float in [-1.9,1.9]:
			s.tube(Vector3(x,0.56,z),Vector3(x,0.6,z),0.72,0.72,28,Shaper.VENEER,Color("d9b47c"),true)
			s.tube(Vector3(x,0,z),Vector3(x,0.56,z),0.07,0.07,10,Shaper.METAL,FRAME)
			s.col(x-0.6,0,z-0.6,x+0.6,0.6,z+0.6)
			for k in 5:
				var a := k*TAU/5
				s.tube(Vector3(x+1.05*cos(a),0,z+1.05*sin(a)),Vector3(x+1.05*cos(a),0.34,z+1.05*sin(a)),0.21,0.19,16,Shaper.CLOTH,BRIGHT[k%4],true)
			s.box(x-0.2,0.6,z-0.14,x+0.2,0.615,z+0.14,Shaper.PLAIN,TRIM)

func _studio(s: Shaper, r: float, mid: float) -> void:
	s.solid_box(-0.55,0,mid-0.55,0.55,0.8,mid+0.55,Shaper.CLOTH,Color("d9d4c6"))
	s.ell(Vector3(-0.12,0.98,mid),Vector3(0.17,0.2,0.17),16,10,Shaper.PLASTER,Color("e6e2d6"))
	s.ell(Vector3(0.24,0.88,mid+0.1),Vector3.ONE*0.08,12,8,Shaper.GLOSS,Color("c23c2b"))
	s.tube(Vector3(0.2,0.8,mid-0.22),Vector3(0.2,1.1,mid-0.22),0.09,0.04,14,Shaper.GLOSS,JADE)
	for k in 8:
		var a := k*TAU/8+0.2
		var o := Vector3(cos(a)*2.6,0,mid+sin(a)*2.6)
		if absf(o.x)>r-0.7: continue
		s.at(o.x,0,o.z,atan2(-cos(a),-sin(a)))
		for x: float in [-0.26,0.26]: s.tube(Vector3(x,0,0.18),Vector3(x*0.4,1.5,-0.06),0.018,0.018,6,Shaper.WOOD,OAK)
		s.tube(Vector3(0,0,-0.45),Vector3(0,1.45,-0.06),0.018,0.018,6,Shaper.WOOD,OAK)
		s.push(Transform3D(Basis(Vector3.RIGHT,-0.17),Vector3(0,1.08,0.06)))
		s.box(-0.32,-0.36,-0.012,0.32,0.36,0.012,Shaper.WOOD,Color("c8a878"))
		_art(s,Vector3(0,0,-0.02),PI,k%5)
		s.pop()
		s.tube(Vector3(0,0,-0.85),Vector3(0,0.42,-0.85),0.17,0.17,12,Shaper.PAINT,BRIGHT[k%4],true)
		s.col(-0.3,0,-0.4,0.3,1.4,0.2)
		s.pop()
	for k in 6: _art(s,Vector3(-r+0.1,1.75,mid-3+k*1.2),PI/2,k%5)

func _music(s: Shaper, r: float, mid: float) -> void:
	_piano(s,-r+0.95,mid)
	s.box(-r+0.1,1.25,mid-2.2,-r+0.14,2.5,mid+2.2,Shaper.PLAIN,WHITE)
	for j in 2: for k in 5: s.box(-r+0.14,1.55+j*0.5+k*0.055,mid-2.0,-r+0.145,1.557+j*0.5+k*0.055,mid+2.0,Shaper.PLAIN,FRAME)
	for k in 14: s.ell(Vector3(-r+0.15,1.56+(k%7)*0.045+(0.5 if k>6 else 0.0),mid-1.7+(k%7)*0.52),Vector3(0.01,0.034,0.045),10,6,Shaper.PLAIN,FRAME)
	for row in 3:   # 合唱台阶
		s.solid_box(1.4+row*0.75,0,mid-3,r-0.12,0.25*(row+1),mid+3,Shaper.BOARD,Color("b98a55"))
	for q in [[0.3,mid+3.6,0.36,0],[0.9,mid+4.0,0.27,2]]:
		s.tube(Vector3(q[0],0.4,q[1]),Vector3(q[0],0.8,q[1]),q[2],q[2],24,Shaper.GLOSS,BRIGHT[q[3]])
		s.tube(Vector3(q[0],0.8,q[1]),Vector3(q[0],0.81,q[1]),q[2],q[2],24,Shaper.PLAIN,WHITE,true)
		for k in 3: s.tube(Vector3(q[0]+cos(k*2.1)*q[2],0,q[1]+sin(k*2.1)*q[2]),Vector3(q[0]+cos(k*2.1)*q[2]*0.8,0.42,q[1]+sin(k*2.1)*q[2]*0.8),0.014,0.014,6,Shaper.CHROME,WHITE)

func _piano(s: Shaper, x: float, z: float) -> void:
	var black := Color("1d1a1c")
	s.solid_box(x-0.32,0,z-0.76,x+0.06,1.24,z+0.76,Shaper.GLOSS,black)
	s.box(x+0.06,0.6,z-0.76,x+0.36,0.7,z+0.76,Shaper.GLOSS,black)
	s.box(x+0.1,0.7,z-0.66,x+0.33,0.72,z+0.66,Shaper.GLOSS,Color("f3f0e6"))
	for k in 24: if not k%7 in [2,6]: s.box(x+0.1,0.72,z-0.63+k*0.054,x+0.23,0.735,z-0.602+k*0.054,Shaper.GLOSS,black)
	for a: float in [-0.7,0.66]: s.box(x+0.28,0,z+a,x+0.34,0.6,z+a+0.05,Shaper.GLOSS,black)
	s.solid_box(x+0.62,0.44,z-0.34,x+0.95,0.52,z+0.34,Shaper.CLOTH,Color("3a2a28"))
	for a: float in [-0.3,0.26]: for b: float in [0.65,0.88]: s.box(x+b,0,z+a,x+b+0.04,0.44,z+a+0.04,Shaper.GLOSS,black)

func _fan(node: Node3D, r: float, mid: float) -> void:
	var key := [r,mid]
	if not _fan_mesh.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for x: float in [-r*0.12,r*0.72]: for z: float in [mid-2,mid+2]:
			var o := Vector3(x,2.86,z)
			st.set_uv2(Vector2(x,z))
			_fan_box(st,o+Vector3(-0.015,0.06,-0.015),o+Vector3(0.015,0.55,0.015),Basis(),o,Color(0.75,0.77,0.77,0))
			_fan_box(st,o+Vector3(-0.1,-0.05,-0.1),o+Vector3(0.1,0.07,0.1),Basis(),o,Color(0.85,0.86,0.84,1))
			for k in 3: _fan_box(st,o+Vector3(0.1,-0.01,-0.07),o+Vector3(0.62,0.006,0.07),Basis(Vector3.UP,k*TAU/3),o,Color(0.42,0.62,0.6,1))
		var m := ShaderMaterial.new()
		m.shader = preload("res://着色器/吊扇.gdshader")
		st.set_material(m)
		_fan_mesh[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "吊扇"
	mi.mesh = _fan_mesh[key]
	mi.visibility_range_end = 26
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)

static func _fan_box(st: SurfaceTool, a: Vector3, b: Vector3, turn: Basis, o: Vector3, c: Color) -> void:
	st.set_color(c)
	for q in [[0,1,3,2,Vector3.FORWARD],[4,6,7,5,Vector3.BACK],[0,4,5,1,Vector3.DOWN],[2,3,7,6,Vector3.UP],[0,2,6,4,Vector3.LEFT],[1,5,7,3,Vector3.RIGHT]]:
		st.set_normal(turn*q[4])
		var p := []
		for k in 4: p.append(o+turn*(Vector3(b.x if q[k]&1 else a.x,b.y if q[k]&2 else a.y,b.z if q[k]&4 else a.z)-o))
		var flip: bool = (p[1]-p[0]).cross(p[2]-p[0]).dot(turn*q[4])>0
		for k: int in ([0,2,1,0,3,2] if flip else [0,1,2,0,2,3]): st.add_vertex(p[k])

# ───────── 校园小件 ─────────
## 种一棵。tall 是比一般的树再拔高几成，杨树用
func _tree(s: Shaper, x: float, z: float, tall := 1.0) -> void:
	var size := s.rnd(1.0,1.25)
	Trees.plant(self,s.xf*Transform3D(Basis(Vector3.UP,s.rnd(0,TAU)).scaled(Vector3(size/sqrt(tall),size*tall,size/sqrt(tall))),Vector3(x,0,z)))

# 花池：石材池壁、土、修剪过的灌木和一行花
func _planter(s: Shaper, x0: float, z0: float, x1: float, z1: float) -> void:
	for q in [[x0,z0,x1,z0+0.14],[x0,z1-0.14,x1,z1],[x0,z0+0.14,x0+0.14,z1-0.14],[x1-0.14,z0+0.14,x1,z1-0.14]]: s.box(q[0],0.05,q[1],q[2],0.5,q[3],Shaper.QUARTZ,Color("b3aa9c"))
	s.col(x0,0,z0,x1,0.5,z1)
	s.box(x0+0.14,0.05,z0+0.14,x1-0.14,0.43,z1-0.14,Shaper.SOIL,Shaper.C.soil)
	var along := x1-x0>z1-z0
	var length := maxf(x1-x0,z1-z0)
	var mid := Vector2(x0+x1,z0+z1)/2
	var n := maxi(1,floori((length-0.4)/0.78))
	for i in n:
		var u := (i+0.5)/n*(length-0.5)-(length-0.5)/2
		s.at(mid.x+(u if along else 0.0),0.4,mid.y+(0.0 if along else u))
		Make.shrub(s,0.36,0.6,Color("567c3c"),46,Color(Make.FLOWERS[(i/2)%5]) if i%2 else Color(0,0,0,0))
		s.pop()

func _bench(s: Shaper, x: float, z: float, yaw: float) -> void:
	s.at(x,0.06,z,yaw)
	Make.bench(s)
	s.col(-0.92,0,-0.3,0.92,0.42,0.26)
	s.pop()

func _ping_pong(s: Shaper, x: float, z: float, yaw := 0.0) -> void:
	s.at(x,0.06,z,yaw)
	s.box(-1.37,0.7,-0.76,1.37,0.76,0.76,Shaper.PAINT,Color("2e6f8e"))
	for q in [[-1.37,-0.76,1.37,-0.74],[-1.37,0.74,1.37,0.76],[-1.37,-0.74,-1.35,0.74],[1.35,-0.74,1.37,0.74],[-1.35,-0.006,1.35,0.006]]: s.box(q[0],0.76,q[1],q[2],0.763,q[3],Shaper.PLAIN,WHITE)
	s.box(-0.01,0.76,-0.84,0.01,0.91,0.84,Shaper.METAL,Color("d5dadc"))
	for k: float in [-0.95,0.95]:
		s.box(k-0.1,0,-0.5,k+0.1,0.7,0.5,Shaper.CONCRETE,Color("aaa59a"))
	s.col(-1.37,0,-0.76,1.37,0.76,0.76)
	s.pop()

# 三级看台，朝 +Z，能走上去
func _stand(s: Shaper, x: float, z: float, w: float, yaw: float) -> void:
	s.at(x,0.05,z,yaw)
	for k in 3:
		s.solid_box(-w/2,0,-0.8*(k+1),w/2,0.36*(k+1),-0.8*k,Shaper.CONCRETE,Color("a9a59b"))
		var n := roundi(w/0.6)
		for i in n: s.box(-w/2+(i+0.12)*w/n,0.36*(k+1),-0.8*k-0.5,-w/2+(i+0.88)*w/n,0.36*(k+1)+0.05,-0.8*k-0.1,Shaper.PAINT,BRIGHT[(i/3+k)%4])
	s.box(-w/2,0.98,-2.45,w/2,1.06,-2.4,Shaper.METAL,JADE)
	for i in roundi(w/1.5)+1: s.box(-w/2+i*1.5-0.03,1.08,-2.44,-w/2+i*1.5+0.03,2.0,-2.4,Shaper.METAL,JADE)
	s.solid_box(-w/2,1.94,-2.45,w/2,2.0,-2.4,Shaper.METAL,JADE)
	s.pop()

# 操场高杆灯，返回灯在哪
func _flood(s: Shaper, x: float, z: float, yaw: float) -> Vector3:
	s.at(x,0,z,yaw)
	s.solid_box(-0.3,0,-0.3,0.3,0.4,0.3,Shaper.CONCRETE,Color("9c978c"))
	s.tube(Vector3(0,0.4,0),Vector3(0,8.4,0),0.11,0.07,12,Shaper.METAL,Color("aeb6b9"))
	s.col(-0.11,0.4,-0.11,0.11,5,0.11)
	s.box(-0.9,8.3,-0.05,0.9,8.4,0.05,Shaper.METAL,FRAME)
	for k in 3:
		s.push(Transform3D(Basis(Vector3.RIGHT,0.7),Vector3(-0.62+k*0.62,8.55,0.12)))
		s.box(-0.22,-0.16,-0.08,0.22,0.16,0.08,Shaper.METAL,FRAME)
		s.quad(Vector3(-0.19,-0.13,0.085),Vector3(0.19,-0.13,0.085),Vector3(0.19,0.13,0.085),Vector3(-0.19,0.13,0.085),Vector3.BACK,Shaper.GLOW,Color("f4f2e6"),PackedVector2Array([Vector2(3,1),Vector2(3,1),Vector2(3,1),Vector2(3,1)]))
		s.pop()
	s.pop()
	return Vector3(x+sin(yaw)*1.5,7.4,z+cos(yaw)*1.5)

func _lantern(s: Shaper, x: float, z: float) -> Vector3:
	s.at(x,0.05,z)
	Make.lamp(s)
	s.col(-0.12,0,-0.12,0.12,3,0.12)
	s.pop()
	return Vector3(x,Make.LAMP_Y,z)

## 塑胶跑道和草皮：half 直道半长，r 外圈半径
func _oval(s: Shaper, half: float, r: float, y: float) -> void:
	for layer in 2:
		var q := r-layer*5.0
		var h := y+0.01+layer*0.01
		var mat := Shaper.TRACK if layer==0 else Shaper.LAWN
		var tint := Color("a85f4e") if layer==0 else Color("597956")
		s.quad(Vector3(-half,h,-q),Vector3(half,h,-q),Vector3(half,h,q),Vector3(-half,h,q),Vector3.UP,mat,tint)
		for side: float in [-1.0,1.0]:
			for j in 36:
				var a := PI*j/36-PI/2
				var b := PI*(j+1)/36-PI/2
				for v: Vector3 in [Vector3(side*half,h,0),Vector3(side*(half+q*cos(a)),h,q*sin(a)),Vector3(side*(half+q*cos(b)),h,q*sin(b))]: s.v(v,Vector3.UP,tint,mat)
	for i in 6:
		var q := r-5+i*0.97
		var line := []
		for side in [1,-1]:
			for j in 33: line.append(Vector3(side*(half+q*cos(PI*j/32-PI/2)),y+0.014,side*q*sin(PI*j/32-PI/2)))
		line.append(line[0])
		_stripe(s,line,0.05,y+0.018)

# 贴地的白线
func _stripe(s: Shaper, line: Array, w: float, y: float, c := WHITE) -> void:
	for i in line.size()-1:
		var a := Vector3(line[i].x,y,line[i].z)
		var b := Vector3(line[i+1].x,y,line[i+1].z)
		var side := (b-a).normalized().cross(Vector3.UP)*w/2
		s.quad(a-side,b-side,b+side,a+side,Vector3.UP,Shaper.PLAIN,c)

func _goal(s: Shaper, x: float, z: float, yaw: float, y: float) -> void:
	s.at(x,y,z,yaw)
	for k: float in [-2.5,2.5]:
		s.solid_box(k-0.05,0,-0.05,k+0.05,2.1,0.05,Shaper.PAINT,WHITE)
		s.tube(Vector3(k,2,0),Vector3(k,0,1.4),0.035,0.035,6,Shaper.PAINT,WHITE)
	s.box(-2.55,2,-0.05,2.55,2.1,0.05,Shaper.PAINT,WHITE)
	for i in 21: s.tube(Vector3(i*0.25-2.5,2,0),Vector3(i*0.25-2.5,0,1.4),0.01,0.01,4,Shaper.PLAIN,TRIM)
	for i in 9: s.box(-2.5,2-i*0.25,i*0.175,2.5,2.015-i*0.25,i*0.175+0.015,Shaper.PLAIN,TRIM)
	s.pop()
