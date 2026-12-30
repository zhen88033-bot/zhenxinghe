extends SceneTree
## DREAM_TEST=1，隔离用户目录，真实玩家步进穿过店门和后厨通道。
func _initialize() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or not "/.godot/test/" in OS.get_user_data_dir():
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	var art:=preload("res://脚本/沿街陈设.gd").new()
	var failed:=0
	var checks:=0
	for title in ["清汤拉面","网红火锅"]:
		for variant in 2:
			var room:=Node3D.new()
			root.add_child(room)
			var b:={layout=preload("res://脚本/沿街内景.gd").layout(title),variant=variant,w=4.2 if variant==0 else 5.32938,door=0.,title=title}
			art.room(room,b,true)
			var p:Player=preload("res://场景/玩家.tscn").instantiate()
			room.add_child(p)
			p.set_physics_process(false)
			p.global_position=Vector3(0,.15,.77)
			p.look_to(0,0)
			await physics_frame
			for dest in [-6.35,.72]:
				var direction:=1. if dest<0 else -1.
				var arrived:=false
				for frame in 240:
					await physics_frame
					p.step_move(direction,0,0,false,1./60.)
					if (p.position.z-dest)*direction<=0:
						arrived=p.is_on_floor()
						break
				checks+=1
				print(title," 镜像 ",variant," 目标 ",dest," 位置 ",p.position," 到达 ",arrived)
				if not arrived:failed+=1
			room.queue_free()
			await process_frame
	print("餐馆步行 ",checks," failures ",failed)
	quit(1 if failed else 0)
