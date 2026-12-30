extends "res://脚本/活计.gd"
## 只有现场互动有效：各工序有自己的可碰实体，按住 E、离开/松开会停。工序做完改变实物，末件才记一份工资。
const Orders := preload("res://脚本/居民服务订单账.gd")
const Visual := preload("res://脚本/居民服务美术.gd")
const Art := preload("res://脚本/沿街陈设.gd")
const Tool := preload("res://脚本/搬货.gd")
const BODY := preload("res://资源/网格/物件_皮卡_车身.res")
const TIRE := preload("res://资源/网格/物件_皮卡_轮.res")
const SKY := Color("4f8fa9")
const STEEL := Color("b0b5bd")
const CLOTH := Color("c6a9a0")
const INK := Color("29323b")
const PHONE_TOUCH := 5
const PHONE_PICKUP := 6
const PHONE_HANDOVER := 7
const PHONE_TOUCH_NAMES := ["屏幕上半部", "屏幕下半部"]
const STAGE := {
	9:["拿喷壶","给顾客润洗","拿理发剪","按要求修剪","拿吹风机","吹干头发"],
	13:["检查污渍并取衣服","装进洗衣机","启动滚筒","取出洗好的衣服","在工作台熨平"],
	11:["接收坏屏手机","用工具拆下坏屏","取正确的替换屏","装好新的屏幕","按电源试机","逐区试触","拿起已验手机","在交付盒放好手机"],
	3:["摇起千斤顶","松开螺栓卸旧轮","取备胎","装上备胎并紧固","放下千斤顶"]
}
var npc_mode := false
var npc_hand: Node3D
var service_order := {}
var kind := 0
var seed_n := 0
var ticket_code := "A"
var index := 0
var held := -1
var elapsed := 0.0
var completed := false
var fail := false
var stage_spots := []
var props := []
var labels := []
var scene: Node3D
var payload: Node3D
var carried_from := -1
var wet_hair: Node3D
var client_cape: Node3D
var clippings: Array[Node3D] = []
var resumes := {}
var wrong_spots: Array = []
var sound_due := .0
var wash_sound_due := .0
var washing := 0.0
var wash_bubbles: Node3D
var wash_knob: Node3D
var packed_band: Node3D
var wash_node: Node3D
var wash_prev := 0.0
var wash_status: Label3D
var wash_led: MeshInstance3D
var iron_model: Node3D
var iron_home := Vector3.ZERO
var steam: MeshInstance3D
var panel_text: Label3D
var screen_icons: Node3D
var screen_scrap: Node3D
var suction: Node3D
var screen_detached := false
var phone_touch_mask := 0
var phone_touch_spots: Array[StaticBody3D] = []
var phone_handover: Node3D
var spots_extra := []
var phone_body: Node3D
var old_screen: Node3D
var new_screen: Node3D
var correct_screen := 0
var screen_lamp: MeshInstance3D
var crack: Node3D
var car: Node3D
var jack: Node3D
var jack_arm: Node3D
var jack_lift: Node3D
var wheel_hub: Node3D
var wrench: Node3D
var wheel: Node3D
var wheel_home := Vector3.ZERO
var used_wheel: Node3D
var lug_bolts: Array[Node3D] = []
var spare_wheel: Node3D
var car_body: StaticBody3D
var dirt: Node3D
var fresh: Node3D

class Held extends Node3D:
	var task
	var motion := .0
	var working := false
	func prompt() -> String: return "放回手里的工具 / 工件"
	func use() -> void:
		if is_instance_valid(task): task.put_back()
	func _process(_dt: float) -> void:
		pose_tool()
	func pose_tool() -> void:
		if not is_instance_valid(task) or task.over or not is_instance_valid(task.post.player): return
		var p: Player=task.post.player
		var body: Node3D=p._avatar
		visible=not p.riding and not p.flying and not p.shop_seated and not p.baby
		if not visible or not get_child_count(): return
		var item:=get_child(0) as Node3D
		var both: bool=task.kind in [3,13]
		var wave := sin(motion*8)*.022 if working else 0.0
		# 第三人称用角色世界坐标和真实手腕，而不是让轮胎悬在追尾摄像机前。
		if p.third_person and body.visible:
			body.reach(1,Vector3(.24,1.04+wave,-.41))
			if both: body.reach(0,Vector3(-.24,1.04+wave,-.41))
			var at: Vector3=(body.hands[0].global_position+body.hands[1].global_position)/2 if both else body.hands[1].global_position
			global_transform=Transform3D(body.global_basis.orthonormalized(),at+body.global_basis*Vector3(0,.025,-.055))
			item.scale=Vector3.ONE*.84 if task.kind==3 else Vector3.ONE
		else:
			# 第一视角复用旅人本身的皮肤和工服袖子，手腕姿态与拿在眼前的工件对应。
			if not p.third_person:
				body.show()
				body.pose(p._yaw,0,0,false,false,true,false,true)
				body.transform=p.cam.transform.translated_local(Vector3(0,-1.47,0))
				body.reach(1,Vector3(.22,1.06+wave,-.51))
				if both: body.reach(0,Vector3(-.23,1.04+wave,-.50))
			transform=Transform3D(Basis(Vector3.BACK,wave*3),Vector3(.12 if both else .24,-.40+wave,-.58))
			item.scale=Vector3.ONE*.44 if task.kind==3 else Vector3.ONE

func setup(id: int,n: int) -> void:
	kind = id
	seed_n = n
	title = {9:"顾客美发",13:"干洗熨烫",11:"维修破屏",3:"换轮胎"}[kind]
	minutes = {9:1.2,13:1.0,11:1.4,3:1.5}[kind]
	brief = title+" · "+STAGE[kind][0]
	correct_screen = n%3
	ticket_code=["A","B","C","D"][n%4]

