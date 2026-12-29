extends RefCounted
## 场内分仓，交班按箱记账，不折算干线大宗货。
const Book := preload("res://脚本/矿区班组账.gd")
const Scenery := preload("res://脚本/矿区场景.gd")
const Carry := preload("res://脚本/搬货.gd")
const GOODS := {
	"B1":["机制砂","碎石","石粉","道砟"],
	"B2":["洗精煤","块煤","末煤","煤矸石"],
	"B3":["原油","凝析油","天然气","液化石油气"],
	"B4":["赤铁矿","磁铁矿","铁精粉","球团矿"],
	"B5":["铜精矿","金精矿","银精矿","锌精矿"],
	"B6":["花岗岩岩心","砂岩岩心","石灰岩岩心","页岩岩心"],
	"B7":["小瓶矿泉水","大桶矿泉水","含气矿泉水","矿泉浴盐"]
}
const COLORS := {
	"B1":["cdaf7e","88857c","ddd6c4","605e59"],
	"B2":["303238","222126","404047","786963"],
	"B3":["bc6738","e9b642","55978b","6080ac"],
	"B4":["a64b32","424448","6e3931","713c32"],
	"B5":["418575","be9445","9ba6ad","576880"],
	"B6":["9a807a","d3ab78","babab1","555357"],
	"B7":["5198ac","3783a3","5eac92","e6d9b3"]
}
const DARK := Color("354449")
const STEEL := Color("899697")
const LIGHT := Color("deddd1")
const YELLOW := Color("f4b445")

static func extend_yard(u,s: Shaper,side: int) -> float:
	var front := 8.0 if u.code=="B5" else 15.0
	var hi := 0.0
	var lo := 0.0
	for x in range(20,65,4):
		for z in range(-23,int(front),3)+[front]:
			var h: float = u._sample(Vector3(side*x,0,z))-u.position.y
			hi = maxf(hi,h+0.12)
			lo = minf(lo,h-0.25)
	var center := Vector3(side*42,hi,(front-23)*0.5)
	var half := Vector2(22,(front+23)*0.5)
	var city = u.get_parent()
	var lot: Transform3D = u.transform.translated_local(center)
	var area := PackedVector2Array()
	for p in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var g := lot*Vector3(p.x*half.x,0,p.y*half.y)
		area.append(Vector2(g.x,g.z))
	city.clear_props(area)
	city.cleared.append([lot,half,[],lot.affine_inverse()])
	s.at(side*42,hi,0)
	s.solid_box(-22,lo-hi,-23,22,-0.22,front,Shaper.PLAIN,Color("81796e"))
	s.solid_box(-22,-0.22,-23,22,0,front,Shaper.SLAB,Color("a8a59c"))
	for x in range(-20,22,4):
		s.box(x,0,-23,x+0.024,0.006,front,Shaper.PLAIN,STEEL)
		s.box(x-0.25,lo-hi,front-0.1,x+0.25,-0.2,front+0.12,Shaper.SLAB,STEEL)
	for z in range(-20,int(front),4):
		s.box(-22,0,z,22,0.007,z+0.025,Shaper.PLAIN,STEEL)
	for z in [0.6,5.6]:
		s.box(-21,0.01,z,21,0.016,z+0.11,Shaper.PAINT,YELLOW)
	for x in range(-20,21,4):
		s.box(x,0.01,3,x+1.8,0.016,3.13,Shaper.PAINT,LIGHT)
	_rail(s,Vector3(-22,0,-22.9),Vector3(22,0,-22.9))
	for d in [-1,1]:
		if d==side:
			_rail(s,Vector3(d*21.9,0,-23),Vector3(d*21.9,0,-4))
			_rail(s,Vector3(d*21.9,0,4),Vector3(d*21.9,0,front))
			continue
		_rail(s,Vector3(d*21.9,0,-23),Vector3(d*21.9,0,-2))
		_rail(s,Vector3(d*21.9,0,2),Vector3(d*21.9,0,front))
	if hi-lo>2: _rail(s,Vector3(-22,0,front-0.1),Vector3(22,0,front-0.1))
	s.pop()
	var a := Vector3(side*7.4,0,0)
	var b := Vector3(side*20,hi,0)
	var length := a.distance_to(b)
	s.push(Transform3D(Basis(Vector3.BACK,atan2(hi,12.6)*side),(a+b)*0.5))
	s.solid_box(-length/2,-0.27,-1.65,length/2,0,1.65,Shaper.SLAB,STEEL)
	for z in [-1.55,1.55]:
		_rail(s,Vector3(-length/2,0,z),Vector3(length/2,0,z))
	s.pop()
	for x in [11,17]:
		var bottom: float = u._sample(Vector3(x*side,0,0))-u.position.y
		var top: float = hi*(x-7.4)/12.6-0.15
		if bottom<top: s.solid_box(x*side-0.24,bottom-0.25,-1.35,x*side+0.24,top,1.35,Shaper.SLAB,STEEL)
	u._word("成品库  ←" if side<0 else "→  成品库",Vector3(side*6.9,1.2,1.62),0.18,YELLOW)
	return hi

