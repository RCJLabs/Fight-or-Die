extends Screen
## Fight playback. The fight was already played and recorded by
## Main.start_fight; this shows it: the animated stage (FightStage) with
## blood and stamina bars over it, the log revealed one tick at a time with
## pause / speed / skip, then the result and the breakdown. Tapping the
## stage pauses or plays it. On a phone the header drops the names (the
## stage shows them) and one button cycles the speed, so the controls are
## fewer and bigger. Nothing small scrolls there: while the fight plays the
## box under the stage shows the latest exchange only, and afterwards a
## summary that fits; the whole log and the breakdown open full screen
## ("Log & stats").
## Keys: Space pause, 1/2/4 speed, Enter skip or continue.

const TICK_SEC := 0.55
const STANCE_LABELS := {
	"attack": "Attacking", "guard": "Guarding", "recover": "Catching breath", "advance": "Closing in",
	"retreat": "Backing off", "reload": "Reloading", "stagger": "Staggered",
}
## Out of the fight alive by a duel custom (Combat.OUT_ALIVE), on the bars.
const OUT_LABELS := {"yielded": "Yielded", "first blood": "First blood", "missio": "Spared"}
## Wound levels (src/engine/formulas.js) in a custom's rule.
const WOUND_WORDS := {1: "wound", 2: "serious wound", 3: "grievous wound"}

var _result: Dictionary
var _ticks: Array = []
var _events_at := {}
var _lines: Array = []
var _k := 0
## How intense the music is (Music.set_intensity); only rises.
var _music_level := 0
var _shown := 0
var _done := false
var _timer: Timer
var _log: RichTextLabel
var _tick_label: Label
var _pause: Button
var _controls: HBoxContainer
## The phone's one speed button (cycles 1x, 2x, 4x); null on desktop.
var _speed_btn: Button = null
var _paused_mark: Control
var _head_continue: Button
var _side: Control
var _side_live: Control
var _side_done: Control
var _stage_view: FightStage
var _hud := {}
## Back to the shop by itself at this time (RunClock), once the result shows.
var _auto_at := 0.0
var _conts: Array[Button] = []
var _cont_after: Button = null
## Desktop: under the result's column, where its way on stays in view.
var _side_foot: VBoxContainer = null
## Phone layout: the log's column, the summary that replaces it once the
## fight is over, and the full-screen log and breakdown (null until opened).
var _log_col: Control
var _summary_col: Control
var _details_btn: Button = null
var _sheet: Control = null
var _sheet_tab := "log"
var _sheet_at := 0.0
## The versus card over the stage before the fight plays (_vs_card), and
## how long it has left; null once it's gone.
var _vs: Control = null
var _vs_left := 0.0
## Watching a fight code (Main.watch_code): no run, nothing recorded.
var _replay := false
var _timeline: FightTimeline = null
var _stage_card: Control = null
var _hud_row: Control = null
## FightStatus.all of the result: what ails each side at each tick.
var _status := {}
## Copies the fight's code; shows once the fight is over.
var _code_btn: Button = null
## The battle cry buttons (Main.battle_cry), while one can be called.
var _cry_box: Control = null
## Commentary lines by tick, and the caption that shows them over the stage.
var _comments := {}
var _caption: PanelContainer = null
var _caption_tween: Tween = null


func build() -> void:
	var f: Dictionary = main.fight
	_result = f["result"]
	_ticks = _result["events"].filter(func(e): return e["type"] == "tick")
	_events_at = {}
	for e in _result["events"]:
		if e["type"] != "tick" and e["type"] != "end":
			if not _events_at.has(e["t"]):
				_events_at[e["t"]] = []
			_events_at[e["t"]].append(e)
	_lines = Report.log_lines(_result)
	# Commentary, by tick: a line at the fight's big moments (Settings).
	_comments = {}
	if Settings.commentary == "on":
		for c in Commentary.lines(_result):
			_comments[int(c["t"])] = c
	_status = FightStatus.all(_result)
	_cont_after = null
	_sheet = null
	_k = 0
	_shown = 0
	_music_level = 0
	Music.set_intensity(0)
	_done = false
	_replay = f.get("replay", false)
	if _replay:
		main.update_bar()
	else:
		main.update_bar(main.run if f["revealed"] else f["before"])

	var compact: bool = main.compact
	var page := Ui.vbox(Ui.margin(self, main.pad()), 8 if compact else 12)
	var head := Ui.hbox(page, 12)
	Ui.label(head, _heading(compact), "H2", false)
	if compact:
		# The names are on the stage's bars; the room goes to the controls.
		Ui.spacer(head)
	else:
		var vs := Ui.rich(head, "[color=%s]%s[/color]  %s  [color=%s]%s[/color]" % [Ui.hex("side_a"), Ui.esc(_result["names"]["a"]),
			Ui.muted("vs"), Ui.hex("side_b"), Ui.esc(_result["names"]["b"])], 16)
		vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var arena_id := str(_result.get("arena", "open-field"))
	if arena_id != "open-field":
		var a: Dictionary = GameData.arenas()[arena_id]
		var chip := Ui.chip(head, str(a["name"]).to_upper(), Ui.c("muted"))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.tooltip_text = a["desc"]
	# The duel custom the fight is fought by (the run's twist), its rule on hover.
	var custom = _result.get("custom")
	if custom != null:
		var cu := Ui.chip(head, str(GameData.customs()[custom]["name"]).to_upper(), Ui.c("gold"))
		cu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cu.mouse_filter = Control.MOUSE_FILTER_STOP
		cu.tooltip_text = custom_rule(custom)
	# On a phone the result card's button is below the fold: this one shows
	# in the header once the fight is over.
	_details_btn = null
	if compact:
		_details_btn = Ui.button(head, "Log & stats", open_details, "SmallButton")
		_details_btn.custom_minimum_size = Vector2(0, 46)
		_details_btn.visible = false
	_code_btn = null
	if f.get("code", "") != "":
		_code_btn = Ui.button(head, "Copy code" if compact else "Copy fight code", func(): main.copy_fight_code(f["code"]), "SmallButton")
		_code_btn.tooltip_text = "A code for this fight: paste it in Watch, on the main menu, to see it again, or send it to someone."
		_code_btn.visible = false
		if compact:
			_code_btn.custom_minimum_size = Vector2(0, 46)
	_head_continue = Ui.button(head, "Done  →" if _replay else "Continue  →", main.after_fight, "PrimaryButton")
	_head_continue.visible = false
	_controls = Ui.hbox(head, 8)
	_tick_label = Ui.label(_controls, "", "SmallMuted", false)
	_tick_label.custom_minimum_size.x = 80
	_tick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tick_label.visible = not compact
	_pause = Ui.button(_controls, "Pause", toggle_pause, "SmallButton")
	_pause.custom_minimum_size.x = 70
	_pause.tooltip_text = "Space, or tap the fight"
	_speed_btn = null
	if compact:
		_speed_btn = Ui.button(_controls, "%d×" % main.fight_speed, _cycle_speed, "SmallButton")
		_speed_btn.tooltip_text = "Speed: 1×, 2×, 4×"
	else:
		Ui.segmented(_controls, [["1×", 1, "Normal speed (1)"], ["2×", 2, "Double speed (2)"], ["4×", 4, "Fast (4)"]], main.fight_speed, _set_speed)
	_cry_box = null
	if not _replay and main.can_cry():
		_cry_box = Ui.hbox(_controls, 6)
		var keys := {"press": "P", "fallback": "F"}
		var cries := GameData.battle_cries()
		for kind in cries:
			var c: Dictionary = cries[kind]
			var cb := Ui.button(_cry_box, c["name"], func(): _cry(kind), "SmallButton")
			cb.tooltip_text = "Battle cry, once a fight: %s (%s)" % [c["desc"], keys.get(kind, "")]
			cb.add_theme_color_override("font_color", Ui.c("gold"))
			if compact:
				cb.custom_minimum_size = Vector2(0, 46)
		pulse_targets["tip:cry"] = _cry_box
	var skip := Ui.button(_controls, "Skip  →|", finish, "SmallButton")
	skip.tooltip_text = "Enter"
	if compact:
		# Thumb-sized: about 7 mm on a phone.
		_pause.custom_minimum_size = Vector2(84, 46)
		_speed_btn.custom_minimum_size = Vector2(58, 46)
		skip.custom_minimum_size = Vector2(92, 46)
		_head_continue.custom_minimum_size.y = 46
	pulse_targets["tip:controls"] = _controls

	_stage(page, f)
	# The replay timeline (FightTimeline): jump to a big moment.
	_timeline = FightTimeline.new()
	_timeline.custom_minimum_size.y = 34 if compact else 28
	_timeline.tooltip_text = " "
	_timeline.setup(_result, _lines)
	_timeline.spoilers = f["revealed"] or _replay
	_timeline.on_seek = _seek
	if compact:
		# Phone: along the stage's foot, so it takes none of the height the
		# result needs.
		var holder := _stage_view.get_parent() as Control
		var strip := PanelContainer.new()
		strip.add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.04, 0.04, 0.55), Color.TRANSPARENT, 0, 0, 4, 0))
		holder.add_child(strip)
		strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		strip.offset_top = -_timeline.custom_minimum_size.y
		_timeline.on_dark = true
		strip.add_child(_timeline)
		_stage_view.avoid.append(strip)
	else:
		page.add_child(_timeline)
	pulse_targets["tip:timeline"] = _timeline

	var cols := Ui.hbox(page, 10 if compact else 16)
	# On a phone the stage takes what the box under it doesn't need.
	cols.size_flags_vertical = Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
	cols.size_flags_stretch_ratio = 1.0
	var log_card := Ui.card(Ui.expand(Ui.vbox(cols, 0), 3.0), "Card", 0)
	log_card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_col = log_card.get_parent().get_parent()
	_log_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	# On a phone the box holds only the latest exchange: no scrolling.
	_log.scroll_following = not compact
	_log.scroll_active = not compact
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_font_size_override("bold_font_size", 14)
	_log.add_theme_constant_override("line_separation", 3)
	_log.tab_stops = PackedFloat32Array([30.0])
	log_card.add_child(_log)
	if compact:
		# Three lines: most exchanges fit; longer ones drop the moves first.
		_log.custom_minimum_size.y = 3 * (_log.get_theme_font("normal_font").get_height(14) + 3)
	# What the versus card tells (_note), on top of the log too, or in the
	# phone's box until the first exchange takes its place.
	var note := _note()
	if not note.is_empty():
		_log.append_text("[i][color=%s]%s %s[/color][/i]\n" % [Ui.hex("muted"), note["log"], Ui.esc(note["text"])])

	var side := Ui.expand(Ui.vbox(cols, 0), 2.0)
	_side = side
	# On a phone the log gets the full width while the fight plays.
	side.visible = not compact
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_live = Ui.scroll(side, 10)
	_side_live.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rival_card(_side_live, f)
	_side_done = Ui.scroll(side, 10)
	_side_done.get_parent().visible = false
	_side_foot = Ui.vbox(side, 0)
	_side_foot.visible = false
	_summary_col = null
	if compact:
		_summary_col = Ui.expand(Ui.vbox(cols, 0))
		_summary_col.visible = false
	# A fight still to be recorded gets its result card when it's over (_finish).
	if not f.get("pending", false):
		if compact:
			_build_summary(_summary_col, f)
		else:
			_build_after(_side_done, f)

	# Blood starts full, unless a build comes in short of it (a Last stand).
	_apply_tick({"band": 0, "a": {"blood": BloodChart.start_blood(_result, "a"), "stamina": _result["staminaMax"]["a"]},
		"b": {"blood": BloodChart.start_blood(_result, "b"), "stamina": _result["staminaMax"]["b"]}}, false)
	_update_tick_label()
	# A seek on the timeline rebuilds the screen to play on from a tick.
	var start := int(f.get("start_at", -1))
	f.erase("start_at")
	if f["revealed"] and start < 0:
		finish.call_deferred()
		return
	_timer = Timer.new()
	_timer.wait_time = TICK_SEC / main.fight_speed
	_timer.timeout.connect(_on_tick)
	add_child(_timer)
	if start >= 0:
		_start_from.call_deferred(start)
		return
	# Playback starts when the versus card goes.
	_vs_card(_stage_view.get_parent(), f)


