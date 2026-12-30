extends RefCounted
## 救护车的曲面、驾驶台和医疗舱。车头朝 -Z，单位米。
const WHITE := Color("f0f1ee")
const DARK := Color("222e38")
const STEEL := Color("b4c2ca")
const TEAL := Color("127685")
const SEAT := Color("255577")
const GOLD := Color("f39a28")
const IVORY := Color("dce5e4")

# 截面从下到上依次给出高度、半宽、前后边界、圆角半径。
# 同列顶点跨截面求切线，车顶肩线和引擎盖转折处保持连续高光。
static func shell(s: Shaper, sections: Array, color: Color, mat := Shaper.GLOSS, steps := 5) -> void:
	var rings := []
	var normals := []
	for row in sections:
		var ring := []
		var dirs := []
		var r: float = row[4]
		for corner in 4:
			var center := Vector3((row[1]-r)*(1 if corner in [0,3] else -1),row[0],row[3]-r if corner<2 else row[2]+r)
			for j in steps+1:
				var angle := (corner+float(j)/steps)*PI*.5
				var dir := Vector3(cos(angle),0,sin(angle))
				ring.append(center+dir*r)
				dirs.append(dir)
		rings.append(ring)
		normals.append(dirs)
	var last := rings.size()-1
	var count := 4*(steps+1)
	for i in rings.size():
		for j in count:
			var edge: Vector3 = rings[mini(i+1,last)][j]-rings[maxi(i-1,0)][j]
			var n: Vector3 = normals[i][j]
			normals[i][j] = (n*edge.y-Vector3.UP*n.dot(edge)).normalized()
	for i in last:
		var a: Array = rings[i]
		var b: Array = rings[i+1]
		var na: Array = normals[i]
		var nb: Array = normals[i+1]
		for j in count:
			var k := (j+1)%count
			s.patch(a[j],a[k],b[k],b[j],na[j],na[k],nb[k],nb[j],color,mat)
	for i in [0,last]:
		var ring: Array = rings[i]
		for j in count/2-1:
			s.quad(ring[j],ring[j+1],ring[count-2-j],ring[count-1-j],Vector3.DOWN if i==0 else Vector3.UP,mat,color)

static func pad(s: Shaper, center: Vector3, size: Vector3, r: float, color: Color, mat := Shaper.PAINT) -> void:
	var h := size*.5
	var lip := minf(h.y*.65,r*.45)
	s.at(center.x,center.y,center.z)
	shell(s,[[-h.y,h.x-lip,-h.z+lip,h.z-lip,r-lip],[-h.y+lip,h.x,-h.z,h.z,r],
		[h.y-lip,h.x,-h.z,h.z,r],[h.y,h.x-lip,-h.z+lip,h.z-lip,r-lip]],color,mat,3)
	s.pop()

