extends RefCounted
## 店铺招牌：什么行当挂什么招牌。底板、边框、灯、图标是模型，字用 Label3D 挂在上面。
## 模型的原点在门头底边正中、贴着门头，+X 往右、+Z 朝街；标准开间宽 4.2 米、门头高 0.97 米，别的宽度（小铺、新华里）照样能画。
## 换店名、加行当：改 TRADES；加一种招牌：LOOKS 里加一行，_board() 里加一段。
const W := 4.2
const H := 0.97
const GOLD := Color("d9b264")
const DARK := Color("2b3035")
const WHITE := Color("f3efe4")
const ALU := Color("c4c8ca")
const STEEL := Color("9aa0a4")

## 店名里带这些字 -> [招牌样式, 图标]，从上往下先对上的算
const TRADES := [
	[["寿衣"],"素",""],
	[["药"],"灯箱","十字"],[["康复","陪护"],"灯箱","十字"],
	[["火锅","烤肉","炸串"],"霓虹","火"],
	[["奶茶","咖啡"],"木格","杯"],
	[["美发","理发"],"理发","剪刀"],
	[["鲜花"],"波浪","花"],[["水果"],"波浪","果"],[["宠物"],"波浪","爪"],[["童装"],"波浪","衣架"],
	[["打印"],"铅笔","纸"],[["体育"],"铅笔","球"],[["琴行"],"铅笔","音符"],[["文具","图书","书店","书屋","托管","校服"],"铅笔","书"],[["小饭桌"],"铅笔","碗"],
	[["手机","数码"],"灯箱","手机"],[["眼镜"],"灯箱","眼镜"],[["洗衣"],"灯箱","洗衣机"],[["窗帘"],"木格","帘"],
	[["宾馆","酒店"],"发光字","月"],[["珠宝","美甲"],"发光字","钻"],[["鞋"],"发光字","鞋"],[["服饰","女装","服装"],"发光字","衣架"],[["银行"],"发光字","钱"],
	[["五金","修车","汽修"],"瓦楞","齿轮"],
	[["网吧"],"霓虹","屏"],[["便利店","便利","小卖部","加油站"],"条纹",""],[["超市"],"波浪","果"],
	[["粮油","五谷","干货","豆腐","奶食","鲜肉","羊肉","水产","熟食"],"斗方",""],
	[["快餐","盒饭"],"条纹","碗"],
	[["拉面","面馆","羊杂","莜面","炒菜","包子","早点","烧麦","焙子","粥","茶","饭店","饭馆"],"匾",""]]

## 样式 -> 字体（轮着用）、字高、两头留多宽、字离门头多远、[底色, 字色] 几套
const LOOKS := {
	"匾":{font=["隶","魏","行"],size=0.60,side=0.45,z=0.13,sets=[["6e1f17","f4cf78"],["2a1a12","f0c56a"],["1c4538","f3d793"],["1f3354","f1d08a"]]},
	"斗方":{font=["魏","楷"],size=0.46,side=0.3,z=0.17,sets=[["a92a1c","ffe3a0"],["8c2f1d","fff0cf"],["2d5a34","fff0c8"]]},
	"灯箱":{font=["黑"],size=0.56,side=0.2,z=0.15,sets=[["1f62a8","ffffff"],["c8342b","ffffff"],["0f8a83","ffffff"],["e9a72c","3a2408"],["efece2","1d4f8c"]]},
	"霓虹":{font=["琥珀","行"],size=0.58,side=0.25,z=0.12,sets=[["ff4a2a","ffd9a0"],["ff8a1e","fff0c0"],["ff3d6e","ffe2e6"]]},
	"木格":{font=["圆","楷"],size=0.52,side=0.2,z=0.14,sets=[["efe4cf","5a3a24"],["2f4a40","f2e6cd"],["d98a6a","fff6ea"],["cfdcc8","34503f"]]},
	"波浪":{font=["琥珀","圆"],size=0.58,side=0.2,z=0.12,sets=[["4f9a3c","fffbe0"],["ef8a2c","fffbe8"],["d9527a","fff4f2"],["f2c53a","6a3410"]]},
	"铅笔":{font=["楷","圆"],size=0.52,side=0.25,z=0.12,sets=[["28513f","fbf6e2"],["26425f","fdf6dd"],["efe6cf","2c4a63"]]},
	"发光字":{font=["宋","黑"],size=0.50,side=0.25,z=0.13,sets=[["22252a","fff1cf"],["4a3428","f6dcab"],["1d2f3a","e8f3f6"],["ece6da","5b3d2c"]]},
	"瓦楞":{font=["黑"],size=0.60,side=0.2,z=0.15,sets=[["2467a6","ffe14a"],["d8a52a","2a2116"],["b83a2a","fff4da"],["5d6a70","ffd84a"]]},
	"理发":{font=["黑","宋"],size=0.52,side=0.55,z=0.12,sets=[["f1ede3","23262a"],["23262b","f7f2e6"]]},
	"条纹":{font=["黑"],size=0.54,side=0.2,z=0.12,sets=[["15805f","15805f"],["d2442c","d2442c"],["1f5fa6","1f5fa6"]]},
	"素":{font=["宋"],size=0.54,side=0.2,z=0.1,sets=[["26292c","e9e6dd"]]}}
## 这几样东西的颜色跟着行当走，不随机
const FIXED := {"药":["efece2","16814a"],"康复":["efece2","1c6c9c"],"陪护":["efece2","1c6c9c"],"水果":["4f9a3c","fffbe0"],"鲜花":["d9527a","fff4f2"],
	"银行":["1a3f58","f4d695"],"网吧":["8a5cff","e9deff"],"超市":["cf3f2c","fff6d8"],"酒店":["4a3428","f6dcab"],"加油站":["1f5fa6","1f5fa6"],"修车":["2467a6","ffe14a"]}
const FONTS := {"黑":["Microsoft YaHei","PingFang SC","Noto Sans SC","Noto Sans CJK SC"],"楷":["STKaiti","KaiTi","Kaiti SC"],"隶":["STLiti","LiSu","Baoli SC"],"行":["STXingkai","Xingkai SC","KaiTi"],
	"魏":["STXinwei","Weibei SC","KaiTi"],"琥珀":["STHupo","Yuanti SC","Microsoft YaHei"],"圆":["YouYuan","Yuanti SC","Microsoft YaHei"],"蒙":["Mongolian Baiti","Noto Sans Mongolian"]}
