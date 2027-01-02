extends "res://tests/kit.gd"
## Reads every text of the data and the code. A text names the thing meant and never says "it", and joins nothing with a dot. A Trap
## activates: before that a text calls it inactive, never face-down or armed. The story is free. Every edit a rank makes to a card's
## text finds its words, and keywords stay few.

const STORY := ["lore", "flavour", "lines", "blurb"]  ## and what heroes say

## KEYWORDS. An effect on a card is one thing it changes ("about" in keywords.json) plus how much, how long, who, when, only if and at what
## cost. Only a new thing can be a new keyword; the rest is written out with its number ("costs 1 less", "Stun 1s"). So:
## at most BUDGET of them (enemy traits and the two card types are apart), each on LEAST cards or more, at most MOST on one card, and two
## about the same thing need a "why". To add one over the budget, take one away. Those marked "system" are rules of the game, not effects a card
## picks, so they may stand on fewer cards.
const BUDGET := 20
const LEAST := 5
const MOST := 4
const LONGEST := 400  ## letters in what a tap on a keyword says
const HINT := 80  ## letters in a hint of the tutorial
## What was a keyword once, or a second name for one. Plain words with a number took their place.
const GONE := ("\\b(Undertow|Criticals?|Repairs?|Discount|Spent|Focus|Swell|Neighbours?|Scorch|Cinder|Blaze|All-in|Ripen(s|ed)?|Sow|Sown|Seeded|"
	+ "Mire|Briarfire|Early Harvest|Seeks?|Recalls?|Reflex|Countdown|Multi-shots?|Delves?|Stockpile|Cold Snap)\\b")

var read := 0
var _it := RegEx.create_from_string("(?i)\\b(it|itself|it['’]s)\\b")
var _trap := RegEx.create_from_string("(?i)\\bface[- ]?down\\b|(?<!-)\\b(un)?arm(s|ed|ing)\\b")
var _near := RegEx.create_from_string("(?i)\\bnear(by|er|est)?\\b")


func go() -> void:
	quiet = true
	ok("the check finds the word", _it.search("Tap it.") != null and _it.search("Its health, a pit, 12 items") == null)
	ok("the check finds a Trap's old words",
		_trap.search("Your face-down Traps") != null and _trap.search("Arms in 2 waves") != null
		and _trap.search("Armoured, the Over-Armed") == null)
	for file in files("res://data", ".json").filter(func(f): return not f.ends_with("effect_words.json")):  # that one no player reads
		look(JSON.parse_string(FileAccess.get_file_as_string(file)), file)
	for folder in ["res://rules", "res://play", "res://menus"]: for file in files(folder, ".gd"): code(file)
	hints()
	hanging()
	ranks()
	effects()
	grammar()
	keywords()
	ok("there was something to read (%d)" % read, read > 3000)


func say(text: String, where: String) -> void:
	read += 1
	ok("%s says \"it\": %s" % [where, text], _it.search(text) == null)
	if " " in text: ok("%s: a Trap is \"active\" or \"inactive\": %s" % [where, text], _trap.search(text) == null)  # one word alone is a name in the code
	if " " in text: ok("%s: say \"in range\", or \"closest\" for the one: %s" % [where, text], _near.search(text) == null)
	ok("%s joins words with a dot: %s" % [where, text], not text.contains("·") or text == SiegeSave.BY)  # that one joined the names of fused cards in old saves


func look(x: Variant, where: String) -> void:
	if x is String: say(x, where)
	elif x is Array: for i in x.size(): look(x[i], "%s %d" % [where, i])
	elif x is Dictionary:
		for k in x: if not k in STORY: look(x[k], "%s %s" % [where, k])


## Every text between quotes in a script, comments left out.
func code(path: String) -> void:
	var n := 0
	for line in FileAccess.get_file_as_string(path).split("\n"):
		n += 1
		var open := -1
		var i := 0
		while i < line.length():
			var c := line[i]
			if open < 0:
				if c == "#": break
				if c == "\"": open = i
			elif c == "\\": i += 1
			elif c == "\"":
				say(line.substr(open + 1, i - open - 1), "%s:%d" % [path, n])
				open = -1
			i += 1


