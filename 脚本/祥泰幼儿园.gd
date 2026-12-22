extends "res://脚本/校园.gd"
## 东影北路东侧，原点在西门。只参考祥泰花园一带的区位，园舍和院落为虚构。
const PAINT := [Color("da654c"), Color("e9ac38"), Color("53a594"), Color("5687b8")]
const CREAM := Color("ffe4b1")

func _ready() -> void:
	var city := get_parent() as City
	city.clear_site(transform.translated_local(Vector3(18,0,0)), Vector2(36,32))
	var s := Shaper.new(37)
	s.solid_box(0,-0.12,-16,36,0.06,16,Shaper.SLAB,Color("a4bc99"))
	s.solid_box(-6,-0.1,-2,35,0.08,2,Shaper.SLAB,Color("dbc5a5"))
	_wall(s,0,-16,36,-16)
	_wall(s,36,-16,36,16)
	_wall(s,36,16,0,16)
	_gate_fence(s)
	s.solid_box(3,0.06,-14,33,0.1,-2,Shaper.SLAB,TILE)
	s.solid_box(3,3.75,-14,33,4,-3,Shaper.PLAIN,WHITE)
	for x in [3,13,23,33]:
		s.solid_box(x-0.1,0.1,-14,x+0.1,3.75,-4,Shaper.PLASTER,CREAM)
	for i in 3:
		_classroom(s,8+10*i,i)
	_play(s)
	add_child(s.build("园舍与操场"))

func _gate_fence(s: Shaper) -> void:
	s.at(0,0,0,-PI/2)
	for side in [-1,1]:
		s.solid_box(2.2*side-0.3,0,-0.35,2.2*side+0.3,3.5,0.35,Shaper.PLASTER,CREAM)
		s.ell(Vector3(2.2*side,3.6,0),Vector3.ONE*0.34,12,6,Shaper.GLOW,GOLD)
		var start := 2.5 if side == 1 else -16.0
		s.solid_box(start,0,-0.16,start+13.5,0.41,0.16,Shaper.PLASTER,CREAM)
		s.col(start,0.4,-0.08,start+13.5,1.6,0.08)
		for i in 45:
			var x := start+0.15+i*0.3
			s.box(x-0.105,0.4,-0.05,x+0.105,1.53+0.12*sin(i*0.7),0.05,Shaper.PLAIN,PAINT[i%4])
		s.box(start,1.15,-0.09,start+13.5,1.24,-0.05,Shaper.METAL,WHITE)
	s.solid_box(-2.9,2.65,-0.44,2.9,3.53,0.44,Shaper.PLAIN,JADE)
	for i in 4:
		var r := 1.25+i*0.19
		for j in 20:
			var a := Vector2.from_angle(PI*j/20)*r
			var b := Vector2.from_angle(PI*(j+1)/20)*r
			s.tube(Vector3(a.x,3.5+a.y,0),Vector3(b.x,3.5+b.y,0),0.105,0.105,8,Shaper.PLAIN,PAINT[3-i])
	s.pop()
	_label(self,Vector3(-0.46,3.09,0),"星 河 幼 儿 园",0.56,-PI/2)
	_light(self,Vector3(-1,3,0),6)

