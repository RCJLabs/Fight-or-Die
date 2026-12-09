class_name Replay
## Fight codes (src/engine/replay.js): a fight as a string to copy, paste
## and play again. The format is described there; tests/golden/replays.json
## checks this port writes and reads the same codes.
##   Replay.encode_fight({a, b, seed, arena, names, round}) -> "FOD-…"
##   Replay.decode_fight(code) -> {ok: true, fight, sameRules} | {ok: false, error}
##   Replay.encode_build({build, name, round}) -> "DUEL-…"
##   Replay.decode_build(code) -> {ok: true, entry, sameRules} | {ok: false, error}
##   Replay.duel_fight(code_a, code_b) -> {ok: true, fight, sameRules} | {ok: false, error}
##   Replay.encode_debate(spec) -> "DEBATE-…"
##   Replay.decode_debate(code) -> {ok: true, debate, sameRules} | {ok: false, error}

const B64 := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
const TACTIC_KEYS := ["range", "target", "tempo"]
const DEBATE_PREFIX := "DEBATE-"
const DEBATE_SOURCES := ["kit", "drafts", "build"]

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


static func build_prefix() -> String:
	return info().get("buildPrefix", "DUEL-")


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
	# Wounds by location, and blood if the build starts short of it (a
	# Last stand's), in one field: "arms:1,blood:62".
	var wounds: Array = []
	if b.get("wounds") is Dictionary:
		for loc in b["wounds"]:
			wounds.append("%s:%s" % [loc, _num(b["wounds"][loc])])
	if b.get("blood") != null:
		wounds.append("blood:%s" % _num(b["blood"]))
	var parts := [
		b["warriorId"],
		",".join(slots),
		",".join(b.get("perks", [])),
		",".join(b["relics"]) if b.get("relics") is Array else "-",
		tactics,
		str(b["order"]) if b.get("order") != null else "",
		_num(b["drill"]) if b.get("drill") != null else "",
		",".join(wounds),
	]
	# Battle supplies: a ninth field, then team synergies (Duo) a tenth,
	# each only when there are some (supplies empty before team synergies).
	var team: Array = b.get("team", [])
	if b.get("supplies", []).size() > 0 or team.size() > 0:
		parts.append(",".join(b.get("supplies", [])))
	if team.size() > 0:
		parts.append(",".join(team))
	return ";".join(PackedStringArray(parts))


static func _list(s: String) -> Array:
	return [] if s == "" else Array(s.split(","))


## The build a code's part holds, or null if it doesn't fit this game's data.
static func _build_from(s: String) -> Variant:
	var p := s.split(";")
	if p.size() < 8 or p.size() > 10:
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
			if lv[0] == "blood":
				build["blood"] = int(lv[1])
			else:
				w[lv[0]] = int(lv[1])
		if not w.is_empty():
			build["wounds"] = w
	if p.size() > 8 and p[8] != "":
		build["supplies"] = _list(p[8])
		for sid in build["supplies"]:
			if not GameData.supplies().has(sid):
				return null
	if p.size() > 9:
		build["team"] = _list(p[9])
		for tid in build["team"]:
			if GameData.team_synergy(tid) == null:
				return null
	return build


static func encode_fight(fight: Dictionary) -> String:
	var names = fight.get("names")
	var parts: Array = [
		str(int(info()["version"])),
		rules_stamp(),
		_num(fight["round"]) if fight.get("round") != null else "",
		_esc(Rng.seed_string(fight["seed"])),
		str(fight["arena"]) if fight.get("arena") != null else "",
		_esc(str(names["a"])) if names is Dictionary else "",
		_esc(str(names["b"])) if names is Dictionary else "",
		_build_text(fight["a"]),
		_build_text(fight["b"]),
	]
	# Battle cries, only when there was one: "a:12:press"; empty before a
	# custom if there was none.
	var cries: Array = []
	for side in ["a", "b"]:
		if fight[side].get("cry") is Dictionary:
			cries.append("%s:%d:%s" % [side, int(fight[side]["cry"]["t"]), fight[side]["cry"]["kind"]])
	var custom = fight.get("custom")
	if not cries.is_empty() or custom != null:
		parts.append(",".join(cries))
	# The duel custom (src/data/customs.js), only when there was one.
	if custom != null:
		parts.append(str(custom))
	var text := "|".join(parts)
	return prefix() + to_base64_url(text.to_utf8_buffer())


