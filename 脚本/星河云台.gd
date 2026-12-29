extends "res://脚本/游乐设施.gd"
## 西花园增层，地面环路和轨道净空保留。坐标与园区一致。
const Attraction := preload("res://脚本/云台项目.gd")
const Y := TOP+4
const RAMPS := [-54.0,-44.0]
const XS := [-56.0,-38.0,-20.0]
const BENCHES := [-62.0,-38.0,-28.0,-18.0]
var games := []
var visitors := preload("res://脚本/云台来客.gd").new()

static func approach(p: Vector2, margin: float) -> bool:
	for x: float in RAMPS:
		if absf(p.x-x)<2.6+margin and p.y>=-10-margin and p.y<=16+margin: return true
	return p.y>=10-margin and p.y<=16+margin and p.x>=-85-margin and p.x<=-29+margin

func build() -> void:
	var s := Shaper.quick()
	s.solid_box(-66,Y-0.36,-54,-10,Y,-10,Shaper.PLANK,Color("c28d66"))
	for z: float in [-51,-32,-12]:
		for x: float in [-64,-49,-33,-12]:
			if park.on_path(Vector2(x,z),0.55): continue
			s.solid_box(x-0.33,TOP,z-0.33,x+0.33,Y-0.3,z+0.33,Shaper.CONCRETE,CREAM)
			s.lathe(Vector3(x,Y-1.3,z),[[0.44,0],[1,0.94]],12,Shaper.PAINT,TEAL)
	for q in [[-66,-10,-66,-54],[-66,-54,-10,-54],[-10,-54,-10,-10],[-66,-10,-56.5,-10],[-51.5,-10,-46.5,-10],[-41.5,-10,-10,-10]]:
		rail(s,Vector3(q[0],Y,q[1]),Vector3(q[2],Y,q[3]),TEAL)
	for x: float in RAMPS:
		var top := Vector3(x,Y,-10)
		var foot := Vector3(x,TOP+0.05,10)
		var hull := []
		for end: Vector3 in [top,foot]:
			for dx: float in [-2.5,2.5]:
				hull.append(end+Vector3.RIGHT*dx)
				hull.append(end+Vector3.RIGHT*dx-Vector3.UP*0.22)
		slab(hull)
		beam(s,foot-Vector3.UP*0.1,top-Vector3.UP*0.1,5,0.2,Shaper.PLANK,Color("da9862"))
		for dx: float in [-2.5,2.5]: rail(s,foot+Vector3.RIGHT*dx,top+Vector3.RIGHT*dx,TEAL)
		s.box(x-2.5,TOP+0.04,10,x+2.5,TOP+0.062,16,Shaper.SLAB,CREAM)
	s.box(-83,TOP+0.04,11,-29,TOP+0.06,15,Shaper.SLAB,CREAM)
	s.box(-85,TOP+0.04,12,-81,TOP+0.059,28,Shaper.SLAB,CREAM)
	s.box(-65,Y,-27,-11,Y+0.008,-20,Shaper.SLAB,Color("f1d5a3"))
	for i in 26:
		s.box(-64+i*2,Y,-24,-63+i*2,Y+0.012,-23.6,Shaper.PAINT,TEAL)
	for x: float in BENCHES:
		park._bench(s,Vector3(x,Y,-13),PI)
		for dx: float in [-2,2]:
			var o := Vector3(x+dx,Y,-13)
			s.lathe(o,[[0.4,0],[0.65,0.68],[0,0.68]],12,Shaper.PAINT,CREAM)
			s.ell(o+Vector3.UP,Vector3.ONE*0.68,12,8,Shaper.LEAF,Color("549865"))
	for q in [[-87,TOP,68,"云台 ↑  沿西路直行"],[60,TOP,62,"云台 ←  过山车西侧"],[-49,TOP,10,"星河云台 ↑  双向步道"],[-49,Y,-17,"← 浮云气球   转杯 →   追星 →"],[-49,Y,-12,"出口 ↓   西门服务通道"]]:
		s.at(q[0],q[1],q[2])
		s.solid_box(-0.08,0,-0.08,0.08,2.4,0.08,Shaper.METAL,GOLD)
		s.box(-2.4,1.65,-0.1,2.4,2.56,0.1,Shaper.PAINT,TEAL)
		s.pop()
		word(q[3],Vector3(q[0],q[1]+2.1,q[2]+(-0.13 if q[2]==-12 else 0.13)),0.27,CREAM,PI if q[2]==-12 else 0.0)
	# 北沿花廊和饮水亭，游乐区两侧留通道。
	for x: float in [-63,-48,-30,-13]:
		s.solid_box(x-1.6,Y,-52,x+1.6,Y+0.6,-50,Shaper.PLANK,CREAM)
		for j in 7:
			var o := Vector3(x-1.35+j*0.45,Y+0.73,-51)
			s.ell(o,Vector3(0.44,0.45,0.72),10,6,Shaper.LEAF,Color("438352"))
			s.ell(o+Vector3.UP*0.42,Vector3.ONE*0.21,8,5,Shaper.CLOTH,Color(CANDY[j]))
	var string := []
	for x: float in [-65,-47,-29,-11]:
		for z: float in [-48,-29]:
			s.solid_box(x-0.08,Y,z-0.08,x+0.08,Y+4.5,z+0.08,Shaper.METAL,TEAL)
			if x==-11: continue
			for k in 18:
				var a := Vector3(x+k,Y+4.4-sin(k*PI/18)*0.7,z)
				var b := Vector3(x+k+1,Y+4.4-sin((k+1)*PI/18)*0.7,z)
				s.tube(a,b,0.02,0.02,5,Shaper.METAL,DARK)
				string.append(a)
				var tip := (a+b)/2-Vector3.UP*0.53
				s.quad(a,b,tip,tip,Vector3.BACK,Shaper.CLOTH,Color(CANDY[k%7]))
	bulbs(self,string,0.19,["fff0b8","ff8a91","86eae6"])
	s.solid_box(-15,Y,-19,-12,Y+1,-17,Shaper.PAINT,TEAL)
	s.lathe(Vector3(-13.5,Y+1,-18),[[0.38,0],[0.38,1.1],[0,1.2]],16,Shaper.GLOSS,BLUE)
	for x: float in [-15,-12]:
		s.tube(Vector3(x,Y,-18),Vector3(x,Y+3,-18),0.07,0.07,8,Shaper.METAL,GOLD)
	s.lathe(Vector3(-13.5,Y+3,-18),[[2.45,0],[0,1.05]],8,Shaper.CLOTH,RED)
	word("免费饮水",Vector3(-13.5,Y+0.67,-16.98),0.3)
	preload("res://脚本/人生互动.gd").make(self,Vector3(-13.5,Y,-17),Vector3(3,1.5,0.6),"接水喝",func() -> void:
		if park.player.life.data.enabled: park.player.life.change(2,15)
		park.travel.notice.emit("喝了杯凉水"))
	done(s,"云台回廊")
	for i in XS.size():
		var game := Attraction.new(i)
		game.park = park
		add_child(game)
		game.position = Vector3(XS[i],Y,-39)
		game.build()
		games.append(game)
		park.rides.append(game)
		var light := OmniLight3D.new()
		light.position = Vector3(0,5,6)
		light.omni_range = 17
		light.light_color = Color(["84caff","ffab88","84ffed"][i])
		light.light_energy = 3
		light.distance_fade_enabled = true
		light.distance_fade_begin = 85
		game.add_child(light)
		park._lamps.append(light)
	add_child(visitors)
	visitors.setup(self)
