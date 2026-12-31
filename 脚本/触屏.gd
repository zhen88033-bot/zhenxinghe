extends Control
## 各手指只控制按下时命中的区域。菜单沿用 Godot 的触摸转鼠标。
var SIGN: Font = preload("res://资源/界面主题.tres").get_font("font","KeyCap")  # 庆科黄油体，缺字回退雅黑
const SLIP := Color("f7f4ec")  # 搪瓷白
const BLUE := Color("1f3e7a")  # 搪瓷蓝边
const BASE := Color("14284f")  # 搪瓷底下的厚度
const INDIGO := Color("1b2340")  # 蓝印花布
const THREAD := Color("e9e4d6")  # 白线
const INK := Color("23201c")
const FONT := preload("res://资源/字体.tres")
const STICK := -1
const LOOK := -2
const MORE := -3
const CENTER := -4
const FASTER := -5
const SLOWER := -6
const SKIP := -7
const Words := preload("res://脚本/触屏用语.gd")
const DIGITS := [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]
@onready var hud = get_parent()
@onready var player: Player = hud.player
var fingers := {}
var buttons := {}
var stick := Vector2.ZERO
var axis := Vector2.ZERO
var more := false
var state := []
var asked := {}  # 本子上正写着的那道题，手机上字小，另外用大字写一遍

func _ready() -> void:
	name = "触控"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_reset)
	_process(0)

func _reset() -> void:
	fingers.clear()
	axis = Vector2.ZERO
	more = false
	state.clear()
	if is_node_ready():
		player.touch_keys.clear()
		hud.day_night.touch_turn = 0.0
	queue_redraw()

func _active() -> bool:
	return not is_instance_valid(hud.computer) and not get_tree().paused and hud.metro.phase != hud.metro.Phase.CHOOSE and (not player.locked or hud.transport.riding or hud.metro.visible or _acting() or _seat() != "")

func _life():
	return hud.life_story if hud.life_story and hud.life_story.active() else null

## 坐在课桌、书桌前时返回“课堂”“作业”“查分”。这时人锁在座位上，换成这一处专用的按钮
func _seat() -> String:
	var life = _life()
	if life == null: return ""
	if life.home_scenes.busy != "": return life.home_scenes.busy
	return "课堂" if is_instance_valid(life.classroom) and life.classroom.seated else ""

func _aboard() -> bool:
	var life = _life()
	return life != null and life.bus.aboard

## 提示里的键盘说法换成眼下的按钮名
func words(s: String) -> String:
	return Words.words(s,_space(),_use())

func _use() -> String:
	if _seat() != "": return "起身"
	if hud.metro.visible: return "互动"
	if _aboard(): return "下车"
	if hud.travel and hud.travel.city.park and hud.travel.city.park.toss.holding(): return "扔圈"
	if hud.travel and hud.travel.city.firehouse and hud.travel.city.firehouse.gun.kind and player.full: return "喷"
	if hud.travel and player.full and hud.travel.city.units.any(func(u): return "gun" in u and u.gun.kind!=""): return "喷"
	if hud.travel and hud.travel.city.sanitation.tool.kind and player.target==hud.travel.city.sanitation.tool: return {"扫帚":"扫","铁锹":"铲","盐桶":"撒"}[hud.travel.city.sanitation.tool.kind]
	return "互动"

func _space() -> String:
	var seat := _seat()
	if seat == "查分": return "查一科"
	if seat == "课堂":
		var room = _life().classroom
		if room.period < 0: return "放学" if room.small and _life().schoolday.recess() == "放学" else "等铃"
		return "交卷" if room.exam != "" else "到下课" if room.small else "上完课"
	if hud.metro.visible: return "变速"
	if player.flying or player.riding is SkyFalcon: return "上升"
	if player.riding: return "急刹"
	return "哭" if player.baby else "跳跃"

