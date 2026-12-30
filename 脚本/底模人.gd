extends Node3D
## 用 VRoid 底模转出来的人（工具/底模转换.py），套在一个 旅人.gd 外面：动作照旧由旅人算，这里每帧让骨骼去跟旅人的手脚。
## 手腕、脚踝跟到同样的位置，胳膊腿的弯曲按底模自己的骨长重新解，所以拿东西、坐下、走路都不用另写。
const HEAD := 1.14    # 头比底模原来的大一点，和游戏里别人站一起不显小
const SOLID := preload("res://着色器/头像.gdshader")
const CLEAR := preload("res://着色器/头像透明.gdshader")
const EDGE := preload("res://着色器/头像描边.gdshader")
const SHINE := preload("res://资源/底模/女生_高光.png")
const TWINS := preload("res://资源/底模/双马尾.glb")
const GIRL := preload("res://资源/底模/女生.glb")
const BOY := preload("res://资源/底模/男生.glb")
const WOMAN := preload("res://资源/底模/成年女.glb")
const MAN := preload("res://资源/底模/成年男.glb")
## 中学生的模型，前一个是女生。校服、头发、脸都照 参考模型/ 里原样，不染色
const PUPILS := {"初中":[preload("res://资源/底模/初中女.glb"),preload("res://资源/底模/初中男.glb")],
	"高中":[preload("res://资源/底模/高中女.glb"),preload("res://资源/底模/高中男.glb")]}
const SLEEVES := {"初中":[Color("e9eaee"),Color("23262f")],"高中":[Color("d8c4a4"),Color("d8c4a4")]}  # 第一人称看见的袖子
const WRINKLE := preload("res://资源/底模/皱纹.png")
const Kin := preload("res://脚本/亲人造型.gd")
const DROP := .985    # 女的衣服整件压低一点，领口才落在底模的脖子根
const BOY_SHINE := preload("res://资源/底模/男生_高光.png")
const BASE_SKIN := Color("f0c09b")  # 底模的肤色当作这个，别的肤色按比例调
const TURN := Basis(Vector3.UP,PI)  # 底模面向 +Z，游戏里的人面向 -Z
var SIZE := 1.04      # 男生的底模本来就高，少放大一点
var boy := false
var school := ""      # 初中、高中，空的就是小学生的模型
var adult := false    # 大人：衣服按职业另做，上身跟着整个转，不一节一节弯
var look := {}
var _model: Node3D
var _carried := []    # [网格, 跟着哪根骨头]
var grips := []       # 骑车时两只手要握住的地方（旅人坐标）；空的就跟着旅人的手走
const PALM := .06     # 手腕到掌心
var tucked := false   # 盖着被子躺下：裙摆和鞋收起来，免得戳穿被子
var point := {}       # 伸出一根食指：{i 哪只手, at 食指中段落在哪, dir 指向哪}，旅人坐标；空的就是平常的手
var _pointer: MeshInstance3D   # 底模的手指不能单独动，伸手指时换上这只
const KNUCKLE := .132 # 手腕到食指中段
var _flap: Array[MeshInstance3D] = []  # 蹲下时跟着两条大腿的裙片
var who: Node3D
var face: MeshInstance3D
var bones: Skeleton3D
var _locks := []  # 带「短发」变形的网格
var _skirt: MeshInstance3D   # 带「坐下」变形的裙子
var _rest := {}
var _now := {}
var _id := {}
var _last := []
var _seen := VisibleOnScreenNotifier3D.new()
var _turn := randi()%8
static var _paints := {}  # 一样的材质大家共用
var _smile := {"Fcl_MTH_Fun":.6,"Fcl_BRW_Fun":.6}

static func _skin_tint(tone: Color) -> Color:
	return Color(minf(1.1,tone.r/BASE_SKIN.r),minf(1.1,tone.g/BASE_SKIN.g),minf(1.1,tone.b/BASE_SKIN.b))

