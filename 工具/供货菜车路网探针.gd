extends SceneTree
const Street:=preload("res://脚本/街上.gd")
const Network:=preload("res://脚本/路网.gd")
const ChainTruck:=preload("res://脚本/供货菜车.gd")
const Truck:=preload("res://脚本/货运车.gd")
func _initialize():
	run.call_deferred()
func run():
	var flow:=Street.new()
	flow.setup_network(Network.new())
	var t:=Truck.new();t.flow=flow
	var a:=Vector3(15300.625,.12,-56207.789)
	var b:=Vector3(15110.194,.10,-56451.35)
	var f:=Vector2(a.x,a.z);var g:=Vector2(b.x,b.z)
	var valid:=0
	var starts:=t.kerbs(f,1)+t.kerbs(f,3)
	for e in t.kerbs(g,3):
		for s in starts:
			var r:Dictionary=t._best_route([s],[e],g)
			if r.is_empty():continue
			if ChainTruck.route_ok(t,r,a,b):valid+=1
			print("route ", r.meters, " start ",t.place(r,r.stop).distance_to(a)," end ",t.place(r,r.goal).distance_to(b)," full first ",r.pts[0].distance_to(a)," last ",r.pts[-1].distance_to(b))
	print("F1 road candidates valid ",valid)
	t.free();flow.free();quit(1 if valid==0 else 0)