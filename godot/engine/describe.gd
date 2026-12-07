class_name Describe
extends RefCounted
## Port of src/engine/describe.js: human-readable item stats.
## Gate: tests/golden/text.json (kind "item").


## pct(x): Math.round(x * 100) + "%"
static func pct(x: float) -> String:
	return "%d%%" % JsText.js_round(x * 100)


static func stars(q: int) -> String:
	return "★".repeat(q)


## JS signatureOf(item): a tier-2 or tier-3 item's signature effect (SIGNATURES), as
## {key, name, text}, or null.
static func signature_of(item: Dictionary) -> Variant:
	for sig in GameData.const_value("SIGNATURES"):
		if item.has(sig["key"]):
			var v = item[sig["key"]]
			var num := 1.0 if v is bool and v else (0.0 if v is bool else float(v))
			var text: String = sig["text"].replace("{pct}", pct(num)).replace("{n}", JsText.js_num(v))
			return {"key": sig["key"], "name": sig["name"], "text": text}
	return null


static func describe_item(item: Dictionary, q := 1) -> String:
	var base := _describe_stats(item, q)
	var sig = signature_of(item)
	return "%s | %s: %s" % [base, sig["name"], sig["text"]] if sig != null else base


static func _describe_stats(item: Dictionary, q: int) -> String:
	var k := q - 1
	var qb: Dictionary = GameData.const_value("QUALITY_BONUS")
	var n := JsText.js_num
	match item["kind"]:
		"weapon":
			var bands: Array = []
			for b in item["bands"]:
				var v: float = item["bands"][b]
				if v > 0:
					bands.append("%s %s" % [b, pct(v)])
			var atk: Array = []
			for a in item["attacks"]:
				atk.append("%s %d" % [a["type"], JsText.js_round(float(a["power"]) * (1 + float(qb["power"]) * k))])
			var extra: Array = []
			if item.get("ammo", 0):
				extra.append("%s shots" % n.call(item["ammo"]))
			if item.get("reload", 0):
				extra.append("reload %s" % n.call(item["reload"]))
			if item.get("misfire", 0):
				extra.append("misfire %s" % pct(item["misfire"]))
			if item.get("gapFinding", 0):
				extra.append("gap +%s" % pct(item["gapFinding"]))
			if item.get("penetration", 0):
				extra.append("pierce %s" % pct(item["penetration"]))
			if item.get("brittle", 0):
				extra.append("chips on metal −%s" % pct(item["brittle"]))
			if item.get("foulsShield", false):
				extra.append("fouls shields")
			if float(item.get("hooksShield", 0.0)) > 0.0:
				extra.append("hooks round shields %s" % pct(item["hooksShield"]))
			if float(item.get("entangles", 0.0)) > 0.0:
				extra.append("entangles %s" % pct(item["entangles"]))
			var lines: Array = [
				" · ".join(bands),
				" / ".join(atk),
				"acc %s · speed %s · stamina %s" % [pct(float(item["accuracy"]) + float(qb["accuracy"]) * k), n.call(item["speed"]), n.call(item["stamina"])],
				"%s kg · %s%s" % [n.call(item["weight"]), "two-handed" if item.get("hands") == 2 else "one-handed",
					(" · " + " · ".join(extra)) if not extra.is_empty() else ""],
			]
			# An alternate grip (Fighter.grip_weapon), on a line of its own.
			var g = item.get("grip")
			if g is Dictionary:
				var gb: Array = []
				for b in g["bands"]:
					if float(g["bands"][b]) > 0:
						gb.append("%s %s" % [b, pct(g["bands"][b])])
				var ga: Array = []
				for a in g["attacks"]:
					ga.append("%s %d" % [a["type"], JsText.js_round(float(a["power"]) * (1 + float(qb["power"]) * k))])
				lines.append("Up close, %s: %s · %s%s" % [g["name"], " · ".join(gb), " / ".join(ga),
					(" · gap +%s" % pct(g["gapFinding"])) if float(g.get("gapFinding", 0.0)) > 0 else ""])
			return " | ".join(lines)
		"armor":
			var m: Dictionary = GameData.materials()[item["material"]]
			var cov := minf(0.98, float(item["coverage"]) + float(qb["coverage"]) * k)
			return "%s: stops cut %s · thrust %s · blunt %s | covers %s | %s kg" % [
				m["name"], pct(m["cut"]), pct(m["thrust"]), pct(m["blunt"]), pct(cov), n.call(item["weight"])]
		"shield":
			return "+%s block when guarding (×1.5 vs missiles) · with a one-handed weapon in hand (a dagger will do) | %s kg" % [
				pct(float(item["block"]) + float(qb["block"]) * k), n.call(item["weight"])]
		"perk", "relic":
			return item["effect"]
	return ""
