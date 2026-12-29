extends Control
## 横握手机。独立运行原版场景树，避免切场景、暂停和存档影响枕星河。
const SIZE := Vector2(1280,720)
const ICON := preload("res://资源/元安末路.png")
var server := TCPServer.new()
var socket: StreamPeerTCP
var channel := PacketPeerStream.new()
var token := ""
var authenticated := false
var pid := -1
var deadline := 0
var frame: ImageTexture
var status := ""
var active := false
var fingers := {}
var keys := {}
var area := Rect2()
var home := Rect2()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	hide()

func open() -> void:
	show()
	queue_redraw()
	if pid>0: return
	var path := ProjectSettings.globalize_path("res://导出/元安末路.zip") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("元安末路.zip")
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless":
		status = "请在 Windows 窗口模式下游玩"
		return
	if not FileAccess.file_exists(path):
		status = "未安装元安末路游戏包"
		return
	if server.listen(0,"127.0.0.1")!=OK:
		status = "无法连接手机屏幕"
		return
	token = Crypto.new().generate_random_bytes(24).hex_encode()
	channel.input_buffer_max_size = 4194304
	var args := ["--windowed","--position","-24000,-24000","--main-pack",path]
	if OS.get_environment("DREAM_TEST")=="1": args.append_array(["--audio-driver","Dummy"])
	args.append_array(["--","--mobile-ui",str(server.get_local_port()),token])
	pid = OS.create_process(OS.get_executable_path(),args)
	deadline = Time.get_ticks_msec()+45000
	status = "正在启动元安末路…"
	if pid<0: _end("启动失败，请重新打开")

func _end(message: String) -> void:
	if authenticated: channel.put_var(["stop"])
	if socket: socket.disconnect_from_host()
	channel.stream_peer = null
	socket = null
	server.stop()
	pid = -1
	authenticated = false
	active = false
	frame = null
	keys.clear()
	fingers.clear()
	status = message
	queue_redraw()

func _exit_tree() -> void:
	_end("")

func _process(_dt: float) -> void:
	if pid<0: return
	if not authenticated and (Time.get_ticks_msec()>deadline or not OS.is_process_running(pid)):
		_end("启动失败，请重新打开")
		return
	if not socket and server.is_connection_available():
		socket = server.take_connection()
		socket.set_no_delay(true)
		channel.stream_peer = socket
	if not socket: return
	socket.poll()
	if socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
		_end("游戏已退出")
		return
	if not authenticated:
		if not channel.get_available_packet_count(): return
		if channel.get_packet().get_string_from_utf8()!=token:
			socket.disconnect_from_host()
			socket = null
			return
		server.stop()
		authenticated = true
		active = true
		channel.put_var(["frame"])
	var playing := visible and not get_tree().paused
	if playing!=active:
		active = playing
		if not active:
			for code in keys: channel.put_var(["key",code,false,0])
			keys.clear()
			fingers.clear()
		channel.put_var(["wake" if active else "sleep"])
	if channel.get_available_packet_count():
		var image := Image.new()
		if image.load_jpg_from_buffer(channel.get_packet())==OK:
			if frame: frame.update(image)
			else:
				frame = ImageTexture.create_from_image(image)
				status = ""
			queue_redraw()
		channel.put_var(["frame"])

func send(e: InputEvent) -> bool:
	if e is InputEventKey:
		if e.physical_keycode in [KEY_ESCAPE,KEY_Y,KEY_W,KEY_A,KEY_S,KEY_D]: return false
		if active and not e.echo and e.physical_keycode!=KEY_F11:
			var code: int = {KEY_LEFT:KEY_A,KEY_RIGHT:KEY_D,KEY_UP:KEY_SPACE,KEY_F:KEY_W,KEY_BACKSPACE:KEY_ESCAPE}.get(e.physical_keycode,e.physical_keycode)
			if e.pressed: keys[code] = true
			else: keys.erase(code)
			channel.put_var(["key",code,e.pressed,e.unicode])
		return true
	if not (e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag): return false
	if e.device==InputEvent.DEVICE_ID_EMULATION: return true
	var id: int = 0 if e is InputEventMouse else e.index+1
	var action := "move"
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT: return true
		action = "down" if e.pressed else "up"
	if action=="down" and home.has_point(e.position):
		get_parent().back()
		return true
	if not active or not frame or area.size.x<=0: return true
	if action=="down" and area.has_point(e.position): fingers[id] = true
	if not fingers.has(id): return true
	if action=="up": fingers.erase(id)
	channel.put_var(["touch",id,(e.position-area.position)/area.size*SIZE,action])
	return true

func _draw() -> void:
	area.size = SIZE*minf((size.x-160)/SIZE.x,(size.y-192)/SIZE.y)
	area.position = (size-area.size)*0.5-Vector2(0,18)
	home = Rect2(area.end.x+4,area.get_center().y-100,48,200)
	var shell := StyleBoxFlat.new()
	shell.bg_color = Color("0b1019")
	shell.set_corner_radius_all(46)
	shell.set_border_width_all(4)
	shell.border_color = Color("6e7886")
	shell.shadow_size = 28
	shell.shadow_color = Color(0,0,0,0.55)
	draw_style_box(shell,area.grow_individual(52,21,52,21))
	draw_circle(Vector2(area.position.x-26,area.get_center().y),9,Color("273444"))
	draw_line(home.get_center()-Vector2(0,64),home.get_center()+Vector2(0,64),Color.WHITE,6,true)
	if frame:
		draw_texture_rect(frame,area,false)
	else:
		draw_texture_rect(ICON,Rect2(size/2-Vector2(56,96),Vector2(112,112)),false)
		draw_string(ThemeDB.fallback_font,Vector2(0,size.y/2+72),status,HORIZONTAL_ALIGNMENT_CENTER,size.x,26)
