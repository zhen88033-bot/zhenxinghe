extends Node3D
## 平面图以北墙中点为原点，向南是入户门。地块取自市区路网和现有楼体之间的空地。
const Story := preload("res://脚本/人生档案.gd")
const LOTS := {
	"进城务工":["孔家营·出租小屋", -5215,2286, 6.8,5.5,"b17752"],
	"单亲":["公主府·南窗小居", -512,-1501, 7.2,6.0,"bd8382"],
	"下岗再就业":["乌兰夫纪念馆·老厂家属房", -2354,682, 7.8,6.2,"77918a"],
	"留守":["帅家营·爷奶老屋",3431,7353, 9.0,6.4,"af5141"],
	"工薪双职工":["呼钢南路·职工新村",-4331,1693, 8.6,6.6,"547c95"],
	"个体户":["西龙王庙·前店后家",-2921,1244, 9.4,7.2,"bc7136"],
	"体制内":["人民会堂·单位家属院",684,-65, 9.6,7.2,"537568"],
	"专业技术":["东影路·书香里",3513,-908, 10.4,7.6,"52618b"],
	"老板":["大剧院·花园独栋",5799,-1792, 13.6,9.6,"825568"]
}
# 每个街区另留一块更远离站口的地，给偏爱清静、需要更多空间的家庭。
const SIDE := {
	"进城务工":Vector2(-5005,2276),"单亲":Vector2(-282,-1371),"下岗再就业":Vector2(-2044,392),
	"留守":Vector2(3621,7303),"工薪双职工":Vector2(-3981,1713),"个体户":Vector2(-2901,1444),
	"体制内":Vector2(1054,-205),"专业技术":Vector2(3563,-728),"老板":Vector2(6019,-1732)
}
const TRAITS := ["爱花草","好客","爱读书","爱整洁"]
const CREAM := Color("f9edd7")
const INK := Color("323942")
const BRASS := Color("d5ab64")
var plan: Dictionary
var entry := Marker3D.new()
var bed := Marker3D.new()
var art := Shaper.new()
var wood: Color
var fabric: Color

# 使用独立随机序列，让老档也能得到稳定的性格，不改变人生事件的抽签顺序。
static func describe(st: Dictionary) -> Dictionary:
	var kind := Story.family_of(st)
	var lot: Array = LOTS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = st.seed
	var traits := [rng.randi_range(0,3),rng.randi_range(0,3)]
	var jobs := [st.fjob,st.mjob]
	# 游戏内估算月收入。单亲只算共同生活的一方，留守家庭计入在外务工的收入。
	var pay := 0
	var commute := false
	for i in 2:
		if kind == "单亲" and st.get("away",[false,false])[i]: continue
		var base: int = [2300,4200,8500][st.wealth]
		var job: String = jobs[i]
		if job == "在家照顾你": continue
		if job in ["工程师","医生","律师","程序员","大学老师"]: base += 2200
		elif job in ["建材公司老板","开连锁饭店的","做煤炭生意的","开车行的"]: base += 9500
		elif job.contains("师") or job.contains("司机") or job in ["会计","电工","护士"]: base += 800
		elif job.contains("店") or job.contains("摊"): base += 400
		commute = commute or job in ["公交司机","外卖骑手","护士","商场导购","开早点摊的"]
		pay += base
	var extra := clampf((pay-4500)/5000.0,0,3)
	var w := snappedf(lot[3]+extra,.1)
	var d := snappedf(lot[4]+extra*.6,.1)
	var quiet := (0 in traits or 2 in traits) and (not commute or pay>=10000)
	var plot: Vector2 = SIDE[kind] if quiet else Vector2(lot[1],lot[2])
	var site := Vector3(plot.x,.09,plot.y)
	return {"kind":kind,"address":lot[0]+("东巷" if quiet else "站前"),"site":site,"pay":pay,"traits":traits,"jobs":jobs,
		"w":w,"d":d,"area":roundi(w*d),"level":st.wealth,"color":Color(lot[5])}

func contains(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x)<plan.w*.5 and q.z>0 and q.z<plan.d and absf(q.y)<2.95

