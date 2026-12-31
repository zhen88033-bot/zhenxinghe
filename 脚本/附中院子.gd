extends "res://脚本/附中场馆.gd"
## 星河高级中学的院子：校门、前院、中庭、花园、运动场、劳动实践菜园。
## 中轴 x 216–220 一路空着，学生上学放学从这里走上大台阶（见 街坊.gd），别往上摆东西。
const PAVING := Color("b0a799")
const AXIS := Color("8c857b")
const EDGING := Color("7d5040")
const Y := 0.055            ## 铺地的高度

func _pit(s: Shaper, x: float, z: float, size := 0.62) -> void:
	for q in [[-0.75,-0.75,0.75,-0.62],[-0.75,0.62,0.75,0.75],[-0.75,-0.62,-0.62,0.62],[0.62,-0.62,0.75,0.62]]:
		s.box(x+q[0], Y, z+q[1], x+q[2], Y+0.07, z+q[3], Shaper.KERB, GRANITE)
	s.box(x-0.62, Y, z-0.62, x+0.62, Y+0.03, z+0.62, Shaper.SOIL, Color("6a523c"))
	_tree(Vector3(x, Y, z), size)

# ───────── 校门 ─────────
func _entrance(s: Shaper) -> void:
	# 校名墙：红砖墙身，石材压顶和底座，字后头一块深色石板，顶上一道洗墙灯
	s.solid_box(190,0,-1,213,2.8,1,Shaper.BRICK,RED)
	s.box(189.8,2.8,-1.2,213.2,3.0,1.2,Shaper.PLASTER,STONE)
	s.box(189.9,0,-1.12,213.1,0.5,1.12,Shaper.CONCRETE,PLINTH)
	s.box(193.2,0.62,-1.05,209.8,2.62,-1,Shaper.QUARTZ,Color("574740"))
	for q in [[193.1,0.55,209.9,0.62],[193.1,2.62,209.9,2.69],[193.1,0.62,193.2,2.62],[209.8,0.62,209.9,2.62]]:
		s.box(q[0],q[1],-1.08,q[2],q[3],-1,Shaper.SATIN_STEEL,GILT)
	Detail.lit(s,193.4,2.75,-1.32,209.6,2.79,-1.26,Color("ffe3b0"),-2.4)
	_north(Vector3(201.5,1.78,-1.09),"星 河 高 级 中 学",1.06)
	_north(Vector3(201.5,0.94,-1.09),"XINGHE SENIOR HIGH SCHOOL",0.32)
	s.box(190,0.05,-2.5,213,0.36,-2.38,Shaper.KERB,GRANITE)
	for x in [190.0,212.88]: s.box(x,0.05,-2.5,x+0.12,0.36,-1.12,Shaper.KERB,GRANITE)
	_hedge(s,190.15,-2.35,212.85,-1.15,0.2,0.36)
	for i in 6:
		var x := 193.4+i*3.2
		_light(self,Vector3(x,1.1,-2.4),4)
		s.tube(Vector3(x,2.9,0),Vector3(x,5.2,0),0.035,0.025,8,Shaper.SATIN_STEEL,TRIM)
	# 门卫室：窗是真窗格，檐下一圈灯，门头上电子屏
	s.solid_box(232,0,-1,236,0.95,5,Shaper.BRICK,RED)
	s.solid_box(232.08,0.95,-0.92,235.92,2.8,4.92,Shaper.GLOSS,Color("3f5058"))
	s.solid_box(232,2.8,-1,236,3.4,5,Shaper.PLASTER,STONE)
	for x in [232.0,233.94,235.88]: for z in [-1.0,4.88]: s.box(x,0.95,z,x+0.12,2.8,z+0.12,Shaper.PAINT,TRIM)
	for z in [0.95,2.92]: for x in [232.0,235.88]: s.box(x,0.95,z,x+0.12,2.8,z+0.12,Shaper.PAINT,TRIM)
	s.box(231.9,0.93,-1.1,236.1,1.0,5.1,Shaper.PLASTER,STONE)
	s.box(231.2,3.4,-1.8,236.8,3.62,5.8,Shaper.PAINT,TRIM)
	s.box(231.15,3.36,-1.85,236.85,3.45,5.85,Shaper.PAINT,JADE)
	Detail.lit(s,232.4,3.33,-1.5,235.6,3.355,-1.3,Color("fff0d2"),-1.8)
	s.box(231.2,3.62,-1.8,236.8,4.24,-1.6,Shaper.PAINT,Color("15181b"))
	_north(Vector3(234,3.93,-1.83),"",0.3,Color("ff7a48"))
	moving.led = get_child(-1)
	moving.led.visibility_range_end = 70
	_north(Vector3(234,3.08,-1.02),"书院西街 10 号",0.32,Color("5a4a3a"))
	# 收在一边的伸缩门，和一排防撞柱（学生走 216.8–219.2）
	for i in 26:
		var x := 224.6+i*0.26
		for k in 2: s.tube(Vector3(x,0.14,-0.35+k*0.7),Vector3(x+0.26,1.25,0.35-k*0.7),0.016,0.016,5,Shaper.SATIN_STEEL,TRIM)
		if i%4==0: s.tube(Vector3(x,0.055,0),Vector3(x,0.14,0),0.07,0.07,8,Shaper.PLAIN,DARK,true)
	for y in [0.16,1.24]: for z in [-0.35,0.35]: s.tube(Vector3(224.6,y,z),Vector3(231.4,y,z),0.022,0.022,6,Shaper.SATIN_STEEL,TRIM)
	s.solid_box(224.1,0.055,-0.45,224.65,1.4,0.45,Shaper.PAINT,Color("8f4a3c"))
	s.col(224.1,0,-0.45,231.6,1.3,0.45)
	for x in [214.4,215.9,220.1,221.6,223.1]:
		s.tube(Vector3(x,Y,-2.6),Vector3(x,0.82,-2.6),0.09,0.09,14,Shaper.SATIN_STEEL,TRIM,true)
		s.tube(Vector3(x,0.6,-2.6),Vector3(x,0.68,-2.6),0.093,0.093,14,Shaper.PLAIN,GILT)
		s.col(x-0.09,0,-2.69,x+0.09,0.82,-2.51)
	_square(s)

