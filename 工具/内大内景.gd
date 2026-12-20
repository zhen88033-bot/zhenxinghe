extends RefCounted
## 仅用于烘焙。门外朝 +Z，门槛为原点，室内沿 -Z 延伸。
const IVORY := Color("eee8d8")
const OAK := Color("d39b63")
const WALNUT := Color("784532")
const INK := Color("293947")
const JADE := Color("23605c")
const BLUE := Color("245596")
const AMBER := Color("e57c36")
const LIGHT := Color("fff4cd")
const BOOKS := [JADE,BLUE,AMBER,Color("ad4440"),IVORY,INK,Color("9b804f")]
var s := Shaper.new(1957)
var hall := Node3D.new()

func build(title: String, entrance: Vector3, yaw: float) -> Node3D:
	hall.name = title+"内景"
	hall.position = entrance
	hall.rotation.y = yaw
	match title:
		"卓越楼": teaching()
		"图书馆": library()
		"南区食堂": dining()
		"体育馆": sport()
	var mesh := s.build("室内")
	mesh.visibility_range_end = 135
	hall.add_child(mesh)
	return hall

func signboard(words: String,x: float,y: float,z: float,size: float,yaw := 0.0,color := IVORY) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 80
	label.pixel_size = size/80
	label.modulate = color
	label.outline_size = 2
	label.transform = s.xf*Transform3D(Basis(Vector3.UP,yaw),Vector3(x,y,z))
	label.visibility_range_end = 55
	hall.add_child(label,true)

func light(x: float,y: float,z: float,r: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x,y,z)
	lamp.omni_range = r
	lamp.omni_attenuation = 0.55
	lamp.light_energy = 0.68
	lamp.light_color = Color("fff1d9")
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40
	lamp.distance_fade_length = 15
	hall.add_child(lamp,true)

func fixture(x: float,y: float,z: float) -> void:
	s.box(x-0.85,y,z-0.14,x+0.85,y+0.1,z+0.14,Shaper.PLAIN,IVORY,{"ny":null})
	var uv := PackedVector2Array([Vector2(2,0),Vector2(2,0),Vector2(2,0),Vector2(2,0)])
	s.quad(Vector3(x-0.85,y,z-0.14),Vector3(x+0.85,y,z-0.14),Vector3(x+0.85,y,z+0.14),Vector3(x-0.85,y,z+0.14),Vector3.DOWN,Shaper.SCREEN,LIGHT,uv)

func drapes(x: float,y: float,z: float,yaw: float) -> void:
	s.at(x,y,z,yaw)
	s.box(-1.52,0,0,1.52,2.52,0.06,Shaper.METAL,INK)
	s.box(-1.46,0.06,0.06,1.46,2.46,0.09,Shaper.PLAIN,Color("c0d8df"))
	for a in [-0.53,0.53]:
		s.box(a-0.035,0,0.09,a+0.035,2.5,0.13,Shaper.PLAIN,IVORY)
	s.box(-1.6,-0.08,0,1.6,0,0.24,Shaper.PLAIN,IVORY)
	for k in [-1,1]:
		for j in 7:
			var a: float = k*(0.76+j*0.12)
			s.box(a-0.061,-0.05,0.14,a+0.061,2.6,0.21+0.05*(j%2),Shaper.CLOTH,OAK if j%2 else Color("ac6b42"))
	s.pop()