func begin() -> void:
	var u = post.unit
	scene = Node3D.new()
	scene.name = "居民服务工件"
	u.add_child(scene)
	match kind:
		9: _salon()
		13: _laundry()
		11: _phone()
		3: _garage()
	if fail:
		# 没空位，不给免费工资，也不占客户的座和机器。
		if not npc_mode:
			var p = post
			p.call_deferred("_abandon")
		return
	service_order = Orders.reserve(post.player.life,String(u.name),kind,post.today(),npc_mode,seed_n)
	if service_order.is_empty():
		fail = true
		if not npc_mode: post.call_deferred("_abandon")
		return
	_refresh()

func _box(at: Vector3,size: Vector3,tint: Color,glow := false,parent: Node3D = null) -> MeshInstance3D:
	return post.unit._box(scene if parent==null else parent,at,size,tint,glow)

func _model(parent: Node3D,at: Vector3) -> Node3D:
	var m := Node3D.new()
	parent.add_child(m)
	m.position = at
	return m

func _label(text: String,at: Vector3,parent: Node3D = null) -> Label3D:
	var l: Label3D = post.unit._text(scene if parent==null else parent,text,at,.075,Color("fff2cf"))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return l

func _stage(i: int,at: Vector3,size: Vector3,prop: Node3D = null) -> void:
	while stage_spots.size()<=i:
		stage_spots.append(null)
		props.append(null)
		labels.append(null)
	var spot: StaticBody3D = post.unit._handle(scene,at-size.y/2*Vector3.UP,size,func(): return _stage_words(i),use.bind(i))
	stage_spots[i] = spot
	props[i] = prop
	spot.name = "工序%d"%i
	spot.set_meta("mid",Vector3.UP*size.y/2)
	labels[i] = _label(STAGE[kind][i],at+Vector3.UP*(size.y/2+.12))
	labels[i].hide()

func step() -> String:
	if fail: return "暂时没有工位"
	if completed: return "已交付"
	if kind==13 and index==3 and washing>0: return "滚筒清洗中 · 还剩 %.0f 秒"%ceilf(washing)
	if kind==11 and index==2: return "读取工单，拿 %s 口替换屏"%["A","B","C"][correct_screen]
	if kind==11 and index==PHONE_TOUCH:
		if phone_touch_mask==0: return "用准星分别点屏幕上、下两区 · 0/2"
		return "再试 " + PHONE_TOUCH_NAMES[1 if phone_touch_mask==1 else 0] + " · 1/2"
	if kind==13 and index==0: return "核对工单 %s，托取同号衣物"%ticket_code
	return STAGE[kind][mini(index,STAGE[kind].size()-1)]+(" · %d%%"%int(elapsed/_duration(index)*100) if elapsed>0 else "")

func _other_tool(i: int) -> bool:
	return kind==9 and i%2==0 and i!=index and i<props.size() and is_instance_valid(props[i]) and props[i].visible and not is_instance_valid(payload)
func _stage_words(i: int) -> String:
	if i==index: return step()
	return STAGE[kind][i]+"（核对当前工序）" if _other_tool(i) else ""
func _wrong(at: Vector3,size: Vector3,n: int,words: String,reason: String) -> StaticBody3D:
	var record := {"stage":n,"label":words}
	var spot: StaticBody3D=post.unit._handle(scene,at-size.y/2*Vector3.UP,size,func(): return words if index==n else "",func():
		if index==n and is_instance_valid(record.get("node")) and _reachable(record.node): post.say(reason))
	spot.set_meta("mid",size.y/2*Vector3.UP)
	record.node=spot
	wrong_spots.append(record)
	return spot
func _ticket(at: Vector3,detail: String) -> void:
	var card:=Visual.order_clip(scene,at,kind)
	var tag:=_label("工单 "+ticket_code+"\n"+detail,Vector3(0,.031,.035),card)
	tag.modulate=Color("3f5750")
	tag.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	tag.rotation.x=-PI/2
	tag.pixel_size*=.40
	tag.outline_size=1
func _retains(i: int) -> bool:
	return (kind==9 and i==3) or (kind==13 and i==4) or (kind==3 and i in [0,1,4]) or (kind==11 and i==1)
func _refresh() -> void:
	if npc_mode:
		for h in scene.find_children("*","StaticBody3D",true,false): h.collision_layer=0
		for i in labels.size():
			if is_instance_valid(labels[i]): labels[i].visible = i==index
		return
	for i in stage_spots.size():
		if is_instance_valid(stage_spots[i]):
			stage_spots[i].collision_layer = 2 if (i==index and not (kind==13 and i==3 and washing>0) and not (kind==11 and i in [2,PHONE_TOUCH])) or _other_tool(i) else 0
		if is_instance_valid(labels[i]): labels[i].visible = i==index
	for q in wrong_spots: q.node.collision_layer=2 if q.stage==index else 0
	for i in spots_extra.size():
		spots_extra[i].collision_layer = 2 if kind==11 and index==2 else 0
	if kind==11 and index==2 and is_instance_valid(labels[2]): labels[2].text = "取 %s 口替换屏"%["A","B","C"][correct_screen]
	for h in phone_touch_spots:
		h.collision_layer=2 if index==PHONE_TOUCH else 0
	if kind==11 and index==PHONE_TOUCH: labels[PHONE_TOUCH].text=step()

func _duration(i: int) -> float:
	match kind:
		9: return [.25,1.0,.25,2.6,.25,1.1][i]
		13: return [.7,.6,.5,.5,2.0][i]
		11: return [.6,1.5,.25,1.4,.8,.35,.25,.45][i]
		3: return [1.5,1.7,.4,1.5,1.2][i]
	return 1.0

func _reachable(at: Node3D) -> bool:
	return not post.player.riding and not post.player.flying and not post.player.shop_seated and post.player.eye().distance_to(at.global_position+at.get_meta("mid",Vector3.ZERO))<3.1

