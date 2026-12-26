extends Control
## 打 110、119、120、122：拨通以后接线员一句句问，按数字键回答。不停钟、不锁人，边走边说，按 Y 挂断。
## 说清楚了，街头急事.gd 就派车过来。
const Look := preload("res://脚本/界面样式.gd")
const Props := preload("res://脚本/生活道具.gd")
const Sound := preload("res://脚本/东院生气.gd")
const TITLE := {"110":"110 报警台","119":"119 火警台","120":"120 急救中心","122":"122 交通事故报警"}
const HELLO := {"110":"您好，110，请讲。出什么事了？","119":"119 火警，请讲。什么情况？","120":"120 急救中心，请讲。谁不舒服？","122":"122 交警，请讲。路上出什么事了？"}
const WHAT := {
	"110":[["有人打架","打架"],["我东西丢了","丢了"],["打错了",""]],
	"119":[["着火了","着火"],["闻到糊味，不确定","糊味"],["打错了",""]],
	"120":[["有人晕倒了","晕倒"],["我自己不舒服","自己"],["打错了",""]],
	"122":[["撞车了","剐蹭"],["有车坏在路上","抛锚"],["红绿灯坏了","灯坏"],["打错了",""]]}
const SCENE := ["打架","着火","晕倒","糊味","剐蹭","抛锚","灯坏"]   # 说的是跟前的事，不是自己的
const DETAIL := {
	"110":["有人受伤吗？对方手里有东西吗？",["没看见拿东西","有人受伤了","看不清楚"]],
	"119":["火大不大？有人困在里头吗？",["没人困住，火还不大","火很大","看不清楚"]],
	"120":["他有反应吗？胸口有没有起伏？",["叫不醒，也不喘气","有一点反应","还没过去看"]],
	"122":["有人受伤吗？后头的车看得见吗？",["没人受伤，人都在路边","后头还没摆三角牌","车堵了一长串"]]}
const BEEP := 450.0

var help                   # 街头急事.gd
var num := ""              # 正在跟谁通话，空的就是没打
var line := ""             # 接线员这句话
var options := []          # 能回答什么
var step := ""             # 拨号、问事、问地点、问详情、交代
var what := ""
var taught := false        # 接线员教过怎么按压了
var t := 0.0
var total := 0.0
var _asked := 0
var _tone := AudioStreamPlayer.new()
var _hand := Node3D.new()
var _props := Props.new()
static var _ring: AudioStreamWAV

func setup(owner_help) -> void:
	help = owner_help
	name = "通话"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	if not _ring:
		var rate := 8000
		var out := PackedFloat32Array()
		for i in rate*2: out.append(sin(TAU*BEEP*i/rate)*(1.0 if i<rate else 0.0))
		_ring = Sound._pack(out,rate,true)
	_tone.stream = _ring
	_tone.volume_db = -24
	add_child(_tone)
	help.add_child(_hand)
	_hand.add_child(_props)
	_hand.hide()

func dial(number: String) -> void:
	if num!="": return
	num = number
	step = "拨号"
	line = "正在接通……"
	options = []
	what = ""
	t = 0
	total = 0
	_tone.play()
	show()
	queue_redraw()

func hang(words := "") -> void:
	if num=="": return
	num = ""
	step = ""
	options = []
	_tone.stop()
	_hand.hide()
	hide()
	if words: help.say(words,3)

func asking() -> bool: return num!="" and not options.is_empty()

func _ask(now: String, words: String, answers := []) -> void:
	step = now
	line = words
	options = answers
	t = 0
	_asked = 0
	queue_redraw()

func key(code: int) -> bool:
	if num=="": return false
	if code==KEY_Y:
		hang("电话挂了")
		return true
	var i := [KEY_1,KEY_2,KEY_3,KEY_4].find(code)
	if i<0: return false
	if i<options.size(): _answer(i)
	return true

