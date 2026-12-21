extends Shaper
## 街车共用的车轮、灯组与钣金。车头朝 -Z，米制尺寸沿用街上的停车距离。
const RUBBER := Color("20232b")
const BLACK := Color("141b24")
const SILVER := Color("bfc9d1")
const WINDOW := 31
const GLASS := Color("314657")
const RED := Color("b5202c")
const WHITE := Color("eff2ec")

static var finish: ShaderMaterial

func _body_mesh() -> Mesh:
	if not finish:
		finish = ShaderMaterial.new()
		finish.shader = preload("res://着色器/街车.gdshader")
	var body := mesh()
	body.surface_set_material(0,finish)
	return body

func wheel(x: float,z: float,r: float,side: float,heavy := false) -> void:
	var first: int = surf.solid.s.size()
	var n := Vector3.RIGHT*side
	var c := Vector3(x*side,r,z)
	var depth := 0.3 if heavy else 0.21
	tube(c-n*depth,c-n*0.028,r,r,24,PLAIN,RUBBER,true)
	tube(c-n*0.028,c,r,r*0.91,24,PLAIN,RUBBER,true)
	tube(c,c+n*0.009,r*0.69,r*0.66,24,GLOSS,SILVER,true)
	tube(c+n*0.009,c+n*0.014,r*0.58,r*0.58,20,PLAIN,BLACK,true)
	var hub := c+n*0.018
	var count := 8 if heavy else 5
	for i in count:
		var a := TAU*i/count
		var u := Vector3(0,sin(a),cos(a))*r
		var v := n.cross(u)
		quad(hub-v*0.087,hub+v*0.087,hub+u*0.61+v*0.14,hub+u*0.61-v*0.03,n,GLOSS,SILVER)
	tube(hub,hub+n*0.019,r*0.25,r*0.20,12,GLOSS,SILVER,true,GLOSS,Color("596472"))
	# 只标记轮胎与轮毂，轮拱和侧裙不随轮子转动。
	for i in range(first,surf.solid.s.size()):
		surf.solid.s[i] = Vector2(r,z)

func lamp(p: Vector3,w: float,h: float,front: bool) -> void:
	var n := Vector3.FORWARD if front else Vector3.BACK
	var tint := WHITE if front else RED
	var u := Vector3.RIGHT*w/2
	var v := Vector3.UP*h/2
	var edge := u*signf(p.x)
	quad(p-edge-v,p+edge-v*0.55,p+edge+v,p-edge+v*0.48,n,GLOSS,tint)
	p += n*0.004
	v *= 0.21
	quad(p-u-v,p+u-v,p+u+v,p-u+v,n,GLOW,Color("ffefd2") if front else Color("ff3020"),
		PackedVector2Array([Vector2(3,0),Vector2(3,0),Vector2(3,0),Vector2(3,0)]))

func fascia(length: float,width: float,y: float) -> void:
	box(-width,0.34,-length-0.014,width,y,-length+0.02,PLAIN,BLACK)
	for i in 4:
		var h := 0.37+i*(y-0.37)/4
		box(-width,h,-length-0.021,width,h+0.014,-length-0.014,GLOSS,Color("697581"))
	for d: float in [-1,1]:
		at(0,0,length*d,PI if d>0 else 0.0)
		box(-0.235,0.41,-0.031,0.235,0.56,-0.006,PLAIN,BLACK)
		box(-0.22,0.422,-0.034,0.22,0.548,-0.031,GLOSS,Color("155398"))
		# 七段笔画，仅为虚构的装饰号牌。
		for j in 7:
			var x := 0.18-j*0.06
			var mask: int = [119,124,91,102,7,111,63][j]
			for segment in 7:
				if not (mask & (1<<segment)): continue
				var offset: Vector2 = [Vector2(0,1),Vector2(1,0.5),Vector2(1,-0.5),Vector2(0,-1),Vector2(-1,-0.5),Vector2(-1,0.5),Vector2.ZERO][segment]
				var h := 0.485+offset.y*0.034
				var cx := x-offset.x*0.016
				var dx := 0.018 if offset.x==0 else 0.004
				var dy := 0.004 if offset.x==0 else 0.017
				quad(Vector3(cx-dx,h-dy,-0.037),Vector3(cx+dx,h-dy,-0.037),Vector3(cx+dx,h+dy,-0.037),Vector3(cx-dx,h+dy,-0.037),Vector3.FORWARD,PLAIN,WHITE)
		pop()

