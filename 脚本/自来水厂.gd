extends "res://脚本/站房.gd"
const Detail := preload("res://脚本/公用设施细部.gd")
## 城南自来水厂：公用事业园东半边。两座圆沉淀池转着刮泥桥，棚子底下两格滤池，化验台边上是加药泵。
## 街上的水管归它管：人行道底下三处容易漏的地方，见 LEAKS。坐标是园子的（见 公用园.gd）。
const Work := preload("res://脚本/水电活计.gd")
const Park := preload("res://脚本/公用园.gd")
const NAME := "城南自来水厂"
const HOUSE := Vector3(12,0,-10)
const TINT := Color("2f7fb0")
const LEAKS := [Vector3(48,0.17,4.3),Vector3(-12,0.17,4.3),Vector3(66,0.17,4.3)]
const REACH := 4.2                    # 阀门井离漏点多远
const POOLS := [Rect2(40,-29,9,9),Rect2(52,-29,9,9)]
const DECK := -20.0                   # 滤池前头的走道从这儿起
const LAB := Vector3(66.5,F,-17)
const DOSES := [10,20,30,40]
const TANKS := [[Vector3(22,0,-42),9.0],[Vector3(48,0,-50),11.0]]
const MUD := Color("8a6f45")
const CLEAR := Color("4f9fb8")

class Pool:
	var water: MeshInstance3D
	var bubbles: CPUParticles3D
	var valves := {}                  # 进水、反冲
	var mud := 0.25                   # 0 清，1 浑
	var full := 1.0

var pools: Array[Pool] = []
var beakers := []                     # [水的材质, 底下的泥]
var pump: Node3D
var pump_dial: Node3D
var stirring := 0.0
var bridges: Array[Node3D] = []
var _last := ""

func _init() -> void:
	name = NAME
	trade = "水电"
	boss = "汪站长"
	shift = Vector2(6.5,20)
	gate = Vector3(21,0,-6)
	centre = Vector3(38,0,-18)
	ASK = ["来应聘管道工？以前修过水没有？","那好，扳手你自己挑。","没修过也行，胳膊有劲就成。","早七点到晚八点，底薪四十五，一件二十多，当天结现钱。先给滤池冲一遍我看看？"]
	PITCH = "修水管、冲滤池、投药。早七点到晚八点，底薪四十五，一件二十多，当天结"
	folk = [["汪站长",false,"水务工",50,421,HOUSE+Vector3(4,F,-6.85),PI],
		["小沈",true,"水务工",29,422,LAB+Vector3(1.9,0,1.9),PI*0.25,["矾花像小雪片，沉下去水就清了","早上六点用水最多，全城一块儿刷牙","药多了水发涩，少了发浑，差五毫克都尝得出来","你杯子里那口水，昨天还在这池子里转圈呢"]],
		["葛师傅",false,"水务工",55,423,Vector3(34.5,F,-13.5),-PI*0.3,["听漏得半夜去，趴地上拿根棍儿贴着耳朵听","先关阀，后动土，这话我说了三十年","冬天爆管最多，水一冻，铁管子也撑不住","垫圈别拧太死，裂了还得重来"]]]
	transform = Park.SITE

func job_title() -> String: return "管道工"

