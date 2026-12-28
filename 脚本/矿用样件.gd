extends RefCounted
## 三件实体候选各有铭牌，现场记录给出本单需要的那一件。
const RECORDS := {
	"B3": [["停用签 01","停用签 03","停用签 06"],["封样 24","封样 27","封样 31"]],
	"B4": [["赤铁 A1","赤铁 A2","赤铁 A3"],["止挡 02","止挡 03","止挡 07"]],
	"B5": [["绿锈 C1","绿锈 C2","绿锈 C3"],["金色 G1","金色 G2","金色 G3"]],
	"B6": [["10–12 m","12–14 m","14–16 m"],["池面 I 格","池面 II 格","池面 III 格"]],
	"B7": [["水位 II 格","水位 III 格","水位 IV 格"],["泉温 17℃","泉温 19℃","泉温 21℃"]],
}
const METAL := Color("465457")
const LIGHT := Color("d2cec3")
const SHADE := [Color("77a4ab"),Color("d1a562"),Color("a4b386")]

static func bench(s: Shaper, tint: Color) -> void:
	for x: float in [-0.75,0.75]:
		for z: float in [-0.26,0.26]:
			s.box(x-0.035,0,z-0.04,x+0.035,0.78,z+0.04,Shaper.METAL,METAL)
	s.solid_box(-0.88,0.74,-0.34,0.88,0.82,0.34,Shaper.SATIN_STEEL,tint)
	s.box(-0.87,0.82,-0.34,0.87,0.90,-0.30,Shaper.METAL,METAL)
	for x: float in [-0.30,0.30]:
		s.box(x-0.009,0.82,-0.30,x+0.009,0.85,0.32,Shaper.PAINT,LIGHT)
	s.box(-0.88,0.75,0.34,0.88,0.83,0.355,Shaper.PAINT,METAL)

static func model(s: Shaper, code: String, task: int, slot: int) -> void:
	var tone: Color = SHADE[slot]
	match code:
		"B3":
			if task==0: _tag(s,tone)
			else:
				s.lathe(Vector3.ZERO,[[0.08,0],[0.096,0.035],[0.096,0.22],[0.062,0.26],[0.062,0.29],[0,0.29]],16,Shaper.GLOSS,Color("b3b8aa"))
				s.tube(Vector3(0,0.254,0),Vector3(0,0.30,0),0.069,0.069,14,Shaper.PAINT,tone,true)
				s.box(-0.055,0.085,0.078,0.055,0.16,0.10,Shaper.PAINT,LIGHT)
		"B4","B5":
			if code=="B4" and task==1:
				_tag(s,tone)
				return
			var rock := Color("69534d") if code=="B4" else Color("4d5a59")
			var seam := Color("9a5941") if code=="B4" else (Color("588d6d") if task==0 else Color("b59b5a"))
			s.at(0,0.105,0,slot*1.06-0.4)
			s.ell(Vector3.ZERO,Vector3(0.18,0.103,0.138),7,4,Shaper.PLAIN,rock,0.21)
			for j in 5:
				var v := Vector3(-0.115+j*0.054,0.086-absf(j-2)*0.014,sin(j*1.4)*0.037)
				s.ell(v,Vector3(0.036,0.022,0.048),6,3,Shaper.SATIN_STEEL,seam,0.20)
			s.pop()
		"B6":
			if task==0:
				for k in 3:
					var x := -0.21+k*0.14
					s.tube(Vector3(x,0.07,0),Vector3(x+0.14,0.07,0),0.068,0.068,12,Shaper.PLAIN,[Color("756a5c"),tone,Color("9c8f76")][k],true)
			else: _gauge(s,slot,tone)
		"B7": _gauge(s,slot,tone)

static func _tag(s: Shaper, tone: Color) -> void:
	s.box(-0.18,0.014,-0.08,0.18,0.18,0.015,Shaper.METAL,tone)
	s.box(-0.13,0.08,0.015,0.13,0.145,0.022,Shaper.PAINT,LIGHT)
	for x: float in [-0.151,0.151]:
		s.tube(Vector3(x,0.16,0.019),Vector3(x,0.16,0.028),0.014,0.014,8,Shaper.METAL,METAL,true)

static func _gauge(s: Shaper, slot: int, tone: Color) -> void:
	s.box(-0.12,0,-0.09,0.12,0.29,0.075,Shaper.PAINT,tone)
	s.box(-0.076,0.034,0.075,0.076,0.267,0.081,Shaper.PLAIN,LIGHT)
	s.box(-0.010,0.055,0.082,0.010,0.125+0.045*slot,0.09,Shaper.PAINT,Color("5f8e9d"))
	for j in 5: s.box(0.035,0.049+j*0.043,0.082,0.066,0.055+j*0.043,0.089,Shaper.PAINT,METAL)
