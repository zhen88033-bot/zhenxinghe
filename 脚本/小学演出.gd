extends SubViewportContainer
## 在独立的 3D 小舞台上演出，主场景中的人、相机和碰撞保持原位。
const Actor := preload("res://脚本/旅人.gd")
const Models := preload("res://脚本/街景造型.gd")
var view := SubViewport.new()
var stage: Node3D
var cast: Array[Actor] = []
var prop: Node3D
var scene := ""
var t := 0.0
var in_book := false
var camera := Camera3D.new()
var materials := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 8
	view.own_world_3d = true
	view.size = Vector2i(704,180)
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.18
	camera.position = Vector3(1.2,2.38,6)
	camera.look_at(Vector3(0,.89,0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b1dced")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3e4")
	env.ambient_light_energy = .68
	camera.environment = env
	var sun := DirectionalLight3D.new()
	view.add_child(sun)
	sun.rotation_degrees = Vector3(-52,-34,0)
	sun.light_energy = .86
	sun.shadow_enabled = true
	hide()

func piece(parent: Node3D, at: Vector3, dimensions: Vector3, color: String, round_shape := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = SphereMesh.new() if round_shape else BoxMesh.new()
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		materials[color] = mat
	mesh.material_override = materials[color]
	parent.add_child(mesh)
	mesh.position = at
	mesh.scale = dimensions
	return mesh

func person(x: float, z: float, adult := false) -> Actor:
	var a := Actor.new()
	a.gear = false
	a.coat = Color("b65541" if adult else ("275495" if cast.size()%2 == 0 else "e6eaf0"))
	a.long_hair = cast.size()%2 == 1
	a.modern = not adult
	a.male = not a.long_hair
	if adult: a.grown("小学老师" if a.long_hair else "公务员",a.long_hair,cast.size()+3,30)
	a.trim = fposmod(cast.size()*.618,1.0)
	stage.add_child(a)
	a.scale = Vector3.ONE*(1.0 if adult else .78)
	a.position = Vector3(x,0,z)
	cast.append(a)
	return a

func signboard(words: String, x: float, y: float, z: float) -> void:
	piece(stage,Vector3(x,y,z),Vector3(1.82,.4,.08),"245568")
	var text := Label3D.new()
	text.font = preload("res://资源/字体.tres")
	text.font_size = 52
	text.pixel_size = .0045
	text.outline_size = 0
	text.text = words
	stage.add_child(text)
	text.position = Vector3(x,y,z+.05)

func background(outside: bool) -> void:
	piece(stage,Vector3(0,-.07,0),Vector3(15,.14,8),"7faa80" if outside else "cd9c6c")
	piece(stage,Vector3(0,1.5,-1.7),Vector3(14,3,.12),"f3d4ac" if outside else "f4e5cd")
	for x in range(-5,6,2):
		piece(stage,Vector3(x,1.34,-1.59),Vector3(1.5,1.48,.08),"94c7da")
		for offset in [-.76,0,.76]:
			piece(stage,Vector3(x+offset,1.34,-1.51),Vector3(.06,1.56,.08),"fff0d4")
		piece(stage,Vector3(x,1.58,-1.5),Vector3(1.58,.06,.08),"fff0d4")
		if outside and x != 3:
			piece(stage,Vector3(x,.49,-1.16),Vector3(.13,.98,.12),"93583c")
			piece(stage,Vector3(x,1.23,-1.16),Vector3(.91,1.18,.91),"538961",true)
	if outside:
		piece(stage,Vector3(0,.006,.1),Vector3(13,.012,2),"c77254")
		for z in [-.77,.93]: piece(stage,Vector3(0,.017,z),Vector3(13,.01,.04),"fff2dc")

func table(x: float, z: float) -> void:
	piece(stage,Vector3(x,.61,z),Vector3(1.24,.07,.58),"ad6335")
	for side in [-1,1]:
		piece(stage,Vector3(x+.51*side,.3,z),Vector3(.08,.6,.47),"804e38")

func play(item: String, book := false) -> void:
	if item == "": hide(); return
	if stage: stage.queue_free()
	stage = Node3D.new()
	view.add_child(stage)
	scene = item
	in_book = book
	t = 0
	cast.clear()
	prop = Node3D.new()
	stage.add_child(prop)
	if not book: position = Vector2((get_viewport_rect().size.x-704)*.5,74)
	show()
	background(item in ["升旗","课间操","小区玩","送","电动车","步行","放学","偷偷去网吧"])
	match item:
		"闹钟","起床","赖床","穿衣":
			person(0,0)
			person(1.6,-.35,true)
			piece(stage,Vector3(-1.35,.24,0),Vector3(1.86,.48,.9),"ae633e")
			piece(stage,Vector3(-1.35,.5,0),Vector3(1.86,.14,.9),"fff4e4")
			piece(stage,Vector3(-1.96,.6,0),Vector3(.45,.16,.66),"fff2d2",true)
			piece(stage,Vector3(-1.02,.62,0),Vector3(1.14,.21,.88),"6ea6b6")
			table(-2.99,0)
			prop.position = Vector3(-2.84,.91,0)
			piece(prop,Vector3.ZERO,Vector3(.49,.49,.26),"ce4637",true)
			piece(prop,Vector3(0,0,.11),Vector3(.39,.39,.07),"fff2cf",true)
			for side in [-1,1]: piece(prop,Vector3(.16*side,.22,0),Vector3(.18,.1,.14),"d64a34",true)
			piece(prop,Vector3(0,.07,.15),Vector3(.022,.15,.02),"223445")
			piece(prop,Vector3(.052,0,.15),Vector3(.11,.021,.02),"223445")
			if item == "穿衣":
				prop = piece(cast[0].body,Vector3(0,1.32,-.17),Vector3(.14,.14,.04),"db2627")
				for side in [-1,1]:
					piece(prop,Vector3(.102*side,.042,0),Vector3(.24,.056,.032),"db2627").rotation.z = side*.45
		"早读","写作业","午饭","早饭","去同学家":
			for x in [-1.42,0,1.42]:
				if x != 0 and item=="写作业": continue
				if x < 0 and item in ["去同学家","早饭"]: continue
				var a := person(x,-.28,item=="早饭" and x>0)
				a.position.y = .36-.83*a.scale.y
				piece(stage,Vector3(x,.31,-.26),Vector3(.51,.1,.48),"865237")
				piece(stage,Vector3(x,.16,-.26),Vector3(.28,.32,.32),"704932")
				table(x,.4)
				if item in ["写作业","早读"]:
					piece(stage,Vector3(x,.665,.32),Vector3(.48,.03,.32),"fff3d8")
					for i in 5: piece(stage,Vector3(x,.683,.22+i*.045),Vector3(.36,.004,.008),"7192a8")
				if item == "早饭":
					piece(stage,Vector3(x+.27,.76,.3),Vector3(.13,.23,.13),"e7f5fd")
					piece(stage,Vector3(x-.24,.715,.36),Vector3(.14,.15,.12),"fff0c7",true)
			if item == "写作业": prop = piece(stage,Vector3.ZERO,Vector3(.024,.23,.024),"ffb125")
			if item == "去同学家":
				for i in 4: piece(stage,Vector3(.15*i,.72,.32),Vector3(.14,.13,.21),"377eac")
				prop = piece(stage,Vector3.ZERO,Vector3(.21,.15,.23),"df5038")
		"升旗","课间操":
			for z in [-.54,.55]:
				for x in range(-2,3): person(x*1.07,z)
			if item == "升旗":
				piece(stage,Vector3(-3,1.04,0),Vector3(.05,2.08,.05),"d5dce2")
				prop.position = Vector3(-2.48,0,0)
				piece(prop,Vector3.ZERO,Vector3(1,.667,.035),"de221c")
				for i in 5:
					var star := Label3D.new()
					star.text = "★"
					star.modulate = Color("ffdf41")
					star.outline_size = 0
					star.font_size = 48
					star.pixel_size = .004 if i==0 else .0017
					prop.add_child(star)
					star.position = Vector3(-.335,.167,.024)
					if i>0: star.position += Vector3(.203*cos(i*.65-1.625),.203*sin(i*.65-1.625),0)
		"小区玩":
			person(-1.5,0)
			person(1.5,0)
			prop = piece(stage,Vector3.ZERO,Vector3.ONE*.27,"fff7d9",true)
			for i in 6:
				var angle := i*TAU/6
				piece(prop,Vector3(.45*sin(angle),.45*cos(angle),.16),Vector3.ONE*.25,"253854",true)
		"偷偷去网吧":
			person(-1.5,0)
			person(1.1,0,true)
			signboard("网 吧",2.45,1.65,-.52)
			table(2.48,0)
			piece(stage,Vector3(2.48,.98,0),Vector3(.77,.54,.1),"202d42")
			piece(stage,Vector3(2.48,.98,.06),Vector3(.69,.46,.04),"6ec3dc")
		"电动车":
			var bike := MeshInstance3D.new()
			bike.mesh = preload("res://脚本/街边造型.gd").new().model("电动车")
			prop.add_child(bike)
			piece(prop,Vector3(-.67,.82,0),Vector3(.45,.09,.33),"274054")
			for i in 2:
				var rider := person(-.22-.48*i,0,i==0)
				rider.reparent(prop,false)
				rider.position.y = (.95 if i==0 else .88)-.83*rider.scale.y
				piece(rider.head,Vector3(0,.29,0),Vector3(.45,.3,.44),"ffb931" if i else "2a5c87",true)
			signboard("星河小学",2.64,1.54,-.62)
		"送":
			var car := MeshInstance3D.new()
			car.mesh = Models.car(Color("5983b9"),false)
			prop.add_child(car)
			car.rotation.y = -PI/2
			signboard("星河小学",2.64,1.54,-.62)
		_:
			person(0,0)
			person(-.93,-.48)
			signboard("星河小学",2.64,1.54,-.62)
	_process(0)

func _process(dt: float) -> void:
	if not visible: return
	t += dt
	if not in_book and t>3.6:
		hide()
		return
	var wave := sin(t*4)
	var lift := .5+.5*wave
	for i in cast.size():
		var a := cast[i]
		a.pose(PI,0,0,false,false)
		match scene:
			"电动车":
				a.sit(-PI/2,.18)
				for j in 2:
					a.reach(j,Vector3((2*j-1)*.23,1.04-a.position.y,-.55))
			"闹钟","起床","赖床","穿衣":
				if i==1:
					a.rotation.y = 1.99
					a.reach(1,Vector3(.37,1.45+.21*wave,-.27))
				elif scene=="穿衣":
					prop.position.y = 1.02+.3*smoothstep(0,1,t)
					for j in 2: a.reach(j,Vector3((2*j-1)*.12,prop.position.y,-.24))
				else:
					prop.rotation.z = .16*sin(t*32) if scene!="起床" else 0.0
					var up := smoothstep(0,1.3,t) if scene=="起床" else 0.0
					a.position = Vector3(-.72,.8,0).lerp(Vector3.ZERO,up)
					a.rotation = Vector3(0,PI,-PI*.5*(1-up))
					a.expression(up)
					a.bend(-.06*(1-up))
					for j in 2: a.reach(j,Vector3((2*j-1)*(.15+.32*up),1.17+.58*up,-.19))
			"早饭","午饭":
				a.sit(PI)
				a.reach(0,Vector3(-.21,1.23,-.45))
				a.props.put("便当",Vector3(-.12,1.27,-.45))
				var grip := Vector3(.18,1.16,-.42).lerp(Vector3(.17,1.47,-.25),lift)
				a.reach(1,grip)
				a.props.put("筷子",grip,Vector3(0,0,.3*(1-lift)))
			"早读","去同学家","写作业":
				a.sit(PI,.12)
				a.head.rotation.x = -.23+.08*sin(4*t+i)
				if scene=="写作业":
					prop.position = Vector3(.14*sin(t*3),.795,.27+.052*wave)
					prop.rotation.z = .25
					a.reach(1,a.to_local(prop.global_position))
				elif scene=="去同学家":
					prop.position = Vector3(.62-.35*lift,.86+.15*absf(cos(t*4)),.3)
					a.reach(0,a.to_local(prop.global_position))
			"升旗":
				prop.position.y = .46+1.23*smoothstep(0,3,t)
				prop.rotation.y = .09*wave
				a.rotation.y = 1.35
				a.head.rotation.x = .16
				a.reach(1,Vector3(.1,1.65,-.23))
			"课间操":
				a.squat(.48*(1-lift))
				for j in 2: a.reach(j,Vector3((j*2-1)*(.45+.34*cos(wave)),1.23+.56*wave,-.12))
			"小区玩":
				a.rotation.y = -PI/2 if i==0 else PI/2
				var kick := maxf(0,cos(t*3)*(1 if i==0 else -1))
				a.legs[1].rotation.x = .86*pow(kick,8)
				prop.position = Vector3(-1.02*cos(t*3),.16+.4*absf(sin(t*3)),0)
				prop.rotation.z = -prop.position.x*7
			"偷偷去网吧":
				if i==1:
					a.rotation.y = PI/2
					a.reach(1,Vector3(.16,1.35,-.56))
				else:
					var turn := smoothstep(1.4,1.85,t)
					a.position.x = -1.64+1.5*sin(t*.87)
					a.pose(PI*(turn-.5),0,t*6,false,false,false,false,false,Vector3.FORWARD*1.6)
			_:
				var way := -1 if scene=="放学" else 1
				a.position.x = way*(fmod(t,5.0)*1.15-2.1-i)
				a.pose(-1.88*way,0,t*6+i,false,false,false,false,false,Vector3.FORWARD*1.5)
	if scene in ["送","电动车"]: prop.position.x = lerpf(-4,1,smoothstep(0,3,t))