func build() -> void:
	process_physics_priority = 5
	var s := Shaper.quick()
	house(s,HOUSE,TINT)
	Detail.filter_hall(s)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://着色器/沉淀池.gdshader")
	for q in TANKS:
		var p: Vector3 = q[0]
		var r: float = q[1]
		s.lathe(p,[[r,0],[r,1.5],[r-0.35,1.5],[r-0.35,1.05],[0,1.05]],44,Shaper.CONCRETE,Color("b7b4aa"))
		Detail.clarifier(self,s,p,r,surface)
		s.lathe(p,[[r-1.2,1.3],[r-1.2,1.36],[r-1.35,1.36],[r-1.35,1.1]],44,Shaper.CONCRETE,Color("cfccc2"))
		s.tube(p,p+Vector3(0,2.2,0),0.6,0.5,16,Shaper.CONCRETE,Color("a5a39a"),true)
		for k in 12:   # 圆池子的碰撞
			s.at(p.x,0,p.z,k*TAU/12)
			s.col(-r*0.28,0,r*0.95-0.35,r*0.28,2.3,r*0.99)
			s.pop()
		for k in 26:
			var a := Vector2.from_angle(k*TAU/26)*(r-0.17)
			s.box(p.x+a.x-0.02,1.5,p.z+a.y-0.02,p.x+a.x+0.02,2.4,p.z+a.y+0.02,Shaper.CHROME,STEEL)
		for y: float in [1.95,2.4]:
			for k in 26:
				var a := Vector2.from_angle(k*TAU/26)*(r-0.17)
				var b := Vector2.from_angle((k+1)*TAU/26)*(r-0.17)
				s.tube(Vector3(p.x+a.x,y,p.z+a.y),Vector3(p.x+b.x,y,p.z+b.y),0.018,0.018,5,Shaper.CHROME,STEEL)
	# 滤池棚子：敞着前脸，走道比池子低，一低头就看见水
	s.solid_box(38,-0.3,-31,70,F+0.003,-12,Shaper.INDUSTRIAL_FLOOR,Color("a5a39a"))
	for x: float in [38.2,50.3,62.6,69.6]:
		for z: float in [-30.6,-12.6]: s.solid_box(x-0.15,F,z-0.15,x+0.15,5,z+0.15,Shaper.PAINT,PALE)
	s.solid_box(37.4,5,-31.6,70.6,5.25,-11.6,Shaper.CORRUGATED,TINT.lightened(0.3))
	s.box(37.4,4.6,-11.7,70.6,5.4,-11.55,Shaper.PAINT,TINT)
	s.wall_x(38,70,-30.9,0.24,F,5,[],Shaper.WALL_TILE,PALE)
	for q: Rect2 in POOLS:
		var a := q.position
		var b := q.end
		for w in [[a.x-0.3,a.y-0.3,b.x+0.3,a.y],[a.x-0.3,b.y,b.x+0.3,b.y+0.3],[a.x-0.3,a.y,a.x,b.y],[b.x,a.y,b.x+0.3,b.y]]: s.solid_box(w[0],F,w[1],w[2],F+0.95,w[3],Shaper.WALL_TILE,Color("dfe9ec"))
		s.box(a.x,F,a.y,b.x,F+0.35,b.y,Shaper.PLAIN,Color("b59b6a"))
		for k in 3: s.box(a.x+1.5+k*2.7,F+0.86,a.y,a.x+1.9+k*2.7,F+0.93,b.y,Shaper.CHROME,STEEL)
	# 走道边上的管廊
	for z: float in [-19.2,-18.7]: s.tube(Vector3(39,F+0.35,z),Vector3(62.5,F+0.35,z),0.18,0.18,14,Shaper.PAINT,TINT if z<-19 else Color("3f8f5f"),true)
	s.col(39,F,-19.6,62.5,F+0.55,-18.5)
	# 清水池：一个长草的土台
	s.hexa([Vector3(24,F,-66),Vector3(36,F,-66),Vector3(36,F,-56),Vector3(24,F,-56),Vector3(25.5,1.8,-64.5),Vector3(34.5,1.8,-64.5),Vector3(34.5,1.8,-57.5),Vector3(25.5,1.8,-57.5)],Shaper.LAWN,Color("5f7f3f"))
	s.col(24.5,0,-65.5,35.5,1.6,-56.5)
	for x: float in [27,33]: s.lathe(Vector3(x,1.8,-61),[[0.16,0],[0.16,0.7],[0.32,0.75],[0.3,0.95],[0,1.05]],14,Shaper.PAINT,TINT)
	# 井盖：漏点边上的阀门井，平时盖着
	for p: Vector3 in LEAKS: s.tube(p+Vector3(REACH,-0.12,0),p+Vector3(REACH,0.01,0),0.42,0.42,22,Shaper.METAL,Color("5d6165"),true)
	_done(s,"水厂")
	_house_marks(HOUSE,"城 南 自 来 水 厂","招 管 道 工","早七点到晚八点\n底薪 45　一件 20 多块\n满十八　肯出力　当天结\n进门左手找汪站长")
	_word("滤　池",Vector3(54,4.98,-11.5),0.55)
	for i in 2: _word("%d 号滤池"%(i+1),Vector3(POOLS[i].get_center().x,F+0.6,DECK+0.32),0.3,DARK)
	for p: Vector3 in LEAKS: _word("自来水",p+Vector3(REACH,0.025,0),0.2,WHITE).rotation.x = -PI/2
	_word("清水池　闲人免进",Vector3(30,1.1,-56.6),0.3,WHITE)
	for q in TANKS:   # 刮泥桥
		var n := Node3D.new()
		n.position = q[0]
		add_child(n)
		s = Shaper.quick()
		var r: float = q[1]
		s.box(-0.5,2.2,0,0.5,2.32,r-0.1,Shaper.METAL,STEEL)
		for x: float in [-0.5,0.46]:
			s.box(x,2.75,0,x+0.04,2.79,r-0.1,Shaper.PAINT,WARN)
			for k in 5: s.box(x,2.3,k*(r-0.2)/4.0,x+0.04,2.78,k*(r-0.2)/4.0+0.04,Shaper.PAINT,WARN)
		for k in 4: s.box(-0.02,1.0,1.5+k*(r-2.4)/3.0,0.02,2.2,1.6+k*(r-2.4)/3.0,Shaper.METAL,DARK)
		Detail.bridge(s,r)
		n.add_child(s.build("刮泥桥"))
		bridges.append(n)
	for q in [Vector3(45,4.4,-15),Vector3(56,4.4,-15),Vector3(66,4.4,-15)]: _light(q-Vector3.UP*0.5,10,1.35).light_color = Color("dfedff")
	_light(Vector3(34,4.6,-36),18,2.0,true)
	_setup_tool()
	if world: _changed()

