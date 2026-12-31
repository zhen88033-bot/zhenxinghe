extends RefCounted
## 市区烘焙的底商基座和住宅分别成栋。仅替换基座，沿用其朝路的 -Z 面。
## 记录地块中心作为选址锚点，不依赖 MultiMesh 的序号。坐标均为市区坐标。
const ROWS := [
	[Vector2(74.5002,126.9320),["银行","便利店","便民药房"]],
	[Vector2(-217.1801,89.69207),["酒店","网吧","汽修店"]]
]
const MALL := Vector2(-147.5281,278.9424)
const TENANTS := ["超市","商场","饭店"]
const Stone := Color("dfd3bb")
const Brass := Color("d5ad6e")
const Ink := Color("24394a")
const Parts := preload("res://脚本/楼房细部.gd")
var locations := {}
var entries := {}
var shells := {}

func place(city: City,street: Node3D) -> void:
	for row in ROWS: _replace(city,street,row[0],row[1],false)
	_replace(city,street,MALL,TENANTS,true)
	_arcade(street)

func _replace(city: City,street: Node3D,center: Vector2,names: Array,mall: bool) -> void:
	var ref := city.box_at(center)
	if ref.is_empty():
		push_error("找不到商铺地块 "+str(center))
		return
	var b: PackedFloat32Array = city.boxes[ref[0]]
	var i: int = ref[1]
	var w := b[i+2]
	var depth := b[i+3]
	var height := b[i+6]
	if w<16.5 or absf(depth-(13.5 if mall else 6.5))>.1 or absf(height-(26 if mall else 3.9))>.1:
		push_error("商铺地块已改变 "+str(center))
		return
	var base := Transform3D(Basis(Vector3.UP,b[i+4]+PI),Vector3(b[i],0,b[i+1]))
	var front := base.translated_local(Vector3(0,0,depth))
	city.open_building(center,front,Vector2(0,0))
	var local := street.transform.affine_inverse()*base
	var floor_y := .16 if mall else .09 # 广场铺装 14 cm，路边人行道 8 cm
	var z := 1.0 if mall else depth-5.0
	for j in names.size():
		var x := (j-1)*11.0
		locations[names[j]] = local.translated_local(Vector3(x,floor_y,z))
		entries[names[j]] = local*Vector3(x,floor_y,depth+1.6)
		var clear := PackedVector2Array()
		for offset in [Vector2(-1.55,0),Vector2(1.55,0),Vector2(1.55,3.4),Vector2(-1.55,3.4)]:
			var p := front*Vector3(x+offset.x,0,offset.y)
			clear.append(Vector2(p.x,p.z))
		city.clear_props(clear)
	var s := Shaper.new(43)
	# 保留原地块的后墙和边界，底商前墙与原来的沿街立面齐平。
	s.solid_box(-w,0,-depth,w,height if mall else 3.9,z-5.08,Shaper.WALL_TILE,Stone)
	for side in [-1,1]:
		var left := -w if side<0 else 16.5
		var right := -16.5 if side<0 else w
		s.solid_box(left,0,z-5.08,right,7.6 if mall else 3.9,depth,Shaper.WALL_TILE,Stone)
		if mall:
			for j in 4:
				var a := left+.48+j*2.68
				s.box(a,.55,depth,a+2.46,5.75,depth+.06,Shaper.GLOSS,Ink)
				s.box(a,3.62,depth+.06,a+2.46,3.72,depth+.12,Shaper.METAL,Brass)
			for k in 2:
				var x: float = side*(5.5+k*11)
				s.solid_box(x-.26,0,depth-.55,x+.26,5,depth+.04,Shaper.CONCRETE,Stone)
				s.box(x-.32,0,depth-.62,x+.32,.68,depth+.1,Shaper.METAL,Ink)
	s.solid_box(-16.5,0,z-5.1,16.5,floor_y-.01,depth+.36,Shaper.SLAB,Stone)
	if mall: _mall(s,w,depth,height)
	else:
		s.solid_box(-w,3.78,-depth,w,3.9,depth+.15,Shaper.CONCRETE,Stone)
		s.box(-w,3.72,depth+.15,w,3.91,depth+.31,Shaper.METAL,Ink)
	var block := s.build("星华商场中庭" if mall else "沿街底商")
	street.add_child(block,true)
	block.transform=local
	block.set_meta("stores",names)
	for title in names: shells[title] = block
	if mall:
		street.builder.box(block,Vector3(0,.155,9.8),Vector3(33,.02,7.45),"d2c3aa")
		for lane in 3:
			var x := (lane-1)*11.0
			street.builder.box(block,Vector3(x,.173,11.5),Vector3(3.1,.014,3.45),"537773" if lane!=1 else "733b4d")
			for side in [-1,1]:
				street.builder.box(block,Vector3(x+side*1.36,.182,11.5),Vector3(.055,.008,3.45),"dbb677")
		var word := Parts.letters("新 华 商 场",1.72,Color("fff0cf"),520)
		block.add_child(word)
		word.position=Vector3(0,6.12,depth+.32)
		for j in names.size():
			var title: String = ["生鲜超市","购物 · 扶梯","家常饭店"][j]
			street.builder.sign_text(block,Vector3((j-1)*11,4.43,depth+.25),title,.008)