## 前院：中轴石板路，两边草坪、花坛、旗台和校训石
func _square(s: Shaper) -> void:
	s.box(213.4,Y,1.5,222.6,0.066,63,Shaper.SLAB,AXIS)
	for x in [213.05,222.6]: s.box(x,Y,1.5,x+0.35,0.068,63,Shaper.SLAB,EDGING)
	for i in 13: s.box(213.4,0.066,5.0+i*4.6,222.6,0.069,5.3+i*4.6,Shaper.SLAB,EDGING)
	for z in [13.6,28.2,55.4]:
		s.box(183,Y,z,213.05,0.067,z+0.3,Shaper.SLAB,EDGING)
		s.box(222.95,Y,z,253.6,0.067,z+0.3,Shaper.SLAB,EDGING)
	_green(s,Rect2(195.6,3.2,14.2,8.6),Y,3,true,1)
	_green(s,Rect2(238.2,3.2,15.4,8.6),Y,3,true,2)
	_green(s,Rect2(183,31,17,22.5),Y,4,true,3)
	_green(s,Rect2(236,31.4,17.6,22.1),Y,4,true,4)
	for x in [197.0,239.0]:
		s.at(x,Y,60)
		Park.bed(s,Vector2(7,1.3),int(x)%5)
		s.pop()
	for side: float in [-1.0,1.0]:
		var x := 218+side*7.2
		for z in [8.0,24.0,46.0]: _yardlamp(s,Vector3(x,Y,z))
		for z in [16.5,20.5,50.5]: _bench(s,Vector3(x,Y,z),-side*PI/2)
		_bin(s,Vector3(x,Y,18.5),-side*PI/2)
	for z in [10.8,51.8]: for x in [212.0,224.4]: _pit(s,x-signf(218-x)*3.2,z+3.4,0.56)
	_noticeboard(s,Vector3(204.3,Y,26.6),PI,["校务公开","星光榜","学科竞赛","社团招新"])
	_noticeboard(s,Vector3(231.7,Y,26.6),PI,["高考倒计时","心理健康","团队风采","书香校园"])
	_flagstand(s,Vector3(206,Y,40.5))
	# 校训石：一块卧着的大石头，正面朝校门
	s.at(230.2,Y,40.5,PI)
	s.solid_box(-3,0,-1.7,3,0.36,1.7,Shaper.QUARTZ,Color("a59d91"))
	s.box(-3.1,0.3,-1.8,3.1,0.38,1.8,Shaper.QUARTZ,Color("bdb5a8"))
	Park.rock(s,Vector3(0,1.35,0),Vector3(2.5,1.35,0.85),Color("a89c8a"),19,22,12,0.5)
	s.col(-2.2,0.36,-0.7,2.2,2.5,0.55)
	for q in [[-2.45,1.1],[2.5,1.05],[-1.3,1.25],[1.5,1.3]]:
		s.at(q[0],0.36,q[1])
		_sprig(s,0.34,0.4,Color("4f7339"),60,Color("d9a53a"))
		s.pop()
	s.pop()
	_north(Vector3(230.2,1.62,39.96),"敦品　砺学",0.62,Color("a8322a"))
	_north(Vector3(230.2,0.98,39.96),"养志　创新",0.44,Color("a8322a"))
	_bikeshed(s,Vector3(283,Y,4),0,9)
	for x in [262.0,304.0]: _yardlamp(s,Vector3(x,Y,8))
	for i in 5: _pit(s,264+i*11,11.2,0.52)

