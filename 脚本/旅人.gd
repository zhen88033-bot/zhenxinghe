extends Node3D
## 面向局部 -Z，脚底为原点。步幅沿用脚步声的相位。
var arms: Array[Node3D] = []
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
	var coat := Color("386984")
	var navy := Color("243149")
	var scarf := Color("df6138")
	var skin := Color("edb58d")
	_part(self, Vector3(0, 1.08, 0), Vector3(.51,.74,.36), coat)
	_part(self, Vector3(0, 1.53, -.04), Vector3(.32,.36,.32), skin)
	_part(self, Vector3(0, 1.56, .035), Vector3(.40,.42,.37), coat)
	_part(self, Vector3(0, 1.38, 0), Vector3(.49,.16,.46), scarf)
	_part(self, Vector3(-.12, 1.21, .19), Vector3(.13,.41,.055), scarf).rotation.z = -.28
	_part(self, Vector3(.055, 1.08, .18), Vector3(.30,.39,.17), Color("985a36"))
	_part(self, Vector3(.055, 1.16, .23), Vector3(.30,.18,.10), Color("cf9052"))
	_part(self, Vector3(.055, 1.11, .28), Vector3(.044,.06,.02), Color("ffdf92"))
	for side in [-1, 1]:
		var arm := _joint(Vector3(side * .247, 1.28, 0))
		arms.append(arm)
		_part(arm, Vector3(0,-.24,0), Vector3(.155,.60,.17), coat)
		_part(arm, Vector3(0,-.53,-.03), Vector3(.115,.17,.13), skin)
		var leg := _joint(Vector3(side * .115, .83, 0))
		legs.append(leg)
		_part(leg, Vector3(0,-.34,0), Vector3(.205,.82,.23), navy)
		_part(leg, Vector3(0,-.746,-.053), Vector3(.19,.17,.32), Color("503730"))

func pose(yaw: float, pitch: float, stride: float, airborne: bool, flying: bool) -> void:
	rotation.y = yaw
	rotation.x = pitch * .28 if flying else 0.0
	for i in 2:
		var side := i * 2 - 1
		legs[i].rotation.x = side * (.26 if airborne else stride)
		arms[i].rotation.x = -legs[i].rotation.x * .82
		arms[i].rotation.z = side * (1.28 if flying else (.52 if airborne else .09))
