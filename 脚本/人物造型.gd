extends Shaper
## 从脚底向上放样，每层为高度、半宽、半深、前后偏移。相邻层共享法线。
const INK := Color("262033")
const SOLE := Color("e8d6b6")
const GOLD := Color("ffc571")

func form(rows: Array, color: Color, count := 12) -> void:
	var prev: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for j in rows.size():
		var row: Array = rows[j]
		var lo: Array = rows[maxi(0,j-1)]
		var hi: Array = rows[mini(rows.size()-1,j+1)]
		var points: Array[Vector3] = []
		var next: Array[Vector3] = []
		for i in count:
			var angle := TAU*i/count
			var x := cos(angle)
			var z := sin(angle)
			points.append(Vector3(x*row[1],row[0],row[3]+z*row[2]))
			var up := Vector3(x*(hi[1]-lo[1]),hi[0]-lo[0],hi[3]-lo[3]+z*(hi[2]-lo[2]))
			next.append(up.cross(Vector3(-z*row[1],0,x*row[2])).normalized())
		if j:
			for i in count:
				var k := (i+1)%count
				v(prev[i],normals[i],color,PLAIN)
				v(prev[k],normals[k],color,PLAIN)
				v(points[k],next[k],color,PLAIN)
				v(prev[i],normals[i],color,PLAIN)
				v(points[k],next[k],color,PLAIN)
				v(points[i],next[i],color,PLAIN)
		prev = points
		normals = next

func head(skin: Color, hair: Color, long_hair: bool, hero: bool, hat := true) -> void:
	tube(Vector3.UP*1.32,Vector3.UP*1.51,.076,.067,10,PLAIN,skin,true)
	form([[1.401,.018,.03,-.07],[1.422,.077,.085,-.053],[1.477,.123,.123,-.032],
		[1.535,.146,.141,-.024],[1.62,.15,.146,-.018],[1.7,.119,.116,0],[1.74,.012,.01,0]],skin,20)
	for side in [-1,1]:
		var x: float = side*.056
		ell(Vector3(side*.143,1.523,-.015),Vector3(.023,.039,.026),8,5,PLAIN,skin)
		ell(Vector3(side*.153,1.522,-.032),Vector3(.009,.021,.012),6,4,PLAIN,skin.darkened(.16))
		if not hero:
			ell(Vector3(x,1.553,-.155),Vector3(.014,.019,.01),8,5,PLAIN,INK)
			ell(Vector3(x-.004,1.56,-.164),Vector3.ONE*.004,6,3,PLAIN,Color.WHITE)
		path([Vector3(x-.016,1.562,-.157-side*.006),Vector3(x,1.571,-.158),Vector3(x+.016,1.562,-.157+side*.006)],.003,5,PLAIN,hair)
		path([Vector3(x*.64,1.59,-.163),Vector3(x,1.596,-.156),Vector3(x*1.4,1.591,-.144)],.005,6,PLAIN,hair)
		ell(Vector3(side*.084,1.512,-.136),Vector3(.022,.009,.005),8,4,PLAIN,skin.lerp(Color("d57060"),.48))
		ell(Vector3(side*.133,1.602,-.061),Vector3(.024,.067,.047),8,5,PLAIN,hair)
	ell(Vector3(0,1.521,-.164),Vector3(.014,.015,.013),8,5,PLAIN,skin.darkened(.04))
	path([Vector3(-.026,1.48,-.154),Vector3(0,1.474,-.157),Vector3(.026,1.48,-.154)],.004,6,PLAIN,Color("914642"))
	ell(Vector3(0,1.604,.058),Vector3(.158,.167,.122),16,8,PLAIN,hair)
	ell(Vector3(0,1.675,-.008),Vector3(.166,.114,.167),16,8,PLAIN,hair)
	for i in 5:
		var x := (i-2)*.05
		push(Transform3D(Basis(Vector3.BACK,-.55 if i<3 else .47),Vector3(x,1.674-absf(x)*.22,-.144+x*x*3)))
		ell(Vector3.ZERO,Vector3(.042,.076 if i==1 else .062,.032),10,6,PLAIN,hair.lightened(.017*(i%2)))
		pop()
	if long_hair:
		ell(Vector3(0,1.48,.102),Vector3(.161,.207,.096),12,7,PLAIN,hair)
	if hero and hat:
		var wool := Color("233c55")
		form([[1.636,.17,.183,0],[1.705,.176,.183,.005],[1.777,.144,.154,.018],[1.817,.083,.086,.033],[1.824,.001,.001,.04]],wool,24)
		form([[1.624,.162,.17,0],[1.631,.183,.193,0],[1.688,.184,.195,0],[1.7,.169,.179,0]],Color("345571"),24)
		for i in 44:
			var p := Vector3(.183*cos(i*TAU/44),1.635,.194*sin(i*TAU/44))
			tube(p,p+Vector3.UP*.051,.003,.003,5,PLAIN,Color("40627b"))
		box(.043,1.634,-.192,.089,1.676,-.165,PLAIN,GOLD)
		box(-.03,1.638,.19,.03,1.673,.199,PLAIN,Color("be7442"))

