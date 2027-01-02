class_name Moved
## Cards that are no longer in the game, and the one that takes over from each: in a player's collection, decks and saved sieges.

## The new card: the ones it stands for now.
const OLD := {
	"Water Cannon": ["Spray Tower"], "Trebuchet": ["Ballista", "Catapult", "Siege Mortar"], "Rising Tide": ["Ebb"],
	"Quartermaster": ["Wellspring"], "Spring Tide": ["Squall"],
	"Requisition": ["Tidecaller's Choice", "Stoker's Choice"],
	"Scout's Report": ["Spare Parts", "Farmer's Almanac", "Shift Change", "Mason's Repair", "Tidewash", "Mantlet", "Rum Ration"],
	"Fusion": ["Welding Rig"], "Lock Keeper": ["Siphon Valve"], "Tide Bell": ["Undercurrent"], "Gearwork Loader": ["Reinforced Mount"],
	"Spike Pit": ["Reef Spikes"], "Stone Wall": ["Sinking Sand", "Quarry Wall", "Loose Scree"], "Brazier Tower": ["Scorchbolt"],
	"Harpoon Rig": ["Fused Glass"], "Heat Sink": ["Bellows Pipe"], "Scorching Sun": ["Flame Wave", "Heatwave"], "Kindling": ["Fuel the Pyre"],
	"Fan the Flames": ["Stoke the Forge", "Signal Pyre"], "Tidal Volley": ["Glass Volley"], "Firebolt": ["Slow Match"], "Glasshouse": ["Backdraft"],
	"Ember Vault": ["Ember Hearth"], "Cinder Trap": ["Slag Pit", "Kiln Pit"], "Elder Hedge": ["Thornback"], "Bramble Post": ["Bramble Seed"],
	"Stone Sling": ["Harrow Engine"], "Graft": ["Bark Plating", "Root Anchor", "Root and Branch"], "Cut and Lay": ["Thornburst"],
	"Overgrowth": ["Mend the Hedge", "Long Rain"], "Briar Torch": ["Mire Pit"], "Watch Fire": ["Scarecrow", "Flare Rocket", "Lookout Post"],
	"Snare Pit": ["Furrow Mine"], "Snow Mortar": ["Rime Sprayer"], "Ice Lens": ["Frost Nozzle"], "Pick Thrower": ["Snow Chains"],
	"Pressure Valve": ["Cold Storage"], "Snow Blind": ["Cold Front"], "Donkey Engine": ["Dig In", "Toll Gate"], "Water Fusion": ["Cold Weld"],
	"Twin Pump": ["Frost Pit"], "Avalanche": ["Runaway Cart"], "Ice Sheet": ["Cold Cairn"], "Tripwire": ["False Floor", "Sapper's Hook"],
	"Blasting Charge": ["Caltrops", "Undermine"], "Passing Bell": ["Steeplefall"], "Long Echo": ["Evensong", "Full Circle"],
	"Tuning Fork": ["Bronze Clapper"], "Last Supper": ["Standing Order", "Silver Tray", "Show the Door"], "Paid in Full": ["Second Wind"],
	"Master Movement": ["Overwind"], "Stopped Clock": ["Cogstorm", "Repair Bench"], "Mainspring": ["Jewelled Bearing"],
	"Dressed Stone": ["Plumb Line"], "Keystone": ["Fresh Mortar", "Long Lease"], "Falling Masonry": ["Rubble Slide"],
	"Contraband": ["Up the Sleeve", "Fire Sale"], "Knife in the Dark": ["Smoke Bomb"], "Loaded Dice": ["Patched Coat"],
	"Fever Dose": ["Smelling Salts", "Sleeping Draught"], "Tonic of Three": ["Nettle Tea", "Bed Rest"], "Killing Stoop": ["Hunting Lure"],
	"Talon": ["Barbed Jess"], "Murmuration": ["Bird's Eye", "Safe Nest"], "Long Roll": ["Reveille", "Stamping Feet"],
	"Marching Song": ["Battle Cry", "Victory March"] }

