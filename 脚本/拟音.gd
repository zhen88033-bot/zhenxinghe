class_name Foley
extends RefCounted
## 短声挂在动作来源上，随物件移动和卸载。内部子节点不参与商品、球和家具的编号。
const SHUTTER := preload("res://资源/拟音/shutter.wav")
const MESSAGE := preload("res://资源/拟音/message.wav")
const VANE := preload("res://资源/拟音/vane.wav")
const MOO := preload("res://资源/拟音/moo.wav")
const DIG := preload("res://资源/拟音/dig.wav")
const CARTON := preload("res://资源/拟音/carton.wav")
const TAPE := preload("res://资源/拟音/tape.wav")
const CRUMPLE := preload("res://资源/拟音/crumple.wav")
const LADDER := preload("res://资源/拟音/ladder.wav")
const RING := preload("res://资源/拟音/ring.wav")
const SWEEP := preload("res://资源/拟音/sweep.wav")
const BLOCKS := preload("res://资源/拟音/blocks.wav")
const DOG := preload("res://资源/拟音/dog.wav")
const HEN := preload("res://资源/拟音/hen.wav")
const SHEEP := preload("res://资源/拟音/sheep.wav")
const CAT := preload("res://资源/拟音/cat.wav")
const CLOTH := preload("res://资源/拟音/cloth.wav")
const BAG := preload("res://资源/拟音/bag.wav")
const SCAN := preload("res://资源/拟音/scan.wav")
const COIN := preload("res://资源/拟音/coin.wav")
const BALL := preload("res://资源/拟音/ball.wav")
const NET := preload("res://资源/拟音/net.wav")
const HIT := preload("res://资源/拟音/hit.wav")
const PAPER := preload("res://资源/拟音/paper.wav")
const PENCIL := preload("res://资源/拟音/pencil.wav")
const WATER := preload("res://资源/拟音/water.wav")
const SPLASH := preload("res://资源/拟音/splash.wav")
const WOK := preload("res://资源/拟音/wok.wav")
const PLATE := preload("res://资源/拟音/plate.wav")
const LAND := preload("res://资源/拟音/land.wav")
const KEYS := preload("res://资源/拟音/keys.wav")
const SIP := preload("res://资源/拟音/sip.wav")
const BELL := preload("res://资源/拟音/bell.wav")
const WOOD := preload("res://资源/拟音/wood.wav")
const SNIP := preload("res://资源/拟音/snip.wav")
const SPRAY := preload("res://资源/拟音/spray.wav")
const WRENCH := preload("res://资源/拟音/wrench.wav")
const PUMP := preload("res://资源/拟音/pump.wav")
const PRINTER := preload("res://资源/拟音/printer.wav")
const CLICK := preload("res://资源/声音/click.wav")
const DOOR := preload("res://资源/声音/door.wav")

static func play(source: Node3D, clip: AudioStream, db := -9.0, pitch := 1.0, offset := Vector3.ZERO, bus := &"Actions") -> void:
	if not is_instance_valid(source) or not source.is_inside_tree() or not source.is_visible_in_tree(): return
	var camera := source.get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_squared_to(source.to_global(offset)) > 24.0 * 24.0: return
	# 同一物件连续操作时限制重叠，不占用游戏逻辑的随机数。
	var tag := StringName("foley_" + (clip.resource_path.get_file().get_basename() if clip.resource_path else clip.resource_name))
	var now := Time.get_ticks_msec()
	if now < source.get_meta(tag, 0): return
	source.set_meta(tag, now + clampi(int(clip.get_length()*550), 95, 800))
	var voice := AudioStreamPlayer3D.new()
	voice.stream = clip
	voice.bus = bus
	voice.position = offset
	voice.unit_size = 3.0
	voice.max_distance = 24.0
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.finished.connect(voice.queue_free)
	source.add_child(voice, false, Node.INTERNAL_MODE_BACK)
	source.visibility_changed.connect(voice.queue_free, CONNECT_ONE_SHOT)
	voice.play()

static var next_call := 0

static func animal(source: Node3D, clip: AudioStream, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now < next_call or not source.is_visible_in_tree(): return
	var camera := source.get_viewport().get_camera_3d()
	if not camera or source.global_position.distance_squared_to(camera.global_position) > 225: return
	next_call = now + 3200
	play(source, clip, -6.0, pitch, Vector3.UP * .4, &"Yard")
