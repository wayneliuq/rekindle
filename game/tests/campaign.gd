extends SceneTree
## Not a test but the measure for the balance: whole games of an ordinary player who wants to win, with the levels, skills, research and
## cards really earned by then, a deck without a plan, and every card played that the crystals allow. One line for each siege.
##   godot --headless --path game -s tests/campaign.gd -- [seed] [sieges] [seconds between two looks at the hand] [numbers, as hp0=500/1200/1300/900,tick=0.1]

const SKILLS := ["Salvager", "Steady Hand", "Firm Foundations", "Firm Foundations", "Fresh Orders", "Wellspring", "Deep Coffers", "Two Banners",
	"Wide Walls", "Deep Current", "Kindled Start"]
const STUDIES := ["Quick Study", "Spark Coffers", "Masonry", "Siege Engines", "Spellwright"]
const SWAPS := 16  ## the most cards of the starter deck that make room for others
const LONGEST := 2700.0

var rng := RandomNumberGenerator.new()
var busy := 0.0  ## until when research is under way, in seconds of battle


func _init() -> void:
	J.boot()
	var args := OS.get_cmdline_user_args()
	var sd := float(args[0]) if args else 1.0
	if args.size() > 3: for x in args[3].split(","): _number(x.get_slice("=", 0), x.get_slice("=", 1))
	rng.seed = int(sd)
	var d := Dynasty.new_dynasty()
	Dynasty.skip_lessons(d)
	var t := 0.0
	for n in int(args[1]) if args.size() > 1 else 10:
		var deck := _deck(d)
		for name in J.keys(J.set_of(deck)): Meta.rank_up(d, name)
		var realm: float = d.realm
		var level: float = d.level
		var s := _siege(d, deck, sd * 1000.0 + n)
		_play(s, float(args[2]) if args.size() > 2 else 3.0)
		t += s.t
		Dynasty.note_cleared(d, Lane.cleared_wave(s), s.bossKills.has(Lane.REALM_BOSS[s.realm]))
		var got := Dynasty.end_siege(d, s, sd + n)
		for x in Deeds.waiting(d): Deeds.claim_deed(d, x)
		_skills(d)
		_shop(d, sd, t, got.embers)
		print("realm %d level %d: %.1f min, %.1f with the start it skipped, %d bosses%s, %d XP, %d Sparks, %d levels" % [realm, level,
			s.t / 60.0, Flow.lived(s) / 60.0, s.bossKills.size(), " and the realm's" if s.bossKills.has(Lane.REALM_BOSS[realm]) else "",
			got.xp, got.embers, got.levelsGained])
		if s.bossKills.has(Lane.REALM_BOSS[3]): break
	quit()


static func _number(name: String, to: String) -> void:
	if to.contains("/"): Num.N[name] = Array(to.split("/")).map(func(x): return float(x))
	else: Num.N[name] = float(to)


## The starter deck, with other cards the player owns in the place of some of the same type: the rarer and the closer to home, the likelier.
func _deck(d: Dictionary) -> Array:
	var out: Array = Cards.STARTER_DECK.duplicate()
	var worth := {}
	for n in d.meta.owned:
		var c = Cards.CARD.get(n)
		if c == null or c.get("token") or c.get("hero") or Cards.STARTER_DECK.has(n) or Fusion.is_result(n): continue
		worth[n] = {"Rare": 1.0, "Uncommon": 0.5}.get(c.rarity, 0.0) + (0.8 if c.collection == Cards.REALMS[int(d.realm)] else 0.0) + rng.randf()
	var mine := worth.keys()
	mine.sort_custom(func(a, b): return worth[a] > worth[b])
	var left := SWAPS
	for n in mine:
		for copy in int(minf(2.0, d.meta.owned[n])):
			var room: Array = range(out.size()).filter(func(i): return Cards.STARTER_DECK.has(out[i]) and Cards.CARD[out[i]].type == Cards.CARD[n].type)
			if room.is_empty() or left == 0: break
			out[room[rng.randi() % room.size()]] = n
			left -= 1
	return out


func _siege(d: Dictionary, deck: Array, seed_: float) -> Dictionary:
	var m: Dictionary = d.meta
	var deeds := Heroes.known(d, d.hero)
	var to := Dynasty.ahead_wave(d)
	var s := Siege.new_siege({ "seed": seed_, "level": d.level, "ahead": to, "aheadS": Dynasty.ahead_part(d, "lived"),
		"aheadBosses": Dynasty.ahead_part(d, "bosses"), "autoplay": false, "deck": deck, "ranks": m.ranks, "skills": m.skills, "research": m.research,
		"realm": d.realm, "omen": "", "relics": [], "hero": Dynasty.hero_arrived(d), "heroId": d.hero, "heroDeeds": deeds,
		"kit": Meta.kit(m, d.hero, Heroes.rank_at(d.hero, deeds), deck), "rebirths": m.rebirths, "bloodlines": m.bloodlines, "xpMult": d.bloodXp,
		"eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d) })
	HeadStart.skip_ahead(s, to)
	return s


static func _play(s: Dictionary, look: float) -> void:
	var next := 0.0
	while not s.over and s.t < LONGEST:
		if s.begun: Siege.step(s)
		s.fx.clear()
		if s.begun and s.t < next: continue
		next = s.t + look
		if Bot.think(s) == 0.0: Bot.change(s)
		if s.begun: Spoils.auto_flask(s)
		else: Flow.begin(s)
		while J.at(s.sp.picks, 0) != null and not s.over: if not Spoils.auto_pick(s): Spoils.take_pick(s, 0.0, -1.0)


## First the ones everybody takes, then whatever can be learned.
func _skills(d: Dictionary) -> void:
	for k in SKILLS: if J.nn(d.meta.skills.get(k), 0.0) < SKILLS.count(k): Meta.learn(d.meta, d.level, k)
	if Meta.points_free(d.meta, d.level) < 4.0: return
	var all: Array = Meta.SKILL.keys()
	for i in 60: Meta.learn(d.meta, d.level, all[rng.randi() % all.size()])


## The cheapest research first, then packs for the rest.
func _shop(d: Dictionary, sd: float, t: float, earned: float) -> void:
	var m: Dictionary = d.meta
	if m.freePack: Meta.open_pack(m, "rising-tide", sd * 7.0 + t, true)
	m.freePack = false
	while m.emberEarned >= Meta.RESEARCH_UNLOCK:
		var best: String = J.sort(STUDIES.filter(func(n): return Meta.projects_for(m).any(func(p): return p.name == n)),
			func(a, b): return Meta.list_price(m, a) - Meta.list_price(m, b))[0]
		var price := Meta.list_price(m, best)
		var takes: float = Meta.research_time(m, best) / 1000.0
		if price > minf(d.embers, 0.25 * maxf(400.0, earned)) or busy + takes > t: break
		busy += takes
		d.embers -= price
		m.research[best] = J.nn(m.research.get(best), 0.0) + 1.0
	while Meta.free_packs(m) > 0.0 or d.embers >= Meta.pack_price(m, 1.0):
		var open: Array = Meta.themes_for(m).filter(func(x): return not Meta.theme_complete(m, x.id))
		if open.is_empty(): break
		if Meta.free_packs(m) > 0.0: m.wonPacks -= 1.0
		else: d.embers -= Meta.pack_price(m, 1.0)
		Meta.open_pack(m, open[-1].id, sd * 1000.0 + m.packs * 31.0)
