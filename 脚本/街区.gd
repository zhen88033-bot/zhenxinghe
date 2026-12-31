extends RefCounted
## 地块、楼体分开建模。地块用于裙楼，楼体轮廓用于塔楼。
const Data := preload("res://脚本/街区数据.gd")
const Park := preload("res://脚本/游乐园.gd")
const Police := preload("res://脚本/派出所.gd")
const Firehouse := preload("res://脚本/消防站.gd")
const Sanitation := preload("res://脚本/环卫.gd")
const Shop := preload("res://脚本/便民店.gd")
const Theatre := preload("res://脚本/剧场.gd")
const Plant := preload("res://脚本/厂子.gd")
const Crafts := preload("res://脚本/手作坊.gd")
const Depot := preload("res://脚本/物流园.gd")
const Post := preload("res://脚本/快递站.gd")
const Quarry := preload("res://脚本/石料场.gd")
const Coal := preload("res://脚本/煤场.gd")
const Gravel := preload("res://脚本/石子料场.gd")
const Works := preload("res://脚本/公用园.gd")
const Site := preload("res://脚本/房建.gd")
const Power := preload("res://脚本/热电厂.gd")
const Grid := preload("res://脚本/供电所.gd")
const Waterworks := preload("res://脚本/自来水厂.gd")
const Pit := preload("res://脚本/矿坑地形.gd")
const DEST := {
	"枕川物流园": Vector2(-376.5,416.2), "枕星驿站": Vector2(-176.1,69.2),
	"星河乐园": Vector2(-56,-3), "星华派出所": Vector2(163,381), "星华消防救援站": Vector2(270,76), "振远广场": Vector2(15,306), "维月里购物中心": Vector2(152,476),
	"海阔广场": Vector2(110,675), "百族商场": Vector2(-110,870),
	"望山西路地下通道": Vector2(-160,927), "大昙寺广场": Vector2(-1150,2518),
	"月下老街": Vector2(-1290,2530), "万汇广场": Vector2(5600,-1629),
	"朔原博物院": Vector2(8134,-2308), "红霞": Vector2(8238,-2330),
	"枕川站南广场": Vector2(-170,-961), "东站南广场": Vector2(8250,-3040),
	"月城公园": Vector2(-229,1360), "大墨河骑行道": Vector2(362,9874),
	"苍岚山观景台": Vector2(-2500,-9000)
}
## 商圈里按地块盖的商场：名字 -> [地块, 正门在第几条边]。门洞、内景都照它；挑门前没有马路的边，雨棚和挡车桩伸出去六米多
const MALLS := {"振远广场":[971980269,6],"维月里购物中心":[971980270,7],"海阔广场":[691550111,1],"百族商场":[971983765,0],"万汇广场":[761169400,8]}
const HALL := Vector2(118,56)   ## 内景的宽深，五块地都装得下
const Green := preload("res://脚本/公园.gd")
const Trees := preload("res://脚本/树木.gd")
const GLASS := Color("385968")
const IVORY := Color("e1d9c9")
const GOLD := Color("f6cc83")
const RED := Color("9d3c32")
var city: City
var s: Shaper
var group: Node3D
var near := preload("res://脚本/市区近景.gd").new()

func build(parent: City) -> void:
	city = parent
	_square()
	_begin("望山商圈",0,0)
	# 以地块外扩一栋楼的半宽，保留周边街坊和行道树。
	var plots := []
	for id in Data.PLOTS:
		if id in [761169400,761169401] or id in range(1481064460,1481064470): continue
		plots.append_array(Geometry2D.offset_polygon(PackedVector2Array(Data.PLOTS[id]),32))
	city.clear_site(Transform3D.IDENTITY,Vector2(440,1050),plots)
	_block(971980269,0,31,Color("bc9a75"),"振远广场",6)
	_block(971980270,0,27,Color("dcd0bc"),"维月里购物中心",7)
	_block(691550111,0,26,Color("b59473"),"海阔广场",1)
	_block(971983765,0,23,Color("a86851"),"百族商场",0)
	for row in [[971992229,35],[971992230,56],[972266661,68],[1481064474,85],[1481064475,61],[1481064476,50]]:
		_block(row[0],0,row[1],GLASS)
	for i in 10:
		_block(1481064460+i,26 if i<5 else (27 if i in [7,8] else 31),[118,106,83,94,36,132,132,36,43,128][i],GLASS if i!=8 else Color("817471"))
	_crossing()
	_finish()
	city.clear_site(city.station.transform,Police.HALF+Vector2(1,1.6))
	city.station.build()
	city.clear_site(city.sanitation.transform,Sanitation.HALF+Vector2(1,3))
	city.clear_site(Theatre.SITE,Theatre.HALF+Vector2(1.5,2))
	city.clear_site(Transform3D(Basis.IDENTITY,Pit.SITE+Vector3(0,0,10)),Vector2(100,76))
	city.clear_site(Works.SITE,Vector2(118,150),Works.lot())
	city.clear_site(Site.SITE,Vector2(94,120),[PackedVector2Array(Site.LOT)])
	for u in city.units:
		if u.has_method("align_market"): u.align_market()
	for u in city.units: u.build()
	var court := city.get_node_or_null("星华法院·公开庭审")
	if court:
		city.clear_site(court.transform,Vector2(5.2,5.2))
		court.build()
	city.works.build()
	city.clear_site(Coal.SITE,Coal.HALF+Vector2(1,1))
	city.clear_site(Coal.SITE*Transform3D(Basis.IDENTITY,Vector3(0,0,-64)),Vector2(57,5))   # 铁路边的矮墙，抓斗吊的轨道要过
	city.coal.build()
	city.gravel.build()
	_old_town()
	_east()
	_station(false)
	_station(true)
	_park()
	_river()
	_mountain()