## actor 是已经放进场景的 旅人.gd；hair、skin 不给就用底模本来的颜色
func wear(actor: Node3D, hair := Color.TRANSPARENT, tone := BASE_SKIN, short := 0.0) -> void:
	var skin := _skin_tint(tone)
	who = actor
	look = actor.look
	boy = actor.male and look.is_empty()
	adult = not look.is_empty()
	school = "" if adult else actor.school
	if adult: SIZE = 1.0 if look.woman else .95
	if boy:
		SIZE = .97
		_smile["Fcl_BRW_Sorrow"] = .4  # 剑眉压得低，放平一点才不凶
	who.add_child(self)
	process_priority = 100
	_watch()
	var twins: bool = actor.style == "双马尾" and school != "高中"  # 双马尾那位穿的也是水手服，和初中女生是一套
	var model: Node3D = ((WOMAN if look.woman else MAN) if adult else PUPILS[school][int(boy)] if school and (boy or not twins) else BOY if boy else TWINS if twins else GIRL).instantiate()
	add_child(model)
	_model = model
	model.transform = Transform3D(TURN.scaled(Vector3.ONE*SIZE),Vector3.ZERO)
	bones = model.find_children("*","Skeleton3D",true,false)[0]
	for i in bones.get_bone_count():
		var key := bones.get_bone_name(i).trim_prefix("J_Bip_")
		_id[key] = i
		_rest[key] = bones.get_bone_global_rest(i)
	for m: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		m.custom_aabb = AABB(Vector3(-1,-.6,-1),Vector3(2,2.8,2))
		if m.find_blend_shape_by_name("Fcl_EYE_Close") >= 0: face = m
		if m.find_blend_shape_by_name("短发") >= 0: _locks.append(m)
		if m.find_blend_shape_by_name("坐下") >= 0: _skirt = m
		# 无渲染设备时保留骨架和表情，跳过材质覆盖。
		if DisplayServer.get_name() == "headless" or (look.get("underwear",false) and m.name == "Body"): continue
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			m.set_surface_override_material(i,_paint(old,hair,skin,_dye(old.resource_name,m.name)))
			if "Hair_00" in old.resource_name: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 发丝的影子落在脸上太碎
	mood({})
	cut(short)
	follow()

func _watch() -> void:
	add_child(_seen)
	_seen.aabb = AABB(Vector3(-1,-.6,-1),Vector3(2,2.8,2))

## 换了地方（下车、回家）：旧的 _seen 离开过场景就不再报「在画面里」，人会定格在上一个姿势，得换个新的
func _enter_tree() -> void:
	if who == null or _seen.get_parent() != self: return
	_seen.queue_free()
	_seen = VisibleOnScreenNotifier3D.new()
	_watch.call_deferred()
	_last = []

## 近处每帧都跟，远了隔几帧，画面外的不跟
const Pace := preload("res://脚本/稳帧.gd")
var _gap := 1

## 人群在骨架更新之前同步手脚。两边要用同一个错峰序号，否则隔帧时会错过新姿势。
func pose_due() -> bool:
	return _gap == 1 or _last.is_empty() or (Engine.get_process_frames()+_turn)%_gap == 0

func _process(_dt: float) -> void:
	# 藏起来以后 _seen 不会再报「在画面里」，所以重新露面不能等它，要先跟上再说
	var back: bool = not visible and is_instance_valid(who) and who.body.visible
	if _last and not back:
		if not pose_due(): return
		_gap = 1
		if not _seen.is_on_screen(): return
		var cam := get_viewport().get_camera_3d()
		var far := cam.global_position.distance_to(global_position) if cam else 0.0
		_gap = 1 if far < 6 else 2 if far < 12 else 4
		if _gap > 1 and Pace.thrifty: _gap *= 2  # 帧率上限高，一帧短，隔的时间还是一样长
	follow()

## 大人的布料染什么色。透明表示不染
func _dye(title: String, part: String) -> Color:
	if not "CLOTH" in title: return Color.TRANSPARENT
	if school:
		if not who.outerwear and ("Tops" in title or "Onepiece" in title): return who.coat
		return Color.TRANSPARENT
	if not adult:
		if "Tops" in title or "Onepiece" in title: return who.coat
		if "Bottoms" in title: return who.pants
		return Color.TRANSPARENT
	return look.trim if "Tie" in title else (look.color if part == "Torso" else look.sleeve) if "Tops" in title else look.shoe_color if "Shoes" in title else look.pants

