class_name BookPage
extends CastlePage
## The Chronicle: missions, deeds and their rewards, how far each Omen is, the enemies met, and the story so far.

const GROUP := { "Foes": "Enemies" }

var _open := { "Siege": true }
var _parts: Control  ## the buttons of the parts
var _rewards: Control  ## the heading over what deeds have given


func _init() -> void:
	part = "missions"


func enter(c: Castle) -> void:
	Deeds.check_deeds(c.d, _siege(c))
	Missions.check(c.d, _siege(c))
	Missions.refresh(c.d, _siege(c))
	if part == "missions" and not Missions.is_open(c.d): part = "deeds"
	if part == "omens" and not Prizes.due(c.d): part = "deeds"
	for k in Deeds.waiting(c.d): _open[Deeds.DEED[Deeds.parse_key(k).id].group] = true


## New missions come at midnight, also while the page is open.
func tick(c: Castle) -> void:
	if part != "missions": return
	var were := J.json(c.d.missions)
	Missions.refresh(c.d, _siege(c))
	if J.json(c.d.missions) != were: c.refresh()


func build(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var all := Deeds.waiting(d)
	var foes := all.filter(func(k): return k.begins_with("foe:")).size()
	var deeds := all.size() - foes
	var first := [["missions", "Missions", "", Parts.DOT if Missions.waiting(d) else ""]] if Missions.is_open(d) else []
	var omens := [["omens", "Omens", "", ""]] if Prizes.due(d) else []
	var more := [["deeds", "Deeds", "", Parts.DOT if deeds else ""]] + omens + [["foes", "Enemies", "", Parts.DOT if foes else ""], ["story", "Story", "", ""]]
	_parts = Parts.choices(first + more, part, func(id): c.go("book:" + id))
	_rewards = _parts.get_child(first.size())
	c.bar.add_child(_parts)
	match part:
		"missions": _missions(c, box)
		"deeds": _deeds(c, box)
		"omens": OmenList.build(c, box)
		"foes": _foes(c, box)
		"story": _story(c, box)


func _siege(c: Castle) -> Variant:
	return null if c.play.ended else c.play.s


# ---------------- missions ----------------
func _missions(c: Castle, box: VBoxContainer) -> void:
	var now := J.now()
	for list in Missions.PAY:
		var slots: Array = c.d.missions[list]
		var done: int = slots.filter(func(m): return m.done >= 0.0).size()
		var head := Parts.line([Parts.grow(Look.label("Today" if list == "daily" else "This week", 56, Look.GOLD, Look.title))])
		var when := "in " + Parts.clock(Missions.to_midnight(now)) if list == "daily" else "on Monday"
		if done: head.add_child(Parts.middle(Look.label("New mission%s %s" % ["" if done == 1 else "s", when], 34, Look.DIM)))
		box.add_child(head)
		for i in slots.size(): box.add_child(_mission(c, list, i))


func _mission(c: Castle, list: String, i: int) -> Control:
	var d := c.d
	var m: Dictionary = d.missions[list][i]
	var x: Dictionary = Missions.MISSION[m.id]
	var top := Parts.line([Parts.grow(Look.label(Missions.text(m), 42, Look.DIM if m.paid else Look.PAPER, Look.bold))], 20)
	top.get_child(0).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var v := Parts.column(12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(top)
	if m.paid: top.add_child(Look.label("Done", 38, Look.GREEN, Look.bold))
	elif m.done >= 0.0:
		top.add_child(_pay(list))
		var b := Look.deal(["Claim"], func(): _claim_missions(c, [[list, i]]), true, 36)
		b.custom_minimum_size.y = 80
		top.add_child(Parts.middle(b))
	else:
		if Missions.can_swap(d, list, i):
			var b := Look.deal(["Swap"], func(): Missions.swap(d, list, i, _siege(c)); c.changed(), false, 34)
			b.custom_minimum_size.y = 76
			top.add_child(Parts.middle(b))
		var have: float = floorf(Missions.have(d, m, _siege(c)))
		var far := Look.label("%s / %s" % [J.loc(have), J.loc(x.n)], 36, Look.DIM, Look.bold)
		v.add_child(Parts.line([Parts.middle(Parts.bar(have / x.n, Look.GOLD)), far, _pay(list)], 24))
	var pic := Look.icon(x.icon, 84)
	if m.paid: pic.modulate.a = 0.45
	return Parts.plate(Parts.line([Parts.middle(pic), v], 28))


func _pay(list: String) -> Control:
	var h := Parts.line([], 20)
	for w in [["sparks", "embers"], ["shards", "shards"]]:
		var pays: float = Missions.PAY[list][w[0]]
		if pays: h.add_child(Parts.line([Look.label("+" + J.s(pays), 38, Look.PAPER, Look.bold), Look.icon(w[1], 40)], 6))
	return h


func _claim_missions(c: Castle, which: Array) -> void:
	var paid := which.map(func(w): return Missions.claim(c.d, w[0], w[1])).filter(func(p): return p != null)
	if not paid: return
	Missions.refresh(c.d, _siege(c))
	Prefs.buzz(20)
	Sound.play("claim")
	var sum := func(what: String) -> float: return paid.reduce(func(n, p): return n + p[what], 0.0)
	c.gains.send({ "embers": sum.call("sparks"), "shards": sum.call("shards") })
	c.changed()


# ---------------- deeds ----------------
func _deeds(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var soon = Unlocks.next_unlock(d)
	var top := Parts.line([], 20)
	if soon:
		var far := " (%s/%s)" % [J.s(minf(soon.have, soon.need)), J.s(soon.need)] if soon.need > 1.0 else ""
		top.add_child(Parts.grow(Parts.middle(Parts.note("[b]%s[/b]  %s%s" % [soon.name, soon.hint, far], 36))))
	else: top.add_child(Parts.grow(Control.new()))
	var keys := Deeds.waiting(d)
	if keys: top.add_child(Look.deal(["Claim all"], func(): _claim(c, keys), true))
	if keys or soon: box.add_child(top)
	if d.perks or d.foeSense:
		_rewards = _fold("rewards", "Your deed rewards", str(d.perks.size() + d.foeSense.size()), c)
		box.add_child(_rewards)
		if _open.get("rewards"):
			for p in d.perks: if Effects.PERKS.has(p): box.add_child(Parts.note("[b]%s[/b]  %s" % [Deeds.perk_name(p), Effects.PERKS[p].text], 36, Look.PAPER))
			for f in Deeds.FOES: if d.foeSense.has(f.id): box.add_child(Parts.note("+10%% damage to %s" % f.name, 36, Look.PAPER))
	for g in Deeds.GROUPS:
		if g == "Foes": continue
		var list: Array = Deeds.DEEDS.filter(func(x): return x.group == g and Deeds.deed_visible(d, x))
		if not list: continue
		var done := 0.0
		var all := 0
		for x in list:
			done += Deeds.tier_done(d, x.id)
			all += x.tiers.size()
		box.add_child(_fold(g, GROUP.get(g, g), "%s/%d" % [J.s(done), all], c))
		if _open.get(g):
			for x in list: box.add_child(_deed(c, x))


static func _count(x: Dictionary, have: float, goal: float) -> String:
	if x.cond.get("derived") == "year": return "%s / %s" % [J.s(have), J.s(goal)]
	return "%s / %s" % [Look.short(floorf(have)), Look.short(goal)]


## A heading that opens and closes what is under it.
func _fold(id: String, words: String, count: String, c: Castle) -> Button:
	var b := Look.button("", func(): _open[id] = not _open.get(id, false); c.refresh())
	Look.fill(b)
	b.custom_minimum_size.y = 92
	var sign_ := Look.label("▴" if _open.get(id) else "▾", 44, Look.GOLD)
	var h := Parts.line([Parts.grow(Look.label(words, 52, Look.GOLD, Look.title)), Look.label(count, 36, Look.DIM), sign_], 24)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for l in h.get_children(): l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(h)
	return b


func _deed(c: Castle, x: Dictionary) -> Control:
	var d := c.d
	var p: Dictionary = Deeds.progress(d, x, _siege(c))
	var hidden: bool = J.t(x.get("secret")) and p.tier == 0.0
	var v := Parts.column(8)
	var keys := _waiting(d, x.id)
	var tier: float = Deeds.parse_key(keys[-1]).tier if keys else minf(p.tier + 1.0, x.tiers.size())  # a reward that waits comes before the next goal
	var top := Parts.line([Parts.grow(Look.label("???" if hidden else x.name if p.done and not keys else Deeds.tier_name(x, tier), 42, Look.PAPER, Look.bold))])
	v.add_child(top)
	if hidden:
		var hint: bool = d.claims >= 10.0 or Deeds.DEEDS.any(func(y): return y.get("secret") and Deeds.tier_done(d, y.id) > 0.0)
		v.add_child(Parts.note("Hint: " + x.hint if hint else "A secret deed.", 36))
		return Parts.plate(v)
	if keys: for n in _claim_parts(c, keys): top.add_child(n)
	elif p.done: top.add_child(Look.label("Done", 36, Look.GREEN, Look.bold))
	else: top.add_child(_reward([Deeds.key_of(x.id, tier)]))
	var counts: bool = not keys and not p.done and not x.cond.get("check")
	v.add_child(_goal(Deeds.deed_text(x, tier), _count(x, p.v, p.next) if counts else ""))
	if counts: v.add_child(Parts.bar(p.v / maxf(1.0, p.next)))
	for k in keys if keys else [] if p.done else [Deeds.key_of(x.id, tier)]:  # what a perk does is read before the claim, on the same page
		var perk = Deeds.pays(k).get("perk")
		if perk: v.add_child(Parts.note("[b]%s[/b]  %s" % [Deeds.perk_name(perk), Effects.PERKS[perk].text], 36, Look.SEA))
	return Parts.plate(v)


## What a deed asks, and how far it is.
static func _goal(words: String, count: String) -> Control:
	return Parts.line([Parts.grow(Parts.note(words, 36)), Look.label(count, 36, Look.PAPER, Look.bold)], 20)


## The tiers of a deed whose reward waits for Claim, lowest first.
static func _waiting(d: Dictionary, id: String) -> Array:
	return Deeds.waiting(d).filter(func(k): return Deeds.parse_key(k).id == id)


## The rewards that wait on one deed, and the button that claims exactly those.
func _claim_parts(c: Castle, keys: Array) -> Array:
	var b := Look.deal(["Claim"], func(): _claim(c, keys), true, 36)
	b.custom_minimum_size.y = 80
	return [_reward(keys), b]


## What these tiers pay together.
func _reward(keys: Array) -> Control:
	var h := Parts.line([], 8)
	var all := keys.map(func(k): return Deeds.pays(k))
	var shards: float = all.reduce(func(sum, r): return sum + r.shards, 0.0)
	if shards: h.add_child(Parts.line([Look.label("+" + J.s(shards), 36, Look.PAPER, Look.bold), Look.icon("shards", 38)], 6))
	for r in all:
		if r.get("perk"): h.add_child(Look.label(Deeds.perk_name(r.perk), 34, Look.SEA, Look.bold))
		if r.get("title"): h.add_child(Look.label("“%s”" % r.title, 34, Look.SEA, Look.bold))
		if r.get("foeSense"): h.add_child(Look.label("+10% damage", 34, Look.SEA, Look.bold))
	return h


func _claim(c: Castle, keys: Array) -> void:
	var paid := keys.map(func(k): return Deeds.claim_deed(c.d, k)).filter(func(p): return p != null)
	if not paid: return
	Prefs.buzz(20)
	Sound.play("claim")
	var more := []
	for p in paid:
		if p.perk: more.append([Deeds.perk_name(p.perk), _kept.bind(c)])
		if p.title: more.append(["“%s”" % p.title, c.pages.home.titles.bind(c)])
		if p.foeSense: more.append(["+10%% damage to %s" % J.find(Deeds.FOES, func(x): return x.id == p.foeSense).name, _kept.bind(c)])
	c.gains.send({ "shards": paid.reduce(func(n, p): return n + p.shards, 0.0), "more": more })
	c.changed()


## Where on the screen the rewards of deeds are kept: their heading, the way to it, or the tab of the Chronicle.
func _kept(c: Castle) -> Control:
	return _rewards if c.tab == "book" and is_instance_valid(_rewards) else c.tab_button("book")


# ---------------- enemies ----------------
func _foes(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var unmet := HFlowContainer.new()
	for side in ["h_separation", "v_separation"]: unmet.add_theme_constant_override(side, 30)
	for f in Deeds.FOES:
		if f.realm >= d.meta.realms: continue
		var x: Dictionary = Deeds.DEED["foe:" + f.id]
		var kills: float = J.nn(d.led.life.get("k:" + f.id), 0.0)
		if not kills:
			unmet.add_child(Portrait.of(f, false))
			continue
		var tier := Deeds.tier_done(d, x.id)
		var v := Parts.column(6)
		var top := Parts.line([Parts.grow(Look.label(f.name, 46, Look.CORAL if f.boss else Look.PAPER, Look.title if f.boss else Look.bold))])
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(top)
		var keys := _waiting(d, x.id)
		if keys: for n in _claim_parts(c, keys): top.add_child(n)
		else: top.add_child(Look.label(Look.short(kills) + ("/" + Look.short(x.tiers[int(tier)]) if tier < x.tiers.size() else ""), 36, Look.DIM, Look.bold))
		v.add_child(Parts.note(f.trait, 36, Look.PAPER))
		for l in f.lore.slice(0, int(tier)): v.add_child(Parts.note("“%s”" % l, 34, Look.BRONZE))
		box.add_child(Parts.plate(Parts.line([Portrait.of(f, true), v], 26)))
	if unmet.get_child_count():
		box.add_child(Parts.title("Not met yet"))
		box.add_child(unmet)


# ---------------- the story ----------------
func _story(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	box.add_child(Parts.title("Kindlings"))
	for h in [Dynasty.house_sum(d)] + d.houses:
		var v := Parts.column(10)
		v.add_child(Parts.line([Parts.grow(Look.label(h.name, 46, Look.PAPER, Look.bold)), Look.label("Year %s" % J.s(h.from), 34, Look.DIM)]))
		var mutation: String = ", mutation: " + h.line if h.line else ""
		v.add_child(Parts.note("Longest siege %s, level %s, %s%s" % [Flow.clock(h.best), J.s(h.level), Parts.plural(h.heirs, "castle"), mutation]))
		for l in h.chron: v.add_child(Parts.note(l, 34, Look.PAPER))
		if not h.chron: v.add_child(Parts.note("No castle has fallen yet."))
		box.add_child(Parts.plate(v))
	for r in int(d.meta.realms):
		var info: Dictionary = Words.realm(r)
		box.add_child(Parts.title(info.name, info.tag))
		for h in J.data("heroes.json").filter(func(x): return x.collection == info.id):
			if Dynasty.heroes_open(d).has(h.id) and (h.id != "tallow" or Dynasty.hero_arrived(d)):
				box.add_child(Parts.note("[b]%s.[/b]  “%s”" % [Words.titled(h.id), h.lines.arrive], 36, Look.PAPER))
		for f in Deeds.FOES.filter(func(x): return x.realm == r and x.boss and d.led.life.get("b:" + x.id)):
			box.add_child(Parts.note("[b]%s, %s.[/b]  %s" % [f.name, f.tag, f.lore[0]], 36, Look.PAPER))
