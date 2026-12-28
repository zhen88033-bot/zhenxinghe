extends SceneTree
const Pool:=preload("res://脚本/台球桌.gd")
var checks:=0
var fails:=0
var p:Player
var city:City
var capture:=OS.has_environment("POOL_CAPTURE") and DisplayServer.get_name()!="headless"
func _initialize()->void:run.call_deferred()
func check(ok:bool,title:String)->void:
	checks+=1
	print(("通过 " if ok else "失败 ")+title)
	if not ok:fails+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func shot(title:String)->void:
	if not capture:return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/台球实拍")
	root.get_texture().get_image().save_png("res://.godot/台球实拍/"+title+".png")
func face(table:Node3D,at:Vector3,look:Vector3)->void:
	p.global_position=table.to_global(at)
	p.velocity=Vector3.ZERO
	p.reset_physics_interpolation()
	await frames(5)
	var d:Vector3=(table.to_global(look)-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	await frames(3)
	p._find_target()
func run()->void:
	if "轻量" in OS.get_cmdline_user_args():
		await light()
	else:await main_world()
	print("台球测试 ",checks," 项，失败 ",fails)
	quit(1 if fails else 0)
func light()->void:
	var host:=Node3D.new()
	root.add_child(host)
	p=preload("res://场景/玩家.tscn").instantiate()
	host.add_child(p)
	p.set_physics_process(false)
	var t:=Pool.new()
	host.add_child(t)
	t.setup(p)
	t.set_physics_process(false)
	await gameplay(t)
	# 受控物理单项：两球动量交换、库边反弹、6个袋口、摩擦停止、白球入袋复位。
	await face(t,Vector3(0,0,2.05),Vector3(0,.88,0))
	t.rack()
	t.active=true
	for i in range(2,8):t.balls[i]["in"]=true
	t.balls[0].p=Vector2(0,.3)
	t.balls[1].p=Vector2(0,0)
	t.balls[0].v=Vector2(0,-2.0)
	for i in 180:t.advance(1.0/240)
	check(t.balls[1].p.y<-.15 and t.balls[1].v.y<0,"白球传递动量到目标球")
	t.balls[0].p=Vector2(.58,.4)
	t.balls[0].v=Vector2(2,0)
	for i in 14:t.advance(1.0/240)
	check(t.balls[0].v.x<0 and t.balls[0].p.x<Pool.HALF.x,"库边碰撞反弹并保持桌内")
	for h in Pool.HOLES:
		t.balls[1].p=h*.91
		t.balls[1].v=h.normalized()*1.0
		t.balls[1]["in"]=false
		var before:int=t.pockets
		for i in 50:t.advance(1.0/240)
		check(t.balls[1]["in"] and t.pockets==before+1,"真正进入袋口 "+str(h))
	t.balls[0].p=Vector2(.59,0)
	t.balls[0].v=Vector2(1,0)
	for i in 36:t.advance(1.0/240)
	check(t.scratch and t.balls[0]["in"],"白球入袋不算目标进袋")
	t.respot()
	check(not t.scratch and not t.balls[0]["in"] and t.balls[0].v==Vector2.ZERO,"白球复位重新可打")
	t.balls[0].v=Vector2(.4,0)
	for i in 1000:t.advance(1.0/240)
	check(not t.moving(),"摩擦逐渐停止")
	t.rack()
	t.active=true
	t.charging=true
	p.global_position=t.to_global(Vector3(0,0,-2.05))
	check(not t.strike(Vector2.UP,1.0) and t.strokes==0,"不可站在白球前方反向遥击")
	host.queue_free()
	await frames(2)
func gameplay(t:Node3D)->void:
	await face(t,Vector3(0,0.04,2.05),Vector3(0,.88,-.58))
	check(p.target==t.top,"实际准星可对准台面")
	if p.target!=t.top:return
	var cash:int=p.life.data.cash
	p.target.use()
	check(t.active and not p.locked and p.life.data.cash==cash,"免费开始且不锁移动")
	await shot("开局")
	p.target.use()
	check(t.charging and not p.locked,"真实二次互动蓄力")
	for i in 55:t.tick(1.0/60)
	check(t.power>.3,"连续力度变化")
	await shot("蓄力")
	p.target.use()
	check(t.strokes==1 and t.moving(),"准星瞄准击球产生白球速度")
	check(not p.locked and p.life.data.cash==cash,"击球不锁定、不扣钱")
	for i in 600:t.tick(1.0/60)
	check(not t.moving(),"滚动自然停稳")
	check(t.balls[0].p.distance_to(Vector2(0,.69))>.10 or t.scratches>0,"白球位置真实变化")
	await shot("击球后")
	await face(t,Vector3(0,.04,2.05),Vector3(0,.88,0))
	t.interact()
	p.global_position=t.to_global(Vector3(4,.02,0))
	t.tick(.1)
	check(not t.active and not t.charging and t.strokes==0 and p.life.data.cash==cash,"玩家走开取消练习，无额外结算")
	check(not t.strike(Vector2.UP,1),"离桌禁止遥控击球")
func main_world()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui=current_scene.get_node("界面")
	var travel:Travel=ui.travel
	p=ui.player
	city=travel.city
	ui.day_night.running=false
	ui.day_night.hour=14
	travel.arrange(true)
	await frames(10)
	var stream=city._details.interiors
	var b:Dictionary=stream.blocks[0]
	var tr:Transform3D=b.face
	p.global_position=city.to_global(tr*Vector3(4.35,.12,-9.6))
	p.velocity=Vector3.ZERO
	city.follow(p.global_position)
	await frames(450)
	check(stream.mall.jobs.is_empty() and stream.life.todo.is_empty(),"现有开放世界商场流式陈设完整")
	var table:Node3D=stream.life.billiards
	check(is_instance_valid(table),"真实二楼自由台球实体")
	if is_instance_valid(table):
		check(table.position.y>5.1 and table.position.y<5.4,"位于二楼真实地面")
		await gameplay(table)
		# 桌四周 1m 外具备地面、无其它固定设备阻挡。
		for at in [Vector3(1.75,.1,0),Vector3(-1.75,.1,0),Vector3(0,.1,2.3),Vector3(0,.1,-2.3)]:
			var glob:Vector3=table.to_global(at)
			var down:=PhysicsRayQueryParameters3D.create(glob+Vector3.UP*.5,glob-Vector3.UP*.5,1)
			var hit:=table.get_world_3d().direct_space_state.intersect_ray(down)
			check(not hit.is_empty() and absf((hit.position as Vector3).y-glob.y)<.25,"台球桌四边保留可站地面 "+str(at))
	travel.arrange(false)
	unload_current_scene()
	await frames(5)
