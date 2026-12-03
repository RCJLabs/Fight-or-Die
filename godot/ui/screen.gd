class_name Screen
extends Control
## Base for the five screens. Main sets `main`, then calls build(), and calls
## it again (after clearing) whenever the state changes, like the web
## version's render().

var main: Main
## Controls to flash after the next build, by key (see Main.pulse_key).
var pulse_targets := {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Builds the whole screen from main's state. Override.
func build() -> void:
	pass


## A key press the screen may use (Esc and Back are handled by Main).
## Returns true if it did something.
func on_key(_keycode: Key) -> bool:
	return false


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	pulse_targets = {}
	build()
	if main.pulse_key != "" and pulse_targets.has(main.pulse_key):
		Ui.pulse(pulse_targets[main.pulse_key])
	main.pulse_key = ""