func _paint(old: BaseMaterial3D, hair: Color, skin: Color, dye := Color.TRANSPARENT) -> ShaderMaterial:
	var title := old.resource_name
	var key := [old.get_instance_id(),hair if "HAIR" in title or "Brow" in title else null,skin if "SKIN" in title else null,dye,[_age(),look.beard] if adult and "Face_00" in title else null]
	var kept: WeakRef = _paints.get(key)
	if kept and kept.get_ref(): return kept.get_ref()
	var m := ShaderMaterial.new()
	var layer := ["EyeIris","EyeHighlight","FaceEyeline","FaceEyelash","FaceBrow"].find_custom(func(k): return k in title)
	m.shader = SOLID if layer < 0 else CLEAR
	m.render_priority = layer+1
	m.set_shader_parameter("paint",old.albedo_texture)
	var part := 1 if "HAIR" in title else 0 if "SKIN" in title else 3 if "Mouth" in title else 5 if "CLOTH" in title else 4 if layer in [2,3] else 2
	m.set_shader_parameter("part",part)
	if hair.a > 0 and (part == 1 or "Brow" in title):
		m.set_shader_parameter("tint",hair)
		m.set_shader_parameter("recolor",1.0)
	elif part == 0:
		m.set_shader_parameter("tint",skin)
		if adult and "Face_00" in title:
			m.set_shader_parameter("wrinkle",WRINKLE)
			m.set_shader_parameter("old",_age())
			m.set_shader_parameter("beard",look.hair.lightened(.06))
			m.set_shader_parameter("whisker",{"胡茬":Vector2(.75,0),"八字胡":Vector2(.35,.9),"山羊胡":Vector2(.2,.95)}.get(look.beard,Vector2.ZERO))
	elif dye.a > 0:
		m.set_shader_parameter("tint",dye)
		m.set_shader_parameter("recolor",2.0 if "Shoes" in title else 1.0)
	if part in [0,1,5]:
		var line := ShaderMaterial.new()
		line.shader = EDGE
		line.set_shader_parameter("paint",old.albedo_texture)
		line.set_shader_parameter("ink",Color("9a5f50"))
		if part == 1:
			line.set_shader_parameter("ink",(hair if hair.a > 0 else Color("6b4636")).darkened(.45))
			line.set_shader_parameter("back",.05)
			line.set_shader_parameter("width",.8)
			if not boy or school: m.set_shader_parameter("shine",SHINE)
			elif "Hair_00" in title: m.set_shader_parameter("shine",BOY_SHINE)
		elif part == 5:
			line.set_shader_parameter("ink",Color("55556a"))
			line.set_shader_parameter("back",.006)
		m.next_pass = line
	if _paints.size() > 256: _paints.clear()
	_paints[key] = weakref(m)
	return m

## 三十出头还看不出，六十以后皱纹就深了
func _age() -> float: return snappedf(smoothstep(38,68,look.age),.1) if adult else 0.0

var skin_material: ShaderMaterial
var _body_material: ShaderMaterial
# 只取成年底模的皮肤表面，保留原来的蒙皮权重，去掉同一网格里的鞋。
static var _inner_mesh := {}
func _underwear(body_mesh: MeshInstance3D) -> void:
	var woman: bool = look.woman
	if not _inner_mesh.has(woman):
		var source := body_mesh.mesh
		var surface := 0
		for i in source.get_surface_count():
			if "Body_00_SKIN" in source.surface_get_material(i).resource_name: surface = i
		var arrays := source.surface_get_arrays(surface)
		var coords := PackedVector2Array()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var v := vertices[i]
			coords.append(Vector2(absf(v.x),v.y))
			# 女底模原有腰腹收进新躯干，重合区只留在腰带下方。
			if woman and v.y > .988 and v.y < 1.15 and absf(v.x) < .18:
				var inset := .32*smoothstep(.988,1.025,v.y)
				vertices[i] = v.lerp(Vector3(0,v.y,.022),inset)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = coords
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		_inner_mesh[woman] = shape
	body_mesh.mesh = _inner_mesh[woman]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://着色器/贴身衣物.gdshader")
	mat.set_shader_parameter("woman",woman)
	# 与脸部共用肤色倍率和底模脸颊的基础色。
	mat.set_shader_parameter("tint",_skin_tint(look.skin))
	mat.set_shader_parameter("fabric",Color("497679") if woman else Color("344564"))
	body_mesh.material_override = mat
	_body_material = mat
	skin_material = mat.duplicate()
	skin_material.set_shader_parameter("plain",true)

