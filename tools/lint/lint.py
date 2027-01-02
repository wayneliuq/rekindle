#!/usr/bin/env python3
"""The house rules a text search can hold. The words of the game's texts are in wording.py and game/tests/words.gd, GDScript's own warnings in project.godot.

  lint.py           checks the game; every hit beyond known.json fails, and so does a number in known.json that is higher than needed
  lint.py --shrink  lowers known.json to what is left. It never raises a number: a new hit is fixed, not written down
  lint.py --all     shows the known hits too
  lint.py --test    checks the rules themselves: each must find its bad lines and leave its good ones alone
"""
import json, re, sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "game"
KNOWN = Path(__file__).with_name("known.json")
MOST_LINES = 60   # in one function
MOST_WIDE = 160   # signs in one line, a tab is 4
SCREEN = ("play", "menus", "ui")
CODE = ("rules",) + SCREEN

# Modules of the rules in order: each uses only those above it. The rest of rules/ is free to use and be used: heroes, Omens and
# whatever belongs to one realm, which the modules call at fixed points, and the castle between sieges.
ORDER = """J Rng Num Cards RankText Ledger RealmMap Fx Lane Reach Piles Hurt Mana Board Turrets Traps Enemies Aim Fusion Spells Lasting
	CardPlay Waves HeadStart Bot Siege SiegeSave Show""".split()
UPWARDS = {  # the calls that go the other way
	("Hurt", "Mana.gain_mana"): "a kill pays Mana",
	("Board", "Spells.reflex"): "a card in the hand can answer a turret's fall",
	("Turrets", "Spells.reflex"): "a card in the hand can answer a turret that overheats",
}

# What only one file may do, so the rest that belongs to the change is never forgotten: what, how it looks, where it may stand.
OWNED = [
	("end a siege", r"\bs\.over *= ", "siege.gd"),
	("change the castle's greatest health", r"\.fort\.max *[-+*]?= ", "board.gd"),
	("change the greatest Mana", r"\bs\.manaMax *[-+*]?= ", "mana.gd"),
	("put a card in the hand", r"\bs\.hand\.append(?:_array)?\(", "piles.gd"),
	("discard a card", r"\bs\.discard\.append(?:_array)?\(", "piles.gd"),
	("spend a card", r"\bs\.ash\.append(?:_array)?\(", "piles.gd"),
	("put on or clear a pad", r"\bs\.(?:slots|back)\[[^\]]*\] *= ", "board.gd"),
	("build a turret, Trap or Monument, which only a card does that the player drops", r"\bBoard\.mk_(?:tower|fort)\(", "card_play.gd"),
]

# The dictionaries whose fields all stand in one literal: the name in the code, the file and the function that has the literal.
# What one hero (s.hero) or one Omen (s.om) keeps for itself is not here: those fields come and go with their owner.
STATE = {
	"s": ("rules/siege.gd", "_blank"),
	"s.sp": ("rules/spoils.gd", "new_sp"),
	"s.eff": ("rules/effects.gd", "no_eff"),
}
# The files with the tables of what cards do: "word": value.
CARD_TABLES = ("rules/cards.gd", "rules/evo.gd", "rules/fire.gd", "rules/deal_list.gd")
OF_DICTIONARY = set("get has has_all erase keys values size is_empty duplicate merge merged clear append any".split())