# ───────── 两排教学楼中间 ─────────
func _courtyard(s: Shaper) -> void:
	s.box(215.4,Y,93.4,220.6,0.066,113,Shaper.SLAB,AXIS)
	s.box(217.4,Y,142,222.6,0.066,164,Shaper.SLAB,AXIS)
	s.box(181,Y,113,260,0.063,113.35,Shaper.SLAB,EDGING)
	s.box(181,Y,145,260,0.063,145.35,Shaper.SLAB,EDGING)
	_green(s,Rect2(184,97.5,20,11.5),Y,4,true,5)
	_green(s,Rect2(234,97.5,22,11.5),Y,4,true,6)
	_green(s,Rect2(184,148.6,27,10.6),Y,5,true,7)
	_green(s,Rect2(229,148.6,27,10.6),Y,5,true,8)
	for x in [188.0,199.0,239.0,251.0]: _bench(s,Vector3(x,Y,110.6),0)
	for x in [190.0,204.0,236.0,250.0]: _bench(s,Vector3(x,Y,147.2),PI)
	for x in [193.5,245.0]: _bin(s,Vector3(x,Y,110.7))
	for x in [182.4,206.0,213.6,232.0,257.6]: _yardlamp(s,Vector3(x,Y,111.6))
	for x in [182.4,213.6,226.4,257.6]: _yardlamp(s,Vector3(x,Y,146.4))
	# 西边乒乓球台，东边单双杠
	s.box(183,Y,121,199.5,0.075,138,Shaper.TRACK,Color("56805c"))
	for z in [125.4,133.6]: for x in [187.0,191.4,195.8]: _pingpong(s,Vector3(x,0.075,z))
	_bars(s,Vector3(248.5,Y,126))
	s.box(241,Y,131,257,0.075,138.4,Shaper.TRACK,Color("56805c"))
	for i in 3: _stone_table(s,Vector3(243.6+i*5.2,0.075,134.7))

## 圆石桌、四个石墩，桌面刻着棋盘
func _stone_table(s: Shaper, at: Vector3) -> void:
	s.at(at.x,at.y,at.z)
	s.lathe(Vector3.ZERO,[[0.3,0.0],[0.3,0.06],[0.16,0.16],[0.15,0.62],[0.3,0.7]],18,Shaper.CONCRETE,GRANITE)
	s.tube(Vector3(0,0.7,0),Vector3(0,0.78,0),0.55,0.55,28,Shaper.QUARTZ,Color("b5aea3"),true)
	for i in 8: for j in 8: if (i+j)%2==0: s.quad(Vector3(-0.28+i*0.07,0.782,-0.28+j*0.07),Vector3(-0.21+i*0.07,0.782,-0.28+j*0.07),Vector3(-0.21+i*0.07,0.782,-0.21+j*0.07),Vector3(-0.28+i*0.07,0.782,-0.21+j*0.07),Vector3.UP,Shaper.PLAIN,Color("4a443e"))
	s.col(-0.45,0,-0.45,0.45,0.78,0.45)
	for k in 4:
		var p := Vector3(cos(k*PI/2),0,sin(k*PI/2))*0.98
		s.lathe(p,[[0.15,0.0],[0.2,0.12],[0.2,0.32],[0.16,0.42],[0.0,0.43]],16,Shaper.CONCRETE,GRANITE)
		s.col(p.x-0.16,0,p.z-0.16,p.x+0.16,0.42,p.z+0.16)
	s.pop()

