class_name Store
## The one purchase, and Apple's question for a review. ios/plugins/store talks to Apple: a wish left in ASK goes to it, and IN says
## whether the full game is owned, what it costs in the player's own money, and how the last wish ended. Where there is no App Store
## the whole game is open. What was bought belongs to the device's Apple account and is never part of the save.

const ASK := "rekindle-store-ask"
const IN := "rekindle-store-in"
const KEY := "rekindle-review-v1"
const EARLY := true  ## the early bird price holds. Turn this off in the update that goes with the higher price.
const LATER := 4.99  ## the price in US dollars after that; at this price the early bird line goes by itself
const PATIENCE := 90.0  ## seconds a wish may take to be picked up
const LONGEST := 600.0  ## seconds a wish that was picked up may stay without an answer; what was bought opens the game even later
const AGAIN := 5.0  ## seconds between two questions for a price that is still missing

## When to ask for a review: on the page of a fallen castle, after a siege that went better than any before. Apple shows its
## question at most three times a year and may leave it out.
const SIEGES := 3.0  ## castles behind the player, so they know the game
const DAYS := 120.0  ## between two questions

static var HERE := OS.has_feature("ios")
static var says := {}
static var busy := ""  ## the wish that is being answered: "buy" or "restore"
static var pretend: Variant = null  ## the tester menu: owned or not, whatever the App Store says
static var _n := 0.0
static var _since := 0.0
static var _asked := 0.0  ## when the price was last asked for


static func boot() -> void:
	busy = ""
	says = {}
	_n = J.now()
	_read()
	_open()


static func _open() -> void:
	# until Apple has answered once nobody knows, and a castle read as locked would lose its hero and realm to a player who paid
	# a test build stays open until App Store Connect knows the purchase, or testers would stand before a door nobody can open
	Dynasty.full = pretend if pretend is bool else not HERE or says.is_empty() or says.get("full") == true or Tester.allowed and price() == ""


static func _read() -> void:
	var text = J.load_text(IN) if HERE else null
	if text: says = J.parse(text)


static func test(owned: Variant) -> void:
	pretend = owned
	_open()


static func ask(what: String) -> void:
	if not HERE or busy: return
	_n += 1.0
	if what in ["buy", "restore"]:
		busy = what
		_since = J.now()
	J.erase_text(ASK)  # or the wish before this one stays behind as its older copy
	J.save_text(ASK, J.json({ "do": what, "n": _n }))


## A game that started without a connection has no price yet. While the player looks at the offer it is asked for again.
static func ask_price() -> void:
	if price() or J.now() - _asked < AGAIN * 1000.0: return
	_asked = J.now()
	ask("look")


## Looks for an answer. Gives how the wish ended ("bought", "waiting", "restored", "none", "offline", "failed", or "back" when the
## player changed their mind), and "" while there is nothing new.
static func look() -> String:
	_read()
	_open()
	if not busy: return ""
	if says.get("answer") == _n:
		busy = ""
		return says.end if says.get("end") else "back"
	# Apple's own page can stay open for long, and then the wish has been picked up. One still lying there will not be.
	var waited := (J.now() - _since) / 1000.0
	if waited > PATIENCE and J.load_text(ASK) != null:
		J.erase_text(ASK)
		busy = ""
		return "failed"
	if waited > LONGEST:
		busy = ""
		return "back"
	return ""


# ---------------- the price ----------------
## As the App Store writes it, or "" when it could not be asked.
static func price() -> String:
	return str(says.get("price", ""))


## Is this the early bird price? In US dollars the App Store's own price tells when it has ended, also in an app without the update.
static func early() -> bool:
	return EARLY and price() != "" and not (says.get("currency") == "USD" and J.nn(says.get("amount"), LATER) >= LATER)


# ---------------- a review ----------------
static func review_due(d: Dictionary, end: Dictionary) -> bool:
	if not HERE or Tester.on or end.get("behind") or not end.get("newBest") or d.sieges < SIEGES or d.bosses.is_empty(): return false
	var last = J.load_text(KEY)
	return last == null or J.now() - J.nn(J.parse(last).get("at"), 0.0) > DAYS * 86400000.0


static func review() -> void:
	J.save_text(KEY, J.json({ "at": J.now() }))
	ask("review")
