#!/usr/bin/env python3
"""The rules of docs/WORDS.md that a text search can hold, over every text a player reads. game/tests/words.gd holds those that need the game.

  wording.py         checks the texts, the names of heroes and the pages in docs/. There is no list of exceptions: fix the text
  wording.py --test  checks the rules themselves: each must find its bad texts and leave its good ones alone
  wording.py --list  prints every text with its place, to read them through or to search them
"""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME, DOCS = ROOT / "game", ROOT / "docs"
STORY = {"lore", "flavour", "lines", "blurb"}  # free, as in docs/WORDS.md
# Words of the machinery, the tester's own menu, and the names of cards that are gone.
CODE = {"Foes"}  # a group of deeds, in the names of files too; the player sees "Enemies", see GROUP in menus/book_page.gd
NOT_TEXT = {"effect_words.json", "maps.json", "tester.gd", "moved.gd"}
# Where effects stand: cards, evolutions, bargains, Omens, Relics, skills, mutations, realms' bonuses. The rest speaks to the player and may say "30 seconds".
EFFECTS = ("cards.json", "collections.json", "trees.json", "spoils.json", "bloodlines.json", "heroes.json", "keywords.json",
	"rules/omens.gd", "rules/evo.gd", "rules/deal_list.gd", "rules/level_forms.gd")
STATUSES = ("planned", "outlined", "idea", "not judged")

RULES = {}


def rule(name, why, pattern, bad, good, effects=False):
	"""pattern finds what is wrong. bad: texts it must find; good: texts it must leave alone. effects: only where effects stand"""
	RULES[name] = {"why": why, "seek": re.compile(pattern), "bad": bad, "good": good, "effects": effects}


rule("how much", "give the number, never a word for it",
	r"(?i)\b(?:much|far|a (?:bit|lot|little)|slightly|greatly|significantly|somewhat) (?:more|less|faster|slower|stronger|weaker|harder|longer)\b|(?<!% )\bmore often\b|\b(?:a few seconds|for a (?:while|moment)|twice as many(?! \w))\b",
	["You have room for twice as many.", "Enemies are much stronger.", "◆ comes more often.", "Stuns for a moment."],
	["Bursts 30% more often.", "Max ◆ increased to 20.", "+50% damage", "Draw 2 more cards.", "Twice as many enemies come.", "A few giants with increased health and damage."], effects=True)
rule("how much bigger", "a size that changes needs its number: \"+29% range\", \"70% bigger Splash\"",
	r"(?i)(?<!% )(?<!% as )\b(?:bigger|wider|larger)\b",
	["Bigger range.", "A wider Splash."], ["70% bigger Splash.", "+29% range."], effects=True)
rule("minimum", "no sums for the player: say what the least comes to, \"minimum 500 damage\"",
	r"(?i)\bcount(?:s|ing|ed)? (?:as |for )?at least\b", ["+10 damage for each Affinity, counting at least 10.", "Counts as at least 3 Affinity."], ["+10 damage for each Affinity, minimum 100."])
rule("times", "\"4s\", \"12m\", \"12h\" in effects",
	r"\b\d+ (?:seconds?|minutes?|secs?|mins?)\b", ["Freezes for 6 seconds.", "Every 15 seconds: draw 1."], ["Every 15s: draw 1.", "Freezes for 6s."], effects=True)
rule("rates", "\"20 damage/second\"; \"9 Sparks/minute\"; a clock that strikes is \"every 1s\"",
	r"(?i)\b(?:per|each|every) (?:second|sec|minute)\b|\bSparks an? (?:minute|hour)\b|\d%? (?:\w+ )?a second\b|(?<!× \d)(?<!× \d\.\d)(?<!× \d\.\d\d)/s\b|(?<!for )(?<!\w)damage a second\b",
	["Heals 3% each second.", "20 damage a second", "9 Sparks a minute", "Deals 5 damage per second.", "Bursts every second for 10s."],
	["Heals 3% health/second.", "14 dmg × 1/s = 14 DPS", "Bursts every 1s for 10s.", "for a second", "20 damage/second"])
rule("times sign", "the times sign, not the letter: \"1.5×\"", r"(?<![\w#])\d+(?:\.\d+)?x\b", ["Deals 1.5x damage.", "Stoke 3x."], ["Deals 1.5× damage.", "3 extra"])
rule("nothing changed", "say what happens and stop; no line that tells the player nothing changed",
	r"(?i)\b(?:(?:stays?|remains?) (?:the same|unchanged)|nothing (?:else )?changes|as (?:before|usual|always)\b|no longer than before|lasts until the \w+ falls)",
	["The damage stays the same.", "Works as before.", "Lasts until the turret falls."], ["This Trap stays until destroyed.", "As the lantern swings"])
