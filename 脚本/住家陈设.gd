extends Node3D
## 所有尺寸按米。陈设在宿主的局部坐标里登记，近景按房间逐帧合批。
const S := preload("res://工具/造型.gd")
const Shapes := preload("res://工具/家居造型.gd")
const Fine := preload("res://工具/家居精模.gd")
const IVORY := Color("f9eed9")
const DARK := Color("303946")
const GOLD := Color("ce9643")
const RED := Color("bc5040")
const JADE := Color("458882")
var home
var wood: Color
var cloth: Color
var bath: Vector3
var bath_width: float
var stove: float
var worktop: Transform3D
var inventory := {}
var bounds := {}
var pending := {}
var supports := {}
var rng := RandomNumberGenerator.new()
var room: String
var stage := -1
var childhood: MeshInstance3D
var winter: MeshInstance3D
var summer: MeshInstance3D
var h: float
var d: float
var a: Shaper
var plan: Dictionary
var shelf_id := 0
var finished := false
var jobs: Array[Callable] = []

func setup(host) -> void:
	home = host
	name = "住家陈设"
	wood = home.wood
	cloth = home.fabric
	plan = home.plan
	rng.seed = int(plan.seed) * 7187 + 31
	a = home.art

func layout(half: float, depth: float) -> void:
	h = half
	d = depth
	# 铺寻路格之前只预留落地物件，网格在接下来几帧按房间建。
	a.at(-h+.285,0,1.2)
	a.col(-.207,.35,-.211,.207,.45,.211)
	a.pop()
	var length := minf(.49,h-1.29)
	a.at(.81-h,0,d-.056,PI)
	a.col(-length/2,0,0,length/2,.5,.29)
	a.pop()
	if plan.right == 1:
		var end: float = home._bay_x(1).y
		a.col(end-.39,0,2.43,end-.09,.35,2.73)
	if bath_width>2:
		a.at(bath.x+1.15,0,bath.z-.39)
		a.col(-.3,0,-.3,.3,.86,.3)
		a.pop()
	if plan.right>1 and _bookish():
		a.at(home._bay_x(2).y-.66,0,d-1.72,-PI/2)
		a.col(-.46,0,-.39,.46,.86,.4)
		a.pop()
	a = null
	jobs.append(_bedroom.bind(home._bay_x(-1)))
	jobs.append(_living)
	jobs.append(_kitchen)
	jobs.append(_bathroom)
	jobs.append(_hall)
	if plan.left>1: jobs.append(_child.bind(home._bay_x(-2)))
	if plan.right>1: jobs.append(_study.bind(home._bay_x(2)))
	if home.villa(): jobs.append(_upstairs)

func _bookish() -> bool:
	return 2 in plan.traits or plan.kind in ["体制内","专业技术"]

func _process(_dt: float) -> void:
	if not jobs.is_empty():
		jobs.pop_front().call()
		a = null
		return      # 一帧只做一件事
	if pending.is_empty():
		finished = true
		set_process(false)
		return
	var key = pending.keys()[0]
	var s: Shaper = supports[key]
	for item in pending[key]:
		s.push(item.pose)
		_model(s,item.kind,item.tint)
		s.pop()
	var group := s.build(key + "近景")
	group.visibility_range_end = 14
	group.visibility_range_end_margin = 1
	add_child(group)
	pending.erase(key)
	supports.erase(key)

## 大件：家里照着 art 当前的摆法登记，之后一帧搭一件，进门不卡。make 收到的 Shaper 已经摆好位置
func big(title: String, make: Callable) -> void:
	var pose: Transform3D = home.art.xf
	jobs.append(func() -> void:
		var s := S.quick()
		s.push(pose)
		make.call(s)
		s.pop()
		var mesh := s.build(title)
		mesh.visibility_range_end = 45
		add_child(mesh))

func _start(key: String) -> void:
	room = key
	inventory[key] = {}
	pending[key] = []
	supports[key] = S.quick()
	a = supports[key]

func _record(title: String, point: Vector3) -> void:
	inventory[room][title] = point

func _existing(rows: Array) -> void:
	for row in rows: _record(row[0], Vector3(row[1],row[2],row[3]))

func _pose(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw),Vector3(x,y,z))

