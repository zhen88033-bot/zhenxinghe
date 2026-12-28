extends "res://脚本/单位.gd"
## 月下老街的手作坊：银器、皮画、奶豆腐，三张案子。不用应聘，付了料钱就能坐下自己做，成品留着或者当场卖给师傅。
## 占老街北排「铜器」那一间，见 街区.gd 的 _old_town。坐标是铺子自己的：+Z 朝街，铺面在 z 5，x -5.4 到 5.4、z -6 到 5。
const Machine := preload("res://脚本/手上动作/机台.gd")
const Entity := preload("res://脚本/制造业实体.gd")
const SceneArt := preload("res://脚本/制造业场景.gd")
const Guests := preload("res://脚本/客人.gd")
const NAME := "月下老街手作坊"
const SITE := Transform3D(Basis(Vector3.UP,0.16),Vector3(-1349,0,2536))
const STALL := Vector3(66,0,-13)
const F := 0.1
const TALL := 3.3
const WOOD := Color("6b4229")
const OPEN := Vector2(9,21)
const STROKES := 3
## 料钱、卖价、怎么做、过了头怎么说、师傅
const CRAFTS := {
	"银镯子": [20,48,"敲花纹","錾子走过了头，花瓣断了一截",0,"银匠老敖"],
	"皮画": [12,32,"刻线","刀走过了，马尾巴长出去一块",2,"皮画师傅"],
	"奶豆腐": [6,16,"压模子","压狠了，边上裂了口",3,"做奶食的额吉"]}
const STAGES := {
	"银镯子":["压出轮廓","錾出花瓣","修整边纹"],
	"皮画":["描轮廓","刻细纹","压平边框"],
	"奶豆腐":["铺料压坯","压出花样","修整四边"]
}
const PATTERNS := {
	"银镯子":["素圈","花珠"],
	"皮画":["马纹","山纹"],
	"奶豆腐":["方模","圆模"]
}
static var _ware_cache := {}
var _style := {}
var _sample_spots := {}
var _sample_labels := {}
var _progress: Dictionary = {}
var _stage_sign: Dictionary = {}
var benches := {}          # 名字 -> 机台
var making := {}           # 名字 -> {n 第几遍, good 几遍到位}
var masters := []
var _shelf := {}           # 自己留下的，摆在进门的架子上
var _warm := false
var _t := 0.0

func _init() -> void:
	name = NAME
	transform = SITE*Transform3D(Basis.IDENTITY,STALL)
	gate = Vector3(0,0,7.5)
	post.free()      # 不招工，谁来都能做

