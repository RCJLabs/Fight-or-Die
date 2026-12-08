class_name Calls
extends RefCounted
## Pick the winner: while you watch a lobby (the solo lobby playing on, or
## a live lobby after your run), a fight whose result is still hidden can
## be called: who wins, and if you like how. A call is scored when its
## result shows (watched, or the round's results shown), and kept in your
## stats (stats.calls: made, right, hows, streak, best), which save sync
## carries. UI layer only: a call changes no run.

## How a fight can end, as a call offers it: the usual three, and the
## run twist's duel custom's own (data/customs.js) when it has one.
const HOW_LABELS := {"killed": "A kill", "bled out": "Bleeds out", "decision": "On points",
	"yielded": "Yields", "first blood": "First blood", "missio": "Spared", "iugula": "Iugula!"}
const CUSTOM_HOWS := {"trial": ["yielded"], "first-blood": ["first blood"], "munus": ["missio", "iugula"]}


## The ways a fight can end that a call offers, for a run's twist.
static func hows(mutator) -> Array:
	var out: Array = ["killed", "bled out", "decision"]
	var custom = Arena.custom_for(Run.mutator_id(mutator))
	if custom != null:
		out.append_array(CUSTOM_HOWS.get(custom, []))
	return out


static func empty() -> Dictionary:
	return {"made": 0, "right": 0, "hows": 0, "streak": 0, "best": 0}


## Your calls so far (stats.calls), cleaned up.
static func of(stats: Dictionary) -> Dictionary:
	var c = stats.get("calls")
	var out := empty()
	if c is Dictionary:
		for k in out:
			out[k] = maxi(0, int(c.get(k, 0)))
	return out


## Scores a call against the fight's result: {right, how} (how: the method
## too, when one was called and the winner was right).
static func judge(call: Dictionary, outcome: String, method) -> Dictionary:
	var right: bool = (call["w"] == "a" and outcome == "win") or (call["w"] == "b" and outcome == "loss")
	var how: bool = right and str(call.get("how", "")) != "" and call["how"] == str(method)
	return {"right": right, "how": how}


## Counts a scored call in your stats.
static func count(stats: Dictionary, verdict: Dictionary) -> void:
	var c := of(stats)
	c["made"] += 1
	if verdict["right"]:
		c["right"] += 1
		c["streak"] += 1
		c["best"] = maxi(c["best"], c["streak"])
	else:
		c["streak"] = 0
	if verdict["how"]:
		c["hows"] += 1
	stats["calls"] = c


## Two devices' calls together (PlayerStats.merge): the higher of each.
static func merge(mine: Dictionary, theirs: Dictionary) -> Dictionary:
	var a := of(mine)
	var b := of(theirs)
	var out := empty()
	for k in out:
		out[k] = maxi(a[k], b[k])
	return out


## "7 of 10 called right · 2 hows · a streak of 3 (best 5)", or "" before any.
static func summary(stats: Dictionary) -> String:
	var c := of(stats)
	if c["made"] == 0:
		return ""
	var bits: Array = ["%d of %d called right" % [c["right"], c["made"]]]
	if c["hows"] > 0:
		bits.append("%d how%s too" % [c["hows"], "" if c["hows"] == 1 else "s"])
	if c["streak"] > 1:
		bits.append("a streak of %d" % c["streak"])
	if c["best"] > 1:
		bits.append("best streak %d" % c["best"])
	return " · ".join(bits)


# ── The buttons ─────────────────────────────────────────────────────────────

## The call on a fight whose result is still hidden: who wins, then how.
## on_pick(w, how) records it.
static func call_box(box: VBoxContainer, call, a_name: String, b_name: String, hows: Array, on_pick: Callable) -> void:
	var line := Ui.hbox(box, 6)
	var q := Ui.label(line, "Who wins?" if call == null else "Your call:", "SmallMuted", false)
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for side in [["a", a_name], ["b", b_name]]:
		var picked: bool = call != null and call["w"] == side[0]
		var keep_how: String = str(call.get("how", "")) if call != null else ""
		var b := Ui.button(line, ("✓ " if picked else "") + side[1], func(): on_pick.call(side[0], keep_how), "SmallButton")
		b.tooltip_text = "Call %s to win" % side[1]
		if picked:
			b.add_theme_color_override("font_color", Ui.c("accent"))
	if call == null or hows.is_empty():
		return
	var hl := Ui.hbox(box, 6)
	Ui.label(hl, "How?", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for m in hows:
		var chosen: bool = str(call.get("how", "")) == m
		var w: String = call["w"]
		var hb := Ui.button(hl, ("✓ " if chosen else "") + Calls.HOW_LABELS.get(m, m), func(): on_pick.call(w, "" if chosen else m), "SmallButton")
		hb.tooltip_text = "Optional: call how it ends too"
		if chosen:
			hb.add_theme_color_override("font_color", Ui.c("accent"))


## How a scored call went, under the result.
static func verdict(box: VBoxContainer, v) -> void:
	if not (v is Dictionary):
		return
	var text := "Your call: right" if v["right"] else "Your call: wrong"
	if v["how"]:
		text += ", and how"
	var l := Ui.label(box, ("✓ " if v["right"] else "✗ ") + text, "SmallMuted", false)
	l.add_theme_color_override("font_color", Ui.c("win") if v["right"] else Ui.c("loss"))
