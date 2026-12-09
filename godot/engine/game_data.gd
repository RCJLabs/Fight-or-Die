class_name GameData
extends RefCounted
## Game data exported from src/data/ by `npm run export:godot`.
##
## Loaded lazily from res://data/*.json into static vars, so engine code and
## headless tests need no autoload or scene tree. The data is read-only: never
## mutate what these return.
##
## JSON numbers arrive as floats. Cast with int() where a value is used as an
## index, a Dictionary key or in printed text (GODOT_PORT.md 6.3).
##
## JS name -> here:
##   constants.js         constants() / const_value(name)
##   ALL_ITEMS            all_items()       (items.json order)
##   ITEMS                items()           (id -> item, same order)
##   itemsForCulture      items_for_culture(culture)
##   WARRIORS             warriors()        (id -> warrior, warriors.json order)
##   WARRIOR_IDS          warrior_ids()
##   MATERIALS            materials()
##   TACTIC_OPTIONS       tactic_options()
##   DEFAULT_TACTICS      default_tactics()
##   SYNERGIES (data)     synergy_defs()    (logic is ported in step 2)
##   SKIRMISHER_MAX_WEIGHT  skirmisher_max_weight()

const DATA_DIR := "res://data/"

static var _constants: Dictionary = {}
static var _all_items: Array = []
static var _items: Dictionary = {}
static var _warriors: Dictionary = {}
static var _arenas: Dictionary = {}
static var _arena_ids: Array[String] = []
static var _events: Dictionary = {}
static var _event_ids: Array[String] = []
static var _event_rules: Dictionary = {}
static var _champions: Dictionary = {}
static var _champion_ids: Array[String] = []
static var _champion_rules: Dictionary = {}
static var _orders: Dictionary = {}
static var _supplies: Dictionary = {}
static var _contracts: Array = []
static var _chronicles: Dictionary = {}
static var _chronicle_rules: Dictionary = {}
static var _rivalries: Array = []
static var _supply_rules: Dictionary = {}
static var _order_ids: Array[String] = []
static var _bot_rules: Dictionary = {}
static var _rival_styles: Dictionary = {}
static var _alt_kits: Dictionary = {}
static var _mastery: Dictionary = {}
static var _scenarios: Array = []
static var _rival_style_ids: Array[String] = []
static var _rival_names: Array = []
static var _nemesis_rules: Dictionary = {}
static var _gear_values: Dictionary = {}
static var _unlock_rules: Dictionary = {}
static var _heroic: Dictionary = {}
static var _mutators: Dictionary = {}
static var _mutator_ids: Array[String] = []
static var _daily_mutators_from := ""
static var _daily_deck_from := ""
static var _customs: Dictionary = {}
static var _charge: Dictionary = {}
static var _mounts: Dictionary = {}
static var _duo: Dictionary = {}
static var _stand: Dictionary = {}
static var _eras: Dictionary = {}
static var _achievement_data: Dictionary = {}
static var _warrior_ids: Array[String] = []
static var _materials: Dictionary = {}
static var _tactics: Dictionary = {}
static var _synergies: Dictionary = {}
static var _loaded := false


## Parses res://data/<file_name>. Fails loudly: the engine can't run without it.
static func load_json(file_name: String) -> Variant:
	return load_json_at(DATA_DIR + file_name)


