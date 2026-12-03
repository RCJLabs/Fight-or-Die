class_name ClickCard
extends PanelContainer
## A card that is itself a button: hover and selected states, `pressed` on
## click. Children are laid out normally; buttons inside it still work.
## Containers pass clicks up to it; other non-button controls should ignore
## the mouse (Ui.rich and Pips already do).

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
var _hover := false
var _styles := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	_styles = {
		"normal": UiTheme.box(Ui.c("card"), Ui.c("line"), 10, 1, 12, 10),
		"hover": UiTheme.box(Ui.c("card_hover"), Ui.c("muted"), 10, 1, 12, 10),
		"selected": UiTheme.box(Ui.c("card_hover"), Ui.c("accent"), 10, 2, 12, 10),
		"dimmed": UiTheme.box(Color.TRANSPARENT, Ui.c("line"), 10, 1, 12, 10),
	}
	mouse_entered.connect(func():
		_hover = true
		_restyle())
	mouse_exited.connect(func():
		_hover = false
		_restyle())
	_restyle()


func _restyle() -> void:
	var key := "selected" if selected else ("dimmed" if dimmed else ("hover" if _hover else "normal"))
	add_theme_stylebox_override("panel", _styles[key])


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if get_global_rect().has_point(event.global_position):
			accept_event()
			pressed.emit()
	elif event is InputEventScreenTouch and not event.pressed:
		accept_event()
		pressed.emit()
