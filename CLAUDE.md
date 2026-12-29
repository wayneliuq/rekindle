# Rekindle

A deck building tower defense game for phones, in Godot. [README.md](README.md) has the layout of the code, how to test, and the rules of the house.

**Before you design, add or change a card, boss, enemy, hero, Omen, relic, pack or realm, or an animation for one, read [docs/DESIGN.md](docs/DESIGN.md)** and follow it without being asked. It lists what makes a card fun, everything a new piece has to come with, and which test holds each rule.

- Show how a proposal does on those rules, and say where it breaks one on purpose.
- Run `python3 tools/lint/lint.py` and `game/tests/run.sh design.gd words.gd` first: they take under a minute and find most of what gets forgotten.
- The lists of exceptions in `game/tests/design.gd` and `tools/lint/known.json` only get shorter. Never add a new card or boss to them to get a green test.
- A new decision about the design goes into docs/DESIGN.md in the same pull request, with a check if a machine can hold it.
