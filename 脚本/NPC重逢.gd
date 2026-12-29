extends Node3D
## 旧同学在成年以后按自己的休息时间来到同一个世界的广场。不会强制触发、传送玩家或复制新档案。
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Book:=preload("res://脚本/NPC人生账.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Spot:=preload("res://脚本/人生互动.gd")
var life
var visitor:Node3D
var spot:StaticBody3D
var visitor_id:=""
var chosen_day:=-1
var player_identity:=""
var target:=Vector3.ZERO
var retiring:=false
var poll:=0.0
var stride:=0.0

func setup(owner_life)->void:
	life=owner_life
	name="旧同学广场来访"
	life.world.city.add_child(self)

func reset()->void:
	if is_instance_valid(visitor):
		remove_child(visitor)
		visitor.queue_free()
	visitor=null;spot=null;visitor_id="";chosen_day=-1;player_identity="";retiring=false

func plaza()->Vector3:
	return to_local(life.world.city.get_node("地标/星华广场").global_position)

func entry()->Vector3:return plaza()+Vector3(-8,.12,-8)
func stay()->Vector3:return plaza()+Vector3(-4,.12,-4.7)

func _appear(id:String,day:int)->void:
	var p:=Npc.get_(life.player.life,id)
	if p.is_empty():return
	var a:=Actor.new()
	var person_seed:int=p.get("appearance_seed",hash(id))
	var sex:String=p.get("sex","未知")
	if sex=="未知":sex="女" if posmod(person_seed,2)==0 else "男"
	a.classmate({"k":person_seed,"s":sex,"n":p.name})
	a.coat=a.coat.lerp(Color("5a6974"),.5)
	a.grown(p.job,sex=="女",person_seed,Book.age_at(p,day))
	a.look.merge({"hair":a.hair,"skin":a.skin_tone},true)
	a.gear=false
	add_child(a);visitor=a
	a.position=entry()
	visitor_id=id;chosen_day=day;retiring=false;target=stay()
	spot=Spot.make(a,Vector3.ZERO,Vector3(.65,1.8,.65),"和旧同学"+p.name+"说话",_talk)
	var label:=Label3D.new()
	label.text=p.name;label.font=preload("res://资源/字体.tres");label.font_size=40
	label.pixel_size=.004;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.visibility_range_end=15
	a.add_child(label);label.position.y=2.05

func _talk()->void:
	if not is_instance_valid(visitor) or not visitor.visible or not life.world.in_city or life.player.riding:return
	if visitor.global_position.distance_to(life.player.global_position)>3.2:return
	var p:=Npc.get_(life.player.life,visitor_id)
	if p.is_empty() or not p.alive:return
	var who:=Npc.player_id(life.player.life)
	var old:=Book.reunion_memory(p,who,life.day.date)
	if old.is_empty():return
	var where:=String(old.detail).split(" · ")[0]
	var now_line: String="这几年"+("还在读书" if p.phase=="进修" else "在做"+p.job)+"，你呢？"
	var elapsed:=maxi(1,(life.day.date-int(old.day))/365)
	var words:="还记得%d年前在%s的日子吗？"%[elapsed,where]
	if old in Book.key_memories(p,who):
		words="还记得%d年前那件事吗？%s。"%[elapsed,old.detail]
		if String(old.detail).contains("真实同学互助"):words="还记得%d年前咱们在%s课间交换练习本、一起做题吗？"%[elapsed,where]
		elif old.event in ["失约","冲突"]:words="那次的事我还记得：%s。咱们慢慢聊。"%old.detail
	var promise_result:Dictionary=life.promise.result_for(p)
	if not promise_result.is_empty():
		if promise_result.state=="守约":words="那本实训手册我还记得，你当时"+("提前改约又按时" if promise_result.rescheduled else "按时")+"把它送回来了。谢谢你！"
		else:words="那次说好了还手册，结果没按时来，我还记得。"+("后来你补交道歉了。" if promise_result.apologized else "咱们慢慢聊。")
	life.hud.say("%s：好久不见！%s%s"%[p.name,words,now_line],7)
	var clue:Node3D=life.promise.nearby_vacancy(visitor,p)
	if is_instance_valid(clue):
		var old_id:=visitor_id
		var near_:Callable=func():return is_instance_valid(visitor) and visitor_id==old_id and life.world.in_city and visitor.global_position.distance_to(life.player.global_position)<3.2
		life.hud.asks.ask(p.name,"我刚看到附近的"+String(clue.name)+"有招工牌，要找工作的话可以去试试。录用还得靠你自己。",["请标记招工地点","谢谢，不用了"],func(i:int):
			if i==0 and near_.call() and is_instance_valid(clue) and life.promise.nearby_vacancy(visitor,p)==clue:
				life.promise._guide(clue,String(clue.name)+" · 实际招工牌")
				life.hud.say("已标记招工地点。到现场和管事的谈并亲自试工。",5),near_)
	Npc.encounter(life.player.life,p,life.day.date,"星华广场","和旧同学重逢","同学","聊天")

func _process(dt:float)->void:
	if not life or not life.active() or not life.s.alive or not life.world.in_city:
		if is_instance_valid(visitor):reset()
		return
	if get_tree().paused:return
	var identity:=Npc.player_id(life.player.life)
	if player_identity!=identity:
		reset();player_identity=identity
	var day:int=life.day.date
	var hour:float=life.day.hour
	if is_instance_valid(visitor) and to_global(stay()).distance_to(life.player.global_position)>125:
		reset();player_identity=identity;return
	poll-=dt
	if poll<=0:
		poll=.65
		var weekend:bool=Time.get_date_dict_from_unix_time(day*86400).weekday in [0,6]
		var allowed:bool=life.years()>=18 and (weekend and hour>=11 and hour<20 or hour>=17 and hour<20)
		if is_instance_valid(visitor):
			var p:=Npc.get_(life.player.life,visitor_id)
			if day!=chosen_day or not allowed or p.is_empty() or not p.alive or hour>=p.habits.sleep:
				retiring=true;target=entry()
		elif allowed and to_global(stay()).distance_to(life.player.global_position)<95:
			var choices:=Book.reunion_candidates(Npc.book(life.player.life,false),identity,day)
			if not choices.is_empty():
				var id:String=choices[posmod(day,choices.size())]
				_appear(id,day)
	if not is_instance_valid(visitor):return
	var diff:=target-visitor.position
	var d:=diff.length()
	if d>.03:
		var step:=minf(d,dt*1.6)
		visitor.position+=diff.normalized()*step;stride+=step*4.0
		visitor.pose(atan2(-diff.x,-diff.z),0,stride,false,false,false,false,false,Vector3.FORWARD)
		return
	if retiring:
		reset();player_identity=identity
	else:visitor.pose(visitor.rotation.y,0,0,false,false)
