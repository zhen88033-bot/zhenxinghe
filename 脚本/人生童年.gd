extends Control
## 暂停世界时播放的童年绘本。只把已经完成的第一次写入人生档案。
const Story := preload("res://脚本/人生档案.gd")
const FONT := preload("res://资源/字体.tres")
const BEAT := 0.92
const WINDOW := 0.24
const STEPS := 4
const SKIN := Color("ffdbb0")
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
	size = Vector2(720, 310)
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
	var names := carers()
	who = parent if parent in names else names.back()
	life.page = "童年"
	steps = 0
	switch_to(next_scene())
	life.open()

func finish() -> void:
	cry.stop()
	scene = ""
	hide()

func remember(key: String, text: String) -> void:
	if life.s.has(key): return
	life.s[key] = who
	Story.remember(life.s, life.day.date, text)

func switch_to(state: String) -> void:
	scene = state
	t = 0
	cry.stop()
	match scene:
		"看城市":
			title = "肩头的呼和浩特"
			words = "%s托住你的后脑勺，把你抱到窗前。" % who
			hint = "窗玻璃凉凉的。远处的大青山，像一床蓝被子。"
		"灯火":
			remember("first_view", "%s抱我看呼和浩特，窗上印着我的小手。" % who)
			words = "你伸出手，想把那排小灯攥在手心里。"
			hint = "“够不着呀？”%s笑了，呼出的白雾里印着你的小手。" % who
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
	if life.opened: life.refresh()
	queue_redraw()

func menu() -> void:
	match scene:
		"看城市": life.add("伸手够一够灯光", "灯火")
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
	life.add("回到人生", "")

func act(code: String) -> void:
	if code == "":
		finish()
		life.page = ""
		life.refresh()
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
	t += dt
	stride = maxf(0, stride - dt / 0.36)
	if scene == "迈步":
		beat -= dt
		if beat < -WINDOW: switch_to("摔倒")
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
	var lift := smoothstep(0, 1.4, t) if scene == "看城市" else 1.0
	var dusk := smoothstep(0, 1.1, t) if scene == "灯火" else 0.0
	for y in 31:
		var sky := Color("686495").lerp(Color("252849"), dusk)
		draw_rect(Rect2(0,y*10,720,10), sky.lerp(Color("ffb480"), y/31.0))
	draw_circle(Vector2(521,69+30*dusk), 33, HONEY)
	var horizon := 60*(lift-1)
	draw_set_transform(Vector2(0,horizon))
	draw_colored_polygon(PackedVector2Array([Vector2(0,120),Vector2(98,71),Vector2(234,113),Vector2(350,83),Vector2(498,128),Vector2(640,78),Vector2(720,106),Vector2(720,310),Vector2(0,310)]),Color("66638a"))
	for i in 21:
		var y := 120 + (i*37)%77
		draw_rect(Rect2(i*36,y,35,200),Color("444269"))
		for j in 5:
			for k in 3:
				if (i+j*7+k*3)%5 <= 1+int(dusk*2):
					draw_rect(Rect2(i*36+5+k*10,y+8+j*14,5,7), HONEY)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,231,720,79),Color("926057"))
	draw_rect(Rect2(0,225,720,9),Color("ffcd97"))
	for x in [60,654]: draw_rect(Rect2(x,0,7,228),Color("573848"))
	var walking := scene in ["学走路","迈步","摔倒","抱住"]
	var bob := 3*sin(3*t)
	var adult := Vector2(566,128+bob) if walking else Vector2(300,80+bob+76*(1-lift))
	var child := adult + Vector2(96,58)
	var swing := sin(PI*stride)
	if walking:
		child = Vector2(134+(steps-smoothstep(0,1,stride))*90,162+bob-12*swing)
		if scene == "摔倒": child.y = 201+absf(sin(21*t))*4
		elif scene == "抱住": child = child.lerp(adult + Vector2(-78,27),1.0-stride)
	var coat := Color("ad5052") if who in ["妈妈","奶奶"] else Color("385376")
	var hair := Color("d1beba") if who in ["爷爷","奶奶"] else INK
	draw_circle(adult+Vector2(0,141),99,coat)
	draw_circle(adult,64,hair)
	draw_circle(adult+Vector2(0,9),56,SKIN)
	draw_circle(adult+Vector2(-10,-36),33,hair)
	var side := -1 if walking else 1
	for x in [-14,14]:
		draw_arc(adult+Vector2(x+14*side,15),6,PI,TAU,12,INK,3,true)
	draw_arc(adult+Vector2(14*side,28),10,0,PI,12,INK,3,true)
	var hugging := not walking or (scene == "抱住" and stride < 0.35)
	for d in [-1,1]:
		var foot := child+Vector2(d*19,89)
		if swing > 0:
			foot += Vector2(22,-11)*swing if d == (1 if steps%2 == 0 else -1) else Vector2(-22,12)*swing
		if scene == "摔倒": foot += Vector2(d*18,-22)
		draw_line(child+Vector2(0,42),foot,Color("664460"),21,true)
		draw_circle(foot,11,SKIN)
		var hand := child+Vector2(d*53,35+d*5*sin(t*5))
		if scene == "灯火" and d == 1: hand.y -= 68
		draw_line(child+Vector2(0,40),hand,HONEY,16,true)
		draw_circle(hand,9,SKIN)
	draw_circle(child+Vector2(0,47),34,HONEY)
	draw_circle(child,39,SKIN)
	draw_arc(child+Vector2(0,-34),9,PI,TAU*1.2,20,INK,5,true)
	for d in [-1,1]:
		draw_circle(child+Vector2(d*24,11),7,Color("f49982"))
		draw_circle(child+Vector2(d*14,2),4,INK)
		if scene == "摔倒": draw_circle(child+Vector2(d*14,9+fmod(t*65,23)),5,Color("94e4ff"))
	if scene in ["摔倒","应声"]:
		draw_circle(child+Vector2(0,18),8+2*sin(t*18),INK)
	else: draw_arc(child+Vector2(0,12),7,0,PI,12,INK,3,true)
	for d in [-1,1]:
		var hand := child+Vector2(d*25,56) if hugging else adult+Vector2(-124,65+d*34)
		draw_line(adult+Vector2(d*45,110),hand,coat,32,true)
		draw_circle(hand,16,SKIN)
	if scene == "迈步":
		draw_rect(Rect2(0,262,720,48),INK)
		draw_string(FONT,Vector2(25,294),"%d / 4   %s" % [steps+1, ["A 左脚","D 右脚"][steps%2]],0,-1,21,HONEY)
		draw_line(Vector2(203,286),Vector2(682,286),Color("907b94"),5)
		draw_rect(Rect2(565-WINDOW*420,276,WINDOW*840,20),HONEY)
		draw_circle(Vector2(565-beat*420,286),12,Color.WHITE)
