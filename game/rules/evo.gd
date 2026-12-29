class_name Evo
## Evolutions: at level 3 a turret, Trap or Monument takes one of two forms, for as long as it stands. A form is a card of its own
## (a token, never in a deck): its base card with some effects changed. The building keeps its base card's name in card.sprout, so
## its cards go back to the deck as they were.
## A form: name; say = what it changes; set, mul and add change numbers of the card's effect, plus adds statuses to the ones it
## has. The words that begin with "evo" work on any card; data/effect_words.json says what each does.

static var at := 3.0  ## the level a building evolves at; a simulation can change it

const FORMS := {
	# ---------------- Water turrets ----------------
	"Spray Tower": [
		{ "name": "Maelstrom", "say": "Shots Splash.", "set": { "hit": "splash" } },
		{ "name": "Kraken's Grasp", "say": "+2 range. Shots also inflict Drag 1.", "add": { "range": 2.0 }, "plus": { "on": { "drag": 1.0 } } }],
	"Tide Bell": [
		{ "name": "Dreadknell", "say": "Each ring also inflicts Stun 1.5s.", "plus": { "bellOn": { "stun": 3.0 } } },
		{ "name": "Song of Ruin", "say": "The damage bonus against Dragged enemies is 3× as big.", "mul": { "bellBonus": 3.0 } }],
	"Water Cannon": [
		{ "name": "Dreadnought", "say": "Shots Pierce 5 instead of Splash, for 25% more damage.", "set": { "hit": "pierce", "pierce": 5.0 }, "mul": { "dmg": 1.25 } },
		{ "name": "Abyssal Howitzer", "say": "Shots inflict 1 more Soak, and Drag 1.", "plus": { "on": { "soak": 1.0, "drag": 1.0 } } }],
	"Lock Keeper": [
		{ "name": "Juggernaut", "say": "3× health. Enemies attack this turret first, and get Drag 2 when they do.", "set": { "taunt": true, "strikeOn": { "drag": 2.0 } }, "mul": { "hpMult": 3.0 } },
		{ "name": "Mastermind", "say": "Every 2 waves: Draw 1.", "set": { "drawEvery": 2.0 } }],
	"Reef Turret": [
		{ "name": "Coral Tyrant", "say": "80% more damage from Affinity.", "mul": { "perAff": 1.8 } },
		{ "name": "Razor Atoll", "say": "Each shot hits every enemy in range, for 40% less damage.", "set": { "hit": "multi", "multi": 99.0 }, "mul": { "dmg": 0.6, "perAff": 0.6 } }],
	"Leviathan Ballista": [
		{ "name": "Godspear", "say": "70% more damage.", "mul": { "dmg": 1.7 } },
		{ "name": "Abysswalker", "say": "Fires 30% faster. Shots inflict 2 more Soak.", "mul": { "sps": 1.3 }, "plus": { "on": { "soak": 2.0 } } }],
	"The Great Fountain": [
		{ "name": "The Weeping God", "say": "Each wave: +3 Affinity.", "set": { "evoAff": 3.0 } },
		{ "name": "Heavenfall", "say": "Shots Splash, for 20% less damage.", "set": { "hit": "splash" }, "mul": { "perAff": 0.8 } }],
	# ---------------- Neutral turrets ----------------
	"Archer Loft": [
		{ "name": "Widowmaker", "say": "+2 range. Fires half as often, but shots deal 2.2× damage and Pierce 3.", "set": { "hit": "pierce", "pierce": 3.0 }, "mul": { "dmg": 2.2, "sps": 0.5 }, "add": { "range": 2.0 } },
		{ "name": "Murder of Crows", "say": "Each shot hits 3 enemies, for 40% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.6 } }],
	"Ballista": [
		{ "name": "Dragonslayer", "say": "3.5× damage, but shots hit one enemy.", "set": { "hit": "single" }, "mul": { "dmg": 3.5 } },
		{ "name": "Conqueror", "say": "+2 range. Shots Pierce all.", "set": { "pierce": 99.0 }, "add": { "range": 2.0 } }],
	"Catapult": [
		{ "name": "Earthshaker", "say": "Shots have a 70% bigger Splash.", "set": { "hit": "bigsplash" } },
		{ "name": "Stonestorm", "say": "Fires twice as fast, for 30% less damage.", "mul": { "sps": 2.0, "dmg": 0.7 } }],
	"Trebuchet": [
		{ "name": "Worldbreaker", "say": "50% more damage.", "mul": { "dmg": 1.5 } },
		{ "name": "Skyfall", "say": "Shots also inflict Stun 1s.", "plus": { "on": { "stun": 2.0 } } }],
	"Arbalest Nest": [
		{ "name": "Hydra", "say": "Hits 3 more enemies with each shot.", "add": { "multi": 3.0 } },
		{ "name": "Headsman", "say": "Hits 1 fewer enemy with each shot, for 2.5× damage.", "mul": { "dmg": 2.5 }, "add": { "multi": -1.0 } }],
	"The Warwolf": [
		{ "name": "Ragnarok", "say": "Shots also inflict Stun 1.5s and Burn 4.", "plus": { "on": { "stun": 3.0, "burn": 4.0 } } },
		{ "name": "Fenrir Unchained", "say": "Fires twice as fast, for 25% less damage.", "mul": { "sps": 2.0, "dmg": 0.75 } }],
	"Siege Mortar": [
		{ "name": "Thunderlord", "say": "Shots also inflict Stun 1s.", "plus": { "on": { "stun": 2.0 } } },
		{ "name": "Endless Barrage", "say": "Fires twice as fast, for 30% less damage.", "mul": { "sps": 2.0, "dmg": 0.7 } }],
	"Windmill Battery": [
		{ "name": "Tempest", "say": "Each shot hits 3 enemies.", "set": { "hit": "multi", "multi": 3.0 } },
		{ "name": "Lord of the Four Winds", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } }],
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
		{ "name": "Warforge", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Firedrake", "say": "Shots deal double damage, Splash and inflict Burn 2.", "set": { "hit": "splash" }, "mul": { "dmg": 2.0 }, "plus": { "on": { "burn": 2.0 } } }],
	"Scorchbolt": [
		{ "name": "Meteor Lance", "say": "Shots Pierce all.", "set": { "pierce": 99.0 } },
		{ "name": "Brand of Agony", "say": "Shots inflict 4 more Burn.", "plus": { "on": { "burn": 4.0 } } }],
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
	"Thornback": [
		{ "name": "Iron Maiden", "say": "Enemies that attack this turret get 6 more Thorns.", "plus": { "strikeOn": { "thorns": 6.0 } } },
		{ "name": "The Undying", "say": "25% more health. Each wave, heals 2% of its health for each wave of growth.", "set": { "repairPerGrow": 0.02 }, "mul": { "hpMult": 1.25 } }],
	"Stone Sling": [
		{ "name": "Goliath", "say": "Shots have a 70% bigger Splash and deal 25% more damage.", "set": { "hit": "bigsplash" }, "mul": { "dmg": 1.25 } },
		{ "name": "Skullcracker", "say": "Shots also inflict Stun 0.5s.", "plus": { "on": { "stun": 1.0 } } }],
	"Harrow Engine": [
		{ "name": "Warplough", "say": "Shots Pierce 2 more enemies and inflict 1 more Drag.", "add": { "pierce": 2.0 }, "plus": { "on": { "drag": 1.0 } } },
		{ "name": "Grim Harvester", "say": "40% more damage to Thorned enemies.", "add": { "vsThorned": 0.4 } }],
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
	"Reef Spikes": [
		{ "name": "Razorback", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "The Undertaker", "say": "Enemies hit are pulled back 15% of the path.", "set": { "evoOn": { "undertow": 1.0 } } }],
	"Stone Wall": [
		{ "name": "Titan's Aegis", "say": "Your fortress gets 60% more extra health.", "mul": { "wall": 1.6 } },
		{ "name": "Wall of Blades", "say": "Climbing enemies also get Thorns 3, and take 50% more damage.", "set": { "evoOn": { "thorns": 3.0 }, "evoDps": 1.5 } }],
	"Spike Pit": [
		{ "name": "Kingslayer", "say": "30% more damage, and bosses take double on top.", "mul": { "spikes": 1.3, "spikesBoss": 2.0 } },
		{ "name": "Bonegrinder", "say": "Also inflicts Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Harpoon Pit": [
		{ "name": "Beastslayer", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "Chains of Damnation", "say": "Also inflicts Stun 2s and Drag 4.", "set": { "evoOn": { "stun": 4.0, "drag": 4.0 } } }],
	"Sinking Sand": [
		{ "name": "The Hungering Dunes", "say": "60% more damage.", "set": { "evoDps": 1.6 } },
		{ "name": "Graveyard of Armies", "say": "Climbing enemies get 3 more Drag.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Quarry Wall": [
		{ "name": "Mountain's Oath", "say": "The Shield is 60% bigger.", "mul": { "quarry": 1.6 } },
		{ "name": "The Living Bulwark", "say": "Your fortress and turrets heal 1%/second.", "set": { "regen": 0.01 } }],
	"Fire Trench": [
		{ "name": "Hellgate", "say": "Burn is 60% stronger.", "set": { "evoPow": 1.6 } },
		{ "name": "The Burning Mile", "say": "Enemies in range also get Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Cinder Trap": [
		{ "name": "Pandemonium", "say": "Burn is 75% stronger.", "set": { "evoPow": 1.75 } },
		{ "name": "Brimstone", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } }],
	"Slag Pit": [
		{ "name": "Molten Grave", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "Cauldron of Woe", "say": "Inflicts 3 more Burn.", "plus": { "burstOn": { "burn": 3.0 } } }],
	"Kiln Pit": [
		{ "name": "Judgement Day", "say": "Hits every enemy in range, for 60% less damage.", "set": { "single": false }, "mul": { "spikes": 0.4 } },
		{ "name": "Soulfurnace", "say": "60% more damage.", "mul": { "spikes": 1.6 } }],
	"Thorn Hedge": [
		{ "name": "Nightmare Thicket", "say": "Climbing enemies get 4 more Thorns.", "set": { "evoOn": { "thorns": 4.0 } } },
		{ "name": "Ironwood Rampart", "say": "Your fortress has +125% max health while the Trap is active.", "set": { "wall": 0.5 } }],
	"Snare Pit": [
		{ "name": "Hangman's Noose", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } },
		{ "name": "The Broodmother", "say": "50% more damage. Enemies hit leave a thorn patch when they die.", "set": { "evoOn": { "seeded": 1.0 } }, "mul": { "spikes": 1.5 } }],
	"Bramble Bank": [
		{ "name": "Garden of Knives", "say": "Enemies in range get 3 more Thorns.", "set": { "evoOn": { "thorns": 3.0 } } },
		{ "name": "Gravemire", "say": "Enemies in range get 3 more Drag.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Furrow Mine": [
		{ "name": "Earthsplitter", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "Tremorfang", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } }],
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
		{ "name": "The Blood Moon", "say": "Each wave: +4 Affinity.", "set": { "evoAff": 4.0 } },
		{ "name": "The Drowned Moon", "say": "Each Water Surge: every enemy gets Soak 2 and Drag 2.", "plus": { "swellOn": { "soak": 2.0, "drag": 2.0 } } }],
	"Mother Oak": [
		{ "name": "The Worldroot", "say": "50% more growth.", "mul": { "oak": 1.5 } },
		{ "name": "Heart of the Elder Wood", "say": "Each wave: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Cistern": [
		{ "name": "Bottomless Grail", "say": "Each Surge gives +2 ◆ more.", "add": { "cisternMana": 2.0 } },
		{ "name": "Skydrinker", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Watch Fire": [
		{ "name": "Dragon's Eye", "say": "Reaches every turret on the map.", "set": { "watchReach": 100.0 } },
		{ "name": "Hellbrand", "say": "The damage bonus is 50% bigger.", "mul": { "watchPct": 1.5 } }],
	"Mana Well": [
		{ "name": "Font of Eternity", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Well of Souls", "say": "Each wave: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Royal Banner": [
		{ "name": "Warlord's Standard", "say": "The damage bonus is 40% bigger.", "mul": { "banner": 1.4 } },
		{ "name": "Tribute of Kings", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Mantlet": [
		{ "name": "Phalanx", "say": "Each wave, your fortress gets a Shield: 15% of its health.", "set": { "quarry": 0.06 } },
		{ "name": "Retribution", "say": "Turrets in range deal +40% damage. Burrowing enemies in range come up.", "set": { "lookout": 0.4 } }],
	"Lookout Post": [
		{ "name": "Warmaster's Perch", "say": "The damage bonus is twice as big.", "mul": { "lookout": 2.0 } },
		{ "name": "Vigil of the Fallen", "say": "Turrets in range take 40% less damage.", "set": { "mantlet": 0.4 } }],
	"Signal Pyre": [
		{ "name": "Beacon of Doom", "say": "Turrets in range deal +40% damage. Burrowing enemies in range come up.", "set": { "lookout": 0.4 } },
		{ "name": "The Everburning", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Ember Vault": [
		{ "name": "Dragonhoard", "say": "+1 more to your maximum ◆ for each level.", "add": { "vault": 1.0 } },
		{ "name": "Treasury of the Damned", "say": "Each wave: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Sun Altar": [
		{ "name": "Altar of Sacrifice", "say": "Stoke 4.5×.", "set": { "stokeX": 4.5 } },
		{ "name": "Bloodfire Shrine", "say": "Stokes your next 2 cards instead of 1.", "set": { "stokeN": 2.0 } }],
	"Ember Hearth": [
		{ "name": "Anvil of Heroes", "say": "Each time, also Stoke 1.5× your next card.", "set": { "signalPyre": true } },
		{ "name": "Lifeflame", "say": "Your fortress and turrets heal 0.5%/second.", "set": { "regen": 0.005 } }],
	"Tithe Barn": [
		{ "name": "The Reaping", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Bounty of the Old Gods", "say": "Each wave, your turrets that Grow grow 1 more time.", "set": { "evoGrow": 1.0 } }],
	"Seed Vault": [
		{ "name": "Cradle of Giants", "say": "Each wave, your turrets that Grow grow 1 more time.", "set": { "evoGrow": 1.0 } },
		{ "name": "Elderroot Sanctum", "say": "Turrets in range take 40% less damage.", "set": { "mantlet": 0.4 } }],
	# ---------------- Coldharrow ----------------
	"Rime Sprayer": [
		{ "name": "Hoarfrost Choir", "say": "Each shot hits 3 enemies, for 40% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.6 } },
		{ "name": "Winter's Maw", "say": "Shots inflict 2 more Chill.", "plus": { "on": { "chill": 2.0 } } }],
	"Snow Mortar": [
		{ "name": "White Death", "say": "Fires twice as fast, for 30% less damage.", "mul": { "sps": 2.0, "dmg": 0.7 } },
		{ "name": "Glacierfall", "say": "Shots also inflict Stun 1s.", "plus": { "on": { "stun": 2.0 } } }],
	"Pick Thrower": [
		{ "name": "Storm of a Thousand Picks", "say": "Each shot hits 3 enemies, for 40% less damage.", "set": { "hit": "multi", "multi": 3.0 }, "mul": { "dmg": 0.6 } },
		{ "name": "Vein Reaper", "say": "Each wave: +2 Affinity.", "set": { "evoAff": 2.0 } }],
	"Assay Tower": [
		{ "name": "Judge of Souls", "say": "70% more damage.", "mul": { "dmg": 1.7 } },
		{ "name": "The Golden Scale", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } }],
	"Winding Engine": [
		{ "name": "Hoist of the Damned", "say": "The pull also inflicts Stun 2s.", "plus": { "winchOn": { "stun": 4.0 } } },
		{ "name": "Chainbreaker Colossus", "say": "3× damage.", "mul": { "dmg": 3.0 } }],
	"Frost Lance": [
		{ "name": "Spear of the Long Night", "say": "Shots Pierce all.", "set": { "pierce": 99.0 } },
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
		{ "name": "Frozen Grave", "say": "3× damage.", "set": { "evoDps": 3.0 } }],
	"Frost Pit": [
		{ "name": "Winterfang", "say": "60% more damage.", "mul": { "spikes": 1.6 } },
		{ "name": "Jaws of the Glacier", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } }],
	"Loose Scree": [
		{ "name": "The Falling Mountain", "say": "60% more damage.", "set": { "evoDps": 1.6 } },
		{ "name": "Cairnfall", "say": "Climbing enemies also get Soak 3.", "set": { "evoOn": { "soak": 3.0 } } }],
	"Powder Store": [
		{ "name": "Kingdom Come", "say": "60% more damage.", "mul": { "powder": 1.6 } },
		{ "name": "Blackpowder Cathedral", "say": "Enemies in range also get Drag 3.", "set": { "evoOn": { "drag": 3.0 } } }],
	"Toll Gate": [
		{ "name": "The King's Share", "say": "Each wave: +1 ◆.", "set": { "evoMana": 1.0 } },
		{ "name": "Gate of the Dead", "say": "60% more damage.", "mul": { "spikes": 1.6 } }],
	"Twin Pump": [
		{ "name": "Leviathan's Lungs", "say": "Also inflicts Soak 3.", "set": { "evoOn": { "soak": 3.0 } } },
		{ "name": "The Drowned Engine", "say": "60% more damage.", "mul": { "spikes": 1.6 } }],
	"Open Shaft": [
		{ "name": "The Bottomless", "say": "Enemies that fall keep only a quarter of their health.", "set": { "fallHp": 0.25 } },
		{ "name": "Throat of the World", "say": "Enemies that fall also start again with Drag 4 for 60s.", "set": { "fallOn": { "drag": 4.0 } } }],
	"Runaway Cart": [
		{ "name": "Hellbound Express", "say": "Each other enemy in range adds half instead of a third.", "mul": { "perOther": 1.5 } },
		{ "name": "The Midnight Haul", "say": "Also inflicts Stun 1.5s.", "set": { "evoOn": { "stun": 3.0 } } }],
	"Cold Cairn": [
		{ "name": "Tomb of Winter", "say": "Enemies in range freeze at 2 Chill fewer.", "set": { "cairn": 2.0 } },
		{ "name": "Crown of the Fells", "say": "Turrets in range deal +40% damage. Burrowing enemies in range come up.", "set": { "lookout": 0.4 } }],
	"Ice House": [
		{ "name": "The Everwinter Vault", "say": "Each wave: +3 Affinity.", "set": { "evoAff": 3.0 } },
		{ "name": "Hall of Hollow Kings", "say": "Each wave: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"Strongroom": [
		{ "name": "The Tyrant's Ransom", "say": "The bonus is 50% bigger.", "mul": { "strong": 1.5 } },
		{ "name": "Seal of the Mountain King", "say": "Each wave: +3 Affinity.", "set": { "evoAff": 3.0 } }],
	"Company Store": [
		{ "name": "The Iron Ledger", "say": "You pay a quarter less Affinity.", "mul": { "store": 0.75 } },
		{ "name": "Debt of Souls", "say": "Each wave: Draw 1.", "set": { "evoDraw": 1.0 } }],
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
		{ "name": "Oracle of the Drowned", "say": "Each wave: Draw 1.", "set": { "evoDraw": 1.0 } }],
	"The Undying Forge": [
		{ "name": "Forge of the Titans", "say": "The damage bonus is 50% bigger.", "mul": { "allDmg": 1.5 } },
		{ "name": "Ember Eternal", "say": "Each wave: +2 ◆ more.", "add": { "evoMana": 2.0 } }],
	"The Elder Grove": [
		{ "name": "The First Forest", "say": "The damage bonus is 50% bigger.", "mul": { "allDmg": 1.5 } },
		{ "name": "Court of the Old Ones", "say": "Each wave, your turrets that Grow grow 1 more time.", "set": { "evoGrow": 1.0 } }],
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
const ELSE := { "watchPct": 2.0, "bellBonus": 0.25, "bastionPct": 0.04, "hpMult": 1.0, "spikesBoss": 1.0 }

static var _base := {}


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


static func is_form(name: String) -> bool:
	return _base.has(name)


## The two forms a card can take, or none (Seeds, equips and spells).
static func forms(name: String) -> Array:
	return FORMS.get(name, [])


## Is what stands there this card, whatever form it took or Seed it grew from?
static func same(on: Variant, name: String) -> bool:
	if on == null: return false
	return on.card.name == name or base(on.card.name) == name or on.card.get("sprout") == name


## Can this building choose a form now?
static func ready(on: Variant) -> bool:
	return on != null and on.lvl >= at and on.get("sowAt") == null and FORMS.has(on.card.name)


## The pads where a form waits to be chosen.
static func waiting(s: Dictionary) -> Array:
	var out := []
	for i in s.slots.size():
		if ready(J.nn(s.slots[i], s.back[i])): out.append(i)
	return out


## The building on this pad takes its first or second form.
static func evolve(s: Dictionary, pad: int, which: int) -> bool:
	var on = J.nn(s.slots[pad], s.back[pad])
	if s.over or not ready(on): return false
	var form: Dictionary = FORMS[on.card.name][which]
	var trap: bool = s.slots[pad] == null
	var walls := Board.worths(s, [on]) if trap else []
	if not on.card.get("sprout"): on.card.sprout = on.card.name
	on.card.name = form.name
	on.card.pow = on.card.get("pow", 1.0) * Cards.FX[form.name].get("evoPow", 1.0)
	if trap:
		Board.rewall(s, walls)
		Mana.forts_changed(s)
	else:
		Board.rehp(s, on)
		on.hp = on.max
	Ledger.note(s.led, "evolve")
	s.fx.append({ "e": "evolve", "pad": pad, "name": form.name })
	return true


## Reads something as if this building had taken a form already.
static func as_form(s: Dictionary, pad: int, which: int, read: Callable) -> Variant:
	var row: Array = s.back if s.slots[pad] == null else s.slots
	var on: Dictionary = row[pad]
	var form: String = FORMS[on.card.name][which].name
	row[pad] = J.mix([on, { "card": J.mix([on.card, { "name": form, "pow": on.card.get("pow", 1.0) * Cards.FX[form].get("evoPow", 1.0) }]) }])
	var out = read.call()
	row[pad] = on
	return out


## The form autoplay takes: one or the other, so that a castle it runs shows both. Simulations set `always`.
static var always := -1
static func bot_choice(s: Dictionary, pad: int) -> int:
	return always if always >= 0 else int(J.nn(s.slots[pad], s.back[pad]).uid) % 2
