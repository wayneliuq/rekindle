class_name CardPage
## One card whole, with its numbers. A card of the hand can be discarded here. `play` is play.gd.

## `among` is what a swipe goes through: uids of the hand, or cards of a list as decks name them.
static func show(play: Control, name: String, uid: float, among: Array) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var held: bool = play._index(uid) >= 0
	var this: Variant = name
	if held: this = uid
	var all := J.once(among) if among.has(this) else [this]
	var card := func(at: int) -> Dictionary: return _held(s, s.hand[play._index(all[at])]) if held else Runes.seen(all[at])
	var named := func(at: int) -> String: return card.call(at).name if held else Runes.card_of(all[at])
	var cost := func(at: int) -> String: return Hand.cost(s, card.call(at)) if held else Runes.printed(all[at])
	var turn := func(to: int) -> void: show(play, named.call(to) if held else all[to], all[to] if held else -1.0, all)
	sheet.page(true, true, 0.8)
	CardFace.page(sheet, s, all, all.find(this), named, cost, play.keyword, turn, card)
	var own: Dictionary = card.call(all.find(this))
	sheet.tags(Words.spoiled(s, Runes.card_of(name), own) + Raised.why(s, own), play.keyword)
	if held: _acts(play, s, own, uid)
	CardFace.evolutions(sheet, s, Runes.card_of(name), play.keyword)


static func _acts(play: Control, s: Dictionary, own: Dictionary, uid: float) -> void:
	var sheet: Sheet = play.sheet
	var held := Runes.held_up(s, own)
	if held: sheet.say("%s: %s." % [held[0], held[1].to_lower() if Runes.has(own, "Sanguis") else held[1]], 38, Look.CORAL)
	elif not Piles.can_afford(s, own):
		sheet.say("Not enough mana: this card costs %s %s" % [Hand.cost(s, own), Words.icons("◆", 38)], 38, Look.CORAL)
	var gives: Array = ["Discard for no mana"] if Piles.fades(own) else ["Discard for +" + J.s(CardPlay.salvage_mana(s) + RuneActs.gives(s, own)), "@mana"]
	sheet.act(Look.deal(gives, _discard.bind(play, uid)))


## A card of the hand as playing it now would have it, with how its cost is drawn.
static func _held(s: Dictionary, c: Dictionary) -> Dictionary:
	return Show.ready(s, c).merged({ "look": Hand.cost_look(s, c) })


static func _discard(play: Control, uid: float) -> void:
	var at: int = play._index(uid)
	play.sheet.close()
	if at >= 0 and CardPlay.salvage(play.s, at):
		Sound.play("discard")
		play.save()
	play.refresh()
