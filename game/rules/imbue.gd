class_name Imbue
## What a castle gets for the waves it skips: relics to fuse into one, then a card of its own deck to imbue. Both grow with the
## waves skipped. Everything is for this siege only.
##
## `s.sp.skip` waits for the player: { relics, take, cards, pick, x, fresh }. An imbued card carries `imb`: { p (its powers), n (how
## often it can be cast in a wave) } and its strength in `fpow`. A building is imbued by any of the cards that lie on it.

const FROM := [5.0, 35.0, 80.0]  ## a skip to these waves lets you choose 1, 2 and 3 powers, and cast an imbued spell as often in a wave
const FUSE := [[60.0, 3, 5], [35.0, 2, 5], [15.0, 2, 4], [0.0, 1, 3]]  ## from this wave: so many relics become one, out of so many
const STRONG := [[5.0, 1.3], [12.0, 1.5], [28.0, 2.0], [45.0, 3.0], [88.0, 5.0]]  ## a skip to this wave: how many times as strong
const TRAP := 0.25  ## of that, a Trap gains this part: staying all siege is worth the rest
const FOREVER := 99999.0  ## the waves an imbued Trap lasts
const LEVELS := 2.0
const FAR := 3.0
const WIDE := 1.5
const RALLY := 0.2
const ECHO := 0.5
const SOONER := 1.0

## A power: the kind of card that can have it ("" = any), its icon and its text.
const POWER := {
	"copy": ["", "cards", "Get a second copy."],
	"level": ["turret", "level", "Starts 2 levels higher."],
	"far": ["turret", "range", "+3 range."],
	"rally": ["turret", "call-wave", "Turrets in range attack 20% faster."],
	"back": ["turret", "rewind", "When destroyed, returns to your hand within 20s at the same level."],
	"echo": ["spell", "spell", "Is cast again at half strength."],
	"cheap": ["spell", "mana", "Costs 1."],
	"wide": ["spell", "range", "+50% range."],
	"draw": ["spell", "cards", "Draw 1."],
	"broad": ["fort", "range", "+50% range."],
	"drag": ["fort", "drag", "Enemies in range get Drag 1."],
	"soon": ["fort", "timer", "Your other Traps activate 20s sooner."] }

## Two or three relics as one: each gives a word, the last one what it is.
const NAMES := {
	"lantern": ["Shining", "Lantern"], "coin": ["Salted", "Coin"], "bellrope": ["Ringing", "Bell"], "spyglass": ["Farseeing", "Spyglass"],
	"plumb": ["Steady", "Plumb"], "feather": ["Feathered", "Quill"], "barnacle": ["Barnacled", "Plate"], "lamp": ["Glowing", "Lamp"],
	"quivers": ["Twin", "Quivers"], "conch": ["Echoing", "Conch"], "signet": ["Gilded", "Signet"], "stormglass": ["Stormy", "Hourglass"],
	"chain": ["Sunken", "Chain"], "drum": ["Thundering", "Drum"], "pin": ["Wandering", "Pin"], "dice": ["Lucky", "Dice"],
	"locket": ["Burning", "Locket"], "cup": ["Brimming", "Cup"], "thorns": ["Thorny", "Crown"], "glassheart": ["Fragile", "Heart"],
	"tooth": ["Biting", "Tooth"], "hungry": ["Hungry", "Tide"], "oathstone": ["Sworn", "Stone"], "sunken": ["Drowned", "Crown"],
	"fogfin": ["Foggy", "Fin"], "maw": ["Swallowing", "Maw"], "fluke": ["Chained", "Fluke"], "jaws": ["Thieving", "Jaws"], "wreckcrown": ["Wrecked", "Crown"],
	"sandpaws": ["Sandy", "Paws"], "shardtooth": ["Jagged", "Shard"], "mirrorplate": ["Mirrored", "Mirror"], "packfang": ["Howling", "Fang"],
	"sunmask": ["Sunlit", "Mask"], "oxyoke": ["Yoked", "Yoke"], "crowcoat": ["Tattered", "Coat"], "ploughblade": ["Ploughing", "Blade"],
	"gleansack": ["Gleaned", "Sack"], "billhook": ["Hedged", "Billhook"], "cagekey": ["Caged", "Key"], "driftheart": ["Drifting", "Snow"],
	"augerbit": ["Drilling", "Bit"], "shiftrope": ["Roped", "Rope"], "reevebell": ["Tolling", "Reeve"] }