# 托板按物件实际占宽分配空间，留出不等边距。坐标原点是托板靠墙一边的中点。
func _shelf(title: String, base: Transform3D, length: float, rows: Array, depth := .235, step := .32) -> void:
	_record(title, base.origin)
	var shelf: Shaper = supports[room]
	shelf.push(base)
	for i in rows.size():
		var y := step*i
		Shapes.soft_box(shelf,-length/2,y-.038,0,length/2,y,depth,.007,S.WOOD,wood)
		for side: float in [-1,1]:
			var x := side*(length/2-.066)
			shelf.box(x-.014,y-.137,0,x+.014,y-.035,.025,S.METAL,DARK)
			shelf.tube(Vector3(x,y-.135,.017),Vector3(x,y-.04,depth*.77),.009,.009,6,S.METAL,DARK)
		_row(base.translated_local(Vector3(0,y,depth*.52)),length,rows[i],depth)
	shelf.pop()

func _row(base: Transform3D, width: float, line: String, depth := .23) -> void:
	var names := line.split(" ",false)
	var gaps := []
	var total := 0.0
	for i in names.size():
		var w := rng.randf_range(.93,1.16)
		total += w
		gaps.append(w)
	var x := -width/2
	shelf_id += 1
	for i in names.size():
		var space: float = width*gaps[i]/total
		var parts := names[i].split("/")
		assert(space>0 and depth>0)
		var size := minf(minf(space*.82,depth*.8),.235)
		var pose := base * _pose(x+space/2,0,rng.randf_range(-.008,.008),rng.randf_range(-.115,.115))
		pose.basis = pose.basis.scaled(Vector3.ONE*size)
		_record(parts[0],pose.origin)
		var palette := [cloth,IVORY,RED,JADE,GOLD,Color("5e7897")]
		var tint: Color = palette[rng.randi_range(0,palette.size()-1)]
		pending[room].append({"pose":pose,"kind":parts[1],"tint":tint})
		bounds[room+parts[0]] = [shelf_id,pose*AABB(Vector3(-.5,0,-.5),Vector3(1,1.4,1)),base.origin.y]
		x += space

func _picture(title: String, pose: Transform3D, width: float, height: float, region: Rect2) -> void:
	_record(title,pose.origin)
	a.push(pose)
	a.box(-width/2,-height/2,0,width/2,height/2,.034,S.WOOD,wood.darkened(.12))
	a.box(-width/2+.024,-height/2+.024,.034,width/2-.024,height/2-.024,.038,S.PLAIN,IVORY)
	a.decal(Vector3(0,0,.04),width-.095,height-.095,region)
	a.pop()

# 在单位占地里建模，原点贴在支撑面。同样的东西只造一次
func _model(s: Shaper, k: String, c: Color) -> void:
	Shapes.stamp(s, "陈设%s" % [[k, c, wood]], Fine.model.bind(k, c, wood))

