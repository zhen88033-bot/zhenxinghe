extends "res://脚本/单位.gd"
## 写字楼空出的工位变成可参与的办公室工作台。楼层流式卸载时清理未完成工单，已赚工资留在行业账。
const Order := preload("res://脚本/楼宇工作单.gd")
const IndoorLight := preload("res://脚本/室内光.gd")
const NO_TRIAL := "工作台这会儿没人，等开工再来。"
const PITCH := "读工单、操作设备、验证、交付；你随时可以离开。"
var ASK := ["来试一份工作单？", "做过就更好。", "没做过也没事，照工单核对。", "每件验收后算钱，底薪另计。试一件？"]
var role := ""
var ilm_crew := preload("res://脚本/ILM同事.gd").new()
var entry := Vector2.ZERO
var note: Label3D
var board: Label3D
var result: Label3D
var labels: Array[Label3D] = []
var lights: Array[MeshInstance3D] = []
var buttons: Array[StaticBody3D] = []
var serial := 0
var drawers: Array[MeshInstance3D] = []
var spare_part: MeshInstance3D
var patch_line: MeshInstance3D
var _registered := false
var _leaving := false
var _desk_color := Color("c7af8d")
var _signal: MeshInstance3D
var _selection: MeshInstance3D
var _equipment_screens: Array[Label3D] = []
var _status_clock := 0.0
var _detail_mesh: MeshInstance3D
var _selected_part := -1
var reference_spot: StaticBody3D
var archive_spot: StaticBody3D
var receipt_spot: StaticBody3D
var _drop_receipt_spot: StaticBody3D
var _held_receipt: MeshInstance3D
var _receipt_held := false
var _cover: MeshInstance3D
var _receipt: MeshInstance3D
var _archived: MeshInstance3D
var _archive_stamp: Label3D
var _receipt_label: Label3D
var _desk_lamp: SpotLight3D
var _cover_target := 0.0
var _drawer_targets: Array[float] = []
var _receipt_target := -.17
const RECEIPT_HOME := Vector3(1.43,1.097,-.34)
var _visual_near := false
var _chief_refresh := 0.0
var _form_mesh: MeshInstance3D
# 这些资源不包含碰撞/状态，随脚本复用；每个真实控制仍有自己的物件与互动体。
static var _indicator_materials: Dictionary = {}
static var _detail_cache: Dictionary = {}
static var _patch_cache: Dictionary = {}
static var _indicator_box: BoxMesh
static var _stationery_plane: PlaneMesh
const REFERENCE_LABELS := {
	"程序员":"验收样例","通信维护员":"巡检记录","机房技术员":"盘位记录","审计助理":"原始凭证",
	"律所助理":"来件目录","招聘助理":"求职登记","会展设计助理":"印制订单","测绘助理":"标高记录"
}
const IN_ACTIVE := Color("d3a34f")
const IN_IDLE := Color("596671")
const IN_OK := Color("39ad76")
const IN_BAD := Color("c85149")

class Shift extends "res://脚本/岗位.gd":
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先把手上的试工交了或离开。"
		return super()
	func locker() -> void:
		if trying: return say("先干完试工这一件")
		super()

func set_up(job: String, tower: Node3D, at: Vector3) -> void:
	role = job
	name = "%s·%d层·%s·%d_%d" % [tower.title,tower.storey+2,job,roundi(tower.info.at.x),roundi(tower.info.at.y)]
	position = at
	var lobby: Vector3 = tower.transform * Vector3(0,0,-tower.hz-1)
	entry = Vector2(lobby.x,lobby.z)
	boss = role+"师傅"
	trade = "楼宇岗位"
	post.free()
	post = Shift.new()
	shift = Vector2(8,19)
	chief_yaw = PI
	build()
	link_post(role,tower.city.travel,tower.city.travel.get_node("../界面"))
	world.city.units.append(self)
	_registered = true
	ilm_crew.setup(self,"office")

func door() -> Vector2: return entry

func _block(s: Shaper, center: Vector3, size: Vector3, color: Color, solid := false, mat := Shaper.PLAIN) -> void:
	var a := center-size*0.5
	var b := center+size*0.5
	if solid: s.solid_box(a.x,a.y,a.z,b.x,b.y,b.z,mat,color)
	else: s.box(a.x,a.y,a.z,b.x,b.y,b.z,mat,color)

