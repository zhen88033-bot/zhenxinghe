extends RefCounted
## 苍岚山东南山脚的石料场怎么从山上挖出来：把那几格粗地形换成细网格，坑底削平，后墙和两边一层层留台阶。
## 山脚那条现成的公路原来有一截埋在坡底下，也沿着它挖开，两边放坡。
## 坐标都是市区米。坑外照原来的三角面插值，边上严丝合缝；挖过的面单独一张网格，露着石头。
const SITE := Vector3(-1000,0,-7690)      # 石料场.gd 的原点，坑底当中
const AREA := Rect2(-1250,-8000,1250,500)  # 换掉的十格，正好落在 250 米的格线上
const STEP := 250.0
const FLOOR := Rect2(-60,-50,120,112)     # 坑底，相对 SITE
const APRON := Rect2(-16,50,40,84)        # 大门到公路那一段
const LEVEL := 0.07                       # 坑底比零高这么多，跟城里那块踩着的平地（0.08）齐
const BENCH := 9.0                        # 一层台阶多高
const RUN := 3.2                          # 立面往后退多少
const LEDGE := 7.0                        # 台面多宽
const ROCK := [Color("9f8c76"),Color("857368"),Color("b2a18b"),Color("9b8068")]
const DUST := Color("b0a48e")
## 山脚那条公路的中线，市区坐标；半边留多宽、边坡多陡
const ROAD := [Vector2(75,-7715),Vector2(12.7,-7685.1),Vector2(-13,-7680),Vector2(-36.4,-7682.9),Vector2(-122,-7716.5),Vector2(-139.6,-7712.1),Vector2(-197.4,-7666.8),Vector2(-249.4,-7588.1),Vector2(-273.5,-7561.8),Vector2(-300.6,-7545.8),Vector2(-457.3,-7530.5),Vector2(-547.3,-7529.7),Vector2(-705.4,-7542.1),Vector2(-750.8,-7550.9),Vector2(-819.6,-7569.1),Vector2(-845.9,-7574.2),Vector2(-873,-7567.7),Vector2(-1005.5,-7560.4),Vector2(-1019.4,-7552.3),Vector2(-1026,-7538.5),Vector2(-1017.2,-7437.1),Vector2(-1014.3,-7416.7),Vector2(-1024.5,-7400.6),Vector2(-1045.4,-7391),Vector2(-1072.7,-7382.7),Vector2(-1199.3,-7350.8),Vector2(-1273.4,-7347.6)]
const VERGE := 16.0
const BATTER := 0.6

## 离这块地的边多远，里头是负的
static func _out(p: Vector2, lot := FLOOR) -> float:
	var q := p-Vector2(SITE.x,SITE.z)-lot.get_center()
	var d := q.abs()-lot.size/2
	return Vector2(maxf(d.x,0),maxf(d.y,0)).length()+minf(maxf(d.x,d.y),0)

## 离公路中线多远
static func _from_road(p: Vector2) -> float:
	var best := INF
	for i in ROAD.size()-1:
		best = minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,ROAD[i],ROAD[i+1])))
	return sqrt(best)

static func _bench(d: float) -> float:
	if d<=0: return 0.0
	var k := floorf(d/(RUN+LEDGE))
	return (k+clampf((d-k*(RUN+LEDGE))/RUN,0,1))*BENCH

## 疏密不匀的格线：坑边每两米多一根，外头稀一些，两头正好是大格的边
static func _lines(from: float, to: float, a: float, b: float, wide: float) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	for q in [[from,a,24.0],[a,b,2.6],[b,to,wide]]:
		var n := maxi(1,ceili((q[1]-q[0])/q[2]))
		if q[1]-q[0]<0.5: continue
		for i in n: r.append(lerpf(q[0],q[1],float(i)/n))
	r.append(to)
	return r