# ───────── 花园 ─────────
const POND := Vector3(246,0,197.4)
func _garden(s: Shaper) -> void:
	var lawn := [[164,188,216.6,204.6],[223.4,188,277,204.6],[164,209.4,216.6,226],[223.4,209.4,277,226]]
	for q in lawn:
		var n := roundi((q[2]-q[0])/4.0)
		for i in n: s.box(lerpf(q[0],q[2],float(i)/n),0,q[1],lerpf(q[0],q[2],float(i+1)/n),0.09,q[3],Shaper.LAWN,turf[i%2])
		for k in [[q[0]-0.14,q[1]-0.14,q[2]+0.14,q[1]],[q[0]-0.14,q[3],q[2]+0.14,q[3]+0.14],[q[0]-0.14,q[1],q[0],q[3]],[q[2],q[1],q[2]+0.14,q[3]]]:
			s.box(k[0],0,k[1],k[2],0.13,k[3],Shaper.KERB,GRANITE)
	s.box(164,Y,204.74,277,0.075,209.26,Shaper.SLAB,PAVING)
	s.box(216.74,Y,186.5,223.26,0.078,228,Shaper.SLAB,AXIS)
	for q in [[165,188.6,215.6],[224.4,188.6,276]]: _hedge(s,q[0],q[1],q[2],q[1]+0.5,0.09,0.6)
	for q in [[165,225.0,215.6],[224.4,225.0,276]]: _hedge(s,q[0],q[1],q[2],q[1]+0.5,0.09,0.6)
	for i in 12:
		for z in [192.5,221.5]:
			var x := 169.0+i*9
			if i in [5,6] or (z<200 and i in [7,8,9,10]) or (z>200 and i in [3,4]): continue
			_tree(Vector3(x,0.09,z),0.58+0.1*fposmod(i*0.37,1.0))
	for i in 15: if i!=10: _pit(s,158,70+i*10,0.62)   # 给体育馆东门让路
	# 花丛沿路排开
	for i in 14:
		var x := 201.0+i*5.4
		if absf(x-220)<4.5: continue
		s.at(x,0.09,211)
		_sprig(s,0.5,0.55,Color("4f7339"),90,Color(["c8385a","e0a92f","d8d2e6","b05a8c"][i%4]))
		s.pop()
	_pond(s)
	_pergola(s)
	s.at(200.5,0.09,217.6)
	Park.pavilion(s,2.7,[0,3])
	s.pop()
	s.box(199.4,Y,209.2,201.6,0.1,213.0,Shaper.SLAB,PAVING)
	for x in [170.0,184.0,204.0,213.0,228.0,240.0,254.0,268.0]: _yardlamp(s,Vector3(x,Y,204.2 if int(x)%4==0 else 209.8))
	for x in [208.0,231.0,260.0]: _bench(s,Vector3(x,0.075,208.7),PI)
	for x in [236.5,250.0,264.0]: _bench(s,Vector3(x,0.075,205.4),PI)
	for x in [211.0,257.0]: _bin(s,Vector3(x,0.075,208.8),PI)
	# 食堂、礼堂门前
	_green(s,Rect2(178,231,58,8.5),Y,7,true,9)
	_green(s,Rect2(254,231,42,8.5),Y,5,true,10)
	for x in [184.0,206.0,228.0,240.0,252.0,276.0,300.0,312.0]: _yardlamp(s,Vector3(x,Y,241.5))
	for x in [196.0,216.0,262.0,286.0]: _bench(s,Vector3(x,Y,241.4),0)
	s.box(243,Y,226.5,249,0.066,247,Shaper.SLAB,AXIS)
	s.box(302.4,Y,214.5,307.6,0.066,257,Shaper.SLAB,AXIS)