func _table() -> void:
	var s := Shaper.quick()
	# 工作台居中，背后桌脚，面向前一整条走道，左边主管、右边窄柜。
	_block(s,Vector3(.12,.77,-.22),Vector3(2.82,.075,.70),_desk_color,true,Shaper.VENEER)
	for x: float in [-1.15,1.39]:
		for z: float in [-.49,.06]: _block(s,Vector3(x,.38,z),Vector3(.065,.76,.065),STEEL,true,Shaper.SATIN_STEEL)
	_block(s,Vector3(-1.68,.73,-.43),Vector3(.58,.08,.56),_desk_color,true,Shaper.VENEER)
	_block(s,Vector3(-1.68,.35,-.43),Vector3(.48,.67,.5),Color("747d82"),true,Shaper.PAINT)
	# 主管座椅在桌后，保持低位真实碰撞，前方公共走道不增加障碍。
	s.col(-1.91,.10,-1.14,-1.45,.455,-.72)
	# 工服储物柜置于工作区后右角，不挡前面通道。
	_block(s,Vector3(1.82,.91,-.62),Vector3(.47,1.82,.44),Color("a6adb0"),true,Shaper.PAINT)
	_block(s,Vector3(1.82,1.1,-.39),Vector3(.035,.26,.04),DARK)
	# 工单夹、读数终端和提交控制，沿工作台前沿排列。
	_block(s,Vector3(-1.03,.83,-.03),Vector3(.32,.035,.38),Color("f6ecd0"))
	_block(s,Vector3(-1.03,.853,-.15),Vector3(.16,.018,.05),STEEL)
	for i in 3:
		_block(s,Vector3(-1.03,.852,-.09+i*.075),Vector3(.23,.008,.012),Color("7a8184"))
	# 独立检测屏和交付按钮（状态由工单决定）。
	_block(s,Vector3(1.15,1.02,-.29),Vector3(.49,.38,.075),DARK)
	_block(s,Vector3(1.15,1.02,-.246),Vector3(.44,.33,.007),Color("162a35"),false,Shaper.SCREEN)
	_block(s,Vector3(1.15,.84,-.28),Vector3(.12,.11,.12),STEEL)
	_block(s,Vector3(1.17,.83,.05),Vector3(.22,.065,.17),Color("3c6576"))
	_block(s,Vector3(1.42,.83,.05),Vector3(.21,.065,.17),Color("3c6576"))
	var tint := Color(Order.ROLES[role][4])
	# 不同工种的三个备选实物造型，各自可对准按 E。
	for i in 3:
		var x := -.58+i*.43
		match role:
			"程序员":
				_block(s,Vector3(x,.97,-.28),Vector3(.37,.31,.07),DARK)
				_block(s,Vector3(x,.97,-.236),Vector3(.32,.26,.013),Color("203a43"))
				_block(s,Vector3(x,.83,-.03),Vector3(.36,.04,.22),Color("727b81"))
			"通信维护员":
				_block(s,Vector3(x,.93,-.22),Vector3(.35,.27,.29),tint.darkened(.3))
				_block(s,Vector3(x,.92,-.065),Vector3(.15,.14,.015),DARK)
				for j in 4: _block(s,Vector3(x-.056+j*.036,.966,-.052),Vector3(.014,.05,.014),Color("e4b568"))
			"机房技术员":
				_block(s,Vector3(x,.96,-.20),Vector3(.36,.33,.29),DARK)
				_block(s,Vector3(x,.95,-.046),Vector3(.28,.19,.02),STEEL)
				_block(s,Vector3(x,.98,-.03),Vector3(.22,.025,.04),Color("435258"))
			"测绘助理":
				_block(s,Vector3(x,.84,-.12),Vector3(.37,.045,.33),Color("e7f2ee"))
				_block(s,Vector3(x,.872,-.11),Vector3(.31,.004,.02),Color("45778d"))
				for j in 5: _block(s,Vector3(x-.14+j*.065,.876,-.08),Vector3(.006,.006,.06),Color("45778d"))
			"会展设计助理":
				_block(s,Vector3(x,.98,-.23),Vector3(.35,.31,.045),[Color("bc704e"),Color("4f9c9d"),Color("beab59")][i])
				_block(s,Vector3(x,1.02,-.2),Vector3(.28,.085,.014),WHITE)
			_:
				_block(s,Vector3(x,.854,-.12),Vector3(.36,.09,.34),tint.lightened(i*.12))
				_block(s,Vector3(x,.907,-.04),Vector3(.26,.012,.17),Color("e9e4cc"))
				for j in 3: _block(s,Vector3(x,.918,-.09+j*.046),Vector3(.18,.006,.009),DARK)
	_done(s,"工作台与设备",65)
	_detail_equipment(tint)
	# 维护工位的可拔盘匣、独立备用件和模拟连线。工单改变部件本身的位置与状态，而非只换文字。
	if role in ["通信维护员","机房技术员"]:
		var item := Shaper.quick()
		if role == "机房技术员":
			_block(item,Vector3(0,0,0),Vector3(.25,.12,.19),Color("a5abae"),false,Shaper.SATIN_STEEL)
			_block(item,Vector3(0,.05,.105),Vector3(.24,.025,.05),DARK)
			for j in 5:
				_block(item,Vector3(-.09+j*.045,.065,-.036),Vector3(.026,.006,.074),Color("6d767b"))
			_block(item,Vector3(0,-.002,.113),Vector3(.13,.017,.018),Color("c6ced0"),false,Shaper.CHROME)
		else:
			_block(item,Vector3(0,0,0),Vector3(.105,.10,.14),Color("d0bf98"),false,Shaper.FROST)
			for j in 4: _block(item,Vector3(-.039+j*.026,.055,0),Vector3(.015,.012,.12),Color("c09246"),false,Shaper.METAL)
		var drawer_mesh := item.mesh()
		for i in 3:
			var mi := MeshInstance3D.new()
			mi.name="%d号可换部件"%(i+1)
			mi.mesh=drawer_mesh
			mi.visibility_range_end=35
			add_child(mi)
			mi.position=Vector3(-.58+i*.43,.96,-.016)
			drawers.append(mi)
			_drawer_targets.append(-.016)
		var spare := Shaper.quick()
		if role=="机房技术员":
			_block(spare,Vector3(0,0,0),Vector3(.27,.07,.23),Color("aebcc4"))
			_block(spare,Vector3(0,.037,.04),Vector3(.21,.01,.12),Color("d8e3de"))
		else:
			for i in 12:
				var a:=float(i)*TAU/12
				var b:=float(i+1)*TAU/12
				spare.tube(Vector3(cos(a)*.095,.01,sin(a)*.09),Vector3(cos(b)*.095,.01,sin(b)*.09),.016,.016,6,Shaper.PLAIN,Color("db9250"))
			_block(spare,Vector3(.10,.012,.09),Vector3(.07,.05,.09),Color("d3cebb"))
		spare_part=spare.build("备用件")
		add_child(spare_part)
		spare_part.position=Vector3(.72,.84,-.1)
		patch_line=MeshInstance3D.new()
		patch_line.name="已接线"
		add_child(patch_line)
		patch_line.hide()

