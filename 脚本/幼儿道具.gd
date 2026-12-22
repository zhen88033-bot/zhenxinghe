extends Node3D

const Spot := preload("res://脚本/人生互动.gd")
const PALETTE := ["e55c4e","f7ba42","299e89","4085d4","5e417b","fff3d8"]
var kg
var life
var spots := []

func box(parent: Node3D, at: Vector3, size: Vector3, color: String, round_shape := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = SphereMesh.new() if round_shape else BoxMesh.new()
	part.scale = size * Vector3(1,.5,1) if round_shape else size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	part.material_override = mat
	parent.add_child(part)
	part.position = at
	return part

func tag(parent: Node3D, at: Vector3, words: String, height := .12) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font_size = 64
	l.pixel_size = height/64
	l.outline_size = 8
	l.outline_modulate = Color("233747")
	parent.add_child(l)
	l.position = at
	return l

func item(parent: Node3D, at: Vector3, size: Vector3, label: String, cb: Callable):
	var body = Spot.make(parent,at-Vector3.UP*size.y*.5,size,label,cb)
	spots.append(body)
	return body

func enable(on: bool) -> void:
	visible = on
	for s in spots: s.collision_layer = 2 if on else 0

func say(line: String) -> void:
	life.hud.say(line,3)

func here() -> Vector3:
	return kg.to_local(life.player.global_position)

func reward(skill: String, amount := .25) -> void:
	var skills: Dictionary = kg.story().skills
	skills[skill] = minf(100,skills[skill]+amount)

