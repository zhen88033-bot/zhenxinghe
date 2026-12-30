extends RefCounted
## 原店净深 7.9 米。横向跟店宽缩放，卡座随街面翻转，后场固定左收银右出餐。
const MID := -2.55
const DIV := -5.14
const SEATS := [[false,-.94,.72,.48,0,.72,.8],[false,.94,.72,.48,0,.72,.8],
	[true,-.94,.72,.48,0,.72,.8],[true,.94,.72,.48,0,.72,.8]]

static func stations(b:Dictionary, pts:Dictionary) -> void:
	var f:float=(b.w-.08)/4.2
	pts.boss=Vector3(-1.74*f,1.07,-4.91)
	pts.lock=Vector3(-.82*f,1.07,-4.91)
	pts.cash=Vector3(-1.24*f,1.07,-4.87)
	pts.pick=Vector3(-1.26*f,1.02,-6.13)
	pts.wash=Vector3(1.56*f,1.01,-6.43)
	pts.prep=Vector3(-.52*f,1.0,-7.46)
	pts.cook=Vector3(.33*f,1.09,-7.46)
	pts.pass_at=Vector3(1.14*f,1.08,DIV)
	var side:=1 if b.variant==0 else -1
	pts.serve=Vector3(.96*f*side,.92,MID+.28)
	pts.clean=pts.serve

static func blocks(art,goods:StaticBody3D,f:float) -> void:
	for k in [-1,1]:
		art.block(goods,k*1.27*f,0,MID,1.14*f,.91,1.24)
		for side in [-1,1]: art.block(goods,k*1.27*f,0,MID+side*.91,.43*f,.59,.43)
		art.block(goods,k*1.32*f,0,DIV,1.4*f,1.07,.66)
		art.block(goods,k*1.32*f,2.06,DIV,1.4*f,.94,.14)
	art.block(goods,-1.32*f,1.07,DIV,1.4*f,1,.14)
	art.block(goods,-1.69*f,0,-6.16,.62*f,2,1.1)
	art.block(goods,0,0,-7.53,4*f,1.02,.74)
	art.block(goods,1.7*f,0,-6.43,.6*f,1,.98)

static func lights(root:Node3D) -> void:
	for rear in [false,true]:
		var light:=OmniLight3D.new()
		root.add_child(light)
		light.position=Vector3(0,2.36,-6.36 if rear else MID)
		light.light_color=Color("fff7ea" if rear else "ffdda8")
		light.omni_range=2.85
		light.omni_attenuation=.7
		light.light_energy=1.32 if rear else 1.08
		light.light_cull_mask=1|(1<<11)
		light.light_specular=.18

static func draw(a,snack:bool) -> void:
	var steel:=Color("a8bbc2")
	var tile:=Color("d3e2dd")
	var jade:=Color("943f2e" if snack else "225249")
	var oak:=Color("995737")
	var ink:=Color("252e31")
	for k in [-1,1]:
		a.s.at(k*1.99,0,MID,-k*PI/2)
		a.s.at(0,.0,.72)
		a.table(false)
		a.s.pop()
		a.framed("菜%d"%((0 if k<0 else 1) if snack else (2 if k<0 else 3)),0,1.38,1.28,.81,oak)
		a.s.pop()
		a.box(k*1.32,0,DIV,1.4,.91,.58,jade)
		a.box(k*1.32,.91,DIV,1.44,.05,.68,oak,Shaper.WOOD)
		a.box(k*1.32,1.95,DIV,1.4,.95,.14,jade)
		a.box(k*.64,0,DIV,.07,2.9,.17,oak,Shaper.WOOD)
		for i in 12: a.box(k*(.7+i*.11),.06,DIV+.30,.03,.81,.03,oak,Shaper.WOOD)
		a.box(k*1.32,1.95,DIV+.08,1.4,.055,.05,oak,Shaper.WOOD)
		a.lamp(k*1.32,1.93,DIV,.93,.085)
	a.box(0,2.23,DIV,1.26,.67,.14,jade)
	a.box(-1.32,.96,DIV,1.36,1.0,.14,jade)
	a.box(0,2.23,DIV+.08,1.25,.055,.055,oak,Shaper.WOOD)
	if snack:a.label("牌5",-1.32,1.56,DIV+.075,1.24,.32,a.SHINE)
	a.box(0,0,-6.68,4,.012,2.42,Color("697e80"),Shaper.WALL_TILE)
	a.box(0,0,-7.87,4,2.88,.04,tile,Shaper.WALL_TILE)
	a.box(0,0,-7.53,4,.82,.66,steel,Shaper.METAL)
	a.box(0,.82,-7.53,4,.04,.73,tile,Shaper.METAL)
	for i in 6:
		var x:float=(i-2.5)*.64
		a.box(x,.12,-7.19,.62,.66,.02,Color("81959a"),Shaper.METAL)
		a.box(x,.67,-7.16,.28,.03,.035,ink)
	# 冷藏、切配、炒灶、洗菜池
	a.box(-1.69,0,-6.16,.62,1.86,1.1,steel,Shaper.METAL)
	for i in 2:
		a.box(-1.37,.08+i*.89,-6.16,.04,.86,1.05,tile,Shaper.METAL)
		a.box(-1.32,.34+i*.89,-5.82,.05,.37,.04,ink)
	a.box(-.52,.86,-7.48,.78,.035,.46,Color("d69e64"),Shaper.WOOD)
	a.box(-.58,.9,-7.65,.26,.012,.08,steel,Shaper.METAL)
	a.box(-.78,.9,-7.65,.15,.023,.04,ink)
	a.box(1.7,0,-6.43,.6,.87,.98,steel,Shaper.METAL)
	a.box(1.7,.87,-6.43,.48,.015,.82,ink)
	a.box(1.7,.886,-6.43,.43,.01,.76,Color("668f99"),Shaper.GLOSS)
	a.s.path([Vector3(1.93,.87,-6.47),Vector3(1.93,1.22,-6.47),Vector3(1.73,1.22,-6.47),Vector3(1.73,1.14,-6.47)],.018,8,Shaper.METAL,steel)
	# 小吃店左灶留给工单的铁锅或蒸笼，右两灶常设汤桶和笼屉。
	var burners:=[.33,.91,1.49] if snack else [.33,1.22]
	for x in burners:
		a.tube(x,.86,-7.5,.23,.05,ink)
		a.tube(x,.63,-7.14,.04,.04,ink)
		if snack:continue
		a.s.lathe(Vector3(x,.91,-7.5),[[0,0],[.14,.025],[.25,.15],[.24,.16],[.14,.04],[0,.02]],24,Shaper.METAL,ink)
		a.rod(Vector3(x,.99,-7.31),Vector3(x,1.1,-7.06),.02,oak)
	if snack:a.kitchen_pots(burners[1],burners[2])
	a.box(.78,1.94,-7.49,1.96,.32,.81,steel,Shaper.METAL)
	a.box(.78,2.26,-7.62,.62,.64,.44,steel,Shaper.METAL)
	for i in 16: a.box(.78+(i-7.5)*.11,1.93,-7.49,.06,.025,.6,ink)
	a.lamp(.78,1.91,-7.17,1.72,.06)
	a.lamp(0,2.84,-6.27,1.57,.44)
	a.box(-1,1.54,-7.69,1.52,.04,.32,steel,Shaper.METAL)
	for i in 5:
		for j in 3:
			a.s.lathe(Vector3(-1.59+i*.29,1.58+j*.04,-7.69),[[.05,0],[.11,.07],[.1,.07],[0,.01]],14,Shaper.GLOSS,tile)
