extends RefCounted
## 手机里的图标：一块圆角底色，上面用白色画一样东西。画在哪块 Control 上由调用的给。
const TONES := {
	"求职":["4a90e2","2c62b8"],"出车":["f7b733","ee8a1d"],"住房与车辆":["35c4a5","15917c"],"装修":["b98cf0","7f55cf"],
	"朋友":["ff9f6b","f0683f"],"学业":["5b6ee8","3846b8"],"休闲":["6bcf72","2f9e50"],"过年":["ff6b5e","cf2b2b"],
	"钱包":["3d4658","1d2431"],"网购":["ff8a3c","f0531c"],"点外卖":["ffd13b","f7a600"],"相册":["ffffff","e9edf3"],
	"天气":["63b8f5","2f7de0"],"手电筒":["5a6270","2b313b"],"设置":["a9b0ba","6d7480"],"电话":["5fdc7c","27ae4e"],
	"信息":["5fdc7c","27ae4e"],"相机":["d9dde3","a8aeb8"],"地图":["f4f1e6","dfe8d8"],
	"定位":["63b8f5","2f7de0"],"快递":["d9a56a","a8713a"],"水":["63b8f5","2f7de0"]}

static func color(app: String) -> Color: return Color(TONES.get(app,["8a93a3","5d6675"])[1])

