class_name Tips
extends RefCounted
## The first-run tutorial: short tips, each shown once, pointing at the
## control it's about (TipOverlay). Screens register their controls in
## pulse_targets under "tip:<name>"; "bar:<name>" is one in the top bar
## (TopBar.anchor). A tip waits until its control is on screen and its
## condition holds, so the event, champion and relic tips come up the first
## time those do. Main shows them (show_tips), one at a time, and keeps
## which ones you've seen.
##
## UI layer only: nothing here touches a run.


## Every tip, in the order they're offered. Built on demand, as the text
## quotes the rules.
static func all(main: Main) -> Array:
	var rules := Run.RULES
	var need := int(GameData.unlock_rules()["winsToRecruit"])
	var times := "twice" if need == 2 else "%d times" % need
	var interest_max := Run.interest_max(main.run) if main.run != null else 5
	return [
		# Title
		{"id": "welcome", "screen": "title", "anchor": "tip:start", "title": "Fight or Die",
			"text": "Draft a warrior, buy their gear between fights and set their tactics. The fights play themselves. %d wins finishes a run; %d losses ends it." % [
				rules["winsToFinish"], rules["lives"]]},
		{"id": "roster", "screen": "warriors", "anchor": "tip:roster", "title": "Your roster",
			"text": "You start with %d warriors. Beat one of the others %s, as a rival or a champion, in any run, and they join you." % [
				GameData.unlock_rules()["starting"].size(), times]},
		# Draft
		{"id": "draft-seats", "screen": "draft", "anchor": "tip:seats", "title": "The draft",
			"text": "You and five rivals take turns picking, and each warrior goes to one of you. These rivals are the ones you'll fight; they gear up too."},
		{"id": "draft-pick", "screen": "draft", "anchor": "tip:pick", "title": "Your pick",
			"text": "Pick before the clock in the top bar runs out, or you get the warrior you're looking at. Faded warriors aren't in your roster yet."},
		# Shop
		{"id": "shop-gold", "screen": "shop", "anchor": "bar:gold", "title": "Gold",
			"text": "You get %dg each round, plus 1g interest for every %dg you keep (up to %dg). Saving up can beat spending it all." % [
				rules["goldPerRound"], rules["interestPer"], interest_max]},
		{"id": "shop-market", "screen": "shop", "anchor": "tip:market", "title": "The market",
			"text": "Tap an item to see what it does, then buy it. Buying one you own makes it better. Reroll for new offers, or Freeze to keep these."},
		{"id": "shop-tactics", "screen": "shop", "anchor": "tip:tactics", "title": "Tactics",
			"text": "Tell your warrior how to fight: the range they want, where they aim, how hard they press. Battle orders cost gold and last one fight."},
		{"id": "shop-fight", "screen": "shop", "anchor": "tip:fight", "title": "To the fight",
			"text": "Fight when you're ready. When the clock runs out the fight starts anyway, and the run goes on even if you close the game."},
		{"id": "shop-tier", "screen": "shop", "anchor": "tip:tier", "title": "Market tier",
			"text": "A higher market tier stocks better gear. Its price drops 1g every round you wait."},
		{"id": "shop-scout", "screen": "shop", "anchor": "tip:scout", "title": "Scout",
			"text": "See who you fight next and the gear they'll bring, empty slots included, and how they fight. Then shop for the matchup."},
		{"id": "shop-event", "screen": "shop", "anchor": "tip:event", "title": "Events",
			"text": "Some rounds bring an offer between fights: a smith, a veteran, a caravan. Take it for its price, or leave it."},
		{"id": "shop-champion", "screen": "shop", "anchor": "tip:champion", "title": "A champion",
			"text": "This round a champion stands in for your rival. Beat them and you choose a relic; lose and it costs no life."},
		{"id": "shop-drill", "screen": "shop", "anchor": "tip:drill", "title": "Drill",
			"text": "Gold you can't spend on gear can go into drill: %s a level, up to %d levels, for the rest of the run." % [
				Ui.drill_text(1), int(GameData.const_value("DRILL")["maxLevel"])]},
		{"id": "shop-discovery", "screen": "shop", "anchor": "tip:discovery", "title": "Relics",
			"text": "Take one free, or skip it. Relics are lasting bonuses in slots of their own, %d at most; sell one to make room." % rules["maxRelics"]},
		# Fight
		{"id": "fight-controls", "screen": "fight", "anchor": "tip:controls", "title": "The duel",
			"text": "Your warrior fights on their own, with the gear and tactics you gave them. Tap the fight to pause it, change the speed, or skip to the result."},
		{"id": "fight-result", "screen": "fight", "anchor": "tip:result", "title": "After the fight",
			"text": "A win fills a pip in the top bar; a loss costs a life. Streaks of wins, or of losses, pay extra gold. The shop opens again by itself."},
		{"id": "fight-recruit", "screen": "fight", "anchor": "tip:recruit", "title": "Recruiting",
			"text": "Beat a warrior you haven't recruited %s and they join your roster for good." % times},
		{"id": "fight-achievement", "screen": "fight", "anchor": "tip:achievement", "title": "Achievements",
			"text": "Goals across runs, from your first win to a flawless crown. Stats & awards, on the title screen, lists them all with what's left to earn."},
	]


## The next tip to show on the current screen, or null.
static func next_for(main: Main) -> Variant:
	for t in all(main):
		if t["screen"] != main.screen_name or main.tips_seen.has(t["id"]):
			continue
		if _due(main, t["id"]) and anchor(main, t["anchor"]) != null:
			return t
	return null


## Conditions beyond the control being on screen.
static func _due(main: Main, id: String) -> bool:
	match id:
		"draft-seats", "draft-pick":
			# Once the rivals ahead of you are shown and it's your pick.
			var d = main.draft
			return d != null and Lobby.on_the_clock(d) == Lobby.PLAYER and main.draft_seen >= int(d["turn"])
		"shop-tier", "shop-scout":
			# Not in the first shop: there's enough to take in already.
			return int(main.run["round"]) >= 2
		"shop-drill":
			# Once there's nothing left to buy, or late in a run.
			return Bot.maxed_out(main.run) or int(main.run["round"]) >= 9
	return true


## The control a tip points at, if it's on screen; else null.
static func anchor(main: Main, key: String) -> Control:
	var c = null
	if key.begins_with("bar:"):
		c = main.bar_anchor(key.substr(4))
	elif main.screen != null:
		c = main.screen.pulse_targets.get(key)
	if c == null or not is_instance_valid(c) or not (c is Control) or not c.is_visible_in_tree():
		return null
	return c
