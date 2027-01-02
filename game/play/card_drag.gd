class_name CardDrag
extends RefCounted
## A card pulled out of the hand: where it is, where it may go, and playing it once the finger lets go. `play` is play.gd.

var play: Control:
	set(v):
		play = v
		play.field.slid.connect(func(): if on(): move(play.field.aim.at))  # the map moved under the finger
var uid := -1.0  ## the card being dragged
var ghost := CardFace.new()  ## the card under the finger
var _to := Vector2.ZERO  ## where the finger wants the card; the card follows a blink later, so that it has weight
var _big := 1.0
var _last := {}  ## the pad or plus the card was over last
var _since := 9.0  ## seconds since then

const LATE := 0.12  ## a drop this many seconds after slipping off a pad still counts for that pad


func _init() -> void:
	ghost.z_index = 50
	ghost.visible = false


func on() -> bool:
	return uid >= 0.0


func pull(card: float, at: Vector2) -> void:
	var i: int = play._index(card)
	if i < 0 or play.ended or play.covered():
		play.hand.cancel()
		return
	uid = card
	Sound.play("lift")
	play.field.picked = -1
	ghost.set_width(230)
	ghost.show_card(Hand.shown(play.s.hand[i], play.s))
	ghost.burn(0.0)
	ghost.visible = true
	_last = {}
	move(at)
	var face: CardFace = play.hand.face(card)
	if face and not Prefs.v.calm:  # it leaves from where it lies
		ghost.position = face.get_global_transform() * (face.size * 0.5) - ghost.pivot_offset
		ghost.scale = face.scale * face.size.x / ghost.size.x
		ghost.rotation = face.rotation
	else: _settle(1.0)


func move(at: Vector2) -> void:
	var i: int = play._index(uid)
	if i < 0: return cancel()
	var c: Dictionary = play.s.hand[i]
	var name: String = c.name
	var free := Fx.target_kind(name, c) == "none" or _finds_its_own(name)
	var near: Dictionary = { "pad": -1 } if free else _under(c, at)
	if near.pad >= 0:
		if play.field.aim and play.field.aim.pad != near.pad: Prefs.buzz(6, 0.3)  # the pad catches the card
		_last = near
		_since = 0.0
	play.field.aim = { "name": name, "card": Show.ready(play.s, c), "pad": near.pad, "at": at }
	play.field.pad_aim = { "kind": "plain", "site": near.site, "ok": true, "at": at, "sites": Pads.brought(play.s, c) } if near.has("site") else {}
	var over_map: bool = at.y < play.hud.dock_y() or on_deck(at)
	if not Prefs.v.calm and Fx.of(play.s, name).get("spent"):  # one use: the card catches fire on its way out of the hand
		ghost.burn(CardBurn.SMOULDER * clampf((play.hud.dock_y() - at.y) / 260.0, 0.0, 1.0))
	# over the map the card gets out of the way: small, above and beside the finger
	_big = 0.62 if over_map else 1.0
	ghost.modulate.a = 0.85 if over_map else 1.0
	_to = at - Vector2(ghost.size.x * 0.5, ghost.size.y * (1.12 if over_map else 0.7)) + (Vector2(0, -90) if over_map and free else Vector2.ZERO)
	if near.pad >= 0: _to += (play.field.pad_px(near.pad) - at) * 0.2  # drawn to the pad
	if Prefs.v.calm: _settle(1.0)


func tick(real: float) -> void:
	if not on(): return
	_since += real
	if not Prefs.v.calm: _settle(1.0 - exp(-real * 30.0))


## Brings the card this part of the way to the finger; it leans the way it goes.
func _settle(part: float) -> void:
	var far := _to - ghost.position
	ghost.position += far * part
	ghost.scale = ghost.scale.lerp(Vector2.ONE * _big, part)
	ghost.rotation = lerpf(ghost.rotation, 0.0 if part == 1.0 else clampf(far.x * 0.004, -0.24, 0.24), minf(1.0, part * 0.7))


func cancel() -> void:
	uid = -1.0
	ghost.visible = false
	play.field.aim = {}
	play.field.pad_aim = {}
	play.hand.cancel()


func drop(at: Vector2) -> void:
	var i: int = play._index(uid)
	var seen: Vector2 = ghost.get_global_transform() * (ghost.size * 0.5)
	var its := uid
	var near := _near(i, at)
	cancel()
	if i < 0: return
	if not _use(i, at, seen, near): play.hand.back(its, seen, ghost.scale.x * ghost.size.x)


## The pad or plus the card is dropped on.
func _near(i: int, at: Vector2) -> Dictionary:
	if i < 0: return {}
	if play.field.flicked():  # aimed at the map as it was, so what it was over since doesn't count
		play.field.aim = {}
		play.field.pad_aim = {}
		return _under(play.s.hand[i], at)
	var near := _under(play.s.hand[i], at)
	return _last if near.pad < 0 and _last and _since < LATE else near