## 正门的位置：边的正中，+Z 朝外。第二个是那条边多长
static func gate(title: String) -> Array:
	var p := PackedVector2Array(Data.PLOTS[MALLS[title][0]])
	var a := p[MALLS[title][1]]
	var b := p[(MALLS[title][1]+1)%p.size()]
	var m := (a+b)/2
	var n := (b-a).orthogonal().normalized()
	if Geometry2D.is_point_in_polygon(m+n*0.1,p): n = -n
	return [Transform3D(Basis(Vector3.UP,atan2(n.x,n.y)),Vector3(m.x,0,m.y)),a.distance_to(b)]

func _clear(x: float,z: float,w: float,d: float,yaw := 0.0) -> void:
	city.clear_site(Transform3D(Basis(Vector3.UP,yaw),Vector3(x,0,z)),Vector2(w,d))

static func place_square(city: City) -> void:
	var plaza := city.get_node("地标/星华广场") as Node3D
	var target := Transform3D(Basis(Vector3.UP,0.36),Vector3(-71,0,170))
	var shift := target * plaza.transform.affine_inverse()
	for n in city.get_children():
		if n.name=="进城的地方" or n.name.begins_with("广场"):
			n.transform = shift * n.transform
			if n is DriveVehicle: n.position += target.basis*Vector3(24,0,0)  # 车队停到中轴东边，不压玻璃采光带
	plaza.transform = target
	# 烘焙的旧广场只留位置，模样由 脚本/新华广场.gd 照实景重搭
	(plaza as MeshInstance3D).mesh = null
	for n in plaza.get_children(): n.free()
	(city.get_node("进城的地方") as Node3D).transform = target.translated_local(Vector3(0,0.25,35))
	var lot := Transform2D(-Park.SITE.basis.get_euler().y,Vector2(Park.SITE.origin.x,Park.SITE.origin.z)).affine_inverse()
	# 占着广场的写字楼和它的车场不再摆。要赶在 小区.gd 按序号记下这些地方之前
	city.places = city.places.filter(func(p: Dictionary) -> bool:
		var q := target.affine_inverse()*Vector3(p.x,0,p.z)
		if Geometry2D.is_point_in_polygon(lot*Vector2(q.x,q.z),PackedVector2Array(Park.LOT)): return false   # 广场北面的写字楼让给游乐园
		return absf(q.x-5)>95 or absf(q.z-9)>141)
	var real := preload("res://脚本/新华广场.gd").new()  # 先占个位置，商铺和地铁要接它；_square 里才搭
	real.transform = target
	city.add_child(real)
	city.park = Park.new()
	city.park.transform = target*Park.SITE
	city.add_child(city.park)
	Police.carve(city.places)
	Police.carve(city.places,Theatre.SITE,Theatre.HALF+Vector2(1,0.5))
	city.schools = preload("res://脚本/新小学.gd").new()
	city.schools.carve(city.places)
	city.add_child(city.schools)
	preload("res://脚本/幼儿园.gd").open(city)
	for title: String in MALLS:   # 大门、招牌、导览牌由 小区.gd 照别的商场一样搭
		var q := gate(title)
		var at: Transform3D = q[0]
		var h: float = {"振远广场":31.0,"维月里购物中心":27.0,"海阔广场":26.0,"百族商场":23.0,"万汇广场":28.0}[title]
		city.places.append({k="商场",n=title,x=at.origin.x,z=at.origin.z,yaw=0.0,poly=PackedVector2Array(),gx=at.origin.x,gz=at.origin.z,gyaw=at.basis.get_euler().y,w=q[1],h=h,plot=true})
	city.station = Police.new()
	city.add_child(city.station)
	city.places = Coal.carve(city.places)
	city.coal = Coal.new()
	city.add_child(city.coal)
	city.sanitation = Sanitation.new()
	var shop := Shop.new()
	shop.transform = target*Shop.SITE
	city.units = [city.sanitation,shop,Theatre.new(),Quarry.new()] as Array[Node3D]
	city.units.append_array(preload("res://脚本/远郊行业站.gd").settle())
	city.units.append_array(Plant.settle(city.places))
	# C10 使用独立露天高炉和轧钢跨，保留原地块大门。
	for plot in city.places:
		if plot.k=="厂房" and plot.has("gx") and Vector2(plot.gx,plot.gz).distance_to(Vector2(-3707.008,3120.687))<3:
			var mill := preload("res://脚本/冶金厂.gd").new()
			plot.n = String(mill.name)
			mill.transform = Transform3D(Basis(Vector3.UP,plot.gyaw),Vector3(plot.gx,0,plot.gz))
			city.units.append(mill)
			break
	Works.settle(city.places)
	city.units.append_array([Power.new(),Grid.new(),Waterworks.new()])
	for p in city.places:
		if p.k=="厂房" and p.has("gx") and Vector2(p.gx-Site.SITE.origin.x,p.gz-Site.SITE.origin.z).length()<3:
			p.n = "春晖里"
	city.units.append_array([Site.new(),preload("res://脚本/市政道路.gd").new(),preload("res://脚本/装修.gd").new()])
	city.units.append_array(preload("res://脚本/场地维护.gd").settle(city.places))
	city.units.append_array(preload("res://脚本/批零.gd").settle(city.places,gate("振远广场")[0]))
	city.units.append(preload("res://脚本/银行柜台.gd").new())
	city.units.append_array(preload("res://脚本/文体公益.gd").create(city.park.transform,target))
	city.units.append_array(preload("res://脚本/政务与监管.gd").settle(city))
	city.units.append_array(preload("res://脚本/商务外勤.gd").settle(target,gate("振远广场")[0]))
	city.units.append_array(preload("res://脚本/文体公服补位.gd").settle(city,target))
	city.units.append_array(preload("res://脚本/科教公益.gd").settle(city))
	city.works = Works.new()
	city.add_child(city.works)
	city.crafts = Crafts.new()
	city.add_child(city.crafts)
	for u in city.units: city.add_child(u)
	city.gravel = Gravel.new()
	city.gravel.settle(city.units)
	city.add_child(city.gravel)
	city.firehouse = Firehouse.new()
	city.firehouse.transform = Firehouse.SITE
	city.add_child(city.firehouse)
	city.places = Depot.carve(city.places)
	city.depot = Depot.new()
	city.depot.transform = Depot.SITE
	city.add_child(city.depot)
	city.post = Post.new()
	city.post.transform = Post.SITE
	city.add_child(city.post)
	city.get_node("地名/星华广场").position = target.origin+Vector3.UP*20