static func _rail(s: Shaper,a: Vector3,b: Vector3) -> void:
	var n := ceili(a.distance_to(b)/2.5)
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		s.tube(p,p+Vector3.UP,0.05,0.05,6,Shaper.METAL,DARK)
	for y in [0.48,1.0]:
		s.tube(a+Vector3.UP*y,b+Vector3.UP*y,0.045,0.045,6,Shaper.PAINT,YELLOW)
	s.col(minf(a.x,b.x)-0.04,0,minf(a.z,b.z)-0.04,maxf(a.x,b.x)+0.04,1,maxf(a.z,b.z)+0.04)

static func build(c) -> void:
	var u = c.unit
	var code: String = c.code
	var s := Shaper.quick(702)
	var center := Vector3(-42 if code=="B4" else 42,c.yard_height,-1)
	var pitch := 10.0
	if code in ["B1","B2"]:
		center = Vector3(38,0.12,40) if code=="B1" else Vector3(32,0.12,51.55)
		pitch = 6.0
	else:
		if code not in ["B4","B5"]:
			s.at(center.x,center.y,10)
			_dispatch(s,code)
			s.pop()
		s.at(center.x,center.y,-16)
		_plant(s,code,u.tint)
		s.pop()
		u._word(str(u.name)+"  /  成品分拨",center+Vector3(0,5.08,0.29),0.55,LIGHT)
	for i in Book.BAYS:
		var p := center+Vector3((i-1.5)*pitch,0,0)
		var tone := Color(COLORS[code][i])
		s.at(p.x,p.y,p.z)
		_bay(s,code,i,tone,pitch)
		if code in ["B1","B2","B4","B5"] or (code=="B7" and i==3):
			var heap := MeshInstance3D.new()
			var depth := 2.85 if code=="B2" else 6.0
			heap.position = p+Vector3(0,0.01,-depth*0.51)
			heap.mesh = Scenery.mineral_heap(Vector2(pitch*0.46,depth*0.48),2.82-i*0.16,320+i,tone.darkened(0.27),tone.lightened(0.24),24)
			u.add_child(heap)
		if pitch>7:
			var lamp := Scenery.flood(u,p+Vector3(0,4.26,0.54),p+Vector3(0,0,1.5),Color("ffe7bc"),8,2.3)
			lamp.shadow_enabled = false
			u._mine_lamps.append(lamp)
		s.pop()
		u._word("0%d   %s"%[i+1,GOODS[code][i]],p+Vector3(0,3.92,0.28),0.39,LIGHT)
		var front := p+Vector3(0,0.8,0.51)
		var rack := []
		var mesh := _parcel(code,i,tone)
		for j in Book.LOTS:
			var m := MeshInstance3D.new()
			m.mesh = mesh
			m.position = front+Vector3((j-0.5)*0.58,0,0)
			m.visibility_range_end = 75
			u.add_child(m)
			rack.append(m)
		c.racks.append(rack)
		c.stock_labels.append(u._word("",front+Vector3(0,-0.18,0.46),0.115,LIGHT))
		c.goods_spots.append(Carry.handle(u,front,Vector3(1.6,0.65,0.89),c.goods_words.bind(i),c.take_goods.bind(i)))
	u._done(s,"分仓料棚与成品加工区")

static func _parcel(code: String,i: int,tone: Color) -> Mesh:
	var s := Shaper.quick(370+i)
	s.box(-0.22,0,-0.17,0.22,0.09,0.17,Shaper.INDUSTRIAL_POLYMER,DARK)
	s.box(-0.21,0.04,0.17,0.21,0.08,0.175,Shaper.PAINT,tone)
	if code=="B6":
		for j in [-1,0,1]:
			s.tube(Vector3(-0.2,0.15,j*0.105),Vector3(0.2,0.15,j*0.105),0.05,0.05,10,Shaper.PLAIN,tone,true)
	elif code=="B3" or (code=="B7" and i!=3):
		var count := 1 if i==1 else 3
		for j in count:
			var a := Vector3((j-(count-1)*0.5)*0.14,0.09,0)
			var r := 0.13 if count==1 else 0.063
			s.tube(a,a+Vector3.UP*0.22,r,r,12,Shaper.GLOSS,tone,true)
			s.tube(a+Vector3.UP*0.22,a+Vector3.UP*0.26,r,r*0.42,12,Shaper.GLOSS,LIGHT,true)
	else:
		for j in 12:
			s.ell(Vector3((j%4-1.5)*0.098,0.11,(floori(j/4.0)-1)*0.1),Vector3(0.065,0.067,0.064),6,4,Shaper.PLAIN,tone,0.23)
	return s.mesh()

