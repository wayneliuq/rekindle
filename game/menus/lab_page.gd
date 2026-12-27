class_name LabPage
extends CastlePage
## The Laboratory: the skill tree, and research that keeps running while the game is closed. Both work at once,
## also in the siege being fought.

var _running := []  ## the running project on screen: [bar, time left]
var _shown := {}  ## the tiers and skills on screen, by name: [how it stands, its node]


func _init() -> void:
	part = "skills"


func enter(c: Castle) -> void:
	if not Castle.part_open(c.d, part): part = "research" if part == "skills" else "skills"


## Only what moves is redrawn, so a button is never swapped under a finger.
func tick(c: Castle) -> void:
	if part != "research": return
	if not _running: return
	var job = c.d.meta.job
	if job == null:
		c.refresh()
		return
	if not is_instance_valid(_running[0]): return
	_running[0].value = 1.0 - (job.ends - J.now()) / Meta.job_time(c.d.meta)
	_running[1].text = Parts.clock(job.ends - J.now())


func build(c: Castle, box: VBoxContainer) -> void:
	_running = []
	_shown = {}
	_fill_bar(c)
	if part == "skills": _skills(c, box)
	else: _research(c, box)


## After a skill was learned only its entry and those it closes or opens are made again: all of them would take several frames.
func update(c: Castle) -> bool:
	if not _shown: return false
	Look.clear(c.bar)
	_fill_bar(c)
	for t in Meta.TIERS:
		_show(t.name, _tier_state(c, t), _tier.bind(c, t))
		for sk in t.skills: _show(sk.name, _skill_state(c, sk), _entry.bind(c, sk))
	return true


func _fill_bar(c: Castle) -> void:
	var parts := []
	for p in [["skills", "Skills", "skills"], ["research", "Research", "research"]]:
		if Castle.part_open(c.d, p[0]): parts.append(p + [Castle.part_waits(c.d, p[0])])
	if parts.size() > 1: c.bar.add_child(Parts.choices(parts, part, func(id): c.go("lab:" + id)))
	if part == "skills": c.bar.add_child(_points(c))


# ---------------- skills ----------------
## The free points, and the way to get the others back.
func _points(c: Castle) -> Control:
	var m: Dictionary = c.d.meta
	var free := Meta.points_free(m, c.d.level)
	var price := Meta.respec_price(m)
	var each := "You get 1 skill point every %s levels, up to level %s." % [J.s(Num.N.levelsPerPoint), J.s(Meta.level_cap(m))]
	var explain := func(): c.play.explain(Parts.plural(free, "skill point"), [each, "Skills work at once, also in the battle you are fighting."])
	var top := Parts.line([Look.fill(Look.deal([Parts.plural(free, "point")], explain, false, 48)), Parts.grow(Control.new())])
	if Meta.points_spent(m):
		var reset := Look.deal(["Reset", J.loc(price), "@embers"] if price else ["Reset"], _reset.bind(c, price), false, 36)
		top.add_child(Look.off(reset, c.d.embers < price))
	return top


func _skills(c: Castle, box: VBoxContainer) -> void:
	for t in Meta.TIERS:
		box.add_child(_keep(t.name, _tier_state(c, t), _tier(c, t)))
		var grid := Parts.pairs()
		for sk in t.skills: grid.add_child(_keep(sk.name, _skill_state(c, sk), _entry(c, sk)))
		box.add_child(grid)


func _keep(name: String, state: Array, node: Control) -> Control:
	_shown[name] = [state, node]
	return node


## Puts a new piece in the place of the old one if it would look different.
func _show(name: String, state: Array, make: Callable) -> void:
	var old: Array = _shown[name]
	if old[0] == state: return
	var node: Control = make.call()
	old[1].add_sibling(node)
	old[1].get_parent().remove_child(old[1])
	old[1].queue_free()
	_keep(name, state, node)


## Is the tier open, and what is missing for it.
func _tier_state(c: Castle, t: Dictionary) -> Array:
	var m: Dictionary = c.d.meta
	var spent := Meta.points_spent(m)
	if t.gate > Meta.points_at(Meta.level_cap(m)): return [spent >= t.gate, "Reincarnate first"]
	return [spent >= t.gate, "" if spent >= t.gate else "Spend %s" % Parts.plural(t.gate - spent, "more point")]


func _tier(c: Castle, t: Dictionary) -> Control:
	var state := _tier_state(c, t)
	var h := Parts.title(t.name, state[1])
	if not state[0]: h.get_child(0).add_theme_color_override("font_color", Look.DIM)
	return h


## How often it was learned, whether it can be learned now, and whether its tier is open.
func _skill_state(c: Castle, sk: Dictionary) -> Array:
	var m: Dictionary = c.d.meta
	return [m.skills.get(sk.name, 0.0), Meta.can_learn(m, c.d.level, sk.name) == null, Meta.points_spent(m) >= sk.gate]


func _entry(c: Castle, sk: Dictionary) -> Button:
	var state := _skill_state(c, sk)
	var last := []
	if state[0] >= sk["max"]: last.append(Look.label("Learned", 34, Look.GREEN, Look.bold))
	else:
		last.append(_spend(["Learn ", J.s(sk.points), "@skills"], _learn.bind(c, sk.name), state[1]))
		if sk["max"] > 1.0: last.append(Look.label("%s/%s" % [J.s(state[0]), J.s(sk["max"])], 34, Look.DIM))
	return Parts.entry(sk.name, Words.icons(sk.text, 34), last, _skill.bind(c, sk), not state[2])


