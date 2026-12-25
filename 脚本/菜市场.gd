extends "res://脚本/沿街陈设.gd"
## 菜市场的场子：牌子后面那几间临街商铺打通，搭成一座能走进去的市场。全城每一处都用这一份。
## 坐标：原点在门脸正中，+Z 朝街，-Z 进门，场内地面高 FLOOR。摊子各有自己的坐标，见 stalls()：
## x 顺着柜台，柜台前沿在 z=0，顾客站 +Z，摊主站 -Z。人和买卖在 市场摊位.gd，两边都照 stalls()、BINS 对位置。
const OPEN := 6.0
const CLOSE := 19.5
const DEEP := 12.7          ## 楼深 13 米，留一层后墙
const FLOOR := 0.11
const LENGTH := 3.6         ## 一个摊子多长
const BINS := [-1.38,-0.60,0.18,0.96]
const BIN := 0.72
const SCALE := Vector3(1.55,0.94,-0.34)
const TILT := 0.30          ## 货台前低后高
const TIP := 0.80           ## 货台前沿多高
const GREEN := Color("1f6b52")
const TILE := Color("e6ebe6")
const OUTFIT := {"蔬菜":1,"水果":6,"鲜肉":9,"水产":7,"豆制品":0,"蛋粮":6,"叶菜":1}
const TONES := {"蔬菜":Color("4d7f3c"),"水果":Color("c9742c"),"鲜肉":Color("a83a30"),"水产":Color("2f6f94"),"豆制品":Color("a8813c"),"蛋粮":Color("8a5f3a"),"叶菜":Color("3f8a58")}
## 每个摊子四样：[名字, 一斤多少钱, 一件最轻几两, 最重几两, 一件叫什么]
const GOODS := {
	"蔬菜":[["番茄",4.0,2,5,"个"],["土豆",2.0,2,6,"个"],["黄瓜",4.0,2,4,"根"],["茄子",5.0,3,6,"个"]],
	"水果":[["苹果",6.0,3,5,"个"],["橙子",5.0,3,5,"个"],["香蕉",4.0,5,9,"把"],["葡萄",8.0,5,10,"串"]],
	"鲜肉":[["五花肉",16.0,5,12,"块"],["羊腿肉",38.0,6,12,"块"],["排骨",28.0,6,14,"扇"],["牛腱子",42.0,6,12,"块"]],
	"水产":[["鲤鱼",10.0,15,28,"条"],["带鱼",18.0,4,8,"段"],["大虾",35.0,2,4,"把"],["花甲",9.0,3,6,"捧"]],
	"豆制品":[["豆腐",3.0,6,9,"块"],["豆腐干",8.0,2,4,"摞"],["豆芽",2.5,3,5,"把"],["粉条",7.0,3,5,"捆"]],
	"蛋粮":[["鸡蛋",5.5,1,1,"个"],["小米",6.0,8,12,"袋"],["莜面",5.0,8,12,"袋"],["红枣",12.0,4,7,"袋"]],
	"叶菜":[["大白菜",1.2,20,40,"棵"],["菠菜",4.0,3,6,"把"],["大葱",3.0,2,4,"根"],["香菇",9.0,1,2,"朵"]]}

var slabs := {}    # 摊子的网格
var bits := {}     # 一件货的网格

# ───────── 选址 ─────────
## 给每处菜市场在牌子后面的临街楼里定下连着的四间（楼小就少几间），写进 places：wide 总宽、unit 一间宽、first 从第几间起、span 几间、fh 层高、core 楼的正中。
## 有二十来处的牌子没贴着商铺，挪到最近的一栋门脸上。返回 楼的正中 -> 那条记录
static func settle(city: City) -> Dictionary:
	var sites := {}
	var shops := {}
	for c in city.boxes:
		var b: PackedFloat32Array = city.boxes[c]
		for i in range(0,b.size(),7):
			if absf(b[i+3]-6.5)>0.02 or b[i+5]>0.1 or b[i+2]<5.2: continue
			var top := b[i+6]
			if absf(top-3.9)>0.05 and absf(top-7.2)>0.05 and absf(top-10.8)>0.05: continue
			shops.get_or_add(Vector2i(floori(b[i]/40),floori(b[i+1]/40)),[]).append([Vector2(b[i],b[i+1]),b[i+2],b[i+4],top])
	var clinics := {}
	for p: Dictionary in city.places: if p.k=="卫生站": clinics.get_or_add(Vector2i(floori(p.gx/40),floori(p.gz/40)),[]).append(Vector2(p.gx,p.gz))
	for p: Dictionary in city.places:
		if p.k!="菜市场" or not p.has("gx"): continue
		var g := Vector2(p.gx,p.gz)
		var k := Vector2i(floori(g.x/40),floori(g.y/40))
		var best := {}
		var least := 60.0
		for x in range(-2,3):
			for z in range(-2,3):
				for q in shops.get(k+Vector2i(x,z),[]):
					if sites.has(key(q[0])): continue
					var yaw: float = q[2]+PI   # 楼的 -Z 朝街
					var ux := Vector2(cos(yaw),-sin(yaw))
					var uz := Vector2(sin(yaw),cos(yaw))
					var wide: float = q[1]*2
					var cols := floori(wide/4.2+0.001)
					var unit := wide/cols
					var span := mini(4,cols)
					var first := clampi(roundi((g-q[0]).dot(ux)/unit+(cols-span)/2.0),0,cols-span)
					var door: Vector2 = q[0]+uz*6.5+ux*((first+span/2.0)*unit-q[1])
					var far := absf((g-q[0]).dot(uz)-6.5)+maxf(0,absf((g-q[0]).dot(ux))-q[1])+(4-span)*4.0
					if far>=least: continue
					for near in clinics.get(Vector2i(floori(door.x/40),floori(door.y/40)),[]): if door.distance_to(near)<span*unit/2+5.5: far += 30
					if far>=least: continue
					least = far
					best = {gx=door.x,gz=door.y,gyaw=wrapf(yaw,-PI,PI),core=q[0],wide=span*unit,unit=unit,first=first,span=span,fh=3.9 if absf(q[3]-3.9)<0.05 else 3.6}
		if best.is_empty(): continue
		p.merge(best,true)
		sites[key(best.core)] = p
	return sites

