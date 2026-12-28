extends SceneTree
const Street := preload("res://脚本/街上.gd")
const Network := preload("res://脚本/路网.gd")
const Truck := preload("res://脚本/货运车.gd")
const Book := preload("res://脚本/供货链账.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var c:=Vector3(7497.4,0,-53545.1)
	var net:=Network.new()
	var flow:=Street.new()
	flow.setup_network(net)
	var t:=Truck.new()
	t.flow=flow
	var gates: Dictionary={farm_veg=Vector3(102,0,-185.6),farm_wool=Vector3(102,0,-185.6),farm_fish=Vector3(102,0,-185.6),c1=Vector3(14758.73,0,-56071.66),c2=Vector3(14165.69,0,-55541.65),c3=Vector3(15230.38,0,-54725.84),c4=Vector3(14188.49,0,-54603.92),c5=Vector3(16374.14,0,-56503.7),c7=Vector3(16471.49,0,-55025.73),c9=Vector3(17436.91,0,-55855.88),hub=Vector3(7119.923,.14,-53128.73),f1=Vector3(15300.11,.12,-56209.52),f2=Vector3(15108.47,.1,-56450.78),f3=Vector3(7640.646,0,-53534.07),f4=Vector3(7402.5,0,-53470.1),h=Vector3(7402.5,0,-53481.1),e1=Vector3(5019.686,0,-57160.22),e3=Vector3(5044.549,0,-57173.7),p=Vector3(16247.76,0,-55705.91),d3=Vector3(5105.869,0,-50147.14)}
	var pack:=preload("res://脚本/物流园.gd").SITE
	var hub_out: Array=[Vector3(-23,.14,-13.3),Vector3(-15,.14,-8.0),Vector3(-4,.14,-5.0),Vector3(-3,.14,1.5)].map(func(p): return c+pack*p)
	var hub_in: Array=[Vector3(3,.14,1.5),Vector3(2,.14,-6),Vector3(-12,.14,-8),Vector3(-23,.14,-13.3)].map(func(p): return c+pack*p)
	var rural_out: Array=[Vector3(195,.07,-192),Vector3(195,.06,-188),Vector3(190,.07,-185.6),Vector3(102,.06,-185.6)]
	for leg in Book.LEGS:
		var l: Array=Book.LEGS[leg]
		if l[5]=="external":continue
		var a: Vector3=gates[l[0]]
		var b: Vector3=gates[l[1]]
		var r: Dictionary=t.supply_plan(Vector2(a.x,a.z),Vector2(b.x,b.z),l[5]=="rural",rural_out if l[5]=="rural" else hub_out if l[0]=="hub" else [],hub_in if l[1]=="hub" else [])
		if r.is_empty():
			print("FAIL ",leg)
			for q in t.kerbs(Vector2(b.x,b.z),15,3): print("   long curb gap ",t._spot_of(q).distance_to(Vector2(b.x,b.z))," edge ",q)
			var g:=net.graph.get_closest_point(Vector2(b.x,b.z))
			print("graph nearest ",net.graph.get_point_position(g)," gap ",net.graph.get_point_position(g).distance_to(Vector2(b.x,b.z)))
			for q in t._supply_starts(Vector2(b.x,b.z),false,true): print("   raw road ",q," gap ",t._spot_of(q).distance_to(Vector2(b.x,b.z)))
			var aa := t._supply_starts(Vector2(a.x,a.z),false,true)
			var bb := t.kerbs(Vector2(b.x,b.z),100,4)
			var found:=false
			for q in bb:
				var candidate:=t._best_route(aa,[q],Vector2(b.x,b.z))
				if not candidate.is_empty():
					print("  nearest connected curb ",t._spot_of(q)," gap ",t._spot_of(q).distance_to(Vector2(b.x,b.z))," len ",candidate.total)
					found=true;break
			if not found:print("  no connected curb among 100 nearby")
		else: print("OK ",leg," length ",r.meters," source gap ",t._sample(r.route,r.route.stop).distance_to(a)," dest gap ",t._sample(r.route,r.route.goal).distance_to(b))
	t.free()
	flow.free()
	quit()