func _square() -> void:
	# 新华里从广场里挪到西边路对面，给西侧绿地腾出地方；烘焙的位置见 工具/城区规划.gd 的 _square_side
	var frame := Transform3D(Basis(Vector3.UP,0.36),Vector3(-71,0,170))
	city.shift_building(frame*Vector3(-91,0,-14),frame.basis*Vector3(-29,0,0))
	for q in [[5.5,9.5,95.5,140.5],[-98,-9,12,51]]:
		var at := frame*Vector3(q[0],0,q[1])
		_clear(at.x,at.z,q[2],q[3],0.36)
	city.clear_site(city.park.transform,Vector2(100,92),[PackedVector2Array(Park.LOT)])
	city.get_node("星华广场实景").build()
	city.park.build()
	city.clear_site(Firehouse.SITE*Transform3D(Basis.IDENTITY,Vector3(1,0,-10)),Vector2(27,30))
	city.firehouse.build()
	city.clear_site(Depot.lot(),Depot.HALF+Vector2(1,1))
	city.clear_site(Post.lot(),Vector2(Post.W+1.5,Post.D/2+2.5))
	var lane := PackedVector2Array()   # 物流园大门口不留树和灯
	for q: Vector2 in [Vector2(-9,0),Vector2(9,0),Vector2(9,9),Vector2(-9,9)]:
		var v := Depot.SITE*Vector3(q.x,0,q.y)
		lane.append(Vector2(v.x,v.z))
	city.clear_props(lane)
	city.depot.build()
	city.post.build()
	city.schools.build(city)

