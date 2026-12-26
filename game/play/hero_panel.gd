class_name HeroPanel
extends PanelContainer
## The hero who is selected, in place of the hand: health, attack, what they are doing, their rank and their powers.

signal closed
signal asked(power: String)
signal freed
signal opened

const TALL := 440.0

var _s: Dictionary
var _made := ""  ## what the panel was built for; numbers change without building it again
var _life: ProgressBar
var _words := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", Look.box(Look.PANEL, Color.TRANSPARENT, 0, 30, 30))


func show_hero(s: Dictionary) -> void:
	_s = s
	visible = not s.is_empty()
	if not visible:
		_made = ""
		return
	var now := "%s %d %s %s" % [s.heroId, Heroes.rank(s), s.hero.has("order"), Heroes.healing(s).is_empty()]
	if now != _made:
		_made = now
		_make()
	var h: Dictionary = s.hero
	_life.value = clampf(h.hp / h.max, 0.0, 1.0)
	_words.life.text = "%s / %s" % [Look.short(maxf(0.0, ceilf(h.hp))), Look.short(h.max)]
	if _words.has("hit"): _words.hit.text = Look.short(Heroes.attack(s))
	if _words.has("left"): _words.left.text = _back()
	_words.deeds.text = Heroes.next_words(s.heroId, Heroes.deeds(s))


func _make() -> void:
	Look.clear(self)
	var s := _s
	var h := Words.hero(s.heroId)
	var v := Parts.column(14)
	add_child(Parts.line([Parts.tile(HeroCard.small(s.heroId, Heroes.rank(s), 246.0), func(): opened.emit()), Parts.grow(v)], 28))
	var name_ := Look.label(h.name + ", " + h.tag, 42, Look.GOLD, Look.title)
	Look.fit(name_, 440)
	_words.deeds = Look.label("", 28, Look.DIM)
	v.add_child(Parts.line([Parts.grow(name_), _words.deeds, Look.fill(_close())]))
	_life = Parts.bar(0.0, Look.GREEN, 40.0)
	_life.max_value = 1.0
	_words.life = Look.label("", 30, Look.PAPER, Look.bold)
	_words.life.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.life.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.life.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_life.add_child(_words.life)
	_words.erase("hit")
	_words.erase("left")
	var row_ := [Look.icon("health", 40), Parts.grow(_life)]
	if Heroes.attack(s) > 0.0:  # Marl never attacks
		_words.hit = Look.label("", 38, Look.PAPER, Look.bold)
		row_ += [Look.icon("damage", 40), _words.hit]
	var second := Parts.line(row_ + [_doing()])
	second.custom_minimum_size.y = 66.0
	v.add_child(second)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 12)
	for p in h.skills:
		var t := Tag.of(p.name, func(word): asked.emit(word))
		t.add_theme_font_size_override("font_size", 28)
		t.modulate.a = 1.0 if Heroes.rank(s) >= p.rank else 0.45
		flow.add_child(t)
	v.add_child(flow)
	var with := Heroes.carried(s)
	if not with: return
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	var wide := 84.0 if with.size() <= 8 else 72.0
	for name in with: row.add_child(Parts.tile(CardFace.small(name, "", [], wide), func(): asked.emit(name)))
	v.add_child(row)


func _close() -> Button:
	var b := Look.button("", func(): closed.emit())
	b.custom_minimum_size = Vector2(72, 60)
	b.icon = Art.icon("close")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


func _back() -> String:
	var left: String = Heroes.healing(_s).get("left", "")
	return "Back next wave" if left == "Next wave" else "Back in " + left


## What the hero is doing, or the way back to doing it alone.
func _doing() -> Control:
	if Heroes.healing(_s):
		_words.left = Look.label(_back(), 32, Look.GOLD, Look.bold)
		return _words.left
	if not _s.hero.has("order"): return Look.label("Tap the road to move", 32, Look.SEA, Look.bold)
	var b := Look.button("Roam", func(): freed.emit())
	b.custom_minimum_size = Vector2(190, 66)
	return b
