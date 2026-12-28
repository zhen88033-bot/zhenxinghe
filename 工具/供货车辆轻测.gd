extends SceneTree
const Street := preload("res://脚本/街上.gd")
const Network := preload("res://脚本/路网.gd")
const Truck := preload("res://脚本/货运车.gd")
class Dummy extends Travel:
	func where() -> Vector3: return Vector3(1e7,0,1e7)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var c:=Vector3(7497.4,0,-53545.1)
	var net:=Network.new()
	var flow:=Street.new()
	root.add_child(flow)
	flow.set_physics_process(false)
	flow.setup_network(net)
	var world:=Dummy.new()
	world.player=Player.new()
	flow.world=world
	var t:=Truck.new()
	root.add_child(t)
	t.set_physics_process(false)
	t.flow=flow
	var host=preload("res://脚本/出动车.gd").Host.new()
	host.world=world
	host.player=world.player
	t.life=host
	var hub:=preload("res://脚本/物流园.gd").SITE
	var out: Array=[Vector3(-23,.14,-13.3),Vector3(-15,.14,-8.0),Vector3(-4,.14,-5.0),Vector3(-3,.14,1.5)].map(func(p):return c+hub*p)
	var plan:=t.supply_plan(Vector2(7119.923,-53128.73),Vector2(7640.646,-53534.07),false,out,[])
	if plan.is_empty(): print("no plan");quit(1);return
	print("plan ",plan.meters)
	t.supply_spawn(plan)
	t.supply_resume()
	for i in 12000:
		flow.cross.elapsed+=.2
		t._drive(.2)
		if i%1000==0: print("step ",i," at ",t.at," speed ",t.ride.speed," signal ",flow.stop_distance(t.ride.position,-t.ride.basis.z,t.ride.half)," pos ",t.ride.position)
		if t.arrived: break
	print("actual arrived ",t.arrived," at ",t.at," goal ",plan.route.goal)
	var arrived := t.arrived
	t._drop()
	world.player.free()
	world.free()
	quit(0 if arrived else 1)