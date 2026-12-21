extends RefCounted
## 相位每过 π 换一次支撑脚。两段腿在局部空间求解，鞋底保持水平。
const THIGH := .4
const ANKLE := .11

static func drop_at(phase: float, span: float, height: float) -> float:
	var length := height-ANKLE
	var reach := span*absf(cos(phase))
	return length-sqrt(length*length-reach*reach)+.012*span

static func step(leg: Node3D, knee: Node3D, shoe: Node3D, phase: float, span: float, height: float, direction := Vector3.FORWARD) -> void:
	if span == 0:
		leg.basis = Basis.IDENTITY
		knee.basis = Basis.IDENTITY
		shoe.basis = Basis.IDENTITY
		return
	var calf := height-ANKLE-THIGH
	var lift := maxf(0,sin(phase))
	var offset := -direction*span*cos(phase)
	offset.y = ANKLE-leg.position.y+lift*lift*span*(.37+span*.46)
	var distance := minf(offset.length(),THIGH+calf)
	var flex := acos(clampf((distance*distance-THIGH*THIGH-calf*calf)/(2*THIGH*calf),-1,1))
	var pitch := atan2(-offset.z,-offset.y)
	var roll := asin(clampf(offset.x/offset.length(),-1,1))
	var bend := atan2(calf*sin(flex),THIGH+calf*cos(flex))
	leg.basis = Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,bend)
	knee.rotation.x = -flex
	shoe.basis = (leg.basis*knee.basis).transposed()*Basis(Vector3.RIGHT,-span*lift*maxf(0,cos(phase)))

static func attach(leg: Node3D, calf: Mesh, boot: Mesh, height: float, cutoff := 0.0) -> MeshInstance3D:
	var knee := MeshInstance3D.new()
	knee.mesh = calf
	knee.position.y = -THIGH
	knee.visibility_range_end = cutoff
	leg.add_child(knee)
	var shoe := MeshInstance3D.new()
	shoe.mesh = boot
	shoe.position.y = THIGH+ANKLE-height
	shoe.visibility_range_end = cutoff
	knee.add_child(shoe)
	return knee
