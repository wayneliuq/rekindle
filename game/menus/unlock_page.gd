class_name UnlockPage
## The page of the full game: what it adds, what it costs, and the way to pay or to get an earlier purchase back. It opens once by
## itself, when the last free realm is won, and otherwise only from something with a lock on it. The numbers on it are counted, and what is
## still to come says so.

const SAY := { "waiting": "Waiting for approval. The full game opens as soon as Apple says yes.", "none": "This Apple account has not bought the full game.",
	"offline": "The App Store can't be reached. Please try again later.", "failed": "The purchase did not go through. Please try again later." }


static func shown(play: Control) -> bool:
	return play.tip.visible and play.tip._box.has_node("Unlock")


## Is there anything to sell? Also what puts the button into the settings, where an earlier purchase can be brought back.
static func sold() -> bool:
	return Store.HERE or not Dynasty.full


## Locks show from the second realm on. Before that nobody has to know.
static func shows(d: Dictionary) -> bool:
	return not Dynasty.full and d.meta.realms >= Dynasty.FREE_REALMS


## A button with a lock that leads here.
static func lock(words: String, play: Control, color := Look.PAPER) -> Button:
	var b := Look.deal(["@lock"] + ([words] if words else []), open.bind(play), false, 38)
	for l in b.find_children("*", "Label", true, false): l.add_theme_color_override("font_color", color)
	return b


## What the purchase adds: [icon, words].
static func adds() -> Array:
	var free := Dynasty.FREE_REALMS
	var cards := Cards.cards_in(float(Cards.REALMS.size())).size() - Cards.cards_in(free).size()
	var realms := range(int(free), Cards.REALMS.size()).map(func(r): return Words.realm(r).name)
	var heroes: int = J.data("heroes.json").size() - int(free) - Dynasty.FREE_HEROES
	var omens := Omens.ORDER.size() - Dynasty.FREE_OMENS.size()
	return [["house", "%d more realms: %s" % [realms.size(), " and ".join(realms)]],
		["cards", "%d more cards, in %d new packs" % [cards, realms.size()]],
		["skills", "%d more heroes, with cards of their own" % heroes],
		["dare", "%d more Omens, more skills and research to come" % omens],
		["spoils", "More content coming, all included"]]


static func open(play: Control, note := "") -> void:
	if Dynasty.full: return thanks(play)
	var tip: Sheet = play.tip
	var box: VBoxContainer = tip.page()
	_mark(box)
	tip.head("Unlock the full game", 84)
	_faces(play, box)
	_list(box)
	if Store.busy:
		tip.say("One moment…" if Store.busy == "buy" else "Asking the App Store…", 42, Look.DIM)
		return
	var waits := note == SAY.waiting
	if note: tip.say(note, 40, Look.GOLD if waits else Look.CORAL)
	var price := Store.price()
	if Store.HERE and Store.says.get("can") == false: tip.say("Purchases are turned off on this device.", 40, Look.DIM)
	elif waits: pass  # nothing more to press until the answer comes
	elif not price: tip.say(SAY.offline, 40, Look.DIM)
	else:
		if Store.early(): tip.say("Early bird price - thank you for playing our game", 40, Look.GOLD)
		var buy := Look.button("Unlock for " + price, _wish.bind(play, "buy"), true)
		buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		buy.custom_minimum_size.x = 760
		tip.add(buy)
	tip.say("No microtransactions, no ads, we promise.", 38, Look.DIM)
	tip.row([Look.button("Not now", tip.close), Look.button("Restore purchase", _wish.bind(play, "restore"))])


static func _mark(box: VBoxContainer) -> void:
	var n := Control.new()
	n.name = "Unlock"
	n.visible = false
	box.add_child(n)


static func _wish(play: Control, what: String) -> void:
	Store.ask(what)
	open(play)


## How a wish ended. The page says so if it is still open; a purchase itself is told by thanks().
static func heard(play: Control, how: String) -> void:
	if Dynasty.full:
		if shown(play): thanks(play)
	elif shown(play): open(play, SAY.get(how, ""))
	elif how == "waiting": play.flash("Waiting for approval", "The full game opens as soon as Apple says yes", Look.GOLD)


## The locks are gone, and one line over whatever is open says so.
static func thanks(play: Control) -> void:
	if shown(play): play.tip.close()
	var next := Words.realm(Dynasty.FREE_REALMS).name as String
	var boss: String = Lane.REALM_BOSS[int(Dynasty.FREE_REALMS) - 1]
	var then := "%s is ready for your next castle." % next if play.d.meta.realms > Dynasty.FREE_REALMS else "Defeat %s to reach %s." % [boss, next]
	play.crier.over("The full game is open", "Thank you for supporting Rekindle. " + then, Look.GOLD, 5.0)
	Sound.play("claim")


## Two heroes and a Rare card of each new pack.
static func _faces(play: Control, box: VBoxContainer) -> void:
	var h := Parts.line([], 20)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var heroes: Array = J.data("heroes.json").filter(func(x): return Cards.REALMS.find(x.collection) >= Dynasty.FREE_REALMS).map(func(x): return x.id)
	for r in range(int(Dynasty.FREE_REALMS), Cards.REALMS.size()).slice(0, 2):
		h.add_child(HeroCard.small(heroes[r - int(Dynasty.FREE_REALMS)], 1, 220.0))
		var best: Dictionary = J.find(Cards.CARDS, func(x): return x.collection == Cards.REALMS[r] and x.get("rarity") == "Rare" and not x.get("token"))
		h.add_child(CardFace.small(play.s, best.name, J.s(best.cost), Words.chips(play.s, best.name), 220.0))
	for n in h.get_children(): n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(h)


static func _list(box: VBoxContainer) -> void:
	var v := Parts.column(16)
	for x in adds():
		var words := Look.fit(Look.label(x[1], 42, Look.PAPER, Look.bold), 860.0)
		v.add_child(Parts.line([Parts.middle(Look.icon(x[0], 58)), Parts.grow(Parts.middle(words))], 22))
	box.add_child(Parts.plate(v))
