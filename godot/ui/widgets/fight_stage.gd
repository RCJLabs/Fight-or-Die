class_name FightStage
extends Control
## The animated fight stage. Two fighters drawn in code (no image assets) on
## an open field, dressed from their builds and played from the recorded
## fight: tick snapshots for stance, range and death, the events in between
## for swings, shots, blocks, blood and wounds.
##
## Presentation only. It reads the recorded result and never calls the
## engine, so nothing here can change a fight. Its own random numbers (blood
## spray, sparks) come from a generator seeded from the fight seed, so a
## replay looks the same.
##
## Layout units: everything is drawn in "design units" for a stage BASE_H
## tall and scaled by size.y / BASE_H. Local body coordinates face right
## (+x toward the rival), y down, feet at the origin.

const BASE_H := 300.0
const GROUND := 0.86
## Half the distance between the fighters (design units) per band. Band 0
## (long range) is worked out from the width so they start near the edges.
const BAND_HALF := [0.0, 100.0, 62.0, 26.0]
const MAX_LUNGE := 110.0
const OUTLINE := Color("#1b1512")
const BLOOD := Color("#9e1c14")
const BLOOD_DARK := Color("#5e0f0a")
const STEEL := Color("#b9c2cb")
const IRON := Color("#4a4d55")
const BRONZE := Color("#b5853a")
const WOOD := Color("#7a5232")
const GOLD := Color("#e3b341")
## Horses (src/data/mounts.js): how far a rider sits above the ground, and
## each horse's coat, mane and markings.
const HORSE_SEAT := 18.0
const HORSES := {
	"destrier": {"coat": Color("#3b2a20"), "mane": Color("#16100c"), "barded": true},
	"arab-horse": {"coat": Color("#d6d1c6"), "mane": Color("#8a8479")},
	"jennet": {"coat": Color("#8a4a26"), "mane": Color("#4e2612")},
	"steppe-pony": {"coat": Color("#a8875a"), "mane": Color("#33251a"), "stripe": true},
	"mustang": {"coat": Color("#efe6d8"), "mane": Color("#3a2416"), "patches": Color("#6b3e22")},
	"kiso-horse": {"coat": Color("#6e4528"), "mane": Color("#1e140e")},
}

const SKIN := {
	"samurai": Color("#e2b68c"), "knight": Color("#eac39f"), "viking": Color("#f0cbab"),
	"roman": Color("#d6a47a"), "spartan": Color("#c8915f"), "aztec": Color("#a96b40"),
	"mongol": Color("#d9a878"), "zulu": Color("#5a3a24"), "celt": Color("#f0c8a8"), "janissary": Color("#d6a47a"),
	"rajput": Color("#b07a4a"), "ming": Color("#e0b48a"), "egyptian": Color("#a8703f"), "persian": Color("#c8936a"),
	"mamluk": Color("#c8935f"), "landsknecht": Color("#f0c8a8"), "gladiator": Color("#d6a47a"), "hussite": Color("#eac39f"),
	"maori": Color("#a8714a"), "comanche": Color("#a86a42"), "inca": Color("#a8703f"), "apache": Color("#a06a44"),
	"varangian": Color("#f0cbab"), "shaolin": Color("#e0b48a"), "conquistador": Color("#e8bd96"), "moro": Color("#a8714a"),
	"ethiopian": Color("#7a4c30"), "joseon": Color("#e0b48a"), "agojie": Color("#6a4028"), "akali": Color("#b07a4a"),
	"tlingit": Color("#a8714a"), "hawaiian": Color("#9a6440"), "highlander": Color("#f0c8a8"), "haudenosaunee": Color("#a06a44"),
}
## Fought bare-chested: no torso armor shows skin, with a kilt in their color.
const BARE_CHEST := ["zulu", "gladiator", "egyptian", "maori", "comanche", "hawaiian", "haudenosaunee"]
const HAIR := {
	"samurai": Color("#16120f"), "knight": Color("#5b3a22"), "viking": Color("#d9b46a"),
	"roman": Color("#2c1d14"), "spartan": Color("#20150f"), "aztec": Color("#0f0c0a"),
	"mongol": Color("#16120f"), "zulu": Color("#141010"), "celt": Color("#b0602a"), "janissary": Color("#2a1d14"),
	"rajput": Color("#141010"), "ming": Color("#141010"), "egyptian": Color("#0f0c0a"), "persian": Color("#1a1410"),
	"mamluk": Color("#1a1410"), "landsknecht": Color("#8a5a2a"), "gladiator": Color("#2c1d14"), "hussite": Color("#6a4a2a"),
	"maori": Color("#141010"), "comanche": Color("#0f0c0a"), "inca": Color("#141010"), "apache": Color("#0f0c0a"),
	"varangian": Color("#b88a4a"), "shaolin": Color("#141010"), "conquistador": Color("#2a1d14"), "moro": Color("#141010"),
	"ethiopian": Color("#141010"), "joseon": Color("#141010"), "agojie": Color("#141010"), "akali": Color("#141010"),
	"tlingit": Color("#141010"), "hawaiian": Color("#141010"), "highlander": Color("#8a4a2a"), "haudenosaunee": Color("#0f0c0a"),
}
## Leg covering when no leg armor: [color, bare legs?]
const LEGWEAR := {
	"samurai": ["#2b2f45", false], "knight": ["#3a3030", false], "viking": ["#5a4a36", false],
	"roman": ["", true], "spartan": ["", true], "aztec": ["", true],
	"mongol": ["#4a3a2a", false], "zulu": ["", true], "celt": ["#6a5a3a", false], "janissary": ["#3a3a6a", false],
	"rajput": ["#e8e0cc", false], "ming": ["#3a3a3a", false], "egyptian": ["", true], "persian": ["#8a5a2a", false],
	"mamluk": ["#3a5a8a", false], "landsknecht": ["#e3b341", false], "gladiator": ["", true], "hussite": ["#5a4a3a", false],
	"maori": ["", true], "comanche": ["#b08a5a", false], "inca": ["", true], "apache": ["#c8a878", false],
	"varangian": ["#4a3a4a", false], "shaolin": ["#c89a50", false], "conquistador": ["#3a2a2a", false], "moro": ["#c8a020", false],
	"ethiopian": ["#ece6d6", false], "joseon": ["#d8d0bc", false], "agojie": ["", true], "akali": ["#2a2a6a", false],
	"tlingit": ["#8a6a48", false], "hawaiian": ["", true], "highlander": ["", true], "haudenosaunee": ["#2a3a6a", false],
}
## Drawing family for every weapon.
const KIND := {
	"yumi": "bow", "viking-bow": "bow", "tlahuitolli": "bow", "crossbow": "crossbow", "tanegashima": "gun",
	"viking-javelins": "javelin", "pilum": "javelin", "akontia": "javelin", "atlatl": "javelin",
	"yari": "spear", "spear": "spear", "viking-spear": "spear", "hasta": "spear", "dory": "spear", "tepoztopilli": "spear",
	"naginata": "glaive", "poleaxe": "poleaxe", "dane-axe": "longaxe",
	"katana": "sword", "nodachi": "sword", "arming-sword": "sword", "longsword": "sword", "estoc": "sword",
	"viking-sword": "sword", "ulfberht": "sword", "gladius": "sword", "spatha": "sword", "xiphos": "sword", "kopis": "sword",
	"bearded-axe": "axe", "kanabo": "club", "mace": "mace", "quauhololli": "club",
	"macuahuitl": "macuahuitl", "great-macuahuitl": "macuahuitl",
	"tanto": "dagger", "yoroi-doshi": "dagger", "bollock-dagger": "dagger", "rondel-dagger": "dagger",
	"seax": "dagger", "pugio": "dagger", "encheiridion": "dagger", "tecpatl": "dagger",
	"mongol-bow": "bow", "mongol-heavy-bow": "bow", "turkish-bow": "bow", "tufek": "gun", "zulu-musket": "gun",
	"isijula": "javelin", "gaesum": "javelin", "celt-sling": "sling",
	"mongol-lance": "spear", "celt-spear": "spear",
	"mongol-saber": "sword", "la-tene-sword": "sword", "champion-sword": "sword", "yatagan": "sword", "kilij": "sword",
	"mongol-mace": "mace", "bozdogan": "mace", "iwisa": "club", "isizenze": "axe", "iklwa": "iklwa",
	"mongol-knife": "dagger", "celt-dagger": "dagger", "bicak": "dagger",
	"kaman": "bow", "ming-bow": "bow", "egypt-self-bow": "bow", "egypt-composite-bow": "bow", "persian-bow": "bow",
	"toradar": "gun", "niaochong": "gun", "ming-crossbow": "crossbow", "persian-sling": "sling",
	"bhala": "spear", "qiang": "spear", "langxian": "spear", "egypt-spear": "spear", "persian-spear": "spear",
	"khanda": "sword", "talwar": "sword", "pata": "sword", "dao": "sword", "jian": "sword", "changdao": "sword",
	"akinakes": "sword", "kopis-persian": "sword", "khopesh": "khopesh", "royal-khopesh": "khopesh",
	"egypt-axe": "axe", "sagaris": "axe",
	"katar": "dagger", "bagh-nakh": "dagger", "bishou": "dagger", "egypt-dagger": "dagger", "meteoric-dagger": "dagger",
	"mamluk-bow": "bow", "mamluk-lance": "spear", "mamluk-sword": "sword", "dabbus": "mace", "tabarzin": "axe", "khanjar": "dagger",
	"arquebus": "gun", "pike": "spear", "ls-halberd": "poleaxe", "katzbalger": "sword", "zweihander": "sword", "ls-dagger": "dagger",
	"rete": "net", "fuscina": "spear", "glad-gladius": "sword", "sica": "sword", "glad-pugio": "dagger",
	"hussite-crossbow": "crossbow", "pistala": "gun", "hakovnice": "gun", "war-flail": "flail", "sudlice": "glaive",
	"tesak": "sword", "war-hammer": "mace", "hussite-dagger": "dagger",
	"kotaha": "javelin", "maori-musket": "gun", "taiaha": "staff", "tewhatewha": "staff",
	"patu": "patu", "wahaika": "patu", "mere-pounamu": "patu",
	"comanche-bow": "bow", "comanche-rifle": "gun", "comanche-lance": "spear", "comanche-club": "club",
	"comanche-tomahawk": "axe", "comanche-knife": "dagger",
	"waraka": "sling", "liwi": "bolas", "chuki": "spear", "champi": "mace", "macana": "club", "inca-axe": "axe",
	"apache-bow": "bow", "apache-rifle": "gun", "apache-lance": "spear", "apache-club": "club",
	"captured-saber": "sword", "apache-knife": "dagger",
	"varangian-bow": "bow", "varangian-spear": "spear", "varangian-axe": "longaxe", "spathion": "sword", "paramerion": "sword",
	"siderorabdion": "mace", "varangian-seax": "dagger",
	"monk-crossbow": "crossbow", "shaolin-staff": "staff", "iron-staff": "staff", "monk-spear": "spear", "monk-spade": "staff",
	"monk-dao": "sword", "short-staff": "club", "shaolin-quan": "dagger",
	"ballesta": "crossbow", "conq-arquebus": "gun", "conq-pike": "spear", "conq-halberd": "poleaxe", "conq-sword": "sword",
	"toledo-blade": "sword", "conq-dagger": "dagger",
	"moro-javelins": "javelin", "moro-musket": "gun", "moro-spear": "spear", "kris": "sword", "barong": "sword", "kampilan": "sword",
	"gunong": "dagger",
	"eth-javelins": "javelin", "eth-musket": "gun", "tor": "spear", "shotel": "sword", "gorade": "sword", "eth-knife": "dagger",
	"gakgung": "bow", "pyeonjeon": "bow", "jochong": "gun", "dangpa": "spear", "pyeongon": "flail", "hwando": "sword", "ssangsudo": "sword",
	"agojie-bow": "bow", "agojie-musket": "gun", "agojie-rifle": "gun", "agojie-cutlass": "sword", "agojie-club": "club",
	"agojie-razor": "sword", "agojie-knife": "dagger",
	"chakram": "chakram", "akali-matchlock": "gun", "barchha": "spear", "tulwar": "sword", "akali-khanda": "sword", "gurj": "mace",
	"akali-katar": "dagger",
	"tlingit-bow": "bow", "tlingit-spear": "spear", "tlingit-club": "club", "whalebone-club": "patu", "double-dagger": "dagger",
	"maa": "sling", "pikoi": "bolas", "ihe": "spear", "pololu": "spear", "leiomano": "patu", "pahoa": "dagger", "shark-knife": "dagger",
	"highland-pistol": "gun", "highland-musket": "gun", "lochaber-axe": "glaive", "broadsword": "sword", "claymore": "sword", "dirk": "dagger",
	"hau-bow": "bow", "hau-musket": "gun", "ball-club": "club", "hau-hatchet": "axe", "gunstock-club": "club", "hau-knife": "dagger",
}
## Blade or head length past the hand, design units.
const LENGTH := {
	"katana": 48, "nodachi": 60, "arming-sword": 44, "longsword": 54, "estoc": 56, "viking-sword": 44,
	"ulfberht": 46, "gladius": 32, "spatha": 46, "xiphos": 32, "kopis": 36, "bearded-axe": 36, "kanabo": 46,
	"mace": 34, "quauhololli": 36, "macuahuitl": 42, "great-macuahuitl": 56,
	"mongol-saber": 42, "la-tene-sword": 50, "champion-sword": 52, "yatagan": 36, "kilij": 42,
	"mongol-mace": 34, "bozdogan": 34, "iwisa": 34,
	"khanda": 46, "talwar": 42, "pata": 50, "dao": 40, "jian": 44, "changdao": 58, "akinakes": 28, "kopis-persian": 38,
	"mamluk-sword": 44, "dabbus": 34, "katzbalger": 32, "zweihander": 70, "glad-gladius": 30, "sica": 30, "tesak": 38,
	"war-hammer": 36, "comanche-club": 32, "apache-club": 30, "champi": 34, "macana": 48, "captured-saber": 40,
	"spathion": 44, "paramerion": 42, "siderorabdion": 34, "monk-dao": 40, "short-staff": 30, "conq-sword": 46, "toledo-blade": 48,
	"kris": 40, "barong": 32, "kampilan": 54,
	"shotel": 44, "gorade": 42, "hwando": 40, "ssangsudo": 58, "agojie-cutlass": 32, "agojie-club": 34, "agojie-razor": 48,
	"tulwar": 42, "akali-khanda": 46, "gurj": 34, "tlingit-club": 32, "broadsword": 42, "claymore": 62, "ball-club": 34, "gunstock-club": 36,
}
## Curve of a sword blade at mid-length (negative: forward-curving).
const CURVE := {"katana": 3.0, "nodachi": 3.0, "mongol-saber": 3.5, "kilij": 4.0, "yatagan": -2.5, "talwar": 4.0,
	"dao": 3.0, "changdao": 3.0, "kopis-persian": -3.0, "mamluk-sword": 1.5, "sica": 4.0, "tesak": 1.5, "captured-saber": 2.5,
	"paramerion": 1.5, "monk-dao": 3.0, "gorade": 1.5, "hwando": 2.0, "ssangsudo": 2.5, "agojie-cutlass": 2.5, "tulwar": 4.0}
## Settings: sky, sun or moon, hills, ground, extras. The battlefield picks
## one (scene_for); the open field cycles through the first ones by round.
const SCENES := [
	{"name": "dawn", "sky_top": "#3b4a78", "sky_low": "#f0a77a", "sun": "#ffe3a8", "sun_at": [0.18, 0.5], "sun_r": 0.08,
		"hills": ["#6a5a7a", "#4a4458"], "ground": "#6b5638", "edge": "#86704c", "streak": "#5a472e"},
	{"name": "noon", "sky_top": "#4f86c6", "sky_low": "#cfe3f2", "sun": "#fff6d8", "sun_at": [0.62, 0.16], "sun_r": 0.07,
		"hills": ["#7d9a6a", "#5f7a50"], "ground": "#7a6a45", "edge": "#94845a", "streak": "#665838"},
	{"name": "dusk", "sky_top": "#2b3550", "sky_low": "#d98a5a", "sun": "#f6d28a", "sun_at": [0.72, 0.52], "sun_r": 0.09,
		"hills": ["#5a4a5c", "#3e3a44"], "ground": "#5d4a35", "edge": "#7a6346", "streak": "#4a3a2a"},
	{"name": "night", "sky_top": "#0b1024", "sky_low": "#2c3558", "sun": "#e8eef8", "sun_at": [0.58, 0.24], "sun_r": 0.06,
		"hills": ["#222741", "#161a2c"], "ground": "#2f2b29", "edge": "#433d38", "streak": "#25221f", "stars": true, "moon": true},
	{"name": "snow", "sky_top": "#8391a3", "sky_low": "#dde2e8", "sun": "#ffffff", "sun_at": [0.3, 0.3], "sun_r": 0.07,
		"hills": ["#b4bdc9", "#949eac"], "ground": "#e8ebef", "edge": "#ccd2da", "streak": "#d3d8df", "snow": true},
	{"name": "rain", "sky_top": "#4a5260", "sky_low": "#8a929c", "sun": "#c8ccd2", "sun_at": [0.3, 0.2], "sun_r": 0.0,
		"hills": ["#5c6670", "#46505a"], "ground": "#5a5040", "edge": "#6e6450", "streak": "#4a4234", "rain": true},
	{"name": "mud", "sky_top": "#5a5e66", "sky_low": "#a8a49a", "sun": "#e8e2d0", "sun_at": [0.7, 0.22], "sun_r": 0.05,
		"hills": ["#6a6658", "#545044"], "ground": "#4a3a28", "edge": "#5e4a32", "streak": "#382a1c", "puddles": true},
	{"name": "forest", "sky_top": "#3e5a5a", "sky_low": "#a8c0a0", "sun": "#f4f0c8", "sun_at": [0.22, 0.2], "sun_r": 0.05,
		"hills": ["#3a5a3e", "#24402a"], "ground": "#4e4a30", "edge": "#5e6a38", "streak": "#3c3a24", "trees": true},
	{"name": "heat", "sky_top": "#d8a860", "sky_low": "#f6e6b8", "sun": "#fffbe8", "sun_at": [0.5, 0.18], "sun_r": 0.11,
		"hills": ["#d8b478", "#c49a5c"], "ground": "#d8b87e", "edge": "#e6c890", "streak": "#c4a26a", "haze": true},
	# Open-field landscapes (art only: the battlefield's rules are the open
	# field's).
	{"name": "ford", "sky_top": "#5a86b4", "sky_low": "#d4e4e6", "sun": "#fff6d8", "sun_at": [0.28, 0.18], "sun_r": 0.06,
		"hills": ["#6f9466", "#557a4e"], "ground": "#6e6444", "edge": "#7f7650", "streak": "#5a5236", "river": "#5f8eae"},
	{"name": "steppe", "sky_top": "#5c8fc8", "sky_low": "#ece6c6", "sun": "#fff8e0", "sun_at": [0.76, 0.2], "sun_r": 0.06,
		"hills": ["#b0a674", "#988e5c"], "ground": "#9c8c5c", "edge": "#b2a26c", "streak": "#86784c", "flat": true,
		"grass": "#7e7a3e"},
	{"name": "coast", "sky_top": "#4f84b6", "sky_low": "#dce8ee", "sun": "#fffbe8", "sun_at": [0.66, 0.2], "sun_r": 0.06,
		"hills": ["#7c8a6c", "#62705a"], "ground": "#c9b68a", "edge": "#dccaa0", "streak": "#b19e76", "sea": "#3f7090"},
	{"name": "highland", "sky_top": "#46679a", "sky_low": "#cdd8e2", "sun": "#ffffff", "sun_at": [0.2, 0.22], "sun_r": 0.05,
		"hills": ["#808a9a", "#5e6a5a"], "ground": "#66684a", "edge": "#7a7c58", "streak": "#54563c", "peaks": true},
]
## The open field's settings, one per round in turn.
const OPEN_SCENES := ["dawn", "ford", "noon", "steppe", "dusk", "coast", "snow", "highland"]
## Each warrior's home ground, where their champion meets you on an open
## field (and where the title screen shows them). Art only.
const HOME_SCENES := {
	"samurai": "dawn", "knight": "noon", "viking": "snow", "roman": "ford", "spartan": "coast", "aztec": "forest",
	"mongol": "steppe", "zulu": "heat", "celt": "mud", "janissary": "dusk", "rajput": "heat", "ming": "highland",
	"egyptian": "heat", "persian": "heat", "mamluk": "heat", "landsknecht": "mud", "gladiator": "noon", "hussite": "ford",
	"maori": "coast", "comanche": "steppe", "inca": "highland", "apache": "heat", "varangian": "ford", "shaolin": "highland",
	"conquistador": "dusk", "moro": "coast", "ethiopian": "highland", "joseon": "dawn", "agojie": "forest", "akali": "dusk",
	"tlingit": "rain", "hawaiian": "coast", "highlander": "highland", "haudenosaunee": "forest",
}


static func home_scene(warrior_id: String) -> String:
	return HOME_SCENES.get(warrior_id, "noon")


## The setting for a battlefield (data/arenas.js) in a given round. A
## champion (their warrior id as `home`) meets you on their home ground
## when the battlefield is an open field.
static func scene_for(arena: String, round: int, home := "") -> String:
	match arena:
		"rain", "mud", "forest", "night", "heat":
			return arena
	if home != "":
		return home_scene(home)
	return OPEN_SCENES[posmod(round - 1, OPEN_SCENES.size())]
## Camera: how far it may zoom in and out, and how quickly it follows: out
## faster than in, so a fighter driven back doesn't leave the frame.
const MAX_ZOOM := 1.5
const MIN_ZOOM := 0.7
const CAM_RATE := 3.0
const CAM_RATE_OUT := 8.0
## Room kept between a fighter and the frame's edge, design units.
const CAM_PAD := 14.0
const RANGED := ["bow", "crossbow", "gun", "javelin", "sling", "net", "bolas", "chakram"]
## Thrown overhand.
const THROWN := ["javelin", "sling", "net", "bolas", "chakram"]
## Weapons that swing with a heavier whoosh.
const HEAVY := ["longaxe", "poleaxe", "glaive", "club", "mace", "axe", "flail"]
## Shields that thud (wood, hide) rather than ring (bronze-faced).
const WOOD_SHIELDS := ["buffalo-shield", "inca-shield", "apache-shield", "round-shield", "scutum", "chimalli", "heater-shield", "mongol-shield", "isihlangu",
	"white-shield", "celt-shield", "kalkan", "dhal", "tengpai", "egypt-shield", "spara", "turs", "glad-scutum",
	"parmula", "pavise", "kite-shield", "adarga", "taming", "kalasag", "gasha", "silver-gasha", "deungpae", "akali-dhal", "targe", "hau-shield"]
const LONG := ["spear", "glaive", "poleaxe", "longaxe", "flail", "staff"]
## Guns with a short barrel.
const PISTOLS := ["highland-pistol"]
## Weapon slots to look in for each band, best first.
const BAND_SLOTS := [["ranged", "long", "main", "dagger"], ["long", "main", "dagger", "ranged"],
	["main", "long", "dagger", "ranged"], ["dagger", "main", "long", "ranged"]]


class Body extends RefCounted:
	## Mastery's trim on the tunic (Mastery.trim), or transparent.
	var trim := Color.TRANSPARENT
	## Battle damage (_mark_hit): dents and rents in armor, tears in cloth,
	## as {loc, kind, o} with o an offset in body units; and blows blocked
	## on the shield, which crack it.
	var marks: Array = []
	var shield_hits := 0
	## Shields left where they wear out (the holmgang): split ones are
	## gone, and with the last the shield isn't drawn. -1: not counted.
	var shields := -1
	## The weapon dropped when they fell (one only).
	var dropped := false
	var side := "a"
	var facing := 1.0
	var warrior := ""
	var gear := {}
	var band := 0.0
	var lunge := 0.0
	var recoil := 0.0
	var lean := 0.0
	var dodge := 0.0
	var crouch := 0.0
	var arm := 0.55
	var tilt := -1.25
	var extend := 0.0
	var off_arm := 0.9
	var shield_up := 0.0
	var fall := 0.0
	var flash := 0.0
	var flash_color := Color.WHITE
	var walk := 0.0
	var stride := 0.0
	var weapon := ""
	var ranged_spent := false
	var wounds := {"head": 0, "torso": 0, "arms": 0, "legs": 0}
	var act := ""
	var dead := false
	## Out of the fight alive by a duel custom (Combat.OUT_ALIVE): its cause,
	## "yielded", "first blood" or "missio"; dead is set too. "" otherwise.
	var out := ""
	var stunned := 0.0
	var tired := false
	var low := false
	var tw: Tween
	var rtw: Tween
	## Swing trail: recent [hand, tip] pairs in world space.
	var trail: Array = []
	var trailing := false
	## Horses (src/data/mounts.js): the horse ridden ("" for none), how far
	## in the saddle (1 riding, 0 on foot: the horse trots off), and how hard
	## it gallops.
	var horse := ""
	var mounted := 0.0
	var gallop := 0.0


var _bodies := {}
## Mastery trims by side ("a", "b"): set before setup or show_one, for your
## own warrior only (Mastery.trim).
var trims := {}
var _stamina_max := {"a": 100.0, "b": 100.0}
var _band := 0
var _speed := 1.0
var _rng := RandomNumberGenerator.new()
var _parts: Array = []
var _texts: Array = []
var _shots: Array = []
var _pools: Array = []
## On the ground (_draw_litter): weapons dropped, and missiles that missed,
## stuck where they fell. Screen x before the camera, like _pools.
var _litter: Array = []
const LITTER_MAX := 24
var _shake := 0.0
var _banner := {}
var _tweens: Array = []
var _time := 0.0
var _font: Font
var _flash_now := 0.0
var _flash_col := Color.WHITE
var _band_labels: Array = []
var _scene: Dictionary = SCENES[2]
## Camera: world (the unzoomed stage) to screen.
var _cam := Transform2D.IDENTITY
var _zoom := 1.0
var _cx := 0.0
## False until the camera has framed the fighters once (it then jumps there).
var _cam_set := false
var _punch := 0.0
## Slow motion on the killing blow: time scale and real seconds left.
var _slow := 1.0
var _slow_left := 0.0
var _flakes: Array = []
## One fighter standing alone (show_one), for previews: no rival, no range.
var _solo := false
## Head and shoulders only, drawn once (show_portrait): no backdrop, no
## animation.
var _portrait := false
## One item on its own, drawn once to fill the control (show_item): for the
## shop's pictures (ItemIcon).
var _item := {}
## A figure with no field behind it (show_figure), over whatever is there.
var _bare := false
## The field without the figure (show_backdrop), for a figure laid over it.
var _no_body := false
## A solo figure that shifts about now and then (start_idle): when the next
## flourish starts, in stage time.
var _idle := false
var _idle_next := 0.0
## Controls over the stage (the fight screen's blood bars) that callouts
## keep clear of, moving aside towards the middle.
var avoid: Array[Control] = []


func _ready() -> void:
	_font = get_theme_default_font()
	if _font == null:
		_font = ThemeDB.fallback_font
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _portrait or not _item.is_empty():
		set_process(false)


## builds: {"a": build, "b": build}, as Run.to_build and Bot builds give them.
## scene: a setting's name (see SCENES and scene_for).
func setup(builds: Dictionary, stamina_max: Dictionary, seed_text: String, scene := "dusk") -> void:
	_rng.seed = hash(seed_text)
	_scene = SCENES[2]
	for sc in SCENES:
		if sc["name"] == scene:
			_scene = sc
	if _scene.get("snow", false) or _scene.get("rain", false):
		for i in (110 if _scene.get("rain", false) else 70):
			_flakes.append(Vector3(_rng.randf(), _rng.randf(), _rng.randf_range(0.6, 1.4)))
	_band_labels = GameData.const_value("BAND_LABELS")
	for side in ["a", "b"]:
		var b := Body.new()
		b.side = side
		b.trim = trims.get(side, Color.TRANSPARENT)
		b.facing = 1.0 if side == "a" else -1.0
		var build: Dictionary = builds[side]
		b.warrior = build["warriorId"]
		for slot in build["loadout"]:
			var e = build["loadout"][slot]
			if e != null:
				b.gear[slot] = e["id"]
		_bodies[side] = b
		_stamina_max[side] = float(stamina_max[side])
		b.weapon = _default_weapon(b, 0)
		_apply_pose(b, _pose_for(b), 0.0)


## A preview: one warrior in the given gear, facing right, holding
## weapon_id (or what they would draw first).
func show_one(build: Dictionary, weapon_id := "", scene := "noon") -> void:
	_solo = true
	_bodies.clear()
	_flakes.clear()
	_cam_set = false
	for sc in SCENES:
		if sc["name"] == scene:
			_scene = sc
	var b := Body.new()
	b.side = "a"
	b.trim = trims.get("a", Color.TRANSPARENT)
	b.facing = 1.0
	b.warrior = build["warriorId"]
	for slot in build["loadout"]:
		var e = build["loadout"][slot]
		if e != null:
			b.gear[slot] = e["id"]
	b.weapon = weapon_id if weapon_id != "" else _default_weapon(b, 2)
	if b.weapon == "":
		b.weapon = _default_weapon(b, 0)
	_bodies["a"] = b
	_apply_pose(b, _pose_for(b), 0.0)
	queue_redraw()


## A figure with nothing behind it, for the versus card: facing left (and in
## the rival's color) for the rival.
func show_figure(build: Dictionary, face_left := false) -> void:
	show_one(build, "", "noon")
	_bare = true
	if face_left:
		_bodies["a"].facing = -1.0
		_bodies["a"].side = "b"
	queue_redraw()


