extends "res://脚本/沿街陈设.gd"
## 电脑店沿用数码店的桌位、碰撞和灯光，墙柜单独缓存。
const Devices := preload("res://脚本/数码设备.gd")

func counter(_kind: int) -> void:
	super.counter(10)

func rear(_kind: int) -> void:
	super.rear(11)
	box(0,1.54,-7.83,2.67,.67,.04,Color("192d46"))
	for i in 30:
		var h := .08+.36*absf(sin(i*.38))
		box((i-14.5)*.084,1.88-h/2,-7.80,.054,h,.012,Color("4fc4dd").lerp(Color("aa78ed"),i/30.0))

func window(_kind: int,v: int) -> Mesh:
	if not windows.has(v):
		s = Shaper.new()
		box(0,0,0,.88,.76,.38,INK)
		box(0,.76,0,.94,.04,.4,STEEL)
		s.at(0,.8,-.06,0)
		Devices.model(s,"极光")
		s.pop()
		windows[v] = commit(surfaces(),tone(11,v)[0])
	return windows[v]

func side(_kind: int,right: bool) -> void:
	var deep := .54 if right else .68
	box(0,0,deep/2,5,.81,deep,Color("223147"))
	box(0,.81,deep/2,5,.035,deep,Color("c0d1d9"))
	box(0,.85,.04,5,1.42,.08,Color("172234"))
	lamp(0,2.26,.13,4.95,.04)
	if not fine: return
	for i in 8:
		box((i-3.5)*.62,.06,deep,.60,.68,.018,Color("304156"))
		box((i-3.5)*.62,.67,deep+.013,.12,.014,.024,STEEL)
	for i in 6:
		var x := (i-2.5)*.79
		var c := Color(Devices.ITEMS[Devices.PCS[i%3]][3])
		s.at(x,.845,.245,0)
		Devices.model(s,Devices.PCS[i%3])
		s.pop()
		if right:
			for j in 2:
				var y := 1.42+j*.36
				box(x,y,.11,.56,.217,.045,INK)
				for r in 5:
					for k in 14:
						box(x+(k-6.5)*.038,y+.018+r*.037,.139,.032,.031,.014,c.lerp(STEEL,k/14.0))
		else:
			box(x,1.43,.11,.75,.47,.045,INK)
			for j in 24:
				var h := .06+.27*absf(sin(j*.16+i))
				box(x+(j-11.5)*.029,1.46,.14,.028,h,.01,c.lerp(Color("1a3550"),j/28.0))
