extends RefCounted
## 通用厂房：壳子一样，换里头的线。这里只管画，会动的东西和人在 厂子.gd。
## 坐标是厂子自己的：原点在大门正中，+Z 朝马路。厂房 x -22 到 22、z -50 到 -20。
##   临街一溜 z -26 到 -20：参观廊 x -22 到 -5、门厅 -5 到 1、更衣室 1 到 10、办公室 10 到 22
##   车间 x -22 到 8，库房 x 8 到 22，都在 z -50 到 -26；装车口在库房东墙，院子从东边绕过去
const Space := preload("res://脚本/制造业空间.gd")
const Entity := preload("res://脚本/制造业实体.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const SceneArt := preload("res://脚本/制造业场景.gd")
const F := 0.06
const H := 7.4
const LINE := -31.0        # 流水线当中
const TOP := 0.9           # 皮带多高
const PALE := Color("e4e6e3")
const STEEL := Color("b4babd")
const DARK := Color("33393d")
const WARN := Color("e9b93a")
const CARD := Color("b98f5f")
const DOCK := Vector2(-44,-40)
const GAP := Vector2(-46,-39)      # 车间通库房的门洞
const HOPPER := Vector3(-18,F,LINE)
const RAW := Vector3(-19.6,F,-37)
const NOZZLES := [-13.4,-12.7,-12.0,-11.3]
const PANEL := Vector3(-10.0,F,-29.9)
const BENCHES := [-17.0,-12.0,-7.0]
const BENCH_Z := -47.0
const TABLE := Rect2(-14.4,-40.4,4.8,1.5)
const PALLET := Vector3(2.8,F,-42.5)
const BAYS := [Vector3(18.4,F,-47.4),Vector3(18.4,F,-42.2),Vector3(18.4,F,-37.0)]
const OUTLET := Vector3(5.7,F+0.75,LINE)

## 老远就看得见的那一层，开场就搭
static func shell(s: Shaper, tint: Color, make := "") -> void:
	var theme := SceneArt.profile(make)
	s.solid_box(-26,-0.3,-56,40,F,-1.2,Shaper.CONCRETE,Color("8c8b85"))
	s.box(-4,-0.3,-1.2,4,F-0.02,1.0,Shaper.CONCRETE,Color("7f7e78"))
	for q in [[26.5,-46.4,34.5,-46.3],[26.5,-37.8,34.5,-37.7]]: s.box(q[0],F,q[1],q[2],F+0.006,q[3],Shaper.PLAIN,WARN)
	for x: float in [-3.8,3.7]: s.box(x,F,-19,x+0.1,F+0.006,-1.4,Shaper.PLAIN,WARN)
	var mat: int = theme.wall
	var up := []   # 高窗
	for k in 9: up.append([-20.6+k*4.7,-17.6+k*4.7,4.5,6.2])
	s.wall_x(-22,22,-20,0.24,F,3.9,[[-20,-7,1.0,2.6],[-3.2,-0.8,F,2.6],[12,13.3,F,2.4],[14.6,18.8,1.0,2.4]],mat,theme.low)   # 门窗和高窗左右交错，分两截砌
	s.wall_x(-22,22,-20,0.24,3.9,H,up,theme.upper,theme.high)
	s.wall_x(-22,22,-50,0.24,F,H,up,theme.upper,theme.high)
	s.wall_z(-50,-20,-22,0.24,F,H,[[-47,-41,4.5,6.2],[-38,-32,4.5,6.2]],mat,theme.low)
	s.wall_z(-50,-20,22,0.24,F,H,[[DOCK.x,DOCK.y,F,3.3],[-36,-30,4.5,6.2]],mat,theme.low)
	for q in up:
		for z: float in [-20,-50]: _pane(s,Vector3(q[0],q[2],z),Vector3(q[1],q[3],z),Vector3(0,0,1 if z>-30 else -1))
	for q in [[-20,-7,1.0,2.6],[14.6,18.8,1.0,2.4]]: _pane(s,Vector3(q[0],q[2],-20),Vector3(q[1],q[3],-20),Vector3.BACK,true)
	for q in [[-47,-41],[-38,-32]]: _side(s,-22,q[0],q[1],4.5,6.2,Vector3.LEFT)
	_side(s,22,-36,-30,4.5,6.2,Vector3.RIGHT)
	# 腰线、檐口、屋顶
	for q in [[-22.16,-20,22.16,-19.84],[-22.16,-50.16,22.16,-50]]: s.box(q[0],3.5,q[1],q[2],4.1,q[3],Shaper.INDUSTRIAL_PAINT,tint)
	for x: float in [-22.16,22]: s.box(x,3.5,-50.1,x+0.16,4.1,-19.9,Shaper.INDUSTRIAL_PAINT,tint)
	s.solid_box(-22.3,H,-50.3,22.3,H+0.25,-19.7,Shaper.CORRUGATED,theme.roof_color)
	s.box(-22.4,H-0.1,-19.75,22.4,H+0.95,-19.5,Shaper.INDUSTRIAL_PAINT,tint)
	SceneArt.roof(s,make,tint)
	# 门廊、装车口雨棚、车挡
	s.box(-4.4,3.0,-19.9,0.4,3.2,-17.6,Shaper.INDUSTRIAL_PAINT,tint)
	for x: float in [-4.2,0.1]: s.solid_box(x,F,-17.9,x+0.12,3.0,-17.78,Shaper.METAL,STEEL)
	s.box(22,3.7,DOCK.x-0.6,25,3.85,DOCK.y+0.6,Shaper.INDUSTRIAL_PAINT,tint)
	for z: float in [DOCK.x-0.35,DOCK.y+0.05]: s.solid_box(22.1,F,z,22.4,F+0.9,z+0.3,Shaper.INDUSTRIAL_PAINT,WARN)
	# 职工车棚
	for k in 5: s.box(-25+k*2.4,F,-14.1,-24.94+k*2.4,2.3,-14.04,Shaper.METAL,DARK)
	s.box(-25.4,2.3,-15.6,-14.9,2.36,-12.4,Shaper.CORRUGATED,tint)

static func _pane(s: Shaper, a: Vector3, b: Vector3, n: Vector3, bars := false) -> void:
	s.glass(a,Vector3(b.x,a.y,a.z),b,Vector3(a.x,b.y,a.z),n)
	s.col(a.x,a.y,a.z-0.05,b.x,b.y,a.z+0.05)
	var k := maxi(2,roundi((b.x-a.x)/(1.6 if bars else 1.5)))
	for i in k+1:
		var x := lerpf(a.x,b.x-0.06,i/float(k))
		s.box(x,a.y,a.z-0.06,x+0.06,b.y,a.z+0.06,Shaper.CHROME,STEEL)
	for y: float in [a.y-0.03,b.y-0.03]: s.box(a.x,y,a.z-0.08,b.x,y+0.06,a.z+0.08,Shaper.CHROME,STEEL)

static func _side(s: Shaper, x: float, z0: float, z1: float, y0: float, y1: float, n: Vector3) -> void:
	s.glass(Vector3(x,y0,z0),Vector3(x,y0,z1),Vector3(x,y1,z1),Vector3(x,y1,z0),n)
	s.col(x-0.05,y0,z0,x+0.05,y1,z1)
	for i in 5: s.box(x-0.06,y0,lerpf(z0,z1-0.06,i/4.0),x+0.06,y1,lerpf(z0,z1-0.06,i/4.0)+0.06,Shaper.CHROME,STEEL)

## 走近了才搭：隔墙、地面、灯带、更衣柜、办公桌
static func rooms(s: Shaper, lamps: Shaper, tint: Color, make: String) -> void:
	var theme := SceneArt.profile(make)
	var wall: Color = theme.inside
	s.box(-21.9,F,-26,21.9,F+0.01,-20.1,Shaper.FLOOR_TILE,Color("d8d6cc"))
	s.wall_x(-22,22,-26,0.2,F,H,[[-21,-6,0.95,2.7],[-3.2,-0.8,F,2.4]],Shaper.INDUSTRIAL_PAINT,wall)
	_pane(s,Vector3(-21,0.95,-26),Vector3(-6,2.7,-26),Vector3.BACK,true)
	s.solid_box(-21.9,3.25,-25.9,21.9,3.4,-20.1,Shaper.PLASTER,wall)
	s.wall_z(-25.9,-20.1,-5,0.14,F,3.25,[[-24.6,-22.4,F,2.4]],Shaper.INDUSTRIAL_PAINT,wall)
	s.wall_z(-25.9,-20.1,1,0.14,F,3.25,[[-24.2,-22.6,F,2.4]],Shaper.INDUSTRIAL_PAINT,wall)
	s.wall_z(-25.9,-20.1,10,0.14,F,3.25,[[-23.8,-22.6,F,2.4]],Shaper.INDUSTRIAL_PAINT,wall)
	s.wall_z(-49.9,-26.1,8,0.2,F,H,[[GAP.x,GAP.y,F,4.2]],Shaper.INDUSTRIAL_PAINT,wall)
	s.box(-21.9,F,-26.12,7.9,1.1,-26.1,Shaper.INDUSTRIAL_PAINT,tint.lightened(0.35))
	for k in 12: s.box(8.02,2.7,GAP.x+0.05+k*0.58,8.06,4.2,GAP.x+0.55+k*0.58,Shaper.FROST,Color("d9e7e2"))   # 门洞上头的软帘
	# 走道线
	for q in [[-15.8,-34.6,7,-34.5],[-15.8,-37.2,7,-37.1],[4.9,-46,5.0,-37.2],[-2,-44.9,8,-44.8]]: s.box(q[0],F+0.008,q[1],q[2],F+0.014,q[3],Shaper.PLAIN,WARN)
	for b: Vector3 in BAYS:
		for q in [[-0.85,-0.85,0.85,-0.77],[-0.85,0.77,0.85,0.85],[-0.85,-0.85,-0.77,0.85],[0.77,-0.85,0.85,0.85]]: s.box(b.x+q[0],F+0.008,b.z+q[1],b.x+q[2],F+0.016,b.z+q[3],Shaper.PLAIN,WARN)
	# 车间桁架改为真实梁柱，车间的发光灯管在厂子.gd 随电闸控制。
	Space.trusses(s,make,tint)
	for x: float in [-17,-10,-2,5.5,16]: Parts.lit(lamps,x-0.6,3.2,-23.2,x+0.6,3.24,-22.8,Color("fff4e0"),1.6)
	# 更衣室：柜子、长凳、洗手池
	for i in 9:
		var x := 1.4+i*0.66
		s.solid_box(x,F,-25.85,x+0.63,F+1.85,-25.35,Shaper.INDUSTRIAL_PAINT,tint.lightened(0.45))
		s.box(x+0.03,F+0.06,-25.35,x+0.6,F+1.8,-25.335,Shaper.INDUSTRIAL_PAINT,tint.lightened(0.55))
		s.box(x+0.5,F+0.95,-25.335,x+0.53,F+1.1,-25.31,Shaper.CHROME,STEEL)
	s.solid_box(3.6,F+0.4,-22.2,7.6,F+0.46,-21.8,Shaper.WOOD,Color("a87a4c"))
	for x: float in [3.8,7.3]: s.box(x,F,-22.15,x+0.08,F+0.4,-21.85,Shaper.METAL,DARK)
	s.col(7.8,F+0.75,-20.6,9.7,F+0.9,-20.12)
	for z: float in [-20.6,-20.19]: s.box(7.8,F+0.77,z,9.7,F+0.90,z+0.07,Shaper.CERAMIC,Color("e5e9e6"))
	for x: float in [7.80,8.715,9.63]: s.box(x,F+0.77,-20.53,x+.07,F+.90,-20.19,Shaper.CERAMIC,Color("e9edeb"))
	for x: float in [8.25,9.17]:
		var bottom := [Vector3(x-.28,F+.765,-20.45),Vector3(x+.28,F+.765,-20.45),Vector3(x+.28,F+.765,-20.27),Vector3(x-.28,F+.765,-20.27)]
		var rim := [Vector3(x-.40,F+.89,-20.53),Vector3(x+.40,F+.89,-20.53),Vector3(x+.40,F+.89,-20.19),Vector3(x-.40,F+.89,-20.19)]
		s.quad(bottom[0],bottom[1],bottom[2],bottom[3],Vector3.UP,Shaper.CERAMIC,Color("bdcfce"))
		for i in 4:
			var j := (i+1)%4
			var n: Vector3 = (Vector3(x,F+.91,-20.36)-(bottom[i]+bottom[j])*0.5).normalized()
			s.quad(bottom[i],bottom[j],rim[j],rim[i],n,Shaper.CERAMIC,Color("d9e2de"))
		s.lathe(Vector3(x,F+.768,-20.36),[[.042,0],[.042,.008],[.025,.008],[.025,0]],24,Shaper.INDUSTRIAL_STEEL,STEEL)
		s.path([Vector3(x,F+.75,-20.36),Vector3(x,F+.50,-20.36),Vector3(x,F+.46,-20.15)],.028,12,Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [8.2,9.2]: s.path([Vector3(x,F+1.25,-20.13),Vector3(x,F+1.25,-20.36),Vector3(x,F+1.15,-20.38)],0.016,6,Shaper.CHROME,STEEL)
	s.box(7.9,F+1.35,-20.14,9.6,F+2.1,-20.125,Shaper.CHROME,Color("d5e0e4"))
	# 办公室：桌子、文件柜、暖壶、生产板
	s.solid_box(15.3,F+0.7,-23.6,18.7,F+0.76,-22.8,Shaper.WOOD,Color("a87a4c"))
	for x: float in [15.35,18.0]: s.solid_box(x,F,-23.55,x+0.6,F+0.7,-22.85,Shaper.WOOD,Color("8d6440"))
	s.box(17.5,F+0.76,-23.4,18.1,F+0.78,-23.0,Shaper.PLAIN,Color("f4f2ea"))
	s.lathe(Vector3(15.7,F+0.76,-23.2),[[0.05,0],[0.05,0.1],[0,0.1]],14,Shaper.GLOSS,Color("e9ecec"))
	s.box(16.76,F+0.36,-24.7,17.24,F+0.42,-24.2,Shaper.CLOTH,DARK)
	s.box(16.76,F+0.42,-24.78,17.24,F+0.95,-24.7,Shaper.CLOTH,DARK)
	s.tube(Vector3(17,F,-24.45),Vector3(17,F+0.36,-24.45),0.03,0.03,8,Shaper.METAL,DARK)
	for i in 3: s.solid_box(20.6,F,-25.6+i*0.95,21.8,F+1.9,-24.7+i*0.95,Shaper.INDUSTRIAL_PAINT,Color("9fb0ac"))
	s.box(11.2,1.3,-25.89,14.6,2.6,-25.86,Shaper.GLOSS,Color("f6f7f5"))
	# 参观廊扶手
	s.box(-21,F+0.98,-25.6,-6,F+1.03,-25.55,Shaper.CHROME,STEEL)
	for k in 8: s.box(-20.8+k*2.08,F,-25.6,-20.76+k*2.08,F+0.98,-25.56,Shaper.CHROME,STEEL)
	# 电闸箱、灭火器
	s.box(7.68,F+1.1,-36.4,7.9,F+1.9,-35.7,Shaper.INDUSTRIAL_PAINT,Color("8f979a"))
	s.box(7.66,F+1.65,-36.15,7.69,F+1.8,-35.95,Shaper.PLAIN,WARN)
	for z: float in [-28,-48]: s.lathe(Vector3(7.7,F,z),[[0.08,0],[0.08,0.42],[0.03,0.5],[0.03,0.56],[0,0.57]],12,Shaper.GLOSS,Color("cf2a22"))
	# 库房货架
	for z: float in [-49.7,-28.0]:
		for x in 5: s.box(9.2+x*2.8,F,z,9.28+x*2.8,F+3.9,z+0.08,Shaper.METAL,Color("2f62a8"))
		for y: float in [0.1,1.4,2.7]: s.solid_box(9.2,F+y,z,20.5,F+y+0.08,z+1.0,Shaper.METAL,Color("e07b2a"))
	Space.staff(s,tint)

## 流水线和各家的大件
static func line(s: Shaper, lamps: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	var y := F+TOP
	s.box(-19,y-0.09,LINE-0.36,5,y-0.012,LINE+0.36,Shaper.PLAIN,Color("2a2c30") if p.make in ["砌块","轴","木板"] else Color("dfe6e4"))
	for z: float in [-0.44,0.36]: s.box(-19,y-0.16,LINE+z,5,y+0.05,LINE+z+0.08,Shaper.CHROME,STEEL)
	for i in 13:
		var x := -18.7+i*1.95
		for z: float in [-0.4,0.32]: s.box(x-0.03,F,LINE+z,x+0.03,y-0.12,LINE+z+0.06,Shaper.CHROME,STEEL)
	s.col(-19,F,LINE-0.44,5,y,LINE+0.44)
	# 进料的斗
	s.hexa([Vector3(-18.6,y,LINE-0.3),Vector3(-17.4,y,LINE-0.3),Vector3(-17.4,y,LINE+0.3),Vector3(-18.6,y,LINE+0.3),Vector3(-19,y+0.6,LINE-0.6),Vector3(-17,y+0.6,LINE-0.6),Vector3(-17,y+0.6,LINE+0.6),Vector3(-19,y+0.6,LINE+0.6)],Shaper.METAL,tint)
	# 主机：四根柱子托着机头，底下四个嘴
	for x: float in [-14.2,-10.7]:
		for z: float in [-0.75,0.63]: s.box(x,F,LINE+z,x+0.12,F+2.0,LINE+z+0.12,Shaper.CHROME,STEEL)
	s.box(-14.3,F+1.9,LINE-0.8,-10.5,F+2.75,LINE+0.8,Shaper.INDUSTRIAL_PAINT,tint)
	s.box(-14.32,F+2.2,LINE+0.8,-10.48,F+2.45,LINE+0.82,Shaper.PLAIN,PALE)
	s.lathe(Vector3(-12.4,F+2.75,LINE),[[0.5,0],[0.5,0.7],[0.3,0.95],[0.08,1.0],[0.08,2.4]],18,Shaper.CHROME,STEEL)
	s.box(-14.2,F+1.35,LINE-0.78,-10.6,F+1.9,LINE-0.74,Shaper.FROST,Color("dfe9ec"))
	Parts.lit(lamps,-13.42,3.25,-29.69,-11.38,3.28,-29.47,Color("f6f9ff"),1.9)
	# 控制台
	s.solid_box(PANEL.x-0.35,F,PANEL.z-0.2,PANEL.x+0.35,F+0.95,PANEL.z+0.15,Shaper.INDUSTRIAL_PAINT,PALE)
	s.box(PANEL.x-0.35,F+0.95,PANEL.z-0.2,PANEL.x+0.35,F+1.85,PANEL.z-0.1,Shaper.INDUSTRIAL_PAINT,PALE)
	# 检验台的灯、线尾的接货台
	for x: float in [-7.6,1.6]: s.box(x,F,LINE-0.62,x+0.06,F+2.2,LINE-0.56,Shaper.CHROME,STEEL)
	s.box(-7.6,F+2.14,LINE-0.62,1.66,F+2.2,LINE-0.2,Shaper.CHROME,STEEL)
	Parts.lit(lamps,-7.4,F+2.1,LINE-0.45,1.5,F+2.14,LINE-0.3,Color("f6f9ff"),2.2)
	s.solid_box(5.1,F,LINE-0.5,6.4,F+0.75,LINE+0.5,Shaper.CHROME,STEEL)
	s.solid_box(-3.4,F,LINE+0.62,-2.6,F+0.6,LINE+1.2,Shaper.PLAIN,Color("b8362c"))   # 次品筐
	s.box(-3.34,F+0.4,LINE+0.68,-2.66,F+0.605,LINE+1.14,Shaper.PLAIN,Color("5e1d18"))
	# 三台机台的床子
	for x: float in BENCHES: bench(s,lamps,x,BENCH_Z,tint)
	# 刷喷的台子
	if p.has("coat"):
		var t := TABLE
		s.solid_box(t.position.x,F+0.72,t.position.y,t.end.x,F+0.8,t.end.y,Shaper.METAL,STEEL)
		for x: float in [t.position.x+0.1,t.end.x-0.2]:
			for z: float in [t.position.y+0.1,t.end.y-0.2]: s.box(x,F,z,x+0.1,F+0.72,z+0.1,Shaper.METAL,DARK)
	_big(s,p.make,tint)

static func bench(s: Shaper, lamps: Shaper, x: float, z: float, tint: Color) -> void:
	s.solid_box(x-0.9,F,z-0.4,x+0.9,F+0.9,z+0.4,Shaper.INDUSTRIAL_PAINT,PALE)
	s.box(x-0.95,F+0.9,z-0.45,x+0.95,F+0.95,z+0.45,Shaper.INDUSTRIAL_STEEL,STEEL)
	s.box(x-0.9,F+0.3,z+0.4,x+0.9,F+0.4,z+0.405,Shaper.PLAIN,tint)
	s.solid_box(x-0.95,F+0.95,z-0.75,x+0.95,F+2.0,z-0.45,Shaper.INDUSTRIAL_PAINT,tint)
	Parts.lit(lamps,x-0.6,F+1.95,z-0.42,x+0.6,F+1.99,z-0.3,Color("fff4dc"),2.0)

static func _big(s: Shaper, make: String, tint: Color) -> void:
	match make:
		"奶","药板":
			for k in 3:
				var o := Vector3(0.8+k*2.6,F,-48.4)
				s.lathe(o,[[0.7,0.5],[0.95,0.7],[0.95,3.6],[0.6,4.0],[0.12,4.1],[0.12,4.4],[0,4.4]],22,Shaper.CHROME,Color("d5dbdd"))
				for d: Vector2 in [Vector2(0.6,0.6),Vector2(-0.6,0.6),Vector2(0.6,-0.6),Vector2(-0.6,-0.6)]: s.box(o.x+d.x-0.05,F,o.z+d.y-0.05,o.x+d.x+0.05,F+0.7,o.z+d.y+0.05,Shaper.CHROME,STEEL)
				s.col(o.x-0.9,F,o.z-0.9,o.x+0.9,4,o.z+0.9)
			s.path([Vector3(0.8,F+4.4,-48.4),Vector3(0.8,F+5.2,-48.4),Vector3(-12.4,F+5.2,-48.4),Vector3(-12.4,F+5.2,LINE),Vector3(-12.4,F+4.4,LINE)],0.07,8,Shaper.CHROME,STEEL)
		"月饼":
			s.solid_box(0,F,-49.6,7,F+1.9,-47.4,Shaper.CHROME,STEEL)
			for k in 4: Parts.lit(s,0.5+k*1.65,F+0.8,-47.4,1.6+k*1.65,F+1.2,-47.37,Color("ff8a3a"),2.4)
			s.path([Vector3(3.5,F+1.9,-48.5),Vector3(3.5,H-0.1,-48.5)],0.2,10,Shaper.METAL,STEEL)
		"毛衣":
			for k in 9: for y: float in [0.3,0.9,1.5]: s.lathe(Vector3(0.4+k*0.75,F+y,-48.6),[[0.2,0],[0.12,0.42],[0.04,0.45],[0,0.45]],12,Shaper.WOOL,[Color("efe6d4"),Color("a5503f"),Color("5a6f8c"),Color("c9a45c")][(k+int(y*2))%4])
			for y: float in [0.24,0.84,1.44]: s.solid_box(0,F+y,-49,6.8,F+y+0.05,-48.2,Shaper.METAL,STEEL)
		"木板":
			for k in 4: for j in 7: s.box(0.2+k*1.7,F+0.1+j*0.09,-49.4,1.7+k*1.7,F+0.17+j*0.09,-47.4,Shaper.WOOD,[Color("c79a62"),Color("a97743"),Color("d9b982"),Color("8a5a34")][k])
			s.col(0.2,F,-49.4,7,F+0.8,-47.4)
			s.path([Vector3(-12,F+2.0,-47.6),Vector3(-12,F+4.6,-47.6),Vector3(4,F+4.6,-48.4),Vector3(4,H-0.1,-48.4)],0.18,10,Shaper.METAL,STEEL)
		"砌块":
			for x: float in [1.5,5]:
				s.lathe(Vector3(x,F+1.4,-48.3),[[0.25,0],[1.1,1.1],[1.1,4.2],[0.2,4.6],[0,4.6]],18,Shaper.METAL,tint.lightened(0.2))
				for d: Vector2 in [Vector2(0.8,0.8),Vector2(-0.8,0.8),Vector2(0.8,-0.8),Vector2(-0.8,-0.8)]: s.solid_box(x+d.x-0.07,F,-48.3+d.y-0.07,x+d.x+0.07,F+2.8,-48.3+d.y+0.07,Shaper.METAL,DARK)
		"轴":
			for z: float in [-49.4,-27.0]: s.box(-21.8,F+5.7,z,7.8,F+5.95,z+0.25,Shaper.METAL,WARN)   # 行车
			s.box(1.6,F+5.95,-49.4,2.4,F+6.4,-26.8,Shaper.METAL,WARN)
			s.tube(Vector3(2,F+5.95,-40),Vector3(2,F+3.6,-40),0.02,0.02,6,Shaper.METAL,DARK)
			s.box(1.8,F+3.3,-40.15,2.2,F+3.6,-39.85,Shaper.METAL,WARN)
			for k in 12: s.tube(Vector3(0.4,F+0.3+(k/4)*0.2,-49.2+(k%4)*0.24),Vector3(6.4,F+0.3+(k/4)*0.2,-49.2+(k%4)*0.24),0.09,0.09,12,Shaper.METAL,Color("7c8286"),true)
			s.col(0.4,F,-49.4,6.4,F+0.9,-48.3)
		"书":
			for k in 4:
				s.tube(Vector3(0.9+k*1.7,F+0.62,-49.2),Vector3(0.9+k*1.7,F+0.62,-47.8),0.62,0.62,22,Shaper.PLAIN,Color("f1ede2"),true)
				s.tube(Vector3(0.9+k*1.7,F+0.62,-49.22),Vector3(0.9+k*1.7,F+0.62,-47.78),0.1,0.1,12,Shaper.PLAIN,CARD,true)
			s.col(0.3,F,-49.2,6.7,F+1.2,-47.8)
		"电路板":
			for y: float in [0.3,0.9,1.5,2.1]:
				s.solid_box(0,F+y,-49.4,7,F+y+0.04,-48.5,Shaper.METAL,STEEL)
				for k in 13: s.box(0.1+k*0.53,F+y+0.04,-49.2,0.5+k*0.53,F+y+0.3,-48.6,Shaper.GLOSS,[Color("3b69b0"),Color("d9a52e"),Color("b3423a")][(k+int(y*3))%3])

# ───────── 小件。正中在原点，底在 y 0 ─────────
static var _made := {}
static func piece(make: String, bad := 0) -> Mesh:
	var key := make+str(bad)
	if not _made.has(key):
		var s := Shaper.quick()
		_piece(s,make,bad)
		_made[key] = s.mesh()
	return _made[key]

## bad：0 好的，1、2 两种毛病
static func _piece(s: Shaper, make: String, bad: int) -> void:
	Entity.piece(s,make,bad)

## 上料的原料：两手抱得动的一件
static func raw(make: String) -> Mesh:
	var key := "料"+make
	if _made.has(key): return _made[key]
	var s := Shaper.quick()
	match make:
		"奶":
			s.box(-0.3,0,-0.2,0.3,0.02,0.2,Shaper.PLAIN,Color("2f7fc0"))
			for i in 8: s.lathe(Vector3(-0.21+(i%4)*0.14,0.02,-0.09+(i/4)*0.18),[[0.046,0],[0.052,0.01],[0.055,0.022],[0.055,0.17],[0.05,0.187],[0.028,0.224],[0.022,0.24],[0.022,0.27]],22,Shaper.INDUSTRIAL_POLYMER,Color("eef3f4"))
		"毛衣":
			for i in 6: s.lathe(Vector3(-0.2+(i%3)*0.2,0,-0.1+(i/3)*0.2),[[0.09,0],[0.07,0.3],[0.02,0.32],[0,0.32]],12,Shaper.WOOL,Color("a5503f") if i%2 else Color("efe6d4"))
		"木板":
			for j in 3: s.box(-0.5,j*0.045,-0.14,0.5,j*0.045+0.04,0.14,Shaper.WOOD,Color("c99a5e").darkened(0.06*j))
		"轴":
			for j in 3: s.tube(Vector3(-0.45,0.05+0.08*(j/2),-0.05+0.1*(j%2)),Vector3(0.45,0.05+0.08*(j/2),-0.05+0.1*(j%2)),0.045,0.045,14,Shaper.METAL,Color("7c8286"),true)
		"书":
			for j in 5: s.box(-0.32,j*0.05,-0.23,0.32,j*0.05+0.046,0.23,Shaper.PLAIN,Color("f4f0e6").darkened(0.05*(j%2)))
		_:
			for side: float in [-1,1]:   # 鼓肚子的袋子
				s.quad(Vector3(-0.2,0.03,0.16),Vector3(0.2,0.03,0.16),Vector3(0.2,0.25,0.16),Vector3(-0.2,0.25,0.16),Vector3.BACK,Shaper.CLOTH,Color("d9d2c0")) if side>0 else null
			s.ell(Vector3(0,0.14,0),Vector3(0.36,0.14,0.22),16,8,Shaper.CLOTH,Color("e6dcc4") if make=="月饼" else Color("b9b4a6"))
			s.box(-0.14,0.272,-0.09,0.14,0.283,0.09,Shaper.PLAIN,Color("c8622a") if make=="月饼" else Color("3f6f9c"))
	Entity.raw_detail(s,make)
	_made[key] = s.mesh()
	return _made[key]

static func carton(tint: Color) -> Mesh:
	var key := "箱"+tint.to_html()
	if _made.has(key): return _made[key]
	var s := Shaper.quick()
	Entity.carton(s,tint)
	_made[key] = s.mesh()
	return _made[key]

static func pallet() -> Mesh:
	if _made.has("栈板"): return _made["栈板"]
	var s := Shaper.quick()
	Entity.pallet(s)
	_made["栈板"] = s.mesh()
	return _made["栈板"]

## 机台上走的那一截
static func tool(make: String) -> Mesh:
	var s := Shaper.quick()
	match make:
		"毛衣":
			s.box(-0.05,0.28,-0.4,0.09,0.4,0.05,Shaper.GLOSS,Color("e8e6df"))
			s.box(-0.03,0.1,-0.03,0.05,0.3,0.04,Shaper.GLOSS,Color("e8e6df"))
			s.tube(Vector3(0.01,0.1,0),Vector3(0.01,0.03,0),0.006,0.004,6,Shaper.CHROME,STEEL)
		"木板":
			s.tube(Vector3(0,0.12,-0.01),Vector3(0,0.12,0.01),0.17,0.17,28,Shaper.CHROME,Color("d9dddf"),true)
			s.box(-0.12,0.2,-0.05,0.12,0.36,0.05,Shaper.INDUSTRIAL_PAINT,Color("d2452e"))
		"轴":
			s.box(-0.05,0.02,0.1,0.05,0.16,0.3,Shaper.METAL,Color("4b5054"))
			s.box(-0.015,0.08,0.02,0.015,0.12,0.12,Shaper.CHROME,Color("e6c24a"))
		"书":
			s.box(-0.02,0.05,-0.3,0.02,0.42,0.3,Shaper.CHROME,Color("dfe3e5"))
			s.box(-0.06,0.42,-0.32,0.06,0.52,0.32,Shaper.INDUSTRIAL_PAINT,DARK)
		_:
			s.lathe(Vector3(0,0.06,0),[[0.1,0],[0.1,0.05],[0.03,0.08],[0.03,0.4]],16,Shaper.CHROME,STEEL)
	Entity.moving_head(s,make)
	return s.mesh()

## 机台上摆的料
static func blank(make: String) -> Mesh:
	var s := Shaper.quick()
	match make:
		"月饼": pass  # Entity.blank_detail draws the fully shaped blank.
		"毛衣": s.box(-0.66,0,-0.2,0.66,0.03,0.2,Shaper.WOOL,Color("a5503f"))
		"木板": s.box(-0.66,0,-0.2,0.66,0.032,0.2,Shaper.WOOD,Color("c99a5e"))
		"轴": s.tube(Vector3(-0.66,-0.012,0),Vector3(0.66,-0.012,0),0.045,0.045,18,Shaper.METAL,Color("8d9498"),true)
		"书": s.box(-0.66,0,-0.2,0.66,0.032,0.2,Shaper.PLAIN,Color("f3efe4"))
		_: s.box(-0.66,0,-0.2,0.66,0.02,0.2,Shaper.GLOSS,Color("1f6b45"))
	Entity.blank_detail(s,make)
	return s.mesh()

## 刷喷时手里拿的
static func wand(make: String) -> Mesh:
	var s := Shaper.quick()
	match make:
		"毛衣":
			s.hexa([Vector3(-0.06,0,-0.13),Vector3(0.06,0,-0.13),Vector3(0.06,0,0.09),Vector3(-0.06,0,0.09),Vector3(-0.045,0.05,-0.08),Vector3(0.045,0.05,-0.08),Vector3(0.045,0.05,0.09),Vector3(-0.045,0.05,0.09)],Shaper.CHROME,STEEL)
			s.path([Vector3(0,0.05,-0.05),Vector3(0,0.12,-0.04),Vector3(0,0.12,0.07),Vector3(0,0.05,0.08)],0.016,8,Shaper.PLAIN,DARK)
		"砌块":
			s.tube(Vector3(0,0.05,0.2),Vector3(0,0.05,-0.12),0.02,0.02,10,Shaper.PLAIN,Color("3c8f4a"),true)
			s.tube(Vector3(0,0.05,-0.12),Vector3(0,0.05,-0.24),0.03,0.02,12,Shaper.CHROME,Color("d9a53a"),true)
		_:
			s.box(-0.015,-0.06,0.02,0.015,0.05,0.07,Shaper.PLAIN,DARK)
			s.tube(Vector3(0,0.07,0.08),Vector3(0,0.07,-0.16),0.02,0.014,10,Shaper.CHROME,STEEL,true)
			s.lathe(Vector3(0,0.09,0),[[0.03,0],[0.05,0.03],[0.05,0.12],[0,0.13]],12,Shaper.CHROME,STEEL)
	return s.mesh()

## 奶罐车，车头朝 +Z
static func tanker() -> MeshInstance3D:
	var s := Shaper.quick()
	s.box(-1.1,0.6,-3.6,1.1,0.8,3.4,Shaper.METAL,DARK)
	s.tube(Vector3(0,1.85,-3.6),Vector3(0,1.85,1.2),1.05,1.05,26,Shaper.CHROME,Color("dfe4e6"),true)
	for z: float in [-2.6,-1.2,0.2]: s.tube(Vector3(0,1.85,z),Vector3(0,1.85,z+0.08),1.08,1.08,26,Shaper.CHROME,STEEL)
	s.box(-1.1,0.75,1.5,1.1,2.7,3.4,Shaper.CAR_PAINT,Color("eef2f4"))
	s.box(-0.95,1.65,3.4,0.95,2.5,3.43,Shaper.GLOSS,Color("22303a"))
	for x: float in [-1.12,1.1]: s.box(x,1.65,2.2,x+0.02,2.4,3.2,Shaper.GLOSS,Color("22303a"))
	for x: float in [-0.8,0.6]: Parts.lit(s,x,1.0,3.4,x+0.2,1.2,3.43,Color("fff2d0"),1.0)
	for z: float in [-2.8,-1.7,2.4]:
		for x: float in [-1.1,0.8]: s.tube(Vector3(x,0.48,z),Vector3(x+0.3,0.48,z),0.48,0.48,20,Shaper.PLAIN,Color("1c1c1e"),true)
	s.tube(Vector3(0,1.0,-3.6),Vector3(0,1.0,-3.85),0.09,0.09,12,Shaper.CHROME,STEEL,true)
	for x: float in [-1.13,1.13]:
		for z: float in [-2.8,-1.7,2.4]:
			s.tube(Vector3(x,0.48,z),Vector3(x+signf(x)*0.025,0.48,z),0.24,0.24,24,Shaper.INDUSTRIAL_STEEL,Color("8d969b"),true)
			for k in 6:
				var a := k*TAU/6
				s.tube(Vector3(x,0.48+cos(a)*0.14,z+sin(a)*0.14),Vector3(x+signf(x)*0.043,0.48+cos(a)*0.14,z+sin(a)*0.14),0.025,0.025,8,Shaper.INDUSTRIAL_STEEL,STEEL,true)
		Entity.bevel(s,Vector3(x*0.96,0.89,2.80),Vector3(0.09,0.24,0.49),0.017,Shaper.INDUSTRIAL_POLYMER,DARK)
		Entity.b(s,Vector3(x*0.95,1.33,2.75),Vector3(0.04,0.035,0.22),Shaper.INDUSTRIAL_STEEL,STEEL)
		s.path([Vector3(x*0.91,0.8,-3.36),Vector3(x*0.91,0.8,1.03)],0.06,12,Shaper.INDUSTRIAL_STEEL,STEEL)
	for z: float in [-2.7,-0.55]:
		s.lathe(Vector3(0,2.9,z),[[0.24,0],[0.25,0.06],[0.21,0.13],[0,0.13]],24,Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [-0.48,0.48]:
		s.path([Vector3(x,0.79,-3.68),Vector3(x,2.53,-3.68),Vector3(x,2.85,-3.38)],0.035,12,Shaper.INDUSTRIAL_STEEL,STEEL)
	for k in 7: s.tube(Vector3(-0.48,0.95+k*0.24,-3.68),Vector3(0.48,0.95+k*0.24,-3.68),0.027,0.027,10,Shaper.INDUSTRIAL_STEEL,STEEL,true)
	Entity.bevel(s,Vector3(0,1.13,3.475),Vector3(1.14,0.27,0.09),0.017,Shaper.INDUSTRIAL_POLYMER,DARK)
	for k in 6: Entity.b(s,Vector3(0,1.03+k*0.037,3.526),Vector3(1.04,0.015,0.016),Shaper.INDUSTRIAL_STEEL,STEEL)
	Entity.b(s,Vector3(0,0.76,3.45),Vector3(2.16,0.12,0.13),Shaper.INDUSTRIAL_STEEL,STEEL)
	s.box(-1.1,2.52,3.33,1.1,2.62,3.61,Shaper.PAINT,Color("25678b"))
	s.box(-0.032,1.65,3.429,0.032,2.52,3.45,Shaper.PLAIN,DARK)
	for d: float in [-1,1]:
		var x := d*1.26
		s.path([Vector3(d*1.05,2.44,3.32),Vector3(x,2.41,3.36),Vector3(x,1.65,3.36),Vector3(d*1.07,1.61,3.32)],0.022,8,Shaper.METAL,DARK)
		Entity.bevel(s,Vector3(x,2.06,3.36),Vector3(0.19,0.39,0.12),0.026,Shaper.INDUSTRIAL_POLYMER,DARK)
		s.path([Vector3(d*0.51,2.74,-3.34),Vector3(d*0.51,3.16,-3.26),Vector3(d*0.51,3.16,0.96),Vector3(d*0.51,2.74,1.05)],0.03,8,Shaper.METAL,STEEL)
		for z: float in [-2.5,-1.2,0.2]:
			s.tube(Vector3(d*0.51,2.74,z),Vector3(d*0.51,3.16,z),0.02,0.02,8,Shaper.METAL,STEEL)
	s.col(-1.1,0.2,-3.7,1.1,2.9,3.4)
	return s.build("奶罐车")