func _classroom(s: Shaper, x: float, i: int) -> void:
	var tint: Color = PAINT[i]
	s.at(x,0,-4)
	s.solid_box(-4.9,0.1,-10,4.9,3.75,-9.8,Shaper.PLASTER,WHITE)
	s.wall_x(-4.9,4.9,0,0.2,0.1,3.75,[[-4.4,-1.4,0.75,2.65],[-1,1,0.1,2.5],[1.4,4.4,0.75,2.65]],Shaper.PLASTER,CREAM)
	for left in [-4.4,1.4]:
		s.window_s(left,left+3,0.75,2.65,0,WHITE,3,tint)
		s.box(left-0.1,0.55,0.1,left+3.1,0.69,0.25,Shaper.PLAIN,tint)
	s.box(-5,3.68,0.85,5,4.17,1.15,Shaper.PLAIN,tint)
	s.box(-1.2,2.54,0.1,1.2,3.16,0.19,Shaper.PLAIN,tint)
	_label(self,Vector3(x,2.85,-3.79),["太阳小班","月亮中班","星星大班"][i],0.33)
	s.box(-2.2,0.7,-9.79,2.2,2.32,-9.7,Shaper.PLAIN,JADE)
	_label(self,Vector3(x,1.55,-13.68),["春眠不觉晓","床前明月光","一闪一闪亮晶晶"][i],0.32)
	for side in [-1,1]:
		_lamp(s,2.3*side,3.66,-5)
		var cx: float = side*2.6
		for z in [-2.4,-5.2]:
			s.solid_box(cx-0.7,0.1,z-0.42,cx+0.7,0.63,z+0.42,Shaper.PLAIN,OAK)
			for dx in [-0.39,0.39]:
				for dz in [-0.7,0.7]:
					s.solid_box(cx+dx-0.16,0.1,z+dz-0.16,cx+dx+0.16,0.39,z+dz+0.16,Shaper.PLAIN,tint)
			for j in 3:
				s.box(cx-0.32+j*0.23,0.63,z,cx-0.14+j*0.23,0.81,z+0.18,Shaper.PLAIN,PAINT[(i+j)%4])
		for j in 3:
			var bx: float = side*(1.6+j*1.15)
			s.solid_box(bx-0.41,0.1,-9.4,bx+0.41,0.38,-7.6,Shaper.PLAIN,OAK)
			s.box(bx-0.37,0.38,-9.32,bx+0.37,0.49,-8.96,Shaper.PLAIN,WHITE)
			s.box(bx-0.38,0.38,-8.9,bx+0.38,0.47,-7.64,Shaper.PLAIN,tint.lightened(0.4))
	s.pop()
	_light(self,Vector3(x,3.2,-9),9)

func _play(s: Shaper) -> void:
	s.box(4,0.06,4,32,0.075,14,Shaper.TRACK,Color("649e96"))
	for i in 10:
		var x := 6.0+floorf(i/3.0)*2+minf(i%3,1)
		var z := 9.0 if i%3 == 0 else (8.53 if i%3 == 1 else 9.47)
		s.box(x-0.44,0.075,z-0.44,x+0.44,0.09,z+0.44,Shaper.PLAIN,PAINT[i%4])
		_label(self,Vector3(x,0.1,z),str(i+1),0.46)
		(get_child(-1) as Label3D).rotation = Vector3(-PI/2,-PI/2,0)
	# 沙坑：矮木边框围一池沙，小朋友能直接走进去
	s.box(14,0.075,10,19.4,0.13,13.4,Shaper.PLAIN,Color("e2cd96"))
	for e in [[13.8,9.8,19.6,10.05],[13.8,13.35,19.6,13.6],[13.8,9.8,14.05,13.6],[19.35,9.8,19.6,13.6]]:
		s.box(e[0],0.075,e[1],e[2],0.24,e[3],Shaper.PLAIN,PAINT[1])
	for i in 3:
		var x := 15.2+i*1.6
		s.box(x-0.18,0.13,11.5+i*0.4,x+0.18,0.36,11.86+i*0.4,Shaper.PLAIN,PAINT[(i+2)%4])
	s.at(25,0,9)
	for x in [-0.8,0.8]:
		for z in [-0.8,0.8]:
			s.solid_box(x-0.07,0.07,z-0.07,x+0.07,3.6,z+0.07,Shaper.METAL,PAINT[3])
	s.tube(Vector3(0,3.5,0),Vector3(0,4.65,0),1.55,0.04,8,Shaper.PLAIN,PAINT[0],true)
	s.solid_box(-0.9,1.36,-0.9,0.9,1.5,0.9,Shaper.PLAIN,GOLD)
	for side in [-1,1]:
		s.solid_box(-0.8,1.5,side*0.8-0.05,0.8,2.2,side*0.8+0.05,Shaper.PLAIN,PAINT[2])
	for j in 8:
		s.solid_box(0.9+j*0.3,0.07,-0.6,1.2+j*0.3,1.5-(j+1)*0.16,0.6,Shaper.PLAIN,PAINT[j%4])
	s.push(Transform3D(Basis(Vector3.BACK,0.4),Vector3(-0.9,1.5,0)))
	s.solid_box(-3.56,-0.09,-0.6,0,0,0.6,Shaper.PLAIN,PAINT[1])
	for side in [-1,1]:
		s.solid_box(-3.56,0,side*0.56-0.04,0,0.21,side*0.56+0.04,Shaper.PLAIN,PAINT[0])
	s.pop()
	s.pop()
