# Rekindle

**Deck Building Tower Defense.** A grim castle-defense card game for phones, built from scratch in [Godot](https://godotengine.org) 4.7. The rules, cards and balance come from the web game Heirfall; the graphics, screens and phone features are new.

**Status:** an early playable of four realms. One castle after another: drag cards onto the map, call waves, choose spoils, fight the bosses, fall, rekindle. It saves as you go. Between waves or after a fall you visit the castle: build your deck, open packs with Sparks earned in play, rank up cards, learn skills, run research, finish daily and weekly missions, claim deeds. Saves are copied to the player's own iCloud.

[Support](docs/support.md), [privacy policy](docs/privacy.md)

## What is here

| Folder | What it holds |
| --- | --- |
| `game/` | The Godot project. Open `game/project.godot`. |
| `game/rules/` | The rules: sieges, cards, packs, research, deeds, missions, spoils. No drawing, no phone features. |
| `game/data/` | Cards, enemies, castles, research and story text as JSON. |
| `game/play/` | The game you play. `play.gd` runs it; `field.gd` draws the map, `hand.gd` the cards, `card_moves.gd` cards flying to the deck and the discard pile, `hud.gd` everything around them, `road.gd` where the roads run on each map, `hero_card.gd` the hero cards, `foil.gd` the shine on rarer cards, `sheet.gd` the panels, `guide.gd` the tutorial, `store.gd` the one purchase and the question for a review, `cloud.gd` the copy of the save in iCloud, `tester.gd` the tester menu (test builds only). |
| `game/menus/` | The castle screen. `castle.gd` is the frame, each `*_page.gd` is one tab, `deck_hand.gd` and `deck_tile.gd` are the cards beside and on the deck page's table, `hero_page.gd` is a hero on the whole screen, `opening/` is the opening of card packs (the wrapper, the turning card, the light), `unlock_page.gd` offers the full game, `parts.gd` holds the pieces they share. |
| `game/ios/` | The parts that are not GDScript. `plugins/cloud` puts the save in the player's iCloud and gets it back. `plugins/age` asks Apple for the player's age range where the law makes every app ask, and drops the answer: the game is the same for everyone. `plugins/store` sells the full game and brings up Apple's question for a review. `build.sh` compiles them on a Mac before the export. |
| `game/art/` | The pictures. Not open source: see [the art license](LICENSE-ART.md). |
| `game/sound/` | Sound effects and music, all made by `tools/make_sound.py`: no recordings, no samples. |
| `tools/` | `apple.py` talks to App Store Connect for `.github/workflows/testflight.yml`, which signs a build and sends it to TestFlight. `pack_art.py` makes `game/art` from the source pictures, which are not in this repo, and the icons from the web game. |
| `game/battle/` | The battle test: 8 turrets, up to 120 enemies, and a speed and memory counter. |
| `game/tests/` | Checks the rules against `parity/golden/`. |
| `parity/golden/` | What the web game did in 120 sieges, 50 dynasty sieges and one play of every card. |

## Playing it

1. Open `game/project.godot` in Godot 4.7.2. The first time, it compresses the pictures, which takes a few minutes.
2. Press play. The mouse works as a finger.

To replace a picture, change its entry in its realm's `game/art/realm1/manifest.json` (or `realm2`, `realm3`): file, columns and rows, frames, the point where it touches the ground, and its size. No code changes.

## The tester menu

A build for testers has a small "Test" button at the top left: any wave, level, realm, card and purse at a tap, on a test castle with files of its own. The player's castle and its iCloud copy stay as they are. In the editor the button is there too.

`testflight.yml` puts the menu in with the feature `tester` when it runs with `what: send`, and marks that build as "internal testing only", so Apple refuses it for the App Store. `what: store` makes the build for the App Store, without the menu.

## Checking the rules

```
cd game
godot --headless --import
godot --headless -s tests/parity.gd                # everything, several minutes
godot --headless -s tests/parity.gd -- cards       # every card once, under a minute
godot --headless -s tests/parity.gd -- screens     # the numbers and previews the screens show, about a minute
godot --headless -s tests/parity.gd -- sieges 0 5  # the first five sieges
```

`godot --headless -s tests/taps.gd` taps through the menus and checks what each tap changed. `tests/decks.gd` does the same for the deck page: several decks, dragging, swapping, filling and codes. `tests/packs.gd` opens packs and checks that it stays short, sorted, easy to skip and free of fast flashes. `tests/battle.gd` checks how a battle feels: speeds, aim, splash, spoils and swiping. `tests/evolve.gd` builds and checks both evolutions of every card (`rules/evo.gd`). `tests/frost.gd` checks the frost realm: ice and how it breaks, Cold Snap, Delve, Stockpile, its enemies and Halla. `tests/burn.gd` checks how Burn builds, catches and answers a Stoke. `tests/store.gd` plays the App Store: what is free, buying, restoring, a refund, and when a review is asked for. `tests/missions.gd` checks how daily and weekly missions come, count and pay. `tests/words.gd` reads every text of the rules and buttons: none may say "it", so each names the thing meant. `tests/pace.gd` plays the tutorial as a beginner and measures that it stays under five minutes. `tests/tester.gd` presses every button of the tester menu and checks that the real castle stays as it was. `tests/saves.gd` loads damaged, cut and old saves and plays on. `tests/screens.gd` photographs every screen; all three say at the top how to run them without touching your save.

`godot --headless -s tests/play.gd` plays every realm past its last boss and saves and loads on the way, in about a minute. `tests/soak.gd` taps and drags at random through many castles, looking for errors, freezes and growing memory. All of them run on GitHub for every pull request, and `.github/workflows/ios.yml` builds the iPhone app and starts it in the simulator.

Each siege replays the same inputs as the web game and compares the state at every wave, including the position of the random number generator, so one extra or missing dice roll anywhere fails the check. A rule change on purpose will fail it too: that is the point where these recordings stop being the reference and need replacing.

## Rules of the house

- **No gambling and no predatory purchases.** Only cosmetics, one fixed price for the full game, or conveniences for keen players.
- **One purchase, the full game.** Free for good: the first two realms with their packs, one hero from no realm, and four Omens (`FREE_…` in `game/rules/dynasty.gd`). It adds more to play and never strength or speed. The offer opens by itself once, after the last free realm, and otherwise only from something with a lock on it. Never during a battle. Where there is no App Store, and in every test, the whole game is open.
- **Simple screens.** A button is a label with nothing under it. What waits behind it is a red dot, or a small pill when the word matters. Explanations open on a tap. Nothing takes a whole row unless it fills it.
- `game/rules/` never draws, plays sound or reads the clock on its own.
- Numbers are decimals everywhere in the rules, and tables are plain dictionaries, so a siege saves as JSON as it stands.
- `game/rules/j.gd` holds the small helpers that keep the web game's behaviour where GDScript's differs: stable sorting, rounding, missing values.

## Before a release

- **Age rating.** The answers in App Store Connect must match the game. New content with more than a passing mention of alcohol, with betting, or with blood changes them.
- **Big changes.** Some states ask for a parent's yes again when an app starts to collect data, gets another age rating, or adds its first purchase or ad. So settle those before the first release, and look up `SignificantAppUpdateTopic` before changing one later.
- **Selling packs, or the Sparks that buy them, is ruled out.** That would make the packs loot boxes: 18+ in Brazil, 16+ in Australia.
- **The purchase.** App Store Connect needs a non-consumable purchase with the ID in `game/ios/plugins/store/store.swift`, with Family Sharing, sent in together with the build. The store text and any picture of a paid realm, card or hero must say that they need the purchase. Prices stay out of the name, subtitle and pictures.
- **The early bird price.** The unlock page says the price is an early one and never names the later one ($4.99). That is only honest if the price really goes up. When it does, raise it in App Store Connect and send an update with `EARLY` in `game/play/store.gd` off. In US dollars the line goes away by itself. Never call the App Store version a beta: Apple refuses those.
- **Privacy.** Any new plugin, analytics or online feature needs a new privacy policy, new answers in App Store Connect and a look at `PrivacyInfo.xcprivacy`, which the iPhone build prints.

## License

The code is open source under the [MIT license](LICENSE). The art, music, story and name are [not](LICENSE-ART.md): all rights reserved. The fonts, Grenze Gotisch and Grenze (changed by `tools/make_font.py` and named Rekindle Text), are under the SIL Open Font License; their texts sit beside them in `game/ui/fonts/`.