func build() -> void:
	process_physics_priority = 5
	var s := Shaper.quick()
	var brick := Color("86827a")
	s.solid_box(-5.45,-0.2,-6,5.45,F,5.2,Shaper.FLOOR_TILE,Color("9c8f7e"))
	s.wall_x(-5.45,5.45,-6,0.24,F,4.3,[],Shaper.BRICK,brick)
	for x: float in [-5.33,5.33]: s.wall_z(-6,5,x,0.24,F,4.3,[],Shaper.BRICK,brick)
	s.box(-5.2,F,-5.88,5.2,1.1,-5.86,Shaper.WOOD,WOOD)
	s.solid_box(-5.45,TALL,-6,5.45,TALL+0.14,5,Shaper.WOOD,Color("7d5233"))
	s.wall_x(-5.45,5.45,5,0.2,TALL+0.14,4.3,[],Shaper.BRICK,brick)
	s.gable(-5.55,5.55,6.7,4.3,0,6.3,-6.6,4.3,Color("414750"))
	# 铺面敞着：四根红柱子，两头是格子窗，挂两盏灯笼
	for x: float in [-5.2,-2.2,1.95,4.95]: s.solid_box(x,F,4.9,x+0.25,4.3,5.15,Shaper.WOOD,Color("9d3c32"))
	for q in [[-4.95,-2.2],[2.2,4.95]]:
		s.solid_box(q[0],F,4.95,q[1],0.9,5.08,Shaper.WOOD,WOOD)
		for k in 7: s.box(lerpf(q[0],q[1],k/7.0),0.9,4.98,lerpf(q[0],q[1],k/7.0)+0.05,2.9,5.04,Shaper.WOOD,WOOD)
		for k in 5: s.box(q[0],0.9+k*0.48,4.98,q[1],0.95+k*0.48,5.04,Shaper.WOOD,WOOD)
		s.col(q[0],0.9,4.96,q[1],2.9,5.06)
	s.box(-3.2,3.35,5.16,3.2,4.15,5.24,Shaper.WOOD,Color("2f2320"))
	for x: float in [-4,4]:
		s.ell(Vector3(x,2.9,5.9),Vector3(0.38,0.46,0.38),14,9,Shaper.PAINT,Color("ee3922"))
		for y: float in [2.42,3.32]: s.tube(Vector3(x,y,5.9),Vector3(x,y+0.08,5.9),0.17,0.17,14,Shaper.PAINT,Color("e0a83a"),true)
		s.tube(Vector3(x,3.35,5.9),Vector3(x,3.9,5.9),0.012,0.012,5,Shaper.METAL,DARK)
	# 进门左手的架子：自己做的摆这儿；右手一架子老物件
	for x: float in [-5.2,4.75]:
		for y: float in [0.6,1.1,1.6]: s.box(x,F+y,-0.4,x+0.45,F+y+0.04,3.4,Shaper.WOOD,WOOD.lightened(0.15))
		for z: float in [-0.4,3.36]: s.box(x,F,z,x+0.45,F+2.0,z+0.04,Shaper.WOOD,WOOD)
		s.col(x,F,-0.4,x+0.45,F+2,3.4)
	for k in 7: s.lathe(Vector3(4.97,F+0.64+(k%3)*0.5,-0.1+k*0.5),[[0.06,0],[0.12,0.08],[0.1,0.16],[0.04,0.22],[0.06,0.28],[0,0.28]],14,Shaper.METAL,Color("b5763a"))
	# 老街工坊里的挂梁、工具挂板、盛料盒和成品架，不占过道。
	for z: float in [-4.8,-1.5,1.8,4.1]:
		s.box(-5.23,3.02,z,5.23,3.20,z+0.17,Shaper.WOOD,WOOD.darkened(0.2))
	for x: float in [-3.4,0,3.4]:
		s.box(x-1.16,1.35,-5.82,x+1.16,2.27,-5.76,Shaper.PLANK,Color("986b43"))
		for k in 7:
			s.tube(Vector3(x-0.9+k*0.30,1.52,-5.71),Vector3(x-0.9+k*0.30,1.91+0.12*(k%2),-5.71),0.028,0.014,8,Shaper.METAL,STEEL,true)
		for i in 3:
			s.box(x-0.9+i*0.65,F+0.12,-5.62,x-0.42+i*0.65,F+0.4,-5.1,Shaper.WOOD,Color("b07b48"))
	for x: float in [-4.9,4.7]:
		for z: float in [-0.35,1.5,3.35]:
			s.box(x,F+0.04,z,x+0.12,F+2.0,z+0.12,Shaper.WOOD,WOOD.darkened(0.24))
	for i in 5:
		s.box(-1.65+i*0.66,F+0.008,2.15,-1.12+i*0.66,F+0.015,3.6,Shaper.RUG,Color("987050").darkened(0.05*(i%2)))
	SceneArt.craft(s)
	_done(s,"手作坊",260)
	for x: float in [-4,4]: _lamp(Vector3(x,2.9,6.5),5,1.2)
	_word("手 作 坊",Vector3(0,3.75,5.25),0.6,Color("f0c878"))
	_word("你做的",Vector3(-4.73,F+1.85,1.5),0.16,Color("f0c878"),PI/2)
	var i := 0
	for title: String in CRAFTS:
		var q: Array = CRAFTS[title]
		var x := -3.4+i*3.4
		s = Shaper.quick()
		s.solid_box(-0.95,0,-0.4,0.95,0.9,0.4,Shaper.WOOD,WOOD.lightened(0.1))
		s.box(-1.0,0.9,-0.45,1.0,0.95,0.45,Shaper.WOOD,Color("a5733f"))
		_blank(s,title)
		for k in 3:
			s.box(-0.92+0.13*k,0.95,-0.41,-0.82+0.13*k,1.03,-0.23,Shaper.WOOD,Color("bc9363"))
		match title:
			"银镯子":
				s.lathe(Vector3(0.72,0.95,-0.27),[[0.08,0],[0.12,0.04],[0.12,0.15],[0.07,0.18],[0,0.18]],18,Shaper.CHROME,STEEL)
			"皮画":
				for k in 4:
					s.box(0.42+k*0.11,0.95,-0.42,0.52+k*0.11,0.99,-0.24,Shaper.CLOTH,Color("bc7c46").darkened(k*0.12))
			"奶豆腐":
				for k in 3:
					s.lathe(Vector3(0.4+k*0.19,0.95,-0.26),[[0.08,0],[0.08,0.07],[0.05,0.07],[0.05,0]],14,Shaper.WOOD,Color("d3a16b"))
		for k in 4: s.tube(Vector3(-0.8+k*0.1,0.95,-0.36),Vector3(-0.8+k*0.1,1.12,-0.36),0.012,0.02,6,Shaper.METAL,STEEL)
		var desk := s.build(title+"案子")
		desk.position = Vector3(x,F,-3.6)
		add_child(desk)
		var m := Machine.new()
		m.position = Vector3(x,F,-3.6)
		add_child(m)
		m.setup(self,[title,title,q[2],q[3]],_tool(title))
		var act: Callable = m.spot.action
		m.spot.action = func() -> void: act.call() if m.live else _sit(title)
		m.spot.words = func() -> String:
			if not m.live: return "做一个%s　料钱 ¥%d"%[title,q[0]]
			return "按住，%s；到红线松手（第 %d 遍，共 %d 遍）"%[STAGES[title][making[title].n],making[title].n+1,STROKES]
		m.made.connect(_stroke.bind(title))
		benches[title] = m
		var workpiece := MeshInstance3D.new()
		workpiece.mesh = _ware(title)
		workpiece.position = Vector3(x+0.56,F+0.97,-3.89)
		workpiece.scale = Vector3.ONE*0.85
		workpiece.hide()
		add_child(workpiece)
		_progress[title] = workpiece
		_stage_sign[title] = _word("备料",Vector3(x,2.0,-5.72),0.14,Color("fff1cb"))
		_word(title,Vector3(x,2.5,-5.85),0.34,Color("f0c878"))
		var l := _lamp(Vector3(x,2.62,-2.75),5.0,1.32)
		l.light_color = Color("ffd3a0")
		var row: Array[Node3D] = []
		for k in 6:
			var mi := MeshInstance3D.new()
			mi.mesh = _ware(title)
			mi.position = Vector3(-4.97,F+0.64+i*0.5,-0.1+k*0.58)
			mi.rotation.y = PI/2
			mi.hide()
			add_child(mi)
			row.append(mi)
		_shelf[title] = row
		i += 1
	_build_samples()
	_place_name(Vector2(5.4,6))

