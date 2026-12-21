extends SceneTree
## godot --headless --script res://工具/破晓.gd
const S := preload("res://工具/造型.gd")
const K := preload("res://脚本/车饰.gd")
const CARBON := Color("1a2230")
const WHITE := Color("b7ccdf")
const DARK := Color("121c2b")
const STEEL := Color("536582")
const ICE := Color("26dcff")
var s := Shaper.new(42)

func save_part(part: String) -> void:
	var err := ResourceSaver.save(s.mesh(),"res://资源/网格/物件_破晓_%s.res" % part, ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	s = Shaper.new(42)

func box(x: float,y: float,z: float,l: float,h: float,w: float,c: Color) -> void:
	s.box(x-l/2,y-h/2,z-w/2,x+l/2,y+h/2,z+w/2,S.GLOSS,c)

# 对称的折面蒙皮，截面为纵向位置、顶部高度、半宽。
func shell(a: Vector3,b: Vector3,base: float,inner: float,c: Color) -> void:
	for d: float in [-1,1]:
		s.hexa([Vector3(a.x,base,inner*d),Vector3(a.x,base,a.z*d),
			Vector3(b.x,base,b.z*d),Vector3(b.x,base,inner*d),
			Vector3(a.x,a.y,inner*d),Vector3(a.x,a.y,a.z*d),
			Vector3(b.x,b.y,b.z*d),Vector3(b.x,b.y,inner*d)],S.GLOSS,c)

func ring(center: Vector3,r: float,axis: Vector3,c: Color) -> void:
	var v := Vector3.UP*r
	for i in 32:
		var w := v.rotated(axis,TAU/32)
		s.tube(center+v,center+w,0.012,0.012,6,S.GLOSS,c)
		v = w

func _initialize() -> void:
	var sections := [Vector3(-3,.62,.82),Vector3(-2.48,.82,1.04),Vector3(-1.45,.84,1.04),
		Vector3(-.75,.79,.94),Vector3(1.35,.72,.95),Vector3(1.53,.77,1.04),
		Vector3(2.57,.73,1.04),Vector3(3.25,.41,.51)]
	for i in sections.size()-1:
		var arch := i in [1,5]
		shell(sections[i],sections[i+1],.68 if arch else .21,.53 if i==3 else 0.0,WHITE)
	box(.05,.2,0,5.95,.12,1.16,DARK)
	box(.97,.69,0,.75,.16,1.1,DARK)
	box(3.12,.2,0,.36,.07,1.42,DARK)
	box(-2.81,.26,0,.45,.14,1.83,DARK)
	# 单座弧形风挡，中心留出无遮挡的前视视野。
	var roof := [Vector3(-1.26,.82,.52),Vector3(-.56,1.36,.46),Vector3(-.12,1.48,.41),
		Vector3(.4,1.39,.44),Vector3(1.43,.76,.53)]
	for d: float in [-1,1]:
		for i in roof.size()-1:
			var a: Vector3 = roof[i]*Vector3(1,1,d)
			var b: Vector3 = roof[i+1]*Vector3(1,1,d)
			s.tube(a,b,.022,.022,8,S.GLOSS,DARK)
			s.glass(a,b,Vector3(b.x,.71,.54*d),Vector3(a.x,.71,.54*d),Vector3.BACK*d)
			if d>0: s.glass(a,b,b*Vector3(1,1,-1),a*Vector3(1,1,-1),Vector3(a.y-b.y,b.x-a.x,0).normalized())
		s.tube(Vector3(2.58,.72,d*1.04),Vector3(3.25,.41,d*.51),.032,.027,8,S.GLOSS,DARK)
		s.tube(Vector3(2.58,.235,d*1.04),Vector3(3.25,.235,d*.51),.044,.04,8,S.GLOSS,DARK)
		box(-.04,.27,d*.97,2.89,.1,.13,DARK)
		box(-.14,.52,d*.953,2.35,.32,.04,DARK)
		for i in 6:
			box(-1.19+i*.115,.53,.983*d,.053,.25,.033,STEEL)
		# 双涡喷、收缩喷口与翼架。
		var z := .61*d
		s.tube(Vector3(-2.95,.94,z),Vector3(-.83,.94,z),.36,.25,32,S.GLOSS,WHITE,true,S.PLAIN,DARK)
		s.tube(Vector3(-2.98,.94,z),Vector3(-3.25,.94,z),.37,.3,32,S.GLOSS,STEEL,true,S.PLAIN,DARK)
		s.tube(Vector3(-2.99,.94,z),Vector3(-2.8,.94,z),.38,.38,32,S.GLOSS,DARK)
		ring(Vector3(-3.26,.94,z),.264,Vector3.RIGHT,ICE)
		for i in 12:
			var v := Vector3.UP.rotated(Vector3.RIGHT,i*TAU/12)
			s.tube(Vector3(-3.26,.94,z)+v*.29,Vector3(-2.98,.94,z)+v*.37,.014,.019,5,S.GLOSS,DARK)
		box(-2.45,1.29,z,.14,.15,.08,DARK)
		s.tube(Vector3(1.39,.74,d*.25),Vector3(2.56,.74,d*.18),.018,.018,6,S.GLOSS,STEEL)
		for i in 4: box(1.72+i*.16,.769-i*.006,.8*d,.077,.018,.29,DARK)
	for x: float in [-3.02,3.26]:
		var w := 1.62 if x<0 else 1.01
		box(x,.36,0,.04,.1,w,DARK)
		for q in [0,1,2,0,2,3]:
			s.v(Vector3(x+signf(x)*.022,.36+(.024 if q<2 else -.024),(-.5 if q in [0,3] else .5)*w),
				Vector3.RIGHT*signf(x),Color("ff283a") if x<0 else Color("cefaff"),S.GLOW,1)
	cockpit()
	details()
	save_part("车身")
	for d: float in [-1,1]: box(0,-.15,d*.61,.08,.3,.045,STEEL)
	box(0,0,0,.44,.055,2.08,DARK)
	box(-.21,.026,0,.04,.034,2.07,ICE)
	for d: float in [-1,1]: box(0,0,d*1.04,.53,.2,.04,WHITE)
	save_part("尾翼")
	s.tube(Vector3(0,0,-.14),Vector3(0,0,.14),.33,.33,40,S.PLAIN,Color("101018"),true)
	for d: float in [-1,1]:
		var hub := Vector3(0,0,d*.15)
		s.tube(Vector3.ZERO,hub,.25,.25,36,S.GLOSS,DARK,true)
		for i in 9:
			var v := Vector3.UP.rotated(Vector3.BACK,i*TAU/9)
			s.tube(hub+v*.046,hub+v.rotated(Vector3.BACK,.32)*.237,.034,.012,6,S.GLOSS,WHITE)
		s.tube(hub,hub+Vector3.BACK*.03*d,.068,.068,12,S.GLOSS,STEEL,true)
		K.ring(s,Vector3(0,0,d*.148),Vector3.BACK*d,.25,.006,ICE,S.GLOSS,36)
		K.hub_bolts(s,d,.042,.18,5)
	save_part("轮")
	# 冷光饰条与头灯独立。
	for d: float in [-1,1]:
		box(-.02,.34,d*.991,2.83,.024,.028,ICE)
		for x: float in [-1.96,2.04]: ring(Vector3(x,.33,d*1.017),.238,Vector3.BACK,ICE)
	save_part("灯带")
	jet_audio()
	quit()

# 单座座舱：赛车座椅和五点式安全带、曲面屏、HUD、两侧控制台。
func cockpit() -> void:
	var strap := Color("1aa7d6")
	box(.3,.268,0,1.95,.012,1.02,Color("161b24"))
	K.seat(s,Vector3(-.05,.5,0),.62,Color("1b2433"),ICE,true,.3,.6,.55)
	for z: float in [-.08,.08]:
		s.path([Vector3(-.42,1.02,z*1.1),Vector3(-.2,.86,z*1.3),Vector3(.12,.57,z*.5)],.014,4,S.CLOTH,strap)
	for z: float in [-.27,.27]:
		s.path([Vector3(-.28,.5,z),Vector3(-.02,.53,z*.7),Vector3(.12,.56,z*.15)],.014,4,S.CLOTH,strap)
	s.tube(Vector3(.12,.5,0),Vector3(.14,.57,0),.012,.012,4,S.CLOTH,strap)
	K.disc(s,Vector3(.13,.575,0),Vector3(.4,1,0).normalized(),.045,STEEL,S.CHROME,0.0,16)
	K.ring(s,Vector3(.132,.58,0),Vector3(.4,1,0).normalized(),.03,.006,ICE,S.GLOW,16)
	# 两侧碳纤内壁和饰条
	for d: float in [-1,1]:
		box(.3,.5,d*.515,2.0,.46,.025,CARBON)
		box(.3,.62,d*.5,1.9,.008,.006,ICE)
		# 控制台：左边一排拨动开关，右边推力杆
		box(.12,.55,d*.42,.84,.12,.14,CARBON)
		box(.12,.612,d*.42,.8,.004,.12,Color("232c3b"))
		if d < 0:
			for i in 6:
				var at := Vector3(-.12+i*.08,.614,-.42)
				box(at.x,at.y+.008,at.z,.05,.016,.05,DARK)
				s.tube(at+Vector3(0,.012,0),at+Vector3(.015,.05,0),.004,.004,4,S.CHROME,K.CHROME)
				K.panel(s,at+Vector3(-.03,.017,0),Vector3.UP,.008,.008,Color("ff3a3a") if i%3==0 else ICE,S.GLOW,.6)
		else:
			box(.18,.625,.42,.24,.02,.03,DARK)
			s.tube(Vector3(.18,.63,.42),Vector3(.1,.8,.42),.012,.012,8,S.CHROME,K.CHROME)
			s.ell(Vector3(.095,.82,.42),Vector3(.04,.035,.03),12,8,S.GLOSS,DARK)
			K.panel(s,Vector3(.06,.82,.42),Vector3.LEFT,.02,.02,Color("ff5a2a"),S.GLOW,.8)
			K.disc(s,Vector3(-.12,.614,.42),Vector3.UP,.035,DARK,S.PLAIN,0.0,16)
			K.ring(s,Vector3(-.12,.618,.42),Vector3.UP,.035,.006,ICE,S.GLOW,16)
	# 仪表台上的曲面屏，两侧各斜一块
	K.screen(s,Vector3(.66,.84,0),.3,.11,ICE,-.3)
	for d: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.UP,d*.35),Vector3(.69,.83,d*.25)))
		K.screen(s,Vector3.ZERO,.2,.1,ICE,-.3)
		s.pop()
	box(.62,.772,0,.06,.008,1.0,ICE)
	# HUD 投影镜
	s.glass(Vector3(.8,.9,-.16),Vector3(.8,.9,.16),Vector3(.74,1.02,.16),Vector3(.74,1.02,-.16),Vector3(-.9,.45,0).normalized())
	box(.8,.895,0,.04,.015,.34,DARK)
	K.column(s,Vector3(.52,.84,0))
	K.pedals(s,1.0,.27,0)