# 桌面和背板都沿原有工位占地布置。不增加前方通道的碰撞体。
func _detail_equipment(tint: Color) -> void:
	if _detail_cache.has(role):
		_detail_mesh=MeshInstance3D.new()
		_detail_mesh.name="工位材质与机具细部"
		_detail_mesh.mesh=_detail_cache[role]
		_detail_mesh.visibility_range_end=65
		add_child(_detail_mesh)
		return
	var s := Shaper.quick()
	# 木质封边、理线槽、支撑横梁、抽屉及通风孔。
	_block(s,Vector3(.12,.762,.14),Vector3(2.84,.072,.018),Color("8c7256"),false,Shaper.VENEER)
	_block(s,Vector3(.12,.63,-.48),Vector3(2.60,.09,.055),Color("677078"),false,Shaper.SATIN_STEEL)
	_block(s,Vector3(.17,.78,-.53),Vector3(2.32,.065,.085),DARK,false,Shaper.PAINT)
	for j in 3:
		var y := .13+j*.205
		_block(s,Vector3(-1.68,y,-.17),Vector3(.43,.17,.018),Color("909b9e"),false,Shaper.PAINT)
		_block(s,Vector3(-1.68,y+.045,-.148),Vector3(.16,.026,.026),STEEL,false,Shaper.SATIN_STEEL)
	for j in 5:
		_block(s,Vector3(1.82,1.65-j*.033,-.39),Vector3(.31,.014,.015),Color("778286"))
	_block(s,Vector3(1.82,.84,-.39),Vector3(.44,.012,.02),DARK)
	# 题头、工单均落在实际支撑物上，避免文字飘在空气中。后置薄板不侵入走道。
	_block(s,Vector3(.03,1.56,-.55),Vector3(2.57,.85,.055),Color("354851"),false,Shaper.PAINT)
	_block(s,Vector3(.03,1.54,-.515),Vector3(2.48,.76,.018),Color("23323b"),false,Shaper.PAINT)
	_block(s,Vector3(.03,1.955,-.515),Vector3(2.57,.12,.02),tint.lightened(.23),false,Shaper.PAINT)
	for x: float in [-1.21,1.27]:
		_block(s,Vector3(x,1.04,-.55),Vector3(.045,.30,.045),STEEL,false,Shaper.SATIN_STEEL)
	# 检测屏实物：带角标、状态指示、键盘和线束。
	_block(s,Vector3(1.15,.842,-.27),Vector3(.31,.030,.21),DARK,false,Shaper.PAINT)
	_block(s,Vector3(1.15,.875,-.26),Vector3(.15,.027,.10),STEEL,false,Shaper.SATIN_STEEL)
	s.path([Vector3(1.15,.86,-.37),Vector3(1.15,.80,-.5),Vector3(.80,.80,-.53)],.012,6,Shaper.PLAIN,Color("22282d"))
	for j in 2:
		_block(s,Vector3(1.17+j*.25,.868,.05),Vector3(.18,.022,.115),Color("507b87"),false,Shaper.PAINT)
	# 工单实物贴纸、笔、装订和分隔线。
	_block(s,Vector3(-.84,.81,-.35),Vector3(.18,.016,.021),Color("17637b"))
	_block(s,Vector3(-1.03,.866,-.16),Vector3(.16,.011,.035),STEEL,false,Shaper.SATIN_STEEL)
	for i in 3:
		var x := -.58+i*.43
		match role:
			"程序员":
				_block(s,Vector3(x,.96,-.224),Vector3(.30,.238,.009),Color("17333d"),false,Shaper.SCREEN)
				for k in 4:
					_block(s,Vector3(x-.045+(k%2)*.025,1.045-k*.044,-.216),Vector3(.15-(k%3)*.023,.012,.006),[Color("75bca9"),Color("c6bd75"),Color("91b1cf")][k%3])
				for row in 3:
					for col in 6:
						_block(s,Vector3(x-.135+col*.05,.856,-.102+row*.046),Vector3(.038,.008,.035),Color("333e46"),false,Shaper.PAINT)
				_block(s,Vector3(x,.855,.048),Vector3(.11,.007,.036),Color("b3bbc0"))
			"通信维护员":
				for j in 4:
					_block(s,Vector3(x-.115+j*.076,1.05,-.061),Vector3(.044,.023,.013),Color("171f23"))
				for j in 4:
					_block(s,Vector3(x-.115+j*.076,1.065,-.053),Vector3(.018,.009,.014),Color("51906f"),false,Shaper.GLOW)
				s.path([Vector3(x+.13,.94,-.37),Vector3(x+.13,.84,-.46),Vector3(x+.14,.80,-.52)],.015,6,Shaper.PLAIN,Color("697e9b"))
			"机房技术员":
				for j in 6:
					_block(s,Vector3(x-.13+j*.052,1.065,-.035),Vector3(.029,.015,.013),Color("20282d"))
				_block(s,Vector3(x,.958,-.019),Vector3(.285,.018,.032),Color("4e5a65"),false,Shaper.SATIN_STEEL)
				_block(s,Vector3(x+.126,.922,-.018),Vector3(.034,.03,.015),Color("6a8793"))
			"测绘助理":
				for j in 5:
					_block(s,Vector3(x,.873,-.25+j*.039),Vector3(.25,.006,.005),Color("83a9ad"))
				_block(s,Vector3(x+.128,.879,-.19),Vector3(.013,.007,.095),Color("cf9c48"))
				_block(s,Vector3(x-.09,.879,-.02),Vector3(.105,.012,.06),Color("d5a768"))
			"会展设计助理":
				_block(s,Vector3(x,.825,-.232),Vector3(.36,.035,.22),Color("62686c"),false,Shaper.SATIN_STEEL)
				_block(s,Vector3(x,1.123,-.201),Vector3(.32,.026,.012),Color("e2d9c1"),false,Shaper.GLOW)
				for j in 3:
					_block(s,Vector3(x-.09+j*.09,.94,-.201),Vector3(.07,.055,.013),[Color("cc705b"),Color("bbba65"),Color("547b98")][j])
			_:
				_block(s,Vector3(x,.898,-.29),Vector3(.33,.025,.025),tint.darkened(.25),false,Shaper.VENEER)
				for j in 3:
					_block(s,Vector3(x,.911,-.19+j*.013),Vector3(.27,.006,.006),Color("f1e9d7"))
				_block(s,Vector3(x+.15,.924,-.06),Vector3(.025,.008,.11),tint.darkened(.12))
	# 吊灯外壳与发光面，实际照明由室内灯管理，不凭空发亮。
	_block(s,Vector3(.12,2.50,-.17),Vector3(2.38,.065,.21),Color("e0e0d8"),false,Shaper.PAINT)
	_block(s,Vector3(.12,2.46,-.17),Vector3(2.24,.018,.16),Color("f4eeda"),false,Shaper.GLOW)
	# 椅座与主管台。地毯/脚轮、布包靠背与铝合金支架有实际尺度。
	_block(s,Vector3(-1.68,.012,-.92),Vector3(.68,.012,.84),Color("727e87"),false,Shaper.RUG)
	s.tube(Vector3(-1.68,.08,-.93),Vector3(-1.68,.39,-.93),.034,.040,12,Shaper.SATIN_STEEL,STEEL,true)
	for i in 5:
		var a := TAU*float(i)/5.0
		var end := Vector3(-1.68+.235*cos(a),.058,-.93+.235*sin(a))
		s.tube(Vector3(-1.68,.12,-.93),end,.018,.014,7,Shaper.METAL,Color("46535d"),true)
		s.tube(end+Vector3(-.024,0,0),end+Vector3(.024,0,0),.043,.043,12,Shaper.METAL,DARK,true)
	_block(s,Vector3(-1.68,.405,-.93),Vector3(.44,.095,.40),Color("455d67"),false,Shaper.CLOTH)
	_block(s,Vector3(-1.68,.69,-1.14),Vector3(.43,.44,.085),Color("4c6470"),false,Shaper.CLOTH)
	for x: float in [-1.87,-1.49]:
		s.tube(Vector3(x,.425,-.92),Vector3(x,.68,-1.11),.024,.022,8,Shaper.METAL,Color("697782"))
		_block(s,Vector3(x,.605,-.90),Vector3(.073,.045,.23),Color("3b4952"),false,Shaper.PAINT)
	# 主管桌两只文件盘，分别承载原件和复核后的回执。透明文件角挡及底部独立分类色。
	for i in 2:
		var x := -1.84+i*.31
		var shade: Color = [Color("657e87"),Color("6c8b70")][i]
		_block(s,Vector3(x,.805,-.31),Vector3(.275,.025,.34),shade,false,Shaper.PAINT)
		_block(s,Vector3(x,.855,-.47),Vector3(.275,.09,.022),shade,false,Shaper.FROST)
		for edge: float in [-.127,.127]:
			_block(s,Vector3(x+edge,.837,-.31),Vector3(.021,.064,.34),shade,false,Shaper.FROST)
		_block(s,Vector3(x,.838,-.14),Vector3(.25,.028,.016),shade.darkened(.15))
	# 左侧台灯：支柱、可调节金属臂、磨砂灯罩与真实暖光位置一致。
	s.tube(Vector3(-1.90,.774,-.58),Vector3(-1.90,.804,-.58),.066,.066,16,Shaper.SATIN_STEEL,Color("808b91"),true)
	s.path([Vector3(-1.90,.81,-.58),Vector3(-1.98,1.07,-.59),Vector3(-1.88,1.32,-.35)],.018,8,Shaper.METAL,Color("7b8890"))
	s.tube(Vector3(-1.88,1.37,-.28),Vector3(-1.88,1.31,-.28),.055,.108,16,Shaper.PAINT,Color("839ba1"),true)
	s.tube(Vector3(-1.88,1.308,-.28),Vector3(-1.88,1.302,-.28),.094,.094,16,Shaper.GLOW,Color("fff1d2"),true)
	# 输出设备与贴纸；用实体狭缝吐出检测回执。
	_block(s,Vector3(1.43,.997,-.46),Vector3(.19,.36,.20),Color("bfc6c3"),false,Shaper.PAINT)
	_block(s,Vector3(1.43,1.104,-.355),Vector3(.146,.022,.015),Color("283741"))
	_block(s,Vector3(1.43,1.182,-.46),Vector3(.15,.013,.06),Color("e5ddd0"),false,Shaper.BOARD)
	# 各岗位专用的桌后工具盒，避免八类工作台只差文字和颜色。
	match role:
		"程序员":
			# 鼠标、工牌和成束数据线，手可达但不占用候选的互动区。
			s.lathe(Vector3(.73,.82,-.43),[[.040,0.0],[.042,.012],[.028,.025],[0.0,.030]],12,Shaper.PAINT,Color("47535b"))
			s.path([Vector3(.73,.835,-.46),Vector3(.89,.82,-.54),Vector3(.88,.80,-.56)],.007,5,Shaper.PLAIN,DARK)
		"通信维护员","机房技术员":
			_block(s,Vector3(.72,.812,-.43),Vector3(.23,.017,.19),Color("42635a"),false,Shaper.RUG)
			s.path([Vector3(.62,.846,-.48),Vector3(.67,.855,-.40),Vector3(.78,.846,-.48)],.013,7,Shaper.SATIN_STEEL,Color("9daaad"))
			for x: float in [.62,.78]: _block(s,Vector3(x,.837,-.48),Vector3(.035,.032,.12),Color("bd8a53"),false,Shaper.PAINT)
		"审计助理","招聘助理":
			_block(s,Vector3(.72,.837,-.40),Vector3(.19,.065,.19),Color("495963"),false,Shaper.PAINT)
			_block(s,Vector3(.72,.875,-.44),Vector3(.14,.007,.055),Color("98b1a5"),false,Shaper.SCREEN)
			for row in 3:
				for col in 3:
					_block(s,Vector3(.667+col*.053,.875,-.399+row*.03),Vector3(.035,.009,.022),Color("d2d7d4"))
		"律所助理":
			for j in 3:
				_block(s,Vector3(.62+j*.069,.92,-.43),Vector3(.058,.28,.185),tint.lightened(j*.08),false,Shaper.BOARD)
				_block(s,Vector3(.62+j*.069,.96,-.331),Vector3(.041,.09,.01),Color("efe7d3"))
		"会展设计助理":
			for j in 5:
				_block(s,Vector3(.62+j*.045,.83+j*.007,-.40),Vector3(.047,.011,.16),[Color("706f9b"),Color("b96d60"),Color("d6ae5a"),Color("559491"),Color("d3d0bc")][j],false,Shaper.BOARD)
		"测绘助理":
			for j in 2:
				s.tube(Vector3(.62+j*.11,.84,-.50),Vector3(.62+j*.11,.84,-.31),.034,.034,16,Shaper.BOARD,Color("e5e2cf"),true)
	_detail_mesh = _done(s,"工位材质与机具细部",65)
	_detail_cache[role] = _detail_mesh.mesh

