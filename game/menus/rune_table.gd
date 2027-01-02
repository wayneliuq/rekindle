class_name RuneTable
## The runes page of the Laboratory. On top lies the rune that was tapped with what it is made of, and the button that makes it. Below
## are all runes with how many of each are loose; a + marks those that can be made now.

const COLUMNS := 8
const GOES := {
	"any": "every card", "spare": "cards that cost 2 or more", "two": "cards that cost 2 or more",
	"cheap": "cards that cost 2 or more and deal damage, put statuses on enemies or strengthen",
	"lifts": "buildings, and cards that deal damage, put statuses on enemies or strengthen",
	"strong": "cards that deal damage, put statuses on enemies or strengthen",
	"hits": "spells and equips that deal damage, put statuses on enemies or strengthen",
	"spells": "spells that deal damage or put statuses on enemies", "guns": "turrets and Burst Traps",
	"again": "cards that give no mana and no lives", "zero": "cards that cost 1 or more and give no mana and no lives",
	"aimed": "spells that hit an area", "aim1": "spells that hit an area once", "builds": "turrets, Traps and Monuments",
	"priced": "buildings, and cards that deal damage, put statuses on enemies or strengthen, but not All-in cards",
	"scars": "spells and equips that deal damage, put statuses on enemies or strengthen", "blow": "spells that deal damage",
	"faith": "cards that cost 1 or more and give no mana, no lives and no Affinity", "self": "spells that deal damage or put statuses on enemies",
	"more": "turrets, Traps and Monuments", "choir": "turrets", "traps": "Burst Traps", "solo": "Monuments with a bonus that can double",
	"reach": "turrets, and Monuments that help turrets in range", "wears": "equips that deal damage, put statuses on enemies or strengthen",
}

var c: Castle
var on := ""  ## the rune on the table
var _came := []  ## what just became the rune on the table, for the next time the table is drawn


func build(castle: Castle, box: VBoxContainer) -> void:
	c = castle
	var m: Dictionary = c.d.meta
	if not on:
		var ready := Runes.all().filter(func(r): return Runebook.can_merge(m, r.name))
		on = ready[-1].name if ready else "Aqua"
	c.bar.add_child(_table(m))
	_came = []
	box.add_child(Parts.title("Level 1", "A random rune: 25% chance for each of the four"))
	var wide := (c.size.x - Look.EDGE * 2.0 - 3 * 14.0) * 0.6 / 4.0
	var ones := Parts.line(Runebook.level(1.0).map(func(r): return _stone(m, r.name, wide)), 14)
	var buy := Look.deal(["Random rune", J.s(Runebook.PRICE), "@shards"], _buy, true, 38)
	buy.custom_minimum_size.y = 130
	ones.add_child(Parts.grow(Parts.middle(Look.off(buy, m.shards < Runebook.PRICE))))
	box.add_child(ones)
	for level in [2.0, 3.0]:
		box.add_child(Parts.title("Level %s" % J.s(level)))
		var g := Parts.grid(COLUMNS)
		for side in ["h_separation", "v_separation"]: g.add_theme_constant_override(side, 8)
		for r in Runebook.level(level):
			var v := Parts.column(0)
			v.add_child(_stone(m, r.name, floorf((c.size.x - Look.EDGE * 2.0 - 8.0 * (COLUMNS - 1)) / COLUMNS)))
			var l := Look.label(r.name, 25, Look.PAPER if r.name == on or Runebook.loose(m, r.name) else Look.DIM, Look.bold)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
			g.add_child(v)
		box.add_child(g)


func _stone(m: Dictionary, id: String, wide: float) -> Button:
	return RuneStone.button(id, wide, int(Runebook.loose(m, id)), look.bind(id), id == on, Runebook.can_merge(m, id))


func look(id: String) -> void:
	Sound.play("tap")
	on = id
	c.refresh()


# ---------------- the table ----------------
func _table(m: Dictionary) -> Control:
	var r := Runes.of(on)
	var words := Parts.column(14)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Look.label(on, 72, Look.GOLD, Look.title))
	words.add_child(Look.rich(RuneStone.says(on, 38, false), 38, Look.PAPER, c.play.keyword))
	words.add_child(Parts.note("Goes on %s." % GOES.get(r.on, "%s-less cards" % r.on), 32))
	words.add_child(_acts(m, r))
	return Parts.plate(Parts.line([RuneAltar.of(m, on, _came, look), Parts.grow(words)], 30), Color.TRANSPARENT, Color("1a2430", 0.96))


func _acts(m: Dictionary, r: Dictionary) -> Control:
	var out := Parts.line([], 16)
	if r.level > 1.0:
		out.add_child(Look.off(Look.deal(["Combine"], _merge, true, 42), not Runebook.can_merge(m, on)))
		var lacks: Dictionary = Runebook.bill(m, on).lacks
		if lacks and Runebook.loose(m, on) == 0.0:  # else the dark stones around it say so
			out.add_child(Parts.middle(Look.label("Missing", 32, Look.DIM)))
			for id in lacks: out.add_child(RuneStone.button(id, 84.0, int(lacks[id]), look.bind(id)))
			return out
	else: out.add_child(Look.off(Look.deal(["Trade 3 for 1"], _trade, false, 36), not Runebook.trade_bill(m, on)))
	if Runebook.loose(m, on) > 0.0: out.add_child(Look.deal(["Put on a card"], choose, false, 36))
	return out


func _buy() -> void:
	var id := Runebook.buy(c.d.meta)
	if not id: return
	on = id
	_came = [""]
	_done("flip")


func _merge() -> void:
	var of: Array = Runes.of(on).of
	if Runebook.merge(c.d.meta, on):
		_came = of
		_done("learn")


func _trade() -> void:
	var of: Dictionary = Runebook.trade_bill(c.d.meta, on)
	if Runebook.trade(c.d.meta, on):
		for id in of: for i in int(of[id]): _came.append(id)
		_done("learn")


func _done(sound: String) -> void:
	Prefs.buzz(20)
	Sound.play(sound)
	c.changed()


# ---------------- onto a card ----------------
## Every card of rank 3 that takes the rune on the table. A tap puts the rune on a copy and shows that card.
func choose() -> void:
	var m: Dictionary = c.d.meta
	var id := on
	var names: Array = Meta.pool(m).map(func(x): return x.name).filter(func(n):
		return Meta.rank_of(m, n) >= Runes.RANK and Runes.fits(n, id) and Runebook.copies(m, n) > 0.0)
	var deck: Array = Decks.open(c.d).cards
	names = Look.in_order(names.filter(deck.has)) + Look.in_order(names.filter(func(n): return not deck.has(n)))
	var box := c.pop.page()
	c.pop.beside(Art.rune(id), RuneStone.says(id, 38), 38, 130.0, c.play.keyword)
	if names.is_empty(): c.pop.say("None of your rank 3 cards without a rune takes %s." % id, 38, Look.DIM)
	var g := Parts.grid(4)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for n in names:
		g.add_child(Parts.tile(c.pages.deck.face_of(c, n, 226.0), func():
			var key := Runebook.put(c.d, n, id)
			if not key: return
			_done("lift")
			c.show_card(key, Runebook.on_card(m, n))))
	box.add_child(g)
