extends "res://脚本/站房.gd"
const Detail := preload("res://脚本/公用设施细部.gd")
## 枕钢热电厂的汽机房：煤场东南那座大厂房，敞着门进去。外头的烟囱、冷却塔、煤垛在 煤场.gd，两边坐标一样。
## 汽机房 x 14 到 48、z 34 到 48：西头是集控室和更衣柜，当中汽轮机带着发电机，北墙上三根落煤管通着锅炉。
## 全天有人。活在 水电活计.gd：巡检抄表、盯汽压、通落煤管。
const Work := preload("res://脚本/水电活计.gd")
const Coal := preload("res://脚本/煤场.gd")
const Bulk := preload("res://脚本/大宗货.gd")
const Supply := preload("res://脚本/供货链账.gd")
const NAME := "枕钢热电厂"
const WALL := Color("cfcabc")
const BLUE := Color("4b7391")
const H := 14.0
const TUBES := [Vector3(27,F,35.2),Vector3(31.5,F,35.2),Vector3(36,F,35.2)]   # 落煤管
const DESK := Vector3(17.6,F,37.2)
## 巡检的五块表：叫什么、挂哪、朝哪、出了毛病是什么样
const POINTS := [
	["汽包水位",Vector3(23.4,F+1.6,34.42),0.0,"水位掉到红格里了"],
	["轴承油温",Vector3(24.6,F+1.5,43.32),0.0,"油温窜上去了，轴瓦烫手"],
	["润滑油压",Vector3(33.0,F+1.5,43.32),0.0,"油压不够"],
	["发电机温度",Vector3(41.0,F+1.5,43.32),0.0,"线圈热过头了"],
	["凝汽器真空",Vector3(46.72,F+1.6,39.5),-PI/2,"真空掉了，哪儿在漏气"]]

var dials := []
var tags := []                 # 每块表底下挂没挂红牌
var press: Node3D              # 主汽压力表
var feed: StaticBody3D
var cut: StaticBody3D
var tubes: Array[StaticBody3D] = []
var lamps_: Array[MeshInstance3D] = []
var blocked := -1              # 哪根落煤管堵了
var load_ := 0.5               # 负荷
var steam: CPUParticles3D
var _shaft: MeshInstance3D
var _hum: AudioStreamPlayer3D
var _board: Label3D
var _coal: Array[CPUParticles3D] = []
var _last := ""
var fuel_ready := true
var fuel_units := 0

func _init() -> void:
	name = NAME
	trade = "水电"
	boss = "邵值长"
	radio = "对讲机里"
	shift = Vector2(0,24)
	transform = Coal.SITE
	gate = Vector3(8,0,41)
	centre = Vector3(31,0,41)
	ASK = ["来应聘巡检的？以前在厂里待过没有？","那安全规程你熟。","不怕，头一条：转着的东西不许伸手。","三班倒，全天有人。底薪四十五，一件二十多，当天结。先跟着抄一遍表我看看？"]
	PITCH = "巡检抄表、盯汽压、通落煤管。全天三班倒，底薪四十五，一件二十多，当天结"
	folk = [["邵值长",false,"电厂工",52,401,Vector3(18,F,36.15),PI],
		["小丁",false,"电厂工",27,402,Vector3(44.5,F,45.9),PI*0.75,["机器响得匀就没事，哪天声儿变了，我后脖子就发凉","一分钟三千转，五十赫兹就这么来的","这台带着半个枕川城的灯","你听，这会儿大伙儿都在做饭，负荷上来了"]],
		["乔姐",true,"电厂工",44,403,Vector3(22.8,F,46.2),-PI*0.6,["表别光看针，拿手背贴一贴管子","冬天汽轮机抽出来的热汽，就送到楼里的暖气片去了","红牌不是随便挂的，挂了就得有人来修","过年那几天我都在这儿，窗户外头能看见放花"]]]

func job_title() -> String: return "电厂巡检工"

