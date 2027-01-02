# Rekindle

**Deck Building Tower Defense.** A grim castle-defense card game for phones, made with [Godot](https://godotengine.org) 4.7. Place pads, drag cards onto the map, call the siege, choose spoils, fight the bosses, fall, rekindle. At any time or after a fall you visit the castle: build your deck, open packs with Sparks earned in play, rank up cards, learn skills, run research, finish missions, claim deeds. Four realms, and saves that copy themselves to the player's own iCloud.

[Support](docs/support.md), [privacy policy](docs/privacy.md)

## Playing it

1. Open `game/project.godot` in Godot 4.7.2. The first time, it compresses the pictures, which takes a while.
2. Press play. The mouse works as a finger.

In the editor and in builds for testers there is a small "Test" button at the top left: any time, boss, level, realm, card and purse at a tap, on a test castle with files of its own. The player's castle and its iCloud copy stay as they are.

## How the game is designed

[docs/README.md](docs/README.md) says where everything is written down and what to read before which change: the design rules, how texts read, why things are as they are, and ideas for later. `python3 tools/find.py stun boss` searches all of it together with the checks.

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
| `tools/` | `lint/` holds the house rules, `find.py` searches everything written down, `gallery/` photographs every screen, `apple.py` talks to App Store Connect, `make_*.py` and `pack_art.py` make sounds, fonts, icons and pictures. Each says at the top how to run it. |

A siege is one plain dictionary, `s`, that saves as JSON as it stands. `Siege.step` moves it on by one tick and notes in it what happened; the map reads those notes and shows them, and never changes the siege. The castle is another dictionary, `d`, with what lasts from siege to siege. `game/rules/j.gd` holds small helpers for both: stable sorting, rounding, missing values.

### The modules of the rules

A siege, in layers. Each file uses only those above it, and the few calls that go the other way are named in `tools/lint/lint.py`.

| File | What it holds |
| --- | --- |
| `j.gd` | Small helpers: missing values, stable sorting, rounding, the clock |
| `rng.gd` | Dice that a saved siege can throw again |
| `numbers.gd` | The numbers that set the balance |
| `cards.gd` | What each card does, at each rank |
| `ranktext.gd` | What a card says at a higher rank |
| `ledger.gd` | Counts of what happened, for deeds and missions |
| `map.gd` | Each realm's roads, and the places pads can take |
| `fx.gd` | What a card is and does in this siege |
| `lane.gd` | The road: who walks where, and what is near what |
| `reach.gd` | How far things reach, and what equips add up to |
| `piles.gd` | Hand, deck and discard pile |
| `hurt.gd` | Damage, statuses, death, and the lives of the castle |
| `mana.gd` | Mana and Affinity |
| `board.gd` | Puts things on pads, changes them and takes them away |
| `turrets.gd` | How strong a turret is, and its shots |
| `traps.gd` | Traps and Monuments at work |
| `enemies.gd` | What enemies and bosses do in a step |
| `aim.gd` | What a spell is aimed at |
| `gifts.gd` | One-time cards: how a spoil offers one, what they do, and when autoplay plays them |
| `fusion.gd` | Two cards become one: what each counts, and which card their total makes |
| `spells.gd` | Casting, and every word a spell can have |
| `lasting.gd` | Spells that wait, rain or repeat |
| `card_play.gd` | Playing and discarding a card |
| `flow.gd` | The clocks: crystals, cards, the hidden Danger (how strong enemies are), the time survived, and when the siege begins |
| `pads.gd` | The deck of pad cards, what a pad costs, and shuffling the hand |
| `waves.gd` | Who comes next, and when: bands, elites and bosses |
| `head_start.gd` | What a start some minutes in gives |
| `bot.gd` | Autoplay |
| `siege.gd` | A siege's state, its start, and one step of time |
| `siege_save.gd` | A siege as text, and back |
| `moved.gd` | Cards that left the game, and the ones that take over in old saves |
| `show.gd` | Numbers that only the screens ask for |

What one realm, hero or feature adds. The files above call these at fixed points.

| File | What it holds |
| --- | --- |
| `evo.gd` | The two forms a building can take at level 5, and the choice it has at 5 and 15 |
| `deal_list.gd` | The two bargains of each building at level 15, as data |
| `deals.gd` | What the bargains make of numbers: damage, speed, costs, ranges |
| `deal_acts.gd` | What the bargains do by the clock, and when a life is lost, a spell is cast or something falls |
| `walkers.gd` | Bargains that leave their pad and walk |
| `fire.gd` | Burn that grows and catches |
| `frost.gd` | Chill, ice, and Affinity that is spent or kept |
| `shields.gd` | The Shield of a turret: what gives it, what it takes, and what breaks with it |
| `bosses.gd` | What the powers of all bosses have in common: turns, wind-ups, whom they may take |
| `vaelbrine.gd` | The five bosses of Vaelbrine |
| `vulkrave.gd` | The five bosses of Vulkrave |
| `thornmarch.gd` | The five bosses of Thornmarch |
| `pit.gd` | The five bosses of Coldharrow |
| `turret_status.gd` | Everything that can be wrong with a turret, with its sign and words |
| `trophies.gd` | The Relics that only bosses leave |
| `coldharrow.gd` | Coldharrow's enemies, and Halla |
| `heroes.gd` | What all heroes share: walking, ranks, cards |
| `hero_fights.gd` | How the first six heroes fight |
| `landless.gd` | How the heroes from no realm fight |
| `omens.gd` | All that an Omen does during a siege |
| `spoils.gd` | Picks and Relics during a siege |
| `epic.gd` | What every epic card promises, and the blow each one lands with |
| `coming.gd` | What is going to happen by itself, and when: for the row over the castle wall |
| `imbue.gd` | Relics fused and cards imbued for the minutes skipped |
| `echo.gd` | The free copy of whatever would happen twice |
| `runes.gd` | Runes: which card takes which, and what each makes of costs, strength and element |
| `rune_acts.gd` | What a rune does when its card is drawn, played or discarded |

The castle between sieges.

| File | What it holds |
| --- | --- |
| `dynasty.gd` | What lasts from siege to siege, and its save |
| `meta.gd` | What the player owns, and every purchase |
| `runebook.gd` | The runes a player has: buying, combining, trading, and putting them on a copy of a card |
| `effects.gd` | What skills, research, perks and Relics change in a siege |
| `decks.gd` | The player's decks |
| `combos.gd` | Which cards go together, and filling a deck |
| `deeds.gd` | Goals of the Chronicle, and enemies met |
| `missions.gd` | Daily and weekly missions |
| `prizes.gd` | What Omens leave behind |
| `unlocks.gd` | What opens, and what opens next |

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

A card whose picture has two layers, so that its subject comes out of the frame when the phone tilts, has them in `deep/` in its realm's folder and a line in
`CARDS` in `game/play/depth.gd`. Its flat picture in `cards/` stays, for small cards.

The pictures of the one-time cards are flasks that `tools/flasks.py` draws: color, shape and bubbles are one line per card in `FLASKS`.

The stones of the runes are drawn by `tools/make_runes.py` into `game/art/runes/`: it shapes a height map and lights it, one line per rune.

The band in which an epic card is summoned has a black shape before a moving sky. `tools/make_summons.py` draws the shapes into
`game/art/summon/`. To show a painting in place of the sky, save a square picture there as `<card>-sky.webp`: no code changes.

The band that warns of a boss has a face that shines in the dark: `tools/make_bosses.py` draws them into the same folder as
`boss-<name>.webp`. What a boss can do, in a few words, is `signs` in `game/data/foes.json`;
the band stays for as long as those words need to be read.

## Testing

```
godot --headless --path game --import   # once, and after new files
game/tests/run.sh                       # everything, two at a time
game/tests/run.sh burn.gd taps.gd       # only these
python3 tools/lint/lint.py              # the house rules, in a second
python3 tools/lint/wording.py           # how the texts read, and the pages in docs/
```

There are three layers:

1. **The house rules**, a text search in `tools/lint/`, and GDScript's own warnings, which are errors (`game/project.godot`).
2. **The rules of the game**, tests that need no pictures: every card, hero and Omen, and whole castles played by autoplay.
3. **The app**, tests that touch the real screens with a finger: every page, a battle, the store, iCloud, careless players and broken saves.

`run.sh` uses the program in `GODOT`, or `~/godot/godot`. Each test says at its top what it checks and works in a save folder of its own, so your castle is safe. GitHub runs all three for every pull request. A change to the phone's parts also builds the iPhone app and plays it in the simulator, and so does every night.

A new test starts with `extends "res://tests/kit.gd"`, or `kit_app.gd` when it needs the screen, puts its checks in `go()` and calls `ok("what should be so", whether it is)`. Then its name goes into `run.sh` and `.github/workflows/checks.yml`.

`tools/lint/known.json` counts what broke a house rule before the rule was there. The numbers only go down: fix a new hit, and after fixing an old one run `lint.py --shrink`.

## Making a build

On a Mac with Xcode and Godot's iOS export template:

```
game/ios/build.sh                       # the plugins
mkdir -p build
godot --headless --path game --export-release iOS "$PWD/build/Rekindle.xcodeproj"
```

Open the project in Xcode, choose your team and run it on a phone. Without a Mac, start the workflow iPhone: it builds the app unsigned.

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

`tools/lint/lint.py`, `tools/lint/wording.py`, `game/tests/words.gd` and the warnings in `game/project.godot` hold what a machine can check. The rest:

- **No gambling and no predatory purchases.** Only cosmetics, one fixed price for the full game, or conveniences for keen players.
- **One purchase, the full game.** Free for good: the first two realms with their packs, one hero from no realm, and four Omens (`FREE_…` in `game/rules/dynasty.gd`). It adds more to play and never strength or speed. The offer opens by itself once, after the last free realm, and otherwise only from something with a lock on it. Never during a battle. Where there is no App Store, and in every test, the whole game is open.
- **Cool phones.** Every picture drawn costs battery, so a screen on which nothing moves draws none (`game/play/frames.gd`). What only glows or drifts asks for 30 a second at most and stops behind a page. Don't call `queue_redraw()`, set a `z_index` or set a shader's value in every `_process` without looking whether it changed, and keep `TIME` out of shaders that stay on the screen. `game/tests/frames.gd` checks the screens that stand still.
- **Simple screens.** What waits behind a button is a red dot, or a small pill when the word matters. Explanations open on a tap. Nothing takes a whole row unless it fills it.

## License

The code is open source under the [MIT license](LICENSE). The art, music, story and name are [not](LICENSE-ART.md): all rights reserved. The fonts, Grenze Gotisch and Grenze (changed by `tools/make_font.py` and named Rekindle Text), are under the SIL Open Font License; their texts sit beside them in `game/ui/fonts/`.
