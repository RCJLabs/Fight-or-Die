class_name TacticPresets
extends RefCounted
## Tactics presets: up to SLOTS saved tactics setups a warrior (range,
## target, tempo and Plan B), one tap to switch in the shop. Kept on the
## device with the build plans (Main.presets_for, plans.json).
##
## Applying one goes through Run.set_tactic and Run.set_switch, the logged
## actions the server already replays, changing only what differs.
##
## A preset: {"range", "target", "tempo", "switch"?: {"when", "then": {}}}.

const SLOTS := 3
const KEYS := ["range", "target", "tempo"]
## Short names, so three presets fit on one line on a phone.
const SHORT := {
	"range": {"hold": "Hold", "balanced": "Bal.", "press": "Press"},
	"target": {"any": "Any"},
	"tempo": {"patient": "Pat.", "balanced": "Bal.", "relentless": "Rel."},
}


## The run's tactics as a preset.
static func of(run: Dictionary) -> Dictionary:
	var t: Dictionary = run["tactics"]
	var p := {}
	for k in KEYS:
		p[k] = t.get(k)
	if t.get("switch") is Dictionary:
		p["switch"] = {"when": t["switch"]["when"], "then": t["switch"].get("then", {}).duplicate()}
	return p


static func same(a, b) -> bool:
	return a is Dictionary and b is Dictionary and JSON.stringify(a, "", true) == JSON.stringify(b, "", true)


## A saved preset as it should be, or null (an unknown tactic, an old file).
static func clean(p) -> Variant:
	if not (p is Dictionary):
		return null
	var options := GameData.tactic_options()
	var out := {}
	for k in KEYS:
		if not options[k].any(func(o): return o["id"] == p.get(k)):
			return null
		out[k] = p[k]
	var sw = p.get("switch")
	if sw is Dictionary:
		if not GameData.tactic_switches().any(func(c): return c["id"] == sw.get("when")):
			return null
		var then := {}
		if sw.get("then") is Dictionary:
			for k in sw["then"]:
				if KEYS.has(k) and options[k].any(func(o): return o["id"] == sw["then"][k]):
					then[k] = sw["then"][k]
		out["switch"] = {"when": sw["when"], "then": then}
	return out


## "Press·Legs·Rel.+B": on the preset's button (+B: with a Plan B).
static func label(p: Dictionary) -> String:
	var parts: Array = []
	for k in KEYS:
		parts.append(SHORT[k].get(p[k], Ui.tactic_name(k, p[k])))
	return "·".join(parts) + ("+B" if p.get("switch") is Dictionary else "")


## "Press in, Legs, Relentless, with a Plan B": in messages.
static func words(p: Dictionary) -> String:
	var parts: Array = []
	for k in KEYS:
		parts.append(Ui.tactic_name(k, p[k]))
	return ", ".join(parts) + (", with a Plan B" if p.get("switch") is Dictionary else "")


## Every choice in full, for its tooltip.
static func describe(p: Dictionary) -> String:
	var lines: Array = []
	for k in KEYS:
		lines.append("%s: %s" % [k.capitalize(), Ui.tactic_name(k, p[k])])
	var sw = p.get("switch")
	if sw is Dictionary:
		var when := str(sw["when"])
		for c in GameData.tactic_switches():
			if c["id"] == sw["when"]:
				when = c["name"]
		var then: Array = []
		for k in KEYS:
			if sw["then"].has(k):
				then.append("%s %s" % [k, Ui.tactic_name(k, sw["then"][k])])
		lines.append("Plan B: when %s, %s" % [when.to_lower(), ", ".join(then) if not then.is_empty() else "no change yet"])
	else:
		lines.append("No Plan B")
	return "\n".join(lines)


## Sets the run's tactics to the preset, by the logged actions, only where
## they differ. Returns the first refusal, or {ok}.
static func apply(run: Dictionary, p: Dictionary) -> Dictionary:
	for k in KEYS:
		if run["tactics"].get(k) != p[k]:
			var r := Run.set_tactic(run, k, p[k])
			if not r["ok"]:
				return r
	var want = p.get("switch")
	var have = run["tactics"].get("switch")
	if not (want is Dictionary):
		if have is Dictionary:
			return Run.set_switch(run, "when", null)
		return {"ok": true}
	if not (have is Dictionary) or have["when"] != want["when"]:
		var r := Run.set_switch(run, "when", want["when"])
		if not r["ok"]:
			return r
	for k in KEYS:
		var now = run["tactics"]["switch"]["then"].get(k)
		var to = want["then"].get(k)
		if now != to:
			var r := Run.set_switch(run, k, to)
			if not r["ok"]:
				return r
	return {"ok": true}
