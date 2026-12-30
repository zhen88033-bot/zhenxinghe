extends Control
## 手里的手机：按 Y 从兜里掏出来举到眼前，世界不停，能边走边看；鼠标（或手指）直接点在它的屏幕上。
## 机身和手是 手机机身.gd，屏幕上画什么是 手机屏.gd，这里管掏出收起、手指落在哪儿、每个应用里有什么、点了以后办什么事。
const CityLife := preload("res://脚本/城市生活.gd")
const Profile := preload("res://脚本/市民档案.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const Progress := preload("res://脚本/代表职业账.gd")
const Body := preload("res://脚本/手机机身.gd")
const Screen := preload("res://脚本/手机屏.gd")
const Map := preload("res://脚本/手机地图.gd")
const Book := preload("res://脚本/手机账.gd")
const SpringBook:=preload("res://脚本/乡村春节账.gd")
const Social := preload("res://脚本/社交账.gd")
const Parcels := preload("res://脚本/物流账.gd")
const Climate := preload("res://脚本/日历天气.gd")
const Setting := preload("res://脚本/设置.gd")
const GRID := ["求职","出车","住房与车辆","装修","朋友","学业","休闲","过年","钱包","网购","点外卖","相册","天气","手电筒","设置","元安末路"]
const SHORT := {"住房与车辆":"住房","点外卖":"外卖"}
const PAID := ["求职","出车","住房与车辆","装修","网购","点外卖","过年"]
const ALWAYS := ["电话","信息","相机","地图","相册","天气","手电筒","设置","钱包","出车"]   # 坐在车里也能点开的
const HELP := {"110":"报警","119":"火警","120":"急救","122":"交通事故"}
const LESSONS := ["地理课  ·  揽月河流经枕川","交通课  ·  星华广场是两条地铁线的换乘站","实践课  ·  公交到站要先停稳再开门"]
const Devices := preload("res://脚本/数码设备.gd")
var city := CityLife.new()
var kite := preload("res://脚本/河畔纸鸢.gd").new()
var world: Travel
var hud: CanvasLayer
var game := preload("res://脚本/手机元安末路.gd").new()
var page := ""
var trail := []            # 从哪几页点进来的，返回时倒着走
var note := ""
var rows := []             # 眼下这页一行行的内容，手机屏.gd 照着画
var codes := {}            # 能点的编号 -> 现在行不行
var person := 0
var npc_file := ""
var npc_list_offset := 0
var npc_memory_offset := 0
var selected := 0
var thread := ""           # 正看着谁的短信
var dialed := ""
var lit := false           # 手电筒开着
var zoom := 1.0
var photos := []           # 相册里的照片，新的在前
var big: Texture2D
var shown := 0
var body: Body
var screen: Screen
var face: Control          # 把屏幕贴到机身上的那层
var _glass: SubViewport
var _lens: Control
var _thumbs := {}
var _loaded := -1
var _want := false
var _third := false
var _finger := -1
var _look := false
var _shooting := false
var social_id := ""
var social_offset:=0
var _social_minute:=-2147483648
var d: Dictionary:
	get: return world.player.life.data
var a: Dictionary:
	get: return d.city

func _init() -> void: hide()

func setup(map: Control) -> void:
	world = map.travel
	hud = get_parent()
	add_child(city)
	city.setup(map)
	city.add_child(kite)
	kite.setup(self)
	preload("res://脚本/运输班.gd").install(city,hud)
	preload("res://脚本/便民服务班.gd").install(city,hud)
	for u in world.city.units:
		if u.has_method("night_site"): u.night_site(city.market)
	hud.daily.actions.attach_city(city)
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(game)
	game.z_index = 50
	game.visibility_changed.connect(func(): world.player.phone_game_active = game.is_visible_in_tree())
	body = Body.new()
	world.player.cam.add_child(body)
	world.player.cam.add_child(body.torch)
	body.torch.position = Vector3(0.12,-0.1,0)
	body.torch.spot_range = 24
	body.torch.spot_angle = 34
	body.torch.light_energy = 14.0
	body.torch.spot_attenuation = 0.8
	body.torch.light_color = Color(1,0.97,0.9)
	body.torch.hide()
	_glass = SubViewport.new()
	_glass.disable_3d = true
	_glass.transparent_bg = true
	_glass.gui_disable_input = true
	_glass.msaa_2d = Viewport.MSAA_4X
	_glass.size_2d_override = Vector2i(int(Screen.W),int(Screen.H))
	_glass.size_2d_override_stretch = true
	_glass.size = _glass.size_2d_override
	_glass.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_glass)
	screen = Screen.new()
	_glass.add_child(screen)
	screen.map = Map.new()
	screen.map.borrow(map)
	screen.add_child(screen.map)
	screen.map.hide()
	screen.setup(self)
	for layer in [screen.map,screen.chrome]: screen.move_child(layer,-1)   # 应用底色在下，地图在中间，按钮和状态栏在上
	_lens = Control.new()   # 变焦时把取景框里的世界放大
	face = Control.new()
	for c in [face,_lens]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		hud.add_child(c)
		hud.move_child(c,0)
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = "shader_type canvas_item;uniform sampler2D scene:hint_screen_texture,filter_linear;uniform vec2 mid;uniform float zoom=1.;void fragment(){COLOR=vec4(texture(scene,mid+(SCREEN_UV-mid)/zoom).rgb,1.);}"
	_lens.material = glass
	var corner := ShaderMaterial.new()   # 屏幕四角是圆的
	corner.shader = Shader.new()
	corner.shader.code = "shader_type canvas_item;void fragment(){vec2 p=abs(UV-.5)*vec2(330.,714.)-vec2(330.,714.)*.5+45.;float d=length(max(p,0.))-45.;COLOR.a*=smoothstep(.7,-.7,d);}"
	face.material = corner
	_lens.draw.connect(_draw_lens)
	face.draw.connect(_draw_face)
	world.player.life.expired.connect(func(): receive("房东","租期到了，家具先替你存着。想接着住，在「住房」里续租就行。"))
	world.player.life.restored.connect(func():
		_social_minute=-2147483648
		_paper()
		refresh())
	_album()
	_paper()
	refresh()

func lenses() -> Array: return Devices.lenses(box())
func box() -> Dictionary: return Book.of(d)

# ───────── 掏出、收起 ─────────
## 有没有自己的手机：人生里满 12 岁才有
func owned() -> bool:
	return d.enabled and world.player.baby==null and (not hud.life_story or not hud.life_story.active() or hud.life_story.years()>=12)

func calling() -> bool: return hud.emergency.talk.num!=""

func open() -> void:
	if visible: return
	var p := world.player
	trail.clear()
	note = ""
	dialed = ""
	page = "出车" if p.riding else ""
	_third = p.third_person
	p.third_person = false
	_dress()
	_album()
	show()
	screen.closing = false
	screen.opening = 1.0
	screen.banner = {}
	screen.toast_t = 0
	screen.lock = 1.0 if page=="" else 0.0
	refresh()
	Foley.play(world.player,Foley.CLOTH,-16)
	_aim()
	hud._help(9)

func close() -> void:
	if not visible: return
	stow()
	if not get_tree().paused: hud.aim()

## 只把手机放下，鼠标归谁由叫它的管
func stow() -> void:
	if not visible: return
	game.hide()
	hide()
	page = ""
	_look = false
	cancel_touch()
	world.player.third_person = _third
	screen.settle()
	refresh()
	hud._help(6)

## 取景时鼠标用来转头，别的时候用来点屏幕
func _aim() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if page=="相机" and not Setting.free_mouse() else Input.MOUSE_MODE_VISIBLE

func _dress() -> void:
	var who = world.player._avatar
	body.dress(who.look.skin if who.look else who.skin_tone,who.coat)