func _begin(title: String,x: float,z: float,yaw := 0.0) -> void:
	group = Node3D.new()
	group.name = title
	group.position = Vector3(x,0,z)
	group.rotation.y = yaw
	city.add_child(group)
	s = Shaper.new()

func _finish() -> void:
	if not s.surf.is_empty(): group.add_child(s.build("街景"))

func _sign(title: String,x: float,y: float,z: float,size: float,yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = title
	l.font_size = 80
	l.pixel_size = size/80
	l.modulate = GOLD
	l.outline_size = 7
	l.transform = s.xf*Transform3D(Basis(Vector3.UP,yaw),Vector3(x,y,z))
	l.visibility_range_end = minf(1500,size*240)
	group.add_child(l)

func _block(id: int,base: float,h: float,color: Color,title := "",front := -1) -> void:
	# 每个地块单独保留外墙和碰撞，拆一座不影响整条街。
	var street := group
	var shared := s
	group = Node3D.new()
	group.name = "地块%d"%id
	street.add_child(group)
	s = Shaper.new()
	var p := PackedVector2Array(Data.PLOTS[id])
	var indices := Geometry2D.triangulate_polygon(p)
	var shape := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	var walls := []
	var groups := {}
	for i in indices:
		var v := Vector3(p[i].x,h,p[i].y)
		s.v(v,Vector3.UP,Color("969898"),Shaper.PLAIN)
		faces.append(v)
	for i in p.size():
		var a := p[i]
		var b := p[(i+1)%p.size()]
		var mid := (a+b)/2
		var normal := (b-a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon(mid+normal*0.1,p): normal = -normal
		var w := a.distance_to(b)/2
		s.at(mid.x,base,mid.y,atan2(normal.x,normal.y))
		var top := h-base
		var open := i==front and MALLS.has(title)
		for q in ([[-w,0,-8.6,3.67],[8.6,0,w,3.67],[-w,3.67,w,top]] if open else [[-w,0,w,top]]):   # 正门留着洞
			for v in [Vector3(q[0],q[1],0),Vector3(q[2],q[1],0),Vector3(q[2],q[3],0),Vector3(q[0],q[1],0),Vector3(q[2],q[3],0),Vector3(q[0],q[3],0)]: faces.append(s.xf*v)
			s.box(q[0],q[1],-0.2,q[2],q[3],0,Shaper.PLAIN,color)
		if front>=0:
			var t := s.xf*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,0.0))
			t = t*Transform3D(Basis.from_scale(Vector3(w*2,top,0.3)),Vector3.ZERO)
			var data := Color(7,maxf(4.6,top/roundf(top/5.2)),fposmod(id*0.137+i*0.31,1.0),0.6)
			if open: _doorway(title,s.xf,t,color,data,w*2,top)
			else: walls.append([t,color,data])
			if w>5: near._mall(groups,t,data,group,[2],8.6 if open else 0.0,false)
			if i==front and not open:
				var word := near.Parts.letters(title,minf(3.4,w*0.42/title.length()),Color("fff0cf"))
				word.transform = s.xf*Transform3D(Basis.IDENTITY,Vector3(0,top-3.6,0.55))
				group.add_child(word)
		else:
			var t := s.xf*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*Transform3D(Basis.from_scale(Vector3(w*2,top,0.1)),Vector3.ZERO)
			walls.append([t,color,Color(1,4,fposmod(id*0.137,1.0),0.35)])
			for y in range(3,int(top),4):  # 层间板、中横梃
				s.box(-w,y,0,w,y+0.1,0.21,Shaper.METAL,Color("8b969c"),{nz=null})
				s.box(-w,y+0.92,0,w,y+1.0,0.34,Shaper.METAL,IVORY,{nz=null})
			var n := maxi(1,floori(w*2/1.6))  # 竖梃对着着色器里的分格，三根里粗一根
			for k in n+1:
				var x := k*w*2/n-w
				var rib := k%3==0
				s.box(x-(0.09 if rib else 0.035),0,0,x+(0.09 if rib else 0.035),top,0.46 if rib else 0.16,Shaper.METAL,IVORY if rib else Color("56636a"),{nz=null})
		for q in [[-1.1,-0.8,0.16],[-0.8,-0.4,0.3],[-0.4,0.0,0.5]]:
			s.box(-w,top+q[0],0,w,top+q[1],q[2],Shaper.METAL,IVORY,{nz=null})
		s.box(-w,top,-0.3,w,top+1.2,0,Shaper.PLAIN,color)
		s.box(-w,top+1.2,-0.36,w,top+1.32,0.08,Shaper.METAL,IVORY)
		s.pop()
	_rooftop(p,h,color)
	_hang(walls,groups)
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = str(id)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	group.add_child(body)
	group.add_child(s.build("外壳"))
	group.set_meta("plot",p)
	group.set_meta("base",base)
	group.set_meta("top",h)
	group = street
	s = shared