## The timeline's seek: the fight again from tick index k (after the
## fight's over too, as a replay from there).
func _seek(k: int) -> void:
	main.fight["start_at"] = k
	main.show_screen("fight")


## Plays on from tick index k: the stage, bars and log as they stood then.
func _start_from(k: int) -> void:
	# (Called deferred: the screen may be gone by then.)
	if not is_inside_tree() or not is_instance_valid(main):
		return
	k = clampi(k, 0, _ticks.size())
	if k >= _ticks.size():
		finish()
		return
	_k = k
	# A seek ahead shows what's there: no cry before it after all.
	if not _replay:
		main.fight["seen"] = maxi(int(main.fight.get("seen", 0)), k)
	if k > 0:
		var tick: Dictionary = _ticks[k - 1]
		_reveal_lines(int(tick["t"]))
		_apply_tick(tick, false)
		_stage_view.snap_to(tick, _result, int(tick["t"]))
		_raise_music(tick)
	_update_tick_label()
	_timeline.cur = k
	_timeline.queue_redraw()
	_update_cry()
	_timer.start()


## Before the fight: the two warriors face each other over the stage, each
## with their name and the gear they bring, the round and the battlefield
## between them. Tap (or Space) to start at once; otherwise it goes by
## itself, sooner at higher speeds, and waits while a tip is open.
func _vs_card(holder: Control, f: Dictionary) -> void:
	var compact: bool = main.compact
	_vs = Control.new()
	_vs.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(_vs)
	Ui.fill(_vs)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.04, 0.93)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs.add_child(dim)
	Ui.fill(dim)
	var pad := Ui.margin(_vs, 10 if compact else 14)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack := Ui.vbox(pad, 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := Ui.hbox(stack, 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := _vs_side(row, "a")
	var mid := Ui.vbox(row, 2)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 110 if compact else 150
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rnd := Ui.label(mid, _round_tag(f), "Tag", false)
	rnd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rnd.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	var vs := Ui.label(mid, "VS", "", false)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.add_theme_font_size_override("font_size", 40 if compact else 56)
	vs.add_theme_color_override("font_color", ItemIcon.TIER_COLORS[2].lightened(0.2))
	vs.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	vs.add_theme_constant_override("outline_size", 8)
	var champ = f["opponent"].get("champion")
	var under := ""
	if champ is Dictionary:
		under = {"final": "FOR THE CROWN", "replay": "CHAMPION"}.get(champ["kind"], "CHAMPION ROUND")
	var arena_id := str(_result.get("arena", "open-field"))
	if arena_id != "open-field":
		under += ("\n" if under != "" else "") + str(GameData.arenas()[arena_id]["name"]).to_upper()
	if _result.get("custom") != null:
		under += ("\n" if under != "" else "") + str(GameData.customs()[_result["custom"]]["name"]).to_upper()
	if under != "":
		var u := Ui.label(mid, under, "Tag", false)
		u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		u.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	var hint := Ui.label(mid, "tap to start", "Tag", false)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.4))
	var right := _vs_side(row, "b")
	# The history of the two warriors (Rivalry), or one fact about the
	# opponent (Chronicle); the card stays a little longer to read it.
	var note := _note()
	if not note.is_empty():
		var fl := RichTextLabel.new()
		fl.bbcode_enabled = true
		fl.fit_content = true
		fl.scroll_active = false
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fl.add_theme_font_size_override("normal_font_size", 13 if compact else 15)
		fl.add_theme_font_size_override("bold_font_size", 13 if compact else 15)
		var gold := ItemIcon.TIER_COLORS[2].lightened(0.2).to_html(false)
		var stake := ""
		if note.has("stake"):
			stake = "  [b][color=#%s]%s[/color][/b]" % [gold, note["stake"]]
		fl.text = "[center][b][color=#%s]%s[/color][/b]  [color=#ffffffd0]%s[/color]%s[/center]" % [
			gold, Ui.esc(note["head"]), Ui.esc(note["text"]), stake]
		stack.add_child(fl)
	_vs.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not Ui.was_drag():
			_end_vs())
	_vs_left = (2.4 + float(note.get("hold", 0.0))) / sqrt(float(main.fight_speed))
	# In turn: you, the rival, then the VS with a clash.
	_vs.modulate.a = 0.0
	left.modulate.a = 0.0
	right.modulate.a = 0.0
	vs.modulate.a = 0.0
	var tw := _vs.create_tween()
	tw.tween_property(_vs, "modulate:a", 1.0, 0.15)
	tw.tween_property(left, "modulate:a", 1.0, 0.15)
	tw.tween_property(right, "modulate:a", 1.0, 0.15)
	tw.tween_callback(func():
		vs.pivot_offset = vs.size * 0.5
		vs.scale = Vector2.ONE * 1.8
		Sfx.play("clash", -8.0))
	tw.tween_property(vs, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(vs, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A duel custom's rule (src/data/customs.js), from its numbers: in full
## after its name ("Trial by combat: a fighter…"), or alone and short
## enough for the versus card on a phone.
static func custom_rule(id: String, named := true) -> String:
	var c: Dictionary = GameData.customs()[id]
	var w := int(c.get("wound", 2))
	var rule := ""
	if c.get("yieldAt") != null:
		rule = "a fighter brought to %d blood or less yields, and loses." % int(c["yieldAt"])
	elif c.get("appealAt") != null:
		# The munus. The short form fits the VS card on a phone.
		if named:
			rule = ("a crowd watches, and bold, bloody fighting wins its favor: blood drawn and blows swung up close win it, stepping"
				+ " back and guarding lose it. A fighter brought to %d blood or less appeals for mercy. With the crowd’s favor at %d or"
				+ " more they are spared, and a loss spared costs no life; without it, they die.") % [int(c["appealAt"]), int(c["missio"])]
		else:
			rule = "win the crowd’s favor, and a loss costs no life."
	elif c.get("holdGround", false):
		# The holmgang. The short form fits the VS card on a phone.
		var n := int(c.get("shields", 0))
		if named:
			rule = ("no one gives ground. Once the fight closes in, neither can step back out of that range, though a clinch can still"
				+ " be broken. Everyone with a shield has %d, and each splits under the blows it stops.") % n
		else:
			rule = "no one gives ground, and shields split: %d each." % n
	elif w >= 3:
		# At 3 only a limb's counts: a wound that bad to the head or torso kills.
		rule = "a fighter whose arm or leg is put out of use loses."
		if named:
			rule += " A wound that bad to the head or body still kills."
	else:
		rule = "the first %s, anywhere on the body, ends the fight. Whoever takes it loses." % WOUND_WORDS.get(w, "wound")
	if named:
		return "%s: %s" % [c["name"], rule]
	return rule.left(1).to_upper() + rule.substr(1)


## A duel custom's history: the note of the twist that brings it
## (src/data/mutators.js), or "".
static func custom_history(id: String) -> String:
	for m in GameData.mutator_ids():
		if GameData.mutators()[m]["effect"].get("custom") == id:
			return str(GameData.mutators()[m].get("note", ""))
	return ""


## What the versus card and the top of the log tell: the battle the two
## warriors' peoples fought, if they met in history (Rivalry); in a run's
## first fight by a duel custom, the custom's history and rule; else a fact
## about the opponent (Chronicle). {head, log, text, hold (more seconds on
## the card), stake? (in gold after the text: what a win would make of it,
## not in a replay; or the custom's rule)}, or {}.
func _note() -> Dictionary:
	var r := Rivalry.of_result(_result)
	if not r.is_empty():
		var n := {"head": "HISTORY · %s" % r["battle"], "log": "History: %s." % r["battle"], "text": r["text"], "hold": 2.4}
		if not _replay:
			n["stake"] = Rivalry.stake(r, str(_result["builds"]["a"]["warriorId"]))
		return n
	var custom = _result.get("custom")
	if custom != null and not _replay and int(main.fight.get("round", 0)) == 1:
		var history := custom_history(custom)
		if history != "":
			var name := str(GameData.customs()[custom]["name"])
			return {"head": name.to_upper(), "log": "%s." % name, "text": history, "hold": 2.4, "stake": custom_rule(custom, false)}
	var fact := _fact()
	if fact == "":
		return {}
	return {"head": "DID YOU KNOW?", "log": "Did you know?", "text": fact, "hold": 1.2}


## A fact about the opponent's warrior (Chronicle.fact), the same for the
## same fight, or "".
func _fact() -> String:
	var b: Dictionary = _result["builds"]["b"]
	return Chronicle.fact(str(b.get("warriorId", "")), str(_result.get("seed", "")))


## One side of the versus card: the figure in the build that fights, their
## name in the side's color, and pictures of what they bring.
func _vs_side(row: Control, side: String) -> Control:
	var compact: bool = main.compact
	var build: Dictionary = _result["builds"][side]
	var col := Ui.expand(Ui.vbox(row, 2))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fig := FightStage.new()
	fig.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fig.custom_minimum_size.y = 60
	fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(fig)
	fig.show_figure(build, side == "b")
	var name := Ui.label(col, _result["names"][side], "H2", false)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_color_override("font_color", Ui.c("side_a" if side == "a" else "side_b").lightened(0.35))
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var gear := Ui.hbox(col, 4)
	gear.alignment = BoxContainer.ALIGNMENT_CENTER
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for slot in ["ranged", "long", "main", "dagger", "shield", "head", "torso"]:
		var e = build["loadout"].get(slot)
		if e != null:
			gear.add_child(ItemIcon.new(GameData.item(e["id"]), int(e["q"]), 26.0 if compact else 34.0))
	return col


## The versus card goes and the fight plays.
func _end_vs() -> void:
	if _vs == null:
		return
	var card := _vs
	_vs = null
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 0.0, 0.2)
	tw.tween_callback(card.queue_free)
	if not _done and _timer != null:
		_timer.start()


## "Round 5"; a replay says so ("Replay · round 5", or just "Replay").
func _heading(compact: bool) -> String:
	if main.fight.get("title", "") != "":
		return main.fight["title"]
	var r := int(main.fight["round"])
	if _replay:
		return "Replay" if r <= 0 or compact else "Replay · round %d" % r
	return ("R%d" if compact else "Round %d") % r


func _round_tag(f: Dictionary) -> String:
	if f.get("title", "") != "":
		return str(f["title"]).to_upper()
	var r := int(f["round"])
	if _replay:
		return "REPLAY" if r <= 0 else "REPLAY · ROUND %d" % r
	return "ROUND %d" % r


func _rival_card(box: VBoxContainer, f: Dictionary) -> void:
	var card := Ui.card(box, "Card", 6)
	var row := Ui.hbox(card, 10)
	row.add_child(Ui.token(f["opponent"]["warriorId"], 36))
	var n := Ui.expand(Ui.vbox(row, 0))
	var champ = f["opponent"].get("champion")
	if champ is Dictionary:
		Ui.label(n, "Final champion" if champ["kind"] == "final" else "Champion", "Tag")
		Ui.label(n, Ui.champion_who(champ["id"]), "H3")
		n.tooltip_text = GameData.champions()[champ["id"]]["note"]
		n.mouse_filter = Control.MOUSE_FILTER_PASS
	elif f["opponent"].get("name", "") != "":
		# A historical battle's foe (Scenario).
		Ui.label(n, "Your foe · the %s" % GameData.warrior(f["opponent"]["warriorId"])["name"], "Tag")
		Ui.label(n, f["opponent"]["name"], "H3")
	else:
		Ui.label(n, "Your rival", "Tag")
		Ui.label(n, GameData.warrior(f["opponent"]["warriorId"])["name"], "H3")
	Ui.rich(card, Ui.gear_list(f["opponent"]["build"]), 13)
	var you := Ui.card(box, "Card", 6)
	Ui.label(you, "Your partner" if f.get("partner_duel", false) or f.get("relay", {}).get("who") == "partner" else "You", "Tag")
	# The build that fought: the run has since spent its battle order.
	Ui.rich(you, Ui.gear_list(f["result"]["builds"]["a"]), 13)


func _stage(parent: Node, f: Dictionary) -> void:
	var card := Ui.panel()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color("#1b1512"), Ui.c("line"), 10, 1, 0, 0))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.8 if main.compact else 1.25
	# A short phone needs every unit: the header and three log lines too.
	card.custom_minimum_size.y = 160 if main.compact else 250
	card.clip_contents = true
	parent.add_child(card)
	_stage_card = card
	var holder := Control.new()
	holder.clip_contents = true
	card.add_child(holder)
	_stage_view = FightStage.new()
	holder.add_child(_stage_view)
	Ui.fill(_stage_view)
	# A champion meets you on their home ground, if the field is open.
	var home: String = f["opponent"]["build"]["warriorId"] if f["opponent"].get("champion") is Dictionary else ""
	var scene := FightStage.scene_for(str(_result.get("arena", "open-field")), int(f["round"]), home)
	# Your warrior wears mastery's trim; a replay is anyone's fight.
	if not f.get("replay", false):
		_stage_view.trims = {"a": Mastery.trim(main.records, _result["builds"]["a"]["warriorId"])}
	_stage_view.setup({"a": _result["builds"]["a"], "b": f["opponent"]["build"]}, _result["staminaMax"], str(_result["seed"]), scene)
	_stage_view.mount_riders(_result.get("events", []))
	Ambience.set_scene(scene)
	_stage_view.set_speed(main.fight_speed)
	# Tap the fight to pause or play it.
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not Ui.was_drag():
			toggle_pause())
	_paused_mark = Ui.chip(holder, "PAUSED · TAP TO PLAY", Color.WHITE, Color(0.06, 0.04, 0.04, 0.7), false)
	_paused_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paused_mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 36)
	_paused_mark.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_paused_mark.visible = false
	# Commentary at the top of the stage, between the two fighters' bars.
	_caption = PanelContainer.new()
	_caption.add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.04, 0.04, 0.72), Color.TRANSPARENT, 8, 0, 14, 6))
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := Label.new()
	cap.add_theme_font_size_override("font_size", 14 if main.compact else 17)
	cap.add_theme_color_override("font_color", Color("#f4ead6"))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_child(cap)
	holder.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 14)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_END
	_caption.visible = false
	# Blood and stamina over the top corners, fighting-game style.
	var hud := HBoxContainer.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(hud)
	_hud_row = hud
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.offset_left = 12
	hud.offset_right = -12
	hud.offset_top = 10
	for side in ["a", "b"]:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.04, 0.04, 0.62), Color.TRANSPARENT, 8, 0, 10, 6))
		panel.custom_minimum_size.x = 210 if main.compact else 300
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		hud.add_child(panel)
		_hud_box(Ui.vbox(panel, 3), side)
		_stage_view.avoid.append(panel)
		if side == "a":
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud.add_child(gap)


