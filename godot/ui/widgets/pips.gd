class_name Pips
extends Control
## A row of dots: `filled` of `total` in `color`, the rest hollow. heart:
## hearts instead of dots (lives), so a row reads by its shape and not only
## its color (colorblind players, and the phone's bar without labels).

var filled := 0
var total := 5
var color := Color.WHITE
var diameter := 10.0
var gap := 4.0
var heart := false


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
		if heart:
			var pts := _heart(p, r)
			if i < filled:
				draw_colored_polygon(pts, color)
			else:
				pts.append(pts[0])
				draw_polyline(pts, empty, 1.5, true)
		elif i < filled:
			draw_circle(p, r, color, true, -1.0, true)
		else:
			draw_circle(p, r - 0.75, empty, false, 1.5, true)


## A heart's outline about a center, r across half its width.
static func _heart(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 32:
		var t := TAU * k / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y + 1.5) * (r / 17.0))
	return pts
