extends Node3D
## 脚底是原点，朝 -Z。基准身高 75 厘米，关节单位为米。
const SKIN := Color("ffccaa")
const HAIR := Color("432c31")
const GOLD := Color("efaa42")
const MILK := Color("fff0ce")
const BLUE := Color("416b78")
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

func oval(parent: Node3D, pos: Vector3, radii: Vector3, color: Color) -> MeshInstance3D:
	var s := Shaper.new()
	s.ell(Vector3.ZERO,radii,16,10,Shaper.PLAIN,color)
	return piece(parent,s,pos)

func limb(parent: Node3D, pos: Vector3, length: float, width: float, color: Color) -> Node3D:
	var s := Shaper.new()
	s.ell(Vector3.DOWN*length*.5,Vector3(width,length*.5+width*.58,width),16,10,Shaper.CLOTH,color)
	return piece(parent,s,pos)

func _ready() -> void:
	add_child(torso)
	torso.add_child(face)
	face.position.y = .328
	var s := Shaper.new()
	s.ell(Vector3(0,.017,0),Vector3(.114,.087,.093),24,14,Shaper.CLOTH,BLUE)
	s.ell(Vector3(0,.123,0),Vector3(.116,.149,.102),24,16,Shaper.CLOTH,GOLD)
	s.ell(Vector3(0,.168,-.071),Vector3(.079,.079,.034),20,12,Shaper.CLOTH,MILK)
	# 口水巾上的小熊
	for d in [-1,1]:
		s.ell(Vector3(.025*d,.172,-.104),Vector3(.011,.011,.005),10,6,Shaper.PLAIN,HAIR)
	s.ell(Vector3(0,.154,-.105),Vector3(.029,.024,.006),14,8,Shaper.PLAIN,Color("b57645"))
	for d in [-1,1]:
		s.ell(Vector3(.011*d,.156,-.111),Vector3.ONE*.003,8,6,Shaper.PLAIN,HAIR)
	piece(torso,s)
	s = Shaper.new()
	s.ell(Vector3.ZERO,Vector3(.123,.12,.119),36,22,Shaper.PLAIN,SKIN)
	s.ell(Vector3(0,.04,.02),Vector3(.125,.092,.115),32,18,Shaper.PLAIN,HAIR)
	for j in 5:
		s.ell(Vector3((j-2)*.032,.087+.008*sin(j),-.063),Vector3(.033,.03,.03),18,10,Shaper.PLAIN,HAIR)
	s.ell(Vector3(0,-.029,-.115),Vector3(.012,.01,.011),14,8,Shaper.PLAIN,SKIN)
	for d in [-1,1]:
		s.ell(Vector3(d*.118,-.016,0),Vector3(.022,.029,.018),16,10,Shaper.PLAIN,SKIN)
		s.ell(Vector3(d*.056,-.041,-.093),Vector3(.024,.012,.01),16,8,Shaper.PLAIN,Color("f69886"))
		s.ell(Vector3(d*.045,.017,-.111),Vector3(.016,.003,.003),14,6,Shaper.PLAIN,HAIR)
	piece(face,s)
	mouth = oval(face,Vector3(0,-.054,-.106),Vector3(.017,.012,.006),Color("852e36"))
	for d in [-1,1]:
		var eye := oval(face,Vector3(d*.044,-.012,-.111),Vector3(.012,.016,.008),Color("2d2028"))
		oval(eye,Vector3(-.003,.005,-.007),Vector3.ONE*.0036,Color.WHITE)
		eyes.append(eye)
		tears.append(oval(face,eye.position,Vector3(.006,.012,.006),Color("8de5ff")))
		var arm := limb(torso,Vector3(.11*d,.183,0),.107,.042,GOLD)
		arms.append(arm)
		var elbow := limb(arm,Vector3.DOWN*.107,.102,.035,MILK)
		elbows.append(elbow)
		oval(elbow,Vector3.DOWN*.109,Vector3(.031,.039,.033),SKIN)
		oval(elbow,Vector3(-d*.023,-.102,-.016),Vector3(.015,.02,.013),SKIN)
		var thigh := limb(self,Vector3(.062*d,.3,0),.135,.053,BLUE)
		thighs.append(thigh)
		var knee := limb(thigh,Vector3.DOWN*.135,.13,.044,BLUE)
		knees.append(knee)
		var sock := Shaper.new()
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
		eyes[i].scale.y = lerpf(smoothstep(0,.105,absf(fmod(t,3.1)-1.66)),.12,cry)
		tears[i].visible = cry > .2
		var f := fmod(t*2.5+i*.42,1.0)
		tears[i].position = Vector3(side*.044,-.033-.089*f,-.111+.025*f)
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