static func key(p: Vector2) -> Vector2i: return Vector2i((p*2).round())

static func is_open(hour: float) -> bool: return hour>=OPEN and hour<CLOSE

# ───────── 摊位 ─────────
## 场子多宽就摆几个摊：[种类, 柜台前沿正中在场内哪儿]
static func stalls(wide: float) -> Array:
	var x := wide/2-1.95
	var list := [["蔬菜",_stand(-x,-2.95,PI/2)],["水果",_stand(x,-2.95,-PI/2)],["鲜肉",_stand(-x,-6.85,PI/2)],["水产",_stand(x,-6.85,-PI/2)]]
	if wide<12: return list+[["豆制品",_stand(0,-DEEP+1.95,0)]]
	return list+[["豆制品",_stand(-2.2,-DEEP+1.95,0)],["蛋粮",_stand(2.2,-DEEP+1.95,0)],["叶菜",_stand(0,-4.3,0)]]

static func _stand(x: float,z: float,yaw: float) -> Transform3D: return Transform3D(Basis(Vector3.UP,yaw),Vector3(x,FLOOR,z))

## 走道是一圈长方形：四个角。人都顺着它走
static func lane(wide: float) -> Array:
	var x := wide/2-1.95-(1.0 if wide>=15 else 0.75)
	return [Vector3(-x,FLOOR,-2.7),Vector3(x,FLOOR,-2.7),Vector3(x,FLOOR,-9.5),Vector3(-x,FLOOR,-9.5)]

## 第 i 格里第 j 件摆在哪（摊子坐标）。两排，每排三件
static func seat(i: int,j: int) -> Vector3:
	var along: float = BINS[i]+(j%3-1)*BIN*0.31
	var deep := 0.20+floorf(j/3.0)*0.30
	return on_top(along,deep)

static func on_top(x: float,deep: float,up := 0.0) -> Vector3:
	return Vector3(x,TIP+0.03+sin(TILT)*deep+cos(TILT)*up,-cos(TILT)*deep+sin(TILT)*up)

func warm() -> void:
	paint.set_shader_parameter("room",2.0)
	for kind: String in GOODS:
		stall_mesh(kind)
		for g in GOODS[kind]: bit(g[0])

func stall_mesh(kind: String) -> Mesh:
	if not slabs.has(kind):
		s = Shaper.new(absi(hash(kind)))
		molds = {}
		_stall(kind)
		molds = {}
		slabs[kind] = finish()
	return slabs[kind]

## 单件的货，网格共用；会动、会拿在手里，所以用不看位置的材质
func bit(title: String) -> Mesh:
	if not bits.has(title):
		s = Shaper.new(absi(hash(title)))
		_bit(title)
		var mesh := s.mesh()
		for j in mesh.get_surface_count(): if mesh.surface_get_name(j)=="实体": mesh.surface_set_material(j,stuff)
		bits[title] = mesh
	return bits[title]