func _hud_box(box: VBoxContainer, side: String) -> void:
	var right := side == "b"
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var name := Ui.label(box, _result["names"][side], "H3", false)
	name.horizontal_alignment = align
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_color_override("font_color", Ui.c("side_a" if side == "a" else "side_b").lightened(0.35))
	# The stance and, beside it, the status icons (what ails them).
	var srow := Ui.hbox(box, 8)
	var icons := StatusIcons.new()
	icons.right = right
	icons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icons.tooltip_text = " "
	icons.mouse_filter = Control.MOUSE_FILTER_PASS
	var stance := Label.new()
	stance.text = " "
	stance.theme_type_variation = "Tag"
	stance.horizontal_alignment = align
	stance.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	if right:
		srow.add_child(icons)
		srow.add_child(stance)
	else:
		srow.add_child(stance)
		srow.add_child(icons)
	var blood := _meter(box, UiTheme.BLOOD, 18, right)
	blood.tooltip_text = "Blood"
	var num := Label.new()
	num.add_theme_font_size_override("font_size", 12)
	num.add_theme_color_override("font_color", Color.WHITE)
	num.horizontal_alignment = align
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	blood.add_child(num)
	Ui.fill(num)
	num.offset_left = 6
	num.offset_right = -6
	var stamina := _meter(box, UiTheme.STAMINA, 8, right)
	stamina.tooltip_text = "Stamina"
	_hud[side] = {"blood": blood, "num": num, "stamina": stamina, "stance": stance, "icons": icons}