func inside(s: Shaper) -> void:
	# 化验台：一排烧杯，后头是药桶和泵
	s.solid_box(LAB.x-1.6,F,LAB.z-0.45,LAB.x+1.6,F+0.9,LAB.z+0.45,Shaper.PAINT,Color("dfe6e4"))
	s.box(LAB.x-1.65,F+0.9,LAB.z-0.5,LAB.x+1.65,F+0.94,LAB.z+0.5,Shaper.GLOSS,Color("33393d"))
	s.box(LAB.x-1.4,F+1.62,LAB.z-0.2,LAB.x+1.0,F+1.75,LAB.z+0.0,Shaper.PAINT,PALE)
	for x: float in [-1.4,0.95]: s.box(LAB.x+x,F+0.94,LAB.z-0.18,LAB.x+x+0.05,F+1.64,LAB.z-0.02,Shaper.CHROME,STEEL)
	for i in 4:
		var x := LAB.x-1.05+i*0.55
		s.tube(Vector3(x,F+1.2,LAB.z-0.1),Vector3(x,F+1.62,LAB.z-0.1),0.008,0.008,6,Shaper.CHROME,STEEL)
		s.box(x-0.06,F+1.16,LAB.z-0.105,x+0.06,F+1.2,LAB.z-0.095,Shaper.CHROME,STEEL)
	for x: float in [LAB.x-1.0,LAB.x+0.6]:
		s.lathe(Vector3(x,F,LAB.z-5),[[0.7,0],[0.72,1.5],[0.6,1.7],[0.2,1.75],[0,1.75]],22,Shaper.PLAIN,Color("e9e6da"))
		s.col(x-0.7,F,LAB.z-5.7,x+0.7,1.7,LAB.z-4.3)
	s.solid_box(LAB.x-0.9,F,LAB.z-3.6,LAB.x+0.5,F+0.5,LAB.z-3.0,Shaper.PAINT,TINT)
	s.tube(Vector3(LAB.x-0.7,F+0.75,LAB.z-3.3),Vector3(LAB.x+0.3,F+0.75,LAB.z-3.3),0.24,0.24,18,Shaper.PAINT,Color("3f8f5f"),true)
	s.path([Vector3(LAB.x-0.7,F+0.75,LAB.z-3.3),Vector3(LAB.x-3,F+0.75,LAB.z-3.3),Vector3(LAB.x-3.4,F+0.35,LAB.z-2.6)],0.06,8,Shaper.PLAIN,Color("e9e6da"))
	s.box(LAB.x-0.75,F+1.0,LAB.z-3.2,LAB.x+0.55,F+1.9,LAB.z-3.1,Shaper.PAINT,Color("9aa6a4"))
	s.col(LAB.x-0.9,F,LAB.z-3.6,LAB.x+0.6,F+1.9,LAB.z-3.0)