func jacket(coat: Color) -> void:
	var trim := coat.darkened(.25)
	form([[.775,.01,.01,0],[.777,.199,.138,0],[.824,.225,.158,0],[.965,.195,.137,0],
		[1.16,.222,.157,0],[1.274,.243,.149,0],[1.339,.21,.121,0],[1.39,.083,.084,0],[1.39,.01,.01,0]],coat,16)
	form([[.777,.205,.148,0],[.79,.222,.158,0],[.816,.226,.16,0]],trim,16)
	tube(Vector3.UP*1.357,Vector3.UP*1.41,.121,.1,14,PLAIN,trim,true)
	path([Vector3(0,.79,-.159),Vector3(0,.97,-.14),Vector3(0,1.16,-.161),Vector3(0,1.28,-.151),Vector3(0,1.37,-.106)],.008,6,PLAIN,trim)
	box(-.011,1.23,-.169,.011,1.273,-.151,PLAIN,GOLD)
	for side in [-1,1]:
		tube(Vector3(.097*side,.895,-.132),Vector3(.17*side,.994,-.078),.012,.012,7,PLAIN,trim,true)

		var seam := coat.lightened(.11)
		path([Vector3(side*.112,.82,.138),Vector3(side*.092,.97,.123),Vector3(side*.126,1.16,.13),Vector3(side*.159,1.275,.114)],.004,5,PLAIN,seam)
		tube(Vector3(side*.097,.9,-.142),Vector3(side*.167,.994,-.086),.004,.004,5,PLAIN,seam)
	for i in 5:
		ell(Vector3(.022,.838+i*.024,-.157+i*.003),Vector3(.004,.005,.004),5,3,PLAIN,GOLD)

func boot(base: float) -> void:
	at(0,base,0)
	form([[0,.001,.001,-.05],[.002,.084,.149,-.05],[.036,.089,.155,-.05],[.047,.085,.15,-.05]],SOLE)
	form([[.036,.087,.153,-.05],[.075,.085,.15,-.05],[.103,.077,.125,-.031],[.15,.072,.084,0],[.179,.077,.087,0],[.18,.001,.001,0]],Color("493639"))
	form([[.012,.086,.153,-.05],[.021,.09,.156,-.05]],Color("78534a"))
	form([[.152,.073,.086,0],[.164,.079,.09,0],[.18,.077,.088,0]],Color("765248"))
	box(-.02,.094,.079,.02,.186,.092,PLAIN,Color("ac6941"))
	for i in 3:
		var p := Vector3(0,.101+.014*i,-.163+.021*i)
		for side in [-1,1]:
			var end := p+Vector3(.039*side,0,.016)
			tube(end,p+Vector3(-.039*side,.014,.037),.005,.005,5,PLAIN,SOLE)
			ell(end,Vector3.ONE*.008,6,3,PLAIN,GOLD)
	pop()

