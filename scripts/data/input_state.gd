class_name InputState
extends RefCounted

var move_vector: Vector2 = Vector2.ZERO
var sprint: bool = false
var pass_just_pressed: bool = false
var shoot_just_pressed: bool = false

func reset_triggers() -> void:
	pass_just_pressed = false
	shoot_just_pressed = false