func _living() -> void:
	_start("客厅")
	_rug_stitches()
	_existing([["沙发",0,0,.6],["地毯",0,.01,2.4],["电视",-h+.25,.56,2.1],["电视柜",-h+.25,0,2.1],["挂钟",-h+.1,1.95,2.1],["窗帘",0,1.7,.1],["挂历",h-.065,1.55,d-1.55],["吸顶灯",0,2.55,2.2],["工作台",-h+.3,0,d-.62],["家务台",h-.3,0,d-.62],["左窗边陈设",.3-h,0,.62],["右窗边陈设",h-.3,0,.62],["灯开关",h-.095,1.24,3.64]])
	if plan.level: _record("抱枕",Vector3(-.97,.65,.68))
	var x := .87-h
	# 电视两边留出屏幕和抽屉，矮几放在沙发旁。
	_shelf("唱片架",_pose(.063-h,1.39,.79,PI/2),1.12,["唱片/书 收音机/收音机 家庭照/相 绿萝/盆","纪念盘/画 奖杯/杯 工艺茶壶/茶 小汽车/车"])
	_shelf("墙上置物架",_pose(.063-h,1.23,3.19,PI/2),.72,["药箱/药 针线盒/盒 纸巾/纸巾","电话/电话 号码簿/叠 花瓶/花"])
	_picture("山水画",_pose(.063-h,2.02,3.13,PI/2),.71,.48,S.AT.picture)
	_picture("福字",_pose(0,2.36,d-.03,PI),.39,.39,S.AT.fu)
	a.at(-h+.285,0,1.2)
	a.box(-.207,.35,-.211,.207,.4,.211,S.WOOD,wood)
	for dx in [-.18,.18]:
		for dz in [-.18,.18]:
			a.box(dx-.018,0,dz-.018,dx+.018,.35,dz+.018,S.WOOD,wood)
	Shapes.soft_box(a,-.22,.4,-.22,.22,.45,.22,.015,S.WOOD,wood.lightened(.12))
	a.pop()
	_record("边茶几",Vector3(-h+.285,0,1.2))
	_row(_pose(-h+.285,.45,1.2,PI/2),.42,"遥控器/遥控 茶杯/杯")
	# 门厅鞋架靠背墙，距离入户门扇留出余量。
	var left := h-.81
	var length := minf(.49,h-1.29)
	var rack := _pose(-left,0,d-.056,PI)
	a.push(rack)
	for y in [.065,.28,.5]: a.box(-length/2,y-.03,0,length/2,y,.29,S.WOOD,wood)
	for side in [-1,1]:
		var edge: float = side*(length/2-.017)
		a.box(edge-.017,0,0,edge+.017,.5,.29,S.VENEER,wood)
		for i in 2:
			a.push(Transform3D(Basis(Vector3.UP,side*.05),Vector3(side*.069,.065+i*.215,.144)))
			Fine.slipper(a,cloth if i else RED)
			a.pop()
	a.pop()
	_record("鞋架",rack.origin)
	_record("拖鞋",rack*Vector3(0,.065,.144))
	_record("布鞋",rack*Vector3(0,.28,.144))
	_row(rack.translated_local(Vector3(0,.5,.145)),length,"报纸/报 钥匙碗/碗")
	_shelf("门边搁板",_pose(left,1.42,d-.055,PI),length,["热水瓶/壶 茶叶罐/罐","零钱包/包 雨具袋/袋"])
	if plan.kind == "留守": _picture("电话簿",_pose(.063-h,1.91,2.66,PI/2),.23,.34,S.AT.calendar)
	_shelf("信件架",_pose(-left,1.78,d-.055,PI),length,["信札/叠 便签笔筒/笔"])
	_record("挂衣钩",rack*Vector3(0,1.49,.03))
	a.push(rack)
	for u in [-.16,0,.16]: a.path([Vector3(u,1.48,0),Vector3(u,1.46,.11),Vector3(u,1.52,.11)],.013,6,S.METAL,GOLD)
	a.push(Transform3D(Basis.IDENTITY,Vector3(-.155,1.5,.11)))
	Fine.umbrella(a,JADE,wood)
	a.pop()
	a.pop()
	_record("雨伞",rack*Vector3(-.16,.64,.11))
	_shelf("纪念品架",_pose(h-.065,1.94,4.02 if plan.right else 3.045,-PI/2),.92,["旅行相册/书 木雕球/球 纪念酒/酒 储物篮/篮"])
	for z in [.21,3.05]:
		a.at(-h+.061,.33,z,PI/2)
		Shapes.stamp(a,"插座",Fine.socket)
		a.pop()
	_record("插座",Vector3(-h+.06,.28,3.05))
	a.box(h-.084,1.15,3.565,h-.058,1.33,3.715,S.PLAIN,DARK)
	_wall_finish()
	if plan.kind == "留守": _row(_pose(x,0,d-1.14),.5,"寄来的包裹/包裹")