## arrays 是苍岚山那块大地的网格，heights 是 街区.gd 改好的高程。返回 [换过的网格数组, 坑壁网格, 坑壁三角面]
static func carve(arrays: Array, heights: Dictionary) -> Array:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		var mid := (at[old[i]]+at[old[i+1]]+at[old[i+2]])/3
		if AREA.has_point(Vector2(mid.x,mid.z)): continue
		kept.append_array([old[i],old[i+1],old[i+2]])
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.09
	var xs := _lines(AREA.position.x,AREA.end.x,SITE.x+FLOOR.position.x-46,SITE.x+FLOOR.end.x+46,8.0)
	var zs := _lines(AREA.position.y,AREA.end.y,SITE.z+FLOOR.position.y-60,AREA.end.y,24.0)
	var w := xs.size()
	var ground := PackedVector3Array()
	var cut := PackedByteArray()
	for z in zs:
		for x in xs:
			var h := _coarse(Vector2(x,z),heights)
			var rough := noise.get_noise_2d(x,z)
			var d := _out(Vector2(x,z))
			var pit := _bench(d+rough*2.4)+(maxf(0,rough)*0.7 if d>0.5 else 0.0) if d>0 else 0.0
			var gap := _out(Vector2(x,z),APRON)
			if gap<30: pit = minf(pit,maxf(0,gap+rough)*1.1)
			var edge := x<=xs[0] or x>=xs[-1] or z<=zs[0] or z>=zs[-1]
			var way := maxf(0,_from_road(Vector2(x,z))-VERGE)*BATTER if h>0.02 else 0.0
			var low := not edge and pit<h-0.35 and pit<=way+0.01
			if not edge: h = minf(h,minf(pit,way))
			if d<=0.5 or gap<=0.5: h = LEVEL if not edge else h
			ground.append(Vector3(x,h,z))
			cut.append(int(low or d<=0 or gap<=0))
	var base := at.size()
	var own := PackedVector3Array()
	for i in ground.size(): own.append(Vector3.ZERO)
	var grass := PackedInt32Array()
	var rock := PackedInt32Array()
	for j in zs.size()-1:
		for i in w-1:
			var a := j*w+i
			for t: Array in [[a,a+1,a+w+1],[a,a+w+1,a+w]]:
				var n := (ground[t[2]]-ground[t[0]]).cross(ground[t[1]]-ground[t[0]])   # 面积越大越算数
				for k: int in t: own[k] += n
				var pits: int = cut[t[0]]+cut[t[1]]+cut[t[2]]
				if pits>=1 and minf(_out(Vector2(ground[t[0]].x,ground[t[0]].z)),_out(Vector2(ground[t[0]].x,ground[t[0]].z),APRON))<34: rock.append_array(t)
				else: grass.append_array(t)
	for i in ground.size():
		at.append(ground[i])
		normals.append(own[i].normalized())
		colors.append(Color(0,smoothstep(15,90,ground[i].y),0))
	for i in grass: kept.append(base+i)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = kept
	for k in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		if arrays[k]:
			var uv: PackedVector2Array = arrays[k]
			uv.resize(at.size())
			arrays[k] = uv
	if arrays[Mesh.ARRAY_TANGENT]: arrays[Mesh.ARRAY_TANGENT] = null
	# 坑壁每个面用自己的法线，石头才有棱角
	var p := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	for i in range(0,rock.size(),3):
		var a := ground[rock[i]]
		var b := ground[rock[i+1]]
		var c := ground[rock[i+2]]
		var n := (c-a).cross(b-a).normalized()
		var mid := (a+b+c)/3
		var grain := noise.get_noise_2d(mid.x*2.3,mid.z*2.3+mid.y*4.0)
		var band := mid.y+sin(mid.x*0.073)*0.62+grain*0.75
		var tone: Color = ROCK[posmod(floori(band/1.45),4)]
		if fposmod(band,1.45)<0.19: tone = tone.darkened(0.24)
		if n.y>0.8: tone = tone.lerp(DUST,0.75)
		tone = tone.darkened(clampf(-grain,0,1)*0.22).lightened(clampf(grain,0,1)*0.1)
		for v in [a,b,c]:
			p.append(v)
			ns.append(n)
			cs.append(tone.srgb_to_linear()*0.62)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = p
	out[Mesh.ARRAY_NORMAL] = ns
	out[Mesh.ARRAY_COLOR] = cs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
	var wall := skin()
	var bumps := NoiseTexture2D.new()
	bumps.width = 256
	bumps.height = 256
	bumps.seamless = true
	bumps.as_normal_map = true
	bumps.bump_strength = 4
	bumps.noise = wall.albedo_texture.noise
	wall.normal_enabled = true
	wall.normal_scale = 0.58
	wall.normal_texture = bumps
	mesh.surface_set_material(0,wall)
	return [arrays,mesh,p]

## 石头、石子路、煤堆共用的粗糙面，颜色从顶点来，细纹按世界坐标贴
static func skin() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.97
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE*0.22
	var grain := NoiseTexture2D.new()
	grain.seamless = true
	grain.width = 256
	grain.height = 256
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	n.fractal_octaves = 5
	grain.noise = n
	var ramp := Gradient.new()
	ramp.set_color(0,Color(0.62,0.62,0.62))
	ramp.set_color(1,Color(1.12,1.12,1.12))
	grain.color_ramp = ramp
	m.albedo_texture = grain
	return m

static func _coarse(p: Vector2, heights: Dictionary) -> float:
	var g := (p-Vector2(-5000,-10000))/STEP
	var k := Vector2i(g.floor()).min(Vector2i(19,19))
	var f := g-Vector2(k)
	var a: float = heights[k]
	var c: float = heights[k+Vector2i.ONE]
	if f.x>=f.y: return a+(heights[k+Vector2i.RIGHT]-a)*(f.x-f.y)+(c-a)*f.y
	return a+(heights[k+Vector2i.DOWN]-a)*(f.y-f.x)+(c-a)*f.x
