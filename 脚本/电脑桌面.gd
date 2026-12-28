extends Node2D
## 只在上机时创建。桌面绘制到机身上的屏幕，点击按镜头射线换算。
const FONT := preload("res://资源/字体.tres")
const Climate := preload("res://脚本/日历天气.gd")
const WEATHER := ["春晴","春雨","晴热","雷雨","雨后","秋晴","降雪","冬晴"]
const INK := Color("172e47")
const TEAL := Color("147d80")
const SIZE := Vector2(960,540)
var panel: MeshInstance3D
var camera: Camera3D
var hud: CanvasLayer
var day: Node
var leave: Callable
var desk: Node
var data: Dictionary
var app := ""
var buttons := {}
var hover := ""
var minute := -1
var deadline := -1
var boot := .65
var lights := 0
var moves := 0
var result := "0"
var first := 0.0
var op := ""
var fresh := true

static func surface(parent: Node3D, at: Vector3, width: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width,width*9/16)
	m.mesh = q
	parent.add_child(m)
	m.position = at
	m.hide()
	return m

func mount(surface: MeshInstance3D, ui: CanvasLayer, finish: Callable, home: Node = null, minutes := 0) -> void:
	panel = surface
	hud = ui
	day = ui.day_night
	leave = finish
	desk = home
	if desk:
		data = desk.s()
		if not data.get("pc_note","") is String: data.erase("pc_note")
	minute = _now()
	if minutes: deadline = minute + minutes
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	panel.add_child(vp)
	vp.add_child(self)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = vp.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	panel.material_override = mat
	panel.show()
	camera = Camera3D.new()
	camera.near = .012
	camera.fov = 46
	panel.add_child(camera)
	var aspect := panel.get_viewport().get_visible_rect().size.aspect()
	camera.position.z = panel.mesh.size.y * maxf(1.22, 2.05 / aspect) / (2 * tan(deg_to_rad(23)))
	camera.make_current()
	hud.get_viewport().set_meta("using_pc",true)
	hud.computer = self
	hud.aim(true)
	_new_game()
	_refresh()

func close() -> void:
	if not leave.is_valid(): return
	var callback := leave
	leave = Callable()
	hud.get_viewport().remove_meta("using_pc")
	hud.computer = null
	camera.clear_current(false)
	hud.player.cam.make_current()
	camera.queue_free()
	panel.material_override = null
	panel.hide()
	get_viewport().queue_free()
	hud.aim()
	callback.call()

func _now() -> int:
	return int(day.date) * 1440 + floori(day.hour * 60)

func _process(dt: float) -> void:
	if not leave.is_valid(): return
	if boot > 0:
		boot -= dt
		if boot <= 0: _refresh()
	if minute != _now():
		minute = _now()
		if deadline >= 0 and minute >= deadline:
			close()
			hud.say("上机时间到了，已下机",3)
			return
		_refresh()

func _refresh() -> void:
	queue_redraw()
	if is_inside_tree(): get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE

func _hit(pos: Vector2) -> String:
	var ray := camera.project_ray_normal(pos)
	var local := panel.to_local(camera.global_position + ray * camera.position.z / ray.dot(-camera.global_basis.z))
	var at: Vector2 = (Vector2(local.x,-local.y) / panel.mesh.size + Vector2(.5,.5)) * SIZE
	for rect: Rect2 in buttons:
		if rect.has_point(at): return buttons[rect]
	return ""