func _bedroom(r: Vector2) -> void:
	_start("大屋")
	var x := r.x+1.02
	var cabinet: float = 1.6 if not plan.level else 2.05
	_existing([["双人床",x,0,1.4],["枕头",x,.48,.7],["被子",x,.48,1.6],["衣柜",r.x+.4,0,3.1],["叠衣",r.x+1.36,.53,3],["窗帘",x,1.6,.1],["吸顶灯",r.x+1.6,2.55,1.6]])
	var keepsake: String = {"留守":"家书/报","进城务工":"帆布包/袋","下岗再就业":"厂庆纪念章/奖","个体户":"账本/叠","单亲":"亲子照/相","工薪双职工":"通勤包/包","体制内":"档案夹/书","专业技术":"仪器盒/盒","老板":"礼盒/箱"}[plan.kind]
	_row(_pose(r.x+.76,cabinet,3.05,PI),1.4,"换季箱/箱 棉毯/布 旅行包/包 鞋盒/盒 "+keepsake)
	var left := r.x+.002
	var personal := "照片册/书"
	for job in plan.jobs:
		if "医" in job or "护" in job: personal = "护理箱/药"
		if "老师" in job: personal = "教案/叠"
		if "司机" in job or "运输" in job: personal = "车模/车"
		if "工" in job: personal = "劳保手套/布"
		if "会计" in job or "银行" in job: personal = "计算器/计算器"
	_row(_pose(r.x+.72,cabinet,3.25,PI),1.18,personal+" 纪念品/奖",.134)
	_shelf("床头壁柜",_pose(left,1.19,.95,PI/2),1.21,["台灯/灯 睡前读物/书 水杯/杯 纸抽/纸巾 全家福/相","护手霜/泵 发卡盒/盒 口红/瓶 梳妆镜/镜 香粉罐/罐"])
	_picture("结婚照",_pose(left,1.78,2.17,PI/2),.79,.6,S.AT.picture)
	_shelf("育儿架",_pose(r.y-.003,1.34,1.76,-PI/2),1.48,["保温壶/壶 儿童毛巾/布 棉签/罐 消毒液/泵 小夜灯/灯 相框/相","药盒/药 备忘录/叠 备用纸巾/袋 零钱罐/球 缝纫包/包"])
	_record("床头插座",Vector3(left,.82,2.27))
	a.at(left+.002,.88,2.27,PI/2)
	Shapes.stamp(a,"插座",Fine.socket)
	a.pop()
	_record("成长架",Vector3(r.y-.12,.99,1.76))
	a.box(r.y-.24,.954,1.02,r.y,.99,2.5,S.WOOD,wood)
	_picture("床头花画",_pose(left,2.15,.9,PI/2),.49,.44,S.AT.flower)
	a.box(left,0,.025,left+.022,.105,3.31,S.WOOD,wood)
	var quilt := S.quick()
	Fine.blanket(quilt,x,.985,1.21,2.575,.605,.2,S.QUILT,plan.color.lightened(.09),.014,.07)
	winter = quilt.build("冬被")
	add_child(winter)
	var fan := S.quick()
	var hub := Vector3(r.y-.16,2.17,2.63)
	fan.tube(hub,hub+Vector3.RIGHT*.16,.048,.068,10,S.PLAIN,IVORY,true)
	for i in 3:
		var ray := Vector3(0,cos(i*TAU/3),sin(i*TAU/3))
		fan.tube(hub,hub+ray*.195,.035,.061,9,S.PAINT,JADE,true)
	for i in 24:
		var p := Vector3(0,cos(i*TAU/24),sin(i*TAU/24))
		var q := Vector3(0,cos((i+1)*TAU/24),sin((i+1)*TAU/24))
		fan.tube(hub+p*.255,hub+q*.255,.008,.008,5,S.METAL,DARK)
	summer = fan.build("壁扇")
	add_child(summer)
	season(home.clock_day != null and home.clock_day.season < 0)
	grow(home.age)

func season(cold: bool) -> void:
	if not winter or (winter.visible==cold and summer.visible!=cold): return
	winter.visible = cold
	summer.visible = not cold

func grow(years: float) -> void:
	if not winter: return
	var next := 0 if years<1.5 else (1 if years<6 else (2 if years<12 else 3))
	if next == stage and inventory["大屋"].has("摇篮") == (years<3): return
	stage = next
	if childhood:
		_remove_stage()
	var r: Vector2 = home._bay_x(-1)
	for title in ["摇篮","床铃","布熊"]:
		if years>=3: inventory["大屋"].erase(title)
		else: inventory["大屋"][title] = {"摇篮":home.crib.position,"床铃":Vector3(r.y-.62,1.45,.71),"布熊":Vector3(r.y-.83,.51,1.54)}[title]
	var s := S.quick()
	var line: String = ["奶瓶/奶 奶粉/罐 尿布/布 安抚球/球","积木盒/盒 绘本/书 玩具车/车 小皮球/球","课本/书 彩笔/笔 奖状/奖 地球仪/仪","中考卷/叠 计算器/计算器 词典/书 毕业照/相"][stage]
	var i := 0
	for token in line.split(" "):
		var item := token.split("/")
		var pose := _pose(r.y-.123,.99,1.26+i*.33,-PI/2)
		inventory["大屋"][item[0]] = pose.origin
		pose.basis = pose.basis.scaled(Vector3.ONE*.184)
		s.push(pose)
		_model(s,item[1],[RED,GOLD,JADE,IVORY][i])
		s.pop()
		i += 1
	var wall_x: float = home._bay_x(-plan.left).y-.012
	s.box(wall_x-.009,.26,2.68,wall_x,1.94,2.81,S.WOOD,IVORY)
	for j in 17:
		s.box(wall_x-.012,.3+j*.1,2.69,wall_x-.009,.305+j*.1,2.73+.021*(j%2),S.PLAIN,DARK)
	for j in stage+1:
		var height: float = [.51,.88,1.26,1.64][j]
		s.box(wall_x-.014,height,2.69,wall_x-.01,height+.019,2.8,S.PLAIN,RED)
	childhood = s.build("成长记录")
	childhood.visibility_range_end = 12
	add_child(childhood)
	childhood.set_meta("items",line)

func _remove_stage() -> void:
	for token in childhood.get_meta("items").split(" "): inventory["大屋"].erase(token.get_slice("/",0))
	childhood.hide()
	childhood.queue_free()

