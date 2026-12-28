extends "res://脚本/单位.gd"
## 枕钢热电厂的煤场：铁路边上那块地。运煤列车停在北头，抓斗吊一节一节卸空，推土机把煤推成垛，皮带送上锅炉房。
## 做到「帮」：不招工，但能跟小苗拿锤子验车、跟老段换手推煤，见 煤场搭手.gd。煤垛多高照 大宗货.gd 的存量。汽机房能进去上班，见 热电厂.gd。
## 坐标是场子自己的：+Z 朝大门和马路，铁路在 z -76，地块大约 x -55 到 50、z -61 到 55。
const Tipper := preload("res://脚本/自卸车.gd")
const Pit := preload("res://脚本/矿坑地形.gd")
const Train := preload("res://脚本/运煤列车.gd")
const Fire := preload("res://脚本/火场.gd")
const Dozer := preload("res://脚本/推土机.gd")
const Help := preload("res://脚本/煤场搭手.gd")
const Bulk := preload("res://脚本/大宗货.gd")
const Mine := preload("res://脚本/矿区陈设.gd")
const Equipment := preload("res://脚本/矿区设备.gd")
const Scenery := preload("res://脚本/矿区场景.gd")
const Detail := preload("res://脚本/矿区近景.gd")
const MiningCrew := preload("res://脚本/矿区班组.gd")
const NAME := "枕钢热电厂煤场"
const TAKES := "苍穹物流园"                 # 占的是哪块地
const SITE := Transform3D(Basis(Vector3.UP,0.530149+PI),Vector3(-5550,0,692))
const HALF := Vector2(56,59)
const G := 0.12
const RAIL := -76.0
const INSPECT := Vector3(6,0.1,-72.6)      # 验车的在这条线上来回走
const PILE := Vector3(12,G,-32)
const PILE_HALF := Vector2(27,15)
const LANE := Vector3(-38,G,-22)           # 推土机从这儿推到煤垛脚下
const PUSH := 25.0
const STACK := Vector3(0,0,18)             # 烟囱
const TOWER := Vector3(-36,0,26)           # 冷却塔
const BOILER := Rect2(16,10,32,22)
const BLACK := [Color("2b2a2c"),Color("1f1e21"),Color("3a383a")]
const YELLOW := Color("e8b21f")
const WALL := Color("cfcabc")
const BLUE := Color("4b7391")
const TRACK := [Vector2(-9117.1,4506.2),Vector2(-9038.9,4458.3),Vector2(-8944,4390.2),Vector2(-8885.7,4342.9),Vector2(-8834.6,4299.6),Vector2(-8776.3,4240),Vector2(-8732.9,4191.8),Vector2(-8637.1,4072.2),Vector2(-8056.9,3302.6),Vector2(-7646.9,2755.8),Vector2(-7593.1,2687.8),Vector2(-7431.8,2474.2),Vector2(-7310.9,2308.5),Vector2(-7289.7,2278.8),Vector2(-7170.5,2117),Vector2(-7122.9,2048.2),Vector2(-6900.1,1752.9),Vector2(-6803.8,1619.9),Vector2(-6760.9,1566.2),Vector2(-6707.1,1501.7),Vector2(-6643.8,1434.1),Vector2(-6592,1387.1),Vector2(-6537.4,1343.1),Vector2(-6483.2,1304),Vector2(-6397.1,1247.6),Vector2(-6230.7,1158.1),Vector2(-6017.5,1041.2),Vector2(-5532,769.9),Vector2(-5445,718.1),Vector2(-5236.1,578),Vector2(-5055.5,448.1)]
## 名字、女、年纪、种子
const CREW := [["老段",false,49,91],["小苗",true,28,92],["曹师傅",false,60,93],["燃料班长",false,45,94]]
const CHAT := {
	"老段":["煤垛得推平压实，里头捂着气，自己能烧起来","一车皮六十来吨，一趟八节，我得推大半天","我这车没有后视镜，你可别站我后头","天一冷，这垛煤眼看着往下矮"],
	"小苗":["听这声儿，闷的就是轮子有裂纹","煤是从西边矿上来的，矿不在咱们这儿，在城外老远","车停稳插上红旗才能靠近，你往后站站","一天三趟：一点、上午九点、下午五点"],
	"曹师傅":["煤场你随便瞅，别抽烟","烟囱冒的那白的是水汽，灰都收在底下了","我看这大门十来年了，过年那几天也没停过炉","里头是锅炉房，生人不让进"],
	"燃料班长":["全城的暖气一多半指着这儿","煤够烧几天，我每天早上拿杆子量","下雪天最怕车皮冻底，抓斗都啃不动","取一锹样，化验室说好才往皮带上送"]}