func trousers(pants: Color, split: bool) -> void:
	form([[-.46,.04,.05,0],[-.4,.081,.091,0],[-.34,.084,.092,-.007],[-.14,.099,.114,0],[.02,.101,.113,0],[.075,.04,.05,0]],pants)
	if not split: shin(pants,-.4,.846)

func shin(pants: Color, offset: float, height: float) -> void:
	at(0,offset,0)
	form([[-.32,.061,.072,0],[-.286,.079,.088,0],[-.24,.069,.079,0],[-.107,.082,.092,.009],[0,.081,.091,0],[.052,.046,.056,0]],pants)
	pop()
	if height > 0: boot(-height)

func pack(leather: Color) -> void:
	var edge := leather.darkened(.36)
	for side in [-1,1]:
		var x: float = side*.15
		var strap := [Vector3(x,.96,.07),Vector3(x,1.24,.172),Vector3(x,1.31,.123),Vector3(x,1.374,0),Vector3(x,1.32,-.109),Vector3(x,1.17,-.14),Vector3(x*1.26,.98,-.04),Vector3(x,.92,.184)]
		path(strap,.025,8,PLAIN,edge)
		for joint in strap:
			ell(joint,Vector3.ONE*.025,8,5,PLAIN,edge)
		box(x-.022,1.12,-.167,x+.022,1.153,-.12,PLAIN,GOLD)
	form([[.855,.01,.01,.21],[.872,.158,.087,.21],[.93,.187,.107,.21],[1.208,.182,.101,.21],[1.269,.147,.081,.21],[1.286,.01,.01,.21]],leather,16)
	form([[1.111,.163,.091,.217],[1.124,.188,.109,.217],[1.23,.188,.108,.217],[1.275,.15,.086,.217],[1.294,.001,.001,.217]],leather.lightened(.19),16)
	box(-.114,.913,.285,.114,1.048,.341,PLAIN,leather.darkened(.13))
	box(-.114,1.015,.287,.114,1.027,.345,PLAIN,edge)
	box(.06,.991,.342,.073,1.025,.352,PLAIN,GOLD)
	for x in [-.095,.095]:
		box(x-.015,1.063,.289,x+.015,1.235,.318,PLAIN,edge)
		box(x-.022,1.09,.31,x+.022,1.128,.324,PLAIN,GOLD)
		box(x-.012,1.099,.321,x+.012,1.12,.327,PLAIN,edge)

	# 后袋滚边、提手和星形布章。
	path([Vector3(-.063,1.26,.227),Vector3(-.047,1.329,.227),Vector3(.047,1.329,.227),Vector3(.063,1.26,.227)],.013,7,PLAIN,edge)
	path([Vector3(-.108,1.007,.343),Vector3(-.108,.923,.343),Vector3(.108,.923,.343),Vector3(.108,1.007,.343)],.004,6,PLAIN,leather.lightened(.34))
	ell(Vector3(0,1.19,.324),Vector3(.049,.049,.009),16,5,PLAIN,INK)
	for i in 4:
		var d := Vector3(cos(i*PI/2),sin(i*PI/2),0)
		var p := Vector3(0,1.19,.334)
		tube(p,p+d*.039,.012,.001,7,PLAIN,GOLD)

func scarf() -> void:
	var orange := Color("e76735")
	form([[1.297,.112,.111,0],[1.322,.182,.164,0],[1.378,.201,.177,0],[1.409,.149,.139,0]],orange.darkened(.13),20)
	form([[1.343,.178,.17,0],[1.375,.2,.186,0],[1.427,.178,.165,0],[1.433,.093,.081,0]],orange,20)
	form([[1.386,.2,.185,0],[1.395,.196,.182,0]],orange.lightened(.19),20)