func _kitchen() -> void:
	_start("厨房")
	var t: Vector3 = home.spots["饭桌0"].look
	_existing([["餐桌",t.x,.68,t.z],["前椅",t.x,.4,home.spots["饭桌0"].seat.z],["后椅",t.x,.4,home.spots["饭桌1"].seat.z],["饭碗",t.x,.73,t.z-.22],["筷子",t.x+.12,.73,t.z-.22],["菜盘",t.x,.73,t.z]])
	for item in [["灶柜",0,0,.3],["洗菜池",0,.87,.31],["龙头",0,.87,.08],["吊柜",0,1.5,.17],["碗架",0,1.25,.12],["汤碗",0,1.28,.12],["燃气灶",1.1,.87,.3],["炒锅",.93,.92,.32],["汤锅",1.27,.92,.32],["调料罐",1.49,.87,.12],["抽油烟机",1.1,1.65,.23]]:
		_record(item[0],worktop*Vector3(item[1]+(stove-1.1 if item[1] else 0.0),item[2],item[3]))
	if plan.right:
		var r: Vector2 = home._bay_x(1)
		if plan.level:
			_existing([["冰箱",r.x+.32,0,.55],["冰箱贴",r.x+.45,1.24,.95],["冷饮",r.x+.32,.945,.68]])
		_shelf("备餐架",_pose(r.x+.003,1.05,1.62,PI/2),1.24,["电饭锅/饭锅 菜篮/篮 茶盘/碗 砧板/叠 刀架/刀","料酒/酒 油壶/壶 醋瓶/瓶 干菜/袋 筷筒/笔 大米/袋","面粉/袋 保鲜盒/盒 水果/果 保温饭盒/罐 围裙/布"])
		_shelf("食谱架",_pose(r.y-.003,1.17,2.8 if plan.right==1 else 1.23,-PI/2),.84 if plan.right==1 else .48,["洗洁精/泵 抹布/布 海绵/盒","菜谱/书 泡菜坛/罐 小秤/计算器","茶杯/杯 砂锅/锅 蒜篮/篮"])
		_record("厨房灯",Vector3(r.x+1.5,2.55,1.5))
		_picture("灶边年画",_pose(r.x+.003,2.18,1.53,PI/2),.64,.41,S.AT.flower)
		if plan.right == 1:
			_record("垃圾桶",Vector3(r.y-.24,0,2.58))
			a.tube(Vector3(r.y-.24,0,2.58),Vector3(r.y-.24,.35,2.58),.118,.154,14,S.PAINT,JADE,true)
			a.tube(Vector3(r.y-.24,.35,2.58),Vector3(r.y-.24,.354,2.58),.138,.138,14,S.PLAIN,DARK,true)
	else:
		_shelf("餐边架",_pose(plan.x1-.005,1.04,d-2.47,-PI/2),.88,["电饭锅/饭锅 茶杯/杯 米袋/袋 菜篮/篮","醋瓶/瓶 油壶/壶 刀架/刀 筷筒/笔","菜谱/书 抹布/布 洗洁精/泵 面粉/袋"])
		_picture("灶边年画",_pose(plan.x1-.005,2.18,d-2.47,-PI/2),.56,.4,S.AT.flower)
	var cook := false
	for job in plan.jobs:
		if "厨" in job or "饭" in job or "羊肉" in job: cook = true
	var condiments := "专业刀组/刀 铁锅/锅" if cook else "盐钵/碗 米醋/瓶"
	if stove < .9:
		_shelf("调料架",worktop.translated_local(Vector3(-.18,1.076,.044)),.257,[condiments],.133)
	else:
		_row(worktop.translated_local(Vector3(stove*.46,.87,.29)),minf(.32,stove-.6),condiments)

