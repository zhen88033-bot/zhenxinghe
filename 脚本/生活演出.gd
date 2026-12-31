extends Node
## 演出期间只移动旅人和镜头，物理身体留在安全落脚点。
const INTERRUPTIBLE := ["吃饭","喝水","如厕","穿衣","脱衣"]
const DURATION := {"穿衣":2.15,"脱衣":2.15,"如厕":3.2,"吃饭":3.4,"做饭":4.8,"钓鱼":9.0,"喝水":2.6,"洗漱":3.6,"睡觉":6.2,"休息":3.0,"电话":3.6,"取件":1.9,"交付":1.9,"倒地":4.1}
var world: Travel
var p: Player
const Actor := preload("res://脚本/旅人.gd")
var actor: Actor
var action := ""
var seconds := 0.0
var settle: Callable
var toilet_seat: Transform3D
var squat_toilet := false
var body_size := Vector3.ONE
var bed := Transform3D.IDENTITY
var shade := ColorRect.new()
var sound := AudioStreamPlayer.new()
var light := OmniLight3D.new()
var cues := {}
var next_cue := 0
var breath_timer := 0.0
var pending_fall := false
var result := ""
# 钓鱼：抛竿后等鱼咬钩，咬钩窗口内提竿才算钓到。
const BITE_WINDOW := 1.4
const REEL := 1.4
var bite := 0.0
var hooked := 0  # 0 还在等，1 钓到，-1 跑了
var warned := false
var bait := Vector3(0,.0,-5.2)

func setup(travel: Travel) -> void:
	world = travel
	p = world.player
	actor = p._avatar
	process_mode = PROCESS_MODE_PAUSABLE
	sound.bus = "Actions"
	add_child(sound)
	p.cam.add_child(light)
	light.position = Vector3(0,.2,-.12)
	light.light_color = Color("ffe3c4")
	light.light_energy = .28
	light.omni_range = 4
	light.hide()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	shade.color = Color.BLACK
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	p.restroom.connect(_toilet)
	p.life.collapsed.connect(_collapse)
	cues = {"水声":Foley.WATER, "碗筷":Foley.PLATE, "布料":Foley.CLOTH, "吞咽":Foley.SIP,
		"落地":Foley.LAND, "滋啦":Foley.WOK, "扑通":Foley.SPLASH, "包装":Foley.BAG,
		"轻响":Foley.CLICK, "柜门":Foley.WOOD}
	for key in ["拨号","呼吸","嗖"]:
		cues[key] = _sample(key)

func _sample(key: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var data := PackedByteArray()
	var count := int(wav.mix_rate * float({"拨号":.39,"呼吸":.8,"嗖":.32}[key]))
	data.resize(count*2)
	var low := 0.0
	for i in count:
		var t := float(i)/wav.mix_rate
		var u := float(i)/count
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,.12)
		var v := 0.0
		match key:
			"拨号": v = sin(TAU*t*(660 if u<.5 else 880))*pow(sin(u*TAU),2)*.4
			"呼吸": v = low*.85
			"嗖": v = (noise-low)*.55*sin(PI*u)
		data.encode_s16(i*2,clampi(int(v*sin(PI*u)*24000),-32767,32767))
	wav.data = data
	return wav

func _toilet(seat: Transform3D, squat: bool) -> void:
	if world.get_parent().has_meta("online"): return
	if action or p.locked or p.baby or p.riding or p.flying or not p.is_on_floor(): return
	if p.global_position.distance_to(seat.origin) > 1.55:
		p.notice.emit("再走近一点")
		return
	toilet_seat = seat
	squat_toilet = squat
	start("如厕",_relieve)

func _relieve() -> String:
	if p.life.data.enabled:
		world.day_night.advance_time(3.0/60)
		if p.life.data.bladder >= 40: p.life.change(5,4)
		p.life.data.bladder = 0.0
		p.life.change(4,-4)
	return "冲好了，记得洗手"

func interrupt() -> void:
	if action not in INTERRUPTIBLE: return
	settle = Callable()
	finish()

func _collapse() -> void:
	pending_fall = true