## One skill: what it does, with its keywords, and the button that learns it.
func _skill(c: Castle, sk: Dictionary) -> void:
	c.pop.page()
	c.pop.head(sk.name, 76)
	c.pop.say(Words.rules(sk.text, 40), 40, Look.PAPER, c.play.keyword)
	if c.d.meta.skills.get(sk.name, 0.0) >= sk["max"]: return
	var no = Meta.can_learn(c.d.meta, c.d.level, sk.name)
	if no != null: c.pop.say(no, 36, Look.DIM)
	else: c.pop.act(Look.deal(["Learn for", J.s(sk.points), "@skills"], func(): c.pop.close(); _learn(c, sk.name), true))


func _learn(c: Castle, name: String) -> void:
	if not Meta.learn(c.d.meta, c.d.level, name): return
	Prefs.buzz(15)
	Sound.play("learn")
	c.changed()


func _reset(c: Castle, price: float) -> void:
	var cost := " for %s Sparks" % J.loc(price) if price else ", free this time"
	var words := "You get all your points back%s. The next reset costs %s Sparks." % [cost, J.loc(Meta.later_respec_price(c.d.meta))]
	Parts.ask(c.pop, "Reset your skills?", words, "Reset", func(): if Meta.respec(c.d): c.changed(), 76)


# ---------------- research ----------------
func _research(c: Castle, box: VBoxContainer) -> void:
	var m: Dictionary = c.d.meta
	if m.emberEarned < Meta.RESEARCH_UNLOCK:
		box.add_child(Parts.note("Earn %s Sparks to open Research (current: %s)." % [J.s(Meta.RESEARCH_UNLOCK), Look.short(floorf(m.emberEarned))], 38))
	var grid := Parts.pairs()
	for p in Meta.projects_for(m):
		var last := _run_row(c) if J.g(m.job, "name") == p.name else _start_row(c, p.name)
		grid.add_child(Parts.entry(p.name, _gain(m, p.name), last, _project.bind(c, p.name)))
	box.add_child(grid)
	tick(c)


## Under the running project: how far it is, and the price to finish it now.
func _run_row(c: Castle) -> Array:
	var price := Meta.rush_price(c.d.meta)
	_running = [Parts.bar(0.0, Look.SEA, 18), Look.label("", 34, Look.SEA, Look.bold)]
	return [Parts.middle(_running[0]), _running[1], _spend([J.loc(price), "@embers"], _rush.bind(c), c.d.embers >= price)]


func _start_row(c: Castle, name: String) -> Array:
	var m: Dictionary = c.d.meta
	var price := Meta.research_price(m, name)
	var ready: bool = m.emberEarned >= Meta.RESEARCH_UNLOCK and m.job == null and c.d.embers >= price
	return [_spend([J.loc(price), "@embers"] if price else ["Free"], _start.bind(c, name), ready), Look.icon("timer", 34),
		Look.label(Parts.clock(Meta.research_time(m, name)), 34, Look.DIM)]


## A price that buys at one tap, on the entry it belongs to. The entry around it explains.
static func _spend(words: Array, press: Callable, ready: bool) -> Button:
	var b := Look.deal(words, press, ready, 34)
	b.custom_minimum_size.y = 76
	return Look.off(b, not ready)


static func _gain(m: Dictionary, name: String) -> String:
	var n: Dictionary = Meta.research_nums(m, name)
	return "%s [b]%s[/b] → [b][color=#7fe0a0]%s[/color][/b]" % [n.stat, n.now, n.next]


## One project: what it gives, how long it takes, and the button that starts or rushes it.
func _project(c: Castle, name: String) -> void:
	var m: Dictionary = c.d.meta
	c.pop.page()
	c.pop.head(name, 76)
	c.pop.say(_gain(m, name), 42)
	if J.g(m.job, "name") == name:
		var rush := Meta.rush_price(m)
		c.pop.act(Look.off(Look.deal(["Finish now", J.loc(rush), "@embers"], func(): c.pop.close(); _rush(c), true), c.d.embers < rush))
		return
	var time := Parts.clock(Meta.research_time(m, name))
	c.pop.say("Takes %s, also while the game is closed. The effect starts as soon as the research is done." % time, 36, Look.DIM)
	if m.emberEarned < Meta.RESEARCH_UNLOCK: return
	if m.job != null: c.pop.say("Another project is running.", 36, Look.CORAL)
	else:
		var price := Meta.research_price(m, name)
		var start := Look.deal(["Start for", J.loc(price), "@embers"] if price else ["Start free"], func(): c.pop.close(); _start(c, name), true)
		c.pop.act(Look.off(start, c.d.embers < price))


func _start(c: Castle, name: String) -> void:
	if Meta.start_research(c.d.meta, name, J.now(), func(price): return Meta.pay(c.d, price)): c.changed()


func _rush(c: Castle) -> void:
	if not Meta.rush(c.d, J.now()): return
	c.play.check_research()
	c.changed()