func _light(x: float,z: float,c: Color) -> void:
	art.tube(Vector3(x,2.82,z),Vector3(x,2.92,z),.32,.32,24,Shaper.GLOW,c,true)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x,2.54,z)
	lamp.light_color = c
	lamp.omni_range = 5.8
	lamp.light_energy = 1.65
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 35
	add_child(lamp)

func _sign(words: String,p: Vector3,size_m: float) -> void:
	var sign := Label3D.new()
	sign.font = preload("res://资源/字体.tres")
	sign.text = words
	sign.position = p
	sign.font_size = 56
	sign.pixel_size = size_m/56
	sign.outline_size = 5
	sign.visibility_range_end = 38
	add_child(sign)

func build(info: Dictionary) -> void:
	plan = info
	name = "出生的家"
	var r: float = plan.w*.5
	var d: float = plan.d
	position = plan.site - Vector3(0,0,d*.5)
	wood = [Color("996847"),Color("b58355"),Color("674033")][plan.level]
	fabric = plan.color.lerp([Color("759e76"),Color("ce753f"),Color("506697"),Color("a1a9ad")][plan.traits[0]],.32)
	var wall := CREAM.lerp(plan.color,.12)
	art.solid_box(-r,-.16,0,r,0,d,Shaper.PLANK if plan.level<2 else Shaper.FLOOR_TILE,wood.lightened(.39))
	art.solid_box(-r-.24,2.95,-.24,r+.24,3.15,d+.24,Shaper.PLASTER,CREAM)
	art.wall_z(0,d,-r,.18,0,3,[],Shaper.PLASTER,wall)
	art.wall_z(0,d,r,.18,0,3,[],Shaper.PLASTER,wall)
	art.wall_x(-r,r,0,.18,0,3,[[-1.35,1.35,1,2.53]],Shaper.PLASTER,wall)
	art.window_s(-1.35,1.35,1,2.53,0,wood)
	for side in [-1,1]:
		for i in 9:
			var x: float = side*(1.02+i*.055)
			art.tube(Vector3(x,.9,.19),Vector3(x,2.65,.19),.057,.04,8,Shaper.CLOTH,fabric.lightened(.18 if i%2 else .08))
		art.box(side*r-.1,.02,0,side*r+.1,.13,d,Shaper.WOOD,wood)
	art.wall_x(-r,r,d,.18,0,3,[[-r+.5,-r+2.3,1,2.4],[-.72,.72,0,2.26],[r-2.3,r-.5,1,2.4]],Shaper.BRICK,wall)
	for x in [-r+.5,r-2.3]: art.window_s(x,x+1.8,1,2.4,d,wood)
	art.box(-1.6,2.32,d+.1,1.6,2.76,d+.16,Shaper.WOOD,wood)
	_sign(plan.address,Vector3(0,2.54,d+.18),.21)
	var leaf := Shaper.new()
	leaf.leaf_plank(1.44,2.25,wood)
	var door := leaf.build_door("家门",1.44,2.25,-100)
	door.position = Vector3(-.72,0,d)
	add_child(door)
	entry.name = "回家落点"
	entry.position = Vector3(0,.06,4.32)
	add_child(entry)
	_light(0,2.2,Color("ffe5bc"))
	if d>7: _light(0,d-2,CREAM)
	_bedroom(r,d,wall)
	_lounge(r,d)
	_kitchen(r,d,wall)
	_special(r,d)
	add_child(art.build("居室"))
	art = null