func _stationery() -> PlaneMesh:
	if _stationery_plane: return _stationery_plane
	# 原创小纹理，原始资料纸有纤维、复印墨线/栏格与印章区，不依赖外部素材。
	# 整个游戏只建一张贴图、一个材质、一个网格，楼层卸载后仍可由下一工位复用。
	var img := Image.create(128,160,false,Image.FORMAT_RGB8)
	for y in 160:
		for x in 128:
			var n := float(posmod(x*137+y*89+x*y*11,17)-8)/510.0
			img.set_pixel(x,y,Color(.93+n,.902+n,.827+n))
	img.fill_rect(Rect2i(10,10,108,12),Color("68848a"))
	img.fill_rect(Rect2i(10,25,108,2),Color("7d8d8a"))
	for j in 8:
		img.fill_rect(Rect2i(11,35+j*12,106,1),Color("a3aaa0"))
	for x in [11,38,88,116]:
		img.fill_rect(Rect2i(x,35,1,85),Color("a3aaa0"))
	img.fill_rect(Rect2i(84,136,31,14),Color("d5c4a5"))
	img.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture=ImageTexture.create_from_image(img)
	material.roughness=.94
	_stationery_plane=PlaneMesh.new()
	_stationery_plane.size=Vector2(.19,.239)
	_stationery_plane.material=material
	return _stationery_plane

