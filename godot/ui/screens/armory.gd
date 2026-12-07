extends Screen
## Armory: every item in the game, by culture, with its stats, its
## historical note and the warrior wearing it.
##   Left: the cultures, a grid of tokens. Middle: their items in a table,
##   a row per slot and a column per tier. Right: the selected item, drawn
##   on its warrior (starting kit plus this item). Nothing scrolls unless
##   the window is very short.
## Keys: ← → culture, ↑ ↓ item.

const SLOT_ORDER := ["ranged", "long", "main", "dagger", "shield", "head", "torso", "arms", "legs", "perk"]

var _items: Array = []
var _detail: VBoxContainer
var _tiles := {}  ## item id -> ClickCard
var _names := {}  ## item id -> its tile's name Label
var _plan_box: VBoxContainer


func build() -> void:
	var A: Dictionary = main.armory
	var ids := GameData.warrior_ids()
	if not ids.has(A["culture"]):
		A["culture"] = main.title_pick if ids.has(main.title_pick) else ids[0]
	_items = _culture_items(A["culture"])
	if _items.filter(func(it): return it["id"] == A["item"]).is_empty():
		A["item"] = _first_item(A["culture"])
	var compact: bool = main.compact
	var cols := Ui.hbox(Ui.margin(self, main.pad()), 10 if compact else 16)

	# Cultures. A phone picks them full screen instead (the header's button).
	var left := Ui.vbox(cols, 6)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 200
	left.visible = not compact
	if not compact:
		Ui.label(left, "Armory", "H1")
	var list := Ui.scroll(left, 4)
	list.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tokens := GridContainer.new()
	tokens.columns = 5
	tokens.add_theme_constant_override("h_separation", 4)
	tokens.add_theme_constant_override("v_separation", 4)
	list.add_child(tokens)
	if not compact:
		for id in ids:
			var tile := ClickCard.new()
			tile.selected = id == A["culture"]
			tile.tooltip_text = "%s\n%s" % [GameData.warrior(id)["name"], Codex.summary(main.stats, id)]
			if Codex.complete(main.stats, id):
				tile.accent = Ui.c("gold")
			tile.set_padding(4, 4)
			tokens.add_child(tile)
			var c := CenterContainer.new()
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(c)
			c.add_child(Ui.token(id, 28))
			tile.pressed.connect(func(): _pick_culture(id))

	# Items, by slot.
	var mid := Ui.expand(Ui.vbox(cols, 6), 1.0 if compact else 1.25)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var w := GameData.warrior(A["culture"])
	var head := Ui.hbox(mid, 8)
	if compact:
		var pick := Ui.button(head, "%s  ▾" % w["name"], func():
			_picker = Ui.warrior_picker(self, "Armory", A["culture"], _pick_culture), "SmallButton")
		pick.custom_minimum_size.y = 44
	else:
		Ui.label(head, w["name"], "H2", false)
	Ui.spacer(head)
	var p := Codex.progress(main.stats, w["id"])
	var done := Codex.complete(main.stats, w["id"])
	var cx := Ui.label(head, ("Codex complete  ✓ %d/%d" if done else "Codex  ✓ %d/%d") % [p["won"], p["total"]]
		+ ("  ★ %d" % p["crowned"] if p["crowned"] > 0 else ""), "SmallMuted", false)
	cx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cx.mouse_filter = Control.MOUSE_FILTER_STOP
	if done:
		cx.add_theme_color_override("font_color", Ui.c("gold"))
	cx.tooltip_text = "%s.\nWin a fight with every %s item to complete it: +%d mastery XP for the %s." % [
		Codex.summary(main.stats, w["id"]), w["name"], Codex.XP, w["name"]]
	var body := Ui.scroll(mid, 6)
	body.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tiles = {}
	_names = {}
	_table(body, w)
	_plan_box = Ui.vbox(mid, 4)
	_plan_line()

	# The selected item.
	var right := Ui.expand(Ui.vbox(cols, 8), 1.0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail = right
	_show_item()


## The items as a table: a row per slot, a column per tier, each cell the
## items of that slot and tier (one, now and then two or three).
func _table(body: Control, w: Dictionary) -> void:
	var tiers := 1
	var slots: Array = []
	for it in _items:
		tiers = maxi(tiers, int(it["tier"]))
		if not slots.has(it["slot"]):
			slots.append(it["slot"])
	var grid := GridContainer.new()
	grid.columns = tiers + 1
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3 if main.compact else 6)
	body.add_child(grid)
	grid.add_child(Control.new())
	for t in tiers:
		var h := Ui.label(grid, "TIER %d" % (t + 1), "Tag", false)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for slot in slots:
		var name := Ui.label(grid, Ui.slot_label(slot), "SmallMuted", false)
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for t in tiers:
			var cell := Ui.vbox(grid, 4)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.custom_minimum_size.x = 0
			for it in _items:
				if it["slot"] == slot and int(it["tier"]) == t + 1:
					cell.add_child(_tile(it, w))
	var key := Ui.label(body, "● in the starting kit  ·  ◆ on your plan  ·  codex: ○ fought with, ✓ won with, ★ crowned with", "SmallMuted", false)
	key.visible = not main.compact
	key.tooltip_text = "Gold price in each cell's corner; hover an item for its stats."


