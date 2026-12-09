extends Screen
## Shop, in three panels that fit the window without scrolling:
##   Market: the shop's items as tiles; click to inspect, button to buy.
##   Loadout: every gear and training slot, plus synergy progress.
##   Inspector: the selected item's details and actions, the tactics, or the
##   scout (who you fight next, and their build).
##   A ★★★ masterwork's discovery takes the market's place until it's chosen.
## Keys: 1-6 buy (1-3 choose a discovery), Z undo a purchase, R reroll, L freeze, U market tier,
## E event, T tactics/item, S scout, F fight.

var _r: Dictionary
## The item pictures on screen, by the same keys as pulse_targets ("shop:2",
## "slot:main", "perk:<id>", "relic:<id>"): where a bought item flies from
## and to (Main.buy).
var icons := {}


func build() -> void:
	_r = main.run
	icons = {}
	if main.compact:
		_build_compact()
		return
	var cols := Ui.hbox(Ui.margin(self, 16), 16)
	_market(Ui.expand(Ui.vbox(cols, 10), 5.4))
	_loadout(Ui.expand(Ui.vbox(cols, 10), 4.0))
	_inspector(Ui.expand(Ui.vbox(cols, 10), 3.6))


func _selected(kind: String, key) -> bool:
	var s = main.shop_sel
	if not (s is Dictionary) or s["kind"] != kind:
		return false
	return s.get({"shop": "i", "slot": "slot", "perk": "id", "relic": "id", "discover": "i", "synergy": "id", "foe": "key"}[kind]) == key


# ── Market ──────────────────────────────────────────────────────────────────

func _market(col: VBoxContainer) -> void:
	var head := Ui.hbox(col, 10)
	Ui.label(head, "Market", "H2", false)
	_tier_chip(head)
	Ui.spacer(head)
	_undo_button(head, false)
	var reroll := Ui.button(head, "Reroll  " + _reroll_price(), main.reroll, "SmallButton")
	reroll.disabled = _r["gold"] < Run.reroll_cost(_r)
	reroll.tooltip_text = "New market items (R)"
	_market_bar(col)
	Ui.rich(col, _income_text(), 13)
	_arena_line(col)
	_plan_progress(col, 13)
	_contract_line(col, 13)
	_champion_card(col)
	_event_card(col)

	# The cards above the grid come and go (champion, event), so the grid
	# scrolls rather than push the column past the window.
	var area := Ui.scroll(col, 0)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _r["discoveries"].is_empty():
		_market_grid(area, 2)
	else:
		_discovery(area, 3)


func _reroll_price() -> String:
	var cost := Run.reroll_cost(_r)
	return "free" if cost == 0 else "%dg" % cost


func _tier_chip(parent: Control) -> void:
	var text := "TIER %d" % int(_r["market"])
	if _r.get("frozen", false):
		text += " · FROZEN"
	Ui.chip(parent, text, Ui.c("muted")).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Freeze and the next market tier (Run.toggle_freeze, Run.upgrade_market).
