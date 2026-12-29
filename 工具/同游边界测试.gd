extends SceneTree
const Room := preload("res://脚本/同游房间.gd")
var host := Room.new()
var client := Room.new()
var local := PackedFloat32Array([0,0,0,0,0,0])
var remote := local.duplicate()
var corrections := 0
var uses := 0
var online := false

func _initialize():
	if not OS.has_environment("DREAM_TEST"):
		quit(2)
		return
	host.doors.append(0)
	client.doors.append(0)
	host.door_requested.connect(func(id,index):
		assert(id==2 and index==0)
		uses += 1
		host.doors[index] = 1)
	client.corrected.connect(func(_p): corrections += 1)
	host.start(true,"127.0.0.1",38440,local)
	client.start(false,"127.0.0.1",38440,remote)
	online = true
	test.call_deferred()

func _process(_dt):
	if online:
		host.poll(local)
		client.poll(remote)
	if Time.get_ticks_msec() > 10000: quit(1)
	return false

func test():
	await create_timer(.6).timeout
	assert(client.me==2 and client.count==2 and corrections==1)
	client.request(0)
	client.request(0)
	client.request(19)
	await create_timer(.3).timeout
	assert(uses==1 and client.doors[0]==1)
	print("PASS client door request, debounce, replication")
	remote[0] = 8000
	await create_timer(.4).timeout
	assert(host.states[2][0]==0 and corrections>1)
	remote[0] = NAN
	await create_timer(.25).timeout
	assert(host.states[2][0]==0)
	print("PASS invalid displacement corrected and nonfinite position rejected")
	remote[0] = 0
	local[0] = 121
	await create_timer(.4).timeout
	assert(client.count==2 and client.states.is_empty())
	local[0] = 119
	await create_timer(.4).timeout
	assert(client.states.has(1))
	print("PASS interest exit and reentry")
	client.close()
	host.close()
	online = false
	quit()