func use(i: int) -> void:
	if over or fail or i>=stage_spots.size(): return
	if kind==13 and i==3 and washing>0: return
	if kind==11 and i==PHONE_TOUCH: return # 必须分别触碰真机上的两处
	if not is_instance_valid(stage_spots[i]) or not _reachable(stage_spots[i]): return
	if i!=index:
		if _other_tool(i): post.say("先按工单做： "+STAGE[kind][index])
		return
	if held!=i: elapsed=float(resumes.get(i,0.0)) if _retains(i) else 0.0
	held = i
	sound_due=0.0
	if kind==13 and i==4: fresh.show()
	if kind==11 and i==4: _display_power(.12)

func choose_screen(i: int) -> void:
	if kind!=11 or index!=2 or over or fail or i<0 or i>=spots_extra.size() or not _reachable(spots_extra[i]): return
	if i!=correct_screen:
		post.say("接口形状对不上，看看工单上的字母")
		return
	new_screen = props[2].get_child(i).get_node("屏件")
	if _take(new_screen,2):
		_foley(Foley.CLICK,-12.0)
		_advance()

func _phone_touch_words(part: int) -> String:
	if over or fail or index!=PHONE_TOUCH: return ""
	return PHONE_TOUCH_NAMES[part]+(" · 已通过" if (phone_touch_mask & (1<<part))!=0 else " · 试触")

func _test_phone_touch(part: int) -> void:
	if kind!=11 or over or fail or index!=PHONE_TOUCH or part<0 or part>=phone_touch_spots.size(): return
	if not screen_lamp.visible or not screen_icons.visible: return
	if not npc_mode and not _reachable(phone_touch_spots[part]): return
	var bit:=1<<part
	if (phone_touch_mask & bit)!=0:
		if not npc_mode: post.say("这一区已经响应，试试屏幕另一端")
		return
	phone_touch_mask |= bit
	if not npc_mode: _foley(Foley.CLICK,-14.0)
	panel_text.text = "两区通过 · 待交付" if phone_touch_mask==3 else "触点 1/2"
	elapsed=0.0
	if phone_touch_mask==3: _advance()
	else: _refresh()

func tick(dt: float) -> void:
	if over or fail: return
	if kind==13 and washing>0:
		washing = maxf(0,washing-dt)
		if wash_node: wash_node.rotation.z += dt*11
		if is_instance_valid(wash_bubbles): wash_bubbles.rotate_z(dt*4.7)
		var status := "清洗 %02d"%ceili(washing) if washing>0 else "洗毕"
		if is_instance_valid(wash_status) and wash_status.text!=status: wash_status.text=status
		wash_sound_due-=dt
		if wash_sound_due<=0:
			wash_sound_due=1.3
			Foley.play(stage_spots[2],Foley.SPLASH,-20.0,.85)
		if washing<=0:
			if is_instance_valid(wash_led): wash_led.material_override = Visual.material(Color("77b98e"),.4,.0,.9)
			if is_instance_valid(wash_bubbles): wash_bubbles.hide()
			Foley.play(stage_spots[2],Foley.BELL,-17.0)
			_refresh()
	if held!=index or not is_instance_valid(stage_spots[index]) or post.player.target!=stage_spots[index] or not post.unit.pressing() or not _reachable(stage_spots[index]):
		if held==index and elapsed>0 and _retains(index): resumes[index]=elapsed
		held = -1
		if not _retains(index): elapsed=0.0
		if is_instance_valid(payload): payload.working=false
		if is_instance_valid(steam): steam.hide()
		if is_instance_valid(wrench): wrench.hide()
		if is_instance_valid(suction): suction.hide()
		if kind==11 and index==3 and is_instance_valid(screen_lamp): screen_lamp.hide()
		if kind==3 and index==3 and is_instance_valid(wheel):
			wheel.hide()
			wheel_hub.show()
		return
	elapsed += dt
	var ratio := clampf(elapsed/_duration(index),0,1)
	# 动态反馈与玩家持续操作绑定，松手即停，不把工序做成自动播放。
	if is_instance_valid(payload):
		payload.motion = elapsed
		payload.working = true
		payload.pose_tool()
	sound_due-=dt
	if sound_due<=0: _action_sound()
	if kind==9 and index==1 and is_instance_valid(wet_hair):
		wet_hair.show()
		wet_hair.scale = Vector3.ONE*lerpf(.4,1.0,ratio)
		wet_hair.rotation.y = elapsed*.6
	if kind==9 and index==5 and is_instance_valid(wet_hair):
		wet_hair.scale = Vector3.ONE*lerpf(1,.2,ratio)
		wet_hair.rotation.y = elapsed*4.2
	if kind==9 and index==3:
		post.unit.client.suit.cut(lerpf(.25,1.0,ratio))
		for i in clippings.size(): clippings[i].visible = ratio>float(i+1)*.18
		if is_instance_valid(payload):
			var blade: Node3D = payload.get_child(0).get_node_or_null("剪刀")
			if is_instance_valid(blade):
				for i in 2: blade.get_child(i).rotation.y = (i*2-1)*(.13+.24*absf(sin(elapsed*13)))
	if kind==3 and index in [0,4]:
		var h := ratio if index==0 else 1-ratio
		car.position.y = h*.26
		jack_arm.rotation.z = -.22+.34*sin(elapsed*10)
		jack_lift.position.y = .13+h*.24
		jack_lift.rotation.z = .1*h
	if kind==3 and index in [1,3] and is_instance_valid(wrench):
		wrench.show()
		wrench.rotation.x=elapsed*8
		if index==1:
			wheel.position=wheel_home+Vector3.BACK*(.28*smoothstep(.55,1.0,ratio))
			for i in lug_bolts.size(): lug_bolts[i].visible = ratio>float(i+1)*.13
		else:
			wheel.show()
			wheel.position=wheel_home+Vector3.BACK*.28*(1-ratio)
			for i in lug_bolts.size(): lug_bolts[i].visible = ratio<float(i+1)*.17
	if kind==13 and index==2 and is_instance_valid(wash_knob): wash_knob.rotation.z=-ratio*1.3
	if kind==11 and index==1 and not screen_detached:
		old_screen.position=Vector3(0,.019+.08*ratio,0)
		old_screen.rotation.x=ratio*.68
		suction.show()
		suction.position=old_screen.position+Vector3(0,.016,-.01)
	if kind==11 and index==3:
		screen_lamp.show()
		screen_lamp.position=Vector3(0,.019+.10*(1-ratio),0)
		screen_lamp.rotation.x=-.35*(1-ratio)
	if kind==13 and index==4 and is_instance_valid(fresh):
		fresh.scale.y = lerpf(1,.40,ratio)
		iron_model.position = iron_home+Vector3(.04*sin(elapsed*5),.027,lerpf(.34,-.15,ratio))
		steam.show()
		steam.position = iron_model.position + Vector3.UP*(.1+.1*fmod(elapsed,1.0))
		steam.scale = Vector3.ONE*(.65+.28*absf(sin(elapsed*8)))
	if kind==11 and index==4: _display_power(ratio)
	if elapsed>=_duration(index): _done()

