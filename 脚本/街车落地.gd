extends "res://脚本/家用车损.gd"
## 挂在翻滚刚体上，街车自己只换网格。火焰和烟始终朝天，车辆回池时还原。
var shell_mesh: Mesh
var crew: float
var generation := 0

func attach(actor):
	set_process(false)
	shell_mesh = actor.mesh
	crew = actor.get_instance_shader_parameter("crew")

func recycle(actor):
	actor.mesh = shell_mesh
	actor.set_instance_shader_parameter("coat",actor.coat)
	actor.set_instance_shader_parameter("crew",crew)
	actor.set_instance_shader_parameter("signal",0.0)
	hide()

func raise_stage(actor, level: int):
	if level <= stage: return
	stage = level
	actor.mesh = crumple(Transform3D(Basis(Vector3.UP,-PI/2),Vector3.ZERO),shell_mesh,actor.half-.05,stage)
	if stage >= 3:
		age = 0 if stage==3 else FUSE
		actor.set_instance_shader_parameter("crew",0.0)
	if stage == 4:
		actor.set_instance_shader_parameter("coat",Color("242221"))
		actor.set_instance_shader_parameter("signal",0.0)

func step(actor, dt: float) -> bool:
	if stage < 2 or age >= END: return false
	basis = actor.basis.inverse()
	hood = actor.basis * Vector3(0,.8,-actor.half*.62)
	hood.y = maxf(hood.y,.48-actor.basis.y.y*.15)
	if age >= 0: age += dt
	if age >= END:
		_clear()
		age = END
		return false
	if age >= FUSE and not burst:
		raise_stage(actor,4)
		_blast()
		show_effects(true)
		return true
	show_effects(true)
	return false