## 荷花池：一圈石沿，水面单独一块网格（材质会动），睡莲、石头，喷泉由 高中动静.gd 喷
func _pond(s: Shaper) -> void:
	var c := POND
	var n := 40
	for i in n:
		var a := i*TAU/n
		var b := (i+1)*TAU/n
		var u := Vector3(cos(a)*13,0,sin(a)*5.6)
		var v := Vector3(cos(b)*13,0,sin(b)*5.6)
		var o := Vector3(cos(a),0,sin(a))*0.42
		var p := Vector3(cos(b),0,sin(b))*0.42
		var low := c+Vector3.UP*0.06
		var top := c+Vector3.UP*0.42
		s.quad(top+u,top+v,top+v+p,top+u+o,Vector3.UP,Shaper.QUARTZ,Color("b3ab9e"))
		s.quad(low+u+o,low+v+p,top+v+p,top+u+o,(u*Vector3(0.18,0,1)).normalized(),Shaper.CONCRETE,GRANITE)
		s.quad(low+u,low+v,top+v,top+u,-(u*Vector3(0.18,0,1)).normalized(),Shaper.CONCRETE,GRANITE.darkened(0.25))
		var m := c+(u+v)/2+(o+p)/2
		s.push(Transform3D(Basis(Vector3.UP,atan2(-(v-u).z,(v-u).x)),m))
		s.col(-(v-u).length()/2-0.05,0,-0.24,(v-u).length()/2+0.05,0.42,0.24)
		s.pop()
	var disc := CylinderMesh.new()
	disc.top_radius = 1
	disc.bottom_radius = 1
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 0
	disc.material = load("res://资源/水面.tres")
	var water := MeshInstance3D.new()
	water.name = "荷花池水面"
	water.mesh = disc
	water.position = c+Vector3.UP*0.27
	water.scale = Vector3(13.05,1,5.65)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	for i in 46:
		var a := i*2.4
		var k := 0.62+0.3*fposmod(i*0.618,1.0)
		var o := c+Vector3(cos(a)*13*k,0.285+0.001*(i%4),sin(a)*5.6*k)
		if absf(o.x-c.x)<2.5: continue
		var r := s.rnd(0.2,0.42)
		var from := s.rnd(0,TAU)
		for j in 11:   # 睡莲叶缺一个口
			var p := o+Vector3(cos(from+j*0.52),0,sin(from+j*0.52))*r
			var q := o+Vector3(cos(from+(j+1)*0.52),0,sin(from+(j+1)*0.52))*r
			s.quad(o,p,q,o,Vector3.UP,Shaper.PLAIN,Color("4c7044") if i%3 else Color("5d7c44"))
		if i%5==0:
			for ring in 2:
				for j in 8:
					var d := Vector3(cos(j*PI/4+ring*0.4),0.5+ring*0.7,sin(j*PI/4+ring*0.4)).normalized()
					var w := d.cross(Vector3.UP).normalized()*0.035
					s.quad(o+Vector3.UP*0.03,o+d*0.09+w,o+d*0.18,o+d*0.09-w,(Vector3.UP+d*0.3).normalized(),Shaper.PLAIN,Color("dca3b4") if i%2 else Color("e6dfe0"))
	for q in [[-11.0,2.4,0.7],[10.2,-2.8,0.9],[9.0,-3.5,0.5],[-8.6,-3.7,0.6]]: Park.rock(s,c+Vector3(q[0],0.3,q[1]),Vector3(q[2],q[2]*0.75,q[2]*0.7),Color("8f897e"),int(q[0]*10)+200)
	s.lathe(c+Vector3.UP*0.2,[[0.5,0.0],[0.42,0.2],[0.16,0.3],[0.12,0.62],[0.42,0.74],[0.4,0.78],[0.0,0.76]],20,Shaper.QUARTZ,Color("bdb5a8"))