func room(w: float,d: float,h: float,floor_color: Color) -> void:
	s.solid_box(-w,-0.04,-d,w,0.055,-0.35,Shaper.PLAIN,floor_color)
	s.solid_box(-w,h,-d,w,h+0.16,-0.35,Shaper.PLASTER,IVORY)
	s.solid_box(-w,0,-d,w,h,-d+0.16,Shaper.PLASTER,IVORY)
	s.wall_x(-w,w,-0.44,0.16,0,h,[[-2.3,2.3,0,3.2]],Shaper.PLASTER,IVORY)
	for k in [-1,1]:
		var x: float = (w-0.1)*k
		s.solid_box(x-0.1,0,-d,x+0.1,h,-0.35,Shaper.PLASTER,IVORY)
		s.box(x-0.14,0,-d,x+0.14,0.22,-0.4,Shaper.METAL,INK)
		s.box(2.3*k-0.09,0,-0.6,2.3*k+0.09,3.3,0.2,Shaper.METAL,INK)
		s.box(2.05*k-0.04,0.064,-d+0.18,2.05*k+0.04,0.07,-0.6,Shaper.PLAIN,WALNUT)
	s.box(-2.4,3.13,-0.62,2.4,3.3,0.2,Shaper.METAL,INK)
	s.box(-0.7,2.79,-0.65,0.7,3.12,-0.55,Shaper.PLAIN,JADE)
	signboard("安全出口",0,2.95,-0.67,0.2,PI)
	for z in range(3,int(d),4):
		s.box(-w,h-0.28,-z-0.19,w,h,-z+0.19,Shaper.PLAIN,IVORY)
		for x in range(-int(w)+2,int(w),4):
			fixture(x,h-0.37,-z)
	for k in [-1,1]:
		for z in range(4,int(d)-1,5):
			drapes(k*(w-0.21),1.0,-z,-k*PI/2)
	for x in range(0,mini(int(w),17),10):
		for z in range(6,int(d),10):
			light(x,h*0.78,-z,12 if h<8 else 19)
			if x: light(-x,h*0.78,-z,12 if h<8 else 19)

func plant(x: float,z: float) -> void:
	s.tube(Vector3(x,0.06,z),Vector3(x,0.62,z),0.22,0.31,10,Shaper.CERAMIC,IVORY,true)
	s.col(x-0.25,0,z-0.25,x+0.25,0.62,z+0.25)
	for i in 13:
		var tip := Vector3(x+0.48*cos(i*2.4),s.rnd(1.05,1.85),z+0.48*sin(i*2.4))
		s.tube(Vector3(x,0.59,z),tip,0.025,0.013,5,Shaper.PLAIN,JADE)
		s.ell(tip,Vector3(0.14,0.32,0.13),6,4,Shaper.PLAIN,s.vary(Color("54824c"),0.16))

func desk(x: float,z: float,reading := false) -> void:
	s.at(x,0,z)
	s.box(-1.22,0.76,-0.48,1.22,0.84,0.48,Shaper.WOOD,OAK)
	s.col(-1.22,0,-0.87,1.22,0.84,0.87 if reading else 0.48)
	for k in [-1,1]:
		s.box(k-0.045,0,-0.36,k+0.045,0.76,0.36,Shaper.METAL,INK)
		for face in ([1,-1] if reading else [1]):
			s.at(k*0.58,0,face*0.72,PI if face<0 else 0)
			s.box(-0.23,0.47,-0.22,0.23,0.53,0.22,Shaper.WOOD,WALNUT)
			s.box(-0.23,0.51,0.18,0.23,0.94,0.23,Shaper.WOOD,OAK)
			for a in [-0.18,0.18]:
				s.box(a-0.02,0,-0.15,a+0.02,0.48,0.17,Shaper.METAL,INK)
			s.pop()
	if reading:
		s.box(-0.025,0.84,-0.025,0.025,1.24,0.025,Shaper.METAL,INK)
		s.box(-0.88,1.22,-0.08,0.88,1.29,0.08,Shaper.GLOW,LIGHT)
		s.box(-0.65,0.84,0.12,-0.28,0.88,0.39,Shaper.PLAIN,IVORY)
		s.box(-0.48,0.88,0.12,-0.46,0.89,0.39,Shaper.PLAIN,WALNUT)
	s.pop()

