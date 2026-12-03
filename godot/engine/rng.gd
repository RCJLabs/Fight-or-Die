class_name Rng
extends RefCounted
## Port of src/engine/rng.js: FNV-1a seed hash + mulberry32.
##
## JS does this math in 32 bits; GDScript ints are 64-bit signed. Every value
## is kept masked to [0, 2^32), and no two full 32-bit values are multiplied
## directly (see imul32). Gate: tests/golden/rng.json.
##
## Method names differ from JS where JS's name is a GDScript builtin:
##   range -> range_f, int -> int_range.

const MASK := 0xFFFFFFFF

var draws := 0 ## Total next() calls. fights.json records it per tick.
var _a: int


func _init(seed_value) -> void:
	_a = hash_seed(seed_string(seed_value))


## String(seed) as JS would write it. Seeds should always be ASCII strings
## (GODOT_PORT.md 6.1); a whole-number float, as JSON parsing produces, is
## written without ".0" so it hashes like the JS number would.
static func seed_string(seed_value) -> String:
	if seed_value is float and is_finite(seed_value) and seed_value == floorf(seed_value) and absf(seed_value) < 9.0e15:
		return str(int(seed_value))
	return str(seed_value)


## Low 32 bits of a*b, like Math.imul, for a and b in [0, 2^32).
## Split so no intermediate exceeds 2^49.
static func imul32(a: int, b: int) -> int:
	var lo := (a * (b & 0xFFFF)) & MASK
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & MASK


## FNV-1a over the string's characters. JS hashes UTF-16 code units, Godot
## code points: identical for anything inside the BMP. Keep seeds ASCII.
static func hash_seed(s: String) -> int:
	var h := 2166136261
	for i in s.length():
		h = (h ^ s.unicode_at(i)) & MASK
		h = imul32(h, 16777619)
	return h


func next_u32() -> int:
	draws += 1
	_a = (_a + 0x6D2B79F5) & MASK
	var t := imul32(_a ^ (_a >> 15), 1 | _a)
	t = ((t + imul32(t ^ (t >> 7), 61 | t)) & MASK) ^ t
	return (t ^ (t >> 14)) & MASK


## Float in [0, 1).
func next() -> float:
	return float(next_u32()) / 4294967296.0


## Float in [min, max). JS: range(min, max). Keep `min + next() * (max - min)`
## literal: precomputing (max - min) changes the double.
func range_f(min_v: float, max_v: float) -> float:
	return min_v + next() * (max_v - min_v)


## Integer in [min, max). JS: int(min, max).
func int_range(min_v: int, max_v: int) -> int:
	return min_v + floori(next() * (max_v - min_v))


func chance(p: float) -> bool:
	return next() < p


func pick(arr: Array):
	return arr[floori(next() * arr.size())]


## entries: [[value, weight], ...] in order.
func weighted(entries: Array):
	var total := 0.0
	for e in entries:
		total += e[1]
	var r := next() * total
	for e in entries:
		r -= e[1]
		if r < 0:
			return e[0]
	return entries[entries.size() - 1][0]