# ───────── 外壳 ─────────
func build() -> void:
	process_physics_priority = 5
	var s := Shaper.quick()
	s.solid_box(14,-0.3,34,48,F,48,Shaper.CONCRETE,Color("8c8b85"))
	s.solid_box(8.5,-0.3,39,14,F+0.05,43,Shaper.CONCRETE,Color("7f7e78"))
	s.wall_z(34,48,14,0.3,F,H,[[39.6,42.4,F,3.4],[44,46.5,5,9]],Shaper.CORRUGATED,WALL)
	s.wall_z(34,48,48,0.3,F,H,[[36,46,5,9]],Shaper.CORRUGATED,WALL)
	s.wall_x(14,48,34,0.3,F,H,[],Shaper.CORRUGATED,WALL)
	var up := []
	for k in 7: up.append([16+k*4.6,19+k*4.6,3.0,8.0])
	s.wall_x(14,48,48,0.3,F,H,up,Shaper.CORRUGATED,WALL)
	for q in up:
		s.glass(Vector3(q[0],3,48),Vector3(q[1],3,48),Vector3(q[1],8,48),Vector3(q[0],8,48),Vector3.BACK)
		s.col(q[0],3,47.9,q[1],8,48.1)
		for k in 4: s.box(lerpf(q[0],q[1]-0.08,k/3.0),3,47.9,lerpf(q[0],q[1]-0.08,k/3.0)+0.08,8,48.1,Shaper.METAL,DARK)
		for y: float in [4.6,6.3]: s.box(q[0],y,47.92,q[1],y+0.07,48.08,Shaper.METAL,DARK)
	for q in [[14.0,44.0,46.5,Vector3.LEFT],[48.0,36.0,46.0,Vector3.RIGHT]]:
		s.glass(Vector3(q[0],5,q[1]),Vector3(q[0],5,q[2]),Vector3(q[0],9,q[2]),Vector3(q[0],9,q[1]),q[3])
	s.solid_box(13.7,H,33.7,48.3,H+0.3,48.3,Shaper.CORRUGATED,Color("a9b0b3"))
	for q in [[13.8,33.8,48.2,33.84],[13.8,48.16,48.2,48.2]]: s.box(q[0],11.5,q[1],q[2],12.6,q[3],Shaper.CORRUGATED,BLUE)
	for x: float in [13.8,48.16]: s.box(x,11.5,33.8,x+0.04,12.6,48.2,Shaper.CORRUGATED,BLUE)
	s.box(11.6,3.6,39.2,13.9,3.8,42.8,Shaper.PAINT,BLUE)
	_done(s,"汽机房")
	_word("汽 机 房",Vector3(13.82,4.3,41),0.8,Color("c8402f"),-PI/2)
	_red_paper(Transform3D(Basis(Vector3.UP,-PI/2),Vector3(13.82,1.6,38.6)),"招 巡 检 工","三班倒　全天有人\n底薪 45　一件 20 多块\n满十八　当天结\n进门右手集控室找邵值长")
	Spot.make(self,Vector3(13.8,1.1,38.6),Vector3(0.16,1.1,1.2),"",func() -> void: hud.say("红纸上写着：%s"%PITCH,6)).words = func() -> String: return "看看招工的红纸" if post.hiring() else "墙上留着红纸的浆糊印"
	_light(Vector3(12,3.4,41),10,2.0,true)
	_setup_tool()
	if world: _changed()