func _market_bar(parent: Control) -> void:
	var row := Ui.hbox(parent, 8)
	var frozen: bool = _r.get("frozen", false)
	var fz := Ui.button(row, "Unfreeze" if frozen else "Freeze", main.toggle_freeze, "SmallButton")
	fz.tooltip_text = "Keep the offers you leave for next round. Rerolling unfreezes (L)"
	var price = Run.market_price(_r)
	if price != null:
		var up := Ui.button(row, "Market tier %d  %dg" % [int(_r["market"]) + 1, price], main.upgrade_market, "SmallButton")
		up.disabled = _r["gold"] < price
		up.tooltip_text = "Better gear in the market. The price drops 1g each round you wait (U)"
		pulse_targets["tip:tier"] = up
		if _narrow():
			up.text = "Tier %d  %dg" % [int(_r["market"]) + 1, price]
		if not _narrow():
			Ui.label(row, "−1g a round", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		Ui.label(row, "Top market tier", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_drill_button(row)
	if main.compact:
		_undo_button(row, true)


## The last purchase, taken back for its full price until you do anything
## else but buy or change tactics (Run.undo_buy). short: just "Undo".
func _undo_button(parent: Control, short: bool) -> void:
	var u = Run.last_buy(_r)
	if u == null:
		return
	var back := int(u["gold"]) - int(_r["gold"])
	var name: String = GameData.item(u["id"])["name"]
	# A long name would crowd the header: then just "Undo" (the tooltip names it).
	var ub := Ui.button(parent, "Undo" if short or name.length() > 14 else "Undo %s" % name, main.undo_buy, "SmallButton")
	ub.tooltip_text = "Take back the %s: +%dg, and the shop as it was. Until you reroll, sell, fight or do anything else but buy (Z)" % [name, back]
	ub.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A phone narrow enough (under 1000 layout units wide) that the shop's two
## columns can't hold their full labels side by side: shorter ones, with the
## long text in tooltips.
func _narrow() -> bool:
	return main.compact and main.size.x < 1000


## Drill (Run.drill): a level for gold with nothing better to buy.
func _drill_button(row: Control) -> void:
	var d: Dictionary = GameData.const_value("DRILL")
	var level := int(_r.get("drill", 0))
	var top := int(d["maxLevel"])
	var b: Button
	if level >= top:
		b = Ui.button(row, "Drilled %d/%d" % [level, top], func(): pass, "SmallButton")
		b.disabled = true
	else:
		b = Ui.button(row, "Drill %d/%d  %dg" % [level, top, int(d["cost"])], main.drill, "SmallButton")
		b.disabled = int(_r["gold"]) < int(d["cost"])
	b.tooltip_text = "Each level: %s for the rest of the run. Weak for its price: worth it once your gear is ★★★ (D)" % Ui.drill_text(1)
	pulse_targets["tip:drill"] = b


## Next round's income: base, interest, and any streak bonus.
func _income_text() -> String:
	var text := Ui.muted("Next round: +%dg income and " % Run.RULES["goldPerRound"]) + "[b]+%dg interest[/b]" % Run.interest_for(int(_r["gold"]), _r) 		+ Ui.muted(" on what you bank (1 per %dg, max %d)." % [Run.RULES["interestPer"], Run.interest_max(_r)])
	var streak := int(_r["streak"])
	var bonus := Run.streak_bonus(streak)
	if bonus > 0:
		text += " [b]+%dg[/b]" % bonus + Ui.muted(" for your %d-%s streak." % [absi(streak), "win" if streak > 0 else "loss"])
	var plunder: int = Run.relic_econ(_r)["winGold"]
	if plunder > 0:
		text += " [b]+%dg[/b]" % plunder + Ui.muted(" if you win.")
	return text


## The coming fight's battlefield, so the build can answer it.
func _arena_line(parent: Control) -> void:
	var id: String = Arena.arena_for_run(_r)
	# The run's twist (a mutator) says what its battlefield does.
	var mut = _r.get("mutator")
	if Run.mutator_id(mut) != null:
		var m: Dictionary = GameData.mutators()[mut]
		Ui.rich(parent, "[color=%s][b]%s.[/b][/color] %s" % [Ui.hex("gold"), Ui.esc(m["name"]), Ui.muted(Ui.esc(m["desc"]))], 13)
		if m["effect"].get("arena") != null:
			return
	var a: Dictionary = GameData.arenas()[id]
	if not (main.compact and id == "open-field"):
		var line := "[b]Battlefield: %s.[/b] %s" % [Ui.esc(a["name"]), Ui.muted(Ui.esc(a["desc"]))]
		var gear: Array = _weather_gear(id)
		if not gear.is_empty():
			line += Ui.muted(" Supplies for it: ") + Ui.esc(", ".join(PackedStringArray(gear.map(func(s): return s["name"])))) + Ui.muted(".")
		Ui.rich(parent, line, 13)
	_forecast(parent)


## Next round's battlefield, a round ahead: it comes from the run's seed, so
## it's already fixed. On a phone, only when it isn't open field.
func _forecast(parent: Control) -> void:
	var next: String = Arena.arena_for(_r["seed"], int(_r["round"]) + 1, _r.get("mutator"))
	if main.compact and next == "open-field":
		return
	var a: Dictionary = GameData.arenas()[next]
	var l := Ui.rich(parent, Ui.muted("Forecast, round %d: " % (int(_r["round"]) + 1)) + "[b]%s[/b]" % Ui.esc(a["name"])
		+ Ui.muted(". " + a["desc"] if not main.compact else ""), 12 if main.compact else 13)
	l.tooltip_text = "Next round's battlefield is already set: buy for it now, or bank for it."
	l.mouse_filter = Control.MOUSE_FILTER_PASS


## Battle supplies made for a battlefield (weather gear).
static func _weather_gear(arena_id: String) -> Array:
	return GameData.supplies().values().filter(func(s): return s.get("arena") == arena_id)


func _market_grid(col: Control, columns: int) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8 if main.compact else 10)
	grid.add_theme_constant_override("v_separation", 8 if main.compact else 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	pulse_targets["tip:market"] = grid
	# Sold offers take one thin line under the rest, so what's left has the
	# room (a 5-slot market is mostly sold by the end of a round).
	var sold: Array = []
	for i in _r["shop"].size():
		if _r["shop"][i] == null:
			sold.append(i + 1)
		else:
			_market_tile(grid, i)
	# A full market's rows share the column; fewer offers keep their size.
	var full: bool = _r["shop"].count(null) == 0
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL if full else Control.SIZE_FILL
	for t in grid.get_children():
		if not full:
			t.size_flags_vertical = Control.SIZE_FILL
	if sold.size() == _r["shop"].size():
		var l := Ui.label(grid, "Sold out. Reroll for new offers, or fight.", "Muted")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not sold.is_empty():
		var line := Ui.label(col, "Sold: " + ", ".join(sold.map(func(n): return str(n))), "SmallMuted", false)
		line.tooltip_text = "Offers bought this round. Reroll to fill the market again."


func _market_tile(grid: GridContainer, i: int) -> void:
	var tile := ClickCard.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_child(tile)
	var id = _r["shop"][i]
	if id == null:
		tile.dimmed = true
		tile.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var l := Ui.label(tile, "Sold", "Muted")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var p: Dictionary = Run.preview_buy(_r, i)
	var it: Dictionary = p["item"]
	tile.selected = _selected("shop", i)
	if it["kind"] == "relic":
		tile.accent = Ui.c("gold")
	tile.tooltip_text = Ui.item_tooltip(it)
	# Against what it would replace or upgrade (Compare): hover, or hold on a phone.
	var held = _r["loadout"].get(it["slot"]) if it["slot"] not in ["perk", "relic"] else null
	if held != null and p["action"] in ["replace", "upgrade"]:
		var vs := Compare.text(GameData.item(held["id"]), int(held["q"]), it, int(p.get("toQ", 1)) if p["action"] == "upgrade" else 1)
		if vs != "":
			tile.tooltip_text = vs + "\n\n" + tile.tooltip_text
	tile.pressed.connect(func(): main.select_in_shop({"kind": "shop", "i": i}))
	# Snug, so three rows of offers fit a 720-pixel window.
	tile.set_padding(12, 6)
	var v := Ui.vbox(tile, 2)
	var top := Ui.hbox(v, 6)
	Ui.label(top, "%d · %s" % [i + 1, Ui.slot_label(it["slot"]).to_upper()], "Tag", false)
	Ui.spacer(top)
	Ui.label(top, "%dg" % int(p["cost"]), "Gold", false)
	var head := Ui.hbox(v, 10)
	var icon := ItemIcon.new(it, 1, 38.0)
	head.add_child(icon)
	icons["shop:%d" % i] = icon
	var nv := Ui.expand(Ui.vbox(head, 1))
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := Ui.label(nv, it["name"], "H3", false)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	_tier_line(nv, it)
	var d := _synergy_delta(i)
	var answers := _answers(it)
	var planned := _planned(it["id"])
	if planned:
		tile.accent = Ui.c("side_b")
	var line := _summary(it)
	var info := Ui.label(v, line, "SmallMuted")
	info.max_lines_visible = 2 if d["on"].is_empty() and d["off"].is_empty() and not d["gear"] and not answers and not planned and not main.compact else 1
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if d["gear"] or not d["on"].is_empty() or not d["off"].is_empty() or answers or planned:
		var pills := HFlowContainer.new()
		pills.add_theme_constant_override("h_separation", 4)
		pills.add_theme_constant_override("v_separation", 4)
		v.add_child(pills)
		if planned:
			var pc := Ui.chip(pills, "◆ Planned", Ui.c("side_b"))
			pc.tooltip_text = "On your plan for the %s (set in the Armory)." % GameData.warrior(_r["warriorId"])["name"]
			pc.mouse_filter = Control.MOUSE_FILTER_PASS
		if answers:
			var c := Ui.chip(pills, "★ Answers last fight", Ui.c("gold"))
			c.tooltip_text = main.coach["text"]
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		_stat_chips(pills, d)
		for s in d["on"]:
			Ui.chip(pills, "+ " + s, Ui.c("win"))
		for s in d["off"]:
			Ui.chip(pills, "− " + s, Ui.c("loss"))
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grow)
	var b := Ui.button(v, _action_text(p), func(): main.buy(i), "SmallButton")
	b.disabled = _r["gold"] < p["cost"] or _full(p)
	b.tooltip_text = "Key %d" % (i + 1)


## Whether the item is on the run's warrior's plan (BuildPlan) and not yet held.
func _planned(id: String) -> bool:
	return main.plan_for(_r["warriorId"]).has(id) and not BuildPlan.holds(_r, id)


## One line on the plan, if there is one: what's still missing and its
## price, or that it's done.
func _plan_progress(parent: Control, size: int) -> void:
	var plan: Array = main.plan_for(_r["warriorId"])
	if plan.is_empty():
		return
	var p := BuildPlan.progress(_r, plan)
	var blue := Ui.hex("side_b")
	var text := ""
	if p["missing"].is_empty():
		text = "[color=%s][b]◆ Plan complete.[/b][/color] %s" % [blue, Ui.muted("Everything on it is yours; upgrade it or plan further in the Armory.")]
	else:
		var names: Array = BuildPlan.sorted(p["missing"]).map(func(id):
			return GameData.item(id)["name"] + (" (tier %d)" % int(GameData.item(id)["tier"]) if p["later"].has(id) else ""))
		text = "[color=%s][b]◆ Plan %d/%d[/b][/color]  %s" % [blue, p["have"].size(), plan.size(),
			Ui.muted("still to buy: ") + Ui.esc(", ".join(PackedStringArray(names))) + Ui.muted(" · %dg" % int(p["gold"])) ]
	var l := Ui.rich(parent, text, size)
	l.tooltip_text = "Your plan for the %s, from the Armory. Prices are for ★ items; a later tier needs a better market first." % GameData.warrior(_r["warriorId"])["name"]
	l.mouse_filter = Control.MOUSE_FILTER_PASS


## The run's contract (Contracts): its goal, its pay, and how it stands.
func _contract_line(parent: Control, size: int) -> void:
	var c := Contracts.for_run(_r)
	if c.is_empty():
		return
	var st := Contracts.status(c, _r)
	var state := ""
	if st["done"]:
		state = "[color=%s][b]✓ met[/b][/color]" % Ui.hex("win") + Ui.muted(", paid when the run ends")
	elif st["broken"]:
		state = "[color=%s]✗ %s[/color]" % [Ui.hex("muted"), Ui.esc(st["progress"])]
	else:
		state = Ui.muted(Ui.esc(st["progress"]))
	var l := Ui.rich(parent, "[color=%s][b]Contract: %s.[/b][/color] %s %s  %s" % [Ui.hex("gold"), Ui.esc(c["name"]),
		Ui.esc(c["text"]), Ui.muted("+%d mastery XP ·" % int(c["xp"])), state], size)
	l.tooltip_text = "%s\nOptional: a goal for this run, paid in %s mastery XP when the run ends. Missing it costs nothing." % [c["text"], GameData.warrior(_r["warriorId"])["name"]]
	l.mouse_filter = Control.MOUSE_FILTER_PASS


## A selected item's plan button: on the plan, or add it.
func _plan_button(box: Control, id: String) -> void:
	var on: bool = main.plan_for(_r["warriorId"]).has(id)
	var b := Ui.button(box, "◆ On your plan  ✕" if on else "◆ Add to plan", func(): main.toggle_plan(id, _r["warriorId"]), "SmallButton")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.tooltip_text = "Take it off your plan." if on else "Put it on your %s plan: the market marks it while you don't have it." % GameData.warrior(_r["warriorId"])["name"]
	if on:
		b.add_theme_color_override("font_color", Ui.c("side_b"))


## Whether an offer answers what beat you last fight (Main.coach).
func _answers(it: Dictionary) -> bool:
	var c: Dictionary = main.coach
	if c.is_empty() or c.get("seed") != _r["seed"] or int(c["round"]) != int(_r["round"]) - 1:
		return false
	return FightInsight.answers(c["wants"], it, Run.to_build(_r))


## Training or relic slots full: the item can't be had until one is sold.
static func _full(p: Dictionary) -> bool:
	return p["action"] == "perks-full" or p["action"] == "relics-full"


## A pending discovery's free relics (Run.pick_discovery), from a ★★★
## masterwork or a champion, in the market's place.
func _discovery(col: Control, columns: int) -> void:
	var d: Dictionary = _r["discoveries"][0]
	var head := Ui.hbox(col, 8)
	var why := ""
	var spoils: bool = d["reason"] == "spoils"
	if spoils:
		why = "[b]Spoils of war![/b] You beat the %s: take a piece of their gear at half price." % Ui.esc(GameData.warrior(d["from"])["name"])
	elif d["reason"] == "champion":
		why = "[b]You beat %s:[/b] their spoils include a relic. Take one, free." % Ui.esc(GameData.champions()[d["from"]]["name"])
	elif d["reason"] == "gift":
		var gq: int = int(d["qs"][0]) if d.has("qs") else 1
		why = "[b]A gift from %s![/b] Their %s %s, free: take it, or leave it." % [Ui.esc(main.partner_name()), Ui.esc(GameData.item(d["options"][0])["name"]), Describe.stars(gq)]
	else:
		why = "[b]Masterwork![/b] Your %s %s earns a relic. Take one, free." % [Ui.esc(GameData.item(d["from"])["name"]), Describe.stars(3)]
	var t := Ui.rich(head, why, 14)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skip := Ui.button(head, "Skip", main.skip_discovery, "SmallButton")
	skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip.tooltip_text = "Let it go, and back to the market"
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8 if main.compact else 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	pulse_targets["tip:discovery"] = grid
	var options: Array = d["options"]
	for i in options.size():
		var p := Run.preview_item(_r, options[i])
		var it: Dictionary = p["item"]
		var tile := ClickCard.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.accent = Ui.c("gold")
		tile.selected = _selected("discover", i)
		tile.tooltip_text = Ui.item_tooltip(it)
		tile.pressed.connect(func(): main.select_in_shop({"kind": "discover", "i": i}))
		grid.add_child(tile)
		var v := Ui.vbox(tile, 4)
		var top := Ui.hbox(v, 6)
		var cost := Run.discovery_cost(d, i)
		Ui.label(top, "%d · %s" % [i + 1, Ui.slot_label(it["slot"]).to_upper()], "Tag", false)
		Ui.spacer(top)
		Ui.label(top, "%dg" % cost if cost > 0 else "free", "Gold", false)
		var pic := Ui.hbox(v, 10)
		var icon := ItemIcon.new(it, 1, 40.0 if main.compact else 52.0)
		pic.add_child(icon)
		icons["discover:%d" % i] = icon
		# Desktop's three narrow columns: the name under the icon, with the
		# card's width, so it doesn't break mid-word beside it.
		var name := Ui.label(v if columns >= 3 and not main.compact else pic, it["name"], "H3")
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ui.label(v, it["effect"] if it.has("effect") else _summary(it), "SmallMuted")
		if p["action"] == "replace":
			Ui.label(v, "Replaces your %s" % GameData.item(p["replaces"]["id"])["name"], "SmallMuted")
		if not main.compact:
			var note := Ui.label(v, it.get("note", ""), "Note")
			note.max_lines_visible = 3
			note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var grow := Control.new()
		grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(grow)
		var b := Ui.button(v, "Relics full" if _full(p) else ("Take  %dg" % cost if cost > 0 else "Take"), func(): main.pick_discovery(i), "SmallButton")
		b.disabled = _full(p) or int(_r["gold"]) < cost
		b.tooltip_text = "Sell a relic first" if _full(p) else ("You need %dg more" % (cost - int(_r["gold"])) if int(_r["gold"]) < cost else "Key %d" % (i + 1))


## "Tier 2 · Bleed": what the frame's color means, and the item's
## signature effect (the badge), if it has one.
func _tier_line(parent: Control, it: Dictionary) -> void:
	var text := "Relic" if it["kind"] == "relic" else "Tier %d" % int(it.get("tier", 1))
	var eff := _effect_name(it)
	if eff != "":
		text += " · " + eff
	var l := Ui.label(parent, text, "Tag", false)
	var col := ItemIcon.tier_color(it)
	l.add_theme_color_override("font_color", col.lightened(0.2) if UiTheme.P == UiTheme.DARK else col.darkened(0.3))


## The name of an item's signature effect, or "".
static func _effect_name(it: Dictionary) -> String:
	for sig in GameData.const_value("SIGNATURES"):
		if it.has(sig["key"]):
			return sig["name"]
	return ""


## One line about an item: its first describeItem group.
static func _summary(it: Dictionary) -> String:
	if it["slot"] == "perk" or it["slot"] == "relic":
		return it["effect"]
	var g := Describe.describe_item(it).split(" | ")
	if it["slot"] in ["head", "torso", "arms", "legs", "shield"]:
		return g[0]
	return "%s · %s" % [g[1], g[0]]


static func _action_text(p: Dictionary) -> String:
	match p["action"]:
		"learn":
			return "Learn"
		"take":
			return "Take"
		"relics-full":
			return "Relics full"
		"upgrade":
			return "Upgrade to %s" % Describe.stars(p["toQ"])
		"replace":
			return "Swap (+%dg back)" % p["refund"]
		"perks-full":
			return "Training full"
	return "Buy"


## What buying shop slot i would change against what you hold:
##   on / off: labels of the synergies it switches on or takes up a
##     breakpoint, and of those it drops or takes down one (as they'd be after).
##   gear: true for weapons, armor and shields, which have the next three.
##   offense / defense: relative change in damage dealt per tick, and in
##     damage kept off (taken before / taken after), against every warrior's
##     iconic kit (GearValue.strength, what the bots shop by). 0.05 = +5%.
##   kg: change in what you carry.
func _synergy_delta(i: int) -> Dictionary:
	var out := {"on": [], "off": [], "gear": false, "offense": 0.0, "defense": 0.0, "kg": 0.0}
	var build := Run.to_build(_r)
	var before := _tiers(build)
	var trial: Dictionary = _r.duplicate(true)
	trial["gold"] = 1 << 40
	if not Run.buy(trial, i)["ok"]:
		return out
	var after := Run.to_build(trial)
	for s in Fighter.build_synergies(after):
		var was := int(before.get(s["id"], 0))
		if int(s["tier"]) > was:
			out["on"].append(Ui.synergy_label(s))
		elif int(s["tier"]) < was:
			out["off"].append(Ui.synergy_label(s) if int(s["tier"]) > 0 else s["name"])
	var it := GameData.item(_r["shop"][i])
	if it["kind"] in ["weapon", "armor", "shield"]:
		out["gear"] = true
		var now := GearValue.strength(_r["loadout"], _r["warriorId"])
		var next := GearValue.strength(trial["loadout"], _r["warriorId"])
		out["offense"] = next[0] / now[0] - 1 if now[0] > 0 else (1.0 if next[0] > 0 else 0.0)
		out["defense"] = now[1] / next[1] - 1 if next[1] > 0 else 0.0
		out["kg"] = Fighter.derive(after).weight - Fighter.derive(build).weight
	return out


## Offense and defense changes under this (1%) don't show.
const DELTA_MIN := 0.01


## The ▲/▼ chips for an offer's offense and defense ("▲ Offense 12%"), or
## one muted "No gain" when a piece of gear changes neither.
func _stat_chips(parent: Control, d: Dictionary) -> void:
	if not d["gear"]:
		return
	var any := false
	for key in ["offense", "defense"]:
		var x: float = d[key]
		if absf(x) < DELTA_MIN:
			continue
		any = true
		var chip := Ui.chip(parent, "%s %s %d%%" % ["▲" if x > 0 else "▼", key.capitalize(), roundi(absf(x) * 100)], Ui.c("win" if x > 0 else "loss"))
		chip.tooltip_text = _delta_tip()
	if not any:
		Ui.chip(parent, "No gain", Ui.c("muted")).tooltip_text = _delta_tip()


static func _delta_tip() -> String:
	return "Against what you hold now. Offense: damage you deal each tick; defense: damage you keep off. Both against every warrior's iconic kit, by how much of a fight is spent at each range (what rival bots shop by). Synergies and training aren't counted."


## "Offense +12%, defense −3% against what you hold; +2.5 kg."
func _delta_line(d: Dictionary) -> String:
	var parts: Array = []
	for key in ["offense", "defense"]:
		var x: float = d[key]
		if absf(x) >= DELTA_MIN:
			parts.append("%s %s%d%%" % [key.capitalize() if parts.is_empty() else key, "+" if x > 0 else "−", roundi(absf(x) * 100)])
	var text := ("No gain in offense or defense" if parts.is_empty() else ", ".join(parts)) + " against what you hold"
	if absf(d["kg"]) >= 0.05:
		text += "; %s%s kg" % ["+" if d["kg"] > 0 else "−", Ui.to_fixed(absf(d["kg"]), 1)]
	return text + "."


## Synergy id -> breakpoints reached.
func _tiers(build: Dictionary) -> Dictionary:
	var out := {}
	for s in Fighter.build_synergies(build):
		out[s["id"]] = int(s["tier"])
	return out


# ── Loadout ─────────────────────────────────────────────────────────────────

func _loadout(col: VBoxContainer) -> void:
	var w := GameData.warrior(_r["warriorId"])
	var build := Run.to_build(_r)
	var fighter := Fighter.derive(build)
	var head := Ui.hbox(col, 10)
	Ui.label(head, "Your %s" % w["name"], "H2", false)
	Ui.spacer(head)
	var weight := Ui.chip(head, "%s kg · stamina ×%s" % [Ui.to_fixed(fighter.weight, 1), Ui.to_fixed(fighter.weight_mult, 2)], Ui.c("muted"))
	weight.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weight.tooltip_text = "What you carry. Heavier kit makes every action cost more stamina.\n%s: %s" % [w["passive"]["name"], w["passive"]["desc"]]

	_loadout_body(col)


## Slots on the paper doll's left (what they hold) and right (what they
## wear).
const DOLL_LEFT := ["ranged", "long", "main", "dagger", "shield"]
const DOLL_RIGHT := ["head", "torso", "arms", "legs"]


## The paper doll: your warrior in the gear they carry, what they hold on
## the left and what they wear on the right, so a buy shows on them. Select
## a weapon and they hold it. Training and relics in a row below.
func _loadout_body(col: Control) -> void:
	var build := Run.to_build(_r)
	var doll := Ui.hbox(col, 8)
	var left := Ui.vbox(doll, 6)
	var mid := Ui.expand(Ui.vbox(doll, 0))
	var right := Ui.vbox(doll, 6)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	for side in [[left, DOLL_LEFT], [right, DOLL_RIGHT]]:
		for slot in side[1]:
			var e = _r["loadout"].get(slot)
			_doll_tile(side[0], Ui.slot_label(slot), null if e == null else GameData.item(e["id"]), 0 if e == null else int(e["q"]),
				_selected("slot", slot), {"kind": "slot", "slot": slot}, "slot:" + slot)
	# The figure, in a rounded window onto the field.
	var frame := Ui.panel()
	frame.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("card"), Ui.c("line"), 10, 1, 0, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(110 if not main.compact else 150, 0)
	mid.add_child(frame)
	var fig := FightStage.new()
	frame.add_child(fig)
	var held := ""
	var sel = main.shop_sel
	if sel is Dictionary and sel["kind"] == "slot" and sel["slot"] in ["ranged", "long", "main", "dagger"] and _r["loadout"].get(sel["slot"]) != null:
		held = _r["loadout"][sel["slot"]]["id"]
	fig.trims = {"a": Mastery.trim(main.records, _r["warriorId"])}
	fig.show_one(build, held, "noon")
	pulse_targets["doll"] = frame

	var extras := GridContainer.new()
	extras.columns = int(Run.RULES["maxPerks"]) + int(Run.RULES["maxRelics"])
	extras.add_theme_constant_override("h_separation", 6)
	col.add_child(extras)
	for k in Run.RULES["maxPerks"]:
		var id = _r["perks"][k] if k < _r["perks"].size() else null
		_doll_tile(extras, "Training", null if id == null else GameData.item(id), 1,
			id != null and _selected("perk", id), null if id == null else {"kind": "perk", "id": id}, "perk:%s" % id, true)
	for k in Run.RULES["maxRelics"]:
		var id = _r["relics"][k] if k < _r["relics"].size() else null
		_doll_tile(extras, "Relic", null if id == null else GameData.item(id), 1,
			id != null and _selected("relic", id), null if id == null else {"kind": "relic", "id": id}, "relic:%s" % id, true)
	if int(_r.get("drill", 0)) > 0:
		Ui.rich(col, "[b]Drill level %d:[/b] " % int(_r["drill"]) + Ui.muted(Ui.drill_text(int(_r["drill"])) + "."), 13)

	if main.compact:
		_synergy_chips(col, build)
		return
	Ui.label(col, "Synergies", "H3")
	# On desktop the panel doesn't scroll, so a long list scrolls on its own.
	var list := Ui.scroll(col, 6)
	# What counts now: those on, and those one more piece would turn on. The
	# rest go in one line, named in its tooltip.
	var rest: Array = []
	for s in Fighter.build_synergies(build):
		if not s["active"] and int(s["need"]) - int(s["have"]) > 1:
			rest.append(s)
			continue
		var row := Ui.hbox(list, 8)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var gives: String = s["effect"]
		if s["tiers"].size() > 1:
			gives = "".join(s["tiers"].map(func(t): return "\n  %d: %s" % [int(t["need"]), t["effect"]]))
		row.tooltip_text = "%s\nNeeds: %s\nGives: %s" % [s["name"], s["req"], gives]
		var n := Ui.label(row, ("✓ " if s["active"] else "") + Ui.synergy_label(s), "Small", false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if s["active"]:
			n.add_theme_color_override("font_color", Ui.c("win"))
		row.add_child(Pips.new(mini(s["have"], s["need"]), s["need"], Ui.c("win"), 9))
		var eff := Ui.label(list, s["effect"], "SmallMuted")
		eff.visible = s["active"]
	if not rest.is_empty():
		var more := Ui.label(list, "%d more further off" % rest.size(), "SmallMuted", false)
		more.mouse_filter = Control.MOUSE_FILTER_PASS
		more.tooltip_text = "
".join(rest.map(func(x): return "%s (%d/%d): %s" % [x["name"], int(x["have"]), int(x["need"]), x["req"]]))


## Phone: the synergies as small chips (name and progress); tapping one
## shows what it needs and gives in the details card.
func _synergy_chips(col: Control, build: Dictionary) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	col.add_child(flow)
	var tag := Ui.label(flow, "SYNERGIES", "Tag", false)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for s in build_synergies_sorted(build):
		var chip := ClickCard.new()
		chip.set_padding(10, 5)
		chip.selected = _selected("synergy", s["id"])
		flow.add_child(chip)
		var row := Ui.hbox(chip, 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n := Ui.label(row, ("✓ " if s["active"] else "") + s["name"], "Small", false)
		if s["active"]:
			n.add_theme_color_override("font_color", Ui.c("win"))
		var pips := Pips.new(mini(s["have"], s["need"]), s["need"], Ui.c("win"), 8)
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pips)
		var sel := {"kind": "synergy", "id": s["id"]}
		chip.pressed.connect(func(): main.select_in_shop(sel))
		pulse_targets["synergy:" + str(s["id"])] = chip


## Active synergies first.
func build_synergies_sorted(build: Dictionary) -> Array:
	var list := Fighter.build_synergies(build)
	return list.filter(func(s): return s["active"]) + list.filter(func(s): return not s["active"])


## The slot a tile's key names ("slot:head", "foe:slot:main", "perk:<id>",
## "relics:<id>"), for an empty slot's picture.
static func _slot_of(key: String) -> String:
	var parts := key.split(":")
	for i in parts.size():
		if parts[i] == "slot" and i + 1 < parts.size():
			return parts[i + 1]
		if parts[i] in ["perk", "perks"]:
			return "perk"
		if parts[i] in ["relic", "relics"]:
			return "relic"
	return ""


## A slot on the paper doll. On a phone, with the pane to itself: the
## picture with the slot and name beside it (_slot_tile). On desktop, in the
## narrow column: the picture over its name, the slot's name if empty.
## small: the row of training and relics, five across.
func _doll_tile(parent: Control, label: String, it, q: int, selected: bool, sel, key: String, small := false) -> void:
	if main.compact and not small:
		_slot_tile(parent, label, it, q, selected, sel, key)
		parent.get_child(parent.get_child_count() - 1).custom_minimum_size.x = 168
		return
	var tile := ClickCard.new()
	tile.set_padding(5, 5)
	tile.custom_minimum_size.x = 56 if small else 84
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tile)
	var v := Ui.vbox(tile, 2)
	var icon := ItemIcon.new(it, q, 34.0 if small else 40.0, _slot_of(key))
	v.add_child(icon)
	var n := Ui.label(v, label if it == null else it["name"], "Tag" if it == null else "Small", false)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.add_theme_font_size_override("font_size", 11)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.custom_minimum_size.x = 46 if small else 70
	if it == null:
		tile.dimmed = true
		tile.mouse_default_cursor_shape = Control.CURSOR_ARROW
		tile.tooltip_text = "%s: empty" % label
		return
	icons[key] = icon
	tile.selected = selected
	if it["kind"] == "relic":
		tile.accent = Ui.c("gold")
	tile.tooltip_text = "%s\n%s" % [label, Ui.item_tooltip(it, q)]
	tile.pressed.connect(func(): main.select_in_shop(sel))
	pulse_targets[key] = tile


## A loadout (or scouted) slot: the item's picture, the slot and its name.
## The stars are on the picture.
func _slot_tile(grid: Control, label: String, it, q: int, selected: bool, sel, key: String) -> void:
	var tile := ClickCard.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.set_padding(8, 6)
	grid.add_child(tile)
	var row := Ui.hbox(tile, 8)
	var icon := ItemIcon.new(it, q, 36.0 if main.compact else 42.0, _slot_of(key))
	row.add_child(icon)
	var v := Ui.expand(Ui.vbox(row, 0))
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.label(v, label.to_upper(), "Tag", false)
	if it == null:
		tile.dimmed = true
		tile.mouse_default_cursor_shape = Control.CURSOR_ARROW
		Ui.label(v, "empty", "SmallMuted", false)
		return
	icons[key] = icon
	tile.selected = selected
	if it["kind"] == "relic":
		tile.accent = Ui.c("gold")
	tile.tooltip_text = Ui.item_tooltip(it, q)
	tile.pressed.connect(func(): main.select_in_shop(sel))
	var n := Ui.label(v, it["name"], "Small")
	n.max_lines_visible = 2
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pulse_targets[key] = tile


# ── Inspector ───────────────────────────────────────────────────────────────

# ── Scout ───────────────────────────────────────────────────────────────────
# Who you fight next and the build they bring (Main.scout), as the fight will
# meet it, after TFT's look at an opponent's board.

## Their name and seat, and how your last meeting went.
func _scout_head(box: Control) -> void:
	var opp: Dictionary = main.scout()
	var w := GameData.warrior(opp["warriorId"])
	var row := Ui.hbox(box, 10)
	row.add_child(Ui.token(opp["warriorId"], 40))
	var v := Ui.expand(Ui.vbox(row, 0))
	var champ = Run.champion_round(_r)
	if champ != null:
		Ui.label(v, GameData.champions()[champ["id"]]["name"], "H3")
		Ui.label(v, ("The final champion, a %s" if champ["kind"] == "final" else "A champion, a %s") % w["name"], "SmallMuted")
	else:
		var seat := str(opp.get("seat", ""))
		if opp.has("ghost"):
			Ui.label(v, Main.opponent_name(opp), "H3")
			if opp["ghost"].get("self", false):
				Ui.label(v, "Your best crowned run, back as it was in round %d. Beat your own best" % int(_r["round"]), "SmallMuted").add_theme_color_override("font_color", Ui.c("gold"))
			else:
				Ui.label(v, "A ghost: another player's build from round %d, as they fought with it" % int(_r["round"]), "SmallMuted")
		elif opp.get("rival") is Dictionary:
			# A rival bot: their name and style, and whether they're your nemesis.
			var rv: Dictionary = opp["rival"]
			var nem: bool = rv.get("nemesis", false)
			var st: Dictionary = GameData.rival_styles().get(rv.get("style"), {})
			var h := Ui.label(v, "%s%s · %s" % ["Nemesis " if nem else "", rv["name"], w["name"]], "H3")
			if nem:
				h.add_theme_color_override("font_color", Ui.c("loss"))
				Ui.label(v, "Beat them to settle the score. They shop a round ahead of the others.", "SmallMuted")
			if not st.is_empty():
				var sl := Ui.rich(v, "[b]%s.[/b] %s" % [st["name"], st["desc"]], 12)
				sl.tooltip_text = "Each rival shops and fights in a style of their own."
			Ui.label(v, _met_text(opp["warriorId"]), "SmallMuted")
		else:
			Ui.label(v, ("Rival %s · %s" % [seat.substr(1), w["name"]]) if seat != "" else w["name"], "H3")
			Ui.label(v, _met_text(opp["warriorId"]), "SmallMuted")
	var drill := int(opp["build"].get("drill", 0))
	if drill > 0:
		Ui.label(v, "Drill level %d: %s" % [drill, Ui.drill_text(drill)], "SmallMuted")


## "Last met in round 2: you won." Rivals only; champions are met once.
func _met_text(warrior_id: String) -> String:
	var last = null
	for h in _r["history"]:
		if h.get("opponent") == warrior_id and not h.has("champion"):
			last = h
	if last == null:
		return "You haven't met yet."
	var how: String = {"win": "you won", "loss": "you lost"}.get(last["outcome"], "a draw")
	return "Last met in round %d: %s. They've shopped since." % [int(last["round"]), how]


## A Duo round (Duo): the pair, which of them you face (not a champion:
## they're yours), and your partner, who takes the other.
func _duo_panel(box: Control, compact: bool) -> void:
	if not main.is_duo():
		return
	var d: Dictionary = main.duo_round()
	var face: int = d["face"]
	var choose: bool = d["choose"]
	var lobby: bool = main.is_duo_lobby()
	var champ := Run.champion_round(_r) != null
	if Duo.is_relay(_r):
		_relay_panel(box, d, compact, champ)
		return
	var card := Ui.card(box, "Card", 4 if compact else 6)
	var tag_text: String
	if champ:
		tag_text = ("THE CHAMPION FACES EACH OF YOU" if lobby else "THE CHAMPION IS YOURS") if not compact else "THE CHAMPION"
	elif not lobby:
		tag_text = "PICK YOUR FOE" if compact else "THEIR PAIR · CHOOSE WHOM YOU FACE"
	elif d["served"]:
		tag_text = "THE MATCHUP"
	elif d["home"]:
		tag_text = "YOUR PAIR CHOOSES" if compact else "THEIR PAIR · YOUR PAIR CHOOSES WHOM YOU FACE"
	else:
		tag_text = "THEY CHOOSE" if compact else "THEIR PAIR · THEY CHOOSE THE MATCHUP THIS ROUND"
	# The heading, with Gift… and Say… beside it, where they're seen.
	var head := Ui.hbox(card, 6)
	var tag := Ui.label(head, tag_text, "Tag", false)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.clip_text = true
	_gift_button(head)
	_say_button(head)
	tag.tooltip_text = "Two duels a round: you against one, your partner against the other. 2–0 wins the round; a split goes to the pair with more blood left." + \
		("\nIn a Duo lobby the pairs take turns choosing the matchup." if lobby else "")
	if not (champ and lobby):
		var row := Ui.hbox(card, 6)
		for i in 2:
			var opp: Dictionary = d["pair"][i]
			var tile := ClickCard.new()
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.selected = i == face
			tile.dimmed = not choose and i != face
			tile.set_padding(6, 4)
			row.add_child(tile)
			var h := Ui.hbox(tile, 6)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(Ui.token(opp["warriorId"], 24 if compact else 28))
			var v := Ui.expand(Ui.vbox(h, 0))
			var c = opp.get("champion")
			var who: String = Ui.champion_who(c["id"]) if c is Dictionary else GameData.warrior(opp["warriorId"])["name"]
			if opp.has("player"):
				who = "%s’s %s" % [opp["player"], who]
			elif opp.get("ghost") is Dictionary and opp["ghost"].get("name") != null:
				who = "%s’s %s" % [opp["ghost"]["name"], who]
			Ui.label(v, who, "Small", false).clip_text = true
			Ui.label(v, "You" if i == face else "Your partner", "Tag", false)
			tile.tooltip_text = "A player: their gear shows when the round is paired." if opp.has("player") else \
				"%s: %s" % [GameData.warrior(opp["warriorId"])["name"], Ui.gear_list(opp["build"]).replace("[b]", "").replace("[/b]", "")]
			if choose:
				tile.pressed.connect(func(): main.set_duo_face(i))
	_ping_lines(card, compact)
	var partner: Dictionary = d["partner"]
	var other: Dictionary = d["pair"][1 - face]
	var pr := Ui.hbox(card, 8)
	pr.add_child(Ui.token(partner["warriorId"], 24 if compact else 28))
	var pv := Ui.expand(Ui.vbox(pr, 0))
	var pname: String = "%s’s %s" % [partner["player"], GameData.warrior(partner["warriorId"])["name"]] if partner.has("player") else "the " + GameData.warrior(partner["warriorId"])["name"]
	var takes := "faces the champion too" if champ and lobby else "takes the %s" % GameData.warrior(other["warriorId"])["name"]
	Ui.label(pv, "Your partner, %s, %s" % [pname, takes], "Small")
	if partner.has("player") and not d.get("served", true):
		Ui.label(pv, "A player: their gear shows when the round is paired.", "SmallMuted")
	else:
		Ui.rich(pv, Ui.gear_list(partner["build"]), 12)
	_team_lines(card, d, compact)
	_gift_row(card)


## A relay round (Duo.relay_lineups, Duo.lobby_relay): their pair in the
## order they come (a champion first; in a lobby, their order is theirs to
## choose and shows when the round is served), and your choice of who of
## you goes first (in a lobby, either of you chooses, until you're ready).
func _relay_panel(box: Control, d: Dictionary, compact: bool, champ: bool) -> void:
	var face: int = d["face"]
	var lobby: bool = main.is_duo_lobby()
	var hidden: bool = lobby and not champ and not d.get("served", true)
	var choose: bool = d.get("choose", true)
	var card := Ui.card(box, "Card", 4 if compact else 6)
	var head := Ui.hbox(card, 6)
	var tag_text := "RELAY"
	if not compact:
		tag_text = "RELAY · THE CHAMPION LEADS" if champ else ("RELAY · THEIR PAIR · THEY CHOOSE THEIR ORDER" if hidden else "RELAY · THEIR PAIR, IN ORDER")
	var tag := Ui.label(head, tag_text, "Tag", false)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.clip_text = true
	_gift_button(head)
	_say_button(head)
	tag.tooltip_text = "One duel at a time: the winner stays in, with the blood and wounds the duel left, against the other pair's next fighter. A draw takes both out. The pair with someone standing wins the round." + 		("
Each pair chooses who of it goes first, not told the other's order until the round is paired." if lobby else "")
	var row := Ui.hbox(card, 6)
	for i in 2:
		var opp: Dictionary = d["pair"][i]
		var tile := PanelContainer.new()
		tile.theme_type_variation = "Card"
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tile)
		var h := Ui.hbox(tile, 6)
		h.add_child(Ui.token(opp["warriorId"], 24 if compact else 28))
		var v := Ui.expand(Ui.vbox(h, 0))
		var c = opp.get("champion")
		var who: String = Ui.champion_who(c["id"]) if c is Dictionary else GameData.warrior(opp["warriorId"])["name"]
		if opp.has("player"):
			who = "%s’s %s" % [opp["player"], who]
		elif opp.get("ghost") is Dictionary and opp["ghost"].get("name") != null:
			who = "%s’s %s" % [opp["ghost"]["name"], who]
		Ui.label(v, who, "Small", false).clip_text = true
		Ui.label(v, "?" if hidden else ("First" if i == 0 else "Second"), "Tag", false)
		tile.tooltip_text = "A player: their gear shows when the round is paired." if opp.has("player") else 			"%s: %s" % [GameData.warrior(opp["warriorId"])["name"], Ui.gear_list(opp["build"]).replace("[b]", "").replace("[/b]", "")]
	if lobby:
		_ping_lines(card, compact)
	var partner: Dictionary = d["partner"]
	var pw: String = GameData.warrior(partner["warriorId"])["name"]
	var pname: String = "%s’s %s" % [partner["player"], pw] if partner.has("player") else "the " + pw
	var lead := Ui.hbox(card, 8)
	var ll := Ui.label(lead, "Who goes first", "SmallMuted", false)
	ll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if choose:
		Ui.segmented(lead, [["You", 0, "You take on their first; your partner comes in if you fall"],
			["Your partner" if compact else ("%s" % partner["player"] if partner.has("player") else "The %s" % pw), 1, "Your partner takes on their first; you come in if they fall"]], face,
			func(v): main.set_duo_face(v), true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		Ui.label(lead, "You" if face == 0 else "Your partner", "Small", false)
	var pr := Ui.hbox(card, 8)
	pr.add_child(Ui.token(partner["warriorId"], 24 if compact else 28))
	var pv := Ui.expand(Ui.vbox(pr, 0))
	Ui.label(pv, "Your partner, %s, goes %s" % [pname, "second" if face == 0 else "first"], "Small")
	if partner.has("player") and not d.get("served", true):
		Ui.label(pv, "A player: their gear shows when the round is paired." + (" Either of you can choose who goes first." if lobby else ""), "SmallMuted")
	else:
		Ui.rich(pv, Ui.gear_list(partner["build"]), 12)
	_team_lines(card, d, compact)
	_gift_row(card)


## Pings work in a Duo lobby with a player partner.
func _pings_on() -> bool:
	return main.is_duo_lobby() and main.is_live_run() and main.partner_name() != "your partner"


## Your pair's last pings (Main.live_ping), newest last.
func _ping_lines(card: Control, compact: bool) -> void:
	if not _pings_on():
		return
	var pings: Array = main.live.get("pings", []) if main.live is Dictionary else []
	var lines: Array = []
	for p in pings.slice(maxi(0, pings.size() - 2)):
		lines.append("[b]%s:[/b] %s" % [Ui.esc("You" if p["you"] else str(p["name"] if p["name"] != null else "Partner")), Ui.esc(GameData.ping_text(p["ping"]))])
	if not lines.is_empty():
		Ui.rich(card, "\n".join(lines), 12)


## Say…: a quick word to your partner from GameData.pings().
func _say_button(row: Control) -> void:
	if not _pings_on():
		return
	var say := MenuButton.new()
	say.text = "Say…"
	say.flat = false
	say.theme_type_variation = "SmallButton"
	say.tooltip_text = "A quick word to %s" % main.partner_name()
	var menu := say.get_popup()
	var ids: Array = []
	for p in GameData.pings():
		menu.add_item(p["text"])
		ids.append(p["id"])
	menu.id_pressed.connect(func(i: int): main.live_ping(ids[i]))
	row.add_child(say)


## Duo: what you sent your partner this round, or why you can't send one.
func _gift_row(card: Control) -> void:
	var sent = _r.get("gifts", {}).get(str(int(_r["round"])))
	var why = Run.gift_refusal(_r)
	if sent is Dictionary:
		var what: String = ("%dg" % int(sent["gold"])) if sent.has("gold") else "your %s %s" % [GameData.item(sent["item"]["id"])["name"], Describe.stars(int(sent["item"]["q"]))]
		Ui.label(card, "You sent %s %s this round: it reaches them at their next shop." % [main.partner_name(), what], "SmallMuted")
	elif why != null and str(why).contains("bot"):
		Ui.label(card, why, "SmallMuted")


## Gift…: a gift to your partner (Run.gift_gold, Run.gift_slot), one a round.
func _gift_button(row: Control) -> void:
	if Run.gift_refusal(_r) != null:
		return
	var b := Ui.button(row, "Gift…", _gift_dialog, "SmallButton")
	b.tooltip_text = "Gold (up to %dg) or a piece of your gear for %s, one gift a round. It reaches them at their next shop." % [int(GameData.duo_rules()["gift"]["maxGold"]), main.partner_name()]


func _gift_dialog() -> void:
	var d := AcceptDialog.new()
	d.title = "A gift for %s" % main.partner_name()
	d.ok_button_text = "Cancel"
	var v := Ui.dialog_body(d, 8)
	var intro := Ui.label(v, "One gift a round. It reaches %s at their next shop: gold at once, gear as a free pick that keeps its stars." % main.partner_name(), "Small")
	intro.custom_minimum_size.x = 300
	var send := func(c: Callable) -> void:
		d.queue_free()
		c.call()
	Ui.label(v, "Gold", "H3", false)
	var gold := HFlowContainer.new()
	gold.add_theme_constant_override("h_separation", 6)
	v.add_child(gold)
	for n in [1, 2, 3, 5, int(GameData.duo_rules()["gift"]["maxGold"])]:
		if n <= int(_r["gold"]):
			var b := Ui.button(gold, "%dg" % n, send.bind(main.gift_gold.bind(n)), "SmallButton")
			b.tooltip_text = "Leaves you %dg" % (int(_r["gold"]) - n)
	if int(_r["gold"]) < 1:
		Ui.label(gold, "No gold to give.", "SmallMuted")
	Ui.label(v, "Gear (it leaves your loadout now)", "H3", false)
	var gear := HFlowContainer.new()
	gear.add_theme_constant_override("h_separation", 6)
	gear.add_theme_constant_override("v_separation", 6)
	v.add_child(gear)
	var any := false
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = _r["loadout"].get(slot)
		if e == null:
			continue
		any = true
		var b := Ui.button(gear, "%s %s" % [GameData.item(e["id"])["name"], Describe.stars(int(e["q"]))], send.bind(main.gift_slot.bind(slot)), "SmallButton")
		b.tooltip_text = Ui.item_tooltip(GameData.item(e["id"]))
	if not any:
		Ui.label(gear, "No gear to give.", "SmallMuted")
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	main.add_child(d)
	d.popup_centered()


## Your pair's team synergies (Duo.team_status): earned, or what earns them;
## and the other pair's. A player partner's gear isn't known before the
## round is paired, so only Old allies shows then.
func _team_lines(card: Control, d: Dictionary, compact: bool) -> void:
	var partner: Dictionary = d["partner"]
	var unknown: bool = partner.has("player") and not d.get("served", true)
	var ours := Duo.team_status(Run.to_build(_r), partner["build"])
	var parts: Array = []
	for t in ours:
		if unknown and t["id"] != "old-allies":
			continue
		# Old allies is settled by the draft: shown only when earned.
		if t["id"] == "old-allies" and not t["active"]:
			continue
		if t["active"]:
			parts.append("[color=%s]✓ [b]%s[/b][/color]: %s" % [Ui.hex("win"), t["name"], t["effect"]])
		elif not compact:
			parts.append("[color=%s]%s: %s[/color]" % [Ui.hex("muted"), t["name"], t["req"]])
	if unknown:
		parts.append("[color=%s]Your partner is a player: what you earn together shows when the round is paired.[/color]" % Ui.hex("muted"))
	var head := Ui.label(card, "YOUR PAIR TOGETHER", "Tag")
	head.tooltip_text = "Team synergies: what your two builds earn together, for both of you in your duels."
	Ui.rich(card, "\n".join(parts) if not parts.is_empty() else "[color=%s]No team synergy yet.[/color]" % Ui.hex("muted"), 12)
	# Theirs: a champion has no partner.
	var pair: Array = d["pair"]
	if pair.size() == 2 and not pair[0].has("champion") and not pair[1].has("champion") and not pair[0].has("player") and not pair[1].has("player"):
		var names: Array = []
		for id in Duo.team_synergies(pair[0]["build"], pair[1]["build"]):
			names.append(GameData.team_synergy(id)["name"])
		if not names.is_empty():
			Ui.label(card, "Their pair together: %s" % ", ".join(names), "SmallMuted")


## Their gear as tiles, empty slots included (no leg armor is worth knowing),
## then any training and relics. Tap one for its details.
func _scout_gear(box: Control, columns: int) -> void:
	var build: Dictionary = main.scout()["build"]
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6 if main.compact else 8)
	box.add_child(grid)
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = build["loadout"].get(slot)
		var key: String = "slot:" + slot
		_slot_tile(grid, Ui.slot_label(slot), null if e == null else GameData.item(e["id"]), 0 if e == null else int(e["q"]),
			_selected("foe", key), {"kind": "foe", "key": key}, "foe:" + key)
	for kind in ["perks", "relics"]:
		for id in build.get(kind, []):
			var key: String = "%s:%s" % [kind, id]
			_slot_tile(grid, "Training" if kind == "perks" else "Relic", GameData.item(id), 1, _selected("foe", key),
				{"kind": "foe", "key": key}, "foe:" + key)


## The scouted item for a selection key ("slot:main", "perks:<id>"), as
## [item, stars], or null if they don't have it.
func _foe_entry(key: String) -> Variant:
	var build: Dictionary = main.scout()["build"]
	var parts := key.split(":")
	if parts[0] == "slot":
		var e = build["loadout"].get(parts[1])
		return null if e == null else [GameData.item(e["id"]), int(e["q"])]
	return [GameData.item(parts[1]), 1] if build.get(parts[0], []).has(parts[1]) else null


## Their synergies, how they fight, and their battle order.
func _scout_text(build: Dictionary) -> String:
	var lines: Array = []
	var syn: Array = Fighter.build_synergies(build).filter(func(x): return x["active"]).map(func(x): return Ui.esc(Ui.synergy_label(x)))
	lines.append(Ui.muted("Synergies:") + " " + (", ".join(syn) if not syn.is_empty() else Ui.muted("none")))
	var tac: Array = []
	for key in GameData.tactic_options():
		tac.append(Ui.tactic_name(key, build["tactics"].get(key)))
	lines.append(Ui.muted("Fights:") + " " + Ui.esc(" · ".join(tac)))
	var sw = build["tactics"].get("switch")
	if sw is Dictionary:
		lines.append(Ui.muted("Plan B:") + " " + Ui.esc(Ui.switch_text(sw)))
	if build.get("order") != null:
		var o: Dictionary = GameData.order(build["order"])
		lines.append(Ui.muted("Battle order:") + " " + Ui.esc("%s: %s" % [o["name"], o["effect"]]))
	if build.get("supplies", []).size() > 0:
		var names: Array = build["supplies"].map(func(id): return GameData.supply(id)["name"])
		lines.append(Ui.muted("Supplies:") + " " + Ui.esc(", ".join(PackedStringArray(names))))
	return "\n".join(lines)


## Their figure in the kit they bring, their warrior's passive and weight;
## a champion's story.
func _scout_profile(box: Control) -> void:
	var opp: Dictionary = main.scout()
	var w := GameData.warrior(opp["warriorId"])
	var fighter := Fighter.derive(opp["build"])
	var row := Ui.hbox(box, 10)
	var stage := FightStage.new()
	stage.custom_minimum_size = Vector2(96, 140)
	row.add_child(stage)
	stage.show_one(opp["build"], "", "noon")
	var v := Ui.expand(Ui.vbox(row, 3))
	if main.compact:
		Ui.label(v, w["name"], "H3")
	Ui.label(v, str(w["era"]).to_upper(), "Tag")
	Ui.rich(v, "[b]%s[/b] · %s" % [Ui.esc(w["passive"]["name"]), Ui.muted(w["passive"]["desc"])], 13)
	Ui.label(v, "Carries %s kg · stamina ×%s" % [Ui.to_fixed(fighter.weight, 1), Ui.to_fixed(fighter.weight_mult, 2)], "SmallMuted")
	if main.compact:
		Ui.label(v, "Tap their gear for details.", "SmallMuted")


## A champion's story, in a champion round.
func _champion_note(box: Control) -> void:
	var champ = Run.champion_round(_r)
	if champ != null:
		Ui.label(box, GameData.champions()[champ["id"]]["note"], "Note")


# ── Compact (phone) layout ──────────────────────────────────────────────────

## Left: Market / Loadout / Tactics, one at a time. Right: the selected
## item's details and the Fight button, always in view.
## A champion round (Run.champion_round): who, and what's at stake.
func _champion_card(parent: Control) -> void:
	var champ = Run.champion_round(_r)
	if champ == null:
		return
	var c: Dictionary = GameData.champions()[champ["id"]]
	var panel := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("line"), 8, 1, 12, 8)
	sb.border_color = Ui.c("gold")
	sb.border_width_left = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.tooltip_text = c["note"]
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(panel)
	pulse_targets["tip:champion"] = panel
	var row := Ui.hbox(panel, 10)
	row.add_child(Ui.token(c["warriorId"], 36))
	var who := Ui.esc(Ui.champion_who(champ["id"]))
	var text := ""
	if champ["kind"] == "final":
		text = "[b]The final champion.[/b] %s stands between you and the crown. Win to be crowned Champion; your %d wins stand either way." % [
			who, int(Run.RULES["winsToFinish"])]
	else:
		text = "[b]Champion round.[/b] Instead of a rival you face %s. Win and you choose a relic; lose and it costs no life." % who
	Ui.rich(row, text, 13).size_flags_horizontal = Control.SIZE_EXPAND_FILL


