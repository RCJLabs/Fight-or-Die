class_name RunTale
extends RefCounted
## Your run as a tale, for the end screen: a few lines from its real moments
## (the first fight, a hard stretch, a winning streak, a champion, your
## nemesis, the end) in a voice from the warrior's own tradition: a Norse
## saga, annals, a war tale, a chronicle, a praise song or an oral telling.
## Templates only; the same run always tells the same tale. UI layer: the
## run isn't changed.

## Which voice tells each warrior's tale.
const VOICE_OF := {
	"viking": "saga", "varangian": "saga", "celt": "saga", "highlander": "saga",
	"roman": "annals", "spartan": "annals", "gladiator": "annals", "persian": "annals", "egyptian": "annals",
	"samurai": "war", "ming": "war", "joseon": "war", "shaolin": "war", "mongol": "war",
	"knight": "chronicle", "landsknecht": "chronicle", "hussite": "chronicle", "conquistador": "chronicle",
	"zulu": "praise", "ethiopian": "praise", "agojie": "praise", "rajput": "praise", "akali": "praise",
	"moro": "praise", "mamluk": "praise", "janissary": "praise",
	"aztec": "telling", "inca": "telling", "comanche": "telling", "apache": "telling",
	"haudenosaunee": "telling", "tlingit": "telling", "hawaiian": "telling", "maori": "telling",
}

