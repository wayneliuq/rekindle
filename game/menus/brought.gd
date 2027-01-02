class_name Brought
## What the last siege brought, on the castle page: how it ended and what it paid. What was paid flies from here to where it is kept,
## as the reward of a deed does.

var _sums: Control  ## the line with the numbers; what flies starts here


## Null once the next siege is being fought.
func plate(c: Castle) -> Control:
	var end: Dictionary = c.play.last
	if not end: return null
	var d := c.d
	var boss: String = Lane.REALM_BOSS[int(end.realm)]
	var first_win: bool = end.realmOpened != "" or end.firsts.has(boss)  # the last realm opens no other
	var v := Parts.column(16)
	var head := Look.label(boss + " is beaten" if first_win else "You moved on" if end.moved else "The castle has fallen", 64, Look.GOLD, Look.title)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var got := [[Flow.clock(end.lived), "Longest yet" if end.newBest else "Survived", "timer"], ["+" + Look.short(end.xp), "XP", "xp"],
		["+" + Look.short(end.embers), "Sparks", "embers"]]
	if end.shards: got.append(["+" + J.s(end.shards), "Shards", "shards"])
	_sums = Parts.totals(got)
	v.add_child(_sums)
	for l in _news(d, end, first_win): v.add_child(_line(l[0], l[1]))
	return Parts.plate(v)


static func _line(words: String, color: Color) -> RichTextLabel:
	var l := Parts.note("[center]%s[/center]" % words, 38, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Sends off what the siege paid, once, before the castle opens.
func send(c: Castle, end: Dictionary) -> void:
	var more := []
	if end.xp: more.append(["+%s XP" % Look.short(end.xp), c.pages.home.level_row.bind(c)])
	if end.packs: more.append([Parts.plural(end.packs, "free pack"), c.tab_button.bind("packs")])
	if end.embers or end.shards or more: Sound.play("claim")
	c.gains.send({ "embers": end.embers, "shards": end.shards, "more": more, "from": _start })


func _start() -> Vector2:
	return _sums.get_global_rect().get_center() if is_instance_valid(_sums) else Vector2.INF


## What is new from now on: words and their colour.
static func _news(d: Dictionary, end: Dictionary, first_win: bool) -> Array:
	var out := []
	if end.levelsGained:
		var up := [J.s(d.level - end.levelsGained), J.s(d.level), pow(Num.N.dmgPerLevel, end.levelsGained)]
		out.append(["[b]Level %s → %s[/b]: %.2f× damage" % up, Look.GREEN])
	if d.sieges == 1.0: out.append([Words.titled("tallow") + ", has seen the fires. He joins you at your next castle.", Look.SEA])
	if end.realmOpened:
		var to := Cards.REALMS.find(end.realmOpened)
		var info := Words.realm(to)
		var joins := " %s, can now join you." % Words.titled("brask") if to == 1 else ""
		out.append(["%s is open: %s. Its cards are in Packs.%s" % [info.name, info.tag, joins], Look.SEA])
	elif first_win and not end.get("behind"): out.append(["Every realm is cleared.", Look.SEA])
	if end.get("behind"): out.append(["Both free realms are cleared. %s comes next, with the full game." % Words.realm(Dynasty.FREE_REALMS).name, Look.SEA])
	return out
