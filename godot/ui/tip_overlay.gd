class_name TipOverlay
extends Control
## One tutorial tip (Tips) over the whole window: the rest dimmed, the
## control it's about outlined, and a card beside it with the tip, Got it
## and Skip tips. It follows the control as the screen rebuilds or the
## window changes. Main opens and closes it, and holds the clock meanwhile.
## Keys: Enter, Space or Esc closes it.

const MARGIN := 12.0
const GAP := 12.0
const PAD := 6.0

var main: Main
var tip: Dictionary
var _card: PanelContainer
var _hole := Rect2()


func _init(m: Main, t: Dictionary) -> void:
	main = m
	tip = t
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card = PanelContainer.new()
	_card.theme_type_variation = "Card"
	var sb := UiTheme.box(Ui.c("card"), Ui.c("accent"), 10, 2, 16, 14)
	_card.add_theme_stylebox_override("panel", sb)
	add_child(_card)
	var v := Ui.vbox(_card, 8)
	var title := Ui.label(v, t["title"], "H3")
	title.add_theme_color_override("font_color", Ui.c("accent"))
	Ui.label(v, t["text"], "Small")
	var row := Ui.hbox(v, 8)
	var skip := Ui.button(row, "Skip tips", func(): main.close_tip(true), "SmallButton")
	skip.tooltip_text = "No more tips. The title screen can show them again."
	Ui.spacer(row)
	var ok := Ui.button(row, "Got it", func(): main.close_tip(), "PrimaryButton")
	ok.custom_minimum_size.x = 110
	ok.tooltip_text = "Enter"


func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
	_scroll_to.call_deferred()
	_place()


## Scrolls the control into view if it's in a scrolling pane.
func _scroll_to() -> void:
	if not is_inside_tree() or not is_instance_valid(main):
		return
	var a := Tips.anchor(main, tip["anchor"])
	var p: Node = a.get_parent() if a != null else null
	while p != null and p != main:
		if p is ScrollContainer:
			p.ensure_control_visible(a)
			return
		p = p.get_parent()


func _process(_delta: float) -> void:
	_place()


func on_key(k: Key) -> bool:
	if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
		main.close_tip()
	# Every other key waits until the tip is closed.
	return true


## Outlines the control and puts the card below it, above it, beside it,
## or in the middle, whichever fits first.
func _place() -> void:
	var view := size
	if view.x < 100 or view.y < 100:
		return
	var w := minf(380.0, view.x - 2 * MARGIN)
	if _card.custom_minimum_size.x != w:
		_card.custom_minimum_size.x = w
	_card.reset_size()
	var cs := _card.get_combined_minimum_size()
	cs.x = maxf(cs.x, w)
	var hole := Rect2()
	var a := Tips.anchor(main, tip["anchor"])
	if a != null:
		var r := a.get_global_rect()
		# Only the part a scrolling pane shows.
		var p: Node = a.get_parent()
		while p != null and p != main:
			if p is Control and p.clip_contents:
				r = r.intersection(p.get_global_rect())
			p = p.get_parent()
		hole = Rect2(r.position - get_global_rect().position, r.size).grow(PAD)
		hole = hole.intersection(Rect2(Vector2.ZERO, view).grow(-2))
	var pos := (view - cs) / 2.0
	if hole.has_area():
		var cx := clampf(hole.get_center().x - cs.x / 2.0, MARGIN, view.x - cs.x - MARGIN)
		var cy := clampf(hole.get_center().y - cs.y / 2.0, MARGIN, view.y - cs.y - MARGIN)
		if hole.end.y + GAP + cs.y <= view.y - MARGIN:
			pos = Vector2(cx, hole.end.y + GAP)
		elif hole.position.y - GAP - cs.y >= MARGIN:
			pos = Vector2(cx, hole.position.y - GAP - cs.y)
		elif hole.end.x + GAP + cs.x <= view.x - MARGIN:
			pos = Vector2(hole.end.x + GAP, cy)
		elif hole.position.x - GAP - cs.x >= MARGIN:
			pos = Vector2(hole.position.x - GAP - cs.x, cy)
	_card.position = pos.round()
	_card.size = cs
	if hole != _hole:
		_hole = hole
		queue_redraw()


func _draw() -> void:
	var dim := Color(0.06, 0.05, 0.04, 0.55)
	var view := Rect2(Vector2.ZERO, size)
	if not _hole.has_area():
		draw_rect(view, dim)
		return
	# Dim all around the hole, then outline it.
	var h := _hole
	draw_rect(Rect2(0, 0, size.x, h.position.y), dim)
	draw_rect(Rect2(0, h.end.y, size.x, size.y - h.end.y), dim)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), dim)
	draw_rect(Rect2(h.end.x, h.position.y, size.x - h.end.x, h.size.y), dim)
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Ui.c("accent")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.expand_margin_left = 1
	sb.expand_margin_right = 1
	sb.expand_margin_top = 1
	sb.expand_margin_bottom = 1
	draw_style_box(sb, h)