## The field a solo figure would stand on, without the figure: under a
## show_figure stage of the same size, so the figure can be drawn apart
## (a silhouette, say). The build sets the camera, as for show_one.
func show_backdrop(build: Dictionary, scene := "noon") -> void:
	show_one(build, "", scene)
	_no_body = true
	_idle = false


## Keeps a solo figure alive between breaths: every few seconds it raises
## its weapon, takes guard, shifts its weight or draws another weapon, and
## settles back. For show; nothing here is part of a fight.
## The slots an idle figure draws weapons from (start_idle). The main menu
## leaves out polearms: two figures that close together can't hold them
## without each spearhead vanishing behind the other figure.
var idle_slots: Array = ["ranged", "long", "main", "dagger"]


func start_idle() -> void:
	_idle = true
	_idle_next = _time + 1.2


func _flourish() -> void:
	var b: Body = _bodies["a"]
	var held: Array = []
	for slot in idle_slots:
		if b.gear.has(slot) and b.gear[slot] not in held:
			held.append(b.gear[slot])
	var moves := ["raise", "guard", "shift"]
	if held.size() > 1:
		moves.append("draw")
	var move: String = moves[_rng.randi() % moves.size()]
	var tw := _tween()
	_set_body_tween(b, tw)
	match move:
		"raise":
			var p := _pose_for(b)
			p["arm"] = -1.1
			p["tilt"] = 1.1
			p["lean"] = -0.04
			_parallel(tw, b, p, 0.4, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			tw.tween_interval(0.7)
		"guard":
			b.act = "guard"
			_parallel(tw, b, _pose_for(b), 0.3)
			tw.tween_interval(1.0)
			tw.tween_callback(func(): b.act = "")
		"shift":
			var p := _pose_for(b)
			p["lean"] = 0.2
			p["crouch"] = 0.35
			_parallel(tw, b, p, 0.45, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			tw.tween_interval(0.5)
		"draw":
			var next: String = held[(held.find(b.weapon) + 1) % held.size()]
			var p := _pose_for(b)
			p["arm"] = 1.2
			p["tilt"] = 0.4
			_parallel(tw, b, p, 0.25, Tween.TRANS_SINE, Tween.EASE_IN)
			tw.tween_callback(func(): b.weapon = next)
	# Back to the stance for what's in hand (read when it gets there).
	tw.tween_callback(func():
		var back := _tween()
		_set_body_tween(b, back)
		_parallel(back, b, _pose_for(b), 0.5, Tween.TRANS_SINE, Tween.EASE_IN_OUT))
	_idle_next = _time + _rng.randf_range(2.6, 4.6)


## A material that draws a stage in one flat color, keeping its shape: for
## warriors not recruited yet.
static var _silhouette_mat: ShaderMaterial = null


static func silhouette_material() -> ShaderMaterial:
	if _silhouette_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.13, 0.12, 0.11, 1.0);
void fragment() { COLOR = vec4(tint.rgb, COLOR.a * tint.a); }
"
		_silhouette_mat = ShaderMaterial.new()
		_silhouette_mat.shader = sh
	return _silhouette_mat


## A warrior in their historical kit, as a build for show_one.
static func iconic_build(warrior_id: String) -> Dictionary:
	var w := GameData.warrior(warrior_id)
	var loadout := {}
	for slot in w["iconicKit"]:
		loadout[slot] = {"id": w["iconicKit"][slot], "q": 1}
	return {"warriorId": warrior_id, "loadout": loadout}


## A portrait: the warrior in their historical kit, head and shoulders,
## drawn once over whatever is behind (Ui.token's circle).
func show_portrait(warrior_id: String) -> void:
	show_one(iconic_build(warrior_id), "", "noon")
	var b: Body = _bodies["a"]
	b.weapon = _default_weapon(b, 2)
	_apply_pose(b, _pose_for(b), 0.0)
	_portrait = true
	clip_contents = false
	set_process(false)
	resized.connect(queue_redraw)


## An item drawn on its own, as the fighters carry it, filling the control:
## weapons across it, a shield face on, a helmet on a head, armor on a
## torso, arm or leg. Training and relics aren't things you hold: a scroll
## and a medallion.
func show_item(item: Dictionary) -> void:
	_item = item
	set_process(false)
	resized.connect(queue_redraw)
	queue_redraw()


func set_speed(v: float) -> void:
	_speed = v
	_apply_time_scale()


func _apply_time_scale() -> void:
	for tw in _tweens:
		if tw.is_valid():
			tw.set_speed_scale(_speed * _slow)


## A heavy blow: the whole stage stops for a beat (hit-stop), unless slow
## motion is already running.
func _hit_stop(sec: float) -> void:
	if _slow_left > 0.0 or Settings.reduced_motion():
		return
	_slow = 0.04
	_slow_left = sec
	_apply_time_scale()


## A buzz on phones, for heavy blows and deaths (Haptics, its own setting).
## At 4x only the big ones, or it would never stop.
func _buzz(ms: int) -> void:
	if _speed < 4.0 or ms >= 50:
		Haptics.buzz(ms)


## The killing blow: a moment of slow motion and a push in.
func _slow_motion() -> void:
	if Settings.reduced_motion():
		return
	_slow = 0.25
	_slow_left = 0.75
	_punch = 0.18
	_apply_time_scale()


func set_paused(p: bool) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if p else Node.PROCESS_MODE_INHERIT


# --- Playback -----------------------------------------------------------

## Plays one tick: snap is the tick snapshot, events the other events with
## the same t, in the order the engine logged them.
func play_tick(snap: Dictionary, events: Array) -> void:
	_tweens = _tweens.filter(func(t): return t.is_valid())
	for side in ["a", "b"]:
		var b: Body = _bodies[side]
		var s: Dictionary = snap[side]
		b.act = String(s.get("act", ""))
		b.tired = float(s["stamina"]) < _stamina_max[side] * 0.22
		b.low = int(s["blood"]) < 35
	var deaths := {}
	for e in events:
		if e["type"] == "death":
			deaths[e["who"]] = e
	var delay := 0.0
	var attacked := {}
	for e in events:
		match e["type"]:
			"attack":
				attacked[e["who"]] = true
				_anim_attack(e, delay, deaths)
				delay += 0.2
			"stagger":
				_say(_bodies[e["who"]], "Staggered", Color("#f2d16b"), 13)
			"cry":
				# A battle cry: shouted big, in gold, and felt.
				_say(_bodies[e["who"]], String(GameData.battle_cries()[e["kind"]]["name"]), GOLD, 20, 64.0)
				_shake = maxf(_shake, 3.0)
				_buzz(40)
			"exhausted":
				_say(_bodies[e["who"]], "Exhausted", Color("#9fc6e8"), 13)
			"reload":
				if e.get("done", false):
					_say(_bodies[e["who"]], "Loaded", Color("#d8d0c0"), 12)
			"move":
				_anim_move_event(e, delay)
			"charge":
				_anim_charge(e, delay)
				delay += 0.3
			"dismount":
				var rider: Body = _bodies[e["who"]]
				_after(delay + 0.1, func(): _dismount(rider))
			"death":
				# Out alive by a duel custom, or killed at the crowd's call (the
				# munus): by a blow when it lands (_anim_attack), by bleeding now.
				var who: Body = _bodies[e["who"]]
				if e.has("by"):
					pass
				elif e["cause"] in Combat.OUT_ALIVE:
					_after(0.3, func(): _out(who, String(e["cause"])))
				elif e["cause"] == "iugula":
					_after(0.3, func(): _iugula(who))
				else:
					_after(0.3, func(): _kill(who, "Bled out"))
			"crowd":
				# The crowd (the munus) comes round to them, or turns away.
				var fan: Body = _bodies[e["who"]]
				if e["with"]:
					_after(delay + 0.25, func(): _say(fan, "The crowd roars!", GOLD, 14))
				else:
					_after(delay + 0.25, func(): _say(fan, "Jeers", Color("#9fb0c8"), 13))
	# Stances for whoever didn't swing this tick.
	for side in ["a", "b"]:
		var b: Body = _bodies[side]
		if not attacked.has(side) and not b.dead and not deaths.has(side):
			_set_body_tween(b, _apply_pose(b, _pose_for(b), 0.14))
	# Range changes after the blows land.
	var band := int(snap["band"])
	if band != _band:
		var start := 0.3 if not attacked.is_empty() else 0.04
		_band = band
		for side in ["a", "b"]:
			var b: Body = _bodies[side]
			if b.dead or deaths.has(side):
				continue
			var tw := _tween()
			tw.tween_interval(start)
			tw.tween_callback(func():
				b.stride = 1.0
				Sfx.play("step", -12.0, 0.15))
			tw.tween_property(b, "band", float(band), 0.24).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func():
				b.stride = 0.0
				var w := _default_weapon(b, band)
				if w != b.weapon:
					b.weapon = w
					_set_body_tween(b, _apply_pose(b, _pose_for(b), 0.1))
				_dust(b))


## Jumps to a finished state: used by Skip and when the fight was already
## seen. final: the last tick snapshot. result: the whole fight result.
## Jumps the stage to a tick's state. up_to_t: a tick mid-fight (the
## replay timeline): battle damage, wounds and spent missile weapons only
## from the blows up to it; -1 for the fight's end.
func snap_to(final: Dictionary, result: Dictionary, up_to_t := -1) -> void:
	for tw in _tweens:
		if tw.is_valid():
			tw.kill()
	_tweens.clear()
	_shots.clear()
	_slow = 1.0
	_slow_left = 0.0
	_punch = 0.0
	for b in _bodies.values():
		b.trail.clear()
		b.trailing = false
	_texts.clear()
	_parts = _parts.filter(func(p): return p["kind"] == "smoke")
	_band = int(final["band"])
	_mounts_at(result, up_to_t)
	# The whole fight's battle damage, as watching it would have left it.
	if result.get("events") is Array:
		for b in _bodies.values():
			b.marks.clear()
			b.shield_hits = 0
			b.shields = -1
		for e in result["events"]:
			if e.get("type") == "attack" and (up_to_t < 0 or int(e["t"]) <= up_to_t):
				_mark_hit(_bodies["b" if e["who"] == "a" else "a"], e)
	var wounds := {}
	if up_to_t >= 0:
		_banner = {}
		for side in ["a", "b"]:
			wounds[side] = {}
			_bodies[side].ranged_spent = false
		for e in result.get("events", []):
			if e.get("type") != "attack" or int(e["t"]) > up_to_t:
				continue
			if e.get("lastShot", false):
				_bodies[e["who"]].ranged_spent = true
			if e.get("woundLevel") != null and e.get("loc") != null:
				var hurt: Dictionary = wounds["b" if e["who"] == "a" else "a"]
				hurt[e["loc"]] = maxi(int(hurt.get(e["loc"], 0)), int(e["woundLevel"]))
	for side in ["a", "b"]:
		var b: Body = _bodies[side]
		var s: Dictionary = final[side]
		b.band = float(_band)
		b.lunge = 0.0
		b.recoil = 0.0
		b.dodge = 0.0
		b.stride = 0.0
		b.flash = 0.0
		b.stunned = 0.0
		b.act = String(s.get("act", ""))
		if up_to_t < 0:
			b.wounds = result["final"][side]["wounds"].duplicate()
		else:
			var w: Dictionary = result["final"][side]["wounds"].duplicate()
			for loc in w:
				w[loc] = int(wounds[side].get(loc, 0))
			b.wounds = w
		b.low = int(s["blood"]) < 35
		if not b.ranged_spent:
			b.weapon = _default_weapon(b, _band)
		if s.get("dead", false):
			b.dead = true
			b.fall = 1.0
			_drop(b, b.weapon if b.weapon != "" else _default_weapon(b, _band), 50.0)
			b.weapon = ""
			_apply_pose(b, _dead_pose(), 0.0)
			if not _pools.any(func(p): return p.get("who") == side):
				_pools.append({"who": side, "r": 30.0, "grow": 30.0})
		elif s.get("out") != null:
			b.dead = true
			b.out = String(s["out"])
			if b.out == "yielded" or b.out == "missio":
				_drop(b, b.weapon if b.weapon != "" else _default_weapon(b, _band), 34.0)
				b.weapon = ""
			b.recoil = 18.0
			_apply_pose(b, _out_pose(b.out), 0.0)
		else:
			_apply_pose(b, _pose_for(b), 0.0)
	queue_redraw()


## A big line across the top of the stage (fight over).
func show_banner(text: String, sub: String, color: Color) -> void:
	# Wait for slow motion to play out.
	_banner = {"text": text, "sub": sub, "color": color, "t": -(_slow_left + 0.15) if _slow_left > 0.0 else 0.0}


# --- Animation pieces ---------------------------------------------------

func _tween() -> Tween:
	var tw := create_tween().set_speed_scale(_speed * _slow)
	_tweens.append(tw)
	return tw


func _after(delay: float, fn: Callable) -> void:
	var tw := _tween()
	tw.tween_interval(delay)
	tw.tween_callback(fn)


func _set_body_tween(b: Body, tw: Tween) -> void:
	if tw == null:
		return
	if b.tw != null and b.tw.is_valid() and b.tw != tw:
		b.tw.kill()
	b.tw = tw


## Tweens (or sets, when dur is 0) every pose property at once.
func _apply_pose(b: Body, pose: Dictionary, dur: float, tw: Tween = null) -> Tween:
	if dur <= 0.0 and tw == null:
		for k in pose:
			b.set(k, pose[k])
		return null
	if tw == null:
		tw = _tween()
	_parallel(tw, b, pose, dur)
	return tw


func _kind(weapon_id: String) -> String:
	return KIND.get(weapon_id, "sword") if weapon_id != "" else ""


func _default_weapon(b: Body, band: int) -> String:
	for slot in BAND_SLOTS[band]:
		if b.gear.has(slot) and not (slot == "ranged" and b.ranged_spent):
			return b.gear[slot]
	return ""


func _pose_for(b: Body) -> Dictionary:
	var k := _kind(b.weapon)
	var p := {"arm": 0.55, "tilt": -1.25, "extend": 0.0, "off_arm": 0.9, "lean": 0.06, "crouch": 0.15,
		"shield_up": 0.0, "lunge": 0.0}
	if k in LONG:
		p["arm"] = 0.3
		p["tilt"] = -0.3
	elif k == "bow":
		p["arm"] = -0.05
		p["tilt"] = 0.0
		p["extend"] = 0.4
	elif k == "crossbow" or k == "gun":
		p["arm"] = 0.1
		p["tilt"] = -0.12
		p["extend"] = 0.2
	elif k in THROWN:
		p["arm"] = -1.95
		p["tilt"] = 1.75
	elif k == "dagger":
		p["arm"] = 0.7
		p["tilt"] = -0.9
	match b.act:
		"guard":
			p["shield_up"] = 1.0
			p["crouch"] = 0.3
			p["lean"] = -0.04
			if k not in RANGED:
				p["arm"] = 0.05 if k not in LONG else 0.15
				p["tilt"] = -1.15 if k not in LONG else -0.45
		"recover":
			p["crouch"] = 0.55
			p["lean"] = 0.32
			p["arm"] = 1.15
			p["tilt"] = 0.35
		"stagger":
			p["lean"] = -0.28
			p["arm"] = 1.0
			p["tilt"] = 0.2
		"reload":
			p["arm"] = 0.95
			p["tilt"] = -0.7
			p["crouch"] = 0.3
		"advance":
			p["lean"] = 0.16
		"retreat":
			p["lean"] = -0.12
	return p


func _dead_pose() -> Dictionary:
	return {"arm": 1.3, "tilt": 0.2, "extend": 0.0, "off_arm": 1.6, "lean": -0.1, "crouch": 0.0,
		"shield_up": 0.0, "lunge": 0.0}


## Out of the fight alive (_out): sunk at the knees, head bowed, arms down
## (a yield, or spared by the crowd); after first blood, the weapon held low
## and the other hand on the wound.
func _out_pose(cause: String) -> Dictionary:
	if cause == "yielded" or cause == "missio":
		return {"arm": 1.4, "tilt": 0.3, "extend": -0.4, "off_arm": 1.5, "lean": 0.32, "crouch": 1.6,
			"shield_up": 0.0, "lunge": 0.0}
	return {"arm": 1.15, "tilt": 0.55, "extend": -0.3, "off_arm": 0.35, "lean": 0.22, "crouch": 1.0,
		"shield_up": 0.0, "lunge": 0.0}


func _anim_attack(e: Dictionary, delay: float, deaths: Dictionary) -> void:
	var att: Body = _bodies[e["who"]]
	var def: Body = _bodies["b" if e["who"] == "a" else "a"]
	var wid: String = e["weapon"]
	var k := _kind(wid)
	var item: Dictionary = GameData.item(wid)
	var atype: String = e.get("attackType", item["attacks"][0]["type"])
	var death = deaths.get(def.side)
	var tw := _tween()
	if delay > 0:
		tw.tween_interval(delay)
	tw.tween_callback(func():
		att.weapon = wid
		if e.get("riposte", false):
			_say(att, "Riposte", Color("#f2d16b"), 13)
		elif e.get("firstStrike", false) and item.get("firstBlow", false):
			_say(att, "First blow", Color("#f2d16b"), 13, 0.0, "firstBlow", _ring(wid))
		elif e.get("firstStrike", false):
			_say(att, "First strike", Color("#f2d16b"), 13))
	if k in RANGED:
		var aim := {"arm": -0.05, "tilt": 0.0, "extend": -0.6, "lean": 0.0, "lunge": 0.0}
		if k in THROWN:
			aim = {"arm": -2.3, "tilt": 2.1, "extend": -0.3, "lean": -0.18, "lunge": -4.0}
		elif k != "bow":
			aim = {"arm": 0.05, "tilt": -0.05, "extend": 0.2, "lean": 0.0, "lunge": 0.0}
		_parallel(tw, att, aim, 0.11)
		tw.tween_callback(func(): _release(att, def, e, k, death))
		var follow := {"extend": 0.4, "lean": 0.05}
		if k in THROWN:
			follow = {"arm": 0.45, "tilt": -0.3, "extend": 0.6, "lean": 0.22, "lunge": 10.0}
		elif k == "gun":
			follow = {"lean": -0.12, "lunge": -5.0}
		_parallel(tw, att, follow, 0.07)
		if e.get("lastShot", false) and (k in ["javelin", "net", "bolas", "chakram"]):
			tw.tween_callback(func():
				att.ranged_spent = true
				att.weapon = _default_weapon(att, _band))
		elif e.get("lastShot", false) and k in ["bow", "crossbow", "gun"]:
			# Out of shots: the bow or gun is dropped for what comes next.
			tw.tween_callback(func():
				att.ranged_spent = true
				_drop(att, wid, -16.0)
				att.weapon = _default_weapon(att, _band))
		_parallel(tw, att, _pose_for_weapon(att), 0.2)
	else:
		var lunge := _lunge_for(att, k)
		var wind: Dictionary
		var strike: Dictionary
		if atype == "thrust":
			wind = {"arm": 0.25, "tilt": -0.1 if k in LONG else -0.05, "extend": -1.0, "lunge": -8.0, "lean": -0.05}
			strike = {"arm": 0.05, "tilt": 0.0, "extend": 1.0, "lunge": lunge, "lean": 0.22}
		else:
			wind = {"arm": -2.35, "tilt": -0.55, "extend": 0.0, "lunge": -4.0, "lean": -0.12}
			strike = {"arm": 0.45, "tilt": 0.55, "extend": 0.4, "lunge": lunge, "lean": 0.28}
		_parallel(tw, att, wind, 0.1)
		var heavy := k in HEAVY or wid in ["nodachi", "great-macuahuitl", "kanabo"]
		tw.tween_callback(func():
			att.trailing = true
			Sfx.play("swing_heavy" if heavy else "swing", -6.0))
		_parallel(tw, att, strike, 0.07, Tween.TRANS_QUAD, Tween.EASE_IN)
		tw.tween_callback(func():
			att.trailing = false
			_impact(att, def, e, death))
		tw.tween_interval(0.04)
		_parallel(tw, att, _pose_for_weapon(att), 0.18)
	_set_body_tween(att, tw)


func _pose_for_weapon(b: Body) -> Dictionary:
	var p := _pose_for(b)
	return p


func _parallel(tw: Tween, b: Body, props: Dictionary, dur: float, trans := Tween.TRANS_SINE, ease_type := Tween.EASE_OUT) -> void:
	var first := true
	for k in props:
		var t: PropertyTweener
		if first:
			t = tw.tween_property(b, k, props[k], dur)
		else:
			t = tw.parallel().tween_property(b, k, props[k], dur)
		t.set_trans(trans).set_ease(ease_type)
		first = false


## How far to step in so the weapon reaches the rival.
func _lunge_for(att: Body, k: String) -> float:
	var reach := 30.0 + 8.0 + _reach_of(att.weapon, k)
	var dist := _half(_band) * 2.0
	return clampf(dist - reach - 10.0, 0.0, MAX_LUNGE)


func _reach_of(wid: String, k: String) -> float:
	if k in LONG:
		return 84.0
	if k == "dagger":
		return 18.0
	if k == "":
		return 0.0
	return float(LENGTH.get(wid, 44))


func _release(att: Body, def: Body, e: Dictionary, k: String, death) -> void:
	var sk := _skeleton(att)
	var hand := _to_screen(att, sk["hand"])
	if k == "gun":
		var dir := Vector2(att.facing, 0)
		var muzzle := hand + dir * (20.0 if String(e.get("weapon", "")) in PISTOLS else 40.0) * _s()
		for i in 10:
			_parts.append({"kind": "smoke", "pos": muzzle, "vel": Vector2(att.facing * _rng.randf_range(10, 60), _rng.randf_range(-40, -5)) * _s(),
				"life": _rng.randf_range(0.8, 1.4), "t": 0.0, "size": _rng.randf_range(5, 10) * _s()})
		for i in 8:
			_parts.append({"kind": "spark", "pos": muzzle, "vel": (dir.rotated(_rng.randf_range(-0.4, 0.4)) * _rng.randf_range(150, 320)) * _s(),
				"life": 0.15, "t": 0.0, "color": Color("#ffd27a")})
		_shake = maxf(_shake, 3.0)
	if e.get("outcome") == "misfire":
		Sfx.play("error", -8.0)
		_say(att, "Misfire", Color("#c0b8a8"), 14)
		return
	Sfx.play({"bow": "bow", "crossbow": "crossbow", "gun": "gun", "javelin": "throw", "sling": "throw", "net": "throw", "bolas": "throw", "chakram": "throw"}.get(k, "bow"), -2.0 if k == "gun" else -5.0)
	var loc: String = e.get("loc", "torso")
	var target := _to_screen(def, _loc_point(def, loc))
	var hit: bool = e.get("dmg", 0) > 0 or e.get("outcome") == "blocked"
	if not hit:
		target += Vector2(att.facing * 90.0, 40.0) * _s()
	var dist := hand.distance_to(target)
	var shot := {"kind": k, "wid": String(e.get("weapon", "")), "from": hand, "to": target, "t": 0.0,
		"dur": clampf(dist / (1400.0 * _s()), 0.08, 0.3) if k != "gun" else 0.06,
		"arc": 0.0 if k == "gun" else dist * (0.14 if k == "javelin" else 0.09), "facing": att.facing, "miss": not hit,
		"on_hit": func(): _impact(att, def, e, death)}
	_shots.append(shot)


func _impact(att: Body, def: Body, e: Dictionary, death) -> void:
	_mark_hit(def, e)
	var loc: String = e.get("loc", "torso")
	var at := _to_screen(def, _loc_point(def, loc))
	var outcome: String = e.get("outcome", "miss")
	var dmg := int(e.get("dmg", 0))
	var away := Vector2(att.facing, 0)
	var ranged := _kind(String(e.get("weapon", ""))) in RANGED
	match outcome:
		"miss":
			pass
		"blocked":
			var sh: String = def.gear.get("shield", "")
			Sfx.play("block_wood" if sh in WOOD_SHIELDS else "clash", -3.0)
		"deflected":
			Sfx.play("clash", -3.0)
		_:
			if ranged:
				Sfx.play("arrow_hit", -3.0)
			Sfx.play("hit_heavy" if dmg >= 14 else "hit", -2.0 if dmg >= 14 else -4.0)
			if outcome == "through":
				Sfx.play("clash", -12.0)
			if e.get("stunned", false):
				Sfx.play("ring", -10.0, 0.0)
	match outcome:
		"miss":
			_say(def, "miss", Color("#d8d2c8", 0.85), 13)
			_react(def, {"dodge": -0.3, "recoil": 8.0}, 0.08, 0.22)
		"blocked":
			var shield := def.gear.has("shield")
			var where := _to_screen(def, _skeleton(def)["shield"]) if shield else at
			_sparks(where, -away, 10)
			if def.gear.get("shield", "") in WOOD_SHIELDS:
				_chips(where, -away, 6)
			_react(def, {"shield_up": 1.0, "recoil": 6.0}, 0.05, 0.25)
			if e.get("split", false):
				# The holmgang: split to pieces, and the next taken up (or none).
				_chips(where, -away, 18)
				Sfx.play("hit_heavy", -8.0)
				var left := int(e.get("shieldsLeft", 0))
				_say(def, ("Shield split, %d left" % left) if left > 0 else "Last shield split!", Color("#f2a65a"), 15)
			else:
				_say(def, "Blocked" if shield else "Parried", Color("#e8e2d0"), 15)
			if e.get("fouled", false):
				_say(def, "Shield fouled!", Color("#f2a65a"), 14, 22.0)
			_shake = maxf(_shake, 2.0)
		"deflected":
			_sparks(at, away, 12)
			if e.get("proof", false):
				_say(def, "Proof armor!", GOLD, 14, 18.0, "proof", _ring(def.gear.get(loc, "")))
			else:
				_float_num(at, str(dmg), Color("#c8c8c8"), 15)
				_say(def, "Turned by armor", Color("#c8ccd2"), 12, 18.0)
			_flash(def, Color.WHITE, 0.6)
			_react(def, {"recoil": 5.0}, 0.05, 0.2)
			_shake = maxf(_shake, 2.0)
		_:
			var sev := 0 if dmg < 6 else (1 if dmg < 14 else (2 if dmg < 24 else 3))
			_blood(at, away, 6 + dmg)
			if outcome == "through":
				_sparks(at, away, 6)
			_float_num(at, str(dmg), [Color("#f0e6d8"), Color("#ffd0a8"), Color("#ff8a6a"), Color("#ff4a3a")][sev], 16 + sev * 5)
			if outcome == "gap":
				_say(def, "Found a gap!", GOLD, 14, 22.0)
			_flash(def, Color("#ff3a2a"), 0.85)
			_react(def, {"recoil": 8.0 + sev * 5.0, "dodge": -0.15 - sev * 0.05}, 0.05, 0.3)
			_shake = maxf(_shake, 2.0 + sev * 2.5)
			if sev >= 2 and death == null:
				_hit_stop(0.06 if sev == 2 else 0.1)
				_buzz(20 + 15 * sev)
			if e.get("woundUp", false):
				def.wounds[loc] = int(e.get("woundLevel", 1))
			if e.get("stunned", false):
				def.stunned = 1.8
				_say(def, "Stunned", Color("#f2d16b"), 14, 40.0)
			if e.get("bleeding", false):
				_blood(at, away, 10)
				_say(def, "Bleeding", Color("#ff6a5a"), 13, 58.0, "bleed", _ring(String(e.get("weapon", ""))))
	# Signature effects of tier-2 and tier-3 gear.
	if e.get("sundered", false) and death == null:
		_sparks(at, away, 8)
		_say(def, "Armor splits", Color("#f2a65a"), 13, 4.0, "sunder", _ring(String(e.get("weapon", ""))))
	if e.get("steadied", false) and death == null:
		_say(def, "Helmet holds", Color("#c8ccd2"), 13, 40.0, "steady", _ring(def.gear.get("head", "")))
	if e.get("knockedDown", false) and death == null:
		_react(def, {"recoil": 16.0, "fall": 0.45}, 0.1, 0.55)
		def.stunned = 1.8
		_say(def, "Knocked down!", Color("#f2d16b"), 15, 40.0, "knockdown", _ring(String(e.get("weapon", ""))))
		_shake = maxf(_shake, 5.0)
		_buzz(30)
	# A blow that lands in the clinch, even one turned by armor, can throw
	# them: knocked half over, they lose their next action.
	if e.get("thrown", false) and death == null:
		_react(def, {"recoil": 14.0, "fall": 0.4}, 0.12, 0.5)
		def.stunned = 1.8
		_say(def, "Thrown!", Color("#f2d16b"), 15, 40.0)
		_shake = maxf(_shake, 5.0)
		_buzz(30)
	if death != null:
		_slow_motion()
		_buzz(90)
		if death["cause"] in Combat.OUT_ALIVE:
			_out(def, String(death["cause"]))
		elif death["cause"] == "iugula":
			_iugula(def)
		else:
			_kill(def, "")


func _react(b: Body, props: Dictionary, t_in: float, t_out: float) -> void:
	if b.rtw != null and b.rtw.is_valid():
		b.rtw.kill()
	var tw := _tween()
	_parallel(tw, b, props, t_in, Tween.TRANS_QUAD, Tween.EASE_OUT)
	var back := {}
	for k in props:
		back[k] = 0.0 if k != "shield_up" else (1.0 if b.act == "guard" else 0.0)
	_parallel(tw, b, back, t_out)
	b.rtw = tw


func _flash(b: Body, c: Color, amount: float) -> void:
	b.flash_color = c
	b.flash = amount
	var tw := _tween()
	tw.tween_property(b, "flash", 0.0, 0.28)


