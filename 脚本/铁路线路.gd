extends RefCounted
## 两条实存铁路折线的有序顶点（工具/数据/市区.json），车与轨道使用同一市区坐标。
const TRACKS := [[[-1114.7,-1175.4],[-806.9,-1151.6],[-531.5,-1124.5],[-159.2,-1097.3],[260.2,-1072.4],[416.8,-1066.7],[516.6,-1061.3],[576.6,-1057.5],[675.0,-1056.6],[725.7,-1060.5],[770.4,-1065.7],[799.9,-1070.9],[834.4,-1079.4],[1451.8,-1261.0],[1503.9,-1276.7],[2404.3,-1536.9],[2455.2,-1552.1],[4231.5,-2065.1],[4797.4,-2233.4],[4823.8,-2241.0],[5951.5,-2564.9],[6017.0,-2582.8],[6720.5,-2789.4],[6755.4,-2799.6],[6869.6,-2832.2],[7018.9,-2874.6],[7251.2,-2941.1],[7525.6,-3017.4],[8523.5,-3306.9],[8664.4,-3347.1]],[[-1116.1,-1181.3],[-880.7,-1163.9],[-770.8,-1154.2],[-609.7,-1137.0],[-477.1,-1125.9],[82.7,-1087.6],[305.4,-1076.1],[420.7,-1071.3],[516.5,-1065.6],[576.7,-1062.3],[629.9,-1061.5],[684.1,-1062.4],[726.4,-1065.2],[766.1,-1070.0],[798.3,-1075.7],[833.6,-1084.3],[1450.4,-1266.0],[1502.4,-1281.8],[1819.7,-1372.2],[2402.6,-1541.8],[2452.8,-1557.5],[4230.6,-2070.3],[4796.5,-2237.4],[4822.7,-2245.0],[5949.4,-2571.2],[6015.3,-2590.0],[6718.8,-2793.7],[6752.8,-2803.4],[6868.0,-2836.1],[7017.9,-2878.7],[7605.4,-3048.9],[8521.4,-3312.3],[8662.0,-3353.5]]]
const HALLS := [Vector3(-168,0,-1041),Vector3(8237,0,-3178)]
const YAWS := [-0.055,0.26]
const NAMES := ["枕川站","枕川东站"]
var points := PackedVector3Array()
var distances := PackedFloat64Array()
var stops := PackedFloat64Array()

func _init(index: int) -> void:
	var total := 0.0
	for q in TRACKS[index]:
		var p := Vector3(q[0],0.36,q[1])
		if not points.is_empty(): total += p.distance_to(points[-1])
		points.append(p)
		distances.append(total)
	for i in 2:
		var target: Vector3 = HALLS[i]
		var axis := Basis(Vector3.UP,YAWS[i]).x
		for j in points.size()-1:
			var a := axis.dot(points[j]-target)
			var b := axis.dot(points[j+1]-target)
			if a<=0.0 and b>0.0:
				stops.append(lerpf(distances[j],distances[j+1],-a/(b-a)))
				break

func sample(distance: float) -> Vector3:
	var d := clampf(distance,0.0,distances[-1])
	var i := clampi(distances.bsearch(d),1,points.size()-1)
	return points[i-1].lerp(points[i],inverse_lerp(distances[i-1],distances[i],d))

func frame(distance: float) -> Transform3D:
	var across := (sample(distance+3.0)-sample(distance-3.0)).normalized()
	return Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),sample(distance))
