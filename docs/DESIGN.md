# How Rekindle is designed

Read this before you add or change a card, boss, enemy, hero, Omen, pack or realm. It says what makes the game fun and everything a new piece has to come with. How texts read is in [WORDS.md](WORDS.md), why a rule is as it is in [DECISIONS.md](DECISIONS.md), what may come later in [IDEAS.md](IDEAS.md). `python3 tools/find.py <words>` searches all of them. How the code is laid out is in the [README](../README.md).

✔ marks what a test holds: `file: function` in `game/tests/`. The rest is for you to judge. When a decision changes, change this page in the same pull request. When a rule can be checked by a machine, write the check and mark it here.

## What the whole game follows

1. **Fun first, strength second.** Ask "would I like to play with this?" 25 fun cards are better than 100 that repeat each other.
2. **Nobody is punished for playing what they like. Better play earns a little more.** Encourage a new deck, never force one.
3. **Set-up earns pay-off.** What took more mana, time or cards does more, lasts longer and is harder to lose.
4. **There is always something to do**, and a moment to read what is happening.
5. **Tough is fine, unfair is not.** The player can see what is coming, and has more than one answer to it.
6. **One word, one sign, one colour for one thing**, everywhere.

## Every card

A common card must pass 1, 4, 5 and 8. An epic card must pass all ten.

| | Rule | Which means |
| --- | --- | --- |
| 1 | Never a dead card | Played alone at a bad moment, it still does something. ✔ `design.gd: alone` |
| 2 | Set-up earns pay-off | The more mana, time or cards it took, the bigger and longer the reward. |
| 3 | Hard to build, hard to lose | Effort buys protection, and part of the value comes at once. |
| 4 | One big idea | One or two strong effects, in a sentence a friend would repeat. |
| 5 | You see it work | It shows on the map within seconds, as movement or a number that climbs. A bonus under 10% is never felt. |
| 6 | It keeps growing | A number you own climbs all siege, without a limit where that is safe. |
| 7 | It asks for a deck | It makes other cards better, so finding it changes what you want next. |
| 8 | No tax on fun | No upkeep, no "once per siege", no long wait, unless that is the interesting part. |
| 9 | Room to break the game | Wild combinations are the goal. Block only loops that never end. |
| 10 | It can turn a bad moment | Some epic cards save you when enemies are at the gate. |

Then ask whether another card already does its job. Other numbers on the same rule are not a new card. ✔ `design.gd: twins` Neither is a card that only matters against one kind of enemy.

**A card that isn't fun goes out, or its rule moves into a better one.** The review of December 2026 took out 98 cards and gave 94 others a new rule. Nobody loses anything by it: copies, ranks, decks and saved sieges go to the card that takes over, listed in `game/rules/moved.gd`. ✔ `moved.gd`

What that review settled for every card:

- **Traps work the moment they are built**, and they and Monuments stay for the whole siege.
- **A bonus that builds up has no limit** where no endless loop comes of it, and the text says "with no limit".
- **It works in more than one deck.** Decks of only turrets, only Traps or only spells have to work, and so does a mix of cheap and dear cards. A neutral card leaves Affinity alone.
- **Once every 20 seconds, not once per siege**, for what would loop. "One use per siege" is for effects that last until its end.
- **A turret has a trick of its own**, not only its damage: a big shot now and then, a bonus from what stands or happens around it, a discount.

A new card comes with:

- **Its row** in `game/data/cards.json` and in `game/rules/cards.gd`, with ranks 2 and 3. ✔ `words.gd: ranks`
- **A text of plain words with their numbers.** At most 4 keywords on a card and 20 in the game. There are 20, so a new keyword replaces an old one. ✔ `words.gd: keywords`
- **Two evolved forms**, if it is a building. One rule each, not a bigger number.
- **Its picture**, on the card and on the map. ✔ `pictures.gd: pieces` A turret that aims turns to its target. ✔ `pictures.gd: turning`
- **An attack that is seen.** Damage, statuses and death wait until the shot lands. ✔ `battle.gd: landing`
- **A place in the row on the castle wall**, if it works by the clock or "when" something happens, unless the hand or the crystals show that already. ✔ `coming.gd: go` ✔ `coming_row.gd: taps`
- **Every rule that changes the card, in its own words.** No bonus works behind the player's back: What the cards played just before do stands on the few spells that care, like "If this is your third card in 10s: Draw 1". ✔ `shown.gd: lately`
- **True numbers on the card**, also when a Stoke or growth raises them. ✔ `shown.gd: go`