## 用走过去、看实物、按 E 的方式选择样式，不弹选项菜单。
func _build_samples() -> void:
	var s := Shaper.quick()
	s.solid_box(4.10,F,0.68,4.67,F+0.48,2.23,Shaper.WOOD,WOOD)
	for y: float in [0.62,1.10,1.58]:
		s.box(4.10,F+y,0.68,4.67,F+y+0.055,2.23,Shaper.PLANK,WOOD.lightened(0.25))
		for z: float in [1.02,1.80]: s.box(4.06,F+y-0.018,z-0.26,4.10,F+y+0.10,z+0.26,Shaper.WOOD,WOOD.darkened(0.38))
	for z: float in [0.68,2.18]: s.solid_box(4.59,F,z,4.67,F+2.03,z+0.05,Shaper.WOOD,WOOD)
	s.box(4.58,F+1.99,0.68,4.68,F+2.11,2.23,Shaper.WOOD,WOOD)
	_done(s,"花样陈列架")
	_word("花 样 选 择",Vector3(4.485,F+2.15,1.46),0.16,Color("f0c878"),-PI/2)
	var row := 0
	for title in CRAFTS:
		_style[title] = 0
		var spots: Array = []
		var labels: Array = []
		for i in 2:
			var at := Vector3(4.35,F+0.70+row*0.48,1.02+i*0.78)
			var item := MeshInstance3D.new()
			item.mesh = _ware(title,i)
			item.position = at
			item.rotation.y = -PI/2
			item.scale = Vector3.ONE*1.35
			add_child(item)
			var sp := Spot.make(self,at,Vector3(0.45,0.30,0.46),"选"+title+" "+PATTERNS[title][i],_select_style.bind(title,i))
			spots.append(sp)
			var l := _word("",Vector3(4.055,at.y-0.035,at.z),0.082,Color("fff0cc"),-PI/2)
			labels.append(l)
		_sample_spots[title] = spots
		_sample_labels[title] = labels
		_mark_style(title)
		row += 1

