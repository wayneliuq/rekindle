#!/usr/bin/env python3
"""Finds what is written down about something: the pages in docs/, the README, the house rules and the tests.

  find.py stun boss        what has all the words, wherever they stand in the entry or its heading
  find.py --any foil shine what has one of them
  find.py --texts stun     also the texts in the game
Old names find the new ones, from the table in docs/WORDS.md: "tower" also finds "turret".
"""
import re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "lint"))
PAGES = ["docs/README.md", "docs/DESIGN.md", "docs/WORDS.md", "docs/DECISIONS.md", "docs/IDEAS.md", "README.md", "CLAUDE.md"]


def same():
	"""each old name with the names it has now"""
	out = {}
	for new, old in re.findall(r"(?m)^\| ([^|]+) \| ([^|]+) \|$", (ROOT / "docs" / "WORDS.md").read_text()):
		if new.startswith("---") or new == "Say": continue
		cut = lambda cell: [w.strip().lower() for w in re.split(r"[,;]", re.sub(r"\([^)]*\)|✔.*", "", cell)) if w.strip()]
		for w in cut(old): out.setdefault(stem(w), []).extend(cut(new))
	return out


def stem(word):
	word = word.lower()
	return re.sub(r"(?<=\w{3})(?:ies|es|s|ed|ing|y|e)$", "", word) if len(word) > 4 else re.sub(r"(?<=\w{3})s$", "", word)


def lines():
	"""(place, heading, text) of everything that can be found"""
	for page in PAGES:
		heading = ""
		for n, line in enumerate((ROOT / page).read_text().split("\n"), 1):
			if line.startswith("#"): heading = line.strip("# ")
			if line.strip() and not line.startswith("| ---"): yield "%s:%d" % (page, n), heading, line.strip()
	import lint, wording
	for name, r in {**lint.RULES, **wording.RULES}.items(): yield "tools/lint", "house rule", "%s: %s" % (name, r["why"])
	for path in sorted((ROOT / "game" / "tests").glob("*.gd")):
		said = []
		for n, line in enumerate(path.read_text().split("\n"), 1):
			if line.startswith("#"): said.append(line.strip("# "))
			elif m := re.match(r"func (\w+)", line): yield "game/tests/%s:%d" % (path.name, n), "test", "%s: %s" % (m[1], " ".join(said)); said = []
			elif not line.startswith("extends"): said = []


def main():
	sys.path.insert(0, str(ROOT / "tools" / "lint"))
	words = [w for w in sys.argv[1:] if not w.startswith("--")]
	if not words: return print(__doc__) or 1
	known, all_lines = same(), list(lines())
	if "--texts" in sys.argv:
		import wording
		all_lines += [("game/" + where, "text", text) for where, text in wording.texts()[0]]
	seeks = []
	for w in words:
		also = known.get(stem(w), [])
		if also: print("%s is now: %s" % (w, ", ".join(also)))
		seeks.append(re.compile("|".join(r"(?<!\w)%s" % re.escape(stem(x)) for x in [w] + also), re.I))
	enough = any if "--any" in sys.argv else all
	hits = [l for l in all_lines if enough(s.search(l[1] + " " + l[2]) for s in seeks)]
	if not hits and len(words) > 1:
		print("nothing has all the words; these have one:")
		hits = [l for l in all_lines if any(s.search(l[2]) for s in seeks)]
	for where, heading, text in hits: print("%s [%s]\n    %s" % (where, heading, text))
	print("%d found" % len(hits))
	return 0 if hits else 1


if __name__ == "__main__": sys.exit(main())
