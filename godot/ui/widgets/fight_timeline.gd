class_name FightTimeline
extends Control
## The fight's replay timeline: a bar across its ticks, filled to where
## playback is, with marks for the big moments: blows that wound badly,
## knock down or stun (above the line for side a, below for side b, so the
## sides read by place as well as color), and a ★ where the winner took the
## lead for good. Click or drag to pick a tick; release seeks there
## (on_seek(k): play on from tick index k).
##
## While a fight is watched for the first time only the marks already
## played show, and no ★: the bar doesn't give the ending away.

const BAR_H := 6.0

var n := 0  ## ticks in the fight
var cur := 0  ## ticks played
var marks: Array = []  ## {k, side, kind: "blow"|"down"|"death", text}
var turn := -1  ## tick index of the turn, or -1
var turn_text := ""
var spoilers := false  ## show every mark and the ★
var on_dark := false  ## drawn over the stage (phone): light bar and playhead
var on_seek: Callable

var _drag := -1


## Marks and the turn from a fight result and its log lines (Report.log_lines).
func setup(result: Dictionary, lines: Array) -> void:
	var ticks: Array = result["events"].filter(func(e): return e["type"] == "tick")
	n = ticks.size()
	var index_of := {}
	for i in n:
		index_of[int(ticks[i]["t"])] = i
	var text_at := {}
	for l in lines:
		if l["type"] == "attack" and not text_at.has(int(l["t"])):
			text_at[int(l["t"])] = []
		if l["type"] == "attack":
			text_at[int(l["t"])].append(l["text"])
	marks = []
	# The blow that put a side out alive (a duel custom: first blood, a
	# yield, missio), or to their knees to be killed at the crowd's call
	# (iugula), is marked like a deadly one: by tick, the side put out.
	var put_out := {}
	for e in result["events"]:
		if e["type"] == "death" and e.has("by") and (e["cause"] in Combat.OUT_ALIVE or e["cause"] == "iugula"):
			put_out[int(e["t"])] = e["who"]
	for e in result["events"]:
		if e["type"] != "attack" or not index_of.has(int(e["t"])):
			continue
		var kind := ""
		if e.get("lethal", false) or put_out.get(int(e["t"]), "") == ("b" if e["who"] == "a" else "a"):
			kind = "death"
		elif e.get("knockedDown", false) or e.get("stunned", false):
			kind = "down"
		elif int(e.get("sev", 0)) >= 2:
			kind = "blow"
		if kind == "":
			continue
		var said: Array = text_at.get(int(e["t"]), [])
		var text := ""
		for s in said:
			if str(s).begins_with(result["names"][e["who"]]):
				text = s
				break
		marks.append({"k": index_of[int(e["t"])], "side": e["who"], "kind": kind, "text": text})
	_find_turn(result, ticks)
	queue_redraw()


## Where the winner took the lead for good (blood, a death counting as
## none left); "The comeback" if they'd been behind before.
func _find_turn(result: Dictionary, ticks: Array) -> void:
	turn = -1
	var w = result.get("winner")
	if w == null or ticks.is_empty():
		return
	var other := "b" if w == "a" else "a"
	var lead := func(t: Dictionary) -> float:
		var mine := -1.0 if t[w].get("dead", false) else float(t[w]["blood"])
		var theirs := -1.0 if t[other].get("dead", false) else float(t[other]["blood"])
		return mine - theirs
	var last_not_ahead := -1
	for i in ticks.size():
		var l: float = lead.call(ticks[i])
		if l <= 0.0:
			last_not_ahead = i
	turn = last_not_ahead + 1
	if turn >= ticks.size():
		turn = ticks.size() - 1
	# Behind at some point before the turn: a comeback.
	var came_back := false
	for i in turn:
		if lead.call(ticks[i]) < 0.0:
			came_back = true
	turn_text = "The comeback: from here, %s led to the end." if came_back else "From here, %s led to the end."
	turn_text = turn_text % result["names"][w]


func _x(k: float) -> float:
	var pad := 10.0
	return pad + (size.x - 2.0 * pad) * (k / maxf(1.0, float(n)))


func _k_at(x: float) -> int:
	var pad := 10.0
	return clampi(roundi((x - pad) / maxf(1.0, size.x - 2.0 * pad) * n), 0, n)


func _draw() -> void:
	if n <= 0:
		return
	var mid := size.y / 2.0
	var line := Color(1, 1, 1, 0.28) if on_dark else Ui.c("line")
	draw_rect(Rect2(_x(0), mid - BAR_H / 2.0, _x(n) - _x(0), BAR_H), line, true)
	var played := float(_drag if _drag >= 0 else cur)
	draw_rect(Rect2(_x(0), mid - BAR_H / 2.0, _x(played) - _x(0), BAR_H), Color(1, 1, 1, 0.75) if on_dark else Ui.c("muted"), true)
	for m in marks:
		if not spoilers and int(m["k"]) >= cur:
			continue
		var x := _x(int(m["k"]) + 0.5)
		var col := Ui.c("side_a" if m["side"] == "a" else "side_b")
		if on_dark:
			col = col.lightened(0.3)
		# Side a above the bar, side b below: a triangle pointing at it.
		var up: bool = m["side"] == "a"
		var y0 := mid - BAR_H / 2.0 - 2.0 if up else mid + BAR_H / 2.0 + 2.0
		var dir := -1.0 if up else 1.0
		var s := (6.0 if m["kind"] == "blow" else 8.0) * (0.75 if on_dark else 1.0)
		if m["kind"] == "down":
			draw_circle(Vector2(x, y0 + dir * s), s * 0.7, col, true, -1.0, true)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(x, y0), Vector2(x - s, y0 + dir * s * 1.6), Vector2(x + s, y0 + dir * s * 1.6)]), col)
		if m["kind"] == "death":
			draw_line(Vector2(x, mid - size.y / 2.0 + 2.0), Vector2(x, mid + size.y / 2.0 - 2.0), col, 2.0, true)
	if spoilers and turn >= 0:
		var font := get_theme_default_font()
		var fs := 21
		var tx := _x(turn) - 8.0
		draw_string(font, Vector2(tx, mid + fs * 0.35), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ui.c("gold"))
	# The playhead.
	draw_circle(Vector2(_x(played), mid), 6.0, Color.WHITE if on_dark else Ui.c("fg"), true, -1.0, true)


func _gui_input(event: InputEvent) -> void:
	if n <= 0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag = _k_at(event.position.x)
			queue_redraw()
		elif _drag >= 0:
			var k := _drag
			_drag = -1
			queue_redraw()
			if on_seek.is_valid():
				on_seek.call(k)
		accept_event()
	elif event is InputEventMouseMotion and _drag >= 0:
		_drag = _k_at(event.position.x)
		queue_redraw()
		accept_event()


func _get_tooltip(at: Vector2) -> String:
	var best := ""
	var best_d := 12.0
	if spoilers and turn >= 0 and absf(at.x - _x(turn)) < best_d:
		best = "★ " + turn_text
		best_d = absf(at.x - _x(turn))
	for m in marks:
		if not spoilers and int(m["k"]) >= cur:
			continue
		var d := absf(at.x - _x(int(m["k"]) + 0.5))
		if d < best_d and m["text"] != "":
			best = "Tick %d: %s" % [int(m["k"]) + 1, m["text"]]
			best_d = d
	return best if best != "" else "Tick %d of %d. Click or drag to jump there." % [_k_at(at.x), n]