## Epic cards

Epic is a promise: you want to play it at any time, even when it isn't the best move. Epic cards come in two kinds. Up to 5 mana, it is good on its own and about three times as good in its deck. From 6 mana, it may need set-up, and is then the strongest thing on the map.

- **Three promises**, kept by `game/rules/epic.gd` and told once, on the word Epic: it does something each time you play it, a level-up too ✔ `epics.gd: lands` `always` `home` `copies`, it stands firm ✔ `epics.gd: firm` `forever`, and from 6 mana its theme makes it cheaper, down to 3 ✔ `design.gd: epics`. What it means for this card stands in a few words behind its type: "Epic Fire Turret: indestructible for 100s". Nobody thinks of tapping the word Epic. ✔ `battle.gd: words` ✔ `epics.gd: behind` The text of the card doesn't repeat them.
- **Each time it is played, for each type**: a Trap gives all your Traps a level, itself too. A Monument draws a card. An equip comes back to your hand at once and at its full cost, so that only mana limits it; its effect stays on the map until what wears it is gone. A spell has an Echo. A turret has its own "When played". The numbers on the card and the map count what a play gives, so a new epic Trap shows those of level 2. ✔ `epics.gd: always` `home` `copies`
- **Standing firm**: a turret can't be destroyed for 100 seconds, each play starts them again. A Trap or Monument works at once. ✔ `epics.gd: firm` `forever`
- **A moment of its own**: a sky, a black shape, 3 to 7 words and a scene on the map, in `LANDINGS` in `game/play/field_epics.gd`. `tools/make_summons.py` draws the shape. ✔ `feel.gd: landings`
- **Of use in any deck**: whoever draws the card can do something great with it, and a deck built around it can do more.
- **How the moment feels**: premium and different for every card, never the card's art enlarged. A band, not the whole screen, with the slowed battle and the card's own place in view.
- **Never boring**: in full the first time in a siege, quick after that, nothing when a building only gains a level. A tap ends it. ✔ `feel.gd: _again`

## Echo

- **Whatever would happen twice is an Echo**: a copy of the card comes to your hand. It costs 0, has Fade, and makes no copy of its own. Spells, turrets, Traps, Monuments and equips can all have one; a second turret is paid for with a pad. Nothing else casts a second time behind the player's back, but for runes, which a player puts on a card for just that. ✔ `siege.gd: echoes`
- **A building stands only where a card was dropped.** What gives a turret, Trap or Monument, also before the first wave, gives an Echo. A turret that stood already may come back to its pad, like one that a boss swallowed. ✔ `siege.gd: gifts` ✔ `lint: one file does each of these`
- **Several Echoes at once are one copy** with their strength added up, so the hand doesn't fill. The copy of a card that spends all ◆ counts the ◆ of the first one. Both are in `game/rules/echo.gd`. ✔ `siege.gd: echoes`

## Runes

What a player works on once cards have reached rank 3. Each of the three copies has a slot of its own, so they can play in three ways.

- **A rune changes how its card plays, every time**, never once per siege. It is a trade: what it gives stands beside its price, and the price is printed in red.
- **Level 1 is a small trick, level 2 is useful, level 3 is the one to work for.** No rune of level 1 or 2 takes off more than 1 ◆, and none of those takes a card below 1 ◆. ✔ `runes.gd: costs`
- **Made, never found.** Shards buy a random rune of level 1 (100 ◈, each of the four as likely). Three of level 1 make one of level 2, two to four of level 2 make one of level 3, always by the same recipe. Every mix of three is a rune. Four of the same make a rune that turns the card's element, for no price. Three loose runes can be traded for the one of level 1 you need. ✔ `runes.gd: book` `crafting`
- **Free to put on, swap and take off at any time**, so nothing asks and nothing gets lost. A siege that has begun keeps the runes it started with. ✔ `runes.gd: wearing` ✔ `rune_page.gd: off`
- **It only goes where it does something.** `Runes.fits` is the only place that decides; the page of a card and the Laboratory both read it. ✔ `runes.gd: fitting`
- **No rune lets a card be played without end.** Its price comes after every discount. What gives ◆ or lives can't come back, copy itself or cost 0. Every card is tried with every rune it can have. ✔ `runes.gd -- endless`
- **What casts or waits by itself shows its clock.** A card that casts itself (Horologium, Custos) counts down in the hand, can't be played, says why when it is tried, and waits for an enemy. A Trap that waits for a tap (Signum) has a gold ring. What lands again, and the spell a turret wears, stand in the row of what comes next. ✔ `runes.gd: self_casting` ✔ `rune_page.gd: own_hands`
- **A free cast gives no Affinity, no Echo and no second copy**, and cards or ◆ only in full numbers, so a spell at half strength draws none. ✔ `runes.gd -- endless`
- **Its name is one word of Latin.** Its stone has a shape for its level and the signs of what it is made of. `tools/make_runes.py` draws it. ✔ `rune_page.gd: pictures`
- **The card says it all**: the stone, the changed cost and element sign wherever the card is drawn, and one more line on the whole card. ✔ `rune_page.gd: fits`

