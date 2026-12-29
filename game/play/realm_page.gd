class_name RealmPage
## The realm's boss is beaten for the first time: which realm is open now, and whether the player goes there or fights on here. A siege has
## no end but the fall of its fortress, so both are fine. `play` is play.gd.

static func due(play: Control) -> bool:
	var s: Dictionary = play.s
	var boss: String = Lane.REALM_BOSS[int(s.realm)]
	return not s.told and s.bossKills.has(boss) and not play.d.gemsPaid.has("boss:" + boss)


## What there is to reach in this siege, "" once the next realm is open.
static func goal(play: Control) -> String:
	var realm: float = play.s.realm
	if realm + 1.0 >= Cards.REALMS.size() or play.d.meta.realms > realm + 1.0 or play.s.bossKills.has(Lane.REALM_BOSS[int(realm)]): return ""
	return "%s, the %sth boss, guards the way to %s" % [Lane.REALM_BOSS[int(realm)], J.s(Fx.REALM_LEN / 10.0), Words.realm(realm + 1.0).name]


static func show(play: Control) -> void:
	var s: Dictionary = play.s
	s.told = true
	var here: Dictionary = Words.realm(s.realm)
	var boss: String = Lane.REALM_BOSS[int(s.realm)]
	var last: bool = s.realm + 1.0 >= Cards.REALMS.size()
	var locked: bool = not last and not Dynasty.full and s.realm + 1.0 >= Dynasty.FREE_REALMS
	var sheet: Sheet = play.sheet
	sheet.page(false)
	sheet.say("%s is beaten" % boss, 44, Look.PAPER)
	if last:
		sheet.head("Every realm is cleared", 96)
		_view(sheet, s.realm)
	else:
		var next: Dictionary = Words.realm(s.realm + 1.0)
		sheet.head("%s comes next" % next.name if locked else "%s is open" % next.name, 96)
		_view(sheet, s.realm + 1.0)
		sheet.say(next.tag + (", with the full game." if locked else ". Its cards are in Packs."), 42, Look.SEA)
	sheet.say("This siege goes on for as long as you have lives, and enemies keep getting stronger. "
		+ "You keep your XP, Sparks and Shards when you leave.", 40)
	var go := "Finish this siege" if last or locked else "Go to %s" % Words.realm(s.realm + 1.0).name
	sheet.add(Look.button(go, func(): play.finish_siege(true), not last and not locked))
	sheet.add(Look.button("Keep playing in %s" % here.name, sheet.close, last or locked))
	sheet.say("You can also leave later: Menu, then Move on.", 34, Look.DIM)
	Sound.play("learn")
	play.save()


## A look at the realm, as wide as the page.
static func _view(sheet: Sheet, realm: float) -> void:
	var t := TextureRect.new()
	t.texture = Art.tex("realm%d/map.webp" % int(realm + 1.0))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size.y = 460
	t.clip_contents = true
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add(t)
