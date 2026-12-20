extends Node3D
## 面向局部 -Z，脚底为原点。步幅沿用脚步声的相位。
var arms: Array[MeshInstance3D] = []
var sleeves: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var knees: Array[Node3D] = []
var eyes: Array[MeshInstance3D] = []
var body := Node3D.new()
var props := preload("res://脚本/生活道具.gd").new()
const HIP := Vector3(0,.83,0)
var legs: Array[Node3D] = []

func _part(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mesh.material = mat
	part.mesh = mesh
	parent.add_child(part)
	part.position = at
	part.scale = size
	return part

func _joint(at: Vector3) -> Node3D:
	var joint := Node3D.new()
	add_child(joint)
	joint.position = at
	return joint

func _ready() -> void:
	add_child(body)
	add_child(props)
	var coat := Color("386984")
	var navy := Color("243149")
	var scarf := Color("df6138")
	var skin := Color("edb58d")
	_part(body, Vector3(0, 1.08, 0), Vector3(.51,.74,.36), coat)
	_part(body, Vector3(0, 1.53, -.04), Vector3(.32,.36,.32), skin)
	_part(body, Vector3(0, 1.56, .035), Vector3(.40,.42,.37), coat)
	_part(body, Vector3(0, 1.38, 0), Vector3(.49,.16,.46), scarf)
	_part(body, Vector3(-.12, 1.21, .19), Vector3(.13,.41,.055), scarf).rotation.z = -.28
	_part(body, Vector3(.055, 1.08, .18), Vector3(.30,.39,.17), Color("985a36"))
	_part(body, Vector3(.055, 1.16, .23), Vector3(.30,.18,.10), Color("cf9052"))
	_part(body, Vector3(.055, 1.11, .28), Vector3(.044,.06,.02), Color("ffdf92"))
	for side in [-1, 1]:
		arms.append(_part(self,Vector3.ZERO,Vector3.ONE,coat))
		sleeves.append(_part(self,Vector3.ZERO,Vector3.ONE,coat))
		hands.append(_part(self,Vector3.ZERO,Vector3(.112,.123,.105),skin))
		var leg := _joint(Vector3(side*.115,.83,0))
		legs.append(leg)
		_part(leg,Vector3(0,-.2,0),Vector3(.205,.49,.23),navy)
		var knee := Node3D.new()
		leg.add_child(knee)
		knee.position.y = -.4
		knees.append(knee)
		_part(knee,Vector3(0,-.17,0),Vector3(.176,.435,.19),navy)
		_part(knee,Vector3(0,-.346,-.053),Vector3(.19,.17,.32),Color("503730"))
		eyes.append(_part(body,Vector3(side*.061,1.554,-.187),Vector3(.022,.031,.018),navy))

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

func parcel(at: Vector3) -> void:
	props.put("包裹",at)
	for i in 2: reach(i,at+Vector3((i*2-1)*.235,-.055,.056))

func tired(t: float) -> void:
	bend(-.32+.055*sin(t))
	reach(0,Vector3(.015,1.01,-.28))
	reach(1,Vector3(.18,.76,-.22))