# Every page that may cover the screen. Those that open by themselves, or in the way of what the player just did, ask something that
# can't be asked on the screen behind them: what stands here is the question. The others open because the player wants a closer look.
ASKS = {
	"menus/rune_table.gd: choose": "which card the rune goes on",
	"play/back_page.gd: cloud": "which of two castles to keep",
	"play/choice_page.gd: show": "what the card just played should do, or which two cards become one",
	"play/fall_page.gd: show": "what to do after the siege; it is over, so nothing is covered",
	"play/omen_page.gd: _choose": "under which Omen the next siege stands",
	"play/omen_page.gd: _relic": "which relic comes along",
	"play/pad_page.gd: evolve": "which of two forms",
	"play/realm_page.gd: show": "go to the new realm or stay",
	"play/skip_page.gd: start": "where the siege starts",
	"play/skip_page.gd: _relics": "which relics",
	"play/skip_page.gd: _card": "which card gets which powers",
	"play/spoil_page.gd: show": "which spoil",
	"play/spoil_page.gd: remove": "which card leaves",
	"menus/home_page.gd: move_on": "end the siege that is being fought",
	"menus/home_page.gd: _rebirth": "start over, and with which mutation",
	"menus/parts.gd: ask": "erase everything",
	"menus/deck_sheet.gd: fresh": "which hero leads the new deck",
	"menus/deck_sheet.gd: rename": "the name of the deck",
	"menus/unlock_page.gd: open": "buy the full game",
}
LOOKS = """play/big_page.gd: show, play/card_page.gd: show, play/coming_page.gd: list, play/counter_page.gd: _relics, play/counter_page.gd: list,
	play/hero_card.gd: page, play/pad_page.gd: show, play/pad_page.gd: card, play/pile_page.gd: show, play/play.gd: explain_hero, menus/castle.gd: show_card,
	menus/deck_sheet.gd: summary, menus/home_page.gd: settings, menus/home_page.gd: _flashes, menus/home_page.gd: _credits""".replace("\n\t", " ").split(", ")

RULES = {}


def rule(name, why, bad, good):
	"""bad and good: lists of (path, text) or of text, which then stands in rules/x.gd. Each of bad must be found; a list in it is files that belong together. good is one game."""
	def add(check):
		RULES[name] = {"why": why, "check": check, "bad": bad, "good": good}
		return check
	return add


SIEGE = ("rules/siege.gd", "static func _blank() -> Dictionary:\n	return {\n		\"wave\": 0.0,\n		\"hero\": { \"hp\": 1.0 },\n	}\n\n\nstatic func f() -> void: pass")
TABLE = ("rules/cards.gd", "	FX = {\n		\"Moat\": { \"dmg\": 1.0, \"soak\": 2.0 },\n	}")


class File:
	def __init__(self, path, text):
		self.path, self.lines = path, text.split("\n")
		self.folder, self.name = path.split("/")[0], path.split("/")[-1]
		self.code, self.notes = zip(*map(split, self.lines))  # code with its texts emptied; comments
		self.said = [line[:len(line) - len(note)] for line, note in zip(self.lines, self.notes)]  # code with its texts
		self.klass = next((m[1] for l in self.code if (m := re.match(r"class_name (\w+)", l))), "")

	def find(self, pattern, notes=False):
		seek = re.compile(pattern)
		return [(self, n, m[0].strip()) for n, line in enumerate(self.notes if notes else self.code, 1) for m in seek.finditer(line)]

	def functions(self):
		"""(name, first line, how many lines). Rows of a table don't count."""
		out, rows = [], 0
		for n, line in enumerate(self.code):
			if m := re.match(r"(?:static )?func (\w+)", line): out.append([m[1], n + 1, 1]); rows = 0
			elif out and re.match(r"\t+\"\" *:.*[,\[{(]\s*$", line): rows += 1
			elif out and line.startswith("\t") and line.strip(): out[-1][2] = n + 2 - out[-1][1] - rows
		return out

	def fields(self, function):
		"""the first keys of the literal that a function has"""
		at = next((n for n, line in enumerate(self.said) if re.match(r"(?:static )?func %s\b" % function, line)), len(self.said))
		body = [line for line in self.said[at + 1:]]
		end = next((n for n, line in enumerate(body) if re.match(r"\S", line)), len(body))
		return {m[1] for line in body[:end] if (m := re.match(r"\t\t\"(\w+)\":", line))}

	def words(self, pattern):
		"""(line, word) for each word that the pattern names in one of its groups"""
		seek = re.compile(pattern)
		return [(n, next(filter(None, m.groups()))) for n, line in enumerate(self.said, 1) for m in seek.finditer(line)]


def split(line):
	code, quote, i = "", "", 0
	while i < len(line):
		c = line[i]
		if quote:
			if c == "\\": i += 1
			elif c == quote: quote = ""; code += c
		elif c in "\"'": quote = c; code += c
		elif c == "#": return code, line[i:]
		else: code += c
		i += 1
	return code, ""