## A hint of the tutorial is short, and says what happens in plain words. The player may not have met the keywords yet, and a hint can't be
## tapped to explain them. Only Affinity has a hint of its own.
func hints() -> void:
	Words.boot()
	var quoted := RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]* [^\"]*)\"")
	var gesture := RegEx.create_from_string("\\bDrag (a|the|this)\\b")  # with a finger, not the status
	var plain := func(text: String) -> bool:
		text = gesture.sub(text, "", true)
		return Words._finder.search_all(text).all(func(m): return Words._words[m.get_string()].word == "Affinity")
	ok("the check finds a keyword in a hint", not plain.call("no Drag, stun, ice or pull works") and plain.call("resists stun"))
	var n := 0
	for line in FileAccess.get_file_as_string("res://play/guide.gd").split("\n"):
		if line.strip_edges().begins_with("#"): continue
		for m in quoted.search_all(line.get_slice("  ##", 0)):
			n += 1
			ok("a hint is at most %d letters: %s" % [HINT, m.get_string(1)], m.get_string(1).length() <= HINT)
			ok("a hint uses no keyword: %s" % m.get_string(1), plain.call(m.get_string(1)))
	ok("there are hints (%d)" % n, n > 20)


## GDScript gives an `else` to the last `if` of the line above, however far to the left it stands: `if a: if b: x`, then `else`, is never
## what was meant.
func hanging() -> void:
	var two := RegEx.create_from_string("^(\\t*)(?:if|elif|else)\\b[^#]*: if [^#]*: ")
	var other := RegEx.create_from_string("^(\\t*)(?:elif|else)\\b")
	ok("the check finds a hanging else", two.search("\tif a: if b: x()") != null and other.search("\telif c: y()") != null)
	var found := []
	for folder in ["res://rules", "res://play", "res://menus"]:
		for file in files(folder, ".gd"):
			var lines := FileAccess.get_file_as_string(file).split("\n")
			for i in lines.size() - 1:
				var a := two.search(lines[i])
				var b := other.search(lines[i + 1])
				if a and b and a.get_string(1) == b.get_string(1): found.append("%s:%d" % [file, i + 1])
	ok("no else hangs on the wrong if %s" % [found], found.is_empty())


func ranks() -> void:
	for name in RankText.RANK_EDITS:
		if not Cards.CARD.has(name): continue
		var text: String = Cards.CARD[name].text
		for r in 2:
			for e in RankText.edits_of(RankText.RANK_EDITS[name][r]):
				ok("%s, rank %d: \"%s\" is in the text" % [name, r + 2, e[0]], e[0] in ["", RankText.OWN] or text.contains(e[0]))
			text = RankText.ranked_text(name, Cards.CARD[name].text, r + 2.0)


## EFFECTS. Whoever reads one sentence of an effect knows who does what, without the sentence before: "All your other turrets deal 50% less
## damage", not "The others sulk". So a sentence doesn't begin with a verb that has nobody who does it, or with a word for something named
## before. The line of a rank gives the number that was there too: "Range 5 instead of 4", not "Range 5".
const VAGUE := ("^(Keeps?|Costs?|Deals?|Fires?(?! Surge)|Attacks|"
	+ "Gains?|Takes(?! up)|Also|Starts?|Lasts?|Comes?|Turns|Does|Collects|Gives?|Helps?|Reaches|Stops?|Spends|"
	+ "Works?|Only|Once\\.|One use|No limit|They|Those (?=(take|stop|are|die|get)\\b)|The (others|rest)|Then (?!all|every))\\b"
	+ "|\\b([Tt]he others|[Tt]he rest(?! of)|on top(?! of)|a little|twice as many\\.|^Once every \\d+s\\.|the damage bonus is \\d)")
const BARE := "^(Range|Pierce|Burn|Soak|Drag|Thorns|Chill|Stun|Draw|Shield of|Up to) ?[\\d.]+s?\\.$"

