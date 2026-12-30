extends SceneTree
const Room := preload("res://脚本/同游房间.gd")
var room := Room.new()
var role := OS.get_cmdline_user_args()[0]
var pose := PackedFloat32Array([0,0,0,0,0,0])
var prev := 0
var peak := false
var released := false
var seen := false
var moved := false

func _initialize():
	if not OS.has_environment("DREAM_TEST"):
		quit(2)
		return
	assert(not Room.valid_address("0.0.0.0","5555"))
	assert(not Room.valid_address("127.0.0.1","65536"))
	assert(not Room.valid_address("host","abc"))
	room.start(role=="host","127.0.0.1",38245,pose)

func _process(_dt):
	room.poll(pose)
	if room.count != prev:
		print(role," id=",room.me," members=",room.count)
		prev = room.count
		if prev == 8: peak = true
		if peak and prev == 7: released = true
	if role == "move" and room.me:
		pose[0] = minf(1.2,pose[0]+0.04)
		pose[3] = 1.5
		pose[5] = 1
	for id in room.states:
		var p = room.states[id]
		if not moved and p[0] > 0.6 and p[3] == 1.5 and p[5] == 1:
			moved = true
			print(role," saw movement yaw jump from ",id)
	if room.failure:
		var ok := (role=="ninth" and room.failure.contains("已满") and not room.me) or (role!="ninth" and peak and room.failure.contains("关闭"))
		print(role," ",room.failure," pass=",ok)
		room.close()
		quit(0 if ok else 1)
	elif role=="drop" and peak and FileAccess.file_exists(OS.get_environment("SYNC")+"/leave"):
		room.close()
		quit()
	elif role=="host" and released and room.count==8 and moved:
		if not seen:
			seen = true
			finish()
	elif Time.get_ticks_msec()>30000:
		print("timeout ",role)
		quit(1)
	return false

func finish():
	await create_timer(1).timeout
	print("PASS capacity, motion, release and replacement")
	room.close()
	quit()
