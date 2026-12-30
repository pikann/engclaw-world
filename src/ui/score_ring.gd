## A score out of 100 as a ring; under 0, a ring still waiting for one.
class_name ScoreRing
extends Control

var score := 0
var colour := Color.GREEN


func _init(value: int, ring: Color, across := 128.0) -> void:
	score = value
	colour = ring
	custom_minimum_size = Vector2(across, across)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := Style.label(str(value) if value >= 0 else "…", roundi(36 * across / 128.0))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(number)


func _draw() -> void:
	var scale := custom_minimum_size.x / 128.0
	var centre := custom_minimum_size / 2.0
	draw_arc(centre, 57 * scale, 0, TAU, 96, Color("e8ddcc"), 14 * scale, true)
	if score > 0:
		draw_arc(centre, 57 * scale, -PI / 2, -PI / 2 + TAU * score / 100.0, 96, colour, 14 * scale, true)