@rule("rules stay off the screen", "rules/ draws nothing, plays nothing, reads no clock but J.now() and knows no page",
	["	Sound.play(\"hit\")", "	var t := Time.get_ticks_msec()", "	return Words.realm(r)", "extends Node"],
	["	return J.now()", "	# Sound.play is elsewhere", "	s.Look = 1.0", ("rules/j.gd", "	return Time.get_unix_time_from_system()"), ("play/x.gd", "	Sound.play(\"hit\")")])
def off_screen(files):
	pages = {f.klass for f in files if f.folder in SCREEN and f.klass} | {"Sound", "Words", "Look", "Art", "Prefs"}
	names = "|".join(sorted(pages | {"Input", "OS", "Engine", "DisplayServer", "RenderingServer", "Time"}))
	for f in files:
		if f.folder == "rules" and f.name != "j.gd": yield from f.find(r"(?<![\w.])(?:%s)\.\w+|^extends (?!RefCounted)\w+" % names)


@rule("modules only use those before them", "the order is in tools/lint/lint.py; it keeps the rules free of circles",
	[("rules/lane.gd", "class_name Lane\n	Siege.fall(s)"), ("rules/hurt.gd", "class_name Hurt\n	Mana.swell(s)")],
	[("rules/siege.gd", "class_name Siege\n	Lane.alive(s)"), ("rules/hurt.gd", "class_name Hurt\n	Mana.gain_mana(s)\n	Frost.tick(s)")])
def order(files):
	for f in files:
		if f.folder != "rules" or f.klass not in ORDER: continue
		later = ORDER[ORDER.index(f.klass) + 1:]
		if later: yield from (h for h in f.find(r"(?<![\w.])(?:%s)\.\w+" % "|".join(later)) if (f.klass, h[2]) not in UPWARDS)


@rule("dice come from the siege", "a siege saved and loaded must roll the same",
	["	var x := randf()", "	list.shuffle()", "	return list.pick_random()"], ["	var x: float = s.r.next()", "	Siege.shuffle(s, list)", ("play/x.gd", "	x = randf()")])
def dice(files):
	for f in files:
		if f.folder == "rules": yield from f.find(r"(?<![\w.])(?:rand(?:i|f|fn|omize|i_range|f_range)\(|RandomNumberGenerator\b)|\.(?:shuffle|pick_random)\(\)")


@rule("sorting keeps equals in order", "sort_custom shuffles equals, and then a loaded siege goes another way: use J.sort",
	["	list.sort_custom(func(a, b): return a.y < b.y)"], ["	J.sort(list, func(a, b): return a.y - b.y)", ("rules/j.gd", "	order.sort_custom(by)")])
def stable(files):
	for f in files:
		if f.folder == "rules" and f.name != "j.gd": yield from f.find(r"\.sort_custom\(")


@rule("one file does each of these", "; ".join("%s: %s" % (what, where) for what, _, where in OWNED) + ". The rest that belongs to the change is there too",
	["	s.over = true", "	s.hand.append(c)", "	s.discard.append_array(cards)", ("play/x.gd", "	s.fort.max += 1.0"), "	s.slots[i] = null",
		"	var t := Board.mk_tower(s, c, 0.0)"],
	[("rules/siege.gd", "	s.over = true"), "	if s.over == true: return", ("rules/piles.gd", "	s.hand.append(c)"), "	var t = s.slots[i]"])
def owners(files):
	for f in files:
		if f.folder in CODE: yield from (h for _, pattern, where in OWNED if f.name != where for h in f.find(pattern))


@rule("a siege has only fields it starts with", "; ".join("%s: %s in %s" % (name, *at) for name, at in STATE.items()) + ". An older save lacks any other",
	[[SIEGE, "	s.wvae += 1.0"], [SIEGE, "	if s.get(\"wvae\"): return"], [SIEGE, ("play/x.gd", "	play.s.wvae = 1.0")], [SIEGE, "	J.post(s, \"wvae\", 1.0)"],
		[("rules/spoils.gd", "static func new_sp() -> Dictionary:\n	return {\n		\"picks\": [],\n	}"), "	s.sp.piks = []"]],
	[SIEGE, "	s.wave += s.get(\"wave\")", "	if s.has(\"wave\"): s.erase(\"wave\")", "	s.hero.hedge = null", "	e.s.wave", "	Fx.gems.x = 1.0", "	# s.wvae", "	print(\"s.wvae\")",
		("menus/x.gd", "	s.shadow_size = 1"), "	for k in s.keys(): pass"])