func _bathroom() -> void:
	_start("卫生间")
	var x := bath.x
	var w := bath_width
	var z := bath.z
	_existing([["洗手柜",x+.37,0,z-.3],["镜子",x+.37,1.15,z-.06],["牙杯",x+.37,1.09,z-.15],["牙刷",x+.37,1.2,z-.15],["龙头",x+.37,.78,z-.08],["马桶" if plan.level or home.block.flats() else "蹲便器",x+w-.42,0,z-.5],["顶灯",x+.6,2.57,z-1.3]])
	_shelf("镜柜",_pose(x+.379,1.88,z-.055,PI),.634,["洗发水/泵 护发素/瓶 肥皂盒/盒 剃须杯/杯"])
	_shelf("浴巾架",_pose(x+w-.41,1.32,z-.058,PI),.69,["浴巾/布 卫生纸/纸 香皂/盒","沐浴露/泵 洗衣液/壶 护肤霜/罐","备用纸/袋 清洁刷/笔 棉签盒/盒"])
	a.at(x,0,z)
	for u: float in [w-.7,w-.17]: Fine.hose(a,[Vector3(u,1.09,-.05),Vector3(u,1.09,-.135)],.009,8,S.CHROME,Fine.STEEL)
	Fine.hose(a,[Vector3(w-.72,1.09,-.13),Vector3(w-.15,1.09,-.13)],.009,10,S.CHROME,Fine.STEEL)
	# 搭在杆上的毛巾，前短后长，两头各一道织带
	var towel := func(u: float, v: float) -> Vector3:
		var over := v-.5
		return Vector3(w-.44+u*(1+.05*absf(over)),1.102-maxf(absf(over)-.03,0)*(.56 if over>0 else .44)-.01*minf(1,absf(over)/.03),-.13-clampf(over/.03,-1,1)*.0125-.006*sin(u*38+v*3)*signf(over)*minf(1,absf(over)*4))
	Fine.sheet(a,Fine.steps(-.15,.15,14),[0.0,.1,.25,.42,.47,.485,.5,.515,.53,.58,.7,.85,1.0],towel,Vector3(w-.44,.9,-.13),true,S.CLOTH,cloth.lightened(.2))
	for v: float in [.88,.93]:
		Fine.sheet(a,Fine.steps(-.15,.15,14),[v,v+.025],func(u: float, q: float) -> Vector3: return towel.call(u,q)+Vector3(0,0,-.0015),Vector3(w-.44,.9,-.13),true,S.CLOTH,IVORY)
	a.pop()
	_record("擦手巾",Vector3(x+w-.4,1.09,z-.13))
	if w>2:
		# 淋浴靠没有门洞的右墙，不在家人洗漱落脚点上。
		var spray := Vector3(x+w-.055,0,z-1.67)
		_record("淋浴花洒",spray+Vector3.UP*1.96)
		a.at(spray.x,0,spray.z)
		Shapes.stamp(a,"花洒",Fine.shower)
		Shapes.cushion(a,-.69,.012,-.43,.02,.024,.43,.005,S.CLOTH,Color("86aaa9"),0.0,1)
		for j in 11: a.box(-.67,.024,-.4+j*.076,0,.0275,-.36+j*.076,S.CLOTH,Color("7a9d9c"),{ny=null})
		Shapes.bevel(a,-.45,.02,-.09,-.27,.031,.09,.003,S.CHROME,Fine.STEEL)
		for j in 7: a.box(-.434,.031,-.076+j*.0235,-.286,.0315,-.066+j*.0235,S.PLAIN,DARK,{ny=null})
		a.pop()
		_record("防滑垫",spray+Vector3(-.33,.014,0))
		a.at(x+1.15,0,z-.39)
		a.push(Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO))
		Shapes.stamp(a,"洗衣机",Fine.washer)
		a.pop()
		a.push(Transform3D(Basis.IDENTITY,Vector3(.02,.861,.02)))
		Fine.basin(a,.205,.13,JADE)
		a.pop()
		a.pop()
		_record("洗衣机",Vector3(x+1.15,0,z-.39))
		_record("脸盆",Vector3(x+1.15,.86,z-.39))
		a.tube(Vector3(x+1.58,.05,z-.22),Vector3(x+1.58,1.36,z-.12),.018,.018,8,S.WOOD,wood,true)
		a.ell(Vector3(x+1.58,.065,z-.22),Vector3(.096,.054,.115),10,5,S.CLOTH,cloth)
		_record("拖把",Vector3(x+1.58,.01,z-.22))


func _hall() -> void:
	_start("过道")
	var x: float = plan.x0
	_record("过道灯",Vector3((x-h)/2,2.55,(3.4+d)/2))
	if not plan.right:
		_shelf("窄壁架",_pose(x+1.575,1.4,4.985,PI/2),.89,["手电/壶 鞋刷/笔 润肤乳/泵 洗衣粉/袋","备用杯/杯 纸袋/包裹 电池盒/盒 毛巾/布","五金箱/箱 旧杂志/书 罐头/罐 钥匙盘/碗"])
		return
	var plant: bool = 0 in plan.traits
	_shelf("杂物架",_pose(x+.004,1.04,4.62,PI/2),1.46,["洒水壶/水壶 营养土/土 花种/袋 盆景/盆 花剪/笔" if plant else "工具箱/箱 手电/壶 鞋油/罐 备用电池/盒 鞋刷/笔","棉帽/包 围巾/布 旧报纸/报 纸袋/包裹 雨衣/袋","纪念照/相 收纳盒/盒 提篮/篮 五金罐/罐 居家手册/书"])
	_picture("走廊挂画",_pose(x+1.03,1.57,3.46),.98,.65,S.AT.picture)
	_picture("平安福",_pose(x+.32,1.58,3.46),.34,.34,S.AT.fu)
	if not home.villa():
		_record("走廊高柜",Vector3(x+.3,0,d-.16))
		_row(_pose(x+.94,2.1,d-.2,PI),1.7,"行李箱/箱 旅行袋/包 备用被/布 档案袋/袋")
	else: _record("楼梯",Vector3(-h-1,0,d-.68))


