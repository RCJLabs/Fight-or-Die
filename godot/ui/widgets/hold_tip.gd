class_name HoldTip
extends Control
## Tooltips for touch screens: hold a finger still on anything with a
## tooltip for HOLD_SEC and it shows over the finger, until the finger
## lifts. The lift is then swallowed, so holding an offer to read it never
## buys it. (Desktop tooltips show on hover as usual; this only listens to
## touches, or to the mouse when `mouse` is set, for tests.)
##
## Main adds one over everything and passes it every input event first.

const HOLD_SEC := 0.45
const MOVE_PX := 12.0
const MAX_W := 360.0

var mouse := false

var _down_at := Vector2.INF
var _held := 0.0
var _panel: PanelContainer
var _label: Label
var _swallow := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = "Toast"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", UiTheme.P["bg"])
	_label.add_theme_font_size_override("font_size", 14)
	_panel.add_child(_label)
	set_process(false)


## Returns true when the event was a lift that ended a shown tip (the
## caller marks it handled).
func feed(event: InputEvent) -> bool:
	var touch: bool = event is InputEventScreenTouch and event.index == 0
	var click: bool = mouse and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if touch or click:
		if event.pressed:
			_down_at = event.position
			_held = 0.0
			set_process(true)
			return false
		_down_at = Vector2.INF
		set_process(false)
		if _panel.visible:
			_panel.visible = false
			# The touch lift and the mouse lift emulated from it.
			_swallow = 1 if touch else 0
			return true
		return false
	if _swallow > 0 and event is InputEventMouseButton and not event.pressed:
		_swallow -= 1
		return true
	var drag: bool = event is InputEventScreenDrag and event.index == 0
	var move: bool = mouse and event is InputEventMouseMotion
	if (drag or move) and _down_at != Vector2.INF and event.position.distance_to(_down_at) > MOVE_PX and not _panel.visible:
		_down_at = Vector2.INF
		set_process(false)
	return false


func _process(delta: float) -> void:
	if _down_at == Vector2.INF:
		set_process(false)
		return
	_held += delta
	if _held < HOLD_SEC or _panel.visible:
		return
	set_process(false)
	var text := tip_at(get_tree().root, _to_canvas(_down_at))
	if text != "":
		_show(text, _to_canvas(_down_at))


## Event positions are in the window's pixels; the layout is scaled.
func _to_canvas(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p if get_viewport() != null else p


## The tooltip of the topmost visible control at p that has one ("" for none).
static func tip_at(n: Node, p: Vector2) -> String:
	var kids := n.get_children()
	for k in range(kids.size() - 1, -1, -1):
		var c = kids[k]
		if c is Window or not (c is CanvasItem) or not c.visible:
			continue
		var t := tip_at(c, p)
		if t != "":
			return t
	if n is Control and n.is_visible_in_tree() and n.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		var r: Rect2 = n.get_global_rect()
		if r.has_point(p):
			var t: String = n.get_tooltip(n.get_global_transform().affine_inverse() * p)
			if t.strip_edges() != "":
				return t
	return ""


func _show(text: String, at: Vector2) -> void:
	_label.text = text
	_label.custom_minimum_size.x = 0
	var view := get_viewport_rect()
	var w := minf(MAX_W, view.size.x - 24.0)
	_label.custom_minimum_size.x = minf(w - 36.0, _label.get_theme_font("font").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 2.0)
	_panel.reset_size()
	_panel.visible = true
	await get_tree().process_frame
	var s := _panel.get_combined_minimum_size()
	_panel.size = s
	var pos := at + Vector2(-s.x / 2.0, -s.y - 28.0)
	if pos.y < 8.0:
		pos.y = at.y + 28.0
	pos.x = clampf(pos.x, 8.0, view.size.x - s.x - 8.0)
	pos.y = clampf(pos.y, 8.0, view.size.y - s.y - 8.0)
	_panel.position = pos


func is_showing() -> bool:
	return _panel.visible


func shown_text() -> String:
	return _label.text if _panel.visible else ""
