extends Node3D
## 面向局部 -Z，脚底为原点。步幅沿用脚步声的相位。
var arms: Array[MeshInstance3D] = []
var sleeves: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var knees: Array[Node3D] = []
var eyes: Array[MeshInstance3D] = []
var coat := Color("386984")
## 人生模式里的同学、老师和家人各有各的样子；不改就是旅人原来的打扮
var hair := Color("382635")
var skin_tone := Color("edb58d")
var long_hair := false
var pants := Color("243149")
var gear := true  ## 背包、围巾和毛线帽
var school := ""  ## 「初中」「高中」：换成那个学段的模型，穿自己那套校服，coat、pants 只管第一人称的袖子
var style := ""   ## 发型，不给就按肤色发色挑一个
var look := {}    ## 父母造型.gd 给的模样。给了就换成大人的精细模型，上面几样都不看
var trim := 0.0  ## 底模女生的头发剪多短，1 是齐肩
var suit: Modern
var kit: Node3D
var male := true
var shoulder := 0.0
var hair_and_hat: MeshInstance3D
var _heads := []
var skirts: Array[MeshInstance3D] = []  # 整幅的裙子，和蹲下时换上的两片
var body := Node3D.new()
var props := preload("res://脚本/生活道具.gd").new()
const Gait := preload("res://脚本/步态.gd")
const NECK := Vector3(0,1.407,0)
var head := Node3D.new()
var tail: MeshInstance3D
var boots: Array[Node3D] = []
const HIP := Vector3(0,.83,0)
var legs: Array[Node3D] = []

const Figure := preload("res://脚本/人物造型.gd")
const Kin := preload("res://脚本/亲人造型.gd")
const Modern := preload("res://脚本/底模人.gd")

