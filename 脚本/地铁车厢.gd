extends Node3D
## 入口和乘车视角共用的构件。车内以车厢为参考系，让站台和隧道按行驶距离后退。
const Rail := preload("res://脚本/地铁线路.gd")
const INK := "142c43"
const BLUE := "12689e"
const SILVER := "a9bdc6"
var materials := {}
var lit := true  # 在街上；乘车视角和站厅里是 false
var camera: Camera3D
var carriage: Node3D
var skyline: Node3D
var motor: AudioStreamPlayer
var doors := []
var screens := []
var platform: Node3D
var tunnel: Node3D
var board: Label3D
var display: Label3D
var chime: AudioStreamPlayer

func box(parent: Node3D, p: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = finish(tint)
	part.mesh = mesh
	part.position = p
	part.visibility_range_end = 185
	# 街上的东西受光、投影子；小零件不投，省阴影
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lit and maxf(size.x,maxf(size.y,size.z)) > 0.4 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

## 街上的地铁口、站牌、单车、大巴用受光的细节材质；乘车视角和地下站厅没有真的灯，保留不受光的平涂
func finish(tint: String) -> Material:
	if lit:
		var kind := DetailMat.guess(tint)
		if tint in ["214459","1c364333"]: kind = DetailMat.GLASS
		if tint in ["31edbb","32e7bb","7bfbce","fffbe8","fffdeb","fffada"]:
			return DetailMat.paint(tint,DetailMat.PAINT,true,1.0)  # 灯条、灯箱自己亮
		return DetailMat.paint(tint,kind,true)
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.disable_fog = true
		materials[tint] = mat
	return materials[tint]

func sign_text(parent: Node3D, p: Vector3, title: String, scale_px: float, reverse := false) -> Label3D:
	var label := Label3D.new()
	label.position = p
	label.text = title
	label.font_size = 64
	label.pixel_size = scale_px
	label.outline_size = 0
	label.double_sided = false
	if reverse: label.rotation.y = PI
	label.visibility_range_end = 110
	parent.add_child(label)
	return label

func entrance(gate: StaticBody3D, title: String, letter := "A") -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(5,3.3,5)
	gate.add_child(shape)
	shape.position.y = 1.65
	if title == Rail.HUB:
		# 参考 UrbanRail 2020 年 H2 口实拍，保留游戏里的双线标志。
		for i in range(-6,7):
			var x := i*0.45
			var strip := box(gate,Vector3(x,3.95-0.075*x*x,0.25),Vector3(0.49,0.22,6.1),"e6e4df")
			strip.rotation.z = atan(-0.15*x)
		for side in [-1,1]:
			for z in [2.6,4.4]:
				box(gate,Vector3(side*2.42,0.5,z),Vector3(0.07,1,0.07),SILVER)
			for y in [0.45,0.95]:
				box(gate,Vector3(side*2.42,y,3.5),Vector3(0.07,0.07,1.9),SILVER)
	else:
		box(gate,Vector3(0,3.3,0),Vector3(5.6,0.18,5.6),SILVER)
	box(gate,Vector3(0,1.45,-2.4),Vector3(5,2.9,0.15),"132434")
	box(gate,Vector3(0,0.09,0),Vector3(5,0.18,5),"77858b")
	for side in [-1,1]:
		box(gate,Vector3(2.39*side,1.5,0),Vector3(0.16,3,5),"426477")
		for z in [-2.4,0,2.4]:
			box(gate,Vector3(side*2.4,1.55,z),Vector3(0.24,3.1,0.21),SILVER)
		box(gate,Vector3(0,2.91,side*2.53),Vector3(5.4,0.72,0.16),INK)
		sign_text(gate,Vector3(0,2.95,side*2.62),letter+"   "+title,0.006,side<0)
		for n in 2:
			if title in Rail.LINES[n]:
				box(gate,Vector3(0,2.58+n*0.08,side*2.62),Vector3(5.4,0.077,0.02),Rail.COLORS[n].to_html(false))
	for x in [-1.55,0,1.55]:
		box(gate,Vector3(x,0.64,1.7),Vector3(0.3,1.12,1.3),SILVER)
		box(gate,Vector3(x,1.21,1.7),Vector3(0.32,0.07,1.32),"31edbb")
	box(gate,Vector3(0,1.87,0),Vector3(4,0.54,0.03),BLUE)
	sign_text(gate,Vector3(0,1.87,0.02),"↓  进站    ENTRANCE",0.004)

func build() -> void:
	lit = false
	position.y = -1200
	camera = Camera3D.new()
	add_child(camera)
	camera.far = 100
	camera.fov = 76
	camera.current = true
	platform = Node3D.new()
	add_child(platform)
	tunnel = Node3D.new()
	add_child(tunnel)
	chime = AudioStreamPlayer.new()
	chime.bus = "Metro"
	add_child(chime)
	carriage = Node3D.new()
	add_child(carriage)
	for i in [-2,-1,1,2,3]:
		var x: float = i*21.1
		box(carriage,Vector3(x,1.12,0),Vector3(20.98,2.85,2.8),"d8e0e3")
		box(carriage,Vector3(x,1.46,-1.42),Vector3(20.6,0.95,0.04),INK)
		box(carriage,Vector3(x,2.28,-1.414),Vector3(20.93,0.13,0.036),BLUE)
		box(carriage,Vector3(x,0.35,-1.414),Vector3(20.93,0.09,0.036),"1b9ead")
		for pillar in [-5,0,5]:
			box(carriage,Vector3(x+pillar,1.46,-1.454),Vector3(.21,.97,.035),SILVER)
		for offset in [-7.5,-2.5,2.5,7.5]:
			box(carriage,Vector3(x+offset,1.05,-1.45),Vector3(1.55,2.1,0.04),BLUE)
			for side in [-1,1]:
				box(carriage,Vector3(x+offset+0.39*side,1.43,-1.49),Vector3(0.55,0.86,0.03),INK)
	box(carriage,Vector3(74,1.2,0),Vector3(0.4,2.65,2.7),INK)
	box(carriage,Vector3(0,0.5,-1.34),Vector3(20,0.06,0.24),BLUE)
	# 两侧纵向座椅、立柱、吊环与顶灯
	box(carriage,Vector3(0,-0.06,0),Vector3(21,0.12,2.85),"739990")
	box(carriage,Vector3(0,2.55,0),Vector3(21,0.16,2.86),"dbebeb")
	box(carriage,Vector3(0,2.45,0),Vector3(21,0.04,0.73),"9bd9f6")
	for s in [-1,1]:
		box(carriage,Vector3(s*10,1.24,0),Vector3(0.12,2.48,2.8),"bccdd2")
		box(carriage,Vector3(s*9.92,1,0),Vector3(0.1,2,1.1),INK)
		box(carriage,Vector3(0,2.42,s*0.82),Vector3(20,0.08,0.24),"fffdeb")
		box(carriage,Vector3(0,2.14,s*0.66),Vector3(20,0.038,0.038),"6f8794")
		box(carriage,Vector3(0,2.29,s*1.38),Vector3(20,0.38,0.09),"e7f1f3")
		for x in [-10,10]:
			box(carriage,Vector3(x,1.05,s*1.38),Vector3(1.55,2.1,0.06),"cedde2")
			box(carriage,Vector3(x,1.48,s*1.36),Vector3(1.48,1,0.09),"244050")
		for x in [-7.5,-2.5,2.5,7.5]:
			box(carriage,Vector3(x,0.43,s*1.38),Vector3(3.5,0.86,0.1),"d2e2e6")
			box(carriage,Vector3(x,2.04,s*1.38),Vector3(3.5,0.24,0.1),"d2e2e6")
			box(carriage,Vector3(x,1.39,s*1.38),Vector3(3.5,1.06,0.04),"1c364333").mesh.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			for i in 6:
				var u: float = x+(i-2.5)*0.53
				box(carriage,Vector3(u,0.43,s*1.08),Vector3(0.51,0.11,0.49),"287db0")
				box(carriage,Vector3(u,0.7,s*1.29),Vector3(0.51,0.5,0.075),"439bc5")
				box(carriage,Vector3(u,2.02,s*0.66),Vector3(0.035,0.23,0.03),"98534c")
				for dy in [-0.08,0.08]:
					box(carriage,Vector3(u,1.84+dy,s*0.66),Vector3(0.16,0.035,0.04),"db4238")
				box(carriage,Vector3(u-0.07,1.84,s*0.66),Vector3(0.035,0.17,0.04),"db4238")
			for edge in [-1,1]:
				box(carriage,Vector3(x+1.62*edge,1.1,s*0.66),Vector3(0.04,2.2,0.04),SILVER)
		for x in range(-5,6,5):
			for side in [-1,1]:
				var door := Node3D.new()
				carriage.add_child(door)
				door.position = Vector3(x+0.397*side,0,s*1.41)
				box(door,Vector3(0,0.48,0),Vector3(0.78,0.96,0.06),BLUE)
				box(door,Vector3(0,2,0),Vector3(0.78,0.2,0.06),BLUE)
				for e in [-1,1]:
					box(door,Vector3(0.34*e,1.43,0),Vector3(0.1,0.97,0.06),BLUE)
				if s<0: doors.append([door,door.position.x,side])
	box(carriage,Vector3(0,2.26,-1.3),Vector3(3.5,0.29,0.05),"102434")
	display = sign_text(carriage,Vector3(0,2.26,-1.26),"",0.0025)
	# 岛式站台
	box(platform,Vector3(0,-0.12,-5.7),Vector3(120,0.24,8),"adbcbf")
	box(platform,Vector3(0,3.7,-5.7),Vector3(120,0.18,8),"bacfd6")
	box(platform,Vector3(0,1.8,-9.6),Vector3(120,3.6,0.2),"718c97")
	box(platform,Vector3(0,0.01,-2.2),Vector3(120,0.02,0.24),"f9c750")
	for i in range(-55,56,5):
		box(platform,Vector3(i,3.54,-5),Vector3(0.28,0.1,7),"fffce0")
		box(platform,Vector3(i+2.5,1.8,-7),Vector3(0.8,3.6,0.8),"e8ebde")
		box(platform,Vector3(i+2.5,2.9,-7),Vector3(0.86,0.42,0.86),BLUE)
		box(platform,Vector3(i+2.5,1.39,-1.71),Vector3(0.12,2.78,0.12),INK)
		for side in [-1,1]:
			var screen := Node3D.new()
			platform.add_child(screen)
			screen.position = Vector3(i+0.4*side,0,-1.73)
			box(screen,Vector3(-side*0.38,1.15,0),Vector3(0.045,2.3,0.05),INK)
			box(screen,Vector3(0,1,0),Vector3(0.79,0.08,0.05),"e7b951")
			screens.append([screen,screen.position.x,side])
	box(platform,Vector3(0,2.66,-1.74),Vector3(120,0.75,0.12),INK)
	box(platform,Vector3(5,1.7,-6.85),Vector3(4,0.86,0.11),INK)
	board = sign_text(platform,Vector3(5,1.7,-6.77),"",0.0065)
	sign_text(platform,Vector3(0,2.57,-1.82),"先下后上    请勿倚靠站台门",0.0028,true)
	for s in [-1,1]:
		box(tunnel,Vector3(0,1.2,10*s),Vector3(200,10,0.2),"091421")
		for x in range(-88,89,8):
			box(tunnel,Vector3(x,1.6,9.8*s),Vector3(1.6,0.13,0.12),"bfdde0")
			box(tunnel,Vector3(x,1.6,9.9*s),Vector3(0.32,6,0.12),"203342")

	box(tunnel,Vector3(0,4,0),Vector3(200,0.2,22),"233441")
	box(tunnel,Vector3(0,-1,0),Vector3(200,0.2,22),"1a2533")
	skyline = Node3D.new()
	add_child(skyline)
	skyline.hide()
	for side in [-1,1]:
		box(skyline,Vector3(0,-3,side*5),Vector3(230,7,0.26),"68747c")
		for i in range(-9,10):
			var h := 4.0+posmod(i*7,5)*1.5
			box(skyline,Vector3(i*11,-6+h*0.5,side*26),Vector3(8,h,5),"7c8e9b")
			box(skyline,Vector3(i*11,0.4,side*6),Vector3(0.16,5,0.2),"42586b")
			for j in 3:
				box(skyline,Vector3(i*11,-7+h-j,side*23.4),Vector3(7,0.4,0.1),"394759")
	build_motor()

func build_motor() -> void:
	motor = AudioStreamPlayer.new()
	motor.bus = "Metro"
	add_child(motor)
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 44100
	var data := PackedByteArray()
	data.resize(wav.loop_end*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 617
	var noise := 0.0
	for i in wav.loop_end:
		var t := i/22050.0
		noise = 0.94*noise + rng.randf_range(-0.16,0.16)
		var v := noise+0.21*sin(TAU*64*t)+0.08*sin(TAU*181*t)
		data.encode_s16(i*2,roundi(v*7700))
	wav.data = data
	motor.stream = wav
	motor.volume_db = -55
	motor.play()

func open_doors(fraction: float) -> void:
	for d in doors: d[0].position.x = d[1]+d[2]*0.76*fraction
	for d in screens: d[0].position.x = d[1]+d[2]*0.76*fraction

func ding() -> void:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(22050*2)
	for i in 22050:
		var t := i/22050.0
		var v := sin(TAU*880*t)*exp(-6*t)
		if t>0.25: v += sin(TAU*659.25*(t-0.25))*exp(-5*(t-0.25))
		data.encode_s16(i*2,roundi(4200*v))
	wav.data = data
	chime.stream = wav
	chime.play()
