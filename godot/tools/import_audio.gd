extends SceneTree
## Copies the game's music and sound effects out of the Ovani Sound packs
## (bought separately; see audio/README.md) into res://audio/, which git
## ignores: the license allows shipping the sounds inside the game, not
## sharing the raw files.
##
##   godot --headless --path godot -s res://tools/import_audio.gd -- --from "C:/Users/me/Downloads"
##   godot --headless --path godot --import
##
## --from is the folder holding the pack zips. Then export as usual: the
## sounds are packed into the build. Without them the game falls back to
## its synthesized effects and plays no music.
##
## Sound effects get a per-file gain so they play at an even loudness
## (audio/sfx/manifest.json); Sfx reads it. Ambience beds get one too
## (audio/ambience/manifest.json, read by Ambience).

const OUT := "res://audio"

const UI := "Fantasy UI Sound FX Pack Vol. 1.zip"
const MELEE := "Weaponry Melee Sound FX Pack Vol. 1.zip"
const RANGED := "Weaponry Ranged Sound FX Pack Vol. 1.zip"
const MEDIEVAL := "Medieval Fantasy Sound FX Pack.zip"
const STEPS := "Foley Footsteps Vol. 1.zip"
const FANTASY := "Fantasy Music Pack.zip"
const DARK := "Dark Fantasy Music Pack Vol. 1.zip"
const NATURE := "Environmental Ambience Sound FX Pack Vol. 3.zip"
const MEDIEVAL3 := "Medieval Fantasy Sound FX Pack Vol. 3.zip"

## Sfx name -> [pack, file-name prefix]. Every file in the pack whose name
## starts with the prefix becomes a variant, picked at random each play.
const SFX := {
	"click": [UI, "Clicks A 00"],
	"coin": [UI, "Inventory A 00"],
	"reroll": [UI, "Transition A 00"],
	"error": [UI, "Signal Negative C 00"],
	"ring": [UI, "Notification A 00"],
	"victory": [UI, "Signal Positive A 00"],
	"defeat": [UI, "Signal Negative A 00"],
	"draw": [UI, "Signal Update A 00"],
	"swing": [MEDIEVAL, "Blade Swoosh "],
	"swing_heavy": [MEDIEVAL, "Axe Swoosh "],
	"hit": [MELEE, "Strike Blade Small 00"],
	"hit_heavy": [MELEE, "Strike Blunt Large 00"],
	"clash": [MELEE, "Block Blade Large 00"],
	"block_wood": [MELEE, "Block Wooden Pierce 00"],
	"bow": [RANGED, "Long Bow Shot 00"],
	"crossbow": [RANGED, "Crossbow Shot 00"],
	"gun": [RANGED, "Musket Shot 00"],
	"throw": [RANGED, "Spears Throw 00"],
	"arrow_hit": [RANGED, "Arrows Impact 00"],
	"step": [STEPS, "Shoe Step Gravel Hard "],
	"fall": [STEPS, "Land Step Grass "],
}

## Music mood -> [pack, exact file name without .wav, layered?]. Several
## entries rotate (the fight music changes from fight to fight). A layered
## track also brings its calmer "Intensity 1" and "Intensity 2" versions,
## the same length, which Music crossfades between as a fight heats up.
const MUSIC := {
	"menu": [[DARK, "DarkFantasy The Oath Main"]],
	"draft": [[FANTASY, "Fantasy Suspense Main"]],
	"shop": [[FANTASY, "Fantasy Exploration Main"]],
	"fight": [[FANTASY, "Fantasy Fight 1 Main", true], [FANTASY, "Fantasy Fight 2 Main", true],
		[DARK, "DarkFantasy The Beast Main", true]],
	"win": [[FANTASY, "Fantasy Victory cut 30"]],
	"lose": [[FANTASY, "Fantasy Defeat cut 30"]],
}

## Battlefield ambience: stage setting (FightStage.scene_for) -> [pack,
## exact file name without .wav]. A bed under the fight; the packs have no
## crowd or distant battle, so it's weather and wildlife.
const AMBIENCE := {
	"dawn": [MEDIEVAL3, "High Mountain Wind Loop A"],
	"noon": [MEDIEVAL3, "High Mountain Wind Loop C"],
	"dusk": [MEDIEVAL3, "High Mountain Wind Loop A"],
	"snow": [NATURE, "Arctic 001"],
	"rain": [NATURE, "Rain From Open Window, Slight Thunder 001"],
	"mud": [MEDIEVAL3, "High Mountain Wind Loop B"],
	"forest": [NATURE, "Running Insects 001"],
	"night": [MEDIEVAL3, "Campfire Crickets Loop"],
	"heat": [NATURE, "Simoom 001"],
	# The packs have no river or sea: the open-field landscapes take wind.
	"ford": [MEDIEVAL3, "High Mountain Wind Loop B"],
	"steppe": [MEDIEVAL3, "High Mountain Wind Loop C"],
	"coast": [MEDIEVAL3, "High Mountain Wind Loop A"],
	"highland": [MEDIEVAL3, "High Mountain Wind Loop B"],
}