static func body(s: Shaper) -> void:
	# 高顶从挡风玻璃上缘向后抬升，尾部止于门框上方。
	shell(s,[[2.415,.963,-1.46,-.94,.09],[2.45,.983,-1.45,-.93,.12],[2.49,.98,-1.414,-.91,.14]],WHITE)
	shell(s,[[2.48,.99,-1.433,2.763,.092],[2.514,.99,-1.39,2.765,.11],
		[2.563,.953,-1.29,2.746,.14],[2.597,.878,-1.15,2.685,.16],[2.605,.76,-1.02,2.61,.18]],WHITE)
	# 短鼻、包角保险杠、下唇
	shell(s,[[.42,.977,-2.74,-2.14,.19],[.68,.993,-2.76,-2.14,.185],
		[.96,.99,-2.751,-2.14,.17],[1.085,.979,-2.746,-2.14,.167],
		[1.158,.97,-2.705,-2.14,.156],[1.226,.96,-2.58,-2.14,.135],
		[1.285,.951,-2.37,-2.14,.095],[1.305,.936,-2.212,-2.14,.03]],WHITE)
	shell(s,[[.355,.94,-2.832,-2.41,.16],[.393,1.005,-2.862,-2.38,.19],
		[.445,1.007,-2.865,-2.38,.19]],DARK,Shaper.PLAIN)
	shell(s,[[.425,1.005,-2.86,-2.395,.2],[.5,1.012,-2.86,-2.39,.205],
		[.577,1.0,-2.854,-2.4,.197],[.635,.98,-2.776,-2.42,.16]],IVORY)
	pad(s,Vector3(0,.46,2.805),Vector3(1.96,.16,.225),.102,DARK)
	pad(s,Vector3(0,2.676,1.385),Vector3(1.12,.148,1.14),.16,WHITE)
	for k: float in [-1,1]:
		pad(s,Vector3(1.195*k,1.535,-1.97),Vector3(.209,.329,.132),.063,DARK)
		s.path([Vector3(k*.63,1.148,-2.72),Vector3(k*.685,1.228,-2.59),Vector3(k*.735,1.29,-2.37),Vector3(k*.79,1.308,-2.21)],.006,5,Shaper.PLAIN,STEEL)
		# A 柱和车门上框
		s.path([Vector3(.963*k,1.29,-2.195),Vector3(.945*k,2.19,-1.56),Vector3(.944*k,2.22,-1.51),Vector3(.944*k,2.22,-1.07)],.038,8,Shaper.PLAIN,DARK)
		for z: float in [-1.75,1.75]:
			# 圆弧轮眉内侧衬板遮住方形轮孔的上角
			var arch := []
			for i in 21:
				var a := PI*i/20
				var p := Vector3(.997*k,.407+.412*sin(a),z+.435*cos(a))
				if i>0:
					var prev: Vector3 = arch.back()
					s.quad(prev,p,Vector3(p.x,.861,p.z),Vector3(prev.x,.861,prev.z),Vector3.RIGHT*k,Shaper.GLOSS,WHITE)
				arch.append(p)
			for j in 20:
				var a: Vector3 = arch[j]
				var b: Vector3 = arch[j+1]
				var offset := Vector3.RIGHT*k*.017
				var center := Vector3(.997*k,.407,z)
				var u := (a-center).normalized()*.031
				var v := (b-center).normalized()*.031
				s.quad(a-u+offset,b-v+offset,b+v+offset,a+u+offset,Vector3.RIGHT*k,Shaper.PLAIN,DARK)
				s.quad(a+u+offset,b+v+offset,b+v-offset,a+u-offset,u+v,Shaper.PLAIN,DARK)
				s.quad(a-u+offset,b-v+offset,b-v-offset*5,a-u-offset*5,-u-v,Shaper.PLAIN,DARK)