static func _bay(s: Shaper,code: String,i: int,tone: Color,pitch: float) -> void:
	var w := pitch/2-0.08
	# 煤场南墙与汽机房之间只有约 6.6 米，采用浅仓，前沿另留人行道。
	var depth := 2.85 if code=="B2" else 6.0
	s.col(-w,0,-depth,w,3.45,-0.48)
	s.box(-w,0,-depth,w,4.33,0.16-depth,Shaper.CORRUGATED,STEEL)
	for side in [-1,1]:
		var x: float = (w-0.13)*side
		s.box(x-0.11,0,-depth,x+0.11,4.35,0.12,Shaper.SLAB,Color("aca99e"))
		s.box(x-0.13,0,0.12,x+0.13,1.1,0.15,Shaper.PAINT,YELLOW)
	s.box(-w,3.52,-0.12,w,4.31,0.24,Shaper.INDUSTRIAL_PAINT,DARK)
	s.box(-w,3.5,0.24,w,3.62,0.26,Shaper.PAINT,tone.lightened(0.25))
	s.box(-w,4.31,-depth-0.22,w,4.45,0.64,Shaper.CORRUGATED,Color("58737a"))
	if pitch>7:
		s.box(-w-0.08,4.45,-1,w+0.08,5.68,0.24,Shaper.PAINT,DARK)
		for k in 3:
			var z := -6.15+k*2.25
			s.box(-w,4.46,z,w,4.52,z+0.12,Shaper.METAL,STEEL)
	if code=="B3" or (code=="B7" and i!=3):
		for j in 5:
			var a := Vector3((j-2)*1.48,0,-1.61)
			s.tube(a,a+Vector3.UP*2.72,0.62,0.62,16,Shaper.GLOSS,tone,true)
			for h in [0.2,1.4,2.55]:
				s.tube(a+Vector3.UP*h,a+Vector3.UP*(h+0.09),0.64,0.64,16,Shaper.METAL,LIGHT)
	elif code=="B6":
		for j in 4:
			s.box(-4,0.67*j,-3.5,4,0.67*j+0.12,-0.9,Shaper.METAL,DARK)
			for k in 16:
				var a := Vector3((k-7.5)*0.48,0.34+0.67*j,-3.4)
				s.tube(a,a+Vector3.BACK*2.6,0.21,0.21,9,Shaper.PLAIN,tone,true)
	else:
		for k in 32:
			s.ell(Vector3(sin(k*3.9)*w*0.76,0.10+0.07*sin(k),-1.38+cos(k)*0.72),Vector3(0.18,0.17,0.21),6,4,Shaper.SOIL,tone.lightened(0.12*(k%3)),0.26)
	s.solid_box(-1.03,0,0.05,1.03,0.8,0.94,Shaper.INDUSTRIAL_PAINT,DARK)
	s.box(-1.06,0.74,0.94,1.06,0.8,0.96,Shaper.PAINT,YELLOW)

