extends SceneTree
## 给能开的载具拍一组固定机位的截图，存在 .godot/载具截图/，用来比对改动前后的内外饰。
## 不能加 --headless：& Godot_console.exe --path . --audio-driver Dummy --script res://工具/载具截图.gd
## 只拍某几辆：-- 皮卡 破晓
const CARS := [
	# 名字, 节点路径（市区的车写 市区/…，共享车按名字找）
	["皮卡", "旷野/东院外皮卡"], ["跑车", "旷野/东院外跑车"], ["流星", "旷野/东院外流星"],
	["逐日", "旷野/东院外逐日"], ["破晓", "旷野/东院外破晓"], ["三轮车", "东院/大门/三轮车"],
	["天隼", ""], ["共享单车", "共享单车"], ["共享电动车", "共享电动车"], ["公交", "市区/生活公交"],
]
var out := "res://.godot/载具截图/"
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var only := OS.get_cmdline_user_args()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var world: Travel = current_scene.get_node("界面").travel
	var day := world.day_night
	day.running = false
	day.set_season(1)
	day.preview = 2
	current_scene.get_node("界面").hide()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,800)
	world.player.flying = true
	cam.fov = 60
	cam.near = 0.03
	current_scene.add_child(cam)
	for c in CARS:
		if only.size() and not c[0] in only: continue
		var v: DriveVehicle = await _find(world, c[1])
		if v == null:
			print("找不到 ", c[0])
			continue
		world.player.global_position = v.global_position + Vector3(0, 60, 0)
		var size: Vector3 = (v.get_node("形状").shape as BoxShape3D).size
		var l := size.x / 2 + 1.2
		var mid := v.global_transform * Vector3(0, size.y * 0.45, 0)
		var eye: Vector3 = v.get_node("车架/眼睛").global_position
		var far := 1.7 if v is SkyFalcon else 1.0
		var shots := [
			["前", v.global_transform * (Vector3(l, 1.3, -l * 0.8) * far), mid, 11.0, false],
			["后", v.global_transform * (Vector3(-l, 1.5, l * 0.75) * far), mid, 16.0, false],
			["俯", v.global_transform * (Vector3(0.2, 2.4, -1.4) * far + Vector3(0, size.y * 0.5, 0)), v.global_transform * Vector3(0.3, size.y * 0.4, 0), 11.0, false],
			["座", eye, v.global_transform * Vector3(4, 0.2, 0) - v.global_transform.origin + eye, 11.0, false],
			["夜座", eye, v.global_transform * Vector3(4, 0.2, 0) - v.global_transform.origin + eye, 22.0, true],
			["夜前", v.global_transform * (Vector3(l, 1.1, -l * 0.7) * far), mid, 22.0, true],
		]
		for s in shots:
			day.hour = s[3]
			v.lamp = s[4]
			cam.global_position = s[1]
			cam.look_at(s[2])
			cam.make_current()
			for i in 30: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + c[0] + "_" + s[0] + ".png")
		v.lamp = false
		print("拍好 ", c[0])
	quit()

func _find(world: Travel, path: String) -> DriveVehicle:
	if path == "":
		for n in current_scene.find_children("*", "CharacterBody3D", true, false):
			if n is SkyFalcon: return n
		return null
	if path.begins_with("市区") or path.begins_with("共享"):
		world.arrange(true)
		for i in 3: await physics_frame
	var v := current_scene.get_node_or_null(path) as DriveVehicle
	if v == null:
		var list := current_scene.find_children(path, "", true, false)
		if list.size(): v = list.front() as DriveVehicle
	if v and (path.begins_with("市区") or path.begins_with("共享")):
		world.city.follow(v.global_position)
		for i in 3: await physics_frame
	return v
