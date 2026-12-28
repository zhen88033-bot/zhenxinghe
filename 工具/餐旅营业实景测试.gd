extends "res://工具/物流测试.gd"
## DREAM_TEST=1 XDG_DATA_HOME=.godot/test/h-scene godot --headless --fixed-fps 60 --script res://工具/餐旅营业实景测试.gd
## 实拍另加 --windowed --resolution 1280x720 -- 实拍；只拍游戏真实活动，不伪造云端画面。
const HBook:=preload("res://脚本/餐旅营业账.gd")
var stream
var folk
var photos:=false
var camera:Camera3D
var assertions:=0
func check(ok:bool,label:String)->void:
	assertions+=1
	super(ok,label)
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	photos="实拍" in OS.get_cmdline_user_args()
	if photos and DisplayServer.get_name()=="headless":
		print("headless无真实渲染，拒绝伪造截图");quit(2);return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	ui=current_scene.get_node("界面");travel=ui.travel;p=travel.player
	ui.day_night.running=false;travel.arrange(true);travel.day_night.hour=12
	p.life.data.enabled=true;p.life.data.cash=500;p.can_drive=true
	p.set_physics_process(false)
	stream=travel.city._details.interiors;folk=stream.folk
	if photos:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		camera=Camera3D.new();current_scene.add_child(camera);camera.fov=70;camera.current=true
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/餐旅营业实拍"))
	var found:Dictionary={}
	var spots: Array[Vector3]=[Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list:=travel.city.places.filter(func(q):return q.k==kind)
		list.sort_custom(func(a,b):return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for q in list.slice(0,3):spots.append(Vector3(q.get("gx",q.x),0,q.get("gz",q.z)))
	for at in spots:
		await process_frame
		travel.city.follow(travel.city.to_global(at))
		for cell in travel.city._details.live.values():
			if not cell or not cell.has_meta("bays"):continue
			for b in cell.get_meta("bays"):
				if b.layout in [5,6,7,14] and not found.has(b.layout) and stream.business(b.seed_id,b.index,12):found[b.layout]=b.face
		if found.size()==4:break
	for k in [5,7,6,14]:
		check(found.has(k),"真实地图行业门店 "+str(k))
		if found.has(k):await visit(k,found[k])
	await hospital()
	check(HBook.valid(HBook.data(p.life,false)),"真实营业账可保存")
	print("H ACTUAL SCENE ",assertions," assertions failures ",failed)
	quit(1 if failed else 0)
func visit(k:int,face:Transform3D)->void:
	p.global_position=travel.city.global_transform*face*Vector3(0,.15,1.4)
	travel._surround(true);await frames(45)
	p.global_position=travel.city.global_transform*face*Vector3(0,.15,-2.1)
	var s:Dictionary={}
	for i in 160:
		await physics_frame
		for q in folk.shops.values():
			if q.b.face.origin.distance_to(face.origin)<.5 and is_instance_valid(q.get("hospitality")):s=q
		if s:break
	check(not s.is_empty(),"营业状态流送 "+str(k))
	if s.is_empty():return
	await operation(s.hospitality)
func hospital()->void:
	var city:City=travel.city
	var place:Dictionary={}
	for q in city.places:
		if q.n=="鸿雁医院" and q.k=="医院":place=q;break
	if place.is_empty():check(false,"真实医院位置");return
	p.global_position=city.to_global(Vector3(place.gx,.3,place.gz));travel._surround(true);await frames(35)
	var Ward:=preload("res://脚本/户籍.gd")
	var o:Node3D
	for t in Ward.around(city,Vector2(place.gx,place.gz),130,"wards"):
		var info:Dictionary=city.tenants.ward_info(t)
		if info and info.kind=="住院":
			p.global_position=city.to_global(city.tenants._ward_step(info)+Vector3.UP*.3);await frames(40);o=city.tenants.ward;break
	if not is_instance_valid(o):check(false,"真实住院楼");return
	var core=o.core
	p.global_position=core.to_global(Vector3(2.4,core.levels[0]+.03,1.1));await frames(50)
	if not o.floors.has(1):check(false,"真实食堂楼层");return
	var floor_=o.floors[1];floor_.finish(true)
	for r in floor_.rooms:
		if r.kind!="餐厅" or not is_instance_valid(r.get("hospitality")):continue
		p.global_position=r.node.to_global(Vector3(0,.14,-1));await frames(15)
		await operation(r.hospitality);return
	check(false,"真实医院食堂岗位")
func operation(u)->void:
	var s=u.service
	check(is_instance_valid(s) and s.board.is_inside_tree(),"实体经营台 "+u.venue_title)
	p.global_position=u.room.to_global(Vector3(1.55,.02,-.45));p.velocity=Vector3.ZERO
	var before:int=s.ledger.npc_done
	var sales:int=s.ledger.sales
	var observed:=false
	for j in 350:
		s.tick(.18)
		if not observed and is_instance_valid(s.worker) and not s.ticket.is_empty() and s.ticket.owner=="npc":
			observed=true
			if photos:
				var at_:Vector3=s.worker.position+Vector3(0,1.65,1.4)
				var look:Vector3=s.worker.position+Vector3(0,1,0)
				camera.look_at_from_position(u.room.to_global(at_),u.room.to_global(look))
				for i in 5:await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://.godot/餐旅营业实拍/H%d同事%s.png"%[u.kind,u.venue_title])
		if s.ledger.npc_done>before:break
		if j%12==0:await physics_frame
	check(observed,"实景NPC自己走动接单 "+u.venue_title)
	check(s.ledger.npc_done>before and s.ledger.sales>sales,"实景营业交付记账 "+u.venue_title)
	check(u.post.row().count==0,"实景顾客消费不发玩家工资 "+u.venue_title)
	if u.kind==14:check(s.ledger.room=="入住","真实宾馆房态已入住")