## Out of the fight alive, by a duel custom (src/data/customs.js): no fall
## and no pool of blood. A yield throws the weapon down and sinks to the
## knees, as does an appeal the crowd grants (missio); first blood staggers
## back, hurt, the weapon lowered.
func _out(b: Body, cause: String) -> void:
	if b.dead:
		return
	b.dead = true
	b.out = cause
	b.stunned = 0.0
	if b.tw != null and b.tw.is_valid():
		b.tw.kill()
	if b.rtw != null and b.rtw.is_valid():
		b.rtw.kill()
	var kneel := cause == "yielded" or cause == "missio"
	if cause == "missio":
		# Spared by the crowd: on their knees, as they appealed.
		_say(b, "Missio!", GOLD, 18)
	else:
		_say(b, "Yields" if kneel else "First blood!", Color("#f2d16b") if kneel else Color("#ff8a6a"), 16)
	var tw := _tween()
	_parallel(tw, b, {"recoil": 18.0 if kneel else 26.0, "lunge": 0.0, "fall": 0.0}, 0.4, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_parallel(tw.parallel(), b, _out_pose(cause), 0.45)
	tw.tween_callback(func():
		_buzz(40)
		if kneel:
			# The weapon thrown down before them.
			_drop(b, b.weapon, 34.0)
			b.weapon = "")
	b.tw = tw


## Beaten in a munus, with the crowd against them: they sink to their knees
## and appeal, the weapon thrown down; the crowd calls for their death
## ("Iugula!"), and they fall as the killed do.
func _iugula(b: Body) -> void:
	if b.dead:
		return
	b.dead = true
	b.stunned = 0.0
	if b.tw != null and b.tw.is_valid():
		b.tw.kill()
	if b.rtw != null and b.rtw.is_valid():
		b.rtw.kill()
	_say(b, "Iugula!", Color("#ff8a6a"), 18)
	var tw := _tween()
	_parallel(tw, b, {"recoil": 18.0, "lunge": 0.0, "fall": 0.0}, 0.35, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_parallel(tw.parallel(), b, _out_pose("missio"), 0.4)
	tw.tween_callback(func():
		_drop(b, b.weapon, 34.0)
		b.weapon = "")
	tw.tween_interval(0.3)
	_parallel(tw, b, {"fall": 1.0, "recoil": 22.0}, 0.5, Tween.TRANS_QUAD, Tween.EASE_IN)
	_parallel(tw.parallel(), b, _dead_pose(), 0.4)
	tw.tween_callback(func():
		Sfx.play("fall", 0.0, 0.03)
		_shake = maxf(_shake, 9.0)
		_buzz(50)
		_dust(b)
		_pools.append({"who": b.side, "r": 0.0, "grow": 30.0}))
	b.tw = tw


func _kill(b: Body, label: String) -> void:
	if b.dead:
		return
	if b.mounted > 0.0:
		_dismount(b)
	b.dead = true
	b.stunned = 0.0
	if b.tw != null and b.tw.is_valid():
		b.tw.kill()
	if b.rtw != null and b.rtw.is_valid():
		b.rtw.kill()
	if label != "":
		_say(b, label, Color("#ff8a6a"), 16)
	var tw := _tween()
	_parallel(tw, b, {"fall": 1.0, "recoil": 22.0, "lunge": 0.0}, 0.55, Tween.TRANS_QUAD, Tween.EASE_IN)
	_parallel(tw.parallel(), b, _dead_pose(), 0.4)
	tw.tween_callback(func():
		Sfx.play("fall", 0.0, 0.03)
		_shake = maxf(_shake, 9.0)
		_buzz(50)
		_dust(b)
		_pools.append({"who": b.side, "r": 0.0, "grow": 30.0})
		# The weapon falls from the hand, and lies there.
		_drop(b, b.weapon, 50.0)
		b.weapon = "")
	b.tw = tw


func _anim_move_event(e: Dictionary, delay: float) -> void:
	var kind: String = e["kind"]
	if kind == "contest":
		var w: Body = _bodies[e["winner"]]
		_after(delay + 0.3, func(): _say(w, "Wins the footwork", Color("#d8d0c0"), 12))
	elif kind == "slip":
		var s: Body = _bodies[e["who"]]
		_after(delay + 0.3, func(): _say(s, "Slips inside", Color("#d8d0c0"), 12))
	elif not e.get("ok", true):
		var b: Body = _bodies[e["who"]]
		if kind == "escape":
			_after(delay + 0.3, func(): _say(b, "Held in the clinch", Color("#d8d0c0"), 12))
		elif kind == "stopped":
			_after(delay + 0.3, func(): _say(b, "Rush stopped", Color("#d8d0c0"), 12))
		else:
			_after(delay + 0.3, func(): _say(b, "Stumbles", Color("#d8d0c0"), 12))
		var dir := 1.0 if kind == "advance" or kind == "stopped" else -1.0
		var tw := _tween()
		tw.tween_interval(delay + 0.28)
		tw.tween_property(b, "recoil", -10.0 * dir, 0.1)
		tw.tween_property(b, "recoil", 0.0, 0.16)


# --- Effects --------------------------------------------------------------

func _blood(at: Vector2, dir: Vector2, n: int) -> void:
	var s := _s()
	for i in mini(n, 40):
		var v := dir.rotated(_rng.randf_range(-0.9, 0.5)) * _rng.randf_range(60, 260)
		v.y -= _rng.randf_range(40, 180)
		_parts.append({"kind": "blood", "pos": at, "vel": v * s, "life": 1.6, "t": 0.0,
			"size": _rng.randf_range(1.6, 3.6) * s, "color": BLOOD.lerp(BLOOD_DARK, _rng.randf())})


func _sparks(at: Vector2, dir: Vector2, n: int) -> void:
	var s := _s()
	for i in n:
		var v := dir.rotated(_rng.randf_range(-1.3, 1.3)) * _rng.randf_range(120, 340)
		v.y -= _rng.randf_range(0, 120)
		_parts.append({"kind": "spark", "pos": at, "vel": v * s, "life": _rng.randf_range(0.15, 0.35), "t": 0.0,
			"color": Color("#fff2b0").lerp(Color("#ffb347"), _rng.randf())})


func _dust(b: Body) -> void:
	var s := _s()
	var feet := _to_screen(b, Vector2.ZERO)
	for i in 6:
		_parts.append({"kind": "dust", "pos": feet + Vector2(_rng.randf_range(-14, 14), -2) * s,
			"vel": Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-30, -8)) * s, "life": 0.6, "t": 0.0,
			"size": _rng.randf_range(4, 8) * s})


## glyph: a signature effect's key, whose badge (ItemIcon.draw_badge, ringed
## in ring) goes before the words, as on the item's picture in the shop.
func _say(b: Body, text: String, color: Color, size: int, lift := 0.0, glyph := "", ring := GOLD) -> void:
	var head := _to_screen(b, _skeleton(b)["head"])
	# Where it starts on screen: over the head (lift: higher), clear of every
	# text still showing there. Above this fighter's own while the stage has
	# room (a bleeding cut that knocks them down says both); else beside,
	# out on this fighter's side: up close the other's words cross over this
	# one's head, and the top of a short stage (a phone's, or zoomed in)
	# holds a line or two ("Found a gap!" printed over "Thrown!").
	# (At least 22 px apart: text keeps its size on a phone's small stage.)
	var gap := 22.0 * maxf(1.0, _s())
	var half := _text_half(text, size, glyph)
	var top := _text_top(size)
	var other = _bodies.get("a" if b.side == "b" else "b")
	var away := 0.0 if other == null else signf(head.x - _to_screen(other, _skeleton(other)["head"]).x)
	if away == 0.0:
		away = 1.0 if b.side == "b" else -1.0
	var me := _cam * (head + Vector2(0, -30.0 - lift) * _s())
	me.y = maxf(me.y, top)
	var life := 1.6 if glyph != "" else 1.3
	var climb := 26.0 * _s() / life  # px a second, as _draw_text rises it
	# Apart now, and still when the other stops counting (0.9 s old): one
	# rising into another held at the top comes closer ("Missio!" into "The
	# crowd roars!"). Up only if that keeps them apart then too.
	# (Every move is one way, up or out, so this ends. A hair under the gap:
	# a text moved to exactly one gap away can come out a rounding error
	# short of it, and was moved again to the same place, for ever.)
	for _i in 8:
		var moved := false
		for t in _texts:
			if not t.has("who") or t["t"] >= 0.9:
				continue
			var them := _text_at(t)
			var room := float(t.get("half", 40.0)) + half + 6.0
			if absf(them.x - me.x) >= room - 0.01:
				continue
			var ahead := 0.9 - float(t["t"])
			var later := _text_at(t, ahead).y
			var near := absf(them.y - me.y) < gap - 0.01
			if not near and absf(later - maxf(me.y - climb * ahead, top)) >= gap - 0.01:
				continue
			var up := them.y - gap
			if t["who"] == b.side and near and up >= top and later - maxf(up - climb * ahead, top) >= gap - 0.01:
				me.y = up
			else:
				me.x = them.x + away * room
			moved = true
		if not moved:
			break
	_texts.append({"who": b.side, "text": text, "pos": _cam.affine_inverse() * me, "t": 0.0, "half": half,
		"life": life, "color": color, "size": size, "rise": 26.0, "glyph": glyph, "ring": ring})


## Half the width a callout is drawn at (_draw_text), its badge and all.
func _text_half(text: String, size: int, glyph: String) -> float:
	var px := int(size * maxf(1.0, _s()))
	var lead := px * 1.5 + 5.0 if glyph != "" else 0.0
	return (_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + lead) * 0.5


## The highest a callout's baseline goes (_draw_text): its size below the top.
func _text_top(size: int) -> float:
	return int(size * maxf(1.0, _s())) * 1.15 + 2.0


## Where a callout's middle is on screen (_draw_text), now or `ahead`
## seconds on: through the camera, risen, and held under the top.
func _text_at(t: Dictionary, ahead := 0.0) -> Vector2:
	var f := (float(t["t"]) + ahead) / float(t["life"])
	var p: Vector2 = _cam * Vector2(t["pos"]) + Vector2(0, -float(t["rise"]) * f * _s())
	return Vector2(p.x, maxf(p.y, _text_top(int(t["size"]))))


## The ring of an effect's badge: the tier color of the item it came from.
func _ring(id: String) -> Color:
	return ItemIcon.tier_color(GameData.item(id)) if GameData.items().has(id) else GOLD


func _float_num(at: Vector2, text: String, color: Color, size: int) -> void:
	_texts.append({"text": text, "pos": at + Vector2(_rng.randf_range(-8, 8), -8) * _s(), "t": 0.0, "life": 1.0,
		"color": color, "size": size, "rise": 60.0, "pop": true})


func _process(delta: float) -> void:
	if _slow_left > 0.0:
		_slow_left -= delta
		if _slow_left <= 0.0:
			_slow = 1.0
			_apply_time_scale()
	var dt := delta * _speed * _slow
	_time += dt
	var s := _s()
	var ground := size.y * GROUND
	_punch = maxf(0.0, _punch - delta * 0.12)
	_update_camera(delta * _speed)
	var raining: bool = _scene.get("rain", false)
	for i in _flakes.size():
		var f: Vector3 = _flakes[i]
		if raining:
			f.y += delta * 1.1 * f.z
			f.x -= delta * 0.12 * f.z
		else:
			f.y += delta * 0.09 * f.z
			f.x += sin(_time * 1.3 + f.z * 9.0) * delta * 0.01
		if f.y > 1.0:
			f.y -= 1.0
			f.x = fposmod(f.x + 0.37, 1.0)
		_flakes[i] = f
	for b in _bodies.values():
		if b.trailing and b.weapon != "":
			var sk := _skeleton(b)
			var k := _kind(b.weapon)
			var reach := 84.0 if k in LONG else _reach_of(b.weapon, k)
			var tip: Vector2 = sk["hand"] + sk["wdir"] * reach
			b.trail.append([_to_screen(b, sk["hand"]), _to_screen(b, tip)])
			if b.trail.size() > 7:
				b.trail.pop_front()
		elif not b.trail.is_empty():
			b.trail.pop_front()
		if b.stride > 0.0:
			b.walk += dt * 16.0
		if b.stunned > 0.0:
			b.stunned = maxf(0.0, b.stunned - dt)
		# Deep wounds drip, and the ground keeps it (pools, below).
		var deep := ""
		for loc in b.wounds:
			if int(b.wounds[loc]) >= 2:
				deep = loc
		if not b.dead and deep != "" and _rng.randf() < dt * 0.8:
			var wp := _to_screen(b, _loc_point(b, deep))
			_parts.append({"kind": "blood", "pos": wp, "vel": Vector2(_rng.randf_range(-6, 6), 20) * s, "life": 1.4, "t": 0.0,
				"size": 1.5 * s, "color": BLOOD_DARK})
		if b.low and not b.dead and _rng.randf() < dt * 1.5:
			var p := _to_screen(b, _loc_point(b, "torso"))
			_parts.append({"kind": "blood", "pos": p, "vel": Vector2(_rng.randf_range(-10, 10), 10) * s, "life": 1.0, "t": 0.0,
				"size": 1.8 * s, "color": BLOOD})
		if b.tired and not b.dead and _rng.randf() < dt * 2.0:
			var hp := _to_screen(b, _skeleton(b)["head"])
			_parts.append({"kind": "sweat", "pos": hp + Vector2(_rng.randf_range(-6, 6), -4) * s,
				"vel": Vector2(_rng.randf_range(-30, 30), -50) * s, "life": 0.7, "t": 0.0})
	var keep: Array = []
	for p in _parts:
		p["t"] += dt
		if p["t"] >= p["life"]:
			continue
		match p["kind"]:
			"blood", "sweat":
				p["vel"].y += 900.0 * s * dt
			"spark":
				p["vel"].y += 500.0 * s * dt
			"smoke", "dust":
				p["vel"] *= 1.0 - 1.5 * dt
		p["pos"] += p["vel"] * dt
		if p["kind"] == "blood" and p["pos"].y >= ground:
			if _pools.size() < 160:
				_pools.append({"x": p["pos"].x, "r": p["size"] * 1.6, "grow": 0.0})
			continue
		keep.append(p)
	_parts = keep
	var live: Array = []
	for sh in _shots:
		sh["t"] += dt
		if sh["t"] >= sh["dur"]:
			sh["on_hit"].call()
			# A missile that missed sticks in the ground where it fell.
			if sh.get("miss", false) and sh["kind"] in ["bow", "crossbow", "javelin"] and _litter.size() < LITTER_MAX:
				_litter.append({"kind": "stuck", "k": sh["kind"], "x": float(sh["to"].x), "facing": float(sh["facing"]),
					"ang": _rng.randf_range(0.35, 0.7)})
			continue
		live.append(sh)
	_shots = live
	_texts = _texts.filter(func(t):
		t["t"] += dt
		return t["t"] < t["life"])
	for p in _pools:
		if p.has("who") and p["r"] < p["grow"]:
			p["r"] = minf(p["grow"], p["r"] + dt * 20.0)
	_shake = 0.0 if Settings.reduced_motion() else maxf(0.0, _shake - dt * 30.0)
	if _idle and _solo and _time >= _idle_next and not _bodies.is_empty():
		_flourish()
	if not _banner.is_empty():
		_banner["t"] += delta
	queue_redraw()


## Frames both fighters: zooms in as they close, centers between them. The
## framing follows the range (steady through lunges); on top of that, both
## bodies always stay in the frame, knocked back or fallen, pulling the
## camera back past the stage's own width if it has to.
func _update_camera(dt: float) -> void:
	if _bodies.is_empty() or size.x < 10:
		return
	var s := _s()
	var w := size.x
	if _solo:
		_zoom = 2.1
		_cx = w * 0.5 + 10.0 * s * _bodies["a"].facing
		_cam = _cam_for(_zoom, _cx)
		_cam_set = true
		return
	# The farther of where they stand and the range they are about to move
	# to, so it starts pulling back before they part.
	var xa := w * 0.5 - _half(minf(_bodies["a"].band, float(_band))) * s
	var xb := w * 0.5 + _half(minf(_bodies["b"].band, float(_band))) * s
	var span := absf(xb - xa) + 240.0 * s
	var ea := _extent(_bodies["a"])
	var eb := _extent(_bodies["b"])
	var lo := minf(ea.x, eb.x)
	var hi := maxf(ea.y, eb.y)
	var pad := CAM_PAD * s
	# Closest the camera may be with everyone in: with room to spare as the
	# aim, with none as the limit.
	var z_fit := w / (hi - lo + pad * 2.0)
	var z_hard := w / (hi - lo)
	var z_t := clampf(minf(clampf(w * 0.92 / span, 1.0, MAX_ZOOM) * (1.0 + _punch), z_fit), MIN_ZOOM, MAX_ZOOM * 1.2)
	var cx_t := (xa + xb) * 0.5
	if not _cam_set:
		_zoom = z_t
		_cx = cx_t
		_cam_set = true
	else:
		var k := 1.0 - exp(-dt * (CAM_RATE_OUT if z_t < _zoom else CAM_RATE))
		_zoom = lerpf(_zoom, z_t, k)
		_cx = lerpf(_cx, cx_t, 1.0 - exp(-dt * CAM_RATE))
	_zoom = maxf(MIN_ZOOM, minf(_zoom, z_hard))
	var half_view := w * 0.5 / _zoom
	if half_view <= w * 0.5:
		_cx = clampf(_cx, half_view, w - half_view)
	# Then whatever it takes to keep both in view.
	var c_min := hi + pad - half_view
	var c_max := lo - pad + half_view
	_cx = clampf(_cx, c_min, c_max) if c_min <= c_max else (lo + hi) * 0.5
	_cam = _cam_for(_zoom, _cx)


## The stretch of ground (world x, [left, right]) a body takes up: its feet
## out to its head and arms, and behind it, as it falls, the length it lies.
func _extent(b: Body) -> Vector2:
	var s := _s()
	var x := _xform(b).origin.x
	var back := (32.0 + 78.0 * b.fall) * s
	var front := 40.0 * s
	return Vector2(x - back, x + front) if b.facing > 0.0 else Vector2(x - front, x + back)


## World to screen at zoom z centered on world x cx. The ground line drops
## a little as it zooms so heads stay clear of the bars at the top.
func _cam_for(z: float, cx: float) -> Transform2D:
	var s := _s()
	var gy := size.y * GROUND
	var anchor := Vector2(size.x * 0.5, gy + 16.0 * s * clampf(z - 1.0, 0.0, MAX_ZOOM - 1.0) / (MAX_ZOOM - 1.0))
	return Transform2D(0, Vector2(z, z), 0, anchor - Vector2(cx, gy) * z)


# --- Geometry ---------------------------------------------------------------

func _s() -> float:
	return maxf(0.2, size.y / BASE_H)


## Half the gap between the fighters at a (fractional) band, design units.
func _half(band: float) -> float:
	var far := maxf(140.0, (size.x / _s()) * 0.5 - 70.0)
	var vals := [far, BAND_HALF[1], BAND_HALF[2], BAND_HALF[3]]
	var i := clampi(floori(band), 0, 3)
	var f := band - i
	if i >= 3:
		return vals[3]
	return lerpf(vals[i], vals[i + 1], f)


func _xform(b: Body) -> Transform2D:
	var s := _s()
	if _portrait:
		# Frames the head (body-local y -97) down to the chest.
		var k := size.y / 56.0
		return Transform2D(0, Vector2(k, k), 0, Vector2(size.x * 0.5 + 1.0 * k, size.y * 0.5 + 90.0 * k))
	var x := size.x * 0.5 - b.facing * (_half(b.band) - b.lunge + b.recoil) * s
	if _solo:
		x = size.x * 0.5
	# In the saddle: the hip on the horse's back (_draw_horse).
	var base := Vector2(x, size.y * GROUND - HORSE_SEAT * b.mounted * s)
	return Transform2D(-b.facing * b.fall * 1.45, Vector2(b.facing * s, s), 0.0, base)


func _to_screen(b: Body, local: Vector2) -> Vector2:
	return _xform(b) * local


## The body's key points in local units.
func _skeleton(b: Body) -> Dictionary:
	var cr := b.crouch
	var sw := sin(b.walk) * b.stride
	var hip := Vector2(-2, -50 + cr * 12)
	if not b.dead or b.out != "":
		# Breathing at rest, a bob in the stride.
		hip.y += sin(_time * (3.4 if b.tired else 2.2) + (0.0 if b.side == "a" else 1.7)) * (1.4 if b.tired else 0.7) * (1.0 - b.stride)
		hip.y -= absf(sin(b.walk)) * 2.5 * b.stride
	var up := Vector2(0, -1).rotated(b.lean + b.dodge + (sin(_time * 18.0) * 0.08 if b.stunned > 0 else 0.0))
	var side := up.rotated(PI / 2)
	var shoulder := hip + up * 33
	var head := hip + up * 47
	var hand := shoulder + Vector2.from_angle(b.arm) * (26.0 + b.extend * 8.0)
	var elbow := (shoulder + hand) * 0.5 + Vector2(0, 5).rotated(b.lean)
	var wdir := Vector2.from_angle(b.arm + b.tilt)
	var shield := shoulder + side * 3 + up * -16 + Vector2(15 + b.shield_up * 4, 0) + up * (b.shield_up * 12)
	var off_hand: Vector2
	var k := _kind(b.weapon)
	if b.gear.has("shield") and b.shields != 0 and (not b.dead or b.out != ""):
		off_hand = shield + Vector2(-4, 4)
	elif k in LONG or k in ["bow", "crossbow", "gun"]:
		off_hand = hand + wdir * (22.0 if k in LONG else 14.0)
		if k == "bow":
			off_hand = hand
	else:
		off_hand = shoulder + Vector2.from_angle(b.off_arm) * 24
	var ff := Vector2(13 + sw * 9, -maxf(0, sin(b.walk)) * 4 * b.stride)
	var bf := Vector2(-13 - sw * 9, -maxf(0, -sin(b.walk)) * 4 * b.stride)
	return {"hip": hip, "up": up, "side": side, "shoulder": shoulder, "head": head, "hand": hand, "elbow": elbow,
		"wdir": wdir, "shield": shield, "off_hand": off_hand, "ff": ff, "bf": bf}


func _loc_point(b: Body, loc: String) -> Vector2:
	var sk := _skeleton(b)
	match loc:
		"head":
			return sk["head"]
		"arms":
			return sk["elbow"]
		"legs":
			return (sk["hip"] + sk["ff"]) * 0.5
	return sk["hip"] + sk["up"] * 18


# --- Drawing ------------------------------------------------------------------

func _col(c: Color) -> Color:
	return c.lerp(_flash_col, _flash_now) if _flash_now > 0.0 else c


func _draw() -> void:
	var w := size.x
	var h := size.y
	if not _item.is_empty():
		if w >= 4 and h >= 4:
			_draw_item()
		return
	if w < 10 or h < 10:
		return
	if _portrait:
		if not _bodies.is_empty():
			_draw_body(_bodies["a"], Transform2D.IDENTITY)
		return
	var shake := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake if _shake > 0.0 else Vector2.ZERO
	# Again, without moving on: the tweens have moved the bodies since
	# _process, and this keeps them in the frame it draws.
	_update_camera(0.0)
	var cam := Transform2D(0, shake) * _cam
	if not _bare:
		_draw_backdrop(w, h, cam)
	draw_set_transform_matrix(cam)
	for p in _pools:
		_draw_pool(p)
	for l in _litter:
		_draw_litter(l, cam)
	draw_set_transform_matrix(cam)
	if _bodies.is_empty() or _no_body:
		return
	var order: Array = ["a", "b"]
	if _solo:
		order = ["a"]
	elif _bodies["b"].dead and not _bodies["a"].dead:
		order = ["b", "a"]
	for side in order:
		_draw_trail(_bodies[side], cam)
		if _bodies[side].mounted > 0.01:
			_draw_horse(_bodies[side], cam)
		_draw_body(_bodies[side], cam)
	draw_set_transform_matrix(cam)
	for sh in _shots:
		_draw_shot(sh)
	for p in _parts:
		_draw_part(p)
	draw_set_transform(Vector2.ZERO)
	if not _solo:
		_draw_range(w, h)
	if _scene.get("rain", false):
		for f in _flakes:
			var p := Vector2(fposmod(f.x, 1.0) * w, f.y * h)
			draw_line(p, p + Vector2(3.0, -14.0) * f.z * _s(), Color(0.85, 0.9, 1.0, 0.35), 1.0)
	else:
		for f in _flakes:
			draw_circle(Vector2(f.x * w, f.y * h), 1.2 * f.z * _s(), Color(1, 1, 1, 0.8))
	for t in _texts:
		_draw_text(t)
	if not _banner.is_empty():
		_draw_banner(w, h)


func _draw_backdrop(w: float, h: float, cam: Transform2D) -> void:
	var sc := _scene
	var gy := h * GROUND
	var s := _s()
	# Sky, sun or moon and stars stay put; the hills move a little with the
	# camera (parallax); the ground moves with it.
	draw_set_transform(Vector2.ZERO)
	var sky_top := Color(sc["sky_top"])
	var sky_low := Color(sc["sky_low"])
	draw_polygon(PackedVector2Array([Vector2(-20, -20), Vector2(w + 20, -20), Vector2(w + 20, h + 20), Vector2(-20, h + 20)]),
		PackedColorArray([sky_top, sky_top, sky_low, sky_low]))
	if sc.get("stars", false):
		for i in 60:
			var p := Vector2(fposmod(i * 97.31, w), fposmod(i * 53.77, gy * 0.75))
			draw_circle(p, 1.1 * s, Color(1, 1, 1, 0.35 + 0.35 * sin(_time * 1.7 + i)))
	var sun_c := Color(sc["sun"])
	var sun_at := Vector2(sc["sun_at"][0] * w, sc["sun_at"][1] * h)
	if sc["sun_r"] > 0.0:
		draw_circle(sun_at, h * sc["sun_r"] * 1.6, Color(sun_c, 0.12))
		draw_circle(sun_at, h * sc["sun_r"], Color(sun_c, 0.92))
	if sc.get("moon", false):
		draw_circle(sun_at + Vector2(h * 0.025, -h * 0.012), h * sc["sun_r"] * 0.85, sky_top.lerp(sky_low, 0.15))
	var zp := 1.0 + (_zoom - 1.0) * 0.35
	var par := _cam_for(zp, lerpf(w * 0.5, _cx, 0.35))
	draw_set_transform_matrix(Transform2D(0, cam.origin - _cam.origin) * par)
	if sc.get("trees", false):
		_trees(w, h, gy, 0.42, Color(sc["hills"][0]), 0.0)
		_trees(w, h, gy, 0.3, Color(sc["hills"][1]), 1.7)
	elif sc.get("peaks", false):
		_peaks(w, h, gy, 0.55, Color(sc["hills"][0]), 0.0, true)
		_hills(w, h, gy, 0.2, 1.7, Color(sc["hills"][1]), 1.1)
	elif sc.get("flat", false):
		_hills(w, h, gy, 0.1, 0.8, Color(sc["hills"][0]), 0.4)
		_hills(w, h, gy, 0.05, 1.6, Color(sc["hills"][1]), 2.2)
	elif sc.has("sea"):
		_sea(w, h, gy, Color(sc["sea"]), sky_low)
		_headland(w, h, gy, Color(sc["hills"][0]), Color(sc["hills"][1]))
	else:
		_hills(w, h, gy, 0.42, 1.3, Color(sc["hills"][0]), 0.0)
		_hills(w, h, gy, 0.26, 2.1, Color(sc["hills"][1]), 2.0)
	if sc.get("haze", false):
		# Heat shimmer over the horizon.
		for i in 6:
			var y := gy - h * (0.02 + i * 0.018)
			var a := 0.06 + 0.05 * sin(_time * 2.3 + i * 1.7)
			draw_line(Vector2(-w, y + sin(_time * 3.0 + i) * 2.0), Vector2(w * 2.0, y), Color(1, 0.97, 0.85, a), 3.0 * s)
	if sc.has("river"):
		_river(w, h, gy, Color(sc["river"]), sky_low, Color(sc["hills"][1]))
	if sc.has("grass"):
		_grass_line(w, h, gy, Color(sc["grass"]))
	if sc.has("sea"):
		_gulls(w, h)
	draw_set_transform_matrix(cam)
	draw_rect(Rect2(-w, gy, w * 3, h), Color(sc["ground"]))
	draw_rect(Rect2(-w, gy, w * 3, 4.0 * s), Color(sc["edge"]))
	if sc.has("river"):
		# The ford itself: the shallows the fighters stand in, sky in them.
		for i in 6:
			var px := fmod(i * 263.0, w * 1.4) - w * 0.2
			_ellipse(Vector2(px, gy + h * (0.04 + (i % 2) * 0.05)), 70.0 * s, 6.0 * s, Color(Color(sc["river"]).lerp(sky_low, 0.3), 0.55))
	if sc.has("grass"):
		for i in 30:
			var gx := fmod(i * 131.0, w * 1.6) - w * 0.3
			var gyy := gy + h * (0.03 + (i % 4) * 0.022)
			_tuft(Vector2(gx, gyy), 7.0 * s * (0.7 + 0.1 * (i % 4)), Color(sc["grass"]), i)
	if sc.has("sea"):
		# Wet sand at the waterline, behind the fighters.
		draw_rect(Rect2(-w, gy, w * 3, 2.0 * s), Color(Color(sc["sea"]).lerp(Color(sc["ground"]), 0.5), 0.6))
	if sc.get("puddles", false):
		for i in 7:
			var px := fmod(i * 211.0, w * 1.4) - w * 0.2
			var py := gy + h * (0.06 + (i % 3) * 0.03)
			_ellipse(Vector2(px, py), 46.0 * s, 5.0 * s, Color(Color(sc["sky_low"]), 0.45))
	# Trampled earth: a few darker streaks.
	for i in 14:
		var x := fmod(i * 173.0, w * 1.4) - w * 0.2
		var y := gy + h * 0.05 + (i % 3) * h * 0.025
		draw_line(Vector2(x, y), Vector2(x + 60 * s, y), Color(sc["streak"]), 2.0)


