extends SceneTree
## 预烘焙三种树冠，避免进城时逐片生成叶子。
func _initialize() -> void:
	for i in 3:
		var mesh := _tree(48+i)
		var error := ResourceSaver.save(mesh,"res://资源/网格/枝叶%d.res"%i,ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			quit(error)
			return
	quit()

func _tree(seed_value: int) -> Mesh:
	var s := Shaper.new(seed_value)
	var bark := Color("584339")
	s.tube(Vector3.DOWN*0.05,Vector3.UP*1.9,0.23,0.15,10,Shaper.WOOD,bark)
	for j in 7:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
		s.tube(Vector3.UP*s.rnd(0.3,0.6),dir*s.rnd(0.38,0.62),0.11,0.035,6,Shaper.WOOD,bark)
	for j in 24:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,j*2.4+s.rnd(-0.3,0.3))
		var h := 3.25+j*0.17+s.rnd(-0.24,0.24)
		var p := dir*s.rnd(1.42,2.04)+Vector3.UP*h
		if h>5.5: p *= Vector3(0.78,1,0.78)
		var elbow := dir*0.76+Vector3.UP*(h-0.83)
		s.tube(Vector3.UP*(1.65+j*0.15),elbow,0.085,0.054,6,Shaper.WOOD,bark)
		s.tube(elbow,p,0.055,0.018,5,Shaper.WOOD,bark)
		var tint := s.vary(Color("39572b").lerp(Color("779640"),(h-3.0)/4.6),0.14)
		for n in 3:
			var offset := Vector3(s.rnd(-0.5,0.5),s.rnd(-0.35,0.38),s.rnd(-0.48,0.48))
			var o := p+offset
			var r := s.rnd(0.45,0.79)
			s.ell(o,Vector3(r,r*0.81,r),6,4,Shaper.LEAF,s.vary(tint,0.15),0.32)
			for m in 13:
				var v := Vector3(s.rnd(-1,1),s.rnd(-1,1),s.rnd(-1,1)).normalized()
				s.leaf(o+v*r*0.77,v+dir*0.36,s.rnd(0.25,0.52),0.23,s.vary(tint,0.28),0.68,1)
	# 贴着原树冠外轮廓补小叶簇，覆盖分枝之间露出的光滑球面。
	for j in 64:
		var a := j*2.4
		var h := 3.1+j*0.071
		var r := 2.03-0.27*absf(h-4.6)
		var dir := Vector3(cos(a),0,sin(a))
		var o := dir*r+Vector3.UP*h
		var tint := s.vary(Color("436128").lerp(Color("799842"),(h-3.0)/4.7),0.2)
		s.ell(o,Vector3(0.55,0.57,0.55),6,4,Shaper.LEAF,tint,0.25)
		for m in 7:
			var v := (dir+Vector3(s.rnd(-0.8,0.8),s.rnd(-1,1),s.rnd(-0.8,0.8))).normalized()
			s.leaf(o+v*0.45,v,0.32,0.19,s.vary(tint,0.25),0.65,1)
	return s.mesh()
