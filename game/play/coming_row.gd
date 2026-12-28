class_name ComingRow
extends RefCounted
## The tiles on the castle wall: what is going to happen by itself, and when (Coming.list). First what counts seconds, then what comes
## with a wave, then what waits for something else. The border of a tile fills until its effect comes; one that runs out empties.
## The effects of the next wave share a tile, and what finds no room is behind the last one. `hud` draws it all.

const TILE := 108.0
const STEP := 118.0
const GAP := 16.0  ## more room between two kinds
const HIGH := TILE + 6.0  ## from the top of the row to the dock
const ROOM := { Coming.SECONDS: 4, Coming.WAVE: 2, Coming.WHEN: 2 }  ## the places each kind has for sure
const KINDS := [Coming.SECONDS, Coming.WAVE, Coming.WHEN]
const JUMP := 0.35
const FLOAT := 1.1  ## seconds a word floats up

var tiles: Array = []  ## "key", "x", "list" (its entries) and "more" (how many it stands for, on the last tile)
var all: Array = []  ## every entry, in the order of the full list
var hud: Hud
var _was := {}  ## the entries of a moment ago, by id
var _siege := {}
var _wave := 0.0
var _drawn := {}  ## key -> how full the border is drawn; it glides to where it belongs
var _most := {}  ## id -> the longest that something which runs out has had
var _jumps := {}  ## key -> seconds since its effect came
var _words: Array = []  ## words that float up: "x", "t", "say", "color"


func _init(hud_: Hud) -> void:
	hud = hud_


func top() -> float:
	return hud.dock_y() - HIGH


## The tile with this key, or an empty one when it has just gone.
func tile(key: String) -> Dictionary:
	return J.nn(J.find(tiles, func(t): return t.key == key), {})


# ---------------- what is shown ----------------
## Reads the siege again, and tells what has come since the last time.
func look(s: Dictionary) -> void:
	var now := Coming.list(s)
	if not is_same(s, _siege):
		for x in [_was, _drawn, _most, _jumps, _words]: x.clear()
		_siege = s
	else: _notice(s, now)
	_wave = s.wave
	_was.clear()
	for e in now:
		_was[e.id] = e
		if e.has("ends"): _most[e.id] = maxf(_most.get(e.id, 0.0), e.left)
	for id in _most.keys(): if not _was.has(id): _most.erase(id)
	all = in_order(now)
	tiles = arrange(all, places(hud.size.x))
	for t in tiles: t.key = t.list[0].id if t.list.size() == 1 and not t.has("more") else "more" if t.has("more") else "next"


static func places(wide: float) -> int:
	return clampi(floori((wide - 2.0 * Look.EDGE + STEP - TILE - 2.0 * GAP) / STEP), 4, 9)


## By kind. In seconds: enemies first, then what brings cards or mana, and each keeps its place. By wave: the next one first.
static func in_order(list: Array) -> Array:
	var rank := func(e: Dictionary) -> int: return 0 if e.has("foe") else 1 if e.has("good") else 3 if e.has("ends") else 2
	return J.sort(list.duplicate(), func(a, b):
		if a.kind != b.kind: return KINDS.find(a.kind) - KINDS.find(b.kind)
		if a.has("used") != b.has("used"): return 1 if a.has("used") else -1
		if a.kind == Coming.WAVE and a.left != b.left: return a.left - b.left
		return rank.call(a) - rank.call(b))


## Which entries get a tile. What has happened in this wave already is only in the full list.
static func arrange(list: Array, most: int) -> Array:
	var ready := list.filter(func(e): return not e.has("used"))
	var groups := {}
	for k in KINDS: groups[k] = ready.filter(func(e): return e.kind == k).map(func(e): return { "list": [e] })
	var next := ready.filter(func(e): return e.kind == Coming.WAVE and e.left <= 1.0 and not e.has("ends"))
	if next.size() > 1: groups[Coming.WAVE] = [{ "list": next }] + groups[Coming.WAVE].filter(func(t): return not next.has(t.list[0]))
	var many: int = KINDS.reduce(func(n, k): return n + groups[k].size(), 0)
	var hidden: Array = []
	if many > most:
		var room := _share(groups, most - 1)
		for k in KINDS:
			var still: Array = groups[k].filter(func(t): return J.t(t.list[0].get("still")))  # a clock that waits makes room first
			var seen: Array = (groups[k].filter(func(t): return not still.has(t)) + still).slice(0, room[k])
			for t in groups[k]: if not seen.has(t): hidden.append_array(t.list)
			groups[k] = groups[k].filter(func(t): return seen.has(t))
	var out: Array = []
	var x := Look.EDGE
	for k in KINDS:
		for t in groups[k]:
			out.append(t.merged({ "x": x }))
			x += STEP
		if groups[k]: x += GAP
	if hidden: out.append({ "x": x, "list": hidden, "more": hidden.size() })
	return out