## 呼和浩特的店招都带蒙古文。只写行当，拿不准的一律写“商店”
const MONGOL := [[["药"],"ᠡᠮ ᠦᠨ ᠳᠡᠯᠭᠡᠭᠦᠷ"],[["茶行","茶叶"],"ᠴᠠᠢ"],[["图书","书店"],"ᠨᠣᠮ ᠤᠨ ᠳᠡᠯᠭᠡᠭᠦᠷ"],[["鲜花"],"ᠴᠡᠴᠡᠭ"],[["水果"],"ᠵᠢᠮᠢᠰ"],[["宾馆","酒店"],"ᠵᠣᠴᠢᠳ ᠪᠠᠭᠤᠳᠠᠯ"],[[""],"ᠳᠡᠯᠭᠡᠭᠦᠷ"]]

static var _fonts := {}
static var _paint: ShaderMaterial
var meshes := {}
var s: Shaper

# ───────── 挑样式 ─────────
## 一家店的招牌长什么样。同一个 seed_id 每次都挑到同一套
static func design(title: String,seed_id: int) -> Dictionary:
	var kind := ["灯箱",""]
	for q in TRADES:
		if _any(title,q[0]):
			kind = [q[1],q[2]]
			break
	var look: Dictionary = LOOKS[kind[0]]
	var pick := absi(hash([title,seed_id]))
	var colors: Array = look.sets[pick%look.sets.size()]
	for word: String in FIXED:
		if word in title:
			colors = FIXED[word]
			break
	return {style=kind[0],icon=kind[1],board=Color(colors[0]),ink=Color(colors[1]),font=look.font[pick/7%look.font.size()],size=look.size,side=look.side,z=look.z}

static func _any(title: String,words: Array) -> bool:
	for word: String in words: if word in title: return true
	return false

## 墙上侧挂的是哪一种
static func blade(d: Dictionary) -> String:
	return {"匾":"灯笼串","斗方":"幌子","木格":"圆牌","霓虹":"圆牌","波浪":"圆牌","理发":"圆牌"}.get(d.style,"竖牌")

## 模型的名字：斗方的木牌有几块要看几个字
static func key(d: Dictionary,title: String,wide := W,tall := H) -> String:
	return "招牌·%s·%d·%.2f·%.2f" % [d.style,title.length() if d.style=="斗方" else 0,wide,tall]

static func font(name: String) -> Font:
	if name=="宋": return preload("res://资源/字体.tres")
	if not _fonts.has(name):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(FONTS[name])
		if name=="黑": f.font_weight = 700
		if name!="蒙": f.fallbacks = [preload("res://资源/字体.tres")]
		_fonts[name] = f
	return _fonts[name]

# ───────── 字 ─────────
## 把字挂到 root 下，at 是门头底边正中。返回 [图标该放的位置, 图标缩放, 挂上去的字]；没图标时缩放是 0
func letter(root: Node3D,at: Transform3D,title: String,d: Dictionary,wide := W,tall := H,reach := 62.0) -> Array:
	var k := tall/H
	var n := title.length()
	var out := []
	if d.style=="斗方":
		if not root: return [Vector3.ZERO,0.0,out]
		var step := _step(n,wide)
		for i in n: _write(out,root,at,title[i],Vector3((i-(n-1)/2.0)*step,tall*0.5,d.z),d,minf(d.size*k,step*0.62),reach)
		return [Vector3.ZERO,0.0,out]
	var words := title
	var span := float(n)  # 占几个字宽；十来米的宽门头字少，隔开写
	if wide>6 and n<6:
		words = "\u3000".join(title.split(""))
		span = n*2-1
	var badge := 0.86*k if d.icon!="" else 0.0
	var size := minf(d.size*k,(wide-d.side*2-badge)/span)
	var left := -(size*span+badge)/2
	# 远处先把图标跟底板一起挂好。走近后才创建实际能看见的立体字。
	var result := [Vector3(left+0.38*k,tall*0.47,d.z-0.05),k if badge>0 else 0.0,out]
	if not root: return result
	var low := 0.44 if d.style!="条纹" else 0.5
	_write(out,root,at,words,Vector3(left+badge+size*span/2,tall*low,d.z),d,size,reach)
	if d.style!="素":
		for q in MONGOL:
			if q[0][0]!="" and not _any(title,q[0]): continue
			var l := _label(root,at*Transform3D(Basis.IDENTITY,Vector3(left+badge+size*span/2,tall*(0.83 if d.style!="条纹" else 0.845),d.z-0.02)),q[1],font("蒙"),0.24*k,d.ink,34)
			if d.style=="条纹": l.modulate = Color("ffffff")
			out.append(l)
			break
	return result

func _write(out: Array,root: Node3D,at: Transform3D,words: String,p: Vector3,d: Dictionary,size: float,reach: float) -> void:
	# 立体字：面上一层，底下压一层深色当侧边
	var back := _label(root,at*Transform3D(Basis.IDENTITY,p+Vector3(size*0.03,-size*0.035,-0.035)),words,font(d.font),size,Color(d.board).darkened(0.28 if d.board.get_luminance()>0.6 else 0.62),30)
	back.outline_size = 5
	back.outline_modulate = back.modulate
	out.append(back)
	var front := _label(root,at*Transform3D(Basis.IDENTITY,p),words,font(d.font),size,d.ink,reach)
	if d.font=="圆": front.outline_size = 8  # 幼圆笔画太细，描粗些远处才认得出
	out.append(front)

func _label(root: Node3D,t: Transform3D,words: String,f: Font,size: float,ink: Color,reach: float) -> Label3D:
	var l := Label3D.new()
	l.font = f
	l.text = words
	l.font_size = 72
	l.pixel_size = size/72.0
	l.outline_size = 3
	l.modulate = ink
	l.outline_modulate = ink
	l.double_sided = false
	l.transform = t
	l.visibility_range_end = reach
	root.add_child(l)
	return l

## 侧挂招牌两面的字；圆牌、灯笼不写字。at 是牌子的中心线贴墙处
func blade_text(root: Node3D,at: Transform3D,title: String,d: Dictionary) -> Array:
	var out := []
	var kind := blade(d)
	if kind not in ["竖牌","幌子"]: return out
	var words := title.left(4)
	var size := (0.33 if words.length()>3 else 0.38)*(0.88 if d.font=="黑" else 1.0)
	for side: float in [-1,1]:
		var l := _label(root,at*Transform3D(Basis(Vector3.UP,side*PI/2),Vector3(side*(0.1 if kind=="竖牌" else 0.03),0,0.52)),"\n".join(words.split("")),font(d.font),size,d.ink,46)
		l.line_spacing = -20 if d.font=="黑" else -14
		out.append(l)
	return out