func start(title: String, commit := Callable()) -> void:
	if action != "" or p.locked: return
	body_size = actor.scale
	action = title
	seconds = 0
	settle = commit
	result = ""
	next_cue = 0
	hooked = 0
	warned = false
	bite = randf_range(2.6,5.0)
	p.locked = true
	world.day_night.performing = true
	actor.show()
	light.show()
	shade.show()
	if action == "睡觉":
		if world.in_city and world.birth_home and world.birth_home.contains(p.global_position):
			bed = world.birth_home.bed.global_transform
		elif world.in_city:
			var room := world.house.get_node("家") as Node3D
			bed = room.global_transform.translated_local(Vector3(1.35,.48,.24))
		else:
			bed = (world.get_parent().get_node("星河枕") as Node3D).global_transform
	_render(0)

func _commit() -> void:
	if settle.is_valid():
		var callback := settle
		settle = Callable()
		result = callback.call()

func finish() -> void:
	if action == "": return
	_commit()
	action = ""
	world.day_night.performing = false
	shade.hide()
	light.hide()
	sound.stop()
	actor.reset_pose(false)
	actor.transform = Transform3D(Basis.from_scale(body_size),Vector3.ZERO)
	actor.hide()
	p.locked = false
	p._look()
	p._follow(.1)
	if result: p.notice.emit(result)

func _physics_process(dt: float) -> void:
	if action == "":
		if not p.life.can_run() and not p.locked and not p.flying and not p.riding and world.dream.state == Dream.AWAKE:
			breath_timer -= dt
			if breath_timer <= 0:
				sound.stream = cues["呼吸"]
				sound.volume_db = -17
				sound.play()
				breath_timer = 2.8
		else: breath_timer = 0.0
		if pending_fall and not p.life.data.enabled: pending_fall = false
		if pending_fall and not p.locked and not p.riding and not p.flying and p.is_on_floor() and world.dream.state == Dream.AWAKE:
			pending_fall = false
			start("倒地")
		return
	if action in INTERRUPTIBLE and p.steering():
		interrupt()
		return
	seconds += dt
	var t := seconds/float(DURATION[action])
	if t >= 1:
		finish()
		return
	if action == "钓鱼": _fishing()
	elif t >= (.8 if action == "如厕" else .5): _commit()
	_render(seconds/float(DURATION[action]))

# 咬钩窗口过了还没提竿，鱼就跑了，直接收线。
func _fishing() -> void:
	if hooked == 0 and not warned and seconds >= bite:
		warned = true
		Foley.play(actor, Foley.SPLASH, -7.0, 1.27, bait)
		p.notice.emit("鱼漂下沉！快提竿！")
	if hooked == 0 and seconds > bite+BITE_WINDOW:
		hooked = -1
		seconds = maxf(seconds,DURATION["钓鱼"]-REEL)
		p.notice.emit("鱼跑了……")

func biting() -> bool:
	return action == "钓鱼" and hooked == 0 and seconds >= bite

## 按 E 提竿。只在钓鱼时有用，返回是否处理了这次按键。
func reel() -> bool:
	if action != "钓鱼": return false
	if hooked == 0:
		hooked = 1 if seconds >= bite else -1
		p.notice.emit("上钩了！" if hooked == 1 else "提早了，鱼没咬钩")
		seconds = maxf(seconds,DURATION["钓鱼"]-REEL)
	return true

func _audio(t: float) -> void:
	var beats: Array = {
		"穿衣":[[.07,"布料"],[.47,"布料"],[.82,"轻响"]],
		"脱衣":[[.1,"轻响"],[.36,"布料"],[.74,"布料"]],
		"如厕":[[.08,"布料"],[.8,"水声"]],
		"吃饭":[[.18,"碗筷"],[.39,"吞咽"],[.55,"碗筷"],[.74,"吞咽"]],
		"喝水":[[.12,"碗筷"],[.42,"吞咽"],[.61,"吞咽"]],
		"洗漱":[[.1,"水声"],[.62,"布料"]],
		"睡觉":[[.15,"布料"],[.33,"布料"],[.46,"呼吸"],[.7,"布料"]],
		"休息":[[.2,"呼吸"],[.6,"呼吸"]],"电话":[[.19,"拨号"],[.78,"轻响"]],
		"取件":[[.12,"柜门"],[.73,"包装"]],"交付":[[.1,"包装"],[.51,"柜门"]],
		"倒地":[[.1,"呼吸"],[.36,"落地"],[.65,"呼吸"]],
		"做饭":[[.06,"碗筷"],[.16,"滋啦"],[.54,"碗筷"],[.74,"吞咽"]],
		"钓鱼":[[.03,"布料"],[.08,"嗖"],[.14,"扑通"],[.86,"扑通"]]}[action]
	if next_cue < beats.size() and t >= beats[next_cue][0]:
		sound.stream = cues[beats[next_cue][1]]
		sound.volume_db = -10
		sound.play()
		next_cue += 1