func _meter(parent: Node, color: Color, height: int, right_to_left: bool) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.max_value = 100
	bar.value = 100
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if right_to_left else ProgressBar.FILL_BEGIN_TO_END
	bar.add_theme_stylebox_override("fill", UiTheme.box(color, Color.TRANSPARENT, height / 2, 0, 0, 0))
	bar.add_theme_stylebox_override("background", UiTheme.box(Ui.c("line"), Color.TRANSPARENT, height / 2, 0, 0, 0))
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(bar)
	return bar


func _apply_tick(snap: Dictionary, animate := true) -> void:
	for side in ["a", "b"]:
		var s: Dictionary = snap[side]
		var h: Dictionary = _hud[side]
		var blood: int = int(s["blood"])
		if animate:
			# Let the blow land on the stage before the bar drops.
			create_tween().tween_property(h["blood"], "value", float(blood), 0.25 / main.fight_speed).set_delay(0.2 / main.fight_speed)
			create_tween().tween_property(h["stamina"], "value", float(Ui.pct(s["stamina"], _result["staminaMax"][side])), 0.25 / main.fight_speed)
		else:
			h["blood"].value = blood
			h["stamina"].value = Ui.pct(s["stamina"], _result["staminaMax"][side])
		h["num"].text = str(blood)
		var dead: bool = s.get("dead", false)
		var out := str(s.get("out", ""))
		if dead:
			h["stance"].text = "Down"
		elif out != "":
			h["stance"].text = OUT_LABELS.get(out, "Out")
		else:
			h["stance"].text = STANCE_LABELS.get(s.get("act"), " ")
		h["icons"].set_items(_status.get(int(snap.get("t", -1)), {}).get(side, []))


func _on_tick() -> void:
	if _k >= _ticks.size():
		_finish(false)
		return
	var tick: Dictionary = _ticks[_k]
	_reveal_lines(int(tick["t"]))
	_apply_tick(tick)
	_stage_view.play_tick(tick, _events_at.get(tick["t"], []))
	_raise_music(tick)
	_comment(int(tick["t"]))
	_k += 1
	main.fight["seen"] = maxi(int(main.fight.get("seen", 0)), _k)
	_update_tick_label()
	_timeline.cur = _k
	_timeline.queue_redraw()
	_update_cry()


## The commentary's line for tick t, if it has one: shown over the stage,
## then faded (sooner at higher speeds).
func _comment(t: int) -> void:
	if _caption == null or not _comments.has(t):
		return
	if _caption_tween != null:
		_caption_tween.kill()
	var l: Label = _caption.get_child(0)
	l.text = _comments[t]["text"]
	# Wrapped to the room between the two fighters' bars.
	var room: float = _caption.get_parent().size.x - 2.0 * ((210.0 if main.compact else 300.0) + 30.0)
	var fs := l.get_theme_font_size("font_size")
	var wide := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if room > 120.0 and wide > room:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = room
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size.x = 0
	_caption.visible = true
	_caption.modulate.a = 1.0
	_caption.reset_size()
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 14)
	_caption_tween = create_tween()
	_caption_tween.tween_interval((3.2 if _comments[t]["kind"] == "end" else 2.4) / main.fight_speed)
	_caption_tween.tween_property(_caption, "modulate:a", 0.0, 0.4)
	_caption_tween.tween_callback(func(): _caption.visible = false)