# ───────── 里头 ─────────
func inside(s: Shaper) -> void:
	Detail.turbine(s)
	s.box(14.2,F,34.2,47.8,F+0.008,47.8,Shaper.INDUSTRIAL_EPOXY,Color("648783"))
	# 集控室：矮墙上头全是玻璃，看得见机器
	s.wall_z(34.2,39.0,21,0.12,F,3.2,[[34.6,38.7,1.0,2.6]],Shaper.PAINT,PALE)
	s.wall_x(14.2,21,39,0.12,F,3.2,[[14.8,16.2,F,2.4],[16.8,20.6,1.0,2.6]],Shaper.PAINT,PALE)
	s.glass(Vector3(21,1,34.6),Vector3(21,1,38.7),Vector3(21,2.6,38.7),Vector3(21,2.6,34.6),Vector3.RIGHT)
	s.glass(Vector3(16.8,1,39),Vector3(20.6,1,39),Vector3(20.6,2.6,39),Vector3(16.8,2.6,39),Vector3.BACK)
	s.col(20.95,1,34.6,21.05,2.6,38.7)
	s.col(16.8,1,38.95,20.6,2.6,39.05)
	s.box(14.2,3.2,34.2,21.1,3.32,39.1,Shaper.PLASTER,PALE)
	Parts.lit(s,16.5,3.14,36.4,18.8,3.19,36.7,Color("f4f7ff"),1.8)
	# 控制台、椅子、模拟屏
	s.solid_box(DESK.x-1.5,F,DESK.z-0.35,DESK.x+1.5,F+0.85,DESK.z+0.3,Shaper.PAINT,Color("b9c3bd"))
	s.hexa([Vector3(DESK.x-1.5,F+0.85,DESK.z-0.35),Vector3(DESK.x+1.5,F+0.85,DESK.z-0.35),Vector3(DESK.x+1.5,F+0.85,DESK.z+0.3),Vector3(DESK.x-1.5,F+0.85,DESK.z+0.3),Vector3(DESK.x-1.5,F+0.9,DESK.z-0.35),Vector3(DESK.x+1.5,F+0.9,DESK.z-0.35),Vector3(DESK.x+1.5,F+1.02,DESK.z+0.3),Vector3(DESK.x-1.5,F+1.02,DESK.z+0.3)],Shaper.PAINT,Color("d4dcd7"))
	s.box(17.76,F+0.36,35.9,18.24,F+0.42,36.4,Shaper.CLOTH,DARK)
	s.box(17.76,F+0.42,35.82,18.24,F+0.95,35.9,Shaper.CLOTH,DARK)
	s.tube(Vector3(18,F,36.15),Vector3(18,F+0.36,36.15),0.03,0.03,8,Shaper.METAL,DARK)
	s.box(15,1.2,34.17,20.4,2.8,34.24,Shaper.PAINT,Color("dfe7e0"))
	for q in [[15.4,2.4,17,2.44,"c8352a"],[17,1.7,17.04,2.44,"c8352a"],[17,1.7,19.6,1.74,"2f6fa8"],[19.6,1.7,19.64,2.3,"2f6fa8"]]: s.box(q[0],q[1],34.24,q[2],q[3],34.25,Shaper.PLAIN,Color(q[4]))
	# 更衣柜靠南墙
	for i in 7:
		var x := 14.5+i*0.66
		s.solid_box(x,F,47.3,x+0.63,F+1.85,47.8,Shaper.PAINT,BLUE.lightened(0.4))
		s.box(x+0.5,F+0.95,47.28,x+0.53,F+1.1,47.3,Shaper.CHROME,STEEL)
	# 汽轮机发电机组，横在当中 z 41，架在水泥座上
	s.solid_box(23.5,F,39.0,45,F+1.0,43.0,Shaper.CONCRETE,Color("a5a39a"))
	for x: float in [23.5,44.9]: s.box(x,F+0.9,38.95,x+0.1,F+1.02,43.05,Shaper.PLAIN,WARN)
	var barrel := func(x0: float, x1: float, r0: float, r1: float, c: Color) -> void: s.tube(Vector3(x0,F+2.1,41),Vector3(x1,F+2.1,41),r0,r1,28,Shaper.INDUSTRIAL_PAINT,c,true)
	barrel.call(24.6,26.6,0.75,0.95,Color("3f7f6a"))     # 高压缸
	barrel.call(27.2,29.0,0.95,1.35,Color("3f7f6a"))     # 中压
	barrel.call(29.0,31.6,1.55,1.55,Color("4b8f78"))     # 低压
	barrel.call(31.6,32.4,1.35,0.8,Color("3f7f6a"))
	barrel.call(35.0,41.0,1.25,1.25,Color("d9d3c0"))     # 发电机
	for x: float in [35.4,37.0,38.6,40.4]: s.tube(Vector3(x,F+2.1,41),Vector3(x+0.18,F+2.1,41),1.33,1.33,28,Shaper.PAINT,Color("b8b29f"),true)
	barrel.call(42.0,43.8,0.7,0.6,Color("c9a24a"))       # 励磁机
	for x: float in [24.1,33.0,41.5,44.2]:                # 轴承座
		s.solid_box(x-0.35,F+1.0,40.3,x+0.35,F+2.3,41.7,Shaper.PAINT,Color("6f7f86"))
	s.solid_box(28.6,F+1.0,39.4,32.0,F+1.6,42.6,Shaper.PAINT,Color("4b8f78"))
	s.solid_box(35.0,F+1.0,39.9,41.0,F+1.7,42.1,Shaper.PAINT,Color("b8b29f"))
	s.col(24.5,F+1,39.4,44,F+3.5,42.6)
	# 主汽管从北墙锅炉那头过来
	for x: float in [25.6,28.2]: s.path([Vector3(x,8,34.2),Vector3(x,8,38),Vector3(x,7.4,40.4),Vector3(x,6.6,41),Vector3(x,F+3,41)],0.32,14,Shaper.INDUSTRIAL_STEEL,Color("d7dadb"))
	s.path([Vector3(30.3,F+3.6,41),Vector3(30.3,5.6,41),Vector3(30.3,6.2,42.2),Vector3(30.3,6.2,47.8)],0.4,14,Shaper.METAL,Color("d98a4a"))
	# 护栏：只拦机器两头，前后留着看表
	for z: float in [38.4,43.6]:
		for k in 6: s.box(24+k*4.1,F,z-0.02,24.04+k*4.1,F+1.0,z+0.02,Shaper.PAINT,WARN)
	# 表架
	for q in POINTS:
		var p: Vector3 = q[1]
		if p.z<43.4 and p.z>43.2: s.solid_box(p.x-0.28,F,43.05,p.x+0.28,F+1.85,43.26,Shaper.PAINT,Color("9aa6a4"))
	s.solid_box(46.8,F,38.9,47.7,F+2.3,40.1,Shaper.PAINT,Color("6f7f86"))
	# 三根落煤管
	for p: Vector3 in TUBES:
		s.tube(Vector3(p.x,7.5,34.2),Vector3(p.x,3.0,p.z),0.36,0.36,16,Shaper.METAL,Color("6b6f73"))
		s.tube(Vector3(p.x,3.0,p.z),Vector3(p.x,1.0,p.z),0.36,0.36,16,Shaper.METAL,Color("6b6f73"))
		for y: float in [1.4,2.4]: s.tube(Vector3(p.x,y,p.z),Vector3(p.x,y+0.09,p.z),0.42,0.42,16,Shaper.METAL,DARK,true)
		s.solid_box(p.x-0.6,F,p.z-0.5,p.x+0.6,1.05,p.z+0.6,Shaper.PAINT,BLUE)
		s.col(p.x-0.36,1,p.z-0.36,p.x+0.36,3,p.z+0.36)
	# 行车
	for z: float in [35.0,46.8]: s.box(14.2,10.2,z,47.8,10.7,z+0.3,Shaper.METAL,WARN)
	s.box(20,10.7,34.6,21,11.6,47.4,Shaper.METAL,WARN)
	s.box(20.2,9.6,42.6,20.8,10.7,43.4,Shaper.METAL,DARK)
	for x: float in [20,28,36,44]:
		for z: float in [37,45]: Parts.lit(s,x-0.5,H-1.0,z-0.5,x+0.5,H-0.85,z+0.5,Color("fff1d8"),2.2)
	for x: float in [22,46.5]: s.lathe(Vector3(x,F,47.3),[[0.08,0],[0.08,0.42],[0.03,0.5],[0.03,0.56],[0,0.57]],12,Shaper.GLOSS,Color("cf2a22"))