func _render(t: float) -> void:
	_audio(t)
	var first := not p.third_person
	var lift := smoothstep(0,.23,t)*(1-smoothstep(.79,1,t))
	var wave := sin(t*TAU*3)
	light.light_energy = .032 if first else .38
	actor.reset_pose(first)
	actor.transform = Transform3D(Basis(Vector3.UP,p.facing()),Vector3.ZERO)
	if action in INTERRUPTIBLE: actor.scale = body_size
	shade.modulate.a = 0
	var angle := -.38
	match action:
		"穿衣","脱衣":
			var u := t if action == "穿衣" else 1.0-t
			var raise_arms := smoothstep(.07,.45,u)
			var cloth := Vector3(0,.77,-.28).lerp(Vector3(0,1.32,-.35),raise_arms)
			actor.bend(-.11*lift)
			actor.head.rotation.x = -.26*lift
			if u < .5:
				actor.props.put("折叠外套",cloth,Vector3(-.8+.75*raise_arms,0,0))
			for i in 2:
				var side := i*2-1
				var grip := cloth+Vector3(.16*side,.035,0)
				var tuck := Vector3(.24*side,1.34,-.17)
				var hem := Vector3(.18*side,.89,-.18)
				var palm := grip.lerp(tuck,smoothstep(.36,.56,u))
				palm = palm.lerp(hem,smoothstep(.56,.85,u-.045*i))
				actor.reach(i,Vector3(.29*side,.75,-.09).lerp(palm,lift))
			angle = -.69+.25*raise_arms
		"如厕":
			var seat := p.global_transform.affine_inverse()*toilet_seat
			seat.basis = seat.basis.orthonormalized().scaled(body_size)
			actor.transform = actor.transform.interpolate_with(seat,lift)
			if squat_toilet:
				actor.squat(1.32*lift)
				actor.bend(-.47*lift)
			else:
				actor._fold(lift>.3)
				actor.position.y -= (.79*body_size.y-.42)*lift
				for i in 2:
					actor.legs[i].rotation.x = PI/2*lift
					actor.knees[i].rotation.x = -PI/2*lift
				actor.bend(-.17*lift)
			for i in 2: actor.reach(i,Vector3((i*2-1)*.19,.8+lift*.16,-.13-.28*lift))
			actor.head.rotation.x = -.15*lift
			angle = -.55
		"吃饭":
			var bite := pow(maxf(0,sin((t-.285)*TAU*2.8)),1.6)*lift
			var bowl := Vector3(-.14,.74+.4*lift,-.26-.19*lift)
			actor.reach(0,bowl+Vector3(-.055,-.06,.03))
			actor.props.put("便当",bowl)
			var hand := (bowl+Vector3(.21,.118,.02)).lerp(Vector3(.17,1.47,-.255),bite)
			actor.reach(1,hand)
			actor.props.put("筷子",hand,Vector3(0,0,.37*(1-bite)))
			actor.bend(-.11*bite)
			actor.head.rotation.x = -.12*bite
			angle = -.54+.28*bite
		"喝水":
			var sip := smoothstep(.2,.43,t)*(1-smoothstep(.65,.86,t))
			actor.head.rotation.x = .14*sip
			var tilt := .12+1.87*sip+.05*wave
			var grip := Vector3(.29,.78,-.18).lerp(Vector3(.18,1.24,-.48),lift)
			grip = grip.lerp(Vector3(.028,1.49,-.20)-Basis(Vector3.RIGHT,tilt)*Vector3.UP*.15,sip)
			actor.props.put("水瓶",grip,Vector3(tilt,0,0))
			actor.reach(1,grip+Vector3(.056,-.015,0))
			angle = -.38+.29*sip
		"电话":
			var listen := smoothstep(.24,.42,t)*(1-smoothstep(.69,.84,t))
			actor.head.rotation.z = -.13*listen
			var phone := Vector3(.28,.83,-.13).lerp(Vector3(.14,1.34,-.45),lift).lerp(Vector3(.196,1.54+.01*wave,-.055),listen)
			actor.props.put("手机",phone,Vector3(-.35*(1-listen),-1.53*listen,0))
			actor.reach(1,phone+Vector3(.04,-.048,-.015))
			actor.reach(0,Vector3(-.31,.77+.3*listen,-.11-.26*listen))
			angle = -.4+.35*listen
		"洗漱":
			var wipe := smoothstep(.08,.28,t)*(1-smoothstep(.8,.98,t))
			actor.bend(-.42*lift)
			actor.expression(1-wipe)
			var face := actor.body.transform*Vector3(.038*wave,1.51+.043*sin(t*32),-.245)
			for i in 2:
				var side := i*2-1
				actor.reach(i,Vector3(.27*side,.81,-.18).lerp(face+Vector3(.093*side,0,-.04),wipe))
			if t < .56: actor.props.put("水花",face+Vector3(0,-.07-.055*wave,0))
			elif t < .9: actor.props.put("毛巾",face,Vector3(-.42,0,wave*.18))
			angle = -.61
		"取件","交付":
			var u := t if action == "取件" else 1-t
			var lower := 1-smoothstep(.27,.91,u)
			actor.bend(-.72*lower)
			actor.squat(.92*lower)
			actor.parcel(Vector3(0,1.13-.61*lower,-.54))
			angle = -.5-.59*lower
		"休息","倒地":
			actor.tired(t*18)
			var fall := smoothstep(.18,.38,t)*(1-smoothstep(.6,.91,t)) if action == "倒地" else 0.0
			var fold := lift*(1-fall)
			actor.squat(1.14*fold)
			actor.position += Vector3(.1*wave*lift,.19*fall,0)
			actor.expression(1-fall)
			actor.rotation.z = .1*wave*lift+1.53*fall
			shade.modulate.a = .84*fall
		"做饭":
			angle = _cook(t)
		"钓鱼":
			angle = _fish(t,wave)
		"睡觉":
			_sleep(t,first)
			return
	if first:
		p.cam.transform = actor.transform * Transform3D(Basis(Vector3.RIGHT,lerpf(p._pitch,angle,smoothstep(0,.14,t)*(1-smoothstep(.86,1,t)))),actor.body.transform*Vector3(0,1.59,.025))
	elif action == "如厕":
		# 狭小隔间从便器前方取景，避免侧向探球被紧贴的墙和水箱挡住。
		var focus := toilet_seat * Vector3(0,.97,-.16)
		p._camera_probe.exclude = [p.get_rid()]
		var best := Vector3.ZERO
		for x in [-1.1,1.1,0.0]:
			var offset := toilet_seat.basis * Vector3(x,.52,-1.65)
			var clear := p._clear_distance(focus,offset)
			if clear > best.length(): best = offset.normalized()*clear
		if best.length() < .62:
			actor.body.hide()
			p.cam.transform = actor.transform*Transform3D(Basis(Vector3.RIGHT,angle),Vector3(0,1.59,0))
		else:
			p.cam.global_position = focus+best
			p.cam.look_at(focus)
	else:
		_camera(actor.global_position+Vector3.UP*(1.05+actor.position.y*.2),actor.global_basis*Vector3(1.88,.47,-1.65))

