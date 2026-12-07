class_name Haptics
extends RefCounted
## Vibration on phones (and phone browsers): heavy blows, knockdowns and
## deaths in a fight (FightStage._buzz), and the verdict when it ends (a
## double tap for a win, a long buzz for a loss). Settings.vibration turns
## it off; sound has nothing to do with it.

## Whether this device can buzz: an Android or iOS build, or a browser on
## a touch screen (navigator.vibrate; iOS Safari ignores it).
static func available() -> bool:
	return OS.has_feature("mobile") or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())


static func on() -> bool:
	return Settings.vibration == "on" and available()


static func buzz(ms: int, amplitude := -1.0) -> void:
	if on():
		Input.vibrate_handheld(ms, amplitude)


## The fight's verdict: win, two short taps; loss, one long buzz; draw, one
## middling. node: something in the tree, for the gap between taps.
static func verdict(node: Node, outcome: String) -> void:
	if not on() or node == null or not node.is_inside_tree():
		return
	match outcome:
		"win":
			buzz(60)
			node.get_tree().create_timer(0.16).timeout.connect(func(): buzz(60))
		"loss":
			buzz(320)
		_:
			buzz(140)