func furnish() -> void:
	var service = preload("res://脚本/公用业务.gd").new()
	service.setup(self,"D1")
	_shaft = MeshInstance3D.new()
	_hum = AudioStreamPlayer3D.new()
	var locker := Spot.make(_inner,Vector3(16.8,F,47.55),Vector3(4.6,1.9,0.6),"",post.locker)
	locker.words = post.locker_words
	_word("更衣柜",Vector3(16.8,F+2.1,47.2),0.18,DARK,PI,_inner)
	_word("集控室",Vector3(18.7,2.85,39.08),0.24,DARK,0,_inner)
	_word("安全第一　一丝不苟",Vector3(31,6.4,34.2),0.9,Color("c8352a"),0,_inner).visibility_range_end = 70
	_board = _word("",Vector3(18.6,1.35,34.27),0.12,DARK,0,_inner)
	press = Dial.make("主汽压力",DESK+Vector3(0,1.33,-0.25),_inner,0.0,0.24,Vector2(0.4,0.6))
	var stand := Shaper.quick()
	stand.box(-0.05,0.85,-0.33,0.05,1.2,-0.27,Shaper.METAL,DARK)
	_put(stand,"表架",DESK)
	press.rotation.y = 0
	feed = hold_spot(DESK+Vector3(-0.8,0.8,0),Vector3(0.6,0.45,0.7),func() -> String: return "按住，多给煤" if post.piece is Work.Steam else "给煤手柄")
	cut = hold_spot(DESK+Vector3(0.8,0.8,0),Vector3(0.6,0.45,0.7),func() -> String: return "按住，少给煤" if post.piece is Work.Steam else "减煤手柄")
	for x: float in [-0.8,0.8]:
		var s := Shaper.quick()
		s.tube(Vector3(0,0.9,0),Vector3(0,1.16,0.06),0.018,0.018,8,Shaper.CHROME,STEEL,true)
		s.ell(Vector3(0,1.19,0.07),Vector3.ONE*0.045,10,6,Shaper.GLOSS,Color("2e9a55") if x<0 else RED)
		_put(s,"手柄",DESK+Vector3(x,0,0))
		_word("加" if x<0 else "减",DESK+Vector3(x,0.7,0.31),0.13,DARK,0,_inner)
	for i in POINTS.size():
		var q: Array = POINTS[i]
		var d := Dial.make(q[0],q[1],_inner,q[2],0.2)
		dials.append(d)
		var out := Basis(Vector3.UP,q[2])*Vector3.BACK
		var sp := Spot.make(_inner,q[1]-Vector3(0,0.24,0),Vector3(0.5,0.46,0.5),"",func() -> void: if post.piece is Work.Patrol: post.piece.note(i))
		sp.words = func() -> String: return post.piece.dial_words(i) if post.piece is Work.Patrol else "%s表"%q[0]
		var hook := Spot.make(_inner,q[1]-Vector3(0,0.86,0),Vector3(0.5,0.46,0.5),"",func() -> void: if post.piece is Work.Patrol: post.piece.tag(i))
		hook.words = func() -> String: return post.piece.tag_words(i) if post.piece is Work.Patrol else "挂红牌的钩子"
		var s := Shaper.quick()
		s.box(-0.13,-0.09,0,0.13,0.09,0.012,Shaper.PLAIN,RED)
		s.box(-0.09,-0.012,0.012,0.09,0.012,0.014,Shaper.PLAIN,Color.WHITE)
		var t := _put(s,"红牌",q[1]+Vector3(0,-0.6,0)+out*0.03)
		t.rotation.y = q[2]
		t.hide()
		tags.append(t)
	for i in TUBES.size():
		var p: Vector3 = TUBES[i]
		lamps_.append(lamp(Vector3(p.x+0.42,0.9,p.z+0.62),0.05,_inner))
		_word("%d 号给煤"%(i+1),Vector3(p.x,0.75,p.z+0.61),0.16,WHITE,0,_inner)
		tubes.append(hold_spot(Vector3(p.x,1.1,p.z+0.2),Vector3(0.9,1.3,0.8),func() -> String:
			if not post.piece is Work.Tube: return "%d 号落煤管"%(i+1)
			return post.piece.tube_words(i)))
		var c := CPUParticles3D.new()
		var lump := BoxMesh.new()
		lump.size = Vector3(0.09,0.08,0.09)
		lump.material = StandardMaterial3D.new()
		lump.material.albedo_color = Color("1f1e21")
		c.mesh = lump
		c.amount = 14
		c.lifetime = 0.5
		c.direction = Vector3.DOWN
		c.position = Vector3(p.x,1.02,p.z+0.62)
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		c.emission_box_extents = Vector3(0.3,0.02,0.04)
		_inner.add_child(c)
		_coal.append(c)
	var s := Shaper.quick()   # 露在外头那截轴，一直转
	s.tube(Vector3(-0.6,0,0),Vector3(0.6,0,0),0.2,0.2,16,Shaper.CHROME,Color("c9ced0"),true)
	for k in 6:
		var a := Vector2.from_angle(k*TAU/6)*0.33
		s.tube(Vector3(-0.1,a.x,a.y),Vector3(0.1,a.x,a.y),0.045,0.045,8,Shaper.METAL,DARK,true)
	s.tube(Vector3(-0.06,0,0),Vector3(0.06,0,0),0.4,0.4,20,Shaper.METAL,Color("8f979a"),true)
	_shaft.mesh = s.mesh()
	_shaft.position = Vector3(34.2,F+2.1,41)
	_inner.add_child(_shaft)
	steam = Fire.puff(Color(0.96,0.97,1,0.5),34,1.6,0.7,2.6)
	steam.position = Vector3(25.6,F+3.4,41)
	_inner.add_child(steam)
	_hum.stream = load("res://资源/声音/engine.wav")
	_hum.volume_db = -12
	_hum.pitch_scale = 1.35
	_hum.unit_size = 6
	_hum.max_distance = 60
	_hum.position = Vector3(33,2,41)
	_inner.add_child(_hum)
	for q in [Vector3(22,7.25,45),Vector3(29,7.25,36),Vector3(36,7.25,45),Vector3(43,7.25,36)]: _light(q,12,2.1)
	_light(Vector3(17.6,2.8,36.8),6,1.2)