## 单独一间铺子整套挂上（新华里、自家小铺）。这些店没有批量，就用只有一个实例的批量，底色照样能单独给
func mount(root: Node3D,at: Transform3D,title: String,wide: float,tall: float,reach := 100.0) -> void:
	var d := design(title,7)
	_one(root,at,key(d,title,wide,tall),d)
	var spot := letter(root,at,title,d,wide,tall,reach)
	if spot[1]>0: _one(root,at*Transform3D(Basis.from_scale(Vector3.ONE*spot[1]),spot[0]),"图标·"+d.icon,d)

func _one(root: Node3D,t: Transform3D,name: String,d: Dictionary) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = model(name)
	mm.instance_count = 1
	mm.set_instance_transform(0,Transform3D.IDENTITY)
	mm.set_instance_custom_data(0,Color(d.board,-1.0))
	var mi := MultiMeshInstance3D.new()
	mi.name = name
	mi.multimesh = mm
	mi.transform = t
	mi.visibility_range_end = 220
	root.add_child(mi)

# ───────── 模型 ─────────
static func owns(name: String) -> bool: return name.begins_with("招牌·") or name.begins_with("图标·") or name.begins_with("侧挂·")

func model(name: String) -> Mesh:
	if meshes.has(name): return meshes[name]
	s = Shaper.new(absi(hash(name)))
	var q := name.split("·")
	match q[0]:
		"招牌": _board(q[1],int(q[2]),float(q[3]),float(q[4]))
		"图标": _icon(q[1])
		"侧挂": _blade(q[1])
	var mesh := s.mesh()
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://着色器/招牌.gdshader")
	for i in mesh.get_surface_count(): mesh.surface_set_material(i,_paint)
	meshes[name] = mesh
	return mesh

func names() -> Array:
	var all := []
	for style: String in LOOKS:
		if style=="斗方": all.append_array([3,4,5].map(func(n): return "招牌·斗方·%d·%.2f·%.2f" % [n,W,H]))
		else: all.append("招牌·%s·0·%.2f·%.2f" % [style,W,H])
	for q in TRADES: if q[2]!="" and not all.has("图标·"+q[2]): all.append("图标·"+q[2])
	return all+["侧挂·竖牌","侧挂·圆牌","侧挂·幌子","侧挂·灯笼串"]

static func _step(n: int,wide: float) -> float: return minf(0.96,(wide-0.35)/n)

# 从第 from 个顶点起，天黑后亮 k，tint 时乘上店家自己的底色
func _mark(from: int,k: float,tint := false) -> void:
	var u: PackedVector2Array = s._surface(Shaper.PLAIN).u
	for i in range(from,u.size()): u[i] = Vector2(k,1.0 if tint else 0.0)
	s.surf.solid.u = u

func _count() -> int: return s._surface(Shaper.PLAIN).u.size()

func _box(x0: float,y0: float,z0: float,x1: float,y1: float,z1: float,mat: int,c: Color,k := 0.0,tint := false) -> void:
	var n := _count()
	s.box(x0,y0,z0,x1,y1,z1,mat,c,{nz=null})
	if k>0 or tint: _mark(n,k,tint)

# 四边一圈框，w 是边宽
func _frame(x: float,y0: float,y1: float,w: float,z0: float,z1: float,mat: int,c: Color,k := 0.0,tint := false) -> void:
	_box(-x,y0,z0,x,y0+w,z1,mat,c,k,tint)
	_box(-x,y1-w,z0,x,y1,z1,mat,c,k,tint)
	for a: float in [-x,x-w]: _box(a,y0+w,z0,a+w,y1-w,z1,mat,c,k,tint)

func _pipe(points: Array,r: float,c: Color,k := 0.0,tint := false,mat := Shaper.GLOSS) -> void:
	var n := _count()
	s.path(points,r,6,mat,c)
	if k>0 or tint: _mark(n,k,tint)

# 平面图形往外挤出一层
func _cut(points: PackedVector2Array,z0: float,z1: float,c: Color,k := 0.0,tint := false,mat := Shaper.GLOSS) -> void:
	var n := _count()
	for i in Geometry2D.triangulate_polygon(points): s.v(Vector3(points[i].x,points[i].y,z1),Vector3.BACK,c,mat)
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(points) else 1.0
	for i in points.size():
		var a := points[i]
		var b := points[(i+1)%points.size()]
		var out := Vector2(b.y-a.y,a.x-b.x).normalized()*turn
		s.quad(Vector3(a.x,a.y,z0),Vector3(b.x,b.y,z0),Vector3(b.x,b.y,z1),Vector3(a.x,a.y,z1),Vector3(out.x,out.y,0),mat,c)
	if k>0 or tint: _mark(n,k,tint)

static func _round(o: Vector2,r: Vector2,sides := 20,a0 := 0.0,a1 := TAU) -> PackedVector2Array:
	var p := PackedVector2Array()
	var whole := is_equal_approx(a1-a0,TAU)
	for i in sides if whole else sides+1: p.append(o+Vector2.from_angle(lerpf(a0,a1,float(i)/sides))*r)
	return p

func _disc(x: float,y: float,r: float,z0: float,z1: float,c: Color,k := 0.0,tint := false) -> void: _cut(_round(Vector2(x,y),Vector2(r,r)),z0,z1,c,k,tint)

func _ring(x: float,y: float,r: float,z: float,thick: float,c: Color,k := 0.0) -> void:
	_pipe(range(21).map(func(i): return Vector3(x+cos(i*TAU/20)*r,y+sin(i*TAU/20)*r,z)),thick,c,k)