func _bedroom(r: float,d: float,wall: Color) -> void:
	var x := -r+1.1
	var kang: bool = plan.kind=="留守"
	bed.name = "床头"
	bed.position = Vector3(x,.48,.4)
	add_child(bed)
	art.solid_box(x-.93,0,.12,x+.93,.38,2.37,Shaper.BRICK if kang else Shaper.WOOD,wood)
	art.box(x-.9,.38,.18,x+.9,.48,2.34,Shaper.CLOTH,CREAM)
	art.box(x-.92,.48,.87,x+.92,.56,2.36,Shaper.QUILT,plan.color)
	for u in [-.45,.45]: art.ell(Vector3(x+u,.54,.55),Vector3(.4,.1,.24),16,8,Shaper.CLOTH,CREAM)
	if r>=4.3 and plan.kind!="下岗再就业":
		art.wall_z(0,3.65,-r+2.72,.11,0,2.95,[[2.1,3.55,0,2.22]],Shaper.PLASTER,wall)
		art.wall_x(-r,-r+2.72,3.65,.11,0,2.95,[],Shaper.PLASTER,wall)
		_light(x,1.7,CREAM)
	# 摇篮、木栏、软垫
	var z := d-.55
	art.solid_box(-r+.35,.08,z-.4,-r+1.77,.42,z+.4,Shaper.WOOD,wood)
	art.box(-r+.39,.42,z-.36,-r+1.73,.51,z+.36,Shaper.QUILT,CREAM)
	for side in [-.38,.38]:
		art.box(-r+.35,.8,z+side-.03,-r+1.77,.86,z+side+.03,Shaper.WOOD,wood)
		for i in 12:
			var u := -r+.38+i*.123
			art.box(u-.02,.4,z+side-.02,u+.02,.81,z+side+.02,Shaper.WOOD,wood)

func _lounge(r: float,d: float) -> void:
	if r>5.65:
		# 客厅两侧布置矮柜和挂画，给中间的爬行区留出通道。
		for side in [-1,1]:
			var x: float = side*minf(3.25,(r-1.12)*.5)
			art.solid_box(x-.61,0,.15,x+.61,.64,.61,Shaper.PLANK,wood)
			for i in 3:
				art.box(x-.56+i*.38,.08,.61,x-.20+i*.38,.59,.63,Shaper.PAINT,wood.lightened(.12))
				art.box(x-.44+i*.38,.45,.63,x-.32+i*.38,.48,.65,Shaper.METAL,BRASS)
			art.box(x-.64,1.14,.11,x+.64,2.36,.15,Shaper.WOOD,wood)
			art.box(x-.58,1.2,.15,x+.58,2.3,.16,Shaper.PLAIN,CREAM)
			art.ell(Vector3(x+.26,2.02,.17),Vector3(.15,.15,.01),24,10,Shaper.PLAIN,BRASS)
			for i in 3:
				var u := x-.33+i*.32
				art.ell(Vector3(u,1.52,.18+i*.02),Vector3(.21,.3-i*.06,.01),16,8,Shaper.PLAIN,fabric.lightened(i*.19))
	art.solid_box(-1.18,0,.26,1.18,.38,1.09,Shaper.CLOTH,fabric.darkened(.2))
	for i in 3:
		var x := (i-1)*.76
		art.box(x-.37,.38,.34,x+.37,.48,1.1,Shaper.CLOTH,fabric)
		art.box(x-.37,.47,.27,x+.37,.94,.5,Shaper.CLOTH,fabric.lightened(.1))
	for x in [-.97,.97]: art.ell(Vector3(x,.65,.68),Vector3(.18,.2,.13),12,6,Shaper.CLOTH,BRASS)
	art.box(-1.32,.004,1.33,1.32,.012,3.84,Shaper.WOOL,plan.color)
	for z in [1.41,1.51,3.65,3.75]: art.box(-1.31,.012,z,1.31,.016,z+.035,Shaper.CLOTH,CREAM)
	for i in 2:
		var side := -1 if i==0 else 1
		art.at(side*1.37,0,d-1.13,side*-PI/2)
		art.solid_box(-.63,0,-.24,.63,.75,.24,Shaper.WOOD,wood)
		_job(plan.jobs[i])
		if plan.kind=="专业技术":
			art.box(-.55,.75,-.18,-.29,1.24,.12,Shaper.METAL,INK)
		art.pop()
		art.at(side*1.36,0,.68)
		_personal(plan.traits[i])
		art.pop()

func _personal(style: int) -> void:
	match style:
		0:
			art.tube(Vector3.ZERO,Vector3.UP*.35,.1,.16,14,Shaper.CERAMIC,Color("b85937"),true)
			for i in 9: art.leaf(Vector3(0,.34,0),Vector3(cos(i*2.4)*.24,.45,sin(i*2.4)*.24),.48,.1,Color("558443"),0)
		1:
			art.tube(Vector3.ZERO,Vector3.UP*.48,.14,.19,16,Shaper.WOOD,wood,true)
			for x in [-.08,.08]: art.tube(Vector3(x,.48,0),Vector3(x,.57,0),.04,.05,12,Shaper.CERAMIC,CREAM,true)
		2:
			for i in 8: art.box(-.14,i*.05,-.1,.14,i*.05+.047,.1,Shaper.PLAIN,BRASS if i%2 else INK)
		3:
			for i in 3:
				art.box(-.14,i*.21,-.17,.14,i*.21+.2,.17,Shaper.PAINT,CREAM)
				art.box(-.04,i*.21+.09,.17,.04,i*.21+.11,.18,Shaper.METAL,INK)