func effects() -> void:
	var vague := RegEx.create_from_string(VAGUE)
	var bare := RegEx.create_from_string(BARE)
	for bad in ["The others sulk.", "No limit.", "Costs 1 less.", "Keeps its highest bonus.", "Then silent for 10s.", "They cost 1 less.", "Once every 20s."]:
		ok("the check finds: %s" % bad, vague.search(bad) != null)
	for good in ["This card costs 1 less.", "Then every enemy gets Burn 2.", "Those cards cost 1 more.", "Take 2 Seeds from your deck.", "Draw 2."]:
		ok("the check leaves alone: %s" % good, vague.search(good) == null)
	ok("the check finds a number alone", bare.search("Range 5.") != null and bare.search("Range 5 instead of 4.") == null)
	var texts := {}
	for id in Omens.SAY: texts[id] = [Omens.SAY[id], Omens.ALWAYS]
	for x in Spoils.HEIRLOOMS: texts[x.name] = [x.text, J.nn(x.get("down"), "")]
	for name in Meta.SKILL: texts[name] = [Meta.SKILL[name].text]
	for h in J.data("heroes.json"): for k in h.skills: texts[k.name] = [k.text]
	for f in Deeds.FOES: texts[f.name] = [f.trait]
	for realm in Bosses._files_of(): for boss in realm.DOES: for k in realm.DOES[boss]: texts["%s: %s" % [boss, k]] = [realm.DOES[boss][k].say]
	for x in Dynasty.BLOODLINES: texts[x.name] = [x.boon, J.nn(x.get("cost"), "")]
	for x in J.data("collections.json"): texts["The Surge of " + x.name] = [x.perk]
	for k in Effects.PERKS: texts[Effects.PERKS[k].name] = [Effects.PERKS[k].text]
	for k in Pads.KIND: texts["Pad: " + k] = [Pads.KIND[k].say]
	for k in TurretStatus.ALL: texts["Status: " + k] = [TurretStatus.ALL[k].say]
	var n := 0
	for name in texts: for text in texts[name]: for part in text.split(". ", false):
		n += 1
		ok("%s: who does what in \"%s\"?" % [name, part], vague.search(part.trim_suffix(".") + ".") == null)
	for c in Cards.CARDS: for line in J.arr(c.get("ranks")): ok("%s: a rank says what the number was: %s" % [c.name, line], bare.search(line) == null)
	ok("there were effects to read (%d)" % n, n > 350)


## GRAMMAR. A card's text has two blocks with fixed signs, see "The text of a card" in docs/WORDS.md. What is wrong with a text, or "".
const OPENS := "^(Aim\\b|Heat\\b|Grows(, also| in your hand|\\.?$))"  ## keywords that say what the card is come first
const CLOSES := "^(Fits|Playable)\\b"  ## where a card fits and how often it can be played come last
const PAYS := "(?i)\\b(spends? [^.:;]*|you lose [^.:;]*|discard [^.:;]*|take [^.:;]* down|(burns|melts) [^.:;]*);"  ## a cost stands before a semicolon

func ungrammatical(text: String) -> String:
	var is_in := func(pattern: String, line: String) -> bool: return RegEx.create_from_string(pattern).search(line) != null
	var blocks := text.split("\n")
	if blocks.size() > 2 or blocks.size() == 2 and not blocks[1].begins_with(RankText.ENEMIES): return "two blocks, and the lower one starts with \"Enemies:\""
	if text.count(RankText.ENEMIES) > 1 or not blocks[0].begins_with(RankText.ENEMIES) and RankText.ENEMIES in blocks[0]: return "one label"
	if is_in.call("(^|[.:] )(This (turret|Trap|Monument|equip|spell|card)|Shots|Hits) ", text): return "no name means this card"
	if is_in.call("[Ee]very enemy (in range )?(takes|gets)|[Ee]nemies in range (take|get)", text): return "the label already says enemies"
	if is_in.call("[;:] [\\d.]+(s|%)?( instead\\b|\\.$|\\. )|[;:] none\\.", text): return "a number says what it is the number of"
	if "at least" in text: return "say the minimum itself: \"minimum {100}\""
	if "no limit" in text: return "a limit is named only where there is one"
	if is_in.call("[Ss]pends? \\d+ Affinity|Enemies:[^\n]*-\\d+ Affinity", text): return "what a card takes by itself is \"-5 Affinity:\", on your own side"
	if text.count(";") != RegEx.create_from_string(PAYS).search_all(text).size(): return "a semicolon stands after a cost"
	for block in blocks:
		if not block.ends_with("."): return "a block ends with a full stop"
		if block.begins_with(RankText.ENEMIES): continue
		var at := 0  # 0 keywords, 1 the rest, 2 what closes the block
		for line in block.split(". "):
			var is_now := 0 if is_in.call(OPENS, line) else 2 if is_in.call(CLOSES, line) else 1
			if is_now < at: return "keywords first, then the effects, then where it fits and how often it can be played"
			at = is_now
	return ""