func _process(dt: float) -> void:
	if not world: return
	var p := world.player
	if not get_tree().paused and _social_minute!=minutes():
		_social_minute=minutes()
		var incoming:=Social.advance(p.life,_social_minute)
		if not incoming.is_empty():
			if not box().quiet:
				Foley.play(p,Foley.MESSAGE,-17)
				if visible:screen.banner={who=incoming[-1].name,text=incoming[-1].text,t=0.0,sid=incoming[-1].id,feed=incoming[-1].get("feed",false)}
			if visible:
				if page=="现实聊天":Social.read(p.life,social_id)
				elif page=="聊天":Social.read(p.life,"城市熟人:%d"%person)
				refresh()
	var idle: bool = get_tree().paused or _shooting
	if visible and not idle and (hud._midway() or world.dream.state!=Dream.AWAKE or not d.enabled or p.baby or p.flying or p.riding and absf(p.riding.speed)>1.0): close()
	var talk := calling()
	if not visible and talk!=(page=="通话"):
		page = "通话" if talk else ""
		screen.settle()
	var low: bool = (talk or lit) and not p.third_person and not p.riding and not p.held and not p.locked and p.baby==null
	var stance := "收"
	if visible: stance = "拍" if page=="相机" else "中" if hud.touch else "看"
	elif low: stance = "低"
	if stance!=body.stance:
		if body.gone(): _dress()
		body.stance = stance
	body.open_back(stance=="拍")
	body.move(dt)
	body.visible = not game.visible and not idle and not body.gone()
	face.visible = body.visible
	_lens.visible = body.visible and page=="相机" and zoom>1
	body.torch.visible = lit and not p.locked and p.baby==null
	var view := get_viewport_rect().size
	var walk := clampf(Vector2(p.velocity.x,p.velocity.z).length()/p.walk_speed,0,1.5) if not p.riding else 0.0
	body.sway = Vector2(sin(p._bob)*0.006,absf(cos(p._bob))*0.007)*walk if stance!="拍" else Vector2.ZERO
	body.place(p.cam.fov,view,Setting.safe_rect(view) if hud.touch else Rect2(Vector2.ZERO,view))
	var dark: float = 1.0-clampf(world.day_night.sun_height/12.0+0.4,0,1)
	body.glow.light_energy = 0.012*dark if stance!="拍" else 0.0
	if not body.visible:
		_glass.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var k := clampf(body.now[0]*get_window().size.y*Body.SHOW.y/Body.H/Screen.H,1.0,3.0)
	var px := Vector2i(roundi(Screen.W*k),roundi(Screen.H*k))
	if absi(_glass.size.y-px.y)>40: _glass.size = px
	_glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _want:
		_want = false
		for s in [screen.app,screen.list]: s.queue_redraw()
	screen.tick(dt)
	face.queue_redraw()
	if _lens.visible: _lens.queue_redraw()

func _at(uv: Vector2) -> Vector2: return body.to_view(uv,world.player.cam.fov,get_viewport_rect().size)

func _draw_face() -> void:
	var tex := _glass.get_texture()
	var white := PackedColorArray([Color.WHITE])
	for i in 4: for j in 8:   # 分成小格贴，斜着拿也不走形
		var uv := PackedVector2Array([Vector2(i,j),Vector2(i+1,j),Vector2(i+1,j+1),Vector2(i,j+1)])
		var at := PackedVector2Array()
		for q in 4:
			uv[q] /= Vector2(4,8)
			at.append(_at(uv[q]))
		face.draw_polygon(at,white,uv,tex)

func _frame() -> PackedVector2Array:
	var v := Screen.VIEW
	var out := PackedVector2Array()
	for q in [v.position,Vector2(v.end.x,v.position.y),v.end,Vector2(v.position.x,v.end.y)]: out.append(_at(q/Vector2(Screen.W,Screen.H)))
	return out

func _draw_lens() -> void:
	var at := _frame()
	_lens.material.set_shader_parameter("mid",(at[0]+at[2])/2/get_viewport_rect().size)
	_lens.material.set_shader_parameter("zoom",zoom)
	_lens.draw_colored_polygon(at,Color.WHITE)

# ───────── 手指、按键 ─────────
func _uv(at: Vector2) -> Vector2: return body.to_screen(at,world.player.cam.fov,get_viewport_rect().size)

func cancel_touch() -> void:
	_finger = -1
	if screen:
		screen._down = {}
		screen._held = ""
		screen.speed = 0

