class_name Settings
extends RefCounted
## Accessibility settings, on this device (user://settings.json; not synced:
## a phone and a TV want different sizes).
##
##   colors  "standard", or "safe": a colorblind-safe palette (UiTheme.SAFE_*)
##           where win and loss are blue and orange, not green and red, and
##           the item tiers differ in brightness as well as hue.
##   size    the interface's scale: 1.0, 1.15 or 1.3 (Main._apply_scale).
##           Bigger can switch a small window to the phone layout.
##   motion  "full", or "reduced": no screen shake, hit-stop, slow motion
##           or push-in in fights (FightStage).
##   vibration  "on" or "off": buzzes on phones in fights (Haptics).
##   commentary "on" or "off": a line of play-by-play over the fight at its
##           big moments (Commentary).

const SIZES := [1.0, 1.15, 1.3]

static var colors := "standard"
static var size := 1.0
static var motion := "full"
static var vibration := "on"
static var commentary := "on"
static var path := "user://settings.json"


static func safe_colors() -> bool:
	return colors == "safe"


static func reduced_motion() -> bool:
	return motion == "reduced"


static func load_from(p := "") -> void:
	if p != "":
		path = p
	colors = "standard"
	size = 1.0
	motion = "full"
	vibration = "on"
	commentary = "on"
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return
	if d.get("colors") in ["standard", "safe"]:
		colors = d["colors"]
	if d.get("motion") in ["full", "reduced"]:
		motion = d["motion"]
	if d.get("vibration") in ["on", "off"]:
		vibration = d["vibration"]
	if d.get("commentary") in ["on", "off"]:
		commentary = d["commentary"]
	var s := float(d.get("size", 1.0))
	for v in SIZES:
		if absf(s - v) < 0.01:
			size = v


static func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"colors": colors, "size": size, "motion": motion, "vibration": vibration, "commentary": commentary}))
