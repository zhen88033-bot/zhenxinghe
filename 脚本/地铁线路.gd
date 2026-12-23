extends RefCounted
## 站序和颜色见说明。坐标以新华广场路口为原点，米为单位。
const HUB := "星华广场"
const LINES := [
	["牧蓝健康谷","西二环路","孟家寨","枕钢南路","西龙神庙","雁南纪念馆","附属医院",HUB,"万民会堂","镇北府署","澄光艺术学院","晨影路","朔原展览馆","朔原大剧院","市政府","枕川东站","后木塔岚","石兰黛","素塔西","素塔"],
	["塔云东路","新驿","合欢路","北峦公园","星途大道","一丈村","朔风公园","皓川营","朔风广场","朔原体育馆","枕川体育场","郡主府","枕川站",HUB,"望山路","书院西街","诺木岚","澜上公园","七里寨","松岚公园","星河大学南校区","帅云寨","禅林寨","阿岚山路"]
]
const COLORS := [Color("e82311"), Color("005bac")]
const LENGTHS := [21719.0, 27320.0]
const Network := preload("res://脚本/路网.gd")
var points := {"素塔": Vector2(13210,-4010)}
var scales := []

func _init() -> void:
	for row in Network.DATA.get_meta("stations"):
		var title: String = "雁南纪念馆" if row[0] == "雁南纪念馆站" else Network.station_name(row[0])
		if title in LINES[0] or title in LINES[1]:
			points[title] = Vector2(row[1],row[2])
	for line in LINES:
		var total := 0.0
		for i in line.size()-1:
			total += points[line[i]].distance_to(points[line[i+1]])
		scales.append(LENGTHS[scales.size()]/total)

func route(start: String, end: String) -> Array:
	if start == end: return []
	for n in 2:
		var line: Array = LINES[n]
		if not (start in line and end in line): continue
		var step := signi(line.find(end)-line.find(start))
		var legs := []
		for i in range(line.find(start),line.find(end),step):
			var a: String = line[i]
			var b: String = line[i+step]
			legs.append({line=n, start=a, end=b, toward=line[-1 if step>0 else 0],
				meters=points[a].distance_to(points[b])*scales[n]})
		return legs
	return route(start,HUB)+route(HUB,end)

# 在附近道路以外选入口，避开程序生成的楼和树。广场单独放在进城视线内。
func site(title: String, world: Travel, net: Network, avoid := Vector2.INF) -> Vector3:
	if title == HUB and not avoid.is_finite():
		# 真站的 D 口在广场东北角，挨着新华大街和锡林郭勒北路的路口
		return (world.city.get_node("地标/星华广场") as Node3D).transform * Vector3(74,0.16,-76)
	var center: Vector2 = points[title]
	if title == HUB:  # B 口还在路口老地方：照旧从广场当中往外避，不随 A 口挪
		var old := (world.city.get_node("地标/星华广场") as Node3D).transform * Vector3(-4,0,28)
		avoid = Vector2(old.x,old.z)
	var base := Vector2(world.city.position.x,world.city.position.z)
	var tile := Vector2i(((center+base)/Network.TILE).floor())
	var roads := []
	for x in range(tile.x-1,tile.x+2):
		for y in range(tile.y-1,tile.y+2):
			for i in net.tiles.get(Vector2i(x,y),[]):
				var a := net.points[net.edges[2*i]]-base
				if a.distance_to(center)<190:
					roads.append([a,net.points[net.edges[2*i+1]]-base,net.widths[i]*0.5])
	var best := center
	var score := -INF
	for radius in range(12,85,6):
		for j in 24:
			var p := center+Vector2.from_angle(j*PI/12)*radius
			if p.distance_to(avoid) < 38: continue
			var clearance := 11.0
			for road in roads:
				clearance = minf(clearance,p.distance_to(Geometry2D.get_closest_point_to_segment(p,road[0],road[1]))-road[2])
				if clearance < 6: break
			if clearance-radius*0.05 > score:
				best = p
				score = clearance-radius*0.05
		if score > 8: break
	return Vector3(best.x,0.08,best.y)