## How many places each kind gets: its own, then what others leave free. A narrow screen takes from the kind that has most.
static func _share(groups: Dictionary, places_: int) -> Dictionary:
	var out := {}
	for k in KINDS: out[k] = mini(groups[k].size(), ROOM[k])
	var free: int = places_ - out.values().reduce(func(a, b): return a + b, 0)
	while free < 0:
		out[out.find_key(out.values().max())] -= 1
		free += 1
	for k in KINDS:
		var more := mini(free, groups[k].size() - out[k])
		out[k] += more
		free -= more
	return out


# ---------------- what has just come ----------------
func _notice(s: Dictionary, now: Array) -> void:
	var by := {}
	for e in now: by[e.id] = e
	var at := {}  # how many words already rise from a tile
	for id in _was:
		var e: Dictionary = _was[id]
		if not came(s, e, by.get(id), s.wave > _wave): continue
		var t = J.find(tiles, func(x): return x.list.has(e))
		for pad in e.pads: hud.field.pads.woke(pad)
		if t == null or e.has("used"): continue
		_jumps[t.key] = 0.0
		var many: int = at.get(t.key, 0)
		at[t.key] = many + 1
		if many < 3: _words.append({ "x": t.x + TILE * 0.5, "t": -0.28 * many, "say": e.gives if e.gives else ComingPage.title(s, e),
			"color": Look.CORAL if e.has("foe") else Look.GOLD })


## Has the effect of this entry happened? `now`: the same entry a moment later, or null when there is none any more.
static func came(s: Dictionary, was: Dictionary, now: Variant, called: bool) -> bool:
	if was.has("ends"): return false
	match was.kind:
		Coming.SECONDS:
			if now == null: return was.has("once") and was.left < 0.6
			return now.kind == Coming.SECONDS and now.left > was.left + minf(1.0, was.every * 0.3)
		Coming.WAVE: return called and was.left <= 1.0
	if was.has("used"): return false
	if was.id.begins_with("hand:"): return s.onceW.get("reflex:" + was.of.card) == s.wave
	if now == null: return not was.id.begins_with("wait:")  # a building that is gone took its effect along
	return now.has("used") or now.get("count", 0.0) > was.get("count", 0.0)


# ---------------- drawing ----------------
func tick(dt: float) -> void:
	for t in tiles:
		var to := _part(t)
		var from: float = _drawn.get(t.key, to)
		_drawn[t.key] = to if to < from - 0.5 or absf(to - from) < 0.002 else lerpf(from, to, minf(1.0, dt * 10.0))
	for key in _jumps.keys():
		_jumps[key] += dt
		if _jumps[key] > JUMP: _jumps.erase(key)
	for w in _words: w.t += dt
	_words = _words.filter(func(w): return w.t < FLOAT)


func _part(t: Dictionary) -> float:
	var e: Dictionary = t.list[0]
	if t.has("more") or t.list.size() > 1: return 1.0
	if e.has("ends"): return clampf(e.left / maxf(0.01, _most.get(e.id, e.left)), 0.0, 1.0)
	return Coming.part(e)


