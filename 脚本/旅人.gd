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
var style := ""   ## 发型，不给就按肤色发色挑一个
var look := {}    ## 父母造型.gd 给的模样。给了就换成大人的精细模型，上面几样都不看
var trim := 0.0  ## 底模女生的头发剪多短，1 是齐肩
var modern := false  ## 换成 VRoid 底模做的人（底模人.gd），动作不变。目前给同学用
var male := false    ## 底模用男生的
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
func classmate(info: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = info.k
	var girl: bool = info.s == "女"
	coat = Color("2d5b9a").lerp(Color("e9eef2"), 0.0 if rng.randf() < 0.7 else 0.85)
	pants = Color("26324a")
	hair = Color("1d1719").lerp(Color("5a3b2b"), rng.randf() * 0.5)
	skin_tone = Color("f0c09b").lerp(Color("c98d68"), rng.randf() * 0.6)
	long_hair = girl and rng.randf() < 0.75
	modern = true
	male = not girl
	trim = 1.0 - .25 * fposmod(info.k * .618, 1.0)  # 太长会从椅背里穿出来
	if girl and int(info.k) % 4 == 0:
		style = "双马尾"
		long_hair = true
		trim = 0.0
	return rng

func _ready() -> void:
	add_child(body)
	add_child(props)
	if look:
		_dress()
		return
	body.add_child(head)
	head.position = NECK
	head.scale = Vector3.ONE*.95
	shoulder = .190 if long_hair else .216
	var more := {}
	if style: more.style = style
	if gear: more.merge({"hat":"毛线帽","hat_color":Color("2b4a66"),"style":"碎发","iris":Color("2f7f96"),"temper":0})
	_part(head,_shape(["脸",skin_tone,hair,long_hair,gear,style],func(f):
		f.person(skin_tone,hair,long_hair,more)
		f.push(Transform3D(Basis.IDENTITY,-NECK))
		f.skull()
		f.hairdo()
		if gear: f.headwear()
		f.pop()))
	tail = _part(body,_shape(["穗子"],func(f): f.fringe()))
	tail.position = Vector3(-.095,1.372,-.154)
	tail.visible = gear  # 围巾的穗子跟着围巾走
	_part(body,_shape(["外套",coat,gear,long_hair],func(f):
		f.person(skin_tone,hair,long_hair)
		f.jacket(coat)
		if gear:
			f.pack(Color("a55932"))
			f.scarf()))
	var shoes := _shape(["鞋"],func(f): f.boot(-Gait.ANKLE))
	var meshes := [
		_shape(["上袖",coat],func(f): f.sleeve(coat,false)),
		_shape(["下袖",coat],func(f): f.sleeve(coat,true)),
		_shape(["大腿",pants],func(f): f.trousers(pants,true)),
		_shape(["小腿",pants],func(f): f.shin(pants,0,0))]
	for side in [-1,1]:
		arms.append(_part(self,meshes[0]))
		sleeves.append(_part(self,meshes[1]))
		hands.append(_part(self,_shape(["手",side,skin_tone],func(f): f.hand(side,skin_tone))))
		var leg := _joint(Vector3(side*.105,.83,0))
		legs.append(leg)
		_part(leg,meshes[2])
		var knee := Gait.attach(leg,meshes[3],shoes,HIP.y)
		knees.append(knee)
		boots.append(knee.get_child(0))
		var eye := _part(head,_shape(["眼",side,skin_tone,hair,long_hair,gear,style],func(f):
			f.person(skin_tone,hair,long_hair,more)
			f.push(Transform3D(Basis.IDENTITY,-NECK))
			f.eye(side,_eye_at(side),Figure.SHUT)
			f.pop()))
		eye.position = _eye_at(side)
		eye.scale.y = .031
		eyes.append(eye)
	if modern: Modern.new().wear(self,hair,skin_tone,trim)

func _eye_at(side: int) -> Vector3: return Figure.EYE_AT*Vector3(side,1,1)-NECK

## 爸妈和爷爷奶奶：关节还在老地方，外形全换
func _dress() -> void:
	shoulder = look.shoulder
	body.add_child(head)
	head.position = NECK+Vector3.UP*.018
	head.scale = Vector3.ONE*(.9 if look.woman else .92)
	var m := _tailor()
	hair_and_hat = _part(head,m.face)
	_heads = [m.bare,m.face]
	tail = _part(body,null)
	_part(body,m.garment)
	if look.legs == "裙": skirts.append(_part(body,m.skirt))
	for i in 2:
		var side := i*2-1
		arms.append(_part(self,m.upper))
		sleeves.append(_part(self,m.lower))
		hands.append(_part(self,m.palms[i]))
		var leg := _joint(Vector3(side*.105,.83,0))
		legs.append(leg)
		_part(leg,m.thigh)
		if skirts:
			skirts.append(_part(leg,m.split))
			skirts[-1].hide()
		var knee := Gait.attach(leg,m.calf,m.shoe,HIP.y)
		knees.append(knee)
		boots.append(knee.get_child(0))
		var eye := _part(head,m.eyes[i])
		eye.position = _eye_at(side)
		eye.scale.y = .031
		eyes.append(eye)

## 做一身要两百来毫秒，做过的留着：在家、产房和抱孩子时是同一个人，不用重做
static var _wardrobe := {}

func _tailor() -> Dictionary:
	var key := look.hash()
	if _wardrobe.has(key): return _wardrobe[key]
	if _wardrobe.size() >= 8: _wardrobe.erase(_wardrobe.keys()[0])
	var made := {"palms":[],"eyes":[]}
	var bare := look.duplicate()
	bare.hat = ""
	for l in ([bare,look] if look.hat else [look]):
		var face := Kin.new(l)
		face.push(Transform3D(Basis.IDENTITY,-NECK))
		face.skull()
		face.hairdo()
		if l.hat: face.headwear()
		face.pop()
		made["face" if l == look else "bare"] = face.mesh()
	if not made.has("bare"): made.bare = made.face
	for part in ["garment","thigh","calf","shoe"]:
		var f := Kin.new(look)
		f.call(part)
		made[part] = f.mesh()
	for lower in [false,true]:
		var f := Kin.new(look)
		f.arm(lower)
		made["lower" if lower else "upper"] = f.mesh()
	for side in [-1,1]:
		var f := Kin.new(look)
		f.palm(side)
		made.palms.append(f.mesh())
		var e := Kin.new(look)
		e.push(Transform3D(Basis.IDENTITY,-NECK))
		e.eye(side,_eye_at(side),Figure.SHUT)
		made.eyes.append(e.mesh())
	if look.legs == "裙":
		for split in [false,true]:
			var f := Kin.new(look)
			f.skirt(split)
			made["split" if split else "skirt"] = f.mesh()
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
		reach(i,body.transform*Vector3(side*shoulder,1.28,0)+wrist)
	if look and weight < .02 and not airborne: rest(time)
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

func parcel(at: Vector3) -> void:
	props.put("包裹",at)
	for i in 2: reach(i,at+Vector3((i*2-1)*.235,-.055,.056))

func tired(t: float) -> void:
	bend(-.32+.055*sin(t))
	head.rotation.x = -.14+.05*sin(t)
	expression(.6+.15*sin(t))
	reach(0,Vector3(.015,1.01,-.28))
	reach(1,Vector3(.18,.76,-.22))
