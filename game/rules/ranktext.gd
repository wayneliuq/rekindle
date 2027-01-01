class_name RankText

# What a ranked card does now, in one text (a card in battle shows its current effect, never its rank lines).
# Each card has the edits rank 2 and rank 3 make to its text in cards.json, in order: "old => new" swaps words, "+ text" adds a
# sentence at the end, "^ text" adds one to the block of your own side, "" changes no words (the change shows in a number: cost,
# damage, range, health, or a {live} number in the text). tests/words.gd checks that every "old" is still in its text.
static var RANK_EDITS: Dictionary
static var _last: RegEx

const OWN := "^ "
const ENEMIES := "Enemies:"  ## the one label in a card's text: below stands what the card does to enemies

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	RANK_EDITS = {
		"Tide Bell": ["Every 4s => Every 3s | +25% => +35%", "Turrets and Traps in range => All your turrets, and Traps in range | Drag 2 to => Drag 2 and Soak 1 to"],
		"Water Cannon": ["", "Every 5th => Every 3rd"],
		"Lock Keeper": ["", ""],
		"Reef Turret": ["", ""],
		"Leviathan Ballista": ["Soak 1 => Soak 1, Drag 2", ""],
		"The Great Fountain": ["", "for each Affinity. => for each Affinity, pulled back 15% of the path."],
		"Tidal Volley": ["", "^ If 5 or more enemies are hit: Draw 1."],
		"Undertow": ["", "{80} damage => {80} damage, Soak 1"],
		"Rising Tide": ["Soak 1 => Soak 2", "up to 2 less => up to 3 less"],
		"Riptide": ["", "3× to => 4× to"],
		"Drowning Pull": ["", "on the enemy. => on the enemy, pulled back 15% of the path."],
		"Tide Pool": ["Draw 2 => Draw 3", ""],
		"Breaker": ["", "Spends all your Affinity. => Spends all your Affinity except 5."],
		"Monsoon": ["for 5s => for 6s", "^ When played: a Water Surge."],
		"Tide Lens": ["Soak 1 => Soak 2", "half damage => full damage"],
		"Harpoon Rig": ["Pierce 5 => Pierce 8", "The first enemy each shot hits is => The first 2 enemies each shot hits are"],
		"Moat": ["", "+ Every 20s: the first one in range is pulled back 15% of the path."],
		"Floodgate": ["", "costs 1 less => costs 2 less"],
		"Cistern": ["+2 ◆ => +3 ◆", "extra level. => extra level. The first Surge every 20s also: Draw 1."],
		"Drowned Bastion": ["at least 4 => at least 6", ""],
		"Archer Loft": ["", "25% faster => 40% faster"],
		"Trebuchet": ["", ""],
		"Rain of Arrows": ["", "10s => 14s"],
		"Mason's Repair": ["+3 lives => +5 lives | 15% => 25%", "+ Your hero: back at full health."],
		"Scout's Report": ["Draw 2 => Draw 3", "+ The first card drawn costs 1 less."],
		"Quartermaster": ["Put 2 copies => Put 3 copies", ""],
		"War Horn": ["15s => 20s", "twice as fast => 2.5× as fast"],
		"Iron Sights": ["Every 5th => Every 4th", "5× damage => 6× damage"],
		"Stone Wall": ["Shield of 1 life => Shield of 2 lives", "^ Every 20s: +1 life. All your turrets: heal 1% of their health/second."],
		"Spike Pit": ["", "+1% => +2%"],
		"Watch Fire": ["+200% => +300%", ""],
		"Mana Well": ["Every 20s => Every 16s", "Every 16s => Every 12s"],
		"Royal Banner": ["+30% => +45%", "different turret you have => different turret and equip you have"],
		"Harpoon Pit": ["", "Elites and bosses: double damage. => Elites: double damage. Bosses: 4× damage."],
		"Brazier Tower": ["", "the 2 closest => the 4 closest"],
		"Furnace Mortar": ["Splash, => 70% bigger Splash,", "Burn 1 => Burn 2"],
		"Sunspire": ["", ""],
		"Bellows": ["+2 ◆ => +3 ◆", ""],
		"Pyre Engine": ["", ""],
		"Sun Colossus": ["", ""],
		"Glass Obelisk": ["", ""],
		"Arbalest Nest": ["3 enemies => 4 enemies", ""],
		"Ember Coil": ["Burn 1 => Burn 2", "+10% => +15%"],
		"Heat Sink": ["^ +20% damage.", "^ Starts at full Heat. A turret: back to full Heat every 20s."],
		"Sun Crystal": ["+50% damage, or +150% => +75% damage, or +225%", ""],
		"Firebolt": ["", ""],
		"Fan the Flames": ["", "your next card => your next 2 cards"],
		"Kindling": ["+2 ◆ => +3 ◆", "+3 ◆ => +4 ◆"],
		"Steam Vent": ["", "Soak 1, Burn 1 => Soak 2, Burn 2"],
		"Scorching Sun": ["", "+ Arriving in the next 15s: Burn 2."],
		"Wildfire": ["Burn 1 => Burn 2", "Every Burning enemy => Every enemy"],
		"Inferno": ["", "Spends all your ◆. => Spends all your ◆ except 2."],
		"Phoenix Rite": ["+6 lives => +9 lives | 30% => 45%", ""],
		"Tinker's Bench": ["Draw 1 => Draw 2", ""],
		"Fire Trench": ["Burn 3 => Burn 4", "Burn 4 => Burn 5"],
		"Cinder Trap": ["Burn 3 => Burn 5", "+ When these enemies die: their Burn spreads to the 4 closest enemies."],
		"Ember Vault": ["", "20% faster => 30% faster"],
		"Sun Altar": ["", "Stoke 3× your => Stoke 3.5× your"],
		"Bramble Post": ["every 5 Growth => every 4 Growth", "Thorns 1 => Thorns 2"],
		"Stone Sling": ["", "+ Enemies hit leave a thorn patch when they die."],
		"Thistle Seed": ["^ The Thistle Spitter: +20% damage.", "In 20s: becomes => When played: becomes | Ignore Seeds. Hit => Hit"],
		"Oak Seed": ["In 100s => In 80s", "^ The Warden Oak: starts at level 2."],
		"Scythe Wheel": ["", "+ Thorned: double damage."],
		"Elder Hedge": ["every 5s => every 4s", "^ Every 20s: heals 2% of its health for each Growth."],
		"Rootwork Mortar": ["lands, for 20s => lands, for 40s | road, for 20s => road, for 40s", ""],
		"Thorn Shot": ["Thorns 1 => Thorns 2", "+ Thorned: +25% damage."],
		"Graft": ["+ The closest turret also gets 3 Growth.", ""],
		"Scatter Seed": ["40s => 60s", "+ In range: Thorns 2."],
		"Cut and Lay": ["", "Thorns 2 => Thorns 4"],
		"Landslide": ["", "+ Burrowing enemies come up out of the ground."],
		"Briar Torch": ["Burn 1 => Burn 2", "Burn 2, Thorns 1. => Burn 2, Thorns 1 to all, also out of range."],
		"Overgrowth": ["3 Growth => 4 Growth", ""],
		"Patience": ["1 Growth => 2 Growth", "^ Draw 1."],
		"Ripe Reckoning": ["", "loses all its Growth => loses half of its Growth"],
		"Fallow Field": ["the same number of cards => 1 card more than you discard", ""],
		"Thorn Hedge": ["", "+ One that dies while climbing leaves a thorn patch."],
		"Snare Pit": ["Thorns 2 => Thorns 3", "Thorns 3 => Thorns 4"],
		"Bramble Bank": ["Drag 2 => Drag 3", "Thorns 1 => Thorns 2"],
		"Tithe Barn": ["+1 => +2", "+2 => +3"],
		"Seed Vault": ["In 40s => In 20s", ""],
		"Windmill Battery": ["Every 30s => Every 20s", ""],
		"Gearwork Loader": ["3% more => 5% more", ""],
		"Backwash": ["+ These spells cost 1 less.", "last 2 other => last 3 other"],
		"Pearl Diver": ["top 3 => top 5", ""],
		"Spring Tide": ["Drag 2 => Drag 3", "For 60s => For 80s"],
		"Breakwater": ["Shield of 3 => Shield of 5", "Drag 3, => Drag 3, Soak 2,"],
		"Sluice Order": ["twice => three times", ""],
		"Fusion": ["^ Draw 1.", "Draw 1. => Draw 2."],
		"Water Fusion": ["1 lower => up to 2 lower", "^ Draw 1."],
		"High Water": ["first 2 Soaked => first 3 Soaked", ""],
		"Ember Count": ["", "Burn 1 => Burn 2"],
		"Drought": ["+25% => +40%", "Lasts 60s => Lasts 80s"],
		"Rekindle": ["1.5× => 2×", ""],
		"Smelt": ["1 higher => up to 2 higher", "^ Draw 1."],
		"Glasshouse": ["Overheat for 20s. => Overheat for 20s, and inflict Burn 1 during this time.", "20s => 40s"],
		"Burn Line": ["Burn 4 => Burn 5", ""],
		"Seed Drill": ["These Seeds cost 0. => These Seeds cost 0 and get 2 Growth in your hand.", "^ Draw 1."],
		"Hedge Laying": ["", "Thorns 2 => Thorns 3"],
		"Rot Down": ["", "^ Draw 1."],
		"Graftwork": ["^ Starts with 1 Growth.", "Starts with 1 Growth. => Starts with 2 Growth."],
		"Compost": ["2 Growth => 3 Growth", ""],
		"Harvest Moon": ["", ""],
		"Requisition": ["", "^ The card you take costs 1 less."],
		"Counterweight": ["Drag 3 => Drag 4", "1 stack of => 2 stacks of"],
		"Pressure Gauge": ["up to 3 ◆ => up to 4 ◆", ""],
		"Clockwork Relay": ["half strength => 75% strength", ""],
		"Abyssal Harpoon": ["+1% => +1.5%", "+1.5% => +2%"],
		"Moonwheel": ["", "10% => 15%"],
		"Grand Muster": ["", "Stun 2s => Stun 3s"],
		"Caldera": ["", "+ Bursts also: Burn 4."],
		"Linchpin": ["50% => 65%", "65% => 80%"],
		"The Warwolf": ["", "a boulder => 2 boulders"],
		"The Old Barrow": ["", "in range: 1 Growth => in range: 2 Growth"],
		"Mother Oak": ["", "twice as => 3× as"],
		"Crown Gear": ["your other turrets => your other turrets and Traps", ""],
		"Tripwire": ["^ +20% damage.", "+ Enemies: the first one each attack hits is pulled back 15% of the path."],
		"Powder Pouch": ["^ +20% damage.", "for the damage of that hit => for double the damage of that hit"],
		"Blasting Charge": ["", ""],
		"Long Fuse": ["", ""],
		"Long Echo": ["", "lands again on the same spot 5s later => lands again on the same spot 5s later, and once more after 10s"],
		"Bell Rope": ["^ Attacks 15% faster.", "Drag 1 => Drag 2"],
		"Passing Bell": ["", "+ Drag 2 to all."],
		"Tuning Fork": ["15% => 25%", "^ +20% damage."],
		"Paid in Full": ["+3 ◆ => +4 ◆", "lose 2 lives => lose 1 life"],
		"Livery Coat": ["every 30s => every 20s", "^ +20% damage."],
		"Dress Sword": ["10% more => 15% more", "+10% damage => +30% damage"],
		"Last Supper": ["", "Drag 2. => Drag 2, pulled back 15% of the path."],
		"Mainspring": ["for 5s => for 7s", "3× as fast => 4× as fast"],
		"Loose Screw": ["+75% => +100%", "+100% => +130%"],
		"Stopped Clock": ["Stun 2s => Stun 3s", "Stun 3s to all. => Stun 3s and {90} damage to all."],
		"Master Movement": ["50% => 75%", ""],
		"Buttressed Base": ["Up to 3 => Up to 5", "60% less => 75% less"],
		"Falling Masonry": ["", "The fallen block stays => The fallen block has double health, stays"],
		"Keystone": ["Shield of 5 => Shield of 7", ""],
		"Dressed Stone": ["+30% => +45%", "15% more => 25% more"],
		"Loaded Dice": ["^ +20% damage.", "half, 1×, 1.5×, 2×, 3× or 4× => 1×, 1×, 2×, 2×, 3× or 5×"],
		"Knife in the Dark": ["", "+ The one with the most health: hit too."],
		"Contraband": ["+3 ◆ => +4 ◆", "Draw 1 => Draw 2"],
		"Cutpurse": ["The first kill every 20s => The first 2 kills every 20s | +1 ◆. => +1 ◆ each.", "^ +20% damage."],
		"Tonic of Three": ["", "Soak 1, Burn 1, Thorns 1 => Soak 2, Burn 2, Thorns 2"],
		"Leaky Flask": ["1 stack => 2 stacks", "2 stacks => 3 stacks"],
		"Fever Dose": ["Burn 1 => Burn 3", ""],
		"Mortar and Pestle": ["+25% => +35%", "+35% => +45%"],
		"Talon": ["3× damage => 4× damage", "^ +20% damage."],
		"Steel Feathers": ["^ +20% damage.", "+20% => +40%"],
		"Murmuration": ["", "12s => 18s"],
		"Killing Stoop": ["", "+ The one with the most health: hit too."],
		"Marching Song": ["5% more => 8% more", ""],
		"Drumstick": ["10% => 15%", "^ +20% damage."],
		"Snare Strings": ["Every 6s => Every 5s", "Every 5s => Every 4s"],
		"Long Roll": ["for 20s => for 30s", "Stun 1s => Stun 2s"],
		# Coldharrow
		"Snow Mortar": ["Splash, => 30% bigger Splash,", ""],
		"Pick Thrower": ["", "4% faster => 6% faster"],
		"Assay Tower": ["every 5 => every 4", "every 4 => every 3"],
		"Winding Engine": ["Every 12s => Every 9s", "15% => 30%"],
		"Frost Lance": ["", "double damage => triple damage"],
		"Blast Crew": ["+25% => +35%", "Splash. => 30% bigger Splash."],
		"Motherlode": ["Pierce 3 => Pierce 5", "+2% => +3%"],
		"Donkey Engine": ["Every 3rd => Every 2nd", ""],
		"Pressure Valve": ["for 5s => for 8s", "twice as fast => 3× as fast"],
		"Ice Lens": ["Chill 1 => Chill 2", ""],
		"Miner's Lamp": ["^ +15% damage.", "+2 range => +3 range"],
		"Snowball": ["", "5 Affinity => 4 Affinity"],
		"Rockfall": ["", "5 Affinity => 4 Affinity"],
		"Snow Blind": ["+ {40} damage to all.", "5 Affinity => 4 Affinity"],
		"Avalanche": ["", "damage, => damage, Chill 2,"],
		"Payday": ["", "5 Affinity => 4 Affinity"],
		"Long Winter": ["Lasts 60s => Lasts 80s", "Every 10s => Every 7s"],
		"White Silence": ["freeze for 8s => freeze for 10s | 14s instead of 8s => 16s instead of 10s", "10 Affinity => 5 Affinity"],
		"Hazard Pay": ["up to 3 ◆ => up to 4 ◆", ""],
		"Ice Sheet": ["Chill 2 => Chill 3", "with 1 stack of => with 2 stacks of"],
		"Powder Store": ["", "Chill 2 => Chill 3"],
		"Twin Pump": ["", "every 4s => every 3s"],
		"Open Shaft": ["Every 10s => Every 8s", "Every 8s => Every 6s"],
		"Ice House": [": +1 => : +2", ""],
		"Strongroom": ["+3% => +4%", ""],
		"Company Store": ["", "2 Affinity pay for each missing ◆ => 3 Affinity pay for every 2 missing ◆"],
	}


