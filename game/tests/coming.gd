extends "res://tests/kit.gd"
## Checks what the row on the castle wall is told (Coming): each clock names the moment its effect comes, and nothing in the game that
## says when it works is forgotten. A new card, Relic, skill or power with such a text fails here until the list knows it, or until
## ELSEWHERE says why it needs no tile.

## What a text says when something comes by itself: later, again and again, or once something else happens.
const TIMED := "(?i)\\b(when(?! played| they d| these enemies die| you lose)|whenever|(?<!once )every \\d+s|every \\d+(rd|th|nd)? waves?" \
	+ "|each wave(?! of| left| the cards)|each time|in \\d+ waves?:|next wave" \
	+ "|for \\d+s(?! (more|instead))|first [^.]* each wave|cast for free|\\d+s later|goes off)\\b"

## Texts with such words that nobody has to wait for.
const ELSEWHERE := {
	"at once, when you do it": ["Assay Tower", "White Silence", "signet", "Hold the Beat", "House Silver"],
	"what happens to an enemy that dies": ["Conflagration", "locket", "Brazier Tower", "Donkey Engine", "Cutpurse", "Steel Feathers", "shardtooth"],
	"counted on the building": ["The Old Barrow", "Heat Sink", "Gearwork Loader"],
	"the Affinity ring shows it": ["Cistern", "stormglass", "Overflow"],
	"the cost on the cards in the hand shows it": ["Two Banners", "The Warwolf"],
	"always so, or with each hit": ["Tripwire", "Wellspring", "Hoarder", "Stoker's Rhythm", "Ash Salvage", "Annealing", "Contraband", "House Call",
		"Shake Well",
		"Hood Off", "Marked Prey", "Clean Cut", "Spare Key", "Downbeat", "Cuttings", "At Your Service", "Long Memory", "Quick March", "Riptide Hook",
		"Heave", "quivers", "Buttress", "Splinters", "Abyssal Harpoon"],
	"a button of its own": ["Fresh Orders"],
	"seen on the map": ["Rootwork Mortar", "Scatter Seed"],
	"autoplay's own business": ["Standing Orders"] }

var timed := RegEx.create_from_string(TIMED)


func go() -> void:
	cards()
	others()
	bosses()
	seconds()
	fast()
	waves()
	once_a_wave()
	untouched()


func excused(name: String) -> bool:
	return ELSEWHERE.values().any(func(names): return names.has(name) or names.has(Evo.base(name)))


func by(s: Dictionary, what: String, name: Variant) -> Array:
	return Coming.list(s).filter(func(e): return e.of.get(what) == name)


## The first entry of a card.
func entry(s: Dictionary, name: String) -> Dictionary:
	var all := by(s, "card", name)
	return all[0] if all else {}


# ---------- nothing is forgotten ----------

## Tries all a card can do in a siege: stand on a pad, be worn, wait in the hand or the piles, be cast.
func shows(name: String, rank: float) -> bool:
	var s := bench({ "ranks": { Evo.base(name): rank } })
	s.wave = 1.0
	s.affEl = "Water"
	s.aff = 20.0
	if Evo.is_deal(name): s.deals = 1.0
	match Fx.of(s, name).k:
		"turret", "fort":
			var at := put(s, name)
			if at < 0: return false
			if s.back[at] != null and not Fx.trap_on(s.back[at]): Board.activate(s, s.back[at], at, "armed")
			return Coming.ring(s, at) >= 0.0 or not entry(s, name).is_empty()
		"equip":
			s.slots[put(s, "Archer Loft")].equips.append(Fx.inst(s, name))
			return not entry(s, name).is_empty()
	for pile in ["hand", "discard"]:
		s[pile] = [Fx.inst(s, name)]
		if entry(s, name): return true
	if Gifts.is_gift(name) or Fx.of(s, name).get("shield"): put(s, "Archer Loft")  # it is kept while it would do nothing, and a Shield needs a turret
	standing(s, 50.0, 2)
	for mode in Fx.of(s, name).get("choose", [null]).size():
		s.hand = [Fx.inst(s, name)]
		s.mana = 99.0
		s.onceW = {}
		CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0]), { "mode": mode } if Fx.of(s, name).has("choose") else {})
		if entry(s, name): return true
	return false