## 眼下能用的数字键和各自的名字，跟 人生课堂.gd、人生小学.gd、小学校园生活.gd 的按键一一对应
func _extras() -> Dictionary:
	if hud.travel and hud.emergency.talk.asking():
		var answers := {}
		for i in hud.emergency.talk.options.size(): answers[DIGITS[i]] = str(i+1)
		return answers
	if hud.travel and hud.asks.asking():
		var replies := {}
		for i in hud.asks.options.size(): replies[DIGITS[i]] = str(i+1)
		return replies
	var life = _life()
	if life == null: return {}
	match _seat():
		"作业": return {KEY_1:"1",KEY_2:"2",KEY_3:"3"}
		"课堂":
			var room = life.classroom
			var sitting: bool = room.exam != "" and room.period >= 0
			var out := {KEY_1:"听讲",KEY_2:"举手",KEY_3:"发呆" if room.small else "走神",KEY_4:"趴着" if sitting else "睡觉"}
			if sitting: out[KEY_6] = "偷看"
			else: out.merge({KEY_5:"笔记" if room.small else "玩手机",KEY_6:"纸条"})
			if room.small and room.exam == "":
				out.merge({KEY_7:"画画",KEY_8:"聊天",KEY_9:"窗外",KEY_0:"读书"})
				if room.period < 0 and life.schoolday.recess() == "早读": out.merge({KEY_7:"背课文",KEY_8:"背单词",KEY_9:"补作业"},true)
			if not room.question.is_empty() and room.question.get("me",false): out.merge({KEY_1:"1",KEY_2:"2",KEY_3:"3"},true)
			return out
		"": pass
		_: return {}
	if life.stage() != "小学" or player.riding or _aboard(): return {}
	var sites = life.schoolday.sites
	if not is_instance_valid(sites.yard): return {}
	var out := {}
	var at = player.target
	if is_instance_valid(at):
		if at == _spot(sites,"闹钟"): out = {KEY_1:"赖床"}
		elif at == _spot(sites,"收藏盒"): out = {KEY_1:"贴纸",KEY_2:"存钱",KEY_3:"取钱",KEY_4:"漫画",KEY_5:"玩具"}
		else:
			for m in life.classroom.mates:
				if at != m[3]: continue
				out = {KEY_1:"交换",KEY_2:"借还",KEY_3:"分零食",KEY_4:"结伴",KEY_5:"做客"}
				if life.schoolday.grade() == 6: out[KEY_6] = "留言"
				break
	if sites.playing in sites.TASKS:
		var names := [KEY_1,KEY_2,KEY_3]
		for i in 3: out[names[i]] = _step_name(sites.TASKS[sites.playing][0],i+1)
	elif sites.playing not in ["","捉迷藏"]:
		if is_instance_valid(sites.active) and sites.active.has_node("目标"): out.merge({KEY_1:"用力",KEY_2:"轻一点"},true)
		else: out[KEY_1] = "跟拍"
	return out

func _spot(sites, title: String) -> Node:
	var item = sites.nodes.get(title)
	return item.get_node_or_null("互动") if is_instance_valid(item) else null

## 从“1 对折  2 折翼  3 放飞”里取出第 n 个动作名
func _step_name(text: String, n: int) -> String:
	var hit := RegEx.create_from_string("%d ([^\\s，。]+)" % n).search(text)
	return hit.get_string(1) if hit else str(n)

var safe := Rect2()

func placing() -> bool:
	return is_instance_valid(player.spare) and player.spare.has_method("rotate_preview")

func crane() -> bool:
	return player.held and hud.travel.city.units.any(func(u): return "cable" in u and "driving" in u and u.driving)

# 生活动画期间只留“跳过”
func _acting() -> bool:
	return hud.daily.showtime.action != ""