static func cab(s: Shaper) -> void:
	var trim := Color("465766")
	# 脚坑、轮罩、门板和扶手
	s.box(-.92,.54,-2.16,.92,.607,-1.048,Shaper.PLAIN,DARK)
	s.box(-.921,.604,-2.149,.921,1.126,-2.104,Shaper.PAINT,trim)
	for side: float in [-1,1]:
		pad(s,Vector3(.831*side,.666,-1.73),Vector3(.206,.184,.618),.083,DARK)
		pad(s,Vector3(.891*side,1.024,-1.594),Vector3(.089,.55,.995),.043,trim)
		pad(s,Vector3(.833*side,1.082,-1.553),Vector3(.124,.078,.468),.042,DARK)
		s.box(side*.836-.015,1.186,-1.805,side*.836+.015,1.216,-1.665,Shaper.CHROME,STEEL)
	# 仪表台下方的换挡杆和杯槽
	pad(s,Vector3(0,.846,-1.729),Vector3(.27,.136,.261),.052,DARK)
	s.tube(Vector3(-.06,.91,-1.696),Vector3(-.06,1.028,-1.636),.021,.016,10,Shaper.CHROME,STEEL)
	s.ell(Vector3(-.06,1.043,-1.635),Vector3(.037,.049,.037),12,6,Shaper.PAINT,DARK)
	s.tube(Vector3(.064,.912,-1.698),Vector3(.064,.921,-1.698),.044,.044,14,Shaper.METAL,STEEL,true,Shaper.PLAIN,Color("10171b"))
	pad(s,Vector3(0,1.206,-2.056),Vector3(1.842,.265,.36),.098,DARK)
	pad(s,Vector3(0,1.32,-2.068),Vector3(1.86,.085,.35),.109,trim)
	for k: float in [-1,1]:
		var x := .45*k
		s.box(x-.215,.56,-1.67,x+.215,.87,-1.24,Shaper.PLAIN,DARK)
		pad(s,Vector3(x,.88,-1.458),Vector3(.53,.14,.5),.095,trim,Shaper.CLOTH)
		pad(s,Vector3(x,1.247,-1.199),Vector3(.51,.68,.155),.072,DARK,Shaper.CLOTH)
		pad(s,Vector3(x,1.26,-1.268),Vector3(.378,.587,.085),.041,trim,Shaper.CLOTH)
		for d: float in [-1,1]:
			s.tube(Vector3(x+d*.074,1.55,-1.19),Vector3(x+d*.074,1.692,-1.19),.011,.011,8,Shaper.CHROME,STEEL)
		pad(s,Vector3(x,1.729,-1.19),Vector3(.32,.182,.145),.07,trim,Shaper.CLOTH)
		for u: float in [.214,.796]:
			for j in 4:
				s.box(k*u-.054,1.19+.022*j,-1.88,k*u+.054,1.197+.022*j,-1.867,Shaper.METAL,STEEL)
	# 仪表罩、刻度、方向柱和三辐方向盘
	pad(s,Vector3(-.45,1.367,-2.012),Vector3(.454,.162,.239),.066,DARK)
	for x: float in [-.534,-.366]:
		var dial := Vector3(x,1.36,-1.888)
		s.tube(dial,dial+Vector3.BACK*.012,.073,.073,20,Shaper.CHROME,STEEL,true,Shaper.PLAIN,Color("0d1923"))
		for j in 11:
			var a := j*.45-.68
			var d := Vector3(cos(a),sin(a),0)
			s.tube(dial+d*.051+Vector3.BACK*.014,dial+d*.065+Vector3.BACK*.014,.002,.002,4,Shaper.SCREEN,WHITE)
		s.tube(dial+Vector3.BACK*.015,dial+Vector3(-.039,.031,.015),.005,.002,6,Shaper.SCREEN,GOLD)
	s.tube(Vector3(-.45,1.12,-1.96),Vector3(-.45,1.336,-1.735),.06,.043,12,Shaper.PLAIN,DARK,true)
	s.push(Transform3D(Basis(Vector3.RIGHT,-.46),Vector3(-.45,1.336,-1.735)))
	var rim := []
	for j in 33: rim.append(Vector3(.187*cos(j*TAU/32),.187*sin(j*TAU/32),0))
	s.path(rim,.018,8,Shaper.PAINT,DARK)
	for d in [Vector3.LEFT,Vector3.RIGHT,Vector3.DOWN]:
		s.tube(Vector3.ZERO,d*.179,.033,.018,8,Shaper.PAINT,trim)
	s.ell(Vector3.ZERO,Vector3(.09,.073,.037),14,7,Shaper.PAINT,DARK)
	s.pop()
	s.box(-.148,.76,-2.05,.148,1.328,-1.834,Shaper.PLAIN,trim)
	# 中控地图底图和背光按键，和游戏导航各自独立
	s.box(-.137,1.14,-1.834,.137,1.31,-1.82,Shaper.PLAIN,DARK)
	var lit := preload("res://脚本/楼房细部.gd")
	lit.lit(s,-.123,1.154,-1.82,.123,1.295,-1.817,Color("294556"),.85)
	for i in 4:
		var y := 1.163+i*.038
		lit.lit(s,-.122,y,-1.817,.122,y+.003,-1.816,Color("7594a2"),.8)
	for i in 5:
		var x := -.112+i*.052
		lit.lit(s,x,1.155,-1.816,x+.003,1.294,-1.815,Color("7594a2"),.8)
		s.box(x,1.324,-1.879,x+.026,1.336,-1.867,Shaper.PLAIN,STEEL)
	lit.lit(s,-.009,1.176,-1.815,-.002,1.245,-1.813,Color("4ddaff"),1.15)
	lit.lit(s,-.06,1.239,-1.815,-.002,1.246,-1.813,Color("4ddaff"),1.15)
	lit.lit(s,-.061,1.245,-1.815,-.054,1.276,-1.813,Color("4ddaff"),1.15)
	lit.lit(s,-.066,1.271,-1.813,-.049,1.288,-1.811,GOLD,1.25)
	for i in 3:
		var v := Vector3(.091*(i-1),1.079,-1.833)
		s.tube(v,v+Vector3.BACK*.035,.034,.033,12,Shaper.CHROME,STEEL,true,Shaper.PLAIN,DARK)
		lit.lit(s,v.x-.002,1.092,-1.798,v.x+.002,1.107,-1.795,WHITE,.8)
	s.box(.296,1.107,-1.925,.708,1.17,-1.891,Shaper.PAINT,trim)
	s.box(.431,1.122,-1.892,.568,1.145,-1.886,Shaper.METAL,STEEL)
	s.box(-.026,2.224,-1.527,.026,2.422,-1.485,Shaper.PLAIN,DARK)
	pad(s,Vector3(0,2.235,-1.5),Vector3(.35,.113,.058),.028,DARK)
	s.box(-.154,2.195,-1.47,.154,2.274,-1.466,Shaper.CHROME,STEEL)

