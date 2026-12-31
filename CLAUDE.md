# Rekindle

A deck building tower defense game for phones, in Godot. [README.md](README.md) has the layout of the code, how to test, and the rules of the house.

**Before you change anything, find what is already settled about it:** `python3 tools/find.py <words>` searches the design rules, the wording rules, past decisions, ideas for later and the checks. The table in [docs/README.md](docs/README.md) says what to read and which checks to run for each kind of change.

**Before you design, add or change a card, boss, enemy, hero, Omen, relic, pack or realm, or an animation for one, read [docs/DESIGN.md](docs/DESIGN.md)** and follow it without being asked. It lists what makes a card fun, everything a new piece has to come with, and which test holds each rule.

- Show how a proposal does on those rules, and say where it breaks one on purpose.
- Any text a player reads follows [docs/WORDS.md](docs/WORDS.md): real numbers, the old value beside the new one, and every sentence names what it is about.
- Run `python3 tools/lint/lint.py`, `python3 tools/lint/wording.py` and `game/tests/run.sh design.gd words.gd` first: they take under a minute and find most of what gets forgotten.
- The lists of exceptions in `game/tests/design.gd` and `tools/lint/known.json` only get shorter. Never add a new card or boss to them to get a green test.
- What gets settled is written down in the same pull request: a rule in docs/DESIGN.md or docs/WORDS.md, with a check if a machine can hold it; the reason and what was turned down in docs/DECISIONS.md; an idea for later in docs/IDEAS.md. Nothing private: the repository is public.
