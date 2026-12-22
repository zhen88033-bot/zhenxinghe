extends Control
## 家人互动不暂停世界，移动即可离开。只记录已经完成的第一次。
const Story := preload("res://脚本/人生档案.gd")
const FONT := preload("res://资源/字体.tres")
const BEAT := 0.92
const WINDOW := 0.24
const STEPS := 4
const Stage := preload("res://脚本/童年演出.gd")
var stage: Stage
var start_at := Vector3.ZERO
const INK := Color("362638")
const HONEY := Color("ffdc89")
var life
var scene := ""
var who := ""
var t := 0.0
var steps := 0
var stride := 0.0
var beat := 0.0
var title := ""
var words := ""
var hint := ""
var cry := AudioStreamPlayer.new()

func _ready() -> void:
	size = Vector2(720, 48)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cry)
	cry.volume_db = -14
	hide()

func carers() -> Array[String]:
	var names: Array[String] = []
	for i in 2:
		if Story.at_home(life.s, i): names.append(["爸爸","妈妈"][i])
	if names.is_empty(): names.assign(["爷爷","奶奶"])
	return names

func next_scene() -> String:
	if not life.s.has("first_view"): return "看城市"
	if life.years() >= 8.0/12 and not life.s.has("first_word"): return "叫人"
	if life.years() >= 1 and not life.s.has("first_steps"): return "学走路"
	return "相伴"

func begin(parent := "") -> void:
	if not stage:
		stage = Stage.new()
		stage.start(life)
		start_at = life.player.global_position
	var names := carers()
	who = parent if parent in names else names.back()
	# 没指名就找在屋里的那个
	var here: Array[String] = life.household.at_home_names()
	if parent == "" and not here.is_empty() and who not in here: who = here.back()
	life.page = "童年"
	steps = 0
	switch_to(next_scene())
	life.open()

func finish() -> void:
	life.player.stepping = false
	if stage:
		stage.finish()
		stage = null
		life._place_family()
	cry.stop()
	scene = ""
	hide()

func remember(key: String, text: String) -> void:
	if life.s.has(key): return
	life.s[key] = who
	Story.remember(life.s, life.day.date, text)

func switch_to(state: String) -> void:
	scene = state
	life.player.stepping = scene == "迈步"
	t = 0
	cry.stop()
	match scene:
		"看城市":
			title = "肩头的呼和浩特"
			words = "%s托住你的后脑勺，把你抱到窗前。" % who
			hint = "窗外的楼一栋挨着一栋。耳朵贴在肩头，能听见咚咚的心跳。"
		"灯火":
			remember("first_view", "%s抱我看呼和浩特，我伸手去抓窗外的光。" % who)
			words = "你伸出手，想把窗外的光攥在手心里。"
			hint = "“够不着呀？”%s笑了，把你往怀里拢了拢。" % who
		"叫人":
			title = "第一声"
			words = "你盯着%s的嘴，跟着动了动小嘴。" % who
			hint = "有个声音在舌尖上打转……"
		"应声":
			remember("first_word", "我第一次叫了“%s”，一声换来好多声“哎”。" % who)
			words = "“%s……%s！”" % [who.left(1), who]
			hint = "%s愣了一下，眼睛弯了起来。“哎！哎！再叫一声？”" % who
		"学走路","迈步":
			title = "从这头，到怀里"
			steps = 0
			stride = 0.0
			beat = BEAT
			words = "%s蹲下来张开双臂。“慢慢来，我接着你。”" % who
			hint = "光点进入金色区时按 A / D 或点左右脚，左脚先走，共四步。"
		"摔倒":
			words = "扑通，你一屁股坐在地毯上。嘴一瘪，哇地哭了。"
			hint = "%s轻轻拍拍你的背。“吓着了吧？抱一抱，再试试。”" % who
			if not cry.stream: cry.stream = make_cry()
			cry.play()
		"抱住":
			remember("first_steps", "我自己走了四步，一头扑进%s怀里。" % who)
			life._apply_age()
			words = "最后一步有点歪，你一头扎进%s怀里。" % who
			hint = "“你自己走过来的呀！”贴着耳朵的心跳，比你的脚步还快。"
		"相伴":
			title = "再抱一会儿"
			words = "你揪着%s的衣领，把脸埋进暖烘烘的肩窝。" % who
			hint = "满八个月，可以试着叫人。" if life.years() < 8.0/12 else ("满一岁，可以试着走路。" if life.years() < 1 else "“长大了，也能回来抱抱。”")
	stage.play(self)
	if life.opened: life.refresh()
	queue_redraw()

func menu() -> void:
	match scene:
		"看城市": life.add("伸手够一够", "灯火")
		"叫人":
			for name in carers(): life.add("叫%s" % name, name)
		"学走路","摔倒": life.add("扶好，站起来" if scene == "摔倒" else "松开手，开始", "迈步")
		"迈步":
			life.add("A　左脚", "左脚")
			life.add("D　右脚", "右脚")
		_:
			var next := next_scene()
			if next != "相伴": life.add("试试" + next, next)
			elif life.s.has("first_steps"): life.add("再走一次", "学走路")
	life.add("离开  W / S", "离开")

func act(code: String) -> void:
	if code == "离开":
		life.close()
	elif code == "":
		finish()
		life.page = ""
		life.open()
	elif scene == "叫人" and code in carers():
		who = code
		switch_to("应声")
	elif scene == "迈步":
		if absf(beat) > WINDOW or code != ["左脚","右脚"][steps % 2]:
			switch_to("摔倒")
			return
		steps += 1
		stride = 1.0
		beat += BEAT
		if steps == STEPS: switch_to("抱住")
	else:
		switch_to(code)

func key(k: int) -> void:
	if scene == "迈步":
		if k in [KEY_A,KEY_LEFT]: act("左脚")
		elif k in [KEY_D,KEY_RIGHT]: act("右脚")
	elif k in [KEY_SPACE,KEY_ENTER] and life.actions.size() == 2:
		act(life.actions[0])

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	if life.player.global_position.distance_to(start_at) > .13:
		life.close()
		return
	t += dt
	stride = maxf(0, stride - dt / 0.36)
	if scene == "迈步":
		beat -= dt
		if beat < -WINDOW: switch_to("摔倒")
	stage.play(self)
	queue_redraw()

## 两声短促的哭腔，音高先上扬再下滑。
func make_cry() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(wave.mix_rate * 2)
	var phase := 0.0
	for i in wave.mix_rate:
		var u := fmod(float(i)/wave.mix_rate, 0.5) * 2
		phase += TAU * (460 + 185*sin(u*PI) - 120*u + 14*sin(38*u))/wave.mix_rate
		samples.encode_s16(2*i, int(19000*sin(PI*u)*(sin(phase) + .28*sin(2*phase))))
	wave.data = samples
	return wave

func _draw() -> void:
	if scene != "迈步": return
	draw_rect(Rect2(0,0,720,48),INK)
	draw_string(FONT,Vector2(25,32),"%d / 4   %s" % [steps+1, ["A 左脚","D 右脚"][steps%2]],0,-1,21,HONEY)
	draw_line(Vector2(203,24),Vector2(682,24),Color("907b94"),5)
	draw_rect(Rect2(565-WINDOW*420,14,WINDOW*840,20),HONEY)
	draw_circle(Vector2(565-beat*420,24),12,Color.WHITE)