## The pad for this card under the finger. Away from all of them a card with Praedium finds the "site" for its own.
func _under(c: Dictionary, at: Vector2) -> Dictionary:
	var near: Dictionary = play.field.target(at, c, play.field.aim)
	var sites := Pads.brought(play.s, c) if near.pad < 0 and at.y < play.hud.dock_y() else []
	if sites: near.site = play.field.free_site(at, play.field.pad_aim.get("site", -1.0), sites)
	return near


## Plays the card, or says why not.
func _use(i: int, at: Vector2, seen: Vector2, near: Dictionary) -> bool:
	if play.ended or play.covered(): return false
	if on_deck(at): return _swap(i, seen)
	if at.y >= play.hud.dock_y(): return false
	var c: Dictionary = play.s.hand[i]
	if not Piles.can_afford(play.s, c):
		Sound.play("no")
		var held := Runes.held_up(play.s, c)
		if held: play.flash(held[0], held[1], Look.CORAL)
		else: play.flash("Not enough mana", "A crystal fills every %s seconds" % J.s(snappedf(Flow.crystal_s(play.s), 0.1)), Look.CORAL)
		return false
	var ok := false
	if Fx.target_kind(c.name, c) == "none": ok = _cast(i, c, at, seen)
	elif _finds_its_own(c.name): ok = _equip(i, at)
	else: ok = _build(i, c, near)
	if ok:
		Prefs.buzz(15)
		play.save()
	play.refresh()
	return ok


func on_deck(at: Vector2) -> bool:
	return play.hud.deck_at().grow(44.0).has_point(at)


## The card goes back and another one comes, once for each card that comes by itself.
func _swap(i: int, seen: Vector2) -> bool:
	if not play.s.swap:
		Sound.play("no")
		play.flash("One swap for each new card", "", Look.CORAL)
		return false
	play.moves.put_down(play.s.hand[i].uid, seen)
	if not Piles.swap(play.s, i): return false
	Sound.play("flip")
	play.save()
	play.refresh()
	return true


func _cast(i: int, c: Dictionary, at: Vector2, seen: Vector2) -> bool:
	var spot = play.field.spot(at)
	if spot == null: return false
	var fx = Fx.of(play.s, c.name)
	if fx.k == "spell" and play.s.begun and (fx.get("choose") or fx.get("fuse") or Spells.digs(play.s, c, fx) and Spells.castable(play.s, c)):
		play._ask = { "uid": c.uid, "at": spot, "px": at, "parts": [null, null] }
		ChoicePage.show(play)
		return false
	var ok: bool = CardPlay.play(play.s, i, -1.0, spot)
	if ok:
		play.moves.put_down(c.uid, seen if fx.get("spent") else at)
		for x in play.s.hand: if x.get("fade") and x.name == c.name: play.moves.put_down(x.uid, at)  # the copy it leaves you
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


## With `pick` the player has chosen what the card asks (ChoicePage).
func _build(i: int, c: Dictionary, near: Dictionary, pick := {}) -> bool:
	var pad: float = near.pad
	var brings: bool = pad < 0.0 and near.get("site", -1.0) >= 0.0
	if brings: pick = { "site": near.site }
	elif pad < 0.0:
		Sound.play("no")
		play.flash(_place(c), "", Look.CORAL)
		return false
	if not pick and Spells.digs(play.s, c, Fx.of(play.s, c.name)):
		play._ask = { "uid": c.uid, "at": null, "px": Vector2.ZERO, "parts": [null, null], "near": near }
		ChoicePage.show(play)
		return false
	var bare: bool = Board.stands(play.s, pad) == null
	var ok: bool = CardPlay.play(play.s, i, pad, null, pick)
	if ok:
		if brings: pad = play.s.slots.size() - 1.0
		play.moves.put_down(c.uid, play.field.pad_px(int(pad)) - Vector2(0, 60))
		play.field.pads.landed(int(pad), bare)
		if Epic.comes_back(c.name): play.hand.back(c.uid, play.field.pad_px(int(pad)) - Vector2(0, 60), 120.0)
		Sound.play("equip" if Fx.target_kind(c.name, c) == "turret" else "build")
		if Evo.ready(J.nn(play.s.slots[pad], play.s.back[pad])): play._evolving = int(pad)
	else: play.flash("That can't go there", "", Look.CORAL)
	return ok


func _place(c: Dictionary) -> String:
	match Fx.target_kind(c.name, c):
		"slot": return "Drop on a pad" if play.s.padIds else "Place a pad first"
		"turret": return "Drop on a turret"
	return "Drop on a pad beside the path" if Fx.is_monument(play.s, c.name) else "Drop on a pad on the path"


static func why_not(s: Dictionary, c: Dictionary) -> String:
	if not s.begun: return "Spells wait until the siege begins"
	var waste := Gifts.wasted(s, Fx.of(s, c.name)) if Gifts.is_gift(c.name) else ""
	if waste: return waste
	return "Only once every 20 seconds" if Fx.once_used(s, c.name) else "Nothing to do right now"