var train := Train.new()
var people := {}                          # 名字 -> Walker
var _bridge_lamp: SpotLight3D
var _crane := Node3D.new()
var _trolley := Node3D.new()
var _grab := Node3D.new()
var _jaws: Array[Node3D] = []
var _rope := MeshInstance3D.new()
var _bite := MeshInstance3D.new()
var _fall: CPUParticles3D
var _dozer := Node3D.new()
var _blade := MeshInstance3D.new()
var _smoke: CPUParticles3D
var _steam: CPUParticles3D
var _beacons: Array[MeshInstance3D] = []
var _lumps := MultiMeshInstance3D.new()
var _engine := AudioStreamPlayer3D.new()
var mine_crew := MiningCrew.new()
var help := Help.new()                    # 能搭把手的活
var book := {}                             # 大宗货.gd 的账
var _solid: CollisionShape3D
var _big: Array                            # 大煤垛的网格和三层碰撞，跟着存量高矮
var _gauge: Label3D
var _slow := 0.0
var _walk := 1.0
var _tap := 0.0
var _rail_status: Label3D
var _coal_dust: CPUParticles3D
var _landing_dust: CPUParticles3D
var _shed_flood: SpotLight3D

func _init() -> void:
	name = NAME
	transform = SITE
	gate = Vector3(-3,0,58)
	post.free()      # 不招工

static func carve(places: Array) -> Array:
	return places.filter(func(p: Dictionary) -> bool: return p.n!=TAKES or Vector2(p.x-SITE.origin.x,p.z-SITE.origin.z).length()>60)

func build() -> void:
	_ground()
	_plant()
	_stockpile()
	_unloader()
	_rail_walkway()
	_bulldozer()
	_belt()
	_crew()
	mine_crew.setup(self,"B2",Vector3(12.0,G,47.0))
	_place_name(HALF)
	get_parent().add_child(train)
	train.build(PackedVector2Array(TRACK),Vector2(SITE.origin.x,SITE.origin.z)+Vector2((SITE.basis*Vector3(0,0,RAIL)).x,(SITE.basis*Vector3(0,0,RAIL)).z))

func _rail_walkway() -> void:
	var s := Shaper.quick()
	Scenery.coal_yard(s)
	Detail.coal(s)
	Scenery.paving(self,"接卸线煤迹地坪",Vector3(0,0.083,-66),Vector2(102,11.9),
		[Color("77736d"),Color("4c4640"),Vector2(4.4,2.9),0.53],0.86)
	Detail.tracks(self,[Vector3(-30,0.134,-39),Vector3(-24,0.134,-42),Vector3(-13,0.134,-47.7),
		Vector3(-1.0,0.134,-49.8),Vector3(17.2,0.134,-49.8),Vector3(26.4,0.134,-48.0),Vector3(38.3,0.134,-40.2)],
		4.45,Color("44403c"))
	for x: float in [-24,24]:
		Detail.tracks(self,[Vector3(x-18.5,0.090,-63.9),Vector3(x-9.0,0.09,-64.0),Vector3(x+10,0.09,-64.3),Vector3(x+19,0.09,-63.9)],
			3.7,Color("403d39"))
	_shed_flood = Scenery.flood(self,Vector3(31,2.77,-53.78),Vector3(29,0,-50.7),Color("ffe9ca"),13,4.1)
	Mine.walkway(s,Vector3(43,G,40),Vector3(43,G,-56),2.15,Color("626b6f"))
	Mine.walkway(s,Vector3(43,G,-56),Vector3(15,G,-56),2.15,Color("626b6f"))
	Mine.walkway(s,Vector3(15,G,-56),Vector3(15,G,-60),2.15,Color("626b6f"))
	Mine.walkway(s,Vector3(15,0.086,-60),Vector3(15,0.086,-71.2),2.15,Color("626b6f"))
	Mine.rail(s,Vector3(17,0.09,-65.5),Vector3(48,0.09,-65.5))
	Mine.rail(s,Vector3(-34,0.09,-65.5),Vector3(12.8,0.09,-65.5))
	for at: Vector3 in [Vector3(17,G,-56.8),Vector3(43,G,-36)]:
		Mine.mast(s,at,5.18,Color("e7e8d0"))
		var lamp := _lamp(at+Vector3(0,4.99,0.53),16,4.0)
		lamp.light_color = Color("e7e8d0")
		lamp.distance_fade_begin = 90
	for x: float in [17.4,21.6]:
		s.solid_box(x-0.06,0.08,-60.7,x+0.06,2.63,-60.57,Shaper.METAL,STEEL)
	s.box(17.31,1.26,-60.69,21.69,2.58,-60.53,Shaper.CORRUGATED,Color("263d47"))
	s.box(17.31,1.25,-60.52,21.69,1.36,-60.50,Shaper.PAINT,YELLOW)
	_done(s,"铁路接卸人行廊与状态牌",250)
	_word("接卸线  ·  验车找小苗",Vector3(19.5,2.22,-60.50),0.27)
	_rail_status = _word("等待来车",Vector3(19.5,1.70,-60.49),0.20)

