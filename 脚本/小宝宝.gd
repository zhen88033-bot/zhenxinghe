extends Node3D
## 脚底是原点，朝 -Z。基准身高 75 厘米，关节单位为米。
const SKIN := Color("ffccaa")
const ROSY := Color("ffb39c")   # 刚出生的小手红扑扑的
const HAIR := Color("432c31")
const GOLD := Color("efaa42")
const MILK := Color("fff0ce")
const BLUE := Color("416b78")
const Figure := preload("res://脚本/人物造型.gd")
const HEAD := .78  # 比大人的头小这么多
var top := GOLD       # 上衣、裤子的颜色；girl 扎两个小揪揪。楼下的小伙伴换一身，见 玩伴.gd
var bottom := BLUE
var girl := false
var torso := Node3D.new()
var face := Node3D.new()
var eyes: Array[Node3D] = []
var tears: Array[Node3D] = []
var mouth: Node3D
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var thighs: Array[Node3D] = []
var knees: Array[Node3D] = []
var feet: Array[Node3D] = []
var holding := {}   ## 手心里有根手指：{i 哪只手, at 手心在哪, axis 手指朝哪（都是世界坐标）, curl 攥得多紧}
var _palms: Array[Node3D] = []
var _fists := [null,null]     # 会张会合的手，用到才做
var _joints := [[],[]]
const HOLD := Vector3(0,-.141,-.0225)   # 攥着的东西在小臂上的位置