func _skin_part(shape: Mesh, bone: String, waistband := false) -> void:
	var mesh := _hang(shape)
	mesh.material_override = _body_material if waistband else skin_material
	_carried.append([mesh,bone,1.0])

# 底模裁掉了上衣下的网格，沿绑定姿势补齐，分别挂在胸、上臂和小臂。
func _inner_body() -> void:
	var f := Kin.new()
	var skin: Color = look.skin
	var woman: bool = look.woman
	var rows := [[.96,.124,.085,-.008],[.988,.12,.084,-.014],
		[1.008,.116,.083,-.019],[1.045,.109,.081,-.025],[1.08,.109,.082,-.025],
		[1.125,.116,.085,-.021],[1.17,.124,.087,-.011],[1.23,.135,.091,-.004],
		[1.28,.138,.087,-.002],[1.32,.129,.072,.012],
		[1.345,.097,.054,.022],[1.37,.048,.046,.028]] if woman else [
		[1.045,.114,.073,0],[1.105,.139,.095,0],[1.18,.15,.104,0],
		[1.27,.17,.109,0],[1.33,.182,.098,.006],[1.365,.17,.079,.015],
		[1.39,.12,.064,.023],[1.418,.056,.05,.03]]
	if woman:
		f.fitted_torso(rows,skin)
	else:
		f.loft(rows,skin,f.SKIN)
	_skin_part(f.mesh(),"C_UpperChest",woman)
	if woman:
		f = Kin.new()
		f.bra(rows,Color("497679"))
		_carried.append([_hang(f.mesh()),"C_UpperChest",1.0])
	for side in ["L_","R_"]:
		for pair in [["UpperArm","LowerArm"],["LowerArm","Hand"]]:
			var a: Vector3 = TURN*_rest[side+pair[0]].origin*SIZE
			var b: Vector3 = TURN*_rest[side+pair[1]].origin*SIZE
			var upper: bool = pair[0] == "UpperArm"
			var r := (.048 if woman else .06) if upper else (.036 if woman else .041)
			var end := (.036 if woman else .041) if upper else .018
			f = Kin.new()
			f.ell(a,Vector3.ONE*r,20,12,f.SKIN,skin)
			if not upper:
				b = a.lerp(b,.86)
				f.ell(b,Vector3.ONE*end,16,8,f.SKIN,skin)
			f.tube(a,b,r,end,20,f.SKIN,skin)
			_skin_part(f.mesh(),side+pair[0])

func dress(m: Dictionary) -> void:
	var other: bool = look.style in ["长直发","麻花辫","马尾","大波浪","碎发"]
	var none: bool = look.style in ["寸头","秃顶"]
	var own := Kin.ready_made(look)
	var wide := {"Torso":own,"Tie":own and "领带" in look.gear,"Cuff":look.sleeves == "长","BareArm":look.sleeves != "长","Bottom":look.legs != "裙",
		"Hair":not other and not none,"OtherHair":other,"CapTop":look.style != "秃顶"}
	for part: MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
		if look.get("underwear",false):
			if part.name == "Body": _underwear(part)
			if part.name in ["Torso","Tie","Sleeve","Cuff","BareArm","Bottom"]:
				part.hide()
				continue
		if wide.has(String(part.name)): part.visible = wide[String(part.name)]
		var tuck := part.find_blend_shape_by_name("收肩")
		if tuck >= 0: part.set_blend_shape_value(tuck,0.0 if own else 1.0)
	cut(.25 if other else {"波波头":0.0,"短发":1.0,"卷发":.7}.get(look.style,.9))
	var hat: MeshInstance3D = who.hair_and_hat
	hat.layers = 1
	hat.reparent(self,false)
	_carried.append([hat,"C_Head",1.0])
	var drop := DROP if look.woman else 1.0
	_carried.append([_hang(m.garment),"C_UpperChest",drop])
	if look.get("underwear",false): _inner_body()
	if look.legs == "裙":
		_carried.append([_hang(m.skirt),"C_UpperChest",drop])
		for i in 2: _flap.append(_hang(m.split))
	_last = []
	follow()