## NPC同样在实物工位上行走、持取对应模型、完成工序；不调用玩家工资/目标/按键。
func npc_tick(dt: float) -> void:
	if over or fail: return
	var a: Node3D = post.unit.npc_worker
	if not is_instance_valid(a): return
	if kind==13 and washing>0:
		washing=maxf(0,washing-dt)
		if wash_node: wash_node.rotation.z+=dt*11
		if is_instance_valid(wash_bubbles): wash_bubbles.rotate_z(dt*4.7)
		wash_status.text="清洗 %02d"%ceili(washing) if washing>0 else "洗毕"
		if washing<=0:
			wash_bubbles.hide()
			wash_led.material_override=Visual.material(Color("77b98e"),.4,.0,.9)
		return
	var spot: Node3D = stage_spots[index]
	var touch_part := 0 if (phone_touch_mask & 1)==0 else 1
	if kind==11:
		if index==2: spot=spots_extra[correct_screen]
		elif index==PHONE_TOUCH: spot=phone_touch_spots[touch_part]
	var at: Vector3 = post.unit.to_local(spot.global_position)
	var to := Vector3(at.x,.11,at.z+.65)
	if kind==11 and index==PHONE_HANDOVER:
		to=Vector3(at.x-signf(at.x)*.55,.11,at.z) # 从过道一侧靠近侧柜
	# 固定车间从车轮架先绕到车头一侧，不卡在车体里。
	if kind==3 and absf(a.position.x-to.x)>1.7 and a.position.x*to.x<0:
		to=Vector3(a.position.x if absf(a.position.z-4.0)>.2 else to.x,.11,4.0)
	if not post.unit._npc_move(a,to,dt): return
	a.rotation.y=atan2(a.position.x-at.x,a.position.z-at.z)
	a.reach(0,Vector3(-.18,1.0,-.44))
	a.reach(1,Vector3(.20,1.04+.045*sin(elapsed*9),-.45))
	elapsed+=dt
	var ratio:=clampf(elapsed/_duration(index),0,1)
	if kind==9 and index==1: wet_hair.show()
	if kind==9 and index==3:
		post.unit.client.suit.cut(ratio)
		for i in clippings.size(): clippings[i].visible=ratio>float(i+1)*.18
	if kind==3 and index in [0,4]:
		var h:=ratio if index==0 else 1-ratio
		car.position.y=h*.26
		jack_arm.rotation.z=-.22+.34*sin(elapsed*10)
		jack_lift.position.y=.13+h*.24
	if kind==3 and index in [1,3]:
		wrench.show()
		wrench.rotation.x=elapsed*8
	if kind==11 and index==1 and not screen_detached:
		old_screen.position=Vector3(0,.019+.08*ratio,0)
		old_screen.rotation.x=ratio*.68
		suction.show()
	if kind==13 and index==4:
		fresh.show()
		fresh.scale.y=lerpf(1,.40,ratio)
		iron_model.position=iron_home+Vector3(.04*sin(elapsed*5),.027,lerpf(.34,-.15,ratio))
		steam.show()
	if kind==11 and index==4: _display_power(ratio)
	if elapsed<_duration(index): return
	if kind==11 and index==2:
		new_screen=props[2].get_child(correct_screen).get_node("屏件")
		if _take(new_screen,2): _advance()
	elif kind==11 and index==PHONE_TOUCH: _test_phone_touch(touch_part)
	else: _done()

func _foley(clip: AudioStream,db := -13.0,pitch := 1.0) -> void:
	if index<stage_spots.size() and is_instance_valid(stage_spots[index]): Foley.play(stage_spots[index],clip,db,pitch)
func _action_sound() -> void:
	sound_due=.48
	match kind:
		9:
			if index==1: _foley(Foley.SPRAY,-15.0)
			elif index==3:
				sound_due=.23
				_foley(Foley.SNIP,-11.0)
			elif index==5: _foley(Foley.SPRAY,-19.0,1.15)
			else: _foley(Foley.CLOTH,-18.0)
		13:
			if index==4: _foley(Foley.CLOTH,-17.0,.9)
			elif index==2: _foley(Foley.CLICK,-14.0)
			else: _foley(Foley.CLOTH,-15.0)
		11:
			if index in [1,3]: _foley(Foley.CLICK,-12.0,1.2)
			elif index==4: _foley(Foley.SCAN,-17.0)
			else: _foley(Foley.PAPER,-16.0)
		3:
			if index in [0,4]: _foley(Foley.PUMP,-15.0,.85)
			elif index in [1,3]: _foley(Foley.WRENCH,-14.0)
			else: _foley(Foley.HIT,-18.0,.65)