## Each voice's lines. {hero}: "Bo the Viking" (or "the Viking"); {w}: "the
## Viking"; {foe}; {nth}: "third"; {n}, {a}, {b}: rounds; {k}: a count in
## words; {how}: how you fell; {weapon}; {wins}, {losses}. A capital
## ({Hero}, {W}, {Foe}, {K}) starts a sentence. A list gives variants.
const VOICES := {
	"saga": {
		"name": "saga",
		"title": "The Saga of {hero}",
		"open": ["There was a warrior called {hero}, who went to the lists with {weapon} to win a name.",
			"{Hero} took up {weapon} and went where the champions were. This is that saga."],
		"first_win": "In the {nth} round {w} met {foe} and won, and that was a good beginning.",
		"first_loss": "{W} met {foe} first and lost, and little was said of it.",
		"low": "Then came a hard stretch: {k} fights lost, one after another.",
		"last_life": "By the {nth} round {w} had one life left, and knew it.",
		"streak": "After that {w} won {k} fights running, and the name grew.",
		"champ_win": "In the {nth} round {w} faced {foe}, a champion, and beat them.",
		"champ_loss": "In the {nth} round {foe}, a champion, was the stronger.",
		"nemesis_win": "{Foe}, an old enemy, was waiting in the {nth} round, and {w} paid that debt.",
		"nemesis_loss": "{Foe}, an old enemy, was waiting in the {nth} round, and the debt grew.",
		"crown": "In the {nth} round {w} beat {foe} in the final and took the crown.",
		"final_loss": "Ten wins, and then the final: {foe} was the stronger, and {w} was {how}.",
		"out": "In the {nth} round {foe} ended it, and {w} was {how}.",
		"close": "{Wins} won, {losses} lost. And here the saga ends.",
	},
	"annals": {
		"name": "annals",
		"title": "The Annals of {hero}",
		"open": "{Hero} entered the lists, armed with {weapon}.",
		"first_win": "Round {n}. {W} defeated {foe}.",
		"first_loss": "Round {n}. {W} was defeated by {foe}.",
		"low": "Rounds {a} to {b}. {K} defeats in succession; the omens were bad.",
		"last_life": "Round {n}. One life remained.",
		"streak": "Rounds {a} to {b}. {K} victories in succession.",
		"champ_win": "Round {n}. {Foe}, a champion, defeated by {w}.",
		"champ_loss": "Round {n}. {Foe}, a champion, prevailed.",
		"nemesis_win": "Round {n}. {Foe}, an old enemy, defeated. The debt was paid.",
		"nemesis_loss": "Round {n}. {Foe}, an old enemy, prevailed again.",
		"crown": "Round {n}. {Foe} defeated in the final. {W} was crowned.",
		"final_loss": "Round {n}. Defeated in the final by {foe}: {how}.",
		"out": "Round {n}. Defeated by {foe}: {how}. The campaign ended.",
		"close": "Recorded: {wins} victories, {losses} defeats.",
	},
	"war": {
		"name": "war tale",
		"title": "The Tale of {hero}",
		"open": ["The sound of the temple bell says that all things pass. Yet for a time the name of {hero} was heard in the lists.",
			"The proud do not last; they are like a dream on a spring night. Still, this is how {hero} fought, with {weapon}."],
		"first_win": "In the {nth} round {w} met {foe}, and {weapon} won the day.",
		"first_loss": "In the {nth} round {foe} was the stronger, and {w} withdrew to fight again.",
		"low": "There followed {k} defeats, one after another, like leaves in autumn rain.",
		"last_life": "By the {nth} round only one life was left.",
		"streak": "Then {k} victories, one after another; those who saw them spoke of nothing else.",
		"champ_win": "{Foe}, of great renown, came against {w} in the {nth} round and was beaten.",
		"champ_loss": "{Foe}, of great renown, beat {w} in the {nth} round.",
		"nemesis_win": "{Foe}, the old enemy, waited in the {nth} round. This time {w} won, and the grudge was settled.",
		"nemesis_loss": "{Foe}, the old enemy, waited in the {nth} round and won again.",
		"crown": "In the {nth} round {w} beat {foe} in the final and was crowned. Even so, all things pass.",
		"final_loss": "Ten victories, and in the final {foe}: {w} was {how}, and the crown went elsewhere.",
		"out": "In the {nth} round {w} met {foe} and was {how}. So it ended, as all things do.",
		"close": "{Wins} victories, {losses} defeats.",
	},
	"chronicle": {
		"name": "chronicle",
		"title": "Here Begins the Chronicle of {hero}",
		"open": "Here it is told how {hero} came to the lists, bearing {weapon}.",
		"first_win": "Item, in the {nth} round, {w} overcame {foe}.",
		"first_loss": "Item, in the {nth} round, {w} was overcome by {foe}.",
		"low": "Item, {k} fights lost one after another, to the great grief of {w}.",
		"last_life": "Item, by the {nth} round, {w} had but one life left.",
		"streak": "Item, {k} fights won one after another, and great was the fame thereof.",
		"champ_win": "Item, in the {nth} round, {w} overcame {foe}, a champion of renown.",
		"champ_loss": "Item, in the {nth} round, {foe}, a champion of renown, overcame {w}.",
		"nemesis_win": "Item, in the {nth} round, {w} met {foe}, an old enemy, and avenged the old wrong.",
		"nemesis_loss": "Item, in the {nth} round, {foe}, an old enemy, prevailed once more.",
		"crown": "Item, in the {nth} round, {w} overcame {foe} in the final and was crowned champion.",
		"final_loss": "Item, in the final, {foe} prevailed, and {w} was {how}.",
		"out": "Item, in the {nth} round, {foe} prevailed, and {w} was {how}.",
		"close": "In all, {wins} won and {losses} lost. Here ends the chronicle.",
	},
	"praise": {
		"name": "praise song",
		"title": "In Praise of {hero}",
		"open": "Hear the praises of {hero}, who came to the lists with {weapon}!",
		"first_win": "{Foe} came first, in the {nth} round, and {w} sent them away beaten!",
		"first_loss": "{Foe} came first and won, but {w} rose again!",
		"low": "{K} fights were lost, one after another; still {w} stood!",
		"last_life": "In the {nth} round {w} had one life left, and fought on!",
		"streak": "{K} fights won in a row! Who could stand before {w}?",
		"champ_win": "{Foe}, a great champion, was beaten in the {nth} round!",
		"champ_loss": "{Foe}, a great champion, beat {w} in the {nth} round, but {w} did not bow.",
		"nemesis_win": "{Foe}, the old enemy, came in the {nth} round and was beaten. The debt is paid!",
		"nemesis_loss": "{Foe}, the old enemy, won again in the {nth} round. The debt still stands.",
		"crown": "In the {nth} round {w} beat {foe} in the final and took the crown! Sing it!",
		"final_loss": "Ten victories! And in the final, {foe}: {w} was {how}, but the ten are not forgotten.",
		"out": "In the {nth} round {foe} ended it, and {w} was {how}. Still, {w} is praised.",
		"close": "{Wins} won, {losses} lost: remember them.",
	},
	"telling": {
		"name": "telling",
		"title": "How They Tell of {hero}",
		"open": "This is how they tell of {hero}, who came to the contest with {weapon}.",
		"first_win": "In the {nth} round {w} met {foe} and won. That was the beginning.",
		"first_loss": "In the {nth} round {w} met {foe} and lost, and learned from it.",
		"low": "Then {k} fights were lost, one after another. It was a hard time.",
		"last_life": "By the {nth} round {w} had one life left.",
		"streak": "Then {w} won {k} fights in a row, and people began to talk.",
		"champ_win": "In the {nth} round {w} met {foe}, a champion, and won.",
		"champ_loss": "In the {nth} round {foe}, a champion, was too strong.",
		"nemesis_win": "{Foe}, an old enemy, was there in the {nth} round, and this time {w} won.",
		"nemesis_loss": "{Foe}, an old enemy, was there in the {nth} round, and won again.",
		"crown": "In the {nth} round {w} beat {foe} in the final and took the crown. They still tell it.",
		"final_loss": "{W} won ten, and then in the final {foe} was stronger: {w} was {how}.",
		"out": "In the {nth} round {foe} ended it: {w} was {how}.",
		"close": "{Wins} won, {losses} lost. That is the story.",
	},
}

