class_name BackPage
## The two pages of a player who comes back: what was earned meanwhile, and which castle to keep when two devices were played.
## `play` is play.gd.

static func away(play: Control) -> void:
	var got: Dictionary = play.d.away
	var sheet: Sheet = play.sheet
	sheet.page(false)
	sheet.about = "away"
	sheet.head("While you were away")
	sheet.say(Parts.plural(snappedf(got.mins / 60.0, 0.1), "hour") if got.mins >= 60.0 else Parts.plural(roundf(got.mins), "minute"), 40, Look.DIM)
	sheet.totals([["+" + Look.short(got.embers), "Sparks", "embers"], ["+" + Look.short(got.xp), "XP", "xp"]])
	if got.research: sheet.say("Research finished: %s." % ", ".join(got.research), 38, Look.SEA)
	sheet.add(Look.button("Collect", play.collect, true))


static func cloud(play: Control) -> void:
	var sheet: Sheet = play.sheet
	sheet.page(false)
	sheet.head("Which castle do you keep?")
	sheet.say("You also played on another device. The other castle is deleted.", 38, Look.DIM)
	var h := sheet.row([])
	for it in [["This device", play.d.level, play.d.sieges], ["iCloud", Cloud.waiting.level, Cloud.waiting.sieges]]:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for l in [Look.label(it[0], 42, Look.GOLD, Look.bold), Look.label("Level %s" % J.s(it[1]), 60, Look.PAPER, Look.bold),
			Look.label("Castle %s" % J.s(it[2] + 1.0), 36, Look.DIM)]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		h.add_child(v)
	sheet.row([Look.button("Keep this", play.keep_mine), Look.button("Use iCloud", play.take_cloud)])