func furnish() -> void:
	var service = preload("res://脚本/公用业务.gd").new()
	service.setup(self,"D4")
	for i in 2:
		var q: Rect2 = POOLS[i]
		var p := Pool.new()
		p.water = MeshInstance3D.new()
		var m := PlaneMesh.new()
		m.size = q.size
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.08
		mat.metallic_specular = 0.6
		m.material = mat
		p.water.mesh = m
		p.water.position = Vector3(q.get_center().x,F+0.7,q.get_center().y)
		_inner.add_child(p.water)
		p.bubbles = Fire.puff(Color(0.95,0.97,1,0.55),50,0.7,0.35,0.5)
		p.bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.bubbles.emission_box_extents = Vector3(q.size.x*0.45,0.02,q.size.y*0.45)
		p.bubbles.position = p.water.position
		_inner.add_child(p.bubbles)
		var x := q.get_center().x
		for k in 2:
			var title: String = ["进水阀","反冲阀"][k]
			var at := Vector3(x-1.6+k*3.2,F+1.05,-18.6)
			var s := Shaper.quick()
			s.tube(Vector3(0,-0.7,-0.1),Vector3(0,0,-0.1),0.05,0.05,10,Shaper.METAL,STEEL,true)
			_put(s,"阀杆",at)
			var v := Valve.make(self,title,at,_inner,0.2,TINT if k==0 else Color("3f8f5f"))
			v.rate = 0.55
			v.put(1.0 if k==0 else 0.0)
			v.stuck = func() -> String: return "" if post.piece is Work.Backwash and post.piece.which==i else "派到这格滤池再动阀门"
			_word(title,at+Vector3(0,-0.36,0.02),0.12,WHITE,0,_inner)
			p.valves[title] = v
		pools.append(p)
	for i in 4:
		var x := LAB.x-1.05+i*0.55
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.105
		c.bottom_radius = 0.105
		c.height = 0.3
		c.material = StandardMaterial3D.new()
		c.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		c.material.roughness = 0.05
		mi.mesh = c
		mi.position = Vector3(x,F+0.94+0.16,LAB.z-0.1)
		_inner.add_child(mi)
		var s := Shaper.quick()
		s.lathe(Vector3.ZERO,[[0.0,0.0],[0.1,0.0],[0.1,0.05],[0.03,0.065],[0,0.065]],16,Shaper.PLAIN,Color("cdbb93"))
		var floc := _put(s,"矾花",Vector3(x,F+0.945,LAB.z-0.1))
		_word("%d"%DOSES[i],Vector3(x,F+0.78,LAB.z+0.46),0.13,DARK,0,_inner)
		beakers.append([c.material,floc])
		var sp := Spot.make(_inner,Vector3(x,F+0.92,LAB.z-0.1),Vector3(0.32,0.45,0.34),"",func() -> void: if post.piece is Work.Dose: post.piece.pick(i))
		sp.words = func() -> String: return post.piece.beaker_words(i) if post.piece is Work.Dose else "%d 毫克那杯"%DOSES[i]
	_word("每升投几毫克矾",Vector3(LAB.x-0.2,F+0.62,LAB.z+0.46),0.1,DARK,0,_inner)
	var key := Spot.make(_inner,Vector3(LAB.x+1.3,F+0.94,LAB.z),Vector3(0.36,0.4,0.5),"",func() -> void: if post.piece is Work.Dose: post.piece.stir())
	key.words = func() -> String: return "打开搅拌器"
	var s := Shaper.quick()
	s.box(-0.13,0,-0.13,0.13,0.14,0.13,Shaper.PAINT,PALE)
	s.tube(Vector3(0,0.14,0),Vector3(0,0.18,0),0.05,0.05,14,Shaper.GLOSS,Color("2e9a55"),true)
	_put(s,"搅拌器开关",Vector3(LAB.x+1.3,F+0.94,LAB.z))
	pump_dial = Dial.make("投药 0—50",Vector3(LAB.x+0.25,F+1.62,LAB.z-3.08),_inner,0.0,0.17,Vector2(-1,-1))
	pump_dial.shake = 0.0
	pump = Valve.make(self,"加药阀",Vector3(LAB.x-0.4,F+1.45,LAB.z-3.0),_inner,0.16)
	pump.rate = 0.16
	pump.stuck = func() -> String: return "" if post.piece is Work.Dose and post.piece.state=="调" else "先看烧杯，定好投多少再动加药阀"
	var ok := Spot.make(_inner,Vector3(LAB.x+0.25,F+1.1,LAB.z-3.0),Vector3(0.45,0.3,0.24),"",func() -> void: if post.piece is Work.Dose: post.piece.confirm())
	ok.words = func() -> String: return "就按这个投" if post.piece is Work.Dose and post.piece.state=="调" else "加药泵的按钮"
	s = Shaper.quick()
	s.tube(Vector3(0,0,-0.08),Vector3(0,0,0.03),0.05,0.05,14,Shaper.GLOSS,Color("2e9a55"),true)
	_put(s,"按钮",Vector3(LAB.x+0.25,F+1.25,LAB.z-3.02))
	beaker_look(-1,0)