## Parses the JSON file at path, or returns null after push_error.
static func load_json_at(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("GameData: cannot read %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return null
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_error("GameData: %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


## Loads every data file once. Every getter calls this, so callers never need to.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true

	var c = load_json("constants.json")
	_constants = c if c is Dictionary else {}

	var it = load_json("items.json")
	_all_items = it if it is Array else []
	_items = {}
	for item in _all_items:
		_items[item["id"]] = item

	var w = load_json("warriors.json")
	_warriors = {}
	_warrior_ids.clear()
	if w is Array:
		for warrior in w:
			_warriors[warrior["id"]] = warrior
			_warrior_ids.append(warrior["id"])

	var ar = load_json("arenas.json")
	_arenas = {}
	_arena_ids.clear()
	if ar is Array:
		for arena in ar:
			_arenas[arena["id"]] = arena
			_arena_ids.append(arena["id"])

	var ev = load_json("events.json")
	_events = {}
	_event_ids.clear()
	_event_rules = {}
	if ev is Dictionary:
		_event_rules = ev["rules"]
		for e in ev["events"]:
			_events[e["id"]] = e
			_event_ids.append(e["id"])

	var ch = load_json("champions.json")
	_champions = {}
	_champion_ids.clear()
	_champion_rules = {}
	if ch is Dictionary:
		_champion_rules = ch["rules"]
		for champ in ch["champions"]:
			_champions[champ["id"]] = champ
			_champion_ids.append(champ["id"])

	var od = load_json("orders.json")
	_orders = {}
	_order_ids.clear()
	if od is Dictionary:
		for o in od["orders"]:
			_orders[o["id"]] = o
			_order_ids.append(o["id"])

	var cd = load_json("contracts.json")
	_contracts = cd["contracts"] if cd is Dictionary else []

	var chd = load_json("chronicles.json")
	_chronicles = chd["chronicles"] if chd is Dictionary else {}
	_chronicle_rules = chd["rules"] if chd is Dictionary else {"chapters": [], "factMax": 140}

	var rvd = load_json("rivalries.json")
	_rivalries = rvd["rivalries"] if rvd is Dictionary else []

	var supd = load_json("supplies.json")
	_supplies = {}
	if supd is Dictionary:
		_supply_rules = supd["rules"]
		for s in supd["supplies"]:
			_supplies[s["id"]] = s

	var bd = load_json("bots.json")
	_bot_rules = bd["rules"] if bd is Dictionary else {}
	_rival_styles = {}
	_rival_style_ids.clear()
	if bd is Dictionary:
		for st in bd.get("styles", []):
			_rival_styles[st["id"]] = st
			_rival_style_ids.append(st["id"])
		_rival_names = bd.get("names", [])
		_nemesis_rules = bd.get("nemesis", {})
	var gv = load_json("gear-values.json")
	_gear_values = gv if gv is Dictionary else {}
	var ud = load_json("unlocks.json")
	_unlock_rules = ud["rules"] if ud is Dictionary else {}
	_heroic = ud.get("heroic", {"max": 0, "levels": []}) if ud is Dictionary else {"max": 0, "levels": []}
	var kd = load_json("kits.json")
	_alt_kits = kd.get("kits", {}) if kd is Dictionary else {}
	_mastery = kd.get("mastery", {}) if kd is Dictionary else {}
	var sd = load_json("scenarios.json")
	_scenarios = sd.get("scenarios", []) if sd is Dictionary else []
	var md = load_json("mutators.json")
	_mutators = {}
	_mutator_ids.clear()
	if md is Dictionary:
		_daily_mutators_from = str(md["dailyFrom"])
		_daily_deck_from = str(md.get("deckFrom", ""))
		for m in md["mutators"]:
			_mutators[m["id"]] = m
			_mutator_ids.append(m["id"])
	var cud = load_json("customs.json")
	_customs = cud["customs"] if cud is Dictionary else {}
	var mod = load_json("mounts.json")
	_charge = mod["charge"] if mod is Dictionary else {}
	_mounts = mod["mounts"] if mod is Dictionary else {}
	var duo = load_json("duo.json")
	_duo = duo if duo is Dictionary else {}
	var stand = load_json("laststand.json")
	_stand = stand if stand is Dictionary else {}
	var erd = load_json("eras.json")
	_eras = erd["eras"] if erd is Dictionary else {}
	var ad = load_json("achievements.json")
	_achievement_data = ad if ad is Dictionary else {"rules": {}, "groups": [], "achievements": []}

	var m = load_json("materials.json")
	_materials = m if m is Dictionary else {}

	var t = load_json("tactics.json")
	_tactics = t if t is Dictionary else {}

	var s = load_json("synergies.json")
	_synergies = s if s is Dictionary else {}


## Forgets the loaded data, so the next getter reloads it. For tests and tools.
static func reload() -> void:
	_loaded = false
	ensure_loaded()


static func constants() -> Dictionary:
	ensure_loaded()
	return _constants


static func const_value(name: String) -> Variant:
	ensure_loaded()
	return _constants[name]


static func all_items() -> Array:
	ensure_loaded()
	return _all_items


static func items() -> Dictionary:
	ensure_loaded()
	return _items


static func item(id: String) -> Dictionary:
	ensure_loaded()
	return _items[id]


## RELIC_IDS: relics (culture "relic"), in data order.
static func relic_ids() -> Array:
	ensure_loaded()
	return _all_items.filter(func(i): return i["kind"] == "relic").map(func(i): return i["id"])


static func items_for_culture(culture: String) -> Array:
	ensure_loaded()
	return _all_items.filter(func(i): return i["culture"] == culture)


static func warriors() -> Dictionary:
	ensure_loaded()
	return _warriors


static func warrior(id: String) -> Dictionary:
	ensure_loaded()
	return _warriors[id]


static func warrior_ids() -> Array[String]:
	ensure_loaded()
	return _warrior_ids


## Battlefields (src/data/arenas.js), id -> arena, in arenas.json order.
static func arenas() -> Dictionary:
	ensure_loaded()
	return _arenas


static func arena_ids() -> Array[String]:
	ensure_loaded()
	return _arena_ids


## Events between rounds (src/data/events.js), id -> event, in events.json order.
static func events() -> Dictionary:
	ensure_loaded()
	return _events


static func event_ids() -> Array[String]:
	ensure_loaded()
	return _event_ids


## EVENT_RULES: {chance}.
static func event_rules() -> Dictionary:
	ensure_loaded()
	return _event_rules


static func materials() -> Dictionary:
	ensure_loaded()
	return _materials


## Champions (src/data/champions.js), id -> champion, in champions.json order.
static func champions() -> Dictionary:
	ensure_loaded()
	return _champions


static func champion_ids() -> Array[String]:
	ensure_loaded()
	return _champion_ids


## CHAMPION_RULES: {lootRounds, lootLead, finalLead, finalRelics, botWinChance}.
static func champion_rules() -> Dictionary:
	ensure_loaded()
	return _champion_rules


## Battle orders (src/data/orders.js), id -> order, in orders.json order.
static func orders() -> Dictionary:
	ensure_loaded()
	return _orders


static func order_ids() -> Array[String]:
	ensure_loaded()
	return _order_ids


## Battle supplies (src/data/supplies.js), id -> supply, in supplies.json order.
static func supplies() -> Dictionary:
	ensure_loaded()
	return _supplies


## The supply, or null for an unknown id.
static func supply(id: String) -> Variant:
	ensure_loaded()
	return _supplies.get(id)


## SUPPLY_RULES: {max}.
static func supply_rules() -> Dictionary:
	ensure_loaded()
	return _supply_rules


## The order, or null for an unknown id.
static func order(id: String) -> Variant:
	ensure_loaded()
	return _orders.get(id)


## UNLOCK_RULES (src/data/unlocks.js): the starting roster and recruiting.
static func unlock_rules() -> Dictionary:
	ensure_loaded()
	return _unlock_rules


## Heroic levels (src/data/heroic.js): [{level, text, effect}], easiest first.
static func heroic_levels() -> Array:
	ensure_loaded()
	return _heroic["levels"]


static func max_heroic() -> int:
	ensure_loaded()
	return int(_heroic["max"])


## Run mutators (src/data/mutators.js) by id: {id, name, desc, effect, note}.
static func mutators() -> Dictionary:
	ensure_loaded()
	return _mutators


## Mutator ids in list order (the daily draws from it).
static func mutator_ids() -> Array[String]:
	ensure_loaded()
	return _mutator_ids


## The first day the daily rolls a mutator ("YYYY-MM-DD").
static func daily_mutators_from() -> String:
	ensure_loaded()
	return _daily_mutators_from


## The first day the daily deals its mutators like a deck (JS DAILY_DECK_FROM).
static func daily_deck_from() -> String:
	ensure_loaded()
	return _daily_deck_from


## Duel customs (src/data/customs.js) by id: {id, name, yieldAt?, wound?}.
static func customs() -> Dictionary:
	ensure_loaded()
	return _customs


## Horses (src/data/mounts.js): the charge's rules (CHARGE).
static func charge() -> Dictionary:
	ensure_loaded()
	return _charge


## The Duo run's rules (src/data/duo.js DUO_RULES).
static func duo_rules() -> Dictionary:
	ensure_loaded()
	return _duo


## Last stand's rules (src/data/laststand.js STAND_RULES).
static func stand_rules() -> Dictionary:
	ensure_loaded()
	return _stand


## Quick pings between Duo partners (src/data/duo.js PINGS): [{id, text}].
static func pings() -> Array:
	ensure_loaded()
	return _duo.get("pingList", [])


static func ping_text(id: String) -> String:
	for p in pings():
		if p["id"] == id:
			return p["text"]
	return id


## Team synergies (Duo: src/data/teams.js): [{id, name, req, effect, mods, note}].
static func team_synergies() -> Array:
	ensure_loaded()
	return _duo.get("teams", [])


static func team_synergy(id: String) -> Variant:
	for s in team_synergies():
		if s["id"] == id:
			return s
	return null


## Horses (src/data/mounts.js) by id: {id, name, warrior, ticks?, power?, ...}.
static func mounts() -> Dictionary:
	ensure_loaded()
	return _mounts


## Eras (src/data/eras.js) by id: {id, name, warriors, note}, for era drafts.
static func eras() -> Dictionary:
	ensure_loaded()
	return _eras


## ACHIEVEMENTS (src/data/achievements.js), in list order: {id, group, name, desc}.
static func achievements() -> Array:
	ensure_loaded()
	return _achievement_data["achievements"]


## ACHIEVEMENT_RULES: the thresholds.
static func achievement_rules() -> Dictionary:
	ensure_loaded()
	return _achievement_data["rules"]


## ACHIEVEMENT_GROUPS: the headings, in order: {id, name}.
static func achievement_groups() -> Array:
	ensure_loaded()
	return _achievement_data["groups"]


## BOT_RULES (src/data/bots.js): how rival bots shop.
static func bot_rules() -> Dictionary:
	ensure_loaded()
	return _bot_rules


## ALT_KITS (src/data/kits.js): {warriorId: {name, kit, note}}.
static func alt_kits() -> Dictionary:
	ensure_loaded()
	return _alt_kits


## SCENARIOS (src/data/scenarios.js): the historical scenarios, in order.
static func scenarios() -> Array:
	ensure_loaded()
	return _scenarios


## MASTERY (src/data/kits.js): {crownXp, levels: [{level, xp, unlock}], kitLevel}.
## Run contracts (src/data/contracts.js), in order.
static func contracts() -> Array:
	ensure_loaded()
	return _contracts


## A warrior's chronicle (src/data/chronicles.js): {who, fought, myth, game,
## facts}, or {} for one without.
static func chronicle(warrior_id: String) -> Dictionary:
	ensure_loaded()
	return _chronicles.get(warrior_id, {})


## CHRONICLE_RULES: {chapters: [{id, title, level}], factMax}.
static func chronicle_rules() -> Dictionary:
	ensure_loaded()
	return _chronicle_rules


## Real rivalries (src/data/rivalries.js): [{a, b, won, battle, text}].
static func rivalries() -> Array:
	ensure_loaded()
	return _rivalries


## The rivalry between two warriors, either way round, or {} (rivalryOf).
static func rivalry(a: String, b: String) -> Dictionary:
	for r in rivalries():
		if (r["a"] == a and r["b"] == b) or (r["a"] == b and r["b"] == a):
			return r
	return {}


static func mastery() -> Dictionary:
	ensure_loaded()
	return _mastery


## RIVAL_STYLES (src/data/rivals.js): how each rival shops and fights, by id.
static func rival_styles() -> Dictionary:
	ensure_loaded()
	return _rival_styles


static func rival_style_ids() -> Array[String]:
	ensure_loaded()
	return _rival_style_ids


## RIVAL_NAMES (src/data/rivals.js).
static func rival_names() -> Array:
	ensure_loaded()
	return _rival_names


## NEMESIS_RULES (src/data/rivals.js).
static func nemesis_rules() -> Dictionary:
	ensure_loaded()
	return _nemesis_rules


## The bots' cached gear values (src/engine/gear-value.js gearTables):
## {offense: {id: [per q: [4 ranges]]}, armor: {id: [per q: [3]]}, none: {location: [3]}}.
static func gear_values() -> Dictionary:
	ensure_loaded()
	return _gear_values


static func tactic_options() -> Dictionary:
	ensure_loaded()
	return _tactics["options"]


## BATTLE_CRIES: id -> {name, desc, ticks, stamina, accuracy, defense, tactics}.
static func battle_cries() -> Dictionary:
	ensure_loaded()
	return _tactics.get("cries", {})


## TACTIC_SWITCHES: the conditions a tactics switch can wait for, in order.
static func tactic_switches() -> Array:
	ensure_loaded()
	return _tactics.get("switches", [])


static func default_tactics() -> Dictionary:
	ensure_loaded()
	return _tactics["defaults"]


static func synergy_defs() -> Array:
	ensure_loaded()
	return _synergies["synergies"]


static func skirmisher_max_weight() -> float:
	ensure_loaded()
	return _synergies["skirmisherMaxWeight"]