func link(travel: Travel, owner_hud) -> void:
	world = travel
	player = travel.player
	hud = owner_hud
	hud.atlas.places[NAME] = hud.atlas._city+door()
	add_child(help)
	help.setup(self)
	mine_crew.link(player)

# ───────── 场地 ─────────
func _ground() -> void:
	var s := Shaper.quick()
	s.solid_box(-50,-0.3,-60,50,G,55,Shaper.CONCRETE,Color("6d6b68"))
	s.solid_box(-52,-0.3,-72,52,0.08,-60,Shaper.CONCRETE,Color("55524e"))
	s.solid_box(-8,-0.3,55,2,G-0.02,61,Shaper.CONCRETE,Color("7a7974"))
	for x: float in [-7.5,1.5]: s.box(x-0.07,G,-4,x+0.07,G+0.006,55,Shaper.PLAIN,YELLOW)
	# 围墙：靠铁路那边敞着，南边留大门
	for q in [[-50.2,-60,-50,55],[50,-60,50.2,55],[-50.2,54.8,-8.5,55],[2.5,54.8,50.2,55]]:
		s.solid_box(q[0],0,q[1],q[2],2.4,q[3],Shaper.BRICK,Color("9a6a55"))
		s.box(q[0]-0.06,2.4,q[1]-0.06,q[2]+0.06,2.5,q[3]+0.06,Shaper.CONCRETE,WALL)
	for x: float in [-8.9,2.9]: s.solid_box(x-0.4,0,54.5,x+0.4,4.6,55.3,Shaper.WALL_TILE,WALL)
	s.box(-9.3,4.6,54.4,3.3,5.8,55.4,Shaper.PAINT,BLUE)
	# 门卫房
	s.wall_x(5,8.6,46,0.16,G,2.8,[],Shaper.PLASTER,WALL)
	s.wall_x(5,8.6,50,0.16,G,2.8,[[5.6,8.0,1.0,2.2]],Shaper.PLASTER,WALL)
	s.wall_z(46,50,5,0.16,G,2.8,[[46.5,47.6,G,2.3],[48.1,49.5,1.0,2.2]],Shaper.PLASTER,WALL)
	s.wall_z(46,50,8.6,0.16,G,2.8,[],Shaper.PLASTER,WALL)
	s.solid_box(4.6,2.8,45.6,9,2.96,50.6,Shaper.CONCRETE,WALL)
	s.glass(Vector3(5.6,1.0,50),Vector3(8,1.0,50),Vector3(8,2.2,50),Vector3(5.6,2.2,50),Vector3.BACK)
	s.glass(Vector3(5,1.0,48.1),Vector3(5,1.0,49.5),Vector3(5,2.2,49.5),Vector3(5,2.2,48.1),Vector3.LEFT)
	_done(s,"煤场院子")
	_word("枕钢热电厂　煤场",Vector3(-3,5.2,55.43),0.7)
	_word("煤场重地　严禁烟火",Vector3(-26,1.5,55.03),0.8)
	_word("运煤车每天 1 点、9 点、17 点到",Vector3(27,1.5,55.03),0.5)
	_gauge = _word("",Vector3(27,0.85,55.03),0.36)
	for q in [Vector3(-3,5.4,50),Vector3(-20,7.5,-6),Vector3(28,7.5,-6),Vector3(0,7.5,-56)]:
		var l := _lamp(q,34,7.0)
		l.distance_fade_begin = 160
		_glow(q+Vector3(0,0.1,0.32),0.17,Color("ffe2b4"),6)
	s = Shaper.quick()
	for q in [Vector3(-20,0,-6),Vector3(28,0,-6),Vector3(0,0,-56)]:
		s.solid_box(q.x-0.12,0,q.z-0.12,q.x+0.12,7.6,q.z+0.12,Shaper.METAL,STEEL)
		s.box(q.x-0.5,7.6,q.z-0.2,q.x+0.5,7.75,q.z+0.2,Shaper.METAL,DARK)
	_done(s,"灯杆")