func _process(_dt: float) -> void:
	if not _active():
		if visible:
			hide()
			_reset()
		return
	show()
	var now_asked: Dictionary = _life().home_scenes.question if _seat() == "作业" else {}
	if now_asked != asked:
		asked = now_asked
		queue_redraw()
	modulate.a = hud.settings.v.pad_opacity / 100.0
	var life = _life()
	var extras := _extras()
	var age: float = life.years() if life else 99.0
	safe = hud.settings.safe_rect(size)
	var edge := safe.position
	var next := [player.riding,player.flying,hud.metro.visible,hud.travel.in_city,hud.dream.state,more,size,hud.daily.showtime.action,player.life.data.enabled,
		_seat(),_space(),_use(),extras,safe,player.held,player.can_fly,hud.transport.fleet.seated(),_aboard(),_aboard() and life.bus._standing,
		life != null,age < 1,age < 3,age < 12,hud.phone.visible,placing(),crane(),hud.transport.riding,player.life.data.outerwear,player.life.data.inner]
	if state == next: return
	if _acting(): _reset()
	elif not state.is_empty() and state[9] != next[9]:  # 坐下、起身时松开所有手指，免得摇杆一直推着
		_reset()
		next[5] = more
	state = next
	# 提示条平时让开顶上那排按钮；坐着时顶上只剩“设置”，挪回去，别盖住本子和黑板
	var top := edge.y + (-20.0 if _seat() != "" or hud.phone.visible else 104.0)
	hud.get_node("地名").offset_top = top
	hud.get_node("地名").offset_bottom = top+40
	buttons.clear()
	stick = Vector2(215+edge.x, safe.end.y-194)
	var right := safe.end.x-135
	var bottom := safe.end.y-130
	if _acting():
		var fishing: bool = hud.daily.showtime.action == "钓鱼"
		_add(SKIP,"收竿" if fishing else "跳过",right,bottom,124)
		if fishing: _add(KEY_E,"提竿",right-150,bottom,124)
		elif hud.daily.showtime.action in hud.daily.showtime.INTERRUPTIBLE: _add(KEY_E,"停下",right-150,bottom,124)
		queue_redraw()
		return
	var tops := [[KEY_ESCAPE,"设置"]]
	if hud.transport.riding:
		_row(tops,edge.x)
		_add(KEY_ENTER,"下一站",right,bottom,124)
		if hud.transport.kind == "出租车": _add(KEY_V,"视角",right-150,bottom,124)
		queue_redraw()
		return
	if _seat() != "":
		_row(tops,edge.x)
		_seated(extras,edge.x,right,bottom)
		queue_redraw()
		return
	if hud.phone.visible:   # 手机举在当中：左手摇杆照样走，右边划着转头
		_add(KEY_Y,"收起",right,bottom,124)
		queue_redraw()
		return
	if placing() or crane():
		_row(tops,edge.x)
		_add(KEY_E,"放下" if placing() else "离开",right-150,bottom,124)
		_add(KEY_R,"旋转" if placing() else "提钩",right,bottom-140,124)
		_add(KEY_Q if placing() else KEY_F,"取消" if placing() else "放钩",right,bottom,124)
		queue_redraw()
		return
	_add(KEY_E,_use(),right-150,bottom,124)
	if hud.metro.visible:
		_add(KEY_SPACE,"变速",right,bottom)
		_add(KEY_ENTER,"跳过",right,bottom-128)
		_add(KEY_Q,"出口／换乘",right-150,bottom-128)
		_row(tops,edge.x)
	else:
		var awake: bool = hud.dream.state == Dream.AWAKE
		var dreaming: bool = hud.dream.state == Dream.DREAMING
		tops.append([KEY_N,"地图"])
		# 人生里没有瞬移，也不能拨时间，“更多”就用不上了，出行直接摆出来
		if life: tops.append([KEY_TAB,"人生"])
		else: tops.append([MORE,"收起" if more else "更多"])
		if awake:
			if life and age >= 3 and not _aboard(): tops.append([KEY_O,"出行"])
			if age >= 12: tops.append([KEY_Y,"手机"])
			if not player.riding and not player.flying and age >= 3:
				tops.append([KEY_I,"生活"])
				tops.append([KEY_F2,"背包"])
				if not extras.has(KEY_3) and not _aboard():
					_add(KEY_3,"脱衣" if player.life.data.outerwear or player.undress_more() else "穿衣",right-294,bottom-144)
				if player.life.data.enabled:
					if not extras.has(KEY_1): tops.append([KEY_1,"吃饭"])
					if not extras.has(KEY_2): tops.append([KEY_2,"喝水"])
		if dreaming: tops.append([KEY_R,"醒来"])
		_row(tops,edge.x)
		var air: bool = player.flying or player.riding is SkyFalcon
		if _aboard():
			_add(KEY_ENTER,"眯会儿",right,bottom,124)
			if life.bus.by == "公交" and life.bus._standing: _add(KEY_C,"坐下",right-150,bottom-144)
		else:
			_add(KEY_SPACE,_space(),right,bottom,124)
			if hud.transport.fleet.seated(): _add(KEY_ENTER,"眯会儿",right-294,bottom-128)
			_add(KEY_V,"视角",right-294,bottom)
			if player.baby and age >= 1 and not player.held: _add(KEY_C,"趴下",right-150,bottom-144)
			if air: _add(KEY_C,"下降",right,bottom-144)
			if player.riding:
				_add(CENTER,"回正",right-150,bottom-144)
				if hud.phone.city.crews.values().any(func(u): return u.car==player.riding and u.active() and u.post.info().trade in ["G2","G3"]):
					_add(KEY_COMMA,"到站",right,bottom-262)
				if player.riding.name=="叉车":   # 见 叉车.gd
					_add(KEY_Q,"举叉",right,bottom-144)
					_add(KEY_C,"落叉",right,bottom-262)
				elif player.riding.name=="推土机":
					_add(KEY_Q,"抬铲",right,bottom-144)
					_add(KEY_C,"落铲",right,bottom-262)
				elif player.riding.name in ["装载机","铁球吊车","破碎锤挖掘机"]:   # 铲斗三个键，见 装载机.gd
					_add(KEY_Q,"举斗" if player.riding.name=="装载机" else "抬臂",right,bottom-144)
					_add(KEY_C,"落斗" if player.riding.name=="装载机" else "落臂",right,bottom-262)
					_add(KEY_R,"翻斗" if player.riding.name=="装载机" else "拆楼",right-150,bottom-262)
				elif not air: _add(KEY_L,"车灯",right,bottom-144)
			elif player.can_fly or player.flying:
				_add(KEY_F,"落地" if air else "飞行",right-150,bottom-144)
				if air:
					_add(FASTER,"速＋",right-294,bottom-144)
					_add(SLOWER,"速－",right-414,bottom-144)
			var i := 0
			for code in DIGITS:  # 对准同学、收藏盒，或者正玩着游戏
				if not extras.has(code): continue
				_add(code,extras[code],right-236+i%3*118,bottom-404+floori(i/3.0)*118)
				i += 1
		if more and not life and not dreaming:
			var x := 420+edge.x  # 左边让给生活字条，中间上头让给提示
			_add(KEY_P,"寻枕",x+472,edge.y+208)
			_add(KEY_G,"回村" if hud.travel.in_city else "进城",x,edge.y+208)
			_add(KEY_J,"回家",x+118,edge.y+208)
			_add(KEY_K,"星河中学",x+236,edge.y+208)
			_add(KEY_B,"星河高中",x+354,edge.y+208)
			_add(KEY_Z,"倒时",x,edge.y+326)
			_add(KEY_T,"停／走",x+118,edge.y+326)
			_add(KEY_X,"快进",x+236,edge.y+326)
			_add(KEY_O,"出行",x+354,edge.y+326)
			_add(KEY_U,"星河大学",x+472,edge.y+326)
	queue_redraw()