## The round's event (Run.roll_event): what it offers and a button to take it.
func _event_card(parent: Control) -> void:
	var ev = _r.get("event")
	if not (ev is Dictionary):
		return
	var data: Dictionary = GameData.events()[ev["id"]]
	var t := Ui.event_text(_r)
	var panel := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("line"), 8, 1, 12, 8)
	sb.border_color = Ui.c("gold")
	sb.border_width_left = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.tooltip_text = data["note"]
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(panel)
	pulse_targets["tip:event"] = panel
	var row := Ui.hbox(panel, 10)
	var text := Ui.rich(row, "[b]%s.[/b] %s" % [Ui.esc(data["name"]), Ui.esc(t["text"])], 13)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not ev.get("taken", false):
		var b := Ui.button(row, t["take"], main.take_event, "SmallButton")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = int(_r["gold"]) < int(ev["cost"])
		b.tooltip_text = "Not enough gold." if b.disabled else "Take the offer (E)"


func _build_compact() -> void:
	if main.shop_tab in ["tactics", "scout"]:
		main.shop_pane = main.shop_tab
		main.shop_tab = "item"
	var cols := Ui.hbox(Ui.margin(self, main.pad()), 10)
	var avail: float = main.size.x - main.pad() * 2 - 10
	var left := Ui.expand(Ui.vbox(cols, 8), 1.7)
	var head := Ui.hbox(left, 8)
	var panes := Ui.segmented(head, [["Market", "market"], ["Loadout", "loadout"], ["Tactics", "tactics"], ["Scout", "scout"]],
		main.shop_pane, main.set_shop_pane)
	pulse_targets["tip:tactics"] = panes
	pulse_targets["tip:scout"] = panes.get_child(3)
	pulse_targets["pane:loadout"] = panes.get_child(1)
	Ui.spacer(head)
	match main.shop_pane:
		"market":
			var bonus := Run.interest_for(int(_r["gold"]), _r) + Run.streak_bonus(int(_r["streak"]))
			var chip := Ui.chip(head, "+%dg" % bonus, Ui.c("gold"))
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chip.tooltip_text = "Next round: +%dg income, plus 1g per %dg banked (max %d), plus any streak bonus." % [Run.RULES["goldPerRound"],
				Run.RULES["interestPer"], Run.interest_max(_r)]
			var reroll := Ui.button(head, "Reroll " + _reroll_price(), main.reroll, "SmallButton")
			reroll.disabled = _r["gold"] < Run.reroll_cost(_r)
		"loadout":
			var fighter := Fighter.derive(Run.to_build(_r))
			Ui.chip(head, "%s kg · ×%s" % [Ui.to_fixed(fighter.weight, 1), Ui.to_fixed(fighter.weight_mult, 2)],
				Ui.c("muted")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		"scout":
			var theirs := Fighter.derive(main.scout()["build"])
			Ui.chip(head, "%s kg" % Ui.to_fixed(theirs.weight, 1), Ui.c("muted")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body := Ui.scroll(left, 8)
	match main.shop_pane:
		"market":
			var bar := Ui.hbox(body, 8)
			_tier_chip(bar)
			_market_bar(bar)
			if Run.streak_bonus(int(_r["streak"])) > 0:
				Ui.rich(body, _income_text(), 12)
			_plan_progress(body, 12)
			_contract_line(body, 12)
			_champion_card(body)
			_event_card(body)
			if _r["discoveries"].is_empty():
				_market_grid(body, 3 if avail * 1.7 / 2.7 >= 440 else 2)
			else:
				_discovery(body, 3)
		"loadout":
			_loadout_body(body)
		"scout":
			_scout_head(body)
			_scout_gear(body, 4 if avail * 1.7 / 2.7 >= 600 else 3)
		_:
			_tactics_compact(body, false, false)

	var right := Ui.expand(Ui.vbox(cols, 8), 1.0)
	var card := Ui.card(right, "Card", 6)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var details := Ui.scroll(card, 5)
	if main.shop_pane == "tactics":
		# Item details don't matter while you set tactics: Plan B and the
		# supplies go here.
		_plan_b(details)
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		details.add_child(gap)
		_supplies_row(details, false)
	elif main.shop_pane == "scout" and not (main.shop_sel is Dictionary and main.shop_sel["kind"] == "foe"):
		_scout_profile(details)
		Ui.rich(details, _scout_text(main.scout()["build"]), 12)
		Ui.label(details, Ui.champions_ahead(_r), "SmallMuted")
		_champion_note(details)
	else:
		# The buy or sell button stays in view under the details.
		_actions = Ui.vbox(card, 4)
		_item_details(details)
		_actions.visible = _actions.get_child_count() > 0
		_actions = null
	_arena_line(right)
	var row := Ui.hbox(right, 8)
	var label := _fight_label()
	var fight := Ui.button(row, "Fight  →" if _narrow() and not label.begins_with("Ready") else label, main.start_fight, "PrimaryButton")
	clock_on(fight)
	pulse_targets["tip:fight"] = fight
	fight.tooltip_text = (label.trim_suffix("  →") + ". " if _narrow() else "") + _fight_tip()
	fight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fight.custom_minimum_size.y = 48
	fight.add_theme_font_size_override("font_size", 17)
	var code := Ui.button(row, "Code", main.copy_build_code, "SmallButton")
	code.custom_minimum_size.y = 48
	code.tooltip_text = "Copy your build code, for a duel with a friend"
	var quit := Ui.button(row, "Abandon", main.request_abandon, "SmallButton")
	quit.custom_minimum_size.y = 48
	_live_line(right)


## "Fight the Viking": the lobby rival this round (or the round, for old saves).
## A live run's lobby: everyone's record, and who's ready.
func _live_line(parent: Control) -> void:
	if not main.is_live_run():
		return
	var text := main.live_standings()
	if text == "":
		return
	var l := Ui.label(parent, "Lobby %s: %s" % [main.live_code, text], "SmallMuted")
	l.tooltip_text = "Everyone in your live lobby; ✓ is ready to fight. When everyone's ready, or time's up, the round is paired."
	_live_calls(parent)


## While you wait for the lobby: call the others' fights of the round
## (Main.call_live_round), scored as they come in.
func _live_calls(parent: Control) -> void:
	var v = main.live
	if not main.live_waiting() or not (v is Dictionary) or int(v.get("round", 0)) != int(_r["round"]) or v.get("next", []).is_empty():
		return
	var box := Ui.vbox(parent, 2)
	Ui.label(box, "While you wait, call the others' fights:", "SmallMuted", false)
	for f in v["next"]:
		var names: Dictionary = f["names"]
		var short := func(n: String) -> String: return n.split("’s ")[0] if n.contains("’s ") else n
		Calls.call_box(box, main.live_round_call(f), short.call(str(names["a"])), short.call(str(names["b"])), [],
			func(side: String, _how: String): main.call_live_round(f, side); main.refresh())
		var line: HBoxContainer = box.get_child(box.get_child_count() - 1)
		line.get_child(0).text = "%s vs %s:" % [names["a"], names["b"]] if not main.compact else "Who wins?"


func _fight_label() -> String:
	if main.is_live_run() and main.live_waiting():
		return "Ready. Waiting for the lobby…"
	var champ = Run.champion_round(_r)
	if champ != null:
		var name: String = GameData.champions()[champ["id"]]["name"]
		return ("Fight %s for the crown  →" if champ["kind"] == "final" else "Fight %s  →") % name
	if not _r.has("lobby"):
		return "Fight round %d  →" % int(_r["round"])
	var opp: Dictionary = main.scout()
	if opp.get("ghost", {}).get("self", false):
		return "Fight your %s  →" % Main.opponent_name(opp).trim_prefix("Your ")
	if opp.has("ghost"):
		return "Fight %s  →" % Main.opponent_name(opp)
	var rival: Dictionary = Lobby.rival_for(_r["lobby"], int(_r["round"]))
	if rival.has("name") and main.is_live_run():
		return "Fight %s’s %s  →" % [rival["name"], GameData.warrior(rival["warriorId"])["name"]]
	if rival.get("nemesis", false):
		return "Settle it with %s  →" % rival["name"]
	return "Fight the %s  →" % GameData.warrior(rival["warriorId"])["name"]


func _fight_tip() -> String:
	var a: Dictionary = GameData.arenas()[Arena.arena_for_run(_r)]
	var where := "
%s: %s
%s" % [a["name"], a["desc"], a["note"]]
	var champ = Run.champion_round(_r)
	if champ != null:
		var c: Dictionary = GameData.champions()[champ["id"]]
		return "Round %d: %s, %s\n%s%s" % [int(_r["round"]), Ui.champion_who(champ["id"]),
			"the final champion" if champ["kind"] == "final" else "a champion", c["note"], where]
	where += "\n" + Ui.champions_ahead(_r)
	if not _r.has("lobby"):
		return "Round %d%s" % [int(_r["round"]), where]
	var opp: Dictionary = main.scout()
	if opp.get("ghost", {}).get("self", false):
		return "Round %d: %s, your best crowned run, back as it was in this round. Beat your own best%s" % [int(_r["round"]), Main.opponent_name(opp), where]
	if opp.has("ghost"):
		return "Round %d: %s, a ghost: another player's build from this round, as they fought with it%s" % [int(_r["round"]), Main.opponent_name(opp), where]
	var rival: Dictionary = Lobby.rival_for(_r["lobby"], int(_r["round"]))
	var met: bool = Lobby.rival_fights(int(_r["round"])) >= _r["lobby"]["rivals"].size()
	return "Round %d: %s%s, the %s%s%s" % [int(_r["round"]), "your nemesis " if rival.get("nemesis", false) else "", Main.rival_label(rival),
		GameData.warrior(rival["warriorId"])["name"], ", geared up since you last met" if met else "", where]


## Desktop, without tabs: the selected item (or, with nothing selected, the
## next opponent and their gear) in a card that scrolls only if it must;
## your tactics, battle order and Plan B under it, always in view.
func _inspector(col: VBoxContainer) -> void:
	var card := Ui.card(col, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	if main.shop_sel is Dictionary:
		var top := Ui.hbox(card, 8)
		Ui.label(top, "THEIR GEAR" if main.shop_sel["kind"] == "foe" else "SELECTED", "Tag", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.spacer(top)
		var close := Ui.button(top, "Next opponent  ✕", func(): main.select_in_shop(null), "SmallButton")
		close.custom_minimum_size.y = 26
		close.add_theme_font_size_override("font_size", 12)
		close.tooltip_text = "Back to your next opponent (S)"
	var body := Ui.scroll(card, 8)
	# The buy or sell button stays in view under the details.
	_actions = Ui.vbox(card, 4)
	_item_details(body)
	_actions.visible = _actions.get_child_count() > 0
	_actions = null

	var tac := Ui.card(col, "Card", 4)
	pulse_targets["tip:tactics"] = tac
	_tactics_compact(tac, true)
	_plan_b_compact(tac)

	_live_line(col)
	var fight := Ui.button(col, _fight_label(), main.start_fight, "PrimaryButton")
	clock_on(fight)
	pulse_targets["tip:fight"] = fight
	fight.custom_minimum_size.y = 50
	fight.add_theme_font_size_override("font_size", 17)
	fight.tooltip_text = _fight_tip() + " (F)"
	var foot := Ui.hbox(col, 8)
	var code := Ui.button(foot, "Copy build code", main.copy_build_code, "SmallButton")
	code.tooltip_text = "Your build as a code: send it to a friend, and duel with Duel a friend on the main menu."
	Ui.spacer(foot)
	Ui.button(foot, "Abandon run", main.request_abandon, "SmallButton")


## Where _item_details puts its buttons, under the scrolling part.
var _actions: VBoxContainer = null


func _item_details(box: VBoxContainer) -> void:
	var act: VBoxContainer = _actions if _actions != null else box
	var s = main.shop_sel
	if not (s is Dictionary):
		if main.compact:
			_next_opponent_compact(box)
		else:
			_next_opponent(box)
		return
	match s["kind"]:
		"shop":
			var id = _r["shop"][s["i"]]
			if id == null:
				main.shop_sel = null
				_item_details(box)
				return
			var p: Dictionary = Run.preview_buy(_r, s["i"])
			var it: Dictionary = p["item"]
			var q: int = p.get("toQ", 1) if p["action"] == "upgrade" else 1
			_item_head(box, it, q, "%dg" % int(p["cost"]))
			match p["action"]:
				"upgrade":
					_note(box, "You own this. Buying it again upgrades yours to %s." % Describe.stars(q), "win")
				"replace":
					var old: Dictionary = p["replaces"]
					_note(box, "Replaces your %s %s, which sells back for %dg." % [GameData.item(old["id"])["name"], Describe.stars(int(old["q"])), p["refund"]], "draw")
				"perks-full":
					_note(box, "Your %d training slots are full. Unlearn one first." % Run.RULES["maxPerks"], "loss")
				"relics-full":
					_note(box, "Your %d relic slots are full. Sell one first." % Run.RULES["maxRelics"], "loss")
			var d := _synergy_delta(s["i"])
			if d["gear"]:
				var dl := Ui.label(box, _delta_line(d), "Small")
				dl.tooltip_text = _delta_tip()
				dl.mouse_filter = Control.MOUSE_FILTER_PASS
			for syn in d["on"]:
				_note(box, "Completes %s." % syn, "win")
			for syn in d["off"]:
				_note(box, "Breaks %s." % syn, "loss")
			_council_offer(box, s["i"], p)
			if it["kind"] != "relic":
				_plan_button(box, it["id"])
			# Replacing or upgrading: stat by stat against what you hold.
			var held = _r["loadout"].get(it["slot"]) if it["slot"] not in ["perk", "relic"] else null
			if held != null and p["action"] in ["replace", "upgrade"]:
				_item_body_vs(box, it, q, GameData.item(held["id"]), int(held["q"]))
			else:
				_item_body(box, it, q)
			if _r["gold"] < p["cost"]:
				Ui.label(act, "You need %dg more." % (int(p["cost"]) - int(_r["gold"])), "SmallMuted")
			var b := Ui.button(act, _action_text(p) + "  (%dg)" % int(p["cost"]), func(): main.buy(s["i"]), "PrimaryButton")
			b.disabled = _r["gold"] < p["cost"] or _full(p)
		"slot":
			var e = _r["loadout"].get(s["slot"])
			if e == null:
				main.shop_sel = null
				_item_details(box)
				return
			var it := GameData.item(e["id"])
			_item_head(box, it, int(e["q"]), "Equipped")
			_plan_button(box, it["id"])
			_item_body(box, it, int(e["q"]))
			Ui.button(act, "Sell for %dg" % Run.refund_for(e), func(): main.sell_slot(s["slot"]), "GhostButton")
		"perk":
			var it := GameData.item(s["id"])
			_item_head(box, it, 1, "Learned")
			_item_body(box, it, 1)
			Ui.button(act, "Unlearn for %dg" % floori(float(it["cost"]) * Run.RULES["sellRefund"]), func(): main.sell_perk(s["id"]), "GhostButton")
		"relic":
			if not _r["relics"].has(s["id"]):
				main.shop_sel = null
				_item_details(box)
				return
			var it := GameData.item(s["id"])
			_item_head(box, it, 1, "Held")
			_item_body(box, it, 1)
			Ui.button(act, "Sell for %dg" % floori(float(it["cost"]) * Run.RULES["sellRefund"]), func(): main.sell_relic(s["id"]), "GhostButton")
		"discover":
			if _r["discoveries"].is_empty() or s["i"] >= _r["discoveries"][0]["options"].size():
				main.shop_sel = null
				_item_details(box)
				return
			var dd: Dictionary = _r["discoveries"][0]
			var p := Run.preview_item(_r, dd["options"][s["i"]])
			var cost := Run.discovery_cost(dd, s["i"])
			_item_head(box, p["item"], 1, "%dg" % cost if cost > 0 else "Free")
			if dd["reason"] == "spoils":
				_note(box, "Spoils from the %s: half its price, and from outside your own market." % GameData.warrior(dd["from"])["name"], "draw")
			if _full(p):
				_note(box, "Your %d relic slots are full. Sell one first." % Run.RULES["maxRelics"], "loss")
			elif p["action"] == "replace":
				_note(box, "Replaces your %s, which sells back for %dg." % [GameData.item(p["replaces"]["id"])["name"], p["refund"]], "draw")
			if p["action"] in ["replace", "upgrade"] and p["item"]["slot"] not in ["perk", "relic"]:
				var held: Dictionary = _r["loadout"][p["item"]["slot"]]
				_item_body_vs(box, p["item"], int(p.get("toQ", 1)) if p["action"] == "upgrade" else 1, GameData.item(held["id"]), int(held["q"]))
			else:
				_item_body(box, p["item"], 1)
			var b := Ui.button(act, "Take it" + ("  (%dg)" % cost if cost > 0 else ""), func(): main.pick_discovery(s["i"]), "PrimaryButton")
			b.disabled = _full(p) or int(_r["gold"]) < cost
		"foe":
			var e = _foe_entry(s["key"])
			if e == null:
				main.shop_sel = null
				_item_details(box)
				return
			_item_head(box, e[0], e[1], "Theirs")
			_item_body(box, e[0], e[1])
		"synergy":
			var found: Array = Fighter.build_synergies(Run.to_build(_r)).filter(func(x): return x["id"] == s["id"])
			if found.is_empty():
				main.shop_sel = null
				_item_details(box)
				return
			var syn: Dictionary = found[0]
			var row := Ui.hbox(box, 8)
			Ui.label(row, "SYNERGY", "Tag", false)
			Ui.spacer(row)
			var state := Ui.label(row, "Active" if syn["active"] else "%d of %d" % [mini(syn["have"], syn["need"]), syn["need"]], "Small", false)
			state.add_theme_color_override("font_color", Ui.c("win" if syn["active"] else "muted"))
			Ui.label(box, syn["name"], "H2")
			Ui.label(box, "Needs: %s" % syn["req"], "Small")
			if syn["tiers"].size() > 1:
				for t in syn["tiers"]:
					var tl := Ui.label(box, "%d: %s" % [int(t["need"]), t["effect"]], "Small")
					if syn["active"] and syn["have"] >= int(t["need"]):
						tl.add_theme_color_override("font_color", Ui.c("win"))
			else:
				var gl := Ui.label(box, "Gives: %s" % syn["effect"], "Small")
				if syn["active"]:
					gl.add_theme_color_override("font_color", Ui.c("win"))


## Desktop, nothing selected: who you fight next, so the panel helps you shop
## for them until you click something. The Scout tab has their gear.
func _next_opponent(box: VBoxContainer) -> void:
	var row := Ui.hbox(box, 8)
	Ui.label(row, "NEXT OPPONENT", "Tag", false)
	Ui.spacer(row)
	_duo_panel(box, false)
	_scout_head(box)
	pulse_targets["tip:scout"] = box
	if main.scout().has("player"):
		Ui.label(box, "%s is a player: their gear shows when the lobby pairs the round." % main.scout()["player"], "SmallMuted")
		return
	# What matters for shopping first: their gear, synergies and tactics.
	_gear_strip(box)
	Ui.rich(box, _scout_text(main.scout()["build"]), 13)
	_council_row(box)
	_champion_note(box)
	_scout_profile(box)
	Ui.label(box, Ui.champions_ahead(_r), "SmallMuted")
	var hint := Ui.label(box, "Click any item, theirs too, to see everything about it. Hover for a quick look.", "SmallMuted")
	hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint.tooltip_text = "Keys: 1–6 buy · Z undo · R reroll · L freeze · U market tier · D drill · E event · F fight · Esc back here"
	hint.mouse_filter = Control.MOUSE_FILTER_PASS


## The war council (Main.ask_council): a button until it sits this round,
## then how your build does in its fights against them.
func _council_row(box: Control) -> void:
	if not main.opponent_known():
		return
	var row := Ui.hbox(box, 8)
	var build := Run.to_build(_r)
	var r = main.council_result(build)
	if r != null:
		var share := float(r["wins"]) / float(r["n"])
		var col := Ui.hex("win" if share >= 0.55 else ("loss" if share <= 0.45 else "fg"))
		var l := Ui.rich(row, "[b]War council:[/b] you win [color=%s][b]%s[/b][/color]" % [col, Council.words(r)]
			+ Ui.muted("  · a rough read, ±%d" % Council.margin(r)), 13)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.tooltip_text = "%d quick fights against them on this battlefield. Few fights: a hint, not a forecast. Select an offer to ask about it." % int(r["n"])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		return
	if main.council_busy(build):
		Ui.label(row, "The war council sits…", "SmallMuted", false)
		return
	var held := main.council_held()
	var b := Ui.button(row, "Ask the council again" if held else "War council  ·  %dg" % int(Run.RULES["councilCost"]),
		func(): main.ask_council(), "SmallButton")
	b.disabled = not held and int(_r["gold"]) < int(Run.RULES["councilCost"])
	b.tooltip_text = ("Your build changed: free again this round." if held
		else "%d quick fights of your build against them, on this battlefield. Paid once a round; then ask about any offer for free." % Council.FIGHTS)
	if not held and not main.compact:
		Ui.label(row, "%d quick fights against them" % Council.FIGHTS, "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A selected offer, once the council sits this round: how the build would do
## with it, beside how it does now.
func _council_offer(box: Control, i: int, p: Dictionary) -> void:
	if not main.council_held() or not main.opponent_known() or _full(p):
		return
	var with := main.council_build(i)
	if with.is_empty():
		return
	var r = main.council_result(with)
	var now = main.council_result(Run.to_build(_r))
	if r != null and now != null:
		var d := int(r["wins"]) - int(now["wins"])
		var col := Ui.hex("win" if d > 0 else ("loss" if d < 0 else "muted"))
		var l := Ui.rich(box, "[b]War council:[/b] with it you win [color=%s][b]%s[/b][/color]%s" % [col, Council.words(r),
			Ui.muted("  · now %d of %d" % [int(now["wins"]), int(now["n"])])], 13)
		l.tooltip_text = "The same %d fights, with and without it. Within a few wins is noise." % int(r["n"])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	elif main.council_busy(with) or main.council_busy(Run.to_build(_r)):
		Ui.label(box, "The war council sits…", "SmallMuted")
	else:
		var b := Ui.button(box, "Ask the war council about it", func(): main.ask_council(i), "SmallButton")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.tooltip_text = "Free: the council already sits this round."


## Phone, nothing selected: the next opponent, shorter, in the details card.
## Their gear and figure are on the Scout pane.
func _next_opponent_compact(box: VBoxContainer) -> void:
	var row := Ui.hbox(box, 8)
	var tag := Ui.label(row, "NEXT OPPONENT", "Tag", false)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(row)
	Ui.button(row, "Scout  →", func(): main.set_shop_pane("scout"), "SmallButton")
	_duo_panel(box, true)
	_scout_head(box)
	if main.scout().has("player"):
		Ui.label(box, "A player: their gear shows when the round is paired.", "SmallMuted")
		return
	_gear_strip(box)
	Ui.rich(box, _scout_text(main.scout()["build"]), 12)
	_council_row(box)
	Ui.label(box, "Tap an item in the market or your loadout to see everything about it.", "SmallMuted")


## Their gear, training and relics as a row of small pictures; click one for
## its details.
func _gear_strip(box: Control) -> void:
	var build: Dictionary = main.scout()["build"]
	var entries: Array = []
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = build["loadout"].get(slot)
		if e != null:
			entries.append(["slot:" + slot, GameData.item(e["id"]), int(e["q"])])
	for kind in ["perks", "relics"]:
		for id in build.get(kind, []):
			entries.append(["%s:%s" % [kind, id], GameData.item(id), 1])
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	box.add_child(flow)
	for en in entries:
		var tile := ClickCard.new()
		tile.set_padding(2, 2)
		if en[1]["kind"] == "relic":
			tile.accent = Ui.c("gold")
		tile.tooltip_text = Ui.item_tooltip(en[1], en[2])
		flow.add_child(tile)
		var icon := ItemIcon.new(en[1], en[2], 30.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(icon)
		var sel := {"kind": "foe", "key": en[0]}
		tile.pressed.connect(func(): main.select_in_shop(sel))


func _item_head(box: VBoxContainer, it: Dictionary, q: int, right: String) -> void:
	var row := Ui.hbox(box, 8)
	var tier := "RARE" if it["kind"] == "relic" else "TIER %d" % int(it["tier"])
	Ui.label(row, "%s · %s" % [Ui.slot_label(it["slot"]).to_upper(), tier], "Tag", false)
	Ui.spacer(row)
	Ui.label(row, right, "Gold" if right.ends_with("g") else "SmallMuted", false)
	var head := Ui.hbox(box, 12)
	head.add_child(ItemIcon.new(it, q, 56.0 if main.compact else 72.0))
	var nv := Ui.expand(Ui.vbox(head, 2))
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.label(nv, it["name"] + ((" " + Describe.stars(q)) if q > 1 else ""), "H2")
	_tier_line(nv, it)


func _item_body(box: VBoxContainer, it: Dictionary, q: int) -> void:
	var stats := Ui.panel()
	stats.theme_type_variation = "Inset"
	box.add_child(stats)
	if main.compact:
		# Tighter on a phone, so most items fit the card without scrolling.
		stats.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("bg"), Ui.c("line"), 8, 1, 8, 5))
	var v := Ui.vbox(stats, 1 if main.compact else 3)
	Ui.stat_labels(v, it, q)
	var note := Ui.label(box, it.get("note", ""), "Note")
	if main.compact:
		note.add_theme_font_size_override("font_size", 12)


## The item card's stats as a comparison with what it replaces (Compare):
## yours, this, and green or red where this is better or worse. The
## signature effect and the note follow as usual.
func _item_body_vs(box: VBoxContainer, it: Dictionary, q: int, old: Dictionary, old_q: int) -> void:
	var stats := Ui.panel()
	stats.theme_type_variation = "Inset"
	box.add_child(stats)
	if main.compact:
		stats.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("bg"), Ui.c("line"), 8, 1, 8, 5))
	var v := Ui.vbox(stats, 2)
	if Compare.table(v, old, old_q, it, q, 12 if main.compact else 13) == null:
		v.get_parent().queue_free()
		_item_body(box, it, q)
		return
	var sig = Describe.signature_of(it)
	if sig != null:
		Ui.rich(box, "[color=%s][b]%s[/b][/color]  %s" % [Ui.hex("gold"), Ui.esc(sig["name"]), Ui.esc(sig["text"])], 13)
	var note := Ui.label(box, it.get("note", ""), "Note")
	if main.compact:
		note.add_theme_font_size_override("font_size", 12)


func _note(box: VBoxContainer, text: String, color: String) -> void:
	var l := Ui.label(box, text, "Small")
	l.add_theme_color_override("font_color", Ui.c(color))


## Phone: each choice on one line with its label, so the four fit without
## scrolling. Plan B is in the right-hand card (_build_compact).
func _tactics_compact(box: VBoxContainer, dense := false, supplies := true) -> void:
	var options := GameData.tactic_options()
	_presets_row(box, dense)
	for key in options:
		var block := Ui.vbox(box, 2)
		var row := Ui.hbox(block, 8)
		var l := Ui.label(row, key.capitalize(), "H3", false)
		l.custom_minimum_size.x = 64
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var items: Array = options[key].map(func(o): return [o["name"], o["id"], o["desc"]])
		var seg := Ui.segmented(row, items, _r["tactics"][key], func(v): main.set_tactic(key, v), true)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if dense:
			# Desktop, under the item card: small buttons, the choice's
			# description in its tooltip.
			for b in seg.get_children():
				b.add_theme_font_size_override("font_size", 13)
				b.custom_minimum_size.y = 30
			for o in options[key]:
				if o["id"] == _r["tactics"][key]:
					l.tooltip_text = o["desc"]
					l.mouse_filter = Control.MOUSE_FILTER_PASS
			continue
		for o in options[key]:
			if o["id"] == _r["tactics"][key]:
				Ui.label(block, o["desc"], "SmallMuted")
	var block := Ui.vbox(box, 2)
	var row := Ui.hbox(block, 8)
	var l := Ui.label(row, "Order", "H3", false)
	l.custom_minimum_size.x = 64
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var held = _order_picker(row)
	if dense and held == null:
		l.tooltip_text = "A battle order for the next fight only. Paid now; changing it refunds the old one."
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		Ui.label(block, GameData.order(held)["effect"] if held != null else "A battle order for the next fight only. Paid now; changing it refunds the old one.",
			"Small" if held != null else "SmallMuted")
	if supplies:
		_supplies_row(box, dense)


## Tactics presets (TacticPresets): a tap sets the tactics to a saved
## setup, or saves the current one into an empty slot; Save puts the
## current tactics in any slot, replacing what's there.
func _presets_row(box: VBoxContainer, dense: bool) -> void:
	var list: Array = main.presets_for(_r["warriorId"])
	var now := TacticPresets.of(_r)
	var row := Ui.hbox(box, 6)
	# On a phone the three need the whole line: no label (the toast and the
	# tooltips say what they are).
	if dense:
		var l := Ui.label(row, "Presets", "H3", false)
		l.custom_minimum_size.x = 64
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.tooltip_text = "Saved tactics for this warrior: range, target, tempo and Plan B. Tap one to use it."
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	var items: Array = []
	var on := -1
	for i in list.size():
		var p = list[i]
		if p is Dictionary:
			items.append(["%d %s" % [i + 1, TacticPresets.label(p)], i, "Preset %d:\n%s" % [i + 1, TacticPresets.describe(p)]])
			if on < 0 and TacticPresets.same(p, now):
				on = i
		else:
			items.append(["%d + Save" % (i + 1) if dense else "+ Preset %d" % (i + 1), i, "Empty: save your current tactics here as a preset, for one tap later."])
	var seg := Ui.segmented(row, items, on, func(i):
		if list[i] is Dictionary:
			main.apply_preset(i)
		else:
			main.save_preset(i), true)
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in seg.get_children():
		b.add_theme_font_size_override("font_size", 12)
		if dense:
			b.custom_minimum_size.y = 30
		else:
			# Narrower padding, so the three fit across a phone.
			for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				var s2: StyleBox = b.get_theme_stylebox(st).duplicate()
				s2.content_margin_left = 8
				s2.content_margin_right = 8
				b.add_theme_stylebox_override(st, s2)
	pulse_targets["tip:presets"] = seg
	# Saving over a preset: only once there's one to save over.
	if list.any(func(p): return p is Dictionary):
		var save := MenuButton.new()
		save.text = "Save" if dense else "Save…"
		save.flat = false
		save.theme_type_variation = "SmallButton"
		save.tooltip_text = "Save your current tactics as a preset, replacing it."
		save.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		save.add_theme_font_size_override("font_size", 12)
		row.add_child(save)
		var pop := save.get_popup()
		for i in list.size():
			pop.add_item("Save as preset %d%s" % [i + 1, ("  (replaces %s)" % TacticPresets.label(list[i])) if list[i] is Dictionary else ""], i)
		pop.id_pressed.connect(func(i): main.save_preset(i))


const SUPPLY_HINT := "Battle supplies: small things for the next fight only, %d at most. Unpack one before the fight for your gold back."


## Battle supplies (GameData.supplies()): the ones packed, each a button
## that unpacks it for a refund, and a dropdown to pack another.
func _supplies_row(box: VBoxContainer, dense: bool) -> void:
	var most := int(GameData.supply_rules()["max"])
	var hint := SUPPLY_HINT % most
	var block := Ui.vbox(box, 2)
	var row := Ui.hbox(block, 6)
	var l := Ui.label(row, "Supplies", "H3", false)
	l.custom_minimum_size.x = 64
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.tooltip_text = hint
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var held: Array = _r.get("supplies", [])
	for id in held:
		var s: Dictionary = GameData.supply(id)
		var b := Ui.button(row, "%s  ✕" % s["name"], func(): main.drop_supply(id), "SmallButton")
		b.tooltip_text = "%s\nUnpack it: +%dg back." % [s["effect"], int(s["cost"])]
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if dense:
			b.add_theme_font_size_override("font_size", 12)
	if held.size() < most:
		var items: Array = [["Pack a supply…" if held.is_empty() else "Pack another…", null]]
		var why: Array = [""]
		for id in GameData.supplies():
			if held.has(id):
				continue
			var s: Dictionary = GameData.supply(id)
			var reason := ""
			if not Run.supply_fits(_r, s):
				reason = {"ranged": "needs a ranged weapon", "shield": "needs a shield", "armor": "needs armor"}[s["needs"]]
			elif s.get("arena") != null and s["arena"] != Arena.arena_for_run(_r):
				reason = "only in %s" % String(GameData.arenas()[s["arena"]]["name"]).to_lower()
			elif int(s["cost"]) > int(_r["gold"]):
				reason = "not enough gold"
			items.append(["%s · %dg%s" % [s["name"], int(s["cost"]), " (%s)" % reason if reason != "" else ""], id])
			why.append(reason)
		var opt := Ui.option(row, items, null, func(v):
			if v != null:
				main.buy_supply(v))
		for i in items.size():
			if why[i] != "":
				opt.set_item_disabled(i, true)
			if items[i][1] != null:
				var s: Dictionary = GameData.supply(items[i][1])
				opt.set_item_tooltip(i, "%s\n\n%s" % [s["effect"], s["note"]])
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if dense:
			opt.custom_minimum_size.y = 30
			opt.add_theme_font_size_override("font_size", 13)
	else:
		Ui.spacer(row)
	if not dense:
		var words: Array = held.map(func(id): return GameData.supply(id)["effect"])
		Ui.label(block, "\n".join(PackedStringArray(words)) if not held.is_empty() else hint, "Small" if not held.is_empty() else "SmallMuted")


## The battle order dropdown; returns the order held (or null).
func _order_picker(box: Control):
	var held = _r.get("order")
	var refund: int = int(GameData.order(held)["cost"]) if held != null else 0
	var items: Array = [["None", null]]
	var why: Array = [""]
	for id in GameData.order_ids():
		var o: Dictionary = GameData.order(id)
		var reason := ""
		if o.get("needs") == "ranged" and _r["loadout"].get("ranged") == null:
			reason = "needs a ranged weapon"
		elif id != held and int(o["cost"]) > int(_r["gold"]) + refund:
			reason = "not enough gold"
		items.append(["%s · %dg%s" % [o["name"], int(o["cost"]), " (%s)" % reason if reason != "" else ""], id])
		why.append(reason)
	var opt := Ui.option(box, items, held, func(v): main.set_order(v))
	for i in items.size():
		if why[i] != "":
			opt.set_item_disabled(i, true)
		if items[i][1] != null:
			opt.set_item_tooltip(i, GameData.order(items[i][1])["effect"])
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return held


## Desktop, under the tactics: Plan B on one line, and when it's set, one
## more line of what it changes to.
func _plan_b_compact(box: VBoxContainer) -> void:
	var sw = _r["tactics"].get("switch")
	var whens: Array = [["Never", null]]
	for c in GameData.tactic_switches():
		whens.append([c["name"], c["id"]])
	var row := Ui.hbox(box, 8)
	var l := Ui.label(row, "Plan B", "H3", false)
	l.custom_minimum_size.x = 64
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.tooltip_text = "Change tactics once, mid-fight, when something happens."
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var when := Ui.option(row, whens, sw["when"] if sw is Dictionary else null, func(v): main.set_switch("when", v))
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.tooltip_text = "When to change tactics, once, mid-fight"
	if not (sw is Dictionary):
		return
	var r := Ui.hbox(box, 6)
	Ui.label(r, "then", "SmallMuted", false).custom_minimum_size.x = 64
	for key in GameData.tactic_options():
		var items: Array = [["%s: keep" % key.capitalize(), null]]
		for o in GameData.tactic_options()[key]:
			items.append([o["name"], o["id"]])
		var opt := Ui.option(r, items, sw["then"].get(key), func(v): main.set_switch(key, v))
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.tooltip_text = "%s after the switch" % key.capitalize()


## The tactics switch (Run.set_switch): when it fires, and what it changes.
func _plan_b(box: VBoxContainer) -> void:
	Ui.label(box, "Plan B", "H3")
	Ui.label(box, "Change tactics once, mid-fight, when something happens.", "SmallMuted")
	var sw = _r["tactics"].get("switch")
	var whens: Array = [["Never", null]]
	for c in GameData.tactic_switches():
		whens.append([c["name"], c["id"]])
	var row := Ui.hbox(box, 8)
	Ui.label(row, "When", "Small", false).custom_minimum_size.x = 64
	Ui.option(row, whens, sw["when"] if sw is Dictionary else null, func(v): main.set_switch("when", v)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not (sw is Dictionary):
		return
	for c in GameData.tactic_switches():
		if c["id"] == sw["when"]:
			Ui.label(box, c["desc"], "SmallMuted")
	for key in GameData.tactic_options():
		var items: Array = [["Keep (%s)" % Ui.tactic_name(key, _r["tactics"][key]), null]]
		for o in GameData.tactic_options()[key]:
			items.append([o["name"], o["id"]])
		var r := Ui.hbox(box, 8)
		Ui.label(r, key.capitalize(), "Small", false).custom_minimum_size.x = 64
		Ui.option(r, items, sw["then"].get(key), func(v): main.set_switch(key, v)).size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Controller (Pad): X rerolls, Y freezes, LB and RB step through the
## panels (phone) or the inspector's tabs (desktop).
func on_pad(b: int) -> bool:
	match b:
		JOY_BUTTON_X:
			return on_key(KEY_R)
		JOY_BUTTON_Y:
			return on_key(KEY_L)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var step := -1 if b == JOY_BUTTON_LEFT_SHOULDER else 1
			if not main.compact:
				return false
			var panes := ["market", "loadout", "tactics", "scout"]
			main.set_shop_pane(panes[(panes.find(main.shop_pane) + step + panes.size()) % panes.size()])
			return true
	return false


func on_key(k: Key) -> bool:
	if k >= KEY_1 and k <= KEY_9:
		var i := int(k - KEY_1)
		if not _r["discoveries"].is_empty():
			if i >= _r["discoveries"][0]["options"].size():
				return false
			main.pick_discovery(i)
			return true
		if i < _r["shop"].size() and _r["shop"][i] != null:
			main.buy(i)
			return true
		return false
	match k:
		KEY_R:
			main.reroll()
		KEY_Z:
			if Run.last_buy(_r) == null:
				return false
			main.undo_buy()
		KEY_L:
			main.toggle_freeze()
		KEY_U:
			if Run.market_price(_r) == null:
				return false
			main.upgrade_market()
		KEY_D:
			main.drill()
		KEY_F, KEY_ENTER, KEY_KP_ENTER:
			main.start_fight()
		KEY_E:
			var ev = _r.get("event")
			if not (ev is Dictionary) or ev.get("taken", false):
				return false
			main.take_event()
		KEY_T:
			if not main.compact:
				return false
			main.set_shop_pane("market" if main.shop_pane == "tactics" else "tactics")
		KEY_S:
			if main.compact:
				main.set_shop_pane("market" if main.shop_pane == "scout" else "scout")
			elif main.shop_sel != null:
				main.select_in_shop(null)
			else:
				return false
		_:
			return false
	return true