## The battle cry buttons show only at the furthest tick seen: no looking
## ahead on the timeline, then going back to call one.
func _update_cry() -> void:
	if _cry_box != null:
		_cry_box.visible = not _done and _k < _ticks.size() and _k >= int(main.fight.get("seen", 0)) and main.can_cry()


## Calls a battle cry for the next tick, and plays the fight on with it.
func _cry(kind: String) -> void:
	if _done or _k >= _ticks.size() or _k < int(main.fight.get("seen", 0)):
		return
	var at := _k
	if _vs != null:
		_vs.queue_free()
		_vs = null
	if not main.battle_cry(int(_ticks[at]["t"]), kind):
		return
	Sfx.play("click", -2.0, 0.0)
	main.fight["start_at"] = at
	main.fight["seen"] = at
	main.show_screen("fight")


## The music rises with the fight and never falls back: calm at long range,
## tense once they close in or someone is hurt, full when someone is close
## to dying.
func _raise_music(tick: Dictionary) -> void:
	var low := mini(int(tick["a"]["blood"]), int(tick["b"]["blood"]))
	var level := 0
	if low < 40:
		level = 2
	elif low < 75 or int(tick["band"]) >= 2:
		level = 1
	_music_level = maxi(_music_level, level)
	Music.set_intensity(_music_level)


func _update_tick_label() -> void:
	_tick_label.text = "Tick %d / %d" % [_k, _ticks.size()]


func _reveal_lines(up_to_t: int) -> void:
	var start := _shown
	while _shown < _lines.size() and int(_lines[_shown]["t"]) <= up_to_t:
		if not main.compact:
			_log.append_text(_line_bb(_shown))
		_shown += 1
	if main.compact and _shown > start:
		_show_latest()


## One log line in BBCode, with the tick's number before its first line.
func _line_bb(i: int) -> String:
	var l: Dictionary = _lines[i]
	var raw: String = l["text"]
	var text := Ui.esc(raw)
	if l["type"] == "move":
		text = "[color=%s]%s[/color]" % [Ui.hex("muted"), text]
	elif l["type"] == "death" or l["type"] == "end":
		text = "[b]%s[/b]" % text
	elif raw.begins_with(_result["names"]["a"]):
		text = "[color=%s]%s[/color]" % [Ui.hex("side_a"), text]
	elif raw.begins_with(_result["names"]["b"]):
		text = "[color=%s]%s[/color]" % [Ui.hex("side_b"), text]
	var new_tick: bool = i == 0 or int(_lines[i - 1]["t"]) != int(l["t"])
	var t_col := ("[color=%s]%d[/color]" % [Ui.hex("muted"), int(l["t"])]) if new_tick else ""
	return "%s\t%s\n" % [t_col, text]


## Phone: the box shows the latest tick's lines only. If they don't fit,
## the moves go first, then the earliest lines.
func _show_latest() -> void:
	var t := int(_lines[_shown - 1]["t"])
	var idx: Array[int] = []
	var i := _shown - 1
	while i >= 0 and int(_lines[i]["t"]) == t:
		idx.push_front(i)
		i -= 1
	var room := _log.size.y
	while true:
		var bb := ""
		for k in idx.size():
			var line := _line_bb(idx[k])
			if k == 0 and not line.begins_with("["):
				line = ("[color=%s]%d[/color]" % [Ui.hex("muted"), t]) + line
			bb += line
		_log.text = bb.strip_edges(false, true)
		if idx.size() <= 1 or room <= 0.0 or _log.get_content_height() <= room:
			return
		var moves := idx.filter(func(j): return _lines[j]["type"] == "move")
		idx.erase(moves[0] if not moves.is_empty() else idx[0])


func toggle_pause() -> void:
	if _done or _timer == null:
		return
	_timer.paused = not _timer.paused
	_stage_view.set_paused(_timer.paused)
	_pause.text = "Play" if _timer.paused else "Pause"
	_paused_mark.visible = _timer.paused
	# The pause sign takes the stage's foot.
	if _caption != null and _timer.paused:
		_caption.visible = false


## The phone's speed button: 1×, 2×, 4×, then 1× again.
func _cycle_speed() -> void:
	_set_speed({1: 2, 2: 4}.get(main.fight_speed, 1))
	rebuild_controls()


func _set_speed(v) -> void:
	main.fight_speed = int(v)
	if _timer != null:
		_timer.wait_time = TICK_SEC / main.fight_speed
	if _stage_view != null:
		_stage_view.set_speed(main.fight_speed)


## Shows everything at once: the whole log, the final state, the result.
func finish() -> void:
	_finish(true)


## snap: jump the stage to the end (Skip); false when playback ran out on
## its own and the last animations should play out.
func _finish(snap: bool) -> void:
	if _done:
		return
	_done = true
	if _vs != null:
		_vs.queue_free()
		_vs = null
	# Skipped to the end: no line left over from mid-fight.
	if snap and _caption != null:
		_caption.visible = false
	# The fight is over on screen: record it, and fill in the result.
	if main.fight.get("pending", false):
		main.settle_fight()
		if main.compact:
			_build_summary(_summary_col, main.fight)
		else:
			_build_after(_side_done, main.fight)
	if not main.fight["revealed"]:
		Sfx.play({"win": "victory", "loss": "defeat"}.get(main.fight["outcome"], "draw"), -4.0, 0.0)
		Haptics.verdict(self, main.fight["outcome"])
	if _timer != null:
		_timer.stop()
	_reveal_lines(1 << 30)
	if not _ticks.is_empty():
		_apply_tick(_ticks[_ticks.size() - 1], false)
		if snap:
			_stage_view.snap_to(_ticks[_ticks.size() - 1], _result)
	_stage_view.set_paused(false)
	_paused_mark.visible = false
	var outcome: String = main.fight["outcome"]
	if main.fight.get("spectate", false):
		# Others' fight: no victory or defeat of yours, only its end.
		_stage_view.show_banner("DRAW" if outcome == "draw" else "FINISHED", Report.breakdown(_result)["headline"], Ui.c("gold").lightened(0.25))
	else:
		_stage_view.show_banner({"win": "VICTORY", "loss": "DEFEAT"}.get(outcome, "DRAW"), Report.breakdown(_result)["headline"],
			Ui.c({"win": "win", "loss": "loss"}.get(outcome, "draw")).lightened(0.25))
	_k = _ticks.size()
	_update_tick_label()
	_timeline.cur = _k
	_timeline.spoilers = true
	_timeline.tooltip_text = " "
	_timeline.queue_redraw()
	_controls.visible = false
	_head_continue.visible = main.compact
	if _code_btn != null:
		_code_btn.visible = true
	if main.compact:
		_details_btn.visible = true
		_log_col.visible = false
		_summary_col.visible = true
		# The result needs the room more than the stage does now.
		_stage_card.custom_minimum_size.y = 140
		# The summary has the blood left; the stage keeps the banner.
		_hud_row.visible = false
		_stage_card.size_flags_stretch_ratio = 1.0
		var cols := _summary_col.get_parent() as Control
		cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cols.size_flags_stretch_ratio = 1.0
	else:
		_side.visible = true
		_side_live.get_parent().visible = false
		_side_done.get_parent().visible = true
		_side_foot.visible = _side_foot.get_child_count() > 0
	var f: Dictionary = main.fight
	var first_look: bool = not f["revealed"]
	f["revealed"] = true
	# A Duo round: the run's result waits for your partner's duel.
	main.update_bar(f["before"] if f.has("duo_next") else null)
	if _replay:
		main.show_tips()
		return
	if first_look:
		var news: Array = []
		if f.get("recruit", {}).get("recruited", false):
			news.append("Recruited: the %s joins your roster." % GameData.warrior(f["recruit"]["id"])["name"])
		for wid in f.get("codex", []):
			news.append("Codex complete: the %s, +%d mastery XP." % [GameData.warrior(wid)["name"], Codex.XP])
		var earned: Array = f.get("earned", [])
		if not earned.is_empty():
			news.append(main.achievements_text(earned))
		if not news.is_empty():
			main.toast("  ".join(news), "achievement" if not earned.is_empty() else "info")
	# Like the shop, the result doesn't wait: back to the shop by itself.
	if main.run["status"] == "shopping" or f.has("duo_next"):
		_auto_at = RunClock.now() + RunClock.RESULT_SEC
		_conts = [_head_continue]
		if _cont_after != null:
			_conts.append(_cont_after)
		for b in _conts:
			b.set_meta("text", b.text)
	main.show_tips()