## Mountains with snow on their tops, for the highland pass.
func _peaks(w: float, h: float, gy: float, height: float, color: Color, phase: float, caps: bool) -> void:
	var n := 7
	for i in range(-3, n + 3):
		var x := -20 + (w + 40) * (i + 0.3 * sin(i * 1.9 + phase)) / float(n)
		var ph := h * height * (0.65 + 0.35 * absf(sin(i * 2.3 + phase)))
		var half := ph * 0.85
		var top := Vector2(x, gy - ph)
		draw_colored_polygon(PackedVector2Array([Vector2(x - half, gy + 2), top, Vector2(x + half, gy + 2)]), color)
		# A shadowed flank.
		draw_colored_polygon(PackedVector2Array([top, Vector2(x + half, gy + 2), Vector2(x + half * 0.25, gy + 2)]), color.darkened(0.12))
		if caps:
			var k := 0.28
			draw_colored_polygon(PackedVector2Array([top, top + Vector2(half * k, ph * k), top + Vector2(half * k * 0.3, ph * k * 0.8),
				top + Vector2(-half * k * 0.2, ph * k * 0.95), top + Vector2(-half * k, ph * k)]), Color("#eef2f6"))


## Calm sea to the horizon, catching the light, for the coast.
func _sea(w: float, h: float, gy: float, sea: Color, sky_low: Color) -> void:
	var horizon := gy - h * 0.13
	draw_polygon(PackedVector2Array([Vector2(-w, horizon), Vector2(w * 2, horizon), Vector2(w * 2, gy + 4), Vector2(-w, gy + 4)]),
		PackedColorArray([sea.lerp(sky_low, 0.35), sea.lerp(sky_low, 0.35), sea, sea]))
	for i in 18:
		var y := horizon + (gy - horizon) * fposmod(i * 0.37, 1.0)
		var x := fposmod(i * 211.0 + _time * 6.0 * (1.0 + (i % 3)), w * 1.4) - w * 0.2
		var len := 18.0 + 30.0 * (y - horizon) / (gy - horizon)
		draw_line(Vector2(x, y), Vector2(x + len, y), Color(1, 1, 1, 0.18 + 0.12 * sin(_time * 1.5 + i)), 1.5)


## A headland running out into the sea at the left.
func _headland(w: float, h: float, gy: float, near: Color, far: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-w, gy + 2), Vector2(-w, gy - h * 0.2), Vector2(w * 0.05, gy - h * 0.24),
		Vector2(w * 0.2, gy - h * 0.16), Vector2(w * 0.3, gy - h * 0.06), Vector2(w * 0.36, gy + 2)]), far)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.78, gy + 2), Vector2(w * 0.88, gy - h * 0.07), Vector2(w * 1.05, gy - h * 0.1),
		Vector2(w * 2, gy - h * 0.1), Vector2(w * 2, gy + 2)]), near)


## Gulls wheeling over the coast: small Vs drifting across the sky.
func _gulls(w: float, h: float) -> void:
	for i in 4:
		var x := fposmod(i * 0.29 + _time * 0.015 * (1.0 + i * 0.3), 1.2) * w - w * 0.1
		var y := h * (0.18 + 0.06 * i) + sin(_time * 0.8 + i) * h * 0.02
		var flap := 0.4 + 0.3 * sin(_time * 6.0 + i * 1.3)
		var r := h * 0.012
		draw_polyline(PackedVector2Array([Vector2(x - r * 1.6, y - r * flap), Vector2(x, y), Vector2(x + r * 1.6, y - r * flap)]),
			Color(0.25, 0.27, 0.3, 0.8), 1.5)


## A river across the field behind the fighters, with a reedy far bank.
func _river(w: float, h: float, gy: float, water: Color, sky_low: Color, bank: Color) -> void:
	var top := gy - h * 0.05
	draw_polygon(PackedVector2Array([Vector2(-w, top), Vector2(w * 2, top), Vector2(w * 2, gy + 4), Vector2(-w, gy + 4)]),
		PackedColorArray([water.lerp(sky_low, 0.25), water.lerp(sky_low, 0.25), water, water]))
	for i in 14:
		var y := top + (gy - top) * fposmod(i * 0.41, 1.0)
		var x := fposmod(i * 173.0 + _time * 22.0, w * 1.4) - w * 0.2
		draw_line(Vector2(x, y), Vector2(x + 26.0, y), Color(1, 1, 1, 0.25), 1.5)
	for i in 26:
		var x := fposmod(i * 97.0, w * 1.4) - w * 0.2
		var rh := h * (0.025 + 0.015 * sin(i * 2.1))
		var sway := sin(_time * 1.6 + i) * rh * 0.15
		draw_line(Vector2(x, top + 1), Vector2(x + sway, top - rh), bank, 1.5)


## Tall grass along the horizon, swaying, for the steppe.
func _grass_line(w: float, h: float, gy: float, color: Color) -> void:
	for i in 70:
		var x := fposmod(i * 37.0, w * 1.4) - w * 0.2
		var gh := h * (0.02 + 0.012 * sin(i * 1.7))
		var sway := sin(_time * 1.2 + i * 0.4) * gh * 0.4
		draw_line(Vector2(x, gy + 1), Vector2(x + sway, gy - gh), color, 1.5)


## A clump of grass on the ground.
func _tuft(at: Vector2, size_px: float, color: Color, i: int) -> void:
	var sway := sin(_time * 1.3 + i) * size_px * 0.25
	for k in 3:
		var dx := (k - 1) * size_px * 0.35
		draw_line(at + Vector2(dx * 0.3, 0), at + Vector2(dx + sway, -size_px * (0.8 + 0.2 * (k % 2))), color, 1.5)


## A row of pine silhouettes standing on a low ridge, for the forest.
func _trees(w: float, h: float, gy: float, height: float, color: Color, phase: float) -> void:
	_hills(w, h, gy, height * 0.35, 1.0, color, phase)
	var n := 22
	# Past both edges too, for when the camera pulls back.
	for i in range(-8, n + 8):
		var x := -20 + (w + 40) * (i + 0.5 * fposmod(phase, 1.0)) / float(n)
		var th := h * height * (0.7 + 0.3 * sin(i * 2.7 + phase * 3.0))
		var base := gy - h * height * 0.2
		var tw := th * 0.28
		draw_colored_polygon(PackedVector2Array([Vector2(x - tw, base), Vector2(x, base - th), Vector2(x + tw, base)]), color)


func _hills(w: float, h: float, gy: float, height: float, freq: float, color: Color, phase: float) -> void:
	var pts := PackedVector2Array()
	var n := 28
	# Past both edges too, for when the camera pulls back.
	var extra := 10
	var step := (w + 40) / float(n)
	pts.append(Vector2(-20 - step * extra, gy + h * 0.3))
	for i in range(-extra, n + extra + 1):
		var x := -20 + step * i
		var y := gy - h * height * (0.55 + 0.25 * sin(i * freq * 0.35 + phase) + 0.12 * sin(i * freq * 0.9 + phase * 2.0))
		pts.append(Vector2(x, y))
	pts.append(Vector2(w + 20 + step * extra, gy + h * 0.3))
	draw_colored_polygon(pts, color)


func _draw_pool(p: Dictionary) -> void:
	var s := _s()
	var gy := size.y * GROUND
	var x: float
	if p.has("who"):
		var b: Body = _bodies[p["who"]]
		x = _to_screen(b, Vector2(-30, 0)).x
		x = clampf(x, -size.x * 0.5, size.x * 1.5)
		_ellipse(Vector2(x, gy + 3 * s), p["r"] * s * 1.6, p["r"] * s * 0.22, Color(BLOOD_DARK, 0.85))
	else:
		_ellipse(Vector2(p["x"], gy + 2 * s), p["r"], p["r"] * 0.3, Color(BLOOD_DARK, 0.7))


func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw_range(w: float, h: float) -> void:
	var s := _s()
	var gy := h - 26 * s
	var xa := (_cam * _to_screen(_bodies["a"], Vector2.ZERO)).x
	var xb := (_cam * _to_screen(_bodies["b"], Vector2.ZERO)).x
	if _bodies["a"].fall > 0.0 or _bodies["b"].fall > 0.0:
		return
	var col := Color(1, 1, 1, 0.35)
	draw_line(Vector2(xa, gy), Vector2(xb, gy), col, 1.5)
	draw_line(Vector2(xa, gy - 5 * s), Vector2(xa, gy + 5 * s), col, 1.5)
	draw_line(Vector2(xb, gy - 5 * s), Vector2(xb, gy + 5 * s), col, 1.5)
	var label: String = String(_band_labels[clampi(_band, 0, 3)]).to_upper() if not _band_labels.is_empty() else ""
	var fs := int(11 * s + 2)
	var tw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var mid := Vector2((xa + xb) * 0.5 - tw * 0.5, gy + fs + 3 * s)
	draw_style_box(UiTheme.box(Color(0, 0, 0, 0.38), Color.TRANSPARENT, int(fs * 0.6), 0, 0, 0),
		Rect2(mid + Vector2(-8 * s, -fs * 0.95), Vector2(tw + 16 * s, fs * 1.3)))
	draw_string_outline(_font, mid, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.5))
	draw_string(_font, mid, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.8))


func _limb(a: Vector2, b: Vector2, c: Vector2, width: float, color: Color) -> void:
	draw_polyline(PackedVector2Array([a, b, c]), OUTLINE, width + 3.0)
	draw_circle(a, (width + 3.0) * 0.5, OUTLINE)
	draw_circle(c, (width + 3.0) * 0.5, OUTLINE)
	draw_polyline(PackedVector2Array([a, b, c]), _col(color), width)
	draw_circle(a, width * 0.5, _col(color))
	draw_circle(b, width * 0.5, _col(color))
	draw_circle(c, width * 0.5, _col(color))


func _poly(pts: PackedVector2Array, color: Color, outline := true) -> void:
	draw_colored_polygon(pts, _col(color))
	if outline:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, OUTLINE, 1.6)


func _quad(a: Vector2, b: Vector2, half_a: float, half_b: float) -> PackedVector2Array:
	var n := (b - a).normalized().rotated(PI / 2)
	return PackedVector2Array([a + n * half_a, b + n * half_b, b - n * half_b, a - n * half_a])


## A pale ribbon behind a swing: triangles, which never fail to draw.
func _draw_trail(b: Body, cam: Transform2D) -> void:
	var n := b.trail.size()
	if n < 2:
		return
	draw_set_transform_matrix(cam)
	for i in range(1, n):
		var a: Array = b.trail[i - 1]
		var c: Array = b.trail[i]
		var col := Color(1, 1, 1, 0.32 * i / float(n))
		var cols := PackedColorArray([col, col, col])
		draw_primitive(PackedVector2Array([a[0], a[1], c[1]]), cols, PackedVector2Array())
		draw_primitive(PackedVector2Array([a[0], c[1], c[0]]), cols, PackedVector2Array())


func _draw_body(b: Body, cam: Transform2D) -> void:
	var xf := cam * _xform(b)
	draw_set_transform_matrix(xf)
	_flash_now = b.flash
	_flash_col = b.flash_color
	var sk := _skeleton(b)
	var skin: Color = SKIN.get(b.warrior, Color("#d8a87c"))
	var tunic: Color = UiTheme.WARRIOR_COLORS.get(b.warrior, Color("#777777"))
	var dark := tunic.darkened(0.35)
	var hip: Vector2 = sk["hip"]
	var up: Vector2 = sk["up"]
	var side: Vector2 = sk["side"]
	var shoulder: Vector2 = sk["shoulder"]
	var torso_id: String = b.gear.get("torso", "")
	var jaguar := torso_id == "jaguar-tlahuiztli"

	# Shadow and a ring in the side's color, so mirror matches read: on the
	# ground, under a rider's horse too.
	var ground := Vector2(0, HORSE_SEAT * b.mounted)
	_ellipse(Vector2(0, 1) + ground, 22, 4, Color(0, 0, 0, 0.3))
	if b.fall < 0.5:
		var ring := Ui.c("side_a" if b.side == "a" else "side_b").lightened(0.25)
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			pts.append(ground + Vector2(cos(a) * 24, 2 + sin(a) * 5))
		draw_polyline(pts, Color(ring, 0.9), 2.5)

	# Far arm (behind the body).
	var off_hand: Vector2 = sk["off_hand"]
	var off_elbow := (shoulder + off_hand) * 0.5 + Vector2(-3, 6)
	_limb(shoulder - side * 2, off_elbow, off_hand, 6.0, _sleeve(b, tunic).darkened(0.25))

	# Legs.
	var leg_col := _leg_color(b, skin)
	var bare: bool = LEGWEAR.get(b.warrior, ["", false])[1] and not jaguar
	for foot in [sk["bf"], sk["ff"]]:
		var front: bool = foot == sk["ff"]
		if b.mounted > 0.0:
			# In the saddle: the far leg is behind the horse, the near one
			# bent down its flank to the stirrup.
			if not front and b.mounted > 0.5:
				continue
			foot = foot.lerp(Vector2(6, -22), b.mounted)
		var knee: Vector2 = (hip + foot) * 0.5 + Vector2(4 + b.crouch * 8 + 8 * b.mounted, 0)
		var c := leg_col if front else leg_col.darkened(0.2)
		if jaguar:
			c = Color("#d9a531") if front else Color("#b8881f")
		_limb(hip, knee, foot + Vector2(0, -3), 7.5, c)
		var greave := _shin_color(b)
		if greave != Color.TRANSPARENT:
			_limb(knee, (knee + foot) * 0.5, foot + Vector2(0, -4), 8.0, greave if front else greave.darkened(0.2))
		# Foot.
		_poly(PackedVector2Array([foot + Vector2(-4, -4), foot + Vector2(7, -3), foot + Vector2(8, 0), foot + Vector2(-4, 0)]),
			Color("#2a1f18") if not bare or b.warrior == "highlander" else skin.darkened(0.15))

	# Torso and skirt.
	var waist := hip + up * 2
	var chest := shoulder
	var shamma := b.warrior == "ethiopian"  # white cotton, with a colored border
	_poly(_quad(waist - up * 10, waist, 13, 10), dark if not shamma else Color("#ddd6c4"))  # skirt / tunic hem
	if shamma:
		draw_line(waist - up * 8 - side * 12, waist - up * 8 + side * 12, _col(tunic), 2.0)
	if b.trim.a > 0:
		# Mastery: a band at the hem.
		draw_line(waist - up * 9 - side * 12.5, waist - up * 9 + side * 12.5, _col(b.trim), 2.5)
	var bare_chest: bool = b.warrior in BARE_CHEST and torso_id == ""
	_poly(_quad(waist, chest, 10, 12), skin if bare_chest else (Color("#ece6d6") if shamma else (tunic if not jaguar else Color("#d9a531"))))
	if torso_id != "":
		_draw_torso_armor(torso_id, waist, chest, up, side)
	elif jaguar:
		pass
	# Light from the front: the back of the torso in shade, a sheen in front.
	draw_colored_polygon(PackedVector2Array([waist - side * 10.5, waist - side * 3.5, chest - side * 4.5, chest - side * 12.5]),
		Color(0, 0, 0, 0.14))
	draw_colored_polygon(PackedVector2Array([waist + side * 6.5, waist + side * 9.5, chest + side * 11.5, chest + side * 8.0]),
		Color(1, 1, 1, 0.10))
	# Belt.
	draw_line(waist - side * 10, waist + side * 10, _col(Color("#3a2618")), 3.0)
	draw_rect(Rect2(waist + side * 4.5 - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), _col(Color("#b89a5a")))

	# Neck, head in profile and face, then headgear.
	var head: Vector2 = sk["head"]
	var fwd := up.rotated(PI / 2)
	_poly(_quad(shoulder + up * 1, head - up * 5 - fwd * 1, 3.8, 3.4), skin.darkened(0.12))
	var closed: bool = b.gear.get("head", "") in CLOSED_HELMS
	var shape := _head_shape(head, up, fwd, not closed)
	draw_colored_polygon(shape, _col(skin))
	var ring := shape.duplicate()
	ring.append(shape[0])
	draw_polyline(ring, OUTLINE, 2.0)
	if not closed:
		_face(head, up, fwd, HAIR.get(b.warrior, Color("#2a1d14")), skin)
	_draw_head(b, head, up)

	# Weapon, then the near arm over it.
	var hand: Vector2 = sk["hand"]
	if b.weapon != "":
		_draw_weapon(b, hand, sk["wdir"])
	_limb(shoulder + side * 1, sk["elbow"], hand, 6.5, _sleeve(b, tunic))
	var bracer := _arm_color(b)
	if bracer != Color.TRANSPARENT:
		_limb(sk["elbow"], (sk["elbow"] + hand) * 0.5, hand - (hand - sk["elbow"]).normalized() * 2, 7.0, bracer)
	draw_circle(hand, 3.6, OUTLINE)
	draw_circle(hand, 2.6, _col(skin))

	# Battle damage on armor and clothes (_mark_hit), under the shield.
	_draw_marks(b, skin)

	# Shield in front, cracked by the blows it took (in the holmgang, the
	# one in hand: the split ones are gone).
	if b.gear.has("shield") and b.shields != 0 and (not b.dead or b.out != ""):
		_draw_shield(b.gear["shield"], sk["shield"], xf, tunic)
		if b.shield_hits > 0:
			_draw_cracks(b, sk["shield"], xf)
		draw_set_transform_matrix(xf)

	# Wounds, with the blood running from them.
	for loc in b.wounds:
		var lvl: int = b.wounds[loc]
		if lvl <= 0:
			continue
		var p := _loc_point(b, loc)
		for i in lvl:
			var o := Vector2(-4 + i * 4, -3 + i * 3)
			draw_line(p + o + Vector2(-3, -3), p + o + Vector2(3, 3), Color(BLOOD, 0.95), 2.0)
			draw_line(p + o + Vector2(0, 1), p + o + Vector2(0.6, 4.0 + lvl * 3.0), Color(BLOOD_DARK, 0.8), 1.4)

	# Stunned: stars round the head.
	if b.stunned > 0.0:
		for i in 3:
			var a := _time * 6.0 + TAU * i / 3.0
			var sp := head + Vector2(cos(a) * 14, -16 + sin(a) * 4)
			_star(sp, 3.5, GOLD)
	_flash_now = 0.0


## Battle damage from a blow (_impact, and snap_to for a whole fight): a
## dent where armor turned or let it through, a rent in cloth where it hit
## unarmored, a crack in the shield that blocked it. Offsets come from the
## event, so a skipped fight shows the same marks as a watched one. A blow
## that split a shield (the holmgang) leaves the next one whole, or none.
func _mark_hit(def: Body, e: Dictionary) -> void:
	var outcome: String = e.get("outcome", "miss")
	var loc: String = e.get("loc", "torso")
	if outcome == "blocked":
		if e.get("split", false):
			def.shield_hits = 0
			def.shields = int(e.get("shieldsLeft", 0))
		elif def.gear.has("shield"):
			def.shield_hits += 1
		return
	if outcome == "miss" or int(e.get("dmg", 0)) <= 0 and outcome != "deflected":
		return
	if def.marks.size() >= 12:
		return
	var h := hash("%s:%s:%s:%s" % [e.get("t", 0), e.get("who", ""), loc, e.get("dmg", 0)])
	var o := Vector2(float(h % 9) - 4.0, float((h / 9) % 9) - 4.0)
	var armored := def.gear.has(loc)
	var kind := "tear"
	if armored and outcome == "deflected":
		kind = "dent"
	elif armored and outcome == "through":
		kind = "rent"
	elif armored and outcome != "gap":
		kind = "dent"
	def.marks.append({"loc": loc, "kind": kind, "o": o, "r": float(h % 7) * 0.45})


func _draw_marks(b: Body, skin: Color) -> void:
	for m in b.marks:
		var p: Vector2 = _loc_point(b, m["loc"]) + m["o"]
		var r: float = m["r"]
		match m["kind"]:
			"dent", "rent":
				# A dent: a dark dimple with a bright scratch across it.
				draw_arc(p, 2.4, r, r + PI, 6, Color(0, 0, 0, 0.5), 1.3)
				var d := Vector2.from_angle(r + 0.6) * 3.5
				draw_line(p - d, p + d, Color(1, 1, 1, 0.55), 1.0)
				if m["kind"] == "rent":
					draw_line(p - d * 0.5, p + d * 0.5, Color(BLOOD, 0.9), 1.4)
			"tear":
				# A rent in the cloth: skin and blood showing through.
				var pts := PackedVector2Array()
				for i in 6:
					var a := TAU * i / 6.0 + r
					pts.append(p + Vector2(cos(a), sin(a)) * (2.6 if i % 2 == 0 else 1.4))
				draw_colored_polygon(pts, _col(skin.darkened(0.1)))
				pts.append(pts[0])
				draw_polyline(pts, Color(OUTLINE, 0.6), 0.8)
				draw_line(p, p + Vector2(0.4, 2.2), Color(BLOOD, 0.85), 1.0)


## Cracks across the shield, one for each blow it blocked (up to five),
## and notches in its rim after three.
func _draw_cracks(b: Body, c: Vector2, xf: Transform2D) -> void:
	draw_set_transform_matrix(xf * Transform2D(0, Vector2(0.55, 1.0), 0, c))
	var n := mini(b.shield_hits, 5)
	for i in n:
		var a := -1.2 + i * 1.35
		var d := Vector2.from_angle(a)
		var nrm := d.rotated(PI / 2)
		draw_polyline(PackedVector2Array([d * 3.0, d * 8.0 + nrm * 2.0, d * 12.0 - nrm * 1.0, d * 15.5]), Color(0, 0, 0, 0.55), 1.3)
	if b.shield_hits >= 3:
		for i in mini(b.shield_hits - 2, 3):
			var d := Vector2.from_angle(0.4 + i * 2.1)
			draw_colored_polygon(PackedVector2Array([d * 18.0 + d.rotated(PI / 2) * 2.5, d * 13.5, d * 18.0 - d.rotated(PI / 2) * 2.5]),
				Color(0.1, 0.08, 0.06, 0.75))


## A weapon falls to the ground at the fighter's feet (`ahead` units in front).
func _drop(b: Body, id: String, ahead: float) -> void:
	if id == "" or _litter.size() >= LITTER_MAX:
		return
	if ahead > 0.0:
		if b.dropped:
			return
		b.dropped = true
	_litter.append({"kind": "weapon", "id": id, "x": _to_screen(b, Vector2(ahead, 0)).x, "facing": b.facing,
		"rot": _rng.randf_range(-0.08, 0.08)})


func _draw_litter(l: Dictionary, cam: Transform2D) -> void:
	var s := _s()
	var gy := size.y * GROUND
	var x: float = clampf(float(l["x"]), -size.x * 0.5, size.x * 1.5)
	var f: float = l["facing"]
	if l["kind"] == "weapon":
		# Lying flat, hilt toward the fighter.
		draw_set_transform_matrix(cam * Transform2D(float(l["rot"]), Vector2(f * s, s * 0.8), 0.0, Vector2(x - f * 20.0 * s, gy + 1.0 * s)))
		var held := Body.new()
		held.weapon = l["id"]
		held.gear = {}
		var was := _flash_now
		_flash_now = 0.0
		_draw_weapon(held, Vector2.ZERO, Vector2(1, 0))
		_flash_now = was
		return
	# A missile stuck in the ground, at an angle, its tail toward the shooter.
	draw_set_transform_matrix(cam)
	var ln := (30.0 if l["k"] == "javelin" else 16.0) * s
	var tail := Vector2(x, gy) + Vector2(-f * cos(l["ang"]), -sin(l["ang"])) * ln
	draw_line(Vector2(x, gy + 2.0 * s), tail, Color("#6b4a2a"), (2.2 if l["k"] == "javelin" else 1.3) * s)
	if l["k"] != "javelin":
		draw_line(tail, tail + Vector2(-f * 3.0, -2.0) * s, Color("#e8e2d0"), 1.5 * s)
		draw_line(tail, tail + Vector2(-f * 3.0, 2.0) * s, Color("#e8e2d0"), 1.5 * s)


## Wood chips off a shield that took a blow.
func _chips(at: Vector2, dir: Vector2, n: int) -> void:
	var s := _s()
	for i in n:
		var v := dir.rotated(_rng.randf_range(-1.0, 1.0)) * _rng.randf_range(80, 220)
		v.y -= _rng.randf_range(40, 140)
		_parts.append({"kind": "spark", "pos": at, "vel": v * s, "life": _rng.randf_range(0.3, 0.55), "t": 0.0,
			"color": Color("#a07a4a").lerp(Color("#6b4a2a"), _rng.randf())})


func _star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + TAU * i / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, color)


func _sleeve(b: Body, tunic: Color) -> Color:
	if b.gear.get("torso", "") == "jaguar-tlahuiztli":
		return Color("#d9a531")
	if b.warrior in ["roman", "spartan", "aztec", "zulu", "egyptian", "gladiator", "maori", "comanche", "inca", "agojie", "hawaiian",
			"haudenosaunee"]:
		return SKIN[b.warrior]
	if b.gear.get("torso", "") in ["mail-hauberk", "lorica-hamata", "byrnie", "celt-mail", "zirh-gomlek", "zirah-bagtar", "hussite-mail",
			"lorikion", "conq-mail", "baju-lamina", "eth-mail", "akali-mail", "char-aina", "highland-mail"]:
		return Color("#8d939b")
	if b.warrior == "highlander":
		return Color("#e8e2d0")  # the shirt
	if b.warrior == "ethiopian":
		return Color("#ece6d6")  # the white shamma
	return tunic.darkened(0.1)


func _arm_color(b: Body) -> Color:
	match b.gear.get("arms", ""):
		"kote":
			return Color("#3a3c44")
		"vambraces":
			return STEEL
		"manica":
			return Color("#a9b2ba")
		"mongol-arm-guards":
			return Color("#6f5a3a")
		"kolcak", "bazu-band", "mamluk-bazuband", "ls-arm-harness":
			return STEEL
		"glad-manica":
			return Color("#e8e2d0")
		"galerus", "greek-arm-guard":
			return BRONZE
		"ming-arm-guards":
			return Color("#7a1f1f")
		"splint-vambraces", "varangian-arm-guards":
			return Color("#6d7178")
		"matemecatl":
			return Color("#8a5a2b")
	return Color.TRANSPARENT


func _leg_color(b: Body, skin: Color) -> Color:
	var lw: Array = LEGWEAR.get(b.warrior, ["#3a3030", false])
	if lw[1]:
		return skin
	return Color(lw[0])


func _shin_color(b: Body) -> Color:
	match b.gear.get("legs", ""):
		"greaves":
			return STEEL
		"suneate-haidate":
			return Color("#3a3c44")
		"ocrea", "knemides", "glad-greaves":
			return BRONZE
		"ls-tassets":
			return STEEL
		"splint-greaves", "varangian-greaves":
			return Color("#6d7178")
		"cotzehuatl":
			return Color("#b8862e")
	if b.warrior == "highlander":
		return Color("#b8443a")  # diced hose
	return Color.TRANSPARENT