func _display_power(ratio: float) -> void:
	if not is_instance_valid(screen_lamp): return
	var m := screen_lamp.material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission = Color("6496b9").lerp(Color("92d9a3"),ratio)
	m.emission_energy_multiplier = .35+ratio*.9
	m.albedo_color = Color("283647").lerp(Color("416f92"),ratio)
	if is_instance_valid(panel_text):
		panel_text.show()
		panel_text.text = "启动..." if ratio<.72 else "已亮屏 · 待触检"
	if is_instance_valid(screen_icons): screen_icons.visible=ratio>.72
func _advance() -> void:
	if is_instance_valid(wrench): wrench.hide()
	if is_instance_valid(steam): steam.hide()
	held = -1
	resumes.erase(index)
	elapsed = 0
	index += 1
	if _retains(index): elapsed=float(resumes.get(index,0.0))
	if is_instance_valid(payload): payload.working=false
	if index>=STAGE[kind].size():
		completed = true
		if npc_mode:
			over = true
			clear()
			post.unit.npc_completed(self)
		else: finish()
	else: _refresh()

func _has_payload() -> bool: return is_instance_valid(npc_hand) if npc_mode else is_instance_valid(payload)

func _take(ob: Node3D,from: int) -> bool:
	if npc_mode:
		if is_instance_valid(npc_hand): return false
		var actor: Node3D = post.unit.npc_worker
		if not is_instance_valid(actor): return false
		ob.hide()
		npc_hand = ob.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
		actor.add_child(npc_hand)
		npc_hand.position = Vector3(.20,1.0,-.45)
		npc_hand.scale = Vector3.ONE*.8
		npc_hand.show()
		carried_from = from
		return true
	if is_instance_valid(payload): return false
	if is_instance_valid(post.player.spare):
		post.say("先把手里的东西放下")
		return false
	# 同一份工件藏掉台面上的模型，手中拿的是它的复制件；放回/结单时恢复或消耗原件。
	ob.hide()
	payload = Held.new()
	payload.task = self
	post.player.cam.add_child(payload)
	payload.position = Vector3(.24,-.4,-.58)
	var m := ob.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
	payload.add_child(m)
	m.transform = Transform3D.IDENTITY
	if kind==3: m.scale = Vector3.ONE*.44
	m.show()
	post.player.spare = payload
	carried_from = from
	payload.pose_tool()
	return true

func _put(consumed := true) -> void:
	if npc_mode:
		if is_instance_valid(npc_hand): npc_hand.queue_free()
		npc_hand = null
		if carried_from>=0 and not consumed:
			var ob: Node3D = new_screen if kind==11 and carried_from==2 else props[carried_from]
			if is_instance_valid(ob): ob.show()
		carried_from = -1
		return
	if not is_instance_valid(payload): return
	if post.player.spare==payload: post.player.spare = null
	payload.queue_free()
	payload = null
	if carried_from>=0 and not consumed:
		var ob: Node3D = new_screen if kind==11 and carried_from==2 else props[carried_from]
		if is_instance_valid(ob): ob.show()
	carried_from = -1

func put_back() -> void:
	if not is_instance_valid(payload): return
	if _retains(index) and elapsed>0: resumes[index]=elapsed
	if kind==13 and index==4 and is_instance_valid(fresh): fresh.hide()
	if kind==11 and index==3 and is_instance_valid(screen_lamp): screen_lamp.hide()
	if kind==3 and index==3 and is_instance_valid(wheel):
		wheel.hide()
		wheel_hub.show()
	index = carried_from
	_put(false)
	elapsed = 0
	held = -1
	_refresh()
	post.say("放回了，随时再拿")

func _done() -> void:
	if over: return
	match kind:
		9:
			if index%2==0:
				if not _take(props[index],index): elapsed = 0; return
			else:
				if not _has_payload(): return put_back()
				_put(false)
				if index==3:
					post.unit.client.suit.cut(1.0)
					post.unit.client.look.style = "短发"
				if index==1:
					post.unit.client.suit.mood({"Fcl_EYE_Close":.22})
					if is_instance_valid(wet_hair): wet_hair.show()
				if index==5:
					post.unit.client.suit.mood({})
					if is_instance_valid(wet_hair): wet_hair.hide()
		13:
			if index==0:
				if not _take(props[0],0): elapsed=0; return
			elif index==1:
				_put()
				wash_node.show()
			elif index==2:
				washing = 6.0
				wash_status.text = "清洗 06"
				if is_instance_valid(wash_bubbles): wash_bubbles.show()
				wash_led.material_override = Visual.material(Color("e2b36d"),.4,.0,.9)
			elif index==3:
				if not _take(props[3],3): elapsed=0; return
				wash_node.hide()
			elif index==4:
				_put()
				fresh.show()
				if is_instance_valid(packed_band): packed_band.show()
		11:
			if index==1:
				screen_detached=true
				suction.hide()
				# 旧裂屏放回实际周转盒，不凭空消失。
				old_screen.reparent(screen_scrap,false)
				old_screen.transform=Transform3D(Basis.IDENTITY,Vector3(0,.029,0))
				old_screen.show()
				crack.show()
			elif index==2: return # 三块实体替换屏由各自的互动调用 choose_screen
			elif index==3:
				if not _has_payload(): return put_back()
				_put()
				screen_lamp.position=Vector3(0,.019,0)
				screen_lamp.rotation.x=0
				screen_lamp.show()
			elif index==4:
				_display_power(1.0)
			elif index==PHONE_TOUCH: return # 两处试触各由自身交互提交
			elif index==PHONE_PICKUP:
				if phone_touch_mask!=3 or not _take(phone_body,PHONE_PICKUP): elapsed=0.0; return
			elif index==PHONE_HANDOVER:
				if phone_touch_mask!=3 or carried_from!=PHONE_PICKUP or not _has_payload(): elapsed=0.0; return
				_put()
				phone_body.reparent(phone_handover,false)
				phone_body.transform=Transform3D(Basis.IDENTITY,Vector3(0,.030,0))
				phone_body.show()
		3:
			if index==1:
				wheel.hide()
				wheel.position=wheel_home
				wheel_hub.show()
				used_wheel.show()
			elif index==2:
				if not _take(spare_wheel,2): elapsed=0; return
			elif index==3:
				if not _has_payload(): return put_back()
				_put()
				wheel.position=wheel_home
				wheel.show()
				wheel_hub.hide()
				for b in lug_bolts: b.hide()
			elif index==4:
				car.position.y = 0
				jack_lift.position.y = .13
	_advance()