func _tile(it: Dictionary, w: Dictionary) -> ClickCard:
	var tile := ClickCard.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.selected = it["id"] == main.armory["item"]
	tile.tooltip_text = Ui.item_tooltip(it)
	tile.set_padding(8, 2 if main.compact else 5)
	var top := Ui.hbox(tile, 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name := Ui.label(top, "", "Small", false)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	name.custom_minimum_size.x = 24
	var cl := Codex.level(main.stats, it["id"])
	if cl > 0:
		var mark := Ui.label(top, ["", "○", "✓", "★"][cl], "Small", false)
		mark.add_theme_font_size_override("font_size", 12)
		mark.add_theme_color_override("font_color", Ui.c(["", "muted", "win", "gold"][cl]))
	var g := Ui.label(top, "%dg" % int(it["cost"]), "Gold", false)
	g.add_theme_font_size_override("font_size", 12)
	tile.pressed.connect(func(): _pick_item(it["id"]))
	_tiles[it["id"]] = tile
	_names[it["id"]] = name
	_mark(it["id"])
	return tile


## A tile's marks: ● starting kit, ◆ (and a blue edge) on your plan.
func _mark(id: String) -> void:
	var w := GameData.warrior(main.armory["culture"])
	var planned: bool = main.plan_for(w["id"]).has(id)
	_names[id].text = ("◆ " if planned else "") + ("● " if w["startingKit"].values().has(id) else "") + GameData.item(id)["name"]
	_tiles[id].accent = Ui.c("side_b") if planned else Color.TRANSPARENT


## Under the table: the warrior's plan, its price, and a way to clear it.
func _plan_line() -> void:
	for c in _plan_box.get_children():
		_plan_box.remove_child(c)
		c.queue_free()
	var wid: String = main.armory["culture"]
	var plan := BuildPlan.sorted(main.plan_for(wid))
	var row := Ui.hbox(_plan_box, 8)
	if plan.is_empty():
		var l := Ui.label(row, "◆ Plan a build: pick an item, then Add to plan. The market marks what's on it.", "SmallMuted")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var gold := 0
	for id in plan:
		gold += int(GameData.item(id)["cost"])
	var names: Array = plan.map(func(id): return GameData.item(id)["name"])
	var l := Ui.rich(row, "[color=%s][b]◆ Your plan[/b][/color]  %s  %s" % [Ui.hex("side_b"), Ui.esc(", ".join(PackedStringArray(names))),
		Ui.muted("· %dg" % gold)], 13)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear := Ui.button(row, "Clear", func():
		main.clear_plan(wid), "SmallButton")
	clear.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _toggle_plan(id: String) -> void:
	main.toggle_plan(id, main.armory["culture"], false)
	for x in _tiles:
		_mark(x)
	_plan_line()
	_show_item()


## Fills the right column; picking an item redraws only this, so the item
## list keeps its scroll position.
func _show_item() -> void:
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	var A: Dictionary = main.armory
	var it := GameData.item(A["item"])
	var w := GameData.warrior(A["culture"])
	var stage := FightStage.new()
	if not main.compact:
		stage.custom_minimum_size.y = 240
		_detail.add_child(stage)
	var card := Ui.card(_detail, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := Ui.scroll(card, 4 if main.compact else 8)
	var head: VBoxContainer = box
	if main.compact:
		# On a phone the figure stands in the card's corner, beside the
		# name, so the card gets the height.
		var top := Ui.hbox(box, 10)
		stage.custom_minimum_size = Vector2(96, 140)
		top.add_child(stage)
		head = Ui.expand(Ui.vbox(top, 4))
	stage.show_one(_preview_build(w, it), it["id"] if it["kind"] == "weapon" else "", "noon")
	var row := Ui.hbox(head, 8)
	Ui.label(row, "%s · TIER %d" % [Ui.slot_label(it["slot"]).to_upper(), int(it["tier"])], "Tag", false)
	Ui.spacer(row)
	Ui.label(row, "%dg" % int(it["cost"]), "Gold", false)
	Ui.label(head, it["name"], "H2")
	var kits: Array = []
	if w["startingKit"].values().has(it["id"]):
		kits.append("starting kit")
	if w["iconicKit"].values().has(it["id"]) or w.get("iconicPerks", []).has(it["id"]):
		kits.append("historical kit")
	if not kits.is_empty():
		Ui.label(head, "In the %s's %s." % [w["name"], " and ".join(kits)], "SmallMuted")
	var cl := Codex.level(main.stats, it["id"])
	var cline := Ui.label(head, ("Codex: %s %s." % [["", "○", "✓", "★"][cl], Codex.NAMES[cl]]) if cl > 0 else "Codex: not fought with yet.", "SmallMuted")
	if cl > 0:
		cline.add_theme_color_override("font_color", Ui.c(["", "muted", "win", "gold"][cl]))
	var planned: bool = main.plan_for(w["id"]).has(it["id"])
	var pb := Ui.button(head, "◆ On your plan  ✕" if planned else "◆ Add to plan", func(): _toggle_plan(it["id"]), "SmallButton")
	pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pb.tooltip_text = ("Take it off the %s's plan." if planned else "Plan it for your %s runs: the market marks it, and says what's still missing.") % w["name"]
	if planned:
		pb.add_theme_color_override("font_color", Ui.c("side_b"))
	var stats := Ui.panel()
	stats.theme_type_variation = "Inset"
	box.add_child(stats)
	if main.compact:
		stats.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("bg"), Ui.c("line"), 8, 1, 8, 5))
	var v := Ui.vbox(stats, 1 if main.compact else 3)
	if it["kind"] == "perk":
		Ui.label(v, it["effect"], "Small")
	else:
		Ui.stat_labels(v, it)
	for s in _synergies_using(it, w):
		Ui.rich(box, "[b]%s[/b]  %s" % [Ui.esc(s["name"]), Ui.muted(Ui.esc("%s %s" % [s["req"], s["effect"]]))], 13)
	var note := Ui.label(box, it.get("note", ""), "Note")
	if main.compact:
		note.add_theme_font_size_override("font_size", 12)