## The evolved forms those had.
const FORMS := {
	"Spray Tower": ["Maelstrom", "Kraken's Grasp"], "Ballista": ["Dragonslayer", "Conqueror"], "Catapult": ["Earthshaker", "Stonestorm"],
	"Siege Mortar": ["Thunderlord", "Endless Barrage"], "Scorchbolt": ["Meteor Lance", "Brand of Agony"],
	"Thornback": ["Iron Maiden", "The Undying"], "Harrow Engine": ["Warplough", "Grim Harvester"], "Reef Spikes": ["Razorback", "The Undertaker"],
	"Sinking Sand": ["The Hungering Dunes", "Graveyard of Armies"], "Quarry Wall": ["Mountain's Oath", "The Living Bulwark"],
	"Slag Pit": ["Molten Grave", "Cauldron of Woe"], "Kiln Pit": ["Judgement Day", "Soulfurnace"], "Furrow Mine": ["Earthsplitter", "Tremorfang"],
	"Mantlet": ["Phalanx", "Retribution"], "Lookout Post": ["Warmaster's Perch", "Vigil of the Fallen"],
	"Signal Pyre": ["Beacon of Doom", "The Everburning"], "Ember Hearth": ["Anvil of Heroes", "Lifeflame"],
	"Rime Sprayer": ["Hoarfrost Choir", "Winter's Maw"], "Frost Pit": ["Winterfang", "Jaws of the Glacier"],
	"Loose Scree": ["The Falling Mountain", "Cairnfall"], "Toll Gate": ["The King's Share", "Gate of the Dead"],
	"Runaway Cart": ["Hellbound Express", "The Midnight Haul"], "Cold Cairn": ["Tomb of Winter", "Crown of the Fells"] }

## Flasks are gone, and so is the relic that made room for more of them. A saved siege gets the one-time card that does the most like it.
const FLASKS := { "tide": "The Deep Spring", "lime": "The Deep Spring", "spirit": "The Deep Spring", "ink": "The Deep Spring", "mortar": "New Dawn",
	"oil": "New Dawn", "storm": "Dead Stop", "wine": "Finest Hour" }
const CUP := "cup"

## What isn't about cards in a saved siege, though a name may be the same: Scarecrow is an enemy too, and Wellspring a skill.
const OTHER := ["enemies", "queue", "plans", "sk", "eff", "led", "batch"]

static var _now := {}


## What this card is called now. Any other name stays.
static func now(name: String) -> String:
	if _now.is_empty():
		for to in OLD: for was in OLD[to]: for n in [was] + FORMS.get(was, []): _now[n] = to
	return _now.get(name, name)


# ---------------- the castle ----------------
## A saved castle: the copies become copies of the new card, whose rank is the higher of the two. What is too much is paid out.
static func castle(d: Dictionary) -> void:
	var m: Dictionary = d.meta
	_ranks(d, m)
	for name in m.owned.keys():
		if now(name) == name: continue
		var n = m.owned[name]
		m.owned.erase(name)
		if n is float: for i in clampi(int(n), 0, int(Num.N.maxCopies)): Meta.add_card(m, now(name))
	for x in [m] + J.arr(m.get("decks")):
		if x is Dictionary and x.get("kits") is Dictionary: for id in x.kits: x.kits[id] = _list(x.kits[id])
	Runebook.settle(m)
	m.deck = _deck(m, m.get("deck"))
	for x in J.arr(m.get("decks")): if x is Dictionary: x.cards = _deck(m, x.get("cards"))
	var offer = m.get("offer")
	if offer is Dictionary and J.arr(offer.get("cards")).any(func(c): return c is Dictionary and now(str(c.get("name"))) != c.get("name")): m.offer = null

	if d.omens.relics.has(CUP):  # the player chooses another one
		for l in [d.omens.relics, d.omens.carry]: l.erase(CUP)
		Prizes.win_relic(d)
	d.led.life.erase("hl:" + CUP)


static func _ranks(d: Dictionary, m: Dictionary) -> void:
	for name in m.ranks.keys():
		var to := now(name)
		if to == name: continue
		var two := [name, to].map(func(n): return clampf(m.ranks[n], 1.0, 3.0) if m.ranks.get(n) is float else 1.0)
		m.ranks.erase(name)
		if two.max() > 1.0: m.ranks[to] = two.max()
		for r in range(2, int(two.min()) + 1):  # the lower rank is paid back
			var cost: Dictionary = Meta.rank_cost(to, r)
			m.shards += cost.shards
			d.embers += cost.embers