func _source_and_archive() -> void:
	var pages := Shaper.quick()
	_block(pages,Vector3(0,0,0),Vector3(.195,.018,.245),Color("ece7d5"),false,Shaper.BOARD)
	var source_paper := pages.build("原始凭证纸页")
	source_paper.position=Vector3(-1.84,.831,-.31)
	add_child(source_paper)
	_form_mesh=MeshInstance3D.new()
	_form_mesh.name="共享凭证纸面印刷贴图"
	_form_mesh.mesh=_stationery()
	_form_mesh.position=Vector3(-1.84,.8405,-.31)
	_form_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_form_mesh.visibility_range_end=15.0
	add_child(_form_mesh)
	var folder := Shaper.quick()
	# 翻页轴在背缘，实际打开后可见原件；不添加碰撞，不妨碍拿取。
	_block(folder,Vector3(0,0,.116),Vector3(.213,.016,.248),Color("bd9c6c"),false,Shaper.BOARD)
	_block(folder,Vector3(0,.010,.14),Vector3(.15,.006,.065),Color("f0e7cc"))
	_cover=folder.build("待核凭证封皮")
	_cover.position=Vector3(-1.84,.849,-.433)
	add_child(_cover)
	var slip := Shaper.quick()
	_block(slip,Vector3(0,0,0),Vector3(.135,.009,.14),Color("eee9dd"),false,Shaper.BOARD)
	for j in 4:
		_block(slip,Vector3(0,.006,-.04+j*.023),Vector3(.101,.003,.006),Color("77818a"))
	_receipt=slip.build("检测回执")
	_receipt.position=RECEIPT_HOME
	add_child(_receipt)
	_receipt_label=_word("检测合格",Vector3(0,.009,-.035),.020,Color("39684f"),0,_receipt)
	_receipt_label.rotation.x=-PI*.5
	_receipt.hide()
	_held_receipt=MeshInstance3D.new()
	_held_receipt.name="手持检测回执"
	_held_receipt.mesh=_receipt.mesh
	add_child(_held_receipt)
	_held_receipt.hide()
	_word("检测合格",Vector3(0,.009,-.035),.020,Color("39684f"),0,_held_receipt).rotation.x=-PI*.5
	receipt_spot=Spot.make(self,Vector3(1.43,1.065,-.18),Vector3(.16,.13,.16),"取走打印回执",_take_receipt)
	receipt_spot.collision_layer=0
	_drop_receipt_spot=Spot.make(self,Vector3.ZERO,Vector3(.05,.05,.05),"放回检测回执",_drop_held_receipt)
	_drop_receipt_spot.collision_layer=0
	_archived=MeshInstance3D.new()
	_archived.name="已盖章回执"
	_archived.mesh=_receipt.mesh
	_archived.position=Vector3(-1.53,.837,-.30)
	add_child(_archived)
	_archived.hide()
	var seal := Shaper.quick()
	seal.tube(Vector3(0,.006,.042),Vector3(0,.007,.042),.022,.022,18,Shaper.PLAIN,Color("ad4542"),true)
	_archived.add_child(seal.build("验收归档章"))
	_archive_stamp=_word("已归档",Vector3(-1.53,.905,-.125),.048,Color("a9e4b0"))
	_archive_stamp.hide()
	reference_spot=Spot.make(self,Vector3(-1.84,.79,-.18),Vector3(.26,.16,.23),"",_use.bind(7))
	reference_spot.words=func() -> String:
		return "原始记录 · "+str(REFERENCE_LABELS[role]) if post.piece else "资料盘 · 先领工单"
	archive_spot=Spot.make(self,Vector3(-1.53,.79,-.18),Vector3(.26,.16,.23),"",_use.bind(8))
	archive_spot.words=func() -> String:
		if not post.piece: return "归档盘 · 已完成凭据"
		return "放入手持回执并归档" if holding_receipt() else "归档盘 · 请取打印回执" if post.piece.tested else "归档盘 · 等待检测通过"
	_word(str(REFERENCE_LABELS[role]),Vector3(-1.84,.854,-.11),.045,WHITE)
	_word("检测归档",Vector3(-1.53,.854,-.11),.045,WHITE)
	_desk_lamp=SpotLight3D.new()
	_desk_lamp.name="主管台工作灯"
	_desk_lamp.position=Vector3(-1.88,1.295,-.28)
	_desk_lamp.basis=Basis.looking_at(Vector3(.20,-1.0,-.06).normalized(),Vector3.BACK)
	_desk_lamp.spot_range=1.75
	_desk_lamp.spot_angle=42
	_desk_lamp.light_color=Color("fff1ce")
	_desk_lamp.light_energy=.65
	_desk_lamp.shadow_enabled=false
	_desk_lamp.shadow_bias=.07
	_desk_lamp.shadow_blur=.65
	_desk_lamp.distance_fade_enabled=true
	_desk_lamp.distance_fade_begin=7.0
	_desk_lamp.distance_fade_length=3.0
	_desk_lamp.light_cull_mask=IndoorLight.INDOOR
	_desk_lamp.hide()
	add_child(_desk_lamp)

