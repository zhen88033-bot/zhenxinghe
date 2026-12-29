extends RefCounted
## 只搭建场景。装卸车道、查验点、配对架和已有操作面由各自场地管理。
const Mine := preload("res://脚本/矿区陈设.gd")
const Floor := preload("res://着色器/矿区铺面.gdshader")
const Water := preload("res://着色器/矿泉水面.gdshader")
const Pit := preload("res://脚本/矿坑地形.gd")
const INK := Color("354144")
const STEEL := Color("829091")
const OCHRE := Color("c48c49")
const TIMBER := Color("735741")
const MOSS := Color("697455")
const DECK := {
	"B3":[Color("aab1a4"),Color("526960"),Vector2(2.4,1.7),0.55],
	"B4":[Color("91766b"),Color("654941"),Vector2(2.0,1.50),0.44],
	"B5":[Color("8a847a"),Color("4c504d"),Vector2(0.48,0.31),0.83],
	"B6":[Color("aba194"),Color("75644f"),Vector2(2.7,1.55),0.59],
	"B7":[Color("a5a596"),Color("647769"),Vector2(0.75,0.49),0.76],
}
static var _coal_material: StandardMaterial3D

static func paving(owner: Node3D, name_: String, at: Vector3, size: Vector2, palette: Array, deposits := 0.62) -> void:
	var m := ShaderMaterial.new()
	m.shader = Floor
	m.set_shader_parameter("base_color",palette[0])
	m.set_shader_parameter("deposit_color",palette[1])
	m.set_shader_parameter("panel_size",palette[2])
	m.set_shader_parameter("seams",palette[3])
	m.set_shader_parameter("stain",deposits)
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = m
	var sheet := MeshInstance3D.new()
	sheet.name = name_
	sheet.mesh = plane
	sheet.position = at
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner.add_child(sheet)

static func remote_surface(owner: Node3D, code: String) -> void:
	paving(owner,"场地铺面",Vector3(0,0.011,0),Vector2(14.8,16),DECK[code])
	if code!="B7": return
	var m := ShaderMaterial.new()
	m.shader = Water
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*1.50
	plane.material = m
	var surface := MeshInstance3D.new()
	surface.name = "泉池波纹"
	surface.mesh = plane
	surface.position = Vector3(0,0.509,-6.54)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.visibility_range_end = 45
	owner.add_child(surface)