func _stall(kind: String) -> void:
	var tone: Color = TONES[kind]
	var half := LENGTH/2
	# 柜台：贴白瓷砖的台身，踢脚发黑，前沿包不锈钢
	box(0,0,-0.45,LENGTH,0.10,0.82,INK.darkened(0.2))
	box(0,0.10,-0.44,LENGTH-0.06,TIP-0.16,0.86,tone.lerp(TILE,0.72),Shaper.WALL_TILE)
	box(0,TIP-0.10,0.0,LENGTH,0.09,0.035,STEEL,Shaper.METAL)
	box(0,0.52,0.0,LENGTH-0.1,0.10,0.012,tone)
	for k: float in [-1,1]: box(k*(half-0.015),0.10,-0.44,0.03,0.90,0.88,STEEL,Shaper.METAL)   # 两头的不锈钢板，瓷砖只贴到板子里侧
	s.push(Transform3D(Basis(Vector3.RIGHT,TILT),Vector3(0,TIP,0)))
	box(-0.21,-0.05,-0.42,3.12,0.05,0.84,STEEL if kind in ["鲜肉","水产"] else WOOD,Shaper.METAL if kind in ["鲜肉","水产"] else Shaper.WOOD)
	for i in 4: _bin(kind,i)
	s.pop()
	box(SCALE.x,0.10,-0.44,0.46,SCALE.y-0.10,0.82,CREAM)
	_scale_body()
	# 灯：摊子顶上一根杆挂三盏罩灯，肉摊的罩子发红
	rod(Vector3(-half,2.42,-0.55),Vector3(half,2.42,-0.55),0.018,STEEL)
	for k: float in [-1,1]: rod(Vector3(k*(half-0.03),0.9,-0.86),Vector3(k*(half-0.03),2.62,-0.86),0.022,STEEL)
	for k: float in [-1,1]: rod(Vector3(k*(half-0.03),2.42,-0.86),Vector3(k*(half-0.03),2.42,-0.55),0.018,STEEL)
	for j in 3:
		var o := Vector3((j-1)*1.05-0.2,2.02,-0.55)
		rod(o+Vector3.UP*0.17,Vector3(o.x,2.42,o.z),0.006,INK,6,Shaper.PLAIN)
		s.lathe(o,[[0.19,0],[0.17,0.05],[0.07,0.14],[0.03,0.18],[0,0.18]],18,Shaper.GLOSS,Color("b8392e") if kind=="鲜肉" else tone.darkened(0.2))
		s.ell(o+Vector3.UP*0.03,Vector3(0.055,0.055,0.055),10,6,Shaper.GLOW,Color("ffd9c4") if kind=="鲜肉" else LIGHT)
	# 摊主身后：矮架、筐
	if kind!="叶菜":
		box(-0.9,0,-1.80,1.5,0.86,0.24,WOOD.darkened(0.25),Shaper.WOOD)
		for i in 3: _crate(-1.35+i*0.46,0.86,-1.80,tone.lightened(0.1),0.40,0.20,0.22)
	else:   # 中间的岛子，背面也要好看
		box(0,0,-1.68,LENGTH,0.92,0.06,tone.lerp(TILE,0.72),Shaper.WALL_TILE)
		box(0,0.92,-1.68,LENGTH,0.03,0.10,STEEL,Shaper.METAL)
		for i in 4: _crate(-1.2+i*0.8,0,-1.90,Color("3f7f9a"),0.62,0.26,0.36)
	if kind=="鲜肉": for i in 6: hung_at(-1.45+i*0.52,i)

func hung_at(x: float,n: int) -> void: turned("挂%d" % (n%3),x,2.42,-0.55,Basis(Vector3.UP,0.4*(n%2)),_hung.bind(n))

func _crate(x: float,y: float,z: float,c: Color,w: float,h: float,d: float) -> void:
	box(x,y,z,w-0.03,0.02,d-0.03,c.darkened(0.25))
	for k: float in [-1,1]:
		box(x,y,z+k*(d/2-0.01),w,h,0.02,c)
		box(x+k*(w/2-0.01),y,z,0.02,h,d-0.04,c)
		for j in 2: box(x,y+h*(0.25+j*0.32),z+k*d/2,w*0.86,h*0.16,0.004,c.darkened(0.45))

## 电子秤的身子。秤盘在 SCALE，屏幕朝顾客，数字由 市场摊位.gd 写
func _scale_body() -> void:
	var o := SCALE
	soft(o.x,o.y,o.z,0.36,0.07,0.30,Color("e4e8e8"),0.015,0.0,Shaper.GLOSS)
	box(o.x,o.y+0.075,o.z,0.36,0.012,0.30,STEEL,Shaper.METAL)
	rod(Vector3(o.x,o.y+0.05,o.z-0.18),Vector3(o.x,o.y+0.40,o.z-0.18),0.016,STEEL)
	soft(o.x,o.y+0.38,o.z-0.18,0.40,0.17,0.05,INK,0.012,0.0,Shaper.GLOSS)