# 实际拿起、交到主管台或随时放回，不锁住鼠标/移动，也不抢其他行业手持物。
func holding_receipt() -> bool:
	return _receipt_held and is_instance_valid(player.spare) and player.spare==_drop_receipt_spot

func _take_receipt() -> void:
	if not post.piece or post.piece.stage!=3 or post.piece.recorded or not _receipt.visible: return
	if player.riding or player.held or player.flying or player.locked or hands_full():
		post.say("先站稳、腾出手再取回执。")
		return
	_receipt_held=true
	player.spare=_drop_receipt_spot
	_receipt.hide()
	receipt_spot.collision_layer=0
	_held_receipt.show()
	_pose_receipt()
	refresh_order()
	post.say("回执拿好了，到主管台的归档盘留存；也可以随时放回。")

func _pose_receipt() -> void:
	var at := player.cam.global_transform*Vector3(.30,-.47,-.54)
	if player.third_person:
		at=player.global_position+Basis(Vector3.UP,player.facing())*Vector3(.26,.93,-.24)
	_held_receipt.global_transform=Transform3D(Basis(Vector3.UP,player.facing()),at)
	_held_receipt.visible=not player.riding and not player.locked
	if player.third_person and player._avatar.visible:
		player._avatar.reach(1,player._avatar.to_local(at+Vector3.UP*.025))

func _release_receipt() -> void:
	_receipt_held=false
	if is_instance_valid(player) and player.spare==_drop_receipt_spot: player.spare=null
	if _held_receipt: _held_receipt.hide()

func _drop_held_receipt() -> void:
	if not _receipt_held: return
	_release_receipt()
	if post.piece and post.piece.stage==3 and not post.piece.recorded:
		_receipt.position=Vector3(RECEIPT_HOME.x,RECEIPT_HOME.y,_receipt_target)
		_receipt.show()
		receipt_spot.collision_layer=2
		refresh_order()
		post.say("回执放回了检测台，随时可再取。")

func deposit_receipt() -> void:
	_release_receipt()
	_receipt.hide()
	receipt_spot.collision_layer=0

func _update_paperwork(order, done := false) -> void:
	if not _cover: return
	_cover_target=-1.40 if order and order.source_seen else 0.0
	if not order:
		_release_receipt()
		_receipt.hide()
		receipt_spot.collision_layer=0
		_archived.visible=done
		_archive_stamp.visible=done
		_cover.rotation.x=0.0
		_receipt.position=RECEIPT_HOME
		return
	_archived.visible=order.recorded
	_archive_stamp.visible=order.recorded
	var printing: bool=order.stage==3 and order.tested and not order.recorded and not _receipt_held
	if printing and not _receipt.visible: _receipt.position=RECEIPT_HOME
	_receipt.visible=printing
	receipt_spot.collision_layer=2 if printing else 0
	if printing: _receipt_label.text="合格 %s"%["A","B","C"][order.option]
	if not printing: _receipt.position=RECEIPT_HOME

func _tick_visuals(dt: float) -> void:
	if _receipt_held:
		if not holding_receipt() or player.riding or player.flying or player.locked: _drop_held_receipt()
		else: _pose_receipt()
	var near := player.global_position.distance_squared_to(global_position)<100
	# 低成本、确定性动画：离开后直接收敛到结果；不启动 Tween/协程或不断重建网格。
	if absf(_cover.rotation.x-_cover_target)>.0001:
		_cover.rotation.x=move_toward(_cover.rotation.x,_cover_target,dt*5.5) if near else _cover_target
	if _receipt.visible and absf(_receipt.position.z-_receipt_target)>.0001:
		_receipt.position.z=move_toward(_receipt.position.z,_receipt_target,dt*.37) if near else _receipt_target
	for i in drawers.size():
		if absf(drawers[i].position.z-_drawer_targets[i])>.0001:
			drawers[i].position.z=move_toward(drawers[i].position.z,_drawer_targets[i],dt*.65) if near else _drawer_targets[i]
	var lamp_on: bool=near and boss_in() and post.piece!=null and post.piece.stage>0
	if _desk_lamp.visible!=lamp_on: _desk_lamp.visible=lamp_on
	# 只有正工作的近处台灯投影；跟随游戏的阴影偏好，远处与空闲时不耗阴影通道。
	var use_shadow: bool=lamp_on and player.preferences.get("shadow",true)
	if _desk_lamp.shadow_enabled!=use_shadow: _desk_lamp.shadow_enabled=use_shadow
	var signal_mat := _signal.material_override as StandardMaterial3D
	if _signal.visible and post.piece and not post.piece.tested and near:
		_status_clock=fposmod(_status_clock+dt,TAU/5.0)
		signal_mat.emission_energy_multiplier=.7+.5*(.5+.5*sin(_status_clock*5.0))
	elif _visual_near or signal_mat.emission_energy_multiplier!=1.15:
		signal_mat.emission_energy_multiplier=1.15
	_visual_near=near

