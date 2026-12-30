## A score out of 100 as a ring; under 0, a ring still waiting for one.
class_name ScoreRing
extends Control

var score := 0
var colour := Color.GREEN


func _init(value: int, ring: Color) -> void:
	score = value
	colour = ring
	custom_minimum_size = Vector2(128, 128)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := Style.label(str(value) if value >= 0 else "…", 36)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(number)


func _draw() -> void:
	var centre := Vector2(64, 64)
	draw_arc(centre, 57, 0, TAU, 96, Color("e8ddcc"), 14, true)
	if score > 0:
		draw_arc(centre, 57, -PI / 2, -PI / 2 + TAU * score / 100.0, 96, colour, 14, true)
