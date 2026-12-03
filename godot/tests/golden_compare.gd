class_name GoldenCompare
extends RefCounted
## Compares port output against a golden fixture value (GODOT_PORT.md 7).
##
## - Strings, booleans and null: exact.
## - Numbers: by value, not type (the JSON parser makes every number a float).
##   An int on the port side is compared exactly. A float on the port side is
##   compared with abs(a - b) <= 1e-9 * max(1, abs(b)), because fixture floats
##   are rounded to 15 significant digits.
## - Dictionaries: same key set, then per key. Arrays: same size, in order.
##
## compare() returns "" on a match, otherwise "path: expected X, got Y" for
## the first mismatch.

const REL_TOL := 1e-9


static func compare(expected: Variant, actual: Variant, path: String) -> String:
	var te := typeof(expected)
	var ta := typeof(actual)

	if _is_number(te) and _is_number(ta):
		if ta == TYPE_INT:
			# Port-side ints (counts, u32 values, indices) must match exactly.
			if te == TYPE_FLOAT and float(expected) != floorf(float(expected)):
				return _diff(path, expected, actual)
			if int(expected) != int(actual):
				return _diff(path, expected, actual)
			return ""
		var e := float(expected)
		var a := float(actual)
		if is_nan(e) or is_nan(a) or absf(a - e) > REL_TOL * maxf(1.0, absf(e)):
			return _diff(path, expected, actual)
		return ""

	if te == TYPE_STRING_NAME:
		expected = String(expected)
		te = TYPE_STRING
	if ta == TYPE_STRING_NAME:
		actual = String(actual)
		ta = TYPE_STRING

	if te != ta:
		return _diff(path, expected, actual)

	match te:
		TYPE_NIL:
			return ""
		TYPE_BOOL, TYPE_STRING:
			return "" if expected == actual else _diff(path, expected, actual)
		TYPE_DICTIONARY:
			return _compare_dict(expected, actual, path)
		TYPE_ARRAY:
			return _compare_array(expected, actual, path)
		_:
			if _is_packed_array(te):
				return _compare_array(Array(expected), Array(actual), path)
			return "%s: unsupported type %s" % [path, type_string(te)]


static func _compare_dict(expected: Dictionary, actual: Dictionary, path: String) -> String:
	for k in expected:
		if not actual.has(k):
			return "%s: missing key %s" % [path, JSON.stringify(k)]
	for k in actual:
		if not expected.has(k):
			return "%s: unexpected key %s" % [path, JSON.stringify(k)]
	for k in expected:
		var r := compare(expected[k], actual[k], _key_path(path, k))
		if r != "":
			return r
	return ""


## Elements first, then length, so a sequence that diverges and then ends
## early is reported where it diverged.
static func _compare_array(expected: Array, actual: Array, path: String) -> String:
	for i in mini(expected.size(), actual.size()):
		var r := compare(expected[i], actual[i], "%s[%d]" % [path, i])
		if r != "":
			return r
	if expected.size() != actual.size():
		return "%s: expected %d elements, got %d" % [path, expected.size(), actual.size()]
	return ""


static func _key_path(path: String, k: Variant) -> String:
	var ks := str(k)
	if ks.is_valid_identifier():
		return ks if path == "" else "%s.%s" % [path, ks]
	return "%s[%s]" % [path, JSON.stringify(ks)]


static func _is_number(t: int) -> bool:
	return t == TYPE_INT or t == TYPE_FLOAT


static func _is_packed_array(t: int) -> bool:
	return t >= TYPE_PACKED_BYTE_ARRAY and t <= TYPE_PACKED_VECTOR4_ARRAY


static func _diff(path: String, expected: Variant, actual: Variant) -> String:
	return "%s: expected %s, got %s" % [path, fmt(expected), fmt(actual)]


## Value as text for mismatch reports. Floats print at full precision so
## last-bit differences are visible.
static func fmt(v: Variant) -> String:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) < 1e15:
				return str(int(f))
			return JSON.stringify(f, "", false, true)
		TYPE_STRING, TYPE_STRING_NAME:
			return JSON.stringify(String(v))
		TYPE_NIL:
			return "null"
		TYPE_DICTIONARY, TYPE_ARRAY:
			var s := JSON.stringify(v, "", false, true)
			return s if s.length() <= 120 else s.substr(0, 117) + "..."
		_:
			return str(v)