## 一格货台，坐标已经斜好：y=0 是台面，-z 往里
func _bin(kind: String,i: int) -> void:
	var x: float = BINS[i]
	var title: String = GOODS[kind][i][0]
	var deep := 0.72
	match kind:
		"鲜肉":
			box(x,0,-0.42,BIN,0.022,deep+0.06,STEEL.lightened(0.15),Shaper.METAL)
			for k: float in [-1,1]: box(x+k*BIN/2,0,-0.42,0.012,0.045,deep+0.07,STEEL,Shaper.METAL)
			for j in 9: frond(Vector3(x-0.32+j*0.08,0.02,-0.03),Vector3(0.1*(j%3-1),0.8,0.5),0.07,0.04,Color("4f8a3c"),0.1)
		"水产":
			box(x,0,-0.42,BIN,0.035,deep+0.06,Color("dfeaf0"),Shaper.GLOSS)
			for j in 60:   # 碎冰，深浅两色的高度错开一毫米
				var q := Vector2(s.rf()-0.5,s.rf()-0.5)
				box(x+q.x*0.66,0.02,-0.42+q.y*0.70,0.05+s.rf()*0.03,0.025+floorf(s.rf()*9)*0.002+0.001*float(j%3==0),0.045,Color("eef6fa") if j%3 else Color("cfe2ec"),Shaper.GLOSS)
			box(x+BIN/2,0,-0.42,0.014,0.07,deep+0.07,STEEL,Shaper.METAL)
		_:
			var side: Color = Color("3c8a5c") if kind in ["蔬菜","叶菜"] else (Color("c99a5a") if kind=="水果" else WOOD)
			for k: float in [-1,1]:
				box(x+k*(BIN/2-0.01),0,-0.42,0.018,0.10,deep+0.04,side)
				box(x,0,-0.42+k*(deep/2+0.01),BIN,0.10,0.018,side)
			box(x,0,-0.42,BIN-0.03,0.012,deep,side.darkened(0.4))
			var count := {"番茄":35,"土豆":35,"苹果":35,"橙子":35,"黄瓜":14,"茄子":12,"香菇":48,"鸡蛋":56,"葡萄":12,"菠菜":10,"大葱":16,"香蕉":8}.get(title,0) as int
			if title in ["小米","莜面","红枣"]:   # 散粮堆成尖，成袋的压在上头
				s.ell(Vector3(x,0.02,-0.42),Vector3(0.33,0.075,0.34),16,8,Shaper.WOOL,{"小米":Color("e0b545"),"莜面":Color("d8cbb0"),"红枣":Color("54231c")}[title])
				return
			# 底下垫着的一层，不能挑；能挑的六件压在上面
			var cols := {"鸡蛋":8,"香菇":8,"黄瓜":2,"茄子":4,"葡萄":4,"菠菜":5,"大葱":2,"香蕉":4}.get(title,7) as int
			for j in count:
				var row := ceili(float(count)/cols)
				var at := Vector3(x+((j%cols+0.5)/cols-0.5)*(BIN-0.09)+s.rnd(-0.01,0.01),0.012,-0.42+(((j/cols)+0.5)/row-0.5)*(deep-0.08)+s.rnd(-0.01,0.01))
				turned("垫"+title,at.x,at.y,at.z,Basis(Vector3.UP,s.rnd(-0.25,0.25) if title in ["黄瓜","大葱","茄子","菠菜"] else s.rnd(0,TAU)),_bit.bind(title))

func _path(points: Array,r: float,c: Color,n := 8,mat := Shaper.PLAIN) -> void: s.path(points,r,n,mat,c)

