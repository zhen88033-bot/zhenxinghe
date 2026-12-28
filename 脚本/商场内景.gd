extends "res://脚本/沿街陈设.gd"
## 能走进去的商场。原点在正门，朝 -Z 进门，四层，层高 5.2 米；哪座商场都用这一套，只按宽深增减铺位。
## 一层的样子（俯视，从正门往里）：前排铺子 0～-8.25，大厅 -8.25～-28（正中是中庭，两翼各一个挑空），后排铺子和主力店 -28 往里。
## 铺子就是沿街那二十五种店（沿街陈设.gd），近的几家整间搭好，店员顾客归 沿街店面.gd 管；大厅里能玩的、来逛的人在 商场活动.gd。
## 光在 着色器/商场.gdshaderinc 里按商场坐标现算，挪灯、改挑空要两边一起改。
const GOLD := Color("c8a064")
const STONE := Color("d9d0c2")
const PALE := Color("ece6dc")
const DARK := Color("33373b")
const JADE := Color("21484a")
const WALNUT := Color("7d5638")
const H := 5.2
const LEVELS := 4
const FRONT := -8.25
const BACK := -28.0
const REAR := -36.1                          ## 后排铺子到哪儿为止
const HUB := 18.2                            ## 主力店的半宽
const VOID := Rect2(-8,-25,16,14)            ## 中庭
const BRIDGE := Rect2(-5.4,-14.6,10.8,3.6)   ## 三楼接上二楼扶梯的那块平台
const WELL := Rect2(22,-21.5,24,7)           ## 右翼的挑空，左翼对称
const RUN := 10.4                            ## 一部扶梯水平多长
const SPEED := 0.6                           ## 扶梯多快，水平方向，米每秒；梯级的动画见着色器 stir() 的 10
const LANE := 0.62                            ## 扶梯净宽的一半
const HUBS := ["星河冰场","跃动电玩城","云朵儿童乐园","星河影城"]
## 每层招些什么店：店名决定卖什么，见 沿街内景.gd 的 layout()
const TENANTS := [
	["山茶咖啡","草原珠宝","蓝鲸电脑","花间鲜花","青禾眼镜","麦香烘焙","星选手机","云朵茶叶","星河便利","月光珠宝","北疆药房","一杯奶茶"],
	["云裳服饰","木与棉女装","NORTH 运动鞋","青野男装","SOLE 皮鞋","南枝女装","剪影美发","白桦服饰","步履鞋店","指尖美甲","驼铃男装","晨光眼镜"],
	["小满童装","北疆书屋","星火文具","知音琴行","毛球宠物","青禾窗帘","小鹿童装","长河书店","彩虹文具","花房鲜花","暖家窗帘","体育用品"],
	["草原火锅","清汤拉面","月城烧麦","炭火烤肉","一杯奶茶","老街焙子","蒙古包茶叶","家常炒菜","山城火锅","莜面人家","山茶咖啡","羊杂小馆"]]
var pc_stock := preload("res://脚本/电脑陈设.gd").new()
var stock              # 沿街内景.gd 那份做好了的铺子陈设
var kit := {}          # 名字 -> [不动的网格, 会动的网格]
var living := ShaderMaterial.new()
var screens := {}
var jobs := []
var root_node: Node3D
var body: StaticBody3D     # 地、墙、栏杆
var seats_body: StaticBody3D   # 椅子，坐上去时只对它免碰撞
var steps := []            # 扶梯 {from, to, floor, up}，都是商场坐标，行人照它走
var benches := []          # 能坐的 [坐哪儿, 朝向]
var shops := []            # 铺位，字段和 沿街内景.gd 的开间一样
var marks := {}            # 主力店里的点位，商场活动.gd 照它放
var insides := []          # 每层铺子的屋里，离得远的那几层不画
var width := 0.0
var depth := 0.0
var salt := 0
var far := 0.0             # 主力店的后墙在哪儿
var _place := Transform3D()

func _init() -> void:
	super()
	paint = ShaderMaterial.new()
	paint.shader = preload("res://着色器/商场.gdshader")
	accent = JADE
	living.shader = preload("res://着色器/商场动.gdshader")
	for m in [paint,living]: m.set_shader_parameter("sheet",preload("res://资源/贴图/店贴画.png"))

# ───────── 做好就一直用的模型 ─────────
## box() 贴着地的不画底面。从底下看得见的用这个
func whole(x: float,y: float,z: float,w: float,h: float,d: float,c: Color,mat := Shaper.PLAIN) -> void:
	s.push(Transform3D(Basis.IDENTITY,Vector3(0,y-1,0)))
	box(x,1,z,w,h,d,c,mat)
	s.pop()

func piece(key: String,draw: Callable) -> Array:
	if not kit.has(key):
		s = Shaper.new(absi(hash(key)))
		molds = {}
		moving = {}
		haze = []
		fine = true
		draw.call()
		kit[key] = [finish() if s.surf else null,_stir_mesh(stirred(),living)]
		molds = {}
	return kit[key]

func stand(parent: Node3D,key: String,draw: Callable,t := Transform3D.IDENTITY,reach := 70.0) -> Node3D:
	var o := Node3D.new()
	o.transform = t
	parent.add_child(o)
	for m in piece(key,draw):
		if not m: continue
		put(o,m).visibility_range_end = reach
	return o

func warm() -> void:
	if kit: return
	for i in 6: piece("门脸%d" % i,front.bind(i))
	piece("扶梯",escalator)
	for k in [1,2]: piece("梯级%d" % k,treads.bind(k))
	piece("花坛",planter)
	piece("服务台",desk)
	piece("星河",mobile)
	piece("垂幔",banner)
	piece("街机",cabinet.bind(0))
	piece("娃娃机",claw_box)
	piece("影厅椅",cinema_seat)
	piece("扭蛋机",gashapon)
	piece("冰淇淋车",ice_cart)
	for c in 5: piece("海洋球%d" % c,sphere.bind(c))
	# 四家主力店各要几十毫秒，加载时先按常见的进深做好
	root_node = Node3D.new()
	body = StaticBody3D.new()
	seats_body = StaticBody3D.new()
	root_node.add_child(body)
	root_node.add_child(seats_body)
	far = -47.4
	for draw: Callable in [rink,arcade,playground,cinema]: draw.call()
	jobs.clear()
	benches.clear()
	marks = {}
	root_node.free()
	root_node = null

## 主力店的模型只跟进深有关，做过一回就留着；再开张时照样走一遍摆碰撞和点位，画的那份不重做
class Mute extends Shaper:
	func _surface(_mat: int) -> Dictionary: return {p=PackedVector3Array(),n=PackedVector3Array(),c=PackedColorArray(),u=PackedVector2Array(),s=PackedVector2Array()}
	func v(_p: Vector3,_n: Vector3,_c: Color,_mat: int,_u := 0.0,_w := 0.0,_sway := 0.0) -> void: pass
	func patch(_a: Vector3,_b: Vector3,_c: Vector3,_d: Vector3,_na: Vector3,_nb: Vector3,_nc: Vector3,_nd: Vector3,_color: Color,_mat: int) -> void: pass
	func quad(_a: Vector3,_b: Vector3,_c: Vector3,_d: Vector3,_n: Vector3,_mat: int,_color: Color,_uv := PackedVector2Array(),_sway := 0.0) -> void: pass
	func ell(_o: Vector3,_r: Vector3,_sides: int,_rings: int,_mat: int,_c: Color,_amp := 0.0) -> void: pass
	func lathe(_o: Vector3,_profile: Array,_sides: int,_mat: int,_c: Color) -> void: pass
	func tube(_a: Vector3,_b: Vector3,_r0: float,_r1: float,_sides: int,_mat: int,_c: Color,_capped := false,_cap_mat := -2,_cap_color := Color(0,0,0,0)) -> void: pass

var made := {}
func begin(key: String) -> Shaper: return Mute.new() if made.has([key,far]) else Shaper.new()
func done(key: String) -> Mesh:
	if not made.has([key,far]): made[[key,far]] = finish()
	return made[[key,far]]

func screen(show: int,seed_value: float,ratio: float,power := 1.0) -> ShaderMaterial:
	var key := [show,seed_value,ratio]
	if not screens.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://着色器/商场屏.gdshader")
		for q in [["show",show],["seed",seed_value],["ratio",ratio],["power",power]]: m.set_shader_parameter(q[0],q[1])
		screens[key] = m
	return screens[key]