## Text with every space and line break taken out, as codes are pasted.
static func _squeeze(code) -> String:
	if _space == null:
		_space = RegEx.create_from_string("\\s+")
	return _space.sub(str(code) if code != null else "", "", true)


static func decode_fight(code) -> Dictionary:
	var s := _squeeze(code)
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
	if p.size() < 9 or p.size() > 11:
		return damaged
	var unknown := {"ok": false, "error": "That fight code uses gear or warriors this version of the game doesn’t have."}
	if p[4] != "" and not GameData.arenas().has(p[4]):
		return unknown
	if p.size() > 10 and not GameData.customs().has(p[10]):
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
	if p.size() > 10:
		fight["custom"] = p[10]
	for c in _list(p[9] if p.size() > 9 else ""):
		var q: PackedStringArray = c.split(":")
		if q.size() != 3 or not (q[0] in ["a", "b"]) or not GameData.battle_cries().has(q[2]):
			return unknown
		fight[q[0]]["cry"] = {"t": int(q[1]), "kind": q[2]}
	return {"ok": true, "fight": fight, "sameRules": p[1] == rules_stamp()}


static func encode_build(entry: Dictionary) -> String:
	var text := "|".join([
		str(int(info()["version"])),
		rules_stamp(),
		_num(entry["round"]) if entry.get("round") != null else "",
		_esc(str(entry["name"])) if entry.get("name") != null else "",
		_build_text(entry["build"]),
	])
	return build_prefix() + to_base64_url(text.to_utf8_buffer())


static func decode_build(code) -> Dictionary:
	var s := _squeeze(code)
	if not s.begins_with(build_prefix()):
		return {"ok": false, "error": "That isn’t a build code. They start with DUEL-."}
	var damaged := {"ok": false, "error": "That build code is damaged. Copy the whole code and try again."}
	var bytes = from_base64_url(s.substr(build_prefix().length()))
	if bytes == null:
		return damaged
	var text: String = bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return damaged
	var p := text.split("|")
	if p[0] != str(int(info()["version"])):
		return {"ok": false, "error": "That build code is from another version of the game."}
	if p.size() != 5:
		return damaged
	var build = _build_from(p[4])
	if build == null:
		return {"ok": false, "error": "That build code uses gear or warriors this version of the game doesn’t have."}
	var entry := {"build": build, "name": null if p[3] == "" else _unesc(p[3]), "round": null if p[2] == "" else int(p[2])}
	return {"ok": true, "entry": entry, "sameRules": p[1] == rules_stamp()}


## The duel between two build codes (replay.js duelFight): the same fight
## from either side, whichever code comes first.
static func duel_fight(code_a, code_b) -> Dictionary:
	var codes := [_squeeze(code_a), _squeeze(code_b)]
	var decoded := [decode_build(codes[0]), decode_build(codes[1])]
	for d in decoded:
		if not d["ok"]:
			return d
	if codes[0] == codes[1]:
		return {"ok": false, "error": "Those are the same build. Paste your friend’s code as the second one."}
	var order := [0, 1] if codes[0] < codes[1] else [1, 0]
	var a: Dictionary = decoded[order[0]]["entry"]
	var b: Dictionary = decoded[order[1]]["entry"]
	var seed := "duel:%s" % base36(Rng.hash_seed("%s|%s" % [codes[order[0]], codes[order[1]]]))
	var name_of := func(e: Dictionary) -> String:
		return e["name"] if e["name"] != null else GameData.warrior(e["build"]["warriorId"])["name"]
	var round = null
	for e in [a, b]:
		if e["round"] != null:
			round = int(e["round"]) if round == null else maxi(round, int(e["round"]))
	var fight := {
		"a": a["build"],
		"b": b["build"],
		"seed": seed,
		"arena": Arena.arena_for(seed, 2),
		"names": {"a": name_of.call(a), "b": name_of.call(b)},
		"round": round,
	}
	return {"ok": true, "fight": fight, "sameRules": decoded[0]["sameRules"] and decoded[1]["sameRules"]}