func _child(r: Vector2) -> void:
	_start("小屋")
	_existing([["儿童床",r.x+.55,0,1.2],["被子",r.x+.55,.46,1.3],["枕头",r.x+.55,.46,.62],["玩具柜",r.x+.66,0,3.14],["积木",r.x+.25,.49,3.16],["收纳箱",r.x+.32,.04,3.19],["布熊",r.x+.34,.95,3.13],["皮球",r.y-.35,0,2],["太阳画",r.x+.6,1.5,3.313],["身高尺",r.y-.01,.26,2.69],["窗帘",r.x+1.5,1.5,.1],["顶灯",r.x+1.5,2.55,1.6]])
	_shelf("绘本架",_pose(r.x+.002,1.21,1.37,PI/2),1.65,["绘本/书 夜灯/灯 彩笔/笔 拼图/盒 玩具汽车/车 水壶/壶","班级照/相 练习册/叠 地球仪/仪 橡皮泥/罐 存钱盒/箱 风景卡/画"])
	_shelf("收藏架",_pose(r.y-.002,1.36,1.57,-PI/2),1.23,["水彩/盒 花盆/花 收音机/收音机 纪念球/球 毛巾/布","卡牌/叠 奖杯/杯 旅行袋/包 计算器/计算器 科普书/书"])
	_picture("奖状",_pose(r.x+1.62,1.83,3.336,PI),.54,.38,S.AT.plaque)
	_picture("床头贴纸",_pose(r.x+.003,2.09,1.12,PI/2),.41,.38,S.AT.flower)
	_row(_pose(r.x+.98,.95,3.14,PI),.54,"零食篮/篮 积木桶/罐")

func _study(r: Vector2) -> void:
	var books := _bookish()
	_start("书房" if books else "餐厅")
	var x := (r.x+r.y)/2
	if books:
		# 单人阅读角放在书柜旁，书桌和门前的直路留出来。
		var pos := Vector3(r.y-.66,0,d-1.72)
		a.at(pos.x,0,pos.z,-PI/2)
		for dx in [-.345,.345]:
			for dz in [-.31,.31]: a.box(dx-.032,0,dz-.032,dx+.032,.25,dz+.032,S.WOOD,wood)
		Shapes.cushion(a,-.435,.18,-.36,.435,.45,.41,.058,S.CLOTH,cloth)
		Shapes.cushion(a,-.425,.39,-.39,.425,1.06,-.18,.068,S.CLOTH,cloth.lightened(.13))
		for u in [-.39,.39]: Shapes.cushion(a,u-.065,.38,-.23,u+.065,.62,.39,.038,S.CLOTH,cloth)
		a.ell(Vector3(0,.57,-.08),Vector3(.235,.18,.125),10,6,S.QUILT,GOLD)
		a.pop()
		_record("阅读椅",pos)
		a.box(x-1.17,.003,d-2.65,x+.63,.011,d-.8,S.RUG,cloth.lightened(.23))
		_record("羊毛毯",Vector3(x-.25,0,d-1.74))
		_existing([["书桌",x,0,.6],["大书柜",x,0,d-.35],["藏书",x,.1,d-.38]])
		_shelf("办公架",_pose(r.y-.002,1.16,1.55,-PI/2),1.69,["台灯/灯 墨水/罐 文件夹/书 便笺/叠 地球仪/仪 笔筒/笔","胶卷盒/盒 纪念照/相 绿萝/盆 收音机/收音机 计算器/计算器"])
		_picture("书法",_pose(r.y-.002,1.72,3.64,-PI/2),1.56,.66,S.AT.plaque)
		_row(_pose(x,2.1,d-.2),1.9,"证书/奖 报纸/报 文件箱/箱 手提包/包 奖杯/杯 档案袋/袋")
	else:
		_existing([["长桌",x,.7,2.3],["餐椅",x+.85,0,1.65],["餐碟",x+.4,.78,1.65]])
		_row(_pose(x,.78,2.3,PI/2),1.71,"茶壶/茶 点心盘/果 纸巾/纸巾 炖锅/锅 餐巾/布")
		_shelf("酒架",_pose(r.y-.002,1.19,3.5,-PI/2),1.58,["餐酒/酒 醒酒壶/壶 玻璃杯/杯 糖罐/罐 水果/果","砂锅/锅 骨碟/碗 竹篮/篮 礼盒/盒 鲜花/花"])
		_picture("山水画",_pose(r.x+.002,1.68,1.2,PI/2),1.42,.75,S.AT.picture)
	_record("顶灯",Vector3(x,2.55,2))
	_record("窗帘",Vector3(x,1.5,.1))

