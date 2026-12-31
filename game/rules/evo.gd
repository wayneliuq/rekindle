class_name Evo
## Evolutions: at level 5 a turret, Trap or Monument takes one of two forms, for as long as it stands. A form is a card of its own
## (a token, never in a deck): its base card with some effects changed. The building keeps its base card's name in card.sprout.
## A form: name; say = what it changes; set, mul and add change numbers of the card's effect, plus adds statuses to the ones it
## has. The words that begin with "evo" work on any card; data/effect_words.json says what each does.

static var at := 5.0  ## the level a building evolves at; a simulation can change it

const FORMS := {
	# ---------------- Water turrets ----------------
	"Tide Bell": [
		{ "name": "Dreadknell", "say": "Each ring also inflicts Stun 1.5s.", "plus": { "bellOn": { "stun": 3.0 } } },
		{ "name": "Song of Ruin", "say": "The damage bonus against Dragged enemies is 3× as big.", "mul": { "bellBonus": 3.0 } }],
	"Water Cannon": [
		{ "name": "Dreadnought", "say": "Shots Pierce 5 instead of Splash, for 25% more damage.", "set": { "hit": "pierce", "pierce": 5.0 }, "mul": { "dmg": 1.25 } },
		{ "name": "Abyssal Howitzer", "say": "Shots inflict 1 more Soak, and Drag 1.", "plus": { "on": { "soak": 1.0, "drag": 1.0 } } }],
	"Lock Keeper": [
		{ "name": "Juggernaut", "say": "3× health. Enemies attack this turret first, and get Drag 2 when they do.", "set": { "taunt": true, "strikeOn": { "drag": 2.0 } }, "mul": { "hpMult": 3.0 } },
		{ "name": "Mastermind", "say": "Every 40s: Draw 1.", "set": { "drawEvery": 2.0 } }],
	"Reef Turret": [
		{ "name": "Coral Tyrant", "say": "80% more damage from Affinity.", "mul": { "perAff": 1.8 } },
		{ "name": "Razor Atoll", "say": "Each shot hits every enemy in range, for 40% less damage.", "set": { "hit": "multi", "multi": 99.0 }, "mul": { "dmg": 0.6, "perAff": 0.6 } }],
	"Leviathan Ballista": [
		{ "name": "Godspear", "say": "70% more damage.", "mul": { "dmg": 1.7 } },
		{ "name": "Abysswalker", "say": "Fires 30% faster. Shots inflict 2 more Soak.", "mul": { "sps": 1.3 }, "plus": { "on": { "soak": 2.0 } } }],
	"The Great Fountain": [
		{ "name": "The Weeping God", "say": "Every 20s: +3 Affinity.", "set": { "evoAff": 3.0 } },
		{ "name": "Heavenfall", "say": "Shots Splash, for 20% less damage.", "set": { "hit": "splash" }, "mul": { "perAff": 0.8 } }],
	# ---------------- Neutral turrets ----------------
	"Archer Loft": [
		{ "name": "Widowmaker", "say": "+2 range. Fires half as often, but shots deal 2.2× damage and Pierce 3.", "set": { "hit": "pierce", "pierce": 3.0 }, "mul": { "dmg": 2.2, "sps": 0.5 }, "add": { "range": 2.0 } },
		{ "name": "Murder of Crows", "say": "Each shot hits 3 enemies, for 40% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.6 } }],
	"Trebuchet": [
		{ "name": "Worldbreaker", "say": "50% more damage.", "mul": { "dmg": 1.5 } },
		{ "name": "Skyfall", "say": "Shots also inflict Stun 1s.", "plus": { "on": { "stun": 2.0 } } }],
	"Arbalest Nest": [
		{ "name": "Hydra", "say": "Hits 3 more enemies with each shot.", "add": { "multi": 3.0 } },
		{ "name": "Headsman", "say": "Hits 1 fewer enemy with each shot, for 2.5× damage.", "mul": { "dmg": 2.5 }, "add": { "multi": -1.0 } }],
	"The Warwolf": [
		{ "name": "Ragnarok", "say": "Shots also inflict Stun 1.5s and Burn 4.", "plus": { "on": { "stun": 3.0, "burn": 4.0 } } },
		{ "name": "Fenrir Unchained", "say": "Fires twice as fast, for 25% less damage.", "mul": { "sps": 2.0, "dmg": 0.75 } }],
	"Windmill Battery": [
		{ "name": "Tempest", "say": "Each shot hits 3 enemies.", "set": { "hit": "multi", "multi": 3.0 } },
		{ "name": "Lord of the Four Winds", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } }],
	# ---------------- Fire turrets ----------------
	"Brazier Tower": [
		{ "name": "Hellmouth", "say": "Each shot hits every enemy in range, for 60% less damage.", "set": { "hit": "multi", "multi": 99.0 }, "mul": { "dmg": 0.4 } },
		{ "name": "Soulburner", "say": "Deals more damage for each Burn stack on the target.", "set": { "perBurn": 14.0 } }],
	"Furnace Mortar": [
		{ "name": "Magmaheart", "say": "Shots inflict 2 more Burn.", "plus": { "on": { "burn": 2.0 } } },
		{ "name": "Cinderfall", "say": "Fires twice as fast, for 30% less damage.", "mul": { "sps": 2.0, "dmg": 0.7 } }],
	"Sunspire": [
		{ "name": "Annihilator", "say": "Shots Pierce all, for 20% less damage.", "set": { "hit": "pierce", "pierce": 99.0 }, "mul": { "dmg": 0.8 } },
		{ "name": "Dawnbringer", "say": "Shots also inflict Burn 5.", "plus": { "on": { "burn": 5.0 } } }],
	"Bellows": [
		{ "name": "Warforge", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Firedrake", "say": "Shots deal double damage, Splash and inflict Burn 2.", "set": { "hit": "splash" }, "mul": { "dmg": 2.0 }, "plus": { "on": { "burn": 2.0 } } }],
	"Pyre Engine": [
		{ "name": "Cremator", "say": "Double damage from Burn stacks.", "mul": { "perBurn": 2.0 } },
		{ "name": "Corpsefire", "say": "Shots Splash and inflict Burn 2.", "set": { "hit": "splash" }, "plus": { "on": { "burn": 2.0 } } }],
	"Sun Colossus": [
		{ "name": "Armageddon", "say": "Shots have a 70% bigger Splash and deal 25% more damage.", "set": { "hit": "bigsplash" }, "mul": { "dmg": 1.25 } },
		{ "name": "Ashen Emperor", "say": "Double health. Enemies attack this turret first, and get Burn 6 when they do.", "set": { "taunt": true, "strikeOn": { "burn": 6.0 } }, "mul": { "hpMult": 2.0 } }],
	"Glass Obelisk": [
		{ "name": "Total Eclipse", "say": "20% more damage. Shots inflict 3 more Burn.", "mul": { "allIn": 1.2 }, "plus": { "on": { "burn": 3.0 } } },
		{ "name": "Ray of Oblivion", "say": "50% more damage.", "mul": { "allIn": 1.5 } }],
	# ---------------- Earth turrets ----------------
	"Bramble Post": [
		{ "name": "Thornlash", "say": "Each shot hits 3 enemies, for 40% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.6 } },
		{ "name": "Bloodthorn", "say": "Double damage to Thorned enemies.", "add": { "vsThorned": 1.0 } }],
	"Stone Sling": [
		{ "name": "Goliath", "say": "Shots have a 70% bigger Splash and deal 25% more damage.", "set": { "hit": "bigsplash" }, "mul": { "dmg": 1.25 } },
		{ "name": "Skullcracker", "say": "Shots also inflict Stun 0.5s.", "plus": { "on": { "stun": 1.0 } } }],
	"Scythe Wheel": [
		{ "name": "Embrace of Death", "say": "+1 range.", "add": { "range": 1.0 } },
		{ "name": "Wheel of Torment", "say": "40% more damage. Shots also inflict Thorns 2.", "mul": { "dmg": 1.4 }, "plus": { "on": { "thorns": 2.0 } } }],
	"Elder Hedge": [
		{ "name": "Forest's Fury", "say": "Shots Splash, for double damage.", "set": { "hit": "splash" }, "mul": { "dmg": 2.0 } },
		{ "name": "Strangler King", "say": "50% more health. Enemies that attack this turret get 5 more Thorns, and Drag 3.", "mul": { "hpMult": 1.5 }, "plus": { "strikeOn": { "thorns": 5.0, "drag": 3.0 } } }],
	"Rootwork Mortar": [
		{ "name": "Blightfall", "say": "Shots also inflict Thorns 3 and Drag 2.", "plus": { "on": { "thorns": 3.0, "drag": 2.0 } } },
		{ "name": "Mountainslayer", "say": "60% more damage.", "mul": { "dmg": 1.6 } }],
	"Thistle Spitter": [
		{ "name": "Venomspire", "say": "Shots also inflict Thorns 2.", "plus": { "on": { "thorns": 2.0 } } },
		{ "name": "Needlestorm", "say": "Each shot hits 3 enemies, for 25% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.75 } }],
	"Warden Oak": [
		{ "name": "Yggdrasil", "say": "Double health. Enemies attack this turret first, and get 2 more Thorns.", "set": { "taunt": true }, "mul": { "hpMult": 2.0 }, "plus": { "strikeOn": { "thorns": 2.0 } } },
		{ "name": "Wrath of the Wild", "say": "Shots have a 70% bigger Splash and deal 25% more damage.", "set": { "hit": "bigsplash" }, "mul": { "dmg": 1.25 } }],
	# ---------------- Traps ----------------
	"Moat": [
		{ "name": "The Devourer", "say": "Its damage, Drag and Soak are 50% stronger.", "set": { "evoPow": 1.5 } },
		{ "name": "World Serpent", "say": "+2 range.", "set": { "evoReach": 2.0 } }],
	"Floodgate": [
		{ "name": "Cataclysm", "say": "75% more damage.", "set": { "evoPow": 1.75 } },
		{ "name": "Jaws of the Sea", "say": "Also inflicts Drag 3 and Soak 2.", "set": { "evoOn": { "drag": 3.0, "soak": 2.0 } } }],
	"Drowned Bastion": [
		{ "name": "Sunken Throne", "say": "The Shield is 50% bigger.", "mul": { "bastionPct": 1.5 } },
		{ "name": "Shipbreaker", "say": "Climbing enemies also get Soak 2.", "set": { "evoOn": { "soak": 2.0 } } }],
	"Stone Wall": [
		{ "name": "Titan's Aegis", "say": "The Shield is twice as big.", "mul": { "quarry": 2.0 } },
		{ "name": "Wall of Blades", "say": "Climbing enemies also get Thorns 3, and take 50% more damage.", "set": { "evoOn": { "thorns": 3.0 }, "evoDps": 1.5 } }],
	"Spike Pit": [
		{ "name": "Kingslayer", "say": "30% more damage, and bosses take double on top.", "mul": { "spikes": 1.3, "spikesBoss": 2.0 } },
		{ "name": "Bonegrinder", "say": "Also inflicts Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Harpoon Pit": [
		{ "name": "Beastslayer", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "Chains of Damnation", "say": "Also inflicts Stun 2s and Drag 4.", "set": { "evoOn": { "stun": 4.0, "drag": 4.0 } } }],
	"Fire Trench": [
		{ "name": "Hellgate", "say": "Burn is 60% stronger.", "set": { "evoPow": 1.6 } },
		{ "name": "The Burning Mile", "say": "Enemies in range also get Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Cinder Trap": [
		{ "name": "Pandemonium", "say": "Burn is 75% stronger.", "set": { "evoPow": 1.75 } },
		{ "name": "Brimstone", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } }],
	"Thorn Hedge": [
		{ "name": "Nightmare Thicket", "say": "Climbing enemies get 4 more Thorns.", "set": { "evoOn": { "thorns": 4.0 } } },
		{ "name": "Ironwood Rampart", "say": "+3 lives while the Trap is active.", "set": { "wall": 0.5 } }],
	"Snare Pit": [
		{ "name": "Hangman's Noose", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } },
		{ "name": "The Broodmother", "say": "50% more damage. Enemies hit leave a thorn patch when they die.", "set": { "evoOn": { "seeded": 1.0 } }, "mul": { "spikes": 1.5 } }],
	"Bramble Bank": [
		{ "name": "Garden of Knives", "say": "Enemies in range get 3 more Thorns.", "set": { "evoOn": { "thorns": 3.0 } } },
		{ "name": "Gravemire", "say": "Enemies in range get 3 more Drag.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Caldera": [
		{ "name": "Extinction", "say": "60% more damage.", "mul": { "caldera": 1.6 } },
		{ "name": "The Sleeping God", "say": "Keeps half of the collected stacks after each Burst.", "set": { "heapKeep": 0.5 } }],
	"Linchpin": [
		{ "name": "The Grand Design", "say": "The copied effects are 40% stronger.", "set": { "evoPow": 1.4 } },
		{ "name": "Hand of the Architect", "say": "The copied effects reach 2 further.", "set": { "evoReach": 2.0 } }],
	"The Old Barrow": [
		{ "name": "King Under the Hill", "say": "Enemies in range also get Drag 3 and Thorns 3.", "set": { "evoOn": { "drag": 3.0, "thorns": 3.0 } } },
		{ "name": "Mound of a Thousand Swords", "say": "60% more damage.", "set": { "evoDps": 1.6 } }],
	# ---------------- Monuments ----------------
	"Moonwheel": [
		{ "name": "The Blood Moon", "say": "Every 20s: +4 Affinity.", "set": { "evoAff": 4.0 } },
		{ "name": "The Drowned Moon", "say": "Each Water Surge: every enemy gets Soak 2 and Drag 2.", "plus": { "swellOn": { "soak": 2.0, "drag": 2.0 } } }],
	"Mother Oak": [
		{ "name": "The Worldroot", "say": "50% more growth.", "mul": { "oak": 1.5 } },
		{ "name": "Heart of the Elder Wood", "say": "Every 20s: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Cistern": [
		{ "name": "Bottomless Grail", "say": "Each Surge gives +2 ◆ more.", "add": { "cisternMana": 2.0 } },
		{ "name": "Skydrinker", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Watch Fire": [
		{ "name": "Dragon's Eye", "say": "Reaches every turret on the map.", "set": { "watchReach": 100.0 } },
		{ "name": "Hellbrand", "say": "The damage bonus is 50% bigger.", "mul": { "watchPct": 1.5 } }],
	"Mana Well": [
		{ "name": "Font of Eternity", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Well of Souls", "say": "Every 20s: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Royal Banner": [
		{ "name": "Warlord's Standard", "say": "The damage bonus is 40% bigger.", "mul": { "banner": 1.4 } },
		{ "name": "Tribute of Kings", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Ember Vault": [
		{ "name": "Dragonhoard", "say": "+1 more to your maximum ◆ for each level.", "add": { "vault": 1.0 } },
		{ "name": "Treasury of the Damned", "say": "Every 20s: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Sun Altar": [
		{ "name": "Altar of Sacrifice", "say": "Stoke 4.5×.", "set": { "stokeX": 4.5 } },
		{ "name": "Bloodfire Shrine", "say": "Stokes your next 2 cards instead of 1.", "set": { "stokeN": 2.0 } }],
	"Tithe Barn": [
		{ "name": "The Reaping", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Bounty of the Old Gods", "say": "Every 20s, your turrets that Grow grow 1 more time.", "set": { "evoGrow": 1.0 } }],
	"Seed Vault": [
		{ "name": "Cradle of Giants", "say": "Every 20s, your turrets that Grow grow 1 more time.", "set": { "evoGrow": 1.0 } },
		{ "name": "Elderroot Sanctum", "say": "Turrets in range take 40% less damage.", "set": { "mantlet": 0.4 } }],
	# ---------------- Coldharrow ----------------
	"Snow Mortar": [
		{ "name": "White Death", "say": "Fires twice as fast, for 30% less damage.", "mul": { "sps": 2.0, "dmg": 0.7 } },
		{ "name": "Glacierfall", "say": "Frozen enemies take triple damage.", "set": { "vsFrozen": 3.0 } }],
	"Pick Thrower": [
		{ "name": "Storm of a Thousand Picks", "say": "Each shot hits 3 enemies, for 40% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.6 } },
		{ "name": "Vein Reaper", "say": "Every 20s: +2 Affinity.", "set": { "evoAff": 2.0 } }],
	"Assay Tower": [
		{ "name": "Judge of Souls", "say": "70% more damage.", "mul": { "dmg": 1.7 } },
		{ "name": "The Golden Scale", "say": "Every 20s: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Winding Engine": [
		{ "name": "Hoist of the Damned", "say": "The pull also inflicts Stun 2s.", "plus": { "winchOn": { "stun": 4.0 } } },
		{ "name": "Chainbreaker Colossus", "say": "3× damage.", "mul": { "dmg": 3.0 } }],
	"Frost Lance": [
		{ "name": "Spear of the Long Night", "say": "Shots Pierce all.", "set": { "hit": "pierce", "pierce": 99.0 } },
		{ "name": "Icebreaker", "say": "Frozen enemies take twice as much again.", "mul": { "vsFrozen": 2.0 } }],
	"Blast Crew": [
		{ "name": "Doomsday Shift", "say": "The bonus for each enemy is twice as big.", "mul": { "perHit": 2.0 } },
		{ "name": "Mountainbreaker", "say": "Shots also inflict Stun 1s.", "plus": { "on": { "stun": 2.0 } } }],
	"Motherlode": [
		{ "name": "Heart of the Mountain", "say": "The bonus for each Affinity is 50% bigger.", "mul": { "lode": 1.5 } },
		{ "name": "Worldvein", "say": "+2 range. Fires 30% faster.", "add": { "range": 2.0 }, "mul": { "sps": 1.3 } }],
	"Donkey Engine": [
		{ "name": "The Iron Mule", "say": "+1 Affinity more each time.", "set": { "donkeyN": 2.0 } },
		{ "name": "Old Thunderhoof", "say": "2.5× damage. Shots Splash.", "set": { "hit": "splash" }, "mul": { "dmg": 2.5 } }],
	"Ice Sheet": [
		{ "name": "The Black Mirror", "say": "Enemies in range also get Soak 2.", "set": { "evoOn": { "soak": 2.0 } } },
		{ "name": "Frozen Grave", "say": "Whenever an enemy freezes in range, everyone in range takes damage.", "set": { "powder": 1000.0 } }],
	"Powder Store": [
		{ "name": "Kingdom Come", "say": "60% more damage.", "mul": { "powder": 1.6 } },
		{ "name": "Blackpowder Cathedral", "say": "Enemies in range also get Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Twin Pump": [
		{ "name": "Leviathan's Lungs", "say": "Also inflicts Soak 3.", "set": { "evoOn": { "soak": 3.0 } } },
		{ "name": "The Drowned Engine", "say": "60% more damage.", "mul": { "spikes": 1.6 } }],
	"Open Shaft": [
		{ "name": "The Bottomless", "say": "Enemies that fall keep only a quarter of their health.", "set": { "fallHp": 0.25 } },
		{ "name": "Throat of the World", "say": "Enemies that fall also start again with Drag 4 for 60s.", "set": { "fallOn": { "drag": 4.0 } } }],
	"Ice House": [
		{ "name": "The Everwinter Vault", "say": "Every 20s: +3 Affinity.", "set": { "evoAff": 3.0 } },
		{ "name": "Hall of Hollow Kings", "say": "Every 20s: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Strongroom": [
		{ "name": "The Tyrant's Ransom", "say": "The bonus is 50% bigger.", "mul": { "strong": 1.5 } },
		{ "name": "Seal of the Mountain King", "say": "Every 20s: +3 Affinity.", "set": { "evoAff": 3.0 } }],
	"Company Store": [
		{ "name": "The Iron Ledger", "say": "You pay a quarter less Affinity.", "mul": { "store": 0.75 } },
		{ "name": "Debt of Souls", "say": "Every 20s: Draw 1.", "set": { "evoDraw": 1.0 } }],
	# ---------------- what fusion makes ----------------
	"Confluence": [
		{ "name": "Torrentlord", "say": "60% more damage.", "mul": { "dmg": 1.6 } },
		{ "name": "The Thousand Rivers", "say": "Shots Pierce all.", "set": { "pierce": 99.0 } }],
	"Twinfire Tower": [
		{ "name": "Hell's Own Twins", "say": "Fires twice as fast, for 25% less damage.", "mul": { "sps": 2.0, "dmg": 0.75 } },
		{ "name": "Crown of Cinders", "say": "Shots have a 70% bigger Splash.", "set": { "hit": "bigsplash" } }],
	"Twin Oak": [
		{ "name": "Thornfather", "say": "Each shot hits 3 enemies, for 30% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.7 } },
		{ "name": "Ironwood Titan", "say": "60% more damage.", "mul": { "dmg": 1.6 } }],
	"The Undertide": [
		{ "name": "The Devouring Sea", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "Grip of the Deep", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } }],
	"The Crucible": [
		{ "name": "Heart of the Volcano", "say": "60% more damage.", "set": { "evoDps": 1.6 } },
		{ "name": "Godforge", "say": "Enemies in range also get Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"The Deep Thicket": [
		{ "name": "The Hungering Wild", "say": "60% more damage.", "set": { "evoDps": 1.6 } },
		{ "name": "Maze of the Lost", "say": "Enemies in range also get Drag 4.", "set": { "evoOn": { "drag": 4.0 } } }],
	"High Tide Shrine": [
		{ "name": "Throne of the Sea God", "say": "Your turrets attack 50% faster still.", "mul": { "allRate": 1.5 } },
		{ "name": "Oracle of the Drowned", "say": "Every 40s: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"The Undying Forge": [
		{ "name": "Forge of the Titans", "say": "The damage bonus is 50% bigger.", "mul": { "allDmg": 1.5 } },
		{ "name": "Ember Eternal", "say": "Every 40s: +2 ◆ more.", "add": { "evoMana": 2.0 } }],
	"The Elder Grove": [
		{ "name": "The First Forest", "say": "The damage bonus is 50% bigger.", "mul": { "allDmg": 1.5 } },
		{ "name": "Court of the Old Ones", "say": "Every 40s, your turrets that Grow grow 1 more time.", "set": { "evoGrow": 1.0 } }],
	"The Drowned King": [
		{ "name": "Lord of the Riptide", "say": "Pulls every enemy back every 6s.", "set": { "tide": 6.0 } },
		{ "name": "The Abyss Crowned", "say": "70% more damage.", "mul": { "dmg": 1.7 } }],
	"The Second Sun": [
		{ "name": "Dawn of the End", "say": "Shots have a 70% bigger Splash.", "set": { "hit": "bigsplash" } },
		{ "name": "The Sun That Hates", "say": "Shots inflict Burn 5.", "set": { "on": { "burn": 5.0 } } }],
	"The World Root": [
		{ "name": "Mother of Forests", "say": "Your other turrets get 1.5× its growth bonus.", "set": { "share": 1.5 } },
		{ "name": "Strangler of Kings", "say": "Shots inflict Thorns 4.", "set": { "on": { "thorns": 4.0 } } }],
}

## What a number is when the card's effect leaves it out.
const ELSE := { "watchPct": 2.0, "bellBonus": 0.25, "bastionPct": 0.04, "hpMult": 1.0, "spikesBoss": 1.0, "stokeX": 3.0 }

static var _base := {}
static var _deals := {}  ## the bargains among them: name -> [the card it was, its row in DealList]


static func boot() -> void:
	if _base: return
	for b in FORMS:
		for form in FORMS[b]:
			_base[form.name] = b
			Cards.RANKED[form.name] = Fire.cards.get(b, Cards.RANKED[b]).map(func(fx): return _changed(fx, form))
			Cards.FX[form.name] = Cards.RANKED[form.name][0]
			if Cards.RANK_COST.has(b): Cards.RANK_COST[form.name] = Cards.RANK_COST[b]
			for kind in [Fx.WALLS, Fx.LOW]: if kind.has(b): kind[form.name] = true
			var card: Dictionary = Cards.CARD[b].duplicate(true)
			card.merge({ "name": form.name, "token": true, "starter": false, "say": form.say }, true)
			Cards.CARD[form.name] = card
	for b in DealList.OF: for was in [b] + FORMS[b].map(func(f): return f.name): for deal in DealList.OF[b]: _bargain(b, was, deal)


## A bargain of a building in the form it has: a card of its own again, "Dreadnought: Broadside".
static func _bargain(b: String, was: String, deal: Dictionary) -> void:
	var name := deal_name(was, deal)
	_base[name] = b
	_deals[name] = [was, deal]
	Cards.RANKED[name] = (Cards.RANKED[was] if was != b else Fire.cards.get(b, Cards.RANKED[b])).map(func(fx):
		var now := _changed(fx, deal)
		# "every 8s", in the pace of its form
		if now.get("dealEvery"): now.sps = fx.sps / Cards.FX[b].sps / now.dealEvery
		return now)
	Cards.FX[name] = Cards.RANKED[name][0]
	if Cards.RANK_COST.has(b): Cards.RANK_COST[name] = Cards.RANK_COST[b]
	for kind in [Fx.WALLS, Fx.LOW]: if kind.has(b): kind[name] = true
	var card: Dictionary = Cards.CARD[was].duplicate(true)
	card.merge({ "name": name, "token": true, "starter": false, "deal": "%s %s" % [deal.say, deal.but] }, true)
	Cards.CARD[name] = card


static func deal_name(was: String, deal: Dictionary) -> String:
	return "%s: %s" % [was, deal.name]


static func is_deal(name: Variant) -> bool:
	return _deals.has(name)


## The row of DealList this name was made of.
static func deal_of(name: String) -> Dictionary:
	return _deals[name][1]


## The sentences of a card that still hold with its bargain.
static func kept(name: String, text: String) -> String:
	if not is_deal(name): return text
	var no: Array = deal_of(name).get("no", [])
	return ". ".join(Array(text.trim_suffix(".").split(". ")).filter(func(l): return not no.any(func(x): return l.begins_with(x)))) + "." if no else text


static func _changed(fx: Dictionary, form: Dictionary) -> Dictionary:
	fx = fx.duplicate(true)
	for k in form.get("set", {}): fx[k] = form.set[k]
	for k in form.get("mul", {}): fx[k] = fx.get(k, ELSE.get(k)) * form.mul[k]
	for k in form.get("add", {}): fx[k] = fx.get(k, 0.0) + form.add[k]
	for k in form.get("plus", {}):
		var on: Dictionary = fx.get(k, {}).duplicate()
		for st in form.plus[k]: on[st] = on.get(st, 0.0) + form.plus[k][st]
		fx[k] = on
	return fx


## The card a form came from; any other card is its own.
static func base(name: String) -> String:
	return _base.get(name, name)


## The building whose forms and bargains a card leads to: itself, or what its Seed becomes. "" for a card that never evolves.
static func grown(name: String) -> String:
	var of := base(name)
	if Cards.FX.get(of, {}).has("sow"): of = Cards.FX[of].sow.into
	return of if FORMS.has(of) else ""


static func is_form(name: String) -> bool:
	return _base.has(name)


## The two forms a card can take, or none (Seeds, equips and spells).
static func forms(name: String) -> Array:
	return FORMS.get(name, [])


## Is what stands there this card, whatever form it took or Seed it grew from?
static func same(on: Variant, name: String) -> bool:
	if on == null: return false
	return on.card.name == name or base(on.card.name) == name or on.card.get("sprout") == name


## The evolution a building can take now: 1 = a form, 2 = a bargain, 0 = none.
static func stage(on: Variant) -> int:
	if on == null or on.lvl < at or on.get("sowAt") != null or is_deal(on.card.name): return 0
	var name: String = on.card.name
	var form: bool = FORMS.has(name)
	if on.lvl >= Deals.at and DealList.OF.has(base(name)) and (not form or on.get("stays")): return 2
	return 1 if form else 0


## The two it chooses from: { "name": the card it becomes, "title", "say", "but": the price of a bargain }.
static func choices(on: Dictionary) -> Array:
	var was: String = on.card.name
	match stage(on):
		1: return FORMS[was].map(func(f): return { "name": f.name, "title": f.name, "say": f.say })
		2: return DealList.OF[base(was)].map(func(d): return { "name": deal_name(was, d), "title": d.name, "say": d.say, "but": d.but })
	return []


## Can this building evolve?
static func can(on: Variant) -> bool:
	return stage(on) > 0


## Does it still ask? Not once the player said "Don't evolve" to this evolution.
static func ready(on: Variant) -> bool:
	return can(on) and stage(on) > int(J.num(on.get("stays", 0.0)))


## The building on this pad stays as it is and goes on gaining levels. It can still evolve, from its page.
static func stay(s: Dictionary, pad: int) -> void:
	var on = J.nn(s.slots[pad], s.back[pad])
	if ready(on): on.stays = float(stage(on))


## The pads where a form waits to be chosen.
static func waiting(s: Dictionary) -> Array:
	var out := []
	for i in s.slots.size():
		if ready(J.nn(s.slots[i], s.back[i])): out.append(i)
	return out


## The building on this pad takes its first or second form.
static func evolve(s: Dictionary, pad: int, which: int) -> bool:
	var on = J.nn(s.slots[pad], s.back[pad])
	if s.over or not can(on): return false
	var form: Dictionary = choices(on)[which]
	var trap: bool = s.slots[pad] == null
	var walls := Board.worths(s, [on]) if trap else []
	if not on.card.get("sprout"): on.card.sprout = on.card.name
	on.card.name = form.name
	on.erase("stays")
	if is_deal(form.name): _strike(s, on, form.name)
	on.card.pow = on.card.get("pow", 1.0) * _gains(form.name)
	if trap:
		Board.rewall(s, walls)
		Mana.forts_changed(s)
	else:
		Board.rehp(s, on)
		on.hp = on.max
	Deals.settle(s)
	Ledger.note(s.led, "evolve")
	s.fx.append({ "e": "evolve", "pad": pad, "name": form.name })
	return true


## The power a form brings with it. A bargain keeps that of its form.
static func _gains(name: String) -> float:
	return 1.0 if is_deal(name) else Cards.FX[name].get("evoPow", 1.0)


## What a bargain does the moment it is made: its clock starts, and a hermit takes off all equips but the best.
static func _strike(s: Dictionary, on: Dictionary, name: String) -> void:
	on.dealT = s.t
	if Fx.of(s, name).get("dealHermit") and on.equips.size() > 1:
		on.equips = [J.sort(on.equips.duplicate(), func(a, b): return Fx.cost_n(s, b.name) * b.get("pow", 1.0) - Fx.cost_n(s, a.name) * a.get("pow", 1.0))[0]]


## Reads something as if this building had taken a form already.
static func as_form(s: Dictionary, pad: int, which: int, read: Callable) -> Variant:
	var row: Array = s.back if s.slots[pad] == null else s.slots
	var on: Dictionary = row[pad]
	var form: String = choices(on)[which].name
	row[pad] = J.mix([on, { "card": J.mix([on.card, { "name": form, "pow": on.card.get("pow", 1.0) * _gains(form) }]) }])
	var out = read.call()
	row[pad] = on
	return out


## The form autoplay takes: one or the other, so that a castle it runs shows both. Simulations set `always`.
static var always := -1
static func bot_choice(s: Dictionary, pad: int) -> int:
	return always if always >= 0 else int(J.nn(s.slots[pad], s.back[pad]).uid) % 2