func _part(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	parent.add_child(part)
	return part

## 一样的部件大家共用一份网格：全班校服就两种颜色，不用每人从头做一遍。只记弱引用，没人穿了自己释放
static var _shared := {}

static func _shape(key: Array, draw: Callable) -> Mesh:
	var kept: WeakRef = _shared.get(key)
	var made: Mesh = kept.get_ref() if kept else null
	if made: return made
	if _shared.size() >= 512:
		for k in _shared.keys():
			if _shared[k].get_ref() == null: _shared.erase(k)
	var figure := Figure.new()
	draw.call(figure)
	made = figure.mesh()
	_shared[key] = weakref(made)
	return made

func _joint(at: Vector3) -> Node3D:
	var joint := Node3D.new()
	add_child(joint)
	joint.position = at
	return joint

## 教室和放学结伴用同一份档案。返回随机数生成器，让身高和动作继续沿用原来的顺序。
func classmate(info: Dictionary, at_school := "") -> RandomNumberGenerator:
	school = at_school
	var rng := RandomNumberGenerator.new()
	rng.seed = info.k
	var girl: bool = info.s == "女"
	coat = Color("2d5b9a").lerp(Color("e9eef2"), 0.0 if rng.randf() < 0.7 else 0.85)
	pants = Color("26324a")
	hair = Color("1d1719").lerp(Color("5a3b2b"), rng.randf() * 0.5)
	skin_tone = Color("f0c09b").lerp(Color("c98d68"), rng.randf() * 0.6)
	long_hair = girl and rng.randf() < 0.75
	male = not girl
	trim = 1.0 - .25 * fposmod(info.k * .618, 1.0)  # 太长会从椅背里穿出来
	if girl and int(info.k) % 4 == 0:
		style = "双马尾"
		long_hair = true
		trim = 0.0
	return rng

## 不是一家人的大人（老师、店员、顾客）：按职业穿，外套颜色照旧用 coat，头发、肤色也照给的来
func grown(job: String, woman: bool, person_seed: int, age := 34, dyed := true) -> void:
	person_seed = absi(person_seed)
	look = load("res://脚本/父母造型.gd").look(int(woman),job,1,person_seed%4,age,person_seed)
	if not dyed: return
	if look.top != "棉马甲": look.sleeve = coat
	look.color = coat
	if look.top == "连衣裙": look.skirt = coat

func _ready() -> void:
	add_child(body)
	add_child(props)
	if look:
		male = not look.woman
		_dress()
		return
	shoulder = .190 if long_hair else .216
	body.add_child(head)
	head.position = NECK
	tail = _part(body,null)
	_joints()
	suit = Modern.new()
	suit.wear(self,hair,skin_tone,trim)
	if gear:
		kit = Node3D.new()
		body.add_child(kit)
		_part(kit,_shape(["行囊"],func(f):
			f.pack(Color("a55932"))
			f.scarf()))
		tail.mesh = _shape(["穗子"],func(f): f.fringe())
		tail.position = Vector3(-.095,1.372,-.154)
		tail.layers = 1
		var hat := _part(head,_shape(["毛线帽"],func(f):
			f.person(skin_tone,hair,false,{"hat":"毛线帽","hat_color":Color("2b4a66")})
			f.push(Transform3D(Basis.IDENTITY,-NECK))
			f.headwear()
			f.pop()))
		hat.scale = Vector3.ONE*.91
		hat.position.y = .025
		hat.name = "毛线帽"

## 读档和长大时只换外观，保留相机、手上物件、校服挂件和动作引用。
var outerwear := true
var inner := false

func can_undress() -> bool:
	return duty.is_empty() and not _mine[0].is_empty() and _mine[1] >= 18 and school_of(_mine[2]) == ""

const SHIRT := Color("f2e6ce")
var _appearance := []
var _mine := [{},0.0,""]
var _plain_coat := coat   # 不穿校服时外套的颜色
var _put_coat := Color.TRANSPARENT   # 在家挑的外套，换了学段或换了一世就脱下

## 换件外套，底模和第一人称的袖子一起换
func wear_coat(color: Color) -> void:
	_put_coat = color
	player_look(_mine[0],_mine[1],_mine[2])
var duty := ""   ## 上班时换上哪行的行头，空的就穿自己的

func uniform(job: String) -> void:
	duty = job
	refresh_outfit()

func refresh_outfit() -> void:
	player_look(_mine[0],_mine[1],_mine[2])

## 学段对应哪套模型；上班、退学的不穿校服
static func school_of(stage: String) -> String:
	return {"初中":"初中","初三复读":"初中","高中":"高中","高三复读":"高中","中专":"高中"}.get(stage,"")

const EXPLORER_AGE := 26.0

func explorer_look(sex: String) -> void:
	_put_coat = Color.TRANSPARENT
	player_look({"sex":sex, "job":"自由探索", "seed":2}, EXPLORER_AGE)

func player_look(story: Dictionary, age: float, stage := "") -> void:
	if stage != _mine[2] or story.is_empty(): _put_coat = Color.TRANSPARENT
	_mine = [story,age,stage]
	var at_school := school_of(stage) if duty == "" else ""
	var grown_up := duty != "" or age >= 18 and not story.is_empty() and at_school == ""
	var woman: bool = story.get("sex","男") == "女"
	var casual := not outerwear and duty.is_empty()
	var underwear := casual and inner and can_undress()
	var key := [casual,underwear,story.get("seed",0),woman,story.is_empty(),grown_up,duty if duty else story.get("job","") if grown_up else "",int(age/10) if grown_up else 0,at_school,_put_coat]
	if key == _appearance: return
	_appearance = key
	# 同帧读档或换制服时，先让旧模型退出场景，等渲染帧结束再释放材质。
	remove_child(suit)
	suit.queue_free()
	suit = Modern.new()
	hair_and_hat = null
	look = {}
	male = not woman
	school = at_school
	var sleeve: Color = Modern.SLEEVES[school][int(male)] if school else _put_coat if _put_coat.a > 0 else _plain_coat
	if duty: sleeve = Color(load("res://脚本/父母造型.gd").UNIFORMS[duty][1])   # 上着班，第一人称露的也是工服袖子
	if casual: sleeve = skin_tone if underwear else SHIRT
	if sleeve != coat or underwear or hands[0].material_override != null:
		coat = sleeve
		for part in arms+sleeves+hands:
			part.material_override = null
			part.mesh = null   # 第一人称的袖子下次露面时照新颜色做
	shoulder = .190 if woman else .216
	kit.visible = story.is_empty() and duty == "" and outerwear
	tail.visible = kit.visible
	head.get_node("毛线帽").visible = kit.visible
	if grown_up:
		grown(duty if duty else story.job,woman,story.get("seed",0),int(age) if age >= 18 else 26,false)
		if casual:
			look.top = "圆领"
			look.color = SHIRT
			look.sleeve = SHIRT
			look.sleeves = "短"
			look.cuff = SHIRT.darkened(.15)
			look.hat = ""
			look.gear = []
			if underwear:
				look.underwear = true
				look.legs = "裤"
		if look.legs == "裙" and not skirts:
			skirts.append(_part(body,null))
			for leg in legs: skirts.append(_part(leg,null))
		shoulder = look.shoulder
		var m := _tailor()
		hair_and_hat = _part(head,m.face)
		suit.wear(self,look.hair,look.skin)
		suit.dress(m)
		if underwear:
			for part in arms+sleeves+hands: part.material_override = suit.skin_material
	else:
		suit.wear(self,hair,skin_tone,.75 if woman else 0.0)

func _eye_at(side: int) -> Vector3: return Figure.EYE_AT*Vector3(side,1,1)-NECK

## 爸妈、爷爷奶奶这些大人：身体、脸、头发是底模，衣服、帽子和小物件按职业做。这里的关节只留着算动作
func _dress() -> void:
	shoulder = look.shoulder
	body.add_child(head)
	head.position = NECK+Vector3.UP*.018
	head.scale = Vector3.ONE*(.9 if look.woman else .92)
	var m := _tailor()
	hair_and_hat = _part(head,m.face)
	_heads = [m.bare,m.face]
	tail = _part(body,null)
	if look.legs == "裙": skirts.append(_part(body,null))
	_joints()
	suit = Modern.new()
	suit.wear(self,look.hair,look.skin)
	suit.dress(m)

func _joints() -> void:
	for i in 2:
		var side := i*2-1
		arms.append(_part(self,null))
		sleeves.append(_part(self,null))
		hands.append(_part(self,null))
		var leg := _joint(Vector3(side*.105,.83,0))
		legs.append(leg)
		if skirts:
			skirts.append(_part(leg,null))
			skirts[-1].hide()
		var knee := Gait.attach(leg,null,null,HIP.y)
		knees.append(knee)
		boots.append(knee.get_child(0))
		var eye := _part(head,null)
		eye.position = _eye_at(side)
		eye.scale.y = .031
		eyes.append(eye)

## 做一身要两百来毫秒，做过的留着：在家、产房和抱孩子时是同一个人，不用重做
static var _wardrobe := {}

var prepared := {}

static func tailor_data(look: Dictionary) -> Dictionary:
	var made := {}
	var bare := look.duplicate()
	bare.hat = ""
	for l in [bare,look]:
		var top := Kin.new(l)
		top.trinkets()
		made["face" if is_same(l,look) else "bare"] = top.mesh_data() if top._p else []
	var f := Kin.new(look)
	if not look.get("underwear",false): f.garment()
	made.garment = f.mesh_data() if f._p else []
	if look.legs == "裙":
		for split in [false,true]:
			f = Kin.new(look)
			f.skirt(split)
			made["split" if split else "skirt"] = f.mesh_data()
	return made

func _tailor() -> Dictionary:
	var key := look.hash()
	if _wardrobe.has(key):
		prepared = {}
		return _wardrobe[key]
	if _wardrobe.size() >= 8: _wardrobe.erase(_wardrobe.keys()[0])
	var made := tailor_data(look) if prepared.is_empty() else prepared
	prepared = {}
	for part in made:
		made[part] = Kin.finish_mesh(made[part]) if made[part] else null
	_wardrobe[key] = made
	return made

## 戴上或摘下帽子
func wear(on: bool) -> void:
	if _heads: hair_and_hat.mesh = _heads[int(on)]

## 站着没事时的样子：爱花草的双手叠在身前，好客的叉着腰招呼人，爱读书的背着手，爱整洁的站得笔直
func rest(time: float) -> void:
	var sway := .006*sin(time*1.3)
	match int(look.temper):
		0:
			for i in 2: reach(i,body.transform*Vector3((i*2-1)*.03,.87+sway,-.185-look.belly-.012*i))
		1:
			reach(0,body.transform*Vector3(-.215*look.build,.955,-.045))
			reach(1,body.transform*Vector3(.27,1.03+sway*2,-.27))
		2:
			for i in 2: reach(i,body.transform*Vector3((i*2-1)*.035,.88+.02*i,.185+.02*i))
		3:
			for i in 2: reach(i,body.transform*Vector3((i*2-1)*(shoulder+.03),.705,-.015))

func _segment(part: MeshInstance3D, a: Vector3, b: Vector3, width: float) -> void:
	var axis := b-a
	part.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(width,axis.length()+.098,width)),(a+b)*.5)