# ───────── 电厂外壳 ─────────
func _plant() -> void:
	var s := Shaper.quick()
	var a := BOILER.position
	var b := BOILER.end
	s.solid_box(a.x,0,a.y,b.x,34,b.y,Shaper.CORRUGATED,WALL)
	for y: float in [8,17,26]: s.box(a.x-0.06,y,a.y-0.06,b.x+0.06,y+1.1,b.y+0.06,Shaper.CORRUGATED,BLUE)
	s.box(a.x-0.3,34,a.y-0.3,b.x+0.3,34.8,b.y+0.3,Shaper.METAL,BLUE)
	for k in 5: s.box(a.x+2+k*6,11,a.y-0.1,a.x+6+k*6,15,a.y-0.04,Shaper.PLAIN,Color("33434e"))
	s.solid_box(a.x+4,34.8,a.y+5,a.x+14,40,a.y+15,Shaper.CORRUGATED,WALL)
	# 汽机房能走进去，在 热电厂.gd
	# 烟道通到烟囱
	s.box(4,9,16,16,12.5,20,Shaper.METAL,STEEL)
	s.solid_box(9,0,17,10,9,19,Shaper.CONCRETE,WALL)
	s.lathe(STACK,[[5.2,0],[4.1,45],[3.3,96],[3.5,97],[3.5,98.5],[2.7,98.5],[2.7,95]],30,Shaper.CONCRETE,Color("c9c4b8"))
	for k in 4: s.lathe(STACK,[[3.42+k*0.075,95-k*5.0],[3.46+k*0.08,92.6-k*5.0]],30,Shaper.PAINT,Color("c8402f"))
	s.col(-4.4,0,13.6,4.4,60,22.4)
	# 冷却塔：双曲线
	var hoop := []
	for k in 15:
		var y := 4.0+k*3.1
		var r := 12.2*sqrt(1.0+pow((y-34.0)/25.0,2))
		hoop.append([r,y])
	hoop.append([hoop[-1][0]-0.5,hoop[-1][1]])
	hoop.append([hoop[-1][0]-0.6,hoop[-1][1]-5])
	s.lathe(TOWER,hoop,40,Shaper.CONCRETE,Color("d3cfc4"))
	for k in 20:
		var d := Vector2.from_angle(k*TAU/20)
		s.tube(TOWER+Vector3(d.x*20.3,0,d.y*20.3),TOWER+Vector3(d.x*19.1,4.2,d.y*19.1),0.32,0.32,8,Shaper.CONCRETE,WALL)
	s.lathe(TOWER,[[21,0],[21,0.7],[20.6,0.7],[20.6,0.3],[0,0.3]],40,Shaper.CONCRETE,Color("8f9a9c"))
	s.col(TOWER.x-14.5,0,TOWER.z-14.5,TOWER.x+14.5,14,TOWER.z+14.5)
	_done(s,"电厂",0)
	_word("枕 钢 热 电 厂",Vector3((a.x+b.x)/2,29.5,a.y-0.35),3.2,Color("c8402f"),PI).visibility_range_end = 1500
	_smoke = _cloud(Color(0.94,0.94,0.95,0.5),46,13,5,7,STACK+Vector3.UP*99,2.0)
	_steam = _cloud(Color(0.97,0.98,1,0.42),50,12,11,4,TOWER+Vector3.UP*46,9.0)
	for y: float in [50,97]:
		for k in 3:
			var d := Vector2.from_angle(k*TAU/3)
			_glow(STACK+Vector3(d.x*4.2,y,d.y*4.2),0.4,Color("ff3a24"),4)

## 天黑才亮的灯泡
func _glow(at: Vector3, r: float, tint: Color, power: float) -> void:
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r*2
	mi.mesh = ball
	mi.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = tint.darkened(0.5)
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = power
	mi.material_override = m
	mi.hide()
	add_child(mi)
	_beacons.append(mi)

func _cloud(tint: Color, n: int, life: float, size: float, rise: float, at: Vector3, wide: float) -> CPUParticles3D:
	var p := Fire.puff(tint,n,life,size,rise)
	p.emission_sphere_radius = wide
	p.mesh.material.billboard_keep_scale = true
	p.position = at
	p.gravity = Vector3(0.35,0.05,0.12)
	p.preprocess = life
	p.visibility_range_end = 3500
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