## How you fell, by the fight's method.
const FELL := {"killed": "cut down", "bled out": "bled out", "decision": "beaten on points", "yielded": "made to yield",
	"first blood": "beaten to first blood", "iugula": "killed at the crowd's call", "mutual": "struck down as the foe fell too",
	"missio": "beaten, and spared by the crowd", "draw": "held to a draw"}

const ORDINALS := ["zeroth", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth",
	"eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth",
	"twentieth"]
const COUNTS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]


static func ordinal(n: int) -> String:
	return ORDINALS[n] if n >= 0 and n < ORDINALS.size() else "%dth" % n


static func count_word(n: int) -> String:
	return COUNTS[n] if n >= 0 and n < COUNTS.size() else str(n)


## The tale: {title, voice (its name), lines}. name_of(h) names who you met
## in history entry h (EndScreen.opponent_of); hero: your name, or "".
static func tell(r: Dictionary, name_of: Callable, hero := "") -> Dictionary:
	var wid: String = r["warriorId"]
	var v: Dictionary = VOICES[VOICE_OF.get(wid, "chronicle")]
	var wname: String = GameData.warrior(wid)["name"]
	var ctx := {"w": "the " + wname, "hero": ("%s the %s" % [hero, wname]) if hero != "" else "the " + wname,
		"weapon": _weapon(r), "wins": str(int(r.get("wins", 0))), "losses": "0"}
	var seed := Rng.seed_string(r.get("seed", "")) + wid
	var hist: Array = r.get("history", [])
	var losses := 0
	for h in hist:
		losses += 1 if h["outcome"] == "loss" else 0
	ctx["losses"] = str(losses)
	ctx["wins"] = str(int(r.get("wins", 0)))

	var lines: Array = [_say(v, "open", ctx, {}, seed)]
	if hist.is_empty():
		lines.append("The tale stops before its first fight.")
		return {"title": _fill(v["title"], ctx, {}), "voice": v["name"], "lines": lines}
	var last_i := hist.size() - 1
	var final_id = Run.champions_for_run(r)["final"]
	# The middle: each moment at its round, then in round order.
	var middle: Array = []
	var used := {}
	# The first fight, unless it was also the last.
	if last_i > 0:
		var h0: Dictionary = hist[0]
		if h0["outcome"] != "draw":
			middle.append([0, _say(v, "first_win" if h0["outcome"] == "win" else "first_loss", ctx, _at(h0, name_of), seed)])
			used[0] = true
	# The longest run of losses (two or more), else down to the last life.
	var lo := _longest(hist, "loss")
	var start_lives := int(Run.RULES["lives"]) + int(Run.heroic_rules(r)["lives"])
	if lo[1] >= 2 and lo[0] + lo[1] - 1 < last_i:
		# The stretch tells its own losses.
		for i in range(lo[0], lo[0] + lo[1]):
			used[i] = true
		middle.append([lo[0], _say(v, "low", ctx, {"k": lo[1], "a": int(hist[lo[0]]["round"]), "b": int(hist[lo[0] + lo[1] - 1]["round"])}, seed)])
	else:
		var lost := 0
		for i in hist.size():
			var h: Dictionary = hist[i]
			# A champion's fight costs no life, nor does a loss the crowd spares.
			if h["outcome"] == "loss" and str(h.get("method", "")) != "missio" and h.get("champion") == null:
				lost += 1
				if lost == start_lives - 1 and i < last_i:
					middle.append([i, _say(v, "last_life", ctx, _at(h, name_of), seed)])
					break
	# The longest winning streak, three or more.
	var hi := _longest(hist, "win")
	if hi[1] >= 3:
		middle.append([hi[0] + hi[1] - 1, _say(v, "streak", ctx, {"k": hi[1], "a": int(hist[hi[0]]["round"]), "b": int(hist[hi[0] + hi[1] - 1]["round"])}, seed)])
	# A champion before the final: the first beaten, else the first met.
	var champ := -1
	for i in last_i:
		if hist[i].get("champion") != null and hist[i]["champion"] != final_id:
			if champ < 0 or (hist[i]["outcome"] == "win" and hist[champ]["outcome"] != "win"):
				champ = i
	if champ >= 0 and not used.has(champ):
		middle.append([champ, _say(v, "champ_win" if hist[champ]["outcome"] == "win" else "champ_loss", ctx, _at(hist[champ], name_of), seed)])
		used[champ] = true
	# Your nemesis, if the lobby had them: the first win over them, else the first meeting.
	var nem := -1
	if r.get("lobby") is Dictionary and not r["lobby"].get("rivals", []).is_empty():
		for i in last_i:
			var h: Dictionary = hist[i]
			if h.get("champion") != null or h["outcome"] == "draw":
				continue
			var rv: Dictionary = Lobby.rival_for(r["lobby"], int(h["round"]))
			if rv.get("nemesis", false) and rv.get("warriorId") == h.get("opponent"):
				if nem < 0 or (h["outcome"] == "win" and hist[nem]["outcome"] != "win"):
					nem = i
	if nem >= 0 and not used.has(nem):
		middle.append([nem, _say(v, "nemesis_win" if hist[nem]["outcome"] == "win" else "nemesis_loss", ctx, _at(hist[nem], name_of), seed)])
	middle.sort_custom(func(x, y): return x[0] < y[0])
	for m in middle:
		lines.append(m[1])

	# The end.
	var last: Dictionary = hist[last_i]
	var end := _at(last, name_of)
	end["how"] = FELL.get(str(last.get("method", "")), "beaten")
	if r.get("crowned", false):
		lines.append(_say(v, "crown", ctx, end, seed))
	elif r["status"] == "won":
		lines.append(_say(v, "final_loss", ctx, end, seed))
	elif r["status"] == "lost":
		lines.append(_say(v, "out", ctx, end, seed))
	lines.append(_say(v, "close", ctx, {}, seed))
	return {"title": _fill(v["title"], ctx, {}), "voice": v["name"], "lines": lines}