static func clinic(s: Shaper) -> void:
	# 隔板上沿、通道和锁定担架的双轨
	pad(s,Vector3(0,1.258,-1.018),Vector3(1.82,.044,.085),.035,TEAL)
	s.box(-.895,.62,-.977,.895,.625,2.738,Shaper.PLAIN,Color("576e78"))
	for x: float in [-.69,-.15]:
		s.box(x-.038,.625,-.045,x+.038,.638,2.71,Shaper.METAL,STEEL)
		s.box(x-.016,.638,-.04,x+.016,.64,2.706,Shaper.PLAIN,DARK)
		for z: float in [.26,2.04]:
			s.box(x-.039,.639,z-.022,x+.039,.68,z+.022,Shaper.PAINT,GOLD)
	for i in 7:
		var x := .012+i*.054
		s.box(x,.625,-.85,x+.009,.627,2.67,Shaper.PLAIN,Color("728992"))
	# 驾驶舱观察窗，两侧封板与前排座椅分开
	s.box(-.92,2.122,-1.053,.92,2.46,-.99,Shaper.PAINT,IVORY)
	s.box(-.92,2.119,-.994,.92,2.168,-.976,Shaper.PLAIN,TEAL)
	for k: float in [-1,1]:
		s.box(k*.807-.107,1.25,-1.052,k*.807+.107,2.122,-.992,Shaper.PAINT,IVORY)
		s.box(k*.7-.017,1.265,-1.044,k*.7+.017,2.129,-.979,Shaper.PLAIN,DARK)
	s.box(-.697,2.093,-1.045,.697,2.124,-.979,Shaper.PLAIN,DARK)
	s.glass(Vector3(-.7,1.265,-1.022),Vector3(.7,1.265,-1.022),Vector3(.7,2.108,-1.022),Vector3(-.7,2.108,-1.022),Vector3.BACK)
	s.box(.893,2.015,.23,.906,2.069,2.687,Shaper.PLAIN,TEAL)
	# 三席软垫和独立束带。留出跟车视点与右侧靠背之间的净空。
	s.box(.432,.625,-.01,.902,.977,2.015,Shaper.PAINT,IVORY)
	for z: float in [.3,.95,1.6]:
		pad(s,Vector3(.651,1.024,z),Vector3(.506,.112,.634),.066,SEAT,Shaper.CLOTH)
		pad(s,Vector3(.849,1.393,z),Vector3(.107,.63,.612),.05,SEAT,Shaper.CLOTH)
		pad(s,Vector3(.835,1.777,z),Vector3(.13,.184,.36),.064,SEAT,Shaper.CLOTH)
		s.box(.789,1.09,z+.212,.798,1.69,z+.264,Shaper.CLOTH,DARK)
		s.box(.763,1.109,z-.29,.8,1.201,z-.243,Shaper.PLAIN,DARK)
		s.box(.763,1.201,z-.29,.799,1.212,z-.245,Shaper.GLOSS,Color("c83e28"))
		s.box(.424,.689,z-.283,.431,.931,z+.283,Shaper.GLOSS,STEEL)
		s.box(.41,.841,z-.057,.424,.884,z+.057,Shaper.PLAIN,DARK)
	# 器械柜带滑轨和卡扣，靠近驾驶室的窗口留出视线
	pad(s,Vector3(-.758,2.068,1.456),Vector3(.313,.55,2.324),.048,IVORY)
	s.box(-.617,1.811,.32,-.585,1.86,2.59,Shaper.PAINT,TEAL)
	for i in 5:
		var z := .548+i*.453
		s.box(-.606,1.884,z-.216,-.595,2.302,z+.216,Shaper.PLAIN,Color("496372"))
		s.box(-.595,1.901,z-.201,-.59,2.285,z+.201,Shaper.GLOSS,Color("92b7c4"))
		s.box(-.59,1.926,z-.042,-.572,1.976,z+.042,Shaper.PLAIN,DARK)
		s.box(-.572,1.944,z-.032,-.56,1.959,z+.032,Shaper.CHROME,STEEL)
		s.box(-.59,2.207,z-.142,-.586,2.249,z+.142,Shaper.PLAIN,WHITE)
		s.box(-.586,2.207,z+.086,-.582,2.249,z+.142,Shaper.PLAIN,[GOLD,TEAL,SEAT,GOLD,TEAL][i])
	# 氧气钢瓶、固定箍和减压阀
	var base := Vector3(-.765,.63,-.735)
	s.tube(base,base+Vector3.UP*.837,.112,.112,20,Shaper.GLOSS,Color("369ecd"),true)
	s.ell(base+Vector3.UP*.837,Vector3(.112,.087,.112),18,8,Shaper.GLOSS,Color("369ecd"))
	for h: float in [.17,.69]:
		s.tube(base+Vector3.UP*h,base+Vector3.UP*(h+.048),.116,.116,20,Shaper.METAL,STEEL,true)
		s.box(-.911,.63+h,-.789,-.855,.678+h,-.68,Shaper.PLAIN,DARK)
	s.tube(base+Vector3.UP*.89,base+Vector3.UP*1.022,.03,.03,10,Shaper.METAL,GOLD,true)
	s.tube(base+Vector3.UP*1.022,base+Vector3.UP*1.046,.055,.055,12,Shaper.PAINT,TEAL,true)
	s.tube(Vector3(-.766,1.602,-.73),Vector3(-.766,1.602,-.62),.046,.046,16,Shaper.CHROME,STEEL,true,Shaper.PLAIN,WHITE)
	s.tube(Vector3(-.766,1.602,-.619),Vector3(-.79,1.625,-.619),.004,.003,5,Shaper.PLAIN,DARK)
	s.path([Vector3(-.72,1.61,-.74),Vector3(-.64,1.57,-.69),Vector3(-.627,1.28,-.61),Vector3(-.66,1.2,-.51),Vector3(-.87,1.19,-.422)],.011,7,Shaper.PAINT,TEAL)
	_monitor(s)
	# 气源接口、设备导轨、固定式收纳包
	s.box(-.911,1.505,1.098,-.86,1.681,2.569,Shaper.PLAIN,IVORY)
	for i in 4:
		var p := Vector3(-.862,1.595,1.215+i*.144)
		s.tube(p,p+Vector3.RIGHT*.023,.049,.049,14,Shaper.CHROME,STEEL,true,Shaper.PLAIN,[GOLD,TEAL,SEAT,TEAL][i])
		s.tube(p+Vector3.RIGHT*.024,p+Vector3.RIGHT*.028,.02,.02,12,Shaper.PLAIN,DARK,true)
	s.box(-.905,1.385,1.09,-.832,1.438,2.55,Shaper.METAL,STEEL)
	pad(s,Vector3(-.822,1.22,2.223),Vector3(.155,.36,.528),.065,Color("c4442d"),Shaper.CLOTH)
	for z: float in [2.07,2.38]:
		s.box(-.748,1.065,z-.022,-.731,1.435,z+.022,Shaper.CLOTH,DARK)
	s.box(-.745,1.189,1.997,-.733,1.227,2.451,Shaper.PLAIN,IVORY)
	# 顶灯和横向出风槽，扶手支架避开灯带
	for k: float in [-1,1]:
		var x := .398*k
		for z: float in [-.107,1.581]:
			pad(s,Vector3(x,2.437,z),Vector3(.214,.044,1.39),.083,STEEL)
			preload("res://脚本/楼房细部.gd").lit(s,x-.073,2.407,z-.638,x+.073,2.418,z+.638,Color("e1f6ff"),1.35)
		for i in 6:
			s.box(.648*k-.097,2.447,.72+i*.052,.648*k+.097,2.462,.748+i*.052,Shaper.PLAIN,DARK)
	s.tube(Vector3(.087,2.322,-.691),Vector3(.087,2.322,2.433),.021,.021,10,Shaper.CHROME,STEEL,true)
	for z: float in [-.636,.763,2.374]:
		s.tube(Vector3(.087,2.322,z),Vector3(.087,2.46,z),.025,.034,10,Shaper.PAINT,TEAL)
		s.tube(Vector3(.087,2.322,z-.042),Vector3(.087,2.322,z+.042),.032,.032,10,Shaper.PAINT,TEAL,true)