func _draw_torso_armor(id: String, waist: Vector2, chest: Vector2, up: Vector2, side: Vector2) -> void:
	var base := Color("#8d939b")
	var lines := 0
	var dots := false
	var skirt := false
	var dot_col := Color.TRANSPARENT
	match id:
		"do-maru":
			base = Color("#3b2526")
			lines = 5
		"tosei-gusoku":
			base = Color("#33353d")
			lines = 3
		"mail-hauberk", "lorica-hamata", "byrnie", "celt-mail", "lorikion", "conq-mail":
			base = Color("#8d939b")
			dots = true
			skirt = id in ["mail-hauberk", "byrnie", "lorikion"]
		"zirh-gomlek":
			base = Color("#8d939b")
			dots = true
			lines = 2
			skirt = true
		"deel":
			base = Color("#3d5a8a")
			lines = 2
			skirt = true
		"leather-lamellar":
			base = Color("#7a4a2a")
			lines = 5
		"iron-lamellar":
			base = Color("#6f757c")
			lines = 6
		"dolama":
			base = Color("#2a4a8a")
			skirt = true
		"chilta":
			base = Color("#9a2a2a")
			dots = true
			dot_col = GOLD
			skirt = true
		"zirah-bagtar":
			base = Color("#8d939b")
			dots = true
			lines = 2
			skirt = true
		"mianjia":
			base = Color("#8a2a2a")
			dots = true
			dot_col = Color("#e3c26a")
		"ming-brigandine":
			base = Color("#6a1a1a")
			lines = 3
			dots = true
			dot_col = Color("#d8b860")
			skirt = true
		"egypt-linen":
			base = Color("#ece4cc")
			lines = 2
		"egypt-scale":
			base = BRONZE
			lines = 5
		"persian-tunic":
			base = Color("#6a2a6e")
			lines = 2
			skirt = true
		"persian-scale":
			base = Color("#7f858c")
			lines = 6
			skirt = true
		"jubba":
			base = Color("#c8b88a")
			lines = 3
			skirt = true
		"kazaghand":
			base = Color("#8a1c2a")
			lines = 4
			skirt = true
		"jawshan":
			base = Color("#7f858c")
			lines = 6
		"slashed-doublet":
			base = Color("#c8406e")
			lines = 4
			dot_col = Color("#e3b341")
			dots = true
		"half-armor":
			base = Color("#c9d1d8")
			skirt = true
		"hussite-gambeson":
			base = Color("#b8a888")
			lines = 4
		"hussite-mail":
			base = Color("#8d939b")
			dots = true
			skirt = true
		"pake":
			base = Color("#b8a46a")
			lines = 6
			skirt = true
		"kahu-kuri":
			base = Color("#d8cfc0")
			dots = true
			dot_col = Color("#7a5a3a")
			skirt = true
		"comanche-shirt":
			base = Color("#c8a070")
			dots = true
			dot_col = Color("#3a6a9a")
		"inca-quilt":
			base = Color("#e8dcc0")
			lines = 2
			dots = true
			dot_col = Color("#c0282a")
			skirt = true
		"apache-shirt":
			base = Color("#ece6d6")
			lines = 2
		"plate-cuirass":
			base = Color("#c9d1d8")
		"lorica-segmentata":
			base = Color("#b9c2cb")
			lines = 5
		"birka-lamellar":
			base = Color("#7f858c")
			lines = 4
		"bronze-cuirass":
			base = BRONZE
		"linothorax":
			base = Color("#e6dcc2")
			skirt = true
		"padded-tunic":
			base = Color("#a88f6a")
			lines = 3
		"ichcahuipilli":
			base = Color("#ebe3ca")
			lines = 3
		"jaguar-tlahuiztli":
			base = Color("#d9a531")
		"kavadion":
			base = Color("#8a6a4a")
			lines = 4
			skirt = true
		"klibanion":
			base = Color("#7f858c")
			lines = 6
		"monk-robe":
			base = Color("#d8902a")
			skirt = true
		"monk-cotton-armor":
			base = Color("#6a4a2a")
			lines = 2
			dots = true
			dot_col = Color("#d8b860")
			skirt = true
		"escaupil":
			base = Color("#ebe3ca")
			lines = 4
			skirt = true
		"peto":
			base = Color("#c9d1d8")
		"moro-jacket":
			base = Color("#2a3a7a")
			lines = 2
			dots = true
			dot_col = Color("#e3b341")
		"baju-lamina":
			base = Color("#8d939b")
			dots = true
			skirt = true
		"lamd":
			_lamd(waist, chest, up, side)
			return
		"eth-mail", "akali-mail", "highland-mail", "char-aina":
			base = Color("#8d939b")
			dots = true
			skirt = true
		"joseon-coat":
			base = Color("#2a4a7a")
			lines = 4
			skirt = true
		"dujeong-gap":
			base = Color("#9a1f1f")
			lines = 2
			dots = true
			dot_col = Color("#e3c26a")
			skirt = true
		"agojie-tunic":
			base = Color("#ece6d6")
		"hide-tunic":
			base = Color("#b0875a")
			skirt = true
		"slat-armor":
			base = Color("#a87a48")
			lines = 2
		"hau-slat-armor":
			base = Color("#8a6038")
			lines = 2
		"ahu-ula":
			# The cloak hangs down the back, behind the body.
			_poly(PackedVector2Array([chest - side * 12, chest - side * 4, waist - side * 8 - up * 16, waist - side * 16 - up * 14]),
				Color("#b81c26"))
			draw_line(waist - side * 8 - up * 16, waist - side * 16 - up * 14, _col(Color("#e8b820")), 2.4)
			base = Color("#c8202a")
		"belted-plaid":
			base = Color("#2a4a3a")
			skirt = true
	if skirt:
		var pt := Color("#e6dcc2") if id == "linothorax" else base.darkened(0.1)
		_poly(_quad(waist - up * 12, waist, 12, 11), pt)
		if id == "linothorax":
			for i in 5:
				var x := -10.0 + i * 5.0
				draw_line(waist + side * x, waist + side * x - up * 12, _col(Color("#a89a7a")), 1.0)
	_poly(_quad(waist + up * 1, chest - up * 1, 10.5, 12.5), base)
	for i in lines:
		var f := (i + 1) / float(lines + 1)
		var p := waist.lerp(chest, f)
		var hw := lerpf(10.5, 12.5, f)
		draw_line(p - side * hw, p + side * hw, _col(base.darkened(0.35)), 1.2)
	if dots:
		for i in 4:
			for j in 4:
				var p := waist.lerp(chest, (i + 0.5) / 4.0) + side * (-7.5 + j * 5.0)
				draw_circle(p, 0.9, _col(base.darkened(0.3) if dot_col.a == 0.0 else dot_col))
	if id == "monk-robe":
		# The kasaya, worn over one shoulder.
		draw_line(waist + side * 9, chest - side * 10, _col(Color("#8a2a1a")), 4.0)
	if id == "baju-lamina":
		# Brass plates set in the mail.
		for i in 3:
			for j in 2:
				var bp := waist.lerp(chest, 0.2 + i * 0.28) + side * (-5.0 + j * 9.0)
				_poly(_quad(bp - up * 2.6, bp + up * 2.6, 3.0, 3.0), Color("#c8a040"))
	if id in ["plate-cuirass", "bronze-cuirass", "half-armor", "peto"]:
		draw_line(waist.lerp(chest, 0.25) + side * 3, waist.lerp(chest, 0.85) + side * 5, _col(base.lightened(0.4)), 2.0)
	if id == "jaguar-tlahuiztli":
		for i in 6:
			var p := waist.lerp(chest, 0.15 + 0.13 * i) + side * (((i * 7) % 11) - 5.0)
			draw_circle(p, 1.6, _col(Color("#3a2410")))
	if id == "char-aina":
		# One of the four mirrors: a steel plate over the mail.
		var cp := waist.lerp(chest, 0.58)
		_poly(_quad(cp - up * 5.5, cp + up * 5.5, 6.5, 6.5), Color("#c9d1d8"))
		draw_line(cp - up * 3 + side * 3, cp + up * 3 + side * 4, _col(Color("#eef2f5")), 1.4)
	if id == "agojie-tunic":
		# Blue stripes down the tunic, and the cartridge belt across it.
		for j in 4:
			var x := -7.5 + j * 5.0
			draw_line(waist + side * x + up * 1, chest + side * x * 1.15 - up * 1, _col(Color("#2a4ab0")), 1.6)
		var b0 := waist + side * 9 + up * 1
		var b1 := chest - side * 11 - up * 1
		draw_line(b0, b1, _col(Color("#5a3a22")), 3.4)
		for i in 5:
			draw_circle(b0.lerp(b1, 0.12 + i * 0.19), 0.9, _col(Color("#c8a040")))
	if id in ["slat-armor", "hau-slat-armor"]:
		# Upright slats, lashed across with sinew or cord.
		for j in 6:
			var x := -9.0 + j * 3.6
			draw_line(waist + side * x + up * 1, chest + side * x * 1.18 - up * 1, _col(base.darkened(0.4)), 1.0)
		if id == "slat-armor":
			# Painted in black and red, as the crest designs were.
			draw_arc(waist.lerp(chest, 0.62) + side * 1, 4.0, PI * 0.1, PI * 0.9, 8, _col(Color("#1a1410")), 2.0)
			draw_circle(waist.lerp(chest, 0.62) + side * 1, 1.6, _col(Color("#b8282a")))
		else:
			draw_line(chest - side * 12.5 - up * 3.5, chest + side * 12.5 - up * 3.5, _col(Color("#a8321e")), 2.2)
	if id == "hide-tunic":
		# A fringe along the hem.
		for i in 7:
			var fp := waist - up * 12 + side * (-10.0 + i * 3.4)
			draw_line(fp, fp - up * 3, _col(Color("#8a6440")), 1.2)
	if id == "ahu-ula":
		# Yellow feathers in a crescent at the neck and along the edges.
		draw_arc(chest - up * 1, 9.0, PI * 0.15, PI * 0.85, 10, _col(Color("#e8b820")), 3.0)
		draw_line(waist + up * 1.5 - side * 10, waist + up * 1.5 + side * 10, _col(Color("#e8b820")), 2.4)
		for i in 3:
			draw_circle(waist.lerp(chest, 0.4) + side * (-5.0 + i * 5.0), 1.6, _col(Color("#e8b820")))
	if id == "belted-plaid":
		# Tartan: dark blue bands and a thin red line each way, on the body and the kilt.
		var blue := Color("#16243e")
		for i in 3:
			var p := waist.lerp(chest, 0.2 + i * 0.3)
			var hw := lerpf(10.5, 12.5, 0.2 + i * 0.3)
			draw_line(p - side * hw, p + side * hw, _col(blue), 2.0)
			draw_line(p - side * hw + up * 2.2, p + side * hw + up * 2.2, _col(Color("#b8282a")), 0.7)
		for j in 3:
			var x := -6.0 + j * 6.0
			draw_line(waist + side * x + up * 1, chest + side * x * 1.15 - up * 1, _col(blue), 2.0)
			draw_line(waist + side * x - up * 12, waist + side * x, _col(blue), 2.0)
		draw_line(waist - up * 6 - side * 12, waist - up * 6 + side * 12, _col(blue), 2.0)
		# The plaid's loose end, over the shoulder.
		draw_line(waist + side * 7, chest - side * 10, _col(base.lightened(0.12)), 6.0)
		draw_line(waist + side * 7, chest - side * 10, _col(blue), 1.4)


## The Ethiopian lämd: a lion-skin cape over the shoulders, its mane in a
## fringe at mid-chest.
func _lamd(waist: Vector2, chest: Vector2, up: Vector2, side: Vector2) -> void:
	var mid := waist.lerp(chest, 0.42)
	var pts := PackedVector2Array([chest + side * 13 + up * 1.5])
	for i in 9:
		var x := 12.5 - i * 25.0 / 8.0
		pts.append(mid + side * x - up * (4.0 if i % 2 == 1 else 0.0))
	pts.append(chest - side * 13 + up * 1.5)
	_poly(pts, Color("#c8923a"))
	for i in 6:
		var x := -10.0 + i * 4.0
		draw_line(chest + side * x * 1.1 - up * 1, mid + side * x - up * 2, _col(Color("#9a6a28")), 1.0)


## Helmets that hide the whole face: no features under them.
const CLOSED_HELMS := ["bascinet", "corinthian-helm", "murmillo-helm"]


## The head in profile, in body-local units: the cranium (the 9.6-unit circle
## the headgear is drawn around), then brow, nose, lips, chin and jaw.
func _head_shape(head: Vector2, up: Vector2, fwd: Vector2, nose := true) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := 9.6
	pts.append(head + fwd * 1.0 - up * 9.3)  # under the jaw, at the neck
	for i in 15:
		# From the nape, round the back and over the crown to the forehead.
		var a := lerpf(4.25, 0.45, i / 14.0)
		pts.append(head + fwd * cos(a) * r + up * sin(a) * r)
	if nose:
		pts.append_array(PackedVector2Array([head + fwd * 9.7 + up * 2.0, head + fwd * 9.5 + up * 0.6,
			head + fwd * 12.0 - up * 2.4, head + fwd * 9.8 - up * 3.3, head + fwd * 10.0 - up * 4.6]))
	else:
		pts.append(head + fwd * 9.8 - up * 1.0)
	pts.append_array(PackedVector2Array([head + fwd * 9.4 - up * 6.6, head + fwd * 7.0 - up * 8.8]))
	return pts


## Eye (white and pupil, looking ahead), brow, mouth and ear.
func _face(head: Vector2, up: Vector2, fwd: Vector2, hair: Color, skin: Color) -> void:
	var ear := head - fwd * 1.2 - up * 1.0
	draw_circle(ear, 2.0, _col(skin.darkened(0.16)))
	var back := atan2(-fwd.y, -fwd.x)
	draw_arc(ear, 2.0, back - 1.5, back + 1.5, 6, OUTLINE, 0.9)
	var eye := head + fwd * 5.6 + up * 1.2
	draw_circle(eye, 1.8, _col(Color("#f6f1e8")))
	draw_circle(eye + fwd * 0.6, 1.1, OUTLINE)
	draw_line(eye + up * 2.4 - fwd * 1.9, eye + up * 2.7 + fwd * 2.3, _col(hair.darkened(0.15)), 1.4)
	draw_line(head + fwd * 7.2 - up * 5.1, head + fwd * 9.7 - up * 4.9, _col(skin.darkened(0.45)), 1.0)


## Hair or a helmet: the scalp from the nape (a0, at the back) over the crown
## to the front edge (a1), with a lower edge that clears the eye and ear.
## Angles as in _arc_cap. front_h: height of that edge above the eye line.
func _scalp(head: Vector2, r: float, a0: float, a1: float, up: Vector2, front_h := 3.4) -> PackedVector2Array:
	var fwd := up.rotated(PI / 2)
	var pts := _arc_cap(head, r, a0, a1, up)
	pts.append(head + fwd * 2.5 + up * front_h)
	pts.append(head - fwd * 3.4 + up * (front_h - 0.8))
	return pts


## The headgear, hair and beard; the face is already drawn (_draw_body).
func _draw_head(b: Body, head: Vector2, up: Vector2) -> void:
	var id: String = b.gear.get("head", "")
	var fwd := up.rotated(PI / 2)
	var hair: Color = HAIR.get(b.warrior, Color("#2a1d14"))
	match id:
		"kabuto":
			_poly(PackedVector2Array([head - fwd * 7 + up * 2, head - fwd * 17 - up * 6, head - fwd * 9 - up * 9, head - fwd * 2 - up * 3]), Color("#2b2c33"))
			_poly(_scalp(head, 10.6, -0.4, PI - 0.3, up), Color("#2b2c33"))
			_poly(PackedVector2Array([head + fwd * 6 + up * 4.5, head + fwd * 14 + up * 3, head + fwd * 8 + up * 2.6]), Color("#2b2c33"))
			draw_line(head + up * 9 + fwd * 3, head + up * 18 + fwd * 9, _col(GOLD), 2.0)
			draw_line(head + up * 9 + fwd * 3, head + up * 18 - fwd * 1, _col(GOLD), 2.0)
		"bascinet":
			_poly(PackedVector2Array([head - fwd * 10 - up * 2, head - fwd * 9 + up * 8, head + up * 16 - fwd * 2,
				head + fwd * 8 + up * 6, head + fwd * 16 - up * 1, head + fwd * 7 - up * 7, head - fwd * 8 - up * 9]), STEEL)
			draw_line(head + fwd * 2 + up * 1, head + fwd * 12 + up * 0, _col(OUTLINE), 1.4)
			draw_line(head - fwd * 6 + up * 6, head + up * 13, _col(STEEL.lightened(0.45)), 1.6)
			for i in 3:
				draw_circle(head + fwd * (7 + i * 2.5) - up * 3, 0.6, _col(OUTLINE))
		"mail-coif":
			_poly(_scalp(head, 11.0, -1.3, PI - 0.3, up), Color("#8d939b"))
			for i in 3:
				draw_arc(head, 6.0 + i * 1.8, PI * 0.15, PI * 0.85, 8, _col(Color("#6f757c")), 0.8)
		"gjermundbu":
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), IRON)
			draw_arc(head + fwd * 5.6 + up * 1.2, 3.2, 0, TAU, 12, _col(IRON.darkened(0.2)), 1.8)
			draw_line(head + fwd * 9.2 + up * 3, head + fwd * 9.6 - up * 2.5, _col(IRON.darkened(0.2)), 1.8)
			draw_line(head + up * 10, head + up * 14, _col(IRON), 2.0)
			_beard(head, up, fwd, hair)
		"galea":
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), Color("#a9b2ba"))
			_poly(PackedVector2Array([head - fwd * 10 - up * 1, head - fwd * 14 - up * 6, head - fwd * 8 - up * 5]), Color("#a9b2ba"))
			_poly(PackedVector2Array([head + fwd * 1 + up * 2, head + fwd * 4 - up * 8, head - fwd * 1.5 - up * 7]), Color("#a9b2ba"))
			_crest(head, up, fwd, 12.0, 7.0, Color("#b3261e"))
		"corinthian-helm":
			_poly(PackedVector2Array([head - fwd * 11 - up * 6, head - fwd * 10 + up * 6, head + up * 11,
				head + fwd * 9 + up * 6, head + fwd * 11 - up * 2, head + fwd * 10.5 - up * 9, head + fwd * 4 - up * 10, head - fwd * 6 - up * 9]), BRONZE)
			draw_line(head + fwd * 3 + up * 1.5, head + fwd * 10.5 + up * 1.5, _col(OUTLINE), 1.6)
			draw_line(head + fwd * 8.5 + up * 1, head + fwd * 9.5 - up * 6, _col(OUTLINE), 1.2)
			draw_line(head - fwd * 7 + up * 4, head - fwd * 1 + up * 9, _col(BRONZE.lightened(0.35)), 1.6)
			_crest(head, up, fwd, 18.0, 12.0, Color("#b3261e"))
		"jaguar-helm":
			# The warrior's face looks out from the jaguar's jaws.
			_poly(_scalp(head, 12.0, -0.8, PI - 0.3, up, 4.0), Color("#d9a531"))
			draw_circle(head + up * 9 + fwd * 4, 2.0, _col(Color("#3a2410")))
			draw_circle(head + up * 8 - fwd * 5, 2.0, _col(Color("#3a2410")))
			draw_circle(head + up * 4 - fwd * 8, 1.6, _col(Color("#3a2410")))
			_poly(PackedVector2Array([head + up * 10 + fwd * 7, head + up * 15 + fwd * 5, head + up * 12 + fwd * 2]), Color("#d9a531"))
			_poly(PackedVector2Array([head + fwd * 8 + up * 8, head + fwd * 18 + up * 5, head + fwd * 9 + up * 3.4]), Color("#d9a531"))
			for i in 3:
				draw_line(head + fwd * (11 + i * 2) + up * 4.6, head + fwd * (11 + i * 2) + up * 3.2, _col(Color("#f4f1ea")), 1.0)
		"mongol-helm":
			_poly(PackedVector2Array([head - fwd * 10 - up * 1, head - fwd * 12 - up * 10, head - fwd * 4 - up * 9, head - fwd * 3 + up * 1]),
				Color("#5a4a3a"))
			_poly(PackedVector2Array([head - fwd * 10.5 - up * 0, head - fwd * 8 + up * 7, head + up * 17, head + fwd * 8 + up * 7,
				head + fwd * 10 + up * 3.4, head + fwd * 2.5 + up * 3.4, head - fwd * 3.4 + up * 2.6]), IRON)
			draw_line(head + up * 17, head + up * 22, _col(Color("#b3261e")), 2.4)
			draw_line(head - fwd * 4 + up * 7, head + up * 14, _col(IRON.lightened(0.3)), 1.4)
		"celt-helm":
			_poly(_scalp(head, 10.8, -0.3, PI - 0.3, up), BRONZE)
			draw_circle(head + up * 12, 2.4, _col(BRONZE.darkened(0.2)))
			_poly(PackedVector2Array([head - fwd * 9 - up * 1, head - fwd * 14 - up * 4, head - fwd * 8 - up * 4]), BRONZE)
			_poly(PackedVector2Array([head + fwd * 1.5 + up * 2, head + fwd * 5 - up * 8, head - fwd * 1 - up * 7]), BRONZE)
			_moustache(head, up, fwd, hair, 3.0)
		"top":
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), STEEL)
			_poly(PackedVector2Array([head - fwd * 9 + up * 1, head - fwd * 12 - up * 10, head - fwd * 3 - up * 9, head - fwd * 3 + up * 1]), Color("#8d939b"))
			draw_line(head + up * 10, head + up * 17, _col(STEEL), 2.0)
			draw_line(head + fwd * 9.4 + up * 4, head + fwd * 9.8 - up * 2.5, _col(STEEL), 1.8)
			_beard(head, up, fwd, hair)
		"ming-helm":
			_poly(PackedVector2Array([head - fwd * 9 + up * 1, head - fwd * 12 - up * 9, head - fwd * 4 - up * 9, head - fwd * 3 + up * 1]), Color("#6a1a1a"))
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), IRON)
			draw_line(head + up * 10, head + up * 20, _col(IRON), 2.2)
			draw_circle(head + up * 18, 2.6, _col(Color("#c0282a")))
		"egypt-helm":
			_poly(_scalp(head, 10.8, -1.2, PI - 0.3, up), Color("#d8cfae"))
			for i in 3:
				draw_arc(head, 7.0 + i * 1.6, PI + 0.6, TAU - 0.35, 8, _col(Color("#3a5aa0")), 0.9)
		"tiara":
			# Felt hood with flaps over the chin; the eyes and nose show.
			_poly(PackedVector2Array([head - fwd * 10 - up * 2, head - fwd * 8 + up * 9, head + up * 12, head + fwd * 8 + up * 6,
				head + fwd * 9.6 + up * 3, head + fwd * 3 + up * 3, head + fwd * 2.5 - up * 2.5, head + fwd * 10.4 - up * 4.4,
				head + fwd * 9 - up * 10, head - fwd * 9 - up * 11]), Color("#c9b48a"))
			draw_line(head + fwd * 3 + up * 3, head + fwd * 2.5 - up * 2.5, _col(Color("#a8935e")), 1.0)
		"persian-helm":
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), BRONZE)
			draw_line(head + up * 10, head + up * 14, _col(BRONZE), 2.2)
			_beard(head, up, fwd, hair, true)
		"mamluk-helm":
			_poly(PackedVector2Array([head - fwd * 10, head - fwd * 12 - up * 10, head - fwd * 3 - up * 9, head - fwd * 3 + up * 1]), Color("#8d939b"))
			_poly(PackedVector2Array([head - fwd * 10.5 - up * 0, head - fwd * 8 + up * 9, head + up * 19, head + fwd * 8 + up * 9,
				head + fwd * 10 + up * 3.4, head + fwd * 2.5 + up * 3.4, head - fwd * 3.4 + up * 2.6]), STEEL)
			for i in 3:
				draw_line(head + up * 19, head + up * 4 + fwd * (-6 + i * 6), _col(STEEL.darkened(0.25)), 1.0)
			draw_line(head - fwd * 10 + up * 3.6, head + fwd * 10 + up * 3.6, _col(Color("#f0ece0")), 3.0)
			draw_line(head + fwd * 9.4 + up * 4, head + fwd * 9.8 - up * 2.5, _col(STEEL), 1.8)
			_beard(head, up, fwd, hair)
		"burgonet":
			_poly(_scalp(head, 10.6, -0.4, PI - 0.3, up), STEEL)
			_crest(head, up, fwd, 6.0, 7.0, STEEL.darkened(0.15))
			_poly(PackedVector2Array([head + fwd * 8 + up * 4.5, head + fwd * 16 + up * 2.8, head + fwd * 9 + up * 2.8]), STEEL)
			_poly(PackedVector2Array([head + fwd * 0.5 + up * 2.5, head + fwd * 4.5 - up * 8, head - fwd * 1.5 - up * 7]), STEEL)
			_beard(head, up, fwd, hair)
		"murmillo-helm":
			_poly(PackedVector2Array([head - fwd * 15 - up * 2, head - fwd * 10 + up * 6, head + up * 11, head + fwd * 10 + up * 6,
				head + fwd * 15 - up * 2, head + fwd * 9 - up * 10, head - fwd * 9 - up * 10]), BRONZE)
			for i in 4:
				draw_line(head + fwd * (2 + i * 2.5) + up * 4, head + fwd * (2 + i * 2.5) - up * 6, _col(OUTLINE), 0.9)
			_crest(head, up, fwd, 16.0, 10.0, Color("#3a6a9a"))
		"kettle-hat":
			_poly(_scalp(head, 10.0, -0.3, PI - 0.3, up), STEEL)
			_poly(_quad(head - fwd * 17 + up * 3.4, head + fwd * 17 + up * 3.4, 1.6, 1.6), STEEL)
			_moustache(head, up, fwd, hair, 2.0)
		"inca-helm":
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), Color("#c8a868"))
			for i in 3:
				draw_arc(head, 10.6 - i * 3, PI + 0.6, TAU - 0.4, 10, _col(Color("#9a7c4a")), 1.0)
			draw_line(head - fwd * 10 + up * 3.4, head + fwd * 10 + up * 3.4, _col(Color("#c0282a")), 2.0)
		"inca-bronze-helm":
			_poly(_scalp(head, 10.8, -0.3, PI - 0.3, up), BRONZE)
			_crest(head, up, fwd, 7.0, 6.0, Color("#e3b341"))
			draw_line(head - fwd * 10 + up * 3.4, head + fwd * 10 + up * 3.4, _col(Color("#c0282a")), 2.0)
		"chichak":
			_poly(PackedVector2Array([head - fwd * 9 + up * 1, head - fwd * 12 - up * 10, head - fwd * 3 - up * 9, head - fwd * 3 + up * 1]), Color("#8d939b"))
			_poly(_scalp(head, 10.6, -0.3, PI - 0.3, up), STEEL)
			draw_line(head + up * 10, head + up * 15, _col(STEEL), 2.0)
			_poly(PackedVector2Array([head + fwd * 8 + up * 4.5, head + fwd * 16 + up * 3, head + fwd * 9 + up * 2.8]), STEEL)
			draw_line(head + fwd * 9.4 + up * 4, head + fwd * 9.8 - up * 2.5, _col(STEEL), 1.8)
			_beard(head, up, fwd, hair)
		"varangian-helm":
			# Conical helmet with a nasal, and a mail curtain behind.
			_poly(PackedVector2Array([head - fwd * 9 + up * 1, head - fwd * 11 - up * 9, head - fwd * 3 - up * 9, head - fwd * 2 + up * 1]), Color("#8d939b"))
			_poly(PackedVector2Array([head - fwd * 10.5 + up * 2, head - fwd * 6 + up * 10, head + fwd * 1 + up * 19, head + fwd * 7 + up * 10,
				head + fwd * 10.5 + up * 3.4, head + fwd * 2.5 + up * 3.4, head - fwd * 3.4 + up * 2.6]), IRON)
			draw_line(head + fwd * 9.4 + up * 4, head + fwd * 9.8 - up * 2.5, _col(IRON), 1.8)
			draw_line(head - fwd * 4 + up * 7, head + up * 15, _col(IRON.lightened(0.3)), 1.4)
			_beard(head, up, fwd, hair, true)
		"morion":
			_morion(head, up, fwd, STEEL)
			_beard(head, up, fwd, hair)
		"moro-helmet":
			# Brass, after the Spanish morion, over a mail curtain.
			_poly(PackedVector2Array([head - fwd * 9 + up * 1, head - fwd * 12 - up * 9, head - fwd * 3 - up * 9, head - fwd * 3 + up * 1]), Color("#8d939b"))
			_morion(head, up, fwd, Color("#c8a040"))
			_moustache(head, up, fwd, hair, 2.0)
		"anfarro":
			# A lion's mane round the head, the face left clear.
			var mane := PackedVector2Array()
			for i in 17:
				var a := lerpf(-0.6, PI - 0.25, i / 16.0)
				var r := 15.0 + (1.8 if i % 2 == 0 else -0.6)
				mane.append(head - fwd * cos(a) * r + up * sin(a) * r)
			for i in 8:
				var a := lerpf(PI - 0.25, -0.6, i / 7.0)
				mane.append(head - fwd * cos(a) * 8.0 + up * sin(a) * 8.0)
			_poly(mane, Color("#d0a048"))
			for i in 8:
				var a := lerpf(-0.4, PI - 0.5, i / 7.0)
				var o := -fwd * cos(a) + up * sin(a)
				draw_line(head + o * 10.5, head + o * 14.5, _col(Color("#a8742a")), 1.0)
			_poly(_scalp(head, 10.8, -0.9, PI - 0.4, up, 4.6), hair, false)
			_beard(head, up, fwd, hair)
		"tugu":
			# Cloth flaps over the ears and neck, studded; an iron bowl with a
			# spike and a red plume.
			_poly(PackedVector2Array([head - fwd * 9 + up * 2, head - fwd * 13 - up * 11, head - fwd * 2 - up * 11, head - fwd * 1 + up * 2]),
				Color("#2a3a6a"))
			for i in 3:
				draw_circle(head - fwd * (5.5 + i * 2.2) - up * (2 + i * 3), 0.8, _col(GOLD))
			_poly(_scalp(head, 10.6, -0.2, PI - 0.2, up), IRON)
			draw_line(head - fwd * 10.5 + up * 3.4, head + fwd * 10.5 + up * 3.4, _col(Color("#3a3a40")), 2.2)
			draw_line(head + up * 10, head + up * 20, _col(IRON), 2.2)
			draw_polyline(PackedVector2Array([head + up * 19, head + up * 24 - fwd * 3, head + up * 20 - fwd * 9]), _col(Color("#c0282a")), 3.4)
			_moustache(head, up, fwd, hair, 1.5)
		"dastar-bunga":
			# The towering turban, wound round steel quoits, with a khanda badge.
			_poly(PackedVector2Array([head - fwd * 11 + up * 1, head - fwd * 11.5 + up * 13, head - fwd * 8 + up * 23, head - fwd * 2 + up * 27,
				head + fwd * 4 + up * 25, head + fwd * 8.5 + up * 16, head + fwd * 10 + up * 3.4, head + fwd * 2 + up * 2.6]), Color("#26248a"))
			for i in 3:
				draw_arc(head + up * (4 + i * 2), 10.0 - i * 0.6, PI * 1.12 + 0.12 * i, PI * 1.62 - 0.05 * i, 6, _col(Color("#3a3aa8")), 1.0)
			for i in 2:
				var y := 10.0 + i * 7.0
				var hw := 10.0 - i * 1.8
				draw_line(head + up * y - fwd * (hw + 0.5), head + up * (y + 1.5) + fwd * (hw - 0.5), _col(STEEL), 1.6)
			draw_arc(head + up * 13 + fwd * 4, 3.0, 0, TAU, 10, _col(STEEL), 1.4)
			draw_line(head + up * 10 + fwd * 4, head + up * 16.5 + fwd * 4, _col(STEEL), 1.2)
			_beard(head, up, fwd, hair, true)
		"war-helmet":
			# Carved from one block as a crest animal, its beak forward and its
			# eye painted in black and red; a wooden collar over the throat and
			# the lower face.
			for i in 3:
				draw_line(head + up * 11 - fwd * (4 - i * 3), head + up * 16 - fwd * (6 - i * 3), _col(Color("#1a1410")), 1.6)
			_poly(_scalp(head, 11.5, -0.4, PI - 0.2, up, 4.4), Color("#8a5a32"))
			_poly(PackedVector2Array([head + fwd * 5 + up * 10, head + fwd * 19 + up * 6.5, head + fwd * 16 + up * 4.4, head + fwd * 8 + up * 4.4]),
				Color("#8a5a32"))
			draw_line(head + fwd * 9 + up * 5.6, head + fwd * 17 + up * 5.4, _col(Color("#b8282a")), 1.4)
			var eye := head + up * 7.5 - fwd * 1.5
			var ovoid := PackedVector2Array()
			for i in 12:
				var t := TAU * i / 12.0
				ovoid.append(eye + fwd * cos(t) * 4.6 + up * sin(t) * 2.8)
			draw_colored_polygon(ovoid, _col(Color("#1a1410")))
			draw_circle(eye + fwd * 0.6, 1.5, _col(Color("#e8e2d0")))
			draw_circle(eye + fwd * 0.6, 0.8, _col(Color("#1a1410")))
			draw_arc(eye, 6.0, PI * 0.15, PI * 0.85, 8, _col(Color("#b8282a")), 1.4)
			_poly(PackedVector2Array([head - fwd * 4 - up * 11, head - fwd * 1 - up * 1, head + fwd * 6 - up * 0.5, head + fwd * 12.5 - up * 1.5,
				head + fwd * 11 - up * 8, head + fwd * 4 - up * 12]), Color("#7a4e2a"))
			draw_line(head + fwd * 4 - up * 4, head + fwd * 11 - up * 4, _col(Color("#1a1410")), 1.4)
			draw_line(head + fwd * 3 - up * 7.5, head + fwd * 9 - up * 7.5, _col(Color("#b8282a")), 1.4)
		"mahiole":
			# Wicker covered in red and yellow feathers, with a crest front to back.
			_poly(_scalp(head, 10.8, -0.3, PI - 0.25, up), Color("#c8202a"))
			_crest(head, up, fwd, 10.0, 7.0, Color("#e8b820"))
			draw_arc(head, 9.0, PI * 0.2, PI * 0.8, 10, _col(Color("#e8b820")), 1.6)
		"steel-bonnet":
			_poly(_scalp(head, 10.2, -0.3, PI - 0.3, up), Color("#8a9096"))
			_poly(_quad(head - fwd * 14 + up * 3.4, head + fwd * 14 + up * 3.4, 1.4, 1.4), Color("#8a9096"))
		_:
			_bare_head(b, head, up, fwd, hair)
	if id in ["galea", "gjermundbu", "top", "ming-helm", "persian-helm", "celt-helm", "chichak", "burgonet", "kettle-hat",
			"inca-helm", "inca-bronze-helm", "kabuto", "varangian-helm", "morion", "moro-helmet", "tugu", "steel-bonnet"]:
		# A glint on metal helmets.
		draw_arc(head, 8.0, PI * 1.15, PI * 1.45, 6, Color(1, 1, 1, 0.35), 1.6)