static var shown: Dictionary = {}  ## the card whose numbers are being read, if it is unlike others of its name; every number of a card with its name is then its own


# ---------------- what a skip gives ----------------
static func many(to: float) -> int:
	return maxi(1, FROM.filter(func(w): return to >= w).size())


static func strength(to: float) -> float:
	for i in range(1, STRONG.size()):
		if to <= STRONG[i][0] or i == STRONG.size() - 1:
			var a: Array = STRONG[i - 1]
			var b: Array = STRONG[i]
			return snappedf(maxf(STRONG[0][1], a[1] + (b[1] - a[1]) * (to - a[0]) / (b[0] - a[0])), 0.1)
	return 1.0


static func _fuse(to: float) -> Array:
	return FUSE.filter(func(f): return to >= f[0])[0]


## Can this castle get relics or an imbued card at all? The first ones can't: they know no spoils yet.
static func is_open(s: Dictionary) -> bool:
	return s.sp.cfg != null


## How many relics a skip lets you fuse, as the page says before the skip.
static func relics(s: Dictionary, to: float) -> int:
	return mini(_fuse(to)[1], _relics(s).size()) if is_open(s) else 0


static func _relics(s: Dictionary) -> Array:
	return s.sp.cfg.heirs.filter(func(id): return not s.sp.heirs.has(id) and Spoils.works(s, id))


## A castle has skipped to wave `to`: what it may choose. The relic it would have started with is one of those it fuses.
static func begin(s: Dictionary, to: float) -> void:
	if not is_open(s): return
	var pool := _relics(s)
	var take: int = mini(_fuse(to)[1], pool.size())
	var show: Array = []
	while show.size() < _fuse(to)[2] and pool:
		var id: String = pool.pop_at(int(s.r.pick(pool.size())))
		if Spoils.HEIR[id].get("down") and show.any(func(x): return J.g(Spoils.HEIR[x], "down")): continue
		show.append(id)
	if show: s.sp.picks = s.sp.picks.filter(func(p): return p.from != "hoard")
	s.sp.skip = { "to": to, "relics": show, "take": mini(take, show.size()), "cards": roll(s, to), "pick": many(to), "x": strength(to), "fresh": 1 }
	_tidy(s)


## What the player still has to choose after the skip, or nothing.
static func waiting(s: Dictionary) -> Dictionary:
	return s.sp.skip


static func _tidy(s: Dictionary) -> void:
	if s.sp.skip.relics.is_empty() and s.sp.skip.cards.is_empty(): s.sp.skip = {}


# ---------------- the relics ----------------
static func fuse(s: Dictionary, ids: Array) -> bool:
	var w := waiting(s)
	if s.over or not w or ids.is_empty() or ids.size() != w.take or J.once(ids).size() != ids.size(): return false
	if not ids.all(func(id): return id in w.relics): return false
	for id in ids: Spoils.add_heir(s, id)
	if ids.size() > 1: s.sp.fused = ids.duplicate()
	s.sp.taken += 1.0
	Ledger.note(s.led, "sp")
	w.relics = []
	_tidy(s)
	return true


static func relic_name(ids: Array) -> String:
	if ids.size() == 1: return Spoils.HEIR[ids[0]].name
	return " ".join(ids.slice(0, -1).map(func(id): return NAMES[id][0]) + [NAMES[ids[-1]][1]])


## The relics of this siege as they are listed: the fused ones are one.
static func listed(s: Dictionary) -> Array:
	var one: Array = s.sp.fused
	var out := []
	for id in s.sp.heirs:
		if not id in one: out.append([id])
		elif id == one[0]: out.append(one)
	return out


# ---------------- the card ----------------
static func kind(s: Dictionary, name: String) -> String:
	return Fx.of(s, name).get("k", "")


