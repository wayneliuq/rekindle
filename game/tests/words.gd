extends SceneTree
## Checks the words a player reads: a rule or a button names the thing meant and never says "it", and every edit a rank makes
## to a card's text finds its words. A Trap activates: before that a text calls it inactive, never face-down or armed. The story (lore, flavour, what heroes say) is free.
##   godot --headless --path game -s tests/words.gd

const STORY := ["lore", "flavour", "lines", "blurb"]
const CODE := ["res://rules", "res://play", "res://menus", "res://ui", "res://battle"]

var bad := 0
var read := 0
var _it := RegEx.create_from_string("(?i)\\b(it|itself|it['’]s)\\b")
var _trap := RegEx.create_from_string("(?i)\\bface[- ]?down\\b|(?<!-)\\b(un)?arm(s|ed|ing)\\b")


func ok(what: String, yes: bool) -> void:
	if not yes:
		bad += 1
		print("WRONG ", what)


func _init() -> void:
	J.boot()
	ok("the check finds the word", _it.search("Tap it.") != null and _it.search("Its health, a pit, 12 items") == null)
	ok("the check finds a Trap's old words", _trap.search("Your face-down Traps") != null and _trap.search("Arms in 2 waves") != null and _trap.search("Armoured, the Over-Armed") == null)
	for file in DirAccess.get_files_at("res://data"):
		if file.ends_with(".json"): look(JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)), file)
	for dir in CODE:
		for file in DirAccess.get_files_at(dir): if file.ends_with(".gd"): code(dir + "/" + file)
	ranks()
	ok("there was something to read (%d)" % read, read > 3000)
	print("words: %d texts, %d WRONG" % [read, bad])
	quit(1 if bad else 0)


func say(text: String, where: String) -> void:
	read += 1
	ok("%s says \"it\": %s" % [where, text], _it.search(text) == null)
	if " " in text: ok("%s: a Trap is \"active\" or \"inactive\": %s" % [where, text], _trap.search(text) == null)  # one word alone is a name in the code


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


func ranks() -> void:
	for name in RankText.RANK_EDITS:
		if not Cards.CARD.has(name): continue
		var text: String = Cards.CARD[name].text
		for r in 2:
			for e in RankText.edits_of(RankText.RANK_EDITS[name][r]):
				ok("%s, rank %d: \"%s\" is in the text" % [name, r + 2, e[0]], not e[0] or text.contains(e[0]))
			text = RankText.ranked_text(name, Cards.CARD[name].text, r + 2.0)