func draw() -> void:
	for t in tiles: _tile(t)
	for w in _words:
		if w.t < 0.0: continue
		var up: float = 0.0 if Prefs.v.calm else 46.0 * (1.0 - pow(1.0 - w.t / FLOAT, 2.0))
		var wide := Look.bold.get_string_size(w.say, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		var at := Vector2(clampf(w.x - wide * 0.5, 16.0, hud.size.x - wide - 16.0), top() - 18.0 - up)
		var clear := clampf((FLOAT - w.t) * 3.0, 0.0, 1.0)
		hud.draw_string_outline(Look.bold, at, w.say, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 10, Color(Look.INK, 0.9 * clear))
		hud.draw_string(Look.bold, at, w.say, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(w.color, clear))


func _tile(t: Dictionary) -> void:
	var r := Rect2(t.x, top(), TILE, TILE)
	var jump: float = sin(PI * _jumps[t.key] / JUMP) if _jumps.has(t.key) else 0.0
	hud._put(r.grow_individual(5, 8, 5, 6), "soon:" + t.key)
	if not Prefs.v.calm: r = Rect2(r.position - Vector2(0, 14.0 * jump), r.size)
	var e: Dictionary = t.list[0]
	var color := Look.SEA if e.has("ends") else Look.CORAL if e.has("foe") else Look.GOLD
	hud.draw_style_box(Look.flat(Look.INK, Color.TRANSPARENT, 0, 18), r)
	var in_ := r.grow(-7.0)
	if t.has("more"):
		hud.border(r, 1.0, Look.SLATE, 7.0, 18.0)
		hud._t(r.get_center() + Vector2(0, 15), "+%d" % t.more, 44, Look.PAPER, null, 1)
		return
	var calm: bool = J.t(e.get("still"))
	if t.list.size() > 1:
		hud._i("call-wave", in_.position + Vector2(18, 2), 58)
		_count(in_, "×%d" % t.list.size())
	else:
		face(hud, e, in_, hud.s)
		if e.many > 1: _count(in_, "×%d" % e.many)
	if calm: hud.draw_rect(in_, Color(Look.INK, 0.5))
	if jump > 0.0: hud.draw_rect(in_, Color(1, 1, 1, 0.3 * jump))
	hud.border(r, _drawn.get(t.key, 0.0), Color(color, 0.55) if calm else color, 7.0, 18.0)
	_label(in_, e, calm, color)


## How many effects a tile stands for, in its corner.
func _count(r: Rect2, words: String) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 12.0
	hud.draw_style_box(Look.flat(Color(Look.INK, 0.85), Color.TRANSPARENT, 0, 8), Rect2(r.end.x - w, r.position.y, w, 34))
	hud._t(Vector2(r.end.x - w + 6.0, r.position.y + 27.0), words, 28, Look.GOLD)


## The strip below the picture: seconds, waves behind the hourglass, or the icon of what sets the effect off.
func _label(r: Rect2, e: Dictionary, calm: bool, color: Color) -> void:
	var strip := Rect2(r.position + Vector2(0, r.size.y - 36.0), Vector2(r.size.x, 36))
	hud.draw_rect(strip, Color(Look.INK, 0.86))
	var words := ""
	var icon := ""
	match e.kind:
		Coming.SECONDS: words = "%ds" % maxi(0 if calm else 1, ceili(e.left))
		Coming.WAVE:
			icon = "timer"
			words = Words.waves(e.left)
		Coming.WHEN:
			icon = e.sign
			words = J.s(e.count) if e.has("count") else ""
	var soon: bool = not calm and (e.left <= 2.0 if e.kind == Coming.SECONDS else e.left <= 1.0 if e.kind == Coming.WAVE else e.get("count", 9.0) <= 1.0)
	var wide := (34.0 if icon else 0.0) + (Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x if words else 0.0)
	var x := strip.get_center().x - wide * 0.5
	if icon:
		hud._i(icon, Vector2(x, strip.position.y + 2.0), 32)
		x += 36.0
	if words: hud._t(Vector2(x, strip.end.y - 7.0), words, 32, color if soon else Look.DIM if calm else Look.PAPER)


## The picture of what an entry comes from, filling `r`.
static func face(on: CanvasItem, e: Dictionary, r: Rect2, s: Dictionary) -> void:
	if e.of.has("boss"):
		var piece := Art.foe(e.of.boss, s.realm)
		if piece.has("clips"): piece = piece.clips[Art.clip_toward(piece, "w", 0.0)]
		var high: float = Art.tex(piece.file).get_height() / piece.rows / piece.unit
		return Art.draw_on(on, piece, 0, Vector2(r.get_center().x, r.position.y + r.size.y * 0.62 * piece.ay / piece.unit / high + 2.0), r.size.y * 0.66 / high)
	var t := ComingPage.picture(s, e)
	var from := t.get_size()
	if e.of.has("skill"): return on.draw_texture_rect(t, Rect2(r.position + Vector2(18, 2), Vector2(58, 58)), false)
	if e.of.has("relic") or e.of.has("flask"): return on.draw_texture_rect(t, Rect2(r.position + Vector2(10, -3), Vector2(74, 74)), false)
	var part := Rect2(Vector2.ZERO, from)
	if e.of.has("hero"): part = Rect2(from.x * 0.14, from.y * 0.02, from.x * 0.72, from.x * 0.72)
	else:
		var n := minf(from.x, from.y)
		part = Rect2((from - Vector2(n, n)) * 0.5, Vector2(n, n))
	on.draw_texture_rect_region(t, r, part)
