class_name DawnJet
extends "res://脚本/四轮车.gd"

const JET_SPEED := 300.0
const DURATION := 8.0
const REFILL := 12.0
var charge := 1.0
var boosting := false
var _empty := false
var _airbrake := false
@onready var wing: Node3D = $车架/尾翼
@onready var flames: Node3D = $车架/尾焰
@onready var jet: AudioStreamPlayer3D = $喷气声

func _reset_controls() -> void:
	super()
	charge = 1.0
	_empty = false
	_airbrake = false
	_set_jet(false)
	wing.position.y = 1.37
	wing.rotation.z = 0

func _set_jet(active: bool) -> void:
	boosting = active
	flames.visible = active
	if active and not jet.playing: jet.play()
	if not active and jet.playing: jet.stop()

func drive(gas: float, turn: float, brake: bool, dt: float, boost := false) -> void:
	if not boost: _empty = false
	_set_jet(fuel > 0 and condition > 0 and boost and not _empty and gas > 0 and speed >= 0 and not brake)
	if boosting:
		charge = maxf(0, charge - dt / DURATION)
		if charge < 0.00001:
			charge = 0
			_empty = true
	elif not boost:
		charge = minf(1, charge + dt / REFILL)
	super(gas, turn, brake, dt)
	if boosting:
		jet.pitch_scale = .8 + .55 * speed / JET_SPEED
		flames.scale.x = .65 + .42 * speed / JET_SPEED + .08 * sin(Time.get_ticks_msec() * .07)
	_airbrake = brake and speed > 5
	var raised := _airbrake or speed > 300.0 / 3.6
	wing.position.y = move_toward(wing.position.y, 1.59 if raised else 1.37, dt)
	wing.rotation.z = move_toward(wing.rotation.z, -1.12 if _airbrake else (-.15 if raised else 0.0), dt*4)

func _update_speed(gas: float, brake: bool, dt: float) -> float:
	if boosting:
		_reverse_wait = 0
		speed = move_toward(speed, JET_SPEED, 55.0 * dt)
		return gas
	return super(gas, brake, dt)

func jet_display() -> String:
	var state := "喷气中" if boosting else ("松开 Shift 充能" if _empty else "W + Shift 喷气")
	var status := "空气制动" if _airbrake else ("尾翼展开" if wing.position.y > 1.4 else "尾翼收起")
	var bars := roundi(charge * 10)
	return "%s　%s%s %d%%　%s" % [state, "▰".repeat(bars), "▱".repeat(10-bars), roundi(charge*100), status]