# 两段手臂按腕部目标反解，肘部自然向外、向下弯。
func reach(i: int, target: Vector3) -> void:
	var side := i*2-1
	var shoulder := body.transform * Vector3(side*shoulder,1.28,0)
	var delta := (target-shoulder).limit_length(.602)
	var pole := Vector3(side*.54,-1,.6).slide(delta.normalized()).normalized()
	var elbow := shoulder+delta*.5+pole*sqrt(maxf(0,.302*.302-delta.length_squared()*.25))
	_segment(arms[i],shoulder,elbow,.155)
	var wrist := shoulder+delta
	_segment(sleeves[i],elbow,wrist.move_toward(elbow,.043),.129)
	hands[i].transform = Transform3D(Basis(Quaternion(Vector3.DOWN,(wrist-elbow).normalized())),wrist)

func bend(angle: float) -> void:
	body.rotation.x = angle
	body.position = HIP-body.basis*HIP

func reset_pose(first: bool) -> void:
	body.visible = not first
	if suit:
		suit.tucked = false
		suit.grips = []
	# 第一人称只显示手和袖子，避免镜头钻进底模。
	if first and not hands[0].mesh:
		for i in 2:
			if look.get("underwear",false):
				for lower in [false,true]:
					var part := sleeves[i] if lower else arms[i]
					part.mesh = _shape(["手臂",lower,skin_tone],func(f):
						var r := .35 if lower else .39
						f.loft([[-.55,.08,.08,0],[-.43,r,r,0],[0,r,r,0],[.42,.28,.28,0],[.54,.06,.06,0]],skin_tone,f.SKIN))
			else:
				arms[i].mesh = _shape(["上袖",coat],func(f): f.sleeve(coat,false))
				sleeves[i].mesh = _shape(["下袖",coat],func(f): f.sleeve(coat,true))
			var side := i*2-1
			hands[i].mesh = _shape(["手",side,skin_tone],func(f): f.hand(side,skin_tone))
	if hands[0].mesh:
		for part in arms+sleeves+hands: part.layers = int(first)
	for eye in eyes: eye.scale.y = .031
	body.transform = Transform3D.IDENTITY
	head.rotation = Vector3.ZERO
	tail.rotation = Vector3.ZERO
	props.clear()
	for i in skirts.size(): skirts[i].visible = i == 0
	for i in 2:
		legs[i].visible = not first
		legs[i].position.y = HIP.y
		legs[i].basis = Basis.IDENTITY
		boots[i].basis = Basis.IDENTITY
		knees[i].rotation.x = 0
		reach(i,Vector3((i*2-1)*.3,.708,-.07))

