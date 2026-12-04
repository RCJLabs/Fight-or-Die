extends Screen
## Armory: every item in the game, by culture, with its stats, its
## historical note and the warrior wearing it.
##   Left: the cultures. Middle: their items, by slot. Right: the selected
##   item, drawn on its warrior (starting kit plus this item).
## Keys: ← → culture, ↑ ↓ item.

const SLOT_ORDER := ["ranged", "long", "main", "dagger", "shield", "head", "torso", "arms", "legs", "perk"]

var _items: Array = []
var _detail: VBoxContainer
var _tiles := {}  ## item id -> ClickCard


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
	var listed: Array = []
	if not compact:
		listed = ids
	for id in listed:
		var tile := ClickCard.new()
		tile.selected = id == A["culture"]
		tile.tooltip_text = GameData.warrior(id)["name"]
		list.add_child(tile)
		var row := Ui.hbox(tile, 8)
		row.add_child(Ui.token(id, 28 if compact else 30))
		if not compact:
			Ui.label(row, GameData.warrior(id)["name"], "Small", false)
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
	Ui.label(head, "%d items" % _items.size(), "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body := Ui.scroll(mid, 6)
	body.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tiles = {}
	var last_slot := ""
	var grid: GridContainer = null
	for it in _items:
		if it["slot"] != last_slot:
			last_slot = it["slot"]
			Ui.label(body, Ui.slot_label(last_slot).to_upper(), "Tag")
			grid = GridContainer.new()
			grid.columns = 3 if compact else 2
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			body.add_child(grid)
		grid.add_child(_tile(it, w))

	# The selected item.
	var right := Ui.expand(Ui.vbox(cols, 8), 1.0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail = right
	_show_item()


func _tile(it: Dictionary, w: Dictionary) -> ClickCard:
	var tile := ClickCard.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.selected = it["id"] == main.armory["item"]
	tile.tooltip_text = Ui.item_tooltip(it)
	var v := Ui.vbox(tile, 2)
	var top := Ui.hbox(v, 6)
	Ui.label(top, "TIER %d" % int(it["tier"]), "Tag", false)
	if w["startingKit"].values().has(it["id"]):
		Ui.label(top, "· START", "Tag", false)
	Ui.spacer(top)
	Ui.label(top, "%dg" % int(it["cost"]), "Gold", false)
	var name := Ui.label(v, it["name"], "H3", false)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	tile.pressed.connect(func(): _pick_item(it["id"]))
	_tiles[it["id"]] = tile
	return tile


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
	var stats := Ui.panel()
	stats.theme_type_variation = "Inset"
	box.add_child(stats)
	if main.compact:
		stats.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("bg"), Ui.c("line"), 8, 1, 8, 5))
	var v := Ui.vbox(stats, 1 if main.compact else 3)
	if it["kind"] == "perk":
		Ui.label(v, it["effect"], "Small")
	else:
		for line in Describe.describe_item(it).split(" | "):
			Ui.label(v, line, "Small")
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
