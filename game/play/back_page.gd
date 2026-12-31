class_name BackPage
## The page of a player who comes back to a castle that was also played on another device. `play` is play.gd.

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