# ───────── O1 美发：真人坐上店里空椅子，喷壶、剪子、吹风机分别用在顾客头上 ─────────
func _salon() -> void:
	var u = post.unit
	if not u.seat_client(seed_n):
		fail = true
		return
	var q: Array = u.shop.seats[u.chair]
	var head: Vector3 = u.client.position+Vector3.UP*1.50
	client_cape=Visual.cape(u.client)
	for i in 4:
		var t:=Visual.tufts(scene,i)
		t.position=Vector3(u.client.position.x,.122,u.client.position.z)+Vector3((i%2-.5)*.35,0,(i/2-.5)*.28)
		t.hide()
		clippings.append(t)
	wet_hair = _model(scene,head)
	Visual.part(wet_hair,Vector3.ZERO,"润洗水珠",func(s):
		for i in 13:
			var angle := i*TAU/13
			s.ell(Vector3(cos(angle)*.113,(i%3-1)*.08,sin(angle)*.113),Vector3(.007,.017,.007),10,6,Shaper.GLOSS,Color("a2d8e2"))
	)
	wet_hair.hide()
	var x: float = q[1]
	var base := Art.spot(u.shop.b,false,x,.92,.43)
	_ticket(base+Vector3(0,.002,-.63),"洗剪吹 · 剪短")
	var a := _model(scene,base+Vector3(0,.02,-.36))
	Visual.spray(a)
	var b := _model(scene,base+Vector3(0,.025,0))
	Visual.scissors(b).name = "剪刀"
	var c := _model(scene,base+Vector3(0,.02,.36))
	Visual.dryer(c)
	# 窄托盘、消毒纸巾放在台面上，工具伸手可取且不会占更窄的过道。
	Visual.part(scene,base-Vector3.UP*.008,"美发操作托盘",func(s):
		Visual.box(s,Vector3(0,0,0),Vector3(.19,.016,.88),Shaper.SATIN_STEEL,Visual.STEEL)
		for k in [-1,1]: Visual.box(s,Vector3(k*.091,.015,0),Vector3(.018,.03,.88),Shaper.SATIN_STEEL,Visual.STEEL)
		for i in 5: Visual.box(s,Vector3(0,.025,.31+i*.008),Vector3(.12,.025,.008),Shaper.CLOTH,Visual.CREAM)
	)
	_stage(0,a.position+Vector3.UP*.1,Vector3(.30,.28,.27),a)
	_stage(1,head,Vector3(.42,.43,.4))
	_stage(2,b.position+Vector3.UP*.05,Vector3(.30,.22,.27),b)
	_stage(3,head,Vector3(.42,.43,.4))
	_stage(4,c.position+Vector3.UP*.1,Vector3(.30,.28,.27),c)
	_stage(5,head,Vector3(.42,.43,.4))

# ───────── O2 衣物工序：真衣服在员工台、滚筒、熨烫台间搬运 ─────────
func _garment(at: Vector3,dirty: bool,variant := 0) -> Node3D:
	var node := _model(scene,at)
	Visual.garment(node,dirty,variant)
	return node

func _laundry() -> void:
	var u = post.unit
	if not u.reserve_washer():
		fail = true
		return
	var i: int = u.washer
	var a := Art.spot(u.shop.b,true,-1.3,.91,.46)
	var b := Art.spot(u.shop.b,false,(i-1.5)*1.0,.48,.82)
	var c := Art.spot(u.shop.b,true,1.3,.91,.46)
	var fabric:=seed_n%3
	dirt = _garment(a,true,fabric)
	var label_n:=seed_n%4
	var other_code:String=["A","B","C","D"][(label_n+1)%4]
	_ticket(a+Vector3(0,.002,-.32),"衣签 "+ticket_code)
	_label("衣签 "+ticket_code,dirt.position+Vector3.UP*.17)
	Visual.garment_tag(dirt,label_n).position=Vector3(.13,.071,.12)
	# 试错衣物：相邻一件不是本单，实际线下核对纸标，不进入付费流程。
	var wrong_item:=_garment(a+Vector3(0,0,.47),true,(fabric+1)%3)
	Visual.garment_tag(wrong_item,(label_n+1)%4).position=Vector3(.13,.071,.12)
	_label("衣签 "+other_code,wrong_item.position+Vector3.UP*.16)
	_wrong(wrong_item.position+Vector3.UP*.1,Vector3(.35,.25,.30),0,"检查衣签 "+other_code,"这个是另单 "+other_code+"，找和本工单 "+ticket_code+" 一样的衣签")
	fresh = _garment(c,false,fabric)
	packed_band=Visual.folded_wrap(fresh)
	packed_band.hide()
	fresh.hide()
	# 滚筒节点是原店里的可见衣物，保留普通玩家自助洗衣功能。
	wash_node = u.shop.drum[i].node
	wash_prev = wash_node.rotation.z
	wash_bubbles=Visual.bubbles(scene)
	wash_bubbles.position=b
	wash_bubbles.rotation.y=wash_node.get_parent().rotation.y
	wash_bubbles.hide()
	wash_knob=Visual.wash_knob(scene)
	wash_knob.position=b+Vector3(0,.44,.11)
	wash_knob.rotation.y=wash_node.get_parent().rotation.y
	var out := _garment(b,false,fabric)
	out.hide()
	# 出衣工序拿起滚筒里的衣物，复制干净成品模型；不在门外凭空完成。
	iron_home = c
	iron_model = _model(scene,c+Vector3(0,.01,.34))
	Visual.iron(iron_model)
	Visual.part(scene,c-Vector3.UP*.006,"耐热熨衣垫",func(s):
		Visual.box(s,Vector3.ZERO,Vector3(.55,.015,.68),Shaper.CLOTH,Color("9caaa8"))
		for k in [-1,1]: Visual.box(s,Vector3(k*.265,.008,0),Vector3(.014,.005,.68),Shaper.CLOTH,Color("d8ddd9"))
	)
	steam = Visual.part(scene,Vector3.ZERO,"蒸汽熨烫雾",func(s):
		for k in 4: s.ell(Vector3((k%3-1)*.018,k*.038,(k%2-.5)*.018),Vector3(.026+k*.007,.028,.026+k*.007),10,6,Shaper.PLAIN,Color("ecf3f0"))
	)
	var vapor := Visual.material(Color(.95,.98,.97,.18),.9).duplicate() as StandardMaterial3D
	vapor.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	steam.material_override=vapor
	steam.hide()
	wash_led = _box(b+Vector3.UP*.46,Vector3(.08,.026,.032),Color("70a596"),true)
	wash_status = _label("待机",b+Vector3.UP*.56)
	wash_status.outline_size=4
	_stage(0,a+Vector3.UP*.1,Vector3(.45,.28,.45),dirt)
	_stage(1,b,Vector3(.6,.6,.21))
	_stage(2,b+Vector3.UP*.42,Vector3(.54,.24,.21))
	_stage(3,b,Vector3(.6,.6,.21),out)
	_stage(4,c+Vector3.UP*.11,Vector3(.48,.26,.52),fresh)
	# 已装进去的一筒衣服由自己的任务控制，不与顾客自助投币串单。