func _select_style(title: String, style: int) -> void:
	if making.has(title):
		_say(title,"手上还在做一件，做好这件再换样式")
		return
	_style[title] = style
	_mark_style(title)
	_stage_sign[title].text = "已选 "+PATTERNS[title][style]
	_say(title,"选好了%s，回案子上开始制作吧"%PATTERNS[title][style],3)

func _mark_style(title: String) -> void:
	for i in 2:
		_sample_labels[title][i].text = ("✓ " if _style[title]==i else "") + PATTERNS[title][i]

func link(travel: Travel, owner_hud) -> void:
	world = travel
	player = travel.player
	hud = owner_hud
	hud.atlas.places[NAME] = hud.atlas._city+door()
	player.life.restored.connect(func() -> void:
		making.clear()
		for m in benches.values(): m.stop()
		for title in _progress:
			_progress[title].hide()
			_style[title] = 0
			_mark_style(title)
			_stage_sign[title].text = "备料"
		_show())
	_show()

func _blank(s: Shaper, title: String) -> void:
	match title:
		"银镯子": s.box(-0.62,0.95,-0.05,0.62,0.978,0.05,Shaper.CHROME,Color("e6eaec"))
		"皮画": s.box(-0.64,0.95,-0.24,0.64,0.975,0.24,Shaper.CLOTH,Color("a8683a"))
		_: s.box(-0.62,0.95,-0.16,0.62,0.98,0.16,Shaper.PLAIN,Color("fbf4dc"))

func _tool(title: String) -> Mesh:
	var s := Shaper.quick()
	match title:
		"银镯子":
			s.tube(Vector3(0,0.05,0),Vector3(0.03,0.24,0.02),0.008,0.016,8,Shaper.METAL,STEEL,true)
			s.tube(Vector3(-0.02,0.28,0.02),Vector3(0.1,0.28,0.02),0.03,0.03,10,Shaper.METAL,DARK,true)
			s.tube(Vector3(0.04,0.28,0.02),Vector3(0.04,0.28,0.28),0.012,0.014,8,Shaper.WOOD,WOOD,true)
		"皮画": s.tube(Vector3(0,0.05,0),Vector3(0.05,0.26,0.05),0.005,0.016,8,Shaper.WOOD,Color("c98d4e"),true)
		_: s.box(-0.07,0.05,-0.15,0.07,0.16,0.15,Shaper.WOOD,Color("b07c48"))
	return s.mesh()

