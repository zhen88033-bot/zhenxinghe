extends SceneTree
# 烘焙远处的大星河（需要显卡，不能加 --headless）：
#   Godot --path . --script res://工具/bake_sky.gd
const SIZE := 1536

func _initialize() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.use_hdr_2d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r := ColorRect.new()
	r.size = Vector2(SIZE, SIZE)
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/星河烘焙.gdshader")
	r.material = m
	vp.add_child(r)
	root.add_child(vp)
	var out: Array[Image] = []
	for i in 6:
		m.set_shader_parameter("face", i)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBAH)
		im.convert(Image.FORMAT_RGBE9995)
		im.generate_mipmaps()
		out.append(im)
		print("面 ", i, " 中心亮度 ", im.get_pixel(SIZE / 2, SIZE / 2))
	var c := Cubemap.new()
	print("create ", c.create_from_images(out), " save ", ResourceSaver.save(c, "res://资源/星河.res", ResourceSaver.FLAG_COMPRESS))
	quit()