## 一件货：底面正中在原点
func _bit(title: String) -> void:
	match title:
		"番茄":
			s.ell(Vector3(0,0.036,0),Vector3(0.044,0.037,0.044),12,7,Shaper.GLOSS,Color("c93424"))
			for i in 5: frond(Vector3(0,0.071,0),Vector3(cos(i*1.257),0.15,sin(i*1.257)),0.028,0.010,Color("4d7a34"),0.2)
		"土豆":
			s.ell(Vector3(0,0.034,0),Vector3(0.055,0.034,0.043),11,7,Shaper.PLAIN,Color("b8935a"),0.05)
			for i in 4: s.ell(Vector3(cos(i*2.1)*0.034,0.056,sin(i*2.1)*0.024),Vector3(0.005,0.003,0.004),5,3,Shaper.PLAIN,Color("7d5f36"))
		"黄瓜":
			_path([Vector3(-0.13,0.022,0),Vector3(-0.06,0.024,0.008),Vector3(0.03,0.024,0.010),Vector3(0.12,0.022,0)],0.020,Color("3f7530"),9)
			for k: float in [-1,1]: s.ell(Vector3(k*0.128,0.022,0),Vector3(0.018,0.018,0.018),8,5,Shaper.PLAIN,Color("4f8438"))
			for i in 14: s.ell(Vector3(-0.11+i*0.017,0.038+0.004*(i%2),0.004+0.010*(i%3-1)),Vector3(0.003,0.003,0.003),4,3,Shaper.PLAIN,Color("8fae62"))
			s.ell(Vector3(0.145,0.024,0),Vector3(0.012,0.007,0.007),6,4,Shaper.PLAIN,Color("d9b63c"))
		"茄子":
			loft([ring(Vector3(0,0,0),0.001,0.001,12),ring(Vector3(0,0.010,0),0.030,0.030,12),ring(Vector3(0,0.07,0),0.041,0.041,12),ring(Vector3(0,0.13,0),0.034,0.034,12),ring(Vector3(0,0.19,0),0.022,0.022,12)].map(func(q): return q.map(func(v): return Vector3(v.x,0.041+v.z,0.10-v.y))),Color("46264f"),Shaper.GLOSS)
			s.ell(Vector3(0,0.041,-0.092),Vector3(0.026,0.026,0.016),10,5,Shaper.PLAIN,Color("6a8a44"))
			rod(Vector3(0,0.041,-0.10),Vector3(0.006,0.050,-0.135),0.006,Color("6a7a3a"),6,Shaper.PLAIN)
		"苹果": _fruit(0)
		"橙子": _fruit(1)
		"香蕉":
			for i in 5:
				var a := (i-2)*0.19
				var v := func(r: float,y: float) -> Vector3: return Vector3(sin(a)*r,y,0.09-cos(a)*r)
				_path([v.call(0.02,0.055),v.call(0.07,0.040),v.call(0.13,0.026),v.call(0.18,0.034)],0.016,Color("e3b93a"),7)
				s.ell(v.call(0.185,0.036),Vector3(0.008,0.008,0.008),5,3,Shaper.PLAIN,Color("4a3a20"))
			s.ell(Vector3(0,0.056,0.075),Vector3(0.022,0.014,0.016),7,4,Shaper.PLAIN,Color("9a8a3a"))
		"葡萄":
			for i in 26:
				var u := i/26.0
				var a := i*2.4
				var r := 0.045*(1-u*0.75)
				s.ell(Vector3(cos(a)*r,0.022+0.028*absf(sin(a*0.7))*(1-u),-0.07+u*0.16),Vector3(0.016,0.016,0.016),6,4,Shaper.GLOSS,Color("5a2f5f").lightened(i%4*0.05))
			rod(Vector3(0,0.03,-0.07),Vector3(0.004,0.05,-0.115),0.004,Color("6a5a34"),5,Shaper.PLAIN)
		"五花肉":
			for j in 6: soft(0,j*0.012,0,0.20,0.0125,0.10,[Color("e8c4b0"),Color("b8483c"),Color("f0dccb"),Color("b03c34"),Color("efd9c8"),Color("a8362e")][j],0.004,0.0,Shaper.GLOSS)
		"羊腿肉":
			s.ell(Vector3(0,0.045,0),Vector3(0.095,0.045,0.062),14,8,Shaper.GLOSS,Color("a63a34"),0.04)
			s.ell(Vector3(-0.02,0.062,0.004),Vector3(0.060,0.031,0.040),12,6,Shaper.GLOSS,Color("e6cfc0"))
			rod(Vector3(0.08,0.045,0),Vector3(0.135,0.050,0),0.012,Color("f0e6d4"),8,Shaper.PLAIN)
		"排骨":
			box(0,0.008,0,0.22,0.026,0.13,Color("a8403a"),Shaper.GLOSS)
			for i in 5:
				_path([Vector3(-0.088+i*0.044,0.030,-0.075),Vector3(-0.088+i*0.044,0.041,0),Vector3(-0.088+i*0.044,0.030,0.078)],0.011,Color("e6cdb8"),7)
				s.ell(Vector3(-0.066+i*0.044,0.034,0),Vector3(0.012,0.009,0.060),7,4,Shaper.GLOSS,Color("b04a40"))
		"牛腱子":
			s.ell(Vector3(0,0.042,0),Vector3(0.105,0.042,0.052),14,8,Shaper.GLOSS,Color("7f2a28"),0.05)
			for i in 4: _path([Vector3(-0.07,0.062,-0.02+i*0.013),Vector3(0,0.084,-0.024+i*0.016),Vector3(0.07,0.062,-0.02+i*0.013)],0.0025,Color("d8b8a8"),4)
		"鲤鱼":
			var c := Color("8f8460")
			s.ell(Vector3(0,0.036,0),Vector3(0.052,0.032,0.155),14,10,Shaper.GLOSS,c)
			s.ell(Vector3(0,0.034,0.10),Vector3(0.042,0.029,0.062),12,7,Shaper.GLOSS,c.darkened(0.18))
			s.ell(Vector3(-0.018,0.032,0),Vector3(0.040,0.026,0.140),12,7,Shaper.GLOSS,Color("d8cda8"))
			for k: float in [-1,1]: s.quad(Vector3(0,0.036,-0.14),Vector3(k*0.052,0.036,-0.215),Vector3(k*0.030,0.040,-0.20),Vector3(0,0.040,-0.17),Vector3.UP,Shaper.PLAIN,Color("a8603c"))
			s.ell(Vector3(0.022,0.054,0.122),Vector3(0.008,0.006,0.008),7,4,Shaper.GLOSS,INK)
			for i in 12: s.ell(Vector3(-0.02+(i%3)*0.018,0.064-0.004*absf(i%3-1),-0.09+i/3*0.045),Vector3(0.008,0.003,0.013),5,3,Shaper.GLOSS,c.lightened(0.18))
		"带鱼":
			for i in 3: soft((i-1)*0.052,0.0,0.006*(i%2),0.046,0.020,0.20,Color("c3ccd3").lightened(0.06*(i%2)),0.008,0.0,Shaper.METAL)
			for i in 3: box((i-1)*0.052,0.020,0.006*(i%2),0.006,0.003,0.19,Color("6f7f8c"))
		"大虾":
			for i in 4:
				var o := Vector3((i%2-0.5)*0.08,0.014,(i/2-0.5)*0.085)
				var p := []
				for j in 6: p.append(o+Vector3(cos(j*0.62-0.6)*0.034,0.004,sin(j*0.62-0.6)*0.034))
				_path(p,0.011,Color("c98a72"),7,Shaper.GLOSS)
				for j in 2: _path([p[0],p[0]+Vector3(0.02,0.012,-0.03-j*0.012),p[0]+Vector3(0.045,0.004,-0.04-j*0.02)],0.0014,Color("a8543c"),4)
		"花甲":
			for i in 11:
				var o := Vector3(cos(i*2.4),0,sin(i*2.4))*sqrt(i)*0.024+Vector3.UP*(0.016+0.012*float(i<4))
				s.ell(o,Vector3(0.024,0.013,0.019),9,5,Shaper.GLOSS,[Color("b8a488"),Color("8f7a62"),Color("cdbda0")][i%3])
				_path([o+Vector3(-0.016,0.010,0),o+Vector3(0,0.0135,0.002),o+Vector3(0.016,0.010,0)],0.0016,Color("5f4c3a"),4)
		"豆腐":
			soft(0,0,0,0.16,0.055,0.13,Color("f3ecd8"),0.008)
			for k in 2: box((k-0.5)*0.054,0.0545,0,0.003,0.002,0.125,Color("d8ceb4"))
		"豆腐干": for j in 4: soft(s.rnd(-0.006,0.006),j*0.016,s.rnd(-0.006,0.006),0.095,0.015,0.095,Color("a87a44").lightened(j%2*0.07),0.004)
		"豆芽":
			for i in 34:
				var a := s.rnd(0,TAU)
				var o := Vector3(s.rnd(-0.05,0.05),0.010+s.rf()*0.032,s.rnd(-0.045,0.045))
				var d := Vector3(cos(a),s.rnd(-0.1,0.25),sin(a))*0.036
				_path([o-d,o,o+d],0.0032,Color("f0ecdc"),4)
				s.ell(o+d,Vector3(0.007,0.006,0.007),5,3,Shaper.PLAIN,Color("dcc05a"))
		"粉条":
			for i in 20: _path([Vector3(s.rnd(-0.036,0.036),0.006+s.rf()*0.045,-0.13),Vector3(s.rnd(-0.026,0.026),0.008+s.rf()*0.034,0),Vector3(s.rnd(-0.036,0.036),0.006+s.rf()*0.045,0.13)],0.0042,Color("b9b29a"),4,Shaper.GLOSS)
			box(0,0,0,0.075,0.052,0.028,Color("b8473a"))
		"鸡蛋": s.lathe(Vector3.ZERO,[[0,0],[0.014,0.003],[0.022,0.018],[0.021,0.034],[0.012,0.050],[0,0.056]],12,Shaper.PLAIN,Color("d9a87c"))
		"小米","莜面","红枣":
			var c: Color = {"小米":Color("dfb243"),"莜面":Color("dccfb4"),"红枣":Color("84301f")}[title]
			loft([ring(Vector3(0,0.0,0),0.055,0.040,12),ring(Vector3(0,0.03,0),0.074,0.056,12,0.03),ring(Vector3(0,0.10,0),0.068,0.052,12,0.04),ring(Vector3(0,0.135,0),0.018,0.016,12),ring(Vector3(0,0.17,0),0.034,0.030,12,0.10)],c,Shaper.GLOSS)
			s.tube(Vector3(0,0.130,0),Vector3(0,0.142,0),0.021,0.021,10,Shaper.PLAIN,Color("b8392e"),true)
		"大白菜":
			s.ell(Vector3(0,0.075,0.03),Vector3(0.070,0.070,0.12),14,9,Shaper.PLAIN,Color("e9ecd6"))
			for i in 16:
				var a := i*2.4
				var at := Vector3(cos(a)*0.052,0.078+sin(a)*0.052,-0.01-0.02*(i%3))
				frond(at,Vector3(cos(a)*0.35,sin(a)*0.35+0.1,-1),0.15,0.12,Color("9fbf62").lerp(Color("5f9440"),(i%4)*0.25),0.0)
			s.ell(Vector3(0,0.072,0.145),Vector3(0.034,0.034,0.016),10,5,Shaper.PLAIN,Color("f2efe0"))
		"菠菜":
			for i in 13:
				var x := (i%5-2)*0.014
				var bend := Vector3(s.rnd(-0.2,0.2),s.rnd(0.05,0.4),-1)
				var o := Vector3(x,0.012+i/5*0.012,0.09)
				_path([o,o+bend.normalized()*0.09],0.0035,Color("7fae52"),5)
				frond(o+bend.normalized()*0.08,bend,0.11,0.055,Color("2f6b33").lightened(i%3*0.05),0.1)
			s.ell(Vector3(0,0.02,0.092),Vector3(0.030,0.016,0.012),8,4,Shaper.PLAIN,Color("c2685a"))
			box(0,0.004,0.045,0.082,0.040,0.012,Color("c9a24a"))
		"大葱":
			_path([Vector3(0.30,0.016,0),Vector3(0.16,0.016,0.003),Vector3(0.04,0.017,0)],0.013,Color("f3f1e2"),8)
			_path([Vector3(0.05,0.017,0),Vector3(-0.04,0.018,0.004)],0.013,Color("b5d08a"),8)
			for i in 3: _path([Vector3(-0.03,0.018,0),Vector3(-0.15,0.022+i*0.006,(i-1)*0.022),Vector3(-0.29,0.010,(i-1)*0.042)],0.008,Color("4f8a44").lightened(i*0.05),6)
			for i in 7: rod(Vector3(0.30,0.016,0),Vector3(0.325,0.010+i%3*0.006,(i-3)*0.006),0.0012,Color("e0d8bc"),3,Shaper.PLAIN)
		"香菇":
			s.lathe(Vector3(0,0.016,0),[[0,0.0],[0.034,0.004],[0.037,0.013],[0.026,0.026],[0,0.031]],12,Shaper.PLAIN,Color("6d4a30"))
			s.tube(Vector3(0,0,0),Vector3(0,0.018,0),0.010,0.012,8,Shaper.PLAIN,Color("e4d8c0"))
			for i in 5: s.ell(Vector3(cos(i*1.257)*0.018,0.041,sin(i*1.257)*0.018),Vector3(0.007,0.002,0.004),5,3,Shaper.PLAIN,Color("b99a74"))