# ───────── 煤垛 ─────────
func _heap(half: Vector2, h: float, seed_: int, at: Vector3) -> Array:
	var r := []
	var mi := MeshInstance3D.new()
	mi.mesh = Scenery.coal_heap(half,h,seed_)
	mi.position = at
	mi.visibility_range_end = 1500
	add_child(mi)
	r.append(mi)
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	for k in 3:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var u := 0.8-k*0.24
		box.size = Vector3(half.x*2*u,h/3,half.y*2*u)
		cs.shape = box
		cs.position.y = h/3*(k+0.5)
		body.add_child(cs)
		r.append(cs)
	return r

const TALL := 8.5
## 够烧几天，垛就多高
func _raise() -> void:
	var h := TALL*lerpf(0.35,1.15,book.coal/Bulk.FULL)
	if absf(h-_big[0].scale.y*TALL)<0.02: return
	_big[0].scale.y = h/TALL
	for k in 3:
		_big[k+1].shape.size.y = h/3
		_big[k+1].position.y = h/3*(k+0.5)

func _stockpile() -> void:
	_big = _heap(PILE_HALF,TALL,41,PILE)
	_heap(Vector2(11,9),4.6,42,Vector3(-36,G,-38))
	for x: float in [-26,26]: _heap(Vector2(20,3),1.4,43,Vector3(x,G,-57.5))   # 抓斗卸下来、还没推走的，当中留条走人的道

# ───────── 抓斗吊 ─────────
func _unloader() -> void:
	var s := Shaper.quick()
	for z: float in [-83.5,-62.5]: s.box(-54,0.05,z-0.12,54,0.3,z+0.12,Shaper.METAL,Color("5d6165"))
	_done(s,"吊车轨",500)
	s = Shaper.quick()
	for x: float in [-4,4]:
		for q in [[-83.5,-82.2],[-62.5,-63.8]]: s.tube(Vector3(x,0.4,q[0]),Vector3(x*0.8,12.5,q[1]),0.35,0.3,8,Shaper.METAL,YELLOW,true)
		s.box(x*0.8-0.35,12.3,-86,x*0.8+0.35,13.6,-54,Shaper.METAL,YELLOW)
		for z: float in [-83.5,-62.5]: s.box(x-1,0.28,z-0.3,x+1,0.85,z+0.3,Shaper.METAL,DARK)
	for z: float in [-86,-54.5]: s.box(-3.5,12.4,z,3.5,13.4,z+0.5,Shaper.METAL,YELLOW)
	for z: float in [-83.5,-62.5]: s.box(-4,3.0,z-0.12,4,3.3,z+0.12,Shaper.METAL,YELLOW)
	s.box(-2.6,10.2,-66,-0.8,12.3,-64,Shaper.PAINT,WALL)
	for x: float in [-3.2,3.2]:
		for j in 6:
			var z := -83.3+j*4.4
			s.path([Vector3(x,12.42,z),Vector3(x,13.23,z+2.2),Vector3(x,12.42,z+4.4)],0.10,6,Shaper.METAL,Color("a58036"))
	s.box(-2.62,10.8,-65.8,-0.78,11.8,-66.02,Shaper.PLAIN,Color("2f4652"))
	Scenery.gantry(s)
	Equipment.bridge(s)
	_bridge_lamp = Scenery.flood(_crane,Vector3(2.9,11.62,-59.33),Vector3(0,0,-61.5),Color("ffdea8"),21,6.2)
	_crane.add_child(s.build("吊架"))
	add_child(_crane)
	s = Shaper.quick()
	s.box(-3.3,13.6,-1.1,3.3,14.0,1.1,Shaper.METAL,DARK)
	s.box(-1.2,14.0,-0.8,1.2,15.2,0.8,Shaper.PAINT,BLUE)
	_trolley.add_child(s.build("小车"))
	_crane.add_child(_trolley)
	s = Shaper.quick()
	s.box(-0.06,0,-0.4,0.06,1,-0.3,Shaper.METAL,DARK)
	s.box(-0.06,0,0.3,0.06,1,0.4,Shaper.METAL,DARK)
	_rope.mesh = s.mesh()
	_trolley.add_child(_rope)
	s = Shaper.quick()
	s.box(-0.7,1.1,-0.6,0.7,1.7,0.6,Shaper.METAL,YELLOW)
	_grab.add_child(s.build("斗头"))
	for side: float in [-1,1]:
		var j := Node3D.new()
		j.position = Vector3(0,1.1,side*0.15)
		s = Shaper.quick()
		s.hexa([Vector3(-1.1,-1.3,0),Vector3(1.1,-1.3,0),Vector3(1.1,-1.3,side*0.15),Vector3(-1.1,-1.3,side*0.15),Vector3(-1.1,0,0),Vector3(1.1,0,0),Vector3(1.1,0,side*1.2),Vector3(-1.1,0,side*1.2)],Shaper.METAL,Color("6b6f73"))
		j.add_child(s.build("斗瓣"))
		_grab.add_child(j)
		_jaws.append(j)
	_bite.mesh = Tipper.mound(Vector2(1.0,0.9),0.6,BLACK,6,8)
	_bite.position.y = 1.0
	_grab.add_child(_bite)
	_trolley.add_child(_grab)
	_fall = CPUParticles3D.new()
	var lump := BoxMesh.new()
	lump.size = Vector3(0.16,0.13,0.15)
	lump.material = StandardMaterial3D.new()
	lump.material.albedo_color = BLACK[0]
	_fall.mesh = lump
	_fall.amount = 60
	_fall.lifetime = 1.0
	_fall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fall.emission_box_extents = Vector3(0.8,0.2,0.7)
	_fall.direction = Vector3.DOWN
	_fall.initial_velocity_max = 1.5
	_fall.emitting = false
	_grab.add_child(_fall)
	_coal_dust = Mine.dust(Vector3(0,-0.45,0),Color("665e57"))
	_grab.add_child(_coal_dust)
	_landing_dust = Mine.dust(Vector3(0,0.70,-59.5),Color("6c6157"))
	_landing_dust.amount = 22
	_landing_dust.emission_box_extents = Vector3(0.92,0.14,0.47)
	_landing_dust.local_coords = false
	_landing_dust.visibility_range_end = 100
	add_child(_landing_dust)
	_work(0,false)