func handle(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		var code: int = e.physical_keycode if e.physical_keycode else e.keycode
		if code == KEY_ESCAPE or (code == KEY_E and app != "便签"):
			close()
			return
		if boot > 0: return
		if app == "便签":
			var note: String = data.get("pc_note","")
			if code == KEY_BACKSPACE: note = note.left(maxi(0,note.length()-1))
			elif code == KEY_ENTER: note += "\n"
			elif e.unicode >= 32: note += String.chr(e.unicode)
			data.pc_note = note.left(300)
		elif app == "计算器":
			if code in [KEY_ENTER,KEY_KP_ENTER]: _calc("=")
			elif code == KEY_BACKSPACE: _calc("C")
			elif e.unicode and String.chr(e.unicode) in "0123456789.+-*/=": _calc(String.chr(e.unicode))
		elif app == "查分" and code in [KEY_SPACE,KEY_1] and not e.echo: desk._reveal()
		_refresh()
	elif e is InputEventMouseMotion:
		var target := _hit(e.position)
		if hover != target:
			hover = target
			_refresh()
	elif (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventScreenTouch) and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		var action := _hit(e.position)
		if action != "": _click(action)

func _click(action: String) -> void:
	Foley.play(panel,Foley.KEYS,-16)
	match action:
		"关机": close(); return
		"桌面": app = ""
		"下一科": desk._reveal()
		"查分": app = action
		"清空": data.pc_note = ""
		"新局": _new_game()
		"天气","便签","计算器","点灯": app = action
		_:
			if app == "计算器": _calc(action)
			elif app == "点灯" and lights != 65535:
				_toggle(int(action))
				moves += 1
	hover = ""
	_refresh()

func _toggle(i: int) -> void:
	for j in [i,i-4,i+4,i-1,i+1]:
		if j >= 0 and j < 16 and (absi(j-i) != 1 or j/4 == i/4): lights ^= 1 << j

func _new_game() -> void:
	moves = 0
	lights = 65535
	var seed_board := randi_range(1,65535)
	for i in 16:
		if seed_board & (1 << i): _toggle(i)
	if lights == 65535: _toggle(5)

func _calc(k: String) -> void:
	if k == "C":
		result = "0"
		fresh = true
		op = ""
	elif k in ["+","-","*","/","="]:
		var n := result.to_float()
		if not fresh and op != "":
			match op:
				"+": n = first + n
				"-": n = first - n
				"*": n = first * n
				"/":
					if n == 0:
						_calc("C")
						result = "不能除以零"
						return
					n = first / n
			result = str(n).left(17)
		first = n
		op = "" if k == "=" else k
		fresh = true
	else:
		if fresh: result = "0"
		fresh = false
		if k == "." and "." in result: return
		if result == "0" and k != ".": result = ""
		if result.length() < 13: result += k

func _text(x: float,y: float,s: String,sz := 24,c := Color.WHITE) -> void:
	draw_string(FONT,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func _tile(r: Rect2,c: Color,radius := 12) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = c
	box.set_corner_radius_all(radius)
	draw_style_box(box,r)

func _button(x: float,y: float,w: float,h: float,id: String,c: Color,label := "") -> void:
	var rect := Rect2(x,y,w,h)
	buttons[rect] = id
	_tile(rect,c.lightened(.17) if hover == id else c)
	var s := id if label == "" else label
	draw_string(FONT,Vector2(x,y+h*.5+8),s,HORIZONTAL_ALIGNMENT_CENTER,w,23,Color.WHITE)

func _icon(center: Vector2,i: int) -> void:
	var white := Color.WHITE
	match i:
		0:
			draw_circle(center,13,Color("ffe386"))
			for n in 8:
				var dir := Vector2.RIGHT.rotated(n*PI/4)
				draw_line(center+dir*18,center+dir*25,white,4,true)
		1,4:
			_tile(Rect2(center-Vector2(19,23),Vector2(38,46)),white,5)
			for n in 3:
				var start := center+Vector2(-12,n*10-10)
				draw_line(start,start+Vector2(16 if n==2 else 24,0),INK,3)
		2:
			_tile(Rect2(center-Vector2(20,24),Vector2(40,48)),white,5)
			draw_rect(Rect2(center-Vector2(15,18),Vector2(30,11)),INK)
			for n in 6: draw_circle(center+Vector2(n%3*11-11,n/3*11+2),3,INK)
		3:
			for n in 9:
				draw_circle(center+Vector2(n%3*17-17,n/3*17-17),6,Color("ffde79") if n%2 else white)

func _draw() -> void:
	buttons.clear()
	draw_rect(Rect2(Vector2.ZERO,SIZE),INK)
	if boot > 0:
		_text(386,265,"星河系统",42)
		_tile(Rect2(388,303,172,5),Color("64dfd0"))
		return
	for y in 90:
		draw_rect(Rect2(0,y*6,960,6),Color("184379").lerp(Color("ffbd93"),y/78.0))
	draw_circle(Vector2(708,232),69,Color("ffeac1"))
	for j in 4:
		var line := PackedVector2Array([Vector2(0,540)])
		for x in range(0,961,6):
			line.append(Vector2(x,256+j*54+42*sin(.008*x+j*1.7)+10*sin(x*.039+j)+5*cos(x*.074)))
		line.append(Vector2(960,540))
		draw_colored_polygon(line,Color(["766991","405d85","24486c","133452"][j]))
	var d := Time.get_date_dict_from_unix_time(day.date*86400)
	var clock := "%02d:%02d" % [posmod(minute,1440)/60,posmod(minute,60)]
	_text(34,44,"星河   /   "+("个人电脑" if desk else "网吧    剩余 %d 分钟" % (deadline-minute)),22)
	_text(694,44,"%d 月 %d 日     %s" % [d.month,d.day,clock],22)
	if app == "":
		_text(55,161,clock,73)
		_text(60,210,"枕川    "+WEATHER[day.weather_mode],26)
		var apps := ["天气","便签","计算器","点灯"]
		if desk and desk.screen.text != "" and desk.busy == "查分": apps.append("查分")
		for i in apps.size():
			var x := 48+i*139
			_button(x,310,92,86,apps[i],Color(["357ba8","cc8845","4f5cb1","118785","b86177"][i])," ")
			_icon(Vector2(x+46,353),i)
			_text(x+46-apps[i].length()*11,430,apps[i],22)
	else:
		_tile(Rect2(112,65,736,395),Color("f1f6fa"),18)
		_text(143,108,app,26,INK)
		_button(727,77,99,42,"桌面",INK)
		_draw_app()
	_text(32,513,"Esc  起身" + ("    ·    公共机下机清空便签" if not desk else "    ·    便签随人生存档"),20)
	_button(813,476,113,48,"关机",Color("ad4652"))

func _draw_app() -> void:
	match app:
		"天气":
			_text(158,195,"枕川    "+WEATHER[day.weather_mode],40,INK)
			_text(159,250,"明天的天气预报",23,TEAL)
			for i in 4:
				var h := 6+4*i
				_text(160+165*i,323,"%02d:00" % h,26,INK)
				_text(160+165*i,379,WEATHER[Climate.forecast(day.date+1,h)],30,TEAL)
		"便签":
			_button(608,77,100,42,"清空",TEAL)
			var lines := [""]
			for c in str(data.get("pc_note",""))+"|":
				if c == "\n" or FONT.get_string_size(lines.back()+c,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x > 652: lines.append("")
				if c != "\n": lines[-1] += c
			for i in mini(9,lines.size()): _text(148,158+i*32,lines[maxi(0,lines.size()-9)+i],22,INK)
			_text(148,441,"直接键入文字    /    %d 字，共 300 字" % str(data.get("pc_note","")).length(),18,TEAL)
		"计算器":
			_text(225,160,result+"   "+op,30,INK)
			for i in 16:
				_button(218+i%4*134,174+i/4*55,124,48,"789/456*123-0.=+"[i],TEAL if i%4==3 or i==14 else INK)
			_button(218,395,526,46,"C",Color("657a92"),"清除   C")
		"点灯":
			for i in 16:
				_button(157+i%4*77,131+i/4*77,70,70,str(i),Color("eda638") if lights & (1<<i) else INK," ")
			_text(505,183,"全部点亮！" if lights == 65535 else "把所有灯点亮",32,INK)
			_text(505,239,"点击会切换这盏灯",23,TEAL)
			_text(505,275,"和上下左右的灯",23,TEAL)
			_text(505,330,"已走 %d 步" % moves,24,INK)
			_button(505,366,160,53,"新局",TEAL)
		"查分":
			var y := 150
			for line in desk.screen.text.split("\n",false):
				_text(170,y,line,24,INK)
				y += 43
			if not data.zk_seen: _button(516,306,268,64,"下一科",TEAL,"空格  /  查下一科")
