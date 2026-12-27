# Rekindle

**Deck Building Tower Defense.** A grim castle-defense card game for phones, made with [Godot](https://godotengine.org) 4.7. Drag cards onto the map, call waves, choose spoils, fight the bosses, fall, rekindle. Between waves or after a fall you visit the castle: build your deck, open packs with Sparks earned in play, rank up cards, learn skills, run research, finish missions, claim deeds. Four realms, and saves that copy themselves to the player's own iCloud.

[Support](docs/support.md), [privacy policy](docs/privacy.md)

## Playing it

1. Open `game/project.godot` in Godot 4.7.2. The first time, it compresses the pictures, which takes a while.
2. Press play. The mouse works as a finger.

In the editor and in builds for testers there is a small "Test" button at the top left: any wave, level, realm, card and purse at a tap, on a test castle with files of its own. The player's castle and its iCloud copy stay as they are.

## How the code is laid out

| Folder | What it holds |
| --- | --- |
| `game/rules/` | The rules of a siege and of the castle. Never draws, plays sound or reads the clock on its own. |
| `game/data/` | Cards, enemies, castles, research and story text as JSON. |
| `game/play/` | A siege on the screen. `play.gd` runs it, `field.gd` draws the map, and `look.gd` and `sheet.gd` are the buttons and panels every page is made of. |
| `game/menus/` | The castle between sieges. `castle.gd` is the frame, each `*_page.gd` one page, `opening/` the opening of card packs. |
| `game/ios/` | The parts that are not GDScript: iCloud, the App Store and Apple's age range. `build.sh` compiles them on a Mac. |
| `game/art/`, `game/sound/`, `game/ui/` | Pictures, sounds, fonts and icons. |
| `game/tests/` | The tests. `kit.gd` and `kit_app.gd` are what they share. |
| `tools/` | `lint/` holds the house rules, `gallery/` photographs every screen, `apple.py` talks to App Store Connect, `make_*.py` and `pack_art.py` make sounds, fonts, icons and pictures. Each says at the top how to run it. |

A siege is one plain dictionary, `s`, that saves as JSON as it stands. `Siege.step` moves it on by one tick and notes in it what happened; the map reads those notes and shows them, and never changes the siege. The castle is another dictionary, `d`, with what lasts from siege to siege. `game/rules/j.gd` holds small helpers for both: stable sorting, rounding, missing values.

### The modules of the rules

<!-- RULES MODULES: one line for each file of game/rules in the order of ORDER in tools/lint/lint.py, filled in after siege.gd is split. -->

### Names that differ on the screen

Names in the code stay as they are, because saves hold them.

| In the code | On the screen |
| --- | --- |
| `embers` | Sparks |
| `heirlooms`, `s.sp.heirs` | Relics |
| `bloodlines` | Mutations |
| `fort` | Trap |
| `tallow` | Tallis |

### Changing a picture

Change its entry in its realm's `game/art/realm1/manifest.json` (or `realm2` to `realm4`): file, columns and rows, frames, the point where it touches the ground, and its size. No code changes.

## Testing

```
godot --headless --path game --import   # once, and after new files
game/tests/run.sh                       # everything, two at a time
game/tests/run.sh burn.gd taps.gd       # only these
python3 tools/lint/lint.py              # the house rules, in a second
```

`run.sh` uses the program in `GODOT`, or `~/godot/godot`. Each test says at its top what it checks and works in a save folder of its own, so your castle is safe. GitHub runs all of it for every pull request. A change to the phone's parts also builds the iPhone app and plays it in the simulator, and so does every night.

A new test starts with `extends "res://tests/kit.gd"`, or `kit_app.gd` when it needs the screen, puts its checks in `go()` and calls `ok("what should be so", whether it is)`. Then its name goes into `run.sh` and `.github/workflows/checks.yml`.

`tools/lint/known.json` counts what broke a house rule before the rule was there. The numbers only go down: fix a new hit, and after fixing an old one run `lint.py --shrink`.

## Releasing

The workflow TestFlight, started by hand, signs a build and sends it to Apple. It refuses a commit whose Checks aren't green.

- `send`: for testers, with the tester menu. Apple marks it "internal testing only" and refuses it for the App Store.
- `store`: for the App Store, without the menu.
- `purchase` makes the full game purchase, `status` asks Apple about the last builds, `feedback` fetches what testers wrote.

### Before a release

- **Age rating.** The answers in App Store Connect must match the game. New content with more than a passing mention of alcohol, with betting, or with blood changes them.
- **Big changes.** Some states ask for a parent's yes again when an app starts to collect data, gets another age rating, or adds its first purchase or ad. So settle those before the first release, and look up `SignificantAppUpdateTopic` before changing one later.
- **Selling packs, or the Sparks that buy them, is ruled out.** That would make the packs loot boxes: 18+ in Brazil, 16+ in Australia.
- **The purchase.** App Store Connect needs a non-consumable purchase with the ID in `game/ios/plugins/store/store.swift`, with Family Sharing, sent in together with the build. The store text and any picture of a paid realm, card or hero must say that they need the purchase. Prices stay out of the name, subtitle and pictures.
- **The early bird price.** The unlock page says the price is an early one and never names the later one ($4.99). That is only honest if the price really goes up. When it does, raise it in App Store Connect and send an update with `EARLY` in `game/play/store.gd` off. In US dollars the line goes away by itself. Never call the App Store version a beta: Apple refuses those.
- **Privacy.** Any new plugin, analytics or online feature needs a new privacy policy, new answers in App Store Connect and a look at `PrivacyInfo.xcprivacy`, which the iPhone build prints.

## Rules of the house

`tools/lint/lint.py`, `game/tests/words.gd` and the warnings in `game/project.godot` hold what a machine can check. The rest:

- **No gambling and no predatory purchases.** Only cosmetics, one fixed price for the full game, or conveniences for keen players.
- **One purchase, the full game.** Free for good: the first two realms with their packs, one hero from no realm, and four Omens (`FREE_…` in `game/rules/dynasty.gd`). It adds more to play and never strength or speed. The offer opens by itself once, after the last free realm, and otherwise only from something with a lock on it. Never during a battle. Where there is no App Store, and in every test, the whole game is open.
- **Simple screens.** What waits behind a button is a red dot, or a small pill when the word matters. Explanations open on a tap. Nothing takes a whole row unless it fills it.

## License

The code is open source under the [MIT license](LICENSE). The art, music, story and name are [not](LICENSE-ART.md): all rights reserved. The fonts, Grenze Gotisch and Grenze (changed by `tools/make_font.py` and named Rekindle Text), are under the SIL Open Font License; their texts sit beside them in `game/ui/fonts/`.
