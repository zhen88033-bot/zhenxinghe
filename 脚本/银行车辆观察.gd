extends Node3D
## J3 只观察银行旁的普通服务车辆。没有任务、路线、时间、安保设备或攻击交互。
const Art := preload("res://脚本/商务外勤造型.gd")
var p: Player
var cooldown := 0.0

static func install(street: Node3D) -> Node3D:
	var n = load("res://脚本/银行车辆观察.gd").new()
	n.name = "银行服务车辆观察"
	street.add_child(n)
	n.transform = street.rooms["银行"].transform.translated_local(Vector3(-3.4,0,8.15)).rotated_local(Vector3.UP,PI/2)
	n.p = street.player
	var s := Shaper.quick()
	Art.van(s,Vector3.ZERO,Color("839494"),true)
	n.add_child(s.build("银行服务车外观"))
	var sign := Label3D.new()
	sign.font = preload("res://资源/字体.tres")
	sign.text = "银行押运车辆 · 仅供观察"
	sign.font_size = 48
	sign.pixel_size = .003
	sign.position = Vector3(.94,1.31,0)
	sign.rotation.y = PI/2
	sign.visibility_range_end = 20
	n.add_child(sign)
	var clerk := preload("res://脚本/旅人.gd").new()
	clerk.gear=false
	clerk.grown("会计",true,1391,38,false)
	clerk.position=Vector3(1.2,0,-1.9)
	n.add_child(clerk)
	if clerk.is_node_ready(): clerk.pose(-PI/2,0,0,false,false)
	else: clerk.ready.connect(func(): clerk.pose(-PI/2,0,0,false,false),CONNECT_ONE_SHOT)
	return n

func _physics_process(dt: float) -> void:
	if cooldown>0: cooldown-=dt
	if not p or cooldown>0: return
	if global_position.distance_to(p.global_position)<2.8:
		p.notice.emit("工作人员：请与车辆保持距离，留出人行通道")
		cooldown=9.0