func _bare_head(b: Body, head: Vector2, up: Vector2, fwd: Vector2, hair: Color) -> void:
	match b.warrior:
		"samurai":
			# Chonmage: hair tied in a topknot, under a hachimaki band.
			_poly(_scalp(head, 9.9, -0.7, PI - 0.5, up, 4.2), hair, false)
			draw_line(head + up * 9 - fwd * 1, head + up * 12 - fwd * 6, _col(hair), 3.0)
			draw_line(head - fwd * 9 + up * 4.5, head + fwd * 9 + up * 4.8, _col(Color("#f0f0f0")), 2.0)
		"viking":
			_poly(_quad(head - fwd * 7 - up * 2, head - fwd * 8.5 - up * 13, 3.0, 2.6), hair, false)
			_poly(_scalp(head, 10.2, -1.0, PI - 0.5, up, 4.4), hair, false)
			_beard(head, up, fwd, hair, true)
		"spartan":
			for i in 3:
				_poly(_quad(head - fwd * (6 + i) - up * 1, head - fwd * (6.5 + i) - up * 15, 1.6, 1.2), hair, false)
			_poly(_scalp(head, 10.2, -1.0, PI - 0.5, up, 4.4), hair, false)
			_beard(head, up, fwd, hair, true)
		"aztec":
			_poly(_scalp(head, 9.9, -0.6, PI - 0.5, up, 4.4), hair, false)
			for i in 3:
				var base := head + up * 8 - fwd * (2 + i * 3)
				draw_line(base, base + up * 8 - fwd * (3 + i * 2), _col([Color("#2f8a4a"), Color("#c23a2a"), Color("#2a6e8a")][i]), 2.4)
		"mongol":
			# Shaved crown, hair left at the front and in loops behind the ears.
			_poly(_arc_cap(head, 9.9, 0.15, 0.9, up), hair, false)
			draw_circle(head - fwd * 5 - up * 3, 2.6, _col(hair))
			draw_line(head + fwd * 6 + up * 7, head + fwd * 8 + up * 4.2, _col(hair), 2.0)
			_moustache(head, up, fwd, hair, 3.5)
		"zulu":
			_poly(_scalp(head, 9.8, -0.5, PI - 0.5, up, 4.4), hair, false)
			draw_arc(head + up * 7, 5.5, PI + 0.3, TAU - 0.3, 10, _col(Color("#0a0806")), 2.6)  # isicoco head ring
			draw_line(head + up * 9 - fwd * 3, head + up * 20 - fwd * 9, _col(Color("#e8e2d0")), 2.2)
		"celt":
			_poly(_scalp(head, 10.4, -1.0, PI - 0.5, up, 4.4), hair, false)
			for i in 4:
				var base := head + up * 9 - fwd * (5 - i * 3)
				draw_line(base, base + up * 5 - fwd * 3, _col(hair), 2.2)
			_moustache(head, up, fwd, hair, 4.0)
		"rajput":
			# Pagri turban, beard and moustache.
			_poly(_scalp(head, 11.2, -0.4, PI - 0.3, up), Color("#e08a1e"))
			draw_arc(head, 9.0, 0.5, PI - 0.5, 10, _col(Color("#c0282a")), 1.6)
			draw_circle(head + up * 10 - fwd * 4, 3.0, _col(Color("#e08a1e")))
			_beard(head, up, fwd, hair)
		"ming":
			# Hair gathered under a black net cap.
			_poly(_scalp(head, 10.0, -0.4, PI - 0.4, up), Color("#1a1a1e"))
			draw_circle(head + up * 10, 3.2, _col(Color("#1a1a1e")))
			_moustache(head, up, fwd, hair, 1.5)
		"egyptian":
			# Short black wig, to the jaw.
			_poly(_scalp(head, 10.6, -1.2, PI - 0.45, up, 4.0), hair, false)
			draw_line(head - fwd * 9 + up * 4.6, head + fwd * 9 + up * 4.6, _col(Color("#c9a84a")), 1.6)
		"persian":
			for i in 5:
				draw_circle(head + up * 8 - fwd * (6 - i * 3), 2.6, _col(hair))
			draw_line(head - fwd * 9 + up * 4.4, head + fwd * 9 + up * 4.4, _col(Color("#e3b341")), 1.6)
			_beard(head, up, fwd, hair, true)
		"mamluk":
			_poly(_scalp(head, 11.0, -0.4, PI - 0.3, up), Color("#f0ece0"))
			draw_arc(head + up * 2, 9.0, PI + 0.4, TAU - 0.3, 10, _col(Color("#d8d0c0")), 1.4)
			_beard(head, up, fwd, hair)
		"landsknecht":
			# Slashed beret with an ostrich plume.
			_poly(_scalp(head, 10.2, -0.8, PI - 0.5, up, 4.4), hair, false)
			_poly(PackedVector2Array([head - fwd * 13 + up * 6, head + fwd * 11 + up * 9, head + fwd * 6 + up * 15, head - fwd * 9 + up * 14]),
				Color("#c0282a"))
			for i in 3:
				draw_line(head - fwd * (6 - i * 4) + up * 10, head - fwd * (6 - i * 4) + up * 15, _col(Color("#e3b341")), 1.4)
			draw_polyline(PackedVector2Array([head - fwd * 6 + up * 14, head - fwd * 12 + up * 24, head - fwd * 20 + up * 26]),
				_col(Color("#f4f1ea")), 3.0)
			_beard(head, up, fwd, hair)
		"gladiator":
			_poly(_scalp(head, 10.0, -0.5, PI - 0.5, up, 4.4), hair, false)
		"hussite":
			_poly(_scalp(head, 10.4, -0.6, PI - 0.5, up, 4.4), hair, false)
			_moustache(head, up, fwd, hair, 3.0)
		"maori":
			# Topknot, with moko lines on the face.
			_poly(_scalp(head, 10.2, -0.5, PI - 0.5, up, 4.4), hair, false)
			draw_circle(head + up * 11 - fwd * 2, 4.0, _col(hair))
			draw_line(head + up * 13 - fwd * 2, head + up * 18 - fwd * 6, _col(Color("#f4f1ea")), 1.6)
			for i in 2:
				draw_arc(head + fwd * 6 - up * 2.5, 2.2 + i * 1.8, -PI * 0.2, PI * 0.9, 8, _col(Color("#1a2a3a")), 0.9)
			draw_arc(head + fwd * 6.5 + up * 3.4, 2.2, PI * 1.05, PI * 1.9, 6, _col(Color("#1a2a3a")), 0.9)
		"comanche":
			# Long braids and an eagle feather.
			_poly(_scalp(head, 10.4, -0.9, PI - 0.45, up, 4.4), hair, false)
			draw_line(head - fwd * 3.2 - up * 2, head - fwd * 2.6 - up * 22, _col(hair), 3.0)
			draw_line(head - fwd * 2.8 - up * 17, head - fwd * 2.6 - up * 19, _col(Color("#c0282a")), 3.2)
			draw_line(head + up * 8 - fwd * 6, head + up * 22 - fwd * 12, _col(Color("#f4f1ea")), 2.6)
			draw_line(head + up * 18 - fwd * 10, head + up * 22 - fwd * 12, _col(Color("#1a1410")), 2.6)
		"inca":
			# Short hair, the llawt'u headband and gold ear spools.
			_poly(_scalp(head, 10.2, -0.5, PI - 0.5, up, 4.4), hair, false)
			draw_line(head - fwd * 10 + up * 4.0, head + fwd * 10 + up * 4.0, _col(Color("#c0282a")), 2.4)
			draw_line(head - fwd * 9 + up * 6, head + fwd * 9 + up * 6, _col(Color("#e3b341")), 1.2)
			draw_circle(head - fwd * 1.2 - up * 1.0, 2.6, _col(Color("#e3b341")))
		"apache":
			# Long hair under a cloth headband.
			_poly(_quad(head - fwd * 6 - up * 1, head - fwd * 7 - up * 18, 3.4, 4.0), hair, false)
			_poly(_scalp(head, 10.6, -1.1, PI - 0.45, up, 4.0), hair, false)
			draw_line(head - fwd * 10 + up * 3.8, head + fwd * 10 + up * 3.8, _col(Color("#b8282a")), 3.0)
		"varangian":
			_poly(_quad(head - fwd * 7 - up * 2, head - fwd * 8.5 - up * 13, 3.0, 2.6), hair, false)
			_poly(_scalp(head, 10.2, -1.0, PI - 0.5, up, 4.4), hair, false)
			_beard(head, up, fwd, hair, true)
		"shaolin":
			# Shaved head: only a shadow of stubble.
			_poly(_scalp(head, 9.9, -0.6, PI - 0.5, up, 4.4), Color(hair, 0.18), false)
		"conquistador":
			_poly(_scalp(head, 10.0, -0.7, PI - 0.5, up, 4.4), hair, false)
			_beard(head, up, fwd, hair)
		"moro":
			# A headcloth, its knot standing up behind.
			_poly(_scalp(head, 11.0, -0.5, PI - 0.3, up), Color("#c8282a"))
			draw_arc(head, 9.0, 0.5, PI - 0.5, 10, _col(Color("#e3b341")), 1.6)
			_poly(PackedVector2Array([head + up * 10 - fwd * 2, head + up * 17 - fwd * 7, head + up * 11 + fwd * 1]), Color("#c8282a"))
			_moustache(head, up, fwd, hair, 2.0)
		"ethiopian":
			# Hair worn full and rounded, and a short beard.
			_poly(_scalp(head, 12.0, -0.9, PI - 0.4, up, 4.6), hair, false)
			_beard(head, up, fwd, hair)
		"joseon":
			# The jeonrip: a soldier's broad-brimmed felt hat, with a red tassel.
			_poly(_scalp(head, 9.9, -0.6, PI - 0.5, up, 4.4), hair, false)
			_poly(_arc_cap(head + up * 4, 7.5, 0.1, PI - 0.1, up), Color("#1a1a1e"))
			_poly(_quad(head - fwd * 15 + up * 4.4, head + fwd * 15 + up * 4.4, 1.3, 1.3), Color("#1a1a1e"))
			draw_polyline(PackedVector2Array([head + up * 11.5, head + up * 13 - fwd * 3, head + up * 7 - fwd * 7]), _col(Color("#c0282a")), 2.4)
			_moustache(head, up, fwd, hair, 2.0)
		"agojie":
			# Hair cut close, under a white cloth band.
			_poly(_scalp(head, 10.0, -0.5, PI - 0.5, up, 4.4), hair, false)
			draw_line(head - fwd * 9.6 + up * 4.2, head + fwd * 9.6 + up * 4.2, _col(Color("#ece6d6")), 2.4)
		"akali":
			# A blue turban, and the uncut beard.
			_poly(_scalp(head, 11.4, -0.4, PI - 0.3, up), Color("#26248a"))
			_poly(PackedVector2Array([head - fwd * 3 + up * 10, head + up * 15 + fwd * 1, head + fwd * 6 + up * 9]), Color("#26248a"))
			draw_arc(head, 9.0, 0.5, PI - 0.5, 10, _col(Color("#3a3aa8")), 1.4)
			_beard(head, up, fwd, hair, true)
		"tlingit":
			# Long hair falling behind, with a ring of red cedar bark.
			_poly(_quad(head - fwd * 6 - up * 1, head - fwd * 7 - up * 18, 3.4, 4.0), hair, false)
			_poly(_scalp(head, 10.6, -1.1, PI - 0.45, up, 4.0), hair, false)
			draw_line(head - fwd * 10 + up * 3.8, head + fwd * 10 + up * 3.8, _col(Color("#a8321e")), 3.0)
		"hawaiian":
			# Short hair, with a ridge left standing along the top.
			_poly(_scalp(head, 10.0, -0.5, PI - 0.5, up, 4.4), hair, false)
			_crest(head, up, fwd, 5.0, 6.0, hair)
		"highlander":
			# The blue bonnet, with a red toorie and the white cockade.
			_poly(_scalp(head, 10.0, -0.7, PI - 0.5, up, 4.4), hair, false)
			_poly(PackedVector2Array([head - fwd * 13 + up * 5, head - fwd * 10 + up * 11, head + fwd * 2 + up * 13, head + fwd * 10 + up * 9,
				head + fwd * 9 + up * 5]), Color("#2a3a7a"))
			draw_line(head - fwd * 9 + up * 5, head + fwd * 9 + up * 5, _col(Color("#d8d0bc")), 1.6)
			draw_circle(head + up * 13.5 - fwd * 1, 2.0, _col(Color("#c0282a")))
			draw_circle(head - fwd * 6 + up * 8.5, 2.6, _col(Color("#f4f1ea")))
		"haudenosaunee":
			# Head plucked bare but for a scalp lock along the crown, with a feather.
			_poly(_scalp(head, 9.9, -0.6, PI - 0.5, up, 4.4), Color(hair, 0.18), false)
			for i in 6:
				var a := lerpf(0.35, 1.9, i / 5.0)
				var o := -fwd * cos(a) + up * sin(a)
				draw_line(head + o * 9.0, head + o * 13.0 - fwd * 1.5, _col(hair), 2.2)
			draw_line(head + up * 10 - fwd * 4, head + up * 22 - fwd * 9, _col(Color("#f4f1ea")), 2.4)
			draw_line(head + up * 18 - fwd * 7.5, head + up * 22 - fwd * 9, _col(Color("#1a1410")), 2.4)
		"janissary":
			# The tall felt börk, folding down the back.
			_poly(PackedVector2Array([head - fwd * 9 + up * 3, head + fwd * 8 + up * 4, head + fwd * 4 + up * 20, head - fwd * 4 + up * 22,
				head - fwd * 14 + up * 2, head - fwd * 13 - up * 10, head - fwd * 9 - up * 6]), Color("#f0ece0"))
			draw_line(head - fwd * 9 + up * 4, head + fwd * 8 + up * 5, _col(GOLD), 2.4)
			_moustache(head, up, fwd, hair, 1.0)
		_:
			_poly(_scalp(head, 9.9, -0.6, PI - 0.5, up, 4.4), hair, false)


## The morion: a combed dome with a brim that sweeps up front and back.
func _morion(head: Vector2, up: Vector2, fwd: Vector2, col: Color) -> void:
	_poly(_scalp(head, 10.4, -0.2, PI - 0.2, up), col)
	_poly(PackedVector2Array([head - fwd * 8 + up * 8, head - fwd * 4 + up * 17, head + fwd * 4 + up * 16.5, head + fwd * 8 + up * 8]), col)
	_poly(PackedVector2Array([head - fwd * 15 + up * 12, head - fwd * 10 + up * 2.5, head + fwd * 10 + up * 2.5, head + fwd * 15 + up * 12,
		head + fwd * 12 + up * 12, head + fwd * 8 + up * 6.5, head - fwd * 8 + up * 6.5, head - fwd * 12 + up * 12]), col)


## A full beard along the jaw, with a moustache. long: past the chin.
func _beard(head: Vector2, up: Vector2, fwd: Vector2, hair: Color, long := false) -> void:
	var tip := 13.5 if long else 11.0
	var pts := PackedVector2Array([head + fwd * 0.8, head + fwd * 2.6 - up * 3.6, head + fwd * 6.8 - up * 5.6,
		head + fwd * 9.0 - up * 5.8, head + fwd * 10.6 - up * 7.4, head + fwd * 8.0 - up * tip, head + fwd * 1.5 - up * (tip - 1.5),
		head - fwd * 2.2 - up * 4.0])
	draw_colored_polygon(pts, _col(hair))
	# Outline only the outer edge, so it reads as hair on the jaw, not a mask.
	draw_polyline(PackedVector2Array([pts[4], pts[5], pts[6], pts[7]]), OUTLINE, 1.2)
	_moustache(head, up, fwd, hair, 1.2)


## A moustache under the nose; droop: how far its ends hang.
func _moustache(head: Vector2, up: Vector2, fwd: Vector2, hair: Color, droop: float) -> void:
	draw_polyline(PackedVector2Array([head + fwd * 6.4 - up * (4.4 + droop * 0.5), head + fwd * 7.8 - up * 4.0,
		head + fwd * 9.6 - up * 4.0, head + fwd * 9.9 - up * (4.2 + droop)]), _col(hair), 1.8)