func expression(openness: float) -> void:
	for eye in eyes: eye.scale.y = lerpf(.004,.031,clampf(openness,0,1))

func _fold(bent: bool) -> void:
	for i in skirts.size(): skirts[i].visible = (i == 0) != bent

func squat(angle: float) -> void:
	_fold(angle > .3)
	for i in 2:
		legs[i].rotation.x = angle
		knees[i].rotation.x = -angle*2
		boots[i].rotation.x = angle
	position.y = -(HIP.y-Gait.ANKLE)*(1-cos(angle))*scale.y

func pose(yaw: float, pitch: float, phase: float, airborne: bool, flying: bool, carry := false, weak := false, first := false, motion := Vector3.ZERO) -> void:
	reset_pose(first)
	rotation = Vector3(pitch*.28 if flying else 0.0,yaw,0)
	var time := Time.get_ticks_msec()*.001+get_instance_id()%113
	var breath := sin(time*2.48)
	var speed := motion.length()
	var run := smoothstep(2.65,5.4,speed)
	var weight := 0.0 if airborne else smoothstep(0,1.55,speed)
	var span := weight*lerpf(.29,.424,run)
	var direction := motion.normalized()
	# 横移收窄步幅，避免左右脚互穿。
	direction.x *= .24
	var dip := Gait.drop_at(phase,span*direction.length(),HIP.y)
	var twist := cos(phase)*weight
	var lean := direction.z*weight*(.056+.17*run)
	body.rotation = Vector3(lean+.012*breath,-.14*twist,.035*weight*sin(phase)-direction.x*.11*weight)
	body.position = HIP-body.basis*HIP+Vector3.UP*(.005*breath-dip)
	head.rotation = Vector3(clampf(pitch*.48,-.41,.43)-lean*.74,.087*twist+.075*sin(time*.91)*(1-weight),-body.rotation.z*.62)
	expression(smoothstep(0,.085,absf(fposmod(time,3.83)-.15)))
	tail.rotation.x = .08+.045*breath+weight*(.16+.115*sin(phase*2-.6)) + (.52 if flying else 0.0)
	tail.rotation.z = -.13*twist
	for i in 2:
		var side := i*2-1
		var cycle := phase+i*PI
		if airborne:
			legs[i].rotation.x = -.24+side*.12 if flying else .21+side*.29
			knees[i].rotation.x = -.19 if flying else -.54+side*.18
			boots[i].rotation.x = -.18
		else:
			legs[i].position.y -= dip
			Gait.step(legs[i],knees[i],boots[i],cycle,span,HIP.y,direction)
		var swing := cos(cycle)*weight*(-direction.z)
		var spread := 1.28+.065*breath if flying else .52 if airborne else .1+.04*weight
		var arm := Basis.from_euler(Vector3(swing*(.48+.32*run)+.025*breath,0,side*spread))
		var wrist := arm*Vector3(0,-.582+.17*run*weight,-.04-.19*run*weight)
		# 站定时让肘部靠近肩下，起步后逐渐交给摆臂。
		if not airborne and not flying:
			wrist.z -= .055*(1.0-weight)
		reach(i,body.transform*Vector3(side*shoulder,1.28,0)+wrist)
	# 自由探索的固定外观种子会选中背手动作，玩家站定时保留自然垂臂。
	if look and weight < .02 and not airborne and _mine[0].get("job","") != "自由探索":
		rest(time)
	if carry: parcel(Vector3(0,1.13-dip*.6,-.43 if not first else -.56))
	elif weak: tired(time*6)