func panel(parent: Node3D,t: Transform3D,w: float,h: float,mat: Material,reach := 90.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = QuadMesh.new()
	mi.mesh.size = Vector2(w,h)
	mi.material_override = mat
	mi.transform = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = reach
	parent.add_child(mi)
	return mi

## 铺子的门脸，4.2 米宽，用时按开间拉宽。门在正中，两边落地玻璃，上头一块灯箱
func front(i: int) -> void:
	var face: Color = [WALNUT,PALE,JADE,Color("8f4a35"),Color("3a3f45"),Color("cbb596")][i]
	var mat: int = [Shaper.WAINSCOT,Shaper.QUARTZ,Shaper.GLOSS,Shaper.GLOSS,Shaper.METAL,Shaper.QUARTZ][i]
	var metal: Color = [GOLD,DARK,GOLD,PALE,Color("b9c0c4"),DARK][i]
	for k: float in [-1,1]:
		box(k*2.03,0,0.10,0.14,4.9,0.36,PALE,Shaper.QUARTZ)
		box(k*1.945,0,0.12,0.03,4.9,0.34,metal,Shaper.METAL)
		box(k*1.33,0,0.05,1.20,0.14,0.14,metal.darkened(0.3),Shaper.METAL)
		for x: float in [0.75,1.91]: box(k*x,0.14,0.05,0.045,2.18,0.09,metal,Shaper.METAL)
		s.glass(Vector3(k*1.33-0.56,0.14,0.05),Vector3(k*1.33+0.56,0.14,0.05),Vector3(k*1.33+0.56,2.32,0.05),Vector3(k*1.33-0.56,2.32,0.05),Vector3.BACK)
		box(k*1.33,1.02,0.052,1.1,0.03,0.012,CREAM)   # 防撞条
	box(0,2.30,0.10,4.0,0.12,0.36,metal,Shaper.METAL)
	lamp(0,2.275,0.18,3.8,0.05)
	box(0,2.42,0.02,3.92,2.48,0.16,face,mat)
	box(0,2.98,0.12,3.30,1.02,0.10,DARK if i!=4 else Color("5b4630"),Shaper.GLOSS)
	for y: float in [2.93,4.0]:
		box(0,y,0.14,3.34,0.035,0.13,metal,Shaper.METAL)
		lamp(0,y+(0.035 if y<3 else -0.03),0.185,3.24,0.02)
	for j in 3: box(0,4.32+j*0.17,0.12,3.92,0.05,0.06,metal,Shaper.METAL)
	box(0,0,0.16,1.42,0.012,0.34,metal,Shaper.METAL)
	box(0,0.012,0.72,1.3,0.008,0.62,face.darkened(0.45),Shaper.WOOL)

## 扶梯的架子：低的那头在原点，往 -Z 升 5.2 米
func escalator() -> void:
	s.push(Transform3D(Basis(Vector3.RIGHT,atan(0.5)),Vector3(0,H/2,-RUN/2)))
	var l := Vector2(RUN,H).length()
	whole(0,-0.72,0,LANE*2+0.36,0.50,l,Color("d3d6d6"))
	whole(0,-0.735,0,0.10,0.02,l-0.6,LIGHT,Shaper.GLOW)
	for j in 9: whole(0,-0.73,(j-4)*l/9,LANE*2+0.38,0.52,0.02,STEEL.darkened(0.25))
	for k: float in [-1,1]:
		var x: float = k*(LANE+0.09)
		whole(x,-0.24,0,0.18,0.42,l,Color("c4cacd"),Shaper.METAL)
		lamp(x-k*0.095,0.10,0,0.012,l)
		s.glass(Vector3(x,0.18,-l/2),Vector3(x,0.18,l/2),Vector3(x,0.90,l/2),Vector3(x,0.90,-l/2),Vector3.RIGHT*k)
		box(x,0.90,0,0.09,0.06,l+0.05,INK,Shaper.GLOSS)
		lamp(x,0.885,0,0.05,l)
	s.pop()
	for end in 2:
		s.push(Transform3D(Basis(Vector3.UP,PI if end else 0.0),Vector3(0,H*end,-RUN*end)))
		box(0,0,0.55,LANE*2+0.36,0.016,1.5,Color("8d9599"),Shaper.METAL)
		for j in 11: box((j-5)*0.11,0.016,0.10,0.05,0.006,0.5,GOLD.darkened(0.2),Shaper.METAL)
		for k: float in [-1,1]:
			var x: float = k*(LANE+0.09)
			box(x,0,0.5,0.18,0.20,1.1,Color("c4cacd"),Shaper.METAL)
			s.glass(Vector3(x,0.2,0.0),Vector3(x,0.2,0.95),Vector3(x,0.96,0.95),Vector3(x,0.96,0.0),Vector3.RIGHT*k)
			box(x,0.96,0.46,0.09,0.06,1.0,INK,Shaper.GLOSS)
			s.path([Vector3(x,0.99,0.95),Vector3(x,0.95,1.08),Vector3(x,0.82,1.16),Vector3(x,0.62,1.17),Vector3(x,0.44,1.08),Vector3(x,0.36,0.95)],0.042,8,Shaper.GLOSS,INK)
		s.pop()

func treads(k: int) -> void:
	for i in 32: alive(10,k,Vector3(0,i*0.1625,-i*0.325),func():
		box(0,i*0.1625-0.19,-(i+0.5)*0.325,LANE*2-0.02,0.19,0.325,Color("444b50"),Shaper.METAL)
		for z: float in [0.0,1.0]: box(0,i*0.1625-0.012,-(i+0.06+z*0.88)*0.325,LANE*2-0.03,0.014,0.022,Color("d8b23a"))
		for j in 9: box((j-4)*0.13,i*0.1625-0.006,-(i+0.5)*0.325,0.055,0.008,0.27,Color("7d868b"),Shaper.METAL))

## 花坛带一圈木凳，中间一棵棕榈
func planter() -> void:
	box(0,0,0,2.5,0.10,2.5,DARK,Shaper.METAL)
	box(0,0.10,0,1.7,0.62,1.7,PALE,Shaper.QUARTZ)
	box(0,0.70,0,1.5,0.04,1.5,Color("4a3828"))
	lamp(0,0.06,1.24,2.3,0.03)
	lamp(0,0.06,-1.24,2.3,0.03)
	for k: float in [-1,1]:
		for j in 4:   # 木条凳面
			box(0,0.42,k*(0.95+j*0.10),2.5,0.045,0.085,WALNUT.lightened(0.18),Shaper.WOOD)
			box(k*(0.95+j*0.10),0.42,0,0.085,0.045,1.72,WALNUT.lightened(0.18),Shaper.WOOD)
		for x: float in [-1.1,1.1]: box(x,0.1,k*1.10,0.06,0.32,0.34,DARK,Shaper.METAL)
	for i in 40:
		var a := i*2.4
		var r := 0.12+0.6*sqrt(i/40.0)
		frond(Vector3(cos(a)*r,0.72,sin(a)*r)*Vector3(0.95,1,0.95),Vector3(cos(a*1.7)*0.5,1,sin(a*1.7)*0.5),0.42+0.2*(i%3),0.13,Color("4f8246").lightened(i%5*0.05),0.2)
	var pts := []
	for i in 7: pts.append(Vector3(0.10*sin(i*0.5),0.7+i*0.36,0.06*sin(i*0.8)))
	s.path(pts,0.075,9,Shaper.WOOD,Color("8a6a4a"))
	for i in 9: s.lathe(Vector3(0.10*sin(i*0.38),0.75+i*0.25,0.05*sin(i*0.6)),[[0.078,0],[0.092,0.05],[0.076,0.07]],9,Shaper.PLAIN,Color("6f5238"))
	var top: Vector3 = pts[-1]
	for i in 15:   # 羽状的大叶：一根梗，两边一片片小叶
		var a := i*2.4
		var up := 0.95-0.075*i
		var d := Vector3(cos(a),up,sin(a)).normalized()
		var q := top
		for j in 7:
			d = (d+Vector3.DOWN*0.16).normalized()
			var next := q+d*0.19
			s.tube(q,next,0.012-0.0012*j,0.011-0.0012*j,4,Shaper.PLAIN,Color("6f9a4e"))
			var side := d.cross(Vector3.UP).normalized()
			for k: float in [-1,1]: frond(next,(side*k+d*0.65-Vector3.UP*0.12),0.40-0.032*j,0.055,Color("4c8a46").lightened((i+j)%4*0.05),0.18)
			q = next

## 一楼的服务台：两头是圆的
func desk() -> void:
	for k: float in [-1,1]:
		tube(k*1.8,0,0,0.70,0.98,JADE,24)
		tube(k*1.8,0.98,0,0.78,0.07,PALE,24,Shaper.QUARTZ)
		box(k*0.85,1.05,0.05,0.10,0.22,0.12,INK)
		box(k*0.85,1.22,0.05,0.58,0.36,0.04,INK,Shaper.GLOSS)
		label("收银",k*0.85,1.24,0.028,0.52,0.31,SHINE)
	box(0,0,0.35,3.6,0.98,0.70,JADE,Shaper.WAINSCOT)
	box(0,0.98,0.30,3.6,0.07,0.96,PALE,Shaper.QUARTZ)
	lamp(0,0.10,0.71,3.5,0.03)
	lamp(0,0.92,0.72,3.5,0.03)
	vase(-0.1,1.05,0.4)

## 中庭顶上吊着的星河：一圈圈金球和纸鹤，慢慢转
func mobile() -> void:
	alive(1,9,Vector3.ZERO,func():
		for i in 96:
			var a := i*0.42
			var r := 1.0+3.6*fmod(i*0.618,1.0)
			var y := -0.6-2.0*fmod(i*0.387,1.0)
			var o := Vector3(cos(a)*r,y,sin(a)*r)
			rod(o,Vector3(o.x,0.4,o.z),0.004,STEEL,3)
			if i%3==0:   # 纸鹤
				var d := Vector3(-sin(a),0,cos(a))
				var c := [PALE,Color("e2b24e"),Color("c8503c")][i/3%3] as Color
				var w := Vector3(cos(a),0.35,sin(a))
				for k: float in [1,-1]:
					var v := Vector3(cos(a)*k,0.45,sin(a)*k)
					for n: float in [1,-1]: s.v(o+d*0.12,Vector3.UP*n,c,0); s.v(o-d*0.12,Vector3.UP*n,c,0); s.v(o+v*0.36,Vector3.UP*n,c,0)
				for q in [[d*0.12,d*0.34+Vector3.UP*0.14],[-d*0.12,-d*0.36+Vector3.UP*0.08]]: s.tube(o+q[0],o+q[1],0.03,0.004,4,Shaper.PLAIN,c)
			else: s.ell(o,Vector3.ONE*(0.05+0.05*(i%4)),10,6,Shaper.GLOW if i%5==1 else Shaper.CHROME,LIGHT if i%5==1 else GOLD))

func banner() -> void:
	alive(8,16,Vector3.ZERO,func():
		for j in 9: for k: float in [1,-1]:
			var c := Color("b8402f").lerp(Color("d98a3c"),j/9.0)
			s.quad(Vector3(-0.55,-j*0.55,0),Vector3(0.55,-j*0.55,0),Vector3(0.55,-(j+1)*0.55,0),Vector3(-0.55,-(j+1)*0.55,0),Vector3.BACK*k,Shaper.PLAIN,c)
			s.quad(Vector3(-0.46,-j*0.55-0.05,0.006*k),Vector3(-0.42,-j*0.55-0.05,0.006*k),Vector3(-0.42,-(j+1)*0.55+0.05,0.006*k),Vector3(-0.46,-(j+1)*0.55+0.05,0.006*k),Vector3.BACK*k,Shaper.PLAIN,GOLD))
	rod(Vector3(-0.62,0,0),Vector3(0.62,0,0),0.02,GOLD)

func cabinet(_i: int) -> void:
	for k: float in [-1,1]:
		s.hexa([Vector3(k*0.36-0.025,0,-0.42),Vector3(k*0.36+0.025,0,-0.42),Vector3(k*0.36+0.025,0,0.40),Vector3(k*0.36-0.025,0,0.40),
			Vector3(k*0.36-0.025,1.85,-0.42),Vector3(k*0.36+0.025,1.85,-0.42),Vector3(k*0.36+0.025,1.85,0.12),Vector3(k*0.36-0.025,1.85,0.12)],Shaper.GLOSS,Color("2a2348"))
		box(k*0.39,0.02,0.02,0.012,1.8,0.03,Color("ff5aa8"),73)
	box(0,0,-0.02,0.68,0.88,0.72,Color("1d1b30"),Shaper.GLOSS)
	box(0,0.86,0.24,0.70,0.06,0.34,Color("3a3f58"),Shaper.GLOSS)
	box(0,0.92,-0.24,0.68,0.92,0.30,INK)
	box(0,1.58,0.0,0.70,0.26,0.24,Color("ffc24a"),Shaper.GLOW)
	tube(-0.18,0.92,0.25,0.014,0.09,STEEL,8,Shaper.METAL)
	s.ell(Vector3(-0.18,1.03,0.25),Vector3.ONE*0.032,12,8,Shaper.GLOSS,Color("d8342c"))
	for i in 4: tube(0.06+i%2*0.10,0.92,0.19+i/2*0.09,0.026,0.018,[Color("e8b23a"),Color("3fa0d8"),Color("5fb85a"),Color("e8503c")][i],12,Shaper.GLOW)

func claw_box() -> void:
	var c := Color("e87aa8")
	box(0,0,0,1.10,0.82,1.10,c,Shaper.GLOSS)
	box(0,0.82,0,1.02,0.04,1.02,PALE)
	for x: float in [-1,1]: for z: float in [-1,1]: box(x*0.52,0.82,z*0.52,0.06,1.28,0.06,PALE,Shaper.METAL)
	box(0,2.10,0,1.14,0.34,1.14,c,Shaper.GLOSS)
	box(0,2.16,0.575,0.96,0.22,0.012,LIGHT,73)
	box(0,2.085,0,0.98,0.012,0.98,LIGHT,Shaper.GLOW)
	for q in [[Vector3(-0.5,0.86,-0.5),Vector3(-0.5,0.86,0.5),Vector3.LEFT],[Vector3(0.5,0.86,-0.5),Vector3(0.5,0.86,0.5),Vector3.RIGHT],[Vector3(-0.5,0.86,-0.5),Vector3(0.5,0.86,-0.5),Vector3.FORWARD],[Vector3(-0.5,0.86,0.5),Vector3(0.5,0.86,0.5),Vector3.BACK]]:
		s.glass(q[0],q[1],q[1]+Vector3.UP*1.24,q[0]+Vector3.UP*1.24,q[2])
	box(0,0.72,0.66,0.96,0.05,0.26,Color("3a3f58"),Shaper.GLOSS)      # 操作台
	box(-0.30,0.22,0.556,0.34,0.30,0.012,INK)                             # 出货口
	for x: float in [-0.46,-0.12]: box(x,0.86,0.32,0.012,0.20,0.36,PALE)   # 落娃娃的井口
	box(-0.29,0.86,0.14,0.34,0.20,0.012,PALE)
	box(-0.29,0.862,0.32,0.33,0.004,0.35,INK)

func sphere(c: int) -> void: s.ell(Vector3.ZERO,Vector3.ONE*0.10,9,6,Shaper.GLOSS,[Color("e8503c"),Color("3f8fd8"),Color("f0c040"),Color("5fbf5a"),Color("e88ac0")][c])

func cinema_seat() -> void:   # 朝 -Z 坐
	var c := Color("8a2a32")
	soft(0,0.24,0.02,0.52,0.20,0.52,c,0.05,0.02)
	s.push(Transform3D(Basis(Vector3.RIGHT,0.16),Vector3(0,0.36,0.27)))
	soft(0,0,0,0.52,0.72,0.14,c,0.05,0.02)
	s.pop()
	for k: float in [-1,1]:
		box(k*0.30,0,0.05,0.07,0.60,0.50,DARK)
		soft(k*0.30,0.60,0.03,0.09,0.05,0.48,c.darkened(0.35),0.02)
	tube(0.30,0.65,-0.14,0.036,0.012,INK,12)

# ───────── 开门：先铺地，再一层层装 ─────────
func voids(f: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if f==2: out.append_array([Rect2(-8,-25,16,10.4),Rect2(-8,-14.6,2.6,3.6),Rect2(5.4,-14.6,2.6,3.6)])
	else: out.append(VOID)
	if width>=80: out.append_array([WELL,Rect2(-WELL.end.x,WELL.position.y,WELL.size.x,WELL.size.y)])
	return out

func start(node: Node3D,b: Dictionary) -> void:
	warm()
	root_node = node
	width = b.w
	depth = b.depth
	salt = b.seed_id
	far = -minf(depth-0.25,47.4)
	body = StaticBody3D.new()
	body.name = "地和墙"
	node.add_child(body)
	seats_body = StaticBody3D.new()
	seats_body.name = "家具"
	node.add_child(seats_body)
	steps.clear()
	benches.clear()
	shops.clear()
	insides.clear()
	marks = {}
	jobs.clear()
	var rects := voids(1)
	var wells := PackedVector4Array()
	for r in rects: wells.append(Vector4(r.position.x,r.position.y,r.end.x,r.end.y))
	while wells.size()<3: wells.append(Vector4.ZERO)
	for m in [paint,living]:
		m.set_shader_parameter("wells",wells)
		m.set_shader_parameter("rink",Vector2(BACK-0.2,far))
	follow(true)
	_ground()
	for f in LEVELS:
		var inner := Node3D.new()
		inner.name = "%d 层铺子" % (f+1)
		node.add_child(inner)
		insides.append(inner)
	for f in LEVELS: plan(f,b)
	jobs.append(level.bind(0))
	jobs.append(center)
	for f in LEVELS:
		if f: jobs.append(level.bind(f))
		jobs.append(fronts.bind(f))
		jobs.append(garden.bind(f))
	jobs.append_array([rink,arcade,playground,cinema])
	for q in shops: jobs.append(fit_out.bind(q))

## 市区挪了原点，着色器里的商场坐标跟着换
func follow(now := false) -> void:
	if not is_instance_valid(root_node) or not root_node.is_inside_tree(): return
	var t := root_node.global_transform
	if not now and t==_place: return
	_place = t
	for m in [paint,living]: m.set_shader_parameter("into",Projection(t.affine_inverse()))

func step() -> void:
	if jobs.size(): jobs.pop_front().call()

## 头一帧就把四层的地、墙、栏杆、扶梯的碰撞做好，读档站在楼上也不会掉下去
func _ground() -> void:
	var a := width/2
	var fill: Callable = load("res://脚本/沿街内景.gd").fill
	block(body,0,-0.5,-depth/2,width,0.55,depth)
	for f in range(1,LEVELS):
		var y := H*f+0.05
		for r: Rect2 in fill.call(Rect2(-a,far,width,-far),voids(f)): block(body,r.get_center().x,y-0.31,r.get_center().y,r.size.x,0.31,r.size.y)
	var tall := H*LEVELS
	for k: float in [-1,1]:
		block(body,k*(a-0.1),0,-depth/2,0.2,tall,depth)
		block(body,k*(a+5.38)/2,0,0,a-5.38,tall,0.22)
		block(body,k*2.48,0,0,1.64,2.72,0.4)
		block(body,k*8.95,0,FRONT/2,0.12,H,-FRONT)
		block(body,k*(HUB+0.1),0,(BACK+far)/2,0.2,tall,BACK-far)
		if a>HUB+0.5: block(body,k*(a+HUB)/2,0,REAR-0.1,a-HUB,tall,0.2)
	block(body,0,2.72,0,10.8,tall-2.72,0.2)
	block(body,0,0,0,0.16,2.7,0.16)
	block(body,0,0,far-0.1,HUB*2+0.4,tall,0.2)
	block(body,0,tall,-depth/2,width,0.2,depth)
	for k: float in [-1,1]: for z: float in [-11.9,-24.1]: block(body,k*9.2,0,z,0.84,tall,0.84)
	for f in range(1,LEVELS): for q in rails(f):
		var o: Vector3 = (q[0]+q[1])/2
		block(body,o.x,o.y,o.z,maxf(0.12,absf(q[1].x-q[0].x)),1.15,maxf(0.12,absf(q[1].z-q[0].z)))
	# 扶梯：右边上、左边下。单数层往里升，双数层往外升
	for f in LEVELS-1:
		var back_way := f%2==1
		for up in [true,false]:
			var x: float = (4.2 if back_way else 1.2)*(1.0 if up!=back_way else -1.0)
			var low := Vector3(x,H*f+0.05,-25.0 if back_way else -14.6)
			steps.append({floor=f,up=up,low=low,high=low+Vector3(0,H,RUN if back_way else -RUN),turn=PI if back_way else 0.0})
	for q in steps: _belt(q)

## 栏杆：[从哪儿, 到哪儿]。扶梯口空着
func rails(f: int) -> Array:
	var y := H*f+0.05
	var out := []
	var row := func(z: float,cuts: Array) -> void: for c in cuts: out.append([Vector3(c[0],y,z),Vector3(c[1],y,z)])
	var full := [[-8,8]]
	var one := [[-8,-2.0],[-0.4,0.4],[2.0,8]]
	var two := [[-8,-5.0],[-3.4,-2.0],[-0.4,0.4],[2.0,3.4],[5.0,8]]
	row.call(-11,full if f!=2 else [[-8,-5.4],[5.4,8]])
	row.call(-25,[full,two,full,one][f])
	for k: float in [-1,1]: out.append([Vector3(k*8,y,-25),Vector3(k*8,y,-11)])
	if f==2:
		row.call(-14.6,[[-5.4,-5.0],[-3.4,-2.0],[-0.4,0.4],[2.0,3.4],[5.0,5.4]])
		for k: float in [-1,1]: out.append([Vector3(k*5.4,y,-14.6),Vector3(k*5.4,y,-11)])
	if width>=80: for k: float in [-1,1]:
		for z: float in [WELL.position.y,WELL.end.y]: out.append([Vector3(minf(k*22,k*46),y,z),Vector3(maxf(k*22,k*46),y,z)])
		for x: float in [22,46]: out.append([Vector3(k*x,y,WELL.position.y),Vector3(k*x,y,WELL.end.y)])
	return out

## 扶梯的碰撞是一块斜板，自己带着往前的速度，站上去就被送走，逆着走也走得动
func _belt(q: Dictionary) -> void:
	var o := Node3D.new()
	o.name = "扶梯%d%s" % [q.floor+1,"上" if q.up else "下"]
	o.transform = Transform3D(Basis(Vector3.UP,q.turn),q.low)
	root_node.add_child(o)
	var belt := StaticBody3D.new()
	o.add_child(belt)
	var l := Vector2(RUN,H).length()
	var tilt := atan(0.5)
	var up := Vector3(0,cos(tilt),sin(tilt))
	var cs := block(belt,0,0,0,LANE*2+0.1,0.3,l,tilt)
	cs.position = Vector3(0,H/2,-RUN/2)-up*0.15
	belt.constant_linear_velocity = root_node.global_basis*o.basis*Vector3(0,0.5,-1)*SPEED*(1.0 if q.up else -1.0)
	var side := StaticBody3D.new()
	o.add_child(side)
	for k: float in [-1,1]:
		cs = block(side,0,0,0,0.18,1.3,l,tilt)
		cs.position = Vector3(k*(LANE+0.09),H/2,-RUN/2)+up*0.38
		for end in 2: block(side,k*(LANE+0.09),H*end,0.55 if end==0 else -RUN-0.55,0.18,1.0,1.15)

func slab(r: Rect2,y: float,c: Color,mat: int) -> void:
	box(r.get_center().x,y-0.31,r.get_center().y,r.size.x,0.31,r.size.y,c,mat)

func level(f: int) -> void:
	s = Shaper.new()
	var a := width/2-0.05
	var y := H*f+0.05
	var fill: Callable = load("res://脚本/沿街内景.gd").fill
	var none: Array[Rect2] = []
	var hall := Rect2(-a,BACK,a*2,FRONT-BACK)
	# 楼板的面子是大理石，底下刷白当天花，分两层画
	for r: Rect2 in fill.call(hall,voids(f) if f else none):
		box(r.get_center().x,y-0.05,r.get_center().y,r.size.x,0.05,r.size.y,Color("ddd3c4"),MARBLE)
	if f==0: box(0,0,FRONT/2,17.8,0.05,-FRONT-0.1,Color("ddd3c4"),MARBLE)
	for r: Rect2 in fill.call(hall,voids(f+1) if f<LEVELS-1 else voids(1)): box(r.get_center().x,y+4.89,r.get_center().y,r.size.x,0.21,r.size.y,Color("efece6"))
	if f==0: box(0,4.94,FRONT/2,17.8,0.2,-FRONT-0.1,Color("efece6"))
	# 地上的石条和铜线把大厅、铺子门口分开
	for z: float in [FRONT-1.15,BACK+1.15]:
		box(0,y,z,a*2,0.004,0.34,Color("6b5a4a"),Shaper.QUARTZ)
		for k: float in [-0.2,0.2]: box(0,y,z+k,a*2,0.005,0.025,GOLD,Shaper.METAL)
	# 灯槽
	for z: float in [FRONT-0.95,BACK+0.95]:
		box(0,y+4.80,z,a*2,0.09,0.30,PALE)
		lamp(0,y+4.77,z,a*2-0.2,0.14)
	for r: Rect2 in voids(1):   # 挑空的楼板边：石材、一圈光
		for q in [[r.position.x,r.position.y,r.end.x,r.position.y],[r.position.x,r.end.y,r.end.x,r.end.y],[r.position.x,r.position.y,r.position.x,r.end.y],[r.end.x,r.position.y,r.end.x,r.end.y]]:
			var o := Vector2((q[0]+q[2])/2.0,(q[1]+q[3])/2.0)
			var size := Vector2(absf(q[2]-q[0])+0.12,absf(q[3]-q[1])+0.12)
			if f==0: continue
			box(o.x,y-0.34,o.y,size.x,0.335,size.y,WALNUT,Shaper.WOOD)
			box(o.x,y-0.37,o.y,size.x+0.03,0.03,size.y+0.03,LIGHT,Shaper.GLOW)
		if f==0 and r.position.x!=-8: box(r.get_center().x,y,r.get_center().y,r.size.x,0.006,r.size.y,Color("b7a88f"),Shaper.TERRAZZO)
	for q in rails(f) if f else []: _rail(q[0],q[1])
	for k: float in [-1,1]:
		for z: float in [-11.9,-24.1]:   # 中庭四角的石柱
			tube(k*9.2,y,z,0.40,4.9,PALE,20,Shaper.QUARTZ)
			s.lathe(Vector3(k*9.2,y,z),[[0.52,0],[0.52,0.14],[0.43,0.22]],20,Shaper.METAL,GOLD)
			s.lathe(Vector3(k*9.2,y+4.45,z),[[0.41,0],[0.50,0.18],[0.62,0.36],[0.62,0.44]],20,Shaper.METAL,GOLD)
		# 两头的墙
		box(k*(a-0.06),y,(FRONT+BACK)/2,0.10,4.9,FRONT-BACK,WALNUT.lightened(0.12),Shaper.WAINSCOT)
		box(k*(a-0.10),y,(FRONT+BACK)/2,0.10,0.16,FRONT-BACK,DARK)
		if a>HUB+0.5 and shops.filter(func(q): return q.f==f and q.back and signf(q.x)==k).is_empty():
			box(k*(a+HUB)/2,y,BACK-0.06,a-HUB,4.9,0.1,PALE,Shaper.QUARTZ)
		if f==0: box(k*8.93,0.05,FRONT/2,0.10,4.9,-FRONT,WALNUT.lightened(0.12),Shaper.WAINSCOT)
	if f==0:
		box(0,2.72,-0.13,17.2,2.2,0.16,PALE,Shaper.QUARTZ)
		for k: float in [-1,1]:
			box(k*2.62,y,-0.13,1.29,2.67,0.16,PALE,Shaper.QUARTZ)
			box(k*6.99,y,-0.13,3.2,2.67,0.16,PALE,Shaper.QUARTZ)
		lamp(0,2.70,-0.24,17,0.05)
		box(0,2.55,-6.2,4.4,0.62,0.14,JADE,Shaper.GLOSS)
		for k: float in [-1,1]: rod(Vector3(k*1.9,3.17,-6.2),Vector3(k*1.9,4.95,-6.2),0.016,GOLD)
	_hub(f)
	if f==LEVELS-1: _roof()
	put(root_node,finish())
	for k: float in [-1,1]:   # 两头的大屏
		var t := Transform3D(Basis(Vector3.UP,-k*PI/2),Vector3(k*(a-0.17),y+2.55,-18.1))
		panel(root_node,t,8.4,3.3,screen(0,posmod(f*2+int(k),4),2.55,0.9))
		signboard([["新 季 上 新","草 原 美 食 节"],["会 员 日 双 倍 积 分","冬 日 暖 市"],["开 学 季","童 书 八 折"],["今 晚 看 电 影","火 锅 免 排 队"]][f][int(k>0)],t.translated_local(Vector3(0,-0.1,0.04)),0.0105)
	signboard(HUBS[f],Transform3D(Basis.IDENTITY,Vector3(0,y+4.16,BACK+0.22)),0.0125)
	if f==0: signboard("服 务 台",Transform3D(Basis.IDENTITY,Vector3(0,2.86,-6.12)))
	else: signboard("%d F" % (f+1),Transform3D(Basis.IDENTITY,Vector3(-9.2,y+2.4,-11.45)),0.009)

func _rail(p: Vector3,q: Vector3) -> void:
	var l := p.distance_to(q)
	s.push(Transform3D(Basis(Vector3.UP,0.0 if absf(q.x-p.x)>absf(q.z-p.z) else PI/2),(p+q)/2))
	box(0,0,0,l,0.10,0.12,DARK,Shaper.METAL)
	box(0,1.08,0,l,0.05,0.09,WALNUT.lightened(0.15),Shaper.WOOD)
	box(0,1.06,0,l,0.02,0.05,LIGHT,Shaper.GLOW)
	var n := maxi(1,ceili(l/2.0))
	for i in n+1: box(l*(float(i)/n-0.5),0.10,0,0.035,0.97,0.05,STEEL,Shaper.METAL)
	s.glass(Vector3(-l/2,0.12,0),Vector3(l/2,0.12,0),Vector3(l/2,1.05,0),Vector3(-l/2,1.05,0),Vector3.BACK)
	s.pop()

## 主力店的壳：门头、侧墙、后墙、地
func _hub(f: int) -> void:
	var y := H*f+0.05
	var z := (BACK+far)/2
	var deep := BACK-far
	var ground: Array = [[Color("8f999c"),Shaper.TERRAZZO],[Color("1b1830"),71],[Color("d6b98a"),Shaper.WOOD],[Color("3b2a2c"),Shaper.WOOL]][f]
	var wall: Color = [Color("dfe8ee"),Color("272040"),Color("f3dfb4"),Color("4a3530")][f]
	box(0,y-0.05,z,HUB*2,0.05,deep,ground[0],ground[1])
	box(0,y+4.80,z,HUB*2,0.12,deep,[Color("e8eef2"),Color("17142a"),Color("f6ecd6"),Color("231c1d")][f])
	for k: float in [-1,1]: box(k*(HUB-0.04),y,z,0.10,4.85,deep,wall)
	box(0,y,far+0.06,HUB*2,4.85,0.10,wall)
	box(0,y+3.45,BACK+0.02,HUB*2+0.4,1.45,0.30,[Color("2f5f86"),Color("4a2470"),Color("d98a3c"),Color("5a1f28")][f],Shaper.GLOSS)
	for yy: float in [3.45,4.84]: box(0,y+yy,BACK+0.19,HUB*2+0.4,0.05,0.05,LIGHT,Shaper.GLOW if f!=1 else 73)
	for k: float in [-1,1]:
		box(k*(HUB+0.05),y,BACK+0.02,0.36,4.9,0.36,GOLD if f==3 else PALE,Shaper.METAL if f==3 else Shaper.QUARTZ)
		box(k*9.0,y,BACK-0.02,0.42,3.5,0.42,PALE,Shaper.QUARTZ)
		block(body,k*9.0,y,BACK-0.02,0.42,3.5,0.42)

## 采光顶：四面井壁，一格格玻璃
func _roof() -> void:
	var y := H*LEVELS+0.04
	for r: Rect2 in voids(1):
		var o := r.get_center()
		box(o.x,y+0.9,o.y,r.size.x,0.04,r.size.y,Color.WHITE,72)
		for k: float in [-1,1]:
			box(o.x+k*r.size.x/2,y-0.1,o.y,0.1,1.0,r.size.y,PALE)
			box(o.x,y-0.1,o.y+k*r.size.y/2,r.size.x,1.0,0.1,PALE)
		for i in range(1,roundi(r.size.x/2)): box(r.position.x+i*2,y+0.70,o.y,0.10,0.20,r.size.y,DARK,Shaper.METAL)
		for i in range(1,roundi(r.size.y/2)): box(o.x,y+0.72,r.position.y+i*2,r.size.x,0.16,0.10,DARK,Shaper.METAL)

func center() -> void:
	for q in steps:
		var t := Transform3D(Basis(Vector3.UP,q.turn),q.low)
		stand(root_node,"扶梯",escalator,t,90)
		var k := 1 if q.up else 2
		stand(root_node,"梯级%d" % k,treads.bind(k),t,60)
	stand(root_node,"服务台",desk,Transform3D(Basis.IDENTITY,Vector3(0,0.05,-6.4)))
	block(body,0,0,-6.25,5.1,1.12,1.4)
	stand(root_node,"星河",mobile,Transform3D(Basis.IDENTITY,Vector3(0,H*LEVELS+0.5,-18)),120)
	for r: Rect2 in voids(1):
		if r.position.x==-8: continue
		for i in 4: stand(root_node,"垂幔",banner,Transform3D(Basis(Vector3.UP,PI/2),Vector3(r.position.x+3+i*6,H*LEVELS-0.3,r.get_center().y)),110)

func signboard(words: String,t: Transform3D,px := 0.0068,ink := LIGHT,parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = preload("res://资源/字体.tres")
	l.font_size = 64
	l.pixel_size = px
	l.outline_size = 0
	l.transform = t
	l.double_sided = false
	l.modulate = ink
	l.shaded = false
	l.visibility_range_end = 60
	(parent if parent else root_node).add_child(l)
	return l

# ───────── 铺位 ─────────
func plan(f: int,b: Dictionary) -> void:
	var a := width/2-0.2
	var y := H*f+0.05
	var rows := []   # [从, 到, 后排?]
	if f==0: rows.append_array([[-a,-9.0,false],[9.0,a,false]])
	else: rows.append([-a,a,false])
	if depth>-REAR+0.2 and a-HUB>4.6: rows.append_array([[-a,-HUB-0.25,true],[HUB+0.25,a,true]])
	var art := load("res://脚本/沿街内景.gd")
	for r in rows:
		var n := maxi(1,floori((r[1]-r[0])/4.8))
		var w: float = (r[1]-r[0])/n
		for i in n:
			var x: float = r[0]+(i+0.5)*w
			var id := shops.size()
			var title: String = TENANTS[f][posmod(id*5+salt+int(r[2])*3,TENANTS[f].size())]
			# 铺子的地面比商场的高出四毫米，免得两层地叠在一起闪
			var local := Transform3D(Basis(Vector3.UP,0.0 if r[2] else PI),Vector3(x,y-0.106,BACK if r[2] else FRONT))
			shops.append({key=[b.key,id],mall=true,id=id,f=f,back=r[2],x=x,title=title,layout=art.layout(title),variant=(id+salt)%2,w=w,door=0.0,fh=3.6,
				seed_id=salt,index=id,near=false,local=local,face=b.face*local,style=(id*7+salt)%6})

	# 把原来的数码铺调到入口两边。空出来的铺位留给原租户。
	if f!=0: return
	for q in shops:
		if q.back or absf(q.x)>=9+q.w: continue
		var wanted := "星选手机" if q.x<0 else "蓝鲸电脑"
		if q.title==wanted: continue
		for other in shops:
			if other.title!=wanted: continue
			other.title = q.title
			other.layout = q.layout
			break
		q.title = wanted
		q.layout = art.layout(wanted)

func fronts(f: int) -> void:
	for i in 6:
		var list := shops.filter(func(q): return q.f==f and q.style==i)
		if list.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = piece("门脸%d" % i,front.bind(i))[0]
		mm.instance_count = list.size()
		for j in list.size(): mm.set_instance_transform(j,list[j].local*Transform3D(Basis.from_scale(Vector3(list[j].w/4.2,1,1)),Vector3.UP*0.106))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_node.add_child(mi)
	for q in shops:
		if q.f==f: signboard(q.title,q.local.translated_local(Vector3(0,3.60,0.19)),0.0085).visibility_range_end = 42

## 远看的那档：屋里的轮廓。走近了由 沿街内景.gd 换成整间
func fit_out(q: Dictionary) -> void:
	q.root = Node3D.new()
	q.root.name = q.title
	q.root.transform = q.local
	insides[q.f].add_child(q.root)
	far_side(q)

func far_side(q: Dictionary) -> void:
	q.shape = Node3D.new()
	q.root.add_child(q.shape)
	stock.room(q.shape,q,false)

func swap(q: Dictionary,near: bool) -> void:
	q.shape.hide()
	q.shape.queue_free()
	q.near = near
	q.erase("leaves")
	if near:
		q.shape = Node3D.new()
		q.root.add_child(q.shape)
		var furnishing = pc_stock if "电脑" in q.title else stock
		furnishing.room(q.shape,q,true)
	else: far_side(q)

# ───────── 大厅里的摆设 ─────────
func _bench(x: float,y: float,z: float,yaw: float) -> void: benches.append([Vector3(x,y,z),yaw])

func _planter(x: float,y: float,z: float) -> void:
	stand(root_node,"花坛",planter,Transform3D(Basis.IDENTITY,Vector3(x,y,z)),75)
	block(seats_body,x,y,z,2.5,0.46,2.5)
	block(body,x,y,z,1.7,1.6,1.7)
	for k: float in [-1,1]:
		for j: float in [-0.6,0.6]: _bench(x+j,y,z+k*1.12,PI if k>0 else 0.0)
		_bench(x+k*1.12,y,z,-PI/2 if k>0 else PI/2)

func garden(f: int) -> void:
	var y := H*f+0.05
	if width>=80:
		for k: float in [-1,1]:
			if f==0: for x: float in [27,34,41]: _planter(k*x,y,-18)
			else: _planter(k*15,y,-18)
			_planter(k*(width/2-5.5),y,-18)
	if f==0:
		var x := 14.5
		stand(root_node,"扭蛋机",gashapon,Transform3D(Basis(Vector3.UP,-PI/2),Vector3(x,y,-18)))
		block(body,x,y,-18,0.7,1.5,3.7)
		marks["扭蛋"] = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(x,y,-18))
		stand(root_node,"冰淇淋车",ice_cart,Transform3D(Basis(Vector3.UP,PI/2),Vector3(-x,y,-18)))
		block(body,-x,y,-18,1.0,1.15,2.1)
		marks["冰淇淋"] = Transform3D(Basis(Vector3.UP,PI/2),Vector3(-x,y,-18))
		for k: float in [-1,1]:   # 门厅两边的导览牌
			var t := Transform3D(Basis(Vector3.UP,-k*PI/2),Vector3(k*8.6,y,-4.6))
			stand(root_node,"导览",func():
				box(0,0.35,0,2.3,2.3,0.12,DARK,Shaper.GLOSS)
				box(0,2.65,0,2.36,0.05,0.16,GOLD,Shaper.METAL)
				lamp(0,0.32,0.03,2.2,0.05),t)
			var rows := ["4F　星河影城　美食","3F　儿童乐园　童装　书店","2F　电玩城　服饰　鞋履","1F　冰场　珠宝　数码　咖啡"]
			signboard("楼 层 导 览",t.translated_local(Vector3(0,2.36,0.08)),0.0036,GOLD)
			for i in 4: signboard(rows[i],t.translated_local(Vector3(0,1.95-i*0.42,0.08)),0.0026)

func gashapon() -> void:   # 六台一排，朝 +Z
	for i in 6:
		var x := (i-2.5)*0.58
		var c: Color = TINT[i]
		box(x,0,0,0.52,0.66,0.56,c,Shaper.GLOSS)
		box(x,0.66,-0.10,0.50,0.50,0.32,Color("f4efe6"))
		for j in 26:
			var a := j*2.4
			s.ell(Vector3(x+cos(a)*0.17*sqrt(j%9/9.0),0.72+j/7*0.09,0.17+0.05*sin(a)),Vector3.ONE*0.046,8,6,Shaper.GLOSS,PACK[(j+i)%10].lightened(0.15))
		s.glass(Vector3(x-0.24,0.68,0.265),Vector3(x+0.24,0.68,0.265),Vector3(x+0.24,1.14,0.265),Vector3(x-0.24,1.14,0.265),Vector3.BACK)
		box(x,1.16,0,0.52,0.26,0.56,c.lightened(0.15),Shaper.GLOSS)
		box(x,1.21,0.283,0.40,0.15,0.01,LIGHT,Shaper.GLOW)
		box(x+0.05,0.12,0.283,0.26,0.20,0.012,INK)
		tube(x,0,0,0.01,0.01,c,4)
	box(0,1.42,0,3.6,0.05,0.62,GOLD,Shaper.METAL)

func ice_cart() -> void:   # 朝 +Z 卖
	box(0,0.16,0,2.0,0.80,0.86,Color("f2c9cf"),Shaper.GLOSS)
	box(0,0.96,0,2.1,0.05,0.96,PALE,Shaper.QUARTZ)
	box(0,0.40,0.435,1.8,0.34,0.012,PALE)
	for i in 6:
		var x := (i-2.5)*0.30
		tube(x,1.0,-0.05,0.125,0.03,STEEL,16,Shaper.METAL)
		s.ell(Vector3(x,1.03,-0.05),Vector3(0.11,0.055,0.11),12,7,Shaper.WOOL,[Color("f5ead2"),Color("e88a9a"),Color("6b4430"),Color("a9cf9a"),Color("8f9fd8"),Color("f0c060")][i])
	s.glass(Vector3(-1,1.01,0.44),Vector3(1,1.01,0.44),Vector3(1,1.30,0.36),Vector3(-1,1.30,0.36),Vector3.BACK)
	for x: float in [-0.95,0.95]:
		rod(Vector3(x,1.0,-0.3),Vector3(x,2.25,-0.3),0.02,GOLD)
		for z: float in [-1,1]:
			var pts := []
			for i in 17: pts.append(Vector3(x*0.75+cos(i*TAU/16)*0.24,0.24+sin(i*TAU/16)*0.24,z*0.47))
			s.path(pts,0.02,6,Shaper.GLOSS,DARK)
			for i in 4: rod(Vector3(x*0.75,0.24,z*0.47),Vector3(x*0.75+cos(i*PI/4)*0.23,0.24+sin(i*PI/4)*0.23,z*0.47),0.007,GOLD,5)
	for i in 10:
		var a := -1.2+i*0.24
		for k: float in [1,-1]: s.quad(Vector3(a,2.22,0.75),Vector3(a+0.24,2.22,0.75),Vector3(a+0.24,2.48,-0.55),Vector3(a,2.48,-0.55),Vector3(0,k,0.2*k),Shaper.PLAIN,PALE if i%2 else Color("d9808c"))

# ───────── 四家主力店 ─────────
## 一楼冰场。marks["冰"] 是冰面，marks["冰鞋"] 是换鞋的柜台
func rink() -> void:
	s = begin("rink")
	var y := 0.05
	var r := Rect2(-10.5,far+1.0,27.5,BACK-far-3.4)
	marks["冰"] = r
	var o := r.get_center()
	box(o.x,y,o.y,r.size.x,0.012,r.size.y,Color("cfe2ea"),70)
	box(o.x,y+0.012,o.y,0.16,0.002,r.size.y,Color("c8443c"))
	s.path(range(33).map(func(i): return Vector3(o.x+cos(i*TAU/32)*1.8,y+0.012,o.y+sin(i*TAU/32)*1.8)),0.03,4,Shaper.PLAIN,Color("3f6fb0"))
	# 护栏：左边正中留门
	for q in [[r.position.x,r.position.y,r.end.x,r.position.y],[r.position.x,r.end.y,r.end.x,r.end.y],[r.end.x,r.position.y,r.end.x,r.end.y],[r.position.x,r.position.y,r.position.x,o.y-1.0],[r.position.x,o.y+1.0,r.position.x,r.end.y]]:
		var c := Vector2((q[0]+q[2])/2.0,(q[1]+q[3])/2.0)
		var size := Vector2(maxf(0.12,absf(q[2]-q[0])),maxf(0.12,absf(q[3]-q[1])))
		box(c.x,y,c.y,size.x,1.02,size.y,Color("f2f5f6"),Shaper.GLOSS)
		box(c.x,y+0.02,c.y,size.x+0.02,0.20,size.y+0.02,Color("d9a93a"))
		box(c.x,y+1.02,c.y,size.x+0.05,0.05,size.y+0.05,Color("2f5f86"),Shaper.GLOSS)
		block(body,c.x,y,c.y,size.x,1.15,size.y)
	# 后墙：雪山，灯光打着
	for i in 9:
		var x := -17.0+i*4.2
		var h := 1.6+1.5*absf(sin(i*2.1))
		for q in [[h,3.2,Color("9fb8cc")],[h*0.42,1.25,Color("f4f8fb")]]:
			var top := Vector3(x,y+0.9+h,far+0.14+(3.2-q[1])*0.01)
			s.v(top,Vector3.BACK,q[2],0); s.v(top+Vector3(-q[1]*q[0]/h*(1.0 if q[1]>3 else 2.4),-q[0],0),Vector3.BACK,q[2],0); s.v(top+Vector3(q[1]*q[0]/h*(1.0 if q[1]>3 else 2.4),-q[0],0),Vector3.BACK,q[2],0)
	# 换鞋柜台、鞋架、长凳
	box(-15.4,y,far+2.3,3.6,1.0,0.7,Color("2f5f86"),Shaper.GLOSS)
	box(-15.4,y+1.0,far+2.3,3.7,0.06,0.8,PALE,Shaper.QUARTZ)
	block(body,-15.4,y,far+2.3,3.7,1.1,0.8)
	marks["冰鞋"] = Vector3(-15.4,y,far+2.3)
	for i in 3:
		box(-15.4,y+0.55+i*0.55,far+0.32,4.4,0.04,0.36,WALNUT,Shaper.WOOD)
		for j in 9: _skate(-17.2+j*0.45,y+0.59+i*0.55,far+0.32)
	for z: float in [o.y+2.4]:
		box(-13.4,y+0.40,z,0.46,0.06,2.4,WALNUT.lightened(0.2),Shaper.WOOD)
		for k: float in [-1,1]: box(-13.4,y,z+k*0.9,0.40,0.40,0.08,DARK,Shaper.METAL)
		block(seats_body,-13.4,y,z,0.46,0.46,2.4)
		for k: float in [-0.6,0.6]: _bench(-13.4,y,z+k,-PI/2)
	for k in 5: lamp(o.x-10+k*5,y+4.76,o.y,0.3,r.size.y-1)
	put(root_node,done("rink"))
	signboard("换 冰 鞋",Transform3D(Basis.IDENTITY,Vector3(-15.4,y+2.55,far+0.16)),0.0055,Color("2f5f86"))

func _skate(x: float,y: float,z: float) -> void:
	soft(x,y+0.05,z+0.02,0.10,0.09,0.25,Color("f4f4f2"),0.03,0.0,Shaper.GLOSS)
	soft(x,y+0.12,z-0.06,0.10,0.16,0.11,Color("f4f4f2"),0.03,0.0,Shaper.GLOSS)
	box(x,y,z+0.02,0.012,0.045,0.27,STEEL,Shaper.CHROME)

## 二楼电玩城：三台抓娃娃、两台投篮、一台打地鼠，四周一圈街机
func arcade() -> void:
	s = begin("arcade")
	var y := H+0.05
	marks["娃娃机"] = []
	for i in 3:
		var t := Transform3D(Basis.IDENTITY,Vector3(-14.5+i*2.3,y,far+1.6))
		marks["娃娃机"].append(t)
		stand(root_node,"娃娃机",claw_box,t)
		block(body,t.origin.x,y,t.origin.z,1.14,2.4,1.14)
	marks["投篮"] = []
	for i in 2:
		var t := Transform3D(Basis.IDENTITY,Vector3(8.0+i*4.6,y,far+0.9))
		marks["投篮"].append(t)
		s.push(t)
		box(0,2.35,-0.35,1.8,1.25,0.06,PALE,Shaper.GLOSS)
		for q in [[0,2.45,0.62,0.03],[0,2.85,0.62,0.03]]: box(q[0],q[1],-0.315,q[2],q[3],0.01,Color("d8443c"))
		for k: float in [-0.31,0.31]: box(k,2.45,-0.315,0.03,0.43,0.01,Color("d8443c"))
		var hoop := []
		for j in 25: hoop.append(Vector3(cos(j*TAU/24)*0.25,2.55,sin(j*TAU/24)*0.25))
		s.path(hoop,0.014,6,Shaper.GLOSS,Color("e8602c"))
		for j in 12:
			var a := j*TAU/12
			for k: float in [1,-1]: rod(Vector3(cos(a)*0.25,2.54,sin(a)*0.25),Vector3(cos(a+k*0.5)*0.14,2.14,sin(a+k*0.5)*0.14),0.005,PALE,3,Shaper.PLAIN)
		box(0,2.5,-0.30,0.1,0.08,0.10,Color("e8602c"))
		for k: float in [-1,1]:
			box(k*1.02,0,1.35,0.06,1.1,3.5,Color("4a2470"),Shaper.GLOSS)
			box(k*1.02,1.1,1.35,0.07,0.03,3.5,Color("ffb84a"),73)
			rod(Vector3(k*1.02,1.1,-0.38),Vector3(k*1.02,3.7,-0.38),0.03,STEEL)
		s.hexa([Vector3(-1,0,-0.4),Vector3(1,0,-0.4),Vector3(1,0,2.9),Vector3(-1,0,2.9),Vector3(-1,1.25,-0.4),Vector3(1,1.25,-0.4),Vector3(1,0.62,2.9),Vector3(-1,0.62,2.9)],Shaper.GLOSS,Color("2a2348"))
		for j in 5: s.ell(Vector3((j-2)*0.27,0.80,2.68),Vector3.ONE*0.12,14,10,Shaper.PLAIN,Color("d9702c"))
		box(0,0.62,2.92,2.1,0.20,0.05,Color("ff5aa8"),73)
		s.pop()
		block(body,t.origin.x,y,t.origin.z+1.25,2.1,1.0,3.4)
	var m := Transform3D(Basis.IDENTITY,Vector3(1.0,y,far+1.4))
	marks["地鼠"] = m
	s.push(m)
	box(0,0,0,1.7,0.74,1.2,Color("3f7f4a"),Shaper.GLOSS)
	box(0,0.74,0,1.76,0.05,1.26,Color("7fc05a"),Shaper.GLOSS)
	for i in 9: tube((i%3-1)*0.52,0.79,(i/3-1)*0.37,0.15,0.006,Color("2a1c14"),18)
	box(0,0.79,-0.62,1.7,1.35,0.08,Color("e8a83a"),Shaper.GLOSS)
	box(0,1.98,-0.57,1.5,0.06,0.02,LIGHT,73)
	s.pop()
	block(body,m.origin.x,y,m.origin.z,1.76,0.8,1.26)
	block(body,m.origin.x,y,m.origin.z-0.62,1.7,2.1,0.08)
	# 换奖品的柜台
	box(-6.4,y,far+1.2,3.2,1.0,0.7,Color("4a2470"),Shaper.GLOSS)
	box(-6.4,y+1.0,far+1.2,3.3,0.05,0.8,LIGHT,Shaper.GLOW)
	for i in 14: _toy(-7.8+i%7*0.46,y+1.55+i/7*0.55,far+0.3,i)
	for i in 2: box(-6.4,y+1.51+i*0.55,far+0.28,3.4,0.03,0.34,PALE)
	block(body,-6.4,y,far+1.2,3.3,1.1,0.8)
	marks["奖品"] = Vector3(-6.4,y,far+1.2)
	# 中央留白，远离后排设备及前方通道；纵向台球桌四周留杆位。
	if BACK-far>=12.0: marks["台球"]=Vector3(0,y,far+7.0)
	# 顶上的霓虹折线，墙上的灯条
	var neon := [Color("ff4a9a"),Color("3fb8ff"),Color("ffb03a"),Color("7a5cff")]
	for i in 4:
		var pts := []
		for j in 10: pts.append(Vector3(-17+j*3.8,y+4.62,BACK-1.6-i*(BACK-far-2.6)/3.6-(0.9 if j%2 else 0.0)))
		s.path(pts,0.035,5,Shaper.GLOW,neon[i])
	for k: float in [-1,1]: for i in 3: box(k*(HUB-0.11),y+2.3+i*0.35,(BACK+far)/2,0.03,0.05,BACK-far-1.0,neon[i],Shaper.GLOW)
	for i in 7: box(-15.6+i*5.2,y+2.9,far+0.14,3.4,0.06,0.03,neon[i%4],Shaper.GLOW)
	put(root_node,done("arcade"))
	jobs.push_front(machines)

func machines() -> void:
	var y := H+0.05
	var games := []
	for i in 8: games.append(Transform3D(Basis(Vector3.UP,PI/2 if i<4 else -PI/2),Vector3((-HUB+0.6) if i<4 else (HUB-0.6),y,BACK-1.8-(i%4)*1.05)))
	for i in 6: games.append(Transform3D(Basis(Vector3.UP,PI if i<3 else 0.0),Vector3(-5.2+(i%3)*0.95,y,BACK-3.4+(-0.44 if i<3 else 0.44))))
	if BACK-far>15:   # 够深的再摆两排背靠背的
		for r in 2: for i in 10: games.append(Transform3D(Basis(Vector3.UP,PI if i<5 else 0.0),Vector3((-11.5 if r==0 else 6.5)+(i%5)*0.95,y,BACK-8.6+(-0.44 if i<5 else 0.44))))
	for i in games.size():
		var t: Transform3D = games[i]
		var o := stand(root_node,"街机",cabinet.bind(0),t,45)
		panel(o,Transform3D(Basis(Vector3.RIGHT,-0.16),Vector3(0,1.28,-0.05)),0.60,0.46,screen(2,i,1.3),40)
		var cs := block(body,t.origin.x,y,t.origin.z,0.78,1.85,0.84)
		cs.basis = t.basis

## 玩偶：圆脑袋小身子，几种耳朵
func _toy(x: float,y: float,z: float,i: int) -> void: turned("玩偶%d" % (i%6),x,y,z,Basis.IDENTITY,toy.bind(i%6))

func toy(i: int) -> void:
	var c: Color = [Color("e8a85a"),Color("f2f0ea"),Color("9fb8d8"),Color("e88a9a"),Color("8fbf7a"),Color("8a6a52")][i]
	s.ell(Vector3(0,0.08,0),Vector3(0.075,0.08,0.065),14,9,Shaper.WOOL,c)
	s.ell(Vector3(0,0.20,0.005),Vector3(0.082,0.075,0.075),16,10,Shaper.WOOL,c)
	s.ell(Vector3(0,0.185,0.07),Vector3(0.032,0.024,0.018),10,6,Shaper.WOOL,PALE)
	for k: float in [-1,1]:
		s.ell(Vector3(k*0.032,0.215,0.072),Vector3(0.009,0.011,0.006),8,5,Shaper.GLOSS,INK)
		match i%3:
			0: s.ell(Vector3(k*0.06,0.265,0),Vector3(0.028,0.028,0.014),10,6,Shaper.WOOL,c)
			1: s.ell(Vector3(k*0.032,0.315,0),Vector3(0.018,0.065,0.012),10,7,Shaper.WOOL,c)
			2: s.tube(Vector3(k*0.052,0.25,0),Vector3(k*0.062,0.31,0),0.026,0.002,8,Shaper.WOOL,c)
		s.ell(Vector3(k*0.08,0.10,0.02),Vector3(0.026,0.045,0.024),9,6,Shaper.WOOL,c)
		s.ell(Vector3(k*0.04,0.018,0.05),Vector3(0.030,0.024,0.042),9,6,Shaper.WOOL,c)
	s.ell(Vector3(0,0.192,0.089),Vector3(0.010,0.007,0.005),8,4,Shaper.GLOSS,INK)

## 三楼儿童乐园：蹦床、滑梯、海洋球
func playground() -> void:
	s = begin("playground")
	var y := H*2+0.05
	var z := (BACK+far)/2-0.4
	marks["蹦床"] = Rect2(-16.6,z-3.3,6.6,6.6)
	# 地上一块块软垫，墙上山坡、云和太阳
	for i in 20: for j in ceili((BACK-far-1.4)/1.8):
		box(-17.1+i*1.8,y,BACK-1.4-j*1.8,1.77,0.008,1.77,[Color("8fc7b4"),Color("f0cf7a"),Color("e9a58c"),Color("a9c4e0")][(i*3+j*5+i*j)%4],Shaper.WOOL)
	for i in 12:
		var h := 1.0+0.7*absf(sin(i*1.9))
		var o := Vector3(-16.3+i*2.96,y,far+0.13+0.004*i)
		for j in 16:   # 半个圆，不能画到楼板底下去
			var c := Color("8fbf7a").lightened(0.08*(i%3))
			s.v(o,Vector3.BACK,c,0)
			for a: float in [j*PI/16,(j+1)*PI/16]: s.v(o+Vector3(cos(a)*1.8,sin(a)*h,0),Vector3.BACK,c,0)
	for i in 6:
		var o := Vector3(-14.5+i*5.8,y+3.3+0.4*sin(i*2.0),far+0.14)
		for q in [[0,0,0.55],[-0.6,-0.12,0.38],[0.62,-0.14,0.40]]: s.tube(o+Vector3(q[0],q[1],0),o+Vector3(q[0],q[1],0.03),q[2],q[2],22,Shaper.PLAIN,Color.WHITE,true)
	s.tube(Vector3(-9,y+3.4,far+0.13),Vector3(-9,y+3.4,far+0.16),0.62,0.62,30,Shaper.GLOW,Color("ffd24a"),true)
	for i in 9:   # 顶上吊着的云
		var o := Vector3(-14+i%5*7.0,y+4.15,z-2.5+i/5*5.0)
		for q in [[0,0.05,0,0.42],[-0.42,-0.04,0.05,0.28],[0.44,-0.03,-0.06,0.30]]: s.ell(o+Vector3(q[0],q[1],q[2]),Vector3(q[3],q[3]*0.62,q[3]),14,9,Shaper.WOOL,Color("fbfaf4"))
	# 换鞋的矮柜
	box(14.4,y,BACK-1.0,5.0,0.95,0.40,Color("e8b43c"),Shaper.GLOSS)
	for i in 14: _skate(12.3+i%7*0.7,y+(0.52 if i<7 else 0.95),BACK-0.95)
	block(body,14.4,y,BACK-1.0,5.0,1.0,0.40)
	for i in 4:
		var o := Vector3(-14.95+i%2*3.3,y,z-1.65+i/2*3.3)
		box(o.x,o.y,o.z,3.3,0.30,3.3,[Color("e8743c"),Color("3f8fc0"),Color("5fae5a"),Color("e8b43c")][i],Shaper.GLOSS)
		box(o.x,o.y+0.30,o.z,2.7,0.012,2.7,Color("26282c"),Shaper.WOOL)
	block(body,-13.3,y,z,6.6,0.31,6.6)
	# 滑梯：后头踩台阶上去，从右边滑进海洋球
	var p := Vector3(-3.2,y,z)
	for i in 8:
		box(p.x-0.3,y,p.z+3.0-i*0.34,1.5,0.22*(i+1),0.34,TINT[i%6].lightened(0.2),Shaper.GLOSS)
		block(body,p.x-0.3,y,p.z+3.0-i*0.34,1.5,0.22*(i+1),0.34)
	box(p.x-0.3,y+1.56,p.z-0.55,1.7,0.20,1.8,Color("3f8fc0"),Shaper.GLOSS)
	block(body,p.x-0.3,y,p.z-0.55,1.7,1.76,1.8)
	for q in [[p.x-1.1,p.z-1.4],[p.x+0.5,p.z-1.4],[p.x-1.1,p.z+0.3]]: tube(q[0],y,q[1],0.06,3.3,Color("e8b43c"),12,Shaper.GLOSS)
	box(p.x-0.3,y+2.3,p.z-1.43,1.6,0.08,0.06,PALE)
	box(p.x-1.13,y+2.3,p.z-0.55,0.06,0.08,1.7,PALE)
	block(body,p.x-0.3,y+1.7,p.z-1.45,1.7,1.0,0.1)
	block(body,p.x-1.15,y+1.7,p.z-0.55,0.1,1.0,1.8)
	s.lathe(Vector3(p.x-0.3,y+3.2,p.z-0.55),[[1.35,0],[0.7,0.55],[0,0.95]],4,Shaper.GLOSS,Color("d8503c"))
	var tilt := atan2(1.36,3.3)   # 从 1.76 滑到 0.40
	s.push(Transform3D(Basis(Vector3.BACK,-tilt),Vector3(p.x+0.55+1.65,y+1.08,p.z-0.55)))
	box(0,-0.05,0,3.57,0.05,0.9,Color("f0c040"),Shaper.GLOSS)
	for k: float in [-1,1]: box(0,0,k*0.48,3.57,0.22,0.06,Color("e8743c"),Shaper.GLOSS)
	s.pop()
	var slide := StaticBody3D.new()
	root_node.add_child(slide)
	var cs := block(slide,0,0,0,3.57,0.2,1.0)
	cs.transform = Transform3D(Basis(Vector3.BACK,-tilt),Vector3(p.x+0.55+1.65,y+1.08,p.z-0.55)-Vector3(sin(tilt),cos(tilt),0)*0.1)
	slide.constant_linear_velocity = (root_node.global_basis if root_node.is_inside_tree() else Basis.IDENTITY)*Vector3(cos(tilt),-sin(tilt),0)*3.6
	var pit := Rect2(1.2,z-3.3,7.4,6.6)
	marks["球池"] = pit
	for q in [[pit.position.x,pit.position.y,pit.end.x,pit.position.y],[pit.end.x,pit.position.y,pit.end.x,pit.end.y],[pit.position.x,pit.end.y,pit.position.x+2.6,pit.end.y],[pit.end.x-2.6,pit.end.y,pit.end.x,pit.end.y],[pit.position.x,pit.position.y,pit.position.x,z-1.2],[pit.position.x,z+0.1,pit.position.x,pit.end.y]]:
		var o := Vector2((q[0]+q[2])/2.0,(q[1]+q[3])/2.0)
		var size := Vector2(maxf(0.24,absf(q[2]-q[0])),maxf(0.24,absf(q[3]-q[1])))
		soft(o.x,y,o.y,size.x,0.55,size.y,Color("5fae5a") if size.x>size.y else Color("3f8fc0"),0.08,0.0,Shaper.GLOSS)
		block(body,o.x,y,o.y,size.x,0.55,size.y)
	put(root_node,done("playground"))
	jobs.push_front(ball_pit)

func ball_pit() -> void:
	var y := H*2+0.05
	var z := (BACK+far)/2-0.4
	var pit: Rect2 = marks["球池"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for c in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = piece("海洋球%d" % c,sphere.bind(c))[0]
		mm.instance_count = 420
		for i in 420: mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(pit.position.x+0.2,pit.end.x-0.2),y+rng.randf_range(0.20,0.40),rng.randf_range(pit.position.y+0.2,pit.end.y-0.2))))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 45
		root_node.add_child(mi)
	# 右边一圈给大人坐的软凳
	for i in 4:
		var x := 10.6+i*1.8
		stand(root_node,"软凳%d" % i,func(): soft(0,0,0,1.0,0.44,1.0,TINT[i].lightened(0.25),0.10,0.03),Transform3D(Basis.IDENTITY,Vector3(x,y,z+1.2)))
		block(seats_body,x,y,z+1.2,1.0,0.44,1.0)
		_bench(x,y,z+1.2,PI/2)