func _camera(focus: Vector3, offset: Vector3) -> void:
	p._camera_probe.exclude = [p.get_rid()]
	var distance := p._clear_distance(focus,offset)
	if distance < 1.2:
		var reverse := Vector3(-offset.x,offset.y,-offset.z)
		var other := p._clear_distance(focus,reverse)
		if other > distance:
			offset = reverse
			distance = other
	p.cam.global_position = focus+offset.normalized()*maxf(.08,distance)
	p.cam.look_at(focus)

func _sleep(t: float, first: bool) -> void:
	var u := minf(t,1-t)
	var approach := smoothstep(.045,.18,u)
	var sit := smoothstep(.18,.28,u)
	var lie := smoothstep(.28,.425,u)
	for eye in actor.eyes: eye.scale.y = lerpf(.031,.006,smoothstep(.36,.405,u))
	var edge := 1.74 if world.in_city else 1.85
	var height := .48 if world.in_city else .8
	var hip := Vector3(0,.83-height,edge+.24+.44*(1-approach))
	hip = hip.lerp(Vector3(0,.12,edge-.19),sit).lerp(Vector3(0,.19,.72),lie)
	var facing := PI*smoothstep(.13,.205,u)
	var turn := Basis(Vector3.UP,facing)*Basis(Vector3.RIGHT,lie*PI/2)
	actor.global_transform = bed*Transform3D(turn,hip-turn*actor.HIP)
	for i in 2:
		actor.legs[i].rotation.x = (i*2-1)*sin(approach*TAU)*.42+sit*(1-lie)*PI/2
		actor.knees[i].rotation.x = -sit*(1-lie)*PI/2
		actor.reach(i,Vector3((i*2-1)*.28,.78+.22*sit,-.09-.21*sit))
	shade.modulate.a = maxf(1-smoothstep(0,.055,u),smoothstep(.41,.487,u))
	if first:
		p.cam.transform = actor.transform*Transform3D(Basis(Vector3.RIGHT,-.27),Vector3(0,1.55,-.09))
	else:
		_camera(bed*Vector3(0,.39,1.06),bed.basis*Vector3(-.91,1.45,1.57))

