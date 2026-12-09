class_name UiSmoke
extends RefCounted
## Headless smoke test of the UI: builds every screen and plays a whole run
## through Main's actions (the ones the buttons call), then runs the Lab in
## both modes. Checks that screens build, the run reaches its end, and saves
## round-trip. On Godot 4.5+ it also counts engine and script errors raised
## meanwhile, since Godot only prints those and carries on.
##
## Uses its own save file, never the player's.

const SAVE := "user://ui_smoke_test.json"
const DRAFT := "user://ui_smoke_draft.json"
const PROFILE := "user://ui_smoke_profile.json"
const TIPS := "user://ui_smoke_tips.json"
const SETTINGS := "user://ui_smoke_settings.json"
const SCENARIO := "user://ui_smoke_scenario.json"
const STAND := "user://ui_smoke_stand.json"
const RECORDS := "user://ui_smoke_records.json"
const PLANS := "user://ui_smoke_plans.json"
const ONLINE := "user://ui_smoke_online.json"
const LOGGER_SOURCE := """extends Logger
var errors: Array = []
func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array) -> void:
	errors.append("%s:%d %s %s" % [file, line, code, rationale])
func _log_message(message: String, error: bool) -> void:
	if error and message.begins_with("SCRIPT ERROR"):
		errors.append(message.strip_edges())
"""


## Returns "" on success, else the first problem. `summary` gets a short report.
static func run(tree: SceneTree, summary: Array) -> String:
	var logger = _make_logger()
	var err := _run(tree, summary)
	if logger != null:
		OS.remove_logger(logger)
		if err == "" and not logger.errors.is_empty():
			err = "%d error(s) logged, first: %s" % [logger.errors.size(), logger.errors[0]]
	elif err == "":
		summary.append("error capture needs Godot 4.5+")
	for f in [SAVE, DRAFT, PROFILE, TIPS, RECORDS, ONLINE, SETTINGS, SCENARIO, PLANS, STAND]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	return err


static func _make_logger():
	if not ClassDB.class_exists("Logger"):
		return null
	var script := GDScript.new()
	script.source_code = LOGGER_SOURCE
	if script.reload() != OK:
		return null
	var logger = script.new()
	OS.add_logger(logger)
	return logger


static func _expect(cond: bool, what: String) -> String:
	return "" if cond else what


## A twist chosen in the draft: the run starts under it, the shop and top
## bar build with it, and an offline run leaves the twist as it was found.
## What a lost fight's finding wants, matched against shop items
## (FightInsight.answers).
static func _check_coach() -> String:
	var build := {"warriorId": "roman", "loadout": {"main": {"id": "gladius", "q": 1}}, "perks": []}
	var greaves: Dictionary = GameData.items_for_culture("roman").filter(func(i): return i["slot"] == "legs")[0]
	if not FightInsight.answers({"type": "slot", "slot": "legs", "kind": "armor"}, greaves, build):
		return "leg armor doesn't answer bare legs"
	if FightInsight.answers({"type": "slot", "slot": "head", "kind": "armor"}, greaves, build):
		return "leg armor answers a bare head"
	if not FightInsight.answers({"type": "band", "band": 1, "min": 0.8}, GameData.item("hasta"), build):
		return "the hasta doesn't answer a fight lost at polearm range"
	if FightInsight.answers({"type": "band", "band": 1, "min": 0.8}, GameData.item("pugio"), build):
		return "a dagger answers a fight lost at polearm range"
	if FightInsight.answers({"type": "beats", "material": "mail"}, GameData.item("gladius"), build):
		return "the weapon you carry answers its own failure against mail"
	if FightInsight.answers({}, greaves, build):
		return "an empty want matched"
	return ""


## Run contracts (Contracts): each check met, broken, and a goal that
## forbids something counted only until the wins.
## The fight screen's status icons (FightStatus), over a spread of fights:
## every kind turns up, bleeding is never negative, nobody dead has any, and
## out of shots only follows a last shot.
static func _check_status() -> String:
	var kinds := {}
	for pair in [["apache", "knight"], ["mongol", "viking"], ["zulu", "samurai"], ["gladiator", "aztec"], ["comanche", "celt"], ["maori", "persian"]]:
		for s in 6:
			var r := Combat.simulate_fight(FightStage.iconic_build(pair[0]), FightStage.iconic_build(pair[1]), "ui-smoke:status:%s:%d" % [pair[0], s])
			var st := FightStatus.all(r)
			var shot_at := {}
			for e in r["events"]:
				if e["type"] == "attack" and e.get("lastShot", false) and not shot_at.has(e["who"]):
					shot_at[e["who"]] = int(e["t"])
			for e in r["events"]:
				if e["type"] != "tick":
					continue
				for side in ["a", "b"]:
					var list: Array = st[int(e["t"])][side]
					if e[side].get("dead", false) and not list.is_empty():
						return "status: a dead fighter has status icons"
					for it in list:
						kinds[it["kind"]] = true
						if it["kind"] == "bleed" and int(it["n"]) <= 0:
							return "status: bleeding of %d" % int(it["n"])
						if it["kind"] == "shots" and int(e["t"]) < int(shot_at.get(side, 1 << 30)):
							return "status: out of shots before the last shot"
	for k in ["bleed", "reel", "arm", "leg", "shots", "winded"]:
		if not kinds.has(k):
			return "status: no fight showed %s" % k
	return ""


## Undo (Run.undo_buy through Main): a purchase taken back puts the gold,
## the shop and the stats' count back; a reroll settles the next one.
static func _check_undo(main: Main) -> String:
	var r: Dictionary = main.run
	r["gold"] = int(r["gold"]) + 20
	var gold := int(r["gold"])
	var shop: Array = r["shop"].duplicate()
	var i := -1
	for k in shop.size():
		var p = Run.preview_buy(r, k)
		if p != null and p["cost"] <= gold and p["action"] != "perks-full":
			i = k
			break
	if i < 0:
		return "undo: nothing to buy"
	var id: String = shop[i]
	var count := int(main.stats["items"].get(id, 0))
	main.buy(i)
	if Run.last_buy(main.run) == null:
		return "undo: a purchase left nothing to undo"
	main.undo_buy()
	r = main.run
	if int(r["gold"]) != gold or r["shop"] != shop or int(main.stats["items"].get(id, 0)) != count:
		return "undo: the gold, the shop or the stats didn't come back"
	main.buy(i)
	main.reroll()
	if Run.last_buy(main.run) != null:
		return "undo: a reroll didn't settle the purchase"
	return ""


## Tactics presets: an empty slot saves, a full one applies by the logged
## actions (only what differs), Plan B included, and they read back.
static func _check_presets(main: Main) -> String:
	var r: Dictionary = main.run
	var wid: String = r["warriorId"]
	if main.presets_for(wid).any(func(p): return p != null):
		return "presets: a new warrior already has presets"
	if main.compact:
		main.set_shop_pane("tactics")
	else:
		main.refresh()
	if not (main.screen.pulse_targets.get("tip:presets") is Container):
		return "presets: no presets row in the shop's tactics"
	main.save_preset(0)
	var first := TacticPresets.of(main.run)
	main.set_tactic("range", "press")
	main.set_tactic("target", "legs")
	main.set_switch("when", "hurt")
	main.set_switch("tempo", "patient")
	main.save_preset(2)
	var third := TacticPresets.of(main.run)
	if TacticPresets.same(first, third):
		return "presets: the two setups came out the same"
	var logged: int = main.run["log"].size()
	main.apply_preset(0)
	if not TacticPresets.same(TacticPresets.of(main.run), first):
		return "presets: applying preset 1 didn't set its tactics: %s" % TacticPresets.of(main.run)
	# range, target, and Plan B off: three logged actions, nothing else.
	var ops: Array = main.run["log"].slice(logged).map(func(o): return o[0])
	if ops != ["setTactic", "setTactic", "setSwitch"]:
		return "presets: applying logged %s" % [ops]
	main.apply_preset(2)
	if not TacticPresets.same(TacticPresets.of(main.run), third):
		return "presets: applying preset 3 didn't bring Plan B back"
	main._plans = null
	var back := main.presets_for(wid)
	if not TacticPresets.same(back[0], first) or back[1] != null or not TacticPresets.same(back[2], third):
		return "presets: didn't read back as saved: %s" % [back]
	main.apply_preset(1)
	if not TacticPresets.same(TacticPresets.of(main.run), third):
		return "presets: an empty slot changed the tactics"
	main.apply_preset(0)
	if main.compact:
		main.set_shop_pane("market")
	return ""


## Your best run come back as a ghost (the server's selfGhost): named as
## the server names it, said so in the shop, and the result says how it went.
static func _check_self_ghost(main: Main) -> String:
	var keep: Dictionary = main.run.duplicate(true)
	var r: Dictionary = main.run
	var code := Replay.encode_build({"build": FightStage.iconic_build("knight"), "name": "Me", "round": int(r["round"])})
	if not r.has("ghosts"):
		r["ghosts"] = {}
	r["ghosts"][str(int(r["round"]))] = {"id": "x:1", "name": "Your Knight of 5 December", "code": code, "self": true}
	main.refresh()
	var err := ""
	if Main.opponent_name(main.scout()) != "Your Knight of 5 December":
		err = "self ghost: named %s" % Main.opponent_name(main.scout())
	elif not main.screen._fight_tip().contains("your best crowned run") or main.screen._fight_label() != "Fight your Knight of 5 December  →":
		err = "self ghost: the shop doesn't say it's your best run: %s / %s" % [main.screen._fight_tip(), main.screen._fight_label()]
	else:
		main.start_fight()
		main.screen.finish()
		var line: String = main.screen._self_line(main.fight)
		if line == "" or not main.fight["opponent"]["ghost"].get("self", false):
			err = "self ghost: the result doesn't say how it went against your best run"
		main.after_fight()
	main.run = keep
	main.save_run()
	main.show_screen("shop")
	return err


## The battle cry, and fights recorded when they're over on screen: a cry
## mid-fight plays the fight on from there (the same before it), is logged,
## and is spent; one a fight; the round is recorded at the end; a fight left
## by quitting is recorded as it stood on the next start.
static func _check_cry(main: Main) -> String:
	var fs = main.screen
	if fs._ticks.size() < 5:
		return "cry: the test fight is too short (%d ticks)" % fs._ticks.size()
	fs._end_vs()
	for i in 3:
		fs._on_tick()
	var before: Dictionary = main.fight["result"]
	if not main.can_cry() or fs._cry_box == null or not fs._cry_box.visible:
		return "cry: no battle cry to call mid-fight"
	# Looking ahead on the timeline, then back: no cry.
	var ahead := mini(5, fs._ticks.size() - 1)
	if ahead > 3:
		fs._start_from(ahead)
		fs._k = 3
		fs._update_cry()
		if fs._cry_box.visible:
			return "cry: a cry after looking ahead"
	main.fight["seen"] = 3
	fs._update_cry()
	fs._cry("press")
	var after: Dictionary = main.fight["result"]
	var pre := func(r: Dictionary) -> String: return JSON.stringify(r["events"].filter(func(e): return int(e["t"]) < 4))
	var logged: Array = main.run.get("log", [["battleCry"]])
	if not (main.run.get("cry") is Dictionary) or int(main.run["cry"]["t"]) != 4 or logged[-1][0] != "battleCry":
		return "cry: not set and logged for tick 4: %s" % [main.run.get("cry")]
	if pre.call(after) != pre.call(before) or not after["events"].any(func(e): return e["type"] == "cry" and int(e["t"]) == 4):
		return "cry: the fight changed before the cry, or has none"
	if main.can_cry() or main.battle_cry(6, "fallback"):
		return "cry: a second cry in one fight"
	if main.screen_name != "fight" or int(main.run["round"]) != 1:
		return "cry: the fight didn't play on unrecorded"
	main.screen.finish()
	var last: Dictionary = main.run["history"][-1]
	var code := Replay.decode_fight(last["code"])
	if int(main.run["round"]) != 2 or main.run.has("fighting") or main.run.has("cry") or not code["ok"] or not (code["fight"]["a"].get("cry") is Dictionary):
		return "cry: the fight wasn't recorded with its cry at the end"
	if main.fight.get("recruit") == null or main.fight.get("earned") == null:
		return "cry: the result card's news missing after the fight"
	main.after_fight()
	# Quit mid-fight: recorded as it stood on the next start.
	main.start_fight()
	main.fight = null
	main._settle_left_fight()
	if int(main.run["round"]) != 3 or main.run.has("fighting"):
		return "cry: a fight left by quitting wasn't recorded"
	main.show_screen("shop")
	return ""