## 正门那面墙开着洞。没搭内景时拿一块同样花色的墙堵着，沿街内景.gd 搭好内景再挪开
func _doorway(title: String,at: Transform3D,t: Transform3D,color: Color,data: Color,wide: float,top: float) -> void:
	var hole := Rect2(-8.6/wide,0,17.2/wide,3.67/top)
	var base := near.mass_mesh(func(part: int,_n: int) -> bool: return part==0)
	var stream = city._details.interiors
	var kept: Array = stream.arrays
	stream.arrays = base.surface_get_arrays(0)
	var parts := []
	for cuts in [[Rect2(-0.5,hole.end.y,1,1-hole.end.y),Rect2(-0.5,0,0.5+hole.position.x,hole.end.y),Rect2(hole.end.x,0,0.5-hole.end.x,hole.end.y)],[hole]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = stream.facade(base,{2:cuts})
		mm.instance_count = 1
		mm.set_instance_transform(0,t)
		mm.set_instance_color(0,color)
		mm.set_instance_custom_data(0,data)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		group.add_child(mi)
		parts.append(mi)
	stream.arrays = kept
	parts[1].name = title+"门洞"
	var body := StaticBody3D.new()
	body.transform = at
	parts[1].add_child(body)
	preload("res://脚本/沿街陈设.gd").block(body,0,0,-0.15,17.2,3.67,0.3)
	stream.blocks.append({key=at.origin,title=title,face=at,seed_id=floori(data.b*65536),w=HALL.x,depth=HALL.y,height=top,panel=parts[1]})
	var lawn := PackedVector2Array()   # 门前不留树和灯
	for q: Vector2 in [Vector2(-10,0),Vector2(10,0),Vector2(10,9),Vector2(-10,9)]:
		var v := at*Vector3(q.x,0,q.y)
		lawn.append(Vector2(v.x,v.z))
	city.clear_props(lawn)

# 墙面是贴着轮廓的一片片薄楼板，和别处的楼用同一个着色器；挂上去的零件一种一批
func _hang(walls: Array,groups: Dictionary) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = near.mass_mesh(func(part: int,_n: int) -> bool: return part==0)
	mm.instance_count = walls.size()
	for i in walls.size():
		mm.set_instance_transform(i,walls[i][0])
		mm.set_instance_color(i,walls[i][1])
		mm.set_instance_custom_data(i,walls[i][2])
	var mi := MultiMeshInstance3D.new()
	mi.name = "墙面"
	mi.multimesh = mm
	group.add_child(mi)
	for key: String in groups:
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = near.meshes[key]
		mm.instance_count = groups[key].size()
		for i in groups[key].size(): mm.set_instance_transform(i,groups[key][i])
		mi = MultiMeshInstance3D.new()
		mi.name = key
		mi.multimesh = mm
		mi.visibility_range_end = 420
		if key=="灯带": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(mi)

# 屋顶：电梯机房、冷却塔、风管和天线，摆得下才摆
func _rooftop(p: PackedVector2Array,h: float,color: Color) -> void:
	var parts := preload("res://脚本/楼房细部.gd").new()
	var bounds := Rect2(p[0],Vector2.ZERO)
	for q in p: bounds = bounds.expand(q)
	var fits := func(o: Vector2,r: Vector2) -> bool:
		for c in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			if not Geometry2D.is_point_in_polygon(o+r*c,p): return false
		return true
	var step := maxf(16,maxf(bounds.size.x,bounds.size.y)/5)
	var count := 0
	for ix in range(1,int(bounds.size.x/step)+1):
		for iz in range(1,int(bounds.size.y/step)+1):
			var o := bounds.position+Vector2(ix,iz)*step-Vector2.ONE*step*0.3
			if not fits.call(o,Vector2(7,6)): continue
			count += 1
			if count%3==1:
				s.at(o.x,h,o.y)
				s.box(-4.6,0,-3.4,4.6,4.2,3.4,Shaper.PLAIN,color)
				s.box(-4.9,4.2,-3.7,4.9,4.5,3.7,Shaper.METAL,IVORY)
				for k in 12:
					for z in [-3.45,3.4]: s.box(-3.6,0.9+k*0.23,z,3.6,1.02+k*0.23,z+0.05,Shaper.METAL,Color("56636a"))
				if h>60:
					s.tube(Vector3(0,4.5,0),Vector3(0,13,0),0.16,0.05,8,Shaper.METAL,IVORY)
					for k in 3: s.box(-0.9+k*0.2,7+k*1.6,-0.04,0.9-k*0.2,7.08+k*1.6,0.04,Shaper.METAL,IVORY)
				s.pop()
				continue
			s.box(o.x-5,h+0.3,o.y+2.2,o.x+5,h+1.0,o.y+3.0,Shaper.CHROME,Color("aeb4b5"))
			for k in 2:
				var mi := MeshInstance3D.new()
				mi.mesh = parts.model("冷却塔")
				mi.position = Vector3(o.x-2+k*4,h,o.y)
				mi.visibility_range_end = 700
				group.add_child(mi)

class Crossing extends StaticBody3D:
	var other: Crossing
	func prompt() -> String:
		return "经地下通道穿过望山西路"
	func use() -> void:
		var player := get_node("../../玩家") as Player
		player.global_position = other.global_transform * Vector3(0,0.18,3)
		player.velocity = Vector3.ZERO
		player.look_to(other.global_rotation.y+PI,0)

func _crossing() -> void:
	var first: Crossing
	for side in [-1,1]:
		var gate := Crossing.new()
		gate.name = "通道西口" if side<0 else "通道东口"
		gate.position = Vector3(-143+side*14,0,936+side*13)
		gate.rotation.y = -0.733 if side<0 else PI-0.733
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4.4,3,4)
		col.shape = box
		col.position.y = 1.5
		gate.add_child(col)
		city.add_child(gate)
		if first:
			first.other = gate
			gate.other = first
		first = gate
		s.push(gate.transform)
		s.box(-2.2,0,-2,2.2,3,2,Shaper.GLOSS,GLASS)
		s.box(-2.5,3,-2.3,2.5,3.35,2.7,Shaper.METAL,IVORY)
		s.box(-1.9,0,2,1.9,2.4,2.04,Shaper.PLAIN,Color("162532"))
		_sign("望山西路  地下通道",0,2.7,2.08,0.36)
		s.pop()

