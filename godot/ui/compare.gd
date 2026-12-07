class_name Compare
extends RefCounted
## An offer against what you hold in its slot, stat by stat: the numbers
## Describe shows (quality included), each with which way is better. For
## the shop's item card: a table instead of the plain stats when buying
## would replace or upgrade something.

## Rows for two items of the same kind: [{label, old, new, diff}], diff
## 1 when the offer is better, -1 worse, 0 the same or neither. old and new
## are display strings ("—" when an item hasn't it).
static func rows(old: Dictionary, old_q: int, new: Dictionary, new_q: int) -> Array:
	var out: Array = []
	if old["kind"] != new["kind"]:
		return out
	var qb: Dictionary = GameData.const_value("QUALITY_BONUS")
	match new["kind"]:
		"weapon":
			# Effectiveness at each range band, as Describe lists them.
			var bands: Array = []
			for it in [new, old]:
				for k in it["bands"]:
					if not bands.has(k):
						bands.append(k)
			for k in bands:
				var x := float(old["bands"].get(k, 0.0))
				var y := float(new["bands"].get(k, 0.0))
				if x > 0 or y > 0:
					out.append(_row(_band_label(str(k)), x, y, 1, "pct"))
			var types: Array = []
			for it in [old, new]:
				for a in it["attacks"]:
					if not types.has(a["type"]):
						types.append(a["type"])
			for t in types:
				out.append(_row(str(t).capitalize(), _power(old, old_q, t, qb), _power(new, new_q, t, qb), 1, "int"))
			out.append(_row("Accuracy", float(old["accuracy"]) + float(qb["accuracy"]) * (old_q - 1),
				float(new["accuracy"]) + float(qb["accuracy"]) * (new_q - 1), 1, "pct"))
			out.append(_row("Speed", float(old["speed"]), float(new["speed"]), 1, "int"))
			out.append(_row("Stamina a blow", float(old["stamina"]), float(new["stamina"]), -1, "int"))
			if float(old.get("ammo", 0)) > 0 or float(new.get("ammo", 0)) > 0:
				out.append(_row("Shots", float(old.get("ammo", 0)), float(new.get("ammo", 0)), 1, "int"))
			out.append({"label": "Hands", "old": _hands(old), "new": _hands(new), "diff": 0})
		"armor":
			var mo: Dictionary = GameData.materials()[old["material"]]
			var mn: Dictionary = GameData.materials()[new["material"]]
			for t in ["cut", "thrust", "blunt"]:
				out.append(_row("Stops " + t, float(mo[t]), float(mn[t]), 1, "pct"))
			out.append(_row("Covers", minf(0.98, float(old["coverage"]) + float(qb["coverage"]) * (old_q - 1)),
				minf(0.98, float(new["coverage"]) + float(qb["coverage"]) * (new_q - 1)), 1, "pct"))
		"shield":
			out.append(_row("Block", float(old["block"]) + float(qb["block"]) * (old_q - 1),
				float(new["block"]) + float(qb["block"]) * (new_q - 1), 1, "pct"))
		_:
			return out
	out.append(_row("Weight", float(old["weight"]), float(new["weight"]), -1, "kg"))
	return out


## The power of an attack type, quality included; 0 for none.
static func _power(it: Dictionary, q: int, t: String, qb: Dictionary) -> float:
	for a in it["attacks"]:
		if a["type"] == t:
			return float(JsText.js_round(float(a["power"]) * (1 + float(qb["power"]) * (q - 1))))
	return 0.0


## "At sword range": the game's own name for a band.
static func _band_label(band: String) -> String:
	var keys: Array = GameData.const_value("BANDS")
	var labels: Array = GameData.const_value("BAND_LABELS")
	var i := keys.find(band)
	if i < 0 or i >= labels.size():
		return band.capitalize()
	var l := str(labels[i])
	return ("In " + l) if l.begins_with("the ") else ("At " + l)


static func _hands(it: Dictionary) -> String:
	return "two" if it.get("hands") == 2 else "one"


## better: 1 if higher is better, -1 if lower is.
static func _row(label: String, x: float, y: float, better: int, fmt: String) -> Dictionary:
	var diff := 0
	if absf(y - x) > 0.0005:
		diff = better if y > x else -better
	return {"label": label, "old": _fmt(x, fmt), "new": _fmt(y, fmt), "diff": diff}


static func _fmt(v: float, fmt: String) -> String:
	match fmt:
		"pct":
			return "—" if v <= 0.0 else Describe.pct(v)
		"kg":
			return "%s kg" % JsText.js_num(v)
	return "—" if v <= 0.0 else str(roundi(v))


## The rows as tooltip text: "Against your Gladius ★★:" then a line each,
## "Thrust  22 → 25 ▲". Only the rows that differ, unless none do.
static func text(old: Dictionary, old_q: int, new: Dictionary, new_q: int) -> String:
	var rs := rows(old, old_q, new, new_q)
	if rs.is_empty():
		return ""
	var diff := rs.filter(func(r): return r["diff"] != 0 or r["old"] != r["new"])
	var lines: Array = ["Against your %s%s:" % [old["name"], (" " + Describe.stars(old_q)) if old_q > 1 else ""]]
	for r in (diff if not diff.is_empty() else rs):
		lines.append("%s  %s → %s%s" % [r["label"], r["old"], r["new"], ["  ▼", "", "  ▲"][int(r["diff"]) + 1]])
	if diff.is_empty():
		lines.append("(the same in every stat)")
	return "\n".join(lines)


## The table: a header, then a row a stat, the offer's number green where
## it's better and red where it's worse.
static func table(parent: Node, old: Dictionary, old_q: int, new: Dictionary, new_q: int, font := 13) -> Control:
	var rs := rows(old, old_q, new, new_q)
	if rs.is_empty():
		return null
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	parent.add_child(grid)
	var head := ["", "Yours" + ((" " + Describe.stars(old_q)) if old_q > 1 else ""), "This" + ((" " + Describe.stars(new_q)) if new_q > 1 else ""), ""]
	for h in head:
		var l := Ui.label(grid, h, "Tag", false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if h != head[0] else HORIZONTAL_ALIGNMENT_LEFT
	for r in rs:
		var name := Ui.label(grid, r["label"], "SmallMuted", false)
		name.add_theme_font_size_override("font_size", font)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a := Ui.label(grid, r["old"], "Small", false)
		a.add_theme_font_size_override("font_size", font)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var b := Ui.label(grid, r["new"], "Small", false)
		b.add_theme_font_size_override("font_size", font)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var mark := Ui.label(grid, ["▼", "", "▲"][int(r["diff"]) + 1], "Small", false)
		mark.add_theme_font_size_override("font_size", font - 2)
		mark.custom_minimum_size.x = 12
		if r["diff"] != 0:
			var col := Ui.c("win" if r["diff"] > 0 else "loss")
			b.add_theme_color_override("font_color", col)
			mark.add_theme_color_override("font_color", col)
	return grid