func _answer(i: int) -> void:
	match step:
		"问事":
			what = WHAT[num][i][1]
			if what=="":
				_ask("交代","没关系，下回看清号码再拨")
				return
			var right: String = help.proper(num)
			if right!=num and what in SCENE:
				var before := num
				num = right
				what = help.event.kind
				_ask("问地点","这个情况归 %s 管，%s 已经替您转过来了。您在什么位置？"%[num,before],_places())
			else: _ask("问地点","您在什么位置？",_places())
		"问地点":
			var r: Array = help.report(num,what)
			if not r[0]: _ask("交代",r[1])
			else:
				var words := "记下了。" if i==0 else "我按手机定位派车，您别走远。"
				if what in SCENE and what!="糊味" or what=="追尾": _ask("问详情",words+r[1]+"。"+DETAIL[num][0],DETAIL[num][1])
				else: _ask("交代",words+r[1])
		"问详情":
			match num:
				"110": _ask("交代",["别上前动手，离开几步等民警","已经一并通知急救了，别挪动伤者","那就离远点看着，民警马上到"][i])
				"122": _ask("交代",["好，人别站在车道上，等交警来划责任","后备箱里有三角牌，对准车尾按 E 拿出来，摆到车后头二十来米的地方","知道了，别站在路当中，交警到了先疏导"][i])
				"119": _ask("交代",["站到上风口，别靠近。消防车上有灭火器，来了可以帮忙","赶紧往后退，叫旁边的人也离开","别凑近看，站远点等我们"][i])
				"120":
					if i==1: _ask("交代","让他平躺，解开领口，陪着他说话。要是没反应了就按压胸口")
					else: _ask("交代","先拍肩膀喊他。没反应就跪在旁边，对准胸口按 E，一秒两下，别停，等医生来")
					taught = true

func _places() -> Array: return ["在%s，我就在跟前"%help.where_words(),"我也说不清这是哪儿"]

func _process(dt: float) -> void:
	if num=="" : return
	if help.player.locked or help.player.baby or help.world.dream.state!=Dream.AWAKE:
		hang()
		return
	t += dt
	total += dt
	match step:
		"拨号":
			if t>2.6:
				_tone.stop()
				_ask("问事",HELLO[num],WHAT[num].map(func(q): return q[0]))
		"交代":
			if t>6.5: hang()
		_:
			if t>14:
				t = 0
				_asked += 1
				if _asked==1: line = "喂？听得见吗？"+line
				else:
					hang("半天没说话，那头挂了")
					return
	queue_redraw()

## 手机拿在手里：第一人称在右下角，第三人称贴着耳朵。街头急事.gd 在人动完以后叫
func hold() -> void:
	var p: Player = help.player
	_hand.visible = num!="" and not p.riding and not p.held
	if not _hand.visible: return
	if p.third_person:
		_hand.hide()
		if p._avatar.visible:
			p._avatar.reach(1,Vector3(.17,1.5,-.05))
			p._avatar.props.put("手机",Vector3(.165,1.55,-.05),Vector3(0,PI/2,0))
		return
	_props.put("手机",Vector3.ZERO)
	_hand.global_transform = p.cam.global_transform*Transform3D(Basis.from_euler(Vector3(-.35,-.3,-.08)),Vector3(.33,-.17,-.5))

func _wrap(words: String, width: float, px: int) -> PackedStringArray:
	var r := PackedStringArray()
	var now := ""
	for ch in words:
		if Look.FONT.get_string_size(now+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width and not ch in "，。？！、：":
			r.append(now)
			now = ""
		now += ch
	if now: r.append(now)
	return r

func _draw() -> void:
	if num=="": return
	var touch = help.hud.touch
	var rows := _wrap(touch.words(line) if touch else line,576,21)
	var h := 52+rows.size()*30+options.size()*34+(10 if options else 0)
	# 触屏右边是按钮，左下是摇杆，挪到上头
	var box := Rect2((size.x-620)/2,150 if touch else size.y*0.93-h-44,620,h)
	Look.slip(self,box)
	draw_rect(Rect2(box.position,Vector2(620,34)),Look.RED)
	draw_string(Look.FONT,box.position+Vector2(20,24),TITLE[num],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Look.SLIP)
	var right := "拨号中" if step=="拨号" else "%02d:%02d"%[int(total)/60,int(total)%60]
	draw_string(Look.FONT,box.position+Vector2(300,24),right+("　Y 挂断" if not touch else "　点「手机」挂断"),HORIZONTAL_ALIGNMENT_RIGHT,300,16,Look.SLIP)
	var y := box.position.y+64
	for r in rows:
		draw_string(Look.FONT,Vector2(box.position.x+22,y),r,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Look.INK)
		y += 30
	y += 8
	for i in options.size():
		var at := Vector2(box.position.x+22,y-21)
		draw_rect(Rect2(at,Vector2(28,27)),Look.BLUE)
		draw_string(Look.FONT,at+Vector2(0,20),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,28,18,Look.SLIP)
		draw_string(Look.FONT,at+Vector2(42,20),options[i],HORIZONTAL_ALIGNMENT_LEFT,-1,19,Look.INK)
		y += 34
