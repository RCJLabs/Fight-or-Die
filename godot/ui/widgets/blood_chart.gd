class_name BloodChart
extends Control
## Both fighters' blood over a fight, tick by tick, in their side colors,
## with the tick the winner went ahead for good marked (Report.swing). For
## the fight screen's Breakdown tab.

var _a := PackedFloat32Array()
var _b := PackedFloat32Array()
var _t := PackedFloat32Array()
var _ticks := 1.0
var _turn := -1.0
var _font: Font
const PAD_L := 30.0
const PAD_B := 18.0
const PAD_T := 8.0


## The blood a side starts with: full, or its build's (a Last stand's).
static func start_blood(result: Dictionary, side: String) -> float:
	var b = result.get("builds", {}).get(side)
	if b is Dictionary and b.get("blood") != null:
		return clampf(float(b["blood"]), 1.0, 100.0)
	return 100.0


static func make(result: Dictionary, turn_t = null, height := 130.0) -> BloodChart:
	var c := BloodChart.new()
	c.custom_minimum_size = Vector2(240, height)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c._t.append(0.0)
	c._a.append(start_blood(result, "a"))
	c._b.append(start_blood(result, "b"))
	for e in result["events"]:
		if e["type"] == "tick":
			c._t.append(float(e["t"]))
			c._a.append(float(e["a"]["blood"]))
			c._b.append(float(e["b"]["blood"]))
	c._ticks = maxf(1.0, float(result["ticks"]))
	c._turn = float(turn_t) if turn_t != null else -1.0
	c.tooltip_text = "Blood left, tick by tick. The line marks where the winner took the lead for good."
	return c


func _ready() -> void:
	_font = get_theme_default_font()
	resized.connect(queue_redraw)


func _xy(t: float, blood: float) -> Vector2:
	var w := size.x - PAD_L - 6.0
	var h := size.y - PAD_B - PAD_T
	return Vector2(PAD_L + w * clampf(t / _ticks, 0.0, 1.0), PAD_T + h * (1.0 - clampf(blood / 100.0, 0.0, 1.0)))


func _draw() -> void:
	var muted := Ui.c("muted")
	var line := Ui.c("line")
	var fs := 11
	# Gridlines at 0, 50 and 100 blood.
	for v in [0.0, 50.0, 100.0]:
		var y := _xy(0, v).y
		draw_line(Vector2(PAD_L, y), Vector2(size.x - 6.0, y), Color(line, 0.6), 1.0)
		draw_string(_font, Vector2(0, y + 4), str(int(v)), HORIZONTAL_ALIGNMENT_RIGHT, PAD_L - 6, fs, muted)
	draw_string(_font, Vector2(PAD_L, size.y - 3), "tick 0", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, muted)
	draw_string(_font, Vector2(size.x - 86, size.y - 3), "tick %d" % int(_ticks), HORIZONTAL_ALIGNMENT_RIGHT, 80, fs, muted)
	# Where the winner went ahead for good.
	if _turn >= 0:
		var x := _xy(_turn, 0).x
		var top := PAD_T
		var bottom := size.y - PAD_B
		var y := top
		while y < bottom:
			draw_line(Vector2(x, y), Vector2(x, minf(y + 4, bottom)), Color(Ui.c("fg"), 0.55), 1.5)
			y += 7
		var label := "turned, tick %d" % int(_turn)
		var lw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var lx := x + 4 if x + 4 + lw < size.x - 6 else x - 4 - lw
		draw_string(_font, Vector2(lx, PAD_T + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ui.c("fg"))
	# Each side's blood, as steps: it holds through a tick.
	for side in [["b", _b], ["a", _a]]:
		var vals: PackedFloat32Array = side[1]
		var pts := PackedVector2Array()
		for i in vals.size():
			if i > 0:
				pts.append(_xy(_t[i], vals[i - 1]))
			pts.append(_xy(_t[i], vals[i]))
		if pts.size() >= 2:
			draw_polyline(pts, Ui.c("side_a" if side[0] == "a" else "side_b"), 2.5, true)
