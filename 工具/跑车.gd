extends SceneTree
## 从车尾到车头，依次给出横截面的纵向位置、高度、半宽。
const S := preload("res://工具/造型.gd")
# 在 -- 后传入 comet 或 solar，分别生成流星或逐日。
var solar := "solar" in OS.get_cmdline_user_args()
var comet := "comet" in OS.get_cmdline_user_args()
var variant_name := "逐日" if solar else ("流星" if comet else "跑车")
var paint := Color("ff8908") if solar else (Color("087af5") if comet else Color("df2922"))
const BLACK := Color("191b23")
const RIM := Color("d1b885")
var s := Shaper.new(88)

func _initialize() -> void:
	var profile := [
		Vector3(-2.13,0.69,0.85), Vector3(-1.8,0.79,0.96),
		Vector3(-1.28,0.82,0.97), Vector3(-0.72,0.74,0.91),
		Vector3(0.68,0.71,0.9), Vector3(1.26,0.75,0.97),
		Vector3(1.78,0.68,0.94), Vector3(2.14,0.51,0.83)]
	for i in profile.size()-1:
		var a: Vector3 = profile[i]
		var b: Vector3 = profile[i+1]
		# 驾驶舱留空，轮拱下收窄底盘。
		var arch := absf((a.x+b.x)/2) > 0.72 and absf((a.x+b.x)/2) < 1.8
		var base := 0.67 if arch else 0.23
		var inner := 0.76 if i == 3 else 0.0
		for d: float in [-1,1]:
			s.hexa([
				Vector3(a.x,base,inner*d),Vector3(a.x,base,a.z*d),
				Vector3(b.x,base,b.z*d),Vector3(b.x,base,inner*d),
				Vector3(a.x,a.y,inner*d),Vector3(a.x,a.y,a.z*d),
				Vector3(b.x,b.y,b.z*d),Vector3(b.x,b.y,inner*d)],S.METAL,paint)
	box(0,0.25,0,4.2,0.14,1.23,BLACK)
	box(0.59,0.69,0,0.32,0.19,1.54,BLACK)
	box(0,0.46,0,1.42,0.33,0.16,BLACK)
	box(2.09,0.21,0,0.14,0.07,1.76,BLACK)
	box(2.14,0.36,0,0.03,0.19,0.94,BLACK)
	box(-2.13,0.36,0,0.05,0.22,1.58,BLACK)
	if solar:
		# 双层尾翼、侧进气口和前翼片。
		box(-1.93,1.05,0,0.34,0.05,1.88,BLACK)
		box(-2.04,1.21,0,0.19,0.04,1.88,BLACK)
		for d: float in [-1,1]:
			box(-1.94,1.13,d*0.94,0.44,0.26,0.04,paint)
			box(-0.23,0.48,d*0.92,0.83,0.28,0.05,BLACK)
			for i in 3:
				box(-0.54+i*0.12,0.48,d*0.95,0.035,0.25,0.025,paint)
				box(1.08+i*0.19,0.735,d*0.49,0.09,0.05,0.35,BLACK)
			box(1.96,0.28,d*0.89,0.39,0.05,0.16,BLACK)
	elif comet:
		var white := Color("f5faff")
		box(-1.96,1.14,0,0.32,0.06,1.91,BLACK)
		for d: float in [-1,1]:
			box(-1.96,1.14,d*0.94,0.39,0.19,0.04,paint)
			box(0,0.32,d*0.91,1.42,0.055,0.035,white)
			box(0.15,0.49,d*0.91,0.62,0.24,0.04,BLACK)
			for i in 4:
				box(-2.1,0.22,d*(0.1+i*0.19),0.16,0.16,0.03,BLACK)
			# 两道白色条纹贴合引擎盖和车尾的坡度。
			for i in [0,1,2,4,5,6]:
				var a: Vector3 = profile[i]
				var b: Vector3 = profile[i+1]
				s.hexa([Vector3(a.x,a.y,0.04*d),Vector3(a.x,a.y,0.19*d),
					Vector3(b.x,b.y,0.19*d),Vector3(b.x,b.y,0.04*d),
					Vector3(a.x,a.y+0.006,0.04*d),Vector3(a.x,a.y+0.006,0.19*d),
					Vector3(b.x,b.y+0.006,0.19*d),Vector3(b.x,b.y+0.006,0.04*d)],S.METAL,white)
	else:
		box(-1.96,0.96,0,0.23,0.055,1.91,BLACK)
	box(0.21,1.32,0,0.054,0.044,1.52,BLACK)
	for d: float in [-1,1]:
		box(-1.93,0.93 if comet or solar else 0.84,d*0.53,0.09,0.4 if comet or solar else 0.2,0.05,BLACK)
		box(0,0.22,d*0.87,1.51,0.09,0.13,BLACK)
		box(-0.47,0.64,d*0.91,0.19,0.026,0.025,BLACK)
		box(0.59,0.76,d*0.88,0.05,0.15,0.05,BLACK)
		box(0.59,0.84,d*0.97,0.12,0.09,0.22,paint)
		box(0.52,0.84,d*0.97,0.022,0.065,0.18,RIM)
		s.tube(Vector3(0.89,0.71,d*0.82),Vector3(0.21,1.32,d*0.74),0.034,0.027,8,S.METAL,BLACK)
		box(-0.5,0.72,d*0.43,0.15,0.68,0.56,BLACK)
		box(-0.5,1.12,d*0.43,0.15,0.22,0.29,BLACK)
		box(-0.41,0.8,d*0.43,0.04,0.49,0.35,paint if comet or solar else Color("903631"))
		box(-0.13,0.44,d*0.43,0.61,0.16,0.56,BLACK)
		s.tube(Vector3(-2,0.34,d*0.61),Vector3(-2.18,0.34,d*0.61),0.074,0.074,16,S.METAL,RIM,true,S.PLAIN,BLACK)
		lamp(2.15,0.47,d*0.64,0.31,Color("e7f6ff"))
		lamp(-2.14,0.59,d*0.49,0.63,Color("ff2316"))
	save_mesh("车身")
	s.tube(Vector3(0,0,-0.13),Vector3(0,0,0.13),0.33,0.33,36,S.PLAIN,Color("111216"),true)
	for d: float in [-1,1]:
		s.tube(Vector3.ZERO,Vector3(0,0,d*0.134),0.25,0.25,36,S.METAL,BLACK,true)
		var hub := Vector3(0,0,d*0.14)
		for i in 10:
			var a := i*TAU/10
			s.tube(hub,hub+Vector3(cos(a),sin(a),0)*0.242,0.028,0.012,6,S.METAL,RIM)
		s.tube(hub,hub+Vector3(0,0,d*0.02),0.053,0.053,12,S.METAL,paint,true)
	save_mesh("轮")
	quit()

func box(x: float,y: float,z: float,w: float,h: float,l: float,c: Color) -> void:
	s.box(x-w/2,y-h/2,z-l/2,x+w/2,y+h/2,z+l/2,S.METAL,c)

func lamp(x: float,y: float,z: float,width: float,c: Color) -> void:
	box(x,y,z,0.025,0.094,width+0.04,BLACK)
	for q in [0,1,2,0,2,3]:
		s.v(Vector3(x+signf(x)*0.014,y+(0.024 if q<2 else -0.024),z+(-0.5 if q in [0,3] else 0.5)*width),Vector3.RIGHT*signf(x),c,S.GLOW,0.85)

func save_mesh(part: String) -> void:
	var err := ResourceSaver.save(s.mesh(),"res://资源/网格/物件_%s_%s.res" % [variant_name, part],ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	s = Shaper.new(88)