static func _list(l: Variant) -> Array:
	return l.map(func(n): return Runes.key(now(Runes.card_of(n)), Runes.rune_of(n)) if n is String else n) if l is Array else []


## A deck that had all its cards, 30 of them once, gets others for those that are one too many.
static func _deck(m: Dictionary, l: Variant) -> Array:
	var was: Array = l if l is Array else []
	var cards := []
	for n in _list(was):
		if not n is String or not Cards.CARD.has(Runes.card_of(n)) or cards.count(n) < Runebook.copies(m, n): cards.append(n)
	if not was.size() in [30,
		int(Meta.DECK_SIZE)] or cards.size() == was.size() or cards.any(func(n): return not n is String or not Cards.CARD.has(Runes.card_of(n))): return cards
	var free := {}
	for c in Meta.pool(m):
		var n: float = Runebook.copies(m, c.name) - cards.count(c.name)
		if n > 0.0: free[c.name] = n
	return Combos.fill(cards, free, was.size()).deck


# ---------------- a siege ----------------
## The saved data of a siege with every card under its name of now.
static func names(o: Dictionary) -> Dictionary:
	var out := {}
	for k in o: out[k] = o[k] if k in OTHER else _named(o[k])
	return out


static func _named(v: Variant) -> Variant:
	if v is String: return now(v)
	if v is Array: return v.map(_named)
	if not v is Dictionary: return v
	var out := {}
	for k in v:
		var to: Variant = now(k) if k is String else k
		var its = _named(v[k])
		out[to] = maxf(out[to], its) if out.get(to) is float and its is float else its
	return out


## A building or equip whose new card is of another kind goes to the discard pile, and a spell that lasts ends.
static func settle(s: Dictionary) -> void:
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and _kind(s, t.card.name) != "turret": Board.clear_tower(s, i)
		elif t != null: t.equips = _worn(s, t.equips)
		var f = s.back[i]
		if f != null and (_kind(s, f.card.name) != "fort" or not _stands(s, f, i)): Board.clear_fort(s, i)
		elif f != null and f.get("gear"): f.gear = _worn(s, f.gear)
	s.lasting = s.lasting.filter(func(l): return Fx.of(s, l.name).get("field") or Fx.of(s, l.name).get("next"))
	# an aimed damage spell also keeps hitting where it landed
	s.rains = s.rains.filter(func(r): return Fx.of(s, r.name).get("rain") or (r.get("at") != null and Fx.of(s, r.name).get("dmg")))
	s.later = s.later.filter(func(x): return _kind(s, x.name) == "spell")
	s.trapNames = J.once(s.trapNames)
	if s.lastLost and _kind(s, s.lastLost) != "turret": s.lastLost = ""
	Board.wake_traps(s)
	_spoils(s)


static func _kind(s: Dictionary, name: String) -> String:
	return Fx.of(s, name).get("k", "")


static func _stands(s: Dictionary, f: Dictionary, i: int) -> bool:
	return RealmMap.map_of(s.realm).sites[int(s.padIds[i])].on != Fx.is_monument(s, f.card.name)


static func _worn(s: Dictionary, all: Array) -> Array:
	Piles.to_pile(all.filter(func(q): return _kind(s, q.name) != "equip"), s.discard)
	return all.filter(func(q): return _kind(s, q.name) == "equip")


## Flasks become one-time cards, also those on offer, and the relic for them leaves.
static func _spoils(s: Dictionary) -> void:
	var was: Dictionary = s.sp  # with the fields of then
	for id in J.arr(was.get("flasks")): if FLASKS.has(id): Gifts.take(s, FLASKS[id])
	was.erase("flasks")
	for l in [s.sp.heirs] + ([s.sp.cfg.heirs] if s.sp.cfg else []): l.erase(CUP)
	for p in s.sp.picks:
		p.offers = p.offers.filter(func(o): return o.get("id") != CUP)
		for i in p.offers.size():
			if p.offers[i].t == "flask": p.offers[i] = { "t": "gift", "name": FLASKS[p.offers[i].id] }
	s.sp.picks = s.sp.picks.filter(func(p): return not p.offers.is_empty())
