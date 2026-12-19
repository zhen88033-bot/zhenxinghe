extends SceneTree
## 运行一次生成皮卡的三个网格。车头朝 +X，驾驶位在 -Z 侧。
const S := preload("res://工具/造型.gd")
const PAINT := Color("397674")
const TRIM := Color("efe0bb")
const DARK := Color("262930")
const STEEL := Color("aeb5b6")
var s := Shaper.new(62)

func _initialize() -> void:
	# 底盘、轮拱之间的门板、引擎盖和货斗
	box(0, 0.48, 0, 4.38, 0.28, 1.34, DARK)
	box(0, 0.82, 0, 4.4, 0.2, 1.8, PAINT)
	box(0, 0.58, 0, 1.86, 0.29, 1.8, PAINT)
	box(0.9, 0.96, 0, 2.6, 0.1, 1.78, PAINT)
	box(-1.38, 0.93, 0, 1.45, 0.04, 1.64, DARK)
	box(-2.16, 1.04, 0, 0.08, 0.24, 1.78, PAINT)
	box(-2.21, 1.08, 0, 0.03, 0.05, 0.3, DARK)
	box(-0.62, 1.07, 0, 0.08, 0.3, 1.74, PAINT)
	box(0.08, 1.78, 0, 1.54, 0.09, 1.81, TRIM)
	box(0.89, 1.05, 0, 0.4, 0.13, 1.71, DARK)
	box(2.21, 0.83, 0, 0.04, 0.31, 0.94, DARK)
	for i in 4: box(2.24, 0.73+i*0.065, 0, 0.02, 0.018, 0.9, STEEL)
	for d: float in [-1,1]:
		box(d*2.14, 0.51, 0, 0.26, 0.18, 1.88, STEEL)
		box(d*1.96, 0.64, 0, 0.46, 0.18, 1.79, PAINT)
		box(-1.38, 1.04, d*0.86, 1.5, 0.24, 0.08, PAINT)
		box(0, 0.85, d*0.904, 4.38, 0.07, 0.015, TRIM)
		box(-0.42, 0.965, d*0.9, 0.21, 0.04, 0.04, STEEL)
		box(-0.59, 1.39, d*0.84, 0.13, 0.76, 0.09, TRIM)
		s.tube(Vector3(1.13,1,d*0.85), Vector3(0.76,1.76,d*0.84), 0.047,0.047,8,S.METAL,TRIM)
		box(0.92, 1.2, d*0.99, 0.1, 0.16, 0.21, DARK)
		box(0.86, 1.2, d*0.99, 0.025, 0.13, 0.18, STEEL)
		box(-0.36, 1.14, d*0.43, 0.15, 0.54, 0.64, Color("724839"))
		box(-0.36, 1.49, d*0.43, 0.15, 0.18, 0.32, Color("724839"))
		box(2.21, 0.85, d*0.67, 0.04, 0.28, 0.36, DARK)
		lens(Vector3(2.24,0.85,d*0.67), Vector3.RIGHT, 0.115, Color("fff0cc"))
		lens(Vector3(-2.22,0.83,d*0.76), Vector3.LEFT, 0.083, Color("ed3020"))
	save_mesh("车身")
	s.tube(Vector3(0,0,-0.115),Vector3(0,0,0.115),0.35,0.35,32,S.PLAIN,Color("19191b"),true)
	for d: float in [-1,1]:
		s.tube(Vector3.ZERO,Vector3(0,0,d*0.12),0.21,0.21,24,S.METAL,STEEL,true)
		for i in 6:
			var a := Vector3(cos(i*TAU/6),sin(i*TAU/6),0)*0.135
			s.tube(a,a+Vector3(0,0,d*0.125),0.038,0.038,8,S.PLAIN,DARK,true)
	save_mesh("轮")
	var ring := []
	for i in 25: ring.append(Vector3(0,cos(i*TAU/24),sin(i*TAU/24))*0.18)
	s.path(ring,0.018,6,S.PLAIN,DARK)
	box(0,0,0,0.04,0.04,0.35,DARK)
	box(0,-0.09,0,0.04,0.18,0.04,DARK)
	box(0,0,0,0.08,0.09,0.12,DARK)
	save_mesh("方向盘")
	quit()

func box(x: float,y: float,z: float,w: float,h: float,l: float,c: Color) -> void:
	s.box(x-w/2,y-h/2,z-l/2,x+w/2,y+h/2,z+l/2,S.METAL,c)

func lens(o: Vector3,n: Vector3,r: float,c: Color) -> void:
	var u := n.cross(Vector3.UP)
	for i in 20:
		s.v(o,n,c,S.GLOW,0.8)
		for j in [i,i+1]:
			var a: float = j*TAU/20
			s.v(o+(u*cos(a)+Vector3.UP*sin(a))*r,n,c,S.GLOW,0.8)

func save_mesh(part: String) -> void:
	var err := ResourceSaver.save(s.mesh(),"res://资源/网格/物件_皮卡_%s.res" % part,ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	s = Shaper.new(62)