## Cards that are worth the strength: those Temper changes, but no Seeds, Monuments and fused cards, and no spell that leaves the deck,
## lasts for waves or works once a wave.
static func good(s: Dictionary, name: String) -> bool:
	var fx = Fx.of(s, name)
	if fx.is_empty() or Fusion.is_result(name) or not fx.k in ["turret", "spell", "fort"] or not Spoils.gains(s, name): return false
	if fx.k == "turret": return not fx.get("sow")
	if fx.k == "fort": return not Fx.is_monument(s, name)
	return not ["fuse", "spent", "once", "field", "next"].any(func(k): return fx.get(k))


## Can this card use the power?
static func fits(s: Dictionary, name: String, id: String) -> bool:
	var of_: String = POWER[id][0]
	if of_ and of_ != kind(s, name): return false
	match id:
		"cheap":
			var cost = Cards.ranked_cost(name, Fx.rank_in(s, name))
			return cost is float and cost >= 2.0
		"wide": return Aim.spell_aim(s, name) == "area"
	return true


## Three cards of the deck, a turret, a spell and a Trap if it has them, each with powers to choose from.
static func roll(s: Dictionary, to: float, not_ := []) -> Array:
	var all: Array = J.once((s.deck + s.discard + s.hand).map(func(c): return c.name)).filter(func(n): return good(s, n))
	all.sort()  # the same cards come whatever order the deck has
	all = Piles.shuffle(s, all)
	all = all.filter(func(n): return not n in not_) + all.filter(func(n): return n in not_)
	var out: Array = []
	for k in ["turret", "spell", "fort"]:
		var one = J.find(all, func(n): return kind(s, n) == k and not n in not_)
		if one != null: out.append(one)
	for n in all: if out.size() < 3 and not n in out: out.append(n)
	return out.map(func(n):
		var ids: Array = Piles.shuffle(s, POWER.keys().filter(func(id): return fits(s, n, id)))
		return { "name": n, "powers": ids.slice(0, 2 if to < FUSE[2][0] else 4) })


## Three other cards, once.
static func refresh(s: Dictionary) -> bool:
	var w := waiting(s)
	if not w or not can_refresh(s): return false
	w.fresh = 0
	w.cards = roll(s, w.to, w.cards.map(func(c): return c.name))
	return true


static func can_refresh(s: Dictionary) -> bool:
	var w := waiting(s)
	if not w or not w.fresh: return false
	var names: Array = w.cards.map(func(c): return c.name)
	return (s.deck + s.discard + s.hand).any(func(c): return not c.name in names and good(s, c.name))


## The card as it will be, from the one in the deck.
static func made(s: Dictionary, name: String, powers: Array) -> Dictionary:
	var w := waiting(s)
	var strong: float = 1.0 + (w.x - 1.0) * (TRAP if kind(s, name) == "fort" else 1.0)
	var c := { "uid": -1.0, "name": name, "disc": 0.0, "fpow": strong, "imb": { "p": powers.duplicate(), "n": float(w.pick) } }
	if "cheap" in powers: c.pdisc = 99.0  # a discount never takes a card below 1 mana
	return c


static func imbue(s: Dictionary, at: int, powers: Array) -> bool:
	var w := waiting(s)
	if s.over or not w or w.relics or at < 0 or at >= w.cards.size(): return false
	var o: Dictionary = w.cards[at]
	if powers.size() != mini(w.pick, o.powers.size()) or J.once(powers).size() != powers.size() or not powers.all(func(id): return id in o.powers): return false
	var c = null
	for pile in [s.hand, s.deck, s.discard]:
		if c != null: break
		for x in pile:
			if x.name == o.name:
				c = x
				pile.erase(x)
				break
	if c == null: c = Fx.inst(s, o.name)
	c = J.mix([c, made(s, o.name, powers), { "uid": c.uid }])
	s.sp.imbued = true
	_hand(s, c)
	if "copy" in powers: _hand(s, J.mix([c, { "uid": J.post(s, "uid", 1.0), "imb": c.imb.duplicate(true) }]))
	s.sp.taken += 1.0
	Ledger.note(s.led, "sp")
	s.sp.skip = {}
	return true


## Into the hand, or on top of the deck when the hand is full.
static func _hand(s: Dictionary, c: Dictionary) -> void:
	if s.hand.size() < s.handMax: s.hand.append(c)
	else: s.deck.append(c)