rule("hidden numbers", "how strong the enemies are is felt, never shown", r"\b(?:Danger|Threat|threat level)\b(?! ahead)", ["Danger 80", "Threat +10%"], ["In danger", "Your castle is in danger."])
rule("old names", "the one name for each thing is in docs/WORDS.md",
	r"(?i)\b(?:towers?|build sites?|mobs?|foes?|foe-sense|salvag(?:e|es|ed|ing)|heirs?|heirlooms?|embers?|bloodlines?|dynasty|dynasties|respec|forts?|rewind|merg(?:e|es|ed|ing))\b",
	["Every tower in range", "Salvage a card", "Your next heir", "Merge two turrets", "+5 Embers", "Foe-sense 3"],
	["Every turret in range", "Discard a card", "The next castle", "The fortress", "Remember", "Emerge"])
rule("range", "\"in range\", or a number of the closest", r"(?i)\bwithin (?:its |their |the )?range\b|\bin the (?:zone|area|circle)\b|\bclose by\b|\bsurrounding\b|\bnearest\b",
	["Enemies within range burn.", "Every enemy in the zone.", "Every enemy in the circle.", "The nearest turret."], ["Enemies in range burn.", "The closest turret.", "in the middle"])
rule("waves", "there are none: count crystals or seconds", r"(?i)\b(?:in|for|every|each|last|next|this|per|once a|\d+) waves?\b(?! of\b)",
	["In 2 waves: becomes a tree.", "Once a wave.", "Every wave, draw 1."], ["Every 40s, draw 1.", "A wave of fire", "Each shot is a wave that hits all.", "Heat Wave"])

rule("plain words", "the plain one: a card is added to a deck, Cancel puts a card back",
	r"(?i)\bjoins? (?:your|the) (?:deck|hand|discard pile)\b|\bput the card back\b|\bcome back (?:into|to) your deck\b",
	["A copy joins your deck.", "Put the card back"], ["A copy is added to your deck.", "Cancel", "Your hero comes back"])


def strings(line):
	"""the texts between quotes in one line of a script, with what stands before each; a comment ends the line"""
	at, i = -1, 0
	while i < len(line):
		if at < 0:
			if line[i] == "#": return
			if line[i] == "\"": at = i
		elif line[i] == "\\": i += 1
		elif line[i] == "\"":
			yield line[:at], line[at + 1:i]
			at = -1
		i += 1


def walk(x, where, key=""):
	if isinstance(x, str): yield where, key, x
	elif isinstance(x, list):
		for i, y in enumerate(x): yield from walk(y, "%s %d" % (where, i), key)
	elif isinstance(x, dict):
		name = " (%s)" % x["name"] if isinstance(x.get("name"), str) else ""
		for k, y in x.items():
			if k not in STORY: yield from walk(y, "%s%s %s" % (where, name, k), k)


def texts():
	"""(place, text) for each text a player reads, and the names that may use old words"""
	out, names = [], set()
	for path in sorted((GAME / "data").glob("*.json")):
		if path.name in NOT_TEXT: continue
		for where, key, text in walk(json.loads(path.read_text()), path.name):
			if key == "name": names.add(text)
			elif " " in text: out.append((where, text))
	for folder in ("rules", "play", "menus"):
		for path in sorted((GAME / folder).rglob("*.gd")):
			if path.name in NOT_TEXT: continue
			for n, line in enumerate(path.read_text().split("\n"), 1):
				for before, text in strings(line):
					if re.search(r"\"(?:name|title)\": *$", before): names.add(text)
					elif " " in text or re.fullmatch(r"[A-Z][a-z]+", text) and text not in CODE: out.append(("%s:%d" % (path.relative_to(GAME), n), text))
	return out, names


def wrong(name, text, where="cards.json"):
	r = RULES[name]
	if r["effects"] and not where.startswith(EFFECTS): return None
	return r["seek"].search(text)


def entries(page, form):
	"""what is wrong with the entries of a page: their form, and names used twice"""
	out, seen = [], set()
	for n, line in enumerate(page.split("\n"), 1):
		if not line.startswith("- **") or not re.search(r"\*\* \(", line):
			if line.startswith("- **") and form is DECISION or line.startswith("  "): out.append("%d: an entry is one line, \"- **name** (...): text\"" % n)
			continue
		if not form.match(line): out.append("%d: %s" % (n, line[:70]))
		name = line.split("**")[1].lower()
		if name in seen: out.append("%d: %s is there twice" % (n, name))
		seen.add(name)
	return out


DECISION = re.compile(r"- \*\*[^*]+\*\* \(20\d\d-\d\d-\d\d(?:; [^()]+)?\)(?:: \S.*|\.)$")
IDEA = re.compile(r"- \*\*[^*]+\*\* \((?:%s)(?:; [^()]+)?\)(?:: \S.*|\.)$" % "|".join(STATUSES))
PRIVATE = re.compile(r"claude\.ai|[\w.]+@[\w.]+\.\w+|\bWayne\b|[$€]\d|/mnt/")