static func _monitor(s: Shaper) -> void:
	pad(s,Vector3(-.778,1.555,.741),Vector3(.273,.345,.526),.054,IVORY)
	s.box(-.647,1.423,.502,-.639,1.693,.972,Shaper.PLAIN,DARK)
	s.box(-.639,1.454,.544,-.636,1.662,.949,Shaper.PLAIN,Color("081921"))
	for i in 2:
		var pts := []
		for j in 53:
			var t := (j%25)/25.0
			var amplitude := sin(t*TAU)*.008
			if i==0:
				amplitude = .038*exp(-pow((t-.4)/.044,2))-.015*exp(-pow((t-.48)/.05,2))+.008*exp(-pow((t-.72)/.085,2))
			pts.append(Vector3(-.632,1.604-i*.071+amplitude,.923-j*.0049))
		s.path(pts,.0021,4,Shaper.SCREEN,Color("46ee95") if i==0 else Color("4ed3fa"))
	for i in 5:
		var p := Vector3(-.64,1.442,.566+i*.076)
		s.tube(p,p+Vector3.RIGHT*.012,.012,.012,8,Shaper.PLAIN,STEEL,true,Shaper.GLOSS,GOLD if i==0 else TEAL)
	s.path([Vector3(-.752,1.721,.584),Vector3(-.752,1.771,.589),Vector3(-.752,1.771,.87),Vector3(-.752,1.721,.875)],.013,7,Shaper.PLAIN,DARK)

# 在窗洞四角补胶条，内外两圈共用采样角度。
static func seal(s: Shaper, w: float, h: float, r: float, thickness: float) -> void:
	var outer := []
	var inner := []
	for i in 4:
		var corner := Vector3(w if i in [0,3] else -w,h if i<2 else -h,0)
		var center := corner-corner.sign()*r
		for j in 6:
			var a := (i+j*.2)*PI/2
			var direction := Vector3(cos(a),sin(a),0)
			outer.append(center+direction*(r+thickness))
			inner.append(center+direction*(r-thickness))
	for j in outer.size():
		var k := (j+1)%outer.size()
		s.quad(outer[j],outer[k],inner[k],inner[j],Vector3.BACK,Shaper.PLAIN,DARK)
		s.quad(outer[j],outer[k],outer[k]+Vector3.FORWARD*.016,outer[j]+Vector3.FORWARD*.016,(outer[j]+outer[k]).normalized(),Shaper.PLAIN,DARK)