static func _plant(s: Shaper,code: String,tint: Color) -> void:
	var paint := tint.darkened(0.18)
	if code in ["B3","B7"]:
		for j in 3:
			var a := Vector3(-16+j*9,0,0)
			var h := 10.0 if code=="B3" else 7.0
			s.col(a.x-3.25,0,-3.25,a.x+3.25,h,3.25)
			s.tube(a,a+Vector3.UP*h,3.8,3.8,32,Shaper.SATIN_STEEL,LIGHT,true)
			s.tube(a+Vector3.UP*h,a+Vector3.UP*(h+0.8),3.88,0.4,32,Shaper.METAL,STEEL,true)
			for y in [0.25,h*0.63,h-0.32]:
				s.tube(a+Vector3.UP*y,a+Vector3.UP*(y+0.3),3.83,3.83,32,Shaper.PAINT,paint)
			for k in 18:
				var v := a+Vector3(cos(k*TAU/18),0,sin(k*TAU/18))*3.76
				s.tube(v+Vector3.UP*h,v+Vector3.UP*(h+0.96),0.047,0.047,5,Shaper.PAINT,YELLOW)
			s.tube(a+Vector3.UP*(h+0.9),a+Vector3.UP*(h+0.99),3.81,3.81,32,Shaper.PAINT,YELLOW)
			s.tube(a+Vector3(0,1,3.7),a+Vector3(0,1,5),0.18,0.18,10,Shaper.METAL,STEEL)
		s.tube(Vector3(-16,1,5),Vector3(14,1,5),0.18,0.18,10,Shaper.PAINT,paint,true)
		s.col(-16,0,4.8,14,1.2,5.2)
	else:
		# 分选塔或钻探井架，四面交叉撑。
		var tower := 19.2 if code=="B6" else 12.8
		s.at(-12,0,0)
		for j in 4:
			s.at(0,0,0,j*PI/2)
			s.solid_box(-3.16,0,2.84,-2.84,tower,3.16,Shaper.METAL,DARK)
			for k in roundi(tower/3.2):
				var y := k*3.2
				for d in [-1,1]: s.tube(Vector3(d*3,y,3),Vector3(-d*3,y+3.2,3),0.095,0.095,6,Shaper.PAINT,paint)
				s.box(-3,y,2.9,3,y+0.14,3.1,Shaper.METAL,STEEL)
			s.pop()
		s.box(-3.5,tower-2.5,-3.5,3.5,tower,3.5,Shaper.CORRUGATED,paint)
		s.box(-3.6,tower,-3.6,3.6,tower+0.24,3.6,Shaper.PAINT,YELLOW)
		s.tube(Vector3(0,1.6,0),Vector3(0,8.8,0),0.62,2.8,12,Shaper.METAL,STEEL,true)
		s.solid_box(-1.4,0,-1.4,1.4,1.65,1.4,Shaper.PAINT,YELLOW)
		s.pop()
		for z in [-1,1]:
			s.tube(Vector3(-9,10.8,z),Vector3(9,5.4,z),0.42,0.42,6,Shaper.PAINT,YELLOW)
			for x in range(-9,9,2):
				s.tube(Vector3(x,10.8-(x+9)*0.3,z),Vector3(x,12.0-(x+9)*0.3,z),0.06,0.06,6,Shaper.METAL,DARK)
			s.tube(Vector3(-9,12,z),Vector3(9,6.6,z),0.055,0.055,6,Shaper.METAL,DARK)
		s.push(Transform3D(Basis(Vector3.BACK,-atan(0.3)),Vector3(0,8.1,0)))
		s.box(-9.4,-0.2,-1,9.4,0.12,1,Shaper.METAL,DARK)
		s.pop()
		for x in [-3,4]: s.solid_box(x-0.2,0,-1,x+0.2,8.1-0.3*x,1,Shaper.METAL,STEEL)
	s.solid_box(8,0,-5,20,6,4.4,Shaper.CORRUGATED,paint)
	s.box(7.65,6,-5.4,20.35,6.29,4.8,Shaper.METAL,LIGHT)
	for j in 8:
		var x := 8.35+1.45*j
		s.box(x,4.36,4.4,x+1.24,5.61,4.46,Shaper.GLOSS,DARK)
	for x in [11,17]:
		s.box(x-2,0,4.4,x+2,3.9,4.47,Shaper.CORRUGATED,STEEL)
		s.box(x-2.25,3.9,4.4,x+2.25,4.04,5.4,Shaper.PAINT,YELLOW)
		s.tube(Vector3(x,6.28,0),Vector3(x,7.5,0),0.68,0.68,12,Shaper.METAL,STEEL,true)

# 每条装运线留出环行空间；封装托盘和货柜在黄色通道外。
static func _dispatch(s: Shaper,code: String) -> void:
	for i in 4:
		var x := (i-1.5)*10.0
		var tone := Color(COLORS[code][i])
		s.at(x,0,0)
		for d in [-1,1]:
			s.box(d*4.1,0.01,-2.9,d*4.1+0.1,0.02,3,Shaper.PAINT,LIGHT)
		s.box(-4.1,0.01,3,4.2,0.02,3.1,Shaper.PAINT,LIGHT)
		if i%2==0:
			s.solid_box(-3,0,-1.2,3,2.52,1.2,Shaper.CORRUGATED,tone)
			for z in [-1.21,1.21]:
				for y in [0,2.4]: s.box(-3.05,y,z-0.045,3.05,y+0.13,z+0.045,Shaper.METAL,DARK)
				s.box(-2.56,1.6,z-0.02,-1.61,2.04,z+0.02,Shaper.PAINT,LIGHT)
			for d in [-1,1]:
				for z in [-1.12,-0.35,0.35,1.12]:
					var a := Vector3(d*3.03,0,z)
					s.tube(a,a+Vector3.UP*2.52,0.055,0.055,6,Shaper.METAL,STEEL)
		else:
			for j in 3:
				s.at((j-1)*1.95,0,sin(j)*0.5)
				s.solid_box(-0.79,0,-0.75,0.79,0.18,0.75,Shaper.VENEER,Color("ac895b"))
				s.solid_box(-0.74,0.18,-0.7,0.74,1.44,0.7,Shaper.INDUSTRIAL_POLYMER,tone.lightened(0.18))
				for d in [-0.43,0.43]:
					s.box(d-0.039,0.15,-0.712,d+0.039,1.46,0.712,Shaper.PAINT,LIGHT)
				s.pop()
		s.pop()