func teaching() -> void:
	room(19,24,4.1,Color("cfc8b9"))
	s.wall_x(-19,19,-7,0.22,0,4.1,[[-5,-2.4,0,2.8],[2.4,5,0,2.8]],Shaper.PLASTER,IVORY)
	s.solid_box(-0.1,0,-24,0.1,4.1,-7,Shaper.PLASTER,IVORY)
	s.box(-2.28,0.06,-6.88,2.28,4,-6.78,Shaper.WOOD,WALNUT)
	signboard("求 真 务 实",0,2.36,-6.74,0.67,0,LIGHT)
	signboard("内蒙古大学   ·   1957",0,1.49,-6.74,0.28)
	for k in [-1,1]:
		plant(k*1.8,-6)
		plant(k*4,-1.5)
		s.box(k*3.7-1.3,2.86,-6.89,k*3.7+1.3,3.45,-6.8,Shaper.PLAIN,JADE)
		signboard("101  多媒体教室" if k<0 else "102  自习室",k*3.7,3.15,-6.76,0.27)
		s.at(k*9.5,0,0)
		s.box(-6,1,-23.8,6,3.55,-23.6,Shaper.METAL,INK)
		s.box(-5.9,1.1,-23.59,5.9,3.45,-23.54,Shaper.PLAIN,JADE)
		if k<0:
			s.box(-2.3,1,-23.5,2.3,3.7,-23.44,Shaper.PLAIN,IVORY)
			signboard("蒙古高原自然地理\n第七讲   草原与湖泊",0,2.4,-23.4,0.38,0,INK)
			s.box(-0.32,3.55,-18,0.32,4.1,-17.57,Shaper.METAL,IVORY)
		else:
			signboard("保持安静     离座请带好随身物品",0,2.4,-23.49,0.4)
		s.solid_box(-1,0,-21.9,1,1.12,-21,Shaper.WOOD,WALNUT)
		for row in 5:
			for x in [-6,-2.4,2.4,6]:
				desk(x,-10-row*2.2)
		s.pop()

func library() -> void:
	room(18,31,5.6,Color("c2b497"))
	s.solid_box(-4,0,-8,4,1.16,-6.8,Shaper.WOOD,WALNUT)
	s.box(-4.1,1.15,-8.1,4.1,1.23,-6.7,Shaper.PLAIN,IVORY)
	signboard("综 合 服 务 台",0,0.68,-6.75,0.39)
	for k in [-1,1]:
		plant(4.7*k,-7)
		s.box(2*k-0.32,1.22,-7.5,2*k+0.32,1.68,-7.38,Shaper.METAL,INK)
		for row in 4:
			desk(k*3.1,-12-4*row,true)
		for row in 6:
			s.at(k*12,0,-6-4*row)
			s.solid_box(-3,0,-0.33,3,2.5,0.33,Shaper.WOOD,WALNUT)
			for level in 5:
				var y := 0.2+level*0.4
				s.box(-3,y,-0.49,3,y+0.04,0.49,Shaper.WOOD,OAK)
				for i in 37:
					var x := -2.94+i*0.158
					s.box(x,y+0.04,-0.45,x+0.143,y+s.rnd(0.26,0.39),0.45,Shaper.PLAIN,BOOKS[int(s.rf()*7)])
			signboard(["文学","历史 · 地理","蒙古学文献","语言文字","自然科学","艺术"][row],0,2.32,0.36,0.25)
			s.pop()
	s.box(-8,0,-30.8,8,5.5,-30.6,Shaper.WOOD,WALNUT)
	signboard("内蒙古大学图书馆",0,3.2,-30.55,0.84,0,LIGHT)

