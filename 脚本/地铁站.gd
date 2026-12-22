extends "res://脚本/地铁车厢.gd"
## 车站局部坐标：列车地板为零，站厅在站台上方或下方，直梯贯穿两层。
var hall := Node3D.new()
var lift := Node3D.new()
var leaves := []
var wings := []
var strips := []
var scan := Node3D.new()
var hall_name: Label3D
var lift_panel: Label3D
var direction: Label3D
var level: Label3D
var indicator: Label3D
var hall_finishes := {}
var murals := [[],[],[]]
var elevated := false
var hall_height := 6.0

func panel(parent: Node3D, p: Vector3, width: float, words: String, reverse := false, color := INK) -> Label3D:
	box(parent,p,Vector3(width,0.56,0.1),color)
	return sign_text(parent,p+Vector3(0,0,-0.056 if reverse else 0.056),words,0.004,reverse)

func build_station() -> void:
	build()
	add_child(hall)
	add_child(lift)
	# 石材拼缝、导盲带、铝格栅和灯槽
	box(hall,Vector3(0,-0.11,4),Vector3(18,0.22,28),"acb8bc")
	box(hall,Vector3(0,4.2,4),Vector3(18,0.2,28),"465560")
	for i in range(-8,9):
		box(hall,Vector3(i,0.003,4),Vector3(0.014,0.006,28),"839198")
	for z in range(-10,19):
		box(hall,Vector3(0,0.004,z),Vector3(18,0.006,0.014),"839198")
		for dz in [0,0.33,0.66]:
			box(hall,Vector3(0,4,z+dz),Vector3(18,0.18,0.19),"dbe0dd")
	for x in [-7,-3,3,7]:
		box(hall,Vector3(x,3.88,4),Vector3(0.48,0.15,28),"718591")
		box(hall,Vector3(x,3.79,4),Vector3(0.34,0.06,28),"fffbe8")
	for x in [-0.15,-0.05,0.05,0.15]:
		box(hall,Vector3(x,0.014,5),Vector3(0.066,0.013,24),"eec361")
	for z in [-10,18]:
		box(hall,Vector3(0,2,z),Vector3(18,4,0.2),"d6dddc")
	for side in [-1,1]:
		box(hall,Vector3(side*9,2,4),Vector3(0.2,4,28),"d6dddc")
		box(hall,Vector3(side*8.86,0.32,4),Vector3(0.1,0.64,28),"566a76")
		for z in [-4,2,11]:
			var x := 4.6*float(side)
			box(hall,Vector3(x,2,z),Vector3(1,4,1),"eceae0")
			box(hall,Vector3(x,0.22,z),Vector3(1.1,0.44,1.1),"526572")
			strips.append(box(hall,Vector3(x,3.2,z),Vector3(1.14,0.5,1.14),BLUE))
			for h in [2.86,3.54]:
				box(hall,Vector3(x,h,z),Vector3(1.12,0.07,1.12),"c49b57")
		# 站厅两侧的草原与大青山剪影
		var art := Node3D.new()
		hall.add_child(art)
		art.position = Vector3(side*8.85,1.95,4)
		art.rotation.y = -side*PI/2
		murals[0].append(box(art,Vector3.ZERO,Vector3(24,2.4,0.05),"317b98"))
		var sun := CSGCylinder3D.new()
		sun.radius = 0.63
		sun.height = 0.04
		sun.rotation.x = PI/2
		sun.position = Vector3(3,0.36,0.06)
		sun.material = materials["eec361"]
		art.add_child(sun)
		for i in range(-55,56):
			var h := 1.05+0.33*sin(i*0.23)+0.19*cos(i*0.49)
			murals[1].append(box(art,Vector3(i*0.21,h/2-1.2,0.1),Vector3(0.211,h,0.04),"154861"))
			h = 0.64+0.2*sin(i*0.14)
			murals[2].append(box(art,Vector3(i*0.21,h/2-1.2,0.15),Vector3(0.211,h,0.04),"58aa98"))
		# 护栏与双翼闸机
		for z in [4,9]:
			box(hall,Vector3(side*5,0.55,z),Vector3(8,1.1,0.09),"7296a4")
			box(hall,Vector3(side*5,1.12,z),Vector3(8,0.07,0.1),INK)
		box(hall,Vector3(side*1,0.5,4),Vector3(0.48,1,1.8),SILVER)
		box(hall,Vector3(side*1,1.03,4),Vector3(0.5,0.1,1.81),INK)
		for end in [-1,1]:
			box(hall,Vector3(side,1.09,4+end*0.69),Vector3(0.31,0.03,0.28),"32e7bb")
			sign_text(hall,Vector3(side,0.73,4+end*0.91),"↑",0.005,end<0).modulate = Color("56ffae")
		wings.append(box(hall,Vector3(side*0.39,0.66,4),Vector3(0.75,0.73,0.08),"db7859"))
		box(hall,Vector3(side*0.9,1.2,9),Vector3(0.28,2.4,0.62),"324a5d")
		box(hall,Vector3(side*0.9,1.2,9.32),Vector3(0.055,2.18,0.02),"7bfbce")
		for z in [9,4,-6]:
			box(hall,Vector3(side*1.6,3.44,z),Vector3(0.035,1,0.035),INK)
	hall_name = panel(hall,Vector3(0,3,9),5,"")
	panel(hall,Vector3(0,3,4),4,"↑   进站    ENTRY")
	panel(hall,Vector3(0,3,4),4,"↑   出站    EXIT",true)
	panel(hall,Vector3(0,2.5,17.8),5,"↑    出口    EXIT",true)
	panel(hall,Vector3(0,3,-6),4,"直梯    LIFT    站台")
	box(hall,Vector3(0,2.39,9),Vector3(2.08,0.24,0.62),INK)
	sign_text(hall,Vector3(0,2.39,9.33),"安检   SECURITY",0.0026)
	hall.add_child(scan)
	box(scan,Vector3(0,0,9),Vector3(1.53,0.025,0.5),"59fbe1")
	scan.hide()
	# 行李安检机、滚筒输送带和售票机
	box(hall,Vector3(-2.17,1,9),Vector3(1.8,2,1.7),SILVER)
	box(hall,Vector3(-2.17,1.2,9.87),Vector3(1.45,0.95,0.1),INK)
	box(hall,Vector3(-2.17,0.62,9),Vector3(1.45,0.16,4.2),"435363")
	for i in 10:
		box(hall,Vector3(-2.17,0.71,10+i*0.115),Vector3(1.4,0.05,0.084),SILVER)
	for x in [2.4,3.6,4.8]:
		box(hall,Vector3(x,1,12),Vector3(1.16,2,0.85),"607786")
		box(hall,Vector3(x,1.35,12.44),Vector3(0.84,0.56,0.05),"74cbe3")
		box(hall,Vector3(x,0.7,12.44),Vector3(0.66,0.16,0.05),INK)
		sign_text(hall,Vector3(x,1.86,12.44),"自动售票",0.0024)
	# 出口、售票机面板、安检帘和灯箱
	box(hall,Vector3(0,1.15,17.83),Vector3(3.8,2.3,0.07),"263f50")
	for side in [-1,1]:
		box(hall,Vector3(side*0.89,1.1,17.76),Vector3(1.73,2.2,0.04),"83abbc")
		box(hall,Vector3(side*0.14,1,17.7),Vector3(0.04,0.65,0.06),SILVER)
		for i in 5:
			box(hall,Vector3(side+0.072*(i-2),0.25,4.92),Vector3(0.026,0.23,0.025),"748993")
	for x in [2.4,3.6,4.8]:
		box(hall,Vector3(x,1.35,12.48),Vector3(0.76,0.45,0.03),INK)
		sign_text(hall,Vector3(x,1.44,12.51),"单程票   TICKET",0.0015)
		for i in 2:
			box(hall,Vector3(x,1.32-i*0.08,12.51),Vector3(0.61,0.046,0.01),Rail.COLORS[i].to_html(false))
	for i in 13:
		box(hall,Vector3(-2.82+i*0.108,1.25,9.94),Vector3(0.094,0.79,0.02),"2d424f")
	for part in hall.get_children():
		if part is MeshInstance3D:
			var mat: StandardMaterial3D = part.mesh.material
			if mat.albedo_color in [Color("fffbe8"),Color("32e7bb"),Color("7bfbce"),Color(INK)]: continue
			if not hall_finishes.has(mat):
				var shaded := ShaderMaterial.new()
				shaded.shader = preload("res://着色器/站厅.gdshader")
				shaded.set_shader_parameter("paint",mat.albedo_color)
				shaded.set_shader_parameter("stone",mat.albedo_color==Color("acb8bc"))
				hall_finishes[mat] = shaded
			part.mesh.material = hall_finishes[mat]
	build_lift()

