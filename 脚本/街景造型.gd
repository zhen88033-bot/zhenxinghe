extends RefCounted
## 模型面朝 -Z，原点在脚底。相同款式共用网格。
const DARK := Color("252937")
const SKIN := Color("d99c75")

static func car(paint: Color, wagon: bool) -> Mesh:
	var s := Shaper.new()
	var roof := 1.58 if wagon else 1.42
	var rear := 1.68 if wagon else 1.06
	s.box(-0.87,0.26,-2.1,0.87,0.87,2.1,Shaper.METAL,paint)
	s.box(-0.82,0.85,-1.14,0.82,0.94,1.78,Shaper.METAL,paint)
	var glass := Color("344758")
	s.box(-0.78,0.93,-0.76,0.78,roof,rear,Shaper.METAL,glass)
	s.box(-0.8,0.86,-1.34,0.8,0.94,-1.14,Shaper.METAL,paint)
	s.box(-0.79,roof,-0.77,0.79,roof+0.07,rear,Shaper.METAL,paint)
	s.box(-0.54,0.39,-2.12,0.54,0.65,-2.1,Shaper.PLAIN,DARK)
	s.box(-0.21,0.43,2.1,0.21,0.56,2.12,Shaper.PLAIN,Shaper.C.blue)
	for k: float in [-1.0,1.0]:
		var x: float = k*0.78
		var n := Vector3.RIGHT*k
		var a := Vector3(x,0.94,-1.32)
		var b := Vector3(x,roof,-0.76)
		var c := Vector3(x,0.94,-0.76)
		s.quad(a,b,c,c,n,Shaper.METAL,glass)
		s.tube(a,b,0.045,0.045,6,Shaper.METAL,paint)
		s.tube(Vector3(x,0.91,0.24),Vector3(x,roof,0.24),0.052,0.052,6,Shaper.PLAIN,DARK)
		s.ell(Vector3(k*0.94,1.01,-0.85),Vector3(0.15,0.075,0.085),8,4,Shaper.METAL,paint)
		for z in [-1.36,1.36]:
			var hub := Vector3(x,0.32,z)
			s.tube(hub-n*0.14,hub+n*0.15,0.32,0.32,16,Shaper.PLAIN,DARK,true)
			s.tube(hub+n*0.15,hub+n*0.16,0.2,0.2,12,Shaper.METAL,Shaper.C.alu,true)
		for end: int in [-1,1]:
			var p := Vector3(k*0.61,0.71,end*2.105)
			var u := Vector3.RIGHT*end*0.2
			var v := Vector3.UP*0.075
			var color := Color("fff2ce") if end < 0 else Color("ff3020")
			s.quad(p-u-v,p+u-v,p+u+v,p-u+v,Vector3.BACK*end,Shaper.GLOW,color,
				PackedVector2Array([Vector2(3,0),Vector2(3,0),Vector2(3,0),Vector2(3,0)]))
	s.quad(Vector3(-0.78,0.94,-1.32),Vector3(-0.78,roof,-0.76),Vector3(0.78,roof,-0.76),Vector3(0.78,0.94,-1.32),Vector3.ZERO,Shaper.METAL,glass)
	return s.mesh()

static func walker(coat: Color, long_hair: bool) -> Array[Mesh]:
	var s := Shaper.new()
	s.tube(Vector3(0,0.79,0),Vector3(0,1.38,0),0.2,0.22,10,Shaper.CLOTH,coat,true)
	s.ell(Vector3(0,1.36,0),Vector3(0.26,0.1,0.18),10,5,Shaper.CLOTH,coat)
	s.ell(Vector3(0,1.57,-0.025),Vector3(0.135,0.18,0.14),12,8,Shaper.PLAIN,SKIN)
	s.ell(Vector3(0,1.66,0),Vector3(0.15,0.115,0.16),12,6,Shaper.PLAIN,DARK)
	if long_hair: s.ell(Vector3(0,1.51,0.09),Vector3(0.15,0.24,0.09),10,6,Shaper.PLAIN,DARK)
	for x in [-0.054,0.054]:
		s.ell(Vector3(x,1.58,-0.153),Vector3(0.013,0.012,0.01),6,4,Shaper.PLAIN,DARK)
	var arm := Shaper.new()
	arm.tube(Vector3.ZERO,Vector3(0,-0.51,-0.045),0.079,0.055,8,Shaper.CLOTH,coat,true)
	arm.ell(Vector3(0,-0.56,-0.05),Vector3(0.055,0.09,0.05),8,5,Shaper.PLAIN,SKIN)
	var leg := Shaper.new()
	leg.tube(Vector3.ZERO,Vector3(0,-0.76,0),0.096,0.067,8,Shaper.CLOTH,DARK,true)
	leg.ell(Vector3(0,-0.78,-0.055),Vector3(0.085,0.066,0.15),8,5,Shaper.PLAIN,Shaper.C.black)
	return [s.mesh(),arm.mesh(),leg.mesh()]

static func umbrella(color: Color) -> Mesh:
	var s := Shaper.new()
	var pole := Vector3(-.226,0,-.32)
	var tip := pole+Vector3.UP*2.12
	s.tube(pole+Vector3.UP*.78,tip,.013,.012,7,Shaper.METAL,DARK,true)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/12)
		var l := tip+a*.43-Vector3.UP*.09
		var r := tip+b*.43-Vector3.UP*.09
		var edge := tip+a*.76-Vector3.UP*.29
		var paint := color if i%2 else color.lightened(.23)
		s.quad(tip,l,r,tip,Vector3.UP,Shaper.CLOTH,paint)
		s.quad(l,edge,tip+b*.76-Vector3.UP*.29,r,Vector3.UP,Shaper.CLOTH,paint)
		s.tube(l,edge,.009,.006,5,Shaper.PLAIN,DARK)
	return s.mesh()
