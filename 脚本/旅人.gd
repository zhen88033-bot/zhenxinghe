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
var gear := true  ## 背包和围巾
var body := Node3D.new()
var props := preload("res://脚本/生活道具.gd").new()
const HIP := Vector3(0,.83,0)
var legs: Array[Node3D] = []

const Figure := preload("res://脚本/人物造型.gd")

func _part(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	parent.add_child(part)
	return part

func _joint(at: Vector3) -> Node3D:
	var joint := Node3D.new()
	add_child(joint)
	joint.position = at
	return joint

func _ready() -> void:
	add_child(body)
	add_child(props)
	var navy := pants
	var skin := skin_tone
	var torso := Figure.new()
	torso.head(skin,hair,long_hair,true,gear)
	torso.jacket(coat)
	if gear:
		torso.pack(Color("a55932"))
		torso.scarf()
	_part(body,torso.mesh())
	var upper := Figure.new()
	upper.sleeve(coat,false)
	var lower := Figure.new()
	lower.sleeve(coat,true)
	var thigh := Figure.new()
	thigh.trousers(navy,true)
	var calf := Figure.new()
	calf.shin(navy,0,.43)
	var pupil := Figure.new()
	pupil.ell(Vector3.ZERO,Vector3(.015,.62,.011),12,8,Shaper.PLAIN,Figure.INK)
	pupil.ell(Vector3(-.004,.22,-.01),Vector3(.004,.125,.003),8,4,Shaper.PLAIN,Color.WHITE)
	var meshes := [upper.mesh(),lower.mesh(),thigh.mesh(),calf.mesh(),pupil.mesh()]
	for side in [-1,1]:
		arms.append(_part(self,meshes[0]))
		sleeves.append(_part(self,meshes[1]))
		var palm := Figure.new()
		palm.ell(Vector3.ZERO,Vector3(.046,.068,.051),12,7,Shaper.PLAIN,skin)
		palm.ell(Vector3(-side*.028,0,-.038),Vector3(.021,.037,.023),8,5,Shaper.PLAIN,skin)
		hands.append(_part(self,palm.mesh()))
		var leg := _joint(Vector3(side*.105,.83,0))
		legs.append(leg)
		_part(leg,meshes[2])
		var knee := Node3D.new()
		leg.add_child(knee)
		knee.position.y = -.4
		knees.append(knee)
		_part(knee,meshes[3])
		var eye := _part(body,meshes[4])
		eye.position = Vector3(side*.056,1.553,-.155)
		eye.scale.y = .031
		eyes.append(eye)

func _segment(part: MeshInstance3D, a: Vector3, b: Vector3, width: float) -> void:
	var axis := b-a
	part.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(width,axis.length()+.098,width)),(a+b)*.5)

# 两段手臂按腕部目标反解，肘部自然向外、向下弯。
func reach(i: int, target: Vector3) -> void:
	var side := i*2-1
	var shoulder := body.transform * Vector3(side*.247,1.28,0)
	var delta := (target-shoulder).limit_length(.602)
	var pole := Vector3(side*.54,-1,.6).slide(delta.normalized()).normalized()
	var elbow := shoulder+delta*.5+pole*sqrt(maxf(0,.302*.302-delta.length_squared()*.25))
	_segment(arms[i],shoulder,elbow,.155)
	_segment(sleeves[i],elbow,shoulder+delta,.129)
	hands[i].position = shoulder+delta

func bend(angle: float) -> void:
	body.rotation.x = angle
	body.position = HIP-body.basis*HIP

func reset_pose(first: bool) -> void:
	body.visible = not first
	for eye in eyes: eye.scale.y = .031
	bend(0)
	props.clear()
	for i in 2:
		legs[i].visible = not first
		legs[i].rotation.x = 0
		knees[i].rotation.x = 0
		reach(i,Vector3((i*2-1)*.3,.708,-.07))

func pose(yaw: float, pitch: float, stride: float, airborne: bool, flying: bool, carry := false, weak := false, first := false) -> void:
	reset_pose(first)
	rotation = Vector3(pitch*.28 if flying else 0.0,yaw,0)
	for i in 2:
		var side := i*2-1
		var swing := side * (.26 if airborne else stride)
		legs[i].rotation.x = swing
		knees[i].rotation.x = -maxf(0,-swing)*.5
		var arm := Basis.from_euler(Vector3(-swing*.82,0,side*(1.28 if flying else .52 if airborne else .09)))
		reach(i,Vector3(side*.247,1.28,0)+arm*Vector3(0,-.59,-.03))
	if carry: parcel(Vector3(0,1.13+absf(stride)*.028,-.43 if not first else -.56))
	elif weak: tired(Time.get_ticks_msec()*.006)

## 坐在椅子上：大腿朝前，小腿垂下，手放在桌上。lean 往前趴，1 是趴在桌上睡
func sit(yaw: float, lean := 0.0, hand := -1) -> void:
	reset_pose(false)
	rotation = Vector3(0,yaw,0)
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
	reach(0,Vector3(.015,1.01,-.28))
	reach(1,Vector3(.18,.76,-.22))
