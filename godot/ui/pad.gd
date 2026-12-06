class_name Pad
extends Node
## Controller support (Steam Deck, Android TV, a gamepad on a PC or phone).
##
## The controller moves focus over the same buttons and cards the mouse and
## touch use, so every screen works with it without a layout of its own:
##   D-pad / left stick  move focus (ui_up/down/left/right, repeating)
##   A                   press what has focus (ui_accept)
##   B                   back (Main.go_back), or cancel a dialog
##   Start               the screen's main action (on_key Enter)
##   X, Y, LB, RB        the screen's own (Screen.on_pad)
## Once a controller is used, buttons and cards take focus (prepare); a
## click or a touch hands back to the mouse.

## A controller is in use: buttons and cards take focus.
static var active := false

const DEAD := 0.5
const FIRST_REPEAT := 0.35
const REPEAT := 0.14

var main: Main
var _dir := Vector2i.ZERO
var _repeat_in := 0.0


func _init(m: Main) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventScreenTouch and event.pressed:
		active = false
		return
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y:
			_stick()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	if not active:
		active = true
		prepare(main)
	press(event.button_index)


## One button (JoyButton), pressed.
func press(b: int) -> void:
	var dialog := _dialog()
	match b:
		JOY_BUTTON_DPAD_UP:
			_move(Vector2i.UP)
		JOY_BUTTON_DPAD_DOWN:
			_move(Vector2i.DOWN)
		JOY_BUTTON_DPAD_LEFT:
			_move(Vector2i.LEFT)
		JOY_BUTTON_DPAD_RIGHT:
			_move(Vector2i.RIGHT)
		JOY_BUTTON_A:
			if main._tip != null:
				main.close_tip()
			elif dialog == null and _focus() == null:
				focus_first()
			else:
				_action("ui_accept")
		JOY_BUTTON_B:
			if main._tip != null:
				main.close_tip()
			elif dialog != null:
				_action("ui_cancel")
			else:
				main.go_back()
		JOY_BUTTON_START:
			if main._tip != null:
				main.close_tip()
			elif dialog != null:
				_action("ui_accept")
			elif main.screen != null:
				main.screen.on_key(KEY_ENTER)
		_:
			if main._tip == null and dialog == null and main.screen != null:
				main.screen.on_pad(b)


func _process(delta: float) -> void:
	if _dir == Vector2i.ZERO:
		return
	_repeat_in -= delta
	if _repeat_in <= 0.0:
		_repeat_in = REPEAT
		_move(_dir)


func _stick() -> void:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	var d := Vector2i.ZERO
	if v.length() >= DEAD:
		d = Vector2i(signi(roundi(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, signi(roundi(v.y)))
	if d == _dir:
		return
	_dir = d
	if d != Vector2i.ZERO:
		if not active:
			active = true
			prepare(main)
		_repeat_in = FIRST_REPEAT
		_move(d)


func _move(d: Vector2i) -> void:
	if main._tip != null:
		return
	if _dialog() != null:
		_action({Vector2i.UP: "ui_up", Vector2i.DOWN: "ui_down", Vector2i.LEFT: "ui_left", Vector2i.RIGHT: "ui_right"}[d])
		return
	var f := _focus()
	if f == null:
		focus_first()
		return
	# As ui_up/down/left/right would, but now rather than next frame.
	var side: Side = {Vector2i.UP: SIDE_TOP, Vector2i.DOWN: SIDE_BOTTOM, Vector2i.LEFT: SIDE_LEFT, Vector2i.RIGHT: SIDE_RIGHT}[d]
	var n := f.find_valid_focus_neighbor(side)
	# Nothing that way on screen (or not laid out yet): the next or previous
	# in order, so focus never gets stuck.
	if n == null:
		n = f.find_next_valid_focus() if d == Vector2i.DOWN or d == Vector2i.RIGHT else f.find_prev_valid_focus()
	if n != null:
		n.grab_focus()


func _action(name: String) -> void:
	for pressed in [true, false]:
		var a := InputEventAction.new()
		a.action = name
		a.pressed = pressed
		Input.parse_input_event(a)


func _focus() -> Control:
	var f := main.get_viewport().gui_get_focus_owner()
	return f if f != null and f.is_visible_in_tree() else null


## An open dialog (the game's dialogs are embedded windows).
func _dialog() -> Window:
	for w in main.get_viewport().get_embedded_subwindows():
		if w.visible:
			prepare(w)
			return w
	return null


## Focus on the screen's main action if it has one (a PrimaryButton),
## else its first button or card.
func focus_first() -> void:
	if main.screen == null:
		return
	prepare(main.screen)
	var first: Control = null
	for c in _focusables(main.screen):
		if c is Button and c.theme_type_variation == "PrimaryButton":
			c.grab_focus()
			return
		if first == null:
			first = c
	if first != null:
		first.grab_focus()


## Lets buttons and cards under `root` take focus, while a controller is in
## use (the mouse and touch layouts keep them from it).
static func prepare(root: Node) -> void:
	if not active:
		return
	for c in _focusables(root):
		c.focus_mode = Control.FOCUS_ALL


static func _focusables(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is Control and not n.is_visible_in_tree() and n != root:
			continue
		if (n is BaseButton and not n.disabled) or n is ClickCard:
			out.append(n)
		stack.append_array(n.get_children())
	return out


## Where focus was under `root`, as child indices, to find it again after a
## rebuild (Screen.rebuild); empty if none.
static func path_of(root: Node) -> Array:
	var f := root.get_viewport().gui_get_focus_owner() if root.is_inside_tree() else null
	if f == null or not root.is_ancestor_of(f):
		return []
	var path: Array = []
	var n: Node = f
	while n != root:
		path.push_front(n.get_index())
		n = n.get_parent()
	return path


static func restore(root: Node, path: Array) -> bool:
	var n: Node = root
	for i in path:
		if i >= n.get_child_count():
			return false
		n = n.get_child(i)
	if n is Control and n.focus_mode != Control.FOCUS_NONE and n.is_visible_in_tree():
		n.grab_focus()
		return true
	return false