func dining() -> void:
	room(10,30,4.8,Color("d5cbb5"))
	for row in 5:
		for x in [-6,-3.1,3.1,6]:
			s.at(x,0,-5-row*3.5)
			s.solid_box(-0.92,0.74,-0.4,0.92,0.82,0.4,Shaper.PLAIN,IVORY)
			for k in [-1,1]:
				s.box(k*0.62-0.05,0,-0.72,k*0.62+0.05,0.75,0.72,Shaper.METAL,INK)
				s.box(-0.86,0.46,k*0.68-0.17,0.86,0.53,k*0.68+0.17,Shaper.PLAIN,AMBER if row%2 else JADE)
			s.col(-0.88,0,-0.82,0.88,0.55,0.82)
			if row%2:
				s.box(-0.24,0.82,-0.16,0.24,0.86,0.16,Shaper.METAL,INK)
				s.tube(Vector3(0,0.86,0),Vector3(0,1,0),0.08,0.14,12,Shaper.CERAMIC,IVORY,true)
			s.pop()
	for i in 5:
		s.at((i-2)*3.8,0,-26)
		s.solid_box(-1.9,0,-0.8,1.9,1.12,0.3,Shaper.METAL,IVORY)
		s.box(-1.9,0.18,0.31,1.9,0.94,0.35,Shaper.WOOD,OAK)
		s.box(-1.9,2.4,-0.8,1.9,3.45,0.24,Shaper.PLAIN,WALNUT if i%2 else JADE)
		signboard("0%d    "%(i+1)+["烧麦","米线","煲仔饭","牛肉饭","智慧轻食"][i],0,2.93,0.27,0.42)
		for k in [-1,1]:
			s.box(k*1.83-0.05,1.1,-0.1,k*1.83+0.05,2.4,0,Shaper.METAL,INK)
		for j in 4:
			var x := j*0.76-1.14
			s.box(x-0.31,1.12,-0.57,x+0.31,1.22,0.02,Shaper.METAL,INK)
			s.box(x-0.27,1.22,-0.53,x+0.27,1.26,-0.02,Shaper.PLAIN,[AMBER,JADE,OAK,WALNUT][j])
		s.pop()
	for x in [-8,8]: plant(x,-2)