## 四杯水什么样：best 是头一杯清的，settle 沉下去几成。-1 是还没做
func beaker_look(best: int, settle: float) -> void:
	for i in 4:
		var clean: float = settle*(1.0 if i>=best else [0.55,0.35,0.15][clampi(best-i-1,0,2)]) if best>=0 else 0.0
		beakers[i][0].albedo_color = Color(Color("b49a68").lerp(Color("d8eef2"),clean),lerpf(0.92,0.35,clean))
		beakers[i][1].visible = best>=0 and settle>0.4
		beakers[i][1].scale.y = maxf(0.05,clean*(1.0+0.5*maxi(0,i-best)))

func trial() -> Work.Task: return _make("反冲") if ready_ else null

func next_piece() -> Work.Task:
	if not ready_: return null
	var pool := ["抢修","反冲","投药"].filter(func(k): return k!=_last)
	_last = pool[int(post.row().count)%pool.size()]
	return _make(_last)

func _make(kind: String) -> Work.Task:
	var p: Work.Task = {"抢修":Work.Burst,"反冲":Work.Backwash,"投药":Work.Dose}[kind].new()
	p.unit = self
	p.kind = kind
	return p

func work(dt: float, _here: Vector3) -> void:
	for i in 2: bridges[i].rotation.y += dt*(0.12-i*0.03)
	for i in 2:
		var p := pools[i]
		var tint := CLEAR.lerp(MUD,p.mud)
		p.water.mesh.material.albedo_color = Color(tint,lerpf(0.55,0.95,p.mud))
		p.water.position.y = F+lerpf(0.42,0.72,p.full)+0.008*sin(Time.get_ticks_msec()*0.002+i)
		for v in p.valves.values(): v.run(dt)
		p.bubbles.emitting = p.valves["反冲阀"].open>0.3
	pump.run(dt)
	pump_dial.value = pump.open

func busy(a: Node3D, title: String, t: float) -> void:
	if title=="小沈":
		a.head.rotation.x = -0.3
		a.reach(1,Vector3(0.12,1.15+0.05*sin(t*1.4),-0.4))
	else: a.reach(1,Vector3(0.22,0.95,-0.3))
