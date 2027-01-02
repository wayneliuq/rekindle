# How the game's texts read

For every text a player sees: cards, ranks, evolved forms, bargains, Omens, Relics, heroes, skills, bosses, hints, buttons. Card stories and what heroes say are free.

✔ marks what a check holds. `wording: name` is a rule in `tools/lint/wording.py`, which takes a second. The others are in `game/tests/`.

## The shape of an effect

> **x** Mana is added every 40s instead of **y** every 10s. Max Mana increased to **z**.

1. **Give the real number**, and where something is replaced, the old one beside it: "every 40s instead of every 10s". Never "often", "a bit", "many" or "stronger" alone. ✔ `wording: how much`
   - A rank too: "Range 5 instead of 4", "+{14} damage/second for each Burn stack instead of +{12}". ✔ `words.gd: effects` ✔ `wording: ranks`
2. **Every sentence says who does what, and stands alone.** "You have room for twice as many" leaves the reader to work out what, and so does "The others sulk". Say "All your other turrets deal 50% less damage". The text of a card, an evolved form or a bargain is shorter, because its form says who: see below. Everywhere else the card itself is "this turret", "this Trap", "this Monument", "this equip" or "this spell", never "it". ✔ `words.gd: effects`, `say`
3. **When, then what**: "When this turret is destroyed: every enemy in range gets Burn 3."
4. **The same shape for the same kind of effect**, so that a player learns to read a handful of sentences: "Every 20s, …", "When played: …", "+2 damage for each …", "Aim. Every enemy in range takes … damage", "… instead of …".
5. **A bonus starts with its number**: "+50% damage", "+6 damage/second for each Affinity".
6. **Say what happens and stop.** No line that tells the player nothing changed, no side note, no reason, no comparison with an older rule, and no joke, mood or picture: names and stories are for those. ✔ `wording: nothing changed`
7. **Only what the player can act on.** No numbers of the machinery: how strong enemies are is never shown. ✔ `wording: hidden numbers`
8. **True at every level and rank.** A number that grows is read from the rules, never typed: `{40}` for damage, `<banner%>` and `<banner% was>` in an evolution. ✔ `shown.gd: go` ✔ `words.gd: ranks` ✔ `promises.gd: told`
9. **The result, not the sum.** "Hits inflict 2 Burn", not "Burn from this turret deals double damage". A fused card says what it does now, not what its two cards were.
10. **A known word beats its description.** "Two random turrets swap places and are stunned for 5s", not "these two turrets can't shoot for 5s".
11. **Short and natural beats complete.** "Every 60s, two random turrets swap places and are stunned for 5s", not three sentences. Rule 1 gives way where a number needs a sentence of its own: "Enemies alternate between groups of a few giants with increased health and damage, and swarms of enemies with reduced health and damage". A single number is always given.
12. **Longer only to take away a doubt.** Then clear beats short.

## The text of a card

A fixed form, so that a player reads every card the same way: two blocks, and signs that always mean the same. ✔ `words.gd: grammar`

> **Epic Fire Turret**: indestructible for 100s
> Heat. Costs 1 less for each Fire Surge, down to 3.
> **Enemies:** Splash, Burn 2. When played and at full Heat: 600 damage to all in range.

- **The upper block is your own side** and has no label: this card, your other buildings, your hand and your ◆. **The lower block starts with "Enemies:"**, the only label, and says what happens to them. A card that does only one of the two has one block. In `cards.json` a line break parts them.
- **No name means the obvious one**: this card above, every enemy hit below. For a Trap that is every enemy in range. Anyone else is named: "All your turrets: +30% damage", "Bosses: double damage". "To all" is every enemy on the map.
- **A colon stands after when or who**, and what happens comes after it: "Every 20s: Draw 1."
- **What a card takes by itself has a minus, and the weaker effect comes after "otherwise"**: "-10 Affinity: all enemies freeze for 14s, otherwise 8s." "Spend 10 Affinity" sounds as if the player could choose. This is your own side, so it stands above. A card with no weaker effect has no "otherwise".
- **A semicolon stands after any other cost**: "You lose 2 lives; +3 ◆." "Spends all your Affinity; 1 level for every 5 Affinity spent."
- **A number says what it is the number of**: "Bosses: lose 15%", never "Bosses: 15% instead".
- **A comma adds an effect of the same cause**: "{80} damage, pulled back 15% of the path."
- **A full stop ends the cause.** What comes next has nothing to do with what came before.
- **The order above**: keywords that say what the card is (Aim, Grows, Heat), what always holds, its own cost, what happens when it is played or later, where it fits, how often it can be played.
- **A keyword is named, never explained.** A tap does that.
- **A limit is named only where there is one**: "up to 3 ◆", "down to 3".
- A rank line is as short, with the old number beside the new one: "Range 8 instead of 6. +25% damage."
- **An evolved form and both halves of a bargain** use the same signs, in one line: "Fires twice as fast, 25% less damage." They tell only what changes, so they have no blocks. "Also Stun 1s" adds to what the card inflicts. "Each Affinity adds 80% more damage" raises a bonus the card already has, "+80% damage for each Affinity" would be a new one.
- A card's rank changes its text through `game/rules/ranktext.gd`: "+" adds to the lower block, "^" to the upper one.