## One rank's edits as [old, new] pairs; "" as old adds a sentence at the end, OWN one to the block of your own side.
static func edits_of(line: String) -> Array:
	var out := []
	for e in line.split(" | ", false):
		out.append(["", e.substr(2)] if e.begins_with("+ ") else [OWN, e.substr(2)] if e.begins_with(OWN) else Array(e.split(" => ")))
	return out


## A card's text with the edits up to `rank` made.
static func ranked_text(name: String, text: String, rank: float) -> String:
	var lines: Array = RANK_EDITS.get(name, [])
	for line in lines.slice(0, maxi(0, int(rank) - 1)):
		for edit in edits_of(line):
			if edit[0] == OWN: text = _own(text, edit[1])
			elif edit[0]: text = J.replace1(text, edit[0], edit[1])
			else: text += ("\n" if edit[1].begins_with(ENEMIES) else " ") + edit[1]
	return text


## Adds a sentence to the upper block of a text, before what closes it: where the card fits, or how often it can be played.
static func _own(text: String, line: String) -> String:
	if not _last: _last = RegEx.create_from_string("(^|(?<= ))(Fits|Playable) [^\n]*$")
	var blocks := text.split("\n")
	if blocks[0].begins_with(ENEMIES): return line + "\n" + text
	var close := _last.search(blocks[0])
	blocks[0] = blocks[0].insert(close.get_start(), line + " ") if close else blocks[0] + " " + line
	return "\n".join(blocks)