func _crest(head: Vector2, up: Vector2, fwd: Vector2, rise: float, spread: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var a := PI * i / 8.0
		pts.append(head + up * (9 + sin(a) * rise * 0.6) + fwd * (cos(a) * spread) - fwd * 2)
	for i in 9:
		var a := PI * (8 - i) / 8.0
		pts.append(head + up * (8 + sin(a) * rise) + fwd * (cos(a) * (spread + 4)) - fwd * 4)
	_poly(pts, color)


## A cap over the top of the head, from angle a0 to a1 measured from the
## back of the head over the top to the front.
func _arc_cap(head: Vector2, r: float, a0: float, a1: float, up: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var fwd := up.rotated(PI / 2)
	for i in 13:
		var a := lerpf(a0, a1, i / 12.0)
		pts.append(head - fwd * cos(a) * r + up * sin(a) * r)
	return pts


func _draw_weapon(b: Body, hand: Vector2, dir: Vector2) -> void:
	var id := b.weapon
	var k := _kind(id)
	var n := dir.rotated(PI / 2)
	var steel := STEEL
	match k:
		"sword":
			var l := float(LENGTH.get(id, 44))
			draw_line(hand - dir * 8, hand + dir * 3, _col(Color("#2a1f18")), 3.5)
			var curve: float = CURVE.get(id, 0.0)
			var tip := hand + dir * (3 + l) + n * curve
			var w := 3.2 if id in ["kopis", "kopis-persian", "khanda", "akali-khanda", "agojie-cutlass"] else 2.4
			if id == "kris":
				# The wavy kalis blade: both edges ripple in step.
				var edge_a := PackedVector2Array()
				var edge_b := PackedVector2Array()
				for i in 9:
					var f := i / 8.0
					var mid := hand + dir * (3 + l * 0.94 * f) + n * sin(f * TAU * 2.5) * 1.5 * (1.0 - f * 0.4)
					var hw := lerpf(3.2, 1.6, f)
					edge_a.append(mid + n * hw)
					edge_b.append(mid - n * hw)
				edge_b.reverse()
				edge_a.append(tip)
				edge_a.append_array(edge_b)
				_poly(edge_a, steel)
			elif id == "barong":
				# Leaf-shaped: broadest past the middle.
				_poly(PackedVector2Array([hand + dir * 3 + n * 2.4, hand + dir * (3 + l * 0.6) + n * 5.2, tip,
					hand + dir * (3 + l * 0.6) - n * 3.4, hand + dir * 3 - n * 2.4]), steel)
			elif id == "shotel":
				# The sickle: up and over, the point coming round in front.
				_curved_blade(hand, dir, n, [Vector2(3, 0), Vector2(12, -6), Vector2(22, -9), Vector2(32, -8), Vector2(40, -3),
					Vector2(44, 4), Vector2(43, 11)], 2.4, steel)
			elif id == "agojie-razor":
				# A huge folding razor, opened: a broad, square-ended blade.
				_poly(PackedVector2Array([hand + dir * 3 - n * 2.5, hand + dir * (l - 2) - n * 2.5, hand + dir * (l + 3) - n * 1,
					hand + dir * (l + 4) + n * 2.5, hand + dir * (l + 1) + n * 5.5, hand + dir * (l - 6) + n * 6.5, hand + dir * 10 + n * 5,
					hand + dir * 3 + n * 2.5]), steel)
				draw_line(hand + dir * 6 + n * 4.6, hand + dir * (l - 4) + n * 5.6, _col(steel.lightened(0.35)), 1.0)
			elif id == "kampilan":
				# Widens to the tip, with a prong on the back edge.
				_poly(PackedVector2Array([hand + dir * 3 + n * 2.0, hand + dir * (1 + l) + n * 4.6, hand + dir * (5 + l),
					hand + dir * (1 + l) - n * 3.4, hand + dir * 3 - n * 2.0]), steel)
				draw_line(hand + dir * (l - 3) + n * 4.2, hand + dir * (l + 1) + n * 8.0, _col(steel), 1.8)
			else:
				_poly(PackedVector2Array([hand + dir * 3 + n * w, hand + dir * (3 + l * 0.5) + n * (w + curve * 0.6), tip,
					hand + dir * (3 + l * 0.5) - n * (w - curve * 0.6), hand + dir * 3 - n * w]), steel)
			if id in ["katana", "nodachi"]:
				draw_circle(hand + dir * 3, 3.0, _col(GOLD))
			elif id == "yatagan":
				draw_circle(hand - dir * 8, 2.6, _col(Color("#e8e2d0")))  # eared pommel, no guard
			elif id == "zweihander":
				draw_line(hand + dir * 3 + n * 10, hand + dir * 3 - n * 10, _col(Color("#3a3a40")), 3.0)
				draw_line(hand - dir * 16, hand - dir * 6, _col(Color("#2a1f18")), 3.5)  # long grip
			elif id == "katzbalger":
				draw_polyline(PackedVector2Array([hand + dir * 6 + n * 7, hand + dir * 3 + n * 3, hand + dir * 3 - n * 3, hand + dir * 0 - n * 7]),
					_col(Color("#3a3a40")), 2.4)
			elif id == "pata":
				_poly(_quad(hand - dir * 10, hand + dir * 5, 5.0, 4.0), STEEL)  # gauntlet over the forearm
			elif id in ["conq-sword", "toledo-blade"]:
				# Cross, with a knuckle bow round the fingers.
				draw_line(hand + dir * 3 + n * 8, hand + dir * 3 - n * 8, _col(Color("#3a3a40")), 2.6)
				draw_polyline(PackedVector2Array([hand + dir * 3 + n * 4, hand - dir * 2 + n * 7, hand - dir * 8 + n * 3]), _col(Color("#3a3a40")), 1.8)
			elif id == "kris":
				# A broad guard on one side and a hooked pommel.
				_poly(_quad(hand + dir * 1.5, hand + dir * 4.5, 5.5, 3.5), steel)
				draw_line(hand - dir * 8, hand - dir * 11 - n * 4, _col(WOOD.darkened(0.2)), 3.0)
			elif id == "kampilan":
				# Cross guard and a forked pommel.
				draw_line(hand + dir * 3 + n * 6, hand + dir * 3 - n * 6, _col(Color("#3a3a40")), 2.6)
				draw_line(hand - dir * 16, hand - dir * 6, _col(Color("#2a1f18")), 3.5)
				for sgn in [1.0, -1.0]:
					draw_line(hand - dir * 16, hand - dir * 20 + n * 4 * sgn, _col(WOOD.darkened(0.2)), 2.6)
			elif id == "barong":
				draw_line(hand - dir * 8, hand - dir * 11 + n * 3, _col(Color("#c8b890")), 3.0)  # cockatoo pommel
			elif id in ["talwar", "tulwar"]:
				draw_line(hand + dir * 3 + n * 6, hand + dir * 3 - n * 6, _col(Color("#3a3a40")), 3.0)
				draw_circle(hand - dir * 9, 3.0, _col(Color("#3a3a40")))  # disc pommel
			elif id == "shotel":
				pass  # a plain horn grip, no guard
			elif id == "agojie-razor":
				draw_line(hand - dir * 16, hand - dir * 6, _col(Color("#2a1f18")), 3.5)  # long grip
				draw_circle(hand + dir * 3, 2.0, _col(BRONZE))  # the hinge
			elif id in ["hwando", "ssangsudo"]:
				draw_circle(hand + dir * 3, 3.0, _col(BRONZE))  # round guard
				if id == "ssangsudo":
					draw_line(hand - dir * 16, hand - dir * 6, _col(Color("#2a1f18")), 3.5)
			elif id == "broadsword":
				# The basket hilt: a steel cage round the hand.
				var cage := Color("#5a5e66")
				draw_arc(hand + dir * 0.5, 7.0, dir.angle() - 1.9, dir.angle() + 1.9, 10, _col(cage), 2.4)
				draw_line(hand + dir * 3 + n * 7, hand - dir * 7 + n * 3, _col(cage), 1.6)
				draw_circle(hand - dir * 9, 2.2, _col(cage))
			elif id == "claymore":
				# A long grip, and quillons sloping to the blade with quatrefoil ends.
				var hilt := Color("#3a3a40")
				draw_line(hand - dir * 18, hand - dir * 6, _col(Color("#2a1f18")), 3.5)
				draw_circle(hand - dir * 19, 2.4, _col(hilt))
				for sgn in [1.0, -1.0]:
					var end: Vector2 = hand + dir * 9 + n * 11 * sgn
					draw_line(hand + dir * 3, end, _col(hilt), 2.6)
					for q in 4:
						draw_circle(end + Vector2.from_angle(q * PI / 2) * 1.6, 1.3, _col(hilt))
			else:
				draw_line(hand + dir * 3 + n * 7, hand + dir * 3 - n * 7, _col(Color("#3a3a40")), 3.0)
		"dagger" when id == "shaolin-quan":
			pass  # bare hands
		"dagger" when id == "bagh-nakh":
			for i in 4:
				var base := hand + n * (-4.5 + i * 3.0)
				draw_line(base, base + dir * 7 + n * 2, _col(steel), 1.4)
		"dagger" when id in ["katar", "akali-katar"]:
			draw_line(hand - n * 4, hand + n * 4, _col(Color("#3a3a40")), 2.0)
			draw_line(hand + n * 4, hand + n * 4 + dir * 6, _col(Color("#3a3a40")), 2.0)
			draw_line(hand - n * 4, hand - n * 4 + dir * 6, _col(Color("#3a3a40")), 2.0)
			_poly(PackedVector2Array([hand + dir * 6 + n * 3.5, hand + dir * 24, hand + dir * 6 - n * 3.5]), steel)
		"dagger" when id == "shark-knife":
			# A few sharks' teeth lashed to a grip held in the fist.
			draw_line(hand - n * 3.5, hand + n * 3.5, _col(WOOD.darkened(0.2)), 3.0)
			for i in 3:
				var tb := hand + n * (-3.0 + i * 3.0) + dir * 1.5
				_poly(PackedVector2Array([tb - n * 1.2, tb + dir * 5.5, tb + n * 1.2]), Color("#f0ead8"))
		"dagger" when id == "double-dagger":
			# A blade at each end of the grip, the upper one short.
			draw_line(hand - dir * 5, hand + dir * 2, _col(Color("#2a1f18")), 3.0)
			_poly(PackedVector2Array([hand + dir * 2 + n * 2.4, hand + dir * 20, hand + dir * 2 - n * 2.4]), steel)
			_poly(PackedVector2Array([hand - dir * 5 + n * 2, hand - dir * 13, hand - dir * 5 - n * 2]), steel)
		"dagger":
			draw_line(hand - dir * 5, hand + dir * 2, _col(Color("#2a1f18")), 3.0)
			_poly(PackedVector2Array([hand + dir * 2 + n * 2, hand + dir * 18, hand + dir * 2 - n * 2]),
				Color("#2a2a2e") if id == "tecpatl" else (Color("#5a3a22") if id == "pahoa" else steel))
			draw_line(hand + dir * 2 + n * 4, hand + dir * 2 - n * 4, _col(Color("#3a3a40")), 2.0)
		"axe":
			draw_line(hand - dir * 8, hand + dir * 36, _col(WOOD), 3.0)
			_poly(PackedVector2Array([hand + dir * 28 - n * 1, hand + dir * 24 + n * 12, hand + dir * 38 + n * 13, hand + dir * 36 - n * 1]), steel)
		"mace", "club":
			var l := float(LENGTH.get(id, 36))
			var col := WOOD if id in ["quauhololli", "iwisa", "macana", "comanche-club", "apache-club", "champi", "short-staff", "agojie-club",
				"tlingit-club", "ball-club", "gunstock-club"] else (IRON if id == "kanabo" else Color("#5a4a3a"))
			draw_line(hand - dir * 8, hand + dir * l, _col(col), 4.0 if id == "kanabo" else 3.0)
			if id == "kanabo":
				_poly(_quad(hand + dir * 12, hand + dir * l, 3.0, 4.5), IRON)
				for i in 4:
					draw_circle(hand + dir * (18 + i * 7) + n * 4.5, 1.2, _col(steel))
			elif id == "short-staff":
				pass  # a plain cudgel
			elif id == "gunstock-club":
				# Shaped like a musket's stock, with an iron blade set in the angle.
				_poly(PackedVector2Array([hand - dir * 8 + n * 1.6, hand + dir * (l - 2) + n * 2.2, hand + dir * (l + 1) - n * 1,
					hand + dir * (l - 3) - n * 8, hand + dir * 16 - n * 3, hand - dir * 8 - n * 1.6]), WOOD.darkened(0.1))
				_poly(PackedVector2Array([hand + dir * 14 - n * 2.5, hand + dir * 17 - n * 10, hand + dir * 20 - n * 3.5]), steel)
			else:
				draw_circle(hand + dir * l, 6.5, OUTLINE)
				var head_col: Color = steel if id in ["mace", "mongol-mace", "bozdogan", "dabbus", "war-hammer", "siderorabdion", "gurj"] else WOOD.darkened(0.2)
				if id in ["comanche-club", "apache-club"]:
					head_col = Color("#8a8580")
				elif id == "champi":
					head_col = BRONZE
				draw_circle(hand + dir * l, 5.3, _col(head_col))
				if id == "war-hammer":
					_poly(_quad(hand + dir * l + n * 7, hand + dir * l - n * 3, 3.0, 3.0), STEEL)
					_poly(PackedVector2Array([hand + dir * l - n * 3, hand + dir * l - n * 12, hand + dir * (l + 2) - n * 3]), STEEL)
				if id == "champi":
					for a in 6:
						var fl := Vector2.from_angle(a * PI / 3) * 8.5
						_poly(PackedVector2Array([hand + dir * l + fl.rotated(0.35) * 0.5, hand + dir * l + fl, hand + dir * l + fl.rotated(-0.35) * 0.5]), BRONZE)
				if id in ["mongol-mace", "bozdogan", "dabbus", "siderorabdion", "gurj"]:
					for a in 4:
						var fl := Vector2.from_angle(a * PI / 2 + 0.4) * 6.5
						draw_line(hand + dir * l, hand + dir * l + fl, _col(IRON), 2.0)
		"khopesh":
			draw_line(hand - dir * 7, hand + dir * 4, _col(Color("#2a1f18")), 3.5)
			var kc := BRONZE.lightened(0.15)
			draw_line(hand + dir * 4, hand + dir * 18, _col(kc), 3.0)
			var hook := PackedVector2Array()
			for i in 9:
				var a := lerpf(-PI * 0.95, PI * 0.15, i / 8.0)
				hook.append(hand + dir * 26 + (dir * cos(a) + n * sin(a)) * 9.0)
			draw_polyline(hook, _col(kc), 4.0)
		"iklwa":
			draw_line(hand - dir * 10, hand + dir * 20, _col(WOOD), 3.0)
			_poly(PackedVector2Array([hand + dir * 18 - n * 2.5, hand + dir * 24 - n * 4, hand + dir * 42, hand + dir * 24 + n * 4,
				hand + dir * 18 + n * 2.5]), steel)
		"net":
			var bundle := hand + n * 4
			draw_circle(bundle, 7.0, _col(Color("#cfc8b8")))
			draw_arc(bundle, 7.0, 0, TAU, 12, _col(Color("#9a9080")), 1.0)
			draw_line(bundle - n * 7, bundle + n * 7, _col(Color("#9a9080")), 1.0)
			draw_line(bundle - dir * 7, bundle + dir * 7, _col(Color("#9a9080")), 1.0)
		"bolas" when id == "pikoi":
			# One weight on a long cord, the rest of the cord coiled in the hand.
			var weight := hand + n * 10 + dir * 2
			draw_line(hand, weight, _col(Color("#8a7350")), 1.0)
			draw_arc(hand + n * 3, 3.0, 0, TAU, 10, _col(Color("#8a7350")), 1.0)
			draw_circle(weight, 3.0, _col(Color("#6a6460")))
		"chakram":
			# A steel quoit, ready to spin off the finger.
			draw_arc(hand + dir * 5, 6.0, 0, TAU, 16, OUTLINE, 3.6)
			draw_arc(hand + dir * 5, 6.0, 0, TAU, 16, _col(steel), 2.2)
		"bolas":
			for i in 3:
				var stone := hand + n * (7 + i * 3) + dir * (i - 1) * 6
				draw_line(hand, stone, _col(Color("#8a7350")), 1.0)
				draw_circle(stone, 2.6, _col(Color("#7a7570")))
		"patu" when id == "leiomano":
			# A paddle of hard wood edged with sharks' teeth, a cord at the grip.
			draw_line(hand - dir * 6, hand + dir * 4, _col(WOOD.darkened(0.3)), 3.0)
			for i in 5:
				for sgn in [1.0, -1.0]:
					var at: Vector2 = hand + dir * (9 + i * 4) + n * sgn * 5.0
					_poly(PackedVector2Array([at - dir * 1.4, at + n * sgn * 3.2, at + dir * 1.4]), Color("#f0ead8"), false)
			_poly(PackedVector2Array([hand + dir * 4 + n * 2, hand + dir * 12 + n * 5.5, hand + dir * 24 + n * 5, hand + dir * 30,
				hand + dir * 24 - n * 5, hand + dir * 12 - n * 5.5, hand + dir * 4 - n * 2]), Color("#5a3a22"))
			draw_circle(hand - dir * 7, 1.8, _col(Color("#c8b890")))
		"patu":
			var col := Color("#3f7a4a") if id == "mere-pounamu" else (Color("#8a8580") if id == "patu" else
				(Color("#e8e0c8") if id == "whalebone-club" else WOOD.darkened(0.15)))
			draw_line(hand - dir * 6, hand + dir * 4, _col(col.darkened(0.2)), 3.0)
			_poly(PackedVector2Array([hand + dir * 4 + n * 2, hand + dir * 14 + n * 5, hand + dir * 26 + n * 4, hand + dir * 31,
				hand + dir * 26 - n * 4, hand + dir * 14 - n * 5, hand + dir * 4 - n * 2]), col)
			if id == "wahaika":
				draw_arc(hand + dir * 18 - n * 5, 3.0, -PI / 2, PI / 2, 6, _col(WOOD.darkened(0.5)), 1.4)
			draw_circle(hand - dir * 7, 1.8, _col(Color("#e8e2d0")))  # wrist cord hole
		"staff":
			var front := hand + dir * 44
			var back := hand - dir * 30
			var shaft := WOOD.darkened(0.25)
			if id in ["shaolin-staff", "iron-staff", "monk-spade"]:
				# Held near the middle.
				front = hand + dir * 40
				back = hand - dir * 36
				shaft = WOOD.lightened(0.1) if id == "shaolin-staff" else WOOD.darkened(0.1)
			draw_line(back, front, _col(shaft), 3.0)
			if id == "shaolin-staff":
				pass  # a plain staff
			elif id == "iron-staff":
				draw_line(front - dir * 7, front, _col(IRON), 4.0)
				draw_line(back, back + dir * 7, _col(IRON), 4.0)
			elif id == "monk-spade":
				# A spade blade in front, a crescent behind.
				_poly(PackedVector2Array([front - n * 2.5, front + dir * 2 - n * 6, front + dir * 11 - n * 6, front + dir * 13,
					front + dir * 11 + n * 6, front + dir * 2 + n * 6, front + n * 2.5]), steel)
				var cres := PackedVector2Array()
				for i in 9:
					var a := lerpf(-PI * 0.8, PI * 0.8, i / 8.0)
					cres.append(back - dir * 4 + (dir * cos(a) + n * sin(a)) * 7.0)
				draw_polyline(cres, _col(steel), 2.6)
			elif id == "tewhatewha":
				_poly(PackedVector2Array([front - dir * 2 + n * 1, front + dir * 2 + n * 12, front + dir * 10 + n * 10, front + dir * 6 - n * 1]),
					WOOD.darkened(0.25))
				draw_circle(front + dir * 4 + n * 12, 2.0, _col(Color("#f4f1ea")))  # feather bunch
			else:
				_poly(_quad(front - dir * 14, front + dir * 2, 2.2, 4.2), WOOD.darkened(0.25))  # flat striking blade
				draw_circle(back, 3.5, _col(Color("#c0282a")))  # red feather collar
				draw_circle(back - dir * 3, 2.4, _col(Color("#f4f1ea")))  # dog-hair tuft
		"flail":
			var top := hand + dir * 44
			draw_line(hand - dir * 20, top, _col(WOOD), 3.0)
			var swing := top + (dir.rotated(0.9 * (1.0 if b.extend >= 0.0 else -1.0))) * 6
			draw_line(top, swing, _col(IRON), 1.6)
			_poly(_quad(swing, swing + dir.rotated(1.1) * 26, 3.0, 3.5), WOOD.darkened(0.15))
			for i in 3:
				draw_circle(swing + dir.rotated(1.1) * (8 + i * 7), 1.2, _col(IRON))
		"sling":
			var pouch := hand + dir * 6 + n * (14 if b.extend >= 0.0 else -14)
			draw_line(hand, pouch, _col(Color("#8a7350")), 1.2)
			draw_circle(pouch, 2.6, _col(Color("#6a5638")))
		"macuahuitl":
			var l := float(LENGTH.get(id, 42))
			draw_line(hand - dir * 8, hand + dir * 4, _col(WOOD), 3.0)
			_poly(_quad(hand + dir * 4, hand + dir * l, 3.0, 4.5), Color("#8a6038"))
			for i in int(l / 6):
				var p := hand + dir * (8 + i * 6)
				for sgn in [1.0, -1.0]:
					_poly(PackedVector2Array([p + n * 3.5 * sgn, p + n * 7 * sgn + dir * 1.5, p + n * 3.5 * sgn + dir * 3]), Color("#1d1d22"), false)
		"spear", "glaive", "poleaxe", "longaxe":
			var back := hand - dir * 34
			var tip := hand + dir * 74
			draw_line(back, tip, _col(WOOD), 3.0)
			if k == "spear":
				_poly(PackedVector2Array([tip - n * 3, tip + dir * 12, tip + n * 3, tip - dir * 4]),
					Color("#1d1d22") if id == "tepoztopilli" else (WOOD.darkened(0.3) if id in ["ihe", "pololu"] else steel))
				if id == "dangpa":
					# The trident's side prongs curve out and forward.
					for sgn in [1.0, -1.0]:
						draw_polyline(PackedVector2Array([tip - dir * 3, tip - dir * 1 + n * sgn * 6, tip + dir * 9 + n * sgn * 7.5]), _col(steel), 2.0)
				if id == "fuscina":
					for sgn in [1.0, -1.0]:
						draw_line(tip + n * sgn * 5 - dir * 2, tip + n * sgn * 5 + dir * 10, _col(steel), 1.8)
					draw_line(tip - n * 5, tip + n * 5, _col(steel), 1.8)
				if id == "monk-spear":
					draw_circle(tip - dir * 3, 3.2, _col(Color("#c0282a")))  # horsehair tassel
				if id == "langxian":
					for i in 5:
						var at := tip - dir * (6 + i * 6)
						var sgn := 1.0 if i % 2 == 0 else -1.0
						draw_line(at, at + n * sgn * (10 - i) - dir * 4, _col(Color("#6a7a3a")), 1.4)
			elif k == "glaive" and id == "lochaber-axe":
				# A long cleaver blade on two sockets, rising past the shaft's end, and a hook.
				_poly(PackedVector2Array([tip - dir * 18 - n * 1.5, tip - dir * 22 - n * 9, tip + dir * 10 - n * 10, tip + dir * 14 - n * 2,
					tip + dir * 6 - n * 1.5]), steel)
				draw_polyline(PackedVector2Array([tip, tip + dir * 5 + n * 1, tip + dir * 6 + n * 5, tip + dir * 3 + n * 6]), _col(steel), 1.8)
			elif k == "glaive":
				_poly(PackedVector2Array([tip - n * 2, tip + dir * 20 - n * 4, tip + dir * 2 + n * 3]), steel)
			elif k == "poleaxe":
				_poly(PackedVector2Array([tip - dir * 8, tip - dir * 10 + n * 10, tip + dir * 2 + n * 11, tip]), steel)
				_poly(PackedVector2Array([tip - dir * 6, tip - dir * 6 - n * 6, tip - n * 6, tip]), steel)
				_poly(PackedVector2Array([tip - n * 2, tip + dir * 10, tip + n * 2]), steel)
			else:
				_poly(PackedVector2Array([tip - dir * 12, tip - dir * 16 + n * 16, tip + dir * 4 + n * 18, tip + dir * 2]), steel)
		"bow":
			var top := hand + n * -30
			var bot := hand + n * 30
			var bend := dir * 9
			draw_polyline(PackedVector2Array([top - dir * 2, hand - n * 18 + bend, hand + bend, hand + n * 18 + bend, bot - dir * 2]),
				_col(Color("#5a3a22")), 3.0)
			var pull := hand - dir * (8 + maxf(0.0, -b.extend) * 18)
			draw_polyline(PackedVector2Array([top - dir * 2, pull, bot - dir * 2]), Color(0.9, 0.9, 0.85, 0.8), 1.0)
			if b.extend < 0.0:
				draw_line(pull, pull + dir * 40, _col(Color("#c8b28a")), 1.6)
		"crossbow":
			_poly(_quad(hand - dir * 12, hand + dir * 24, 2.5, 2.0), WOOD)
			draw_polyline(PackedVector2Array([hand + dir * 18 + n * 13, hand + dir * 22, hand + dir * 18 - n * 13]), _col(IRON), 2.5)
			draw_line(hand + dir * 18 + n * 13, hand + dir * 6, Color(0.9, 0.9, 0.85, 0.7), 1.0)
			draw_line(hand + dir * 18 - n * 13, hand + dir * 6, Color(0.9, 0.9, 0.85, 0.7), 1.0)
		"gun" when id in PISTOLS:
			# All steel: a scroll butt and a short barrel.
			_poly(PackedVector2Array([hand - dir * 2 + n * 2, hand - dir * 2 - n * 2, hand - dir * 9 - n * 1, hand - dir * 10 + n * 6,
				hand - dir * 7 + n * 7]), Color("#9aa2aa"))
			draw_line(hand - dir * 2, hand + dir * 18, _col(Color("#6a7078")), 3.0)
		"gun":
			_poly(PackedVector2Array([hand - dir * 18 + n * 4, hand - dir * 2 + n * 2, hand - dir * 2 - n * 2, hand - dir * 18 - n * 1]), WOOD)
			draw_line(hand - dir * 2, hand + dir * 42, _col(IRON), 3.5)
		"javelin":
			var back := hand - dir * 24
			var tip := hand + dir * 34
			draw_line(back, tip, _col(WOOD if id != "pilum" else WOOD), 2.2)
			if id == "pilum":
				draw_line(hand + dir * 10, tip, _col(IRON), 1.6)
			_poly(PackedVector2Array([tip - n * 2, tip + dir * 8, tip + n * 2]), steel if id != "atlatl" else Color("#1d1d22"))


## A blade along a curved line, given as points (along, across) from the
## hand, tapering from half-width w0 to the point.
func _curved_blade(hand: Vector2, dir: Vector2, n: Vector2, line: Array, w0: float, col: Color) -> void:
	var pts: Array[Vector2] = []
	for q in line:
		pts.append(hand + dir * q.x + n * q.y)
	var m := pts.size()
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in m - 1:
		var across := (pts[i + 1] - pts[maxi(i - 1, 0)]).normalized().rotated(PI / 2)
		var hw := w0 * (1.0 - float(i) / (m - 1))
		a.append(pts[i] + across * hw)
		b.append(pts[i] - across * hw)
	b.reverse()
	a.append(pts[m - 1])
	a.append_array(b)
	_poly(a, col)


func _draw_shield(id: String, c: Vector2, body_xf: Transform2D, tunic: Color) -> void:
	# Seen at an angle: squashed across.
	draw_set_transform_matrix(body_xf * Transform2D(0, Vector2(0.55, 1.0), 0, c))
	match id:
		"heater-shield":
			var pts := PackedVector2Array([Vector2(-15, -18), Vector2(15, -18), Vector2(15, 0), Vector2(0, 20), Vector2(-15, 0)])
			_poly(pts, tunic.lightened(0.15))
			_poly(PackedVector2Array([Vector2(-15, -18), Vector2(15, -18), Vector2(15, -10), Vector2(-15, -10)]), Color("#e8e2d0"))
		"round-shield":
			draw_circle(Vector2.ZERO, 19.5, OUTLINE)
			draw_circle(Vector2.ZERO, 18, _col(Color("#c4a46a")))
			for i in 4:
				draw_line(Vector2(-18, -12 + i * 8), Vector2(18, -12 + i * 8), _col(Color("#9a7c4a")), 1.0)
			draw_arc(Vector2.ZERO, 18, 0, TAU, 24, _col(tunic), 3.0)
			draw_circle(Vector2.ZERO, 5, _col(IRON))
		"scutum":
			_poly(PackedVector2Array([Vector2(-14, -26), Vector2(14, -26), Vector2(14, 26), Vector2(-14, 26)]), Color("#9c2a22"))
			draw_circle(Vector2.ZERO, 5, _col(BRONZE))
			draw_line(Vector2(-10, -20), Vector2(10, -20), _col(GOLD), 1.6)
			draw_line(Vector2(-10, 20), Vector2(10, 20), _col(GOLD), 1.6)
		"aspis":
			draw_circle(Vector2.ZERO, 23.5, OUTLINE)
			draw_circle(Vector2.ZERO, 22, _col(BRONZE))
			draw_arc(Vector2.ZERO, 22, 0, TAU, 28, _col(BRONZE.darkened(0.3)), 2.5)
			draw_line(Vector2(0, -10), Vector2(-8, 10), _col(Color("#8c1e18")), 3.0)
			draw_line(Vector2(0, -10), Vector2(8, 10), _col(Color("#8c1e18")), 3.0)
		"chimalli":
			for i in 7:
				var x := -12.0 + i * 4.0
				_poly(PackedVector2Array([Vector2(x - 2, 14), Vector2(x + 2, 14), Vector2(x, 24)]),
					[Color("#2f8a4a"), Color("#c23a2a"), Color("#e3b341")][i % 3], false)
			draw_circle(Vector2.ZERO, 18.5, OUTLINE)
			draw_circle(Vector2.ZERO, 17, _col(Color("#e9e0c6")))
			draw_arc(Vector2.ZERO, 11, 0, TAU, 20, _col(Color("#2a6e8a")), 4.0)
			draw_circle(Vector2.ZERO, 4, _col(Color("#c23a2a")))
		"mongol-shield":
			draw_circle(Vector2.ZERO, 15.5, OUTLINE)
			draw_circle(Vector2.ZERO, 14, _col(Color("#b89a62")))
			for r in [4.0, 8.0, 12.0]:
				draw_arc(Vector2.ZERO, r, 0, TAU, 20, _col(Color("#8a6f42")), 1.2)
		"isihlangu", "white-shield":
			var white := id == "white-shield"
			var pts := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				pts.append(Vector2(cos(a) * 15, sin(a) * 30))
			_poly(pts, Color("#f2efe6") if white else Color("#e8e0cc"))
			for sp in ([[-6, -14, 5], [5, 8, 6]] if white else [[-6, -14, 6], [5, 6, 7], [-4, 18, 5]]):
				draw_circle(Vector2(sp[0], sp[1]), sp[2], _col(Color("#2a2420")))
			draw_line(Vector2(0, -34), Vector2(0, 34), _col(WOOD), 2.4)
			for i in 5:
				draw_line(Vector2(-2.5, -18 + i * 9), Vector2(2.5, -18 + i * 9), _col(Color("#3a2a1a")), 1.4)
		"celt-shield":
			var pts := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				pts.append(Vector2(cos(a) * 15, sin(a) * 28))
			_poly(pts, Color("#3f7a3a"))
			draw_line(Vector2(0, -26), Vector2(0, 26), _col(Color("#c9a24a")), 3.0)
			_poly(PackedVector2Array([Vector2(-6, -5), Vector2(6, -5), Vector2(6, 5), Vector2(-6, 5)]), IRON)
		"dhal", "akali-dhal":
			draw_circle(Vector2.ZERO, 18.5, OUTLINE)
			draw_circle(Vector2.ZERO, 17, _col(Color("#3a2a20")))
			draw_arc(Vector2.ZERO, 16, 0, TAU, 24, _col(GOLD), 1.4)
			for a in 4:
				draw_circle(Vector2.from_angle(a * PI / 2 + PI / 4) * 6, 2.4, _col(GOLD))
		"tengpai", "deungpae":
			draw_circle(Vector2.ZERO, 19.5, OUTLINE)
			draw_circle(Vector2.ZERO, 18, _col(Color("#c8a865")))
			for r in [4.0, 7.0, 10.0, 13.0, 16.0]:
				draw_arc(Vector2.ZERO, r, 0, TAU, 24, _col(Color("#a8884a")), 1.0)
			draw_circle(Vector2.ZERO, 5, _col(Color("#c0282a") if id == "tengpai" else Color("#2a4a7a")))
		"egypt-shield":
			var pts := PackedVector2Array([Vector2(-13, 24), Vector2(13, 24), Vector2(13, -14)])
			for i in 9:
				var a := lerpf(0.0, PI, i / 8.0)
				pts.append(Vector2(cos(a) * 13, -14 - sin(a) * 10))
			pts.append(Vector2(-13, -14))
			_poly(pts, Color("#f0eadc"))
			for sp in [[-5, -10, 5], [5, 6, 6], [-4, 16, 4]]:
				draw_circle(Vector2(sp[0], sp[1]), sp[2], _col(Color("#6a3a1a")))
		"spara":
			_poly(PackedVector2Array([Vector2(-15, -30), Vector2(15, -30), Vector2(15, 30), Vector2(-15, 30)]), Color("#c8a865"))
			for i in 7:
				draw_line(Vector2(-15, -24 + i * 8), Vector2(15, -24 + i * 8), _col(Color("#9a7c4a")), 1.0)
			for i in 4:
				draw_line(Vector2(-9 + i * 6, -30), Vector2(-9 + i * 6, 30), _col(Color("#9a7c4a")), 1.0)
		"turs":
			draw_circle(Vector2.ZERO, 17.5, OUTLINE)
			draw_circle(Vector2.ZERO, 16, _col(Color("#a82a2a")))
			draw_arc(Vector2.ZERO, 12, 0, TAU, 24, _col(GOLD), 2.0)
			draw_circle(Vector2.ZERO, 4.5, _col(STEEL))
		"glad-scutum":
			_poly(PackedVector2Array([Vector2(-14, -26), Vector2(14, -26), Vector2(14, 26), Vector2(-14, 26)]), Color("#2a5a8a"))
			draw_circle(Vector2.ZERO, 5, _col(BRONZE))
			draw_line(Vector2(-10, -18), Vector2(0, -6), _col(GOLD), 1.6)
			draw_line(Vector2(10, -18), Vector2(0, -6), _col(GOLD), 1.6)
		"parmula":
			_poly(PackedVector2Array([Vector2(-11, -13), Vector2(11, -13), Vector2(11, 13), Vector2(-11, 13)]), Color("#8a6a2a"))
			draw_circle(Vector2.ZERO, 3.5, _col(BRONZE))
		"pavise":
			_poly(PackedVector2Array([Vector2(-16, -34), Vector2(16, -34), Vector2(16, 30), Vector2(-16, 30)]), Color("#1a1a1e"))
			draw_line(Vector2(0, -34), Vector2(0, 30), _col(Color("#2a2a30")), 3.0)
			_poly(PackedVector2Array([Vector2(-8, -16), Vector2(8, -16), Vector2(3, -2), Vector2(3, 6), Vector2(8, 10), Vector2(-8, 10),
				Vector2(-3, 6), Vector2(-3, -2)]), Color("#c0282a"))  # the chalice
		"buffalo-shield":
			draw_circle(Vector2.ZERO, 18.5, OUTLINE)
			draw_circle(Vector2.ZERO, 17, _col(Color("#e0cfa4")))
			draw_arc(Vector2.ZERO, 11, PI, TAU, 14, _col(Color("#2a5a8a")), 3.0)
			draw_arc(Vector2.ZERO, 11, 0, PI, 14, _col(Color("#b8282a")), 3.0)
			draw_circle(Vector2.ZERO, 3.5, _col(Color("#1a1410")))
			for i in 4:
				var x := -9.0 + i * 6.0
				draw_line(Vector2(x, 16), Vector2(x - 1, 27), _col(Color("#f4f1ea")), 2.2)
				draw_line(Vector2(x - 1, 24), Vector2(x - 1, 27), _col(Color("#1a1410")), 2.2)
		"inca-shield":
			_poly(PackedVector2Array([Vector2(-13, -16), Vector2(13, -16), Vector2(13, 10), Vector2(-13, 10)]), Color("#c8a050"))
			for i in 4:
				for j in 3:
					if (i + j) % 2 == 0:
						_poly(PackedVector2Array([Vector2(-12 + i * 6, -15 + j * 8), Vector2(-7 + i * 6, -15 + j * 8),
							Vector2(-7 + i * 6, -9 + j * 8), Vector2(-12 + i * 6, -9 + j * 8)]), Color("#1a1410"), false)
			_poly(PackedVector2Array([Vector2(-13, 10), Vector2(13, 10), Vector2(11, 24), Vector2(-11, 24)]), Color("#c0282a"))
		"apache-shield":
			draw_circle(Vector2.ZERO, 16.5, OUTLINE)
			draw_circle(Vector2.ZERO, 15, _col(Color("#c8b080")))
			draw_line(Vector2(0, -13), Vector2(0, 13), _col(Color("#2a5a8a")), 2.4)
			draw_line(Vector2(-13, 0), Vector2(13, 0), _col(Color("#2a5a8a")), 2.4)
			draw_circle(Vector2.ZERO, 4.0, _col(Color("#e3b341")))
		"kalkan":
			draw_circle(Vector2.ZERO, 19.5, OUTLINE)
			draw_circle(Vector2.ZERO, 18, _col(Color("#b0452f")))
			for r in [6.0, 10.0, 14.0]:
				draw_arc(Vector2.ZERO, r, 0, TAU, 24, _col(GOLD), 1.2)
			draw_circle(Vector2.ZERO, 4.5, _col(STEEL))
		"kite-shield":
			var pts := PackedVector2Array()
			for i in 9:
				var a := lerpf(PI, TAU, i / 8.0)
				pts.append(Vector2(cos(a) * 14, -14 + sin(a) * 10))
			pts.append(Vector2(0, 32))
			_poly(pts, tunic.lightened(0.1))
			draw_line(Vector2(0, -22), Vector2(0, 26), _col(GOLD), 2.0)
			draw_line(Vector2(-12, -8), Vector2(12, -8), _col(GOLD), 2.0)
			draw_circle(Vector2(0, -8), 3.5, _col(IRON))
		"adarga":
			# Heart-shaped hide, two lobes at the top.
			_poly(PackedVector2Array([Vector2(0, -10), Vector2(-6, -18), Vector2(-14, -16), Vector2(-16, -6), Vector2(-12, 6),
				Vector2(0, 22), Vector2(12, 6), Vector2(16, -6), Vector2(14, -16), Vector2(6, -18)]), Color("#b08050"))
			draw_arc(Vector2(0, -2), 8, 0, TAU, 16, _col(Color("#7a5030")), 1.2)
			draw_circle(Vector2(0, -2), 2.5, _col(Color("#7a5030")))
		"rodela":
			draw_circle(Vector2.ZERO, 19.5, OUTLINE)
			draw_circle(Vector2.ZERO, 18, _col(STEEL))
			draw_arc(Vector2.ZERO, 16, 0, TAU, 24, _col(STEEL.darkened(0.25)), 1.4)
			draw_arc(Vector2.ZERO, 12, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.45), 2.0)
			draw_circle(Vector2.ZERO, 4.5, _col(STEEL.darkened(0.2)))
		"taming":
			draw_circle(Vector2.ZERO, 17.5, OUTLINE)
			draw_circle(Vector2.ZERO, 16, _col(Color("#8a6a3a")))
			for r in [5.0, 9.0, 13.0]:
				draw_arc(Vector2.ZERO, r, 0, TAU, 20, _col(Color("#6a4a2a")), 1.2)
			draw_circle(Vector2.ZERO, 3.5, _col(Color("#c8282a")))
		"kalasag":
			_poly(PackedVector2Array([Vector2(-11, -32), Vector2(11, -32), Vector2(12, 30), Vector2(-12, 30)]), Color("#8a5a32"))
			# Carved and painted bands.
			for y in [-24.0, 22.0]:
				draw_line(Vector2(-10, y), Vector2(10, y), _col(Color("#e8e2d0")), 2.0)
			draw_line(Vector2(0, -28), Vector2(0, 26), _col(Color("#5a3a1a")), 1.6)
			for sp in [Vector2(-5, -12), Vector2(5, -12), Vector2(-5, 10), Vector2(5, 10)]:
				draw_circle(sp, 2.2, _col(Color("#c8282a")))
		"gasha":
			# Domed hippopotamus hide, embossed in rings.
			draw_circle(Vector2.ZERO, 18.5, OUTLINE)
			draw_circle(Vector2.ZERO, 17, _col(Color("#7a4a2a")))
			for r in [6.0, 11.0, 15.0]:
				draw_arc(Vector2.ZERO, r, 0, TAU, 24, _col(Color("#5a3218")), 1.4)
			draw_arc(Vector2.ZERO, 12, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.25), 2.4)
			draw_circle(Vector2.ZERO, 3.5, _col(Color("#5a3218")))
		"silver-gasha":
			# Faced with velvet and mounted in silver.
			draw_circle(Vector2.ZERO, 19.5, OUTLINE)
			draw_circle(Vector2.ZERO, 18, _col(Color("#8a1a2a")))
			draw_arc(Vector2.ZERO, 17, 0, TAU, 28, _col(Color("#d8dde2")), 2.2)
			for a in 8:
				var d := Vector2.from_angle(a * PI / 4)
				draw_line(d * 5, d * 13, _col(Color("#d8dde2")), 1.6)
				draw_circle(d * 14.5, 1.4, _col(Color("#e8b820")))
			draw_circle(Vector2.ZERO, 5, _col(Color("#d8dde2")))
		"targe":
			# Leather over wood, brass nails in rings, and a boss.
			draw_circle(Vector2.ZERO, 19.5, OUTLINE)
			draw_circle(Vector2.ZERO, 18, _col(Color("#5a3a22")))
			for ring in [[7.0, 8], [12.0, 12], [16.0, 16]]:
				for i in ring[1]:
					draw_circle(Vector2.from_angle(TAU * i / ring[1]) * ring[0], 1.1, _col(BRONZE.lightened(0.2)))
			draw_circle(Vector2.ZERO, 4.0, _col(BRONZE))
			draw_circle(Vector2.ZERO, 1.6, _col(STEEL))
		"hau-shield":
			# Hide over a wooden frame, painted.
			draw_circle(Vector2.ZERO, 17.5, OUTLINE)
			draw_circle(Vector2.ZERO, 16, _col(Color("#b08a5a")))
			draw_arc(Vector2.ZERO, 11, 0, TAU, 20, _col(Color("#a8321e")), 3.0)
			draw_line(Vector2(0, -16), Vector2(0, 16), _col(Color("#1a1410")), 1.6)
			draw_circle(Vector2.ZERO, 3.5, _col(Color("#1a1410")))
		_:
			draw_circle(Vector2.ZERO, 17, _col(WOOD))