## 一抓一放十三秒：下斗、合拢、提起来、走到场边、松开
func _work(t: float, on: bool) -> void:
	var u := fposmod(t/13.0,1.0) if on else 0.7
	var over := smoothstep(0.38,0.55,u)-smoothstep(0.75,0.95,u)
	var down := (1.0-smoothstep(0.0,0.12,u) if u<0.12 else 0.0)
	var depth := 1.0-smoothstep(0.2,0.36,u) if u>0.12 else 1.0-down
	if u>0.95: depth = 0.0
	var high := lerpf(9.0,2.2,depth) if on else 9.0
	var open := 1.0-smoothstep(0.12,0.2,u)+smoothstep(0.58,0.64,u) if on else 0.2
	_trolley.position.z = lerpf(RAIL,-59.5,over)
	_grab.position.y = high
	_rope.position.y = high+1.7
	_rope.scale.y = 13.6-high-1.7
	for i in 2: _jaws[i].rotation.x = (i*2-1)*-0.75*clampf(open,0,1)
	_bite.visible = on and u>0.17 and u<0.61
	_fall.emitting = on and u>0.58 and u<0.7
	_coal_dust.emitting = _fall.emitting
	_landing_dust.position.x = _crane.position.x
	_landing_dust.emitting = on and u>0.68 and u<0.79

# ───────── 推土机 ─────────
func _bulldozer() -> void:
	var hull := MeshInstance3D.new()   # 车头朝 +X
	hull.mesh = Dozer.hull()
	_dozer.add_child(hull)
	_blade.mesh = Dozer.plate()
	_dozer.add_child(_blade)
	var heap := MeshInstance3D.new()
	heap.name = "推着的煤"
	heap.mesh = Tipper.mound(Vector2(0.9,1.75),0.95,BLACK,8,10)
	heap.position = Vector3(3.0,0.02,0)
	_dozer.add_child(heap)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = DriveVehicle.CROWD_MASK
	body.collision_mask = 0
	body.add_to_group(DriveVehicle.MOVING)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.6,3,3.4)
	cs.shape = box
	cs.position = Vector3(0.2,1.6,0)
	_solid = cs
	body.add_child(cs)
	_dozer.add_child(body)
	_engine.stream = load("res://资源/声音/engine.wav")
	_engine.unit_size = 6
	_engine.max_distance = 110
	_engine.volume_db = -7
	_dozer.add_child(_engine)
	_dozer.position = LANE
	add_child(_dozer)