var _tip_held := false
var _tip_at := 0.0


## A tip holds the fight and the countdown to the shop until it's closed.
func tip_shown(open: bool) -> void:
	if open:
		_tip_at = RunClock.now()
		# (The versus card waits by itself.)
		if not _done and _timer != null and not _timer.paused and _vs == null:
			toggle_pause()
			_tip_held = true
		return
	if _auto_at > 0.0:
		_auto_at += RunClock.now() - _tip_at
	if _tip_held:
		_tip_held = false
		if not _done and _timer != null and _timer.paused:
			toggle_pause()


func _process(delta: float) -> void:
	if _vs != null and not main.has_tip():
		_vs_left -= delta
		if _vs_left <= 0.0:
			_end_vs()
	if _auto_at <= 0.0 or main.has_tip() or (_sheet != null and _sheet.visible):
		return
	var left := _auto_at - RunClock.now()
	if left <= 0.0:
		_auto_at = 0.0
		main.after_fight()
		return
	for b in _conts:
		if is_instance_valid(b):
			b.text = "%s   %d" % [b.get_meta("text"), ceili(left)]


func _build_after(box: VBoxContainer, f: Dictionary) -> void:
	var b := Report.breakdown(_result)
	var outcome: String = f["outcome"]
	var color := Ui.c({"win": "win", "loss": "loss"}.get(outcome, "draw"))
	var res := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("line"), 10, 1, 14, 12)
	sb.border_color = color
	sb.border_width_left = 5
	res.add_theme_stylebox_override("panel", sb)
	box.add_child(res)
	pulse_targets["tip:result"] = res
	var rb := Ui.vbox(res, 4)
	var head_text: String = {"win": "Victory", "loss": "Defeat"}.get(outcome, "Draw")
	# Watching others (the lobby playing on): the winner by name.
	if f.get("spectate", false):
		var winner = _result.get("winner")
		head_text = ("%s wins" % _result["names"][winner]) if winner is String and _result.get("names") is Dictionary else "Draw"
		color = Ui.c("gold") if winner is String else Ui.c("draw")
	if _team_shown(f):
		var team: String = f["team"]["outcome"]
		head_text = {"win": "Round won", "loss": "Round lost"}.get(team, "Round drawn")
		color = Ui.c({"win": "win", "loss": "loss"}.get(team, "draw"))
		sb.border_color = color
	var title := Ui.label(rb, head_text, "H1")
	title.add_theme_color_override("font_color", color)
	if _team_shown(f):
		Ui.rich(rb, _team_line(f), 15)
	Ui.label(rb, b["headline"], "H3")
	if _spared_line(f) != "":
		Ui.label(rb, _spared_line(f), "H3").add_theme_color_override("font_color", Ui.c("gold"))
	# Two warriors who met in history (Rivalry): did it go the same way?
	var rv := Rivalry.of_result(_result)
	var side = _result.get("winner")
	if not rv.is_empty() and side is String:
		var verdict := Ui.label(rb, Rivalry.verdict(rv, str(_result["builds"][side]["warriorId"])), "Small")
		verdict.add_theme_color_override("font_color", Ui.c("gold"))
	if b["decisive"] != null:
		Ui.label(rb, "Decisive blow: %s" % b["decisive"], "Small")
	_what_if(rb, f, 14)
	var why := _insight_line(14)
	if why != null:
		rb.add_child(why)
	var champ_now = _champion_of(f)
	if champ_now is Dictionary and not _replay:
		var note := Ui.label(rb, Ui.champion_outcome(champ_now, f["team"]["outcome"] if f.has("team") else outcome), "H3")
		note.add_theme_color_override("font_color", Ui.c("gold"))
	if _self_line(f) != "":
		Ui.label(rb, _self_line(f), "H3").add_theme_color_override("font_color", Ui.c("gold"))
	var rec: Dictionary = f.get("recruit", {})
	if not rec.is_empty():
		var who: String = GameData.warrior(rec["id"])["name"]
		var line := "Recruited: the %s joins your roster. You can draft them from now on." % who
		if not rec["recruited"]:
			if outcome == "win":
				line = "%d of %d wins to recruit the %s." % [rec["wins"], rec["need"], who]
			else:
				line = "Beat the %s to recruit them (%d of %d wins)." % [who, rec["wins"], rec["need"]]
		var rl := Ui.label(rb, line, "H3" if rec["recruited"] else "Small")
		if rec["recruited"]:
			rl.add_theme_color_override("font_color", Ui.c("gold"))
		pulse_targets["tip:recruit"] = rl
	for id in f.get("earned", []):
		var a: Dictionary = GameData.achievements().filter(func(x): return x["id"] == id)[0]
		var al := Ui.rich(rb, "[color=%s][b]Achievement: %s.[/b][/color] %s" % [Ui.hex("gold"), Ui.esc(a["name"]), Ui.muted(Ui.esc(a["desc"]))], 14)
		pulse_targets["tip:achievement"] = al
	if _replay:
		var done := Ui.button(_way_on(), "Done  →", main.after_fight, "PrimaryButton")
		done.tooltip_text = "Enter"
		_cont_after = done
	else:
		_after_run(rb)

	Ui.label(box, "Breakdown", "H2")
	Ui.label(box, "Ticks at each range: %s" % b["range"], "SmallMuted")
	for fi in b["fighters"]:
		_fighter_card(box, fi)


## Where the result's button goes: pinned under its column (desktop).
func _way_on() -> VBoxContainer:
	if _side_foot.get_child_count() == 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 10
		_side_foot.add_child(gap)
	return _side_foot


## The run's part of the result card: next round's income and the way on.
func _after_run(rb: VBoxContainer) -> void:
	var run: Dictionary = main.run
	# A Duo round: your partner's duel before the round's result.
	if main.fight.has("duo_next"):
		var next := Ui.button(_way_on(), "Next duel  →" if main.fight.has("relay") else "Your partner's duel  →", main.after_fight, "PrimaryButton")
		next.tooltip_text = "Enter"
		_cont_after = next
		return
	if run["status"] == "shopping" and run.has("lastIncome"):
		var inc: Dictionary = run["lastIncome"]
		var streak := int(inc.get("streak", 0))
		Ui.label(rb, "Next round: +%dg income, +%dg interest%s." % [inc["base"], inc["interest"], ", +%dg streak" % streak if streak > 0 else ""], "SmallMuted")
	var cont := Ui.button(_way_on(), "Back to the shop  →" if run["status"] == "shopping" else "See how the run ended  →", main.after_fight, "PrimaryButton")
	cont.tooltip_text = "Enter"
	_cont_after = cont