# 圆角长条，两头是半圆时 r 取高的一半
static func _pill(x: float,y0: float,y1: float,r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in [[x-r,y1-r,0.0],[-x+r,y1-r,PI/2],[-x+r,y0+r,PI],[x-r,y0+r,PI*1.5]]:
		for i in 7: p.append(Vector2(q[0],q[1])+Vector2.from_angle(q[2]+i*PI/12)*r)
	return p

# 门头上方伸出来照招牌的灯
func _lamps(x: float,h: float,n: int) -> void:
	for i in n:
		var a := (i-(n-1)/2.0)*x*2/n
		s.path([Vector3(a,h,0),Vector3(a,h+0.16,0.12),Vector3(a,h+0.16,0.44),Vector3(a,h+0.09,0.5)],0.013,6,Shaper.METAL,DARK)
		s.tube(Vector3(a,h+0.1,0.49),Vector3(a,h,0.42),0.035,0.085,10,Shaper.METAL,DARK)
		var m := _count()
		s.tube(Vector3(a,h+0.012,0.43),Vector3(a,h+0.005,0.425),0.076,0.076,10,Shaper.PLAIN,Color("fff1cf"),true)
		_mark(m,2.0)

func _lantern(x: float,y: float,z: float,r: float) -> void:
	for q in [[r*0.82,0.1],[-r*0.92,0.1]]: s.tube(Vector3(x,y+q[0],z),Vector3(x,y+q[0]+r*q[1]*1.6,z),r*0.45,r*0.45,10,Shaper.GLOSS,GOLD,true)
	var n := _count()
	s.ell(Vector3(x,y,z),Vector3(r,r*0.86,r),14,8,Shaper.PLAIN,Color("d3291c"))
	_mark(n,1.3)
	s.tube(Vector3(x,y-r*0.9,z),Vector3(x,y-r*1.9,z),r*0.09,r*0.2,6,Shaper.PLAIN,Color("e0a03a"))

func _board(style: String,count: int,wide: float,h: float) -> void:
	var x := wide/2-0.04
	match style:
		"匾":  # 木匾、三道线脚的金边，上面一溜小瓦檐，两头挂灯笼
			_box(-x+0.01,0.03,0,x-0.01,h-0.03,0.05,Shaper.WOOD,Color.WHITE,0.35,true)   # 底板比框小一圈，侧面才不会和框叠在一起闪
			_frame(x,0.02,h-0.02,0.075,0,0.11,Shaper.GLOSS,GOLD,0.3)
			_frame(x-0.1,0.12,h-0.12,0.02,0,0.075,Shaper.GLOSS,GOLD,0.3)
			for a: float in [-1,1]:
				for b: float in [0.16,h-0.16]: _cut(PackedVector2Array([Vector2(a*(x-0.14),b),Vector2(a*(x-0.23),b+(0.09 if b<h/2 else -0.09)),Vector2(a*(x-0.32),b)]),0.04,0.07,GOLD,0.3)
			var tile := Color("4d5a5e")
			s.hexa([Vector3(-x-0.06,h-0.03,0),Vector3(x+0.06,h-0.03,0),Vector3(x+0.06,h-0.03,0.42),Vector3(-x-0.06,h-0.03,0.42),
				Vector3(-x-0.06,h+0.2,0),Vector3(x+0.06,h+0.2,0),Vector3(x+0.06,h+0.01,0.42),Vector3(-x-0.06,h+0.01,0.42)],Shaper.PLAIN,tile)
			var n := roundi(wide/0.21)
			for i in n+1:
				var a := lerpf(-x,x,float(i)/n)
				s.tube(Vector3(a,h+0.2,0),Vector3(a,h+0.01,0.44),0.045,0.045,8,Shaper.PLAIN,tile.lightened(0.12),true)
			s.tube(Vector3(-x-0.08,h+0.22,0.03),Vector3(x+0.08,h+0.22,0.03),0.055,0.055,8,Shaper.PLAIN,tile.darkened(0.2),true)
			_box(-x-0.04,h-0.1,0.3,x+0.04,h-0.04,0.36,Shaper.WOOD,Color("7a2a1c"))
			for a: float in [-1,1]:
				s.tube(Vector3(a*(x-0.22),h-0.05,0.3),Vector3(a*(x-0.22),h*0.66,0.3),0.008,0.008,4,Shaper.PLAIN,DARK)
				_lantern(a*(x-0.22),h*0.47,0.3,0.17*h/H)
		"斗方":  # 竹木条底子，一个字一块斜放的方牌
			_box(-x+0.01,0.02,0,x-0.01,h-0.02,0.03,Shaper.WOOD,Color("6b4a30"))
			for i in 7: _box(-x+0.01,0.05+i*(h-0.1)/7,0.02,x-0.01,0.05+(i+0.82)*(h-0.1)/7,0.06,Shaper.WOOD,s.vary(Color("c49a62"),0.08),0.22)
			for a: float in [-x,x-0.12]: _box(a,0,0,a+0.12,h,0.09,Shaper.WOOD,Color("5d3d26"))
			var step := _step(count,wide)
			var r := minf(step*0.55,h*0.53)
			for i in count:
				var o := Vector2((i-(count-1)/2.0)*step,h*0.5)
				_cut(PackedVector2Array([o+Vector2(r,0),o+Vector2(0,r),o+Vector2(-r,0),o+Vector2(0,-r)]),0.05,0.1,GOLD,0.35)
				var e := r-0.055
				_cut(PackedVector2Array([o+Vector2(e,0),o+Vector2(0,e),o+Vector2(-e,0),o+Vector2(0,-e)]),0.1,0.125,Color.WHITE,0.7,true)
			_lamps(x,h,3)
		"灯箱":  # 两头圆的吸塑灯箱
			_box(-x-0.02,0.0,0,x+0.02,h,0.02,Shaper.METAL,Color("70797e"))
			_cut(_pill(x,0.04,h-0.04,0.2),0.02,0.1,ALU)
			_cut(_pill(x-0.035,0.075,h-0.075,0.17),0.1,0.115,Color.WHITE,0.85,true)
		"霓虹":  # 黑底，两圈霓虹管，底下一排火苗
			_box(-x,0.01,0,x,h-0.01,0.05,Shaper.GLOSS,Color("17161a"))
			for q in [[0.05,Color.WHITE,true,2.6],[0.115,Color("ffd36a"),false,2.2]]:
				var p := _pill(x-q[0],0.02+q[0],h-0.02-q[0],0.14)
				var line := []
				for v in p: line.append(Vector3(v.x,v.y,0.085))
				line.append(line[0])
				_pipe(line,0.017,q[1],q[3],q[2])
			for a: float in [-1,1]:
				for i in 4: s.tube(Vector3(a*x*(0.2+i*0.25),h-0.07,0.04),Vector3(a*x*(0.2+i*0.25),h-0.07,0.09),0.012,0.012,5,Shaper.CHROME,STEEL)
			var n := roundi(wide/0.3)
			for i in n:
				var a := (i-(n-1)/2.0)*0.3
				var up := 0.13 if i%2 else 0.09
				_cut(PackedVector2Array([Vector2(a-0.1,0),Vector2(a+0.1,0),Vector2(a+0.07,up*0.6),Vector2(a+0.02,up),Vector2(a-0.03,up*0.55),Vector2(a-0.08,up*0.8)]),0.09,0.12,Color.WHITE,1.8,true)
		"木格":  # 竖木条，中间嵌一块素板
			_box(-x,0.02,0,x,h-0.02,0.02,Shaper.WOOD,Color("5f432c"))
			var n := roundi(wide/0.115)
			for i in n:
				var a := lerpf(-x,x,(i+0.5)/n)
				_box(a-0.034,0.02,0.02,a+0.034,h-0.02,0.075,Shaper.WOOD,s.vary(Color("b98a58"),0.1),0.18)
			_cut(_pill(x-0.13,0.1,h-0.08,0.09),0.07,0.115,Color.WHITE,0.6,true)
			for y: float in [0,h-0.045]: _box(-x-0.02,y,0,x+0.02,y+0.045,0.12,Shaper.METAL,DARK)
			_box(-x,-0.03,0.06,x,0,0.1,Shaper.PLAIN,Color("ffe2ad"),1.8)
		"波浪":  # 糖果色板，下沿一片片圆弧，点着圆点
			var p := PackedVector2Array([Vector2(x,h-0.02),Vector2(-x,h-0.02)])
			var n := roundi(wide/0.42)
			for i in n:
				for j in 7:
					if j==0 and i>0: continue
					p.append(Vector2(lerpf(-x,x,(i+j/6.0)/n),0.1-0.1*sin(j*PI/6)))
			_box(-x-0.02,h-0.05,0,x+0.02,h+0.02,0.12,Shaper.GLOSS,WHITE)
			_cut(p,0.0,0.075,Color.WHITE,0.6,true)
			for i in n:
				var a := lerpf(-x,x,(i+0.5)/n)
				_disc(a,0.085,0.045,0.07,0.085,WHITE,0.7)
				if i%3==0: _disc(a,h-0.13,0.028,0.07,0.082,WHITE.darkened(0.06),0.5)
			_lamps(x,h,2)
		"铅笔":  # 黑板、木框，底下横一支大铅笔
			_box(-x+0.01,0.03,0,x-0.01,h-0.02,0.045,Shaper.PLAIN,Color.WHITE,0.4,true)
			_frame(x,0.02,h-0.01,0.06,0,0.09,Shaper.WOOD,Color("b98a58"),0.15)
			var tip := x-0.05
			for q in [[-tip,-tip+0.12,Color("d9707a")],[-tip+0.12,-tip+0.24,ALU],[-tip+0.24,tip-0.3,Color("eeb52e")]]: s.tube(Vector3(q[0],0.07,0.13),Vector3(q[1],0.07,0.13),0.062,0.062,6,Shaper.GLOSS,q[2],true)
			s.tube(Vector3(tip-0.3,0.07,0.13),Vector3(tip-0.08,0.07,0.13),0.062,0.018,6,Shaper.WOOD,Color("e6c797"))
			s.tube(Vector3(tip-0.08,0.07,0.13),Vector3(tip,0.07,0.13),0.018,0.002,6,Shaper.PLAIN,DARK)
			_lamps(x,h,3)
		"发光字":  # 细竖纹金属板，一圈藏光的细框
			_box(-x,0.02,0,x,h-0.02,0.03,Shaper.GLOSS,Color(0.72,0.72,0.72),0.15,true)
			var n := roundi(wide/0.14)
			for i in n:
				var a := lerpf(-x,x,(i+0.5)/n)
				_box(a-0.058,0.03,0.03,a+0.058,h-0.03,0.05,Shaper.GLOSS,Color.WHITE,0.22,true)
			_frame(x-0.09,0.12,h-0.08,0.022,0.05,0.075,Shaper.PLAIN,Color("ffe3ae"),2.0)
			_box(-x-0.02,h-0.03,0,x+0.02,h+0.03,0.18,Shaper.METAL,GOLD.darkened(0.25))
			_box(-x,-0.01,0,x,0.025,0.14,Shaper.METAL,GOLD.darkened(0.25))
		"瓦楞":  # 彩钢瓦，下沿黄黑警示条，角上螺栓
			var n := roundi(wide/0.2)
			for i in n:
				var a := lerpf(-x,x,float(i)/n)
				var b := lerpf(-x,x,(i+1.0)/n)
				var m := _count()
				for q in [[0.0,0.3,0.02,0.02],[0.3,0.45,0.02,0.07],[0.45,0.85,0.07,0.07],[0.85,1.0,0.07,0.02]]:
					var u := lerpf(a,b,q[0])
					var v := lerpf(a,b,q[1])
					s.quad(Vector3(u,0.12,q[2]),Vector3(v,0.12,q[3]),Vector3(v,h,q[3]),Vector3(u,h,q[2]),Vector3(q[2]-q[3],0,v-u).normalized(),Shaper.METAL,Color.WHITE)
				_mark(m,0.45,true)
			_box(-x,0.02,0,x,0.13,0.085,Shaper.PLAIN,Color("e8b921"),0.3)
			var k := roundi(wide/0.26)
			for i in k:
				var a := lerpf(-x,x-0.2,float(i)/(k-1))
				_cut(PackedVector2Array([Vector2(a+0.002,0.023),Vector2(a+0.1,0.023),Vector2(a+0.188,0.127),Vector2(a+0.09,0.127)]),0.08,0.09,Color("1f2022"))
			_box(-x-0.02,h-0.04,0,x+0.02,h+0.02,0.1,Shaper.METAL,STEEL)
			for a: float in [-1,1]:
				for y: float in [0.22,h-0.12]: s.tube(Vector3(a*(x-0.08),y,0.06),Vector3(a*(x-0.08),y,0.1),0.028,0.028,6,Shaper.CHROME,STEEL,true)
			_lamps(x,h,2)
		"理发":  # 两头红白蓝斜条
			_box(-x+0.01,0.02,0,x-0.01,h-0.02,0.05,Shaper.GLOSS,Color.WHITE,0.55,true)
			var y0 := 0.02
			var y1 := h-0.02
			for a: float in [-1,1]:
				var left := a*x if a<0 else x-0.42
				_box(left,y0,0.04,left+0.42,y1,0.065,Shaper.GLOSS,WHITE,0.8)
				for i in 7:
					var y := y0-0.42+i*(y1-y0+0.42)/7.0
					var band := PackedVector2Array([Vector2(left,y),Vector2(left+0.42,y+0.42),Vector2(left+0.42,y+0.51),Vector2(left,y+0.09)])
					for piece in Geometry2D.intersect_polygons(band,PackedVector2Array([Vector2(left,y0),Vector2(left+0.42,y0),Vector2(left+0.42,y1),Vector2(left,y1)])):
						_cut(piece,0.06,0.075,Color("c8322d") if i%2 else Color("2c559c"),0.9)
				_box(left-0.015,y0,0.03,left+0.015,y1,0.095,Shaper.CHROME,ALU)
				_box(left+0.405,y0,0.03,left+0.435,y1,0.095,Shaper.CHROME,ALU)
			for y: float in [0,h-0.035]: _box(-x-0.02,y,0,x+0.02,y+0.035,0.1,Shaper.CHROME,ALU)
		"条纹":  # 便利店那种白灯箱，上下几道通长色带
			_box(-x-0.01,0,0,x+0.01,h,0.08,Shaper.GLOSS,ALU)
			_box(-x+0.02,0.02,0.07,x-0.02,h-0.02,0.095,Shaper.GLOSS,Color("f6f4ec"),0.8)
			_box(-x+0.025,h*0.74,0.09,x-0.025,h-0.025,0.1,Shaper.GLOSS,Color.WHITE,0.9,true)
			_box(-x+0.025,h*0.69,0.09,x-0.025,h*0.725,0.1,Shaper.GLOSS,Color("f0962a"),1.0)
			_box(-x+0.025,0.025,0.09,x-0.025,h*0.13,0.1,Shaper.GLOSS,Color.WHITE,0.9,true)
			_box(-x+0.025,h*0.15,0.09,x-0.025,h*0.185,0.1,Shaper.GLOSS,Color("f0962a"),1.0)
		_:  # 素：深色石板，一道细白框，不打灯
			_box(-x,0.02,0,x,h-0.02,0.05,Shaper.PLAIN,Color.WHITE,0.25,true)
			_frame(x-0.07,0.09,h-0.09,0.018,0.04,0.065,Shaper.PLAIN,Color("cfcbc0"),0.25)

# 圆底的图标，半径 0.38，原点在圆心，贴在 z=0。侧挂的圆牌也用它
func _icon(name: String) -> void:
	_disc(0,0,0.385,0,0.045,GOLD.lightened(0.1),0.5)
	_disc(0,0,0.355,0.045,0.055,Color("fbf5e6"),0.85)
	var z := 0.055
	var e := 0.085
	var red := Color("cf3a2a")
	var ink := Color("2d3a44")
	match name:
		"十字": _cut(PackedVector2Array([Vector2(-0.08,-0.24),Vector2(0.08,-0.24),Vector2(0.08,-0.08),Vector2(0.24,-0.08),Vector2(0.24,0.08),Vector2(0.08,0.08),Vector2(0.08,0.24),Vector2(-0.08,0.24),Vector2(-0.08,0.08),Vector2(-0.24,0.08),Vector2(-0.24,-0.08),Vector2(-0.08,-0.08)]),z,e+0.03,Color("1a9a55"),1.4)
		"火":
			_cut(PackedVector2Array([Vector2(-0.1,-0.26),Vector2(0.1,-0.26),Vector2(0.21,-0.12),Vector2(0.2,0.04),Vector2(0.12,0.14),Vector2(0.1,0.05),Vector2(0.03,0.29),Vector2(-0.07,0.12),Vector2(-0.12,0.18),Vector2(-0.21,0.0),Vector2(-0.2,-0.14)]),z,e,Color("e0391f"),1.5)
			_cut(PackedVector2Array([Vector2(-0.05,-0.24),Vector2(0.06,-0.24),Vector2(0.12,-0.12),Vector2(0.03,0.07),Vector2(-0.03,-0.03),Vector2(-0.1,-0.08)]),e,e+0.02,Color("ffc037"),1.8)
		"杯":
			_cut(PackedVector2Array([Vector2(-0.11,-0.25),Vector2(0.11,-0.25),Vector2(0.16,0.09),Vector2(-0.16,0.09)]),z,e,Color("c98a55"),0.7)
			_cut(PackedVector2Array([Vector2(-0.13,-0.1),Vector2(0.13,-0.1),Vector2(0.147,0.01),Vector2(-0.147,0.01)]),e,e+0.012,WHITE,0.8)
			_cut(_pill(0.185,0.09,0.14,0.02),z,e+0.02,Color("6a4027"),0.5)
			_pipe([Vector3(0.02,0.13,0.08),Vector3(0.09,0.3,0.08)],0.018,red,0.8)
			for i in 5: _disc(-0.07+i*0.035,-0.2+(i%2)*0.035,0.018,e,e+0.012,Color("3a241a"))
		"剪刀":
			for a: float in [-1,1]:
				_cut(PackedVector2Array([Vector2(a*0.02,-0.05),Vector2(-a*0.03,-0.04),Vector2(-a*0.15,0.27),Vector2(-a*0.1,0.23)]),z,e+a*0.008,STEEL.darkened(0.15),0.4)
				_ring(a*0.1,-0.16,0.075,0.08,0.02,red,0.7)
			_disc(0,-0.03,0.022,e,e+0.02,ink)
		"花":
			_pipe([Vector3(0,-0.29,0.07),Vector3(0.01,0,0.07)],0.016,Color("4c8a3f"),0.5)
			_cut(PackedVector2Array([Vector2(0.01,-0.24),Vector2(0.11,-0.2),Vector2(0.17,-0.1),Vector2(0.06,-0.13)]),z,e-0.01,Color("4c8a3f"),0.6)
			for i in 6: _cut(_round(Vector2(0,0.05)+Vector2.from_angle(i*TAU/6)*0.115,Vector2(0.075,0.075),12),z,e+0.002*(i%2),Color("e4577f"),0.9)
			_disc(0,0.05,0.068,e,e+0.02,Color("f3c33c"),1.0)
		"果":
			_disc(0,-0.02,0.24,z,e,Color("ef8420"),0.9)
			_disc(0,-0.02,0.205,e,e+0.006,Color("ffe9c4"),0.9)
			for i in 8:
				var a := i*TAU/8
				var o := Vector2(0,-0.02)+Vector2.from_angle(a+PI/8)*0.025
				_cut(PackedVector2Array([o,o+Vector2.from_angle(a+0.08)*0.155,o+Vector2.from_angle(a+PI/8)*0.165,o+Vector2.from_angle(a+PI/4-0.08)*0.155]),e,e+0.015,Color("f79a2e"),1.0)
			_cut(PackedVector2Array([Vector2(0.02,0.2),Vector2(0.1,0.29),Vector2(0.22,0.28),Vector2(0.13,0.2)]),z,e,Color("4f9a3c"),0.8)
		"爪":
			_cut(_round(Vector2(0,-0.09),Vector2(0.135,0.11)),z,e,Color("8a5a3a"),0.6)
			for q in [[-0.18,0.05],[-0.07,0.15],[0.07,0.15],[0.18,0.05]]: _cut(_round(Vector2(q[0],q[1]),Vector2(0.05,0.07),14),z,e,Color("8a5a3a"),0.6)
		"衣架":
			_pipe([Vector3(-0.03,0.2,0.08),Vector3(0,0.24,0.08),Vector3(0.04,0.21,0.08),Vector3(0.03,0.16,0.08),Vector3(0,0.13,0.08),Vector3(0,0.07,0.08)],0.016,ink,0.4)
			_pipe([Vector3(0,0.07,0.08),Vector3(-0.25,-0.09,0.08),Vector3(-0.23,-0.13,0.08),Vector3(0.23,-0.13,0.08),Vector3(0.25,-0.09,0.08),Vector3(0,0.07,0.08)],0.022,Color("a87443"),0.5)
		"纸":
			_cut(PackedVector2Array([Vector2(-0.16,-0.22),Vector2(0.16,-0.22),Vector2(0.16,0.12),Vector2(0.06,0.22),Vector2(-0.16,0.22)]),z,e,Color("2f74b5"),0.7)
			_cut(PackedVector2Array([Vector2(0.06,0.22),Vector2(0.06,0.12),Vector2(0.16,0.12)]),e,e+0.01,Color("bcd6ec"),0.8)
			for i in 4: _box(-0.11,-0.16+i*0.075,e,0.11 if i%2 else 0.05,-0.135+i*0.075,e+0.01,Shaper.PLAIN,WHITE,0.8)
		"球":
			_disc(0,0,0.24,z,e,Color("df7a2b"),0.8)
			_pipe([Vector3(0,-0.24,e),Vector3(0,0.24,e)],0.011,ink)
			_pipe([Vector3(-0.24,0,e),Vector3(0.24,0,e)],0.011,ink)
			for a: float in [-1,1]: _pipe(range(9).map(func(i): return Vector3(a*(0.27-cos((i-4)*0.24)*0.17),sin((i-4)*0.24)*0.21,e)),0.011,ink)
		"音符":
			for a: float in [-0.12,0.12]:
				_cut(_round(Vector2(a-0.035,-0.16),Vector2(0.065,0.05),14),z,e,ink,0.4)
				_box(a+0.005,-0.16,z,a+0.03,0.17,e,Shaper.GLOSS,ink,0.4)
			_cut(PackedVector2Array([Vector2(-0.115,0.1),Vector2(0.15,0.15),Vector2(0.15,0.23),Vector2(-0.115,0.18)]),z,e,ink,0.4)
		"书":
			for a: float in [-1,1]:
				_cut(PackedVector2Array([Vector2(0,-0.17),Vector2(a*0.26,-0.11),Vector2(a*0.26,0.2),Vector2(0,0.14)]),z,e,Color("2f74b5") if a<0 else red,0.7)
				_cut(PackedVector2Array([Vector2(a*0.01,-0.125),Vector2(a*0.225,-0.075),Vector2(a*0.225,0.215),Vector2(a*0.01,0.165)]),e,e+0.012,WHITE,0.8)
				for i in 3: _cut(PackedVector2Array([Vector2(a*0.05,-0.05+i*0.065),Vector2(a*0.19,-0.017+i*0.065),Vector2(a*0.19,0.0+i*0.065),Vector2(a*0.05,-0.033+i*0.065)]),e+0.01,e+0.018,ink)
		"碗":
			_cut(_round(Vector2(0,0),Vector2(0.24,0.22),14,PI,TAU),z,e+0.01,red,0.7)
			_box(-0.09,-0.25,z,0.09,-0.2,e,Shaper.GLOSS,red.darkened(0.2),0.5)
			_box(-0.26,-0.015,z,0.26,0.02,e+0.02,Shaper.GLOSS,GOLD,0.6)
			for i in 3: _pipe(range(7).map(func(j): return Vector3(-0.12+i*0.12+sin(j*1.1)*0.022,0.06+j*0.03,0.075)),0.012,Color("c98a55"),0.5)
		"手机":
			_cut(_pill(0.13,-0.24,0.24,0.035),z,e,ink)
			_box(-0.11,-0.185,e,0.11,0.2,e+0.008,Shaper.GLOSS,Color("4ab3d8"),1.4)
			for i in 6: _box(-0.085+(i%3)*0.065,0.08-floorf(i/3.0)*0.08,e+0.006,-0.04+(i%3)*0.065,0.125-floorf(i/3.0)*0.08,e+0.014,Shaper.GLOSS,[red,GOLD,WHITE][i%3],1.2)
			_disc(0,-0.213,0.016,e,e+0.01,WHITE)
		"眼镜":
			for a: float in [-1,1]:
				_disc(a*0.145,0,0.1,z,z+0.012,Color("bcdbe8"),0.8)
				_ring(a*0.145,0,0.11,0.085,0.021,ink,0.3)
				_pipe([Vector3(a*0.25,0.03,0.08),Vector3(a*0.31,0.07,0.07)],0.018,ink)
			_pipe([Vector3(-0.045,0.02,0.09),Vector3(0,0.05,0.09),Vector3(0.045,0.02,0.09)],0.016,ink)
		"洗衣机":
			_cut(_pill(0.21,-0.24,0.24,0.03),z,e,Color("4d8fc4"),0.6)
			_disc(0,-0.04,0.155,e,e+0.015,WHITE,0.8)
			_disc(0,-0.04,0.12,e+0.015,e+0.02,Color("79c3e6"),1.1)
			for q in [[-0.04,-0.08,0.035],[0.05,-0.05,0.025],[0.0,0.0,0.02]]: _disc(q[0],q[1],q[2],e+0.02,e+0.03,WHITE,1.0)
			_disc(0.14,0.18,0.022,e,e+0.015,red)
			_box(-0.17,0.165,e,0.03,0.2,e+0.01,Shaper.GLOSS,WHITE,0.6)
		"帘":
			s.tube(Vector3(-0.27,0.19,0.08),Vector3(0.27,0.19,0.08),0.018,0.018,8,Shaper.GLOSS,GOLD,true)
			for a: float in [-1,1]:
				for i in 3:
					var x := a*(0.05+i*0.07)
					_cut(PackedVector2Array([Vector2(x,0.18),Vector2(x+a*0.07,0.18),Vector2(a*(0.19+i*0.02),-0.03),Vector2(x*0.4+a*0.16,-0.22),Vector2(x*0.4+a*0.11,-0.22),Vector2(a*(0.17+i*0.02),-0.03)]),z,e+0.004*i,Color("7a4a8c").lightened(i*0.12),0.6)
		"月":
			var p := _round(Vector2(-0.02,0),Vector2(0.23,0.23),18,deg_to_rad(60),deg_to_rad(300))
			var q := _round(Vector2(0.08,0),Vector2(0.2,0.2),16,deg_to_rad(276),deg_to_rad(84))
			p.append_array(q)
			_cut(p,z,e,Color("d99a2c"),1.3)
			for v in [[0.14,0.09,0.06],[0.21,-0.06,0.04]]:
				var star := PackedVector2Array()
				for i in 10: star.append(Vector2(v[0],v[1])+Vector2.from_angle(PI/2+i*PI/5)*v[2]*(1.0 if i%2==0 else 0.42))
				_cut(star,z,e,Color("d99a2c"),1.5)
		"钻":
			var gem := Color("56b4d6")
			_cut(PackedVector2Array([Vector2(0,-0.24),Vector2(0.25,0.06),Vector2(0.15,0.18),Vector2(-0.15,0.18),Vector2(-0.25,0.06)]),z,e,gem,1.0)
			_cut(PackedVector2Array([Vector2(0,-0.22),Vector2(0.09,0.06),Vector2(-0.09,0.06)]),e,e+0.012,gem.lightened(0.45),1.2)
			for a: float in [-1,1]: _cut(PackedVector2Array([Vector2(a*0.09,0.07),Vector2(a*0.22,0.07),Vector2(a*0.14,0.165)]),e,e+0.012,gem.lightened(0.25),1.1)
			_cut(PackedVector2Array([Vector2(-0.08,0.07),Vector2(0.08,0.07),Vector2(0,0.165)]),e,e+0.012,gem.lightened(0.6),1.2)
		"鞋":
			_cut(PackedVector2Array([Vector2(-0.26,-0.1),Vector2(0.27,-0.1),Vector2(0.27,-0.04),Vector2(0.2,0.01),Vector2(0.06,0.05),Vector2(-0.03,0.16),Vector2(-0.1,0.1),Vector2(-0.2,0.12),Vector2(-0.26,0.17)]),z,e,Color("2f74b5"),0.7)
			_cut(_pill(0.28,-0.16,-0.09,0.03),z,e+0.012,WHITE.darkened(0.15),0.7)
			for i in 3: _pipe([Vector3(-0.01+i*0.05,0.07-i*0.025,e),Vector3(0.05+i*0.05,0.1-i*0.03,e)],0.01,WHITE,0.7)
			_cut(PackedVector2Array([Vector2(-0.2,-0.05),Vector2(0.02,-0.02),Vector2(0.1,0.03),Vector2(-0.06,0.01)]),e,e+0.01,Color("f0962a"),0.9)
		"钱":
			_disc(0,0,0.24,z,e,Color("d8a437"),1.0)
			_ring(0,0,0.21,e,0.012,Color("8c6218"))
			_cut(PackedVector2Array([Vector2(-0.07,-0.07),Vector2(0.07,-0.07),Vector2(0.07,0.07),Vector2(-0.07,0.07)]),e,e+0.01,Color("5a3f12"))
		"屏":
			_cut(_pill(0.26,-0.1,0.2,0.03),z,e,ink)
			_box(-0.225,-0.065,e,0.225,0.165,e+0.008,Shaper.GLOSS,Color("7d5cff"),1.6)
			_cut(PackedVector2Array([Vector2(-0.05,-0.01),Vector2(0.09,0.05),Vector2(-0.05,0.11)]),e+0.006,e+0.018,WHITE,1.6)
			_box(-0.03,-0.17,z,0.03,-0.1,e,Shaper.GLOSS,ink)
			_cut(_pill(0.13,-0.21,-0.17,0.018),z,e,ink)
		"齿轮":
			var p := PackedVector2Array()
			for i in 10:
				for q in [[0.0,0.19],[0.12,0.26],[0.38,0.26],[0.5,0.19]]: p.append(Vector2.from_angle((i+q[0])*TAU/10)*q[1])
			_cut(p,z,e,Color("4d6b80"),0.5)
			_disc(0,0,0.1,e,e+0.006,Color("fbf5e6"),0.8)
			_disc(0,0,0.055,e,e+0.02,Color("e0a32c"),0.8)

# 侧挂在墙上的牌子，原点贴墙，往外挑到 0.85 米，两面都看得见
func _blade(name: String) -> void:
	var arm := func(y: float) -> void: s.box(-0.02,y-0.02,0,0.02,y+0.02,0.86,Shaper.METAL,DARK)
	match name:
		"圆牌":
			arm.call(0.5)
			for z: float in [0.32,0.76]: s.tube(Vector3(0,0.5,z),Vector3(0,0.3,z),0.008,0.008,4,Shaper.METAL,DARK)
			var n := _count()
			s.tube(Vector3(-0.055,0,0.54),Vector3(0.055,0,0.54),0.42,0.42,24,Shaper.GLOSS,Color.WHITE,true)
			_mark(n,0.8,true)
			_pipe([Vector3(0,0.5,0.06),Vector3(0,0.62,0.02)],0.012,DARK)
		"幌子":  # 布幌，上下各一根木杆
			arm.call(0.78)
			for y: float in [0.72,-0.72]: s.tube(Vector3(0,y,0.2),Vector3(0,y,0.84),0.022,0.022,8,Shaper.WOOD,Color("7a5232"),true)
			var n := _count()
			s.box(-0.012,-0.72,0.25,0.012,0.72,0.79,Shaper.PLAIN,Color.WHITE)
			_mark(n,0.35,true)
			for z: float in [0.27,0.75]: s.box(-0.016,-0.7,z,0.016,0.7,z+0.02,Shaper.PLAIN,GOLD)
			for i in 9: s.tube(Vector3(0,-0.73,0.28+i*0.06),Vector3(0,-0.9,0.28+i*0.06),0.012,0.018,5,Shaper.PLAIN,GOLD)
		"灯笼串":
			arm.call(0.78)
			s.tube(Vector3(0,0.78,0.55),Vector3(0,-0.5,0.55),0.008,0.008,4,Shaper.PLAIN,DARK)
			for i in 3: _lantern(0,0.5-i*0.5,0.55,0.2)
		_:
			var n := _count()
			s.box(-0.085,-0.75,0.22,0.085,0.75,0.82,Shaper.GLOSS,Color.WHITE)
			_mark(n,0.75,true)
			for y: float in [-0.78,0.74]: s.box(-0.11,y,0.19,0.11,y+0.05,0.85,Shaper.GLOSS,ALU)
			for z: float in [0.19,0.82]: s.box(-0.11,-0.75,z,0.11,0.75,z+0.03,Shaper.GLOSS,ALU)
			for y: float in [-0.5,0.5]: s.box(-0.025,y-0.025,0,0.025,y+0.025,0.22,Shaper.METAL,DARK)