## Loudness the effects are evened out to: the loudest 50 ms, in dBFS.
const TARGET_DB := -16.0
## The ambience beds' average loudness, in dBFS (RMS over the whole file).
const AMBIENCE_DB := -26.0

var _zips := {}


func _initialize() -> void:
	var from := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--from" and i + 1 < args.size():
			from = args[i + 1]
		elif args[i].begins_with("--from="):
			from = args[i].trim_prefix("--from=")
	if from == "":
		printerr("Pass --from <folder with the Ovani pack zips>.")
		quit(1)
		return
	var ok := _run(from)
	for z in _zips.values():
		z.close()
	quit(0 if ok else 1)


func _zip(from: String, pack: String) -> ZIPReader:
	if _zips.has(pack):
		return _zips[pack]
	var z := ZIPReader.new()
	if z.open(from.path_join(pack)) != OK:
		printerr("Missing pack: ", from.path_join(pack))
		return null
	_zips[pack] = z
	return z


## Real audio files in a pack (not macOS metadata), with their base names.
func _wavs(z: ZIPReader) -> Dictionary:
	var out := {}
	for f in z.get_files():
		if f.contains("__MACOSX") or not f.to_lower().ends_with(".wav"):
			continue
		out[f.get_file().get_basename()] = f
	return out


func _run(from: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "/sfx"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "/music"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "/ambience"))
	var ok := true

	var manifest := {}
	for name in SFX:
		var pack: String = SFX[name][0]
		var prefix: String = SFX[name][1]
		var z := _zip(from, pack)
		if z == null:
			ok = false
			continue
		var all := _wavs(z)
		var picked: Array = all.keys().filter(func(k): return k.begins_with(prefix))
		picked.sort()
		if picked.is_empty():
			printerr("No files in %s starting with '%s'" % [pack, prefix])
			ok = false
			continue
		manifest[name] = []
		for i in picked.size():
			var bytes := z.read_file(all[picked[i]])
			var file := "%s_%d.wav" % [name, i + 1]
			_write(OUT + "/sfx/" + file, bytes)
			_write_import(OUT + "/sfx/" + file, false)
			var gain := clampf(TARGET_DB - _loudest_db(bytes), -24.0, 12.0)
			manifest[name].append({"file": file, "gain_db": snappedf(gain, 0.1)})
		print("sfx %-12s %d variants" % [name, picked.size()])
	_write(OUT + "/sfx/manifest.json", JSON.stringify(manifest, "\t").to_utf8_buffer())

	var music := {}
	for mood in MUSIC:
		music[mood] = []
		for entry in MUSIC[mood]:
			var z := _zip(from, entry[0])
			if z == null:
				ok = false
				continue
			var all := _wavs(z)
			if not all.has(entry[1]):
				printerr("No '%s' in %s" % [entry[1], entry[0]])
				ok = false
				continue
			var file := _music_file(z, all, entry[1])
			var track := {"file": file, "loop": mood not in ["win", "lose"]}
			if entry.size() > 2 and entry[2]:
				# Calmest first; the main version is the most intense.
				var base: String = entry[1].trim_suffix(" Main")
				var layers: Array = []
				for v in ["Intensity 1", "Intensity 2"]:
					var name := "%s %s" % [base, v]
					if not all.has(name):
						printerr("No '%s' in %s" % [name, entry[0]])
						ok = false
						continue
					layers.append(_music_file(z, all, name))
				if layers.size() == 2:
					track["layers"] = layers
			music[mood].append(track)
			print("music %-6s %s%s" % [mood, file, " + 2 layers" if track.has("layers") else ""])
	_write(OUT + "/music/manifest.json", JSON.stringify(music, "\t").to_utf8_buffer())

	var beds := {}
	var gains := {}  ## file -> gain, so a bed used twice is copied once
	for scene in AMBIENCE:
		var pack: String = AMBIENCE[scene][0]
		var name: String = AMBIENCE[scene][1]
		var z := _zip(from, pack)
		if z == null:
			ok = false
			continue
		var all := _wavs(z)
		if not all.has(name):
			printerr("No '%s' in %s" % [name, pack])
			ok = false
			continue
		var file: String = name.to_lower().replace(",", "").replace(" ", "_") + ".wav"
		if not gains.has(file):
			var bytes := z.read_file(all[name])
			_write(OUT + "/ambience/" + file, bytes)
			# Stereo, 32 kHz, not trimmed: the same settings as music.
			_write_import(OUT + "/ambience/" + file, true)
			gains[file] = snappedf(clampf(AMBIENCE_DB - _mean_db(bytes), -24.0, 18.0), 0.1)
		beds[scene] = {"file": file, "gain_db": gains[file]}
		print("ambience %-6s %s (%+.1f dB)" % [scene, file, gains[file]])
	_write(OUT + "/ambience/manifest.json", JSON.stringify(beds, "\t").to_utf8_buffer())
	print("Done. Now run: godot --headless --path godot --import")
	return ok


