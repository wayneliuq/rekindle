# Where everything is written down

Look here before you build something, and write down here what gets settled. Each thing has one place:

| Page | What it holds | Who wins |
| --- | --- | --- |
| [DESIGN.md](DESIGN.md) | The rules in force: what makes a card, boss, realm, screen or animation good, and what each has to come with | This page, on design |
| [WORDS.md](WORDS.md) | How every text in the game reads, the one name for each thing, and names that are gone | This page, on wording |
| [DECISIONS.md](DECISIONS.md) | Why a rule is as it is, what was tried and turned down, and what was measured | DESIGN.md, where the two differ |
| [IDEAS.md](IDEAS.md) | Everything planned or thought of for later, and where each idea stands | |
| [privacy.md](privacy.md), [support.md](support.md) | The pages the App Store links to | |
| [../README.md](../README.md) | How the code is laid out, tests, builds | |

**To find something**, search all of them, the checks and the README at once. Old names find the new ones, so "tower" also finds "turret":

```
python3 tools/find.py stun boss      # lines and checks with both words
python3 tools/find.py --any foil shine
```

## Before you change something

| You touch | Read in DESIGN.md | Search for | Run while you work |
| --- | --- | --- | --- |
| Any text a player reads | Words and screens, and all of WORDS.md | the thing it names | `tools/lint/wording.py`, `words.gd` |
| A card | Every card | its element and keywords | `design.gd words.gd cards.gd shown.gd` |
| An epic card | Every card, Epic cards | epic | `epics.gd feel.gd design.gd` |
| A form at level 5, a bargain at level 15 | The siege | evolution, bargain | `evolve.gd bargains.gd` |
| A keyword | Every card | keyword | `words.gd` |
| Stun, ice, Drag, pulls | Balance | control | `clocks.gd frost.gd` |
| Burn, Stoke, Heat | Balance | fire | `burn.gd` |
| Fuse cards | Every card | fusion | `fusion.gd` |
| A rune, or anything that comes twice | Echo, Runes | rune, echo | `runes.gd "runes.gd -- endless 0" rune_page.gd` |
| A boss | Bosses, Motion | boss | `bosses.gd status.gd feel.gd coming.gd` |
| A hero | A new realm, Motion | hero | `design.gd battle.gd` |
| An Omen, Relic or reward | Omens, relics and rewards | omen, relic, reward | `"omens.gd -- cases" missions.gd` |
| Pads, crystals, lives, the countdown | The siege, Balance | siege, pad, lives | `clocks.gd pace.gd` |
| Strength or health of anything | Balance | balance | `campaign.gd` |
| A screen, button or pop-up | Words and screens | screen, pop-up | `tools/lint/lint.py`, `questions.gd menus.gd taps.gd` |
| An animation | Motion | motion, battery | `feel.gd frames.gd battle.gd` |
| A picture | Every card, A new realm | art | `pictures.gd` |
| A whole realm | A new realm, then everything above | realm | `design.gd pictures.gd` |

## When something gets settled

1. **A rule** goes into DESIGN.md, or into WORDS.md if it is about wording. If a machine can hold it, write the check and mark the rule with ✔.
2. **The reason**, what was turned down and what was measured go into DECISIONS.md, as one line under its subject. A line that is no longer true is changed, not kept beside the new one.
3. **An idea for later** goes into IDEAS.md. Once it is built, its line leaves that page and its rules go to the others.

All of it goes into the pull request that makes the change. One entry is one line, so that a search shows the whole entry. `tools/lint/lint.py` checks the form of the entries and that every file and check named in these pages exists. The repository is public: no names of people, no private links and nothing about money or the store beyond what players see.