## 头盔这类另外做的东西挂到头上，跟着低头、转头。part 按成年男的头做，女的头矮一截
func crown(part: Node3D) -> void:
	var holder := Node3D.new()
	add_child(holder)
	part.reparent(holder,false)
	part.position = Vector3(0,-0.055 if look.woman else 0.0,0)
	_carried.append([holder,"C_Head",1.0])
	_last = []
	follow()

func _hang(shape: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	add_child(part)
	return part

func _carry() -> void:
	var back := _model.transform.affine_inverse()
	for c in _carried: c[0].transform = _model.transform*(_now[c[1]]*(_rest[c[1]] as Transform3D).affine_inverse())*back*Transform3D(Basis.from_scale(Vector3(1,c[2],1)),Vector3.ZERO)
	if not _flap: return
	var bent: bool = not who.skirts[0].visible
	_carried[2][0].visible = not bent and not tucked
	for i in 2:
		_flap[i].visible = bent and not tucked
		_flap[i].transform = _model.transform*(_now[["L_UpperLeg","R_UpperLeg"][i]] as Transform3D)*Transform3D(TURN,Vector3.ZERO)

## 头发剪多短：0 是底模的长发，1 齐肩
func cut(short: float) -> void:
	for m in _locks: m.set_blend_shape_value(m.find_blend_shape_by_name("短发"),short)

func mood(values: Dictionary) -> void:
	for i in face.get_blend_shape_count(): face.set_blend_shape_value(i,0)
	for k in _smile: face.set_blend_shape_value(face.find_blend_shape_by_name(k),_smile[k])
	for k in values: face.set_blend_shape_value(face.find_blend_shape_by_name(k),values[k])

# ───────── 跟动作 ─────────
# 下面都在骨架自己的坐标里算：旅人的方向和位置先转过来。turn 是相对底模站姿转了多少

func _dir(d: Vector3) -> Vector3: return TURN.inverse()*d
func _spin(b: Basis) -> Basis: return TURN.inverse()*b.orthonormalized()*TURN
func _at(p: Vector3) -> Vector3: return TURN.inverse()*p/SIZE

func _put(key: String, parent: String, turn: Basis, at = null, big := 1.0) -> void:
	var up: Transform3D = _now[parent] if parent else Transform3D.IDENTITY
	var rest: Transform3D = _rest[key]
	var origin: Vector3 = at if at != null else up*((_rest[parent] as Transform3D).affine_inverse()*rest.origin)
	var now := Transform3D((turn*rest.basis.orthonormalized()).scaled(Vector3.ONE*big),origin)
	_now[key] = now
	bones.set_bone_pose(_id[key],up.affine_inverse()*now if parent else now)  # 直接写相对上一节的姿势，set_bone_global_pose 每次都要重算整条链

## 从 a 出发、两段骨头够到 b，pole 是肘或膝往哪边拐。返回中间关节和末端
func _solve(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := b-a
	var l := clampf(d.length(),absf(l1-l2)+.02,(l1+l2)*.999)
	var n := d.normalized()
	var side := pole.slide(n).normalized()
	var x := (l*l+l1*l1-l2*l2)/(2*l)
	return [a+n*x+side*sqrt(maxf(0,l1*l1-x*x)),a+n*l]

func _span(a: String, b: String) -> float: return (_rest[a].origin as Vector3).distance_to(_rest[b].origin)

## 骨头从 from 指到 to 时该怎么转：先从 T 字姿势垂下来，再偏到要的方向，手心始终朝着身体
func _aim(side: int, from: Vector3, to: Vector3, trunk: Basis) -> Basis:
	var hang := trunk*Basis(Vector3.BACK,-side*PI/2)
	return Basis(Quaternion((trunk*Vector3.DOWN).normalized(),(to-from).normalized()))*hang

func follow() -> void:
	if who == null or not is_instance_valid(who): return
	visible = who.body.visible
	if not is_visible_in_tree() and _last: return
	# 坐着听课的人一动不动，姿势没变就不重算
	var now := [who.body.transform,who.head.basis,who.scale.y,who.eyes[0].scale.y,who.eyes[1].scale.y]
	now.append_array([point.duplicate(),tucked])
	for i in 2: now.append_array([who.legs[i].transform,who.knees[i].transform,who.boots[i].transform,who.hands[i].position,who.arms[i].position])
	if now == _last: return
	_last = now
	# 腿比旅人长一点，站着时胯抬高；坐着蹲着时大腿放平了，胯还在原来的高度
	var stand := 0.0
	for leg in who.legs: stand += maxf(0,leg.basis.y.y)*.5
	var hip_y: float = (who.legs[0].position.y+who.legs[1].position.y)*.5
	var trunk := _spin(who.body.basis)
	var thigh: Transform3D = _rest["L_UpperLeg"]
	var lift := maxf(0,thigh.origin.y*SIZE-who.HIP.y)*stand
	var base: Vector3 = _at(Vector3(0,hip_y+lift,0))-Vector3(0,thigh.origin.y,0)
	_put("C_Hips","",Basis.IDENTITY.slerp(trunk,1.0 if adult else .25),(_rest["C_Hips"] as Transform3D).origin+base)
	_put("C_Spine","C_Hips",trunk if adult else Basis.IDENTITY.slerp(trunk,.55))
	_put("C_Chest","C_Spine",trunk if adult else Basis.IDENTITY.slerp(trunk,.85))
	_put("C_UpperChest","C_Chest",trunk)
	var head := _spin(who.body.basis*who.head.basis)
	_put("C_Neck","C_UpperChest",trunk.slerp(head,.4))
	_put("C_Head","C_Neck",head,null,1.10 if adult else (1.2 if boy else HEAD)*lerpf(1.24,1.0,smoothstep(.68,.95,who.scale.y)))  # 个子小的孩子头显得大
	for i in 2:
		var side := 1 if i == 0 else -1  # 骨架坐标里，i 为 0 的那只在 +X
		var s := "L_" if i == 0 else "R_"
		# 腿
		var from: Vector3 = _now["C_Hips"]*((_rest["C_Hips"] as Transform3D).affine_inverse()*(_rest[s+"UpperLeg"] as Transform3D).origin)
		var leg: Node3D = who.legs[i]
		var shin: Transform3D = leg.transform*who.knees[i].transform
		var sole: Transform3D = shin*who.boots[i].transform
		var ankle: Vector3 = (_rest[s+"Foot"] as Transform3D).origin
		var heel := _at(sole.origin)
		heel.x += (from.x-_at(leg.position).x)  # 两腿的间距按底模的来
		heel += _spin(sole.basis)*Vector3(0,ankle.y-who.Gait.ANKLE/SIZE,0)
		heel.z += ankle.z+.13*smoothstep(.35,.0,leg.basis.y.y)  # 小腿长，坐着时脚往前伸一点，膝盖才不翘
		var knee: Vector3 = _dir(-leg.basis.z)+Vector3.BACK*.02
		var q := _solve(from,heel,_span(s+"UpperLeg",s+"LowerLeg"),_span(s+"LowerLeg",s+"Foot"),knee)
		var flat := _dir(leg.basis.x)*-1.0
		_put(s+"UpperLeg","C_Hips",_limb(from,q[0],flat),from)
		_put(s+"LowerLeg",s+"UpperLeg",_limb(q[0],q[1],flat),q[0])
		_put(s+"Foot",s+"LowerLeg",_spin(sole.basis),q[1],.001 if tucked else 1.0)
		if _id.has(s+"ToeBase"): _put(s+"ToeBase",s+"Foot",_spin(sole.basis))
		# 胳膊：够得着就准准地放到旅人手腕的位置，够不着（垂着手的时候）就朝同一个方向伸直
		_put(s+"Shoulder","C_UpperChest",trunk*Basis(Vector3.BACK,-side*.14))
		var arm: Vector3 = _now[s+"Shoulder"]*((_rest[s+"Shoulder"] as Transform3D).affine_inverse()*(_rest[s+"UpperArm"] as Transform3D).origin)
		var l1 := _span(s+"UpperArm",s+"LowerArm")
		var l2 := _span(s+"LowerArm",s+"Hand")
		var wrist := _at(who.hands[i].position)
		var own: Vector3 = _at(who.body.transform*Vector3((i*2-1)*who.shoulder,1.28,0))
		var exact := wrist-arm
		var way: Vector3 = exact.lerp(wrist-own,smoothstep(.85,1.25,exact.length()/(l1+l2)))
		var most := l1+l2
		# 垂着手时往外让开一点，别插进衣服里
		var aside := trunk*Vector3(side,0,0)
		var out := way.normalized().dot(aside)
		way += aside*maxf(0,.27-out)*way.length()*smoothstep(.85,1.1,exact.length()/most)*smoothstep(.5,.9,-way.normalized().dot(trunk*Vector3.UP))
		var reach := way.length()
		if reach > most*.82: reach = most*(.82+.165*(1-exp(-(reach/most-.82)/.165)))
		if grips:  # 握车把：掌心要正好落在把上，胳膊不留余量
			way = _at(grips[i])-arm
			reach = minf(way.length()-PALM/SIZE,most*.999)
		var pointing: bool = not point.is_empty() and point.i == i
		if pointing:   # 手指要正好伸到那儿，胳膊不留余量
			way = _at(point.at-point.dir*KNUCKLE)-arm
			reach = minf(way.length(),most*.999)
		var pole: Vector3 = _at(who.arms[i].transform.origin*2-who.body.transform*Vector3((i*2-1)*who.shoulder,1.28,0))-(own+wrist)*.5
		q = _solve(arm,arm+way.normalized()*reach,l1,l2,pole+Vector3(0,-.001,-.002))
		_put(s+"UpperArm",s+"Shoulder",_aim(side,arm,q[0],trunk),arm)
		_put(s+"LowerArm",s+"UpperArm",_aim(side,q[0],q[1],trunk),q[0])
		_put(s+"Hand",s+"LowerArm",_aim(side,q[0],q[1],trunk),q[1],.001 if pointing else 1.0)
		if pointing: _show_pointer(i,_model.transform*(q[1] as Vector3))
	if _pointer: _pointer.visible = not point.is_empty()
	_carry()
	if _skirt: _skirt.set_blend_shape_value(_skirt.find_blend_shape_by_name("坐下"),smoothstep(.2,.9,1-maxf(who.legs[0].basis.y.y,who.legs[1].basis.y.y)))
	var shut := 1-smoothstep(.0045,.030,who.eyes[0].scale.y)
	face.set_blend_shape_value(face.find_blend_shape_by_name("Fcl_EYE_Close"),shut)

func _show_pointer(i: int, wrist: Vector3) -> void:
	if _pointer == null:
		_pointer = _hang(null)
		_pointer.layers = 1
	if _pointer.get_meta("side",-1) != i:
		var f := Kin.new(look) if adult else preload("res://脚本/人物造型.gd").new()
		f.pointing(i*2-1,look.skin if adult else who.skin_tone)
		_pointer.mesh = f.mesh()
		_pointer.set_meta("side",i)
	var y: Vector3 = -point.dir
	var z := Vector3.UP.slide(y).normalized()   # 手背朝上
	_pointer.transform = Transform3D(Basis(y.cross(z),y,z),wrist)

## 食指中段这会儿真正在哪（世界坐标）。胳膊够不着时和 point.at 对不上
func fingertip() -> Vector3: return _pointer.global_transform*Vector3(0,-KNUCKLE,0)

## 腿骨：底模站着时朝下，right 是膝盖的转轴
func _limb(from: Vector3, to: Vector3, right: Vector3) -> Basis:
	var up := (from-to).normalized()
	var x := right.slide(up).normalized()
	return Basis(x,up,x.cross(up))