func _job(job: String) -> void:
	if job.contains("医") or job.contains("护"):
		art.box(-.23,.75,-.16,.23,1.06,.16,Shaper.PAINT,CREAM)
		art.box(-.03,.82,.16,.03,1,.17,Shaper.PLAIN,Color.RED)
		art.box(-.09,.88,.16,.09,.94,.17,Shaper.PLAIN,Color.RED)
	elif job.contains("师") or job in ["会计","程序员","律师","公务员","银行职员","自家公司的会计"]:
		art.box(-.25,.75,-.19,.25,1.1,-.15,Shaper.METAL,INK)
		art.box(-.23,.79,-.15,.23,1.08,-.14,Shaper.SCREEN,Color("71acbb"))
		art.box(-.25,.75,-.15,.25,.78,.14,Shaper.METAL,INK)
	else:
		art.box(-.33,.75,-.16,.33,1.02,.16,Shaper.METAL,Color("ad4b30") if job.contains("工") or job.contains("车") else BRASS)
		art.box(-.34,.95,-.165,.34,.98,.165,Shaper.METAL,INK)
		art.box(-.12,1.02,-.04,.12,1.08,.04,Shaper.METAL,INK)

func _kitchen(r: float,d: float,wall: Color) -> void:
	art.solid_box(r-.8,0,.12,r-.1,.85,2.82,Shaper.PAINT,wood)
	art.box(r-.85,.85,.1,r-.1,.91,2.85,Shaper.QUARTZ,CREAM)
	for z in [.53,1.35,2.24]:
		art.box(r-.82,.09,z-.39,r-.8,.78,z+.39,Shaper.PLANK,wood.lightened(.14))
		art.box(r-.85,.64,z-.12,r-.82,.68,z+.12,Shaper.METAL,BRASS)
	art.box(r-.77,.91,1.9,r-.18,.93,2.72,Shaper.METAL,INK)
	for z in [2.11,2.51]: art.tube(Vector3(r-.47,.93,z),Vector3(r-.47,.96,z),.16,.16,18,Shaper.METAL,Color.GRAY,true)
	art.box(r-.72,.91,.25,r-.23,.93,.99,Shaper.METAL,Color.GRAY)
	art.path([Vector3(r-.21,.91,.55),Vector3(r-.21,1.23,.55),Vector3(r-.43,1.23,.55),Vector3(r-.43,1.15,.55)],.022,8,Shaper.CHROME,CREAM)
	if r>4.65:
		art.wall_z(0,2.88,r-2.6,.12,0,2.95,[[1.25,2.68,0,2.3]],Shaper.PLASTER,wall)
		_light(r-1.3,1.4,CREAM)
	# 南侧盥洗间
	var x := r-1.48
	art.wall_z(d-1.86,d,x,.1,0,2.95,[],Shaper.WALL_TILE,CREAM)
	art.wall_x(x,r,d-1.86,.1,0,2.95,[[x+.12,r-.16,0,2.2]],Shaper.WALL_TILE,CREAM)
	art.solid_box(x+.17,0,d-.65,r-.16,.8,d-.14,Shaper.CERAMIC,CREAM)
	art.ell(Vector3(r-.78,.8,d-.41),Vector3(.38,.09,.21),18,6,Shaper.CERAMIC,Color("91b8c5"))