## Chooses for the player: autoplay after a while, bots, and a wave that is called without choosing.
static func auto(s: Dictionary) -> void:
	var w := waiting(s)
	if w and w.relics:
		var ids: Array = w.relics.duplicate()
		ids.sort_custom(func(a, b): return Spoils.offer_score(s, { "t": "heir", "id": a }) > Spoils.offer_score(s, { "t": "heir", "id": b }))
		fuse(s, ids.slice(0, w.take))
	w = waiting(s)
	if w: imbue(s, 0, w.cards[0].powers.slice(0, w.pick))


# ---------------- what an imbued card does ----------------
static func has(c: Variant, id: String) -> bool:
	return c != null and c.get("imb") != null and id in c.imb.p


## The imbued card among those that lie on this building, or null.
static func on(b: Variant) -> Variant:
	if b.card.get("imb"): return b.card
	for c in b.copies: if c.get("imb"): return c
	return null


static func on_has(s: Dictionary, b: Variant, id: String) -> bool:
	return (s.sp.imbued or shown) and b != null and has(on(b), id)


static func lasts(b: Variant) -> bool:
	return b.left > FOREVER * 0.5


## What a turret starts with, from the card it is built of. `lv0` is the level it had when it fell.
static func levels(c: Dictionary) -> float:
	return LEVELS if has(c, "level") and not c.get("lv0") else 0.0


## How much further a turret reaches, in map units.
static func far(s: Dictionary, t: Dictionary) -> float:
	return FAR * Num.N.rangeUnit if on_has(s, t, "far") else 0.0


## A spell that can be cast again this wave comes straight back.
static func again(s: Dictionary, c: Dictionary) -> bool:
	if not c.get("imb"): return false
	if c.imb.get("w") != s.wave:
		c.imb.w = s.wave
		c.imb.t = 0.0
	c.imb.t += 1.0
	return c.imb.t < c.imb.n


## A turret falls: its card remembers the level.
static func fallen(s: Dictionary, t: Dictionary) -> void:
	if not on_has(s, t, "back"): return
	var c: Dictionary = on(t)
	c.lv0 = t.lvl
	c.back = true


## A new round: imbued spells and fallen turrets come back to the hand.
static func called(s: Dictionary) -> void:
	if not s.sp.imbued: return
	for pile in ["deck", "discard"]:
		for c in s[pile].filter(func(x): return x.get("imb") and (x.get("back") or kind(s, x.name) == "spell")):
			s[pile].erase(c)
			_hand(s, c)
	for c in s.hand: c.erase("back")


## How many waves sooner this Trap activates.
static func sooner(s: Dictionary, f: Dictionary) -> float:
	if not s.sp.imbued: return 0.0
	return SOONER if s.back.any(func(b): return b != null and b.uid != f.uid and has(on(b), "soon")) else 0.0


## Traps whose time has come because another one stands there now.
static func wake(s: Dictionary) -> void:
	if not s.sp.imbued: return
	for i in s.back.size():
		var f = s.back[i]
		if f != null and not Fx.trap_on(f) and sooner(s, f) and Flow.now(s) >= f.armAt - sooner(s, f): Board.activate(s, f, i, "armed")


## Reads numbers as this very card has them: its strength, levels and range, and what playing it now would add (Show.ready).
static func read(c: Dictionary, what: Callable) -> Variant:
	var was := shown
	shown = c if c.get("imb") or c.get("start") or c.get("ready") else {}
	var out = what.call()
	shown = was
	return out


static func now(name: String) -> Dictionary:
	return shown if shown and shown.name == name else {}


## The powers of a card as lines: [icon, text]. What every imbued card of its kind does comes first.
static func lines(s: Dictionary, c: Dictionary) -> Array:
	if not c.get("imb"): return []
	var out := []
	if always(s, c): out.append([{ "spell": "rewind", "fort": "timer" }[kind(s, c.name)], always(s, c)])
	for id in c.imb.p: if id != "copy": out.append(POWER[id].slice(1))
	return out


## What the kind of card does when it is imbued.
static func always(s: Dictionary, c: Dictionary) -> String:
	match kind(s, c.name):
		"spell": return "Returns to your hand every 20s." + (" Can be cast %s times every 20s." % J.s(c.imb.n) if c.imb.n >= 2.0 else "")
		"fort": return "Works at once."
	return ""