func fringe() -> void:
	var orange := Color("e76735")
	push(Transform3D(Basis(Vector3.BACK,-.24),Vector3.ZERO))
	ell(Vector3(0,0,.016),Vector3(.061,.042,.046),12,6,PLAIN,orange)
	box(-.045,-.28,-.023,.045,0,.012,PLAIN,orange)
	for y in [-.262,-.238]:
		box(-.046,y,-.027,.046,y+.011,.013,PLAIN,GOLD)
	for i in 7:
		var x := (i-3)*.013
		tube(Vector3(x,-.276,0),Vector3(x,-.312,0),.005,.004,6,PLAIN,orange,true)
	pop()

func sleeve(coat: Color, lower: bool) -> void:
	# 旅人的手臂按关节距离伸缩，局部 Y 正方向指向手腕。
	form([[-.5,.02,.02,0],[-.43,.47,.47,0],[-.31,.55,.55,0],[.17,.48,.48,0],[.36,.44,.44,0],[.46,.24,.24,0],[.48,.01,.01,0]],coat)
	if lower:
		tube(Vector3.UP*.23,Vector3.UP*.397,.476,.446,12,PLAIN,coat.darkened(.31),true)
		for y in [.258,.355]:
			tube(Vector3.UP*y,Vector3.UP*(y+.018),.48,.48,12,PLAIN,coat.lightened(.14))

func hand(side: int, skin: Color) -> void:
	ell(Vector3(0,.013,0),Vector3(.039,.049,.048),12,7,PLAIN,skin)
	for j in 4:
		var p := Vector3(0,-.012,(j-1.5)*.021)
		var tip := p+Vector3(-side*.009,-.042+absf(j-1.2)*.007,.002)
		tube(p,tip,.014,.011,7,PLAIN,skin)
		ell(tip,Vector3.ONE*.011,7,4,PLAIN,skin)
	tube(Vector3(-side*.014,.033,-.024),Vector3(-side*.032,-.008,-.048),.02,.015,8,PLAIN,skin,true)
	ell(Vector3(-side*.032,-.008,-.048),Vector3.ONE*.015,8,4,PLAIN,skin)

func portrait(hair: Color, style: int, long_hair: bool, senior: bool) -> void:
	if style%3 == 0 or (senior and style%2 == 1):
		var frame := GOLD.darkened(.32) if senior else INK
		for side in [-1,1]:
			var rim := PackedVector3Array()
			for j in 15:
				var a := j*TAU/14
				rim.append(Vector3(.056*side+.042*cos(a),1.55+.034*sin(a),-.18+side*.009*cos(a)))
			path(Array(rim),.004,5,PLAIN,frame)
			path([Vector3(.098*side,1.56,-.171),Vector3(.152*side,1.565,-.058),Vector3(.152*side,1.548,.007)],.004,5,PLAIN,frame)
		tube(Vector3(-.016,1.555,-.18),Vector3(.016,1.555,-.18),.004,.004,5,PLAIN,frame)
	if long_hair and style%3 != 1:
		for side in ([-1,1] if style%3 == 0 else [0]):
			var tie := Vector3(.137*side,1.665,.148)
			ell(tie,Vector3(.055,.05,.054),9,5,PLAIN,GOLD)
			ell(tie+Vector3(side*.036,-.058,.057),Vector3(.068,.12,.069),10,6,PLAIN,hair)
	elif style%3 == 1:
		for j in 7:
			ell(Vector3((j-3)*.04,1.746-absf(j-3)*.014,-.07),Vector3(.052,.061,.075),8,5,PLAIN,hair.lightened(.026*(j%3)))
	if senior:
		for side in [-1,1]:
			for j in 2:
				tube(Vector3(side*.083,1.541-j*.009,-.143),Vector3(side*.107,1.539-j*.012,-.123),.002,.002,4,PLAIN,Color("ac715e"))