func _special(r: float,d: float) -> void:
	match plan.kind:
		"进城务工":
			for i in 2:
				art.solid_box(-r+.12,0,2.6+i*.48,-r+.83,.68,3.02+i*.48,Shaper.CLOTH,INK if i else fabric)
				art.box(-r+.36,.68,2.8+i*.48,-r+.59,.76,2.85+i*.48,Shaper.METAL,BRASS)
		"单亲":
			art.box(-r+.1,1.12,2.6,-r+.15,2.1,4.1,Shaper.WOOD,wood)
			for i in 3:
				art.box(-r+.15,1.23,2.67+i*.46,-r+.17,2,3.06+i*.46,Shaper.CLOTH,[BRASS,fabric,CREAM][i])
			art.ell(Vector3(-r+.62,.27,3.5),Vector3(.45,.27,.45),16,8,Shaper.CLOTH,fabric)
		"留守":
			art.gable(-r-.3,r+.3,d+.35,3.18,d*.5,4.4,-.35,3.18,Color("595552"))
			art.couplets(-.72,.72,d+.11,2.26)
			art.solid_box(-r+.2,0,3.85,-r+1,.86,4.65,Shaper.METAL,INK)
			art.tube(Vector3(-r+.5,.86,4.35),Vector3(-r+.5,3.4,4.35),.09,.09,12,Shaper.METAL,INK)
		"下岗再就业":
			art.solid_box(-r+.12,0,2.82,-r+.85,.75,4.25,Shaper.WOOD,wood)
			for i in 3: art.tube(Vector3(-r+.5,.75+i*.15,3.55),Vector3(-r+.5,.89+i*.15,3.55),.32,.32,24,Shaper.WOOD,BRASS,true)
		"工薪双职工":
			art.solid_box(-r+.12,0,3.86,-r+.68,1.95,d-1.21,Shaper.PLANK,wood)
			for i in 2: art.box(-r+.68,.84,4.45+i*.2,-r+.72,1.12,4.48+i*.2,Shaper.METAL,BRASS)
		"个体户":
			art.solid_box(1.14,0,d-2.7,r-1.65,.98,d-2.08,Shaper.WOOD,wood)
			for i in 6:
				var x := 1.31+i*.30
				art.tube(Vector3(x,.98,d-2.36),Vector3(x,1.25,d-2.36),.11,.11,12,Shaper.CERAMIC,BRASS if i%2 else fabric,true)
			for i in 14: art.box(-2.8+i*.4,2.8,d, -2.4+i*.4,2.93,d+1.4,Shaper.CLOTH,CREAM if i%2 else fabric)
		"专业技术","体制内":
			var n := 2 if plan.kind=="专业技术" else 1
			for j in n:
				var x := (-r+.35) if j==0 else (r-.35)
				art.solid_box(x-.24,0,3.81,x+.24,2.21,5.65,Shaper.WOOD,wood)
				for i in 5:
					for k in 16:
						var z := 3.86+k*.108
						art.box(x-.27,.08+i*.43,z,x+.27,.38+i*.43+(k%3)*.034,z+.097,Shaper.PLAIN,[INK,fabric,BRASS,CREAM][k%4])
		"老板":
			art.col(-r+1,0,5,-r+3.6,.78,6.25)
			art.box(-r+1,.7,5,-r+3.6,.78,6.25,Shaper.QUARTZ,CREAM)
			for x in [-r+1.2,-r+3.4]:
				for z in [5.2,6.05]: art.box(x-.06,0,z-.06,x+.06,.7,z+.06,Shaper.WOOD,wood)
			for side in [-1,1]:
				art.at(side*2.45,0,2.58,-side*PI/2)
				art.solid_box(-1.08,0,-.52,1.08,.4,.5,Shaper.CLOTH,fabric)
				art.box(-1.08,.4,-.52,1.08,.94,-.26,Shaper.CLOTH,fabric)
				for u in [-.95,.95]: art.box(u-.12,.4,-.26,u+.12,.68,.5,Shaper.CLOTH,fabric.lightened(.12))
				art.pop()
			art.solid_box(r-1.3,0,4,r-.4,.57,7.4,Shaper.WOOD,wood)
			art.box(r-.52,.57,4.34,r-.43,2.15,7,Shaper.METAL,INK)
			art.box(r-.54,.61,4.38,r-.52,2.11,6.96,Shaper.GLOSS,Color("172832"))
			for i in 8:
				var x := -r+1.38+(i%4)*.6
				var z := 5.28+int(i/4)*.67
				art.tube(Vector3(x,.78,z),Vector3(x,.81,z),.15,.18,16,Shaper.GLOSS,CREAM,true)
			for i in 3:
				for z in [4.55,6.7]:
					var x := -r+1.48+i*.8
					art.solid_box(x-.27,0,z-.26,x+.27,.49,z+.26,Shaper.CLOTH,fabric)
					var back: float = z+signf(z-5.6)*.22
					art.box(x-.27,.49,back-.04,x+.27,1.06,back+.04,Shaper.CLOTH,fabric)
			for i in 8:
				var p := Vector3(cos(i*PI/4)*.67,2.38,4.5+sin(i*PI/4)*.67)
				art.tube(Vector3(0,2.95,4.5),p,.014,.014,8,Shaper.METAL,BRASS)
				art.ell(p,Vector3.ONE*.12,12,6,Shaper.GLOW,CREAM)
			for i in 5: art.bush(-r+1+i*1.12,d+1.2,.52,.85,36,Color("53865b"))