A new rune is its entry in `game/data/runes.json`, its rule in `game/rules/runes.gd` (numbers) or `rune_acts.gd` (what it does when drawn, played or discarded), what Auto play does with it if that matters (`Bot._rune_waits`), a stone, and a check in `runes.gd: true_runes`, `self_casting` or `more_buildings`.

## The siege

- **No waves.** Enemies keep coming, and the siege starts when the player calls it. A crystal comes every 5 seconds, one at a time, and a card every 10. Cards and rules count in rounds of 20 seconds. ✔ `clocks.gd`
- **One countdown** to the elite, mini-boss or boss that comes next. How strong enemies are ("Danger" in the code) is never shown. Records are in time survived. A tap on the countdown tells what is special about the next ones.
- **20 lives**, and more only from a few small upgrades. An enemy that gets through costs 1, an elite 2, a mini-boss 5, a realm boss 10. A boss that gets through comes back whole, and every boss has to be beaten to open the next realm. ✔ `clocks.gd`
- **Letting a boss through always costs lives.** No card, hero or Relic gives the castle a Shield, and no building gives lives back again and again. ✔ `siege.gd: blows`
- **A Shield belongs to a turret**: health that is lost before its own. New Shield adds to what is left, up to 3 times the turret's health, so that it is felt. Everything about it is in `game/rules/shields.gd`. ✔ `siege.gd: blows`
- **The top third of the road has no pads**, in every realm. It is new road in front of the part with turrets, which keeps its length, so enemies are seen longer and turrets high on the map have something to shoot at. Nothing else differs there: turrets reach into it, spells and heroes work on it. Its shape belongs to the realm: one winding road in Vaelbrine and Vulkrave, one straight road in Thornmarch, two roads in Coldharrow. Bosses walk it at twice their speed, and can be seen whole when they come in, so a winding road comes in from the side. ✔ `wilds.gd`
- **Auto play and every test player count only the road with pads** when they look for the best place. Otherwise they put every turret at the top, and nothing is left below. ✔ `wilds.gd`
- **The map comes closer while a card that needs a pad is held**, because the whole map is drawn small. A quick flick is aimed at the map as it was before. ✔ `feel.gd`
- **Pads come from a deck of their own**, always ready beside the hand, the first ones free. They snap to a grid, on the road or off it. Each realm asks its own price.
- **Only the card that comes with the clock waits for room in the hand**: at 8 cards it stays in the deck. Whatever else gives a card goes past 8: cards that draw or take one, relics, skills, Surges, spoils and what comes back from the map. ✔ `epics.gd: past_the_limit`
- **A played card goes to the discard pile at once**, also a building or an equip (an epic equip goes back to the hand). What stands on the map works on without the card, so the deck keeps coming round and no building ever locks a card away. What is destroyed or replaced leaves nothing behind. ✔ `clocks.gd: which_stays`
- **The same card on a building adds a level**, any other card replaces it, and equips stay. At level 5 (`Evo.at`) it takes one of its two forms, or stays as it is with "Don't evolve", keeps gaining levels and never asks again. ✔ `evolve.gd`
- **What you pay for a level-up counts as it does for a new building.** All ◆ of an All-in turret are added to those already in it, each worth as much as on a new one. A Stoke is always worth 3 levels on a turret, Trap or Monument (a Stoke 1.5× is worth 2), new or not, and never strength; spells and equips have no levels and get its 3×. ✔ `evolve.gd: pays`
- **At level 15 it may take one of two bargains** (`game/rules/deal_list.gd`), and keeps the form it had. ✔ `bargains.gd`
  - One sentence for the power, one for the price, printed in red. Each has a check of its own that both are true.
  - About 3 times as strong when played to its strength, about as strong as before when the price is ignored. Never an upkeep.
  - It changes how the player builds or plays: where the turret stands, what stands beside it, which cards are kept, how much risk the castle takes.
  - A card's own page names both forms and both bargains, so a player can plan for them. ✔ `menus.gd: _evolutions`
  - What it does shows on the map. A turret that sleeps, reloads or is silenced says so, and what works by the clock has its clock.