def fields(files):
	by = {f.path: f for f in files}
	for name, (path, function) in STATE.items():
		if path not in by: continue
		known = by[path].fields(function) | OF_DICTIONARY
		at = re.escape(name)
		for f in files:
			if f.folder in ("rules", "play"):
				words = f.words(r"(?<!\w)%s\.(?:(?:get|has|erase)\(\"(\w+)\"|(\w+))|\bJ\.\w+\(%s, \"(\w+)\"" % (at, at))
				yield from ((f, n, name + "." + word) for n, word in words if word not in known
					and re.search(r"(?<!\w)%s(?:\.(?:%s\b|(?:get|has|erase)\(\")|, \")" % (at, word), f.code[n - 1]))


@rule("cards and rules use the same words", "each word in the tables of cards is read somewhere, and each word read from a card's effect is in a table",
	[[TABLE, "	if fx.get(\"dmg\"): pass"], [TABLE, "	return fx.dmg + fx.sosk"], [TABLE, "	var n = fx.dmg + Fx.of(s, name).get(\"sosk\")"], [TABLE, "	var n = fx.dmg + a.fx.sosk"]],
	[TABLE, "	return fx.dmg * fx.get(\"soak\", 1.0) * fx.size()", "	s.fx.append(1)", "	# fx.sosk"])
def words(files):
	tables = [f for f in files if f.path in CARD_TABLES]
	given = {}
	for f in tables:
		for n, word in f.words(r"\"([a-z]\w*)\" *:"): given.setdefault(word, (f, n, word + " is never read"))
	read = {word for f in files if f.folder in CODE for _, word in f.words(r"\.(\w+)|\"(\w+)\"(?! *:)")}
	yield from (at for word, at in given.items() if word not in read)
	of_card = r"(?:(?<![\w.])fx|(?<!\bs)\.fx|\bFx\.of\([^()]*\)|\branked_fx\([^()]*\)|\bCards\.FX(?:\[[^\]]*\]|\.get\([^()]*\)))"
	for f in files:
		if f.folder == "rules":
			for n, word in f.words(of_card + r"\.(?:(?:get|has|erase)\(\"(\w+)\"|(\w+))"):
				if word not in given and word not in OF_DICTIONARY: yield f, n, word + " is in no table"


@rule("only the player calls a wave", "nothing in the rules calls one but the player's stand-in",
	["	Waves.call_wave(s)"], ["static func call_wave(s: Dictionary) -> bool:", ("rules/bot.gd", "	call_wave(s)"), ("play/play.gd", "	Siege.call_wave(s)")])
def waves(files):
	for f in files:
		if f.folder == "rules" and f.name != "bot.gd": yield from f.find(r"(?<!func )\bcall_wave\(")


@rule("pages don't pay out", "what a player gets or pays is worked out in rules/; the tester menu gives freely",
	[("menus/x.gd", "	d.embers -= 5.0"), ("play/x.gd", "	m.shards = 3.0")], [("menus/x.gd", "	if d.embers >= 5.0: return"), ("play/tester.gd", "	d.embers += 5.0"), "	d.embers += 5.0"])
def rewards(files):
	for f in files:
		if f.folder in SCREEN and f.name != "tester.gd": yield from f.find(r"\.(?:embers|shards|wonPacks|gems)(?:\[[^\]]*\])? *[-+*]?= ")


@rule("buttons come from Look", "Look.button and Look.deal keep them one label with nothing under it, Parts.bare is for pictures",
	[("menus/x.gd", "	var b := Button.new()")], [("menus/x.gd", "	var b := Look.button(\"Play\")"), ("play/look.gd", "	var b := Button.new()")])
def button(files):
	for f in files:
		if f.folder in SCREEN and f.name not in ("look.gd", "parts.gd"): yield from f.find(r"\bButton\.new\(")