func _draw_shot(sh: Dictionary) -> void:
	var s := _s()
	var f: float = sh["t"] / sh["dur"]
	var p0: Vector2 = sh["from"]
	var p1: Vector2 = sh["to"]
	var arc: float = sh["arc"]
	var pos := p0.lerp(p1, f) + Vector2(0, -4.0 * arc * f * (1.0 - f))
	var nxt := p0.lerp(p1, minf(1.0, f + 0.05)) + Vector2(0, -4.0 * arc * (f + 0.05) * (0.95 - f))
	var dir := (nxt - pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(sh["facing"], 0)
	match sh["kind"]:
		"gun":
			draw_line(pos - dir * 30 * s, pos, Color(1, 0.9, 0.6, 0.6), 2.0)
			draw_circle(pos, 2.0 * s, Color("#2a2a2a"))
		"chakram":
			draw_arc(pos, 5.0 * s, 0, TAU, 14, Color("#2a2a2e"), 3.2 * s)
			draw_arc(pos, 5.0 * s, 0, TAU, 14, STEEL, 2.0 * s)
			draw_arc(pos, 5.0 * s, f * 30.0, f * 30.0 + 1.2, 4, Color(1, 1, 1, 0.8), 2.0 * s)
		"bolas" when sh.get("wid", "") == "pikoi":
			draw_line(pos - dir * 26 * s, pos, Color("#8a7350"), 1.0 * s)
			draw_circle(pos, 3.0 * s, Color("#6a6460"))
		"bolas":
			for i in 3:
				var a := TAU * i / 3.0 + f * 14.0
				var stone := pos + Vector2.from_angle(a) * 9.0 * s
				draw_line(pos, stone, Color("#8a7350"), 1.0 * s)
				draw_circle(stone, 2.6 * s, Color("#7a7570"))
		"net":
			var r := (6.0 + 14.0 * f) * s
			draw_arc(pos, r, 0, TAU, 16, Color("#cfc8b8"), 1.2 * s)
			for i in 4:
				var a := PI * i / 4.0
				draw_line(pos - Vector2.from_angle(a) * r, pos + Vector2.from_angle(a) * r, Color("#cfc8b8"), 1.0 * s)
		"sling":
			draw_circle(pos, 2.6 * s, Color("#8a8580"))
			draw_line(pos - dir * 10 * s, pos, Color(0.8, 0.78, 0.72, 0.35), 2.0 * s)
		"javelin":
			draw_line(pos - dir * 34 * s, pos + dir * 10 * s, WOOD, 2.4 * s)
			draw_line(pos + dir * 4 * s, pos + dir * 12 * s, STEEL, 2.4 * s)
		_:
			draw_line(pos - dir * 22 * s, pos, Color("#c8b28a"), 1.8 * s)
			draw_line(pos - dir * 22 * s, pos - dir * 16 * s, Color("#e8e2d0"), 3.0 * s)
			draw_line(pos - dir * 2 * s, pos + dir * 3 * s, STEEL, 2.4 * s)


func _draw_part(p: Dictionary) -> void:
	var f: float = p["t"] / p["life"]
	match p["kind"]:
		"blood":
			draw_circle(p["pos"], p["size"], p["color"])
		"spark":
			var c: Color = p["color"]
			c.a = 1.0 - f
			draw_line(p["pos"], p["pos"] - p["vel"] * 0.03, c, 2.0)
		"smoke":
			draw_circle(p["pos"], p["size"] * (1.0 + f * 2.0), Color(0.85, 0.85, 0.82, 0.45 * (1.0 - f)))
		"dust":
			draw_circle(p["pos"], p["size"] * (1.0 + f), Color(0.55, 0.45, 0.32, 0.5 * (1.0 - f)))
		"sweat":
			draw_circle(p["pos"], 1.8 * _s(), Color(0.7, 0.85, 1.0, 0.9 * (1.0 - f)))


func _draw_text(t: Dictionary) -> void:
	var f: float = t["t"] / t["life"]
	# Not below the size asked for: a phone's stage is under 200 tall, and at
	# 0.8 its callouts ("Riposte") came out smaller than any other text.
	var size_px := int(t["size"] * maxf(1.0, _s()))
	if t.get("pop", false) and f < 0.12:
		size_px = int(size_px * (1.0 + (0.12 - f) * 4.0))
	var pos: Vector2 = _cam * t["pos"] + Vector2(0, -t["rise"] * f * _s())
	var tw := _font.get_string_size(t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	# An effect's badge goes before its words, popping in.
	var glyph: String = t.get("glyph", "")
	var br := size_px * 0.75
	var lead := br * 2.0 + 5.0 if glyph != "" else 0.0
	pos.x = clampf(pos.x - (tw + lead) * 0.5, 4, size.x - tw - lead - 4)
	pos.y = maxf(pos.y, size_px * 1.15 + 2.0)
	var a := 1.0 if f < 0.7 else (1.0 - f) / 0.3
	for c in avoid:
		if not is_instance_valid(c) or not c.visible:
			continue
		var r := Rect2(c.global_position - global_position, c.size)
		if r.intersects(Rect2(pos.x, pos.y - size_px, tw + lead, size_px * 1.3)):
			pos.x = r.end.x + 6.0 if r.get_center().x < size.x * 0.5 else r.position.x - tw - lead - 6.0
	if glyph != "":
		var pop := 1.0 + maxf(0.0, 0.12 - f) * 6.0
		ItemIcon.draw_badge(self, glyph, pos + Vector2(br, -size_px * 0.36), br * pop, t["ring"], a)
		pos.x += lead
	var c: Color = t["color"]
	c.a *= a
	draw_string_outline(_font, pos, t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0.08, 0.05, 0.04, 0.85 * a))
	draw_string(_font, pos, t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, c)


func _draw_banner(w: float, h: float) -> void:
	var t: float = _banner["t"]
	if t < 0.0:
		return
	var a := clampf(t / 0.25, 0.0, 1.0)
	# Sizes follow the stage's height, but not below what reads on a phone,
	# whose stage is under 200 tall (the sub-line came out at 8 px).
	var base_fs := maxf(h * 0.1, 22.0)
	var sfs := int(maxf(h * 0.045, 12.0))
	var band_h := maxf(h * 0.22, base_fs + sfs + 18.0)
	var y := h * 0.18
	draw_rect(Rect2(0, y, w, band_h), Color(0, 0, 0, 0.45 * a))
	var fs := int(base_fs * (1.0 + maxf(0.0, 0.25 - t) * 1.6))
	var text: String = _banner["text"]
	var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var c: Color = _banner["color"]
	c.a = a
	var pos := Vector2((w - tw) * 0.5, y + band_h * 0.52)
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.8 * a))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
	var sub: String = _banner["sub"]
	if sub != "":
		var sw := _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		draw_string(_font, Vector2((w - sw) * 0.5, y + band_h * 0.85), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(1, 1, 1, 0.9 * a))


# --- Item art (show_item) -----------------------------------------------------

## Arm and leg armor the fighters show only as a color (_arm_color,
## _shin_color) falls back to its material's.
const MATERIAL_COLORS := {"padded": Color("#c8b48a"), "mail": Color("#8d939b"), "lamellar": Color("#7a6044"),
	"bronze": Color("#b5853a"), "plate": Color("#b9c2cb"), "wood": Color("#7a5232")}


func _draw_item() -> void:
	var it := _item
	var slot := String(it["slot"])
	var id := String(it["id"])
	var box := minf(size.x, size.y)
	var c := size * 0.5
	var b := Body.new()
	b.warrior = String(it.get("culture", ""))
	b.gear[slot] = id
	var skin: Color = SKIN.get(b.warrior, Color("#d8a87c"))
	var tunic: Color = UiTheme.WARRIOR_COLORS.get(b.warrior, Color("#7a6a5a"))
	var up := Vector2(0, -1)
	var fwd := Vector2(1, 0)
	match slot:
		"ranged", "long", "main", "dagger":
			b.weapon = id
			_item_weapon(b, box, c)
		"shield":
			# Face on: undo the squash it is drawn with in a fight.
			var k := box * 0.9 / 70.0
			_draw_shield(id, Vector2.ZERO, Transform2D(0, Vector2(k / 0.55, k), 0, c), tunic)
		"head":
			var k := box * 0.86 / 42.0
			draw_set_transform(c - Vector2(-1, -5.5) * k, 0, Vector2(k, k))
			var head := Vector2.ZERO
			_poly(_quad(head - up * 14, head - up * 5 - fwd, 3.8, 3.4), skin.darkened(0.12))
			var closed := id in CLOSED_HELMS
			var shape := _head_shape(head, up, fwd, not closed)
			draw_colored_polygon(shape, skin)
			var ring := shape.duplicate()
			ring.append(shape[0])
			draw_polyline(ring, OUTLINE, 2.0)
			if not closed:
				_face(head, up, fwd, HAIR.get(b.warrior, Color("#2a1d14")), skin)
			_draw_head(b, head, up)
		"torso":
			var k := box * 0.86 / 54.0
			draw_set_transform(c - Vector2(0, -13.5) * k, 0, Vector2(k, k))
			var waist := Vector2.ZERO
			var chest := waist + up * 31
			_poly(_quad(chest + up * 1, chest + up * 9, 3.8, 3.4), skin.darkened(0.12))
			_poly(_quad(waist - up * 10, waist, 13, 10), tunic.darkened(0.35))
			_poly(_quad(waist, chest, 10, 12), skin if b.warrior in BARE_CHEST else tunic)
			_draw_torso_armor(id, waist, chest, up, fwd)
			draw_colored_polygon(PackedVector2Array([waist - fwd * 10.5, waist - fwd * 3.5, chest - fwd * 4.5, chest - fwd * 12.5]),
				Color(0, 0, 0, 0.14))
			draw_line(waist - fwd * 10, waist + fwd * 10, Color("#3a2618"), 3.0)
		"arms":
			var k := box * 0.86 / 40.0
			draw_set_transform(c - Vector2(1, -4) * k, 0, Vector2(k, k))
			var shoulder := Vector2(-14, -17)
			var elbow := Vector2(-5, 6)
			var hand := Vector2(15, -3)
			var guard := _arm_color(b)
			if guard == Color.TRANSPARENT:
				guard = MATERIAL_COLORS.get(String(it.get("material", "")), STEEL)
			_limb(shoulder, (shoulder + elbow) * 0.5 + Vector2(-2, 0), elbow, 9.0, _sleeve(b, tunic))
			_limb(elbow, (elbow + hand) * 0.5 + Vector2(0, 2), hand - (hand - elbow).normalized() * 2, 11.0, guard)
			draw_circle(hand, 4.6, OUTLINE)
			draw_circle(hand, 3.4, skin)
		"legs":
			var k := box * 0.86 / 52.0
			draw_set_transform(c - Vector2(1, 0) * k, 0, Vector2(k, k))
			var hip := Vector2(-3, -25)
			var knee := Vector2(5, 0)
			var foot := Vector2(-2, 24)
			var greave := _shin_color(b)
			if greave == Color.TRANSPARENT:
				greave = MATERIAL_COLORS.get(String(it.get("material", "")), STEEL)
			_limb(hip, (hip + knee) * 0.5, knee, 10.0, _leg_color(b, skin))
			_limb(knee, (knee + foot) * 0.5, foot + Vector2(0, -4), 11.0, greave)
			_poly(PackedVector2Array([foot + Vector2(-5, -5), foot + Vector2(9, -4), foot + Vector2(10, 0), foot + Vector2(-5, 0)]),
				Color("#2a1f18"))
		"perk":
			if it.get("mount") != null:
				var k := box * 0.9 / 104.0
				draw_set_transform(c + Vector2(-2, 46) * k, 0, Vector2(k, k))
				_horse_shape(String(it["mount"]), tunic, 0.0, 1.0)
			else:
				_item_scroll(box, c, tunic)
		"relic":
			_item_medal(box, c)
	draw_set_transform(Vector2.ZERO)


## A weapon from lower left to upper right (a bow upright), scaled to fit:
## the head of a polearm, with the shaft running off the corner.
func _item_weapon(b: Body, box: float, c: Vector2) -> void:
	var k := _kind(b.weapon)
	var dir := Vector2(1, -1).normalized()
	if k == "bow":
		dir = Vector2(1, 0).rotated(-0.3)
	var span := _weapon_span(b.weapon, k)
	var back: float = span[0]
	var front: float = span[1]
	var across: float = span[2]
	var s := box * 0.86 / ((back + front + across * 2.0) * 0.7071)
	if k == "bow":
		s = box * 0.86 / 56.0
	s = minf(s, box / 30.0)
	var hand := c - dir * ((front - back) * 0.5) * s
	draw_set_transform(hand, 0, Vector2(s, s))
	_draw_weapon(b, Vector2.ZERO, dir)


## How far a weapon's drawing reaches from the hand (_draw_weapon), design
## units: [behind the hand, in front, across]. A polearm's "behind" is
## negative: only its head and the top of the shaft are framed.
func _weapon_span(id: String, k: String) -> Array:
	match k:
		"sword":
			var grip := 20.0 if id in ["claymore", "kampilan"] else (16.0 if id in ["zweihander", "ssangsudo", "agojie-razor"] else 10.0)
			return [grip, 8.0 + float(LENGTH.get(id, 44)), 8.0]
		"dagger":
			return [13.0 if id == "double-dagger" else 6.0, 24.0 if id in ["katar", "akali-katar"] else 18.0, 5.0]
		"axe":
			return [8.0, 38.0, 13.0]
		"mace", "club":
			return [8.0, float(LENGTH.get(id, 36)) + 7.0, 8.0]
		"macuahuitl":
			return [8.0, float(LENGTH.get(id, 42)), 7.0]
		"khopesh":
			return [7.0, 35.0, 9.0]
		"iklwa":
			return [10.0, 42.0, 4.0]
		"patu":
			return [8.0, 31.0, 6.0]
		"spear", "glaive", "poleaxe", "longaxe":
			return [-44.0, 94.0, 16.0]
		"staff":
			return [-4.0, 52.0, 12.0]
		"flail":
			return [-10.0, 64.0, 20.0]
		"crossbow":
			return [12.0, 24.0, 13.0]
		"gun":
			return [10.0, 18.0, 7.0] if id in PISTOLS else [18.0, 42.0, 5.0]
		"javelin":
			return [-4.0, 42.0, 4.0]
		"sling", "bolas":
			return [2.0, 12.0, 16.0]
		"net":
			return [8.0, 8.0, 11.0]
		"chakram":
			return [2.0, 12.0, 6.0]
	return [10.0, 50.0, 8.0]


## Training: a scroll, tied with a cord in the warrior's color.
func _item_scroll(box: float, c: Vector2, tie: Color) -> void:
	var k := box / 50.0
	draw_set_transform(c, -0.35, Vector2(k, k))
	var paper := Color("#eadfc4")
	_poly(PackedVector2Array([Vector2(-15, -14), Vector2(15, -14), Vector2(15, 14), Vector2(-15, 14)]), paper)
	for i in 4:
		draw_line(Vector2(-10, -7 + i * 5), Vector2(8 - (i % 2) * 6, -7 + i * 5), Color("#8a7a5a"), 1.4)
	for x in [-15.0, 15.0]:
		_poly(PackedVector2Array([Vector2(x - 3, -17), Vector2(x + 3, -17), Vector2(x + 3, 17), Vector2(x - 3, 17)]), paper.darkened(0.12))
		draw_line(Vector2(x, -17), Vector2(x, 17), Color(OUTLINE, 0.5), 1.0)
	draw_line(Vector2(2, -15), Vector2(2, 15), tie, 2.6)
	_poly(PackedVector2Array([Vector2(2, 15), Vector2(-2, 23), Vector2(2, 20), Vector2(6, 23)]), tie)


## A relic: a gold medallion with a stone, on a chain.
func _item_medal(box: float, c: Vector2) -> void:
	var k := box / 50.0
	draw_set_transform(c + Vector2(0, 3) * k, 0, Vector2(k, k))
	draw_arc(Vector2(0, -12), 14.0, PI * 1.05, PI * 1.95, 12, Color("#8a6a12"), 2.0)
	draw_circle(Vector2.ZERO, 15.5, OUTLINE)
	draw_circle(Vector2.ZERO, 14.0, GOLD)
	draw_arc(Vector2.ZERO, 10.5, 0, TAU, 20, Color("#b8891a"), 1.6)
	for i in 8:
		var a := TAU * i / 8.0
		draw_circle(Vector2.from_angle(a) * 12.2, 1.0, Color("#fff0b8"))
	draw_circle(Vector2.ZERO, 6.0, OUTLINE)
	draw_circle(Vector2.ZERO, 4.8, Color("#7b4fa8"))
	draw_circle(Vector2(-1.5, -1.8), 1.6, Color(1, 1, 1, 0.7))


# ── Horses (src/data/mounts.js) ─────────────────────────────────────────────

## Riders at the start of a fight: the `mounted` events (Combat), before the
## first tick plays.
func mount_riders(events: Array) -> void:
	for e in events:
		if e.get("type") == "mounted" and _bodies.has(e["who"]):
			var b: Body = _bodies[e["who"]]
			b.horse = String(e["horse"])
			b.mounted = 1.0
			b.gallop = 0.0
	queue_redraw()


## Who is still in the saddle after tick `up_to_t` (-1: the fight's end).
func _mounts_at(result: Dictionary, up_to_t: int) -> void:
	for b in _bodies.values():
		b.horse = ""
		b.mounted = 0.0
		b.gallop = 0.0
	for e in result.get("events", []):
		var type = e.get("type")
		if type == "mounted":
			_bodies[e["who"]].horse = String(e["horse"])
			_bodies[e["who"]].mounted = 1.0
		elif (type == "charge" or type == "dismount" or type == "death") and (up_to_t < 0 or int(e["t"]) <= up_to_t):
			_bodies[e["who"]].mounted = 0.0


## A charge: the rider gallops in to the range it ends at, both close up,
## and its blow lands after (the attack event). Braced, the horse shies and
## throws its rider; else the rider gets down once the blow has landed.
func _anim_charge(e: Dictionary, delay: float) -> void:
	var rider: Body = _bodies[e["who"]]
	var foe: Body = _bodies["b" if e["who"] == "a" else "a"]
	var to := int(e["to"])
	_after(delay, func():
		_say(rider, "Charge!", GOLD, 18, 40.0)
		_shake = maxf(_shake, 2.0)
		Sfx.play("step", -6.0, 0.1))
	var tw := _tween()
	tw.tween_interval(delay)
	tw.tween_property(rider, "gallop", 1.0, 0.08)
	if to != _band:
		_band = to
		for b: Body in [rider, foe]:
			var mv := _tween()
			mv.tween_interval(delay)
			mv.tween_property(b, "band", float(to), 0.28).set_trans(Tween.TRANS_SINE)
			mv.tween_callback(func():
				var w := _default_weapon(b, to)
				if b != rider and w != b.weapon:
					b.weapon = w
					_set_body_tween(b, _apply_pose(b, _pose_for(b), 0.1)))
	if e.get("braced", false):
		_after(delay + 0.3, func():
			_say(foe, "Braced!", Color("#f2d16b"), 15)
			_say(rider, "Thrown!", Color("#ff8a6a"), 15, 26.0)
			_shake = maxf(_shake, 5.0)
			_buzz(60)
			Sfx.play("fall", -2.0, 0.05)
			_dust(rider)
			_dismount(rider, 0.25))
	else:
		_after(delay + 0.45, func(): _dismount(rider, 0.35))


## Off the horse: it trots off behind its rider, who stands on the ground.
func _dismount(b: Body, dur := 0.45) -> void:
	if b.mounted <= 0.0:
		return
	var tw := _tween()
	tw.tween_property(b, "mounted", 0.0, dur).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(b, "gallop", 0.6, 0.1)
	tw.tween_property(b, "gallop", 0.0, 0.2)


func _draw_horse(b: Body, cam: Transform2D) -> void:
	var s := _s()
	var x := size.x * 0.5 - b.facing * (_half(b.band) - b.lunge + b.recoil) * s
	# Leaving: it trots off behind where its rider stands, fading only at
	# the last (its parts overlap, so a fade shows through them).
	x -= b.facing * (1.0 - b.mounted) * 170.0 * s
	draw_set_transform_matrix(cam * Transform2D(0, Vector2(b.facing * s, s), 0, Vector2(x, size.y * GROUND)))
	var tunic: Color = UiTheme.WARRIOR_COLORS.get(b.warrior, Color("#777777"))
	_horse_shape(b.horse, tunic, b.gallop, clampf(b.mounted / 0.3, 0.0, 1.0))


## A horse in profile facing +x, hooves on y = 0, its back (under the
## saddle) at y = -66: coat, mane, markings, a saddle cloth in the rider's
## color (a full caparison on the destrier). gallop 0..1 swings the legs
## and bobs the body; alpha fades it as it leaves.
func _horse_shape(id: String, cloth: Color, gallop: float, alpha: float) -> void:
	var h: Dictionary = HORSES.get(id, HORSES["kiso-horse"])
	var coat: Color = h["coat"]
	var mane: Color = h["mane"]
	var fa := func(c: Color) -> Color: return Color(c, c.a * alpha)
	var out: Color = fa.call(OUTLINE)
	var ph := _time * 15.0
	var o := Vector2(0, -absf(sin(ph)) * 3.0 * gallop + sin(_time * 1.6) * 0.4)
	_ellipse(Vector2(0, 1), 42, 5, Color(0, 0, 0, 0.25 * alpha))
	# Legs: the far pair darker, behind.
	for far in [true, false]:
		var lc: Color = coat.darkened(0.28) if far else coat
		for front in [true, false]:
			var x0 := (20.0 if front else -22.0) + (5.0 if far else 0.0)
			var sw := sin(ph + (0.0 if front else PI) + (0.9 if far else 0.0)) * 0.6 * gallop
			var top := Vector2(x0, -44) + o
			var knee := top + Vector2(0, 22).rotated(sw)
			var hoof := knee + Vector2(2.0 if front else -1.0, 20).rotated(sw * (1.6 if front else -0.5))
			hoof.y = minf(hoof.y, -0.5)
			var leg := PackedVector2Array([top, knee, hoof])
			draw_polyline(leg, out, 8.0)
			draw_polyline(leg, fa.call(lc), 5.5)
			draw_rect(Rect2(hoof + Vector2(-3.5, -2.5), Vector2(7, 3.5)), fa.call(Color("#1c1410")))
	# Tail, behind the body.
	var sway := sin(_time * 2.1) * 2.0 - gallop * 6.0
	var tail := PackedVector2Array([Vector2(-33, -60) + o, Vector2(-40 + sway * 0.3, -50) + o, Vector2(-41 + sway, -34) + o])
	draw_polyline(tail, out, 7.0)
	draw_polyline(tail, fa.call(mane), 5.0)
	# Body: hindquarters, barrel and chest, outlined as one.
	var neck := PackedVector2Array([Vector2(17, -62), Vector2(32, -48), Vector2(42, -82), Vector2(33, -89)])
	var head := PackedVector2Array([Vector2(33, -90), Vector2(41, -93), Vector2(55, -75), Vector2(52, -69), Vector2(44, -70), Vector2(36, -79)])
	for i in neck.size():
		neck[i] += o
	for i in head.size():
		head[i] += o
	var blobs := [[Vector2(-21, -55), 14.0, 13.0], [Vector2(0, -53), 29.0, 12.5], [Vector2(21, -54), 13.0, 13.0]]
	for bl in blobs:
		_ellipse(bl[0] + o, bl[1] + 1.8, bl[2] + 1.8, out)
	for poly: PackedVector2Array in [neck, head]:
		var ring := poly.duplicate()
		ring.append(poly[0])
		draw_polyline(ring, out, 3.6)
	for bl in blobs:
		_ellipse(bl[0] + o, bl[1], bl[2], fa.call(coat))
	draw_colored_polygon(neck, fa.call(coat))
	draw_colored_polygon(head, fa.call(coat))
	# Markings: a paint's patches, a dun's stripe down the back.
	if h.has("patches"):
		var pc: Color = h["patches"]
		_ellipse(Vector2(-18, -56) + o, 10, 8, fa.call(pc))
		_ellipse(Vector2(8, -50) + o, 9, 6, fa.call(pc))
		_ellipse(Vector2(34, -70) + o, 5, 7, fa.call(pc))
	if h.get("stripe", false):
		draw_line(Vector2(-30, -64) + o, Vector2(18, -64) + o, fa.call(mane), 2.0)
	# Light along the top, shade underneath.
	draw_line(Vector2(-22, -66) + o, Vector2(16, -64) + o, fa.call(Color(1, 1, 1, 0.12)), 3.0)
	_ellipse(Vector2(0, -45) + o, 22, 3.5, fa.call(Color(0, 0, 0, 0.12)))
	# Mane, forelock, ear, eye, nostril, bridle.
	var mn := PackedVector2Array([Vector2(34, -90) + o, Vector2(27, -78) + o, Vector2(19, -64) + o])
	draw_polyline(mn, fa.call(mane), 4.5)
	draw_colored_polygon(PackedVector2Array([Vector2(35, -90) + o, Vector2(37, -98) + o, Vector2(40, -91) + o]), fa.call(coat.darkened(0.15)))
	draw_circle(Vector2(42, -84) + o, 1.4, out)
	draw_circle(Vector2(52, -72) + o, 1.0, out)
	draw_line(Vector2(38, -86) + o, Vector2(50, -71) + o, fa.call(Color("#2a1a10")), 1.4)
	# Saddle cloth in the rider's color, or the destrier's full caparison.
	if h.get("barded", false):
		var cap := PackedVector2Array([Vector2(-36, -63), Vector2(28, -64), Vector2(34, -38)])
		for i in 7:
			cap.append(Vector2(34 - (i + 0.5) * 10.0, -36 if i % 2 == 0 else -40))
		cap.append(Vector2(-38, -38))
		for i in cap.size():
			cap[i] += o
		draw_colored_polygon(cap, fa.call(cloth))
		var ring := cap.duplicate()
		ring.append(cap[0])
		draw_polyline(ring, out, 2.0)
		draw_line(Vector2(-37, -41) + o, Vector2(33, -41) + o, fa.call(GOLD), 1.6)
	else:
		_poly_a(PackedVector2Array([Vector2(-13, -67), Vector2(9, -67), Vector2(10, -50), Vector2(-14, -50)]), fa.call(cloth), out, o)
	_poly_a(PackedVector2Array([Vector2(-11, -70), Vector2(5, -70), Vector2(8, -64), Vector2(-13, -64)]), fa.call(Color("#4a2e1a")), out, o)


func _poly_a(pts: PackedVector2Array, color: Color, out: Color, o: Vector2) -> void:
	for i in pts.size():
		pts[i] += o
	draw_colored_polygon(pts, color)
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, out, 2.0)