## It heals all the time, so there is nothing to wait for.
func mends(name: String, rank: float) -> bool:
	return J.t(Fx.of(bench({ "ranks": { Evo.base(name): rank } }), name).get("regen"))


func cards() -> void:
	var missed := []
	var many := 0
	for c in Cards.CARDS + Cards.CARD.values().filter(func(x): return x.has("say")):
		if excused(c.name): continue
		for rank in [1.0, 2.0, 3.0]:
			var text: String = Evo.kept(c.name, RankText.ranked_text(Evo.base(c.name), J.nn(c.get("text"), ""), rank)) + " " + J.nn(c.get("say"), "")
			if not timed.search(text) or mends(c.name, rank): continue
			many += 1
			if not shows(c.name, rank): missed.append("%s, rank %d: %s" % [c.name, rank, text])
	ok("%d cards at their ranks say when they work, and the row or a ring shows each %s" % [many, "\n".join(missed)], many > 100 and missed.is_empty())


## Relics, skills and the powers of heroes.
func others() -> void:
	var missed := []
	for h in Spoils.HEIRLOOMS:
		if not timed.search(h.text) and not h.text.contains("every") or excused(h.id): continue
		var s := bench()
		Spoils.put_on(s.eff, h.id)
		if by(s, "relic", h.id).is_empty(): missed.append(h.name)
	for name in Meta.SKILL:
		if not timed.search(Meta.SKILL[name].text) or excused(name): continue
		var s := bench({ "skills": { name: 1.0 } })
		if by(s, "skill", name).is_empty(): missed.append(name)
	for h in J.data("heroes.json"):
		for p in h.skills:
			if not timed.search(p.text) and not p.text.contains("Once ") or excused(p.name): continue
			var s := led(h.id)
			if h.id == "nye": s.hero.hedge = HeroFights._raise(s, 0.0, 30.0, 1.0)
			if by(s, "hero", p.rank).is_empty() and by(s, "hero", int(p.rank)).is_empty(): missed.append("%s: %s" % [h.name, p.name])
	ok("Relics, skills and powers too %s" % ", ".join(missed), missed.is_empty())


func bosses() -> void:
	var missed := []
	for f in J.data("foes.json"):
		if f.get("boss") and f.name != "The Day Shift" and not Bosses.turns(Art.BOSSES.get(f.name, f.name)): missed.append(f.name)
	ok("every boss with a clock has a tile %s" % ", ".join(missed), missed.is_empty())


# ---------- the moment is right ----------

## Runs until this entry's clock starts again, and gives how long that took. -1: it never did.
func until_again(s: Dictionary, name: String, most := 60.0) -> float:
	var from: float = s.t
	var last: float = entry(s, name).left
	while s.t - from < most:
		run(s, Num.N.tick)
		var e := entry(s, name)
		if e.is_empty(): return s.t - from
		if e.left > last + 0.5: return s.t - from
		last = e.left
	return -1.0


func seconds() -> void:
	var given := { "Winding Engine": func(s): return -s.aff, "Windmill Battery": func(s): return float(s.hand.size()),
		"The Drowned King": func(_s): return 0.0 }
	for name in given:
		var s := bench()
		var at := put(s, name)
		if not ok("%s stands" % name, at >= 0): continue
		if name.contains("Engine") or name.contains("King"): ok("%s waits while the road is empty" % name, entry(s, name).still == "road")
		standing(s, 90.0, 1)
		s.deck = range(3).map(func(_i): return Fx.inst(s, "Archer Loft"))
		s.affEl = "Water"
		s.aff = 5.0
		s.mana = 1.0
		run(s, 3.0)
		var says: float = entry(s, name).left
		var was: float = given[name].call(s)
		var took := until_again(s, name)
		ok("%s: said %.1fs, took %.1fs, and does what it says" % [name, says, took], absf(took - says) <= 0.25
			and (name == "The Drowned King" or given[name].call(s) > was))
	var s := bench()
	standing(s, 90.0, 1)
	give(s, "War Horn")
	var left: float = entry(s, "War Horn").left
	ok("War Horn runs out after %.0fs" % left, near(left, 15.0) and entry(s, "War Horn").ends)
	run(s, 30.2)
	ok("and then has no tile", entry(s, "War Horn").is_empty())


