class_name Arms
## What the turrets and heroes shoot with, as data: a new turret or shot is one entry here.

## For each turret, where its shots leave it (from its foot), what it shoots, and how fast when that is not as fast as others of its
## kind. Turrets with a turning picture have the muzzle in the art manifest.
const TURRET := {
	"Spray Tower": { "from": Vector2(-19, -33), "shot": "water", "pace": 400.0 },
	"Water Cannon": { "from": Vector2(-12, -26), "shot": "water" },
	"Archer Loft": { "from": Vector2(-8, -30) },
	"Trebuchet": { "from": Vector2(0, -52) },
	"The Warwolf": { "from": Vector2(0, -52) },
	"The Great Fountain": { "from": Vector2(0, -36), "shot": "water" },
	"Reef Turret": { "from": Vector2(0, -34), "shot": "water" },
	"Brazier Tower": { "from": Vector2(0, -27) },
	"Furnace Mortar": { "from": Vector2(-5, -18), "shot": "slag" },
	"Sunspire": { "from": Vector2(0, -34) },
	"Bellows": { "from": Vector2(0, -17) },
	"Scorchbolt": { "from": Vector2(-20, -9), "pace": 560.0 },
	"Pyre Engine": { "from": Vector2(-20, -5) },
	"Sun Colossus": { "from": Vector2(-18, -35), "shot": "slag", "pace": 230.0 },
	"Glass Obelisk": { "from": Vector2(0, -27), "shot": "glass" },
	"Arbalest Nest": { "from": Vector2(-21, -27) },
	"Siege Mortar": { "from": Vector2(-8, -14), "shot": "bomb" },
	"Bramble Post": { "from": Vector2(0, -28) },
	"Thornback": { "from": Vector2(0, -14) },
	"Stone Sling": { "from": Vector2(-11, -24) },
	"Harrow Engine": { "from": Vector2(-19, -6) },
	"Elder Hedge": { "from": Vector2(0, -20) },
	"Rootwork Mortar": { "from": Vector2(-6, -16), "shot": "acorn" },
	"Windmill Battery": { "from": Vector2(-10, -18) },
	"Thistle Spitter": { "from": Vector2(-8, -22), "shot": "seed" },
	"Warden Oak": { "from": Vector2(-5, -28), "shot": "acorn" },
	"Assay Tower": { "from": Vector2(-10, -21), "shot": "ice" },
	"Winding Engine": { "from": Vector2(7, -18), "shot": "harpoon" },
	"Donkey Engine": { "from": Vector2(7, -10), "shot": "stone" },
	"Lock Keeper": { "shot": "water" },
	"Tide Bell": { "shot": "ring" },
	"Scythe Wheel": { "shot": "blade" },
	"Rime Sprayer": { "shot": "ice" },
	"Snow Mortar": { "shot": "snow" },
	"Pick Thrower": { "shot": "pick" },
	"Frost Lance": { "shot": "ice", "pace": 560.0 },
	"Blast Crew": { "shot": "bomb" },
	"Motherlode": { "shot": "ice", "pace": 340.0 },
	"Ballista": { "pace": 560.0 },
	"Leviathan Ballista": { "pace": 520.0 },
	"Confluence": { "from": Vector2(0, -32), "shot": "water", "pace": 420.0 },
	"Twinfire Tower": { "from": Vector2(0, -36) },
	"Twin Oak": { "from": Vector2(0, -36) },
	"The Drowned King": { "from": Vector2(17, -34), "shot": "water", "pace": 520.0 },
	"The Second Sun": { "from": Vector2(0, -34), "shot": "slag", "pace": 420.0 },
	"The World Root": { "from": Vector2(0, -26), "shot": "acorn", "pace": 380.0 },
}
## Each kind of shot. `pace` is in art units a second: part of how a turret feels, for an enemy is hit, and dies, when the shot gets there.
## `size` is how much larger than its picture it is drawn, so that a phone shows it. `hue` is its light, `splash` the ring of a lob that
## comes down, `paint` what flies about then. The sound has the name of the kind unless one is given.
const SHOT := {
	"bolt": { "art": "shot:arrow", "size": 1.45, "pace": 460.0, "sound": "arrow" },
	"harpoon": { "art": "shot:harpoon", "size": 1.2, "pace": 380.0 },
	"thorn": { "art": "shot:thorn", "size": 1.25, "pace": 420.0, "hue": Color("c4e07c"), "hit": "hit:thorn", "splash": Color("a8c66c"), "paint": Drops.EARTH },
	"glass": { "art": "shot:glass", "size": 1.35, "pace": 400.0, "hue": Color("ffd9a0"), "hit": "hit:glass", "sound": "arrow" },
	"ice": { "art": "shot:ice", "size": 1.3, "pace": 430.0, "hue": Color("bfe4ff"), "hit": "hit:ice", "splash": Color("bfe4ff"), "sound": "arrow" },
	"water": { "art": "shot:water", "size": 1.55, "pace": 330.0, "hue": Field.AIM, "hit": "hit:water", "splash": Field.AIM },
	"ember": { "art": "shot:fire", "size": 1.25, "pace": 300.0, "hue": Color("ff9a4a"), "hit": "hit:fire", "splash": Color("ff9a4a"), "paint": Drops.FIRE },
	"slag": { "art": "shot:slag", "size": 1.3, "pace": 270.0, "hue": Color("ff9a4a"),
		"hit": "hit:fire", "splash": Color("ff9a4a"), "paint": Drops.FIRE, "sound": "ember" },
	"pick": { "art": "shot:pick", "size": 1.4, "pace": 260.0, "hue": Color("bfe4ff"), "hit": "hit:stone", "sound": "arrow" },
	"seed": { "art": "shot:seed", "size": 1.5, "pace": 280.0, "hue": Color("c4e07c"),
		"hit": "hit:seed", "splash": Color("a8c66c"), "paint": Drops.EARTH, "sound": "thorn" },
	"acorn": { "art": "shot:acorn", "size": 1.5, "pace": 270.0, "hue": Color("c4e07c"),
		"hit": "hit:thorn", "splash": Color("a8c66c"), "paint": Drops.EARTH, "sound": "stone" },
	"stone": { "art": "shot:boulder", "size": 1.25, "pace": 260.0, "hit": "hit:stone" },
	"bomb": { "art": "shot:bomb", "size": 1.5, "pace": 250.0, "hue": Color("ffc27a"),
		"hit": "hit:fire", "splash": Color("ff9a4a"), "paint": Drops.FIRE, "sound": "stone" },
	"snow": { "art": "shot:snow", "size": 1.6, "pace": 250.0, "hue": Color("e2f0fc"), "hit": "hit:snow", "splash": Color("bfe4ff"), "sound": "stone" },
	"ring": { "pace": 170.0, "hue": Field.AIM, "sound": "water" },
	"blade": { "pace": 260.0, "sound": "arrow" },
	"card": { "pace": 260.0 },
	"flask": { "pace": 230.0 },
	"falcon": { "pace": 420.0 },
}
const THROWS := { "dace": "glass" }  ## what a hero throws, where that isn't slag
## The colour of what is in Linnet's flask.
const FLASK := { "soak": Field.AIM, "burn": Color("ff7a3a"), "thorns": Color("a8dc6c"), "drag": Color("b9a2e8"), "chill": Color("bfe4ff") }
const ELEMENT := { "Water": Field.AIM, "Fire": Color("ff9a4a"), "Earth": Color("a8c66c"), "Frost": Color("bfe4ff") }
const FLIGHT := Vector2(0.07, 0.5)  ## no shot is quicker or slower than this, in seconds
## The picture of a spell in which it comes down on the enemies; the others are there in the 4th.
const LANDS := { "Tidal Volley": 10, "Firebolt": 8, "Snowball": 10, "Flare Rocket": 9, "Ember Count": 8, "Glass Volley": 8,
	"Rain of Arrows": 8, "Rockfall": 10, "Landslide": 8, "Avalanche": 7, "Thornburst": 7, "Scatter Seed": 12, "Briar Torch": 6, "Breaker": 7, "Slow Match": 0 }