# ───────── 场子 ─────────
## 搭在 b.root 底下。b 见 沿街内景.gd 的 select_market()
func build(b: Dictionary) -> void:
	warm()
	var node: Node3D = b.root
	var wide: float = b.w
	var a := wide/2-0.05
	var lift := Transform3D(Basis.IDENTITY,Vector3.UP*FLOOR)
	s = Shaper.new(b.seed_id)
	molds = {}
	var high := 3.12
	box(0,-0.08,-DEEP/2,wide-0.1,0.08,DEEP,Color("b4b6ae"))
	box(0,high,-DEEP/2,wide-0.1,0.10,DEEP,Color("dfe0d8"))
	box(0,0,-DEEP+0.07,wide-0.1,1.7,0.06,TILE,Shaper.WALL_TILE)
	box(0,1.7,-DEEP+0.06,wide-0.1,high-1.7,0.06,Color("ebe9de"))
	box(0,1.66,-DEEP+0.115,wide-0.1,0.09,0.03,GREEN)
	for k: float in [-1,1]:
		box(k*(a-0.03),0,-DEEP/2,0.06,1.7,DEEP,TILE,Shaper.WALL_TILE)
		box(k*(a-0.03),1.7,-DEEP/2,0.06,high-1.7,DEEP,Color("ebe9de"))
		box(k*(a-0.075),1.66,-DEEP/2,0.03,0.09,DEEP-0.2,GREEN)
	box(0,2.30,-0.10,wide-0.1,high-2.30,0.10,GREEN)   # 门头里面
	for j in 4: box(0,high-0.18,-1.6-j*3.1,wide-0.2,0.18,0.16,Color("cfd2ca"))   # 梁
	var lanes := lane(wide)
	for k: float in [-1,1]:
		var x: float = k*lanes[1].x
		for j in 4: lamp(x,high-0.09,-0.95 if j==0 else -0.05-j*3.1,0.16,1.0 if j==0 else 2.3)
		box(k*(lanes[1].x+0.0),0.001,-6.1,0.16,0.004,6.8,Color("7f8580"),Shaper.METAL)   # 明沟的铁篦子
		for j in 34: box(x,0.004,-2.8-j*0.2,0.12,0.003,0.05,INK)
	for j in 3: lamp((j-1)*wide*0.26,high-0.09,-9.6,1.8,0.16)
	# 风管和吊扇
	s.tube(Vector3(-a+0.1,high-0.42,-9.0),Vector3(a-0.1,high-0.42,-9.0),0.15,0.15,14,Shaper.METAL,Color("bfc6c8"))
	# 后墙：公示栏、钟
	var board := wide/2-1.3
	box(-board,1.78,-DEEP+0.13,1.5,0.92,0.04,GREEN.darkened(0.2))
	box(board,1.78,-DEEP+0.13,1.5,0.92,0.04,GREEN.darkened(0.2))
	for k: float in [-1,1]: for i in 4: box(k*board-0.5+i*0.335,1.88,-DEEP+0.155,0.28,0.52,0.008,CREAM)
	s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,2.40,-DEEP+0.13)))
	s.lathe(Vector3.ZERO,[[0,0],[0.21,0],[0.21,0.03],[0.185,0.035],[0,0.03]],24,Shaper.PLAIN,CREAM)
	s.pop()
	# 门口地垫、墙角空筐
	box(0,0,-0.62,minf(4.6,wide*0.5),0.012,0.9,Color("3a4a42"),Shaper.WOOL)
	if wide>=12:
		for k: float in [-1,1]: for j in 4: _crate(k*(a-0.55),j*0.27,-DEEP+0.75,[Color("3c8a5c"),Color("3f7f9a"),Color("c9742c")][(j+int(k>0))%3],0.62,0.26,0.44)
	put(node,finish(),lift)
	molds = {}
	var body := StaticBody3D.new()
	node.add_child(body)
	block(body,0,0,-DEEP/2,wide,FLOOR,DEEP)
	block(body,0,0,-DEEP,wide,3.4,0.2)
	block(body,0,high+FLOOR,-DEEP/2,wide,0.12,DEEP)
	for k: float in [-1,1]: block(body,k*(wide/2-0.045),0,-DEEP/2,0.09,3.4,DEEP)
	for i in b.place.span+1: block(body,clampf(i*b.place.unit-wide/2,-wide/2+0.14,wide/2-0.14),0,0,0.28,3.3,0.24)
	block(body,0,2.52,0,wide,0.8,0.2)
	block(body,0,-0.024,0.47,wide,0.08,1.02,0.115)   # 门槛前的短坡
	# 摊子
	for q in stalls(wide):
		var at: Transform3D = q[1]
		put(node,stall_mesh(q[0]),at)
		_wall(body,at,Vector3(0,0,-0.44),Vector3(LENGTH,1.02,0.88))
		_wall(body,at,Vector3(-0.9,0,-1.80) if q[0]!="叶菜" else Vector3(0,0,-1.86),Vector3(1.5,1.0,0.24) if q[0]!="叶菜" else Vector3(LENGTH,0.95,0.44))
		if q[0]=="叶菜": for k: float in [-1,1]: _wall(body,at,Vector3(k*LENGTH/2,0,-1.2),Vector3(0.06,1.0,0.8))
		_words(node,q[0]+("区" if q[0]!="叶菜" else " 菌菇"),at*Transform3D(Basis.IDENTITY,Vector3(0,2.50,-0.50)),0.0042,LIGHT,TONES[q[0]])
		for i in 4:
			var g: Array = GOODS[q[0]][i]
			_words(node,"%s\n%s 元/斤" % [g[0],String.num(g[1],1).trim_suffix(".0")],at*Transform3D(Basis(Vector3.RIGHT,-0.15),Vector3(BINS[i],TIP-0.115,0.035)),0.00125,Color("fff6da"),Color("22392f"),9)
	_words(node,"放心肉菜公示",Transform3D(Basis.IDENTITY,Vector3(-board,2.57+FLOOR,-DEEP+0.17)),0.0021,LIGHT,GREEN)
	_words(node,"今日菜价",Transform3D(Basis.IDENTITY,Vector3(board,2.57+FLOOR,-DEEP+0.17)),0.0021,LIGHT,GREEN)

