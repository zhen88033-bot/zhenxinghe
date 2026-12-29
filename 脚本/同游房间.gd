extends RefCounted
## 独立 ENet 主机，无场景 RPC、转发、文件或对象反序列化。
## 频道 0 可靠控制消息，频道 1 有序、不重发的姿态与完整近场快照。
signal door_requested(id: int, index: int)
signal corrected(at: Vector3)

const VERSION := 0x585301
const FULL := 8
const RANGE := 120.0
const INTERVAL := 0.1
const TIMEOUT := 12000
const RELIABLE := ENetPacketPeer.FLAG_RELIABLE
const POSE_BYTES := 24 # 位置 xyz、朝向、俯仰、腾空，均为 float32

var net: ENetConnection
var server: ENetPacketPeer
var hosting := false
var me := 0
var count := 0
var states := {} # 房间编号 -> PackedFloat32Array
var doors := PackedByteArray()
var failure := ""
var _members := {} # ENetPacketPeer -> 由主机分配的编号，房间内不复用
var _next := 2
var _last := {}
var _last_door := {}
var _allowance := {}
var _sent := 0
var _heard := 0

static func valid_address(ip: String, port: String) -> bool:
	if not ip.is_valid_ip_address() or ":" in ip: return false
	var first := ip.get_slice(".",0).to_int()
	if first < 1 or first > 223: return false
	return port.length() <= 5 and port.is_valid_int() and port.to_int() >= 1024 and port.to_int() <= 65535

