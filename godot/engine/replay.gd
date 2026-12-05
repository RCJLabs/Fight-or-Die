class_name Replay
## Fight codes (src/engine/replay.js): a fight as a string to copy, paste
## and play again. The format is described there; tests/golden/replays.json
## checks this port writes and reads the same codes.
##   Replay.encode_fight({a, b, seed, arena, names, round}) -> "FOD-…"
##   Replay.decode_fight(code) -> {ok: true, fight, sameRules} | {ok: false, error}

const B64 := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
const TACTIC_KEYS := ["range", "target", "tempo"]

static var _info: Dictionary = {}
static var _space: RegEx = null


## {stamp, version, prefix} from data/replay.json (the JS rulesStamp()).
static func info() -> Dictionary:
	if _info.is_empty():
		var d = GameData.load_json("replay.json")
		_info = d if d is Dictionary else {"stamp": "", "version": 1, "prefix": "FOD-"}
	return _info


static func prefix() -> String:
	return info()["prefix"]


static func rules_stamp() -> String:
	return info()["stamp"]


static func _esc(s: String) -> String:
	return s.replace("%", "%25").replace("|", "%7C")


static func _unesc(s: String) -> String:
	return s.replace("%7C", "|").replace("%25", "%")


## Whole numbers from JSON come in as floats: written without ".0".
static func _num(v) -> String:
	return str(int(v)) if float(v) == floor(float(v)) else str(v)


static func _tactics_text(t: Dictionary) -> String:
	return "/".join(TACTIC_KEYS.map(func(k): return str(t[k]) if t.get(k) != null else ""))


static func _tactics_from(s: String) -> Dictionary:
	var out := {}
	var parts := s.split("/")
	for i in mini(parts.size(), TACTIC_KEYS.size()):
		if parts[i] != "":
			out[TACTIC_KEYS[i]] = parts[i]
	return out


static func _build_text(b: Dictionary) -> String:
	var loadout: Dictionary = b.get("loadout", {})
	var slots: Array = []
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = loadout.get(slot)
		if e == null:
			slots.append("")
		elif int(e["q"]) > 1:
			slots.append("%s*%d" % [e["id"], int(e["q"])])
		else:
			slots.append(str(e["id"]))
	var t: Dictionary = b.get("tactics", {})
	var tactics := _tactics_text(t)
	if t.get("switch") is Dictionary:
		var sw: Dictionary = t["switch"]
		tactics += "~%s~%s" % [sw["when"], _tactics_text(sw.get("then", {}) if sw.get("then") is Dictionary else {})]
	var wounds: Array = []
	if b.get("wounds") is Dictionary:
		for loc in b["wounds"]:
			wounds.append("%s:%s" % [loc, _num(b["wounds"][loc])])
	return ";".join([
		b["warriorId"],
		",".join(slots),
		",".join(b.get("perks", [])),
		",".join(b["relics"]) if b.get("relics") is Array else "-",
		tactics,
		str(b["order"]) if b.get("order") != null else "",
		_num(b["drill"]) if b.get("drill") != null else "",
		",".join(wounds),
	])


static func _list(s: String) -> Array:
	return [] if s == "" else Array(s.split(","))