func _wall(body: StaticBody3D,at: Transform3D,p: Vector3,size: Vector3) -> void:
	var q := at*p
	block(body,q.x,q.y,q.z,size.x,size.y,size.z).basis = at.basis

func _words(node: Node3D,words: String,at: Transform3D,px: float,ink: Color,edge: Color,far := 24.0) -> void:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 64
	l.pixel_size = px
	l.outline_size = 22
	l.modulate = ink
	l.outline_modulate = edge
	l.double_sided = false
	l.visibility_range_end = far
	node.add_child(l)
	l.transform = at

# ───────── 门脸 ─────────
## 街上看得见的那一面，远近都在：柱子、大牌子、雨棚、卷帘门。用街上的材质，跟着日光走
static func portal(q: Shaper,p: Dictionary) -> void:
	var w: float = p.wide
	var top: float = p.fh*0.67
	for i in p.span+1:
		var x := clampf(i*p.unit-w/2,-w/2+0.19,w/2-0.19)
		q.box(x-0.18,0,-0.10,x+0.18,top+0.1,0.16,Shaper.WALL_TILE,Color("d9ddd4"))
		q.box(x-0.21,0,-0.12,x+0.21,0.42,0.20,Shaper.CONCRETE,Color("7f8a84"))
	# 居民楼一层顶上有圈檐口，挑出 0.27（柱头 0.22）。牌子要比它们都靠外，平了就闪
	q.box(-w/2,top,-0.05,w/2,p.fh+0.02,0.24,Shaper.PAINT,GREEN)
	q.box(-w/2-0.02,p.fh-0.02,-0.04,w/2+0.02,p.fh+0.08,0.43,Shaper.METAL,Color("d5dad6"))
	q.box(-w/2,top+0.10,0.24,w/2,p.fh-0.04,0.33,Shaper.PAINT,GREEN.darkened(0.12))
	q.box(-w/2,top+0.04,0.24,w/2,top+0.10,0.39,Shaper.PAINT,Color("e8b84a"))
	# 门柱之间的绿白条雨棚
	var n := roundi(w/0.42)
	for i in n:
		var a := lerpf(-w/2+0.01,w/2-0.01,float(i)/n)   # 比牌子两头各短一点
		var b := lerpf(-w/2+0.01,w/2-0.01,(i+1.0)/n)
		var c := Color("2f7a58") if i%2 else Color("eef0e8")
		q.hexa([Vector3(a,top-0.32,1.30),Vector3(b,top-0.32,1.30),Vector3(b,top+0.02,0.20),Vector3(a,top+0.02,0.20),Vector3(a,top-0.29,1.31),Vector3(b,top-0.29,1.31),Vector3(b,top+0.05,0.21),Vector3(a,top+0.05,0.21)],Shaper.CLOTH,c)
		q.box(a,top-0.50,1.29,b,top-0.30,1.31,Shaper.CLOTH,c)
	for i in p.span+1:
		var x := clampf(i*p.unit-w/2,-w/2+0.1,w/2-0.1)
		q.tube(Vector3(x,top-0.75,0.16),Vector3(x,top-0.33,1.26),0.018,0.018,6,Shaper.METAL,Color("9aa5a5"))

static func shutter(q: Shaper,p: Dictionary) -> void:
	var w: float = p.wide
	var top: float = p.fh*0.67
	for i in p.span:
		var a: float = i*p.unit-w/2+0.17
		var b: float = a+p.unit-0.34
		for j in ceili(top/0.12): q.box(a,j*0.12,-0.03,b,minf(top,j*0.12+0.112),0.02+0.015*(j%2),Shaper.METAL,Color("aab3b4").darkened(0.05*(j%2)))
		q.box((a+b)/2-0.1,0.10,0.03,(a+b)/2+0.1,0.14,0.07,Shaper.METAL,Color("4a5254"))
	q.col(-w/2,0,-0.1,w/2,top,0.05)