var _gone := 0.0
var _pushing := true
## 换你开的时候，老段这台收起来
func swap_dozer(yours: bool) -> void:
	_dozer.visible = not yours
	_solid.disabled = yours
	_gone = 0.0
	_pushing = true
	if yours: _engine.stop()
	elif _awake: _engine.play()

## 往前推一趟，抬起铲刀退回来。有人站在前后就停
func _push(dt: float) -> void:
	var here := _dozer.to_local(player.global_position)
	var way := 1.0 if _pushing else -1.0
	var blocked := absf(here.z)<2.6 and here.x*way>0 and here.x*way<7.0 and absf(here.y)<3
	if not blocked: _gone += way*dt*(1.6 if _pushing else 2.6)
	if _gone>=PUSH: _pushing = false
	if _gone<=0: _pushing = true
	_gone = clampf(_gone,0,PUSH)
	_dozer.position = LANE+Vector3(_gone,0,0)
	_dozer.rotation.z = 0
	_blade.position.y = move_toward(_blade.position.y,0.0 if _pushing else 0.55,dt*0.8)
	var heap: Node3D = _dozer.get_node("推着的煤")
	heap.visible = _pushing and _gone>1
	heap.scale = Vector3.ONE*lerpf(0.4,1.1,_gone/PUSH)
	_engine.pitch_scale = 0.62 if blocked else 0.8 if _pushing else 0.92

# ───────── 皮带 ─────────
const FROM := Vector3(42,2.2,-29)
const TO := Vector3(42,21,10)
func _belt() -> void:
	var s := Shaper.quick()
	s.solid_box(39,G,-33,45,3.4,-27,Shaper.CORRUGATED,BLUE)
	var d := TO-FROM
	s.push(Transform3D(Basis(Vector3.RIGHT,-atan2(d.y,d.z)),FROM))
	var long := d.length()
	s.box(-1.2,-0.3,0,1.2,-0.1,long,Shaper.METAL,STEEL)
	s.box(-0.6,-0.1,0,0.6,0,long,Shaper.PLAIN,Color("1c1c1e"))
	for x: float in [-1.25,1.15]:
		s.box(x,-0.1,0,x+0.1,1.0,long,Shaper.CORRUGATED,WALL)
	s.box(-1.4,2.2,0,1.4,2.35,long,Shaper.CORRUGATED,BLUE)
	for k in int(long/4): for x: float in [-1.22,1.16]: s.box(x,1.0,k*4.0,x+0.06,2.2,k*4.0+0.1,Shaper.METAL,STEEL)
	s.pop()
	for k: float in [0.3,0.65]:
		var p := FROM.lerp(TO,k)
		for x: float in [-1,1]: s.solid_box(p.x+x-0.15,0,p.z-0.15,p.x+x+0.15,p.y-0.8,p.z+0.15,Shaper.METAL,STEEL)
	_done(s,"上煤皮带")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Tipper.mound(Vector2(0.42,0.5),0.3,BLACK,3,6)
	mm.instance_count = 50
	_lumps.multimesh = mm
	_lumps.visibility_range_end = 180
	add_child(_lumps)

# ───────── 人 ─────────
func _crew() -> void:
	for q in CREW:
		var w := Errands.Walker.new()
		w.actor = _person(q[1],"煤场工",q[2],q[3])
		people[q[0]] = w
		var title: String = q[0]
		var turn := [0]
		var s := Spot.make(w.actor,Vector3(0,0.2,0),Vector3(0.9,1.6,0.9),"跟%s搭句话"%title,func() -> void:
			if help.talk(title): return
			hud.say(title+"："+_line(title,turn[0]),4.5)
			turn[0] += 1)
		w.actor.set_meta("spot",s)
		w.actor.hide()
	people["曹师傅"].at = Vector3(3.6,G,47.2)
	people["曹师傅"].yaw = PI/2
	people["燃料班长"].at = Vector3(37,G,-15)
	people["燃料班长"].yaw = 0.0
	people["小苗"].at = INSPECT