## 木廊架：立柱、横梁、椽子，藤萝爬在上头垂下来，两边是坐凳
func _pergola(s: Shaper) -> void:
	var timber := Color("7a573d")
	for side: float in [-1.0,1.0]:
		var z := 207+side*2.3
		for i in 6:
			var x := 177.0+i*4
			s.box(x-0.2,0.05,z-0.2,x+0.2,0.42,z+0.2,Shaper.CONCRETE,GRANITE)
			s.solid_box(x-0.13,0.05,z-0.13,x+0.13,3.2,z+0.13,Shaper.WOOD,timber)
			for k: float in [-1.0,1.0]: s.tube(Vector3(x,2.55,z),Vector3(x+k*0.62,3.16,z),0.045,0.045,6,Shaper.WOOD,timber)
		s.box(175.6,3.16,z-0.1,198.4,3.42,z+0.1,Shaper.WOOD,timber)
		for i in 5:
			var x := 177.0+i*4
			for k in 3: s.box(x+0.3,0.44,z-0.21+k*0.145,x+3.7,0.485,z-0.08+k*0.145,Shaper.WOOD,s.vary(Color("9a7350"),0.08))
			for a in [0.7,3.2]: s.box(x+a,0.05,z-0.16,x+a+0.1,0.44,z+0.16,Shaper.CONCRETE,GRANITE)
			s.col(x+0.3,0,z-0.21,x+3.7,0.48,z+0.21)
			moving.seats.append([Vector3(x+2,0.49,z),Vector3(0,0,-side)])
	for i in 33: s.box(175.7+i*0.7,3.42,203.9,175.8+i*0.7,3.6,210.1,Shaper.WOOD,s.vary(timber,0.06))
	for i in 620:   # 藤叶
		var x := s.rnd(175.7,198.3)
		var z := s.rnd(204.0,210.0)
		var edge := absf(z-207)>2.4
		var p := Vector3(x,s.rnd(2.7,3.62) if edge and i%3==0 else s.rnd(3.56,3.72),z)
		s.leaf(p,Vector3(s.rnd(-1,1),s.rnd(-0.5,0.3),s.rnd(-1,1)),s.rnd(0.18,0.32),s.rnd(0.12,0.19),s.vary(Color("5f7d3c"),0.25),0.2,1)

# ───────── 运动场 ─────────
func _sports(s: Shaper) -> void:
	for i in 6: _ballcourt(s,Vector3(15+i*16.6,Y+0.02,41.0 if i==0 or i==5 else 33.0),PI/2,Color("4a6f80") if i%2 else Color("4c7566"),8.2)
	for x in [23.3,56.5,89.7]: _mast(s,Vector3(x,Y,10.5 if x==56.5 else 14.5),Vector3(x,0,34),14)
	rubber = Color("48606e")
	_track(s,42,36.4,8,Vector3(54,Y+0.015,140))
	for z in [92.0,188.0]:
		_mast(s,Vector3(5.2,Y,z),Vector3(40,0,z+(140-z)*0.4),17)
		_mast(s,Vector3(104.5,Y,z),Vector3(68,0,z+(140-z)*0.4),17)
	_rostrum(s,Vector3(102.4,Y,140),PI/2,"为学生可持续发展奠基")
	for z in [120.0,160.0]: _stands(s,Vector3(103,Y,z),11.0)
	_volley(s,80)
	_racket_courts(s)
	# 场边：树、灯、长椅
	for i in 9: _pit(s,9+i*12.2,6.4,0.58)
	for x in [15.0,40.0,73.0,106.0]: _yardlamp(s,Vector3(x,Y,5.2))
	for z in [60.0,96.0,184.0,214.0]: _yardlamp(s,Vector3(111,Y,z))
	for i in 5: _pit(s,112.4,14+i*9,0.6)
	for x in [31.6,48.2,64.8,81.4]: _bench(s,Vector3(x,Y,9.6),0)
	for z in [20.0,29.0,38.0]: _bench(s,Vector3(110.2,Y,z),-PI/2)
	for x in [36.0,77.0]: _bin(s,Vector3(x,Y,9.6))

## 三级看台，坐着朝西看操场。at 是正中的前沿
func _stands(s: Shaper, at: Vector3, half: float) -> void:
	s.at(at.x,at.y,at.z)
	for k in 3:
		s.solid_box(k*0.95,0,-half,k*0.95+0.95,0.42+k*0.42,half,Shaper.CONCRETE,Color("a7a298"))
		for i in int(half*2/0.62):
			var z := -half+0.3+i*0.62
			if absf(z)<0.7: continue   # 中间留走道
			s.box(k*0.95+0.38,0.42+k*0.42,z,k*0.95+0.82,0.5+k*0.42,z+0.5,Shaper.PAINT,Color("476f8b") if (i/6+k)%2 else Color("c7cbc8"))
	for k in 2: s.solid_box(-0.3,0,-0.6+0.0,0.0,0.21,0.6,Shaper.CONCRETE,GRANITE)
	for z in [-half,half]:
		s.path([Vector3(0.1,0.42,z),Vector3(0.1,1.4,z),Vector3(2.7,2.25,z),Vector3(2.7,1.26,z)],0.025,6,Shaper.SATIN_STEEL,TRIM)
	s.pop()
	for z in [-6.0,-3.0,3.0,6.0]: moving.seats.append([at+Vector3(0.6,0.5,z),Vector3.LEFT])