func _build_feedback() -> void:
	# 选中物件旁的真实光标，不挡射线。只随玩家操作出现。
	_selection = MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size=Vector3(.31,.014,.055)
	_selection.mesh=plate
	_selection.position=Vector3(0,.805,.13)
	var glow := StandardMaterial3D.new()
	glow.albedo_color=IN_ACTIVE
	glow.emission_enabled=true
	glow.emission=IN_ACTIVE
	glow.emission_energy_multiplier=1.2
	_selection.material_override=glow
	add_child(_selection)
	_selection.hide()
	_signal=MeshInstance3D.new()
	var led := SphereMesh.new()
	led.radius=.024
	led.height=.048
	_signal.mesh=led
	_signal.position=Vector3(1.34,1.19,-.236)
	_signal.material_override=glow.duplicate()
	add_child(_signal)
	_signal.hide()
	for i in 3:
		var l := _word("",Vector3(-.58+i*.43,1.115,-.21),.031,Color("c4e5df"))
		if role not in ["程序员","通信维护员","机房技术员","会展设计助理"]: l.position.y=.94; l.position.z=.025
		_equipment_screens.append(l)

func _update_feedback(order) -> void:
	_selected_part=-1 if not order or order.stage<2 else order.option
	_selection.visible=_selected_part>=0
	if _selected_part>=0:
		_selection.position.x=-.58+_selected_part*.43
	_signal.visible=order!=null
	var mat := _signal.material_override as StandardMaterial3D
	mat.emission=IN_OK if order and order.tested else IN_ACTIVE
	mat.albedo_color=mat.emission
	mat.emission_energy_multiplier=1.15
	_update_paperwork(order)
	for i in 3:
		var label := _equipment_screens[i]
		label.text=["A","B","C"][i]
		if order and order.source_seen and role in ["通信维护员","机房技术员"]:
			label.text="异常" if i==order.correct and not (order.replaced and order.option==i) else "正常"
		elif order and order.source_seen:
			label.text="已选" if i==_selected_part else ["A","B","C"][i]
		label.modulate=IN_BAD if label.text=="异常" else IN_OK if label.text=="正常" or (order and order.tested and i==_selected_part) else Color("c4e5df")

func build() -> void:
	_table()
	_word(role+"　·　工作单",Vector3(.12,1.955,-.49),.089,Color("d6e5ed"))
	_word("工服",Vector3(1.82,1.47,-.38),.12,Color("263b45"))
	var locker := Spot.make(self,Vector3(1.82,0,-.36),Vector3(.45,1.8,.13),"",post.locker)
	locker.words = post.locker_words
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.56),Vector3(-1.53,1.55,-.08)),"招 "+role,"8:00—19:00\n满18　按件结薪\n找当班师傅")
	_chief(_person(false,Order.ROLES[role][3],39,567),Vector3(-1.68,0,-.93),PI)
	note = _word("",Vector3(.05,1.61,-.49),.082,Color("e2efed"))
	note.outline_size = 8
	board = _word("",Vector3(.04,1.235,-.49),.072,Color("f7e6aa"))
	board.outline_size = 8
	result = _word("",Vector3(1.15,1.04,-.230),.064,Color("bbf2c0"))
	result.outline_size = 4
	var xs := [-1.03,-.58,-.15,.28,1.12,1.43]
	for i in 6:
		var sx: float = xs[i]
		var extent := Vector3(.28,.24,.28) if i in [0,4,5] else Vector3(.37,.4,.34)
		var spot := Spot.make(self,Vector3(sx,.80,-.02 if i in [0,4,5] else -.13),extent,"",_use.bind(i))
		spot.words = _prompt.bind(i)
		buttons.append(spot)
		labels.append(_word(["读单","A","B","C","检测","交付"][i],Vector3(sx,.83,.16),.074,WHITE))
		var mark := MeshInstance3D.new()
		mark.mesh = _shared_indicator()
		mark.position = Vector3(sx,.91,.11)
		add_child(mark)
		lights.append(mark)
		_light(i,IN_IDLE)
	if spare_part:
		var snap := Spot.make(self,Vector3(.72,.8,-.07),Vector3(.28,.22,.30),"",_use.bind(6))
		snap.words = _prompt.bind(6)
		buttons.append(snap)
		labels.append(_word("备用件",Vector3(.72,.83,.16),.074,WHITE))
		var mark := MeshInstance3D.new()
		mark.mesh=_shared_indicator()
		mark.position=Vector3(.72,.94,.11)
		add_child(mark)
		lights.append(mark)
	var lamp := _lamp(Vector3(.1,2.42,-.14),3.6,.82)
	lamp.light_color=Color("e1ecff")
	_source_and_archive()
	_build_feedback()
	clear_order(false)

func _shared_indicator() -> BoxMesh:
	if _indicator_box == null:
		_indicator_box=BoxMesh.new()
		_indicator_box.size=Vector3(.075,.035,.045)
	return _indicator_box

func _light(i: int,color: Color) -> void:
	if not _indicator_materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color=color
		m.emission_enabled=true
		m.emission=color
		m.emission_energy_multiplier=1.1
		_indicator_materials[color]=m
	if lights[i].material_override!=_indicator_materials[color]:
		lights[i].material_override=_indicator_materials[color]