- **Every level does something the player is told**, also on a Monument: a number that counts. `LevelUps.gives` is the only place that says what a building gives: its text, its page and the drag of a card onto it all read it, so they can't differ. A new kind of building adds its number there. ✔ `design.gd: levels`, `shown.gd: levels`

## Bosses

A boss has to feel tough, and beating it like an achievement. Each realm has 4 mini-bosses and a realm boss. ✔ `design.gd: realms`

- **A power of its own that disrupts the player**, taken from how the boss looks. Swift, Armoured or more health is not a power. ✔ `design.gd: bosses`
- **It acts once a turn.** A turn is 10 seconds, the time between two of the player's cards. The first power comes 4 seconds after the boss arrives. ✔ `bosses.gd`
- **It winds up for 1.5 to 4 seconds**, longer the more it does, with a mark on the map where it will strike. Stun or freeze it in that time and nothing happens. ✔ `bosses.gd`
- **One that runs at you can be tripped.** Stop a boss while it dashes or charges, and it lies on its back for 4 seconds. ✔ `bosses.gd`
- **What it does to a turret shows on that turret**, as every status does (see Motion).
- **What it takes is destroyed.** The cards are in the player's piles already. Giving things back is the gimmick of a single boss, like Barnacus, who bursts, or the Brood, who drops the card it stole.
- **It never takes** the last turret, a Seed or an epic card that still stands firm (`Bosses.prey`). ✔ `bosses.gd`
- **A realm boss has three health bars, one for each act.** All three acts happen in one walk. Emptying a bar starts the next act at once, and no hit goes past the end of a bar. Powers add up: act 2 has those of acts 1 and 2, act 3 has all three. ✔ `bosses.gd`
- **One pace for all**: 3 turns for the whole road, 4 for a realm boss ("turns" in `Lane.BOSSES`). Only a boss that is known for it takes more or less, like The Drift with 6, Barnacus with 5, and Sirocco or the Gleaners with 2.
- **A fall of its own and a trophy**: a Relic that puts the boss's power on the player's side. A mini-boss's trophy is the first of three spoils, a realm boss's is simply given. ✔ `bosses.gd` ✔ `pictures.gd`
- **An answer the player can find**, better more than one, and none that needs one particular card.
- **A warning 30 seconds ahead**, for mini-bosses and realm bosses, never for elites. A band with claws, jaws and a glowing face, unlike anything the epic cards have: the name, "is coming in 30 seconds", and 1 to 3 powers of at most 20 letters each ("signs" in `game/data/foes.json`, the face in `tools/make_bosses.py`). ✔ `feel.gd: warnings`
- **Time to read it.** The powers come one at a time, and each stays large for 0.3 seconds plus 0.25 for each word (`BossBand.reads`) before the next one lands. The enemies on the map visibly slow down meanwhile. ✔ `feel.gd: _readable`
- **Quick once the boss was ever beaten**: only the name and the countdown, without slowing the battle.
- **Its clock** in `game/rules/coming.gd`, if its power comes by the clock. ✔ `coming.gd: bosses`
- **Its size and look**: a mini-boss about 10 times as menacing as an ordinary enemy, a realm boss about 50 times.

## Motion