func sport() -> void:
	room(42,42,12,Color("ce985f"))
	s.box(-10,0.06,-35,10,0.074,-5,Shaper.PLAIN,Color("369b9f"))
	s.box(-4.5,0.074,-29,4.5,0.08,-11,Shaper.PLAIN,Color("ec9961"))
	for x in [-4.5,4.5]:
		s.box(x-0.035,0.08,-29,x+0.035,0.09,-11,Shaper.PLAIN,IVORY)
	for z in [-29,-23,-20,-17,-11]:
		s.box(-4.5,0.08,z-0.035,4.5,0.09,z+0.035,Shaper.PLAIN,IVORY)
	net(0,-20,5.3,2.5)
	for z in [-5,-35]:
		s.at(0,0,z,PI if z==-5 else 0)
		s.solid_box(-0.68,0,-1.4,0.68,0.6,0.14,Shaper.PLAIN,BLUE)
		s.solid_box(-0.16,0,-0.52,0.16,3.4,-0.18,Shaper.METAL,BLUE)
		s.box(-0.1,3.15,-0.2,0.1,3.35,1,Shaper.METAL,IVORY)
		s.box(-0.9,2.96,1,0.9,4.01,1.09,Shaper.PLAIN,IVORY)
		s.box(-0.32,3.06,1.09,0.32,3.55,1.11,Shaper.PLAIN,INK)
		s.box(-0.28,3.1,1.11,0.28,3.51,1.12,Shaper.PLAIN,IVORY)
		for i in 16:
			var a := Vector2.from_angle(i*TAU/16)*0.23
			var b := Vector2.from_angle((i+1)*TAU/16)*0.23
			var rim := Vector3(a.x,3.05,1.36+a.y)
			s.tube(rim,Vector3(b.x,3.05,1.36+b.y),0.025,0.025,5,Shaper.PLAIN,AMBER)
			s.tube(rim,Vector3(a.x*0.7,2.68,1.36+a.y*0.7),0.009,0.009,4,Shaper.PLAIN,IVORY)
		s.pop()
	for k in [-1,1]:
		var x: float = k*17
		s.wall_z(-42,-0.5,x,0.2,0,12,[[-8,-4,0,3.4]],Shaper.PLASTER,IVORY)
		signboard("乒乓球室" if k<0 else "羽毛球室",x-k*0.15,4,-6,0.53,-k*PI/2,INK)
		for row in 7:
			var y := row*0.42
			var a: float = k*(11+row*0.8)
			s.solid_box(a-0.4,0,-35,a+0.4,y+0.42,-9,Shaper.PLAIN,INK)
			for i in 32:
				var z := -34.5+i*0.8
				var c := AMBER if i in range(10,22) else BLUE
				s.box(a-0.3,y+0.42,z-0.34,a+0.3,y+0.74,z+0.34,Shaper.PLAIN,c)
				s.box(a+k*0.24-0.05,y+0.74,z-0.34,a+k*0.24+0.05,y+1.1,z+0.34,Shaper.PLAIN,c)
		for z in range(-12,-36,-5):
			drapes(k*16.88,7,z,-k*PI/2)
			s.box(k*16.6-0.24,3.7,z-2.6,k*16.6+0.24,12,z-2.2,Shaper.PLAIN,WALNUT)
		s.at(k*29.5,0,0)
		for a in [-10,-6,-2,2,6,10]:
			drapes(a,1,-41.82,0)
		if k<0:
			for a in [-4,4]:
				for z in range(-7,-37,-3):
					s.solid_box(a-0.05,0.1,z-1.4,a+0.05,0.89,z+1.4,Shaper.PLAIN,BLUE)
					s.box(a-0.06,0.89,z-1.4,a+0.06,0.93,z+1.4,Shaper.PLAIN,IVORY)
		s.box(-12.36,0.06,-41.8,12.36,0.078,-0.6,Shaper.PLAIN,Color("ae574b") if k<0 else Color("549571"))
		s.solid_box(-12.35,5.9,-41.8,12.35,6,-0.6,Shaper.PLAIN,IVORY)
		for x2 in [-8,0,8]:
			for z in range(-38,-1,4):
				fixture(x2,5.7,z)
			for j in 2:
				light(k*29.5+x2,4,-10-j*19,14)
				if k>0:
					s.at(x2,0,-11-18*j)
					net(0,0,3.12,1.6)
					for a in [-3.05,-2.59,2.59,3.05]:
						s.box(a-0.025,0.08,-6.7,a+0.025,0.09,6.7,Shaper.PLAIN,IVORY)
					for z in [-6.7,-5.94,-1.98,1.98,5.94,6.7]:
						s.box(-3.05,0.08,z-0.025,3.05,0.09,z+0.025,Shaper.PLAIN,IVORY)
					s.pop()
			if k<0:
				for j in 5:
					s.at(x2,0,-7-7*j)
					s.box(-0.77,0.79,-1.37,0.77,0.84,1.37,Shaper.PLAIN,Color("234c69"))
					s.col(-0.77,0,-1.37,0.77,0.99,1.37)
					s.box(-0.89,0.84,-0.025,0.89,1,0.025,Shaper.PLAIN,INK)
					s.box(-0.89,1,-0.025,0.89,1.02,0.025,Shaper.PLAIN,IVORY)
					for a in [-0.62,0.62]:
						for b in [-1,1]:
							s.box(a-0.04,0,b-0.04,a+0.04,0.79,b+0.04,Shaper.METAL,INK)
					s.pop()
		s.pop()
	s.box(-11,4,-41.8,11,6.6,-41.6,Shaper.PLAIN,Color("a0362c"))
	signboard("内 蒙 古 大 学    ·    南 校 区 体 育 馆",0,5.3,-41.5,1.05)

func net(x: float,z: float,r: float,h: float) -> void:
	s.at(x,0,z)
	for a in [-r,r]:
		s.solid_box(a-0.06,0,-0.06,a+0.06,h+0.08,0.06,Shaper.METAL,BLUE)
	s.box(-r,h-0.04,-0.02,r,h,0.02,Shaper.PLAIN,IVORY)
	for i in 9:
		s.box(-r,h-0.1*i-0.01,-0.01,r,h-0.1*i,0.01,Shaper.PLAIN,INK)
	for i in range(-int(r*8),int(r*8)):
		s.box(i*0.125,h-0.81,-0.008,i*0.125+0.01,h,0.008,Shaper.PLAIN,INK)
	s.col(-r,h-0.81,-0.03,r,h,0.03)
	s.pop()

