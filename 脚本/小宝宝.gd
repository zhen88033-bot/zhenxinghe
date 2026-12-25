extends Node3D
## 脚底是原点，朝 -Z。基准身高 75 厘米，关节单位为米。
const SKIN := Color("ffccaa")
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
		oval(elbow,Vector3.DOWN*.109,Vector3(.031,.039,.033),SKIN,Figure.SKIN)
		oval(elbow,Vector3(-d*.023,-.102,-.016),Vector3(.015,.02,.013),SKIN,Figure.SKIN)
		var thigh := limb(self,Vector3(.062*d,.3,0),.135,.053,bottom)
		thighs.append(thigh)
		var knee := limb(thigh,Vector3.DOWN*.135,.13,.044,bottom)
		knees.append(knee)
		var sock := Figure.new()
		sock.ell(Vector3(0,-.002,-.025),Vector3(.044,.037,.068),16,10,Shaper.CLOTH,MILK)
		sock.ell(Vector3(0,.026,0),Vector3(.043,.016,.044),16,8,Shaper.CLOTH,GOLD)
		feet.append(piece(knee,sock,Vector3.DOWN*.13))
	pose(0)

func pose(t: float, talk := 0.0, cry := 0.0) -> void:
	torso.position = Vector3(0,.302+.002*sin(4*t),0)
	torso.rotation = Vector3.ZERO
	face.rotation = Vector3(.06*sin(t*3)+cry*.14,.08*sin(t*2),.04*sin(2.6*t)+cry*.06*sin(t*26))
	mouth.scale = Vector3(1+.25*cry,.26+talk*(.75+.68*sin(14*t))+cry*(1.05+.42*sin(22*t)),1)
	for i in 2:
		var side := 2*i-1
		eyes[i].scale.y = Figure.SHUT*lerpf(maxf(.05,smoothstep(0,.105,absf(fmod(t,3.1)-1.66))),.12,cry)
		tears[i].visible = cry > .2
		var f := fmod(t*2.5+i*.42,1.0)
		tears[i].position = Vector3(side*.047,-.046-.075*f,-.119+.018*f)
		arms[i].rotation = Vector3(.3,.0,side*.38)
		elbows[i].rotation.x = .45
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