func _row(items: Array, inset: float) -> void:
	for i in items.size(): _add(items[i][0],items[i][1],100+inset+i*118,safe.position.y+84)

## 坐着时：左手一排排是做什么，右手是答题、等铃和起身。中间留给作业纸
func _seated(extras: Dictionary, inset: float, right: float, bottom: float) -> void:
	_add(KEY_E,"起身",right,bottom,124)
	if _seat() != "作业": _add(KEY_SPACE,_space(),right,bottom-144,124)
	var asking: bool = extras.get(KEY_1,"") == "1"
	var i := 0
	for code in DIGITS:
		if not extras.has(code): continue
		if asking and code in [KEY_1,KEY_2,KEY_3]:
			_add(code,extras[code],size.x*0.5+(code-KEY_2)*160,safe.end.y-300,124)
			continue
		_add(code,extras[code],68+inset+i%3*112,safe.end.y-404+floori(i/3.0)*112)
		i += 1

func _add(code: int, title: String, x: float, y: float, width := 104) -> void:
	buttons[code] = [Rect2(Vector2(x,y)-Vector2(width,width)*0.5,Vector2(width,width)),title]

func _draw() -> void:
	# 醒着：圆搪瓷盘，白瓷蓝边，按下反成蓝底并沉下去。梦里：蓝印花布圆片，一圈白线针脚。
	var dreaming: bool = hud.dream.state == Dream.DREAMING
	if not _acting() and not hud.transport.riding and _seat() == "":
		draw_circle(stick,124,Color(INDIGO if dreaming else SLIP,0.5))
		if dreaming: _stitch(stick,116)
		else:
			draw_arc(stick,124,0,TAU,64,BLUE,3,true)
			draw_arc(stick,114,0,TAU,64,Color(BLUE,0.5),1.5,true)
		var knob := stick+axis*87
		draw_circle(knob+Vector2(0,4),44,Color(INDIGO if dreaming else BASE,0.9))
		draw_circle(knob,44,THREAD if dreaming else BLUE)
		draw_arc(knob,36,0,TAU,48,INDIGO if dreaming else SLIP,2,true)
	if not asked.is_empty(): _question()
	for code in buttons:
		var rect: Rect2 = buttons[code][0]
		var center := rect.get_center()
		var radius := rect.size.x*0.5
		var down: bool = fingers.values().has(code)
		if dreaming:
			draw_circle(center,radius,THREAD if down else Color(INDIGO,0.92))
			_stitch(center,radius-7,INDIGO if down else THREAD)
		else:
			if down: center.y += 4
			else: draw_circle(center+Vector2(0,4),radius,BASE)
			draw_circle(center,radius,BLUE)
			draw_circle(center,radius-4,BLUE if down else SLIP)
			draw_arc(center,radius-8,0,TAU,48,SLIP if down else BLUE,2,true)
		var ink := (INDIGO if down else THREAD) if dreaming else (SLIP if down else BLUE)
		var size_px := 26 if buttons[code][1].length() <= 2 else 20
		var line := center.y+(SIGN.get_ascent(size_px)-SIGN.get_descent(size_px))*0.5
		draw_string(SIGN,Vector2(rect.position.x,line),buttons[code][1],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,size_px,ink)

