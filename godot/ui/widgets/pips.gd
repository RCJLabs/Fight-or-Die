class_name Pips
extends Control
## A row of dots: `filled` of `total` in `color`, the rest hollow.

var filled := 0
var total := 5
var color := Color.WHITE
var diameter := 10.0
var gap := 4.0


func _init(filled_count: int, total_count: int, fill_color: Color, d := 10.0) -> void:
	filled = filled_count
	total = total_count
	color = fill_color
	diameter = d
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(total * diameter + maxf(0, total - 1) * gap, diameter)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var r := diameter / 2.0
	var empty := Ui.c("line")
	for i in total:
		var p := Vector2(r + i * (diameter + gap), size.y / 2.0)
		if i < filled:
			draw_circle(p, r, color, true, -1.0, true)
		else:
			draw_circle(p, r - 0.75, empty, false, 1.5, true)
