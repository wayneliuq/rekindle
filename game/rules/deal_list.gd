class_name DealList
## The two bargains of each building at level 15: far stronger, at a price that changes how you play. A row is like a form of evo.gd: name,
## say = the power, but = the price; set, mul, add and plus change the numbers of the card's effect. The words of their own begin with
## "deal": data/effect_words.json says what each does, and deals.gd and
## deal_acts.gd do them. no = the beginnings of the sentences of the card that are no longer true.

const OF := {
	# ---------------- Vaelbrine ----------------
	"Tide Bell": [
		{ "name": "Knell of the Deep", "say": "Enemies in range take double damage from everything.", "but": "All other enemies walk 20% faster.",
			"set": { "dealDoom": 2.0, "dealHaste": 1.2 } },
		{ "name": "The Mad Ringer", "say": "Rings every second for 10s.", "but": "Then silent for 10s.",
			"set": { "bellEvery": 1.0, "dealBeat": { "on": 10.0, "off": 10.0, "rate": 1.0, "rest": 0.0 } } }],
	"Water Cannon": [
		{ "name": "Broadside", "say": "One wave rolls down the whole range and hits everything, for 24× damage.",
			"but": "Fires only every 8s.", "no": ["Every "],
			"set": { "hit": "multi", "multi": 99.0, "nth": null, "dealEvery": 8.0 }, "mul": { "dmg": 24.0 } },
		{ "name": "Tide-Drunk", "say": "Fires 3× as fast for 10s after a Water spell.", "but": "Half as fast the rest of the time.",
			"set": { "dealDrunk": { "el": "Water", "secs": 10.0, "rate": 3.0, "rest": 0.5 } } }],
	"Lock Keeper": [
		{ "name": "Keeper of the Black Gate", "say": "Every 20s, the most expensive card in your hand costs 4 less.",
			"but": "Your cheapest card goes to the discard pile.", "no": ["Every 20s"],
			"set": { "dearLess": null, "dealGate": 4.0 } },
		{ "name": "The Gatekeeper's Grudge", "say": "Each life lost: +20% damage for the siege.", "but": "Starts at half damage.",
			"set": { "dealBled": 0.2, "dealX": 0.5 } }],
	"Reef Turret": [
		{ "name": "Blood in the Water", "say": "Each life lost counts as 5 Affinity here, for the siege.",
			"but": "No longer keeps the highest bonus.", "no": ["Keeps"],
			"set": { "keepAff": false, "dealBledAff": 5.0 } },
		{ "name": "Barnacle God", "say": "The best equip counts three times.", "but": "Takes no other equip.", "set": { "dealHermit": 3.0 } }],
	"Leviathan Ballista": [
		{ "name": "Worldspine", "say": "+30% damage for each card in your hand.", "but": "Fires half as fast below 4 cards.",
			"set": { "dealHand": { "x": 0.3, "least": 4.0, "rate": 0.5 } } },
		{ "name": "The Only God", "say": "Gains double the damage of every turret in range.", "but": "Those turrets stop shooting.",
			"set": { "dealTyrant": 2.0 } }],
	"The Great Fountain": [
		{ "name": "The Red Tide", "say": "Each life lost: a Water Surge at once.", "but": "Affinity gives half the damage bonus.",
			"set": { "dealBledSurge": true }, "mul": { "perAff": 0.5 } },
		{ "name": "The Tenth Wave", "say": "Every 3rd Water Surge deals 8× damage.", "but": "The 2 before deal none.",
			"set": { "dealSaved": { "nth": 3.0, "x": 8.0 } } }],
	"Moat": [
		{ "name": "The Hungry Strait", "say": "+15% damage for each enemy in range, no limit.", "but": "Half damage with fewer than 5.",
			"set": { "dealCrowd": { "each": 0.15, "few": 5.0, "x": 0.5 } } },
		{ "name": "The Closing Sea", "say": "Every 20s the water closes: every enemy in range loses half its health, bosses 10%.",
			"but": "Dry for 5s after.",
			"set": { "dealClose": { "part": 0.5, "boss": 0.1, "every": 20.0, "rest": 5.0 } } }],
	"Floodgate": [
		{ "name": "The Broken Dam", "say": "Each Burst deals 6× damage and pulls 3× as far.", "but": "Only every 8s.",
			"set": { "burstEvery": 8.0, "dealX": 6.0, "dealPull": 3.0 } },
		{ "name": "Flood of Skulls", "say": "4× damage with 6 or more enemies in range.", "but": "No damage with fewer, only the pull.",
			"set": { "sign": null, "dealMob": { "n": 6.0, "x": 4.0 } } }],
	"Cistern": [
		{ "name": "The Black Reservoir", "say": "Each Surge: +8 ◆, also past your maximum.", "but": "Surges need twice the Affinity.",
			"set": { "cisternMana": 8.0, "dealPast": true, "dealThirst": 2.0 } },
		{ "name": "Cup of Tears", "say": "Each life lost: +2 ◆.", "but": "Surges give no ◆ while you have all your lives.",
			"set": { "dealBledMana": 2.0, "dealTears": true } }],
	"Drowned Bastion": [
		{ "name": "Bulwark of the Damned", "say": "All turrets deal double damage while you have a Shield.", "but": "25% less damage without one.",
			"set": { "dealShielded": { "x": 2.0, "bare": 0.75 } } },
		{ "name": "Wrath of the Bastion", "say": "When your Shield breaks, every enemy takes 15 damage for each life the Shield had.",
			"but": "A new Shield only every 40s.",
			"set": { "dealWrath": 15.0, "dealSlowShield": 2.0 } }],
	"Archer Loft": [
		{ "name": "Giantsbane", "say": "6× damage to elites and bosses.", "but": "Half damage to all others.",
			"set": { "dealBig": 6.0, "dealSmall": 0.5 } },
		{ "name": "Carrion Court", "say": "+25% damage for each card eaten, no limit.", "but": "Eats your cheapest card every 20s, for the siege.",
			"set": { "dealEats": 0.25 } }],
	"Trebuchet": [
		{ "name": "Heaven's Hammer", "say": "Every shot is the big one: 12× damage and Stun 1s.", "but": "Fires only every 8s.", "no": ["Every 20s"],
			"set": { "pulse": null, "dealEvery": 8.0 }, "mul": { "dmg": 12.0 }, "plus": { "on": { "stun": 2.0 } } },
		{ "name": "The Blind Giant", "say": "Reaches the whole map, for 3× damage.", "but": "Aims at nobody: each boulder lands on a random enemy.",
			"set": { "range": 99.0, "dealBlind": true }, "mul": { "dmg": 3.0 } }],
	"Stone Wall": [
		{ "name": "The Final Rampart", "say": "Below 10 lives, climbing enemies take 6× damage.", "but": "Half damage from 10 lives up.",
			"set": { "dealBrink": { "under": 10.0, "x": 6.0, "else": 0.5 } } },
		{ "name": "Wall of Skulls", "say": "+20% damage and room for 1 more life of Shield with each card eaten, no limit.",
			"but": "Eats your cheapest card every 20s, for the siege.",
			"set": { "dealEats": 0.2, "dealRoom": 1.0 } }],
	"Spike Pit": [
		{ "name": "The Long Drop", "say": "Every 4s, swallows the healthiest enemy in range whole, but no boss.",
			"but": "All others take half damage.", "no": ["Burst"],
			"set": { "burstEvery": 4.0, "dealX": 0.5, "dealSwallow": true } },
		{ "name": "Red Harvest", "say": "+5% damage for each kill, no limit.", "but": "Loses a quarter of the bonus after 20s without a kill.",
			"set": { "killGrow": 0.05, "dealFades": { "secs": 20.0, "part": 0.25 } } }],
	"Watch Fire": [
		{ "name": "The Jealous Flame", "say": "The closest turret or Trap gets 3× the bonus.", "but": "Helps no other.", "set": { "dealJealous": 3.0 } },
		{ "name": "Beacon of Ruin", "say": "The damage bonus is twice as big.", "but": "Turrets in range take double damage.",
			"mul": { "watchPct": 2.0 }, "set": { "dealRuin": 2.0 } }],
	"Mana Well": [
		{ "name": "The Kill Price", "say": "Every 8 kills: +1 ◆.", "but": "Crystals no longer come by the clock.",
			"set": { "dealKillMana": 8.0, "dealFill": 0.0 } },
		{ "name": "The Narrow Cup", "say": "Every card costs 1 less.", "but": "You hold 5 cards at most.", "set": { "dealCheap": 1.0, "dealHold": 5.0 } }],
	"Royal Banner": [
		{ "name": "The Lone King", "say": "Your highest-level turret deals 4× damage.", "but": "The banner helps no other turret.", "no": ["All turrets"],
			"set": { "banner": 0.0, "dealKing": 4.0 } },
		{ "name": "Banner of the Betrayer", "say": "Each different turret counts twice.", "but": "Gives nothing with two of the same turret.",
			"mul": { "banner": 2.0 }, "set": { "dealUnlike": true } }],
	"Harpoon Pit": [
		{ "name": "The White Whale", "say": "6× damage to elites and bosses.", "but": "Half damage to all others.",
			"set": { "dealBig": 6.0, "dealSmall": 0.5 } },
		{ "name": "Butcher's Hook", "say": "Each elite or boss killed in range: +100% damage, no limit.", "but": "Half damage until the first.",
			"set": { "dealButcher": 1.0 } }],
	"Moonwheel": [
		{ "name": "The Broken Moon", "say": "A Water Surge every 3s for 20s.", "but": "Then none for 20s.",
			"set": { "moonEvery": 3.0, "dealBeat": { "on": 20.0, "off": 20.0, "rate": 1.0, "rest": 1.0 } } },
		{ "name": "The Hungry Moon", "say": "Each Water Surge pulls enemies back twice as far.", "but": "Enemies walk 20% faster.",
			"set": { "dealPull": 2.0, "dealHaste": 1.2 } }],
	"Confluence": [
		{ "name": "Where All Rivers End", "say": "Gains double the damage of every Water turret in range.", "but": "Those turrets stop shooting.",
			"set": { "dealTyrant": 2.0, "dealOnly": "Water" } },
		{ "name": "The Raging Fork", "say": "Each enemy a shot goes through makes that shot 50% stronger.", "but": "Half damage to the first.",
			"set": { "dealFork": { "first": 0.5, "each": 1.5 } } }],
	"The Undertide": [
		{ "name": "The Last Undertow", "say": "The Burst hits every enemy on the map, for 3× damage.", "but": "Only every 20s.",
			"set": { "burstEvery": 20.0, "dealX": 3.0, "dealAll": true } },
		{ "name": "Grave of Ships", "say": "Each life lost: +25% damage for the siege.", "but": "Pulls half as far.",
			"set": { "dealBled": 0.25, "dealPull": 0.5 } }],
	"High Tide Shrine": [
		{ "name": "Altar of the Storm", "say": "For 10s, your turrets attack 5× as fast.", "but": "Then 10s at normal speed.",
			"set": { "allRate": 4.0, "dealBeat": { "on": 10.0, "off": 10.0, "rate": 1.0, "rest": 0.0 } } },
		{ "name": "The Drowned Choir", "say": "Every 20s, your next 2 cards cost 0.", "but": "Those cards are gone for the siege.", "no": ["Every 40s"],
			"set": { "evoEvery": 1.0, "evoFree": 2.0, "dealGone": true } }],
	"The Drowned King": [
		{ "name": "The King Walks", "say": "Walks up and down the road and strikes everyone in range, for 3× damage.", "but": "You no longer choose where.",
			"set": { "hit": "multi", "multi": 99.0, "dealWalk": "road" }, "mul": { "dmg": 3.0 } },
		{ "name": "Crown of a Drowned World", "say": "Each other turret that falls: +100% damage for the siege.",
			"but": "Your other turrets have half health.",
			"set": { "dealCrown": 1.0, "dealFrail": 0.5 } }],
	# ---------------- Vulkrave ----------------
	"Brazier Tower": [
		{ "name": "Funeral Pyre", "say": "Shots inflict 6× the Burn.", "but": "The first hit destroys the turret.",
			"set": { "dealOn": { "burn": 6.0 }, "dealGlass": true } },
		{ "name": "Plague of Fire", "say": "When a Burning enemy dies in range, its Burn spreads to everyone in range.",
			"but": "Half damage with fewer than 5 enemies in range.",
			"set": { "dealPlague": true, "dealCrowd": { "each": 0.0, "few": 5.0, "x": 0.5 } } }],
	"Furnace Mortar": [
		{ "name": "Chain of Hells", "say": "Explosions set off explosions, each 30% stronger than the last.", "but": "The shot alone deals half damage.",
			"set": { "dealChain": 1.3, "dealX": 0.5 }, "mul": { "boom": 2.0 } },
		{ "name": "Mother of Ash", "say": "One shell covers the whole range, for 6× damage.", "but": "Fires only every 8s.",
			"set": { "dealWide": true, "dealEvery": 8.0 }, "mul": { "dmg": 6.0 } }],
	"Sunspire": [
		{ "name": "Supernova", "say": "Each Overheat blasts every enemy in range.", "but": "Sleeps twice as long after one.",
			"set": { "dealNova": 800.0, "dealNap": 2.0 } },
		{ "name": "Glass Sun", "say": "4× damage.", "but": "The first hit destroys the turret.", "mul": { "dmg": 4.0 }, "set": { "dealGlass": true } }],
	"Bellows": [
		{ "name": "Breath of the Old Dragon", "say": "For 10s, turrets in range attack 3× as fast.", "but": "Then they rest for 5s.",
			"set": { "dealBreath": 3.0, "dealBeat": { "on": 10.0, "off": 5.0, "rate": 1.0, "rest": 1.0 } } },
		{ "name": "Furnace of Greed", "say": "Every 20s, burns your cheapest card for 3 ◆ more than its cost.", "but": "That card is gone for the siege.",
			"set": { "dealGreed": 3.0 } }],
	"Pyre Engine": [
		{ "name": "The Witchfinder", "say": "Burn on elites and bosses counts 5×.", "but": "Burn on all others counts half.",
			"set": { "dealBurnBig": 5.0, "dealBurnSmall": 0.5 } },
		{ "name": "Ash Eater", "say": "Each shot eats the target's Burn, for 4× the damage of each stack.", "but": "The target stops Burning.",
			"set": { "dealBurnEats": 4.0 } }],
	"Sun Colossus": [
		{ "name": "The Dying Star", "say": "The blast hits every enemy on the map, for 5× damage.",
			"but": "Each blast costs a twentieth of the turret's health.",
			"set": { "dealStar": 5.0, "dealStarCost": 0.05 } },
		{ "name": "Sun Without Mercy", "say": "3× damage while no other turret is in range.", "but": "Half damage while one is.",
			"set": { "dealAlone": { "x": 3.0, "else": 0.5 } } }],
	"Glass Obelisk": [
		{ "name": "The Shattered Eye", "say": "5× damage.", "but": "The first hit destroys the turret.",
			"mul": { "allIn": 5.0 }, "set": { "dealGlass": true } },
		{ "name": "The Bottomless Prism", "say": "Every 10s, drinks all your ◆ for the same bonus, no limit.", "but": "You can't save ◆.",
			"set": { "dealDrinks": 10.0 } }],
	"Arbalest Nest": [
		{ "name": "One Perfect Bolt", "say": "The best equip counts three times.", "but": "Takes no other equip.", "set": { "dealHermit": 3.0 } },
		{ "name": "The Red Volley", "say": "Fires 6× as fast for 10s.", "but": "Then reloads for 10s.",
			"set": { "dealBeat": { "on": 10.0, "off": 10.0, "rate": 6.0, "rest": 0.0 } } }],
	"Fire Trench": [
		{ "name": "The Breathing Hell", "say": "Flares up for 5s: 4× the Burn.", "but": "Then goes dark for 5s.",
			"set": { "dealOn": { "burn": 4.0 }, "dealBeat": { "on": 5.0, "off": 5.0, "rate": 1.0, "rest": 0.0 } } },
		{ "name": "The Devil's Road", "say": "Burn gained here never ends.", "but": "Enemies in range walk 30% faster.",
			"set": { "dealForever": true, "dealHasteIn": 1.3 } }],
	"Cinder Trap": [
		{ "name": "The Last Ember", "say": "Each Burst also deals all Burn in range at once, for 3× damage.", "but": "Only every 8s.",
			"set": { "burstEvery": 8.0, "dealEmbers": 3.0 } },
		{ "name": "Ashes to Ashes", "say": "Every 10 enemies that die Burning: 1 more Burn, no limit.", "but": "Starts at Burn 1.",
			"set": { "dealAsh": 10.0 } }],
	"Ember Vault": [
		{ "name": "The Dragon's Share", "say": "Crystals fill twice as fast.", "but": "Every card costs 1 more.",
			"set": { "dealFill": 2.0, "dealCheap": -1.0 } },
		{ "name": "Vault of the Dead King", "say": "Your turrets deal +10% damage for each ◆ you hold.", "but": "Crystals fill a third slower.",
			"set": { "dealHoard": 0.1, "dealFill": 0.67 } }],
	"Sun Altar": [
		{ "name": "Knife of the Sun", "say": "Stoke is 3× as strong.", "but": "The Stoked card is gone for the siege.",
			"mul": { "stokeX": 3.0 }, "set": { "dealKnife": true } },
		{ "name": "The Endless Noon", "say": "Stokes every card you play for 10s.", "but": "Then sleeps for 30s.",
			"set": { "dealNoon": true, "dealBeat": { "on": 10.0, "off": 30.0, "rate": 1.0, "rest": 0.0 } } }],
	"Caldera": [
		{ "name": "The Waking Mountain", "say": "Bursts on every enemy on the map, for double damage.", "but": "Only once 100 Burn is collected.",
			"set": { "dealAll": true, "dealX": 2.0, "dealHeap": 100.0 } },
		{ "name": "Heartbeat of Ash", "say": "Each Burst: +10% damage, no limit.", "but": "All Burn on the map ends twice as fast.",
			"set": { "dealGains": 0.1, "dealBurnS": 0.5 } }],
	"Linchpin": [
		{ "name": "The Perfect Machine", "say": "Copies your Traps at full strength.", "but": "Does nothing while two of your Traps are the same.",
			"mul": { "mimic": 2.0 }, "set": { "dealUnlike": true } },
		{ "name": "The Master Key", "say": "Copies your Traps at 3× the strength.", "but": "Your other Traps work at half strength.",
			"mul": { "mimic": 3.0 }, "set": { "dealRule": 0.5 } }],
	"The Warwolf": [
		{ "name": "Hunger Without End", "say": "Every 40s, eats your weakest turret and gains double its damage.", "but": "That turret is gone.",
			"set": { "dealHunger": { "every": 40.0, "x": 2.0 } } },
		{ "name": "The Last Wolf", "say": "4× damage while you have no other turret.", "but": "Half damage while you have one.",
			"set": { "dealAlone": { "x": 4.0, "else": 0.5, "all": true } } }],
	"Twinfire Tower": [
		{ "name": "Burning at Both Ends", "say": "Fires 3× as fast. Each kill heals 5% health.", "but": "Each shot costs 1% health, down to the last bit.",
			"mul": { "sps": 3.0 }, "set": { "dealBothEnds": { "shot": 0.01, "kill": 0.05 } } },
		{ "name": "Twin Suns of Judgement", "say": "6× damage to elites and bosses.", "but": "Half damage to all others.",
			"set": { "dealBig": 6.0, "dealSmall": 0.5 } }],
	"The Crucible": [
		{ "name": "Swordmelter", "say": "Every 20s, melts an equip from your hand: +50% damage, no limit.", "but": "That equip is gone for the siege.",
			"set": { "dealMelts": 0.5 } },
		{ "name": "The Boiling Over", "say": "Every 20s, covers the whole road for 5s.", "but": "Half damage the rest of the time.",
			"set": { "dealFlood": true, "dealBeat": { "on": 5.0, "off": 15.0, "rate": 1.0, "rest": 0.5 } } }],
	"The Undying Forge": [
		{ "name": "Forge of Broken Swords", "say": "Turrets with an equip get 3× the bonus.", "but": "Turrets without one get nothing.",
			"set": { "dealArmed": 3.0 } },
		{ "name": "The Bleeding Anvil", "say": "Each life lost: +15% damage for all turrets, for the siege.",
			"but": "Gives 3 ◆ less each time.", "no": ["Every 40s"],
			"set": { "dealBledAll": 0.15 }, "add": { "evoMana": -3.0 } }],
	"The Second Sun": [
		{ "name": "The Black Sun", "say": "Heat climbs without limit.", "but": "Falls to zero after 5s without a target.",
			"set": { "dealSun": { "secs": 40.0, "cold": 5.0 } } },
		{ "name": "The Last Day", "say": "Every 10s, every enemy on the map gets Burn 5.", "but": "Your turrets can't be healed.",
			"set": { "dealDay": { "every": 10.0, "on": { "burn": 5.0 } }, "dealNoHeal": true } }],
	# ---------------- Thornmarch ----------------
	"Bramble Post": [
		{ "name": "The Red Briar", "say": "Each life lost: 3 Growth.", "but": "Grows half as fast over time.",
			"set": { "dealBledGrow": 3.0, "dealGrowX": 0.5 } },
		{ "name": "Thorn-Crowned", "say": "The best equip counts three times.", "but": "Takes no other equip.", "set": { "dealHermit": 3.0 } }],
	"Stone Sling": [
		{ "name": "The Reckless Arm", "say": "Every 20s, throws your most expensive card: 1 Growth for each ◆ of its cost.",
			"but": "That card goes to the discard pile.",
			"set": { "dealThrows": 1.0 } },
		{ "name": "Kingbreaker", "say": "6× damage to elites and bosses.", "but": "Half damage to all others.",
			"set": { "dealBig": 6.0, "dealSmall": 0.5 } }],
	"Thistle Spitter": [
		{ "name": "The Choking Field", "say": "Thorn patches stay for the siege.", "but": "Shots deal half damage.",
			"set": { "dealStays": true, "dealX": 0.5 } },
		{ "name": "Death of a Thousand Needles", "say": "3× damage, and thorn patches along the whole road when destroyed.",
			"but": "The first hit destroys the turret.",
			"mul": { "dmg": 3.0 }, "set": { "dealGlass": true, "dealNeedles": 4.0 } }],
	"Warden Oak": [
		{ "name": "The Walking Oak", "say": "Walks to the enemy closest to the gate and fights there, for double damage.",
			"but": "You no longer choose where.",
			"mul": { "dmg": 2.0 }, "set": { "dealWalk": "front" } },
		{ "name": "Rootbound", "say": "Takes all new Growth of your other turrets, tripled.", "but": "They stop Growing.", "set": { "dealRoots": 3.0 } }],
	"Scythe Wheel": [
		{ "name": "The Grim Dance", "say": "+20% damage for each enemy in range, no limit.", "but": "Half damage against one alone.",
			"set": { "dealCrowd": { "each": 0.2, "few": 2.0, "x": 0.5 } } },
		{ "name": "The Rolling Reaper", "say": "Rolls up and down the road and cuts everyone in range, for double damage.",
			"but": "You no longer choose where.",
			"mul": { "dmg": 2.0 }, "set": { "dealWalk": "road" } }],
	"Elder Hedge": [
		{ "name": "Martyr of the Wood", "say": "Gives every hit back 5×, to everyone in range.", "but": "Can't be healed.",
			"set": { "dealBack": 5.0, "dealScar": true } },
		{ "name": "The Swallowing Hedge", "say": "Every enemy in range stops here, not only 5.", "but": "Each hits twice as hard.",
			"set": { "stopN": 999.0, "dealTakes": 2.0 } }],
	"Rootwork Mortar": [
		{ "name": "Seed of Ruin", "say": "One shot deals 6× damage and covers the whole range in thorn patches.", "but": "Fires only every 8s.",
			"mul": { "dmg": 6.0 }, "set": { "dealWide": true, "dealEvery": 8.0 } },
		{ "name": "The Strangling Spring", "say": "Each spell you play: 3 Growth.", "but": "No longer Grows over time.",
			"set": { "dealSpellGrow": 3.0, "dealGrowX": 0.0 } }],
	"Thorn Hedge": [
		{ "name": "Hedge of Bones", "say": "Each enemy that dies climbing: 1 Growth, no limit.", "but": "No longer Grows over time.",
			"set": { "dealBones": 1.0, "dealGrowX": 0.0 } },
		{ "name": "The Closing Thorns", "say": "Every 20s, nobody gets through for 5s, and climbing hurts 4×.", "but": "Then 5s with no damage at all.",
			"set": { "dealShuts": { "every": 20.0, "secs": 5.0, "x": 4.0 } } }],
	"Snare Pit": [
		{ "name": "The Patient Jaw", "say": "Every 4s with nobody in range make the next Burst 2× stronger, up to 10×.",
			"but": "Half damage without waiting.",
			"set": { "dealPatience": { "secs": 4.0, "x": 2.0, "most": 10.0, "else": 0.5 } } },
		{ "name": "Mark of the Hunt", "say": "6× damage to elites and bosses.", "but": "Half damage to all others.",
			"set": { "dealBig": 6.0, "dealSmall": 0.5 } }],
	"Bramble Bank": [
		{ "name": "The Wandering Mire", "say": "Creeps along the road to the biggest crowd, with 50% more damage.", "but": "You no longer choose where.",
			"set": { "dealWalk": "crowd", "dealX": 1.5 } },
		{ "name": "Harvest of Thorns", "say": "Every 20s, tears out all Thorns in range for 5× damage.", "but": "Those enemies lose their Thorns.",
			"set": { "dealReaps": 5.0 } }],
	"Tithe Barn": [
		{ "name": "The Final Tithe", "say": "Every 30s, also +1 ◆ for each of yours that Grows.", "but": "Each of those loses 1 Growth.",
			"set": { "dealTithe": 1.0 } },
		{ "name": "Law of the Harvest King", "say": "Turrets that Grow deal double damage.", "but": "All other turrets deal half.",
			"set": { "dealLaw": { "x": 2.0, "else": 0.5 } } }],
	"Seed Vault": [
		{ "name": "The Immortal Orchard", "say": "Lost turrets come back in 5s, with their levels and equips.",
			"but": "Each return costs 1 life.", "no": ["When played", "In "],
			"set": { "seedVault": null, "dealReturns": 5.0 } },
		{ "name": "Dead Man's Harvest", "say": "A turret that falls takes everyone in its range along: 20s of its damage at once.",
			"but": "All turrets have half health.",
			"set": { "dealHarvest": 20.0, "dealFrail": 0.5 } }],
	"Windmill Battery": [
		{ "name": "The Mad Mill", "say": "Draw 1 every 8s.", "but": "Cards drawn this way are discarded unless played within 10s.", "no": ["Every 30s"],
			"set": { "drawS": 8.0, "dealMill": 10.0 } },
		{ "name": "Mill on the Dead Hill", "say": "3× damage while no other turret is in range.", "but": "Half damage while one is.",
			"set": { "dealAlone": { "x": 3.0, "else": 0.5 } } }],
	"The Old Barrow": [
		{ "name": "The Restless Dead", "say": "Enemies that die in range rise and fight for you for 10s.",
			"but": "Their deaths count for only half a Growth.", "no": ["Each enemy"],
			"set": { "dealRisen": 10.0, "feed": 0.5 } },
		{ "name": "Grave of Giants", "say": "An elite that dies in range is 25 Growth, a boss 100.",
			"but": "Other enemies are no Growth.", "no": ["Each enemy"],
			"set": { "dealGiants": { "elite": 25.0, "boss": 100.0 }, "feed": 0.0 } }],
	"Mother Oak": [
		{ "name": "Blood of the Mother", "say": "Each life lost: 3 Growth for all your turrets.", "but": "Gives no other Growth.",
			"set": { "dealBledAllGrow": 3.0, "oak": 0.0 } },
		{ "name": "The Evergreen Crown", "say": "When a turret falls, all its Growth goes to each of the others.", "but": "Your turrets can't be healed.",
			"set": { "dealEvergreen": true, "dealNoHeal": true } }],
	"Twin Oak": [
		{ "name": "The Sundered Oak", "say": "A second Twin Oak with the same levels stands on the closest empty pad.", "but": "When one falls, both fall.",
			"set": { "dealSunder": true } },
		{ "name": "The Old Oath", "say": "The best equip counts three times.", "but": "Takes no other equip.", "set": { "dealHermit": 3.0 } }],
	"The Deep Thicket": [
		{ "name": "The Endless Maze", "say": "Every enemy has to walk through twice.", "but": "They come out 20% faster.", "set": { "dealMaze": 1.2 } },
		{ "name": "Den of the Beast", "say": "Every 12s, the beast hits the strongest enemy in range for 30s of damage at once.",
			"but": "All others take half damage.",
			"set": { "dealDen": { "every": 12.0, "secs": 30.0 }, "dealX": 0.5 } }],
	"The Elder Grove": [
		{ "name": "Grove of the Quiet Gods", "say": "The damage bonus is 3× as big.", "but": "Gone for 10s after each spell.",
			"mul": { "allDmg": 3.0 }, "set": { "dealQuiet": 10.0 } },
		{ "name": "The Endless Moot", "say": "Draw 2 every 15s.", "but": "Cards drawn this way cost 1 more.", "no": ["Every 40s"],
			"set": { "evoDraw": null, "dealMoot": { "every": 15.0, "n": 2.0, "dearer": 1.0 } } }],
	"The World Root": [
		{ "name": "Root of All Kings", "say": "All your other turrets get 3× its growth bonus.", "but": "The World Root stops shooting.",
			"mul": { "share": 3.0 }, "set": { "dealMute": true } },
		{ "name": "The Deepest Root", "say": "Strikes the strongest enemy anywhere on the map, for 24× damage.", "but": "Only every 8s.",
			"mul": { "dmg": 24.0 }, "set": { "range": 99.0, "dealToughest": true, "dealEvery": 8.0 } }],
	# ---------------- Coldharrow ----------------
	"Snow Mortar": [
		{ "name": "The Long Avalanche", "say": "One shot freezes everyone in the Splash at once, for 6× damage.", "but": "Fires only every 8s.",
			"mul": { "dmg": 6.0 }, "set": { "dealIce": true, "dealEvery": 8.0 } },
		{ "name": "Winter's Grudge", "say": "+30% damage for each frozen enemy on the map.", "but": "Half damage while none is frozen.",
			"set": { "dealFrozen": { "each": 0.3, "else": 0.5 } } }],
	"Pick Thrower": [
		{ "name": "Gold Fever", "say": "Each shot spends 1 Affinity and deals 8× damage.", "but": "Half damage without Affinity.",
			"set": { "dealSpends": { "x": 8.0, "else": 0.5 } } },
		{ "name": "The Miser King", "say": "The speed for each Affinity is 3× as big.", "but": "Your Affinity can't be spent.",
			"mul": { "affRate": 3.0 }, "set": { "dealMiser": true } }],
	"Assay Tower": [
		{ "name": "The Final Audit", "say": "Every 20s, spends all your Affinity again: +1 level for every 5.", "but": "You can't save Affinity.",
			"set": { "dealAudit": 5.0 } },
		{ "name": "Fool's Gold", "say": "3× damage.", "but": "The first hit destroys the turret.", "mul": { "dmg": 3.0 }, "set": { "dealGlass": true } }],
	"Winding Engine": [
		{ "name": "The Great Reel", "say": "Pulls every enemy on the map.", "but": "Only every 24s, for 10 Affinity.", "no": ["Every 12s", "Every 9s"],
			"set": { "winch": { "every": 24.0, "n": 10.0 }, "dealAll": true } },
		{ "name": "Noose of the Mountain", "say": "Pulls elites and bosses twice as far and deals them 6× damage.",
			"but": "Half damage to all others, and no pull.",
			"set": { "dealBig": 6.0, "dealSmall": 0.5, "dealNoose": 2.0 } }],
	"Frost Lance": [
		{ "name": "Winter's Executioner", "say": "Kills any frozen enemy but a boss with one shot. 6× damage to all others.", "but": "Fires only every 8s.",
			"mul": { "dmg": 6.0 }, "set": { "dealExecutes": true, "dealEvery": 8.0 } },
		{ "name": "The Pale Rider", "say": "Rides the road from one frozen enemy to the next, for 3× damage.", "but": "You no longer choose where.",
			"mul": { "dmg": 3.0 }, "set": { "dealWalk": "ice" } }],
	"Blast Crew": [
		{ "name": "One Last Charge", "say": "5× damage, and +100% for each enemy hit by the same shot.", "but": "Fires only every 8s.",
			"mul": { "dmg": 5.0 }, "set": { "perHit": 1.0, "dealEvery": 8.0 } },
		{ "name": "Nobody Comes Home", "say": "3× damage, and 10 shots at once on everyone in range when destroyed.",
			"but": "The first hit destroys the turret.",
			"mul": { "dmg": 3.0 }, "set": { "dealGlass": true, "dealLastShots": 10.0 } }],
	"Motherlode": [
		{ "name": "The Deep Greed", "say": "Each Affinity spent counts three times.", "but": "You hold 10 Affinity at most.",
			"mul": { "lode": 3.0 }, "set": { "dealAffMost": 10.0 } },
		{ "name": "When the Mountain Falls", "say": "Every 20s, every enemy takes the damage of 10 shots.", "but": "Fires half as fast.",
			"mul": { "sps": 0.5 }, "set": { "dealQuake": 10.0 } }],
	"Donkey Engine": [
		{ "name": "The Devil's Mule", "say": "Trots along the road, and every enemy that dies in range is +1 Affinity.",
			"but": "You no longer choose where.", "no": ["Every "],
			"set": { "tollEvery": 1.0, "dealWalk": "road" } },
		{ "name": "The Stubborn King", "say": "3× damage while no other turret is in range.", "but": "Half damage while one is.",
			"set": { "dealAlone": { "x": 3.0, "else": 0.5 } } }],
	"Ice Sheet": [
		{ "name": "Thin Ice", "say": "With 8 enemies in range the ice breaks: they lose half their health, bosses 10%.", "but": "Then no ice for 6s.",
			"set": { "dealClose": { "part": 0.5, "boss": 0.1, "every": 0.0, "rest": 6.0, "few": 8.0 } } },
		{ "name": "The Cruel Mirror", "say": "Frozen enemies in range take 3× damage from everything.",
			"but": "Those that aren't frozen take none from this Trap.",
			"set": { "dealMirror": 3.0 } }],
	"Powder Store": [
		{ "name": "The Held Breath", "say": "Saves up every blast. Your next spell sets them all off, doubled.", "but": "Never goes off alone.",
			"set": { "dealHolds": 2.0 } },
		{ "name": "Widow's Powder", "say": "Each life lost: +20% damage for the siege.", "but": "Starts at half damage.",
			"set": { "dealBled": 0.2, "dealX": 0.5 } }],
	"Twin Pump": [
		{ "name": "The Greedy Pump", "say": "Up to 5 more Bursts at once, for 2 Affinity each.", "but": "Half damage below 10 Affinity.",
			"set": { "dealPumps": { "n": 5.0, "least": 10.0, "else": 0.5 } } },
		{ "name": "The Deep Sleeper", "say": "Bursts every second for 10s.", "but": "Then sleeps for 5s.",
			"set": { "burstEvery": 1.0, "dealBeat": { "on": 10.0, "off": 5.0, "rate": 1.0, "rest": 0.0 } } }],
	"Open Shaft": [
		{ "name": "The Price of Passage", "say": "Each fall: all your turrets deal +5% damage for the siege, no limit.",
			"but": "Those that fell come back 25% faster.",
			"set": { "dealPassage": { "each": 0.05, "faster": 1.25 } } },
		{ "name": "Grave of Kings", "say": "Elites that fall are gone for good, and bosses take 6× damage.", "but": "Other enemies no longer fall.",
			"set": { "dealKings": 6.0 } }],
	"Ice House": [
		{ "name": "House of All Winters", "say": "Cards of other elements cost 1 less.", "but": "Water cards cost 1 more.", "set": { "dealHouse": 1.0 } },
		{ "name": "The Threefold Throne", "say": "All turrets deal double damage while you played 3 elements in the last 20s.",
			"but": "20% less damage otherwise.",
			"set": { "dealThrone": { "n": 3.0, "x": 2.0, "else": 0.8 } } }],
	"Strongroom": [
		{ "name": "The Sealed Vault", "say": "Affinity you hold counts 4×.", "but": "Affinity you have spent no longer counts.",
			"set": { "dealHeld": 4.0, "dealSpent": 0.0 } },
		{ "name": "Ransom of the Slain", "say": "Each life lost: +10 Affinity.", "but": "Affinity you have spent counts half.",
			"set": { "dealBledGain": 10.0, "dealSpent": 0.5 } }],
	"Company Store": [
		{ "name": "The Last Payday", "say": "The store takes half the Affinity for each ◆.", "but": "Crystals fill half as fast.",
			"mul": { "store": 0.5 }, "set": { "dealFill": 0.5 } },
		{ "name": "The Red Ledger", "say": "When you are short of ◆, 1 life pays for 3 ◆.", "but": "Those lives can't be healed.",
			"set": { "dealLedger": 3.0 } }],
}