func details() -> void:
	for d: float in [-1,1]:
		# 摄像头后视镜
		s.tube(Vector3(1.15,.72,d*.92),Vector3(1.15,.84,d*1.02),.012,.012,6,S.GLOSS,DARK)
		box(1.15,.85,d*1.04,.13,.05,.07,WHITE)
		K.disc(s,Vector3(1.084,.85,d*1.04),Vector3.LEFT,.016,ICE,S.GLOW,1.0,12)
		K.panel(s,Vector3(1.2,.85,d*1.077),Vector3.BACK*d,.07,.01,Color("ffa21c"),S.GLOW,.5)
		# 门槛前的小翼片
		box(2.2,.29,d*.98,.28,.012,.12,DARK)
	K.badge(s,Vector3(2.98,.55,0),Vector3(.32,.68,0).normalized(),.045,STEEL)
	K.plate(s,Vector3(-3.01,.5,0),-1,K.PLATE_GREEN,true)
	for i in 7: box(-2.94,.23,-.6+i*.2,.3,.07,.02,DARK)

func jet_audio() -> void:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = wav.mix_rate*2
	var data := PackedByteArray()
	data.resize(wav.loop_end*2)
	var rumble := 0.0
	for i in wav.loop_end:
		var t := TAU*i/wav.mix_rate
		var noise := s.rnd(-1,1)
		rumble = lerpf(rumble,noise,.09)
		var sample := rumble*1.35+noise*.17+sin(87*t)*.12+sin(987*t+sin(3*t)*4)*.045
		data.encode_s16(i*2,roundi(clampf(sample,-1,1)*32000))
	wav.data = data
	ResourceSaver.save(wav,"res://资源/声音/破晓喷气.res")