static func _ware(title: String, style := 0) -> Mesh:
	var key := "%s/%d"%[title,style]
	if _ware_cache.has(key): return _ware_cache[key]
	var s := Shaper.quick()
	match title:
		"银镯子":
			s.push(Transform3D(Basis(Vector3.RIGHT,PI/2-0.3),Vector3(0,0.07,0)))
			var ring := []
			for k in 49: ring.append(Vector3(cos(0.30+k*0.117)*0.06,0,sin(0.30+k*0.117)*0.06))
			s.path(ring,0.010,14,Shaper.INDUSTRIAL_STEEL,Color("d9dfe1"))
			for k in [0,48]: s.ell(ring[k],Vector3(0.012,0.011,0.012),14,8,Shaper.INDUSTRIAL_STEEL,Color("e8ebea"))
			for k in 20:
				var a := 0.37+k*0.27
				s.ell(Vector3(cos(a)*0.06,0.009,sin(a)*0.06),Vector3(0.0038,0.002,0.0038),8,4,Shaper.INDUSTRIAL_STEEL,Color("929ba1"))
			if style==1:
				for k in 7:
					var a := 0.6+k*0.58
					s.ell(Vector3(cos(a)*0.06,0.012,sin(a)*0.06),Vector3(0.017,0.012,0.017),10,6,Shaper.CHROME,Color("f3e6cb"))
			s.pop()
		"皮画":
			s.box(-0.17,0,-0.01,0.17,0.26,0.01,Shaper.WOOD,WOOD)
			var ink := Color("472a1c") if style==0 else Color("d8cead")
			s.box(-0.15,0.02,0.01,0.15,0.24,0.014,Shaper.CLOTH,Color("a8683a") if style==0 else Color("516778"))
			for x: float in [-0.159,0.159]:
				Entity.bevel(s,Vector3(x,0.13,0.015),Vector3(0.018,0.25,0.021),0.004,Shaper.VENEER,WOOD.lightened(0.15))
			for y: float in [0.010,0.25]:
				Entity.bevel(s,Vector3(0,y,0.015),Vector3(0.33,0.018,0.021),0.004,Shaper.VENEER,WOOD.lightened(0.15))
			for k in 18:
				for x: float in [-0.142,0.142]:
					Entity.b(s,Vector3(x,0.026+k*0.012,0.018),Vector3(0.003,0.006,0.002),Shaper.PLAIN,Color("c5a579"))
			if style==0:
				# 木框中手工压出的马纹：颈肩、鬃尾、关节与地面纹线均为浅浮雕。
				s.ell(Vector3(-0.025,0.127,0.018),Vector3(0.079,0.036,0.004),24,10,Shaper.PLAIN,ink)
				s.push(Transform3D(Basis(Vector3.BACK,-0.66),Vector3(0.054,0.164,0.018)))
				s.ell(Vector3.ZERO,Vector3(0.024,0.054,0.005),18,8,Shaper.PLAIN,ink)
				s.pop()
				s.push(Transform3D(Basis(Vector3.BACK,-0.37),Vector3(0.085,0.191,0.019)))
				s.ell(Vector3.ZERO,Vector3(0.029,0.018,0.004),20,8,Shaper.PLAIN,ink)
				s.pop()
				for x: float in [0.063,0.078]:
					s.tube(Vector3(x,0.203,0.019),Vector3(x+0.004,0.223,0.019),0.008,0.002,8,Shaper.PLAIN,ink,true)
				s.ell(Vector3(0.089,0.197,0.024),Vector3(0.003,0.003,0.001),10,5,Shaper.PLAIN,Color("d4ae75"))
				for q in [[-0.075,-0.094,-0.080],[-0.045,-0.050,-0.059],[0.015,0.033,0.041],[0.044,0.063,0.055]]:
					s.path([Vector3(q[0],0.114,0.02),Vector3(q[1],0.078,0.02),Vector3(q[2],0.052,0.02)],0.006,8,Shaper.PLAIN,ink)
					s.tube(Vector3(q[2]-0.008,0.051,0.02),Vector3(q[2]+0.008,0.051,0.02),0.005,0.004,8,Shaper.PLAIN,ink,true)
				s.path([Vector3(-0.091,0.144,0.02),Vector3(-0.117,0.155,0.02),Vector3(-0.129,0.13,0.02),Vector3(-0.137,0.095,0.02)],0.006,8,Shaper.PLAIN,ink)
				for i in 5: s.path([Vector3(0.028+i*0.007,0.169+i*0.010,0.021),Vector3(0.013+i*0.006,0.146+i*0.009,0.021)],0.0025,6,Shaper.PLAIN,ink)
				for i in 7: Entity.b(s,Vector3(-0.115+i*0.038,0.041,0.019),Vector3(0.025,0.002,0.001),Shaper.PLAIN,Color("77502c"))
			else:
				for i in 3: s.path([Vector3(-0.14+i*0.085,0.07,0.019),Vector3(-0.06+i*0.085,0.205-i*0.028,0.019),Vector3(0.01+i*0.065,0.07,0.019)],0.006,6,Shaper.PLAIN,ink)
				s.ell(Vector3(0.075,0.198,0.019),Vector3(0.023,0.023,0.004),10,5,Shaper.PLAIN,Color("e7bd76"))
		_:
			if style==0:
				for k in 3:
					Entity.bevel(s,Vector3(-0.09+k*0.09,0.023,0),Vector3(0.08,0.046,0.10),0.005,Shaper.PAPER_KRAFT,Color("efe4c8"))
					Entity.flower(s,Vector3(-0.09+k*0.09,0.047,0),0.028,Color("c9ad7c"))
			else:
				for k in 3:
					s.lathe(Vector3(-0.105+k*0.105,0,0),[[0.042,0],[0.047,0.006],[0.049,0.012],[0.049,0.04],[0.043,0.05],[0,0.05]],26,Shaper.PAPER_KRAFT,Color("f3e2be"))
					Entity.flower(s,Vector3(-0.105+k*0.105,0.051,0),0.032,Color("d1b786"))
	_ware_cache[key] = s.mesh()
	return _ware_cache[key]