# 前 65% 在灶前翻炒，之后端茶喝一口。
func _cook(t: float) -> float:
	var stir := 1-smoothstep(.6,.68,t)
	var toss := maxf(0,sin(t*TAU*4.2))*stir*lift_of(t)
	var wok := Vector3(-.1,1.0+.07*toss,-.5)
	actor.props.put("炒锅",wok,Vector3(.12*toss,0,0))
	actor.reach(0,wok+Vector3(.28,.02,0))
	var circle := Vector3(cos(t*TAU*5)*.07,0,sin(t*TAU*5)*.05)
	var spoon := Vector3(.06,1.18,-.46)+circle
	if stir > .01:
		actor.props.put("锅铲",spoon,Vector3(.45,0,-.2))
		actor.props.put("热气",wok+Vector3(0,.12+.05*sin(t*9),0))
		actor.reach(1,spoon.lerp(Vector3(.3,.8,-.15),1-stir))
		actor.bend(-.12*stir)
		return -.62
	var sip := smoothstep(.7,.8,t)*(1-smoothstep(.9,.98,t))
	var cup := Vector3(.25,.95,-.35).lerp(Vector3(.05,1.47,-.17),sip)
	actor.props.put("茶杯",cup,Vector3(.9*sip,0,0))
	actor.props.put("热气",cup+Vector3(0,.07,0))
	actor.reach(1,cup+Vector3(.05,-.02,0))
	actor.reach(0,Vector3(-.28,.8,-.16))
	return -.42+.3*sip

func lift_of(t: float) -> float:
	return smoothstep(0,.12,t)*(1-smoothstep(.9,1,t))

# 秒数分段：0–1.3 抛竿，然后等鱼，最后 REEL 秒收线。竿和线都在旅人的局部坐标里。
func _fish(_t: float, wave: float) -> float:
	var s := seconds
	var total: float = DURATION["钓鱼"]
	var grip := Vector3(.14,1.02,-.28)
	var back := smoothstep(.05,.45,s)*(1-smoothstep(.45,.75,s))
	var tilt := lerpf(-.85,.35,back) if s < .75 else -1.05
	var reel_u := smoothstep(total-REEL,total-.15,s)
	var sink := 0.0
	if hooked == 0 and s >= bite:
		sink = smoothstep(bite,bite+.25,s)*(.7+.3*sin(s*22))
		tilt += .05*sin(s*31)
	if s >= total-REEL: tilt = lerpf(-1.05,-.2,reel_u)
	var rod := Basis(Vector3.RIGHT,tilt)
	var tip := grip+rod*Vector3(0,2.1,0)
	actor.props.put("鱼竿",grip,Vector3(tilt,0,0))
	actor.reach(1,grip)
	actor.reach(0,grip+rod*Vector3(-.05,.34,0))
	var fly := smoothstep(.72,1.3,s)
	var float_at := bait+Vector3(0,.018*sin(s*2.7)-.13*sink,0)
	var end := tip.lerp(float_at,fly)+Vector3.UP*sin(fly*PI)*1.6
	if s >= total-REEL: end = float_at.lerp(tip-Vector3(0,.55,0),smoothstep(0,.75,reel_u))+Vector3.UP*sin(reel_u*PI)*.9
	actor.props.put("浮漂",end)
	actor.props.stretch("鱼线",tip,end+Vector3.UP*.1)
	if hooked == 1 and s >= total-REEL: actor.props.put("鱼",end-Vector3(0,.18,0),Vector3(0,0,.4*wave))
	return lerpf(-.12,-.3,fly) if s < total-REEL else lerpf(-.3,-.05,reel_u)