def pages():
	"""what is wrong with the pages in docs/"""
	out = []
	for path in sorted(DOCS.glob("*.md")):
		page = path.read_text()
		out += ["docs/%s:%d says %s, and the repository is public" % (path.name, n, m[0]) for n, line in enumerate(page.split("\n"), 1) if (m := PRIVATE.search(line))]
		if "(%s)" % path.name not in (DOCS / "README.md").read_text() and path.name != "README.md": out.append("docs/README.md doesn't name %s" % path.name)
	out += ["docs/DECISIONS.md:" + e for e in entries((DOCS / "DECISIONS.md").read_text(), DECISION)]
	out += ["docs/IDEAS.md:" + e for e in entries((DOCS / "IDEAS.md").read_text(), IDEA)]
	named = set(re.findall(r"`wording: ([^`]+)`", (DOCS / "WORDS.md").read_text())) - {"name"}
	out += ["docs/WORDS.md and tools/lint/wording.py differ: %s" % name for name in sorted(named ^ (set(RULES) | {"heroes", "ranks"}))]
	tests = {p.name for p in (GAME / "tests").glob("*.gd")}
	out += ["docs/README.md names %s, which isn't in game/tests" % f for f in re.findall(r"\w+\.gd", (DOCS / "README.md").read_text()) if f not in tests]
	return out


def kind(text): return re.sub(r"[+−×]?[{<]?\d[\d.,]*[}>]?([%×s]?)", r"#\1", text.lower()).strip(" .")


def ranks(cards):
	"""a rank that gives a new number to something the card already said has to give the old one: "+{14} damage instead of +{12}\""""
	out = []
	for c in cards:
		before = [c.get("text") or ""]
		for line in c.get("ranks") or []:
			old = {kind(p) for t in before for p in re.split(r"(?<=[.:,]) ", t) if re.search(r"\d", p)}
			for part in re.split(r"(?<=[.:]) ", line):
				if re.fullmatch(r"\+\d+% (?:damage|range)\.", part): continue  # over what the rank before gave, which no number on the card says
				new = kind(part)
				if re.search(r"\d", part) and "instead" not in part and any(new == o or min(len(new), len(o)) > 12 and (new in o or o in new) for o in old):
					out.append("%s: a rank doesn't give the old number: %s" % (c["name"], part))
			before.append(line)
	return out


def heroes(list_of):
	"""each has a title, and no two names start alike"""
	out, first = [], {}
	for h in list_of:
		if not h.get("tag"): out.append("%s has no title" % h["name"])
		if h["name"][0] in first: out.append("%s and %s start alike" % (first[h["name"][0]], h["name"]))
		first[h["name"][0]] = h["name"]
	return out


def test():
	broken = []
	for name, r in RULES.items():
		broken += ["%s: doesn't find %r" % (name, t) for t in r["bad"] if not wrong(name, t)]
		broken += ["%s: finds %r, which is fine" % (name, t) for t in r["good"] if wrong(name, t)]
	if len(heroes([{"name": "Pell", "tag": "x"}, {"name": "Paul", "tag": ""}])) != 2: broken.append("heroes() misses something")
	if len(ranks([{"name": "A", "text": "+{2} damage for each kill.", "ranks": ["+{3} damage for each kill.", "+{4} damage for each kill instead of +{3}."]}])) != 1: broken.append("ranks() misses something")
	if len(entries("- **A** (2026-01-01; b): c\n- **A** (2026-01-01): c\n- **B** (soon): c\n- **C**: d", DECISION)) != 3: broken.append("entries() misses something in decisions")
	if len(entries("- **A** (idea): c\n- **B** (maybe): c\n- **C** (planned; x).", IDEA)) != 1: broken.append("entries() misses something in ideas")
	print("\n".join(broken + ["wording: %d rules, %d broken" % (len(RULES) + 2, len(broken))]))
	return len(broken)


def main():
	if "--test" in sys.argv: return test()
	all_texts, names = texts()
	if "--list" in sys.argv: return print("\n".join("%s | %s" % t for t in all_texts))
	if len(all_texts) < 1500: return print("only %d texts found" % len(all_texts)) or 1
	named = re.compile("|".join(re.escape(n) for n in sorted((n for n in names if n), key=len, reverse=True)))
	found = 0
	for name, r in RULES.items():
		hits = []
		for where, text in all_texts:
			if wrong(name, plain := named.sub("☐", text), where): hits.append("  game/%s  %s  <- %s" % (where, plain[:140], wrong(name, plain, where)[0]))
		if hits: print("%s: %s. %d found" % (name, r["why"], len(hits)), *hits, sep="\n")
		found += len(hits)
	others = ["ranks: " + r for r in ranks(json.loads((GAME / "data" / "cards.json").read_text()))]
	others += ["heroes: " + h for h in heroes(json.loads((GAME / "data" / "heroes.json").read_text()))] + pages()
	print("\n".join(others + ["wording: %d texts, %d rules, %d WRONG" % (len(all_texts), len(RULES) + 2, found + len(others))]))
	return found + len(others)


if __name__ == "__main__": sys.exit(1 if main() else 0)