@rule("a page asks something", "a pop-up is only for a decision that can't be made on the screen behind it. What was won flies to where it is kept (gains.gd, "
	"Hud.sparks), news is a line (crier.gd), an explanation is a bubble() beside the finger, and a second thought is Parts.twice. A page that really asks "
	"goes into ASKS in tools/lint/lint.py, with its question",
	[("play/x.gd", "static func won(play: Control) -> void:\n	play.sheet.page()\n	play.sheet.head(\"You won\")"), ("menus/x.gd", "func done(c: Castle) -> void:\n	var box := c.pop.page(true)")],
	[("play/x.gd", "func about(word: String) -> void:\n	tip.page()\n	tip.bubble()"), ("play/spoil_page.gd", "static func show(play: Control) -> void:\n	sheet.page(false)"),
		("play/tester.gd", "func _over() -> void:\n	sheet.page()"), ("menus/x.gd", "func go() -> void:\n	c.pages.home.enter()")])
def asks(files):
	for f in files:
		if f.folder not in SCREEN or f.name == "tester.gd": continue
		at = ""
		for n, line in enumerate(f.code, 1):
			if m := re.match(r"(?:static )?func (\w+)", line): at = m[1]
			name = "%s: %s" % (f.path, at)
			if re.search(r"\b(?:sheet|tip|pop)\.page\(", line) and name not in ASKS and name not in LOOKS and ".bubble()" not in "".join(f.code[n:n + 1]): yield f, n, name


@rule("the later price stays hidden", "Store.LATER is only for store.gd's own sums",
	[("play/x.gd", "	say(Store.LATER)")], [("play/store.gd", "	return Store.LATER")])
def later(files):
	for f in files:
		if f.name != "store.gd" and f.folder in CODE: yield from f.find(r"\bStore\.LATER\b")


@rule("sounds are there", "a name in Sound.play has its file in game/sound",
	[("play/x.gd", "	Sound.play(\"no such sound\")")], [("play/x.gd", "	Sound.play(\"arrow\")\n	Sound.play(name)")])
def sounds(files):
	for f in files:
		for n, line in enumerate(f.lines, 1):
			for m in re.finditer(r"\bSound\.play\(\"([^\"]*)\"", line):
				if not (GAME / "sound" / (m[1] + ".ogg")).exists(): yield f, n, m[1]


@rule("comments say how things are", "not how they were, who wanted them or when: that is in git",
	["## SPEC §4: the wave", "	var x := 1.0  # see fusion.ts", "# changed 2025-01-31", "# the web game did this", "# rebalance v1", "# It used to be 3.", "# Plain TypeScript"],
	["## A wave that is over", "	var x := \"SPEC\"", "# used to pay for cards", "# 20 of 30"])
def history(files):
	for f in files:
		yield from f.find(r"\bSPEC\b|[Ss]pec §|\w\.tsx?\b|TypeScript|\b[Ww]eb (?:game|version)|\b20\d\d-\d\d|(?:[Ii]t|[Tt]his|[Tt]hey|[Tt]here) used to|[Rr]ebalance|[Pp]rototype|(?:spell|card) review|[Pp]laytest", notes=True)


@rule("lines fit", "at most %d signs, a tab is 4" % MOST_WIDE, ["	" + "x" * 157], ["	" + "x" * 156])
def wide(files):
	for f in files:
		for n, line in enumerate(f.lines, 1):
			if len(line.expandtabs(4)) > MOST_WIDE: yield f, n, "%d signs" % len(line.expandtabs(4))


@rule("functions say their types", "every parameter and what comes back; a lambda may leave them out",
	["func f(a, b: float) -> void:", "static func g(a: float):"], ["func f(a: float, b := 1.0, c: Array[int] = [1, 2]) -> void:", "	var f := func(a): return a"])
def typed(files):
	for f in files:
		for n, line in enumerate(f.code, 1):
			m = re.match(r"(?:static )?func (\w+)\((.*)\)(.*):", line)
			if not m: continue
			flat = m[2]
			while flat != (flat := re.sub(r"\([^()]*\)|\[[^\[\]]*\]|\{[^{}]*\}", "", flat)): pass
			if "->" not in m[3] or any(p.strip() and ":" not in p for p in flat.split(",")): yield f, n, m[1]


@rule("functions stay short", "at most %d lines" % MOST_LINES,
	["func f() -> void:\n" + "	pass\n" * MOST_LINES], ["func f() -> void:\n" + "	pass\n" * (MOST_LINES - 1) + "\n\nfunc g() -> void:\n	pass"])