static func flood(owner: Node3D, at: Vector3, toward: Vector3, tint: Color, reach: float, energy: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.transform = Transform3D(Basis.looking_at(toward-at),at)
	lamp.spot_angle = 43
	lamp.spot_range = reach
	lamp.light_energy = energy
	lamp.light_color = tint
	lamp.shadow_enabled = true
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = reach*2.5
	lamp.distance_fade_shadow = reach*1.9
	lamp.hide()
	owner.add_child(lamp)
	return lamp

static func remote_lamp(owner: Node3D, code: String) -> SpotLight3D:
	match code:
		"B3": return flood(owner,Vector3(-2.94,2.28,-7.42),Vector3(0,0.42,-5.45),Color("d8e1d5"),9,2.1)
		"B4": return flood(owner,Vector3(0,2.90,-6.54),Vector3(0,0.34,-4.12),Color("ffd398"),8,2.6)
		"B6": return flood(owner,Vector3(-2.97,2.40,-6.39),Vector3(-3.55,0.1,-4.87),Color("e5ecdd"),8,2.7)
		"B7": return flood(owner,Vector3(0,2.56,-5.53),Vector3(0,0.42,-6.58),Color("ffdbac"),7,2.4)
	return null

static func spring_trickle(owner: Node3D) -> CPUParticles3D:
	var stream := CPUParticles3D.new()
	stream.name = "泉亭流水"
	stream.position = Vector3(0,0.995,-6.47)
	stream.emitting = false
	stream.amount = 28
	stream.lifetime = 0.39
	stream.direction = Vector3(0,-0.66,0.47)
	stream.spread = 8
	stream.gravity = Vector3(0,-7.5,0)
	stream.initial_velocity_min = 0.43
	stream.initial_velocity_max = 0.65
	stream.scale_amount_min = 0.47
	stream.scale_amount_max = 1.03
	stream.visibility_range_end = 40
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop := SphereMesh.new()
	drop.radius = 0.008
	drop.height = 0.036
	drop.radial_segments = 6
	drop.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("91c4c2")
	m.roughness = 0.13
	drop.material = m
	stream.mesh = drop
	owner.add_child(stream)
	return stream

static func coal_heap(half: Vector2,height: float,seed_: int) -> Mesh:
	return mineral_heap(half,height,seed_,Color("262527"),Color("484443"),40)

static func mineral_heap(half: Vector2,height: float,seed_: int,dark: Color,ash: Color,n: int) -> Mesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 1.9
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for j in n+1:
		for i in n+1:
			var p := (Vector2(i,j)*(2.0/n)-Vector2.ONE)*half
			var y := _coal_height(noise,p,half,height)
			var dx := (_coal_height(noise,p+Vector2(0.14,0),half,height)-_coal_height(noise,p-Vector2(0.14,0),half,height))/0.28
			var dz := (_coal_height(noise,p+Vector2(0,0.14),half,height)-_coal_height(noise,p-Vector2(0,0.14),half,height))/0.28
			var tone := clampf(0.33+noise.get_noise_2d(p.x*0.40,p.y*0.40)*0.54+(1.0-y/height)*0.19,0,1)
			points.append(Vector3(p.x,y,p.y))
			normals.append(Vector3(-dx,1,-dz).normalized())
			colors.append(dark.lerp(ash,tone).srgb_to_linear()*0.78)
	var indices := PackedInt32Array()
	for j in n:
		for i in n:
			var a := j*(n+1)+i
			var b := a+1
			var c := a+n+2
			var d := a+n+1
			if maxf(maxf(points[a].y,points[b].y),maxf(points[c].y,points[d].y))>0.003:
				indices.append_array([a,b,c,a,c,d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not _coal_material:
		_coal_material = Pit.skin()
		_coal_material.uv1_scale = Vector3.ONE*0.57
		var bumps := NoiseTexture2D.new()
		bumps.width = 256
		bumps.height = 256
		bumps.seamless = true
		bumps.as_normal_map = true
		bumps.bump_strength = 5
		bumps.noise = _coal_material.albedo_texture.noise
		_coal_material.normal_enabled = true
		_coal_material.normal_scale = 0.66
		_coal_material.normal_texture = bumps
	mesh.surface_set_material(0,_coal_material)
	return mesh

static func _coal_height(noise: FastNoiseLite,p: Vector2,half: Vector2,height: float) -> float:
	var u := p/half
	var rough := noise.get_noise_2d(p.x*0.46,p.y*0.46)
	var r := maxf(u.length()+rough*0.035,maxf(absf(u.x),absf(u.y))*0.98)
	var slope := clampf((1.0-r)*1.25,0,1)
	var surface := slope*(1.0-0.10*r)+rough*0.04*smoothstep(1.0,0.4,r)
	return maxf(0,surface)*height

static func quarry(s: Shaper) -> void:
	var frame := Color("4f686d")
	var roof := Color("587077")
	# 破碎机上方的防雨顶与检修层，承托点沿既有台座布置。
	s.at(44,3.4,-35.4)
	for x: float in [-5.22,5.17]:
		for z: float in [-4.08,2.82]:
			s.box(x-0.10,0,z-0.10,x+0.10,6.44,z+0.10,Shaper.PAINT,frame)
			s.box(x-0.24,0,z-0.24,x+0.24,0.13,z+0.24,Shaper.METAL,INK)
		s.box(x-0.11,4.96,-4.10,x+0.11,5.2,2.84,Shaper.METAL,frame)
		for z: float in [-3.72,1.20]:
			s.tube(Vector3(x,5.03,z),Vector3(x,6.40,z+1.55),0.055,0.055,8,Shaper.METAL,frame)
	var left := Vector3(-5.72,6.37,0)
	var ridge := Vector3(0,7.54,0)
	var right := Vector3(5.72,6.37,0)
	for z: float in [-4.48,3.0]:
		s.path([left+Vector3.BACK*z,ridge+Vector3.BACK*z,right+Vector3.BACK*z],0.082,8,Shaper.PAINT,frame)
	for edge: Vector3 in [left,right]:
		s.quad(edge-Vector3.BACK*4.48,ridge-Vector3.BACK*4.48,ridge+Vector3.BACK*3.0,edge+Vector3.BACK*3.0,Vector3(signf(edge.x)*0.20,1,0).normalized(),Shaper.CORRUGATED,roof)
		s.quad(edge-Vector3.BACK*4.48,ridge-Vector3.BACK*4.48,ridge+Vector3.BACK*3.0,edge+Vector3.BACK*3.0,Vector3(0,-1,0),Shaper.CORRUGATED,INK)
		for j in 12:
			var offset := Vector3.BACK*(-4.40+j*0.66)+Vector3.UP*0.025
			s.tube(edge+offset,ridge+offset,0.028,0.028,6,Shaper.METAL,roof.lightened(0.15))
	s.box(-5.24,1.1,-3.94,-3.75,1.23,2.20,Shaper.METAL,frame)
	Mine.rail(s,Vector3(-5.18,1.23,-3.94),Vector3(-5.18,1.23,2.16))
	s.pop()
	# 石粉抽滤筒、进风管和结构上的爬梯。
	var dust := Vector3(53,0,-36.4)
	for x: float in [-0.67,0.67]:
		s.tube(dust+Vector3(x,0.0,0),dust+Vector3(x,2.41,0),0.08,0.08,8,Shaper.PAINT,frame,true)
	s.lathe(dust,[[0.17,1.98],[0.92,3.72],[0.92,7.18],[0.79,7.42],[0,7.42]],26,Shaper.CORRUGATED,Color("8d9691"))
	for y: float in [3.74,4.51,6.83]:
		s.lathe(dust+Vector3.UP*y,[[0.95,0],[0.95,0.10]],24,Shaper.PAINT,frame)
	s.path([Vector3(52.2,6.35,-36.4),Vector3(50.4,6.35,-36.4),Vector3(49.55,7.16,-36.4),Vector3(46.95,7.16,-36.4)],0.27,14,Shaper.SATIN_STEEL,STEEL)
	for x: float in [52.73,53.26]:
		s.tube(Vector3(x,0.20,-35.45),Vector3(x,7.64,-35.45),0.036,0.036,8,Shaper.PAINT,OCHRE)
	for j in 19:
		var y := 0.34+j*0.37
		s.tube(Vector3(52.73,y,-35.45),Vector3(53.26,y,-35.45),0.027,0.027,8,Shaper.METAL,frame)

static func coal_yard(s: Shaper) -> void:
	var coal := Color("616260")
	for z: float in [-83.5,-62.5]:
		for j in 48:
			var x := -53.3+j*2.25
			s.box(x-0.35,0.087,z-0.48,x+0.35,0.164,z+0.48,Shaper.CONCRETE,coal)
			s.box(x-0.14,0.16,z-0.22,x+0.14,0.206,z+0.22,Shaper.METAL,INK)
	# 接卸区边上的检修雨棚，避开验车通道和煤垛。
	s.at(31,0.12,-54.2)
	for x: float in [-3.18,3.18]:
		for z: float in [-1.28,1.28]:
			s.solid_box(x-0.065,0,z-0.065,x+0.065,3.12,z+0.065,Shaper.PAINT,STEEL)
		s.tube(Vector3(x,2.56,0.65),Vector3(x,3.13,1.28),0.040,0.040,8,Shaper.METAL,INK)
	s.box(-3.46,2.95,-1.38,3.46,3.12,1.50,Shaper.CORRUGATED,Color("627b87"))
	s.box(-3.2,0.77,-1.26,3.2,2.42,-1.18,Shaper.CORRUGATED,Color("929692"))
	s.box(-3.39,2.82,1.43,3.39,2.97,1.53,Shaper.PAINT,INK)
	for x: float in [-2.19,2.19]:
		cabinet(s,Vector3(x,0.10,-0.82),Color("6b7979"))
		Mine.light_head(s,Vector3(x,2.76,0.31),Color("ffe7bc"))
	s.pop()

static func gantry(s: Shaper) -> void:
	# 桥机自身的机房、外梯和侧走台与主梁一起移动。
	s.box(-3.65,12.21,-82.82,-2.71,12.31,-55.32,Shaper.SATIN_STEEL,INK)
	Mine.rail(s,Vector3(-3.64,12.30,-82.82),Vector3(-3.64,12.30,-55.32))
	for z: float in [-79.38,-60.18]:
		s.box(-3.11,13.60,z-1.15,-0.74,15.15,z+1.15,Shaper.CORRUGATED,Color("677c81"))
		s.box(-3.25,15.15,z-1.25,-0.60,15.26,z+1.25,Shaper.PAINT,INK)
		s.box(-3.125,14.11,z-0.55,-3.110,14.73,z+0.56,Shaper.GLOSS,Color("2a424e"))
	for x: float in [-4.3,-3.77]:
		s.tube(Vector3(x,0.9,-62.15),Vector3(x+0.83,12.58,-63.22),0.036,0.036,8,Shaper.METAL,INK)
	for j in 29:
		var f := (j+1)/30.0
		var p := Vector3(lerpf(-4.3,-3.47,f),lerpf(0.9,12.58,f),lerpf(-62.15,-63.22,f))
		s.tube(p,p+Vector3.RIGHT*0.53,0.024,0.024,7,Shaper.SATIN_STEEL,STEEL)
	Mine.light_head(s,Vector3(2.9,11.81,-59.33),Color("ffe7bb"))

static func cabinet(s: Shaper, at: Vector3, tint: Color) -> void:
	s.at(at.x,at.y,at.z)
	s.box(-0.41,0,-0.23,0.41,0.11,0.23,Shaper.CONCRETE,INK)
	s.box(-0.39,0.11,-0.23,0.39,1.18,0.23,Shaper.PAINT,tint)
	s.box(-0.42,1.18,-0.245,0.42,1.24,0.245,Shaper.CORRUGATED,tint.lightened(0.1))
	s.box(-0.34,0.16,0.23,0.34,1.15,0.257,Shaper.METAL,tint)
	for i in 6:
		var y := 0.88+i*0.039
		s.box(-0.26,y,0.257,0.09,y+0.014,0.267,Shaper.PAINT,INK)
	s.box(0.22,0.53,0.257,0.276,0.68,0.281,Shaper.SATIN_STEEL,STEEL)
	s.pop()

static func remote(s: Shaper, code: String, tint: Color) -> void:
	var deck_color: Color = DECK[code][1]
	for x: float in [-7.14,7.14]:
		s.box(x-0.12,0.013,-7.92,x+0.12,0.076,7.92,Shaper.KERB,deck_color)
		for j in 9:
			var z := -7.47+j*1.79
			s.box(x-0.127,0.079,z,x+0.127,0.085,z+0.25,Shaper.PAINT,tint.lightened(0.28))
	# 班房固定在原位，外墙补踢脚板、屋面收边和落水管。
	s.box(-6.75,0.06,3.096,-2.67,0.34,3.101,Shaper.CORRUGATED,deck_color)
	s.box(-6.90,2.56,5.79,-2.52,2.65,5.90,Shaper.METAL,tint.darkened(0.24))
	s.path([Vector3(-6.89,2.57,5.86),Vector3(-6.96,2.42,5.86),Vector3(-6.96,0.23,5.86),Vector3(-7.04,0.14,5.60)],0.040,8,Shaper.SATIN_STEEL,STEEL)
	match code:
		"B3": _oil(s,tint)
		"B4": _iron(s)
		"B5": _adit(s)
		"B6": _drilling(s,tint)
		"B7": _spring(s,tint)

static func _oil(s: Shaper, tint: Color) -> void:
	# 地面以上的汇管与护架，接到现有储罐背面。
	for x: float in [-6.2,-3.2,3.2,6.2]:
		s.box(x-0.16,0,-7.93,x+0.16,0.18,-7.55,Shaper.CONCRETE,STEEL)
		s.box(x-0.06,0.18,-7.79,x+0.06,2.55,-7.67,Shaper.PAINT,tint.darkened(0.21))
		s.tube(Vector3(x,2.30,-7.73),Vector3(x,2.49,-7.21),0.053,0.053,8,Shaper.METAL,tint)
	for y: float in [2.36,2.60]:
		s.tube(Vector3(-6.21,y,-7.63),Vector3(6.21,y,-7.63),0.074,0.074,12,Shaper.PAINT,OCHRE if y<2.5 else tint,true)
	for x: float in [-4.8,-0.83,0.83,4.8]:
		s.path([Vector3(x,2.60,-7.63),Vector3(x,2.60,-7.27),Vector3(x,2.18,-7.18)],0.071,10,Shaper.SATIN_STEEL,STEEL)
		s.tube(Vector3(x-0.05,2.36,-7.63),Vector3(x+0.05,2.36,-7.63),0.112,0.112,10,Shaper.METAL,INK,true)
	for x: float in [-2.58,2.58]: cabinet(s,Vector3(x,0,-6.88),tint)
	Mine.light_head(s,Vector3(-2.94,2.33,-7.42),Color("d7e2d3"))
	for x: float in [-6.02,6.02]:
		s.box(x-0.43,0.018,-5.63,x+0.43,0.026,-4.98,Shaper.METAL,INK)
		for j in 6: s.box(x-0.41+j*0.143,0.028,-5.58,x-0.35+j*0.143,0.034,-5.02,Shaper.SATIN_STEEL,STEEL)

static func _iron(s: Shaper) -> void:
	# 露头整段共用顶点，层理连续，局部露出含铁深色条纹。
	rock_face(s,Vector3(0,0,-7.64),12.7,2.67,0.72,713,[Color("7e6456"),Color("604c4a"),Color("aa836a"),Color("805951"),Color("956d53")])
	for j in 7:
		var z := -7.19+j*0.37
		s.box(3.15,0.014,z-0.073,4.45,0.065,z+0.073,Shaper.WOOD,TIMBER)
	for x: float in [3.42,4.18]:
		s.box(x-0.033,0.061,-7.36,x+0.033,0.096,-4.96,Shaper.SATIN_STEEL,STEEL)
	for p: Vector3 in [Vector3(-6.32,0,-6.0),Vector3(0.4,0,-6.10),Vector3(6.34,0,-6.13)]:
		s.at(p.x,p.y,p.z)
		for j in 5:
			var t := Vector3(s.rnd(-0.53,0.53),s.rnd(0.06,0.19),s.rnd(-0.51,0.29))
			s.ell(t,Vector3(s.rnd(0.14,0.29),s.rnd(0.09,0.23),s.rnd(0.11,0.24)),7,4,Shaper.EARTH,Color("835e4f"),0.25)
		s.pop()

static func rock_face(s: Shaper,p: Vector3,width: float,height: float,depth: float,seed_: int,colors: Array,ore := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var cols := maxi(3,ceili(width/0.59))
	var rows := colors.size()
	var pt: Array[Vector3] = []
	for row in rows+1:
		var t := row/float(rows)
		for col in cols+1:
			var u := col/float(cols)
			var shape := 0.81+0.17*sin(u*PI)+0.045*sin(u*19.0)
			var x := (u-0.5)*width*(1.0-t*0.13)
			var y := t*height*shape
			var z := depth*(0.37*cos(u*21.0)+0.46*(1.0-t)+rng.randf_range(-0.18,0.18))
			if col>0 and col<cols: x += rng.randf_range(-0.11,0.11)
			if row>0: y += rng.randf_range(-0.085,0.085)*minf(height,1.5)
			pt.append(p+Vector3(x,y,z))
	for row in rows:
		for col in cols:
			var j := row*(cols+1)+col
			var c: Color = colors[row]
			_stone_quad(s,pt[j],pt[j+1],pt[j+cols+2],pt[j+cols+1],c.lightened(rng.randf_range(-0.14,0.13)))
	if ore:
		# 在同一排岩壁三角面上插值，保持矿脉贴着岩面起伏。
		for col in cols:
			var j := 2*(cols+1)+col
			var a := pt[j]
			var b := pt[j+1]
			var c := pt[j+cols+2]
			var d := pt[j+cols+1]
			var t := 0.45+0.25*sin(col*1.73)
			var u := 0.45+0.25*sin((col+1)*1.73)
			var v := rng.randf_range(0.26,0.68)
			var w := rng.randf_range(0.025,0.16)
			var lift := Vector3.BACK*0.009
			var seam := Color("42685a") if col%3 else Color("8e7449")
			var low := a.lerp(c,v-w)+lift
			var high := a.lerp(c,v+w)+lift
			_stone_quad(s,a.lerp(d,t-w)+lift,low,high,a.lerp(d,t+w)+lift,seam)
			_stone_quad(s,low,b.lerp(c,u-w)+lift,b.lerp(c,u+w)+lift,high,seam.lightened(0.08))
			for k in 3:
				var chip := low.lerp(high,rng.randf())
				s.ell(chip,Vector3(0.053,0.024,0.018),5,3,Shaper.METAL,Color("aa8a4a"),0.47)
	for col in cols:
		var a := pt[rows*(cols+1)+col]
		var b := pt[rows*(cols+1)+col+1]
		s.quad(a,b,b-Vector3.BACK*depth,a-Vector3.BACK*depth,Vector3.UP,Shaper.EARTH,colors[-1])
	for col in [0,cols]:
		for row in rows:
			var a := pt[row*(cols+1)+col]
			var b := pt[(row+1)*(cols+1)+col]
			s.quad(a,b,b-Vector3.BACK*depth,a-Vector3.BACK*depth,Vector3.LEFT if col==0 else Vector3.RIGHT,Shaper.EARTH,colors[row])

static func _stone_quad(s: Shaper,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	for p in [a,b,c]: s.v(p,n,tint,Shaper.EARTH)
	n = (c-a).cross(d-a).normalized()
	for p in [a,c,d]: s.v(p,n,tint.darkened(0.045),Shaper.EARTH)

static func _adit(s: Shaper) -> void:
	var layers := [Color("5a5853"),Color("898176"),Color("64675b"),Color("877661"),Color("a69885")]
	for x: float in [-5.56,-2.09]:
		rock_face(s,Vector3(x,0,-3.48),1.69,3.42,0.96,581 if x<0 else 673,layers)
	rock_face(s,Vector3(-3.82,2.23,-3.62),4.95,1.33,0.74,383,layers)
	for side: float in [-1,1]:
		s.at(-3.8+side*1.27,0,-5.65,-side*PI/2)
		rock_face(s,Vector3.ZERO,4.86,2.72,0.12,535 if side<0 else 836,layers,true)
		s.pop()
	# 洞口木拱和通风管高于原有行走净空。
	for side: float in [-1,1]:
		var x := -3.8+side*1.17
		s.box(x-0.09,0,-3.32,x+0.09,2.42,-3.09,Shaper.WOOD,TIMBER)
		s.tube(Vector3(x,1.83,-3.17),Vector3(x-side*0.36,2.45,-3.17),0.067,0.067,8,Shaper.WOOD,TIMBER)
	s.box(-5.01,2.39,-3.34,-2.59,2.61,-3.07,Shaper.WOOD,TIMBER)
	s.path([Vector3(-4.65,2.64,-3.05),Vector3(-4.65,2.26,-3.61),Vector3(-4.65,2.26,-7.71)],0.105,12,Shaper.CORRUGATED,Color("7e8780"))
	for z: float in [-3.86,-5.1,-6.45,-7.50]:
		s.tube(Vector3(-4.65,2.26,z-0.038),Vector3(-4.65,2.26,z+0.038),0.121,0.121,12,Shaper.SATIN_STEEL,STEEL)

static func _drilling(s: Shaper,tint: Color) -> void:
	for x: float in [-5.9,-0.54]:
		for z: float in [-7.76,-6.14]:
			s.box(x-0.065,0,z-0.065,x+0.065,2.53,z+0.065,Shaper.PAINT,tint)
	s.box(-6.15,2.51,-7.94,-0.28,2.67,-5.96,Shaper.CORRUGATED,tint.darkened(0.17))
	s.box(-5.93,0.25,-7.78,-0.49,1.95,-7.72,Shaper.CORRUGATED,Color("777b75"))
	Mine.light_head(s,Vector3(-2.97,2.46,-6.39),Color("e5ecdd"))
	for x: float in [-5.45,-3.85,-2.25,-0.65]:
		s.box(x-0.036,0.25,-7.71,x+0.036,2.5,-7.66,Shaper.METAL,INK)
	cabinet(s,Vector3(0.69,0,-7.38),tint)
	var foot := Vector3(4.6,0.15,-7)
	for face: float in [-1,1]:
		for j in 4:
			var h := j*1.17
			var lo := lerpf(0.52,0.17,j*0.25)
			var hi := lerpf(0.52,0.17,(j+1)*0.25)
			s.path([foot+Vector3(face*lo,h,-lo),foot+Vector3(face*hi,h+1.17,hi),foot+Vector3(face*hi,h+1.17,-hi)],0.039,7,Shaper.METAL,tint.lightened(0.28))
	s.tube(foot+Vector3.UP*0.22,foot+Vector3.UP*4.55,0.075,0.075,12,Shaper.SATIN_STEEL,STEEL)
	s.box(4.42,4.66,-7.18,4.78,5.01,-6.82,Shaper.PAINT,INK)

static func _spring(s: Shaper,tint: Color) -> void:
	# 泉亭的坡屋顶、梁托和石池围边。
	s.gable(-1.56,1.56,-5.01,2.66,-6.55,3.36,-8.07,2.66,tint.darkened(0.15))
	Mine.light_head(s,Vector3(0,2.61,-5.53),Color("ffdbac"))
	for x: float in [-1.17,1.17]:
		s.path([Vector3(x,2.49,-8.0),Vector3(x,2.49,-5.1)],0.075,8,Shaper.WOOD,TIMBER)
		for z: float in [-7.74,-5.3]:
			s.tube(Vector3(x,2.04,z),Vector3(x,2.48,z+signf(-6.5-z)*0.44),0.052,0.052,8,Shaper.WOOD,TIMBER)
	s.lathe(Vector3(0,0.26,-6.54),[[1.04,0.30],[1.06,0.36],[0.98,0.43]],28,Shaper.SLAB,Color("b0aa92"))
	for x: float in [-6.26,6.26]:
		s.box(x-0.27,0,-7.50,x+0.27,0.15,-5.80,Shaper.KERB,Color("8a8876"))
		s.box(x-0.21,0.14,-7.44,x+0.21,0.19,-5.86,Shaper.SOIL,MOSS)
		for j in 12:
			var p := Vector3(x+s.rnd(-0.18,0.18),0.17,-7.38+j*0.125)
			var tip := p+Vector3(s.rnd(-0.13,0.13),s.rnd(0.16,0.37),s.rnd(-0.10,0.10))
			var c := MOSS.lightened(s.rnd(0.06,0.24))
			for d: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
				s.v(p-d*0.027,Vector3.UP,c,Shaper.LEAF)
				s.v(p+d*0.027,Vector3.UP,c,Shaper.LEAF)
				s.v(tip,Vector3.UP,c,Shaper.LEAF)