static func round_box(box: Rect2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	r = minf(r,minf(box.size.x,box.size.y)/2-0.01)
	for q in 4:
		var c := Vector2([box.end.x-r,box.position.x+r,box.position.x+r,box.end.x-r][q],[box.end.y-r,box.end.y-r,box.position.y+r,box.position.y+r][q])
		for i in 9: out.append(c+Vector2.from_angle((q+i/8.0)*PI/2)*r)
	return out

static func fill(on: Control, box: Rect2, r: float, top: Color, bottom := Color.TRANSPARENT) -> void:
	if box.size.x<=0.1 or box.size.y<=0.1: return
	var points := round_box(box,r)
	if bottom==Color.TRANSPARENT:
		on.draw_colored_polygon(points,top)
		return
	var tones := PackedColorArray()
	for p in points: tones.append(top.lerp(bottom,(p.y-box.position.y)/box.size.y))
	on.draw_polygon(points,tones)

static func draw(on: Control, app: String, box: Rect2, fade := 1.0) -> void:
	var tone: Array = TONES.get(app,["8a93a3","5d6675"])
	fill(on,Rect2(box.position+Vector2(0,1.5),box.size),box.size.x*0.24,Color(0,0,0,0.16*fade))
	fill(on,box,box.size.x*0.24,Color(Color(tone[0]),fade),Color(Color(tone[1]),fade))
	glyph(on,app,box.get_center(),box.size.x*0.27,Color(1,1,1,fade),Color(Color(tone[1]),fade))

## 只画里头那样东西，中心 at，半径 r
static func glyph(on: Control, app: String, at: Vector2, r: float, ink: Color, dark: Color) -> void:
	var box := func(x: float, y: float, w: float, h: float, round_: float, c: Color) -> void:
		fill(on,Rect2(at+Vector2(x,y)*r,Vector2(w,h)*r),round_*r,c)
	var dot := func(x: float, y: float, s: float, c: Color) -> void: on.draw_circle(at+Vector2(x,y)*r,s*r,c,true,-1,true)
	var line := func(points: Array, w: float, c: Color) -> void:
		var out := PackedVector2Array()
		for i in range(0,points.size(),2): out.append(at+Vector2(points[i],points[i+1])*r)
		on.draw_polyline(out,c,w*r,true)
		for p in out: on.draw_circle(p,w*r/2,c,true,-1,true)
	var shape := func(points: Array, c: Color) -> void:
		var out := PackedVector2Array()
		for i in range(0,points.size(),2): out.append(at+Vector2(points[i],points[i+1])*r)
		on.draw_colored_polygon(out,c)
	match app:
		"求职":
			box.call(-1,-0.5,2,1.4,0.2,ink)
			line.call([-0.4,-0.6,-0.4,-0.85,0.4,-0.85,0.4,-0.6],0.17,ink)
			box.call(-1,0.08,2,0.12,0,dark)
			box.call(-0.18,-0.04,0.36,0.36,0.08,dark)
		"出车","私家车":
			box.call(-1.05,-0.15,2.1,0.72,0.22,ink)
			shape.call([-0.72,-0.1,-0.46,-0.72,0.46,-0.72,0.72,-0.1],ink)
			shape.call([-0.5,-0.14,-0.33,-0.54,0.33,-0.54,0.5,-0.14],dark)
			for x: float in [-0.66,0.66]:
				dot.call(x,0.16,0.14,dark)
				box.call(x-0.17,0.45,0.34,0.34,0.08,ink)
		"住房与车辆":
			shape.call([-1.05,-0.02,0,-0.95,1.05,-0.02],ink)
			box.call(-0.74,-0.1,1.48,0.95,0.08,ink)
			box.call(-0.2,0.25,0.4,0.6,0.06,dark)
		"装修","家具":
			box.call(-0.62,-0.8,1.24,0.95,0.25,ink)
			box.call(-0.98,-0.12,0.42,0.76,0.18,ink)
			box.call(0.56,-0.12,0.42,0.76,0.18,ink)
			box.call(-0.62,0.18,1.24,0.44,0.1,ink)
			line.call([-0.62,0.18,0.62,0.18],0.08,dark)
			for x: float in [-0.72,0.6]: box.call(x,0.6,0.13,0.28,0.04,ink)
		"朋友":
			dot.call(0.5,-0.42,0.34,Color(ink,ink.a*0.65))
			box.call(-0.02,0.05,1.08,0.7,0.34,Color(ink,ink.a*0.65))
			dot.call(-0.32,-0.36,0.44,ink)
			box.call(-1.0,0.2,1.36,0.68,0.34,ink)
		"学业":
			shape.call([0,-0.78,1.12,-0.25,0,0.28,-1.12,-0.25],ink)
			shape.call([-0.58,0.12,0,0.4,0.58,0.12,0.58,0.55,0,0.8,-0.58,0.55],ink)
			line.call([0.95,-0.2,0.95,0.45],0.1,ink)
		"休闲":
			shape.call([0,-0.85,1.05,0.75,-1.05,0.75],ink)
			shape.call([0,-0.15,0.42,0.75,-0.42,0.75],dark)
		"过年":
			box.call(-0.75,-0.55,1.5,1.1,0.5,Color("ffd982"))
			box.call(-0.35,-0.75,0.7,0.18,0.04,ink)
			box.call(-0.35,0.55,0.7,0.18,0.04,ink)
			line.call([0,-1.0,0,-0.75],0.1,ink)
			for x: float in [-0.18,0,0.18]: line.call([x,0.75,x,1.1],0.07,ink)
			for x: float in [-0.3,0.3]: line.call([x,-0.5,x,0.5],0.06,dark)
		"钱包":
			box.call(-1,-0.68,2,1.4,0.24,ink)
			box.call(-1,-0.36,2,0.28,0,dark)
			box.call(0.35,0.22,0.4,0.24,0.06,Color("ffb52e"))
		"网购","快递":
			shape.call([-0.8,-0.38,0.8,-0.38,0.95,0.88,-0.95,0.88],ink)
			on.draw_arc(at+Vector2(0,-0.36)*r,0.4*r,PI,TAU,20,ink,0.15*r,true)
			on.draw_arc(at+Vector2(0,0.0)*r,0.4*r,0,PI,20,dark,0.13*r,true)
		"点外卖":
			var out := PackedVector2Array()
			for i in 17: out.append(at+(Vector2(0,0.05)+Vector2.from_angle(i/16.0*PI)*Vector2(1,0.85))*r)
			on.draw_colored_polygon(out,ink)
			for x: float in [-0.4,0,0.4]: line.call([x,-0.2,x+0.12,-0.45,x,-0.7],0.1,ink)
		"相册":
			for i in 6: on.draw_circle(at+Vector2.from_angle(i*TAU/6-PI/2)*r*0.58,r*0.44,Color(Color.from_hsv(i/6.0+0.02,0.72,0.97),0.85*ink.a),true,-1,true)
		"天气","晴":
			dot.call(-0.3 if app=="天气" else 0.0,-0.3 if app=="天气" else 0.0,0.5,Color("ffd84a"))
			if app=="晴": for i in 8: on.draw_line(at+Vector2.from_angle(i*TAU/8)*r*0.68,at+Vector2.from_angle(i*TAU/8)*r*0.98,Color("ffd84a"),r*0.13,true)
			if app=="天气":
				for q in [[-0.35,0.3,0.36],[0.15,0.08,0.48],[0.62,0.34,0.34]]: dot.call(q[0],q[1],q[2],ink)
				box.call(-0.7,0.25,1.66,0.42,0.2,ink)
		"月":
			var moon := PackedVector2Array()   # 大圆减去右上的小圆
			for i in 21: moon.append(at+Vector2.from_angle(lerpf(0.35,TAU-1.75,i/20.0))*r*0.9)
			for i in range(1,12): moon.append(at+(Vector2(0.38,-0.32)+Vector2.from_angle(lerpf(TAU-2.30,0.92,i/12.0))*0.74)*r)
			on.draw_colored_polygon(moon,Color("ffe9a8"))
		"云","雨","雪","沙":
			for q in [[-0.45,0.0,0.36],[0.05,-0.22,0.48],[0.52,0.04,0.34]]: dot.call(q[0],q[1],q[2],ink)
			box.call(-0.8,-0.05,1.66,0.42,0.2,ink)
			for x: float in [-0.45,0.05,0.5]:
				if app=="雨": line.call([x,0.55,x-0.14,0.9],0.12,Color("63b8f5"))
				elif app=="雪": dot.call(x,0.72,0.11,Color("9fd0f0"))
				elif app=="沙": line.call([x-0.2,0.6+absf(x)*0.3,x+0.2,0.6+absf(x)*0.3],0.1,Color("d8a85a"))
		"手电筒":
			shape.call([-0.62,-0.95,0.62,-0.95,0.62,-0.6,0.3,-0.1,-0.3,-0.1,-0.62,-0.6],ink)
			box.call(-0.3,-0.05,0.6,1.05,0.12,ink)
			box.call(-0.09,0.15,0.18,0.34,0.08,dark)
		"设置":
			for i in 8:
				var a := Vector2.from_angle(i*TAU/8)
				on.draw_line(at+a*r*0.6,at+a*r*1.02,ink,r*0.34,true)
			dot.call(0,0,0.76,ink)
			dot.call(0,0,0.34,dark)
		"电话","挂断":
			# 听筒：一段弯把，两头是耳机和话筒。挂断是把它横过来
			var turn := 0.0 if app=="电话" else deg_to_rad(135)
			var curve := PackedVector2Array()
			for i in 13: curve.append(at+(Vector2(0.72,-0.72)+Vector2.from_angle(PI*0.5+i/12.0*PI*0.5)*1.42).rotated(turn)*r)
			on.draw_polyline(curve,ink,r*0.38,true)
			for c: Vector2 in [Vector2(0.62,0.52),Vector2(-0.52,-0.62)]:
				on.draw_line(at+(c+Vector2(-0.2,0.2)).rotated(turn)*r,at+(c+Vector2(0.2,-0.2)).rotated(turn)*r,ink,r*0.56,true)
		"信息":
			var out := PackedVector2Array()
			for i in 28: out.append(at+(Vector2(0,-0.1)+Vector2.from_angle(i/28.0*TAU)*Vector2(1.02,0.82))*r)
			on.draw_colored_polygon(out,ink)
			shape.call([-0.62,0.35,-0.15,0.62,-0.8,0.9],ink)
		"相机":
			box.call(-1.05,-0.55,2.1,1.4,0.26,Color("2b313b"))
			box.call(-0.42,-0.8,0.84,0.4,0.12,Color("2b313b"))
			dot.call(0,0.12,0.52,ink)
			dot.call(0,0.12,0.36,Color("3f6fa8"))
			dot.call(0.74,-0.28,0.1,Color("ffd84a"))
		"地图","定位":
			if app=="地图":
				on.draw_line(at+Vector2(-1.3,0.75)*r,at+Vector2(1.3,0.1)*r,Color("ffd05a"),r*0.34,true)
				on.draw_line(at+Vector2(-0.6,1.2)*r,at+Vector2(-1.0,-1.2)*r,Color.WHITE,r*0.26,true)
			var c := Color("e0463a") if app=="地图" else ink
			shape.call([-0.5,-0.12,0.5,-0.12,0,0.85],c)
			dot.call(0,-0.36,0.56,c)
			dot.call(0,-0.36,0.22,Color.WHITE if app=="地图" else dark)
		"锁":
			on.draw_arc(at+Vector2(0,-0.2)*r,0.42*r,PI,TAU,16,ink,0.17*r,true)
			box.call(-0.65,-0.15,1.3,0.95,0.18,ink)
		"水":
			shape.call([0,-0.95,0.5,-0.05,-0.5,-0.05],ink)
			dot.call(0,0.25,0.58,ink)
		_: dot.call(0,0,0.5,ink)