func sedan(paint: Color,wagon: bool) -> Mesh:
	var roof := 1.58 if wagon else 1.42
	var rear := 1.63 if wagon else 1.03
	var deck := 1.92 if wagon else 1.66
	# 横截面沿车长放样。轮拱下缘按圆弧切开，肩线在前后保险杠处收窄。
	var stations := [-2.1,-1.94]
	for axle: float in [-1.36,1.36]:
		for i in 13: stations.append(axle-0.37*cos(PI*i/12))
		if axle<0: stations.append(0.0)
	stations.append_array([1.94,2.1])
	box(-0.64,0.21,-2.06,0.64,0.74,2.06,PLAIN,BLACK)
	for side: float in [-1,1]:
		var prev: Array[Vector3] = []
		for z: float in stations:
			var end := clampf((absf(z)-1.73)/0.37,0,1)
			var w := 0.9-0.10*end*end
			var y := 0.94-0.14*pow(clampf((-z-1.32)/0.78,0,1),2)-0.036*maxf(0,z-1.68)
			var dz := absf(absf(z)-1.36)
			var base := 0.32+sqrt(maxf(0,0.37*0.37-dz*dz)) if dz<0.371 else 0.235
			var row: Array[Vector3] = [Vector3(0.64*side,base,z),Vector3((w-0.031)*side,base,z),
				Vector3(w*side,maxf(base+0.03,0.52),z),Vector3(w*side,y-0.115,z),
				Vector3((w-0.064)*side,y-0.035,z),Vector3((w-0.12)*side,y,z),Vector3(0,y,z)]
			if not prev.is_empty():
				for j in row.size()-1:
					var normal := (prev[j+1]-prev[j]).cross(row[j]-prev[j])*side
					quad(prev[j],prev[j+1],row[j+1],row[j],normal.normalized(),GLOSS,paint)
			prev = row
		for axle: float in [-1.36,1.36]:
			wheel(0.889,axle,0.32,side)
			var arc := []
			for i in 13: arc.append(Vector3(side*0.875,0.32+0.37*sin(PI*i/12),axle-0.37*cos(PI*i/12)))
			path(arc,0.018,5,PLAIN,RUBBER)
		var a := Vector3(side*0.78,0.94,-1.32)
		var b := Vector3(side*0.68,roof,-0.76)
		var c := Vector3(side*0.68,roof,rear)
		var d := Vector3(side*0.78,0.94,deck)
		quad(a,b,c,d,Vector3(side,0.18,0).normalized(),WINDOW,GLASS)
		path([a,b,c,d],0.041,8,GLOSS,paint)
		tube(a,d,0.018,0.018,6,GLOSS,SILVER)
		for z: float in ([0.14,1.02] if wagon else [0.14]):
			tube(Vector3(side*0.78,0.94,z),Vector3(side*0.68,roof,z),0.053,0.048,6,PLAIN,BLACK)
		for z: float in [-0.04,0.86]:
			ell(Vector3(0.901*side,0.775,z),Vector3(0.022,0.023,0.093),10,4,GLOSS,SILVER)
		for z: float in [-0.96,0.14,0.98]:
			path([Vector3(0.88*side,0.34,z),Vector3(0.903*side,0.52,z),Vector3(0.903*side,0.82,z),Vector3(0.78*side,0.94,z)],0.005,4,PLAIN,paint.darkened(0.52))
		tube(Vector3(side*0.88,0.27,-0.97),Vector3(side*0.88,0.27,0.97),0.032,0.032,6,PLAIN,RUBBER)
		tube(Vector3(side*0.78,0.95,-0.95),Vector3(side*0.96,1.04,-0.97),0.035,0.04,6,PLAIN,BLACK)
		ell(Vector3(side*0.968,1.045,-0.97),Vector3(0.126,0.069,0.079),12,6,GLOSS,paint)
		ell(Vector3(side*0.968,1.045,-0.925),Vector3(0.105,0.056,0.032),10,4,GLOSS,SILVER)
		if wagon:
			for z: float in [-0.59,1.45]:
				box(0.658*side-0.044,roof+0.04,z-0.072,0.658*side+0.044,roof+0.12,z+0.072,PLAIN,RUBBER)
			tube(b+Vector3(0,0.119,0.12),c+Vector3(0,0.119,-0.12),0.032,0.032,6,GLOSS,SILVER)
	quad(Vector3(-0.78,0.94,-1.32),Vector3(-0.68,roof,-0.76),Vector3(0.68,roof,-0.76),Vector3(0.78,0.94,-1.32),Vector3.ZERO,WINDOW,GLASS)
	quad(Vector3(0.78,0.94,deck),Vector3(0.68,roof,rear),Vector3(-0.68,roof,rear),Vector3(-0.78,0.94,deck),Vector3.ZERO,WINDOW,GLASS)
	box(-0.68,roof,-0.76,0.68,roof+0.07,rear,GLOSS,paint)
	for end: float in [-1,1]:
		at(0,0,2.1*end,PI if end>0 else 0.0)
		box(-0.766,0.24,0,0.766,0.79 if end<0 else 0.91,0.086,GLOSS,paint)
		box(-0.735,0.235,-0.016,0.735,0.31,0.16,PLAIN,RUBBER)
		if end>0:
			box(-0.74,0.77,-0.012,0.74,0.796,0.02,GLOSS,SILVER)
			box(-0.32,0.6,-0.016,0.32,0.634,0.016,PLAIN,paint.darkened(0.42))
		for k: float in [-1,1]:
			lamp(Vector3(k*0.56,0.696,-0.009),0.408,0.14,end<0)
			box(k*0.62-0.104,0.36,-0.014,k*0.62+0.104,0.46,0,PLAIN,BLACK)
		pop()
	fascia(2.1,0.41,0.655)
	return _body_mesh()

