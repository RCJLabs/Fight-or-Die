class_name StatusIcons
extends Control
## A row of small drawn icons for what ails a fighter (FightStatus): a red
## drop with the blood lost to bleeding, a gold star for losing the next
## action, an arm or a leg crossed out, a spent arrow, an empty stamina
## bar, a shield with the number left (the holmgang), a laurel wreath with
## the crowd's favor, gold once it would spare them (the munus). Hover (or long-press)
## one for what it means. right: lined up from the right edge, for side b.

const S := 14.0
const GAP := 5.0

var right := false
var items: Array = []


func set_items(list: Array) -> void:
	if JSON.stringify(list) == JSON.stringify(items):
		return
	items = list
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0, S + 2)


## Each icon's {x, w}, left to right as drawn.
func _slots() -> Array:
	var font := get_theme_default_font()
	var out: Array = []
	var x := 0.0
	var widths: Array = []
	for it in items:
		var w := S
		if it["kind"] == "bleed" or it["kind"] == "crowd" or it["kind"] == "shields" and int(it["n"]) > 0:
			w += 2.0 + font.get_string_size(str(it["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		widths.append(w)
	var total := 0.0
	for w in widths:
		total += w + GAP
	x = size.x - total + GAP if right else 0.0
	for w in widths:
		out.append({"x": x, "w": w})
		x += w + GAP
	return out


func _draw() -> void:
	var slots := _slots()
	var font := get_theme_default_font()
	var y := (size.y - S) / 2.0
	var red := Color("#e0554a")
	for i in items.size():
		var it: Dictionary = items[i]
		var o := Vector2(slots[i]["x"], y)
		var c := o + Vector2(S / 2.0, S / 2.0)
		match it["kind"]:
			"bleed":
				draw_circle(c + Vector2(0, 2.5), 4.2, red, true, -1.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6.5), c + Vector2(-4.0, 1.5), c + Vector2(4.0, 1.5)]), red)
				draw_string(font, o + Vector2(S + 2.0, S - 2.0), str(it["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.85, 0.8))
			"reel":
				var pts := PackedVector2Array()
				for k in 10:
					var r := 7.0 if k % 2 == 0 else 3.0
					var a := -PI / 2.0 + k * PI / 5.0
					pts.append(c + Vector2(cos(a), sin(a)) * r)
				draw_colored_polygon(pts, Color("#f2c14e"))
			"arm":
				draw_line(c + Vector2(-6, 2), c + Vector2(4, -2), Color(0.85, 0.85, 0.85), 3.0, true)
				draw_circle(c + Vector2(5, -2.5), 2.2, Color(0.85, 0.85, 0.85), true, -1.0, true)
				_cross(c, red)
			"leg":
				draw_line(c + Vector2(-1, -7), c + Vector2(0, 5), Color(0.85, 0.85, 0.85), 3.0, true)
				draw_line(c + Vector2(0, 5), c + Vector2(4, 6), Color(0.85, 0.85, 0.85), 3.0, true)
				_cross(c, red)
			"shots":
				var col := Color(0.85, 0.85, 0.85)
				draw_line(c + Vector2(-6, 5), c + Vector2(5, -6), col, 1.6, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(6, -7), c + Vector2(1, -5.5), c + Vector2(4.5, -2)]), col)
				draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), red, 2.0, true)
			"shields":
				if int(it["n"]) > 0:
					draw_circle(c, 6.5, Color("#a07a4a"), true, -1.0, true)
					draw_arc(c, 6.5, 0.0, TAU, 20, Color("#5a3d20"), 1.2, true)
					draw_circle(c, 2.0, Color(0.82, 0.82, 0.8), true, -1.0, true)
					draw_string(font, o + Vector2(S + 2.0, S - 2.0), str(it["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.9, 0.8))
				else:
					draw_arc(c, 6.0, 0.0, TAU, 20, Color(0.85, 0.85, 0.85), 1.5, true)
					_cross(c, red)
			"crowd":
				# A laurel wreath: two branches up from the stem, open at the top.
				var col := Color("#e8c14e") if it.get("with", false) else Color(0.74, 0.72, 0.64)
				draw_arc(c, 5.2, deg_to_rad(100.0), deg_to_rad(235.0), 10, col, 1.3, true)
				draw_arc(c, 5.2, deg_to_rad(-55.0), deg_to_rad(80.0), 10, col, 1.3, true)
				for deg in [118.0, 150.0, 182.0, 214.0, -34.0, -2.0, 30.0, 62.0]:
					var dir := Vector2.from_angle(deg_to_rad(deg))
					draw_circle(c + dir * 6.4, 1.5, col, true, -1.0, true)
				draw_string(font, o + Vector2(S + 2.0, S - 2.0), str(it["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col.lightened(0.25))
			"winded":
				var r2 := Rect2(o + Vector2(0, 4), Vector2(S - 2, S - 8))
				draw_rect(r2, Color("#d9a92e"), false, 1.5)
				draw_rect(Rect2(r2.position + Vector2(1.5, 1.5), Vector2(2.0, r2.size.y - 3.0)), red, true)
				draw_rect(Rect2(r2.end.x, r2.position.y + 1.5, 1.5, r2.size.y - 3.0), Color("#d9a92e"), true)


func _cross(c: Vector2, col: Color) -> void:
	draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), col, 2.0, true)
	draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), col, 2.0, true)


func _get_tooltip(at: Vector2) -> String:
	var slots := _slots()
	for i in items.size():
		if at.x >= slots[i]["x"] - GAP / 2.0 and at.x <= slots[i]["x"] + slots[i]["w"] + GAP / 2.0:
			return items[i]["text"]
	return ""
