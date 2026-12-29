class_name FallPage
## The page of a castle that has fallen, or was left behind: what the siege brought. `play` is play.gd.

static func show(play: Control, beaten: bool, moved: bool) -> void:
	var end: Dictionary = play.ended
	var d: Dictionary = play.d
	var boss: String = Lane.REALM_BOSS[play.s.realm]
	var sheet: Sheet = play.sheet
	sheet.page(false)
	var first_win: bool = beaten or end.firsts.has(boss)  # the last realm opens no other
	sheet.head(boss + " is beaten" if first_win else "You move on" if moved else "The castle has fallen", 96)
	sheet.add(HomePage.prepare_button(d, play.castle.open))
	if end.levelsGained:
		sheet.head("Level %s → %s" % [J.s(d.level - end.levelsGained), J.s(d.level)], 90, Look.PAPER)
		sheet.say("%.2f× damage" % pow(Num.N.dmgPerLevel, end.levelsGained), 40, Look.GREEN)
	var got := [[Flow.clock(end.lived), "Longest yet" if end.newBest else "Survived", "timer"], ["+" + Look.short(end.xp), "XP", "xp"],
		["+" + Look.short(end.embers), "Sparks", "embers"]]
	if end.shards: got.append(["+" + J.s(end.shards), "Shards", "shards"])
	sheet.totals(got)
	if play.s.get("omen"): sheet.add(OmenPage.marks(d, play.s.omen, play.s.lived0, OmenPage.prize_page.bind(play)))
	for l in _next(d, end, beaten, first_win): sheet.say(l, 40, Look.SEA)
	if end.packs: sheet.say("You win %s free packs." % J.s(end.packs), 40, Look.GOLD)
	sheet.add(Look.button("Rekindle", play.next_castle, true))


## What is new from now on.
static func _next(d: Dictionary, end: Dictionary, beaten: bool, first_win: bool) -> Array:
	var out := []
	if d.sieges == 1.0: out.append(Words.titled("tallow") + ", has seen the fires. He joins you at your next castle.")
	if beaten:
		var info := Words.realm(d.realm)
		var joins := " %s, can now join you." % Words.titled("brask") if d.realm == 1.0 else ""
		out.append("%s is open: %s. Its cards are in Packs.%s" % [info.name, info.tag, joins])
	elif first_win and not end.get("behind"): out.append("Every realm is cleared.")
	if end.get("behind"): out.append("Both free realms are cleared. %s comes next, with the full game." % Words.realm(Dynasty.FREE_REALMS).name)
	return out