## Numbers and signs

- Times on cards, Omens, Relics and bargains are "4s", "12m", "12h". In a sentence spoken to the player, like "is coming in 30 seconds", the word is fine. ✔ `wording: times`
- A rate is "x/second" or "x/minute": "20 damage/second", "3% health/second", "9 Sparks/minute". Never "per second", "a second" or "every second". A clock that strikes is "every 1s". ✔ `wording: rates`
- "+30%" for a bonus, "1.5×" with the times sign for a multiplier. ✔ `wording: times sign`
- A minimum is the result, never what it is worked out from: "+{10} damage/second for each Affinity, minimum {100}", not "counting at least 10". The player does no sums. On a card the word is "minimum", not "at least". ✔ `wording: minimum` ✔ `words.gd: grammar`
- "70% bigger Splash", "+29% range". Never "bigger" or "wider" alone. ✔ `wording: how much bigger`
- The sign for mana goes after its number.
- No words joined with a dot. ✔ `words.gd: say`

## Keywords

- An effect gets a keyword only when it is a new thing. How much, how long, who, when, only if and at what cost are always written out: "costs 1 less", "Stun 1s". ✔ `words.gd: keywords`
- At most 20 in the game and 4 on a card. A new one takes the place of an old one. ✔ `words.gd: keywords`
- What a keyword means takes at most 450 letters. ✔ `words.gd: keywords`
- A keyword has a capital because a tap explains it. Where nothing can be tapped, use plain words. ✔ `words.gd: hints`

## Hints, buttons and headings

- A hint is at most 80 letters, uses no keyword and says why it matters or what to do next. ✔ `words.gd: hints`
- Say what happens to the player, not the list of mechanics: "This enemy resists stun and movement effects", not "After 40 seconds no Drag, stun, ice or pull works".
- A line that says no also says what helps: "Not enough mana: discard a card".
- Don't name what the player hasn't met: "a new realm", not its name.
- Say it once. What the screen already shows, or what is free, needs no line of text.
- A button is one label that says what it does. Held by `tools/lint/lint.py`.
- A choice shows the full card with its full text. Stories stand only on the card's own page.
- What a thing means has to be reachable by a tap. Phones have no hover.

## One name for each thing

✔ `wording: old names` finds the words on the right. Names of cards, skills and castles may use them.

| Say | Not |
| --- | --- |
| turret | tower |
| Trap, Monument | fort |
| pad | build site |
| enemy | mob, foe |
| in range, the closest turret | near, nearby, within range, in the circle, in the zone ✔ `words.gd: say` ✔ `wording: range` |
| is added to your deck; Cancel | joins your deck; Put the card back ✔ `wording: plain words` |
| activates; active, inactive | arms, armed, face-down ✔ `words.gd: say` |
| is destroyed (turrets), dies (enemies), falls (the castle), is knocked out (heroes) | |
| level up | merge |
| evolve, form, bargain | |
| Fuse (two cards into one) | confluence |
| imbue (this siege only) | champion, masterwork |
| discard | salvage |
| remove a card | burn a card (Burn is the status) |
| deck, discard pile, skill tree | used cards, come back |
| the next castle, Rekindle, Move on | next heir, dynasty, rewind |
| Reincarnate | |
| Sparks | Embers |
| Relic | heirloom |
| Mutation | bloodline, scar |
| Laboratory | House |
| time survived | waves ✔ `wording: waves` |
| this siege only | borrowed |
| one-time card | flask, potion (only Linnet throws flasks) |
| closest | nearest, near |

## Names

- A hero is always shown with the title: "Tallis, Ancient Lighthouse Keeper". Hero names are short, fit together and start with different letters. ✔ `wording: heroes`
- An evolved form has a bold name of its own, and no name is used twice. ✔ `evolve.gd: go`
- The unique name comes first, then the title. No puns.
- A form's name is bolder than the card's and doesn't repeat it.
- A pack is named after how it plays: Rising Tide, Firebreak, The Long Furrow, Deep Seam.
- A place has a plain or grim name, never a cute one.
- The player is one person who goes on from castle to castle, not a line of heirs.