## 四楼影城：前头卖爆米花，后头放映厅。银幕在右边墙上
func cinema() -> void:
	s = begin("cinema")
	var y := H*3+0.05
	var part := BACK-4.8
	# 隔墙，左边留门
	box((-13.6+HUB)/2,y,part,HUB+13.6,4.8,0.2,Color("5a1f28"),Shaper.WAINSCOT)
	box(-15.0,y+2.5,part,2.8,2.3,0.2,Color("5a1f28"),Shaper.WAINSCOT)
	box((-HUB-16.4)/2,y,part,HUB-16.4,4.8,0.2,Color("5a1f28"),Shaper.WAINSCOT)
	block(body,(-13.6+HUB)/2,y,part,HUB+13.6,4.8,0.2)
	block(body,(-HUB-16.4)/2,y,part,HUB-16.4,4.8,0.2)
	block(body,-15.0,y+2.5,part,2.8,2.3,0.2)
	for x: float in [-16.4,-13.6]: box(x,y,part,0.12,2.56,0.28,GOLD,Shaper.METAL)
	# 卖品部
	box(4,y,part+1.2,7.0,1.0,0.8,Color("5a1f28"),Shaper.GLOSS)
	box(4,y+1.0,part+1.2,7.1,0.06,0.9,PALE,Shaper.QUARTZ)
	lamp(4,y+0.08,part+1.61,6.8,0.03)
	block(body,4,y,part+1.2,7.1,1.1,0.9)
	marks["影城柜台"] = Vector3(4,y,part+1.2)
	box(6.2,y+1.06,part+1.1,0.9,1.0,0.6,Color("d8443c"),Shaper.GLOSS)
	box(6.2,y+1.20,part+1.41,0.76,0.58,0.012,Color("b08450"),Shaper.GLOW)
	for i in 60: s.ell(Vector3(5.86+fmod(i*0.618,1.0)*0.68,y+1.22+0.22*fmod(i*0.37,1.0),part+1.44),Vector3.ONE*0.035,6,4,Shaper.PLAIN,Color("f6e2a0") if i%3 else PALE)
	for i in 5: _bucket(2.4+i*0.24,y+1.06,part+1.25)
	# 放映厅：一排比一排高
	var z0 := far+0.7
	var z1 := part-1.7
	var rows := 9
	var n := floori((z1-z0)/0.64)
	marks["座"] = []
	var chairs := []
	for i in rows:
		var x := 9.0-i*2.05
		var up := 0.18*i
		if i:
			box(x+0.1,y,(far+part)/2,2.05,up,part-far-0.2,Color("2c2224"),Shaper.WOOL)
			block(body,x+0.1,y,(far+part)/2,2.05,up,part-far-0.2)
			box(x+1.12,y+up-0.03,(far+part)/2,0.02,0.02,part-far-0.3,LIGHT,Shaper.GLOW)
		for j in n:
			var o := Vector3(x,y+up,z0+(j+0.5)*(z1-z0)/n)
			chairs.append(Transform3D(Basis(Vector3.UP,-PI/2),o))
			block(seats_body,o.x-0.05,o.y,o.z,0.6,0.62,0.62)
			marks["座"].append([o,-PI/2])
	box(-10.35,y,(far+part)/2,3.6,0.18*(rows-1),part-far-0.2,Color("2c2224"),Shaper.WOOL)   # 最后一排身后
	block(body,-10.35,y,(far+part)/2,3.6,0.18*(rows-1),part-far-0.2)
	for i in 6:
		box(-12.25-i*0.32,y,(far+part)/2,0.34,maxf(0.02,0.18*(rows-1)*(1-(i+1)/7.0)),part-far-0.2,Color("2c2224"),Shaper.WOOL)
		block(body,-12.25-i*0.32,y,(far+part)/2,0.34,maxf(0.02,0.18*(rows-1)*(1-(i+1)/7.0)),part-far-0.2)
	for i in 7: for k: float in [far+0.14,part-0.13]: box(-12+i*4.2,y+0.5,k,2.6,3.4,0.06,Color("3a2a30"),Shaper.WOOL)   # 吸音板
	put(root_node,done("cinema"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = piece("影厅椅",cinema_seat)[0]
	mm.instance_count = chairs.size()
	for i in chairs.size(): mm.set_instance_transform(i,chairs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45
	root_node.add_child(mi)
	var tall := minf(3.9,(part-far-1.0)/2.35)
	panel(root_node,Transform3D(Basis(Vector3.UP,-PI/2),Vector3(HUB-0.16,y+0.55+tall/2,(far+part)/2)),tall*2.35,tall,screen(1,0,2.35,1.25),60)
	signboard("1 号 厅",Transform3D(Basis.IDENTITY,Vector3(-15,y+2.95,part+0.12)),0.0055)
	signboard("爆 米 花 · 可 乐 · 电 影 票",Transform3D(Basis.IDENTITY,Vector3(4,y+3.0,part+0.12)),0.0055)
	for i in 3:   # 海报灯箱
		panel(root_node,Transform3D(Basis.IDENTITY,Vector3(-11.5+i*2.6,y+1.75,part+0.12)),1.6,2.2,screen(1,i+1,0.73,0.9),35)

func _bucket(x: float,y: float,z: float) -> void:
	for i in 10:
		var a := i*TAU/10
		var b := (i+1)*TAU/10
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		var o := Vector3(x,y,z)
		s.quad(o+u*0.06,o+v*0.06,o+v*0.085+Vector3.UP*0.17,o+u*0.085+Vector3.UP*0.17,(u+v).normalized(),Shaper.GLOSS,PALE if i%2 else Color("d8342c"))
	for i in 12: s.ell(Vector3(x+cos(i*2.4)*0.06*sqrt(i/12.0),y+0.17+0.01*(i%3),z+sin(i*2.4)*0.06*sqrt(i/12.0)),Vector3.ONE*0.025,6,4,Shaper.PLAIN,Color("f6e2a0"))