- **A turret that anything is wrong with says so**: it blinks in the colour of the status, wears its sign with a rim that runs down, and its page tells in words what it is and what helps. Whatever affects turrets, from a boss, an Omen, heat or a card, is an entry in `game/rules/turret_status.gd`; the sign, the blinking and the words then come by themselves. Nothing may keep a turret from shooting without an entry there. ✔ `status.gd`
- Four things slow the battle: a card that comes or is dragged, an epic card's moment, a boss's warning, and an enemy about to walk through the gate (0.25x, once for each enemy, 4 seconds at most, `CloseCall`). ✔ `feel.gd: close_calls` The moment and the warning never show at the same time. Everything else plays while the battle goes on, and what happens often takes 0.2 seconds or less.
- Words the player needs for a plan stay as long as `BossBand.reads` says. Words that are only mood, like an epic card's line, may go faster. If it feels frantic, it is too fast.
- Don't make players look again at what they have already dealt with: the second time is quick.
- Enemies burst, they never topple. Whatever moves an enemy is seen moving it, never a jump. ✔ `battle.gd: thrown`
- Taps work during every effect, and Reduce motion has a calm version of each.

## Words and screens

- **Every text follows [WORDS.md](WORDS.md)**: who does what, with the number and what it was before, and one name for each thing. Held by `tools/lint/wording.py`. ✔ `words.gd: effects`
- **"In range" is always the real range** of the turret, Trap, hero or boss that has the effect, never a distance of its own. Where that says too little, take "the 2 closest turrets", or "the closest turret" for a single one. ✔ `words.gd: say`
- Simple screens: no row for what doesn't need one, no second line on a button, explanations on a tap. A menu is about ease, not mood, and never opens a menu inside a menu.
- **A sign instead of a word** where the meaning stays clear, and one thing has the same sign everywhere. A tap on any sign, number or marked word explains it.
- **What waits says so where it lies.** A card in the hand that is playable once every 20s is dark while it waits, with a border that fills and the seconds left. ✔ `cards.gd: once_cards` ✔ `feel.gd: counts`
- **A full hand says so at the deck**, in small dim words: "Hand full, discard 1 to draw", with the number of cards that have to go. ✔ `clocks.gd: full_hand`
- **The crystals show the mana of the next 10 seconds**: each one that will fill has its seconds in it. Whatever gives mana by the clock is an entry in `Flow.mana_ahead`. ✔ `omens.gd: said`
- **Things stand where they are used**: Affinity beside the mana, what waits for a card beside the hand.
- **Nothing asks twice for what costs little.** A pack opens with one tap on its price; what is inside is behind a small button.
- **Opening packs takes time only for what is new.** Only an epic card the player doesn't have yet waits for a tap. All other new cards turn over by themselves, on top and large; more copies lie below, smaller and close together. Cards that turned into Shards are never dealt: they are one stack with the Shards they gave. The list afterwards has the same three groups. ✔ `packs.gd: sorts`
- **A card is read in full with one tap**: its final text for the rank and level it has now. What later ranks give stands only where a card is ranked up. A swipe goes on to the next card.
- **Every card wears its rank**: three settings with a gold stone for each rank it has, as on a hero's card, wherever the card is drawn. A card that has no higher ranks, like a fused one, has none. ✔ `shown.gd: stones`
- **The border gets grander with every rank**: plain in the colour of its type, then silver, then gold with a crest. Each rank is a line in `game/play/rank_edge.gd`; two more are ready there. Rarity stays the business of the foil. ✔ `shown.gd: stones`
- **A card that Fades looks it**: the card itself is half see-through, comes off in mist at its edges and has a pale light running over it, in the hand, under the finger and on its page. It wears this instead of its foil, and when it is spent it goes in mist, not in fire. Its cost, its element and its words stay firm. Nothing else may look like this. ✔ `feel.gd: ghosts`
- **Reading stops the clock**: while a page or a card is open, the siege waits.
- **A paused game says so on the map**: "Game is paused" stays there until the siege goes on, whatever paused it. ✔ `taps.gd: pauses`
- **While a card is dragged**, what it can go on lights up and the range shows from the place under the finger. Every card is played by dragging.
- **A pop-up is only for a decision that can't be made on the screen behind it.** Every page is listed with its question in `tools/lint/lint.py`. ✔ `questions.gd: decisions` Everything else stays on the screen:
  - What was won flies to where it is kept, and the counter goes up as it arrives. What a reward does is read before the claim, on the same row.
  - Every siege ends on the castle page. It says there how the siege went, and what the siege paid flies to where it is kept. ✔ `taps.gd: ends_at_castle`
  - News is a line that fades. What a word or a number means is a small bubble beside the finger, and any tap closes it.
  - What can't be taken back asks on its own button: "Sure?", and a second tap.
  - A price in cards or buildings is paid by tapping those cards or that building.