func geared(on: bool) -> void: super(on)

func trial() -> Work.Task: return _make("巡检") if ready_ else null

func next_piece() -> Work.Task:
	if not ready_: return null
	var pool := ["巡检","汽压","通煤"].filter(func(k): return k!=_last) if fuel_ready else ["巡检"]
	_last = pool[int(post.row().count)%pool.size()]
	return _make(_last)

func _make(kind: String) -> Work.Task:
	var p: Work.Task = {"巡检":Work.Patrol,"汽压":Work.Steam,"通煤":Work.Tube}[kind].new()
	p.unit = self
	p.kind = kind
	return p

func slow() -> void:
	var h: float = world.day_night.hour
	if not post.piece is Work.Steam: load_ = 0.42+0.2*exp(-pow((h-19.5)/2.2,2))+0.1*exp(-pow((h-11.5)/1.8,2))-0.12*exp(-pow((fposmod(h+6,24)-9)/3,2))
	Bulk.now(player.life,world.day_night)
	fuel_units = Supply.available(player.life,"d1","coal")
	fuel_ready = fuel_units>0
	_board.text = ("负荷 %d 兆瓦　转速 3000\n供热 %s　可用煤 %.1f 天"%[roundi(load_*300),"开着" if heating(world.day_night.date) else "停着",fuel_units/float(Bulk.COAL_DAY)]) if fuel_ready else "缺煤待料 · 游戏供热暂停\n可用煤 0 · 等列车验收"
	if fuel_ready and visible and _inner.visible and not _hum.playing: _hum.play()
	elif (not fuel_ready or not _inner.visible) and _hum.playing: _hum.stop()

## 十月十五到第二年四月十五供暖
static func heating(date: int) -> bool:
	var d := Time.get_date_dict_from_unix_time(date*86400)
	return d.month>10 or d.month<4 or d.month==10 and d.day>=15 or d.month==4 and d.day<=15

func work(dt: float, _here: Vector3) -> void:
	if fuel_ready: _shaft.rotation.x = fposmod(_shaft.rotation.x+dt*17,TAU)
	steam.emitting = fuel_ready
	if not post.piece is Work.Steam: press.value = lerpf(press.value,0.5,1-exp(-dt))
	for i in 3:
		tone(lamps_[i],RED if i==blocked or not fuel_ready else Color("35c46a"),2.0)
		_coal[i].emitting = fuel_ready and i!=blocked

func busy(a: Node3D, title: String, t: float) -> void:
	if title=="乔姐":   # 端着本子记
		a.head.rotation.x = -0.3
		a.reach(0,Vector3(-0.1,1.05,-0.32))
		a.reach(1,Vector3(0.06+0.03*sin(t*5),1.1,-0.34))
	else: a.reach(1,Vector3(0.24,1.0+0.05*sin(t*2),-0.4))