func _prompt(i: int) -> String:
	if not post.piece: return "工作台 · 先找值班师傅"
	var order = post.piece
	if i==6: return "更换备用线" if role=="通信维护员" else "更换备用硬盘"
	if i in [1,2,3] and not order.source_seen: return "尚未核对原始记录"
	if i==5 and not order.recorded: return "交付前先核验并归档检测回执"
	return ["读取工单",order.alternatives[0],order.alternatives[1],order.alternatives[2],"运行检测","交付验收"][i]

func _use(i: int) -> void:
	if not post.piece: return post.say("先找值班师傅试工。")
	post.piece.use(i)

func refresh_order(npc_order = null) -> void:
	var order = npc_order if npc_order!=null else post.piece
	if not order: return
	board.text = order.step()
	note.text = order.displayed_ticket() if order.stage>0 else "工单已到 · 读左侧纸夹"
	var longest := 1
	for line in note.text.split("\n"): longest=maxi(longest,line.length())
	note.pixel_size=minf(.084,2.25/float(longest))/64.0
	result.text = ("通过" if order.tested else "失败") if order.proof.begins_with("检测") or order.proof.begins_with("核验") or order.proof.begins_with("单元") else "待检测"
	if order.proof != "": board.text = order.proof + "\n" + board.text
	for i in 3: labels[i+1].text = order.alternatives[i] if order.source_seen else "ABC"[i]
	for i in lights.size():
		var c := IN_IDLE
		if order.stage == 0 and i == 0 or order.stage == 1 and order.source_seen and i in [1,2,3] or order.stage == 2 and i == 4 and (not order.needs_part() or order.replaced): c = IN_ACTIVE
		if order.stage == 3 and order.recorded and i == 5: c = IN_OK
		if i == 6: c = IN_OK if order.replaced else IN_ACTIVE if order.stage==2 else IN_IDLE
		if i == order.option+1 and order.option>=0: c = IN_OK if order.tested else (IN_BAD if order.stage == 1 else IN_ACTIVE)
		if i in [1,2,3] and role in ["机房技术员","通信维护员"] and order.source_seen and order.option < 0: c = IN_BAD if i == order.correct+1 else IN_OK
		_light(i,c)
	_refresh_parts(order)
	_update_feedback(order)

func _refresh_parts(order) -> void:
	if not spare_part: return
	for i in drawers.size():
		_drawer_targets[i]=.13 if order and order.option==i and order.stage==2 and not order.replaced else -.016
		if not order: drawers[i].position.z=_drawer_targets[i]
	spare_part.visible = not order or not order.replaced
	patch_line.hide()
	if role=="通信维护员" and order and order.replaced and order.option>=0:
		var x: float = -.58 + float(order.option)*.43
		if not _patch_cache.has(order.option):
			var s := Shaper.quick()
			s.path([Vector3(x,.96,.035),Vector3(x,.87,.12),Vector3(.70,.85,.12),Vector3(.72,.84,-.1)],.017,7,Shaper.PLAIN,Color("db9250"))
			_patch_cache[order.option]=s.mesh()
		patch_line.mesh=_patch_cache[order.option]
		patch_line.show()

func clear_order(done: bool) -> void:
	if not board: return
	note.text = "工作单已交付" if done else "找当班师傅领工单"
	board.text = "下一件待派发" if done else "先试一件 · 柜子换工服"
	result.text = "验收通过" if done else "待机"
	for i in 3: labels[i+1].text = "ABC"[i]
	for i in lights.size(): _light(i, IN_OK if done and i == 5 else IN_IDLE)
	_refresh_parts(null)
	_update_feedback(null)
	_update_paperwork(null,done)

func trial() -> Node: return next_piece() if boss_in() else null
func next_piece() -> Node:
	ilm_crew.cancel()
	if not boss_in(): return null
	var p := Order.new()
	p.setup(role,serial+post.row().count,post.today())
	serial += 1
	return p
func geared(on: bool) -> void:
	if not on and not post.piece: _update_paperwork(null)

func depart() -> void:
	ilm_crew.cancel()
	if _leaving: return
	_leaving = true
	if _registered:
		if post.duty: post.leave("已离开楼层，工服还给同事，工资仍记在账上")
		elif post.piece: post._abandon()
		if hud.asks.visible and hud.asks.who == boss: hud.asks.close()
		world.city.units.erase(self)
		_registered = false

func _exit_tree() -> void:
	if ilm_crew.active(): ilm_crew.cancel()
	if _receipt_held: _release_receipt()
	if _registered and is_instance_valid(world) and is_instance_valid(world.city): world.city.units.erase(self)

func _idle(a: Node3D, t: float) -> void:
	if player.global_position.distance_squared_to(global_position)>144: return
	# 主管空闲时看资料和拨记录本，不产生工资或自动代替玩家操作。
	a.head.rotation.x=-.35
	a.reach(0,Vector3(-.13,.99,-.38))
	a.reach(1,Vector3(.12+.045*sin(t*1.5),1.0+.012*absf(sin(t*2.0)),-.38))

func _physics_process(dt: float) -> void:
	if not _registered or _leaving: return
	# 近处保持会话/领薪响应，远处只更新营业状态和静态坐姿，避免多人骨骼每帧重算。
	if player.global_position.distance_squared_to(global_position)<225 or _look>=0 or _paying>0:
		_chief_refresh=0.0
		_tick_chief(dt)
	else:
		_chief_refresh+=dt
		if _chief_refresh>=.5:
			_tick_chief(_chief_refresh)
			_chief_refresh=0.0
	ilm_crew.tick(dt,player.global_position.distance_squared_to(global_position)<225)
	_tick_visuals(dt)
	if (post.duty or post.trying) and not boss_in():
		if post.duty: post.leave()
		elif post.piece: post._abandon()