func piece(parent: Node3D, model: Shaper, offset := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = model.mesh()
	parent.add_child(part)
	part.position = offset
	return part

func oval(parent: Node3D, pos: Vector3, radii: Vector3, color: Color, mat := Shaper.CLOTH) -> MeshInstance3D:
	var s := Figure.new()
	s.ell(Vector3.ZERO,radii,16,10,mat,color)
	return piece(parent,s,pos)

func limb(parent: Node3D, pos: Vector3, length: float, width: float, color: Color) -> Node3D:
	var s := Figure.new()
	s.ell(Vector3.DOWN*length*.5,Vector3(width,length*.5+width*.58,width),16,10,Shaper.CLOTH,color)
	return piece(parent,s,pos)

func _ready() -> void:
	add_child(torso)
	torso.add_child(face)
	face.position.y = .328
	var s := Figure.new()
	s.ell(Vector3(0,.017,0),Vector3(.114,.087,.093),24,14,Shaper.CLOTH,bottom)
	s.ell(Vector3(0,.123,0),Vector3(.116,.149,.102),24,16,Shaper.CLOTH,top)
	s.ell(Vector3(0,.168,-.071),Vector3(.079,.079,.034),20,12,Shaper.CLOTH,MILK)
	# 口水巾上的小熊
	for d in [-1,1]:
		s.ell(Vector3(.025*d,.172,-.104),Vector3(.011,.011,.005),10,6,Shaper.PLAIN,HAIR)
	s.ell(Vector3(0,.154,-.105),Vector3(.029,.024,.006),14,8,Shaper.PLAIN,Color("b57645"))
	for d in [-1,1]:
		s.ell(Vector3(.011*d,.156,-.111),Vector3.ONE*.003,8,6,Shaper.PLAIN,HAIR)
	piece(torso,s)
	# 头和大家是同一套造型，脸圆一点、眼睛大一点。眼睛和嘴要动，另外装
	var chubby := {"style":"胎发","jaw":1.17,"nose":.6,"eyes":1.2,"iris":Color("6b4430"),"temper":0,"gear":["闭口"],"age":1}
	var place := Transform3D(Basis.from_scale(Vector3.ONE*HEAD),Vector3(0,-1.565,.008)*HEAD)
	var at := func(p: Vector3) -> Vector3: return place*p
	s = Figure.new()
	s.person(SKIN,HAIR,false,chubby)
	s.push(place)
	s.skull()
	s.hairdo()
	if girl:
		for d in [-1,1]:
			s.ell(Vector3(.085*d,1.75,.02),Vector3(.034,.036,.034),14,9,Figure.HAIR,HAIR)
			s.ell(Vector3(.068*d,1.735,.015),Vector3(.016,.016,.016),10,6,Shaper.CLOTH,Color("e0506a"))
	piece(face,s)
	mouth = oval(face,at.call(s.skin_at(0,1.446,-.001)),Vector3(.0155,.0125,.005),Color("a8343a"),Figure.DETAIL)
	for d in [-1,1]:
		var spot: Vector3 = at.call(Figure.EYE_AT*Vector3(d,1,1))
		var look := Figure.new()
		look.person(SKIN,HAIR,false,chubby)
		look.push(place)
		look.eye(d,spot,Figure.SHUT)
		eyes.append(piece(face,look,spot))
		tears.append(oval(face,spot,Vector3(.006,.011,.005),Color("8de5ff"),Shaper.GLOSS))
		var arm := limb(torso,Vector3(.11*d,.183,0),.107,.042,top)
		arms.append(arm)
		var elbow := limb(arm,Vector3.DOWN*.107,.102,.035,MILK)
		elbows.append(elbow)
		var palm := Node3D.new()
		elbow.add_child(palm)
		_palms.append(palm)
		oval(palm,Vector3.DOWN*.109,Vector3(.031,.039,.033),SKIN,Figure.SKIN)
		oval(palm,Vector3(-d*.023,-.102,-.016),Vector3(.015,.02,.013),SKIN,Figure.SKIN)
		var thigh := limb(self,Vector3(.062*d,.3,0),.135,.053,bottom)
		thighs.append(thigh)
		var knee := limb(thigh,Vector3.DOWN*.135,.13,.044,bottom)
		knees.append(knee)
		var sock := Figure.new()
		sock.ell(Vector3(0,-.002,-.025),Vector3(.044,.037,.068),16,10,Shaper.CLOTH,MILK)
		sock.ell(Vector3(0,.026,0),Vector3(.043,.016,.044),16,8,Shaper.CLOTH,GOLD)
		feet.append(piece(knee,sock,Vector3.DOWN*.13))
	pose(0)

## 手掌和四根短短的手指，每根三节，一起往手心里蜷
func _fist(i: int) -> Node3D:
	var d := i*2-1
	var fist := Node3D.new()
	elbows[i].add_child(fist)
	oval(fist,Vector3(0,-.109,.002),Vector3(.0325,.034,.019),ROSY,Figure.SKIN)
	var thumb := Figure.new()
	thumb.ell(Vector3(-d*.029,-.106,-.012),Vector3(.0105,.013,.017),12,8,Figure.SKIN,ROSY)
	thumb.ell(Vector3(-d*.027,-.116,-.03),Vector3(.0095,.011,.0155),12,8,Figure.SKIN,ROSY.darkened(.05))
	piece(fist,thumb)
	var parent := fist
	for k in 3:
		var joint := Node3D.new()
		parent.add_child(joint)
		joint.position = Vector3(0,-.13,0) if k == 0 else Vector3.DOWN*.017
		var s := Figure.new()
		for j in 4:
			var x := (j-1.5)*.0158
			s.ell(Vector3(x,-.0085,0),Vector3(.0088,.0165,.0092-.0004*k),12,8,Figure.SKIN,ROSY.darkened(.05*(j%2)))
			if k == 2: s.ell(Vector3(x,-.0165,.0072),Vector3(.0052,.0068,.0028),8,6,Figure.SKIN,MILK)   # 指甲盖
		piece(joint,s)
		_joints[i].append(joint)
		parent = joint
	return fist

## 躺着：把小手抬到 holding.at，手指绕着 holding.axis 蜷起来
func hold() -> void:
	for i in 2:
		var on: bool = not holding.is_empty() and holding.i == i
		if on and _fists[i] == null: _fists[i] = _fist(i)
		_palms[i].visible = not on
		if _fists[i]: _fists[i].visible = on
		if not on: continue
		var from := arms[i].position
		var goal := torso.to_local(holding.at)
		var axis: Vector3 = (torso.global_basis.inverse()*holding.axis).normalized()
		# 手指横穿手心，小臂和它垂直：顺着手指的那段距离全靠大臂，剩下的在垂直的平面里按两节骨头解
		var along := clampf((goal-from).dot(axis),-.1,.1)
		var upper := sqrt(.107*.107-along*along)
		var l := HOLD.length()
		var flat := (goal-from).slide(axis)
		var far := clampf(flat.length(),absf(upper-l)+.004,upper+l-.001)
		var n := flat.normalized()
		var out := Vector3.DOWN.slide(axis).slide(n).normalized()   # 手肘往脚那边弯
		var k1 := (far*far+upper*upper-l*l)/(2*far)
		var way := (axis*along+n*k1+out*sqrt(maxf(0,upper*upper-k1*k1))).normalized()
		var to := (goal-from-way*.107).slide(axis).normalized()
		var x := axis*signf(axis.x)
		var bend := Basis(x,-to,x.cross(-to))*Basis(Vector3.RIGHT,-atan2(-HOLD.z,-HOLD.y))
		arms[i].basis = Basis(Quaternion(Vector3.DOWN,way))
		elbows[i].basis = arms[i].basis.inverse()*bend
		arms[i].position = goal-bend*HOLD-way*.107   # 差一点够不着时，肩膀跟着送出去
		for k in 3: _joints[i][k].rotation.x = lerpf(.3,[.5,1.05,1.05][k],holding.curl)

## 自己看自己：只留伸出去的那条胳膊，脸和身子别挡着眼睛
func only_arm(on: bool) -> void:
	for part in torso.get_children():
		if not part in arms: part.visible = not on
	for i in 2:
		arms[i].visible = not on or not holding.is_empty() and holding.i == i
		thighs[i].visible = not on

func pose(t: float, talk := 0.0, cry := 0.0) -> void:
	torso.position = Vector3(0,.302+.002*sin(4*t),0)
	torso.rotation = Vector3.ZERO
	if holding.is_empty() and (_fists[0] or _fists[1]): hold()
	face.rotation = Vector3(.06*sin(t*3)+cry*.14,.08*sin(t*2),.04*sin(2.6*t)+cry*.06*sin(t*26))
	mouth.scale = Vector3(1+.25*cry,.26+talk*(.75+.68*sin(14*t))+cry*(1.05+.42*sin(22*t)),1)
	for i in 2:
		var side := 2*i-1
		eyes[i].scale.y = Figure.SHUT*lerpf(maxf(.05,smoothstep(0,.105,absf(fmod(t,3.1)-1.66))),.12,cry)
		tears[i].visible = cry > .2
		var f := fmod(t*2.5+i*.42,1.0)
		tears[i].position = Vector3(side*.047,-.046-.075*f,-.119+.018*f)
		arms[i].position = Vector3(.11*side,.183,0)
		arms[i].rotation = Vector3(.3,.0,side*.38)
		elbows[i].rotation = Vector3(.45,0,0)
		thighs[i].position.y = torso.position.y
		thighs[i].rotation.x = .15
		knees[i].rotation.x = -.3
		feet[i].rotation.x = .15

func sit(f: float) -> void:
	torso.position.y = lerpf(.302,.085,f)
	torso.rotation.x = .18*f
	for i in 2:
		thighs[i].position.y = torso.position.y
		thighs[i].rotation.x = lerpf(.15,1.62,f)
		knees[i].rotation.x = lerpf(-.3,-.42,f)
		feet[i].rotation.x = .15

func crawl(phase: float, weight: float) -> void:
	torso.position.y = .18
	torso.rotation.x = -1.35
	face.rotation.x += 1.12
	for i in 2:
		var cycle := phase+i*PI
		var swing := .38*cos(cycle)*weight
		thighs[i].position.y = .18
		thighs[i].rotation.x = .23+swing
		knees[i].rotation.x = -1.68-swing*.7
		arms[i].rotation.x = 1.07-swing
		elbows[i].rotation.x = .38+.54*maxf(0,sin(cycle))*weight

## 输入两只脚相对髋部的前移和抬起距离，膝盖弯曲量按腿长反解。
func step(i: int, forward: float, lift: float) -> void:
	var down := torso.position.y-.039-lift
	var flex := acos(clampf((down*down+forward*forward-.135*.135-.13*.13)/(2*.135*.13),-1,1))
	thighs[i].position.y = torso.position.y
	thighs[i].rotation.x = atan2(forward,down)+atan2(.13*sin(flex),.135+.13*cos(flex))
	knees[i].rotation.x = -flex
	feet[i].rotation.x = flex-thighs[i].rotation.x

func walk(phase: float, weight: float) -> void:
	torso.position.y -= weight*.019*absf(cos(phase))
	torso.rotation.z = .085*sin(phase)*weight
	for i in 2:
		var cycle := phase+i*PI
		step(i,-.095*cos(cycle)*weight,.052*maxf(0,sin(cycle))*weight)
		arms[i].rotation.x += .5*cos(cycle)*weight
		arms[i].rotation.z *= 1+weight