def short(files):
	for f in files:
		if f.folder != "tests": yield from ((f, n, "%s has %d lines" % (name, size)) for name, n, size in f.functions() if size > MOST_LINES)


def astray(page):
	"""the files and the checks (`file.gd: function` in game/tests) that a page names and that aren't there"""
	out = [path for path in re.findall(r"`((?:game|tools|docs)/[\w./-]+)`", page) if not (ROOT / path).exists()]
	for file, function in re.findall(r"`(\w+\.gd): (\w+)`", page):
		path = GAME / "tests" / file
		if not path.exists() or not re.search(r"(?m)^func %s\(" % function, path.read_text()): out.append("%s: %s" % (file, function))
	return out


def test():
	broken = 0
	if len(astray("`game/rules/cards.gd` `game/no.gd` `words.gd: ranks` `words.gd: nothing` `no.gd: go`")) != 3: broken += 1; print("astray() misses something")
	for name, r in RULES.items():
		def hits(cases):
			return list(r["check"]([File(*c) if isinstance(c, tuple) else File("rules/x.gd", c) for c in cases]))
		for cases in [c if isinstance(c, list) else [c] for c in r["bad"]]:
			if not hits(cases): broken += 1; print("%s: doesn't find %r" % (name, cases))
		for h in hits(r["good"]): broken += 1; print("%s: finds %r, which is fine" % (name, h[2]))
	print("lint: %d rules, %d broken" % (len(RULES), broken))
	return broken


def main():
	if "--test" in sys.argv: return test()
	files = [File(str(p.relative_to(GAME)), p.read_text()) for d in CODE + ("tests",) for p in sorted((GAME / d).rglob("*.gd"))]
	if len(files) < 50: return print("only %d scripts found" % len(files)) or 1
	rules = {f.name: f.klass for f in files if f.folder == "rules"}
	readme = (ROOT / "README.md").read_text()
	if gone := set(ORDER) - set(rules.values()): return print("ORDER in tools/lint/lint.py names modules that aren't there: %s" % ", ".join(sorted(gone))) or 1
	if odd := set(rules) ^ set(re.findall(r"(?m)^\| `(\w+\.gd)` \|", readme)): return print("README.md's list of the rules and game/rules differ: %s" % ", ".join(sorted(odd))) or 1
	for page in sorted((ROOT / "docs").glob("*.md")):
		if lost := astray(page.read_text()): return print("docs/%s names what isn't there: %s" % (page.name, ", ".join(lost))) or 1
	known = json.loads(KNOWN.read_text())
	left, wrong = {}, 0
	for name, r in RULES.items():
		hits = list(r["check"](files))
		if name == "functions stay short":  # by name and size, so that a long one can move but not grow
			sizes = defaultdict(list)
			for h in hits: sizes[h[2].split()[0]].append((int(h[2].split()[2]), h))
			new, spare, left[name] = [], False, {}
			for f in sorted(set(sizes) | set(known[name])):
				now, was = sorted(sizes[f], key=lambda x: -x[0]), known[name].get(f, [])
				new += [h for i, (size, h) in enumerate(now) if i >= len(was) or size > was[i]]
				spare |= [size for size, _ in now] != was
				if now: left[name][f] = [min(size, was[i]) for i, (size, _) in enumerate(now) if i < len(was)]
		else:
			new = hits if len(hits) > known[name] else []
			spare, left[name] = len(hits) < known[name], min(len(hits), known[name])
		if new or "--all" in sys.argv:
			print("%s: %s. %d found, %s known" % (name, r["why"], len(hits), known[name] if isinstance(known[name], int) else "some"))
			for f, n, what in new or hits: print("  game/%s:%d  %s" % (f.path, n, what))
		if new: wrong += 1
		elif spare and "--shrink" not in sys.argv: wrong += 1; print("%s: fewer are left than known.json says. Run tools/lint/lint.py --shrink" % name)
	if "--shrink" in sys.argv: KNOWN.write_text(json.dumps(left, indent="\t") + "\n")
	print("lint: %d scripts, %d rules, %d WRONG" % (len(files), len(RULES), wrong))
	return wrong


if __name__ == "__main__": sys.exit(1 if main() else 0)