## Phone: the full-screen warrior picker, while open; Back closes it.
var _picker: Control = null


func close_overlay() -> bool:
	if _picker == null or not is_instance_valid(_picker) or _picker.is_queued_for_deletion():
		return false
	_picker.queue_free()
	_picker = null
	return true


## The warrior in their starting kit, wearing or wielding this item.
func _preview_build(w: Dictionary, it: Dictionary) -> Dictionary:
	var loadout := {}
	for slot in w["startingKit"]:
		loadout[slot] = {"id": w["startingKit"][slot], "q": 1}
	if it["kind"] != "perk":
		loadout[it["slot"]] = {"id": it["id"], "q": 1}
		# A shield needs a one-handed weapon; a two-handed one drops it.
		if it["kind"] == "weapon" and it.get("hands") == 2 and it["slot"] == "main":
			loadout.erase("shield")
	return {"warriorId": w["id"], "loadout": loadout, "perks": []}


## This warrior's signature synergies that this item counts toward.
func _synergies_using(it: Dictionary, w: Dictionary) -> Array:
	var out: Array = []
	for s in GameData.synergy_defs():
		var ws = s.get("warriors")
		var parts = s.get("parts")
		if ws == null or parts == null or not ws.has(w["id"]):
			continue
		for slot in parts:
			if parts[slot].has(it["id"]):
				out.append(s)
				break
	return out


func _culture_items(culture: String) -> Array:
	var list: Array = GameData.items_for_culture(culture).duplicate()
	list.sort_custom(func(x, y):
		var sx := SLOT_ORDER.find(x["slot"])
		var sy := SLOT_ORDER.find(y["slot"])
		if sx != sy:
			return sx < sy
		if int(x["tier"]) != int(y["tier"]):
			return int(x["tier"]) < int(y["tier"])
		return int(x["cost"]) < int(y["cost"]))
	return list


## Opens a culture on its main weapon.
func _first_item(culture: String) -> String:
	var kit: Dictionary = GameData.warrior(culture)["startingKit"]
	for slot in ["main", "long", "ranged"]:
		if kit.has(slot):
			return kit[slot]
	return _culture_items(culture)[0]["id"]


func _pick_culture(id: String) -> void:
	if main.armory["culture"] != id:
		main.armory["culture"] = id
		main.armory["item"] = ""
		rebuild()


func _pick_item(id: String) -> void:
	if main.armory["item"] == id:
		return
	if _tiles.has(main.armory["item"]):
		_tiles[main.armory["item"]].selected = false
	main.armory["item"] = id
	if _tiles.has(id):
		_tiles[id].selected = true
	_show_item()


func on_key(k: Key) -> bool:
	var ids := GameData.warrior_ids()
	var ci := ids.find(main.armory["culture"])
	var ii := _items.map(func(it): return it["id"]).find(main.armory["item"])
	match k:
		KEY_LEFT:
			_pick_culture(ids[(ci - 1 + ids.size()) % ids.size()])
		KEY_RIGHT:
			_pick_culture(ids[(ci + 1) % ids.size()])
		KEY_UP:
			_pick_item(_items[(ii - 1 + _items.size()) % _items.size()]["id"])
		KEY_DOWN:
			_pick_item(_items[(ii + 1) % _items.size()]["id"])
		_:
			return false
	return true
