extends SceneTree
## 运行 --headless --script res://工具/内大南校区.gd 重建。坐标以北门为原点。
const WHITE := Color("eee5ce")
const GLASS := Color("39576b")
const STONE := Color("865745")
const GOLD := Color("ffda82")
const ROAD := {"service":7.5, "footway":3.4, "cycleway":4.0}
var root_node := Node3D.new()
var shape := Shaper.new(1957)
var shell := Shaper.new()
var chart := []
var plots := []

func vec(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func surface(s: Shaper, p: PackedVector2Array, y: float, color: Color) -> void:
	var indices := Geometry2D.triangulate_polygon(p)
	if indices.is_empty(): push_warning("轮廓无法三角化 %s" % p[0])
	for i in indices:
		s.v(vec(p[i],y), Vector3.UP,color,Shaper.PLAIN)

func panel(s: Shaper, a: Vector2,b: Vector2,lo: float,hi: float,c: Color,offset := 0.0,mat := Shaper.PLAIN) -> void:
	var n := (b-a).normalized().orthogonal()
	var x := a+n*offset
	var z := b+n*offset
	s.quad(vec(x,lo),vec(z,lo),vec(z,hi),vec(x,hi),vec(n,0),mat,c)

func strip(a: Vector2,b: Vector2,w: float,y: float,c: Color) -> void:
	var d := (b-a).normalized().orthogonal()*w*0.5
	shape.quad(vec(a+d,y),vec(b+d,y),vec(b-d,y),vec(a-d,y),Vector3.UP,Shaper.PLAIN,c)

func sign_at(words: String, p: Vector3, yaw: float, size: float) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 96
	label.pixel_size = size/96
	label.position = p
	label.rotation.y = yaw
	label.outline_size = 6
	label.outline_modulate = Color("452c22")
	label.modulate = GOLD
	label.visibility_range_end = 180
	root_node.add_child(label,true)

func block(f: Dictionary,p: PackedVector2Array) -> void:
	if Geometry2D.is_polygon_clockwise(p): p.reverse()
	var dorm: bool = f.type=="dormitory"
	var title: String = f.name.replace("内蒙古大学玉泉校区","").replace("内蒙古大学","星河大学").replace("内大南校区","星河大学南校区")
	var levels := int(f.levels)
	if not levels:
		levels = 6 if dorm else 5
		if f.type in ["greenhouse","roof","guardhouse","grandstand"] or f.type=="yes" and title.is_empty(): levels = 1
		if title=="图书馆": levels = 7
		if title=="体育馆": levels = 4
	var floor_h := 3.25 if dorm else 4.1
	var h := levels*floor_h
	var base := 6.5 if f.type=="roof" else 0.0
	if base>0: h=7.0
	var brick := Color("b37659") if dorm else Color("994f3c")
	if f.type=="greenhouse": brick=Color("9bbabc")
	var trim := Color("d8cab3")
	surface(shape,p,h,Color("71767a"))
	surface(shell,p,h,WHITE)
	var longest := 0.0
	var front := Vector2.ZERO
	var normal := Vector2.ZERO
	# 门的朝向与内景共用。卓越楼的门横跨两段外墙。
	var entrances := {
		"卓越楼":[Vector2(1.4,341.3),PI],
		"图书馆":[Vector2(-110.9,487.45),PI/2],
		"南区食堂":[Vector2(-75,240.1),0.0],
		"体育馆":[Vector2(276,371.2),0.0]
	}
	var opened := entrances.has(title)
	if opened:
		front=entrances[title][0]
		normal=Vector2.DOWN.rotated(-entrances[title][1])
	for i in p.size():
		var a := p[i-1]
		var b := p[i]
		var length := a.distance_to(b)
		if length<0.01: continue
		var d := (b-a)/length
		if not opened and length>longest:
			longest=length
			front=(a+b)*0.5
			normal=d.orthogonal()
		if opened and d.orthogonal().dot(normal)>0.99:
			var mid := (front-a).dot(d)
			if mid>=-0.01 and mid<=length+0.01 and absf((front-a).dot(d.orthogonal()))<0.2:
				var left := a+d*maxf(0,mid-2.3)
				var right := a+d*minf(length,mid+2.3)
				facade(a,left,base,h,brick,levels,floor_h,dorm,title)
				facade(right,b,base,h,brick,levels,floor_h,dorm,title)
				panel(shell,left,right,3.4,h,WHITE)
				panel(shape,left,right,3.4,h,brick)
				panel(shape,left,right,h-0.45,h+0.12,WHITE,0.08)
				continue
		facade(a,b,base,h,brick,levels,floor_h,dorm,title)
	if opened:
		longest=18
		var interior = preload("res://工具/内大内景.gd").new()
		root_node.add_child(interior.build(title,vec(front,0.145),entrances[title][1]))
	if not title.is_empty() and longest>9:
		var yaw := atan2(normal.x,normal.y)
		var width := minf(6,longest*0.33)
		shape.at(front.x,0,front.y,yaw)
		shape.box(-width,3.4,0,width,3.85,2.6,Shaper.METAL,trim)
		if not opened: shape.box(-width*0.6,0,0,width*0.6,3.4,0.18,Shaper.METAL,GLASS)
		for x in ([-1.84,1.84] if opened else [-1,0,1]):
			shape.box(x*1.25-0.045,0,0.18,x*1.25+0.045,3.4,0.22,Shaper.METAL,WHITE)
		shape.box(-width,3.85,0,width,5.6,0.36,Shaper.PLAIN,STONE)
		shape.pop()
		sign_at(title,vec(front+normal*0.4,4.7),yaw,minf(1.25,width*1.7/title.length()))

func facade(a: Vector2,b: Vector2,base: float,h: float,brick: Color,levels: int,floor_h: float,dorm: bool,title: String) -> void:
	var length := a.distance_to(b)
	if length<0.01: return
	var d := (b-a)/length
	var trim := Color("d8cab3")
	panel(shell,a,b,base,h,WHITE)
	panel(shape,a,b,base,h,brick)
	panel(shape,a,b,h-0.45,h+0.12,WHITE,0.08)
	if base>0: return
	panel(shape,a,b,0,0.88,trim,0.045)
	if length<2.6: return
	var bays := maxi(1,roundi(length/(3.6 if dorm else 4.4)))
	var pitch := length/bays
	var curtain := title in ["图书馆","体育馆"] or (title=="卓越楼" and length>36)
	for j in levels:
		var y := j*floor_h
		panel(shape,a+d*0.36,b-d*0.36,y+0.92,y+floor_h-0.55,GLASS,0.05)
		panel(shape,a,b,y+0.76,y+0.94,trim,0.09)
	for j in range(1,bays):
		var m := a+d*pitch*j
		var radius := 0.12 if curtain else pitch*0.19
		panel(shape,m-d*radius,m+d*radius,0.89,h-0.4,trim if curtain or j%5==0 else brick,0.065)
	if curtain:
		for j in range(0,bays+1,3):
			var m := a+d*pitch*j
			panel(shape,m-d*0.34,m+d*0.34,0,h,WHITE,0.22)

func field(p: PackedVector2Array, soccer: bool) -> void:
	var bounds := Rect2(p[0],Vector2.ZERO)
	for q in p: bounds=bounds.expand(q)
	var o := bounds.get_center()
	var along := Vector2.RIGHT if bounds.size.x>bounds.size.y else Vector2.DOWN
	var side := along.orthogonal()
	var w := minf(bounds.size.x,bounds.size.y)*0.47
	var l := maxf(bounds.size.x,bounds.size.y)*0.47
	if soccer:
		for lane in 7:
			var r := w+3+lane*1.2
			var last := o+along*42+side*r
			for i in range(1,67):
				var t := PI*(i%33)/32
				var next := o+(along*(42+r*sin(t))+side*r*cos(t))*(1 if i<33 or i==66 else -1)
				strip(last,next,1.32,0.188,Color("b95d45"))
				strip(last,next,0.085,0.202,WHITE)
				last=next
	surface(shape,p,0.19,Color("428163") if soccer else Color("b37259"))
	for k in [-1,1]:
		var a: Vector2 = o+along*l*k
		strip(a-side*w,a+side*w,0.17,0.21,WHITE)
		strip(o+side*w*k-along*l,o+side*w*k+along*l,0.17,0.21,WHITE)
		if soccer:
			for j in [-1,1]:
				shape.tube(vec(a+side*3.66*j,0),vec(a+side*3.66*j,2.64),0.09,0.09,6,Shaper.METAL,WHITE)
			shape.tube(vec(a-side*3.66,2.64),vec(a+side*3.66,2.64),0.09,0.09,6,Shaper.METAL,WHITE)
	strip(o-side*w,o+side*w,0.16,0.21,WHITE)
	for i in 40:
		var r := 9.15 if soccer else 2.0
		strip(o+Vector2.from_angle(i*TAU/40)*r,o+Vector2.from_angle((i+1)*TAU/40)*r,0.16,0.21,WHITE)

func gate(x: float,z: float,yaw: float) -> void:
	shape.at(x,0,z,yaw)
	shape.box(-23,0,-9,23,0.18,9,Shaper.PAVE,Color("beb6a5"))
	for k in [-1,1]:
		shape.solid_box(14*k-3,0,-3,14*k+3,8,3,Shaper.BRICK,STONE)
		shape.box(14*k-3.1,2,3,14*k+3.1,7,3.1,Shaper.PLAIN,GLASS)
		for j in [-2,0,2]:
			shape.box(14*k+j-0.23,0,3.1,14*k+j+0.23,8,3.35,Shaper.PLAIN,WHITE)
		shape.solid_box(21*k-4,0,-1,21*k+4,2.0,1,Shaper.PLAIN,STONE)
	shape.solid_box(-18,7,-2.8,18,10,2.8,Shaper.PLAIN,STONE)
	shape.box(-19,10,-3.5,19,10.5,3.5,Shaper.METAL,WHITE)
	shape.box(-18,6.94,-2.9,18,7.08,2.9,Shaper.PLAIN,WHITE)
	shape.pop()
	var xf := Transform3D(Basis(Vector3.UP,yaw),Vector3(x,0,z))
	sign_at("星 河 大 学",xf*Vector3(0,8.56,2.85),yaw,2.05)
	sign_at("求 真 务 实",xf*Vector3(0,8.56,-2.85),yaw+PI,1.8)

# 北门步行轴，沿两条步道留出通行空间。
func avenue() -> void:
	for k in [-1,1]:
		for z in [48,72,96,120,144,182,206,230]:
			var x: float = 10.5*k
			shape.tube(Vector3(x,0,z),Vector3(x,5,z),0.105,0.065,7,Shaper.METAL,GLASS)
			shape.tube(Vector3(x,4.9,z),Vector3(x-k,5.2,z),0.07,0.055,6,Shaper.METAL,GLASS)
			shape.ell(Vector3(x-k,5.14,z),Vector3(0.45,0.11,0.22),8,4,Shaper.GLOW,WHITE)
			shape.box(x-0.4,2.5,z-0.03,x+0.4,3.7,z+0.03,Shaper.PLAIN,Color("9c3530"))
			sign_at("星河大学"+char(10)+"1957",Vector3(x,3.12,z-0.12),PI,0.25)
			var t := Vector3(x+1.6*k,0,z+6)
			shape.tube(t,t+Vector3.UP*5,0.22,0.1,7,Shaper.WOOD,STONE)
			shape.ell(t+Vector3.UP*5.4,Vector3(2.35,3.3,2.35),9,6,Shaper.PLAIN,shape.vary(Color("648340"),0.12),0.16)
			shape.solid_box(t.x-0.9,0,t.z-2.2,t.x+0.9,0.45,t.z+2.2,Shaper.PLAIN,WHITE)
			shape.box(t.x-0.72,0.45,t.z-2,t.x+0.72,0.75,t.z+2,Shaper.PLAIN,Color("587439"))
	shape.box(-19,0,320,19,0.19,341,Shaper.PAVE,Color("c9c2af"))
	shape.box(-12,6.1,335,12,6.65,341.3,Shaper.PLAIN,WHITE)
	for x in [-11,-8,8,11]:
		shape.solid_box(x-0.35,0,335.4,x+0.35,6.1,336.1,Shaper.PLAIN,WHITE)

func _initialize() -> void:
	root_node.name = "星河大学南校区"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/内大南校区.json"))
	for f in data.features:
		var p := PackedVector2Array()
		for a in f.points: p.append(Vector2(a[0],a[1]))
		match f.kind:
			"building": block(f,p)
			"campus":
				plots.append(p)
				surface(shell,p,0.145,WHITE)
				surface(shape,p,0.145,Color("b6ae96"))
			"grass": surface(shape,p,0.154,Color("7d9755"))
			"water": surface(shape,p,0.169,Color("437f89"))
			"parking","pedestrian": surface(shape,p,0.16,Color("a69f92"))
			"service","cycleway","footway":
				for i in range(1,p.size()):
					var road: bool = f.kind=="service"
					strip(p[i-1],p[i],ROAD[f.kind],0.18 if road else 0.174,Color("777878") if road else Color("d4c5a9"))
			"tree_row":
				for i in range(1,p.size()):
					var count := roundi(p[i-1].distance_to(p[i])/7)
					for j in count:
						var q := p[i-1].lerp(p[i],(j+0.5)/count)
						var h := shape.rnd(5.0,8.5)
						shape.tube(vec(q,0),vec(q,h*0.7),0.18,0.09,5,Shaper.WOOD,STONE)
						shape.ell(vec(q,h*0.74),Vector3(1.9,h*0.43,1.9),6,4,Shaper.PLAIN,shape.vary(Color("54773d"),0.11),0.19)
			_: field(p,f.kind=="soccer")
		if f.kind=="campus": chart.push_front([f.kind,p])
		elif f.kind!="tree_row": chart.append([f.kind,p])
	avenue()
	gate(0,0,PI)
	gate(486,482,PI/2)
	root_node.add_child(shape.build("校园"))
	var body := StaticBody3D.new()
	var walls := CollisionShape3D.new()
	walls.shape = shell.mesh().create_trimesh_shape()
	body.add_child(walls)
	root_node.add_child(body)
	root_node.set_meta("chart",chart)
	root_node.set_meta("plots",plots)
	for child in root_node.find_children("*","",true,false): child.owner=root_node
	var scene := PackedScene.new()
	scene.pack(root_node)
	var error := ResourceSaver.save(scene,"res://场景/内大南校区.scn",ResourceSaver.FLAG_COMPRESS)
	root_node.free()
	quit(error)