func _input(e: InputEvent) -> void:
	if not visible or not world or get_tree().paused: return
	if game.visible:
		if game.send(e): get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if e is InputEventScreenTouch and e.canceled:
			if e.index == _finger:
				cancel_touch()
				get_viewport().set_input_as_handled()
			return
		var uv := _uv(e.position)
		if e is InputEventScreenTouch and e.pressed:
			if _finger>=0 or not Rect2(0,0,1,1).has_point(uv): return
			_finger = e.index
			screen.pointer(uv*screen.size,"down")
		elif e.index!=_finger: return
		elif e is InputEventScreenDrag: screen.pointer(uv*screen.size,"move")
		else:
			_finger = -1
			screen.pointer(uv*screen.size,"up")
		get_viewport().set_input_as_handled()
		return
	if not e is InputEventMouse or e.device==InputEvent.DEVICE_ID_EMULATION: return
	if page=="相机" and not hud.touch:
		if e is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			if e.pressed:
				match e.button_index:
					MOUSE_BUTTON_LEFT: tap("快门")
					MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN: _zoom(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
					MOUSE_BUTTON_RIGHT: back()
		return
	get_viewport().set_input_as_handled()
	var uv := _uv(e.position)
	if e is InputEventMouseMotion:
		if _look: world.player._mouse_look(e.relative)
		else: screen.pointer(uv*screen.size,"move")
	elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed: screen.wheel(-1.0 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0,uv*screen.size)
	elif not e.pressed:
		_look = false
		screen.pointer(uv*screen.size,"up")
	elif e.button_index==MOUSE_BUTTON_LEFT and Rect2(0,0,1,1).has_point(uv): screen.pointer(uv*screen.size,"down")
	else: _look = true   # 按着空处拖，转头看看路

## 界面.gd 先问这里。返回真就是收下了；走路、跳、互动照旧
func key(code: int) -> bool:
	match code:
		KEY_Y: close()
		KEY_ESCAPE,KEY_BACKSPACE:
			if page=="电话" and dialed and code==KEY_BACKSPACE: tap("键删")
			elif page=="": close()
			else: back()
		KEY_ENTER,KEY_KP_ENTER:
			if page=="电话" and dialed: tap("拨出")
		KEY_F5,KEY_F9:
			close()
			return false
		KEY_E,KEY_SPACE,KEY_SHIFT,KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_C,KEY_M,KEY_H,KEY_F3,KEY_F11: return false
		_:
			if page=="电话" and code>=KEY_0 and code<=KEY_9: tap("键"+str(code-KEY_0))
	return true

func help() -> Dictionary:
	if game.visible: return {"方向键":"游戏移动","鼠标":"触控","退格":"游戏返回","Esc":"手机桌面","Y":"收起"}
	if page=="相机": return {"鼠标":"取景","左键":"拍照","滚轮":"变焦","WASD":"走动","Esc":"返回","Y":"收起手机"}
	return {"鼠标":"点手机屏幕","空处拖动":"转头","滚轮":"翻页","WASD":"走动","Esc":"返回","Y":"收起手机"}

# ───────── 换页 ─────────
func go(title: String) -> void:
	if title=="手电筒":
		lit = not lit
		Foley.play(world.player,Foley.CLICK,-18,1.3 if lit else 1.0)
		screen.fresh()
		return
	if title==page: return
	screen.lock = 0.0
	var from := page
	trail.append(page)
	page = title
	if title=="元安末路": game.open()
	else: game.hide()
	if "元安末路" in [from,title]: hud._help(9)
	if title=="电话": dialed = ""
	if title=="人物名录":npc_list_offset=0
	if title=="现实联系人":social_offset=0
	if title=="相册": _album()
	if title=="地图": screen.map.follow = true
	refresh()
	screen.enter(from=="",title)
	if title in ["聊天","短信","现实聊天"]: screen.bottom()
	if "相机" in [from,title]:
		_aim()
		hud._help(9)

func back() -> void:
	if page=="": return
	var from := page
	page = trail.pop_back() if trail else ""
	if page=="元安末路": game.open()
	else: game.hide()
	if "元安末路" in [from,page]: hud._help(9)
	if page=="":
		screen.leave()
		trail.clear()
	else: screen.enter(false,page)
	refresh()
	if "相机" in [from,page]:
		zoom = 1.0
		_aim()
		hud._help(9)

func main_page() -> void:
	trail.clear()
	back()

func can_open(title: String) -> bool:
	if not world: return true
	return (world.player.riding==null or title in ALWAYS) and hud.life_story.allows(title)

func can(code: String) -> bool:
	if code.begins_with("页"): return can_open(code.substr(1))
	return codes.get(code,true)

# 双音多频键盘，按行列配对。只在第一次按到这个键时合成 85 毫秒。
var _tones := {}

func _dial_sound(ch: String) -> void:
	var key_id := "123456789*0#".find(ch)
	if key_id < 0 or ch.length() != 1: return
	if not _tones.has(ch):
		var low: int = [697,770,852,941][floori(key_id/3.0)]
		var high: int = [1209,1336,1477][key_id%3]
		var tone := AudioStreamWAV.new()
		tone.resource_name = "dial_" + str(key_id)
		tone.format = AudioStreamWAV.FORMAT_16_BITS
		tone.mix_rate = 16000
		var data := PackedByteArray()
		var count := 1360
		data.resize(count*2)
		for i in count:
			var phase := TAU*i/tone.mix_rate
			var fade := minf(1.0,mini(i,count-1-i)/80.0)
			data.encode_s16(i*2,roundi(9600*fade*(sin(phase*low)+sin(phase*high))))
		tone.data = data
		_tones[ch] = tone
	Foley.play(world.player,_tones[ch],-19)

## 点了一下。编号头一个字是哪类事，后面是对谁
func tap(code: String) -> void:
	if not visible: return
	if not can(code): return refuse(code)
	note = ""
	var rest := code.substr(1)
	match code:
		"没事": return
		"人物更多": npc_list_offset+=24
		"人物上一页": npc_list_offset=maxi(0,npc_list_offset-24)
		"往事更多": npc_memory_offset+=10
		"往事上一页": npc_memory_offset=maxi(0,npc_memory_offset-10)
		"主屏": return main_page()
		"返回": return back()
		"快门":
			photo()
			return
		"大","小": return screen.map.grow(1.5 if code=="大" else 1/1.5,screen.map.size/2)
		"定":
			screen.map.follow = true
			return
		"全程": return screen.map.overview()
		"停导": city.atlas.clear()
		"不选": screen.map.pick = Vector2.INF
		"导这":
			_navigate(screen.map.pick,screen.map.picked)
			screen.map.pick = Vector2.INF
		"键删": dialed = dialed.left(-1)
		"拨出":
			if HELP.has(dialed): return execute("拨"+dialed)
			note = "您拨打的号码是空号，请核对后再拨"
			dialed = ""
		"上一张","下一张": _show(shown+(1 if code=="下一张" else -1))
		"修黑白","修鲜明","修柔光": _edit_photo(rest)
		"做壁纸":
			if DirAccess.copy_absolute(photos[shown],"user://壁纸.jpg")==OK:
				box().wall = -1
				_paper()
				note = "已经换成壁纸"
		"勿扰": box().quiet = not box().quiet
		"社更多": social_offset+=20
		"社上一页": social_offset=maxi(0,social_offset-20)
		"社问候":
			note="问候已发送，等对方有空回复。" if Social.send(world.player.life,social_id,minutes()) else "今天已问候，或对方不方便联系。"
		"社分享照片":
			note="已发布真实拍摄照片。" if shown>=0 and shown<photos.size() and Social.publish(world.player.life,photos[shown],"照片",minutes()) else "仅可发布实际拍摄的原照片。"
		_:
			match code.left(1):
				"页": return go(rest)
				"去": return route(rest)
				"键":
					if dialed.length()<11:
						dialed += rest
						_dial_sound(rest)
				"倍": zoom = float(rest)
				"壁": box().wall = int(rest)
				"图":
					_show(int(rest))
					return go("照片")
				"信": return _read(rest)
				"档":
					if not Npc.get_(world.player.life,rest).is_empty():
						npc_file=rest;npc_memory_offset=0
						return go("人物档案")
				"联":
					if Social.of(world.player.life).contacts.has(rest) or Social.register(world.player.life,rest,world.day_night.date):
						social_id=rest
						Social.read(world.player.life,rest)
						return go("现实聊天")
					note="只有实际相识的人才能建立联系。"
				"忆":
					note="已分享共同经历。" if Social.publish(world.player.life,rest,"聚会",minutes()) else "这次经历不能重复分享。"
				"览":
					if Social.of(world.player.life).posts.any(func(q):return q.get("path","")==rest) and FileAccess.file_exists(rest):
						_album()
						if rest not in photos:photos.push_front(rest)
						_show(photos.find(rest))
						return go("照片")
					note="照片文件已移除。"
				_: execute(code)
	if visible: refresh()

## 点了眼下不能用的，说一声为什么
func refuse(code: String) -> void:
	var rest := code.substr(1)
	if code.begins_with("页"):
		if world.player.riding: note = "先下车再用"
		elif rest=="学业": note = "上学的事在「人生」里安排"
		else: note = "满 %d 岁才能用"%(16 if rest=="求职" else 18)
	elif code.begins_with("友"): note = "先到%s附近跟人打个招呼"%CityLife.MEET[int(rest)]
	elif code.begins_with("约"): note = "再熟一点才好开口" if a.guest<0 else "先赴完眼前这个约"
	elif code in ["停靠","赴约","入学","上课","毕业","营","收","拜年"] or code.begins_with("考"): note = "离得还远，先走过去"
	elif code in ["页装修","回家"]: note = "先租房或者买房"
	elif code=="拨出": note = "先输入号码"
	else: note = "现在还不行"
	_say()

func _say() -> void:
	if note=="": return
	screen.toast = note
	screen.toast_t = 2.8
	note = ""

# ───────── 短信 ─────────
func minutes() -> int: return world.day_night.date*1440+int(world.day_night.hour*60)

## 收到一条短信。手机在兜里就震一下，举着就从顶上弹出来
func receive(who: String, text: String) -> void:
	if not world or not owned(): return
	Book.post(d,who,text,minutes(),false,visible and page=="短信" and thread==who)
	if not box().quiet:
		Foley.play(world.player,Foley.MESSAGE,-17)
		if visible: screen.banner = {who=who,text=text,t=0.0}
	refresh()
	if page=="短信" and thread==who: screen.bottom()

func _read(who: String) -> void:
	for q in box().msgs: if q.who==who: q.read = true
	screen.banner = {}
	thread = who
	var i := CityLife.PEOPLE.find(who)
	if i>=0: person = i
	var to := "聊天" if i>=0 and a.contacts[i] else "短信"
	if page==to:
		refresh()
		screen.bottom()
	else: go(to)

func news(n: int) -> Array:
	var out: Array = d.get("phone",{}).get("msgs",[]).filter(func(q): return not q.read)
	var social:=Social.of(world.player.life)
	for q in social.msgs:
		if not q.read:out.append({"who":social.contacts[q.id].name,"text":q.text,"at":q.at,"sid":q.id})
	out.sort_custom(func(x,y):return x.at>y.at)
	return out.slice(0,n)

## 跟朋友说一句，那头过一会儿回
func _chat(mine: String, reply: String) -> void:
	var who: String = CityLife.PEOPLE[person]
	Book.post(d,who,mine,minutes(),true)
	Book.post(d,who,reply,minutes(),false,true)
	screen.typing = 1.3

func arrived() -> void: refresh()

static func _when(at: int) -> String:
	var t := Time.get_date_dict_from_unix_time(floori(at/1440.0)*86400)
	return "%d月%d日 %d:%02d"%[t.month,t.day,at%1440/60,at%60]

# ───────── 状态栏、桌面上的字 ─────────
func clock() -> String:
	var m := int(world.day_night.hour*60)
	return "%02d:%02d"%[m/60,m%60]

func date_words() -> String:
	var t := Time.get_date_dict_from_unix_time(world.day_night.date*86400)
	return "%d月%d日 周%s"%[t.month,t.day,"日一二三四五六"[t.weekday]]

func sky_words() -> String: return world.day_night.weather.get_slice("·",1).strip_edges()
static func _sky(mode: int, dark: bool) -> String: return "月" if dark and mode in [0,2,5,7] else ["晴","沙","晴","雨","云","晴","雪","晴"][mode]
func sky_icon() -> String: return _sky(world.day_night.weather_mode,world.day_night.sun_height<-3)
func where_words() -> String: return "枕川" if world.in_city else "星兜沟"

func signal_bars() -> int:
	if world.in_city: return 1 if hud.transport.below else 4
	return 2 if world.player.global_position.length()<900 else 1

## 早上七点满电，用到夜里
func charge() -> float:
	var h: float = world.day_night.hour
	return lerpf(0.55,1.0,h/7) if h<7 else lerpf(1.0,0.38,(h-7)/17)

## 桌面上那张卡片：眼下最要紧的一件事 [标题, 小字, 点了去哪, 图标]
func tip() -> Array:
	var codes_: String = hud.freight.codes()
	if a.route: return [a.route+"出车中","下一站 "+target(),"页出车","出车"]
	if a.guest>=0: return ["和%s有约"%CityLife.PEOPLE[a.guest],"在%s等你"%a.date,"页朋友","朋友"]
	if hud.freight.meal: return [hud.freight.meal.title,_rider(),"页点外卖","点外卖"]
	if codes_: return ["有快递可取","枕星驿站  "+codes_,"页网购","网购"]
	var hired := false
	for u in world.city.units+world.outside:
		var r: Dictionary = u.post.row()
		if r.owed>0: return ["工钱还没领","%s  ¥%d，当面去领"%[u.name,r.owed],"页求职","求职"]
		hired = hired or r.on
	for rec in _office_records():
		if rec.row.get("owed",0)>0: return ["工钱还没领","%s  ¥%d，当面去领"%[rec.title,rec.row.owed],"页求职","求职"]
		hired = hired or rec.row.get("on",false)
	if can_open("求职") and not hired: return ["找份工作","红纸贴在单位门口，进门当面谈","页求职","求职"]
	return [sky_words(),"看看这几天的天气","页天气","天气"]

# 楼层卸载只收起实体，不删除工资账和已知工作地点。
func _office_records() -> Array:
	var rows := []
	var active := {}
	for u in world.city.units: active[String(u.name)] = true
	var saved: Dictionary = d.get("trade",{}).get("work",{})
	for title_: String in saved:
		if active.has(title_): continue
		var at: Dictionary = preload("res://脚本/楼宇工作单.gd").saved_place(title_)
		if at.is_empty(): continue
		var r: Dictionary = saved[title_]
		if not r.get("on",false) and r.get("owed",0)<=0: continue
		if not city.atlas.places.has(title_): city.atlas.places[title_]=city.atlas._city+at.center
		rows.append({title=title_, job=at.role, row=r})
	return rows

func _rider() -> String: return "骑手已经到了" if hud.freight.meal.stage!="路上" else "骑手离你 %d 米"%hud.freight.scooter.left()

func title() -> String:
	match page:
		"聊天": return CityLife.PEOPLE[person]
		"短信": return thread
		"现实聊天": return Social.of(world.player.life).contacts.get(social_id,{}).get("name","联系人")
		"照片": return "%d / %d"%[shown+1,photos.size()]
	return SHORT.get(page,page)

func foot() -> float: return 0.0
func live() -> bool: return page in ["求职","职业生涯","出车","住房与车辆","装修","朋友","现实联系人","现实聊天","朋友圈","学业","休闲","过年","网购","点外卖","天气","地图"]

# ───────── 每个应用里有什么 ─────────
func say_row(words: String, tone := "454a54") -> void: rows.append({k="字",text=hud.touch.words(words) if hud.touch else words,tone=tone})
func head(words: String) -> void: rows.append({k="头",text=words})
func add(label: String, code: String, ok := true, more := {}) -> void:
	rows.append({k="行",text=label,code=code,ok=ok}.merged(more))
	if code: codes[code] = ok
func button(label: String, code: String, ok := true, tone := Screen.BLUE) -> void:
	rows.append({k="钮",text=label,code=code,ok=ok,tone=tone})
	codes[code] = ok
func goods(label: String, sub: String, price: int, code: String, ok: bool, icon: String, do := "购买") -> void:
	rows.append({k="货",text=label,sub=hud.touch.words(sub) if hud.touch else sub,price=price,code=code,ok=ok,icon=icon,do=do})
	codes[code] = ok
func nav(place: String) -> void:
	add(place,"去"+place,true,{icon="定位",right=city.atlas.distance_text(city.atlas.flat(world.where()).distance_to(city.point(place)))})

func refresh() -> void:
	if not world or not screen: return
	rows = []
	codes = {}
	match page:
		"求职": _jobs()
		"职业生涯": _career_paths()
		"出车": _drive()
		"住房与车辆": _house()
		"装修": _decor()
		"人物名录": _npc_directory()
		"人物档案": _npc_details()
		"朋友":
			add("现实联系人","页现实联系人",true,{icon="朋友",sub="按真实身份联系认识的人"})
			add("朋友圈","页朋友圈",true,{icon="相册",sub="分享实拍照片与亲身经历"})
			add("人物名录 · 真实相识和共同记忆","页人物名录",true,{icon="朋友",sub="只记录实际认识的人，不通过手机改NPC人生"})
			say_row("走到附近打招呼、共同相处。好感 3 可以约饭，5 可以出游；手机问候不会刷好感。")
			for i in 3:
				var who: String = CityLife.PEOPLE[i]
				add(who,"友"+str(i),a.contacts[i]>0 or city.friend_near(i),{face=who,sub=(a.chat[i] if a.chat[i] else "常在"+CityLife.MEET[i]),right="好感 %d"%a.contacts[i] if a.contacts[i] else "认识一下"})
			if a.guest>=0:
				head("%s等你去%s"%[CityLife.PEOPLE[a.guest],a.date])
				nav(a.date)
				say_row(city.meetups.waiting_words()+" · 到现场按 E 操作")
				button("取消邀约","爽约",true,Screen.RED)
			head("去哪儿找他们")
			for i in 3: nav(CityLife.MEET[i])
		"聊天":
			var who: String = CityLife.PEOPLE[person]
			if not box().msgs.any(func(q): return q.who==who) and a.chat[person]: Book.post(d,who,a.chat[person],minutes(),false,true)
			_talk_rows(who)
			head("说点什么     好感 %d"%a.contacts[person])
			var stable:="城市熟人:%d"%person
			if Social.of(world.player.life).contacts.has(stable):_social_messages(stable)
			add("发一声问候","聊近况",Social.can_send(world.player.life,stable,minutes()))
			say_row("对方有空才回复。见面相处才能增加好感。")
			add("约饭  ·  望山路","约望山路",a.contacts[person]>=3 and a.guest<0)
			add("出游  ·  河畔营地","约河畔营地",a.contacts[person]>=5 and a.guest<0)
			if a.guest>=0: add("查看约定","页朋友")
		"现实联系人": _social_contacts()
		"现实聊天":
			_social_messages(social_id)
			button("发一声问候","社问候",Social.can_send(world.player.life,social_id,minutes()))
			say_row("每日一次问候；不打扰睡觉的朋友，也不改变对方的位置。")
		"朋友圈": _social_feed()
		"信息":
			var social:=Social.of(world.player.life)
			var count:int=social.msgs.filter(func(q):return not q.read).size()
			add("现实联系人","页现实联系人",true,{icon="朋友",sub="稳定身份聊天",dot=count})
			var seen := []
			var msgs: Array = box().msgs.duplicate()
			msgs.reverse()
			for q in msgs:
				if q.who in seen: continue
				seen.append(q.who)
				add(q.who,"信"+q.who,true,{face=q.who,sub=("我：" if q.me else "")+q.text,right=_when(q.at).get_slice(" ",1),dot=Book.unread(d,q.who)})
			if not seen: say_row("还没有短信。快递到站、骑手到楼下、朋友回话，都会发到这里。")
		"短信": _talk_rows(thread)
		"学业": _school()
		"休闲":
			city.update_market()
			say_row("河畔营地的钓位按 E 抛竿，鱼漂下沉再按 E 提竿。\n望山路夜市 18:00 到次日 04:00，对准摊位吃烤串、卖鱼。")
			add("鱼篓","",true,{plain=true,right="%d 尾"%a.fish})
			nav("河畔营地")
			nav("望山路")
			button("露营休息 4 小时","营",city.near("河畔营地"),Screen.GREEN)
			if a.camp: button("收帐篷","收",city.near("河畔营地"))
		"网购": _shop()
		"点外卖":
			if hud.freight.meal: say_row("%s\n%s"%[hud.freight.meal.title,_rider()],"c06a00")
			else: say_row("骑手从店里骑过来，停在路边走到你跟前，对准他按 E 接过来。价钱含配送费 ¥%d。"%Parcels.FEE)
			for food in Parcels.MEALS:
				goods(food,{"x01":"便利店","x02":"超市","x03":"饭店"}.get(Parcels.MEALS[food][1],"附近")+"  ·  饱腹一份",Parcels.MEALS[food][2]+Parcels.FEE,"点"+food,world.in_city and world.player.riding==null and hud.freight.meal.is_empty(),"点外卖","下单")
			if not world.in_city: say_row("只送城里。","b8322a")
		"过年":
			var day:int=world.day_night.date
			var r:=SpringBook.current(a,day)
			var stage:int=r.get("stage",1 if a.festival==1 else 0)
			say_row("按实际农历春节过年。春节前七天可以备年货，春节期间亲自回东院拆开年货、上桌用餐。\n"+["还没备年货","已置办，春节时东院可取","团圆餐还没吃完","新年快乐，明年再聚","已拆封餐品过期，下一年可重新置办"][stage])
			if SpringBook.window(day)<0:say_row("当前不是春节备年货时段。旧版已付款年货仍保存。")
			goods("年货一份","送往东院春节年货台",50,"年货",world.in_city and SpringBook.can_order(a,day),"过年","置办")
			button("导航到实际返乡车站","返乡",world.in_city)
			nav("东院大门")
		"电话":
			rows.append({k="键"})
			codes["拨出"] = dialed!=""
			head("紧急电话　没有急事别乱打")
			for num in HELP: add("%s  ·  %s"%[num,HELP[num]],"拨"+num,true,{icon="电话"})
		"相册":
			if photos: rows.append({k="图",list=photos})
			else: say_row("还没有照片。点桌面底下的「相机」去拍一张。")
			button("打开相机","页相机")
		"照片":
			rows.append({k="照"})
			button("设为壁纸","做壁纸")
			if shown>=0 and shown<photos.size() and Social.can_publish(world.player.life,photos[shown],"照片"):
				button("发布到朋友圈","社分享照片")
			for style in Devices.effects(box()):
				add("%s · %s另存副本"%[box().computer,style],"修"+style)
			if shown>0: add("上一张","上一张")
			if shown<photos.size()-1: add("下一张","下一张")
		"天气": _weather()
		"设置":
			head("壁纸")
			rows.append({k="纸"})
			add("从相册里选","页相册",true,{icon="相册"})
			head("提醒")
			add("勿扰","勿扰",true,{on=box().quiet,sub="来短信不响、不弹"})
			head("关于手机")
			if box().has("handset"): add("机型","",true,{plain=true,right=box().handset+Devices.ITEMS[box().handset][0]})
			if box().has("computer"): add("关联电脑","",true,{plain=true,right=box().computer+Devices.ITEMS[box().computer][0]})
			add("机主","",true,{plain=true,right=hud.life_story.s.get("name","我") if hud.life_story.active() else "旅人"})
			add("用了几天","",true,{plain=true,right="第 %d 天"%(1+floori(a.hours/24))})
			add("照片","",true,{plain=true,right="%d 张"%photos.size()})
		"钱包":
			rows.append({k="卡"})
			var foot := world.player.riding==null
			goods("便当","随身背着，按 1 就能吃  ·  有 %d 份"%d.food,12,"便当",d.food<9 and foot,"点外卖","扫码")
			goods("瓶装水","按 2 就能喝  ·  有 %d 瓶"%d.water,3,"水",d.water<9 and foot,"水","扫码")
			head("最近五笔")
			for row: String in a.ledger:
				var cut := row.rfind("    ")
				add(row.left(cut),"",true,{plain=true,right=row.substr(cut).strip_edges(),shade=Screen.GREEN if row.contains("+¥") else Screen.INK})
			if not a.ledger: say_row("还没有交易")
	if note: _say()
	screen.fresh()

func _talk_rows(who: String) -> void:
	var last := -9999
	for q in box().msgs:
		if q.who!=who: continue
		if q.at-last>60: rows.append({k="时",text=_when(q.at)})
		last = q.at
		rows.append({k="泡",who=who,text=q.text,me=q.me})
	if rows: rows[-1].newest = true

func _social_contacts() -> void:
	var life=world.player.life
	var s:=Social.of(life)
	var ids:Array=s.contacts.keys()
	for id in Npc.book(life,false).people:
		if id not in ids and Social.known(life,id,world.day_night.date):ids.append(id)
	ids.sort_custom(func(x,y):return s.contacts.has(x) and not s.contacts.has(y) if s.contacts.has(x)!=s.contacts.has(y) else String(x)<String(y))
	head("现实相识 · %d 人"%ids.size())
	if ids.is_empty():say_row("先在生活中实际和别人说话、相处，再联系。")
	social_offset=clampi(social_offset,0,maxi(0,((ids.size()-1)/20)*20))
	for id in ids.slice(social_offset,social_offset+20):
		var p:=Npc.get_(life,id)
		var who:String=p.get("name",s.contacts.get(id,{}).get("name","旧友"))
		var detail:String="已故 · 保留旧消息" if not p.get("alive",false) else "%s · %s"%[p.job,"已联系" if s.contacts.has(id) else "实际相识"]
		add(who,"联"+id,true,{face=who,sub=detail,dot=Social.unread(life,id)})
	if social_offset>0:button("上一页","社上一页")
	if social_offset+20<ids.size():button("下一页","社更多")
func _social_messages(id:String) -> void:
	var life=world.player.life
	var s:=Social.of(life)
	if not s.contacts.has(id):
		say_row("请先在真实世界认识此人。");return
	Social.read(life,id)
	for q in s.msgs:
		if q.id!=id:continue
		rows.append({k="时",text=_when(q.at)})
		rows.append({k="泡",who=s.contacts[id].name,text=q.text,me=q.me})
	if s.pending.has(id):say_row("已发送 · 等对方有空回复")
func _social_feed() -> void:
	var life=world.player.life
	var s:=Social.of(life)
	head("我的真实生活")
	say_row("只分享游戏内真实拍摄的照片与亲身完成的共同经历。")
	button("相册中选择实拍照片","页相册")
	for q in s.memories:
		if Social.can_publish(life,q.uid,"聚会"):add("分享 · "+q.text,"忆"+q.uid,true,{sub=q.name+" · "+_when(q.at)})
	head("朋友圈 · %d 条"%s.posts.size())
	if s.posts.is_empty():say_row("还没有分享，去拍照或和朋友共同活动吧。")
	var posts:Array=s.posts.duplicate();posts.reverse()
	for q in posts:
		head(_when(q.at))
		if q.has("source_at") and q.source_at!=q.at:
			say_row(("拍摄于 " if q.kind=="照片" else "共同经历发生于 ")+_when(q.source_at),"777777")
		if q.kind=="照片":
			if FileAccess.file_exists(q.path):
				rows.append({k="社图",path=q.path})
				add("查看真实原照片","览"+q.path)
			else:say_row("照片文件已移除。")
		else:
			say_row(q.name+" · "+q.text)
			if q.has("comment"):say_row(q.name+"： "+q.comment,"397068")
			elif q.has("comment_due"):say_row("已分享 · 等共同参与者有空查看","777777")

## 只读人物日记：身份、关系和印象来自实体生活，不会让手机变成操纵NPC的菜单。
func _npc_directory() -> void:
	var life=world.player.life
	var who:=Npc.player_id(life)
	var list:Array=[]
	for p in Npc.book(life,false).people.values():
		if p.id!=who and p.players.has(who):list.append(p)
	list.sort_custom(func(a,b):return a.players[who].last>b.players[who].last if a.players[who].last!=b.players[who].last else String(a.name)<String(b.name))
	if list.is_empty():
		say_row("还没认识谁。到真实世界的家、学校、街上或单位和人说话，日记才会记录他们。")
		return
	npc_list_offset=clampi(npc_list_offset,0,maxi(0,((list.size()-1)/24)*24))
	head("已相识 %d 人"%list.size())
	for p in list.slice(npc_list_offset,npc_list_offset+24):
		var r:Dictionary=p.players[who]
		add(p.name,"档"+p.id,true,{sub="%d岁 · %s · %s"%[Npc.Book.age_at(p,world.day_night.date),p.job,"、".join(r.roles) if not r.roles.is_empty() else "认识的人"],right="熟悉 %d"%r.familiarity})
	if npc_list_offset>0:button("上一页","人物上一页")
	if npc_list_offset+24<list.size():button("下一页","人物更多")

func _npc_details() -> void:
	var life=world.player.life
	var p:=Npc.get_(life,npc_file)
	var who:=Npc.player_id(life)
	if p.is_empty() or not p.players.has(who):say_row("尚未认识此人。");return
	var r:=Npc.Book.impression(p,who)
	head(Npc.bio_line(p,world.day_night.date))
	say_row("家庭背景："+p.background+"\n学历："+p.education+" · 生活阶段："+p.phase)
	say_row("住处："+(p.home if not p.home.is_empty() else "尚未得知")+"\n居住情况："+p.housing+" · 已确认房产："+("、".join(p.properties) if not p.properties.is_empty() else "无记录"))
	var employment:Dictionary=p.get("actual_employment",{})
	if not employment.is_empty():
		var earned:int=employment.get("paid",0) if employment.get("day",-1)==world.day_night.date else 0
		say_row("实际计件 · 今日已领 ¥%d / 上限 ¥%d · 存款 ¥%d\n职业来源：%s"%[earned,p.income,p.savings,p.work_source])
	else:say_row("名义日收入 ¥%d · 存款 ¥%d\n职业来源：%s"%[p.income,p.savings,p.work_source])
	head("性格与自己的生活")
	var traits:Array=[];var skills:Array=[]
	for k in Npc.Book.TRAITS:traits.append("%s %d"%[k,p.traits[k]])
	for k in Npc.Book.SKILLS:skills.append("%s %d"%[k,p.skills[k]])
	say_row("、".join(traits)+"\n能力："+"、".join(skills))
	say_row("兴趣："+"、".join(p.interests)+"\n人生目标："+p.goal)
	say_row("健康 %d · 情绪 %d\n习惯：%d点起床，%d点睡觉，每周运动约%d天"%[p.health,p.mood,p.habits.rise,p.habits.sleep,p.habits.exercise])
	var relationship_words:Array=[]
	for other in p.links:
		var person_=Npc.get_(life,other)
		if not person_.is_empty():
			var roles:Array=[]
			for role in p.links[other].roles:roles.append(role+("（人生模拟）" if role in p.links[other].get("simulated",[]) else ""))
			relationship_words.append("%s：%s · 关系%d"%[person_.name,"、".join(roles),p.links[other].bond])
	head("他的关系网络 · %d 人"%relationship_words.size())
	if not p.groups.is_empty():say_row("所属："+"、".join(p.groups))
	if relationship_words.is_empty():say_row("尚未发现实际联系。")
	for words in relationship_words:say_row(words)
	head("与我的关系与共同记忆")
	say_row("%s · 熟悉%d / 信任%d / 好感%d"%["、".join(r.roles) if not r.roles.is_empty() else "认识的人",r.familiarity,r.trust,r.affection])
	var key_rows:=Npc.Book.key_memories(p,who)
	if not key_rows.is_empty():
		head("关键往事 · %d 件（跨年保留）"%key_rows.size())
		npc_memory_offset=clampi(npc_memory_offset,0,maxi(0,((key_rows.size()-1)/10)*10))
		for m in key_rows.slice(npc_memory_offset,npc_memory_offset+10):
			var date:=Time.get_date_dict_from_unix_time(int(m.day)*86400)
			say_row("%04d-%02d-%02d · %s\n%s"%[date.year,date.month,date.day,m.event,m.detail])
		if npc_memory_offset>0:button("往事上一页","往事上一页")
		if npc_memory_offset+10<key_rows.size():button("往事下一页","往事更多")
	head("近期共同记忆")
	if r.memory.is_empty() and key_rows.is_empty():say_row("还没有共同经历。")
	for m in r.memory.slice(maxi(0,r.memory.size()-10)):
		var date:=Time.get_date_dict_from_unix_time(int(m.day)*86400)
		say_row("%04d-%02d-%02d · %s\n%s"%[date.year,date.month,date.day,m.event,m.detail])
	say_row("资料为游戏内角色模型：明确身份与推演属性分开；未确认的地址及房产不冒充实际对象。", "777777")

func _jobs() -> void:
	say_row("红纸贴在下面几处门口，进门找管事的当面谈。干一件算一件，当面领现钱。")
	add("五条代表职业生涯","页职业生涯",can_open("职业生涯"),{icon="求职",sub="看实际职业进展，导航到对应工作地点"})
	head("招工的地方")
	_units("")
	head("商务外勤与公共服务")
	_units("商务外勤")
	head("交通运输、仓储和邮政")
	_units("运输")
	for where_ in ["枕川站","枕川东站","素塔机场","星华停车楼"]:
		add(where_+"搭手","去"+where_+"搭手",true,{icon="出车",sub="检票、托运行李" if where_.ends_with("站") else "机坪引导" if where_=="素塔机场" else "倒车、换胎、拖车"})
	head("住宿和餐饮")
	_units("住宿餐饮")
	say_row("到沿街早点铺、餐厅、饮品店、宾馆或医院食堂的服务台看招工牌。")
	head("零工，当场结钱")
	add("物流园分拣、开车送货","去枕川物流园",true,{icon="快递",sub="到调度室问问"})
	add("送外卖","外卖",true,{icon="点外卖",sub="送到"+d.job if d.job else "先去最近的外卖柜接单"})
	head("居民服务、修理和其他服务")
	_units("居民服务")
	head("批发和零售")
	_units("批零")
	head("金融业")
	_units("金融")
	head("房地产与园林环境")
	_units("房地产")
	_units("园林环境")
	head("水、电、热、气")
	_units("水电")
	add("公用事业园帮忙","去枕川公用事业园",true,{icon="求职",sub="测温、查灶、上风机，当场给钱"})
	head("写字楼工作台")
	say_row("走到写字楼，乘电梯到软件、会计、律所、人力、传媒或设计院楼层。已打开的楼层和已录用的岗位列在下方。")
	_units("楼宇岗位")
	for rec in _office_records():
		add(rec.title,"去"+rec.title,true,{icon="求职",sub=rec.job+("  ·  在职" if rec.row.get("on",false) else "")+("  ·  ¥%d 没领"%rec.row.owed if rec.row.get("owed",0)>0 else ""),right=city.atlas.distance_text(city.atlas.flat(world.where()).distance_to(city.point(rec.title)))})
	head("科学、教育、公益服务")
	_units("科教公益")
	head("文化体育与公共服务")
	_units("文体公益")
	head("矿业和公共设施")
	_units("采矿")
	_units("公共设施")
	head("工厂，早七点到晚十一点")
	_units("工厂")

## 只读导航和真实证据，不提供线上晋升、造货、发钱或替玩家购置资产。
func _career_paths() -> void:
	say_row("五个职业有不同的实际工作与长期发展。只记录亲身完成的成果；晋升、租地、买车、开店、教务都要到实体地点办理。")
	var roles:Dictionary={"农民":["大棚工"],"工人":["车工","装配工"],"司机":["货车司机"],"店员":["广场店员","夜班店员"],"教师":["教学助理"]}
	for role in roles:
		head(role+" · "+" → ".join(Progress.TRACKS[role].ranks))
		say_row(Progress.status(world.player.life,role))
		var found:=false
		for job in roles[role]:
			for u in world.city.units+world.outside:
				if not is_instance_valid(u) or not u.post or u.post.job!=job:continue
				var title:=String(u.name)
				if not city.atlas.places.has(title):continue
				add("前往 "+title,"去"+title,true,{icon="定位",sub=job})
				found=true;break
			if found:break
		if not found:say_row("可以到求职列表中查找对应真实单位。")

## 归在 trade 那一类的单位，见 单位.gd
func _units(trade: String) -> void:
	for u in world.city.units+world.outside:
		if u.trade!=trade: continue
		var r: Dictionary = u.post.row()
		add(u.name,"去"+u.name,true,{icon="求职",sub=u.post.job+("  ·  在职" if r.on else "")+("  ·  ¥%d 没领"%r.owed if r.owed else ""),right=city.atlas.distance_text(city.atlas.flat(world.where()).distance_to(city.point(u.name)))})

func _drive() -> void:
	if a.route:
		say_row("%s  ·  第 %d 站  %s\n开着指定的车，在站点 65 米内停稳。已完成 %d 趟。"%[a.route,a.stage+1,target(),a.fares])
		button("停靠  ·  "+target(),"停靠",world.player.riding==city.cars[a.route] and city.near(target(),65),Screen.GREEN)
		head("导航")
		nav(target())
		nav(a.route)
		button("取消本趟","取消",true,Screen.RED)
		return
	say_row("车停在星华广场，靠近按 E 上车。停稳了再掏出手机办上下客。")
	for kind in Profile.RIDES: add(kind+"出车","接"+kind,d.job=="" and not city.crews.values().any(func(u): return u.car and u.active()),{icon="出车",sub=" → ".join(Profile.RIDES[kind]),right="+¥%d"%fare(kind)})
	head("找车")
	for kind in Profile.RIDES: nav(kind)
	if d.job: say_row("送完或放弃手里的外卖后可以出车。","b8322a")

func _house() -> void:
	var housed := city.housed()
	say_row("城市的家  ·  13 层\n"+("已经买下，长住" if a.owned else "租期还剩 %.1f 小时"%a.lease if housed else "眼下借住着。签约后可以装修、直达家门。"))
	goods("续租 72 小时" if housed else "租房 72 小时","到期后家具自动寄存",90,"租",not a.owned,"住房与车辆","签约")
	goods("买下公寓","一次付清，长住",1800,"买",not a.owned,"住房与车辆","买下")
	goods("私家跑车","停在星华广场",680,"车",not a.car,"私家车","买下")
	head("我的")
	if a.car: nav("私家车")
	nav("城市的家")
	add("直达 13 层","回家",housed,{icon="住房与车辆"})
	add("布置房间","页装修",housed,{icon="装修"})
	codes["页装修"] = housed

func _decor() -> void:
	var indoors: bool = world.in_city and world.house.at_home(world.player.global_position)
	if not city.housed() or not indoors:
		say_row("到 13 层家里再买，家具送到附近可放置的地面。")
		add("去看房","页住房与车辆",true,{icon="住房与车辆"})
		return
	if a.items:
		selected = clampi(selected,0,a.items.size()-1)
		var item: Array = a.items[selected]
		head("选中  %d / %d   %s  ·  %s"%[selected+1,a.items.size(),item[0],["赤陶","青绿","麦黄","雾蓝"][item[3]]])
		add("选下一件","下件")
		say_row("收起手机，对准房间里的家具按 E 拿起；看向地面，R 旋转、E 放下、Q 取消。")
		add("换个颜色","色")
		add("回售","卖",true,{right="+¥%d"%floori(Profile.GOODS[item[0]]*.5)})
	head("家具，购买后送到附近空地")
	for thing in Profile.GOODS:
		if thing=="纸鸢摆件" and not a.has("kite_day"):continue
		goods(thing,"附近有空位才扣款",Profile.GOODS[thing],"购"+thing,a.items.size()<40,"家具")

func _school() -> void:
	say_row("星河大学南校区  ·  城市研修班\n在北门附近办理入学、上课、考试。")
	nav("星河大学北门")
	var here := city.near("星河大学北门",85)
	if a.course<0: button("报名入学","入学",here)
	elif a.exam==2: say_row("已毕业  ·  城市研修证书\n在便民店、剧场上班每班多 ¥60","1f8a45")
	elif a.course<3:
		add("已修课程","",true,{plain=true,right="%d / 3"%a.course})
		button("上课  ·  "+LESSONS[a.course].split("  ")[0],"上课",here)
	elif a.exam==0:
		head("期末考试  ·  哪一站能换乘地铁 1、2 号线？")
		for ans in ["望山路","星华广场","万民会堂"]: add(ans,"考"+ans,here)
	else: button("领取毕业证","毕业",here,Screen.GREEN)

func _shop() -> void:
	var stock := Parcels.of(d)
	say_row("随下一趟货车从物流园送到枕星驿站，凭取件码自己去架上拿。")
	if stock.parcels:
		head("我的快递")
		for q in stock.parcels: add(q.item,"",true,{plain=true,icon="快递",sub={"路上":"在路上","到站":"已到枕星驿站","取走":"已取出，还没拆"}[q.state],right=q.code if q.state=="到站" else "",shade=Screen.RED})
		nav("枕星驿站")
	head("今日好货")
	for item in Parcels.GOODS: goods(item,Parcels.GOODS[item][2],Parcels.GOODS[item][0],"订"+item,world.in_city and stock.parcels.size()<Parcels.MOST,"网购")
	if not world.in_city: say_row("进了城才能下单。","b8322a")

func _weather() -> void:
	rows.append({k="天"})
	var day := world.day_night
	const NAMES := ["有风","沙尘","晴","雷雨","雨后","落叶","降雪","晴雪"]
	var soon := []
	for i in 6:
		var at := day.hour+i*2
		var h := fposmod(at,24)
		var mode := Climate.forecast(day.date+floori(at/24),h,day.preview)
		soon.append(["现在" if i==0 else "%d 时"%int(h),_sky(mode,h<6 or h>=20),NAMES[mode]])
	rows.append({k="钟点",list=soon})
	head("往后几天")
	for i in range(1,6):
		var t := Time.get_date_dict_from_unix_time((day.date+i)*86400)
		var modes := []
		for h in range(7,21): 
			var mode := Climate.forecast(day.date+i,h)
			if not mode in modes: modes.append(mode)
		add("周%s  %d月%d日"%["日一二三四五六"[t.weekday],t.month,t.day],"",true,{plain=true,right=" 转 ".join(modes.slice(0,2).map(func(m): return NAMES[m]))})

## 地图底下那张卡片：[标题, 小字, 按钮]
func map_card() -> Array:
	var atlas := city.atlas
	var map = screen.map
	if map.pick.is_finite(): return [map.picked,"离你 "+atlas.distance_text(map.here.distance_to(map.pick)),[["取消","不选",Color("8a919e")],["导航","导这",Screen.BLUE]]]
	if atlas.target.is_finite(): return ["去 "+atlas.destination,"还有 %s  ·  %s"%[atlas.distance_text(atlas.remaining),"沿路走" if not atlas.path.is_empty() else "直线"],[["结束","停导",Screen.RED],["看全程","全程",Screen.BLUE]]]
	return ["你在"+where_words(),"点图上的地方就能导航",[["星华广场","去星华广场",Screen.BLUE],["望山路","去望山路",Screen.BLUE]]]

func _navigate(at: Vector2, place: String) -> void:
	city.atlas.update_map(1,true)
	city.atlas.navigate(at,place)
	if city.atlas._warning: note = city.atlas._warning

## 导航到一个地方。手机举着就翻到地图，把路线亮出来
func route(place: String) -> void:
	_navigate(city.point(place),place)
	_show_route()

func _show_route() -> void:
	if not visible: return
	if page!="地图": go("地图")
	else: refresh()
	screen.map.pick = Vector2.INF
	screen.map.tick()
	screen.map.overview()

func fare(kind: String) -> int:
	return 115 if kind=="出租" else 230

func target() -> String:
	return Profile.RIDES[a.route][a.stage]

func money(amount: int, what: String) -> bool:
	if amount+d.cash<0:
		note = "余额不足，还差 ¥%d"%(-amount-d.cash)
		return false
	d.cash += amount
	note = what+"    "+("+" if amount>0 else "-")+"¥"+str(absi(amount))
	a.ledger.push_front(note)
	if a.ledger.size()>5: a.ledger.pop_back()
	return true

func execute(code: String) -> void:
	var value := code.substr(1)
	var life := world.player.life
	var hours := 0.0
	match code.left(1):
		"拨":
			hud.emergency.talk.dial(value)
			close()
		"接":
			a.route = value
			a.stage = 0
			route(target() if world.player.riding == city.cars[value] else value)
		"订": note = hud.freight.buy(value)
		"点": note = hud.freight.order(value)
		"购":
			if value=="纸鸢摆件" and not a.has("kite_day"):
				note="先去河畔营地放飞纸鸢"
				return
			var spot:Vector3=world.house.furniture.purchase_point(value)
			if not spot.is_finite():
				note="没有安全放置的空地。请到家里腾出位置再买，不扣款。";return
			if money(-Profile.GOODS[value],value):
				a.items.append([value,spot,0,0])
				selected = a.items.size()-1
				city.sync()
		"友":
			person=int(value)
			if person<0 or person>=CityLife.PEOPLE.size():return
			var stable:="城市熟人:%d"%person
			if not Social.known(world.player.life,stable,world.day_night.date) and city.friend_near(person):
				city.friend_event(person,CityLife.MEET[person],"当面交换联系方式")
			if not Social.register(world.player.life,stable,world.day_night.date):
				note="先在现实中见面、说话再联系。";return
			if a.contacts[person]<=0:a.contacts[person]=1
			Social.read(world.player.life,stable)
			_read(CityLife.PEOPLE[person])
		"聊":
			var stable:="城市熟人:%d"%person
			note="问候已发送，等朋友有空回复。" if Social.send(world.player.life,stable,minutes()) else "今天已问候，或尚未实际认识。"
		"约":
			if city.meetups.invite(person,value):
				_chat("去望山路吃点？" if value=="望山路" else "去河畔营地转转？","好呀，%s见，%s。"%[value,"晚上18点" if value=="望山路" else "上午9点"])
			else:note="现在不适合再约。"

		"考":
			a.exam = int(value=="星华广场")
			note = "考试通过！可以办理毕业。" if a.exam else "未通过，复习交通课后再试。"
			hours = .5
		_:
			match code:
				"外卖":
					hud.daily._locate()
					hud.daily._route(d.job if d.job else hud.daily.nearest,d.job != "")
					_show_route()
				"停靠":
					a.stage += 1
					if a.stage == Profile.RIDES[a.route].size():
						money(fare(a.route),a.route+"车费")
						a.fares += 1
						end_trip()
					else:
						city.sync()
						route(target())
				"取消": end_trip()
				"租":
					if money(-90,"租金"): a.lease += 72.0
					city.sync()
				"买":
					if money(-1800,"买房"):
						a.owned = true
						a.lease = 0.0
						city.sync()
				"车":
					if money(-680,"私家车"):
						a.car = true
						city.sync()
				"回家":
					var gate := Marker3D.new()
					world.house.get_node("家").add_child(gate)
					gate.position = Vector3(7.85,.1,2.7)
					close()
					await world.go(true,gate,"城市的家  ·  13 层")
					gate.queue_free()
				"返乡":
					route("枕川东站")
					note="请亲自到车站乘车返乡。东院春节年货已预留。 "
				"下件": selected = (selected+1)%a.items.size()
				"移","转","色","卖":
					if not city.housed() or not world.in_city or not world.house.at_home(world.player.global_position) or a.items.is_empty():return
					var item: Array = a.items[clampi(selected,0,a.items.size()-1)]
					if code in ["移","转"]:
						note="请收起手机，走到家具前，按 E 拿起重新摆放。";return
					if code=="色": item[3] = (item[3]+1)%4
					if code=="卖":
						money(floori(Profile.GOODS[item[0]]*.5),"回售")
						a.items.remove_at(clampi(selected,0,a.items.size()-1))
					city.sync()
				"赴约":
					note="请到现场与朋友见面，在实体聚会地点行动。"
				"爽约":
					city.meetups.cancel()
					note="已取消约定。"

				"入学": a.course = 0
				"上课":
					note = LESSONS[a.course]
					a.course += 1
					hours = 1
				"毕业": a.exam = 2
				"营":
					a.camp = true
					city.sync()
					hud.daily.sleeping = true
					life.change(5,20)
					hours = 4
					note = "在帐篷里休息了四小时"
				"收":
					a.camp = false
					city.sync()
				"年货":
					if not world.in_city or not SpringBook.can_order(a,world.day_night.date):note="当前无法重复置办年货。";return
					if money(-50,"年货"):
						SpringBook.order(a,world.day_night.date)
						city.sync()
				"拜年":
					note="请亲自走到东院年货台，手机不代替实际用餐。"
				"便当":
					if money(-12,"便当"): d.food += 1
				"水":
					if money(-3,"水"): d.water += 1
	if hours:
		world.day_night.advance_time(hours)
		hud.daily.sleeping = false
		if hud.daily.showtime.pending_fall: close()

func floor_point() -> Vector3:
	var p := world.house.to_local(world.player.global_position)
	p.y = world.house.get_node("家").position.y+.008
	return p

func end_trip() -> void:
	a.stage = 0
	a.route = ""
	city.sync()
	city.atlas.clear()

# ───────── 相机、相册 ─────────
func _album() -> void:
	photos.clear()
	for f in DirAccess.get_files_at("user://"): if f.begins_with("星河_") and f.ends_with(".jpg"): photos.append("user://"+f)
	photos.sort()
	photos.reverse()
	photos = photos.slice(0,60)

func _paper() -> void:
	screen.wall = null
	if box().wall<0 and FileAccess.file_exists("user://壁纸.jpg"):
		var img := Image.load_from_file("user://壁纸.jpg")
		if img: screen.wall = ImageTexture.create_from_image(img)
	screen.fresh()

## 小图一帧只读一张，免得翻相册时卡住
func thumb(path: String) -> Texture2D:
	if _thumbs.has(path): return _thumbs[path]
	_want = true
	if _loaded==Engine.get_process_frames(): return null
	_loaded = Engine.get_process_frames()
	var img := Image.load_from_file(path)
	if not img:
		_thumbs[path] = null
		return null
	var k := 220.0/minf(img.get_width(),img.get_height())
	img.resize(roundi(img.get_width()*k),roundi(img.get_height()*k),Image.INTERPOLATE_BILINEAR)
	_thumbs[path] = ImageTexture.create_from_image(img)
	return _thumbs[path]

func _show(i: int) -> void:
	if not photos: return
	shown = clampi(i,0,photos.size()-1)
	var img := Image.load_from_file(photos[shown])
	big = ImageTexture.create_from_image(img) if img else null

func _edit_photo(style: String) -> void:
	if style not in Devices.effects(box()) or not big: return
	var img := big.get_image()
	Devices.process_copy(img,style)
	var path := "user://星河_%d_%s.jpg"%[int(Time.get_unix_time_from_system()*1000),style]
	if img.save_jpg(path,.95)!=OK:
		note = "副本没存上"
		return
	photos.push_front(path)
	_show(0)
	note = "已另存"+style+"副本"

func _zoom(by: int) -> void:
	var stops := lenses()
	zoom = stops[clampi(stops.find(zoom)+by,0,stops.size()-1)]
	screen.fresh()

## 按快门：照着取景框里看见的，另拍一张清楚的。举着手机时拍的是取景框，别的时候拍正前方
func photo() -> void:
	if _shooting: return
	screen.flash = 1.0
	Foley.play(world.player,Foley.SHUTTER,-12)
	if DisplayServer.get_name()=="headless": return
	_shooting = true
	var view := get_viewport_rect().size
	var cam := world.player.cam
	var frame := _frame() if page=="相机" else PackedVector2Array([Vector2(view.x/2,0),Vector2.ZERO,Vector2(view.x/2,view.y)])
	var mid := (frame[0]+frame[2])/2
	var t := tan(deg_to_rad(cam.fov)/2)
	var shot := SubViewport.new()
	shot.size = Vector2i(960,1280)
	shot.msaa_3d = Viewport.MSAA_4X
	shot.world_3d = cam.get_world_3d()
	shot.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new()
	eye.fov = rad_to_deg(atan(t*(frame[2].y-frame[0].y)/view.y/zoom))*2
	eye.far = cam.far
	eye.cull_mask = cam.cull_mask&~Body.LAYER
	eye.attributes = cam.attributes
	shot.add_child(eye)
	add_child(shot)
	eye.global_transform = cam.global_transform*Transform3D(Basis.from_euler(Vector3(-atan((mid.y/view.y*2-1)*t),-atan((mid.x*2-view.x)/view.y*t),0)),Vector3.ZERO)
	eye.current = true
	for i in 2: await RenderingServer.frame_post_draw
	var img := shot.get_texture().get_image()
	var evidence_pose := eye.global_transform
	shot.queue_free()
	_shooting = false
	var path := "user://星河_%d.jpg"%int(Time.get_unix_time_from_system()*1000)
	if img and img.save_jpg(path,.93)==OK and DirAccess.copy_absolute(path,"user://最近.jpg")==OK:
		photos.push_front(path)
		Social.capture(world.player.life,path,minutes())
		for u in world.city.units:
			if u.has_method("record_photo") and u.record_photo(evidence_pose): break
		screen.fresh()
	else:
		note = "照片没存上，看看磁盘还有没有地方"
		_say()