## Phone: what the result card and the breakdown say, cut to what fits
## under the stage without scrolling. The stage's banner has the headline.
func _build_summary(box: VBoxContainer, f: Dictionary) -> void:
	var b := Report.breakdown(_result)
	var outcome: String = f["outcome"]
	var res := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("line"), 10, 1, 12, 8)
	sb.border_color = Ui.c({"win": "win", "loss": "loss"}.get(outcome, "draw"))
	sb.border_width_left = 5
	res.add_theme_stylebox_override("panel", sb)
	res.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Whatever doesn't fit scrolls, never cut off.
	var sc := Ui.scroll(box, 0)
	sc.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(res)
	pulse_targets["tip:result"] = res
	var rb := Ui.vbox(res, 3)
	if _team_shown(f):
		var team: String = f["team"]["outcome"]
		sb.border_color = Ui.c({"win": "win", "loss": "loss"}.get(team, "draw"))
		Ui.rich(rb, "[color=%s][b]%s.[/b][/color] %s" % [Ui.hex({"win": "win", "loss": "loss"}.get(team, "draw")),
			{"win": "Round won", "loss": "Round lost"}.get(team, "Round drawn"), _team_line(f)], 14)
	# Two warriors who met in history (Rivalry): first, as on a computer.
	var rv := Rivalry.of_result(_result)
	var side = _result.get("winner")
	if not rv.is_empty() and side is String:
		Ui.rich(rb, "[color=%s]%s[/color]" % [Ui.hex("gold"), Ui.esc(Rivalry.verdict(rv, str(_result["builds"][side]["warriorId"])))], 14)
	if b["decisive"] != null:
		Ui.rich(rb, "[b]Decisive blow:[/b] %s" % Ui.esc(b["decisive"]), 14)
	else:
		Ui.rich(rb, "[b]%s[/b]" % Ui.esc(b["headline"]), 14)
	if _spared_line(f) != "":
		Ui.rich(rb, "[color=%s][b]%s[/b][/color]" % [Ui.hex("gold"), Ui.esc(_spared_line(f))], 14)
	_what_if(rb, f, 13)
	var why := _insight_line(13)
	if why != null:
		rb.add_child(why)
	for fi in b["fighters"]:
		Ui.rich(rb, "[color=%s][b]%s[/b][/color]   %s" % [Ui.hex("side_a" if fi["side"] == "a" else "side_b"), Ui.esc(fi["name"]),
			Ui.muted("%d of %d blows landed · %d damage · %d blood left" % [fi["hits"], fi["attacks"], fi["damage"], fi["blood"]])], 13)
	# Champion, recruiting and achievements: one line, in gold.
	var news: Array[String] = []
	var champ_now = _champion_of(f)
	if champ_now is Dictionary and not _replay:
		news.append(Ui.esc(Ui.champion_outcome(champ_now, f["team"]["outcome"] if f.has("team") else outcome)))
	if _self_line(f) != "":
		news.append(Ui.esc(_self_line(f)))
	var rec: Dictionary = f.get("recruit", {})
	if not rec.is_empty():
		var who: String = GameData.warrior(rec["id"])["name"]
		if rec["recruited"]:
			news.append("Recruited: the %s joins your roster." % Ui.esc(who))
		else:
			news.append("%d of %d wins to recruit the %s." % [rec["wins"], rec["need"], Ui.esc(who)])
	for id in f.get("earned", []):
		news.append("Achievement: %s." % Ui.esc(main.achievement_name(id)))
	if not news.is_empty():
		var nl := Ui.rich(rb, "[color=%s]%s[/color]" % [Ui.hex("gold"), "  ".join(news)], 13)
		pulse_targets["tip:recruit"] = nl
		pulse_targets["tip:achievement"] = nl
	var run = main.run
	# The shop shows next round's income too; what decided the fight comes first.
	if not _replay and run["status"] == "shopping" and run.has("lastIncome") and why == null and not f.has("duo_next"):
		var inc: Dictionary = run["lastIncome"]
		var streak := int(inc.get("streak", 0))
		Ui.label(rb, "Next round: +%dg income, +%dg interest%s." % [inc["base"], inc["interest"], ", +%dg streak" % streak if streak > 0 else ""], "SmallMuted")


## Whether the fight shows its Duo round's result: your partner's duel in
## two duels, a relay's last.
func _team_shown(f: Dictionary) -> bool:
	return f.has("team") and (f.get("partner_duel", false) or f.get("relay_last", false))


## A Duo round's two duels and how the round went: "Your duel: won · your
## partner's: lost · 1–1, 60 blood left to 40." (Duo) A relay's: "You beat
## the Zulu, lost to the Knight; your partner beat the Knight · 1 left
## standing (34 blood)."
func _team_line(f: Dictionary) -> String:
	var t: Dictionary = f["team"]
	if f.get("relay") is Dictionary:
		return relay_line(f["relay"]["seq"], t)
	var word := {"win": "won", "loss": "lost", "draw": "drawn"}
	var mine: Dictionary = f.get("mine", {})
	var score := "%s–%s" % [_half(t["score"][0]), _half(t["score"][1])]
	var how := score
	if float(t["score"][0]) == float(t["score"][1]):
		how += ", %d blood left to %d" % [int(t["blood"][0]), int(t["blood"][1])]
	return "Your duel: %s · your partner's: %s · %s." % [word.get(mine.get("outcome", ""), "?"), word.get(f["outcome"], "?"), how]


static func relay_line(seq: Array, t: Dictionary) -> String:
	var verbs := {"win": "beat", "loss": "lost to", "draw": "drew with"}
	var parts: Array = []
	var last_who := ""
	for e in seq:
		var who: String = "you" if e["who"] == "you" else "your partner"
		var bit: String = "%s %s" % [verbs.get(e["outcome"], "met"), e["name"] if e.get("name") is String else "the " + GameData.warrior(e["foe"])["name"]]
		parts.append(bit if who == last_who else "%s %s" % [who, bit])
		last_who = who
	var line: String = ", ".join(parts)
	line = line.substr(0, 1).to_upper() + line.substr(1)
	var left := int(t["score"][0]) if t["outcome"] != "loss" else int(t["score"][1])
	var side := "of yours" if t["outcome"] == "win" else ("of theirs" if t["outcome"] == "loss" else "")
	if t["outcome"] == "draw":
		return "%s · no one left standing." % line
	return "%s · %d %s left standing (%d blood)." % [line, left, side, int(t["blood"][0] if t["outcome"] == "win" else t["blood"][1])]


static func _half(x) -> String:
	var v := float(x)
	return str(int(v)) if v == floorf(v) else "%d½" % int(v)


## The champion of the fight's round, whose relic the round's result
## decides: yours in a solo round; in a Duo round, said on the partner's
## duel, after the team's result is known.
func _champion_of(f: Dictionary) -> Variant:
	if f.has("duo_next"):
		return null
	if f.get("relay") is Dictionary:
		return f["relay"].get("champion")
	if f.get("partner_duel", false):
		return f.get("mine", {}).get("champion")
	return f["opponent"].get("champion")


## A loss the crowd spared (the munus): no life lost. Not in a champion's
## round, where a loss costs none anyway.
func _spared_line(f: Dictionary) -> String:
	if _replay or f.get("outcome") != "loss" or _result.get("method") != "missio" or f["opponent"].get("champion") is Dictionary:
		return ""
	return "Missio: the crowd spared you. No life lost."


## Against your own best crowned run, come back as a ghost: how it went.
func _self_line(f: Dictionary) -> String:
	if _replay or not f["opponent"].get("ghost", {}).get("self", false):
		return ""
	return {"win": "You beat your best run.", "loss": "Your best run still has the edge."}.get(f["outcome"], "Even with your best run.")


## After a loss or a draw in a run: "What would have won?" (WhatIf). A
## button, as it takes a few seconds; then its answer, kept in the fight so
## it stays when the screen is rebuilt.
func _what_if(parent: VBoxContainer, f: Dictionary, font_size: int) -> void:
	if _replay or f.get("outcome") == "win" or not (f.get("whatif") is Dictionary):
		return
	var sec := Ui.vbox(parent, 2)
	sec.set_meta("font", font_size)
	_what_if_secs.append(sec)
	_fill_what_if(sec, f, font_size)


## Every place the answer shows (the result card, the phone's details).
var _what_if_secs: Array = []


func _fill_what_if(sec: VBoxContainer, f: Dictionary, font_size: int) -> void:
	for c in sec.get_children():
		c.queue_free()
	if f.has("whatif_result"):
		for line in WhatIf.lines(f["whatif_result"]):
			Ui.rich(sec, line, font_size)
		return
	if f.get("whatif_busy", false):
		Ui.label(sec, "Rematching…", "SmallMuted").set_meta("progress", true)
		return
	var row := Ui.hbox(sec, 8)
	var btn := Ui.button(row, "What would have won?", func(): _run_what_if(sec, f, font_size))
	btn.tooltip_text = "Plays this fight %d more times as you fought it, then with one change at a time: each other tactic, and the gear your market offers that suits you best. Shows the changes that win clearly more often." % WhatIf.FIGHTS
	pulse_targets["tip:whatif"] = btn