## A debate side as debate codes write it (replay.js sideText).
static func _side_text(side: Dictionary) -> String:
	if side["from"] == "build":
		var name: String = _esc(str(side["name"])) if side.get("name") != null else ""
		return "build;%s;%s" % [name.replace(";", "%3B"), _build_text(side["build"])]
	return "%s;%s" % [side["from"], side["warrior"]]


## The side a code's part holds, or null if it doesn't fit this game's data.
static func _side_from(text: String) -> Variant:
	var i := text.find(";")
	if i < 0:
		return null
	var from := text.substr(0, i)
	if not DEBATE_SOURCES.has(from):
		return null
	var rest := text.substr(i + 1)
	if from != "build":
		if not GameData.warriors().has(rest):
			return null
		return {"from": from, "warrior": rest}
	var j := rest.find(";")
	if j < 0:
		return null
	var build = _build_from(rest.substr(j + 1))
	if build == null:
		return null
	var side := {"from": from, "build": build}
	var name := _unesc(rest.substr(0, j).replace("%3B", ";"))
	if name != "":
		side["name"] = name
	return side


## spec: {a, b, round, arena, n, seed}, as Matchup.debate_job takes it.
static func encode_debate(spec: Dictionary) -> String:
	var text := "|".join([
		str(int(info()["version"])),
		rules_stamp(),
		_num(spec["n"]),
		_num(spec["round"]),
		str(spec["arena"]) if spec.get("arena") != null else "",
		_esc(Rng.seed_string(spec["seed"])),
		_side_text(spec["a"]),
		_side_text(spec["b"]),
	])
	return DEBATE_PREFIX + to_base64_url(text.to_utf8_buffer())


static func decode_debate(code) -> Dictionary:
	var s := _squeeze(code)
	if not s.begins_with(DEBATE_PREFIX):
		return {"ok": false, "error": "That isn’t a debate code. They start with DEBATE-."}
	var damaged := {"ok": false, "error": "That debate code is damaged. Copy the whole code and try again."}
	var bytes = from_base64_url(s.substr(DEBATE_PREFIX.length()))
	if bytes == null:
		return damaged
	var text: String = bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return damaged
	var p := text.split("|")
	if p[0] != str(int(info()["version"])):
		return {"ok": false, "error": "That debate code is from another version of the game."}
	if p.size() != 8 or not _digits(p[2]) or not _digits(p[3]) or int(p[2]) < 1:
		return damaged
	var unknown := {"ok": false, "error": "That debate code uses gear or warriors this version of the game doesn’t have."}
	if p[4] != "" and not GameData.arenas().has(p[4]):
		return unknown
	var a = _side_from(p[6])
	var b = _side_from(p[7])
	if a == null or b == null:
		return unknown
	var debate := {"a": a, "b": b, "round": int(p[3]), "arena": null if p[4] == "" else p[4], "n": int(p[2]), "seed": _unesc(p[5])}
	return {"ok": true, "debate": debate, "sameRules": p[1] == rules_stamp()}


static func _digits(s: String) -> bool:
	if s == "":
		return false
	for ch in s:
		if ch < "0" or ch > "9":
			return false
	return true


## A non-negative whole number in base 36, as JS's toString(36).
static func base36(n: int) -> String:
	if n == 0:
		return "0"
	var digits := "0123456789abcdefghijklmnopqrstuvwxyz"
	var out := ""
	while n > 0:
		out = digits[n % 36] + out
		n /= 36
	return out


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