## The tale as text to copy.
static func as_text(t: Dictionary) -> String:
	return "%s\n\n%s\n\n(Fight or Die)" % [t["title"], "\n".join(PackedStringArray(t["lines"]))]


## A history entry's facts for a line.
static func _at(h: Dictionary, name_of: Callable) -> Dictionary:
	var n := int(h["round"])
	return {"foe": name_of.call(h), "n": n, "nth": ordinal(n)}


## [start index, length] of the longest run of one outcome.
static func _longest(hist: Array, outcome: String) -> Array:
	var best := [0, 0]
	var i := 0
	while i < hist.size():
		if hist[i]["outcome"] != outcome:
			i += 1
			continue
		var j := i
		while j < hist.size() and hist[j]["outcome"] == outcome:
			j += 1
		if j - i > best[1]:
			best = [i, j - i]
		i = j
	return best


## The run's signature weapon: its main hand, else the first weapon it has.
static func _weapon(r: Dictionary) -> String:
	var lo: Dictionary = r.get("loadout", {})
	for slot in ["main", "long", "ranged", "dagger"]:
		var e = lo.get(slot)
		if e is Dictionary and GameData.items().has(e["id"]):
			return "their " + GameData.item(e["id"])["name"]
	return "their bare hands"


## A line from the voice: a variant picked by the run, filled in.
static func _say(v: Dictionary, key: String, ctx: Dictionary, extra: Dictionary, seed: String) -> String:
	var t = v[key]
	if t is Array:
		t = t[absi(hash(seed + key)) % t.size()]
	return _fill(str(t), ctx, extra)


static func _fill(t: String, ctx: Dictionary, extra: Dictionary) -> String:
	var all := ctx.duplicate()
	all.merge(extra, true)
	if all.has("k"):
		all["k"] = count_word(int(all["k"]))
	for k in all:
		var s := str(all[k])
		t = t.replace("{%s}" % k, s)
		t = t.replace("{%s}" % k.capitalize(), _cap(s))
	return t


static func _cap(s: String) -> String:
	return s if s == "" else s[0].to_upper() + s.substr(1)
