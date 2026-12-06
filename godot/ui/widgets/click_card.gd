class_name ClickCard
extends PanelContainer
## A card that is itself a button: hover and selected states, `pressed` on
## click. Children are laid out normally; buttons inside it still work.
## Containers pass clicks up to it; other non-button controls should ignore
## the mouse (Ui.rich and Pips already do).
##
## It passes presses on to its parents, so a drag that starts on a card
## scrolls the list it sits in, and a release after a drag is not a tap
## (Ui.was_drag).

signal pressed

var selected := false:
	set(v):
		selected = v
		_restyle()
## Dims the card (e.g. sold out) without blocking clicks.
var dimmed := false:
	set(v):
		dimmed = v
		_restyle()
## A thick left edge in this color marks the card (e.g. a relic); clear for none.
var accent := Color.TRANSPARENT:
	set(v):
		accent = v
		_restyle()
var _hover := false
var _styles := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	set_padding(12, 10)
	mouse_entered.connect(func():
		_hover = true
		_restyle())
	mouse_exited.connect(func():
		_hover = false
		_restyle())
	# A controller's focus (Pad) shows as hover.
	focus_entered.connect(func():
		_hover = true
		_restyle())
	focus_exited.connect(func():
		_hover = false
		_restyle())
	_restyle()


## Inner margins, in layout units (smaller for chips).
func set_padding(mx: int, my: int) -> void:
	_styles = {
		"normal": UiTheme.box(UiTheme.card_bg(), Ui.c("line"), 10, 1, mx, my),
		"hover": UiTheme.box(Ui.c("card_hover"), Ui.c("muted"), 10, 1, mx, my),
		"selected": UiTheme.box(Ui.c("card_hover"), Ui.c("accent"), 10, 2, mx, my),
		"dimmed": UiTheme.box(Color.TRANSPARENT, Ui.c("line"), 10, 1, mx, my),
	}
	_restyle()


func _restyle() -> void:
	var key := "selected" if selected else ("dimmed" if dimmed else ("hover" if _hover else "normal"))
	var sb: StyleBoxFlat = _styles[key]
	if accent.a > 0 and key != "selected":
		sb = sb.duplicate()
		sb.border_color = accent
		sb.border_width_left = 4
	# A controller's focus (Pad): a thick accent ring.
	if has_focus():
		sb = sb.duplicate()
		sb.border_color = Ui.c("accent")
		sb.set_border_width_all(3)
	add_theme_stylebox_override("panel", sb)


## Touch arrives as emulated mouse events too (Godot's default), so only
## the mouse ones are handled.
var _down := false


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and has_focus():
		accept_event()
		Sfx.play("click", -10.0)
		pressed.emit()
		return
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_down = true
		return
	var was_down := _down
	_down = false
	# A button inside the card handles its own press.
	if get_viewport().gui_get_hovered_control() is BaseButton:
		return
	if was_down and not Ui.was_drag() and get_global_rect().has_point(event.global_position):
		accept_event()
		Sfx.play("click", -10.0)
		pressed.emit()
