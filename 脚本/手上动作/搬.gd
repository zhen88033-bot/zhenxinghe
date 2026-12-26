extends Node3D
## 两手端着、抱着一样东西走：纸箱、袋子、布景。东西随时能放，按 E 做什么由给东西的那边定。
const Passer := preload("res://脚本/沿街居民.gd")
var player: Player
var thing: Node3D          # 手里的东西，还挂在原来的父节点下
var act := Callable()      # 眼前没别的可按时按 E
var words := Callable()
var lost := Callable()     # 上车、飞起来、离城，拿不住了
var hold := Vector3(0,-0.62,0.72)   # 东西的底在眼睛的右、上、前多远
var turn := 0.0            # 东西相对人转多少
var grip := 0.24           # 两手隔开多宽的一半
var lift := 0.12           # 手托在底往上多高

func build() -> void:
	name = "搬"
	process_physics_priority = 6   # 人动完了再摆

func take(t: Node3D, prompt_: Callable, use_: Callable, lost_: Callable, slow := 0.85) -> void:
	thing = t
	words = prompt_
	act = use_
	lost = lost_
	player.spare = self
	player.stride = slow

func free_hands() -> Node3D:
	var t := thing
	thing = null
	if player:
		if player.spare==self: player.spare = null
		player.stride = 1.0
	return t

func over(d: Node3D) -> bool: return d is Passer
func prompt() -> String: return words.call()
func use() -> void: act.call()
func ahead() -> Vector3: return Vector3(-sin(player.facing()),0,-cos(player.facing()))

func _physics_process(_dt: float) -> void:
	if thing==null: return
	if player.riding or player.flying or player.held:
		lost.call()
		return
	var fore := ahead()
	var right := fore.cross(Vector3.UP)
	var from := player.eye()
	var at := from+right*hold.x+Vector3.UP*hold.y+fore*hold.z
	thing.global_transform = Transform3D(Basis(Vector3.UP,player.facing()+turn),at)
	var a: Node3D = player._avatar
	if player.baby: return
	if not (player.third_person and player._boom>0.65):
		a.visible = true
		a.pose(player.facing(),0,0,false,false,false,false,true)
		a.transform = player.cam.transform.translated_local(Vector3(0,-1.47,0))
	elif not a.visible: return
	var into := a.global_transform.affine_inverse()
	for i in 2: a.reach(i,into*(at+right*(i*2-1)*grip+Vector3.UP*lift-fore*0.1))
