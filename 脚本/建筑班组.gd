extends "res://脚本/单位.gd"
const Art := preload("res://脚本/建筑造型.gd")
const Task := preload("res://脚本/建筑活计.gd")
const SITE := Transform3D(Basis(Vector3.UP,0.3550599673),Vector3(-2469.17,0,-3615.086))
const NO_TRIAL := "眼下停工，看看工棚旁的告示再来"
const PITCH := "白天来，先试一件，换工服开工。想走随时来领钱。"
var ASK := ["以前干过吗？","那就露一手。","跟着黄标走，瞄准按住 E。","先试一件，算工钱。"]
var job: String
var desk: Vector3
var signboard: Label3D
var worker := Errands.Walker.new()
var worker_spot: StaticBody3D
var climb := preload("res://脚本/爬梯.gd").new()
var travel: Travel
var carry := preload("res://脚本/手上动作/搬.gd").new()
var driving := false
var was_down := true
var clock := 0.0
var slow := 0.0
var made := false

func setup(title: String, role: String, who: String, at: Vector3) -> void:
	name = title
	job = role
	boss = who
	transform = SITE
	desk = at
	gate = at+Vector3(0,0,2)
	shift = Vector2(6.5,19)

func link(t: Travel, ui) -> void:
	travel = t
	link_post(job,t,ui)
	carry.player = player
	player.life.restored.connect(refresh)

func build() -> void:
	var s := Shaper.quick()
	s.at(desk.x,0,desk.z)
	s.solid_box(-3,0,-2,3,2.7,-1.9,Shaper.PLAIN,Art.WHITE)
	for x in [-3,3]:
		Art.block(s,Vector3(x,1.35,-0.4),Vector3(0.1,2.7,3.2),Art.WHITE,true)
		Art.block(s,Vector3(x,1.35,1.2),Vector3(0.15,2.7,0.16),Art.BLUE)
	s.solid_box(-3.25,2.65,-2.2,3.25,2.85,1.5,Shaper.PLAIN,Art.BLUE)
	s.box(-3,2.15,1.12,3,2.7,1.24,Shaper.PLAIN,Art.BLUE)
	s.solid_box(-0.45,0,-0.4,0.45,0.44,0.15,Shaper.PLAIN,Art.SUN)
	s.solid_box(-1.1,0.68,0.4,1.1,0.77,1.1,Shaper.PLAIN,Art.BRICK)
	for x in [-1,1]: Art.block(s,Vector3(x,0.36,0.75),Vector3(0.1,0.72,0.6),Art.DARK)
	s.solid_box(1.5,0,-0.35,2.65,1.96,0.35,Shaper.PLAIN,Art.BLUE)
	for x in [1.8,2.36]:
		Art.block(s,Vector3(x,1,0.36),Vector3(0.53,1.84,0.04),STEEL)
		Art.block(s,Vector3(x+0.16,1,0.41),Vector3(0.05,0.29,0.07),DARK)
		for i in 4: Art.block(s,Vector3(x,1.54+0.07*i,0.4),Vector3(0.27,0.024,0.02),DARK)
	s.box(-2.7,0.5,0,-1.4,1.85,0.1,Shaper.PLAIN,DARK)
	s.box(-1.4,0.82,-0.08,1.4,1.45,0.02,Shaper.PLAIN,Art.WHITE)
	s.pop()
	_done(s,"值班板房",350)
	_word(name,desk+Vector3(0,2.42,1.26),0.36)
	_red_paper(Transform3D(Basis.IDENTITY,desk+Vector3(-2.05,1.16,0.12)),"招"+job,"7—18 时　满十八岁\n底薪45＋计件\n找"+boss+"试工")
	signboard = _word("",desk+Vector3(0,1.15,0.04),0.11,DARK)
	_chief(_person(false,"工程师",48,513),desk,PI)
	var locker := Spot.make(self,desk+Vector3(2.08,0,0.45),Vector3(1.2,2,0.3),"",post.locker)
	locker.words = post.locker_words
	worker.actor = _person(false,"建筑工人",35,581)
	worker.at = desk+Vector3(4,0,0)
	worker_spot = Spot.make(worker.actor,Vector3.ZERO,Vector3(0.75,1.7,0.75),"跟师傅说话",chat)
	climb.station = self
	add_child(climb)
	add_child(carry)
	carry.build()
	construct()
	made = true
	_changed()

func _help() -> void: hud._help(8)
func construct() -> void: pass
func refresh() -> void:
	if climb.on: climb.let_go()
	slow = 0
func stopped() -> String: return ""
func allowed() -> bool: return true
func work(_dt: float) -> void: pass
func cleanup() -> void: pass
func complete(_title: String) -> void: pass
func geared(_on: bool) -> void: pass
func chat() -> void: post.say("找"+boss+"试工，干到一半也能回来结账。")
func release_load() -> void:
	if carry.thing: carry.free_hands().queue_free()

func mount() -> void:
	if player.held or player.riding or player.flying or hands_full(): return
	driving = true
	was_down = true
	player.held = true
	player.glide = Vector3.ZERO

func dismount() -> void:
	if not driving: return
	driving = false
	player.held = false
	player.hint.emit("")

func leaving() -> bool:
	var down := pressing()
	if player.locked or player.flying or not world.in_city or (down and not was_down):
		dismount()
		return true
	was_down = down
	return false

func trial() -> Task: return next_piece() if stopped()=="" else null
func next_piece() -> Task: return null

func _physics_process(dt: float) -> void:
	if not made or not world: return
	climb.tick(dt)
	slow -= dt
	if slow<=0:
		slow = 0.5
		_awake = world.in_city and to_local(player.global_position).length()<AWAKE
		update_day()
	if not _awake: return
	clock += dt
	_tick_chief(dt)
	work(dt)

func update_day() -> void: pass

func coworker(at: Vector3, yaw: float, active := true) -> void:
	worker.at = at
	worker.yaw = yaw
	_pose(worker)
	if active: worker.actor.reach(1,Vector3(0.16,1.02+0.25*sin(clock*4),-0.44))

func access(foot: Vector3, h: float, landing: Vector3) -> void:
	var s := Shaper.quick()
	s.at(foot.x,foot.y,foot.z-0.45)
	Art.ladder(s,h)
	_done(s,"直梯",160)
	for high in [false,true]:
		var pos := foot+Vector3(0,h-0.42 if high else 0,-0.45)
		Spot.make(self,pos,Vector3(1.1,1.85,0.55),"下梯" if high else "上梯　W/S 攀爬　E 松手",func():
			if allowed() and not hands_full(): climb.start(foot,h,0,Vector3.UP,landing,high))