func grammar() -> void:
	for bad in ["This turret fires 4 arrows/second.", "Draw 1", "Draw 1.\nFoes: Burn 1.", "Every enemy takes {20} damage.", "Draw 1; draw 2.",
			"Playable once. Draw 1.", "+2 ◆. Aim.", "Enemies: Burn 1.\nEnemies: Soak 1.", "+5% damage, with no limit.",
			"All freeze for 8s, -10 Affinity; 14s instead of 8s.", "Spend 5 Affinity; Draw 1.", "Enemies: -5 Affinity: Burn 3.", "Bosses: 10%.",
			"+{10} damage for each Affinity, counting at least 10."]:
		ok("the check finds: %s" % bad, ungrammatical(bad) != "")
	for good in ["Aim. Draw 1. -5 Affinity: Draw 3, otherwise Draw 1. Playable once.\nEnemies: Burn 1.", "Enemies: Soak 1."]:
		ok("the check leaves alone: %s" % good, ungrammatical(good) == "")
	for c in Cards.CARDS: if c.get("text"): for r in [1.0, 2.0, 3.0]:
		var text := RankText.ranked_text(c.name, c.text, r)
		ok("%s, rank %d: %s: %s" % [c.name, r, ungrammatical(text), text], ungrammatical(text) == "")
	var forms := form_texts()
	for name in forms: for text in forms[name]: ok("%s: %s: %s" % [name, ungrammatical(text), text], ungrammatical(text) == "")


## Every text a card can show: at each rank, and what each evolved form says.
func card_texts() -> Dictionary:
	var out := {}
	for c in Cards.CARDS: if c.get("text"):
		out[c.name] = [1.0, 2.0, 3.0].map(func(r): return RankText.ranked_text(c.name, c.text, r)) + J.arr(c.get("ranks")).filter(func(l): return l)
	return out.merged(form_texts())


func form_texts() -> Dictionary:
	var out := {}
	for b in Evo.FORMS: for form in Evo.FORMS[b]: out[form.name] = [form.say]
	for b in DealList.OF: for deal in DealList.OF[b]: out[deal.name] = [deal.say, deal.but]
	return out



func keywords() -> void:
	Words.boot()
	var on := {}
	var gone := RegEx.create_from_string(GONE)
	var stun := RegEx.create_from_string("Stun \\d+(\\.\\d)?(?!\\.?\\d|s)")
	ok("the check finds an old keyword", gone.search("Discount 1") != null and stun.search("Stun 2.") != null and stun.search("Stun 1.5s.") == null)
	var texts := card_texts()
	for name in texts:
		var here := {}
		for text in texts[name]:
			ok("%s uses a word that is no keyword any more: %s" % [name, text], gone.search(text) == null and stun.search(text) == null)
			var once := {}
			for m in Words._finder.search_all(text):
				var k: Dictionary = Words._words[m.get_string()]
				here[k.word] = true
				if not k.get("trait"): once[k.word] = true
			ok("%s has %d keywords, %d is the most: %s" % [name, once.size(), MOST, ", ".join(once.keys())], once.size() <= MOST)
		if Epic.is_epic(name) and Fx.target_kind(name) == "none": here["Echo"] = true  # said beside the word Epic
		for k in here: on[k] = on.get(k, 0) + 1
	for file in ["heroes", "trees", "deeds", "spoils", "foes", "missions", "research", "unlocks"]:
		for text in _texts(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))):
			ok("%s.json uses a word that is no keyword any more: %s" % [file, text], gone.search(text) == null and stun.search(text) == null)
	var count := 0
	var about := {}
	for k in J.data("keywords.json"):
		var said := {}
		for part in (k.meaning + (Words.STACKS if k.get("stacks") else "")).split(". ", false):
			var line: String = part.trim_suffix(".").strip_edges()
			ok("%s says twice: %s" % [k.word, line], not said.has(line))
			said[line] = true
		ok("%s is explained in %d letters, %d is the most" % [k.word, k.meaning.length(), LONGEST], k.meaning.length() <= LONGEST)
		if k.get("trait") or k.get("type"): continue
		count += 1
		ok("%s is on %d cards, %d is the least" % [k.word, on.get(k.word, 0), LEAST], k.get("system") or on.get(k.word, 0) >= LEAST)
		ok("%s says what it changes" % k.word, k.get("about", "") != "")
		if about.has(k.about): ok("%s and %s both change %s: one of them says why" % [about[k.about].word, k.word, k.about],
			k.has("why") or about[k.about].has("why"))
		else: about[k.about] = k
	ok("%d keywords, %d is the most" % [count, BUDGET], count <= BUDGET)
	for type in ["Trap", "Monument"]: ok("a tap on %s explains the type, the word in a text does not" % type,
		Words.meaning(type) != "" and Words._finder.search("a %s here" % type) == null)
	print("keywords: %d of %d, %s" % [count, BUDGET, on])


## The rules in a file of data: the texts, not the names and not the story.
func _texts(x: Variant) -> Array:
	var out := []
	if x is Array: for y in x: out += _texts(y)
	elif x is Dictionary:
		for k in x:
			if x[k] is String and k in ["text", "trait", "perk"]: out.append(x[k])
			elif not x[k] is String and not k in STORY: out += _texts(x[k])
	return out