func fast() -> void:
	var s := bench()
	var bell := put(s, "Tide Bell")
	run(s, 1.0)
	ok("Tide Bell has a ring and no tile", near(Coming.ring(s, bell), 0.25, 0.15) and entry(s, "Tide Bell").is_empty())
	var pit := trap(s, "Spike Pit")
	run(s, 0.2)
	ok("a Burst Trap that waits for enemies is full", Coming.ring(s, pit) == 1.0)
	s.back[pit].armed = false
	s.back[pit].t = 1.0
	ok("and fills again after a Burst", near(Coming.ring(s, pit), 0.25))
	ok("a turret without a clock has no ring", Coming.ring(s, put(s, "Archer Loft")) < 0.0)


## Calls waves on an empty road, and gives with which of them `what` changes. -1: with none.
func calls_until(s: Dictionary, what: Callable, most := 12) -> int:
	for i in most:
		s.queue.clear()
		s.enemies.clear()
		s.hand.clear()
		s.mana = 0.0
		s.manaMax = 99.0
		var was = what.call(s)
		call_wave(s)
		if what.call(s) != was: return i + 1
	return -1


func waves() -> void:
	var drawn := func(s: Dictionary) -> bool: return not s.hand.is_empty()
	for passed in 4:
		for name in ["Oak Seed", "Spring Tide"]:
			var s := bench({ "deck": Cards.STARTER_DECK })
			call_wave(s)  # a siege begins with its first round
			if Fx.of(s, name).k == "spell":
				standing(s, 90.0, 1)
				s.roundAt = s.t
				give(s, name)
			else: put(s, name)
			calls_until(s, func(_s): return 0, passed)
			var e := entry(s, name)
			if e.is_empty(): continue  # already over, or a Trap that is further away
			var changes := { "Oak Seed": func(x): return x.slots.any(func(t): return t != null and t.card.name == "Warden Oak"),
				"Spring Tide": func(x): return x.lasting.is_empty() }
			var n := calls_until(s, changes[name])
			ok("%s after %d waves: said %s, came with %d" % [name, passed, J.s(e.left), n], n == roundi(e.left / Num.N.roundS))
	for x in [["bellrope", drawn], ["sunken", func(s):
			if s.hand.is_empty(): s.hand.append(Fx.inst(s, "Firebolt"))
			return s.hand[0].disc >= 99.0]]:
		for passed in 3:
			var s := bench({ "deck": Cards.STARTER_DECK })
			call_wave(s)  # a siege begins with its first round
			Spoils.put_on(s.eff, x[0])
			calls_until(s, func(_s): return 0, passed)
			var left: float = by(s, "relic", x[0])[0].left
			var n := calls_until(s, x[1])
			ok("%s after %d waves: said %s, came with %d" % [x[0], passed, J.s(left), n], n == roundi(left / Num.N.roundS))


func once_a_wave() -> void:
	var s := bench()
	s.hand = [Fx.inst(s, "Breakwater")]
	ok("Breakwater in the hand is ready", not entry(s, "Breakwater").has("used"))
	standing(s, 50.0, 1)
	s.hand = [Fx.inst(s, "Breakwater")]
	var was := entry(s, "Breakwater")
	Spells.reflex(s, "walls")
	ok("the row notices when the card casts itself", ComingRow.came(s, was, null))
	s.hand = [Fx.inst(s, "Breakwater")]
	ok("another one waits for the next wave", entry(s, "Breakwater").has("used"))
	var card := Hand.shown(s.hand[0], s)
	ok("and says so in the hand, where it can still be played", card.recast > 0.0 and card.rest == 0.0)
	s.hand.clear()
	s.onceW.clear()
	ok("a card you play yourself is no news", not ComingRow.came(s, was, null))


## Reading the list changes nothing, so looking at the screen never changes a battle.
func untouched() -> void:
	for h in ["halla", "nye", "vesper", "brask"]:
		var s := led(h, 3.0)
		for n in ["Winding Engine", "Mana Well", "Tide Bell", "Oak Seed"]: put(s, n)
		steps(s, 40)
		var was := JSON.stringify(s)
		Coming.list(s)
		for i in s.slots.size(): Coming.ring(s, i)
		ok("the list only reads (%s)" % h, JSON.stringify(s) == was)
