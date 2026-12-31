extends SceneTree
## DREAM_TEST=1，--headless --script res://工具/街边实物测试.gd
const Props := preload("res://脚本/街边造型.gd")
const Trees := preload("res://脚本/树木.gd")
const Details := preload("res://脚本/市区近景.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label," ",ok)
	if not ok:
		failed = true
		push_error(label)

func hit(p: Vector3,mask := 1 | DriveVehicle.CROWD_MASK) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = mask
	return not root.world_3d.direct_space_state.intersect_point(q,1).is_empty()

func run() -> void:
	var street := Node3D.new()
	root.add_child(street)
	street.position = Vector3(18,0,-23)
	street.rotation.y = 0.67
	Trees.plant(street,Transform3D(Basis.from_scale(Vector3.ONE*1.2),Vector3.ZERO))
	Props.block(street,"路灯",Transform3D(Basis.IDENTITY,Vector3(3,0,0)))
	var shop := StaticBody3D.new()
	street.add_child(shop)
	var samples := {"果摊":Vector3(0,0.4,1.2),"米袋":Vector3(0.6,0.4,0.4),
		"花桶":Vector3(0.48,0.2,0.35),"餐桌":Vector3(0.72,0.7,0.62),
		"蒸笼":Vector3(0.25,1.2,0.5),"转灯":Vector3(0,1.85,0.18),
		"药柜":Vector3(0,1.6,0.5),"广告牌":Vector3(0,0.7,0.65)}
	var frames := {}
	for entry in Details.DISPLAY:
		var key: String = entry[0]
		var at := Transform3D(Basis(Vector3.UP,0.3),Vector3(0,0,4+frames.size()*3))
		frames[key] = at
		Props.attach(shop,key,at)
	Details.new()._showcase({},Transform3D.IDENTITY,shop,6,4.2,"月城烧麦",0)
	await physics_frame
	await physics_frame
	check(hit(street.to_global(Vector3(0.27,3.3,0))),"树干按比例挡住高处")
	check(not hit(street.to_global(Vector3(0.35,1,0))),"树冠下可以绕行")
	check(not hit(street.to_global(Vector3.UP),1),"树干不挡镜头")
	check(hit(street.to_global(Vector3(3,1,0))),"路灯")
	for key in samples:
		check(hit(street.to_global(frames[key]*samples[key])),key)
	check(not hit(street.to_global(frames["广告牌"]*Vector3(0.45,0.6,0.6))),"广告牌旁留空")
	for x: float in [-0.8,0,0.8]:
		check(hit(street.to_global(Vector3(8.1+x,1.8 if x==0 else 0.3,2.9))),"外摆凳或伞杆")
	# 车身从树前扫过，树干挡车，离开树身后能通行。
	var car := CharacterBody3D.new()
	car.collision_mask = 1 | DriveVehicle.CROWD_MASK
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.8,1.2,4)
	car.add_child(shape)
	street.add_child(car)
	await physics_frame
	var start := street.global_transform.translated_local(Vector3(0,1,-5))
	var motion := street.global_basis.z*4
	check(car.test_move(start,motion),"车头撞树干")
	check(not car.test_move(start.translated_local(Vector3(-1.5,0,0)),motion),"绕树通过")
	street.free()
	if DisplayServer.get_name()!="headless": await forest_test()
	quit(int(failed))

# 无窗口时读不到 MultiMesh 变换，用窗口模式核对合批后的村外杨树。
func forest_test() -> void:
	var scene := Node3D.new()
	var village := (load("res://场景/村子.tscn") as PackedScene).instantiate()
	village.name = "村子"
	scene.add_child(village)
	var travel := Travel.new()
	scene.add_child(travel)
	travel._batch_distant_trees()
	var grove: Node3D = village.get_node("树")
	var trunks = grove.get_node("树干碰撞")
	var total: int = trunks.get_shape_owners().size()
	check(trunks.parts.size()==total,"村道树干绑定 %d/%d"%[trunks.parts.size(),total])
	var index: int = trunks.shape_owner_get_shape_index(trunks.parts.keys()[0],0)
	grove.owner = null
	village.remove_child(grove)
	root.add_child(grove)
	await physics_frame
	check(trunks.strike_prop(index,Vector3.RIGHT*23,Vector3.LEFT,2.3,Vector3.ZERO)>0,"村道树木可撞断")
	grove.free()
	var forest: Node3D = village.get_node("远树")
	forest.owner = null
	village.remove_child(forest)
	scene.free()
	root.add_child(forest)
	await process_frame
	await physics_frame
	var count := 0
	var blocked := 0
	for node in forest.get_children():
		if not node is MultiMeshInstance3D or node.is_queued_for_deletion(): continue
		for i in node.multimesh.instance_count:
			var at: Vector3 = node.to_global(node.multimesh.get_instance_transform(i).origin)
			count += 1
			if hit(at+Vector3.UP,DriveVehicle.CROWD_MASK): blocked += 1
	check(count>0 and count==blocked and count==Props.body(forest).get_shape_owners().size(),"村外杨树 %d/%d"%[blocked,count])
	forest.free()
