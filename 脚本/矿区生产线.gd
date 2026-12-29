extends RefCounted
## 原成品库侧门接生产区，旧院内的石料场和煤场沿用原硬地。
const Yard := preload("res://脚本/矿产品场.gd")
const Book := preload("res://脚本/矿区班组账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Scenery := preload("res://脚本/矿区场景.gd")
const FRAME := Color("374951")
const SILVER := Color("a6b3b4")
const WHITE := Color("deded0")
const GOLD := Color("edaa37")
const RED := Color("ac4932")
const BLUE := Color("356477")
const NAMES := {"B1":"西场筛分","B2":"配煤装箱","B3":"井组","B4":"选矿线","B5":"山腰选矿","B6":"钻探台","B7":"灌装线"}
var center := Vector3.ZERO
var half := Vector2.ZERO
var racks := []
var labels := []
var spots := []
var arms := []
var links := []
var phase := 0.0

func foundation(u,s: Shaper,start: float) -> void:
	var sign_x := -1 if u.code=="B4" else 1
	half = Vector2(20,60) if u.code=="B4" else Vector2(28,72)
	if u.code=="B5": half = Vector2(14,16)
	center = Vector3(sign_x*(80+half.x),0,-6 if u.code=="B5" else 0)
	var lo := 0.0
	var hi := 0.0
	# 远郊同一烘焙地形，含场地四角和边界。
	for x in range(-int(half.x),int(half.x)+1,4):
		for z in range(-int(half.y),int(half.y)+1,4):
			var y: float = u._sample(center+Vector3(x,0,z))-u.position.y
			hi = maxf(hi,y+.14)
			lo = minf(lo,y-.35)
	center.y = hi
	var city = u.get_parent()
	var lot: Transform3D = u.transform.translated_local(center)
	var area := PackedVector2Array()
	for p in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var q := lot*Vector3(p.x*half.x,0,p.y*half.y)
		area.append(Vector2(q.x,q.z))
	city.clear_props(area)
	city.cleared.append([lot,half,[],lot.affine_inverse()])
	var w := half.x
	var h := half.y
	s.at(center.x,hi,center.z)
	if u.code=="B5":
		# 跨沟桁架，桥墩逐根落到斜坡。
		for z in [-15,-5,5,15]:
			var previous := 0.0
			for x in range(-12,13,6):
				var bottom: float = u._sample(center+Vector3(x,0,z))-u.position.y-hi-.35
				s.solid_box(x-.64,bottom,z-.64,x+.64,-.2,z+.64,Shaper.CONCRETE,SILVER)
				if x>-12:
					for y in range(1,int(-maxf(previous,bottom))-4,5):
						for d in [-1,1]:
							var a := Vector3(x-3+d*3,-y,z)
							s.tube(a,a+Vector3(-6*d,-5,0),.16,.16,6,Shaper.METAL,RED)
				previous = bottom
			s.box(-w,-1.22,z-.39,w,-.2,z+.39,Shaper.METAL,FRAME)
	else:
		s.solid_box(-w,lo-hi,-h,w,-.21,h,Shaper.CONCRETE,Color("887f72"))
		for z in range(-int(h)+3,int(h),6):
			for d in [-1,1]:
				var x: float = d*w
				s.box(x-.15,lo-hi,z-.31,x+.15,-.2,z+.31,Shaper.CONCRETE,SILVER)
		for y in range(1,int(hi-lo),2):
			s.box(-w-.06,-y-.14,-h-.06,w+.06,-y,h+.06,Shaper.SLAB,FRAME)
	s.solid_box(-w,-.26,-h,w,0,h,Shaper.INDUSTRIAL_ASPHALT,Color("727779"))
	for d in [-1,1]:
		Yard._rail(s,Vector3(-w,0,d*(h-.1)),Vector3(w,0,d*(h-.1)))
		var x: float = d*(w-.1)
		if d==sign_x: Yard._rail(s,Vector3(x,0,-h),Vector3(x,0,h))
		else:
			Yard._rail(s,Vector3(x,0,-h),Vector3(x,0,-center.z-4))
			Yard._rail(s,Vector3(x,0,4-center.z),Vector3(x,0,h))
	# 贯通四排设备的纵向主路，进场匝道在中间汇入。
	var lane := (5-w)*sign_x
	if u.code!="B5":
		for x in [lane-3.5,lane+3.5]:
			s.box(x,.005,-h,x+.13,.016,h,Shaper.PAINT,GOLD)
		for z in range(-int(h),int(h),6):
			s.box(lane,.005,z,lane+.16,.015,z+3,Shaper.PAINT,WHITE)
	s.pop()
	var length := Vector2(16,hi-start).length()
	s.push(Transform3D(Basis(Vector3.BACK,sign_x*atan2(hi-start,16)),Vector3(sign_x*72,(hi+start)/2,0)))
	s.solid_box(-length/2,-.36,-4,length/2,0,4,Shaper.SLAB,SILVER)
	for z in [-3.9,3.9]:
		Yard._rail(s,Vector3(-length/2,0,z),Vector3(length/2,0,z))
		s.box(-length/2,.005,z-.12,length/2,.02,z+.12,Shaper.PAINT,GOLD)
	s.pop()
	for x in [68,76]:
		var low: float = u._sample(Vector3(x*sign_x,0,0))-u.position.y-.3
		var high := lerpf(start,hi,(x-64)/16.0)-.16
		if high>low: s.solid_box(x*sign_x-.5,low,-3.6,x*sign_x+.5,high,3.6,Shaper.CONCRETE,SILVER)
	u._word("← 生产区" if sign_x<0 else "生产区 →",Vector3(62*sign_x,start+1.48,4.2),.32,GOLD).outline_size = 6

func build(c) -> void:
	var u = c.unit
	var code: String = c.code
	var s := Shaper.quick(8603)
	var compact := code in ["B1","B2","B5"]
	if code=="B1": center = Vector3(-28,.08,34)
	# 后墙与燃料班长 (37,-15) 留出人行净距。
	if code=="B2": center = Vector3(22,.12,-4)
	if compact:
		s.at(center.x,center.y,center.z)
		_sorting(s,code)
		s.pop()
	for i in 4:
		var p := center
		if compact:
			p += Vector3((i-1.5)*5.2,0,6.2)
		else:
			var row := center+Vector3(-4 if code=="B4" else 4,0,(i-1.5)*half.y*.5)
			s.at(row.x,row.y,row.z)
			match code:
				"B3": _wells(s,u,row,i)
				"B4": _crusher(s,u,row,i)
				"B6": _rig(s,i)
				"B7": _water(s,i)
			for side in [-1,1]:
				var w := 14.0 if code=="B4" else 21.0
				s.box(-w,.005,side*11.5,w,.016,side*11.5+.13,Shaper.PAINT,GOLD)
			s.pop()
			p = row+Vector3(10 if code=="B4" else -17,0,8.5)
		_counter(c,s,p,i)
	if not compact:
		s.at(center.x,center.y,center.z)
		_gallery(s,code)
		s.pop()
	u._done(s,"生产区 · "+NAMES[code])

func _counter(c,s: Shaper,p: Vector3,i: int) -> void:
	var u = c.unit
	var title: String = Yard.GOODS[c.code][i]
	s.at(p.x,p.y,p.z)
	s.solid_box(-1.85,0,-.84,1.85,.8,.69,Shaper.INDUSTRIAL_PANEL,BLUE)
	for x in [-1.78,1.78]: s.solid_box(x-.05,.8,-.76,x+.05,2.86,-.63,Shaper.METAL,FRAME)
	s.box(-1.96,2.72,-1,1.96,2.86,1.06,Shaper.CORRUGATED,BLUE)
	s.box(-1.85,2.05,-.7,1.85,2.72,-.56,Shaper.PAINT,FRAME)
	s.box(-1.85,.68,.69,1.85,.8,.71,Shaper.PAINT,GOLD)
	s.pop()
	u._word("%02d  %s · %s"%[i+1,NAMES[c.code],title],p+Vector3(0,2.38,-.53),.215,WHITE)
	labels.append(u._word("",p+Vector3(0,.45,.72),.17,WHITE))
	var rack := []
	for j in Book.EXTRA:
		var m := Carry.carton(title)
		m.position = p+Vector3((j%3-1)*.66,.8+floori(j/3.0)*.34,.24)
		u.add_child(m)
		rack.append(m)
	racks.append(rack)
	spots.append(Carry.handle(u,p+Vector3(0,.8,.22),Vector3(3,1,1.13),c.goods_words.bind(i,true),c.take_goods.bind(i,true)))
	if c.code not in ["B1","B2"]:
		var light := Scenery.flood(u,p+Vector3(0,2.64,.87),p+Vector3(0,.1,1.7),Color("ffebc7"),9,2.5)
		light.shadow_enabled = false
		u._mine_lamps.append(light)

func refresh(r: Dictionary,reserved: int) -> void:
	var shipped: Array = r.get("line",[0,0,0,0])
	for i in racks.size():
		var left: int = Book.EXTRA-shipped[i]-(Book.PACK if reserved==i else 0)
		for j in Book.EXTRA: racks[i][j].visible = j<left
		labels[i].text = "整组领取   ·   余 %d 箱"%left

func tick(dt: float) -> void:
	if arms.is_empty(): return
	phase = fmod(phase+dt*1.18,TAU)
	for i in arms.size():
		var m: Node3D = arms[i]
		m.rotation.z = sin(phase+i*1.7)*.24
		# 连杆顶端随游梁转动，底端约束在井口和曲柄盘上。
		for j in 3:
			var end := Vector3(4.23,-.85,0) if j==0 else Vector3(-3.55,0,.9 if j==1 else -.9)
			var base := Vector3(4.2,-3.35,0) if j==0 else Vector3(-3.6,-4.3,end.z)+Vector3(cos(phase+i*1.7),-sin(phase+i*1.7),0)*.84
			var v := m.basis*end-base
			links[i][j].transform = Transform3D(Basis(Vector3.BACK,atan2(-v.x,v.y))*Basis.from_scale(Vector3(1,v.length(),1)),m.position+base)

static func _tank(s: Shaper,x: float,z: float,r: float,h: float,paint: Color) -> void:
	s.at(x,0,z)
	s.col(-r*.88,0,-r*.88,r*.88,h,r*.88)
	s.tube(Vector3.ZERO,Vector3.UP*h,r,r,24,Shaper.SATIN_STEEL,WHITE,true)
	s.tube(Vector3.UP*h,Vector3.UP*(h+.55),r+.06,.28,24,Shaper.METAL,SILVER,true)
	for y in [.1,h*.72,h-.32]:
		s.tube(Vector3.UP*y,Vector3.UP*(y+.28),r+.035,r+.035,24,Shaper.PAINT,paint)
	for j in 12:
		var a := Vector3(cos(j*PI/6)*r,h,sin(j*PI/6)*r)
		s.tube(a,a+Vector3.UP,.043,.043,6,Shaper.METAL,FRAME)
	s.tube(Vector3.UP*(h+.9),Vector3.UP*h+Vector3.UP,r+.02,r+.02,24,Shaper.PAINT,GOLD)
	for xx in [-.31,.31]:
		s.box(xx-.04,0,r,xx+.04,h+1,r+.12,Shaper.METAL,FRAME)
	for j in floori(h*2): s.box(-.32,.35+j*.5,r+.03,.32,.41+j*.5,r+.12,Shaper.METAL,FRAME)
	s.pop()

static func _shed(s: Shaper,x: float,z: float,width: float,h: float,paint: Color) -> void:
	s.at(x,0,z)
	var w := width*.5
	s.solid_box(-w,0,-4,w,h,4,Shaper.CORRUGATED,paint)
	s.box(-w-.35,h,-4.3,w+.35,h+.25,4.4,Shaper.METAL,WHITE)
	for i in 6:
		var a := -w+.24+i*width/6
		s.box(a,h-1.7,4,a+width/6-.48,h-.48,4.07,Shaper.GLOSS,FRAME)
	for d in [-1,1]:
		var a: float = w*d*.48
		s.box(a-1.6,0,4,a+1.6,3.25,4.06,Shaper.CORRUGATED,SILVER)
		s.box(a-1.8,3.24,4,a+1.8,3.42,5.2,Shaper.PAINT,GOLD)
		s.tube(Vector3(a,h,0),Vector3(a,h+1.4,0),.6,.6,10,Shaper.METAL,FRAME,true)
	s.pop()

static func _tower(s: Shaper,x: float,z: float,levels: int,paint: Color) -> void:
	s.at(x,0,z)
	var h := levels*3.5
	for side in 4:
		s.at(0,0,0,side*PI/2)
		s.solid_box(-2.66,0,2.34,-2.34,h,2.66,Shaper.METAL,FRAME)
		for k in levels:
			var y := k*3.5
			for d in [-1,1]:
				s.tube(Vector3(d*2.5,y,2.5),Vector3(-d*2.5,y+3.5,2.5),.094,.094,6,Shaper.PAINT,paint if k%2==0 else WHITE)
			s.box(-2.5,y,2.39,2.5,y+.17,2.61,Shaper.METAL,FRAME)
		s.pop()
	s.box(-3,h-2.85,-3,3,h,3,Shaper.CORRUGATED,paint)
	s.box(-3.3,h,-3.3,3.3,h+.26,3.3,Shaper.PAINT,GOLD)
	s.box(-2.65,h-2,3,2.65,h-.52,3.03,Shaper.GLOSS,FRAME)
	s.tube(Vector3.ZERO,Vector3.UP*(h-2),.42,.42,12,Shaper.METAL,SILVER)
	s.solid_box(-1,0,-1,1,1.24,1,Shaper.PAINT,paint)
	s.pop()

static func _belt(s: Shaper,a: Vector3,b: Vector3) -> void:
	var span := a.distance_to(b)
	s.push(Transform3D(Basis.looking_at(b-a,Vector3.UP),(a+b)/2))
	s.box(-1,-.37,-span/2,1,0,span/2,Shaper.METAL,FRAME)
	for d in [-1,1]:
		s.box(d-.08,.87,-span/2,d+.08,1,span/2,Shaper.PAINT,GOLD)
		for k in ceili(span/2):
			var z := -span/2+k*2
			s.box(d-.06,-.2,z,d+.06,.95,z+.1,Shaper.METAL,SILVER)
	s.pop()

static func _sorting(s: Shaper,code: String) -> void:
	var tint := BLUE if code=="B2" else RED
	for i in 4:
		var x := (i-1.5)*5.2
		_tank(s,x,0,2.24,10.5+i%2,tint)
		s.box(x-.9,0,1.98,x+.9,2.55,2.76,Shaper.INDUSTRIAL_PANEL,FRAME)
		s.box(x-.71,1.52,2.76,x+.71,1.9,2.81,Shaper.PAINT,GOLD)
	_tower(s,-7.8,-7,5,tint)
	_shed(s,4,-7,13,6,BLUE)
	_belt(s,Vector3(-7.8,15,-7),Vector3(7.8,12.6,0))
	_belt(s,Vector3(-9,12.5,0),Vector3(9,12.5,0))

func _wells(s: Shaper,u,row: Vector3,i: int) -> void:
	for x in [-16,-3,10]:
		s.at(x,0,-3)
		s.solid_box(-5,0,-1.87,5,.62,1.87,Shaper.CONCRETE,SILVER)
		for z in [-1,1]:
			for d in [-1,1]:
				s.tube(Vector3(d*2,.5,z),Vector3(0,6.3,z*.5),.22,.22,8,Shaper.PAINT,BLUE)
		s.solid_box(-4.3,.62,-1.2,-2.7,2.4,1.2,Shaper.PAINT,RED)
		s.tube(Vector3(-3.6,2,-1.33),Vector3(-3.6,2,1.33),1.05,1.05,16,Shaper.METAL,FRAME,true)
		s.tube(Vector3(4.2,.62,0),Vector3(4.2,3.9,0),.19,.19,10,Shaper.METAL,SILVER,true)
		s.col(-1,.62,-1,1,6.2,1)
		s.pop()
		var arm := Shaper.quick()
		arm.box(-4.1,-.25,-.47,4.37,.25,.47,Shaper.PAINT,BLUE)
		arm.box(3.7,-1.25,-.55,4.65,.68,.55,Shaper.PAINT,RED)
		arm.tube(Vector3(-3.55,0,-1),Vector3(-3.55,0,1),.15,.15,10,Shaper.METAL,FRAME,true)
		var rods := []
		for j in 3:
			var rod := Shaper.quick()
			rod.tube(Vector3.ZERO,Vector3.UP,.1,.1,8,Shaper.PAINT,FRAME if j==0 else GOLD,true)
			rods.append(u._done(rod,"井组连杆",285))
		links.append(rods)
		var m = u._done(arm,"井组游梁",285)
		m.position = row+Vector3(x,6.3,-3)
		arms.append(m)
	_tank(s,19,-4,3.1,8+i%2*2,RED)
	_shed(s,5,6,14,5.8,BLUE)
	s.tube(Vector3(-17,.77,.4),Vector3(19,.77,.4),.22,.22,12,Shaper.METAL,RED,true)
	s.col(-17,0,.18,19,1,.62)

static func _crusher(s: Shaper,u,row: Vector3,i: int) -> void:
	_tower(s,10,-5,5+i%2,RED)
	_shed(s,-9,-5,11,7,BLUE)
	_belt(s,Vector3(-6,7,-5),Vector3(10,15,-5))
	_belt(s,Vector3(10,14,-5),Vector3(-5,6,5))
	var heap := MeshInstance3D.new()
	var tone := Color(Yard.COLORS.B4[i])
	heap.mesh = Scenery.mineral_heap(Vector2(9,5.4),5.6,441+i,tone.darkened(.25),tone.lightened(.14),32)
	heap.position = row+Vector3(-5,0,5)
	u.add_child(heap)
	s.col(-13,0,1,3,2,9)
	s.col(-10,2,3,0,4,7)

static func _rig(s: Shaper,i: int) -> void:
	_tower(s,-12,-3,7+i%2,RED)
	_tower(s,4,-3,5,BLUE)
	_shed(s,16,-4,10,6,BLUE)
	for x in [-5,9]:
		s.solid_box(x-4,0,4,x+4,1.75,8,Shaper.CORRUGATED,FRAME)
		for j in 9:
			s.tube(Vector3(x-4.5,2,4.25+.42*j),Vector3(x+4.5,2,4.25+.42*j),.2,.2,9,Shaper.METAL,SILVER,true)
	for j in [-1,1]:
		s.tube(Vector3(-12,23,-3),Vector3(-12+j*8,0,-9),.055,.055,6,Shaper.METAL,FRAME)

static func _water(s: Shaper,i: int) -> void:
	for x in [-17,-9,-1]:
		_tank(s,x,-5,3.5,9.5+i%2*2,Color("388d96"))
		s.tube(Vector3(x,2,-2),Vector3(x,2,0),.22,.22,12,Shaper.SATIN_STEEL,SILVER,true)
	s.tube(Vector3(-17,2,0),Vector3(14,2,0),.22,.22,12,Shaper.SATIN_STEEL,BLUE,true)
	s.col(-17,0,-.22,14,2.22,.22)
	_shed(s,13,-4,18,8,Color("408294"))
	for j in 6:
		var x := -7+j*4
		s.solid_box(x-1.42,0,4,x+1.42,.32,7,Shaper.VENEER,FRAME)
		s.solid_box(x-1.32,.32,4.1,x+1.32,2.2,6.9,Shaper.INDUSTRIAL_POLYMER,Color("549eb4"))
		for d in [-1,1]: s.box(x+d-.06,.33,4,x+d+.06,2.22,7,Shaper.PAINT,WHITE)

func _gallery(s: Shaper,code: String) -> void:
	# 外缘架空管廊；支柱和横担避开内侧通行干道、取件台。
	var d := -1 if code=="B4" else 1
	var x := (half.x-1.1)*d
	var length := half.y-3
	var paint := Color("4b9a98") if code=="B7" else RED
	for z in range(-int(length),int(length)+1,6):
		s.solid_box(x-.14,0,z-.14,x+.14,5.7,z+.14,Shaper.METAL,FRAME)
		s.box(x-.94,5.69,z-.15,x+.94,5.93,z+.15,Shaper.METAL,FRAME)
		for k in [-1,1]:
			s.tube(Vector3(x,4.45,z),Vector3(x+k*.82,5.7,z),.08,.08,6,Shaper.METAL,FRAME)
	for j in 3:
		var a := Vector3(x+(j-1)*.59,6.14,-length)
		s.tube(a,a+Vector3.BACK*length*2,.21,.21,12,Shaper.METAL,paint if j==1 else SILVER,true)
	for i in 4:
		var z := (i-1.5)*half.y*.5-4
		var p := Vector3(x,6.14,z)
		s.tube(p,p-Vector3.RIGHT*d*5,.23,.23,12,Shaper.METAL,paint,true)
		if code=="B6":
			s.tube(p-Vector3.RIGHT*d*5,p-Vector3.RIGHT*d*5-Vector3.UP*1.2,.23,.23,12,Shaper.METAL,paint,true)
		var mast := Vector3(d*(8-half.x),0,z-6)
		s.solid_box(mast.x-.1,0,mast.z-.1,mast.x+.1,8,mast.z+.1,Shaper.METAL,FRAME)
		s.box(mast.x-1.4,7.9,mast.z-.2,mast.x+1.4,8.1,mast.z+.2,Shaper.METAL,FRAME)
		for k in [-1,1]:
			var a: float = mast.x+k*.86
			s.box(a-.39,7.54,mast.z-.2,a+.39,7.92,mast.z+.23,Shaper.GLOW,WHITE)
