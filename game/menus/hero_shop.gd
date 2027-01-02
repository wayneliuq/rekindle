class_name HeroShop
## What a hero who is with you sells for Shards: a page of Packs. Everything is always in stock, with its price under it, and one tap buys
## one copy; a hero's own cards are one set. Which cards a hero sells and for how much is in Meta (stock, shard_price, set_price).


## The button that leads to a hero's shop.
static func door(c: Castle, id: String, size: int) -> Button:
	var b := Look.deal(["Shop"], c.go.bind("packs:" + id), false, size)
	b.custom_minimum_size.y = 92 if size == 36 else 150
	return b


static func build(c: Castle, box: VBoxContainer, id: String) -> void:
	var h := Words.hero(id)
	c.bar.add_child(c.pages.packs._title("%s's shop" % h.name, "", func(): c.go("packs:")))
	var face := HeroCard.small(id, Heroes.rank_at(id, c.play.hero_deeds(id)), 200.0)
	var says := Look.rich("“%s”" % h.lines.shop, 40, Look.PAPER)
	box.add_child(Parts.plate(Parts.line([Parts.tile(face, HeroPage.open.bind(c, id)), Parts.middle(Parts.grow(says))], 32)))
	var all := Meta.stock(c.d.meta, id)
	var own := Cards.of_hero(id)
	if own:
		_shelf(c, box, id, "Only from " + h.name, own, Look.GOLD, false)
		box.add_child(_deal(c, Meta.set_price(c.d.meta, id), ["1 of each  "], Meta.buy_set.bind(c.d, id), 44))
		_shelf(c, box, id, "Also for sale", all)
		if all: box.add_child(_firsts())
		return
	box.add_child(_firsts())
	for r in ["Rare", "Uncommon", "Common"]:
		var some := all.filter(func(x): return x.rarity == r)
		_shelf(c, box, id, PacksPage._rares(r, some), some, PacksPage.RARITY[r])


static func _firsts() -> Control:
	return Parts.note("[center]The first copy of a single card costs %s times as much as each further copy.[/center]" % J.s(Meta.FIRST_COPY))


## The cards keep their places when one is bought, so a second tap never buys another card.
static func _shelf(c: Castle, box: VBoxContainer, id: String, words: String, cards: Array, color := Look.GOLD, single := true) -> void:
	if not cards: return
	var head := Parts.title(words)
	head.get_child(0).add_theme_color_override("font_color", color)
	box.add_child(head)
	cards.sort_custom(func(a, b): return [-Meta.copy_price(a.name), a.name] < [-Meta.copy_price(b.name), b.name])
	var names := cards.map(func(x): return x.name)
	var grid := Parts.grid()
	for n in names:
		var v := Parts.column(8)
		var have := Parts.line([c.pages.packs._owned(Meta.owned(c.d.meta, n), 32)])
		have.custom_minimum_size.y = 42
		v.add_child(have)
		if single:
			var left: bool = Meta.owned(c.d.meta, n) < Num.N.maxCopies
			v.add_child(_deal(c, Meta.shard_price(c.d.meta, n) if left else 0.0, [], Meta.buy_from.bind(c.d, id, n), 36))
		grid.add_child(Parts.tile(c.pages.packs._face(c, n), c.show_card.bind(n, names), v))
	box.add_child(grid)


## A button with a price in Shards that buys at one tap; a price of 0 means there is nothing more to buy.
static func _deal(c: Castle, price: float, words: Array, buy: Callable, size: int) -> Button:
	var b := Look.deal(words + [J.loc(price), "@shards"] if price else ["Complete"], func():
		if not buy.call(): return
		Prefs.buzz(20)
		Sound.play("coins")
		c.changed(), price > 0.0, size)
	b.custom_minimum_size.y = 92 if size == 36 else 130
	return Look.off(b, not price or c.d.meta.shards < price)