- A screen shows what the rules pay out and never works it out itself. Held by `tools/lint/lint.py`.

## A new realm

The realm is one idea about how to play, like Coldharrow's "save up, then spend". It has:

- An entry in every list that has one per realm, a map, a hall, music, names for castles, the 4 basic enemies, one enemy met only there, 5 bosses, and a hero who joins there. The map's top third is road without pads (`wilds` in `maps.json`). ✔ `design.gd: realms` ✔ `pictures.gd: pieces`
- A pack of 25 to 40 cards, about 1 in 10 of them epic. Rather 25 that each pass the rules above than 40 that repeat each other. ✔ `design.gd: epics` Over all packs, each type of card in each element should have 1 or 2 epic cards.
- One of the three Affinities: Water, Fire or Earth. A fourth is too many.
- 10 free packs for the first win over its boss.
- One more kind of enemy than the 4 basic ones, that asks for another answer. Enemies walk side by side, each at its own speed, and turn with the road.
- A look of its own, with quiet ground, so that the road, the pads and the enemies stand out. Grim, not cute, and no gore.
- A place in the full game: it is locked by itself, and the offer counts it. See "Rules of the house" in the README.

**How much to make.** 10 hours of play need about 40 cards, 2 heroes, 80 steps of deeds and goals for 16 castles. The more cards there are, the more each new one adds, so cards per hour are 4 × √(153 / cards in the game). This is an estimate until real players have played.

## Omens, relics and rewards

- An Omen makes a siege at least 1.5 times as hard, and all are about equally hard. It never makes one easier. The hard part fits the joke. A siege without one is always on offer.
- Spoils come when the fight is over, not in the middle of it.
- **One spoil of every three is a one-time card**: it comes to the hand, costs 0, has one strong effect and has Fade: it is gone for the siege once played or discarded, and a discard gives no mana. The rules are in `game/rules/gifts.gd`. ✔ `gifts.gd`
- **The picture of a one-time card is a flask**, so a player knows the kind at once. Each has its own color, one of four bottle shapes, and bubbles or none. `tools/flasks.py` draws them: a new card is one line there.
  - It has to save a bad moment or make a good one: about twice what a card of the deck does, and never a small bonus.
  - It is a card like any other, without a bar, a button or a limit of its own. It takes a place in the hand, so waiting for the right moment costs something.
  - It can't be played where it would do nothing, and nothing copies it, fuses it or brings it back.
- **Every hero who is with you sells cards for Shards**: their own 4 as one set, and one by one the cards of their realm in its element and the neutral ones that suit them. All of it is always in stock with its price, nothing is random and nothing runs out. A new pack card belongs to exactly one hero; a neutral one goes into `sells` in `game/data/heroes.json`. ✔ `design.gd: shops` ✔ `career.gd: shops` ✔ `taps.gd: shop`
- Nothing is missed by staying away: no streaks and no rewards that run out in a day.
- **All there is to do before a siege is on the castle page or one tap from it**: what can be collected, the realm, the deck, the hero, the Omen and its relics, where the siege starts, and a first spoil. Each can be chosen again until the siege is called, and never brings other cards or offers. What was left open is asked on the map, as ever. ✔ `taps.gd: chooses`
- **At the highest level Reincarnate stands in the middle of the castle page**, and another castle is asked about first, because it brings no more levels. ✔ `taps.gd: at_the_cap`
- **What a player works toward over several sieges shows on the castle page**: how far it is and what comes next, with a tap to the whole list. An Omen shows its five marks there and in the Chronicle. ✔ `taps.gd: _omen_row`
- **The marks of an Omen count damage, not time**: all damage of one siege, and no enemy counts for more than its full health. A mark takes as much damage as all enemies have health that come until Danger 30, 40, 50, 60 and 70 in the first realm, so the marks are about 2 minutes of fighting apart. Every Omen finished makes the others take 2.5× as much, and a reincarnation makes all take as many times more as it adds to your damage. A head start changes nothing: what it skips is not given. All of it is in `game/rules/prizes.gd`. ✔ `omens.gd: prizes`
- **The prizes of the marks grow too**: every Omen finished adds 20% of the first prize to the Shards and packs of all others. A reincarnation starts that over from a first prize 50% larger, the same step as for XP. Packs are whole, rounded down. A relic stays one relic, and one pack has the sure Rare. ✔ `omens.gd: prizes`
- **During a siege the Omen's sign shows the way to the next mark**: a bar that fills, what the mark wins, and a dot for each of the five. It takes less room than the sign alone did, so the damage left is behind a tap. ✔ `taps.gd: _omen_row`
- Everyone gets the early rewards. Later ones are for those who are stronger.