## The versus card gives a fact about the opponent (Chronicle.fact), and
## so does the top of the log.
static func _check_vs_fact(main: Main) -> String:
	var fs = main.screen
	if fs._vs == null:
		return "chronicle: no versus card at the fight's start"
	var want: String = fs._fact()
	var opp: String = fs._result["builds"]["b"]["warriorId"]
	if want == "" or not GameData.chronicle(opp)["facts"].has(want) or want != Chronicle.fact(opp, str(fs._result["seed"])):
		return "chronicle: no fact about the %s for the versus card" % opp
	var shown := [false]
	var look := func(n: Node, rec: Callable) -> void:
		if n is RichTextLabel and n.text.contains("DID YOU KNOW?") and n.text.contains(Ui.esc(want)):
			shown[0] = true
		for c in n.get_children():
			rec.call(c, rec)
	look.call(fs._vs, look)
	if not shown[0] or not fs._log.get_parsed_text().contains(want):
		return "chronicle: the fact isn't on the versus card and the log"
	return ""


## The chronicle: the first chapter open to all, the rest by mastery; the
## dialog shows the open ones and names the others; a mastery level that
## opens one says so.
static func _check_chronicle(main: Main) -> String:
	var id := "mamluk"
	var keep = main.records.get(id)
	main.records.erase(id)
	if Chronicle.open_count(main.records, id) != 1 or Chronicle.chapters().size() != 4:
		return "chronicle: %d chapters open at mastery 0" % Chronicle.open_count(main.records, id)
	var locked_of := func(d: AcceptDialog) -> int:
		var n := [0]
		var walk := func(x: Node, rec: Callable) -> void:
			if x is Label and x.text.begins_with("Opens at mastery"):
				n[0] += 1
			for c in x.get_children():
				rec.call(c, rec)
		walk.call(d, walk)
		return n[0]
	var d := Chronicle.show(main, id)
	var locked: int = locked_of.call(d)
	d.free()
	if locked != 3:
		return "chronicle: %d chapters locked at mastery 0, not 3" % locked
	# Mastery 3: 30 XP, from fights won.
	main.records[id] = {"runs": 3, "best": 10, "crowns": 0, "fights": 40, "won": 30, "rounds": 30, "tracked": 1}
	if Chronicle.open_count(main.records, id) != 4:
		return "chronicle: %d chapters open at mastery 3" % Chronicle.open_count(main.records, id)
	d = Chronicle.show(main, id)
	locked = locked_of.call(d)
	d.free()
	if locked != 0:
		return "chronicle: %d chapters still locked at mastery 3" % locked
	if Chronicle.chapter_at(1).get("id") != "fought" or not Chronicle.chapter_at(0).is_empty():
		return "chronicle: mastery 1 doesn't open How they fought"
	if Chronicle.champion_of(id).get("name") != "Baybars":
		return "chronicle: the Mamluk's champion isn't Baybars"
	main.records.erase(id)
	if keep != null:
		main.records[id] = keep
	return ""


## Real rivalries (Rivalry): the warriors' lists, what a win would make of
## it, the chronicle's Met in battle (and none for a warrior without); a
## fight between warriors who met in history tells the battle on the versus
## card and in the log, and says after the fight whether history repeated;
## a win earns History repeats or Rewrite history.
static func _check_rivalry(main: Main) -> String:
	var ml := Rivalry.of_warrior("mamluk")
	if ml.size() != 3 or ml.filter(func(x): return x["won"]).size() != 2:
		return "rivalry: the Mamluk's rivals: %s" % str(ml)
	var ain := GameData.rivalry("mongol", "mamluk")
	if Rivalry.stake(ain, "mamluk") != "Win, and history repeats." or Rivalry.stake(ain, "mongol") != "Win, and rewrite history.":
		return "rivalry: the stakes are wrong"
	if Rivalry.verdict(ain, "mongol") != "History rewritten (Ain Jalut, 1260): the Mongol wins this time." or Rivalry.verdict(ain, "") != "":
		return "rivalry: the verdict is wrong: %s" % Rivalry.verdict(ain, "mongol")
	var count := func(d: Node) -> Array:
		var n := [0, 0]
		var walk := func(x: Node, rec: Callable) -> void:
			if x is Label and x.text == "Met in battle":
				n[0] += 1
			if x is Label and x.text.begins_with("vs "):
				n[1] += 1
			for c in x.get_children():
				rec.call(c, rec)
		walk.call(d, walk)
		return n
	var d := Chronicle.show(main, "mamluk")
	var got: Array = count.call(d)
	d.free()
	if got != [1, 3]:
		return "rivalry: the Mamluk's chronicle lists %s" % str(got)
	d = Chronicle.show(main, "zulu")
	got = count.call(d)
	d.free()
	if got != [0, 0]:
		return "rivalry: the Zulu's chronicle lists rivals: %s" % str(got)
	# A Knight run whose first fight is with a rival.
	main.clear_run()
	var found := ""
	for i in 60:
		main.new_run("knight", "ui-smoke:rival:%d" % i)
		var opp: String = main.scout()["warriorId"]
		if not GameData.rivalry("knight", opp).is_empty():
			found = opp
			break
		main.clear_run()
	if found == "":
		return "rivalry: no Knight run met a rival in its first fight"
	main.start_fight()
	var fs = main.screen
	var r := GameData.rivalry("knight", found)
	var n: Dictionary = fs._note()
	if n.get("text") != r["text"] or n.get("stake") != Rivalry.stake(r, "knight"):
		return "rivalry: the Knight v %s card says %s" % [found, str(n)]
	var shown := [false]
	var look := func(x: Node, rec: Callable) -> void:
		if x is RichTextLabel and x.text.contains("HISTORY · " + r["battle"]) and x.text.contains(r["text"]) and x.text.contains(n["stake"]):
			shown[0] = true
		for c in x.get_children():
			rec.call(c, rec)
	look.call(fs._vs, look)
	if not shown[0] or not fs._log.get_parsed_text().contains("History: %s. %s" % [r["battle"], r["text"]]):
		return "rivalry: the battle isn't on the versus card and in the log"
	fs.finish()
	var side = fs._result.get("winner")
	var verdict := Rivalry.verdict(r, str(fs._result["builds"][side]["warriorId"]) if side is String else "")
	var said := [false]
	var find := func(x: Node, rec: Callable) -> void:
		if (x is Label and x.text == verdict) or (x is RichTextLabel and x.get_parsed_text() == verdict):
			said[0] = true
		for c in x.get_children():
			rec.call(c, rec)
	find.call(fs, find)
	if verdict != "" and not said[0]:
		return "rivalry: the result doesn't say \"%s\"" % verdict
	if main.fight["outcome"] == "win":
		var want := "history-repeats" if r["won"] == "knight" else "rewrite-history"
		if not Achievements.is_earned(main.profile, want):
			return "rivalry: a Knight win over the %s didn't earn %s" % [found, want]
	main.after_fight()
	main.clear_run()
	return ""


