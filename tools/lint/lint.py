#!/usr/bin/env python3
"""The house rules a text search can hold. The words of the game's texts are in game/tests/words.gd, GDScript's own warnings in project.godot.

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

# Modules of the rules in order: each uses only those above it. A module that isn't in the list is free to use and be used.
ORDER = """J Rng Num Cards RankText Ledger Fx Lane Reach Hurt Mana Piles Board Turrets Traps Enemies Aim Spells Fusion CardPlay
	Waves HeadStart Siege Show Bot SiegeSave""".split()
CYCLES = {("Hurt", "Mana")}  # a kill pays Mana, a Swell hurts
SIBLINGS = {"Turrets", "Traps", "Enemies"}

# What only one file may do, so the rest that belongs to the change is never forgotten.
OWNED = {
	"end a siege": r"\bs\.over *= ",
	"change the castle's greatest health": r"\.fort\.max *[-+*]?= ",
	"change the greatest Mana": r"\bs\.manaMax *[-+*]?= ",
	"put a card in the hand": r"\bs\.hand\.append",
	"put on or clear a pad": r"\bs\.(slots|back)\[[^\]]*\] *= ",
}

RULES = {}


def rule(name, why, bad, good):
	"""bad and good: lists of (path, text) or of text, which then stands in rules/x.gd."""
	def add(check):
		RULES[name] = {"why": why, "check": check, "bad": bad, "good": good}
		return check
	return add


class File:
	def __init__(self, path, text):
		self.path, self.lines = path, text.split("\n")
		self.folder, self.name = path.split("/")[0], path.split("/")[-1]
		self.code, self.notes = zip(*map(split, self.lines))  # code with its texts emptied; comments
		self.klass = next((m[1] for l in self.code if (m := re.match(r"class_name (\w+)", l))), "")

	def find(self, pattern, notes=False):
		seek = re.compile(pattern)
		return [(self, n, m[0].strip()) for n, line in enumerate(self.notes if notes else self.code, 1) for m in seek.finditer(line)]

	def functions(self):
		"""(name, first line, how many lines)"""
		out = []
		for n, line in enumerate(self.code):
			if m := re.match(r"(?:static )?func (\w+)", line): out.append([m[1], n + 1, n + 1])
			elif out and line.startswith("\t") and line.strip(): out[-1][2] = n + 1
		return [(name, first, last - first + 1) for name, first, last in out]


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
	[("rules/lane.gd", "class_name Lane\n	Siege.fall(s)"), ("rules/traps.gd", "class_name Traps\n	Turrets.fire(s)")],
	[("rules/siege.gd", "class_name Siege\n	Lane.alive(s)"), ("rules/hurt.gd", "class_name Hurt\n	Mana.gain(s)\n	Frost.tick(s)")])
def order(files):
	for f in files:
		if f.folder != "rules" or f.klass not in ORDER: continue
		at = ORDER.index(f.klass)
		later = {m for i, m in enumerate(ORDER) if i > at or m in SIBLINGS and f.klass in SIBLINGS}
		later -= {f.klass} | {b for a, b in CYCLES if a == f.klass}
		if later: yield from f.find(r"(?<![\w.])(?:%s)\.\w+" % "|".join(sorted(later)))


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


@rule("one file does each of these", "; ".join(OWNED) + ": the rest that belongs to the change is there too",
	[("rules/a.gd", "	s.over = true"), ("rules/b.gd", "	s.over = true")], [("rules/a.gd", "	s.over = true\n	s.over = false"), ("rules/b.gd", "	if s.over == true: return")])
def owners(files):
	for pattern in OWNED.values():
		hits = [h for f in files if f.folder in CODE for h in f.find(pattern)]
		count = defaultdict(int)
		for h in hits: count[h[0].path] += 1
		owner = max(sorted(count), key=count.get, default="")
		yield from (h for h in hits if h[0].path != owner)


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


@rule("buttons come from Look", "Look.button and Look.deal keep them one label with nothing under it",
	[("menus/x.gd", "	var b := Button.new()")], [("menus/x.gd", "	var b := Look.button(\"Play\")"), ("play/look.gd", "	var b := Button.new()")])
def button(files):
	for f in files:
		if f.folder in SCREEN and f.name != "look.gd": yield from f.find(r"\bButton\.new\(")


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


def test():
	broken = 0
	for name, r in RULES.items():
		def hits(cases):
			return list(r["check"]([File(*c) if isinstance(c, tuple) else File("rules/x.gd", c) for c in cases]))
		alone = [[c] for c in r["bad"]] if all(isinstance(c, str) for c in r["bad"]) else [r["bad"]]
		for cases in alone:
			if not hits(cases): broken += 1; print("%s: doesn't find %r" % (name, cases))
		for h in hits(r["good"]): broken += 1; print("%s: finds %r, which is fine" % (name, h[2]))
	print("lint: %d rules, %d broken" % (len(RULES), broken))
	return broken


def main():
	if "--test" in sys.argv: return test()
	files = [File(str(p.relative_to(GAME)), p.read_text()) for d in CODE + ("tests",) for p in sorted((GAME / d).rglob("*.gd"))]
	if len(files) < 50: return print("only %d scripts found" % len(files)) or 1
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