## What only fusion makes looks like another spell on the map.
const SPELL := { "Cross Current": "Breaker", "Flashover": "Inferno", "Briar Burst": "Thornburst" }


## When a spell comes down on the enemies, in seconds after the cast.
static func lands(spell: String) -> float:
	return LANDS.get(SPELL.get(spell, spell), 4) / Field.FPS


## What a turret shoots. One that has no entry goes by its element.
static func kind(turret: String, lob: bool) -> String:
	var own: String = TURRET.get(turret, {}).get("shot", "")
	if own: return own
	var element := Cards.look(turret)
	return "ember" if element == "Fire" else "stone" if lob else "thorn" if element == "Earth" else "bolt"


static func pace(turret: String, shot: String) -> float:
	return TURRET.get(turret, {}).get("pace", SHOT[shot].pace)


## Where shots leave a turret, from its foot: from a bit above its middle unless its entry says where.
static func muzzle(turret: String, piece: Dictionary) -> Vector2:
	return TURRET.get(turret, {}).get("from", Vector2(-5, -(piece.get("ay", 150.0) / 4.8) * 0.62))


## How much larger than its picture a shot on its way is drawn.
static func size(shot: Dictionary) -> float:
	return SHOT[shot.kind].get("size", 1.0) * (1.3 if shot.get("big") else 1.0)