func utility(paint: Color,cargo: bool,bus := false) -> Mesh:
	var length := 5.5 if bus else 2.3
	var w := 1.25 if bus else 0.90
	var top := 2.95 if bus else 1.95
	var belt := 1.13 if bus else 0.98
	var cabin_end := -0.64 if cargo else length
	var white := WHITE if bus else paint
	var front_axle := -3.6 if bus else -1.5
	var rear_axle := 3.4 if bus else 1.5
	var r := 0.48 if bus else 0.34
	var gap := r+0.052
	var base := 0.35 if bus else 0.27
	var front := -length
	# 两轴之间的侧裙与前后保险杠，轮胎上方保留轮井。
	box(-w+0.26,base,front+0.04,w-0.26,belt-0.04,length-0.04,PLAIN,BLACK)
	box(-w,r*2+0.052,front,w,belt,length,GLOSS,paint)
	for span in [[front,front_axle-gap],[front_axle+gap,rear_axle-gap],[rear_axle+gap,length]]:
		box(-w,base,span[0],w,r*2+0.052,span[1],GLOSS,paint)
	var inset := 0.08 if bus else 0.36
	box(-w,belt,front+inset,w,top,cabin_end,GLOSS,white)
	box(-w,belt,front,w,1.21,front+inset,GLOSS,white)
	var a := Vector3(-w,1.21,front)
	var b := Vector3(-w,top-0.13,front+inset)
	var across := Vector3.RIGHT*w*2
	quad(a,b,b+across,a+across,Vector3.ZERO,WINDOW,GLASS)
	tube(a+across/2,b+across/2,0.022,0.022,6,PLAIN,BLACK)
	if cargo:
		box(-0.98,belt,-0.56,0.98,2.35,length,GLOSS,Color("e9e6dc"))
		box(-0.99,1.42,-0.55,0.99,1.8,length-0.05,GLOSS,paint)
		box(-0.016,belt,length,0.016,2.35,length+0.012,PLAIN,BLACK)
	else:
		box(-w+0.09,1.29,length,w-0.09,top-0.18,length+0.014,WINDOW,GLASS)
		box(-w,top-0.065,front+inset-0.04,w,top+0.02,length,GLOSS,white)
	if bus:
		box(-1.05,top,-3.5,1.05,top+0.18,2.5,GLOSS,SILVER)
		for i in 12:
			box(-0.94,3.13,-3.22+i*0.18,0.94,3.15,-3.14+i*0.18,PLAIN,RUBBER)
		box(-1.03,2.53,-5.52,1.03,2.82,-5.38,PLAIN,BLACK)
		# LED 点阵公交图标与方向箭头。
		var display := ["011111000000100","100000100000010","111111101111111","100000100000010","010001000000100"]
		for row in display.size():
			for col in display[row].length():
				if display[row][col]=="0": continue
				var x: float = (7-col)*0.049
				var y := 2.77-row*0.047
				var u := Vector3.RIGHT*0.019
				var v := Vector3.UP*0.019
				var o := Vector3(x,y,-5.528)
				quad(o-u-v,o+u-v,o+u+v,o-u+v,Vector3.FORWARD,GLOW,Color("ffad32"),PackedVector2Array([Vector2(2,0),Vector2(2,0),Vector2(2,0),Vector2(2,0)]))
	fascia(length,0.63 if bus else 0.47,0.69)
	for k: float in [-1,1]:
		for z: float in [front_axle,rear_axle]:
			wheel(w-0.005,z,r,k,true)
			# 轮拱与上方侧板之间用同色钣金封口。
			var arch := []
			for i in 13: arch.append(Vector3(k*w,r+gap*sin(PI*i/12),z-gap*cos(PI*i/12)))
			for i in 12:
				var p: Vector3 = arch[i]
				var q: Vector3 = arch[i+1]
				quad(p,q,Vector3(p.x,r+gap,q.z),Vector3(p.x,r+gap,p.z),Vector3.RIGHT*k,GLOSS,paint)
			path(arch,0.023,5,PLAIN,RUBBER)
		var x := w*k
		var u := Vector3(x,1.21,front)
		var v := Vector3(x,top-0.13,front+inset)
		quad(u,v,Vector3(x,1.21,front+inset),u,Vector3.RIGHT*k,WINDOW,GLASS)
		tube(u,v,0.042,0.042,6,GLOSS,white)
		var mirror_y := 2.24 if bus else 1.52
		tube(Vector3(x,mirror_y+0.13,front+inset),Vector3(x+k*0.16,mirror_y+0.11,front+0.09),0.031,0.031,6,PLAIN,BLACK)
		box(x+k*0.16-0.068,mirror_y-0.15,front+0.05,x+k*0.16+0.068,mirror_y+0.13,front+0.13,PLAIN,RUBBER)
		var count := 8 if bus else (1 if cargo else 3)
		var start := front+inset+0.052
		var pitch := (cabin_end-0.12-start)/count
		for j in count:
			var z := start+j*pitch
			box(x-0.014,1.3,z,x+0.014,top-0.17,z+pitch-0.065,WINDOW,GLASS)
			if bus:
				box(x-0.02,2.38,z,x+0.02,2.414,z+pitch-0.065,PLAIN,BLACK)
			elif j<2:
				box(x-0.036,1.13,z+pitch-0.3,x+0.036,1.175,z+pitch-0.12,PLAIN,BLACK)
		if cargo:
			for z in [-0.54,2.26]:
				box(0.98*k-0.028,0.99,z,0.98*k+0.028,2.36,z+0.06,GLOSS,SILVER)
			var rod := Vector3(k*0.28,1.06,2.334)
			tube(rod,rod+Vector3.UP*1.21,0.024,0.024,8,GLOSS,SILVER)
			for y in [1.12,1.62,2.2]:
				box(k*0.28-0.06,y,2.3,k*0.28+0.06,y+0.05,2.364,GLOSS,Color("5a6670"))
				box(k*0.88-0.086,y,2.3,k*0.88+0.086,y+0.05,2.33,GLOSS,SILVER)
		if bus:
			box(x-0.017,0.94,-5.44,x+0.017,1.0,5.44,GLOSS,WHITE)
			if k>0:
				for z in [-4.84,0.69]:
					box(x,0.36,z-0.58,x+0.028,2.63,z+0.58,PLAIN,BLACK)
					for side: float in [-1,1]:
						var center: float = z+side*0.272
						box(x+0.028,0.61,center-0.232,x+0.034,2.51,center+0.232,WINDOW,GLASS)
					box(x+0.03,0.385,z-0.55,x+0.04,0.43,z+0.55,PLAIN,Color("ecb444"))
			for j in 5:
				box(x-0.02,0.48+j*0.075,4.12,x+0.02,0.515+j*0.075,5.24,PLAIN,RUBBER)
		for end: float in [-1,1]:
			lamp(Vector3(k*(w-0.24),0.8,end*(length+0.01)),0.39,0.17,end<0)
	return _body_mesh()
