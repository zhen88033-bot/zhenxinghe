extends Node
## 仅在元安末路的独立包中自动加载。宿主断开时随之退出。
var socket := StreamPeerTCP.new()
var channel := PacketPeerStream.new()
var token := ""
var connected := false
var ready_for_frame := false
var last_frame := 0
var suspended := false
var previous_pause := false
var fingers := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size()!=3 or args[0]!="--mobile-ui":
		get_tree().quit()
		return
	get_window().unfocusable = true
	get_window().position = Vector2i(-24000,-24000)
	token = args[2]
	channel.stream_peer = socket
	channel.output_buffer_max_size = 4194304
	socket.connect_to_host("127.0.0.1",int(args[1]))
	RenderingServer.frame_post_draw.connect(_frame)

func _process(_delta: float) -> void:
	socket.poll()
	if socket.get_status()==StreamPeerTCP.STATUS_CONNECTING: return
	if socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
		get_tree().quit()
		return
	if not connected:
		socket.set_no_delay(true)
		channel.put_packet(token.to_utf8_buffer())
		connected = true
	while channel.get_available_packet_count():
		var cmd = channel.get_var(false)
		if not cmd is Array or cmd.is_empty(): continue
		match cmd[0]:
			"frame": ready_for_frame = true
			"stop": get_tree().quit()
			"sleep":
				if suspended: continue
				for id in fingers.keys(): _touch(id,fingers[id],"up")
				previous_pause = get_tree().paused
				get_tree().paused = true
				suspended = true
				AudioServer.set_bus_mute(0,true)
				RenderingServer.render_loop_enabled = false
			"wake":
				if not suspended: continue
				suspended = false
				get_tree().paused = previous_pause
				AudioServer.set_bus_mute(0,false)
				RenderingServer.render_loop_enabled = true
			"touch": _touch(cmd[1],cmd[2],cmd[3])
			"key":
				var key := InputEventKey.new()
				key.physical_keycode = cmd[1]
				key.keycode = cmd[1]
				key.pressed = cmd[2]
				key.unicode = cmd[3]
				Input.parse_input_event(key)

func _touch(id: int, point: Vector2, action: String) -> void:
	var event
	if action=="move":
		if not fingers.has(id): return
		event = InputEventScreenDrag.new()
		event.relative = point-fingers[id]
	else:
		event = InputEventScreenTouch.new()
		event.pressed = action=="down"
	event.index = id
	event.position = point
	if action=="up": fingers.erase(id)
	else: fingers[id] = point
	Input.parse_input_event(event)

func _frame() -> void:
	if not ready_for_frame or suspended or Time.get_ticks_msec()-last_frame<30: return
	last_frame = Time.get_ticks_msec()
	ready_for_frame = false
	var frame := get_window().get_texture().get_image()
	if channel.put_packet(frame.save_jpg_to_buffer(0.90))!=OK: get_tree().quit()