# ───────── O4 维修：换屏、通电、两区触检，拿整机到另一侧柜台交付 ─────────
func _phone() -> void:
	var u = post.unit
	var pos: Vector3 = u.desk+Vector3(0,.02,.06)
	_ticket(pos+Vector3(.39,.002,-.08),"接口 "+["A","B","C"][correct_screen])
	# 手机柜台是通用的真实后柜；维修台贴着台面，不占入店通道。
	phone_body = _model(scene,pos+Vector3.UP*.019)
	Visual.phone_body(phone_body)
	old_screen = Visual.screen(phone_body,Vector3(0,.019,0),true)
	crack = old_screen.get_child(0)
	screen_scrap=_model(scene,pos+Vector3(-.32,.008,.06))
	Visual.storage_tray(screen_scrap)
	_label("旧件",Vector3(0,.10,0),screen_scrap)
	suction=Visual.suction(phone_body)
	suction.hide()
	screen_lamp = Visual.screen(phone_body,Vector3(0,.019,0))
	screen_lamp.hide()
	panel_text = _label("测试正常",Vector3(0,.027,.105),screen_lamp)
	panel_text.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	panel_text.rotation.x=-PI/2
	panel_text.pixel_size *= .27
	panel_text.hide()
	screen_icons=Visual.screen_ui(screen_lamp)
	screen_icons.position.y=.007
	screen_icons.hide()
	# 拆机后露出的金属边框、电路与丝印已经在真实机身网格内。
	Visual.part(scene,pos+Vector3(.18,.009,.04),"维修拆机工具",func(s):
		for i in 3:
			var x := i*.038
			s.tube(Vector3(x,.015,-.08),Vector3(x,.015,-.028),.008,.008,11,Shaper.GLOSS,Visual.SKY,true)
			s.tube(Vector3(x,.015,-.028),Vector3(x,.015,.07),.003,.003,8,Shaper.CHROME,Visual.STEEL,true)
			s.tube(Vector3(x,.015,.07),Vector3(x,.015,.083),.004,.002,8,Shaper.SATIN_STEEL,Visual.STEEL,true)
	)
	var table := Art.spot(u.shop.b,true,.9,.89,.54)
	var trays := _model(scene,table)
	for i in 3:
		var m := _model(trays,Vector3(0,0,(i-1)*.53))
		Visual.storage_tray(m)
		var sp:=Visual.screen_spare(m,i)
		sp.name="屏件"
		sp.position.y=.027
		_label(["A口","B口","C口"][i],Vector3(0,.13,0),m)
		var at: Vector3 = table+m.position
		var s: StaticBody3D = u._handle(scene,at,Vector3(.36,.23,.37),func(): return "拿取 %s 口屏幕"%["A","B","C"][i],choose_screen.bind(i))
		s.set_meta("mid",Vector3.UP*.1)
		spots_extra.append(s)
	_label("工单：%s 口"%["A","B","C"][correct_screen],pos+Vector3.UP*.36)
	_stage(0,pos+Vector3.UP*.06,Vector3(.38,.24,.55),phone_body)
	_stage(1,pos+Vector3.UP*.06,Vector3(.38,.24,.55))
	_stage(2,table+Vector3.UP*.15,Vector3(.20,.1,.20),trays)
	stage_spots[2].collision_layer = 0
	_stage(3,pos+Vector3.UP*.06,Vector3(.38,.24,.55))
	_stage(4,pos+Vector3.UP*.06,Vector3(.38,.24,.55))
	_stage(PHONE_TOUCH,pos+Vector3.UP*.06,Vector3(.38,.24,.55))
	for i in 2:
		# 与原手机面板的上、下半部对齐，两个碰撞体不会同时响应一次交互。
		var at:=phone_body.position+Vector3(0,.025,(i*2-1)*.070)
		phone_touch_spots.append(u._handle(scene,at,Vector3(.146,.035,.121),_phone_touch_words.bind(i),_test_phone_touch.bind(i)))
	_stage(PHONE_PICKUP,pos+Vector3.UP*.06,Vector3(.38,.24,.55),phone_body)
	var counter:=Art.spot(u.shop.b,false,.72,.845,.52)
	phone_handover=_model(scene,counter)
	Visual.storage_tray(phone_handover)
	_label("成品交付",Vector3(0,.13,0),phone_handover)
	# 原陈列柜的粗略碰撞体高于台面，交互区盖住托盘上方可够到的空间。
	_stage(PHONE_HANDOVER,counter+Vector3.UP*.25,Vector3(.40,.20,.42))