func _old_town() -> void:
	_clear(-1290,2524,225,52,0.16)
	_begin("大昙寺广场",-1150,2520,0.16)
	s.box(-66,0,-24,85,0.09,38,Shaper.SLAB,Color("b9afa0"))
	for x in range(-60,81,14):
		s.box(x,0.09,-24,x+0.45,0.1,38,Shaper.PLAIN,Color("847a6a"))
	_sign("大昙寺",0,6,-24,1.1)
	_finish()
	_begin("月下老街",-1349,2536,0.16)
	for side in [-1,1]:
		s.at(0,0,side*13,PI if side>0 else 0.0)
		for i in range(-8,9):
			if side<0 and i*11==int(Crafts.STALL.x): continue   # 这间能走进去，见 手作坊.gd
			var street := group
			var shared := s
			group = Node3D.new()
			group.name = "老街%d号%d"%[i,side]
			street.add_child(group)
			s = Shaper.new()
			s.push(shared.xf)
			s.at(i*11,0,0)
			var h := 4.3 if i%3 else 6.3
			s.solid_box(-5.45,0,-6,5.45,h,5,Shaper.BRICK,Color("86827a"))
			s.gable(-5.55,5.55,6.7,h,0,h+2,-6.6,h,Color("414750"))
			s.box(-4.8,0,5,4.8,3.3,5.1,Shaper.WOOD,Color("492c23"))
			for x in [-4.5,-2,2,4.5]:
				s.box(x,0,5.1,x+0.25,h,5.4,Shaper.WOOD,RED)
				s.ell(Vector3(x,2,5.15),Vector3(0.17,0.55,0.12),8,4,Shaper.PLAIN,GOLD)
			s.ell(Vector3(4,3,6),Vector3(0.42,0.58,0.42),10,6,Shaper.PAINT,Color("ee3922"))
			_sign(["烧麦","奶茶","手把肉","糖焙子","羊杂","皮画","铜器","酸奶","茶庄"][posmod(i,9)],0,3.7,5.45,0.7)
			group.add_child(s.build("店屋"))
			s = shared
			group = street
		s.pop()
	s.box(-96,0,-8,96,0.09,8,Shaper.SLAB,Color("a29a8c"))
	for z in [-5,5]:
		s.solid_box(89,0,z-0.45,90,6,z+0.45,Shaper.WOOD,RED)
	s.box(89,4,-6,90.2,6,6,Shaper.WOOD,Color("423034"))
	s.at(89.5,0,0,PI/2)
	s.gable(-7,7,2,6,0,7.5,-2,6,Color("42454a"))
	_sign("月下老街",0,5,0.8,1)
	s.pop()
	_finish()
	city.crafts.build()