## The build a code's part holds, or null if it doesn't fit this game's data.
static func _build_from(s: String) -> Variant:
	var p := s.split(";")
	if p.size() != 8:
		return null
	if not GameData.warriors().has(p[0]):
		return null
	var slots: Array = GameData.const_value("GEAR_SLOTS")
	var parts := p[1].split(",")
	if parts.size() != slots.size():
		return null
	var loadout := {}
	for i in slots.size():
		if parts[i] == "":
			loadout[slots[i]] = null
			continue
		var iq := parts[i].split("*")
		if not GameData.items().has(iq[0]):
			return null
		loadout[slots[i]] = {"id": iq[0], "q": int(iq[1]) if iq.size() > 1 else 1}
	var tp := p[4].split("~")
	var build := {"warriorId": p[0], "loadout": loadout, "perks": _list(p[2]), "tactics": _tactics_from(tp[0])}
	if tp.size() > 1:
		build["tactics"]["switch"] = {"when": tp[1], "then": _tactics_from(tp[2] if tp.size() > 2 else "")}
	if p[3] != "-":
		build["relics"] = _list(p[3])
	if p[5] != "":
		if not GameData.orders().has(p[5]):
			return null
		build["order"] = p[5]
	if p[6] != "":
		build["drill"] = int(p[6])
	if p[7] != "":
		var w := {}
		for x in _list(p[7]):
			var lv: PackedStringArray = x.split(":")
			w[lv[0]] = int(lv[1])
		build["wounds"] = w
	return build


static func encode_fight(fight: Dictionary) -> String:
	var names = fight.get("names")
	var text := "|".join([
		str(int(info()["version"])),
		rules_stamp(),
		_num(fight["round"]) if fight.get("round") != null else "",
		_esc(Rng.seed_string(fight["seed"])),
		str(fight["arena"]) if fight.get("arena") != null else "",
		_esc(str(names["a"])) if names is Dictionary else "",
		_esc(str(names["b"])) if names is Dictionary else "",
		_build_text(fight["a"]),
		_build_text(fight["b"]),
	])
	return prefix() + to_base64_url(text.to_utf8_buffer())


static func decode_fight(code) -> Dictionary:
	if _space == null:
		_space = RegEx.create_from_string("\\s+")
	var s := _space.sub(str(code) if code != null else "", "", true)
	if not s.begins_with(prefix()):
		return {"ok": false, "error": "That isn’t a fight code. They start with FOD-."}
	var damaged := {"ok": false, "error": "That fight code is damaged. Copy the whole code and try again."}
	var bytes = from_base64_url(s.substr(prefix().length()))
	if bytes == null:
		return damaged
	var text: String = bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return damaged
	var p := text.split("|")
	if p[0] != str(int(info()["version"])):
		return {"ok": false, "error": "That fight code is from another version of the game."}
	if p.size() != 9:
		return damaged
	var unknown := {"ok": false, "error": "That fight code uses gear or warriors this version of the game doesn’t have."}
	if p[4] != "" and not GameData.arenas().has(p[4]):
		return unknown
	var a = _build_from(p[7])
	var b = _build_from(p[8])
	if a == null or b == null:
		return unknown
	var fight := {
		"a": a,
		"b": b,
		"seed": _unesc(p[3]),
		"arena": null if p[4] == "" else p[4],
		"names": null if p[5] == "" and p[6] == "" else {"a": _unesc(p[5]), "b": _unesc(p[6])},
		"round": null if p[2] == "" else int(p[2]),
	}
	return {"ok": true, "fight": fight, "sameRules": p[1] == rules_stamp()}


## base64url without padding.
static func to_base64_url(bytes: PackedByteArray) -> String:
	var out := ""
	var n_bytes := bytes.size()
	for i in range(0, n_bytes, 3):
		var n := bytes[i] << 16
		if i + 1 < n_bytes:
			n |= bytes[i + 1] << 8
		if i + 2 < n_bytes:
			n |= bytes[i + 2]
		var chars := mini(4, ceili((n_bytes - i) * 8 / 6.0))
		for k in chars:
			out += B64[(n >> (18 - 6 * k)) & 63]
	return out


## The bytes, or null if s isn't base64url.
static func from_base64_url(s: String) -> Variant:
	if s.length() % 4 == 1:
		return null
	var out := PackedByteArray()
	var n := 0
	var bits := 0
	for ch in s:
		var v := B64.find(ch)
		if v < 0:
			return null
		n = ((n << 6) | v) & 0xFFFFFF
		bits += 6
		if bits >= 8:
			bits -= 8
			out.append((n >> bits) & 255)
	return out