## 坐在椅子上：大腿朝前，小腿垂下，手放在桌上。lean 往前趴，1 是趴在桌上睡
func sit(yaw: float, lean := 0.0, hand := -1) -> void:
	reset_pose(false)
	rotation = Vector3(0,yaw,0)
	_fold(true)
	for i in 2:
		legs[i].rotation.x = PI/2
		knees[i].rotation.x = -PI/2
	bend(-.12-lean*.75)
	for i in 2:
		var side := i*2-1
		if i == hand: reach(i,Vector3(side*.2,1.75,-.12))  # 举手
		else: reach(i,Vector3(side*.17,.95-lean*.1,-.42))
	if lean > .8:
		for eye in eyes: eye.scale.y = .004

## 坐在车里：腿往前伸，脚放到坐垫下面 drop 处的地板上
func at_wheel(drop: float) -> void:
	sit(0.0)
	bend(.06)
	var fall := acos(clampf((drop/scale.y+.02)/.40,.15,1.0))
	for i in 2:
		legs[i].rotation.x = PI/2+.16
		knees[i].rotation.x = -PI/2-.16+fall
		boots[i].rotation.x = -fall*.5

## 跨坐在车座上：feet 是两只脚踝的落点，grips 是两只手握住的地方，都是自己的坐标，左边在前
func astride(feet: Array, grips: Array) -> void:
	reset_pose(false)
	rotation = Vector3.ZERO
	_fold(true)
	# 肩膀跟着车把转；打得急，外侧的把套远了，再往前探一点，手才不脱把
	var across: Vector3 = grips[1]-grips[0]
	var twist := atan2(-across.z,across.x)
	var lean := .14
	for n in 8:
		body.basis = Basis(Vector3.RIGHT,-lean)*Basis(Vector3.UP,twist)
		body.position = HIP-body.basis*HIP
		var most := 0.0
		for i in 2: most = maxf(most,(body.transform*Vector3((i*2-1)*shoulder,1.28,0)).distance_to(grips[i]))
		lean = clampf(lean+(most-.39)*1.2,.14,.85)
	head.rotation = Vector3(lean*.7,-twist*.7,0)
	var calf := HIP.y-Gait.ANKLE-Gait.THIGH
	for i in 2:
		var way: Vector3 = feet[i]-legs[i].position
		var far := clampf(way.length(),.1,Gait.THIGH+calf-.002)
		var down := way.normalized()
		var out := Vector3((i*2-1)*.45,.3,-1).slide(down).normalized()   # 膝盖朝前，稍稍往外分开，让出油箱
		var open := acos(clampf((Gait.THIGH*Gait.THIGH+far*far-calf*calf)/(2*Gait.THIGH*far),-1,1))
		var thigh := down*cos(open)+out*sin(open)
		var side := down.cross(out).normalized()
		if side.x < 0: side = -side
		legs[i].basis = Basis(side,-thigh,side.cross(-thigh))
		var shin := (down*far-thigh*Gait.THIGH).normalized()
		var lower := Basis(side,-shin,side.cross(-shin))
		knees[i].basis = legs[i].basis.transposed()*lower
		boots[i].basis = lower.transposed()
		reach(i,grips[i])
	suit.grips = grips

func parcel(at: Vector3) -> void:
	props.put("包裹",at)
	for i in 2: reach(i,at+Vector3((i*2-1)*.235,-.055,.056))

func tired(t: float) -> void:
	bend(-.32+.055*sin(t))
	head.rotation.x = -.14+.05*sin(t)
	expression(.6+.15*sin(t))
	reach(0,Vector3(.015,1.01,-.28))
	reach(1,Vector3(.18,.76,-.22))