## Copies one music file out of a pack; returns its file name.
func _music_file(z: ZIPReader, all: Dictionary, name: String) -> String:
	var file: String = name.to_lower().replace(" ", "_").replace("'", "") + ".wav"
	_write(OUT + "/music/" + file, z.read_file(all[name]))
	_write_import(OUT + "/music/" + file, true)
	return file


func _write(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## Import settings: QOA compression keeps the build small. Effects are mono
## and trimmed; music stays stereo at 32 kHz and loops where it should.
func _write_import(path: String, is_music: bool) -> void:
	var p := {
		"force/8_bit": false,
		"force/mono": not is_music,
		"force/max_rate": true,
		"force/max_rate_hz": 32000 if is_music else 44100,
		"edit/trim": not is_music,
		"edit/normalize": false,
		"edit/loop_mode": 0,
		"edit/loop_begin": 0,
		"edit/loop_end": -1,
		"compress/mode": 2,
	}
	var lines := ["[remap]", "", "importer=\"wav\"", "type=\"AudioStreamWAV\"", "", "[params]", ""]
	for k in p:
		lines.append("%s=%s" % [k, var_to_str(p[k])])
	_write(path + ".import", ("\n".join(lines) + "\n").to_utf8_buffer())


## The average loudness of a PCM WAV, in dBFS (RMS, channels mixed): one
## frame in 16 is plenty for a bed of wind or rain.
func _mean_db(b: PackedByteArray) -> float:
	var f := _pcm(b)
	if f.is_empty():
		return AMBIENCE_DB
	var acc := 0.0
	var n := 0
	var i := 0
	while i < f["frames"]:
		var v := _frame(b, f, i)
		acc += v * v
		n += 1
		i += 16
	return linear_to_db(sqrt(acc / n)) if acc > 0.0 else AMBIENCE_DB


## Where a PCM WAV's samples are: {channels, bits, rate, at, frames}, or {}
## if it isn't 16, 24 or 32 bit.
func _pcm(b: PackedByteArray) -> Dictionary:
	var pos := 12
	var channels := 1
	var bits := 16
	var rate := 44100
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var size := b.decode_u32(pos + 4)
		if id == "fmt ":
			channels = b.decode_u16(pos + 10)
			rate = b.decode_u32(pos + 12)
			bits = b.decode_u16(pos + 22)
		elif id == "data":
			if bits not in [16, 24, 32]:
				return {}
			var at := pos + 8
			var frames := mini(size, b.size() - at) / (bits / 8 * channels)
			return {"channels": channels, "bits": bits, "rate": rate, "at": at, "frames": frames}
		pos += 8 + size + (size & 1)
	return {}


## Frame i of a PCM WAV (_pcm), its channels mixed, -1 to 1.
func _frame(b: PackedByteArray, f: Dictionary, i: int) -> float:
	var step: int = f["bits"] / 8
	var ch: int = f["channels"]
	var v := 0.0
	for c in ch:
		var at: int = f["at"] + (i * ch + c) * step
		match f["bits"]:
			16:
				v += b.decode_s16(at) / 32768.0
			24:
				var x := b[at] | (b[at + 1] << 8) | (b[at + 2] << 16)
				if x & 0x800000:
					x -= 0x1000000
				v += x / 8388608.0
			32:
				v += b.decode_float(at)
	return v / ch


## The loudest 50 ms of a PCM WAV, in dBFS (RMS, channels mixed).
func _loudest_db(b: PackedByteArray) -> float:
	var pos := 12
	var channels := 1
	var bits := 16
	var rate := 44100
	var data_at := -1
	var data_len := 0
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var size := b.decode_u32(pos + 4)
		if id == "fmt ":
			channels = b.decode_u16(pos + 10)
			rate = b.decode_u32(pos + 12)
			bits = b.decode_u16(pos + 22)
		elif id == "data":
			data_at = pos + 8
			data_len = mini(size, b.size() - data_at)
			break
		pos += 8 + size + (size & 1)
	if data_at < 0 or bits not in [16, 24, 32]:
		return TARGET_DB
	var step := bits / 8
	var frames := data_len / (step * channels)
	var win := maxi(1, rate / 20)
	var best := 0.0
	var acc := 0.0
	var n := 0
	for i in frames:
		var v := 0.0
		for c in channels:
			var at := data_at + (i * channels + c) * step
			match bits:
				16:
					v += b.decode_s16(at) / 32768.0
				24:
					var x := b[at] | (b[at + 1] << 8) | (b[at + 2] << 16)
					if x & 0x800000:
						x -= 0x1000000
					v += x / 8388608.0
				32:
					v += b.decode_float(at)
		v /= channels
		acc += v * v
		n += 1
		if n == win:
			best = maxf(best, acc / n)
			acc = 0.0
			n = 0
	if n > 0:
		best = maxf(best, acc / n)
	return linear_to_db(sqrt(best)) if best > 0.0 else TARGET_DB