## Duel customs (src/data/customs.js): a run under the Trial by combat or
## First blood twist fights by its custom, and the fight screen says so: a
## chip with the rule, the custom on the versus card, and the loser out
## alive (on the bars, in the log, on the stage) when the custom ended it.
static func _check_customs(main: Main) -> String:
	for mut in ["trial", "first-blood"]:
		var custom: String = GameData.mutators()[mut]["effect"]["custom"]
		var cause: String = "yielded" if custom == "trial" else "first blood"
		var upper: String = str(GameData.customs()[custom]["name"]).to_upper()
		var found := false
		for i in 12:
			main.clear_run()
			main.run = Run.create_run("viking", "ui-smoke:custom:%s:%d" % [mut, i], null, 0, mut, null)
			main.run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(1))
			main.show_screen("shop")
			main.start_fight()
			var result: Dictionary = main.fight["result"]
			if result.get("custom") != custom:
				return "customs: a %s run's fight isn't fought by %s: %s" % [mut, custom, str(result.get("custom"))]
			if result["method"] != cause:
				continue
			found = true
			var fs = main.screen
			var seen := [0, false]
			var look := func(x: Node, rec: Callable) -> void:
				if x is Label and x.text.contains(upper):
					seen[0] += 1
				if x is Control and x.tooltip_text == fs.custom_rule(custom):
					seen[1] = true
				for c in x.get_children():
					rec.call(c, rec)
			look.call(fs, look)
			if seen[0] < 2 or not seen[1]:
				return "customs: %s isn't on the fight's header and versus card (%s)" % [upper, str(seen)]
			# The run's first fight: the custom's history and rule on the
			# card (the Viking has no rivals to take its place).
			var note: Dictionary = fs._note()
			if note.get("head") != upper or note.get("text") != fs.custom_history(custom) or note.get("stake") != fs.custom_rule(custom, false) or note.get("text", "") == "":
				return "customs: the first fight's card says %s" % str(note)
			fs.finish()
			var loser: String = "b" if result["winner"] == "a" else "a"
			var bars: String = fs._hud[loser]["stance"].text
			var body = fs._stage_view._bodies[loser]
			var said: String = Report.format_event({"t": 0, "type": "death", "who": loser, "cause": cause}, result["names"])
			if bars != fs.OUT_LABELS[cause] or body.out != cause or body.fall > 0.5:
				return "customs: the %s side went out by %s, but the bars say %s and the stage %s, fall %.2f" % [loser, cause, bars, body.out, body.fall]
			if not fs._log.get_parsed_text().contains(said):
				return "customs: the log doesn't say \"%s\"" % said
			main.after_fight()
			break
		if not found:
			return "customs: no %s run's first fight ended by %s" % [mut, cause]
	# The holmgang has no ending of its own: shields split, counted on the
	# bars and the stage, and its rule and history are on the cards.
	var holm_upper: String = str(GameData.customs()["holmgang"]["name"]).to_upper()
	var split_seen := false
	for i in 12:
		main.clear_run()
		main.run = Run.create_run("viking", "ui-smoke:custom:holmgang:%d" % i, null, 0, "holmgang", null)
		main.run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(1))
		main.show_screen("shop")
		main.start_fight()
		var result: Dictionary = main.fight["result"]
		if result.get("custom") != "holmgang":
			return "holmgang: a holmgang run's fight isn't fought by it: %s" % str(result.get("custom"))
		var splits: Array = result["events"].filter(func(e): return e.get("split", false))
		if splits.is_empty():
			continue
		split_seen = true
		var fs = main.screen
		var seen := [0, false]
		var look := func(x: Node, rec: Callable) -> void:
			if x is Label and x.text.contains(holm_upper):
				seen[0] += 1
			if x is Control and x.tooltip_text == fs.custom_rule("holmgang"):
				seen[1] = true
			for c in x.get_children():
				rec.call(c, rec)
		look.call(fs, look)
		if seen[0] < 2 or not seen[1]:
			return "holmgang: it isn't on the fight's header and versus card (%s)" % str(seen)
		var note: Dictionary = fs._note()
		if note.get("head") != holm_upper or note.get("text", "") == "" or note.get("stake") != fs.custom_rule("holmgang", false):
			return "holmgang: the first fight's card says %s" % str(note)
		fs.finish()
		var last: Dictionary = splits.back()
		var def_side: String = "b" if last["who"] == "a" else "a"
		var body = fs._stage_view._bodies[def_side]
		if body.shields != int(last["shieldsLeft"]):
			return "holmgang: %s has %d shields left, but the stage draws %d" % [def_side, int(last["shieldsLeft"]), body.shields]
		var ticks: Array = result["events"].filter(func(e): return e["type"] == "tick")
		if not ticks.back()[def_side].get("dead", false):
			var icons: Array = fs._hud[def_side]["icons"].items.filter(func(it): return it["kind"] == "shields")
			if icons.size() != 1 or int(icons[0]["n"]) != int(last["shieldsLeft"]):
				return "holmgang: the bars show shields %s, not %d" % [str(icons), int(last["shieldsLeft"])]
		var said: String = Report.format_event(last, result["names"])
		if not said.contains("splits") or not fs._log.get_parsed_text().contains(said):
			return "holmgang: the log doesn't say \"%s\"" % said
		main.after_fight()
		break
	if not split_seen:
		return "holmgang: no Viking holmgang run's first fight split a shield"
	# The munus: the crowd's favor on the bars, and a loss the crowd spares
	# keeps its life, as the result card says.
	var mun_upper: String = str(GameData.customs()["munus"]["name"]).to_upper()
	var spared_seen := false
	for i in 40:
		main.clear_run()
		main.run = Run.create_run("gladiator", "ui-smoke:custom:munus:%d" % i, null, 0, "munus", null)
		main.run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(1))
		main.show_screen("shop")
		var lives := int(main.run["lives"])
		main.start_fight()
		var result: Dictionary = main.fight["result"]
		if result.get("custom") != "munus":
			return "munus: a munus run's fight isn't fought by it: %s" % str(result.get("custom"))
		if result["method"] != "missio" or result["winner"] != "b":
			continue
		spared_seen = true
		var fs = main.screen
		var seen := [0, false]
		var look := func(x: Node, rec: Callable) -> void:
			if x is Label and x.text.contains(mun_upper):
				seen[0] += 1
			if x is Control and x.tooltip_text == fs.custom_rule("munus"):
				seen[1] = true
			for c in x.get_children():
				rec.call(c, rec)
		look.call(fs, look)
		if seen[0] < 2 or not seen[1]:
			return "munus: it isn't on the fight's header and versus card (%s)" % str(seen)
		var note: Dictionary = fs._note()
		if note.get("head") != mun_upper or note.get("text", "") == "" or note.get("stake") != fs.custom_rule("munus", false):
			return "munus: the first fight's card says %s" % str(note)
		fs.finish()
		if int(main.run["lives"]) != lives or int(main.run["losses"]) != 1:
			return "munus: spared, the run has %d lives (from %d) and %d losses" % [int(main.run["lives"]), lives, int(main.run["losses"])]
		# Kneeling on the stage, Spared on the bars, the crowd's wreath gold with the favor.
		var body = fs._stage_view._bodies["a"]
		if fs._hud["a"]["stance"].text != fs.OUT_LABELS["missio"] or body.out != "missio" or body.fall > 0.5:
			return "munus: spared, but the bars say %s and the stage %s, fall %.2f" % [fs._hud["a"]["stance"].text, body.out, body.fall]
		var last: Dictionary = result["events"].filter(func(e): return e["type"] == "tick").back()
		var crowd: Array = fs._hud["a"]["icons"].items.filter(func(it): return it["kind"] == "crowd")
		if crowd.size() != 1 or int(crowd[0]["n"]) != int(last["a"]["favor"]) or not crowd[0]["with"]:
			return "munus: the bars show the crowd as %s, not %d" % [str(crowd), int(last["a"]["favor"])]
		var said: String = Report.format_event({"t": 0, "type": "death", "who": "a", "cause": "missio"}, result["names"])
		if not fs._log.get_parsed_text().contains(said):
			return "munus: the log doesn't say \"%s\"" % said
		var line: String = fs._spared_line(main.fight)
		var told := [false]
		var find := func(x: Node, rec: Callable) -> void:
			if x is Label and x.text.contains(line) or x is RichTextLabel and x.get_parsed_text().contains(line):
				told[0] = true
			for c in x.get_children():
				rec.call(c, rec)
		find.call(fs, find)
		if line == "" or not told[0]:
			return "munus: the result card doesn't say the loss was spared (%s)" % line
		main.after_fight()
		break
	if not spared_seen:
		return "munus: no Gladiator munus run's first fight was lost and spared"
	main.clear_run()
	return ""


## Challenge codes are found in what a friend pastes (the server's part
## is in online_e2e.gd).
static func _check_challenge_codes(main: Main) -> String:
	var cases := {"FOD-CH-K7QX2M": "K7QX2M", " k7qx2m ": "K7QX2M", main.challenge_message("K7QX2M"): "K7QX2M",
		"K7QX2": "", "K7QX2MM": "", "FOD-CH-K7QX1M": "", "hello": "", "": ""}
	for t in cases:
		if Main.challenge_id(t) != cases[t]:
			return "challenge code: %s read as %s, not %s" % [t, Main.challenge_id(t), cases[t]]
	return ""


static func _check_codex() -> String:
	var stats := PlayerStats.empty()
	var run := Run.create_run("viking", "ui-smoke:codex")
	var items := Codex.run_items(run)
	if items.is_empty():
		return "codex: a starting kit had no items"
	if Codex.mark_fight(stats, run, "loss").size() != items.size():
		return "codex: a loss didn't mark the kit fought with"
	Codex.mark_fight(stats, run, "win")
	if Codex.level(stats, items[0]) != Codex.WON:
		return "codex: a win didn't mark won with"
	if not Codex.mark_fight(stats, run, "loss").is_empty():
		return "codex: a loss after a win took an item back down"
	var other := PlayerStats.empty()
	other["codex"] = {items[0]: Codex.CROWNED, "no-such-item": 3}
	var m := PlayerStats.merge(stats, other)
	if Codex.level(m, items[0]) != Codex.CROWNED or m["codex"].has("no-such-item") or Codex.level(m, items[1]) != Codex.WON:
		return "codex: merge didn't keep the higher level of each, known items only"
	var records := {}
	if not Codex.settle(records, m).is_empty():
		return "codex: an incomplete codex paid"
	for it in GameData.items_for_culture("viking"):
		m["codex"][it["id"]] = Codex.WON
	if Codex.settle(records, m) != ["viking"] or not Codex.settle(records, m).is_empty():
		return "codex: a complete codex didn't pay once"
	if Mastery.xp(records, "viking") != Codex.XP:
		return "codex: mastery didn't count the codex XP"
	return ""


static func _check_contracts() -> String:
	var by := {}
	for c in GameData.contracts():
		by[c["check"]] = c
	var run := Run.create_run("viking", "ui-smoke:contract")
	var w := func(o, extra := {}):
		var h := {"outcome": o, "style": "melee"}
		h.merge(extra, true)
		return h
	run["history"] = [w.call("win"), w.call("win"), w.call("loss"), w.call("win"), w.call("win"), w.call("win"), w.call("win", {"style": "ranged"})]
	run["wins"] = 6
	if not Contracts.status(by["melee"], run)["done"]:
		return "cold steel: a ranged fight after the 5th win undid it"
	run["history"][1]["style"] = "ranged"
	if not Contracts.status(by["melee"], run)["broken"]:
		return "cold steel: a ranged win before the 5th didn't break it"
	if not Contracts.status(by["losses"], run)["done"]:
		return "iron will: one life lost broke it"
	if not Contracts.status(by["streak"], run)["done"]:
		return "on a roll: 4 in a row didn't meet it"
	var keep: Dictionary = run["history"][4]
	run["history"][4] = w.call("loss")
	if Contracts.status(by["streak"], run)["done"]:
		return "on a roll: 2 in a row met a 4-win streak"
	run["history"][4] = keep
	run["history"][0]["order"] = "scouts"
	if not Contracts.status(by["plain"], run)["broken"]:
		return "plain soldiering: an order didn't break it"
	run["log"] = [["fight", "win"], ["reroll"], ["fight", "win"]]
	if not Contracts.status(by["noReroll"], run)["broken"]:
		return "take what comes: a reroll didn't break it"
	run["status"] = "lost"
	var kit: Dictionary = GameData.warrior("viking")["iconicKit"]
	for slot in kit:
		run["loadout"][slot] = {"id": kit[slot], "q": 1}
	if not Contracts.status(by["iconic"], run)["done"]:
		return "period piece: the whole kit at the end didn't meet it"
	if Contracts.for_run(run).is_empty():
		return "a run drew no contract"
	return ""


## Build plans (BuildPlan): one item a gear slot, the trainings capped,
## progress against a run, and the plan saved and read back.
static func _check_plan(main: Main) -> String:
	var gear: Array = GameData.items_for_culture("roman").filter(func(i): return i["kind"] != "perk" and i["slot"] == "main")
	var perks: Array = GameData.items().values().filter(func(i): return i["kind"] == "perk")
	if gear.size() < 2 or perks.size() <= int(Run.RULES["maxPerks"]):
		return "plan check: not enough items"
	var plan: Array = BuildPlan.added([], gear[0]["id"])["plan"]
	plan = BuildPlan.added(plan, gear[1]["id"])["plan"]
	if plan != [gear[1]["id"]]:
		return "a planned weapon didn't replace the plan's other one in its slot"
	for k in int(Run.RULES["maxPerks"]):
		plan = BuildPlan.added(plan, perks[k]["id"])["plan"]
	if BuildPlan.added(plan, perks[int(Run.RULES["maxPerks"])]["id"])["error"] == "":
		return "a plan took more trainings than a run can"
	var run := Run.create_run("roman", "ui-smoke:plan")
	var p := BuildPlan.progress(run, [run["loadout"]["main"]["id"], gear[1]["id"]] if run["loadout"]["main"]["id"] != gear[1]["id"] else [gear[1]["id"]])
	if p["have"] != [run["loadout"]["main"]["id"]] and run["loadout"]["main"]["id"] != gear[1]["id"]:
		return "plan progress didn't count the weapon held"
	main.clear_plan("roman")
	main.toggle_plan(gear[1]["id"], "roman", false)
	main._plans = null
	if main.plan_for("roman") != [gear[1]["id"]]:
		return "a plan didn't survive saving"
	main.clear_plan("roman")
	return ""