func _run_what_if(sec: VBoxContainer, f: Dictionary, font_size: int) -> void:
	f["whatif_busy"] = true
	# Asking stops the countdown to the shop: you're reading.
	_auto_at = 0.0
	for b in _conts:
		if is_instance_valid(b):
			b.text = b.get_meta("text")
	for s in _what_if_secs:
		if is_instance_valid(s):
			_fill_what_if(s, f, int(s.get_meta("font")))
	var w: Dictionary = f["whatif"]
	var show := func(done: int, total: int):
		for s in _what_if_secs:
			if is_instance_valid(s):
				for c in s.get_children():
					if c.has_meta("progress"):
						c.text = "Rematch %d of %d" % [done, total]
	var r: Dictionary = await WhatIf.play(main, w["build"], f["opponent"], w.get("rules", {"arena": w["arena"]}), w["seed"],
		{"market": w["market"], "mutator": w["mutator"]}, show)
	f["whatif_result"] = r
	f.erase("whatif_busy")
	for s in _what_if_secs:
		if is_instance_valid(s):
			_fill_what_if(s, f, int(s.get_meta("font")))
			_reveal(s)


## Scrolls whatever holds c to show it, once its new lines are laid out.
func _reveal(c: Control) -> void:
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(c):
		return
	var sc: Node = c.get_parent()
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		sc.ensure_control_visible(c)


## What decided the fight (FightInsight), as a rich line, or null.
func _insight_line(font_size: int) -> RichTextLabel:
	var ins := FightInsight.for_player(_result)
	if ins.is_empty():
		return null
	var col := Ui.hex("win" if _result["winner"] == "a" else "loss")
	var text: String = Ui.esc(ins["text"])
	# After a loss in a run: the shop marks offers that would have helped.
	if not _replay and not main.fight.get("partner_duel", false) and not main.coach.is_empty() and main.run != null and main.run["status"] == "shopping" 			and main.coach.get("seed") == main.run["seed"]:
		text += " " + Ui.muted("The market marks offers that help with ★.")
	var r := Ui.rich(self, "[color=%s][b]%s[/b][/color] %s" % [col, ins["label"], text], font_size)
	remove_child(r)
	return r


## Phone: the whole log, or the result and the breakdown, full screen.
func open_details() -> void:
	if _sheet == null:
		var sheet := PanelContainer.new()
		sheet.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("bg"), Color.TRANSPARENT, 0, 0, 0, 0))
		sheet.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(sheet)
		Ui.fill(sheet)
		_sheet = sheet
	_sheet.visible = true
	_sheet_at = RunClock.now()
	_fill_sheet()


## Closes the full-screen log; true if it was open (Back closes it first).
func close_overlay() -> bool:
	if _sheet == null or not _sheet.visible:
		return false
	_sheet.visible = false
	if _auto_at > 0.0:
		_auto_at += RunClock.now() - _sheet_at
	return true


func _fill_sheet() -> void:
	for c in _sheet.get_children():
		_sheet.remove_child(c)
		c.queue_free()
	var page := Ui.vbox(Ui.margin(_sheet, main.pad()), 8)
	var head := Ui.hbox(page, 10)
	Ui.segmented(head, [["Fight log", "log", ""], ["Breakdown", "stats", ""]], _sheet_tab, func(v):
		_sheet_tab = str(v)
		_fill_sheet())
	Ui.spacer(head)
	var close := Ui.button(head, "Close", func(): close_overlay(), "SmallButton")
	close.custom_minimum_size = Vector2(84, 46)
	var body := Ui.scroll(page, 10)
	body.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _sheet_tab == "log":
		var bb := ""
		for i in _lines.size():
			bb += _line_bb(i)
		var full := Ui.rich(Ui.card(body), bb.strip_edges(false, true), 14)
		full.tab_stops = PackedFloat32Array([30.0])
		full.add_theme_constant_override("line_separation", 3)
		return
	var b := Report.breakdown(_result)
	var top := Ui.card(body, "Card", 2)
	Ui.label(top, b["headline"], "H3")
	if b["decisive"] != null:
		Ui.label(top, "Decisive blow: %s" % b["decisive"], "Small")
	var why := _insight_line(13)
	if why != null:
		top.add_child(why)
	Ui.label(top, "Ticks at each range: %s" % b["range"], "SmallMuted")
	# How it swung: both sides' blood over the fight, and where it turned.
	var sw = b["swing"]
	var chart_card := Ui.card(body, "Card", 4)
	var legend := Ui.rich(chart_card, "[b]Blood over the fight[/b]   [color=%s]%s[/color]  ·  [color=%s]%s[/color]" % [Ui.hex("side_a"),
		Ui.esc(_result["names"]["a"]), Ui.hex("side_b"), Ui.esc(_result["names"]["b"])], 13)
	legend.fit_content = true
	chart_card.add_child(BloodChart.make(_result, sw["t"] if sw != null else null, 110.0 if main.compact else 140.0))
	if sw != null:
		Ui.label(chart_card, "%s took the lead for good at tick %d: %s" % [_result["names"][_result["winner"]], int(sw["t"]), sw["blow"]], "Small")
		if sw["comeback"] != null:
			Ui.label(chart_card, sw["comeback"], "SmallMuted")
	var row := Ui.hbox(body, 10)
	for fi in b["fighters"]:
		var col := Ui.expand(Ui.vbox(row, 0))
		_fighter_card(col, fi)


func _fighter_card(parent: Node, f: Dictionary) -> void:
	var card := Ui.card(parent)
	var n := Ui.label(card, f["name"], "H3")
	n.add_theme_color_override("font_color", Ui.c("side_a" if f["side"] == "a" else "side_b"))
	Ui.label(card, "%d blood left · wounds: %s" % [f["blood"], f["wounds"]], "Small")
	Ui.label(card, "%d attacks, %d hits (%d%%), %d damage dealt" % [f["attacks"], f["hits"], f["hitPct"], f["damage"]], "Small")
	Ui.label(card, "Blows turned by armor %d · gaps found %d · shield blocks %d%s" % [f["turned"], f["gaps"], f["blocks"],
		(" · misfires %d" % f["misfires"]) if f["misfires"] else ""], "SmallMuted")
	var syn: Array = _result["synergies"][f["side"]].map(func(id): return Ui.synergy_name(id))
	if not syn.is_empty():
		Ui.label(card, "Synergies: " + ", ".join(syn), "SmallMuted")
	for w in f["weapons"]:
		Ui.label(card, "• " + w, "Small")


## Controller (Pad): X pauses, LB and RB slow down and speed up.
func on_pad(b: int) -> bool:
	match b:
		JOY_BUTTON_X:
			return on_key(KEY_SPACE)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var speeds := [1, 2, 4]
			var i := clampi(speeds.find(main.fight_speed) + (-1 if b == JOY_BUTTON_LEFT_SHOULDER else 1), 0, 2)
			return on_key([KEY_1, KEY_2, KEY_4][i])
	return false


func on_key(k: Key) -> bool:
	match k:
		KEY_SPACE:
			if _vs != null:
				_end_vs()
			else:
				toggle_pause()
		KEY_1:
			_set_speed(1)
			rebuild_controls()
		KEY_2:
			_set_speed(2)
			rebuild_controls()
		KEY_4:
			_set_speed(4)
			rebuild_controls()
		KEY_P:
			if _cry_box != null and _cry_box.visible:
				_cry("press")
		KEY_F:
			if _cry_box != null and _cry_box.visible:
				_cry("fallback")
		KEY_ENTER, KEY_KP_ENTER:
			if _done:
				main.after_fight()
			else:
				finish()
		_:
			return false
	return true


## Re-syncs the speed buttons after a keyboard change.
func rebuild_controls() -> void:
	if _speed_btn != null:
		_speed_btn.text = "%d×" % main.fight_speed
	for c in _controls.get_children():
		if c is HBoxContainer:
			for b in c.get_children():
				b.set_pressed_no_signal(b.text == "%d×" % main.fight_speed)