# ───────── 做 ─────────
func open_now() -> bool: return world.day_night.hour>=OPEN.x and world.day_night.hour<OPEN.y
func kept(title: String) -> int: return int(player.life.data.get("trade",{}).get("crafts",{}).get(title,0))
func _near(title: String) -> bool: return benches[title].global_position.distance_to(player.global_position)<3.4
func _say(title: String, words: String, sec := 4.0) -> void: hud.say(CRAFTS[title][5]+"："+words,sec)

func _sit(title: String) -> void:
	var q: Array = CRAFTS[title]
	if player.baby:
		hud.say("够不着案子")
		return
	if not open_now():
		hud.say("师傅都回去了，九点开门")
		return
	hud.asks.ask(q[5],"料钱 ¥%d，样式：%s，%s三遍，成品归你。到红线就停。"%[q[0],PATTERNS[title][_style[title]],q[2]],["做一个","先看看"],func(i: int) -> void:
		if i: return
		if player.life.data.cash<q[0]:
			_say(title,"钱不够不要紧，坐那儿看我做也行")
			return
		player.life.data.cash -= q[0]
		making[title] = {n=0,good=0,style=_style[title]}
		_progress[title].mesh = _ware(title,int(_style[title]))
		_next(title),_near.bind(title))

func _next(title: String) -> void:
	var stage: int = making[title].n
	_stage_sign[title].text = "%d/3  %s"%[stage+1,STAGES[title][stage]]
	# 各材料三道工序的推进节奏不同，仍可随时起身暂停。
	var speed: float = {"银镯子":[0.25,0.20,0.23],"皮画":[0.30,0.22,0.26],"奶豆腐":[0.29,0.34,0.21]}[title][stage]
	benches[title].load_piece(randf_range(0.5,0.91),speed)
	if stage>0:
		_progress[title].show()
		_progress[title].scale = Vector3.ONE*(0.65+0.17*making[title].good)