# ───────── O3 车间：复用游戏皮卡真实车身与独立轮子，换轮可见 ─────────
func _mesh(parent: Node3D,m: Mesh,at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	mi.position = at
	return mi

func _garage() -> void:
	_ticket(post.unit.desk+Vector3(0,.015,.11),"拆装 · 原规格")
	car = _model(scene,Vector3(0,0,1.25))
	var frame := _model(car,Vector3.ZERO)
	frame.rotation.y = -PI/2
	preload("res://脚本/车辆外饰.gd").fit(frame,"皮卡")
	_mesh(frame,BODY,Vector3.ZERO)
	for x in [-1.34,1.34]:
		for z in [-.81,.81]:
			var m := _mesh(frame,TIRE,Vector3(x,.35,z))
			if x>0 and z>0:
				wheel=m
				wheel_home=wheel.position
				wheel_hub = Visual.hub(frame)
				wheel_hub.position = Vector3(x,.35,z)
				wheel_hub.hide()
	car_body = StaticBody3D.new()
	car.add_child(car_body)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(1.76,1.35,4.48)
	c.position.y = .8
	car_body.add_child(c)
	jack = _model(scene,Vector3(-1.04,0,2.15))
	Visual.jack_base(jack)
	jack_arm = Visual.jack_arm(jack)
	jack_arm.position = Vector3(-.11,.16,0)
	jack_arm.rotation.z = -.22
	jack_lift = Visual.jack_lift(jack)
	jack_lift.position = Vector3(0,.13,0)
	wrench = Visual.torque(scene)
	wrench.position = Vector3(-1.03,.62,2.59)
	wrench.rotation.y = -PI/2
	wrench.hide()
	# 旧轮周转架和磁吸螺帽盘沿墙摆，实际卸下的东西有去向，过道仍畅通。
	Visual.old_tire_rack(scene).position=Vector3(-4.10,0,.25)
	used_wheel=_mesh(scene,TIRE,Vector3(-4.10,.36,.25))
	used_wheel.rotation.y=-PI/2
	used_wheel.hide()
	var nut_tray:=_model(scene,Vector3(-1.84,.05,3.0))
	Visual.storage_tray(nut_tray)
	for i in 5:
		var bolt:=Visual.bolt(nut_tray)
		bolt.position=Vector3((i%3-1)*.066,.025,(i/3-.5)*.08)
		bolt.hide()
		lug_bolts.append(bolt)
	for x in [-.80,.80]:
		Visual.chock(scene).position=Vector3(x,0,-.48)
	spare_wheel = _model(scene,Vector3(2.8,.36,2.0))
	_mesh(spare_wheel,TIRE,Vector3.ZERO).rotation.y = -PI/2
	_label("原规格备胎",spare_wheel.position+Vector3.UP*.48)
	var wrong_wheel:=_model(scene,Vector3(3.60,.29,.6))
	_mesh(wrong_wheel,TIRE,Vector3.ZERO).rotation.y=-PI/2
	wrong_wheel.scale=Vector3.ONE*.78
	_label("窄规格",wrong_wheel.position+Vector3.UP*.43)
	_wrong(wrong_wheel.position,Vector3(.49,.56,.61),2,"查看窄规格车轮","规格不一致，请取标牌写着原规格的备胎")
	_stage(0,jack.position+Vector3(-.32,.34,0),Vector3(.6,.48,.48),jack)
	_stage(1,Vector3(-.86,.48,2.59),Vector3(.26,.65,.66),wheel)
	_stage(2,spare_wheel.position,Vector3(.48,.72,.72),spare_wheel)
	_stage(3,Vector3(-.86,.48,2.59),Vector3(.26,.65,.66))
	_stage(4,jack.position+Vector3(-.32,.34,0),Vector3(.6,.48,.48),jack)

func clear() -> void:
	if not service_order.is_empty():
		Orders.settle(post.player.life,String(post.unit.name),service_order,"完成" if completed else "取消")
	_put(false)
	var u = post.unit
	if kind==9:
		if is_instance_valid(client_cape):
			client_cape.hide()
			client_cape.queue_free()
		u.release_client(completed)
	if kind==13:
		if is_instance_valid(wash_node):
			wash_node.hide()
			wash_node.rotation.z = wash_prev
		u.release_washer()
	if is_instance_valid(scene):
		# 确保当帧卸载/下班就收干净。车的交付动画在玩家实际完成换轮才开始。
		if completed and kind in [11,13]:
			# 成品保留几秒给玩家看到交付结果；互动与工资早已结束。
			var item: Node3D = phone_handover if kind==11 else fresh
			if is_instance_valid(item):
				item.reparent(u,true)
				var t: Tween = u.create_tween()
				t.tween_interval(2.2)
				t.tween_callback(item.queue_free)
		if completed and kind==3 and is_instance_valid(car):
			car_body.collision_layer = 0
			car.reparent(u,true)
			var tween: Tween = u.create_tween()
			tween.tween_property(car,"position:z",9.8,6.0)
			tween.tween_callback(car.queue_free)
		for h in scene.find_children("*","StaticBody3D",true,false): h.collision_layer = 0
		scene.hide()
		scene.queue_free()
	if u.board: u.board.text = "交付完成 · 下班找店长结薪" if completed else "本单已放下"