static func _check_twist(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.mutator_pick = ""
	main.start_draft("ui-smoke:twist")
	main.set_mutator("unarmored")
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	var r: Dictionary = main.run
	var bare := ["head", "torso", "arms", "legs"].all(func(s): return r["loadout"][s] == null)
	var ok: bool = r.get("mutator") == "unarmored" and bare and main.screen_name == "shop" and main.screen.get_child_count() > 0
	main.clear_run()
	main.mutator_pick = ""
	main.run = keep
	main.show_screen("end")
	if not ok:
		return "a twist chosen in the draft didn't make an unarmored run"
	return _check_era(main)


## An era draft: choosing its twist on the draft screen draws the draft
## again from the era's warriors (a locked one too), the run keeps to it,
## and back to no twist the draft is the one before.
static func _check_era(main: Main) -> String:
	var keep = main.run
	var unlocked: Array = main.profile["unlocked"]
	main.run = null
	main.mutator_pick = ""
	main.start_draft("ui-smoke:era")
	var plain: Array = main.draft["offered"].duplicate()
	main.set_mutator("era-ancient")
	var era: Array = GameData.eras()["ancient"]["warriors"]
	var d: Dictionary = main.draft
	var err := ""
	if not d["offered"].all(func(w): return era.has(w)) or d.has("locked") or d.get("mutator") != "era-ancient":
		err = "an era twist didn't draw the draft from its era: %s" % [d["offered"]]
	elif main.draft.get("roster") == null or main.draft.get("seed") != "ui-smoke:era":
		err = "drawing the era's draft lost the seed or roster"
	if err == "":
		var mine = Lobby.pickable(d).filter(func(w): return not unlocked.has(w))
		var pick: String = mine[0] if not mine.is_empty() else Lobby.pickable(d)[0]
		main.draft_pick(pick)
		main.start_drafted_run()
		var r: Dictionary = main.run
		var champs: Dictionary = Run.champions_for_run(r)
		if r.get("mutator") != "era-ancient" or r["warriorId"] != pick:
			err = "the era draft's run lost its twist or pick"
		elif not r["lobby"]["rivals"].all(func(x): return era.has(x["warriorId"])):
			err = "an era run's rivals weren't from its era"
		elif not (champs["loot"] + [champs["final"]]).all(func(id): return era.has(GameData.champions()[id]["warriorId"])):
			err = "an era run's champions weren't from its era"
		main.clear_run()
	if err == "":
		main.start_draft("ui-smoke:era")
		main.set_mutator("era-ancient")
		main.set_mutator("")
		if main.draft["offered"] != plain or main.draft.has("mutator"):
			err = "back to no twist, the draft wasn't the one before"
		main.draft = null
		main.save_draft()
	main.mutator_pick = ""
	main.run = keep
	main.show_screen("end")
	if err != "":
		return err
	var po_err := _check_play_on(main)
	if po_err != "":
		return po_err
	var duo_err := _check_duo(main)
	if duo_err != "":
		return duo_err
	var relay_err := _check_relay(main)
	if relay_err != "":
		return relay_err
	var tale_err := _check_tale()
	return tale_err if tale_err != "" else _check_commentary()


## Fight commentary: every fight ends on a line about its end, the lines
## keep apart, nothing is left unfilled, and "Your X" reads "your X" in a
## sentence.
static func _check_commentary() -> String:
	var ids: Array = GameData.warrior_ids()
	var lines_seen := 0
	for i in 120:
		var a: Dictionary = Bot.draft_bot(ids[i % ids.size()], 2 + i % 9, "comm:%d:a" % i, "smart")["build"]
		var b: Dictionary = Bot.draft_bot(ids[(i * 7 + 3) % ids.size()], 2 + i % 9, "comm:%d:b" % i, "smart")["build"]
		var opts := {"names": {"a": "Your Viking", "b": "Kit's Samurai"}} if i % 2 == 0 else {}
		if i % 10 == 5:
			opts["custom"] = ["holmgang", "trial", "first-blood", "munus"][i % 4]
		var r := Combat.simulate_fight(a, b, "comm:%d" % i, opts)
		var ls := Commentary.lines(r)
		lines_seen += ls.size()
		if ls.is_empty() or ls.back()["kind"] != "end" or ls.size() > Commentary.MOST:
			return "fight %d's commentary doesn't end on its end: %s" % [i, ls]
		for k in ls.size():
			var text: String = ls[k]["text"]
			if text.contains("{"):
				return "a commentary line came out unfilled: %s" % text
			# "Your Viking" only where a sentence starts.
			var at := text.find("Your Viking")
			while at >= 0:
				if at > 0 and not (at >= 2 and text[at - 2] in [".", "!", "?"]):
					return "a commentary line has \"Your\" mid-sentence: %s" % text
				at = text.find("Your Viking", at + 1)
			if k > 0 and ls[k]["kind"] != "end" and int(ls[k]["t"]) - int(ls[k - 1]["t"]) < Commentary.GAP:
				return "two commentary lines too close: %s" % [ls]
	if lines_seen < 120 * 2:
		return "commentary said only %d lines over 120 fights" % lines_seen
	return ""


## The run's tale: every warrior has a voice, and every kind of run (the
## crown, the final lost, out of lives; streaks, champions) tells a whole
## tale with nothing left unfilled.
static func _check_tale() -> String:
	var ids: Array = GameData.warrior_ids()
	if RunTale.VOICE_OF.keys().size() != ids.size() or not ids.all(func(w): return RunTale.VOICE_OF.has(w)):
		return "a warrior has no voice for their tale"
	var shapes := {
		"crowned": ["win", "loss", "loss", "win", "win", "win", "win", "win", "loss", "win", "win", "win", "win"],
		"won": ["loss", "win", "win", "win", "win", "draw", "win", "win", "win", "win", "win", "loss"],
		"lost": ["win", "loss", "loss", "loss", "win", "loss", "loss"],
		"short": ["loss", "loss", "loss", "loss", "loss"],
	}
	var voices := {}
	for i in ids.size():
		var wid: String = ids[i]
		for shape in shapes:
			var r := Run.create_run(wid, "tale:%s:%s" % [wid, shape])
			var champs: Dictionary = Run.champions_for_run(r)
			var outs: Array = shapes[shape]
			var hist: Array = []
			var wins := 0
			for k in outs.size():
				var h := {"round": k + 1, "outcome": outs[k], "opponent": ids[(i + k + 1) % ids.size()], "method": ["killed", "bled out", "decision"][k % 3]}
				if k + 1 == 4:
					h["champion"] = champs["loot"][0]
				if shape in ["crowned", "won"] and k == outs.size() - 1:
					h["champion"] = champs["final"]
				wins += 1 if outs[k] == "win" else 0
				hist.append(h)
			r["history"] = hist
			r["wins"] = wins
			r["status"] = "won" if shape in ["crowned", "won"] else "lost"
			r["crowned"] = shape == "crowned"
			var t := RunTale.tell(r, func(h): return "the %s" % GameData.warrior(h["opponent"])["name"], "Bo" if i % 2 == 0 else "")
			voices[t["voice"]] = true
			var all: String = t["title"] + " " + " ".join(PackedStringArray(t["lines"]))
			if all.contains("{") or all.contains("}") or all.contains("  ") or t["lines"].size() < 3 or t["lines"].size() > 9:
				return "%s's %s tale didn't come out whole: %s" % [wid, shape, RunTale.as_text(t)]
			for l in t["lines"]:
				if not (l.ends_with(".") or l.ends_with("!") or l.ends_with("?")):
					return "%s's tale has a line that doesn't end a sentence: %s" % [wid, l]
			if shape == "crowned" and not all.contains("crown"):
				return "%s's crowned tale doesn't mention the crown" % wid
	# Lives: champions' fights cost none. Losses in rounds 1, 3, 4 (a
	# champion's), 5 and 6, out in 7: one life left from round 6.
	var r2 := Run.create_run("knight", "tale:lives")
	var hist2: Array = []
	for k in 7:
		var h2 := {"round": k + 1, "outcome": "win" if k == 1 else "loss", "opponent": "viking", "method": "killed"}
		if k == 3:
			h2["champion"] = Run.champions_for_run(r2)["loot"][0]
		hist2.append(h2)
	r2["history"] = hist2
	r2["status"] = "lost"
	var t2 := " ".join(PackedStringArray(RunTale.tell(r2, func(h): return "the Viking")["lines"]))
	if not t2.contains("sixth round") or t2.contains("fifth round"):
		return "the tale's last life is in the wrong round: %s" % t2
	if voices.size() != RunTale.VOICES.size():
		return "only %d of the tale's %d voices told a tale" % [voices.size(), RunTale.VOICES.size()]
	return ""


## The end screen of a lost run (highlights, rewards) and the lobby playing
## on: it catches up to your exit, a round's results wait to be shown, a
## lobby fight plays and comes back, and the table at the end is PlayOn's.
## A Duo run played to its end on screen: each round your duel, then your
## partner's (the run recorded once, the team's result), the foe chosen in
## turn, and the end screen.
static func _check_duo(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.new_duo_run("spartan", "mongol", "ui-smoke:duo")
	var err := ""
	var guard := 0
	while main.screen_name != "end" and guard < 40 and err == "":
		guard += 1
		var before: int = main.run["history"].size()
		var round := int(main.run["round"])
		main.set_duo_face(guard % 2)
		# What the engine makes of the round (Duo.play_duo_round), to match.
		var copy: Dictionary = main.run.duplicate(true)
		var want := Duo.play_duo_round(copy, main.duo_face())
		main.start_fight()
		if not main.fight.has("duo_next") or not main.fight.has("team"):
			err = "round %d: a Duo fight without the partner's duel or the team's result" % round
			break
		var got := [main.fight["result"]["ticks"], main.fight["duo_next"]["result"]["ticks"], main.fight["team"]]
		var wanted := [want["fights"][0]["result"]["ticks"], want["fights"][1]["result"]["ticks"], want["team"]]
		if JSON.stringify(got) != JSON.stringify(wanted):
			err = "round %d: the client's Duo round %s isn't the engine's %s" % [round, got, wanted]
			break
		main.screen.finish()
		var team: Dictionary = main.fight["team"]
		main.after_fight()
		if main.screen_name != "fight" or not main.fight.get("partner_duel", false):
			err = "round %d: no partner's duel after yours" % round
			break
		main.screen.finish()
		main.after_fight()
		var h: Dictionary = main.run["history"].back()
		if main.run["history"].size() != before + 1 or h.get("outcome") != team["outcome"] or not h.get("duo") is Dictionary:
			err = "round %d: the run didn't record the team's result once" % round
		elif h["duo"]["partner"] != "mongol":
			err = "round %d: the partner's duel wasn't the Mongol's" % round
	if err == "" and main.screen_name != "end":
		err = "a Duo run didn't reach its end"
	main.run = keep
	return err


## A relay Duo run: each round's duels shown in turn as the engine plays
## them (Duo.play_relay_round), the last with the round's result, recorded
## once; who leads chosen in the shop; the shop's relay panel builds.
static func _check_relay(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.new_duo_run("knight", "zulu", "ui-smoke:relay", true)
	var err := ""
	var guard := 0
	while main.screen_name != "end" and guard < 40 and err == "":
		guard += 1
		var before: int = main.run["history"].size()
		var round := int(main.run["round"])
		main.show_screen("shop")
		main.set_duo_face(guard % 2)
		if main.duo_face() != guard % 2:
			err = "round %d: choosing who leads didn't take" % round
			break
		var copy: Dictionary = main.run.duplicate(true)
		var want := Duo.play_relay_round(copy, main.duo_face())
		main.start_fight()
		var got: Array = []
		var k := 0
		while main.screen_name == "fight" and k < 5:
			var f: Dictionary = main.fight
			if not f.get("relay") is Dictionary or f["relay"]["k"] != k:
				err = "round %d: duel %d isn't the relay's" % [round, k]
				break
			if f.has("duo_next") == f["relay_last"]:
				err = "round %d: duel %d chains wrong" % [round, k]
				break
			got.append([f["relay"]["who"], f["result"]["ticks"], f["outcome"]])
			var last: bool = f["relay_last"]
			main.screen.finish()
			main.after_fight()
			k += 1
			if last:
				break
		if err != "":
			break
		var wanted: Array = want["fights"].map(func(x): return [x["who"], x["result"]["ticks"], x["outcome"]])
		if JSON.stringify(got) != JSON.stringify(wanted):
			err = "round %d: the client's relay %s isn't the engine's %s" % [round, got, wanted]
			break
		var h: Dictionary = main.run["history"].back()
		if main.run["history"].size() != before + 1 or h.get("outcome") != want["team"]["outcome"] or not (h.get("duo", {}).get("relay") is Array):
			err = "round %d: the run didn't record the relay once" % round
	if err == "" and main.screen_name != "end":
		err = "a relay run didn't reach its end"
	main.run = keep
	return err


static func _check_play_on(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.mutator_pick = ""
	main.start_draft("ui-smoke:playon")
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	var guard := 0
	while main.screen_name != "end" and guard < 40:
		guard += 1
		main.start_fight()
		main.screen.finish()
		main.after_fight()
	var err := ""
	var hl: Array = main.screen.highlights(main.run) if main.screen_name == "end" else []
	if main.screen_name != "end" or hl.is_empty() or not main.can_play_on():
		err = "a finished run's end screen had no highlights or no lobby to watch"
	elif main.screen.story_line(main.run) == "":
		err = "the end screen told no story"
	if err == "":
		main.open_play_on()
		while not main.play_on_caught_up():
			main.play_on_next(true)
		var last := int(main.run["history"].back()["round"])
		if int(main.play_on["state"]["round"]) != last:
			err = "the lobby didn't catch up to round %d" % last
	if err == "" and main.run["status"] == "lost":
		main.play_on_next()
		var rec: Dictionary = main.play_on["state"]["rounds"].back()
		if main.play_on["revealed"] or rec["loot"]:
			err = "a new lobby round showed its results at once, or stopped on a champions' round"
		else:
			main.refresh()
			var f = null
			for x in rec["fights"]:
				if x.get("fight") != null:
					f = x
			# Pick the winner: call every rival fight, a's side to win by a
			# kill; showing the results scores each call once.
			var before := Calls.of(main.stats)
			var called := 0
			for i in rec["fights"].size():
				if rec["fights"][i]["a"] != Lobby.PLAYER:
					main.call_play_on(int(rec["round"]), i, "a", "killed")
					called += 1
			main.refresh()
			main.play_on_reveal()
			main.play_on_reveal()
			var after := Calls.of(main.stats)
			var right := 0
			for v in main.play_on["scored"].values():
				right += 1 if v["right"] else 0
			if after["made"] - before["made"] != called or after["right"] - before["right"] != right or main.play_on["tally"]["made"] != called:
				err = "calls weren't scored once each: %s → %s, %d called" % [before, after, called]
			elif PlayerStats.from(main.stats).get("calls") != after:
				err = "calls didn't survive the stats file"
			main.play_on["revealed"] = false
			# Calls while you wait in a live lobby: a fight called by its seats,
			# listed later from either side, is scored once.
			if err == "":
				var made: int = Calls.of(main.stats)["made"]
				main.live_code = "SMOKE"
				main.live = {"round": 3, "next": [{"a": "r1", "b": "r2", "names": {"a": "A", "b": "B"}}]}
				main.call_live_round(main.live["next"][0], "b")
				var lv := {"fights": [{"round": 3, "a": "r2", "b": "r1", "names": {"a": "B", "b": "A"}, "outcome": "win", "method": "killed"}]}
				main._score_live_round(lv)
				main._score_live_round(lv)
				var cs := Calls.of(main.stats)
				if cs["made"] != made + 1 or cs["streak"] < 1:
					err = "a call made while waiting wasn't scored once, right: %s" % cs
				main.live_code = ""
				main.live = null
			if err == "" and f != null:
				main.watch_lobby_fight(int(rec["round"]), f)
				if main.screen_name != "fight" or not main.fight.get("spectate", false):
					err = "a lobby fight didn't play as one watched"
				else:
					main.screen.finish()
					main.after_fight()
					if main.screen_name != "lobby":
						err = "watching a lobby fight didn't come back to the lobby"
	if err == "":
		while not PlayOn.is_done(main.play_on["state"]):
			main.play_on_next(true)
		var want := PlayOn.play_on(main.run)
		if JSON.stringify(main.play_on["state"]["seats"]) != JSON.stringify(want["seats"]):
			err = "the lobby watched round by round ended unlike PlayOn.play_on"
		main.refresh()
	main.clear_run()
	main.play_on = {}
	main.run = keep
	main.show_screen("end")
	return err


## Historical battles: the list and a briefing build; choices and tactics
## stick and reach the build; each fight is logged before it's shown, a
## loss stays on that fight and a win moves on; the battle is saved and
## read back; finishing records its stars; the stars merge between devices.
static func _check_scenarios(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.open_scenarios()
	if main.screen_name != "scenarios" or main.screen.get_child_count() == 0:
		return "the battles list didn't build"
	main.open_scenario("hastings")
	var scn = Scenario.by_id("hastings")
	main.set_scenario_pick("long", "varangian-spear")
	main.set_scenario_pick("shield", null)
	main.set_scenario_tactic("tempo", "patient")
	var b := Scenario.build(scn, main.scenario["picks"], main.scenario["tactics"])
	if b["loadout"]["long"]["id"] != "varangian-spear" or b["loadout"]["shield"] != null or b["tactics"]["tempo"] != "patient":
		return "the battle's choices didn't reach the build: %s" % b
	main.set_scenario_pick("long", "varangian-axe")
	main.set_scenario_pick("shield", "kite-shield")
	var fights := 0
	while int(main.scenario["fight"]) < scn["fights"].size() and fights < 40:
		var at := int(main.scenario["fight"])
		var before: int = main.scenario["log"][at].size()
		main.scenario_fight()
		fights += 1
		if main.screen_name != "fight":
			return "a battle's fight didn't show"
		var e: Dictionary = main.scenario["log"][at][-1]
		if main.scenario["log"][at].size() != before + 1:
			return "the fight wasn't logged"
		if int(main.scenario["fight"]) != (at + 1 if e["won"] else at):
			return "a %s didn't %s" % ["win" if e["won"] else "loss", "move on" if e["won"] else "stay on the fight"]
		# Saved and read back as it was.
		var copy: Dictionary = main.scenario.duplicate(true)
		main._load_scenario()
		if JSON.stringify(main.scenario) != JSON.stringify(copy):
			return "the battle didn't read back as saved"
		main.screen.finish()
		main.after_fight()
		if main.screen_name != "scenarios" or not main.scenario_open or main.screen.get_child_count() == 0:
			return "after a battle's fight, the briefing didn't come back"
	if int(main.scenario["fight"]) < scn["fights"].size():
		return "40 attempts didn't finish Hastings"
	var got: Dictionary = main.scenario_stars("hastings")
	var st := Scenario.stars(scn, main.scenario["log"])
	if not got.get("done", false) or got.get("flawless", false) != st["flawless"] or got.get("goal", false) != st["goal"]:
		return "the battle's stars weren't recorded: %s vs %s" % [got, st]
	var merged := PlayerStats.merge(main.stats, {"scenarios": {"hastings": {"done": true, "flawless": true, "goal": true}, "nowhere": {"done": true}}})
	if not merged["scenarios"]["hastings"]["flawless"] or merged["scenarios"].has("nowhere"):
		return "battle stars didn't merge: %s" % merged["scenarios"]
	# Fight it again: a fresh log, the choices kept.
	main.open_scenario("hastings", true)
	if int(main.scenario["fight"]) != 0 or not main.scenario["log"][0].is_empty() or main.scenario["tactics"]["tempo"] != "patient":
		return "Fight it again didn't start over with the same choices"
	main.go_back()
	if main.scenario_open or main.screen_name != "scenarios":
		return "back from a battle didn't reach the list"
	main.go_back()
	main.run = keep
	main.show_screen("end")
	return "" if main.screen_name == "end" else "back from the battles didn't leave"


## Last stand: today's warrior; each fight shown, then the stand again;
## spoils taken; saved as its log and played back the same; the day's
## result kept at the end; the title's button and key open it.
static func _check_stand(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.stand = null
	main.open_stand()
	if main.screen_name != "stand" or main.screen.get_child_count() == 0:
		return "the Last stand didn't build"
	if main.stand["warriorId"] != LastStand.stand_warrior(Daily.today()):
		return "the stand isn't today's warrior"
	main.set_stand_tactic("tempo", "patient")
	if main.stand["tactics"]["tempo"] != "patient":
		return "a stand tactic didn't set"
	# A day known to go a few foes, so spoils come up.
	main.stand = LastStand.create_stand("2027-04-03", "maori")
	var fights := 0
	while main.stand["status"] != "over" and fights < 60:
		if main.stand["status"] == "spoils":
			var e: Dictionary = main.stand["offer"][0]
			main.stand_take(0)
			if main.stand["loadout"][GameData.item(e["id"])["slot"]]["id"] != e["id"]:
				return "the spoils taken didn't reach the loadout"
			continue
		var before: int = main.stand["history"].size()
		var blood_in := int(main.stand["blood"])
		main.stand_fight()
		fights += 1
		if main.screen_name != "fight" or main.stand["history"].size() != before + 1:
			return "a stand's fight didn't show"
		if main.fight["result"]["builds"]["a"].get("blood", 100) != blood_in:
			return "the fight didn't start on the blood carried (%d)" % blood_in
		var copy: Dictionary = main.stand.duplicate(true)
		main._load_stand()
		if JSON.stringify(main.stand) != JSON.stringify(copy):
			return "the stand didn't read back as saved"
		main.screen.finish()
		main.after_fight()
		if main.screen_name != "stand" or main.screen.get_child_count() == 0:
			return "after a stand's fight, the stand didn't come back"
	if main.stand["status"] != "over":
		return "60 fights didn't end a stand"
	if int(main.stand_days.get("2027-04-03", -1)) != int(main.stand["beaten"]):
		return "the day's stand wasn't recorded: %s" % main.stand_days
	main.stand_fight()
	if main.screen_name != "stand":
		return "a finished stand fought on"
	main.home()
	if not main.screen.on_key(KEY_E) or main.screen_name != "stand":
		return "E on the title didn't open the stand"
	if main.stand["date"] != Daily.today():
		return "opening a stand from an old day didn't start today's"
	main.go_back()
	main.run = keep
	main.show_screen("end")
	return "" if main.screen_name == "title" or main.screen_name == "end" else "back from the stand didn't leave"


## Accessibility: the colorblind-safe palette and tiers, the interface
## size, reduced motion in fights; and a controller (Pad) moving focus,
## pressing, going back and starting the main action.
static func _check_access(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.home()
	var err := ""
	Settings.colors = "safe"
	Settings.size = 1.3
	Settings.motion = "reduced"
	Settings.vibration = "off"
	main.apply_settings()
	if Ui.c("win") == UiTheme.LIGHT["win"] and Ui.c("win") == UiTheme.DARK["win"]:
		err = "the colorblind-safe palette didn't change the win color"
	elif ItemIcon.tier_color({"kind": "weapon", "tier": 3}) != ItemIcon.SAFE_TIER_COLORS[2]:
		err = "the colorblind-safe tiers aren't in use"
	elif absf(main.get_window().content_scale_factor - 1.3) > 0.001:
		err = "the interface size didn't scale the window: %s" % main.get_window().content_scale_factor
	elif not FileAccess.file_exists(SETTINGS):
		err = "the settings weren't saved"
	if err == "":
		# Read back from the file: vibration off survives.
		Settings.vibration = "on"
		Settings.load_from(SETTINGS)
		if Settings.vibration != "off" or Settings.motion != "reduced":
			err = "vibration or motion didn't read back from the settings file"
		elif Haptics.on():
			err = "vibration is off but Haptics would buzz"
	if err == "":
		var stage := FightStage.new()
		stage._slow_motion()
		stage._hit_stop(0.1)
		if stage._slow != 1.0 or stage._punch != 0.0:
			err = "reduced motion still slows the fight"
		stage.free()
	Settings.colors = "standard"
	Settings.size = 1.0
	Settings.motion = "full"
	Settings.vibration = "on"
	main.apply_settings()
	if err == "" and Ui.c("win") != UiTheme.P["win"]:
		err = "the standard palette didn't come back"
	if err != "":
		return err
	# The controller: focus lands on the menu's main action, moves, presses.
	Pad.active = true
	var p: Pad = main.pad_input
	p.press(JOY_BUTTON_DPAD_DOWN)
	var f: Control = main.get_viewport().gui_get_focus_owner()
	if not (f is Button and f.theme_type_variation == "PrimaryButton"):
		err = "the controller's first press didn't focus the main action: %s" % f
	if err == "":
		var before := f
		p.press(JOY_BUTTON_DPAD_DOWN)
		if main.get_viewport().gui_get_focus_owner() == before:
			err = "the D-pad didn't move the focus"
	if err == "":
		main.open_warriors()
		p.press(JOY_BUTTON_B)
		if main.screen_name != "title":
			err = "B didn't go back from the Warriors screen"
	if err == "":
		p.press(JOY_BUTTON_START)
		if main.screen_name != "draft":
			err = "Start on the menu didn't open the draft"
	if err == "":
		var pick := main.title_pick
		p.press(JOY_BUTTON_DPAD_RIGHT)
		p.press(JOY_BUTTON_A)
		if main.get_viewport().gui_get_focus_owner() == null:
			err = "focus was lost after a press in the draft"
	Pad.active = false
	main.draft = null
	main.clear_run()
	main.run = keep
	main.show_screen("end")
	return err


## Battle damage: a skipped fight leaves the marks of every blow that
## landed on the fighters, cracks for the blows a shield blocked, and the
## loser's weapon on the ground.
static func _check_damage(main: Main) -> String:
	var keep = main.run
	main.run = null
	main.start_draft("ui-smoke:damage")
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	main.start_fight()
	main.screen.finish()
	var stage = main.screen._stage_view
	var result: Dictionary = main.screen._result
	var err := ""
	for side in ["a", "b"]:
		var other := "b" if side == "a" else "a"
		var landed := 0
		var blocked := 0
		for e in result["events"]:
			if e.get("type") != "attack" or e["who"] != other:
				continue
			if int(e.get("dmg", 0)) > 0 or e.get("outcome") == "deflected":
				landed += 1
			elif e.get("outcome") == "blocked":
				blocked += 1
		var b = stage._bodies[side]
		if b.marks.size() != mini(landed, 12):
			err = "%s took %d blows but shows %d marks" % [side, landed, b.marks.size()]
		if b.gear.has("shield") and b.shield_hits != blocked:
			err = "%s's shield blocked %d but shows %d cracks" % [side, blocked, b.shield_hits]
	var died: bool = result["events"].any(func(e): return e.get("type") == "death")
	if err == "" and died and not stage._litter.any(func(l): return l["kind"] == "weapon"):
		err = "the fallen fighter's weapon isn't on the ground"
	main.after_fight()
	main.clear_run()
	main.run = keep
	main.show_screen("end")
	return err


## Mastery: XP from a warrior's record, the alternate kit refused until
## level 3, then chosen in the draft and started with (and sent in the
## server's claim); the trims; the Warriors and draft screens build with it;
## the daily keeps the usual kit.
static func _check_mastery(main: Main) -> String:
	var keep = main.run
	var keep_records: Dictionary = main.records.duplicate(true)
	var keep_stats: Dictionary = main.stats.duplicate(true)
	main.run = null
	main.start_draft("ui-smoke:mastery")
	var w: String = Lobby.pickable(main.draft)[0]
	main.records[w] = {"runs": 2, "best": 4, "crowns": 0, "fights": 20, "won": 10, "rounds": 12, "tracked": 2}
	if Mastery.level(main.records, w) != 1 or Mastery.trim(main.records, w) != Color.TRANSPARENT:
		return "10 wins isn't mastery 1 without a trim"
	main.set_kit(w, true)
	if main.kit_for(w) != null:
		return "the alternate kit was chosen before mastery %d" % int(GameData.mastery()["kitLevel"])
	main.records[w]["won"] = 27
	main.records[w]["crowns"] = 1
	if Mastery.level(main.records, w) != 3 or Mastery.trim(main.records, w) != Mastery.SILVER:
		return "27 wins and a crown isn't mastery 3 with a silver trim: %d" % Mastery.level(main.records, w)
	main.title_pick = w
	main.screen.rebuild()
	main.set_kit(w, true)
	if main.kit_for(w) != "alt":
		return "the alternate kit couldn't be chosen at mastery 3"
	main.draft_pick(w)
	main.start_drafted_run()
	var alt: Dictionary = GameData.alt_kits()[w]["kit"]
	var r: Dictionary = main.run
	if r.get("kit") != "alt" or GameData.const_value("GEAR_SLOTS").any(func(s): return (r["loadout"].get(s).get("id") if r["loadout"].get(s) != null else null) != alt.get(s)):
		return "the run didn't start with the alternate kit: %s" % r["loadout"]
	main.show_screen("shop")
	if main.screen.get_child_count() == 0:
		return "the shop didn't build with the alternate kit"
	main.clear_run()
	main.title_pick = w
	main.show_screen("warriors")
	if main.screen.get_child_count() == 0:
		return "the Warriors screen didn't build with mastery"
	# The daily is the same for everyone: the usual kit.
	main.start_draft("ui-smoke:mastery:daily", true)
	main.draft["daily"] = "2026-12-05"
	main.draft_pick(Lobby.pickable(main.draft)[0] if not Lobby.pickable(main.draft).has(w) else w)
	main.start_drafted_run()
	var daily_kit = main.run.get("kit")
	main.run["daily"] = null
	main.clear_run()
	main.records = keep_records
	main.stats = keep_stats
	main.run = keep
	main.show_screen("end")
	return "" if daily_kit == null else "the daily started with an alternate kit"


## Nemeses: a rival who beats you twice in a run becomes one, takes a seat
## in the next draft with their warrior, is named in the shop and the
## server's claim, and beating them settles it; the stats view shows both,
## and a merge with the older stats doesn't bring them back.
static func _check_nemesis(main: Main) -> String:
	var keep = main.run
	var keep_stats: Dictionary = main.stats.duplicate(true)
	main.stats.erase("nemesis")
	main.run = null
	main.start_draft("ui-smoke:nemesis")
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	var r: Dictionary = main.run
	var rival: Dictionary = Lobby.rival_for(r["lobby"], 1)
	if not (rival.get("name") is String) or not GameData.rival_styles().has(rival.get("style")):
		return "a rival has no name or style: %s" % rival
	var again := 2
	var loot: Array = GameData.champion_rules()["lootRounds"]
	while Lobby.rival_for(r["lobby"], again)["seat"] != rival["seat"] or loot.any(func(x): return int(x) == again):
		again += 1
	r["history"] = [{"round": 1, "outcome": "loss", "opponent": rival["warriorId"]}]
	if PlayerStats.rival_fight(main.stats, r, "2026-12-05") != "":
		return "one loss made a nemesis"
	r["history"].append({"round": again, "outcome": "loss", "opponent": rival["warriorId"]})
	if PlayerStats.rival_fight(main.stats, r, "2026-12-05") != "new" or main.stats.get("nemesis", {}).get("name") != rival["name"]:
		return "two losses to %s didn't make a nemesis: %s" % [rival["name"], main.stats.get("nemesis")]
	var before := main.stats.duplicate(true)
	main.clear_run()
	main.start_draft("ui-smoke:nemesis:2")
	var seat: String = main.draft["order"].filter(func(s): return s != Lobby.PLAYER)[int(GameData.nemesis_rules()["seat"])]
	if main.draft["picks"].get(seat) != rival["warriorId"] or not main.draft["rivals"][seat].get("nemesis", false):
		return "the nemesis didn't take a seat in the next draft: %s" % main.draft["rivals"]
	main.screen.rebuild()
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	r = main.run
	var nem = Main.nemesis_of_run(r)
	if not (nem is Dictionary) or nem["name"] != rival["name"]:
		return "the run has no nemesis: %s" % nem
	var round := int(GameData.nemesis_rules()["seat"]) + 1
	r["round"] = round
	main._scout_key = ""
	if not main.scout().get("rival", {}).get("nemesis", false) or main.scout()["warriorId"] != rival["warriorId"]:
		return "the shop's scout doesn't show the nemesis: %s" % main.scout().get("rival")
	main.show_screen("shop")
	if main.screen.get_child_count() == 0:
		return "the shop didn't build against the nemesis"
	r["history"] = [{"round": round, "outcome": "win", "opponent": rival["warriorId"]}]
	if PlayerStats.rival_fight(main.stats, r, "2026-12-06") != "settled" or main.stats.has("nemesis") or main.stats["settled"].size() != 1:
		return "beating the nemesis didn't settle it: %s" % main.stats
	if PlayerStats.merge(main.stats, before).has("nemesis"):
		return "merging the stats from before brought the nemesis back"
	if not PlayerStats.merge(PlayerStats.empty(), before).has("nemesis"):
		return "a merge lost the nemesis"
	main.show_screen("achievements")
	var built: bool = main.screen.get_child_count() > 0
	main.clear_run()
	main.stats = keep_stats
	main.run = keep
	main.show_screen("end")
	return "" if built else "the stats view didn't build with a settled score"


## Your stats (PlayerStats) after the run ended: the run's fights counted,
## it's among the best runs, the stats view builds, and the stats survive
## a save, a reload, a save code and a merge with themselves.
static func _check_stats(main: Main) -> String:
	var r: Dictionary = main.run
	var rec := PlayerStats.record(main.records.get(r["warriorId"]))
	if rec["fights"] != r["history"].size() or rec["tracked"] != 1 or rec["rounds"] != int(r["round"]):
		return "the run's fights weren't counted: %s" % rec
	if main.stats["top"].size() != 1 or main.stats["top"][0]["seed"] != Rng.seed_string(r["seed"]):
		return "the run isn't among the best runs: %s" % main.stats["top"]
	var bought := 0
	for id in main.stats["items"]:
		bought += int(main.stats["items"][id])
	if bought == 0:
		return "no buys were counted"
	main.screen.rebuild()
	if main.screen.get_child_count() == 0:
		return "the stats view didn't build"
	var before := JSON.stringify(main.stats)
	var recs := JSON.stringify(main.records)
	main._load_records()
	if JSON.stringify(main.stats) != before or JSON.stringify(main.records) != recs:
		return "the stats didn't survive a reload"
	var d := SaveSync.decode(main.save_code())
	if JSON.stringify(PlayerStats.merge(main.stats, d.get("stats"))) != before:
		return "a save code's stats merged with themselves changed them"
	return ""


static func _run(tree: SceneTree, summary: Array) -> String:
	for f in [SAVE, DRAFT, PROFILE, TIPS, RECORDS, ONLINE, SETTINGS, SCENARIO, PLANS, STAND]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var main: Main = load("res://ui/main.tscn").instantiate()
	main.save_path = SAVE
	main.draft_path = DRAFT
	main.profile_path = PROFILE
	# The tips get their own check below; here they'd hold the clock.
	main.tips_path = TIPS
	main.records_path = RECORDS
	main.plans_path = PLANS
	# Offline: never the player's server or name.
	main.online_path = ONLINE
	# Never the player's own settings.
	main.settings_path = SETTINGS
	main.scenario_path = SCENARIO
	main.stand_path = STAND
	main.tips_on = false
	tree.root.add_child(main)
	var err := ""
	err = _expect(main.screen_name == "title" and main.screen.get_child_count() > 0, "title screen did not build")
	if err != "":
		return _done(main, err)
	# The Warriors screen, from the menu, and back.
	main.open_warriors()
	err = _expect(main.screen_name == "warriors" and main.screen.get_child_count() > 0, "warriors screen did not build")
	if err != "":
		return _done(main, err)
	main.go_back()
	err = _expect(main.screen_name == "title", "back from the warriors screen did not reach the menu")
	if err != "":
		return _done(main, err)

	# The draft: rivals ahead pick, you pick, the rest pick, the run starts.
	main.start_draft("ui-smoke:1")
	err = _expect(main.screen_name == "draft" and main.draft != null and Lobby.on_the_clock(main.draft) == Lobby.PLAYER,
		"draft did not open on the player's pick")
	if err != "":
		return _done(main, err)
	main.draft_seen = int(main.draft["turn"])
	main.refresh()
	# A fresh roster: warriors you haven't recruited are on offer, but not to you.
	var locked: Array = main.draft.get("locked", [])
	var free_locked: Array = Lobby.available(main.draft).filter(func(w): return locked.has(w))
	err = _expect(main.profile["unlocked"].size() == GameData.unlock_rules()["starting"].size() and not free_locked.is_empty(),
		"a fresh profile's draft has no warrior left to recruit")
	if err != "":
		return _done(main, err)
	main.title_pick = free_locked[0]
	main.refresh()
	main.draft_pick(free_locked[0])
	err = _expect(Lobby.on_the_clock(main.draft) == Lobby.PLAYER, "drafted a warrior you haven't recruited")
	if err != "":
		return _done(main, err)
	main.draft_pick(Lobby.pickable(main.draft)[0])
	err = _expect(Lobby.is_done(main.draft) and FileAccess.file_exists(DRAFT), "draft did not finish and save")
	if err != "":
		return _done(main, err)
	main.start_drafted_run()
	err = _expect(main.screen_name == "shop" and main.run != null and main.run.has("lobby") and main.draft == null
		and not FileAccess.file_exists(DRAFT), "drafted run did not open the shop")
	if err != "":
		return _done(main, err)
	err = _check_tips(main)
	if err != "":
		return _done(main, err)
	err = _check_undo(main)
	if err != "":
		return _done(main, err)
	err = _check_presets(main)
	if err != "":
		return _done(main, err)
	err = _check_self_ghost(main)
	if err != "":
		return _done(main, err)
	main.home()
	err = _expect(main.screen_name == "title", "menu did not return to title")
	if err != "":
		return _done(main, err)
	main.continue_run()

	var rounds := 0
	var buys := 0
	var events := 0
	while main.run["status"] == "shopping" and rounds < 40:
		# Shop like a cautious player: take the event's offer, buy what's
		# affordable, try one reroll and a tactic.
		var ev = main.run.get("event")
		if ev is Dictionary and not ev.get("taken", false) and ev["cost"] <= main.run["gold"]:
			var gold_before := int(main.run["gold"])
			main.take_event()
			err = _expect(main.run["event"].get("taken", false) and int(main.run["gold"]) <= gold_before, "taking the %s offer failed" % ev["id"])
			if err != "":
				return _done(main, err)
			events += 1
		for i in main.run["shop"].size():
			var p = Run.preview_buy(main.run, i)
			if p != null and p["cost"] <= main.run["gold"] and p["action"] != "perks-full":
				main.buy(i)
				buys += 1
		if rounds == 1:
			main.reroll()
			main.set_tactic("tempo", "patient")
			main.sell_slot("dagger")
		# Buy the next market tier when it's cheap; freeze once.
		var price = Run.market_price(main.run)
		if price != null and price <= 3 and price <= main.run["gold"]:
			var tier := int(main.run["market"])
			main.upgrade_market()
			err = _expect(int(main.run["market"]) == tier + 1, "buying market tier %d failed" % (tier + 1))
			if err != "":
				return _done(main, err)
		if rounds == 2:
			var left: Array = main.run["shop"].filter(func(id): return id != null)
			main.toggle_freeze()
			main.start_fight()
			main.screen.finish()
			main.after_fight()
			rounds += 1
			if main.run["status"] != "shopping":
				break
			err = _expect(main.run["shop"].slice(0, left.size()) == left and not main.run["frozen"], "a frozen shop did not keep its offers")
			if err != "":
				return _done(main, err)
		main.start_fight()
		err = _expect(main.screen_name == "fight", "fight screen did not open")
		if err != "":
			return _done(main, err)
		# The battlefield's ambience is asked for (heard only with the packs).
		err = _expect(Ambience.current() == FightStage.scene_for(str(main.fight["result"].get("arena", "open-field")), int(main.fight["round"])),
			"the fight did not ask for its battlefield's ambience (%s)" % Ambience.current())
		if err != "":
			return _done(main, err)
		# The versus card holds the fight until it goes (here by Space).
		err = _expect(main.screen._vs != null and main.screen._timer.is_stopped(), "the versus card did not hold the fight")
		if err != "":
			return _done(main, err)
		main.screen.on_key(KEY_SPACE)
		err = _expect(main.screen._vs == null and not main.screen._timer.is_stopped(), "Space did not start the fight from the versus card")
		if err != "":
			return _done(main, err)
		# Tapping the stage pauses it, and again plays it.
		var holder: Control = main.screen._stage_view.get_parent()
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		holder.gui_input.emit(tap)
		var paused: bool = main.screen._timer.paused
		holder.gui_input.emit(tap)
		err = _expect(paused and not main.screen._timer.paused, "tapping the stage did not pause and play the fight")
		if err != "":
			return _done(main, err)
		main.screen.finish()
		err = _expect(main.fight["revealed"], "finishing playback did not reveal the result")
		if err != "":
			return _done(main, err)
		main.after_fight()
		err = _expect(Ambience.current() == "", "the ambience did not stop after the fight")
		if err != "":
			return _done(main, err)
		rounds += 1
	err = _expect(main.screen_name == "end", "run did not reach the end screen after %d rounds" % rounds)
	if err != "":
		return _done(main, err)

	# The saved run reads back as the same object.
	var loaded = main.load_run()
	err = GoldenCompare.compare(main.run, loaded, "saved run")
	if err != "":
		return _done(main, err)
	# So does the roster, with any wins towards recruits.
	main.save_profile()
	err = GoldenCompare.compare(main.profile, main._load_profile(), "saved profile")
	if err != "":
		return _done(main, err)
	# Recruiting: two wins over a warrior you haven't got.
	var target: String = Unlocks.locked_ids(main.profile)[0]
	main.profile["wins"][target] = int(GameData.unlock_rules()["winsToRecruit"]) - 1
	err = _expect(Unlocks.record_fight(main.profile, target, "win", main.run["seed"]) == target, "a win did not recruit")
	if err != "":
		return _done(main, err)
	main.show_screen("end")
	err = _expect(main.screen.get_child_count() > 0, "end screen with a recruit did not build")
	if err != "":
		return _done(main, err)
	# The run kept its action log (Run._note): one fight for each round
	# played. FOD_CLAIM_OUT writes what a server would check (verify.js).
	var fights: Array = main.run.get("log", []).filter(func(op): return op[0] == "fight")
	err = _expect(main.run.get("log") is Array and fights.size() == main.run["history"].size() and main.run.has("roster"),
		"the drafted run kept no action log")
	if err != "":
		return _done(main, err)
	if OS.get_environment("FOD_CLAIM_OUT") != "":
		var out := FileAccess.open(OS.get_environment("FOD_CLAIM_OUT"), FileAccess.WRITE)
		out.store_string(JSON.stringify({"seed": main.run["seed"], "unlocked": main.run["roster"], "warriorId": main.run["warriorId"],
			"log": main.run["log"], "final": {"wins": main.run["wins"], "losses": main.run["losses"], "gold": main.run["gold"], "loadout": main.run["loadout"]}}))
		out.close()
	# Fight codes: each round keeps one; watching it replays the same fight
	# outside the run, then goes back to the end screen.
	var last: Dictionary = main.run["history"][main.run["history"].size() - 1]
	var n_hist: int = main.run["history"].size()
	err = _expect(str(last.get("code", "")).begins_with(Replay.prefix()), "the round kept no fight code")
	if err != "":
		return _done(main, err)
	err = _expect(main.watch_code("FOD-nonsense") != "" and main.screen_name == "end", "a bad fight code was not refused")
	if err != "":
		return _done(main, err)
	err = _expect(main.watch_code(last["code"]) == "" and main.screen_name == "fight" and main.fight["replay"], "a fight code did not open the replay")
	if err != "":
		return _done(main, err)
	err = _expect(main.fight["outcome"] == last["outcome"] and int(main.fight["result"]["ticks"]) == int(last["ticks"]),
		"the replay did not play out as the round did (%s in %s, was %s in %s)" % [main.fight["outcome"], main.fight["result"]["ticks"], last["outcome"], last["ticks"]])
	if err != "":
		return _done(main, err)
	main.screen.on_key(KEY_SPACE)
	main.screen.finish()
	main.after_fight()
	err = _expect(main.screen_name == "end" and main.run["history"].size() == n_hist, "the replay did not go back to the end screen, run untouched")
	if err != "":
		return _done(main, err)
	# Duels: the run's build code against a friend's plays a fight outside
	# the run, the same whichever code comes first.
	var mine: String = main.build_code()
	var friend := Replay.encode_build({"build": Bot.draft_bot("viking", 6, "smoke:friend", "smart")["build"], "name": "A friend", "round": 6})
	err = _expect(mine.begins_with(Replay.build_prefix()) and main.duel(mine, mine) != "", "a duel with your own build was not refused")
	if err != "":
		return _done(main, err)
	err = _expect(main.duel(friend, mine) == "" and main.screen_name == "fight" and main.fight["replay"], "a duel did not open on the fight screen")
	if err != "":
		return _done(main, err)
	var duel_ticks := int(main.fight["result"]["ticks"])
	main.screen.on_key(KEY_SPACE)
	main.screen.finish()
	main.after_fight()
	err = _expect(main.duel(mine, friend) == "" and int(main.fight["result"]["ticks"]) == duel_ticks, "a duel played differently from the other side")
	if err != "":
		return _done(main, err)
	main.screen.on_key(KEY_SPACE)
	main.screen.finish()
	main.after_fight()
	err = _expect(main.screen_name == "end" and main.run["history"].size() == n_hist, "the duel did not go back to the end screen, run untouched")
	if err != "":
		return _done(main, err)
	# Achievements: the run's wins earned First blood, the end screen and
	# the list show them, and they're saved with the roster.
	err = _expect(int(main.run["wins"]) == 0 or Achievements.is_earned(main.profile, "first-blood"), "a win did not earn First blood")
	if err != "":
		return _done(main, err)
	main.open_achievements()
	err = _expect(main.screen_name == "achievements" and main.screen.get_child_count() > 0, "the achievements screen did not build")
	if err != "":
		return _done(main, err)
	main.save_profile()
	err = GoldenCompare.compare(main.profile, main._load_profile(), "saved profile with achievements")
	if err != "":
		return _done(main, err)
	err = _check_stats(main)
	if err != "":
		return _done(main, err)
	err = _check_twist(main)
	if err != "":
		return _done(main, err)
	err = _check_coach()
	if err != "":
		return _done(main, err)
	err = _check_plan(main)
	if err != "":
		return _done(main, err)
	err = _check_contracts()
	if err != "":
		return _done(main, err)
	err = _check_codex()
	if err != "":
		return _done(main, err)
	err = _check_status()
	if err != "":
		return _done(main, err)
	err = _check_nemesis(main)
	if err != "":
		return _done(main, err)
	err = _check_mastery(main)
	if err != "":
		return _done(main, err)
	err = _check_damage(main)
	if err != "":
		return _done(main, err)
	err = _check_access(main)
	if err != "":
		return _done(main, err)
	err = _check_scenarios(main)
	if err != "":
		return _done(main, err)
	err = _check_stand(main)
	if err != "":
		return _done(main, err)
	main.show_screen("title")
	var status: String = main.run["status"]
	var record := "%d-%d-%d" % [main.run["wins"], main.run["losses"], main.run["draws"]]
	main.clear_run()
	err = _expect(main.screen_name == "title" and main.run == null and not FileAccess.file_exists(SAVE), "clearing the run failed")
	if err != "":
		return _done(main, err)

	# The clock: a draft and run left alone play on without you.
	main.start_draft("ui-smoke:2")
	RunClock.skew = 6 * 3600.0
	var away := main.catch_up()
	RunClock.skew = 0.0
	err = _expect(main.draft == null and main.run != null and main.run["status"] != "shopping" and away.size() >= 5,
		"a run left alone did not play to its end: %s" % "; ".join(away))
	if err != "":
		return _done(main, err)
	var away_rounds := int(main.run["round"])
	main.clear_run()
	# The shop's time running out while you're there starts the fight.
	main.new_run("viking", "ui-smoke:3")
	main.run["deadline"] = RunClock.deadline_in(-1)
	main.tick_clock()
	err = _expect(main.screen_name == "fight" and main.run.get("fighting", false) and int(main.run["round"]) == 1 and RunClock.left(main.run) > 60,
		"the shop's time running out did not start the fight")
	if err != "":
		return _done(main, err)
	err = _check_vs_fact(main)
	if err == "":
		err = _check_cry(main)
	if err == "":
		err = _check_challenge_codes(main)
	if err == "":
		err = _check_chronicle(main)
	if err == "":
		err = _check_rivalry(main)
	if err == "":
		err = _check_customs(main)
	if err != "":
		return _done(main, err)
	main.clear_run()

	# Relics: a masterwork's discovery takes the market's place until chosen;
	# full slots refuse more; the quartermaster's reroll is free; selling.
	main.new_run("viking", "ui-smoke:4")
	var r: Dictionary = main.run
	r["gold"] = 40
	r["market"] = Run.RULES["relicMarket"]
	r["relics"] = ["quartermaster"]
	Run.roll_shop(r)
	r["loadout"]["torso"] = {"id": "byrnie", "q": 2}
	r["shop"][0] = "byrnie"
	main.refresh()
	var relic_at: int = r["shop"].size() - 1
	err = _expect(GameData.item(r["shop"][relic_at])["kind"] == "relic", "the top market tier offered no relic")
	if err != "":
		return _done(main, err)
	main.buy(0)
	err = _expect(r["discoveries"].size() == 1 and main.screen.on_key(KEY_2) and r["relics"].size() == 2 and r["discoveries"].is_empty(),
		"a ★★★ masterwork's relic could not be chosen with key 2")
	if err != "":
		return _done(main, err)
	var gold := int(r["gold"])
	main.buy(relic_at)
	main.reroll()
	err = _expect(r["relics"].size() == 2 and int(r["gold"]) == gold, "full relic slots took a relic, or the free reroll cost gold")
	if err != "":
		return _done(main, err)
	main.select_in_shop({"kind": "relic", "id": "quartermaster"})
	main.sell_relic("quartermaster")
	err = _expect(r["relics"].size() == 1 and not r["relics"].has("quartermaster") and main.shop_sel == null, "selling a relic failed")
	if err != "":
		return _done(main, err)
	main.clear_run()

	# Battle orders: issued from the Tactics pane, changed for a refund, then
	# spent by the fight and shown in its log.
	main.new_run("mongol", "ui-smoke:6")
	r = main.run
	r["gold"] = 10
	main.set_shop_tab("tactics")
	main.set_order("night-raid")
	main.set_order("stakes")
	err = _expect(r["order"] == "stakes" and int(r["gold"]) == 10 - int(GameData.order("stakes")["cost"]), "changing a battle order did not refund the old one")
	if err != "":
		return _done(main, err)
	main.start_fight()
	main.screen.finish()
	var lines: Array = Report.log_lines(main.fight["result"])
	err = _expect(r["order"] == null and lines[0]["type"] == "order", "the fight did not spend the battle order, or its log left it out")
	if err != "":
		return _done(main, err)
	main.after_fight()
	main.clear_run()

	# The final champion: ten wins, one more shop, then the fight for the crown.
	main.new_run("knight", "ui-smoke:5")
	while int(main.run["wins"]) < int(Run.RULES["winsToFinish"]):
		Run.record_result(main.run, "win")
	main.refresh()
	err = _expect(main.screen_name == "shop" and Run.champion_round(main.run)["kind"] == "final", "ten wins did not bring the final champion")
	if err != "":
		return _done(main, err)
	main.start_fight()
	main.screen.finish()
	var crowned: bool = main.fight["outcome"] == "win"
	main.after_fight()
	err = _expect(main.screen_name == "end" and main.run["status"] == "won" and main.run["crowned"] == crowned,
		"the final champion did not end the run (crowned should be %s)" % crowned)
	if err != "":
		return _done(main, err)
	main.clear_run()

	# Settle the debate: kit, drafts and a build side, finished synchronously;
	# its debate code runs the same fights again, and a fight from it plays.
	main.lab["n"] = 100
	var kit_build := Builds.iconic_build("viking")
	var build_code := Replay.encode_build({"build": kit_build, "name": "Ragnar"})
	var first = null
	for srcs in [["kit", "kit"], ["drafts", "kit"], ["build", "drafts"]]:
		main.open_lab()
		main.lab["src_a"] = srcs[0]
		main.lab["src_b"] = srcs[1]
		main.lab["build_a"] = null
		main.lab["result"] = null
		main.screen.rebuild()
		if srcs[0] == "build":
			err = _expect(not main.screen._ready_to_run(), "the debate ran with no build for a build side")
			if err != "":
				return _done(main, err)
			err = main.screen._use_code("a", build_code)
			if err != "":
				return _done(main, "debate build code: " + err)
		main.screen._start()
		err = _expect(main.screen.is_running(), "debate (%s) did not start" % [srcs])
		if err != "":
			return _done(main, err)
		main.screen.finish_job()
		var res = main.lab["result"]
		err = _expect(res != null and res["n"] == 100 and res["spec"]["a"]["from"] == srcs[0] and res["bands"].size() == 4,
			"debate (%s) produced no result" % [srcs])
		if err != "":
			return _done(main, err)
		if first == null:
			first = res
	var code := Replay.encode_debate(first["spec"])
	err = main.open_debate_code(code)
	if err == "":
		main.screen.finish_job()
		var again = main.lab["result"]
		err = _expect(again["wins"] == first["wins"] and again["damage"] == first["damage"] and main.lab["src_b"] == "kit",
			"a debate code did not give the same fights")
	if err != "":
		return _done(main, err)
	var ex = first["examples"]["a"] if first["examples"]["a"] != null else first["examples"]["b"]
	err = main.watch_code(main.screen.fight_code(first, int(ex)))
	if err == "":
		var winner: String = main.fight["result"]["winner"]
		err = _expect(main.screen_name == "fight" and winner == ("a" if first["examples"]["a"] == ex else "b"), "a debate's example fight did not play as counted")
	if err != "":
		return _done(main, err)
	main.after_fight()
	err = _expect(main.screen_name == "lab" and main.lab["result"] != null, "watching a debate's fight did not come back to it")
	if err != "":
		return _done(main, err)
	summary.append("run %s in %d rounds (%s, %d buys, %d events taken), a run left alone played %d rounds, relics, a battle order, the final champion, debates (kit, drafts, build, code, watch)" % [
		status, rounds, record, buys, events, away_rounds])
	return _done(main, "")


## The tutorial: the shop's first tip shows and holds the clock, Got it
## moves on to the next and saves, Skip turns them off for good.
static func _check_tips(main: Main) -> String:
	main.tips_on = true
	var before := int(main.run["deadline"])
	main.show_tips()
	if not main.has_tip() or main._tip.tip["id"] != "shop-gold":
		return "the shop's first tip did not show"
	RunClock.skew += 5.0
	main.tick_clock()
	main.close_tip()
	RunClock.skew -= 5.0
	if int(main.run["deadline"]) < before + 5:
		return "the clock did not wait while a tip was open"
	main.show_tips()
	if not main.has_tip() or main._tip.tip["id"] != "shop-market":
		return "Got it did not move on to the next tip"
	main.close_tip(true)
	main.show_tips()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(TIPS))
	if main.has_tip() or main.tips_on or not (saved is Dictionary) or saved.get("off") != true or not saved["seen"].has("shop-gold"):
		return "Skip tips did not turn them off and save"
	main.run["deadline"] = before
	main.save_run()
	return ""


static func _done(main: Main, err: String) -> String:
	main.get_parent().remove_child(main)
	main.free()
	return err