## Balance

- **Tune for an ordinary player who wants to win**: the castle level, skills, research and cards really earned by then, a deck without a clever plan, and every card played that the crystals allow. That siege ends after about 10 minutes. `game/tests/campaign.gd` plays whole games this way. A very strong player is only measured: 30 minutes and more are fine.
- **No idle time.** From minute 5 on, while no enemy comes close, the siege's clock runs faster and faster, up to 6× (`Flow._hurry`). The first enemy past the first quarter of the road puts it back. The time gained counts as survived, so records still follow skill. ◆ and cards come as before. ✔ `clocks.gd: hurries`
- **When in doubt, harder.** The game is about trying again. A siege that never ends is the worse mistake.
- **What the player builds grows by an amount, enemies grow by a part.** Turrets, Traps and spells gain the same or less with every step, enemies get about 10% more health every 12 seconds. Their hits grow 6% up to Danger 50 and 1% after it, so a strong player is beaten by health and numbers, not by turrets that burst. So they outgrow every ordinary deck, by health and not by coming faster. ✔ `design.gd: growth` A clever combination nobody foresaw may keep going.
- **A discount is for one card, and a big one takes work.** One source takes 1 ◆ off one card. 2 ◆ take planning or two sources, more takes an engine of several cards. Nothing that comes again and again makes a whole hand cheaper. ✔ `design.gd: discounts` What gives ◆ or discounts by itself gains little with each level: a Mana Well 5% speed, a Cistern 0.25 ◆, once every 20 seconds.
- **Nothing gains without end from being played on**: what adds up from card to card counts the last 10 seconds only. ✔ `design.gd: growth` And it pays in choices (a card, a crystal) before it pays in damage. Only the third card pays, so cards and crystals can't feed each other without end. ✔ `shown.gd: thirds`
- **Holding enemies is time, not a win.** Stuns always work, but don't stack: one does nothing to an enemy that is held already. After a freeze or pull, by a building, spell or hero, an enemy resists both, and Drag, for 3 seconds (`N.resistS`), and for 3 seconds longer each time. Being stuck behind ice counts as well. What comes with one hit works together. What you build to stop enemies (a wall of stone, a hedge, a turret that draws them) stops nobody who has been on the road for more than 40 seconds, and no boss after its turns. Whatever new freezes, moves or slows an enemy asks `Lane.resists` and tells `Lane.hold`. ✔ `clocks.gd: resists`, `pulls`, `stuns`
- **A level adds 30% of the first level's strength** (`N.mergeBonus`), because played cards come round again and one building can climb past level 10. Monuments that would give too much gain less: a Sun Altar 0.25×, an Ember Vault 5% crystal speed.
- **What slows doesn't grow.** Levels raise a card's damage, never its Drag. ✔ `clocks.gd: moat`
- **Longer sieges pay more for each minute.** One of 30 minutes pays at least twice what three of 10 minutes pay together, in XP and in Sparks. ✔ `design.gd: rewards`
- Don't cap what a strong player can upgrade, and don't hold back rewards because strong players finish sooner.
- All new numbers are guesses until they are measured.
- The computer can't judge fun, and it doesn't build a deck around a card. For a card made for a deck, measure the damage on a set board.
- Try a new card with the epic cards that copy or multiply others: Crown Gear, Linchpin, Mother Oak, Sun Altar.
- Cards must never pay for themselves without end.
- More strength for control decks comes from giving them damage, not from making enemies wait for them.

## Not settled yet

Whoever settles something listed here moves it up into its section, with its check. At the moment nothing is open. What is built and not judged yet stands at the end of [IDEAS.md](IDEAS.md).