func _upstairs() -> void:
	_start("楼上厅")
	_existing([["书架",-2,2.87,.22],["藏书",-2,2.99,.41],["地毯",-2,2.88,2],["左沙发",-2.9,2.87,2.4],["右沙发",-.8,2.87,2.4],["茶几",-1.85,2.87,2.4]])
	_row(_pose(-1.85,3.27,2.42),.56,"茶壶/茶 果盘/果 杯子/杯")
	_row(_pose(-2,3.59,.24),2.64,"黑胶唱片/书 收音机/收音机 兰花/花 旅行照/相 镜头袋/包 奖杯/杯 地球仪/仪")
	_shelf("茶具架",_pose(h-.062,3.78,1.3,-PI/2),1.38,["茶罐/罐 保温壶/壶 抹布/布 盆栽/盆 纸盒/纸巾"])
	for u in [-2.9,-.8]:
		Shapes.cushion(a,u-.39,3.29,2.06,u+.39,3.385,2.78,.035,S.CLOTH,cloth.lightened(.2))
		a.ell(Vector3(u+(.18 if u> -2 else -.18),3.54,2.44),Vector3(.11,.17,.19),12,6,S.QUILT,GOLD)
	_record("靠枕",Vector3(-3.08,3.54,2.44))
	_start("楼上卧室")
	var x: float = (h+plan.x1)/2
	_existing([["床",x,2.87,1.42],["被子",x,3.39,1.7],["枕头",x,3.39,.74],["衣柜",x,2.87,d-.34]])
	_row(_pose(x,4.17,d-.37,PI),2.25,"毛毯/布 帽盒/盒 提包/包 床单/叠 换季箱/箱 相册/书")
	_shelf("床头架",_pose(h+.063,3.82,1.47,PI/2),1.54,["台灯/灯 水杯/杯 钟表盒/盒 纸巾/纸巾 眼镜盒/包","相片/相 护手霜/泵 花瓶/花 小镜/镜 茶壶/茶"])
	for i in 4:
		Shapes.soft_box(a,x-.93+i*.465,3.16,.27,x-.481+i*.465,3.89,.4,.034,S.CLOTH,cloth)
	a.box(x-.948,3.47,1.1,x+.948,3.49,1.29,S.CLOTH,IVORY)
	_picture("壁画",_pose(plan.x1-.002,4.27,2.45,-PI/2),1.2,.68,S.AT.picture)
	for i in 4:
		var u := x-1.18+i*.59
		a.box(u,2.95,d-.684,u+.566,4.12,d-.65,S.VENEER,wood)
		a.box(u+.235,3.76,d-.72,u+.33,3.8,d-.68,S.METAL,GOLD)

# 重复地毯绣点共用一个低面数网格。
func _rug_stitches() -> void:
	var stitch := S.quick()
	stitch.box(-.006,-.002,-.075,.006,.001,.075,S.CLOTH,GOLD.lerp(IVORY,.5))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stitch.mesh()
	mm.instance_count = 16
	for i in 16:
		mm.set_instance_transform(i,_pose(-1.078 if i<8 else 1.078,.015,1.58+(i%8)*.21))
	var runner := MultiMeshInstance3D.new()
	runner.multimesh = mm
	runner.visibility_range_end = 10
	add_child(runner)


func _wall_finish() -> void:
	var style: int = home.styles["墙面"]
	for side: float in [-1,1]:
		var start := .03
		var end := 3.49 if side<0 else 2.36
		var x := side*(h-.062)
		if style == 1:
			a.box(x-.004,.105,start,x+.004,.862,end,S.VENEER,wood.lightened(.36))
			a.box(x-.013,.851,start,x+.013,.9,end,S.WOOD,wood)
		elif style == 2:
			for y in [2.31,2.39]:
				a.box(x-.008,y,start,x+.008,y+.032,end,S.PAINT,cloth.lightened(.09))
		else:
			a.box(x-.02,2.52,start,x+.02,2.61,end,S.PAINT,IVORY)