## 作业题的大字条，选项正对着底下的 1、2、3
func _question() -> void:
	var box := Rect2(size.x*0.5-330,safe.end.y-480,660,112)
	draw_rect(Rect2(box.position+Vector2(3,4),box.size),Color(INK,0.22))
	draw_rect(box,SLIP)
	draw_rect(box,INK,false,2)
	draw_string(FONT,box.position+Vector2(0,44),asked.text,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,_fit(asked.text,640,26),INK)
	for i in asked.options.size():
		var x: float = size.x*0.5+(i-1)*160
		var words: String = asked.options[i]
		draw_string(FONT,Vector2(x-78,box.position.y+92),words,HORIZONTAL_ALIGNMENT_CENTER,156,_fit(words,152,24),BLUE)

func _fit(words: String, width: float, px: int) -> int:
	while px > 12 and FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width: px -= 1
	return px

## 一圈白线针脚
func _stitch(center: Vector2, radius: float, color := THREAD) -> void:
	var count := maxi(12,roundi(TAU*radius/10))
	for i in count:
		var a := TAU*i/count
		draw_arc(center,radius,a,a+TAU/count*0.6,4,color,1.6,true)

func _sync() -> void:
	var held := fingers.values()
	if STICK not in held: axis = Vector2.ZERO
	var keys := player.touch_keys
	keys.clear()
	keys[KEY_W] = maxf(0,-axis.y)
	keys[KEY_S] = maxf(0,axis.y)
	keys[KEY_A] = maxf(0,-axis.x)
	keys[KEY_D] = maxf(0,axis.x)
	if axis.length() >= hud.settings.v.sprint / 100.0 - 0.00001: keys[KEY_SHIFT] = 1.0
	for code in [KEY_SPACE,KEY_C,KEY_E]:
		if code in held: keys[code] = 1.0
	if player.riding and player.riding.name in ["叉车","推土机"] and KEY_Q in held: keys[KEY_Q] = 1.0
	if player.riding and player.riding.name in ["装载机","铁球吊车","破碎锤挖掘机"]:
		for code in [KEY_Q,KEY_R]: if code in held: keys[code] = 1.0
	if crane():
		for code in [KEY_R,KEY_F]:
			if code in held: keys[code] = 1.0
	hud.day_night.touch_turn = float(KEY_X in held)-float(KEY_Z in held)
	queue_redraw()

