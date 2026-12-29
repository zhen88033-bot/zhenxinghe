extends Node3D
## 每次交互夹一口。物件跟腕部走，咀嚼结束才结算；中途起身不扣这一口。
var player:Player
var order:Dictionary
var elapsed:=0.0
var food:MeshInstance3D
var yaw:=0.0

func start(p:Player,o:Dictionary) -> void:
	player=p
	order=o
	process_priority=-1
	p._avatar.add_child(self)
	var delta:Vector3=o.dish.global_position-p.global_position
	yaw=atan2(-delta.x,-delta.z)
	var s:=Shaper.quick()
	if o.row[0]=="羊肉烩菜":
		s.tube(Vector3(0,0,.05),Vector3(0,0,-.14),.009,.005,8,Shaper.METAL,Color("c4d2db"),true)
		s.ell(Vector3(0,0,-.16),Vector3(.03,.007,.043),12,4,Shaper.GLOSS,Color("e2e9ec"))
	else:
		for k in [-1,1]:
			s.tube(Vector3(k*.015,0,.09),Vector3(k*.004,0,-.16),.005,.003,8,Shaper.WOOD,Color("e4aa5f"),true)
	add_child(s.build("餐具"))
	s=Shaper.quick()
	s.ell(Vector3.ZERO,Vector3(.022,.015,.021),10,5,Shaper.PLAIN,Color(o.row[7][0]))
	food=s.build("夹起的一口")
	add_child(food)
	food.position.z=-.16
	_process(0)

func tick(dt:float) -> bool:
	elapsed+=dt
	if elapsed<1.64:return false
	order.left-=1
	order.dish.get_child(order.left).hide()
	return true

func _process(_dt:float) -> void:
	if not player.shop_seated or not is_instance_valid(order.dish):return
	var actor:=player._avatar
	var first:=not player.third_person or player._boom<=.65
	actor.show()
	actor.position=Vector3.DOWN*.36
	actor.sit(yaw,.11)
	if first:actor.reset_pose(true)
	var lift:=smoothstep(.32,.87,elapsed)*(1-smoothstep(1.07,1.6,elapsed))
	var chew:=maxf(0,sin((elapsed-.94)*20))*smoothstep(.9,1.05,elapsed)
	actor.head.rotation.x=-.14+lift*.10-.052*chew
	var plate:Vector3=actor.to_local(order.dish.global_position)
	var mouth:Vector3=actor.body.transform*actor.head.position+Vector3(.025,.015,-.15)
	var tip:=plate.lerp(mouth,lift)
	tip.y+=.06+.06*sin(lift*PI)
	var hand:=tip+Vector3(.113,.10-lift*.15,.064)
	actor.reach(1,Vector3(.22,.95,-.26).lerp(hand,smoothstep(0,.32,elapsed)))
	position=actor.hands[1].position
	look_at(actor.to_global(tip))
	food.visible=elapsed>.32 and elapsed<.92

func stop() -> void:
	set_process(false)
	hide()
	player._avatar.reset_pose(false)
	player._avatar.visible=player.third_person and player._boom>.65
	player._avatar.position=Vector3.ZERO
	queue_free()
