extends SceneTree

class Preview extends CanvasLayer:
	var computer: Node2D
	var day_night := DayNight.new()
	func aim(_menu: bool) -> void: pass

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var life := preload("res://脚本/人生.gd").new()
	life.player = Player.new()
	var desk = life.home_scenes
	desk.setup(life)
	root.add_child(desk)
	desk.set_process(false)
	desk.show()
	desk.pad.hide()
	desk.pen.hide()
	for book in desk.done_books: book.hide()
	for i in range(2,5): desk.books[i].hide()
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-42,-28,0)
	light.shadow_enabled = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("586779")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .54
	var cam := Camera3D.new()
	cam.environment = env
	root.add_child(cam)
	cam.position = Vector3(.11,1.08,.41)
	cam.look_at(Vector3(0,.825,-.12))
	cam.fov = 41
	var ui := Preview.new()
	root.add_child(ui)
	ui.day_night.weather_mode = preload("res://脚本/日历天气.gd").forecast(ui.day_night.date,ui.day_night.hour)
	var pc := preload("res://脚本/电脑桌面.gd").new()
	pc.boot = 0
	pc.mount(desk.display,ui,desk.stand,desk)
	pc.camera.environment = env
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/desktop.png")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = pc.camera.unproject_position(desk.display.to_global(Vector3((372.0/960-.5)*.344,(.5-353.0/540)*.344*9/16,0)))
	pc.handle(mouse)
	assert(pc.app == "计算器")
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/calculator.png")
	pc._click("桌面")
	cam.make_current()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/after.png")
	ui.day_night.free()
	desk.free()
	life.home_scenes = null
	life.player.free()
	life.free()
	quit()