func _stroke(good: bool, title: String) -> void:
	var r: Dictionary = making[title]
	r.n += 1
	r.good += int(good)
	_say(title,["稳，就这么来","这一下漂亮","对喽"][r.n%3] if good else CRAFTS[title][3],2.5)
	if r.n<STROKES: _next(title)
	else: _finish(title,r.good)

func _finish(title: String, good: int) -> void:
	var style: int = making[title].get("style",0)
	making.erase(title)
	_progress[title].hide()
	_stage_sign[title].text = "成品：%d/3 道到位"%good
	var price := roundi(CRAFTS[title][1]*[0.35,0.6,0.8,1.0][good])
	var how: String = ["这个……头一回都这样","有点样子了，卖得便宜些","不错，差一口气","做得真好，摆我这儿都行"][good]
	var end := [false]
	var keep := func() -> void:
		if end[0]: return
		end[0] = true
		if title=="奶豆腐" and player.life.data.food<8:
			player.life.data.food += 2
			hud.say("奶豆腐包好揣进了包里，够吃两顿")
			return
		var c: Dictionary = player.life.data.get_or_add("trade",{}).get_or_add("crafts",{})
		var prior: int = int(c.get(title,0))
		c[title] = mini(prior+1,999)
		if prior<6:
			var patterns: Dictionary = player.life.data.get_or_add("trade",{}).get_or_add("craft_patterns",{})
			var row: Array = patterns.get_or_add(title,[])
			while row.size()<prior: row.append(0)
			if row.size()==prior: row.append(style)
		_show()
		hud.say("%s摆上了进门那个架子，写着你的名字"%title)
	hud.asks.ask(CRAFTS[title][5],"%s。自己留着，还是卖给我？"%how,["自己留着","卖了，¥%d"%price],func(i: int) -> void:
		if i==0: keep.call()
		else:
			end[0] = true
			player.life.data.cash += price
			_say(title,"拿好，¥%d"%price),func() -> bool:
		var here := _near(title)
		if not here: keep.call_deferred()   # 没回话就走了，替你收在架子上
		return here)

func _show() -> void:
	var styles: Dictionary = player.life.data.get("trade",{}).get("craft_patterns",{})
	for title in _shelf:
		var row: Array = styles.get(title,[])
		for k in _shelf[title].size():
			_shelf[title][k].visible = k<kept(title)
			if _shelf[title][k].visible: _shelf[title][k].mesh = _ware(title,int(row[k]) if k<row.size() else 0)

# ───────── 每一步 ─────────
func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	if not world.in_city or Vector2(here.x,here.z).length()>90:
		if masters:
			for a in masters: a.queue_free()
			masters.clear()
		return
	if masters.is_empty():
		if not Guests.ready(): return
		for title in CRAFTS:   # 站在案子里头，面朝街
			var a := Guests.make(CRAFTS[title][4],self)
			a.position = Vector3(benches[title].position.x,F,-4.55)
			a.set_meta("title",title)
			masters.append(a)
	for m: Node3D in benches.values(): m.run(dt)
	_t += dt
	for l in _lamps: l.visible = open_now()
	for i in masters.size():
		var a: Node3D = masters[i]
		a.visible = open_now()
		if not a.visible: continue
		a.pose(PI,0,0,false,false)
		a.head.rotation.x = -0.3
		a.reach(0,Vector3(-0.12,1.02,-0.4))
		a.reach(1,Vector3(0.12+0.03*sin(_t*3+i),1.04+0.05*absf(sin(_t*2.4+i)),-0.42))