## 头一句说眼下的事，后头是闲话
func _line(title: String, n: int) -> String:
	if n==0 and title=="小苗":
		match train.phase:
			"来": return "车快进来了，离铁轨远点"
			"卸": return "正卸第 %d 节，一共 %d 节，你站那儿看就行"%[train.at()+1,Train.WAGONS]
			"走": return "空车回矿上去，下一趟还得几个钟头"
			_: return "这会儿没车。一天三趟，一点、九点、十七点"
	if n==0 and title=="燃料班长":
		var words := "早上量的，够烧 %.1f 天"%book.coal
		if Bulk.snowy(book.hour): return words+"。下雪路滑，车皮也冻底，一趟只卸得下大半"
		if world.day_night.quarter()==3: return words+"。供着暖呢，烧得快，垛比夏天矮一截"
		return words+"。这阵子不供暖，慢慢往上堆"
	return CHAT[title][n%4]

func _tick_people(dt: float) -> void:
	var here := to_local(player.global_position)
	for title: String in people:
		var w: Errands.Walker = people[title]
		var a: Node3D = w.actor
		if title=="老段" and not help.pushing:
			a.position = _dozer.position+Vector3(-1.05,2.1-0.79*a.scale.y,0)
			a.sit(-PI/2)
			for i in 2: a.reach(i,Vector3((i*2-1)*0.2,1.05,-0.42))
			continue
		if title=="小苗" and train.phase=="卸" and not help.checking and here.distance_to(w.at)>2.6:   # 沿着车走，走几步敲一下轮子
			_tap -= dt
			if _tap>1.2:
				if _go(w,Vector3(_walk*46,INSPECT.y,INSPECT.z),1.2,dt): _walk = -_walk
				if absf(w.at.x-_walk*46)<0.2: _walk = -_walk
			else:
				w.speed = 0
				w.yaw = lerp_angle(w.yaw,0.0,1-exp(-dt*6))
			if _tap<=0: _tap = 5.0
			_pose(w)
			if _tap<=1.2:
				a.bend(-0.45)
				a.reach(1,Vector3(0.12,0.75+0.12*sin(_tap*16),-0.55))
			continue
		w.speed = 0
		var to := here-w.at
		if to.length()<3.2: w.yaw = lerp_angle(w.yaw,atan2(-to.x,-to.z),1-exp(-dt*4))
		_pose(w)

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var far := Vector2(here.x,here.z).length()
	var train_visible: bool = world.in_city and (player.global_position.distance_to(train.cars[0].global_position)<2800 or far<2800)
	if train_visible: train.tick(world.day_night.hour,dt)
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		var h: float = world.day_night.hour
		var dark := h<6.8 or h>18.5
		book = train.sync_supply(player.life,world.day_night,train_visible)
		_raise()
		_gauge.text = "存煤够烧 %.1f 天"%book.coal
		for l in _lamps: l.visible = dark
		_bridge_lamp.visible = dark and world.in_city and far<AWAKE
		_shed_flood.visible = dark and world.in_city and far<90
		for b in _beacons: b.visible = dark
		_smoke.emitting = world.in_city and far<3500 and book.coal>0.0
		_steam.emitting = _smoke.emitting
		if far<AWAKE:
			var status := "等待来车 · 1 点 / 9 点 / 17 点"
			match train.phase:
				"来": status = "列车进场 · 人员退离轨道"
				"卸": status = "正在接卸 · 第 %d 节"%maxi(1,train.at()+1)
				"走": status = "空车正在出场"
			if help.checking:
				var left := help.wheels.filter(func(w): return not w[2]).size()
				status = "验车 · %d 个轮子待敲检"%left if left else "敲检完成 · 找小苗交接"
			if _rail_status.text!=status: _rail_status.text = status
	var near := world.in_city and far<AWAKE
	if near!=_awake:
		_awake = near
		for t in people: people[t].actor.visible = near
		if near: _engine.play()
		else:
			_engine.stop()
			_work(0,false)
			help.drop_all()
	mine_crew.tick(dt,near)
	if not near: return
	help.tick(dt)
	var on: bool = train.at()>=0
	var t := Time.get_ticks_msec()*0.001
	if on:   # 吊到正在卸的那节头上
		var goal := to_local(train.cars[train.at()+1].global_position).x
		_crane.position.x = move_toward(_crane.position.x,goal,dt*1.2)
	_work(t,on and absf(_crane.position.x-(to_local(train.cars[train.at()+1].global_position).x if on else 0.0))<1.5)
	if not help.pushing: _push(dt)
	_tick_people(dt)
	var d := TO-FROM
	var tilt := Basis(Vector3.RIGHT,-atan2(d.y,d.z))
	for i in 50: _lumps.multimesh.set_instance_transform(i,Transform3D(tilt*Basis(Vector3.UP,i*1.3),FROM.lerp(TO,fposmod(t*0.035+i/50.0,1.0))))