static func position_of(p: PackedFloat32Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func start(host: bool, ip: String, port: int, initial: PackedFloat32Array) -> void:
	hosting = host
	if not valid_address(ip,str(port)):
		failure = "请填写有效 IPv4 和 1024–65535 端口"
		return
	net = ENetConnection.new()
	_heard = Time.get_ticks_msec()
	if host:
		# 留握手位，满员时由主机明确回绝，不让第九人等超时。
		if net.create_host_bound(ip,port,16,2) != OK:
			failure = "无法监听，请检查本机地址与端口占用"
			return
		me = 1
		count = 1
		states[me] = initial
	else:
		if net.create_host(1,2) == OK:
			server = net.connect_to_host(ip,port,2,VERSION)
		if not server: failure = "连接失败"

func close() -> void:
	if not net: return
	if not failure or me or server:
		for peer in net.get_peers():
			if peer.is_active(): peer.peer_disconnect_now(1)
		net.destroy()
	net = null

func poll(local: PackedFloat32Array) -> void:
	if failure or not net: return
	var now := Time.get_ticks_msec()
	if hosting: states[1] = local
	for i in 128:
		var event := net.service()
		if event[0] == ENetConnection.EVENT_NONE: break
		var peer: ENetPacketPeer = event[1]
		match event[0]:
			ENetConnection.EVENT_CONNECT:
				if hosting: _admit(peer,event[2],now)
			ENetConnection.EVENT_DISCONNECT:
				if hosting: _remove(peer)
				else: failure = "房间已满（8/8）" if event[2] == FULL else "主机已关闭或连接中断"
			ENetConnection.EVENT_RECEIVE:
				var data := peer.get_packet()
				if hosting: _receive(peer,event[3],data,now)
				else: _snapshot(event[3],data,now)
			_: failure = "网络错误"
		if failure: return
	if hosting:
		for peer in _members.keys():
			if now - _last[_members[peer]] > TIMEOUT:
				peer.peer_disconnect_now(0)
				_remove(peer)
	elif now - _heard > TIMEOUT:
		failure = "连接超时，请检查主机、地址和防火墙"
	if now - _sent < INTERVAL*1000 or not me: return
	_sent = now
	if hosting:
		for peer in _members:
			peer.send(1,_nearby(_members[peer]),0)
	else:
		server.send(1,local.to_byte_array(),0)
	net.flush()

func _admit(peer: ENetPacketPeer, version: int, now: int) -> void:
	if version != VERSION or count >= FULL:
		peer.peer_disconnect(FULL if count >= FULL else 2)
		return
	var id := _next
	_next += 1
	_members[peer] = id
	_last[id] = now
	states[id] = states[1]
	count = states.size()
	var welcome := PackedByteArray()
	welcome.resize(16)
	welcome.encode_u32(0,id)
	var spawn := position_of(states[1])
	welcome.encode_float(4,spawn.x)
	welcome.encode_float(8,spawn.y)
	welcome.encode_float(12,spawn.z)
	peer.send(0,welcome,RELIABLE)

func _remove(peer: ENetPacketPeer) -> void:
	if not _members.has(peer): return
	var id: int = _members[peer]
	_members.erase(peer)
	states.erase(id)
	_last.erase(id)
	_last_door.erase(id)
	_allowance.erase(id)
	count = states.size()

func request(index: int) -> void:
	if not me or index < 0 or index >= doors.size(): return
	if hosting: _use(me,index,Time.get_ticks_msec())
	else: server.send(0,PackedByteArray([index]),RELIABLE)

func _use(id: int, index: int, now: int) -> void:
	if index >= doors.size() or now - _last_door.get(id,-500) < 400: return
	_last_door[id] = now
	door_requested.emit(id,index)

func _receive(peer: ENetPacketPeer, channel: int, data: PackedByteArray, now: int) -> void:
	if not _members.has(peer): return
	var id: int = _members[peer]
	if channel == 0 and data.size() == 1:
		_use(id,data[0],now)
		return
	if channel != 1 or data.size() != POSE_BYTES: return
	var elapsed: float = (now - _last[id])*0.001
	if elapsed < 0.04: return
	var p := data.to_float32_array()
	var at := position_of(p)
	var old := position_of(states[id])
	var delta := at-old
	if not at.is_finite() or not is_finite(p[3]) or not is_finite(p[4]): return
	if absf(p[3]) > 3.15 or absf(p[4]) > 1.58 or p[5] not in [0.0,1.0]: return
	# 步行、冲刺、台阶与自由落体。主机只接受合理位移，不模拟远处碰撞。
	var dt := minf(elapsed,1.0)
	# 把网络抖动的余量作为可用路程累计，不能每包都多走一步。
	var distance := Vector2(delta.x,delta.z).length()
	var budget := minf(0.65,_allowance.get(id,0.65)) + 6.5*dt
	if at.length() > 110000 or at.y < -500 or at.y > 420 or distance > budget or delta.y > 6*dt+.5 or delta.y < -27*dt-.5:
		peer.send(0,PackedFloat32Array([old.x,old.y,old.z]).to_byte_array(),RELIABLE)
		_last[id] = now
		return
	_allowance[id] = budget-distance
	states[id] = p
	_last[id] = now

func _nearby(id: int) -> PackedByteArray:
	var data := PackedByteArray([count,doors.size()])
	data.append_array(doors)
	var at := position_of(states[id])
	for other in states:
		if other == id or at.distance_squared_to(position_of(states[other])) > RANGE*RANGE: continue
		var offset := data.size()
		data.resize(offset+4)
		data.encode_u32(offset,other)
		data.append_array(states[other].to_byte_array())
	return data

func _snapshot(channel: int, data: PackedByteArray, now: int) -> void:
	if channel == 0:
		if not me and data.size() == 16: me = data.decode_u32(0)
		elif not me or data.size() != 12: return
		var at := position_of(data.slice(-12).to_float32_array())
		if at.is_finite():
			_sent = now # 本帧采集的还是校正前的位置
			corrected.emit(at)
		return
	if not me or data.size() < 2 or data[0] > FULL or data[1] != doors.size(): return
	var begin := 2 + doors.size()
	if data.size() < begin or data.size() > begin+7*28 or (data.size()-begin)%28: return
	count = data[0]
	doors = data.slice(2,begin)
	states.clear()
	for offset in range(begin,data.size(),28):
		var p := data.slice(offset+4,offset+28).to_float32_array()
		if position_of(p).is_finite() and is_finite(p[3]) and is_finite(p[4]):
			states[data.decode_u32(offset)] = p
	_heard = now