## 南侧用原有的塑胶地。长边朝东西，网两头留出绕行通道。
func _racket_courts(s: Shaper) -> void:
	s.box(119,Y,187,154,0.075,221,Shaper.TRACK,Color("49786b"))
	for tennis in [false,true]:
		var length := 11.89 if tennis else 6.7
		var width := 4.115 if tennis else 2.59
		var service := 6.4 if tennis else 1.98
		var high := 0.92 if tennis else 1.55
		var low := 0.04 if tennis else 0.79
		s.at(136,0.075,212 if tennis else 196)
		s.box(-length,0,-width,length,0.006,width,Shaper.TRACK,Color("38678d" if tennis else "277665"))
		for side in [-1,1]:
			_line(s,Vector3(-length,0.012,width*side),Vector3(length,0.012,width*side))
			for x in [length*side,service*side]:
				_line(s,Vector3(x,0.012,-width),Vector3(x,0.012,width))
			_line(s,Vector3(service*side,0.012,0),Vector3(0 if tennis else length*side,0.012,0))
			var z: float = (width+0.45)*side
			s.solid_box(-0.045,0,z-0.045,0.045,high+0.06,z+0.045,Shaper.PAINT,DARK)
		width += 0.45
		for i in range(1,int(width*20)):
			var z := -width+i*0.1
			s.box(-0.004,low,z,0.004,high,z+0.008,Shaper.PLAIN,DARK)
		for i in int((high-low)*10):
			s.box(-0.004,low+i*0.1,-width,0.004,low+i*0.1+0.008,width,Shaper.PLAIN,DARK)
		s.box(-0.014,high-0.04,-width,0.014,high,width,Shaper.PLAIN,CHALK)
		s.col(-0.04,low,-width,0.04,high,width)
		s.pop()

## 两片排球场，中间拉着网
func _volley(s: Shaper, z: float) -> void:
	s.box(119,Y,z-17,154,0.075,z+17,Shaper.TRACK,Color("56805c"))
	for side in [-1,1]:
		s.at(136,0.075,z+side*8)
		s.box(-9,0,-4.5,9,0.005,4.5,Shaper.TRACK,Color("9c5a43"))
		for a in [-4.5,4.5]: _line(s,Vector3(-9,0.012,a),Vector3(9,0.012,a))
		for a in [-9,-3,0,3,9]: _line(s,Vector3(a,0.013,-4.5),Vector3(a,0.013,4.5))
		for a in [-5.2,5.2]:
			s.tube(Vector3(0,0,a),Vector3(0,2.45,a),0.05,0.045,10,Shaper.PAINT,Color("3f6f8c"),true)
			s.lathe(Vector3(0,0,a),[[0.3,0.0],[0.3,0.08],[0.06,0.12]],14,Shaper.PAINT,DARK)
			s.col(-0.06,0,a-0.06,0.06,2.45,a+0.06)
		for y in [1.43,2.37]: s.box(-0.012,y,-5.2,0.012,y+0.05,5.2,Shaper.PLAIN,CHALK)
		for i in 53: s.box(-0.004,1.45,-5.2+i*0.2,0.004,2.4,-5.194+i*0.2,Shaper.PLAIN,Color("33383a"))
		for i in 5: s.box(-0.004,1.6+i*0.17,-5.2,0.004,1.606+i*0.17,5.2,Shaper.PLAIN,Color("33383a"))
		s.col(-0.03,1.43,-5.2,0.03,2.42,5.2)
		s.pop()

