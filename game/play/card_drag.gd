class_name CardDrag
extends RefCounted
## A card pulled out of the hand: where it is, where it may go, and playing it once the finger lets go. `play` is play.gd.

var play: Control
var uid := -1.0  ## the card being dragged
var ghost := CardFace.new()  ## the card under the finger


func _init() -> void:
	ghost.z_index = 50
	ghost.visible = false


func on() -> bool:
	return uid >= 0.0


func pull(card: float, at: Vector2) -> void:
	var i: int = play._index(card)
	if i < 0 or play.ended or play.discarding or play.covered():
		play.hand.cancel()
		return
	uid = card
	Sound.play("lift")
	play.field.picked = -1
	ghost.set_width(230)
	ghost.show_card(Hand.shown(play.s.hand[i], play.s, false))
	ghost.burn(0.0)
	ghost.visible = true
	move(at)


func move(at: Vector2) -> void:
	var i: int = play._index(uid)
	if i < 0: return cancel()
	var name: String = play.s.hand[i].name
	var free := Fx.target_kind(name) == "none" or _finds_its_own(name)
	var near: Dictionary = { "pad": -1, "site": -1 } if free else play.field.target(at, name)
	play.field.aim = { "name": name, "card": Show.ready(play.s, play.s.hand[i]), "pad": near.pad, "site": near.site, "at": at }
	var over_map: bool = at.y < play.hud.dock_y()
	if not Prefs.v.calm and Fx.of(play.s, name).get("spent"):  # one use: the card catches fire on its way out of the hand
		ghost.burn(CardBurn.SMOULDER * clampf((play.hud.dock_y() - at.y) / 260.0, 0.0, 1.0))
	# over the map the card gets out of the way: small, above and beside the finger
	ghost.scale = Vector2.ONE * (0.62 if over_map else 1.0)
	ghost.modulate.a = 0.85 if over_map else 1.0
	ghost.position = at - Vector2(ghost.size.x * 0.5, ghost.size.y * (1.12 if over_map else 0.7)) + (Vector2(0, -90) if over_map and free else Vector2.ZERO)


func cancel() -> void:
	uid = -1.0
	ghost.visible = false
	play.field.aim = {}
	play.hand.cancel()


func drop(at: Vector2) -> void:
	var i: int = play._index(uid)
	var seen: Vector2 = ghost.get_global_transform() * (ghost.size * 0.5)
	cancel()
	if i < 0 or play.ended or play.covered() or at.y >= play.hud.dock_y(): return
	var c: Dictionary = play.s.hand[i]
	if not Piles.can_afford(play.s, c):
		Sound.play("no")
		play.flash("Not enough mana", "Discard a card or call the next wave", Look.CORAL)
		return
	var ok := false
	if Fx.target_kind(c.name) == "none": ok = _cast(i, c, at, seen)
	elif _finds_its_own(c.name): ok = _equip(i, at)
	else: ok = _build(i, c, at)
	if ok:
		Prefs.buzz(15)
		play.save()
	play.refresh()


func _cast(i: int, c: Dictionary, at: Vector2, seen: Vector2) -> bool:
	var spot = play.field.spot(at)
	if spot == null: return false
	var fx = Fx.of(play.s, c.name)
	if fx.k == "spell" and (fx.get("choose") or fx.get("fuse")):
		play._ask = { "uid": c.uid, "at": spot, "px": at, "parts": [null, null] }
		ChoicePage.show(play)
		return false
	var ok: bool = CardPlay.play(play.s, i, -1.0, spot)
	if ok: play.moves.put_down(c.uid, seen if fx.get("spent") else at)
	else: play.flash("You can't cast that now", why_not(play.s, c), Look.CORAL)
	return ok


## An Equip under the Clumsy Smith: drop the card anywhere on the map.
func _finds_its_own(name: String) -> bool:
	return Omens.on(play.s, "smith") and Cards.CARD[name].type == "Equip"


func _equip(i: int, at: Vector2) -> bool:
	if play.field.spot(at) == null: return false
	play.field.loose = at
	var ok: bool = CardPlay.play(play.s, i)
	if ok: Sound.play("equip")
	else: play.flash("Build a turret first", "", Look.CORAL)
	return ok


func _build(i: int, c: Dictionary, at: Vector2) -> bool:
	var near: Dictionary = play.field.target(at, c.name)
	var pad: float = near.pad
	if pad < 0.0 and near.site >= 0: pad = Lane.open_pad(play.s, near.site)
	if pad < 0.0: return false
	var ok: bool = CardPlay.play(play.s, i, pad)
	if ok:
		play.field.pads.landed(int(pad))
		Sound.play("equip" if Cards.CARD[c.name].type == "Equip" else "build")
		if Evo.ready(J.nn(play.s.slots[pad], play.s.back[pad])): play._evolving = int(pad)
	else: play.flash("That can't go there", "", Look.CORAL)
	return ok


static func why_not(s: Dictionary, c: Dictionary) -> String:
	return "Only once a wave" if Fx.once_used(s, c.name) else "Nothing to do right now"
