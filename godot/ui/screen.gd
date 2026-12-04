class_name Screen
extends Control
## Base for the five screens. Main sets `main`, then calls build(), and calls
## it again (after clearing) whenever the state changes, like the web
## version's render().

var main: Main
## Controls to flash after the next build, by key (see Main.pulse_key).
var pulse_targets := {}
## The button that shows the clock (clock_on), and its own text.
var _clock_btn: Button = null
var _clock_text := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Builds the whole screen from main's state. Override.
func build() -> void:
	pass


## A key press the screen may use (Esc and Back are handled by Main).
## Returns true if it did something.
func on_key(_keycode: Key) -> bool:
	return false


## Shows the time left on this button (the screen's main action).
func clock_on(b: Button) -> void:
	_clock_btn = b
	_clock_text = b.text


## Closes something open over the screen (a full-screen panel); true if it
## did. Back and Esc try this before leaving the screen.
func close_overlay() -> bool:
	return false


## A tip (TipOverlay) opened or closed over this screen. The fight screen
## holds its playback meanwhile.
func tip_shown(_open: bool) -> void:
	pass


## Main's clock, a few times a second: seconds left in this phase.
func clock_tick(left: float) -> void:
	if _clock_btn != null and is_instance_valid(_clock_btn):
		_clock_btn.text = "%s   %s" % [_clock_text, RunClock.fmt(left)]


func rebuild() -> void:
	_clock_btn = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	pulse_targets = {}
	build()
	if main.pulse_key != "" and pulse_targets.has(main.pulse_key):
		Ui.pulse(pulse_targets[main.pulse_key])
	main.pulse_key = ""
	# A tip about what this build put on screen, once laid out.
	main.show_tips.call_deferred()