func _east() -> void:
	_clear(5570,-1540,258,106,0.26)
	_begin("星华东街",0,0)
	_block(761169400,0,28,Color("cdbba3"),"万汇广场",8)
	_block(761169401,0,91,GLASS)
	_finish()
	_begin("红霞",8156,-2231,0.26)
	_sign("朔原博物院",-65,15,-60,3,PI)
	_sign("红霞",111,17,-70,3,PI)
	for i in 19:
		var x := 52+i*6
		s.box(x,0,-68,x+1,20,-66,Shaper.METAL,IVORY)
	for i in 14:
		s.at(36,22,0)
		s.box(-12+i*2,0,-45, -11+i*2,1,45,Shaper.METAL,IVORY)
		s.pop()
	_finish()

func _station(east: bool) -> void:
	var title := "枕川东站" if east else "枕川站"
	var old := city.get_node("地标/"+title) as MeshInstance3D
	old.hide()
	old.get_node("碰撞").collision_layer = 0
	var x := 8237 if east else -168
	var z := -3178 if east else -1041
	var yaw := 0.26 if east else -0.055
	var w := 138 if east else 72
	_clear(x,z,w+47,165,yaw)
	if east:
		_clear(8288,-2990,154,96,yaw)
		_clear(8197,-3326,274,112,yaw)
	else:
		_clear(-163,-1120,298,62,yaw)
	_begin(title+"候车厅",x,z,yaw)
	var d := 38 if east else 22
	var h := 23 if east else 15
	s.box(-w,0,-d,w,0.12,d+95,Shaper.SLAB,Color("bdb8af"))
	for side in [-1,1]:
		# 中央留出直达站厅的通道，花池沿两侧布置。
		for offset in range(24,w-5,24):
			s.at(side*offset,0,d+62)
			s.solid_box(-4,0,-13,4,0.48,13,Shaper.PLAIN,Color("857765"))
			s.box(-3.7,0.48,-12.7,3.7,0.58,12.7,Shaper.PLAIN,Color("59713b"))
			for tree in [-9,0,9]:
				Trees.plant(group,s.xf*Transform3D(Basis(Vector3.UP,offset+tree),Vector3(0,0.4,tree)),900)
			s.pop()
		s.solid_box(side*w-1,0,-d,side*w+1,h,d,Shaper.PLAIN,IVORY)
		for f in [-1,1]:
			s.solid_box(6*side if side>0 else -w,0,d*f-1,w if side>0 else -6,h,d*f+1,Shaper.GLOSS,GLASS)
		for k in range(12,w,12):
			s.box(side*k-0.75,0,d+1,side*k+0.75,h,d+2.5,Shaper.METAL,IVORY)
			for row in [-10,0,10]:
				s.solid_box(side*k-4,0,row,side*k+4,0.51,row+0.65,Shaper.METAL,Color("597689"))
				s.box(side*k-4,0.51,row,side*k+4,1.1,row+0.15,Shaper.METAL,GLASS)
	s.solid_box(-w-4,h,-d-5,w+4,h+1,d+5,Shaper.METAL,IVORY)
	s.box(-7,5,d-1,7,h,d+1,Shaper.GLOSS,GLASS)
	_sign("候 车 厅",0,4.2,d+1.2,1.1)
	_sign(title,0,h+3,84 if east else d+3,4.8)
	if east:
		s.box(-25,21,78,25,30,83,Shaper.PLAIN,GLASS)
		s.lathe(Vector3.ZERO,[[76,h],[70,28],[55,37],[28,46],[0.1,49]],48,Shaper.PLAIN,Color("b4b4ad"))
		for j in 16:
			s.at(0,0,0,TAU*j/16)
			s.ell(Vector3(0,h,63),Vector3(15,5,20),14,6,Shaper.PLAIN,Color("bcbebd"))
			if j%8 != 0: s.solid_box(-0.7,0,69,0.7,22,70.4,Shaper.METAL,IVORY)
			s.tube(Vector3(0,28,70),Vector3(0,37.4,55),0.45,0.45,6,Shaper.METAL,GLASS)
			s.tube(Vector3(0,37.4,55),Vector3(0,46.4,28),0.45,0.45,6,Shaper.METAL,GLASS)
			s.pop()
	else:
		s.box(-26,h,-d,26,h+8,d,Shaper.PLAIN,Color("b29579"))
		s.box(-29,h+8,-d-3,29,h+9,d+3,Shaper.PLAIN,RED)
	for i in (6 if east else 3):
		# 铁路系统在实存双线之间生成可行走的岛式站台和跨线天桥。
		if (east and i==0) or (not east and i in [0,1]): continue
		var p := -d-12-i*27
		var length := 240 if east else 279
		s.solid_box(-length,0,p-5,length,0.15,p+5,Shaper.SLAB,Color("a8a7a1"))
		s.solid_box(-length,6,p-6,length,6.45,p+6,Shaper.METAL,IVORY)
		for k in range(-length+10,length,30):
			s.solid_box(k,0,p-0.4,k+0.65,6,p+0.4,Shaper.METAL,IVORY)
		for offset in [-5,5]:
			s.box(-length,0.15,p+offset-0.13,length,0.17,p+offset+0.13,Shaper.PLAIN,GOLD)
		_sign("%d 站台"%(i+1),0,5,p+4,0.8)
	_finish()