func build_lift() -> void:
	# 轿厢门朝向站台门，随轿厢移动。
	lift.position.z = -8.2
	for s in [-1,1]:
		box(lift,Vector3(s*1.18,1.3,0),Vector3(0.14,2.6,2.5),SILVER)
		box(lift,Vector3(s*1.03,1.3,1.24),Vector3(0.46,2.6,0.16),"566979")
		box(lift,Vector3(s*1.03,1.27,1.34),Vector3(0.16,0.36,0.04),INK)
		box(lift,Vector3(s*1.03,1.28,1.37),Vector3(0.08,0.08,0.03),"63f6dc")
		leaves.append(box(lift,Vector3(s*1.22,1.14,1.19),Vector3(0.81,2.28,0.08),"90a6b1"))
	box(lift,Vector3(0,1.3,-1.2),Vector3(2.4,2.6,0.12),"637686")
	box(lift,Vector3(0,2.57,0),Vector3(2.4,0.1,2.5),"fffbdc")
	box(lift,Vector3(0,0,0),Vector3(2.4,0.05,2.5),"70818c")
	box(lift,Vector3(0,1,-1.06),Vector3(2.25,0.07,0.07),SILVER)
	lift_panel = panel(lift,Vector3(0,2.48,1.26),2.5,"")
	indicator = panel(lift,Vector3(0,2.28,1.02),1.92,"",true)
	level = panel(lift,Vector3(0,1.65,-1.1),2,"")
	direction = panel(platform,Vector3(0,3.16,-1.82),5.2,"",true)
	panel(platform,Vector3(0,3.12,-3.8),5.2,"↑  直梯   出站 / 换乘")
	for x in [-5,0,5]:
		box(platform,Vector3(x-1.1,1.85,-1.8),Vector3(0.44,0.38,0.03),INK)
		sign_text(platform,Vector3(x-1.1,1.85,-1.83),"03",0.0036,true)
	for x in range(-55,56,5):
		for s in [-1,1]:
			box(platform,Vector3(x+s*1.67,1.14,-1.73),Vector3(1.66,2.28,0.04),"38546844").mesh.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			box(platform,Vector3(x+s*1.67,1,-1.76),Vector3(1.66,0.075,0.04),SILVER)
			box(platform,Vector3(x+s*0.92,0.02,-2.75),Vector3(0.1,0.018,0.76),"e9dfbc")
		box(platform,Vector3(x,0.026,-3.42),Vector3(5,0.02,0.15),"ebc05c")
		strips.append(box(platform,Vector3(x+2.5,2.9,-7),Vector3(0.87,0.43,0.87),BLUE))

