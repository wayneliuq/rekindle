extends SceneTree
## film-all.gd : every card with two layers, turned in the hand, from the real game code
var t := 0.0
var pairs := []
var hold: Control
var s := {}
const LEN := 4.0

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	J.boot()
	Words.boot()
	s = siege()
	Prefs.v.calm = false
	Prefs.v.saver = false
	hold = Control.new()
	hold.theme = Look.theme()
	root.add_child(hold)
	var bg := ColorRect.new()
	bg.color = Color("171026")
	bg.size = Vector2(1200, 920)
	hold.add_child(bg)
	Foil._names = JSON.parse_string(FileAccess.get_file_as_string(Art.ROOT + "foil.json"))
	for n in ['Riverheart','First Spark','High Tide Shrine','The Undying Forge','The Elder Grove','Leviathan Ballista','Breaker','Royal Banner','Sun Crystal']:
		var c := CardTurn.new(CardFace.whole(s, n, J.s(Cards.CARD[n].cost), 540.0, Callable()), Art.frame(Cards.look(n)), Color.WHITE)
		c.yaw = 0.0
		c.scale = Vector2(0.4, 0.4)
		c.position = Vector2(118 + 240 * (pairs.size() % 5), 240 + 440 * int(pairs.size() / 5.0))
		pairs.append(c)
		hold.add_child(c)
	set_meta("on", true)

func _process(dt: float) -> bool:
	if not has_meta("on"): return false
	t += dt
	if t > LEN: return true
	var lean := Vector2(sin(t / LEN * TAU), sin(t / LEN * PI) * 0.6)
	Foil.hand = lean * 0.7
	Foil.tick(dt)
	for c in pairs:
		c.yaw = -lean.x * 0.42
		c.pitch = lean.y * 0.22
	return false

func siege(more := {}) -> Dictionary:
	return Siege.new_siege(J.mix([{ "seed": 5.0, "level": 20.0, "deck": J.copy(Cards.STARTER_DECK), "hero": false, "autoplay": false,
		"realm": 0.0,
		"spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) }, more]))