## 两座公园的造型和布置都在 公园.gd
func _park() -> void:
	var node := Green.new()
	node.start(city,"月城公园")
	node.lake()

func _river() -> void:
	var node := Green.new()
	node.start(city,"大墨河滨河公园")
	node.river()

# 只换这一片的网格，边缘与原地形对接。顶点、光照法线和碰撞一起更新。
func _mountain() -> void:
	var tile := city.get_node("大地/大地-1_-2") as MeshInstance3D
	var arrays := tile.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var heights := {}
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in vertices.size():
		var p := vertices[i]
		var x := roundi((p.x+5000)/250)
		var z := roundi((p.z+10000)/250)
		if z<10:
			var weight := smoothstep(0,3,mini(mini(x,20-x),mini(z,10-z)))
			p.y = lerpf(p.y,Data.HEIGHTS[z][x]-1100,weight)
			vertices[i] = p
			colors[i].g = smoothstep(15,90,p.y)
		heights[Vector2i(x,z)] = p.y
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var p := vertices[i]
		var k := Vector2i(roundi((p.x+5000)/250),roundi((p.z+10000)/250))
		if k.x>0 and k.x<20 and k.y>0 and k.y<=10:
			normals[i] = Vector3(heights[k+Vector2i.LEFT]-heights[k+Vector2i.RIGHT],500,heights[k+Vector2i.UP]-heights[k+Vector2i.DOWN]).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	var dug := Pit.carve(arrays,heights)   # 东南山脚的石料场
	arrays = dug[0]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,tile.mesh.surface_get_material(0))
	tile.mesh = mesh
	var solid := mesh.create_trimesh_shape()
	solid.set_faces(solid.get_faces()+dug[2])
	city.get_node("碰撞/起伏-1_-2").shape = solid
	var pit := MeshInstance3D.new()
	pit.name = "石料场坑壁"
	pit.mesh = dug[1]
	city.add_child(pit)
	_begin("苍岚山", -2500,-9000)
	# 折返步道按地形三角形插值。短段互相搭接，路面略高于山坡。
	var path := [Vector2(0,1500),Vector2(-110,1340),Vector2(55,1210),Vector2(128,1050),Vector2(-35,930),Vector2(-76,780),Vector2(95,560),Vector2(43,408),Vector2(-64,240),Vector2(0,0)]
	for j in path.size()-1:
		var start: Vector2 = path[j]
		var end: Vector2 = path[j+1]
		var steps := ceili(start.distance_to(end)/12)
		var a := _surface(start,heights)
		for i in range(1,steps+1):
			var b := _surface(start.lerp(end,float(i)/steps),heights)
			var axis := (b-a).normalized()
			var x := Vector3.UP.cross(axis).normalized()
			var length := a.distance_to(b)/2+0.22
			s.push(Transform3D(Basis(x,axis.cross(x),axis),(a+b)*0.5))
			s.solid_box(-1.8,-1.7,-length,1.8,0,length,Shaper.SLAB,Color("bca98b"))
			s.pop()
			a = b
	s.at(0,heights[Vector2i(10,4)],0)
	s.solid_box(-9,-5,-10,9,0.32,1,Shaper.PLANK,Color("936e49"))
	for x in range(-9,10,2):
		s.box(x,0,-10,x+0.15,1.5,-9.8,Shaper.WOOD,IVORY)
	s.solid_box(-9,1.4,-10,9,1.6,-9.8,Shaper.WOOD,IVORY)
	s.pop()
	_finish()


func _surface(point: Vector2,heights: Dictionary) -> Vector3:
	var grid := point/250+Vector2(10,4)
	var k := Vector2i(grid.floor())
	var f := grid-Vector2(k)
	var h := float(heights[k])*(1-maxf(f.x,f.y))
	h += float(heights[k+Vector2i.ONE])*minf(f.x,f.y)
	h += float(heights[k+Vector2i.RIGHT])*maxf(0,f.x-f.y)
	h += float(heights[k+Vector2i.DOWN])*maxf(0,f.y-f.x)
	return Vector3(point.x,h+0.48,point.y)
