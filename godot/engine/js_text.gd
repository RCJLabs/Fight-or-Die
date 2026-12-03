class_name JsText
extends RefCounted
## Number formatting that matches JS, for player-facing text
## (GODOT_PORT.md 6.3). Gate: tests/golden/text.json.


## Math.round: nearest integer, ties toward +infinity (roundi rounds ties
## away from zero, which differs for negative halves).
static func js_round(x: float) -> int:
	var r := floorf(x)
	return int(r) + (1 if x - r >= 0.5 else 0)


## String(x) as JS writes it for ordinary magnitudes: no trailing ".0" on
## whole numbers, and the fewest decimals that read back as the same double.
static func js_num(x) -> String:
	if x is int:
		return str(x)
	if x is bool or x == null:
		return str(x)
	var f: float = x
	if f == floorf(f) and absf(f) < 1e21:
		return str(int(f))
	for d in range(1, 18):
		var s := String.num(f, d)
		if s.to_float() == f:
			return s
	return String.num(f, 17)
