class_name InputState
extends RefCounted

var move_vector: Vector2 = Vector2.ZERO
var sprint: bool = false
var second_man_press: bool = false
var pass_just_pressed: bool = false
var through_just_pressed: bool = false
var skill_just_pressed: bool = false
var tackle_just_pressed: bool = false
var shoot_just_pressed: bool = false
var shoot_power: float = 0.65

func reset_triggers() -> void:
	pass_just_pressed = false
	through_just_pressed = false
	skill_just_pressed = false
	tackle_just_pressed = false
	shoot_just_pressed = false
