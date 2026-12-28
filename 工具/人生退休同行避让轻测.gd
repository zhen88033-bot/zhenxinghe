extends SceneTree
const Family:=preload("res://脚本/人生家庭场景.gd")
const Actor:=preload("res://脚本/旅人.gd")
class TestLife extends RefCounted:
	var player:Player
	var s:Dictionary={alive=true}
	func active()->bool:return true
class Walk extends Node3D:
	var walk_key:="partner"
func _initialize():run.call_deferred()
func run():
	var f:=Family.new()
	root.add_child(f);f.set_process(false)
	var p:Player=preload("res://场景/玩家.tscn").instantiate();root.add_child(p);p.set_physics_process(false)
	var life:=TestLife.new();life.player=p;f.life=life
	f.adult_play=Walk.new();f.add_child(f.adult_play)
	var actor:=Actor.new();actor.gear=false;actor.grown("退休居民",true,810,65,false);f.add_child(actor)
	actor.position=Vector3(-1.0,.1,0);p.position=Vector3.ZERO
	var row:Dictionary={actor=actor,route=PackedVector3Array([Vector3(2,.1,0)]),goal=Vector3(2,.1,0),walk=0.,exiting=false}
	f.members.partner=row
	var detour:=false;var min_gap:=INF
	for i in 150:
		f._move(row,.1)
		min_gap=minf(min_gap,actor.global_position.distance_to(p.global_position))
		if absf(actor.position.z)>.5:detour=true
		if row.route.is_empty():break
	var ok:bool=detour and row.route.is_empty() and actor.position.distance_to(row.goal)<.12 and min_gap>=.60
	print("ACTOR WALK AROUND PLAYER ",ok," detour=",detour," minimum gap=",min_gap," end=",actor.position)
	f.queue_free();p.queue_free();await process_frame
	quit(0 if ok else 1)
