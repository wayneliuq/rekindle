class_name BookPage
extends RefCounted
## The Chronicle: deeds and their rewards, the enemies met, and the story so far.

const GROUP := { "Foes": "Enemies" }

var part := "deeds"
var _open := { "Siege": true }


func enter(c: Castle) -> void:
	Deeds.check_deeds(c.d, null if c.play.ended else c.play.s)
	Deeds.refresh_decrees(c.d, J.now(), null if c.play.ended else c.play.s)
	for k in c.d.claim: _open[Deeds.DEED[Deeds.parse_key(k).id].group] = true


func tick(_c: Castle) -> void: pass


func build(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var foes := d.claim.filter(func(k): return k.begins_with("foe:")).size() as int
	var deeds: int = d.claim.size() - foes
	c.bar.add_child(Parts.choices([["deeds", "Deeds", "", str(deeds) if deeds else ""], ["foes", "Enemies", "", str(foes) if foes else ""], ["story", "Story", "", ""]], part, func(id): c.go("book:" + id)))
	match part:
		"deeds": _deeds(c, box)
		"foes": _foes(c, box)
		"story": _story(c, box)


func _siege(c: Castle) -> Variant:
	return null if c.play.ended else c.play.s


# ---------------- deeds ----------------
func _deeds(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	if d.claim: box.add_child(Look.deal(["Claim all (%d)" % d.claim.size()], func(): _claim(c, d.claim.duplicate()), true, 46))
	var soon = Unlocks.next_unlock(d)
	if soon and not J.g(soon.when, "derived") == "realms": box.add_child(Parts.note("Next: [b]%s[/b]. %s (%s/%s)." % [soon.name, soon.hint, J.s(minf(soon.have, soon.need)), J.s(soon.need)], 36, Look.PAPER))
	_decrees(c, box)
	if d.perks or d.foeSense:
		box.add_child(_fold("rewards", "Your deed rewards", str(d.perks.size() + d.foeSense.size()), c))
		if _open.get("rewards"):
			for p in d.perks: box.add_child(Parts.note("[b]%s[/b]  %s" % [Deeds.perk_name(p), Effects.PERKS[p].text], 36, Look.PAPER))
			for f in d.foeSense: box.add_child(Parts.note("[b]Foe-sense[/b]  +10%% damage to %s" % J.find(Deeds.FOES, func(x): return x.id == f).name, 36, Look.PAPER))
	for g in Deeds.GROUPS:
		if g == "Foes": continue
		var list: Array = Deeds.DEEDS.filter(func(x): return x.group == g and Deeds.deed_visible(d, x))
		if not list: continue
		var done := 0.0
		var all := 0
		for x in list:
			done += Deeds.tier_done(d, x.id)
			all += x.tiers.size()
		box.add_child(_fold(g, GROUP.get(g, g), "%s of %d" % [J.s(done), all], c))
		if _open.get(g):
			for x in list: box.add_child(_deed(c, x))


static func _count(x: Dictionary, have: float, goal: float) -> String:
	if x.cond.get("derived") == "year": return "%s / %s" % [J.s(have), J.s(goal)]
	return "%s / %s" % [Look.short(floorf(have)), Look.short(goal)]


## A heading that opens and closes what is under it.
func _fold(id: String, words: String, count: String, c: Castle) -> Button:
	var b := Look.button("", func(): _open[id] = not _open.get(id, false); c.refresh())
	b.custom_minimum_size.y = 104
	var h := Parts.line([Parts.grow(Look.label(words, 52, Look.GOLD, Look.title)), Look.label(count, 36, Look.DIM), Look.label("▴" if _open.get(id) else "▾", 44, Look.GOLD)], 24)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 30
	h.offset_right = -30
	for l in h.get_children(): l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(h)
	return b


func _deed(c: Castle, x: Dictionary) -> Control:
	var d := c.d
	var p: Dictionary = Deeds.progress(d, x, _siege(c))
	var hidden: bool = J.t(x.get("secret")) and p.tier == 0.0
	var v := Parts.column(8)
	var top := Parts.line([Parts.grow(Look.label("???" if hidden else x.name, 42, Look.PAPER, Look.bold))])
	if p.of > 1: top.add_child(_pips(p.tier, p.of))
	v.add_child(top)
	if hidden:
		var hint: bool = d.claims >= 10.0 or Deeds.DEEDS.any(func(y): return y.get("secret") and Deeds.tier_done(d, y.id) > 0.0)
		v.add_child(Parts.note("Hint: " + x.hint if hint else "A secret deed.", 36))
		return Parts.plate(v, Color(Look.BRONZE, 0.25))
	v.add_child(Parts.note(Deeds.deed_text(x, minf(p.tier + 1.0, x.tiers.size())), 36, Look.DIM if p.done else Look.PAPER))
	var foot := Parts.line([], 20)
	if p.done: foot.add_child(Look.label("Done", 36, Look.GREEN, Look.bold))
	else:
		if not x.cond.get("check"):
			foot.add_child(Parts.middle(Parts.bar(p.v / maxf(1.0, p.next))))
			foot.add_child(Look.label(_count(x, p.v, p.next), 34, Look.DIM))
		foot.add_child(_reward(J.at(x.reward, p.tier)))
	v.add_child(foot)
	_claims(c, x.id, v)
	return Parts.plate(v, Look.GOLD if d.claim.any(func(k): return Deeds.parse_key(k).id == x.id) else Color(Look.BRONZE, 0.45))


func _claims(c: Castle, id: String, v: VBoxContainer) -> void:
	var keys: Array = c.d.claim.filter(func(k): return Deeds.parse_key(k).id == id)
	if not keys: return
	var tiers := ", ".join(keys.map(func(k): return Deeds.ROMAN[int(Deeds.parse_key(k).tier)]))
	v.add_child(Look.deal(["Claim " + tiers if Deeds.DEED[id].tiers.size() > 1 else "Claim"], func(): _claim(c, keys), true))


func _pips(tier: float, of: int) -> Control:
	var h := Parts.line([], 8)
	for i in of: h.add_child(Look.label(Deeds.ROMAN[i + 1], 32, Look.GOLD if i < tier else Color(Look.DIM, 0.45), Look.bold))
	return h


## What a tier pays. Card and banner looks are earned too, but nothing shows them yet, so they are not promised here.
func _reward(r: Variant) -> Control:
	var h := Parts.line([], 8)
	if not r: return h
	if r.get("shards"): h.add_child(Parts.line([Look.label("+" + J.s(r.shards), 36, Look.PAPER, Look.bold), Look.icon("shards", 38)], 6))
	if r.get("perk"): h.add_child(Look.label(Deeds.perk_name(r.perk), 34, Look.SEA, Look.bold))
	if r.get("title"): h.add_child(Look.label("“%s”" % r.title, 34, Look.SEA, Look.bold))
	if r.get("foeSense"): h.add_child(Look.label("+10% damage", 34, Look.SEA, Look.bold))
	return h


func _claim(c: Castle, keys: Array) -> void:
	var paid := keys.map(func(k): return Deeds.claim_deed(c.d, k)).filter(func(p): return p != null)
	if not paid: return
	Deeds.refresh_decrees(c.d, J.now(), _siege(c))
	Input.vibrate_handheld(20)
	c.changed()
	var shards := 0.0
	var more := []
	for p in paid:
		shards += p.shards
		if p.perk: more.append("[b]%s[/b]  %s" % [Deeds.perk_name(p.perk), Words.icons(Effects.PERKS[p.perk].text, 38)])
		if p.title: more.append("You can now carry the title “%s”. Choose it in the Castle tab." % p.title)
		if p.foeSense: more.append("[b]Foe-sense[/b]  +10%% damage to %s" % J.find(Deeds.FOES, func(x): return x.id == p.foeSense).name)
	c.pop.page()
	c.pop.head(paid[0].name if paid.size() == 1 else "%d deeds claimed" % paid.size(), 76)
	c.pop.totals([["+" + J.s(shards), "Shards", "shards"]])
	for m in more: c.pop.say(m, 38)
	c.pop.row([Look.button("Close", c.pop.close)])


func _decrees(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	if not Unlocks.is_open(d, "decrees"): return
	box.add_child(Parts.title("Royal Decrees"))
	box.add_child(Parts.note("Finish a decree for +50% Shards from that deed. A new one arrives 4 hours later."))
	var today: String = Time.get_date_string_from_system(true)
	for i in d.decrees.slots.size():
		var k = d.decrees.slots[i]
		var v := Parts.column(8)
		if not k: v.add_child(Parts.note("New decree in " + Parts.clock(d.decrees.refill[i] - J.now()), 36))
		else:
			var key: Dictionary = Deeds.parse_key(k)
			var x: Dictionary = Deeds.DEED[key.id]
			var p: Dictionary = Deeds.progress(d, x, _siege(c))
			var pay: float = J.nn(J.g(J.at(x.reward, key.tier - 1.0), "shards"), 0.0)
			var goal: float = x.tiers[int(key.tier) - 1]
			var top := Parts.line([Parts.grow(Look.label(Deeds.tier_name(x, key.tier), 42, Look.PAPER, Look.bold)), Look.label("+" + J.s(pay + maxf(3.0, J.rnd(pay * 0.5))), 38, Look.PAPER, Look.bold), Look.icon("shards", 40)], 8)
			v.add_child(top)
			v.add_child(Parts.note(Deeds.deed_text(x, key.tier), 36, Look.PAPER))
			var foot := Parts.line([Parts.middle(Parts.bar(p.v / maxf(1.0, goal), Look.GOLD)), Parts.middle(Look.label(_count(x, p.v, goal), 34, Look.DIM))], 20)
			if d.decrees.reroll != today:
				var swap := Look.button("Swap", func(): Deeds.reroll_decree(d, float(i), today, _siege(c)); c.changed())
				swap.custom_minimum_size = Vector2(170, 90)
				foot.add_child(swap)
			v.add_child(foot)
		box.add_child(Parts.plate(v, Color(Look.GOLD, 0.6)))
	if d.decrees.reroll != today: box.add_child(Parts.note("You can swap one decree a day."))


# ---------------- enemies ----------------
func _foes(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	for f in Deeds.FOES:
		if f.realm >= d.meta.realms: continue
		var x: Dictionary = Deeds.DEED["foe:" + f.id]
		var kills: float = J.nn(d.led.life.get("k:" + f.id), 0.0)
		var tier := Deeds.tier_done(d, x.id)
		var v := Parts.column(6)
		v.add_child(Parts.line([Parts.grow(Look.label(f.name if kills else "???", 46, Look.CORAL if f.boss and kills else Look.PAPER, Look.title if f.boss else Look.bold)), _pips(tier, x.tiers.size())]))
		if not kills: v.add_child(Parts.note("You haven't defeated this boss yet." if f.boss else "You haven't met this enemy yet.", 34))
		else:
			v.add_child(Parts.note(f.tag, 34))
			v.add_child(Parts.note(f.trait, 36, Look.PAPER))
			v.add_child(Parts.note("Defeated: %s%s" % [Look.short(kills), " · next reward at %s" % Look.short(x.tiers[int(tier)]) if tier < x.tiers.size() else ""], 34))
			for l in f.lore.slice(0, int(tier)): v.add_child(Parts.note("“%s”" % l, 34, Look.BRONZE))
			_claims(c, x.id, v)
		box.add_child(Parts.plate(Parts.line([Portrait.of(f, kills > 0.0), v], 26), Color(Look.CORAL, 0.5) if f.boss else Color(Look.BRONZE, 0.45)))


# ---------------- the story ----------------
func _story(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	box.add_child(Parts.title("Kindlings"))
	for h in [Dynasty.house_sum(d)] + d.houses:
		var v := Parts.column(10)
		v.add_child(Parts.line([Parts.grow(Look.label(h.name, 46, Look.PAPER, Look.bold)), Look.label("Year %s" % J.s(h.from), 34, Look.DIM)]))
		v.add_child(Parts.note("Best wave %s · level %s · %s%s" % [J.s(h.best), J.s(h.level), Parts.plural(h.heirs, "castle"), " · mutation: " + h.line if h.line else ""]))
		for l in h.chron: v.add_child(Parts.note(l, 34, Look.PAPER))
		if not h.chron: v.add_child(Parts.note("No castle has fallen yet."))
		box.add_child(Parts.plate(v))
	var realms: Array = J.data("collections.json")
	for r in int(d.meta.realms):
		var info: Dictionary = J.find(realms, func(x): return x.id == Cards.REALMS[r])
		box.add_child(Parts.title(info.name, info.tag))
		for h in J.data("heroes.json").filter(func(x): return x.collection == info.id):
			if Dynasty.heroes_open(d).has(h.id) and (h.id != "tallow" or Dynasty.hero_arrived(d)): box.add_child(Parts.note("[b]%s, %s.[/b]  “%s”" % [h.name, h.tag, h.lines.arrive], 36, Look.PAPER))
		for f in Deeds.FOES.filter(func(x): return x.realm == r and x.boss and d.led.life.get("b:" + x.id)): box.add_child(Parts.note("[b]%s, %s.[/b]  %s" % [f.name, f.tag, f.lore[0]], 36, Look.PAPER))