func delivery() -> Marker3D:
	name = "附属医院产房"
	position = Vector3(-973,.12,150)
	var mint := Color("8ecac5")
	art.solid_box(-4,-.14,-3,4,0,4,Shaper.FLOOR_TILE,Color("d0e6e5"))
	art.box(-4,2.95,-3,4,3.1,4,Shaper.PLASTER,CREAM)
	for i in 4:
		art.at(0,0,.5,i*PI/2)
		art.box(-4,0,-3.6,4,3,-3.5,Shaper.PAINT,CREAM)
		art.box(-4,0,-3.5,4,1.25,-3.46,Shaper.PAINT,mint)
		art.pop()
	art.box(-1.9,1.84,-2.95,1.9,2.52,-2.91,Shaper.PAINT,Color("21666e"))
	_sign("附属医院   ·   产房",Vector3(0,2.16,-2.89),.31)
	for x in [-2.68,2.68]:
		for i in 24:
			art.tube(Vector3(x,.25,-2.66+i*.15),Vector3(x,2.8,-2.66+i*.15),.1,.1,10,Shaper.CLOTH,mint.lightened(.25 if i%2 else .1))
	for x in [-.59,.59]:
		for z in [-2.35,-.09]:
			art.box(x-.04,.09,z-.04,x+.04,.32,z+.04,Shaper.METAL,INK)
			art.tube(Vector3(x-.04,.08,z),Vector3(x+.04,.08,z),.08,.08,16,Shaper.METAL,INK,true)
	art.box(-.75,.28,-2.55,.75,.68,.12,Shaper.METAL,mint)
	art.box(-.78,.68,-2.59,.78,.83,.14,Shaper.CLOTH,Color.WHITE)
	art.ell(Vector3(0,.9,-2.14),Vector3(.58,.14,.32),18,8,Shaper.CLOTH,CREAM)
	art.box(-.77,.83,-1.72,.77,.97,.13,Shaper.QUILT,Color("9dbada"))
	for x in [-.8,.8]:
		art.path([Vector3(x,.56,-1.65),Vector3(x,1.12,-1.65),Vector3(x,1.12,-.15),Vector3(x,.56,-.15)],.035,10,Shaper.CHROME,CREAM)
	art.tube(Vector3(1.63,0,-1.5),Vector3(1.63,2.42,-1.5),.024,.024,10,Shaper.METAL,INK)
	art.box(1.49,1.88,-1.59,1.76,2.32,-1.42,Shaper.GLOSS,Color("e5fbfa"))
	art.box(-2.2,0,-1.72,-1.16,.96,-.99,Shaper.PAINT,mint)
	art.box(-2.15,.96,-1.61,-1.21,1.68,-1.15,Shaper.PAINT,CREAM)
	art.box(-2.09,1.03,-1.15,-1.27,1.61,-1.14,Shaper.PLAIN,INK)
	var wave := []
	for i in 25: wave.append(Vector3(-2.06+i*.031,1.28+[0.,0.,.05,-.09,.24,-.04,0.,0.][i%8],-1.13))
	art.path(wave,.013,6,Shaper.GLOW,Color("5bff91"))
	_light(0,0,Color("effaff"))
	add_child(art.build("病床与监护仪"))
	entry.position = Vector3(0,1.23,2.3)
	add_child(entry)
	return entry
