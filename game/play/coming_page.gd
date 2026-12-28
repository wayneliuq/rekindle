class_name ComingPage
## The pages behind the tiles on the castle wall: one effect with its time and its text, or all that is coming. `play` is play.gd.

const TITLES := { Coming.SECONDS: "In seconds", Coming.WAVE: "With a wave", Coming.WHEN: "When something happens" }


static func tap(play: Control, tile: Dictionary) -> void:
	if tile.is_empty(): return
	if tile.has("more"): return list(play, "Coming up", play.hud.row.all)
	if tile.list.size() > 1: return list(play, "With the next wave", tile.list)
	one(play, tile.list[0])


## One effect. Its building stands out on the map behind the page.
static func one(play: Control, e: Dictionary) -> void:
	if e.id == "hero":  # a hero who is not on the map
		play.sheet.close()
		play._pick_hero(not play.field.chosen)
		return
	var sheet: Sheet = play.sheet
	sheet.page(true, false, 0.35)
	sheet.add(_face(play, e, 230.0))
	sheet.head(title(play.s, e), 72)
	sheet.say(time(e), 42, Look.CORAL if e.has("foe") else Look.SEA if e.has("ends") else Look.GOLD)
	sheet.say(says(play.s, e, 40), 40, Look.PAPER, play.keyword)
	play.field.focus = e.pads


static func list(play: Control, words: String, all: Array) -> void:
	var sheet: Sheet = play.sheet
	sheet.page()
	sheet.head(words, 76)
	for k in TITLES:
		var some := all.filter(func(e): return e.kind == k)
		if some.is_empty(): continue
		if some.size() < all.size(): sheet.add(Parts.title(TITLES[k]))
		for e in some: sheet.offer(_face(play, e, 150.0), title(play.s, e) + (" ×%d" % e.many if e.many > 1 else ""), time(e), says(play.s, e, 35), [],
			one.bind(play, e), play.keyword)


# ---------------- in words ----------------
static func title(s: Dictionary, e: Dictionary) -> String:
	if e.of.has("card"): return e.of.card
	if e.of.has("relic"): return Spoils.HEIR[e.of.relic].name
	if e.of.has("flask"): return J.find(Spoils.FLASKS, func(f): return f.id == e.of.flask).name
	if e.of.has("skill"): return e.of.skill
	if e.of.has("boss"): return e.of.boss.boss
	var hero := Words.hero(s.heroId)
	return hero.skills[int(e.of.hero) - 1].name if e.of.hero else hero.name


static func says(s: Dictionary, e: Dictionary, size: int) -> String:
	if e.of.has("card"): return Words.rules(Words.now_text(s, e.of.card, float(e.pads[0]) if _stands(s, e) else -1.0), size)
	if e.of.has("relic"): return Words.relic(e.of.relic, size)
	if e.of.has("flask"): return Words.rules(Spoils.FLASK[e.of.flask].text, size)
	if e.of.has("skill"): return Words.rules(Meta.SKILL[e.of.skill].text, size)
	if e.of.has("boss"): return Words.rules(e.of.say, size)
	var hero := Words.hero(s.heroId)
	return Words.rules(hero.skills[int(e.of.hero) - 1].text if e.of.hero else hero.kit.Trait, size)


## Is the card the building on its pad? An equip's numbers are its own.
static func _stands(s: Dictionary, e: Dictionary) -> bool:
	if e.pads.is_empty(): return false
	var on = J.nn(s.slots[e.pads[0]], s.back[e.pads[0]])
	return on != null and on.card.name == e.of.card


## When it comes: "In 7s, every 12s".
static func time(e: Dictionary) -> String:
	if e.has("ends"): return "%ds left" % ceili(e.left) if e.kind == Coming.SECONDS else Parts.plural(e.left, "wave") + " left"
	match e.kind:
		Coming.SECONDS:
			if e.get("still"): return Coming.STILL[e.still]
			return "In %ds" % maxi(1, ceili(e.left)) + ("" if e.has("once") else ", every %ss" % J.s(snappedf(e.every, 0.1)))
		Coming.WAVE:
			var when := "With the next wave" if e.left <= 1.0 else "In %s waves" % J.s(e.left)
			return when if e.has("once") or e.every <= 1.0 else when + ", every %s waves" % J.s(e.every)
	if e.has("used"): return "Ready again with the next wave"
	return "Ready" if not e.has("count") or e.count <= 1.0 else "%s to go" % J.s(e.count)


# ---------------- in pictures ----------------
static func picture(s: Dictionary, e: Dictionary) -> Texture2D:
	if e.of.has("card"): return Art.card(e.of.card)
	if e.of.has("relic"): return Art.spoil("relic", e.of.relic)
	if e.of.has("flask"): return Art.spoil("flask", e.of.flask)
	return HeroCard.portrait(s.heroId) if e.of.has("hero") else Art.icon("skills")


static func _face(play: Control, e: Dictionary, n: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(n, n)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * n / 94.0); ComingRow.face(c, e, Rect2(0, 0, 94, 94), play.s))
	return c
