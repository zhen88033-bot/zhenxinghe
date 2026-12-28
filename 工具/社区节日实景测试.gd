extends "res://工具/厂子测试.gd"
## 正式主场景，真实广场，居民正常日程，键鼠和步行；可选真实窗口截图。
const Cal:=preload("res://脚本/社区节日历.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const NpcBook:=preload("res://脚本/NPC人生账.gd")
var hub
var street
var shots:=""
var checks:=0
func v(ok:bool,s:String)->void:check(ok,s);checks+=int(ok)
func stand_for(n:Node3D)->Vector3:
	var q:Vector3=hub.to_local(n.global_position);return Vector3(q.x,.03,q.z+1.12)
func click(n:StaticBody3D)->bool:
	await put(stand_for(n));return await use(n,n.prompt())
func photo(s:String)->void:
	if shots=="":return
	for i in 9:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(s+".png"))
func season(y:int,m:int,d:int,h:float,weather:int)->void:
	ui.day_night.date=DayNight.day_of(y,m,d);ui.day_night.hour=h;ui.day_night.preview=weather
	await put(Vector3(0,.03,7));await frames(15)
	var k:=Cal.event(ui.day_night.date)
	if Cal.is_open(k,h,weather):
		# 原街坊按真实世界刷新节奏更新，刚切日期时要等天气与NPC同帧稳定。
		await until(func():return hub.opened and hub.kind==k and hub.host.visible and hub.host.activity=="节日主持",8.)
func memory_for(k:String)->bool:
	var profile:Dictionary=Npc.get_(p.life,hub.host.npc_profile.get("id",""))
	if profile.is_empty():return false
	var m:Dictionary=NpcBook.impression(profile,Npc.player_id(p.life))
	return m.memory.any(func(e):return e.day==ui.day_night.date and e.event=="合作" and k in e.detail)
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	var args:=OS.get_cmdline_user_args()
	if "实拍" in args:
		if DisplayServer.get_name()=="headless":quit(2);return
		shots=args[-1];DirAccess.make_dir_recursive_absolute(shots)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;ui.day_night.running=false;travel.arrange(true)
	p.life.data.enabled=false;p.life.data.erase("story")
	street=travel.get_node("街上").neighborhood;hub=street.festival;unit=hub
	v(is_instance_valid(hub) and is_instance_valid(hub.host),"真实原星华广场同一主持人加载")
	if not is_instance_valid(hub.host):quit(1);return
	await season(2026,2,17,15,7)
	v(await click(hub.reader),"E阅读实体春节牌")
	v(await click(hub.cards[hub._correct()]) and hub.carry.thing==hub.paper,"E领取实际下联")
	v(await walk([Vector3(2.72,.03,1.12),stand_for(hub.stick)],.40),"抱纸沿原广场走到门框")
	v(await use(hub.stick,"实际门框贴下联") and hub.done,"真实贴好春联")
	v(await click(hub.submit) and memory_for("春节"),"到实际主持人面前验收，写入同一实际NPC春节合作记忆")
	# 从未加载地块切入时，街坊可能尚未流式挂出；在真实到场后核对实体主持。
	v(hub.opened and hub.host.visible and hub.host.activity=="节日主持","实际到场后春节原韩姨日程调至节日棚")
	await put(Vector3(0,.03,5));aim(hub.to_global(Vector3(0,1.3,-.7)));await photo("春节真实活动棚")
	await season(2026,9,25,18,5)
	v(hub.opened and hub.kind=="中秋" and hub.host.activity=="节日主持","同一居民实际中秋活动日程")
	v(await click(hub.reader),"阅读中秋灯谜牌")
	for i in hub._lantern_order():
		v(await walk([stand_for(hub.lanterns[i])],.42),"本人实际步行至下一盏灯")
		v(await use(hub.lanterns[i],"亲自点亮灯笼"),"真实按E点灯")
	v(hub.done and hub.lamps.all(func(l):return l.visible),"实际三灯可见点亮")
	v(await click(hub.submit) and memory_for("中秋"),"同一主持人审核中秋活动，实际持久合作记忆")
	await put(Vector3(0,.03,8.4));aim(hub.to_global(Vector3(0,1.5,3.8)));await photo("中秋三盏真实灯笼")
	await season(2026,9,25,22,5)
	v(not hub.opened and not hub.host_active(hub.host),"收摊后主持退出活动原日程恢复")
	print("社区节日正式主场景：",checks,"项通过，",failed,"项失败")
	quit(int(failed>0))