func _press(code: int) -> void:
	if crane() and code in [KEY_R,KEY_F,KEY_E]: return  # 塔吊只读按住，避免 F 同时起飞
	match code:
		MORE: more = not more
		CENTER: player._center_view()
		SKIP: hud.daily.showtime.finish()
		FASTER,SLOWER:
			var wheel := InputEventMouseButton.new()
			wheel.pressed = true
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP if code == FASTER else MOUSE_BUTTON_WHEEL_DOWN
			player._unhandled_input(wheel)
		KEY_ESCAPE: hud._pause(true)
		KEY_N: hud.toggle_map()
		_:
			if code < 0: return
			var key := InputEventKey.new()
			key.physical_keycode = code
			key.pressed = true
			get_viewport().push_input(key,true)
			if code in [KEY_G,KEY_J,KEY_K,KEY_B,KEY_U,KEY_P]: more = false
	_process(0)

func _input(event: InputEvent) -> void:
	if not _active(): return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	var id: int = event.index
	var pos: Vector2 = event.position
	get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			fingers.erase(id)
			_sync()
			return
		if not safe.has_point(pos): return
		if hud.bag and hud.bag.tap(pos): return
		for code in buttons:
			if buttons[code][0].has_point(pos):
				if fingers.values().has(code) and fingers.get(id) != code: return
				fingers[id] = code
				_sync()
				_press(code)
				return
		if _acting(): return
		if _seat() != "":
			if _seat() == "课堂" and not fingers.values().has(LOOK): fingers[id] = LOOK
			return
		if hud.transport.riding:
			if hud.transport.kind == "出租车" and not fingers.values().has(LOOK): fingers[id] = LOOK
			return
		if pos.distance_to(stick) < 186 and not fingers.values().has(STICK):
			fingers[id] = STICK
		elif pos.x > size.x*0.34 and not fingers.values().has(LOOK):
			fingers[id] = LOOK
	if fingers.get(id) == STICK:
		axis = ((pos-stick)/(1.14 * hud.settings.v.stick_range)).limit_length()
		if axis.length() < hud.settings.v.deadzone / 100.0: axis = Vector2.ZERO
		_sync()
	elif fingers.get(id) == LOOK and event is InputEventScreenDrag:
		if _seat() == "课堂": _life().classroom.handle_mouse(event.relative * hud.settings.v.swipe / 100.0)
		elif hud.transport.riding:
			hud.transport.pan(event.relative * hud.settings.v.swipe / 100.0)
		elif hud.metro.visible:
			var motion := InputEventMouseMotion.new()
			motion.relative = event.relative * hud.settings.v.swipe / 100.0
			hud.metro._unhandled_input(motion)
		else: player._mouse_look(event.relative * hud.settings.v.swipe / 100.0)