func configure(title: String, line: int, toward: String) -> void:
	elevated = title in ["什兰岱","白塔西","白塔"]
	hall_height = -6.0 if elevated else (12.0 if title == Rail.HUB and line == 1 else 6.0)
	hall.position.y = hall_height
	var palettes := [["317b98","154861","58aa98"],["efb879","803d40","bc644b"],["444070","21233f","8275ad"],["badce2","3d6584","eef9fd"]]
	var theme := title.hash()%4
	if title in ["新华广场","呼和浩特站","呼和浩特东站"]: theme = 1
	elif title in ["北山公园","成吉思汗公园","公主府","星河大学南校区"]: theme = 0
	elif title in ["澄光艺术学院","内蒙古大剧院","内蒙古展览馆"]: theme = 2
	elif elevated: theme = 3
	for i in 3:
		for piece in murals[i]:
			piece.mesh.material = finish(palettes[theme][i])
			if i == 1:
				var x: float = piece.position.x
				var height := 1.05+0.33*sin(x*1.1)+0.19*cos(x*2.33)
				match theme:
					1: height = 0.85+0.19*posmod(int(floor(x*1.6))*7,6)
					2: height = 1.12+0.46*sin(x)+0.16*sin(x*3)
					3: height = 0.72+0.9*absf(fmod(x+12,3.0)-1.5)
				piece.scale.y = height/piece.mesh.size.y
				piece.position.y = height/2-1.2
	board.text = title
	hall_name.text = title+"    ·    呼和浩特地铁"
	direction.text = "%d 号线    往  %s   →"%[line+1,toward]
	for strip in strips: strip.mesh.material = finish(Rail.COLORS[line].to_html(false))
	lift_panel.text = "直梯   LIFT"
	level.text = floor_name()

func floor_name() -> String:
	if elevated: return "3F   站台"
	return "B3   站台" if hall_height > 6 else "B2   站台"

func slide_lift(open: float) -> void:
	for i in 2: leaves[i].position.x = (2*i-1)*(0.41+0.81*open)

func slide_gate(open: float) -> void:
	for i in 2:
		wings[i].scale.x = 1-0.99*open
		wings[i].position.x = (2*i-1)*(0.39+0.37*open)