func _mall(s: Shaper,w: float,d: float,height: float) -> void:
	# 入口以内七米为同一条有顶步廊，三家店独立开关门。
	s.solid_box(-w,7.52,-4.08,w,height,d,Shaper.WALL_TILE,Stone)
	s.solid_box(-16.5,4.02,d-.65,16.5,7.56,d+.16,Shaper.METAL,Ink)
	s.box(-w,7.36,d+.16,w,7.52,d+.3,Shaper.METAL,Brass)
	s.box(-17,3.87,d-1,17,4.04,d+1.65,Shaper.METAL,Brass)
	for side in [-1,1]:
		var a := -16.5 if side<0 else 5.5
		s.solid_box(a,3.83,-4.08,a+11,7.52,6.08,Shaper.WALL_TILE,Stone)
		s.box(a,4,6.08,a+11,7.25,6.17,Shaper.GLOSS,Ink)
	for j in 3:
		var y := 8.35+j*5.2
		for i in 16:
			var x := -w+1.06+i*3.41
			s.box(x,y,d,x+2.92,y+3.79,d+.07,Shaper.GLOSS,Color("416176"))
			s.box(x,y+2.85,d+.07,x+2.92,y+2.93,d+.1,Shaper.METAL,Ink)
		s.box(-w,y-.51,d,w,y-.25,d+.3,Shaper.METAL,Brass)
	s.box(-w,height-.58,-d,w,height+.14,d+.48,Shaper.METAL,Ink)
	for i in 6:
		var x := -13.75+i*5.5
		s.box(x-.06,7.38,7,x+.06,7.53,12.7,Shaper.GLOW,Color("ffe7b5"))
		s.box(x-.06,.163,6.1,x+.06,.17,13.5,Shaper.METAL,Brass)

func _arcade(street: Node3D) -> void:
	# 旧店下方留通廊，旧存档在这里仍能直接走出来。最北两间住宅和车站保留。
	var s := Shaper.new(31)
	for i in 8:
		var z := -41.5+i*11
		s.solid_box(4.52,0,z-.23,5.04,3.7,z+.23,Shaper.CONCRETE,Stone)
		s.box(4.46,0,z-.29,5.1,.62,z+.29,Shaper.WALL_TILE,Ink)
		if i==7: continue
		for j in 3:
			var a := z+1.06+j*3.13
			s.box(-5.12,1,a,-5.02,2.9,a+2.64,Shaper.GLOSS,Color("516975"))
		s.box(-3,3.6,z+5.45,3,3.69,z+5.55,Shaper.GLOW,Color("ffecbb"))
	var roof := s.build("星华里步廊")
	street.add_child(roof)
	roof.position=Vector3(-120,0,0)
	var directions := Node3D.new()
	roof.add_child(directions)
	directions.position=Vector3(4.9,2.96,2.5)
	directions.rotation.y=PI/2
	street.builder.box(directions,Vector3.ZERO,Vector3(9.6,.78,.12),"274454")
	street.builder.sign_text(directions,Vector3(0,0,.075),"← 星华商场   超市 · 饭店      |      网吧 · 酒店   星华大街 →",.0049)