# ───────── 劳动实践菜园 ─────────
func _plots(s: Shaper) -> void:
	s.box(281,Y,146,316,0.066,192,Shaper.SLAB,PAVING)
	for q in [[281,146,316,146],[281,192,296,192],[300,192,316,192],[281,146,281,166],[281,170,281,192],[316,146,316,192]]:
		var a := Vector3(q[0],Y,q[1])
		var b := Vector3(q[2],Y,q[3])
		var n := roundi(a.distance_to(b)/1.6)
		for i in n+1:
			var p := a.lerp(b,float(i)/n)
			s.box(p.x-0.05,Y,p.z-0.05,p.x+0.05,0.95,p.z+0.05,Shaper.WOOD,Color("8a6747"))
		for y in [0.4,0.75]: s.tube(a+Vector3.UP*y,b+Vector3.UP*y,0.03,0.03,6,Shaper.WOOD,Color("9a7350"))
		s.col(minf(a.x,b.x)-0.05,0,minf(a.z,b.z)-0.05,maxf(a.x,b.x)+0.05,0.95,maxf(a.z,b.z)+0.05)
	for i in 2:
		for j in 4:
			var x := 283.0+i*17
			var z := 148.5+j*10.8
			for q in [[x,z,x+14,z+0.12],[x,z+7.88,x+14,z+8],[x,z+0.12,x+0.12,z+7.88],[x+13.88,z+0.12,x+14,z+7.88]]: s.box(q[0],Y,q[1],q[2],0.32,q[3],Shaper.WOOD,Color("7a573d"))
			s.box(x+0.12,Y,z+0.12,x+13.88,0.25,z+7.88,Shaper.SOIL,Color("5f4731"))
			s.col(x,0,z,x+14,0.3,z+8)
			s.at(0,0.24,0)
			var kind := i*4+j
			for row in 6:
				var v := z+0.9+row*1.24
				if kind in [0,5]: for k in 17: s.cabbage(x+0.8+k*0.77,v)
				elif kind in [1,6]: for k in 11: s.tomato(x+1.0+k*1.2,v)
				elif kind==2: for k in 40: s.scallion(x+0.6+k*0.33,v)
				elif kind==3: if row%2==0: for k in 13: s.corn(x+0.8+k*1.03,v,0.95)
				elif kind==4: for k in 20: s.bush(x+0.7+k*0.66,v,0.2,0.5,14,Color("55803a"),4,Color("a83326"),0.022)
				elif row in [2,4]: for k in 11: s.sunflower(x+1+k*1.2,v,PI/2)
			s.pop()
			s.box(x+6.4,0.25,z-0.03,x+7.6,0.62,z,Shaper.WOOD,Color("a9835a"))
			_label(self,Vector3(x+7,0.44,z-0.045),["白菜 · 高一（1）班","番茄 · 高一（5）班","大葱 · 高二（2）班","玉米 · 高二（9）班","辣椒 · 高一（8）班","白菜 · 高二（4）班","番茄 · 高一（12）班","向日葵 · 生物社"][kind],0.13,PI)
	# 工具棚：靠北边，锄头水桶挂在外头
	s.solid_box(311.6,Y,142,315.8,2.4,145.2,Shaper.WOOD,Color("8f6b4b"))
	s.hexa([Vector3(311.2,2.4,141.6),Vector3(316.2,2.4,141.6),Vector3(316.2,2.4,145.8),Vector3(311.2,2.4,145.8),Vector3(311.2,2.5,141.6),Vector3(316.2,2.5,141.6),Vector3(316.2,2.95,145.8),Vector3(311.2,2.95,145.8)],Shaper.CORRUGATED,Color("6f7f86"))
	for i in 4:
		s.tube(Vector3(311.5,0.1,142.5+i*0.55),Vector3(311.55,1.6,142.6+i*0.55),0.016,0.016,6,Shaper.WOOD,OAK)
		s.box(311.4,0.1,142.38+i*0.55,311.58,0.3,142.6+i*0.55,Shaper.METAL,FRAME)
	for z in [152.0,170.0,188.0]: _yardlamp(s,Vector3(279.6,Y,z))
	_label(self,Vector3(280.9,1.35,163.6),"劳动实践基地",0.32,-PI/2)
	s.box(280.95,1.1,162.2,281.0,1.62,165.0,Shaper.WOOD,Color("6f4c33"))
	for z in [162.3,164.8]: s.box(280.97,Y,z,281.05,1.1,z+0.1,Shaper.WOOD,Color("6f4c33"))
