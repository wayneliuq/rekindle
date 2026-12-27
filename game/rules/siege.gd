class_name Siege
# One siege: a fresh castle from wave 1 until the fortress falls. Plain TypeScript, no DOM, fixed
# step, seeded, so it can run headless in tests and fast-forward.

static var ENEMY_SIGNS: Array
static var cur_aim  # where the spell being cast was dropped (null: aimed automatically)
static var cur_pick: Dictionary  # the pick, and the pad a Reflex answers for
static var cur_pad: float  # the pick, and the pad a Reflex answers for
static var NO_GEAR: Dictionary
static var LOW: Dictionary
## Walls are rubble across the road: unbreakable, enemies climb over them slowly and get hurt.
static var WALLS: Dictionary
## Earth's Early Harvest (works for every deck): +2 mana and Draw 1. Mana past max becomes Affinity, which can
##  bring another Harvest; that one only counts (no loop).
static var harvesting: bool
static var swelling: bool  # a Cistern's mana can overflow into another Swell; that one doesn't refill the Cistern again (it looped forever)
## The tower dealing damage now (for its popover's damage count; not saved, set every tick).
static var src_uid: float
## The element each realm resists, mainly on bosses: Vulkrave resists Water, Thornmarch resists Fire.
static var RESIST: Array
## Bosses by realm: the four mini-bosses rotate every 10 waves (10, 20, 30, 40, 50, 60, ...) and key 0 is the realm boss at wave
##  REALM_LEN (100, realms last longer), then every REALM_LEN waves.
static var BOSSES: Array
static var REALM_BOSS: Array
static var REALM_LEN: float
## How much path lies within r of pad i (both paths), and how early on the path an enemy first comes within r.
static var cover_memo: Dictionary
## Cards a bot plays at most in one think. Free cards that draw or copy more free cards (Tide Pool and Wellspring at rank 3,
##  with Swell's discounts) never run out, so "play until nothing is affordable" could go on forever; this is above any
##  ordinary think (at most 26 across 108 test sieges).
static var BOT_PLAYS: float

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	ENEMY_SIGNS = ["swift", "armour", "ranged", "elite", "crowd"]
	cur_aim = null
	cur_pick = {}
	cur_pad = -1.0
	NO_GEAR = { "dmg": 1.0, "on": {}, "rate": 1.0, "reach": 0.0, "critEvery": 0.0, "critMult": 2.0, "under": 0.0, "vsDrag": 0.0, "vsSoak": 0.0, "vsThorn": 0.0, "vsBurn": 0.0, "heat": false, "noOverheat": false, "heatFast": 1.0, "heatTop": 1.0 }
	LOW = J.set_of(["Ballista", "Leviathan Ballista", "Trebuchet", "Catapult", "Scorchbolt", "Siege Mortar", "Glass Obelisk", "Furnace Mortar", "The Warwolf", "Snow Mortar", "Frost Lance", "Blast Crew", "Motherlode"])
	WALLS = J.set_of(["Stone Wall", "Quarry Wall", "Drowned Bastion", "Sinking Sand", "Thorn Hedge", "Loose Scree"])
	harvesting = false
	swelling = false
	src_uid = 0.0
	RESIST = ["", "Water", "Fire", ""]
	BOSSES = [{
		"10": { "name": "Skerrow", "hp": 8.0, "swift": true },
		"20": { "name": "Barnacus", "hp": 12.0 },
		"30": { "name": "Hullgrim", "hp": 10.0, "armoured": true },
		"40": { "name": "Skerrow's Brood", "hp": 5.0, "swift": true, "n": 3.0 },
		"0": { "name": "Drownmother", "hp": 20.0, "swift": true },
	}, {
		"10": { "name": "Sirocco", "hp": 8.0, "swift": true },
		"20": { "name": "Shardmaw", "hp": 12.0, "shatter": 4.0 },
		"30": { "name": "Vitrex", "hp": 10.0, "armoured": true },
		"40": { "name": "Sirocco's Pack", "hp": 5.0, "swift": true, "n": 3.0 },
		"0": { "name": "Solmara", "hp": 20.0, "swift": true },
	}, {
		"10": { "name": "The Yoke", "hp": 6.0, "n": 2.0 },
		"20": { "name": "The Tattered Man", "hp": 12.0 },
		"30": { "name": "Coulter the Ploughman", "hp": 10.0, "armoured": true },
		"40": { "name": "The Gleaners", "hp": 5.0, "swift": true, "n": 3.0 },
		"0": { "name": "The Hayward", "hp": 20.0 },
	}, {
		"10": { "name": "The Cage", "hp": 8.0 },
		"20": { "name": "The Drift", "hp": 12.0 },
		"30": { "name": "Auger", "hp": 10.0, "armoured": true },
		"40": { "name": "The Day Shift", "hp": 5.0, "n": 3.0 },
		"0": { "name": "The Pitreeve", "hp": 20.0 },
	}]
	REALM_BOSS = ["Drownmother", "Solmara", "The Hayward", "The Pitreeve"]
	REALM_LEN = 100.0
	cover_memo = {}
	BOT_PLAYS = 40.0


# export type CardInst = { uid: number; name: string; disc: number; held?: number; /** a discount that lasts the siege (Quartermaster rank 3) */ pdisc?: number; /** a copy Leviathan Ballista added (this siege only) */ grown?: boolean;
#   /** earth: Ripen stacks (waves held), Ripen given by a card (Patience), the Seed a sprouted turret came from, a card that leaves when it falls (Seed Vault) */ rip?: number; ripen?: boolean; sprout?: string; vanish?: boolean;
#   /** a one-time effect multiplier at no extra cost (Rekindle, Smelt); growth, Grows and level it is built with (Compost, fusion); it fell or crumbled this siege (Compost can Recall it); an equip built into a fused turret (double strength) */
#   boost?: number; /** effect a Fuse spell gave this fused card, kept for the siege */ fpow?: number; grow0?: number; grows0?: boolean; lv0?: number; lost?: boolean; built?: boolean;
#   /** effect multiplier it was played with (Stoke ×3, Blaze ×1.5) */ pow?: number; /** the Stoke in that power (×3, Sunforged ×4) */ stoke?: number; /** Blaze on this card: costs +1, effect ×1.5 */ blaze?: boolean; /** mana an All-in card was played with */ x?: number };

# type Src = { src: number; n: number; until: number };

# export type Enemy = {
#   id: number; y: number; x: number; hp: number; max: number; atk: number; wave: number;
#   swift: boolean; armoured: boolean; boss?: string; spawnAt: number; dead: boolean;
#   st: Record<Status, Src[]>; moated: boolean; blocked: boolean; soaked: boolean; /** bestiary id (Chronicle) */ foe?: string; /** an elite (wave sign Elite): ×N.eliteHp health */ elite?: boolean; /** this elite carries a bonus pick (every N.spoilEvery waves fought) */ carry?: boolean;
#   /** fire: next Steam allowed at; Shattering (splits on death), a Shardling; boss skill timer; crossed the Fire Trench */ steamAt?: number; shatter?: number; shard?: boolean; skillT?: number; trenched?: boolean;
#   /** towers: which path it walks; what it is fighting (a pad index, -1 the hero) */ path?: number; tgt?: number;
#   /** ranged: stops to shoot towers in reach (on or off the path) and the walls from a distance */ ranged?: boolean; shotT?: number; /** the tower a ranged enemy is locked on (pad and tower uid) */ lock?: number; lockUid?: number;
#   /** earth: Burrowing (under the road between y burrowAt and burrowTo, or until digUntil), brought up for good; next Mire / Briarfire allowed at */
#   burrowAt?: number; burrowTo?: number; up?: boolean; digUntil?: number; mireAt?: number; briarAt?: number; /** a second boss skill timer */ skill2?: number;
# };

# type Turret = { uid: number; card: CardInst; equips: CardInst[]; cd: number; shots: number; builtAt: number; lvl: number; copies: CardInst[]; paid: number; pulses?: number; /** Heat 0..1, Overheat seconds left, and Bellows Pipe's share of the way to the next Overheat */ heat?: number; hot?: number; warm?: number; /** towers have health */ hp: number; max: number;
#   /** earth: growth (waves grown), Grows given by a card, Elder Hedge's hits, a crowd in range this wave (Scythe Wheel), a Seed sprouting at wave sowAt, the wave it was built */
#   grow?: number; grows?: boolean; hitT?: number; crowdW?: boolean; sowAt?: number; builtW?: number;
#   /** Heat given by Backdraft; the wave it can't Overheat in; the wave its fused spell last fired; its fused shots' first cast this wave */ heats?: boolean; coolW?: number; castW?: number; shotW?: number };

# An area shot in flight: it was aimed at a spot (not at an enemy) and splashes whatever is there when it lands.
# type Lob = { at: number; x: number; y: number; r: number; dmg: number; perBurn: number; mul: number; vsDrag: number; vsSoak: number; vsThorn?: number; vsBurn?: number; crit: boolean; critMult: number; on: On; uid: number; card: string; undertow: number; /** Rootwork Mortar: waves of thorn patch it plants */ patch?: number };

# A thorn patch (Seeded, Rootwork Mortar): enemies on it get Drag 1 and Thorns, and it Grows each wave it lasts.
# type Patch = { x: number; y: number; left: number; grow: number; uid: number };

# type Fort = { uid: number; card: CardInst; t: number; lvl: number; copies: CardInst[]; hp: number; max: number; armed?: boolean;
#   /** Traps (like Yu-Gi-Oh): set face-down (on false), never working in the wave they are set; they flip
#    *  face-up when wave armAt is called. Old saves: on. */ on?: boolean; armAt?: number;
#   /** waves left once face-up: one goes each wave call, at 0 it crumbles into the discard pile (arming and
#    *  lasting count the same unit, waves; this replaced "seconds of battle") */ left: number; /** a Monument placed or leveled up between waves: the next call begins its first wave, so it spends none */ fresh?: boolean; /** earth: waves grown (Grows, even face-down), Grows given (Overgrowth) */ grow?: number; grows?: boolean;
#   /** equips on a Trap (2026-12-21), its Heat (as a turret's), Bursts so far, and when its next Undertow (Harpoon Rig on a Zone or Rubble) is due */ gear?: CardInst[]; heat?: number; hot?: number; warm?: number; shots?: number; undT?: number;
#   /** fused: the second Trap on this pad; a Trap under a fused turret (lasts while the turret stands); the wave its spell last fired */ also?: Fort; under?: boolean; castW?: number };

# A spell that lasts several waves, at work from wave `from` until wave `until` is over. Any number of different ones work at once;
# casting one that is still active starts its waves over.
# export type Lasting = { name: string; from: number; until: number; uid: number; pow: number };

# export type FxEvent =
#   | { e: 'shot'; slot: number; x: number; y: number; big?: boolean }
#   | { e: 'hit'; x: number; y: number; dmg: number; crit?: boolean; id?: number }
#   | { e: 'spell'; name: string }
#   | { e: 'swell'; n: number }
#   | { e: 'trap'; pad: number; name: string; why: string }
#   | { e: 'boss'; name: string }
#   | { e: 'kill'; x: number; y: number; boss?: boolean }
#   | { e: 'hero'; what: 'sweep' | 'home' | 'back' | 'lob' }
#   | { e: 'steam'; x: number; y: number }
#   | { e: 'blaze'; n: number }
#   | { e: 'stoke' }
#   | { e: 'wave'; wave: number; batch: number }
#   | { e: 'fall' }
#   | { e: 'lost'; pad: number; name: string }
#   | { e: 'lob'; slot: number; x: number; y: number; flight: number; big?: boolean }
#   | { e: 'say'; title: string; text: string }
#   | { e: 'skip'; from: number; to: number }
#   | { e: 'aim'; x: number; y: number; r: number }
#   | { e: 'eshot'; x: number; y: number; x2: number; y2: number }
#   | { e: 'todeck'; name: string }
#   /** Earth's Early Harvest */
#   | { e: 'harvest' }
#   /** wave cleared: its last enemy fell; what it paid, and the boss if it had one */
#   | { e: 'cleared'; wave: number; xp: number; sparks: number; boss: string; spoil: boolean };

# type SiegeOpts = { seed: number; level: number; deck: string[]; hero: boolean; autoplay?: boolean; rules?: Rules;
#   /** card ranks (1 to 3), learned skills and research levels from between sieges */ ranks?: Record<string, number>; skills?: Record<string, number>; research?: Record<string, number>;
#   /** the Chronicle's perks for this siege (Effects v1) */ eff?: Eff;
#   /** Spoils: what the dynasty has opened (null: no Spoils yet) */ spoils?: SpoilCfg | null;
#   /** realm index (0 Vaelbrine, 1 Vulkrave), reincarnations done, bloodline traits, the hero, XP multiplier (bloodline boost) */ realm?: number; rebirths?: number; bloodlines?: string[]; heroId?: string; xpMult?: number;
#   /** smart wave skip: waves up to here (the dynasty's best in this realm, less a margin) may be skipped; 0 = never */ skipTo?: number;
#   /** Muster: the first wave this heir fights (set from the power gained since the last heir); 1 = from the start */ startWave?: number };

# Rules: merge = a turret played onto the same turret levels it up (+merge damage per level) instead of replacing it. On by default (N.mergeBonus); 0 turns it off.
# type Rules = { merge?: number };

# The next wave's plan, rolled when the last one was called, so the preview shows exactly what comes.
# export type WavePlan = { w: number; signs: Sign[] };

# export type Siege = {
#   /** the next wave's plan (wave preview) */ plan?: WavePlan; /** waves on the field and what they have paid so far (the wave-cleared banner) */ wg?: Record<number, { xp: number; sparks: number; boss: string; spoil: boolean }>; /** the next N.previewWaves waves' plans (the wave preview; plans[0] is plan) */ plans?: WavePlan[];
#   t: number; r: Rng; level: number; mult: number; uid: number;
#   fort: { hp: number; max: number; shield: number };
#   mana: number; clearT: number;
#   hand: CardInst[]; deck: CardInst[]; discard: CardInst[];
#   slots: (Turret | null)[]; back: (Fort | null)[];
#   /** which map site each pad stands on, and how many more sites the player may still open this siege */ padIds: number[]; padPicks: number;
#   aff: number; swells: number; overflowAff: number; nextDisc: number; nextTurretDisc: number; hornUntil: number; hornRate?: number; rains: { name: string; until: number; dps: number; pow: number; front?: number; soak?: true; at?: Pt; r?: number }[];
#   /** balance stat: sum over called waves of the mana sitting in turrets */ turretManaWaves: number;
#   /** experiment (N.chain): spells played in a row this wave, each related spell adds +N.chain to the next */ chain: number; chainEl: string; spellsCast: number; surge: number; surgeWave: number; heroBoost: number; heroBoostUntil: number;
#   /** balance stats: damage and mana by source ('turret', 'spell', 'fort', 'hero') */ dmgBy: Record<string, number>; manaBy: Record<string, number>; src: string;
#   hero: { on: boolean; hp: number; max: number; swing: number; homeUntil: number; /** waves left to sit out (knocked out) */ out: number; soaks: number; sweeps: number; x: number; y: number };
#   enemies: Enemy[]; eid: number;
#   /** smart wave skip: how many waves the next call brings, and whether an enemy reached the walls this batch */
#   skip: number; skipHurt: boolean; skipped: number; skipTo: number; /** Muster: the wave this heir started at (1 = from the start) */ start: number; fortSecs?: boolean; /** Traps count waves (2026-12-20) */ trapWaves?: boolean; /** equips know the Stoke they were played with */ eqStoke?: boolean;
#   wave: number; batch: { start: number; size: number; spawned: number; total: number; killed: number; half: number | null; boss: boolean };
#   queue: Omit<Enemy, 'id'>[];
#   xp: number; embers: number; kills: number; bossKills: string[]; plays: number; best: number;
#   autoplay: boolean; autoT: number; trapsArmed: boolean; rules: Rules;
#   over: boolean; fx: FxEvent[];
#   /** the Chronicle: this siege's counters (the Ledger) and its perks; spell0 = the free first spell is used */ led: Led; eff: Eff; spell0?: boolean;
#   /** 3 = skills, research and bloodlines are folded into eff (saves without it get them on load; 2 lacks Glass Hands' damage) */ effV?: number;
#   /** Spoils: picks waiting, heirlooms, flasks, tempered and borrowed cards, the Dare, birds */ sp: SpoilState;
#   /** between-siege state: ranks, skills, research (copied in at the start) */ ranks: Record<string, number>; sk: Record<string, number>; rs: Record<string, number>;
#   manaMax: number; handMax: number; fortMult: number; nextDiscLeft: number; lastKind: string; salvWave: number; /** the wave whose draws last reshuffled the discard pile (once a wave, card rebalance 2026-12-16) */ shuffleWave?: number; freshWave: number; echoWave: number; affMax: number;
#   /** realm, hero, bloodlines, XP multiplier */ realm: number; heroId: string; lines: string[]; xpMult: number; manaBase: number;
#   /** elements: the primary element's Affinity is `aff`; Twin Crowns keeps the other's in affOther */ affEl: string; affOther: number;
#   /** fire: Stoke pending, Blaze pending, Fuel the Pyre charges, Quick Hands left, Blazes so far */ stoke: number; blaze: number; fuel: number; quick: number; blazes: number;
#   /** the card dealing damage now (Wild Spark, water resist) */ srcCard: string; wild: { up: string; down: string } | null; heroFocus: { id: number; n: number; lobs: number };
#   /** area shots in flight */ lobs: Lob[];
#   /** earth: thorn patches on the road, Fallow Field's draws next wave, the Hayward's hedge, the last turret lost (Seed Vault) */
#   patches: Patch[]; fallow: number; /** the wave a chain last drew a card, and the wave whose first spell drew one */ chainDrawW?: number; firstSpellW?: number; hedge: { y: number; hp: number } | null; lastLost?: string;
#   /** new spells (2026-12-21): the spells that last several waves; the wave each once-a-wave card was last used; the wave of the last Reflex; statuses waiting for the
#    *  next waves (Spring Tide), matches waiting for enemies (Slow Match), burning lines (Burn Line), your own hedge, Pressure Gauge's
#    *  mana left this wave, the last spells cast (Backwash), the wave High Water last paid in and how often */
#   lasting: Lasting[]; onceW: Record<string, number>; reflexW: number; walk: { from: number; to: number; on: On; uid: number; /** ends at this time (Scorching Sun) */ until?: number }[]; /** Phoenix Rite has saved the fortress this siege */ risen?: boolean; matches: { x: number; y: number; r: number; w: number; dmg: number; per: number; at: number; pow: number; name: string }[];
#   fires: { y: number; w: number; on: On; uid: number }[]; ownHedge: { y: number; hp: number; max: number; thorns: number; uid: number } | null; gauge: { w: number; left: number } | null; recent: string[]; soakPaid: { w: number; n: number };
# };

# ---------------- save / resume ----------------
## A siege as plain JSON, to resume after a reload (the generator's position included; effects to draw are dropped).
static func save_siege(s: Dictionary) -> String:
	return J.json(J.mix([s, { "r": { "seed": s.r.seed, "state": s.r.state() }, "fx": [] }]))


static func load_siege(json: String):
	var o = J.parse(json.replace("Confluence", "Water Fusion"))
	if not (o is Dictionary and o.has_all(["over", "wave", "r", "slots", "back"])): return null
	if (((not (o != null)) or o.over) or (not J.is_type(o.wave, "number"))) or (not (o.r != null)):
		return null
	if ((not (o.slots is Array)) or (o.slots.size() != J.size(o.back))) or J.cat([o.slots, o.back]).any(func(p): return (p != null) and (not J.is_type(p.hp, "number"))):
		return null  # saves from before build pads start a fresh siege
	# a part that was added to sieges after this save was made starts as in a new siege, except the marks and lists that the changes below look for
	var fresh := new_siege({ "seed": 1.0, "level": J.nn(o.get("level"), 1.0), "hero": false, "deck": [] })
	for k in fresh:
		if not o.has(k) and not k in ["effV", "fortSecs", "trapWaves"]: o[k] = null if k in ["padIds", "manaBase"] else fresh[k]
	var defaults: Dictionary = J.mix([{ "ranks": {}, "sk": {}, "rs": {}, "manaMax": Num.N.manaMax, "handMax": Num.N.handMax, "fortMult": 1.0, "nextDiscLeft": 0.0, "lastKind": "", "salvWave": -1.0, "freshWave": -1.0, "echoWave": -1.0, "affMax": 0.0, "skipTo": 0.0, "start": 1.0 }, fresh_v2()])
	var sv: Dictionary = J.mix([defaults, o, { "r": Rng.new(o.r["seed"], o.r.state), "fx": [] }])
	# fused cards are known by their names: register the ones this siege holds
	for c in J.cat([sv.hand, sv.deck, sv.discard, J.flat(sv.slots.map(func(x): return (J.cat([[x.card], x.equips]) if x != null else []))), J.flat(sv.back.map(func(f): return (J.cat([[f.card], (f.get("gear") if f.get("gear") != null else [])]) if f != null else [])))]):
		if Fusion.is_fused(c.name):
			learn_fusion(sv, c.name)
	# saves from before these statuses existed
	for e in J.cat([sv.enemies, sv.queue]):
		if e.st.stun == null: e.st.stun = []
		if e.st.burn == null: e.st.burn = []
		if e.st.scorch == null: e.st.scorch = []
		if e.st.cinder == null: e.st.cinder = []
		if e.st.thorns == null: e.st.thorns = []
		if e.st.seeded == null: e.st.seeded = []
	var old: Dictionary = o
	if old.get("field") != null:
		sv.lasting = [J.mix([{ "from": 0.0 }, old.get("field")])]
	sv.erase("field")  # saves from when only one could be active
	if sv.get("affEl") == "Frost": sv.affEl = "Water"  # Frost had an Affinity of its own for a while
	if sv.manaBase == null: sv.manaBase = sv.manaMax
	if sv.lobs == null: sv.lobs = []
	sv.handMax = Num.N.handMax  # the hand limit was removed after some saves were made
	if sv.led == null: sv.led = {}
	sv.eff = Effects.fill_eff(sv.eff)
	sv.sp = J.mix([Spoils.new_sp(), (sv.sp if sv.sp != null else {})])
	# saves from before skills joined Effects
	if not sv.get("effV"):
		Effects.skill_effects(sv.eff, sv.sk, sv.rs, sv.lines)
		sv.effV = 3.0
	# saves from before Glass Hands' damage joined them
	if sv.get("effV") == 2.0:
		if sv.sk.get("Glass Hands"):
			sv.eff.bareTowerDmg *= 0.8
		sv.effV = 3.0
	# saves from before sites: pads kept their old places
	if not (sv.padIds != null):
		sv.padIds = J.mapi(sv.slots, func(_u, i: float): return i)
		sv.padPicks = 0.0
	# forts: saves from when they counted waves (12 s each), then saves from before they had a duration (full, after Effects)
	if not sv.get("fortSecs"):
		for f in sv.back:
			if (f != null) and (J.is_type(f.left, "number")):
				f.left *= 12.0
		sv.fortSecs = true
	for f in sv.back:
		if f != null:
			if f.left == null: f.left = (fort_dur(sv, f.card.name) * 10.0)
	# Traps: saves from when they lasted seconds of battle (about 10 s a wave) and waited for a sign: they arm next wave
	if not sv.get("trapWaves"):
		for f in sv.back:
			if f != null:
				f.left = maxf(1.0, ceilf(f.left / 10.0))
				if f.get("on") == false:
					f.armAt = sv.wave + 1.0
				f.erase("setAt")
		sv.trapWaves = true
	sv.plans = refill_plans(sv)
	# equips from before they knew their Stoke: power 3 or more may have been Stoked (keeps its value), less was not
	if not sv.get("eqStoke"):
		for t in sv.slots:
			for q in J.nn(J.g(t, "equips"), []):
				if (q.get("pow") if q.get("pow") != null else 1.0) >= 3.0:
					q.stoke = q.get("pow")
		sv.eqStoke = true
	return sv


# ---------------- setup ----------------
## Fields added after the first saves: a new siege's values, and the defaults an older save loads with. A function, so no two
##  sieges share an object (Brask's Searing Focus, the bloodline list, the shots in flight).
static func fresh_v2() -> Dictionary:
	return {
		"skip": 1.0,
		"skipHurt": false,
		"skipped": 0.0,
		"realm": 0.0,
		"heroId": "tallow",
		"lines": [],
		"xpMult": 1.0,
		"affEl": "",
		"affOther": 0.0,
		"stoke": 0.0,
		"blaze": 0.0,
		"fuel": 0.0,
		"quick": 0.0,
		"blazes": 0.0,
		"srcCard": "",
		"wild": null,
		"heroFocus": { "id": -1.0, "n": 0.0, "lobs": 0.0 },
		"lobs": [],
		"patches": [],
		"fallow": 0.0,
		"hedge": null,
		"lasting": [],
		"onceW": {},
		"reflexW": -1.0,
		"walk": [],
		"matches": [],
		"fires": [],
		"ownHedge": null,
		"gauge": null,
		"recent": [],
		"soakPaid": { "w": -1.0, "n": 0.0 },
	}


static func has_line(s: Dictionary, name: String) -> bool:
	return s.lines.has(name)


static func new_siege(o: Dictionary) -> Dictionary:
	var r: Rng = Rng.new(o["seed"])
	var s: Dictionary = J.mix([{
		"t": 0.0,
		"r": r,
		"level": o.level,
		"mult": Num.dmg_mult(o.level),
		"uid": 1.0,
		"fort": { "hp": 0.0, "max": 0.0, "shield": 0.0 },
		"mana": Num.N.startMana,
		"clearT": 0.0,
		"hand": [],
		"deck": [],
		"discard": [],
		"slots": [],
		"back": [],
		"aff": 0.0,
		"swells": 0.0,
		"overflowAff": 0.0,
		"nextDisc": 0.0,
		"nextTurretDisc": 0.0,
		"hornUntil": -1.0,
		"rains": [],
		"turretManaWaves": 0.0,
		"chain": 0.0,
		"chainEl": "",
		"spellsCast": 0.0,
		"surge": 0.0,
		"surgeWave": -1.0,
		"heroBoost": 1.0,
		"heroBoostUntil": -1.0,
		"dmgBy": {},
		"manaBy": {},
		"src": "other",
		"hero": { "on": o.hero, "hp": (Num.N.heroHp0 * J.pw(Num.N.fortPerLevel, o.level)), "max": (Num.N.heroHp0 * J.pw(Num.N.fortPerLevel, o.level)), "swing": 0.0, "homeUntil": -1.0, "out": 0.0, "soaks": 0.0, "sweeps": 0.0, "x": 0.5, "y": Num.N.heroAt },
		"enemies": [],
		"eid": 1.0,
		"wave": 0.0,
		"batch": { "start": 0.0, "size": 1.0, "spawned": 0.0, "total": 0.0, "killed": 0.0, "half": null, "boss": false },
		"queue": [],
		"xp": 0.0,
		"embers": 0.0,
		"kills": 0.0,
		"bossKills": [],
		"plays": 0.0,
		"best": 0.0,
		"skipTo": (o.get("skipTo") if o.get("skipTo") != null else 0.0),
		"start": maxf(1.0, floorf((o.get("startWave") if o.get("startWave") != null else 1.0))),
		"fortSecs": true,
		"trapWaves": true,
		"eqStoke": true,
		"padIds": [],
		"padPicks": 0.0,
		"autoplay": J.t(o.get("autoplay")),
		"autoT": 0.0,
		"trapsArmed": false,
		"rules": J.mix([{ "merge": Num.N.mergeBonus }, o.get("rules")]),
		"over": false,
		"fx": [],
		"led": {},
		"eff": Effects.fill_eff(o.get("eff")),
		"effV": 3.0,
		"sp": Spoils.new_sp((o.get("spoils") if o.get("spoils") != null else null)),
		"ranks": J.mix([(o.get("ranks") if o.get("ranks") != null else {})]),
		"sk": J.mix([(o.get("skills") if o.get("skills") != null else {})]),
		"rs": J.mix([(o.get("research") if o.get("research") != null else {})]),
		"manaMax": Num.N.manaMax,
		"handMax": Num.N.handMax,
		"fortMult": 1.0,
		"nextDiscLeft": 0.0,
		"lastKind": "",
		"salvWave": -1.0,
		"freshWave": -1.0,
		"echoWave": -1.0,
		"affMax": 0.0,
		"manaBase": Num.N.manaMax,
	}, fresh_v2(), {
		"realm": (o.get("realm") if o.get("realm") != null else 0.0),
		"heroId": (o.get("heroId") if o.get("heroId") != null else "tallow"),
		"lines": J.copy((o.get("bloodlines") if o.get("bloodlines") != null else [])),
		"xpMult": (o.get("xpMult") if o.get("xpMult") != null else 1.0),
	}])
	# build pads: the map's 6 starting sites are open; Wide Walls, Bulwark Doctrine and Glass Bastion
	# each let the player open one more site of their choice (hidden until then), on or off the path
	var map0: Dictionary = RealmMap.map_of(s.realm)
	s.padIds = J.copy(map0.start)
	s.slots = s.padIds.map(func(_u0): return null)
	s.back = s.padIds.map(func(_u0): return null)
	if not one_pace: s.effBase = s.eff.duplicate(true)
	if o.get("omen") and not one_pace: Omens.begin(s, o.omen, o.get("ahead", 1.0))
	Effects.skill_effects(s.eff, s.sk, s.rs, s.lines)  # skills, research and bloodlines join the Chronicle's perks
	Omens.effects(s)
	if not one_pace: Prizes.bring(s, J.arr(o.get("relics")))
	s.padPicks = minf((map0.sites.size() - map0.start.size()), s.eff.padPicks)
	var r_: float = o.get("rebirths") if o.get("rebirths") != null else 0.0
	s.mult *= J.pw(Num.heritage_dmg(), r_)  # Heritage: every reincarnation keeps about level 10's damage for good
	s.manaBase = Num.N.manaMax + s.eff.manaMax
	s.manaMax = s.manaBase * Omens.purse(s)
	s.fortMult = s.eff.fortHp * J.pw(Num.heritage_hp(), r_)
	s.fort.hp = J.rnd((Num.fort_max(o.level) * s.fortMult))
	s.fort["max"] = s.fort.hp
	var brask: bool = s.heroId == "brask"
	s.hero.hp = ((s.hero["max"] * s.eff.heroHp) * J.pw(Num.heritage_hp(), r_)) * (Num.N.braskHp if brask else 1.0 if one_pace else Heroes.HEALTH[s.heroId])
	s.hero["max"] = s.hero.hp
	if brask:
		s.hero.y = Num.N.braskAt
	if not one_pace:
		s.hero.before = o.get("heroDeeds", 0.0)
		s.hero.done = 0.0
		Heroes.home(s)
		Heroes.pack(s, o.get("kit", []))
	if s.sk.get("Kindled Start"):
		s.mana = s.manaBase + 3.0
	if s.sk.get("Quick Hands"):
		s.quick = 3.0
	s.deck = shuffle(s, o.deck.map(func(name: String): return inst(s, name)))
	# Wild Spark (bloodline): one card in the deck has double effect this siege, another half
	if has_line(s, "Wild Spark"):
		var names: Array = J.copy(J.set_of(o.deck).keys())
		if names.size() >= 2.0:
			var a: float = s.r.pick(names.size())
			var b: float = s.r.pick((names.size() - 1.0))
			if b >= a:
				b += 1.0
			s.wild = { "up": names[a], "down": names[b] }
	# the opening hand always holds two cheap turrets (the deck's top is its end); an X-cost turret is never cheap
	var turret_cost: Callable = func(c):
		var n = J.g(Cards.CARD.get(c.name), "cost")
		return n if (J.g(fx_of(s, c.name), "k") == "turret") and (J.is_type(n, "number")) else null
	
	for k in int(ceilf(2.0 + s.eff.openTurrets)):
		var i: float = J.find_ixi(s.deck, func(c, j: float): return ((j < (s.deck.size() - k)) and ((J.nn(turret_cost.call(c), 99.0)) <= 3.0)))
		if i >= 0.0:
			var t1_ = J.splice(s.deck, i, 1.0, [])
			var c = J.at(t1_, 0)
			s.deck.append(c)
	# Firm Foundations: the cheapest turrets in the deck start built
	for k in int(ceilf((s.sk.get("Firm Foundations") if s.sk.get("Firm Foundations") != null else 0.0))):
		var best: float = -1.0
		var arr2_ = s.deck
		for j in arr2_.size():
			var c = arr2_[j]
			var n = turret_cost.call(c)
			if (n != null) and ((best < 0.0) or (n < turret_cost.call(s.deck[best]))):
				best = j
		var slot: float = free_pad(s)
		if (best >= 0.0) and (slot >= 0.0):
			var t3_ = J.splice(s.deck, best, 1.0, [])
			var c = J.at(t3_, 0)
			_stand(s, slot, c, turret_cost.call(c))
	# Old Habits (bloodline): one random turret or fortification from the deck starts built
	if has_line(s, "Old Habits"):
		var pick: Array = J.mapi(s.deck, func(c, j: float): return [c, j]).filter(func(p0_):
			var c = J.at(p0_, 0)
			return (turret_cost.call(c) != null) or (J.g(fx_of(s, c.name), "k") == "fort")
		)
		if pick.size():
			var t4_ = pick[s.r.pick(pick.size())]
			var c = J.at(t4_, 0)
			var j = J.at(t4_, 1)
			J.splice(s.deck, j, 1.0, [])
			var k: String = fx_of(s, c.name).k
			var slot: float = J.find_ixi(s.slots, func(t, i: float): return (((not (t != null)) and (not (J.at(s.back, i) != null))) and fits(s, c.name, i)))
			if (slot >= 0.0) and (k == "turret"):
				_stand(s, slot, c, turret_cost.call(c))
			elif slot >= 0.0:
				s.back[slot] = mk_fort(s, c, true)
				forts_changed(s)
	for i in int(ceilf(Num.N.openHand + s.eff.openHand)):
		draw_one(s)
	s.mana += s.eff.startMana
	# Muster: the heir starts at its start wave (earlier waves are neither fought nor paid); the opening draft is the
	# biggest pick of the siege (an heirloom once they are open), like Slay the Spire's first choice
	if s.start > 1.0:
		var w: float = s.start - 1.0
		if (fmod((w + 1.0), 10.0)) == 0.0:
			w -= 1.0
		s.wave = w
		s.best = w
		s.start = w + 1.0
	if o.get("ahead", 1.0) > 1.0: s.aheadTo = o.ahead  # the wave it may skip to
	Spoils.opening_draft(s)
	refill_plans(s)
	return s


## Skills, research and card ranks as they are now, for the siege that is being fought. What a skill gives only at the start
## of a siege (cards, mana, a built turret, a pad) it gives once now; learning it again after a reset gives it no second time.
static func study(s: Dictionary, skills: Dictionary, research: Dictionary, ranks: Dictionary, chronicle: Dictionary) -> void:
	if s.over or (s.sk == skills and s.rs == research and s.ranks == ranks): return
	var was: Dictionary = s.eff
	var walls := _walls(s)
	if not s.has("gave"): s.gave = J.mix([s.sk])
	if not s.has("effBase"): s.effBase = Effects.fill_eff(chronicle)
	s.sk = J.mix([skills])
	s.rs = J.mix([research])
	s.ranks = J.mix([ranks])
	s.eff = Effects.fill_eff(s.effBase.duplicate(true))
	Effects.skill_effects(s.eff, s.sk, s.rs, s.lines)
	Omens.effects(s)
	for id in s.sp.heirs: Spoils.HEIR_FX[id].call(s.eff)
	# mana, pads, and the health of the fortress, the hero and the turrets
	s.manaBase += s.eff.manaMax - was.manaMax
	forts_changed(s)
	var map0: Dictionary = RealmMap.map_of(s.realm)
	s.padPicks = clampf(s.eff.padPicks - (s.padIds.size() - map0.start.size()), 0.0, map0.sites.size() - s.padIds.size())
	var more: float = s.eff.fortHp / was.fortHp
	s.fortMult *= more
	var top: float = J.rnd((s.fort["max"] - walls) * more) + _walls(s)
	s.fort.hp = clampf(s.fort.hp + maxf(0.0, top - s.fort["max"]), minf(1.0, s.fort.hp), top)
	s.fort["max"] = top
	for k in ["max", "hp"]: s.hero[k] *= s.eff.heroHp / was.heroHp
	for t in s.slots:
		if t == null: continue
		var part: float = t.hp / t["max"]
		rehp(s, t)
		t.hp = t["max"] * part
	# what a skill gives at the start of a siege
	var fresh := func(n: String) -> float:
		var n_: float = maxf(0.0, J.nn(s.sk.get(n), 0.0) - J.nn(s.gave.get(n), 0.0))
		s.gave[n] = maxf(J.nn(s.sk.get(n), 0.0), J.nn(s.gave.get(n), 0.0))
		return n_
	if fresh.call("Steady Hand"): for i in 2: if s.hand.size() < s.handMax: draw_one(s)
	if fresh.call("Kindled Start"): s.mana = maxf(s.mana, s.manaBase) + 3.0
	if fresh.call("Quick Hands"): s.quick = 3.0
	for k in int(fresh.call("Firm Foundations")):
		var slot: float = free_pad(s)
		var own: Array = s.deck.filter(func(c): return Cards.CARD[c.name].type == "Turret" and Cards.CARD[c.name].cost is float)
		if slot < 0.0 or own.is_empty(): break
		var c: Dictionary = own.reduce(func(a, b): return b if Cards.CARD[b.name].cost < Cards.CARD[a.name].cost else a)
		s.deck = s.deck.filter(func(x): return x.uid != c.uid)
		_stand(s, slot, c, Cards.CARD[c.name].cost)


## A turret that a skill puts on the map from your deck, on a free pad.
static func _stand(s: Dictionary, pad: float, c: Dictionary, paid: float) -> void:
	var twin := Omens.double(s, c)
	s.slots[pad] = mk_tower(s, c, paid)
	Omens.bring_twin(s, int(pad), twin, paid)


## The fortress health that walls give now.
static func _walls(s: Dictionary) -> float:
	var sum := 0.0
	for f in s.back:
		while f != null:
			if trap_on(f): sum += wall_add(s, f)
			f = f.get("also")
	return sum


## A card's rank in this siege (a form has its base card's); with no siege (the gallery), rank 1.
static func rank_in(s, name: String) -> float:
	return J.nn(J.g(J.g(s, "ranks"), Evo.base(name)), 1.0)


## A card's behaviour at the rank this siege uses.
static func fx_of(s: Dictionary, name: String):
	var fx = Cards.ranked_fx(name, rank_in(s, name))
	return Frost.stocked(s, fx) if fx != null and fx.get("stock") else fx


## Register a fused card (at this siege's ranks); a fused wall or low-profile turret stays one.
static func learn_fusion(s: Dictionary, name: String) -> String:
	Fusion.define_fusion(name, s.ranks)
	var lead = J.g(Cards.CARD.get(name), "fused")
	if not (lead != null):
		return name
	if (lead.any(func(n: String): return WALLS.has(n)) and (J.g(Cards.FX.get(name), "k") == "fort")) and WALLS.has(lead[0.0]):
		J.put(WALLS, name, true)
	if LOW.has(lead[0.0]) and (((J.g(Cards.FX.get(name), "k") != "turret") or LOW.has(lead[1.0])) or (J.g(Cards.FX.get(lead[1.0]), "k") != "turret")):
		J.put(LOW, name, true)
	var into = J.g(Cards.FX.get(name).get("sow"), "into")
	if into:
		learn_fusion(s, into)
	return name


## A card's own power in this siege: its rank's stand-in power, Wild Spark (×2 / ×0.5) and Temper (×1.5). Play adds the
##  next-card boosts (Stoke, Blaze) on top; every number a card shows uses this, so the boosts keep their own markers.
static func card_pow(s: Dictionary, name: String) -> float:
	return ((J.nn(J.g(fx_of(s, name), "rp"), 1.0)) * (2.0 if (J.g(s.wild, "up") == Evo.base(name)) else (0.5 if (J.g(s.wild, "down") == Evo.base(name)) else 1.0))) * (Spoils.TEMPER if s.sp.tempered.has(Evo.base(name)) else 1.0)


static func inst(s: Dictionary, name: String) -> Dictionary:
	return { "uid": J.post(s, "uid", 1.0), "name": name, "disc": 0.0 }


static func shuffle(s: Dictionary, a: Array) -> Array:
	for i in range(int((a.size() - 1.0)), int(floorf(0.0)), -1):
		var j: float = s.r.pick(i + 1.0)
		var t5_ = [a[j], a[i]]
		a[i] = t5_[0]
		a[j] = t5_[1]
	return a


# ---------------- cards: costs, draw, salvage, play ----------------
static func cost_of(s: Dictionary, c: Dictionary) -> float:
	var printed = Cards.ranked_cost(c.name, rank_in(s, c.name))
	if J.eq(printed, "X"):
		return 0.0
	var fx = fx_of(s, c.name)
	# turret cost floor (tuning): turrets cost at least N.turretMin, Seeds at least N.seedMin (0 = off)
	var base = maxf(printed, (Num.N.seedMin if J.t(fx.get("sow")) else Num.N.turretMin)) if (J.g(fx, "k") == "turret") and (printed != null) else printed
	if ((J.g(fx, "k") == "spell") and s.eff.firstSpellFree) and (not s.get("spell0")):
		return 0.0  # First Words (deed perk)
	if Omens.on(s, "smith") and J.g(fx, "k") == "equip":
		return 0.0
	if s.sp.freeNext:
		return 0.0  # Quicklime (flask)
	var extra_2: float = ((s.nextDisc + ((s.nextTurretDisc + (s.eff.firstTowerDisc if (s.sp.towerWave != s.wave) else 0.0)) if (J.g(fx, "k") == "turret") else 0.0)) + (c.get("pdisc") if c.get("pdisc") != null else 0.0)) + (1.0 if (s.quick > 0.0) else 0.0)
	var fashion := Omens.fashion(s, c.name)
	extra_2 -= minf(0.0, fashion)
	var tax2: float = maxf(0.0, fashion) + (s.eff.tax.get(fx.k) if fx != null else 0.0) + (1.0 if (s.blaze > 0.0) or c.get("blaze") else 0.0)
	# Common Cause: Neutral cards 1 cheaper with no Affinity
	var cc: float = 1.0 if (s.sk.get("Common Cause") and (s.aff == 0.0)) and (Cards.element_of(c.name) == "Neutral") else 0.0
	# card rebalance ("remove infinite loops"): discounts never take a card below 1 mana; printed 0s stay 0
	# Bone Dice and Sunken Crown (heirlooms) still make a card free
	var floor_: float = 0.0 if (c.disc >= 99.0) else minf(1.0, (base if base != null else 0.0))
	var cost: float = maxf(floor_, (((((base if base != null else 0.0) + tax2) - c.disc) - extra_2) - cc))
	# Stoke: the next card costs double (Sun Altar: +50%)
	return ceilf((cost * (1.5 if sun_altars(s).size() else 2.0))) if (s.stoke > 0.0) else cost


## The Sun Altars working now.
static func sun_altars(s: Dictionary) -> Array:
	return forts(s).filter(func(p0_):
		var f = J.at(p0_, 0)
		return trap_on(f)
	).map(func(p0_):
		var f = J.at(p0_, 0)
		return fx_of(s, f.card.name)
	).filter(func(q): return J.t(q.get("sunAltar")))


## What a Stoke multiplies the next card by: ×3, Sunforged ×4, a rank 3 Sun Altar ×3.5 (the best of them).
static func stoke_x(s: Dictionary) -> float:
	return J.maxa(J.cat([[(4.0 if s.sk.get("Sunforged") else 3.0)], sun_altars(s).map(func(q): return (q.get("stokeX") if q.get("stokeX") != null else 0.0))]))


## A Monument stands beside the path, a Trap on it; turrets go anywhere.
static func is_monument(s, name: String) -> bool:
	return J.t(J.g(Cards.ranked_fx(name, rank_in(s, name)), "monument"))


static func fits(s: Dictionary, name: String, pad: float) -> bool:
	return (J.g(Cards.FX.get(name), "k") != "fort") or (on_path(s, pad) != is_monument(s, name))


## Does this card level up what stands on pad i? The same card does, whatever form it took. There is no highest level.
static func levels_up(s: Dictionary, name: String, i: float) -> bool:
	var on = J.at(s.slots, i) if target_kind(name) == "slot" else (J.at(s.back, i) if target_kind(name) == "back" else null)
	return Evo.same(on, name) and not (not s.rules.get("merge")) and (not one_pace or on.lvl < Num.N.mergeMaxLvl)


## Trap equips (equips work on turrets and Traps): can this equip go on pad i? A turret takes any; a Trap that isn't
##  under a turret takes any too, except that the ones that only make things faster (and Crits) need a Trap that Bursts.
static func equip_fits(s: Dictionary, name: String, i: float) -> bool:
	if J.at(s.slots, i) != null:
		return true
	var f = J.at(s.back, i)
	var q = fx_of(s, name)
	if (((not (f != null)) or f.get("under")) or (J.g(q, "k") != "equip")) or is_monument(s, f.card.name):
		return false
	if q.get("crown"): return false
	if q.get("bite"): return bursts(fx_of(s, f.card.name))
	if fx_of(s, f.card.name).get("mimic"): return true  # what a Linchpin wears works on every Trap it copies
	return bursts(fx_of(s, f.card.name)) or (not (((((q.get("rate") or q.get("crit4")) or q.get("heatFast")) and (not (q.get("on") != null))) and (not q.get("pierce"))) and (not q.get("mult"))))


static func bursts(fx) -> bool:
	var q = fx
	return (J.g(q, "floodgate") or J.g(q, "cinderTrap")) or J.g(q, "spikes") or J.g(q, "caldera")


static func is_x(c: Dictionary) -> bool:
	return J.eq(J.g(Cards.CARD.get(c.name), "cost"), "X")


## The mana an All-in (X) card spends if played now: all of it (Last Coin keeps 1).
static func x_paid(s: Dictionary) -> float:
	return s.mana - (1.0 if s.sk.get("Last Coin") and (s.mana > 1.0) else 0.0)


## The printed cost (rank included), for showing when a card got cheaper.
static func printed_cost(s: Dictionary, c: Dictionary):
	return Cards.ranked_cost(c.name, rank_in(s, c.name))


static func can_afford(s: Dictionary, c: Dictionary) -> bool:
	return (s.mana >= 1.0) if is_x(c) else (s.mana >= cost_of(s, c) or (not one_pace and Frost.shortfall(s, cost_of(s, c)) >= 0.0))


## Draw a card (Spoils flasks use it).
static func draw_card(s: Dictionary):
	return draw_one(s)


## A new card for this siege (a Spoils card).
static func new_card(s: Dictionary, name: String) -> Dictionary:
	return inst(s, name)


static func draw_one(s: Dictionary):
	if s.hand.size() >= s.handMax:
		return null
	if not s.deck.size():
		# the discard pile reshuffles once a wave (card rebalance 2026-12-16): a draw engine can run through the deck, not around it forever
		if (not s.discard.size()) or (s.get("shuffleWave") == s.wave):
			return null
		s.shuffleWave = s.wave
		s.deck = shuffle(s, s.discard.map(func(c): return J.mix([c, { "disc": 0.0, "pow": 1.0 }])))
		s.discard = []
		if has_line(s, "Second Sight"):
			s.mana = maxf(0.0, (s.mana - 2.0))  # Second Sight: reshuffling costs 2 mana
	var c_2 = s.deck.pop_back()
	s.hand.append(c_2)
	return c_2


## Mana a discarded card gives now: +1, +2 for Salvager's first of the wave, 0 with Banked Coals.
static func salvage_mana(s: Dictionary) -> float:
	return s.eff.salvMana + (1.0 if s.sk.get("Salvager") and (s.salvWave != s.wave) else 0.0)


## Discard a card from hand for +1 mana (past max it becomes Affinity).
static func salvage(s: Dictionary, hand_ix: float) -> bool:
	var c = J.at(s.hand, hand_ix)
	if (not (c != null)) or s.over:
		return false
	J.splice(s.hand, hand_ix, 1.0, [])
	c.disc = 0.0
	c.blaze = false
	c.rip = 0.0
	c.erase("boost")
	s.discard.append_array(home([c]))
	Landless.discarded(s, c)
	Ledger.note(s.led, "salv")
	# Salvager: the first salvage each wave gives +2
	var mana: float = salvage_mana(s)
	if s.sk.get("Salvager"):
		s.salvWave = s.wave
	# Fuel the Pyre: the next fire card salvaged gives +1 more (rank 2: +2)
	var fuel: float = J.nn(fx_of(s, "Fuel the Pyre").get("fuelMana"), 1.0) if (s.fuel > 0.0) and (Cards.element_of(c.name) == "Fire") else 0.0
	if fuel:
		s.fuel -= 1.0
	if mana + fuel:
		gain_mana(s, (mana + fuel))
	# Ash Salvage (skill): salvaging Burns the front 3
	if s.sk.get("Ash Salvage"):
		var was: String = s.src
		s.src = "skill"
		for e in front(s, 3.0):
			apply(s, e, "burn", (1.0 + s.sk.get("Ash Salvage")), -3.0)
		s.src = was
	return true


## Fresh Orders (skill): once per wave, shuffle the hand into the deck and draw that many.
static func fresh_orders(s: Dictionary) -> bool:
	if (((not s.sk.get("Fresh Orders")) or (s.freshWave == s.wave)) or s.over) or (not s.hand.size()):
		return false
	s.freshWave = s.wave
	var n: float = s.hand.size()
	s.deck = shuffle(s, J.cat([s.deck, s.hand.map(func(c): return J.mix([c, { "disc": 0.0 }]))]))
	s.hand = []
	for i in int(ceilf(n)):
		draw_one(s)
	return true


## What a card needs as a target: a turret slot, an existing turret, a back-row slot, or nothing.
static func target_kind(name: String) -> String:
	var k = J.g(Cards.FX.get(name), "k")
	return "slot" if (k == "turret") else ("turret" if (k == "equip") else ("back" if (k == "fort") else "none"))


## How a spell is aimed when dragged onto the map (every card is played by drag and drop):
##  'area' = a circle you drop on the field (it hits every enemy inside; this replaced
##  "the front N enemies"; N still sets the circle's size and Focus), 'enemy' = drop on one enemy, 'map' = drop anywhere (whole map, the walls, or no target).
static func spell_aim(name: String) -> String:
	var fx = Cards.FX.get(name)
	if J.g(fx, "k") != "spell":
		return "map"
	return "area" if (fx.get("front") or fx.get("nearest")) or J.g(fx.get("rain"), "front") else ("enemy" if fx.get("toughest") else "map")


## How many enemies an area spell hits at most (the old "front N").
static func area_n(fx: Dictionary) -> float:
	return J.nn(J.nnf((fx.get("front") if fx.get("front") != null else fx.get("nearest")), func(): return J.g(fx.get("rain"), "front")), 0.0)


## An area spell's radius in map units (the field is 60 wide): bigger N, bigger circle.
static func aim_radius(s: Dictionary, name: String) -> float:
	var fx = fx_of(s, name)
	return (Num.N.aimR0 + (Num.N.aimPer * area_n(fx))) * (Imbue.WIDE if Imbue.has(Imbue.now(name), "wide") else 1.0) if (J.g(fx, "k") == "spell") else 0.0


## Up to n live enemies within r of a point, nearest the centre first.
static func in_area(s: Dictionary, at: Dictionary, r: float, n = null) -> Array:
	if n == null: n = INF
	return J.slice(J.sort(live(s).map(func(e): return { "e": e, "d": RealmMap.gap(ep(s, e), at, Num.N.laneWidth) }).filter(func(x): return (x.d <= r)), func(a, b): return (a.d - b.d)), 0.0, n).map(func(x): return x.e)


## Where the bot and autoplay drop an area spell: the enemy position (among the 12 nearest the walls) with the most
##  enemies inside the circle, ties to the one nearest the walls.
static func auto_aim(s: Dictionary, r: float):
	var cands: Array = front(s, 12.0)
	var best = null
	var most: float = 0.0
	for e in cands:
		var p: Dictionary = ep(s, e)
		var n: float = in_area(s, p, r).size()
		if n > most:
			most = n
			best = p
	return best


## The live enemy nearest a point (an 'enemy' spell's drop).
static func enemy_at(s: Dictionary, at: Dictionary):
	var best = null
	var bd: float = INF
	for e in live(s):
		var d: float = RealmMap.gap(ep(s, e), at, Num.N.laneWidth)
		if d < bd:
			bd = d
			best = e
	return best


# What the player picked for a card that asks: which effect of a Choose one card, and the two cards to Fuse (hand index or pad).
#  Leave it out and the card picks for itself, as the bot and autoplay do.
# export type Part = { hand?: number; pad?: number };

# export type Pick = { mode?: number; parts?: [Part, Part] };

## Play the card at handIx. `target` is a slot index for turrets, equips and fortifications; `aim` is where a spell
##  was dropped on the map (leave it out and the spell aims itself, as the bot and autoplay do).
static func play(s: Dictionary, hand_ix: float, target = null, aim = null, pick = null) -> bool:
	if target == null: target = -1.0
	if pick == null: pick = {}
	var c = J.at(s.hand, hand_ix)
	if (not (c != null)) or s.over:
		return false
	var fx = fx_of(s, c.name)
	if not (fx != null):
		return false
	if (not can_afford(s, c)) or ((fx.k == "spell") and (not castable(s, c, fx, pick))):
		return false
	var tk: String = target_kind(c.name)
	if ((tk == "slot") or (tk == "back")) and (not ((target >= 0.0) and (target < s.slots.size()))):
		return false
	if tk == "turret" and Omens.on(s, "smith"):
		target = Omens.smith(s, c.name)
		if target < 0.0: return false
		s.fx.append({ "e": "smith", "pad": target, "name": c.name })
	if (tk == "back") and (not fits(s, c.name, target)):
		return false  # Traps on the path, Monuments beside it
	if (tk == "turret") and (not equip_fits(s, c.name, target)):
		return false
	# recordings of the web game have a highest level: there, a card that would pass it can't be played
	var onto = J.at(s.slots, target) if (tk == "slot") else (J.at(s.back, target) if (tk == "back") else null)
	if onto != null and Evo.same(onto, c.name) and s.rules.get("merge") and not levels_up(s, c.name, target):
		return false
	# pay
	var paid = null
	if is_x(c):
		paid = x_paid(s)
		s.mana -= paid
		s.mana = maxf(s.mana, minf(paid, J.orr((fx.get("leaveMana") if (fx.k == "spell") else false), 0.0)))
	else:
		paid = cost_of(s, c)
		if s.mana < paid: Frost.spend(s, Frost.shortfall(s, paid))  # Company Store
		s.mana = maxf(0.0, s.mana - paid)
	Heroes.played(s, paid)
	Landless.played(s, c.name)
	# the effect multiplier: Stoke ×3 (stokeX), Blaze ×1.5; a Stoked All-in card counts half its mana
	var stoked: bool = s.stoke > 0.0
	var blazed: bool = (s.blaze > 0.0) or (not (not c.get("blaze")))
	# Ripen (earth): +N.ripePer for each wave the card waited in hand
	var ripe: float = (1.0 + (Num.N.ripePer * (c.get("rip") if c.get("rip") != null else 0.0))) if ripens(s, c) else 1.0
	c.rip = 0.0
	var stoke_f: float = stoke_x(s) if stoked else 1.0
	var pow_: float = ((((card_pow(s, c.name) * stoke_f) * (1.5 if blazed else 1.0)) * ripe) * (c.get("boost") if c.get("boost") != null else 1.0)) * (c.get("fpow") if c.get("fpow") != null else 1.0) * Frost.deep(s, c)
	if not c.get("vanish"):
		c.erase("boost")
	c["pow"] = pow_
	if stoked:
		c.stoke = stoke_f
	else:
		c.erase("stoke")
	s.sp.freeNext = false
	c.x = ((paid / 2.0) if stoked else paid) if is_x(c) else 0.0
	if stoked:
		s.stoke = 0.0
		s.fx.append({ "e": "stoke" })
		if s.sk.get("Stoker's Rhythm"):
			draw_one(s)
	if s.blaze > 0.0:
		s.blaze -= 1.0
	c.blaze = false
	if s.quick > 0.0:
		s.quick -= 1.0
	if s.nextDiscLeft > 1.0:
		s.nextDiscLeft -= 1.0
	else:
		s.nextDisc = 0.0
		s.nextDiscLeft = 0.0
	if fx.k == "turret":
		s.nextTurretDisc = 0.0
		s.sp.towerWave = s.wave
	# Two Banners: a turret after a spell, or a spell after a turret, makes the next card 1 cheaper
	var kind: String = fx.k if (fx.k == "turret") or (fx.k == "spell") else ""
	if ((s.sk.get("Two Banners") and kind) and s.lastKind) and (kind != s.lastKind):
		s.nextDisc += 1.0
	if kind:
		s.lastKind = kind
	if (fx.k == "spell") and s.eff.firstSpellFree:
		s.spell0 = true
	noteplay(s, c.name, fx.k, paid)
	# Leviathan Ballista: every play adds a copy that costs 1 more, for this siege only
	if (fx.k == "turret") and fx.get("grow"):
		var cp: Dictionary = inst(s, c.name)
		cp.pdisc = (c.get("pdisc") if c.get("pdisc") != null else 0.0) - 1.0
		cp.grown = true
		J.splice(s.deck, s.r.pick((s.deck.size() + 1.0)), 0.0, [cp])
	# the card leaves the hand: the parts of a Fuse to the right of it move one place
	var moved: Callable = func(q): return ({ "hand": (q.get("hand") - 1.0) } if (q.get("hand") != null) and (q.get("hand") > hand_ix) else q)
	if pick.get("parts") != null:
		pick = J.mix([pick, { "parts": [moved.call(pick.get("parts")[0.0]), moved.call(pick.get("parts")[1.0])] }])
	J.splice(s.hand, hand_ix, 1.0, [])
	c.disc = 0.0
	c.erase("back")
	s.plays += 1.0
	if s.get("omen"): Omens.played(s, c.name)
	s.manaBy[fx.k] = (s.manaBy.get(fx.k) if s.manaBy.get(fx.k) != null else 0.0) + paid
	if fx.k == "spell":
		s.manaBy[("spell:" + c.name)] = ((J.nn(s.manaBy.get(("spell:" + c.name)), 0.0)) + paid)
	# resolve
	if fx.k == "turret":
		var meal := _devour(s, target, c.name, fx) if fx.get("devour") else {}
		if fx.get("delve"): meal = { "lvl": J.nn(Frost.delved(s, fx).get("lvl"), 0.0), "equips": [] }
		var old = J.at(s.slots, target)
		if ((old != null) and s.rules.get("merge")) and Evo.same(old, c.name):
			level_up(s, old, c, paid)
			Omens.both_up(s, old, c, paid)
			note_merge(s, old.lvl, true)
			if s.eff.mergeRefund:
				gain_mana(s, s.eff.mergeRefund)
		else:
			var keep: Array = kept_equips(s, old)
			if old != null:
				s.discard.append_array(home(J.cat([[old.card], old.equips.filter(func(q): return (not J.has(keep, q))), old.copies])))
			clear_fort(s, target)  # a tower built on a fort's pad replaces it
			var twin := Omens.double(s, c)
			s.slots[target] = mk_tower(s, c, paid)
			if building_ahead(s):
				s.slots[target].lvl += Num.N.aheadLevel
				rehp(s, s.slots[target])
				s.slots[target].hp = s.slots[target]["max"]
			s.slots[target].equips.append_array(keep)
			if keep.size():
				rehp(s, s.slots[target])
				s.slots[target].hp = s.slots[target]["max"]
			plant(s, target)
			Omens.bring_twin(s, int(target), twin, paid)
			Ledger.note(s.led, "tb")
			Ledger.note(s.led, ("tb:on" if on_path(s, target) else "tb:off"))
		if meal: _fed(s, s.slots[target], meal)
		note_full(s)
		if fx.get("onPlay") == "discountMax":
			for k in int(ceilf((fx.get("discountMaxN") if fx.get("discountMaxN") != null else 1.0))):
				discount_max(s, k)
		if fx.get("onPlayMana"):
			gain_mana(s, J.rnd((fx.get("onPlayMana") * pow_)))
	elif fx.k == "equip":
		var tw = J.at(s.slots, target)
		var tr = s.back[target]
		if tw != null:
			attach(s, tw, c, paid)
		else:
			attach_trap(s, tr, c)
		Ledger.note(s.led, "eq")
		Ledger.top(s.led, "mx:eq", (tw.equips.size() if tw != null else tr.get("gear").size()))
		# Root Anchor: grows at once
		if fx.get("growNow"):
			if tw != null:
				grow_tower(s, tw, fx.get("growNow"))
			else:
				tr.grow = (tr.get("grow") if tr.get("grow") != null else 0.0) + fx.get("growNow")
		if fx.get("discountRand"):
			for k in int(ceilf((fx.get("discountN") if fx.get("discountN") != null else 1.0))):
				discount_rand(s)
	elif fx.k == "fort":
		if J.g(J.at(s.back, target), "under"):
			clear_tower(s, target)  # the Trap under a fused turret goes with the turret
		var old = J.at(s.back, target)
		if ((old != null) and s.rules.get("merge")) and Evo.same(old, c.name):
			un_fort(s, old)
			level_up(s, old, c, 0.0)
			if trap_on(old):
				wall_up(s, old)
			note_merge(s, old.lvl, false)
		else:
			if old != null:
				s.discard.append_array(home(J.cat([[old.card], old.copies, (old.get("gear") if old.get("gear") != null else [])])))
			clear_tower(s, target)  # a fort built on a tower's pad replaces it
			s.back[target] = mk_fort(s, c, building_ahead(s))
			if not trap_on(s.back[target]) and not fx.get("monument") and Heroes.short_fuse(s, int(target)):
				s.back[target].armAt -= 1.0
				if s.back[target].armAt <= s.wave: activate(s, s.back[target], target, "armed")
			if fx.get("armNow") or fx.get("monument"):
				activate(s, s.back[target], target, "armed")
			start_fresh(s, s.back[target])
			Ledger.note(s.led, "fb")
			if not trap_on(s.back[target]):
				Ledger.note(s.led, "trap:set")
		Imbue.wake(s)
		note_full(s)
		forts_changed(s)
	else:
		resolve_spell(s, c, fx, paid, pow_, aim, pick)
	affinity_for(s, c.name)
	if building_ahead(s) and s.ahead.draws > 0.0: _draw_to_build(s)
	return true


## Playing an element's card: +1 Affinity (a card of two elements counts as the one you are on, so it never wipes Affinity).
static func affinity_for(s: Dictionary, name: String) -> void:
	var el: String = s.affEl if s.affEl and Cards.has_el(name, s.affEl) else Cards.element_of(name)
	if Cards.AFF_ELEMENTS.has(el):
		set_element(s, el)
		gain_affinity(s, 1.0)


## A spell leaves the hand and is cast: the Chain, the echoes, the spell base rules (first and linked spell draw, a kill refunds) and
##  where the card goes.
static func resolve_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, aim, pick = null) -> void:
	if pick == null: pick = {}
	var el: String = Cards.element_of(c.name)
	var first: bool = s.get("firstSpellW") != s.wave
	var broken: bool = s.chain > 0.0 and chain_for(s, c.name) == 0.0
	if not (broken and Heroes.keeps_chain(s)): s.chain = chain_for(s, c.name)  # an unrelated spell breaks the chain (other cards don't, spell review 2026-12-21)
	var linked: bool = s.chain >= 1.0
	var k0: float = s.kills
	cur_pick = pick
	s.src = "spell:" + c.name
	s.srcCard = c.name
	cur_aim = aim if aim != null else null
	if fx.get("delve"): fx = Frost.delved(s, fx, aim)
	cast_spell(s, c, fx, paid, pow_)
	# Spell Echo: the first spell each wave is cast twice
	if s.sk.get("Spell Echo") and (s.echoWave != s.wave):
		s.echoWave = s.wave
		cast_spell(s, c, fx, paid, pow_)
	# Echoing Conch (heirloom): the first spell each wave again at half power
	if s.eff.echoHalf and (s.sp.echoWave != s.wave):
		s.sp.echoWave = s.wave
		cast_spell(s, c, fx, paid, (pow_ * s.eff.echoHalf))
	if Imbue.has(c, "echo"): cast_spell(s, c, fx, paid, pow_ * Imbue.ECHO)
	# Clockwork Relay: the first spell each wave again at half power
	var relay: float = last_sum(s, "relay") if (first and (not (fx.get("field") != null))) and (not (fx.get("next") != null)) else 0.0
	if relay:
		mini_(s, c.name, (relay * (pow_ / float(card_pow(s, c.name)))), c.uid, true, aim, paid)
	Heroes.spell(s, c.name, pow_)
	if not one_pace: _rung(s, c, fx, pow_, aim)
	s.src = "other"
	s.srcCard = ""
	c.held = 0.0
	cur_aim = null
	cur_pick = {}
	# spell base rule: the second related spell in a row draws a card (once a wave): combos extend themselves
	if (Num.N.chainDraw and linked) and (s.get("chainDrawW") != s.wave):
		s.chainDrawW = s.wave
		draw_one(s)
	# spell base rule: the first spell cast each wave draws a card
	if first:
		s.firstSpellW = s.wave
		for k in int(ceilf(Num.N.firstSpellDraw)):
			draw_one(s)
	if Imbue.has(c, "draw"): draw_one(s)
	# Pressure Gauge
	if ((linked and (s.gauge != null)) and (s.gauge.w == s.wave)) and (s.gauge.left > 0.0):
		s.gauge.left -= 1.0
		gain_mana(s, 1.0)
	s.chain += 2.0 if fx.get("both") != null else 1.0
	s.chainEl = s.chainEl if (el == "Neutral") and s.chainEl else el
	s.fx.append({ "e": "spell", "name": c.name })
	if Num.N.spellKillMana and (s.kills > k0):
		gain_mana(s, Num.N.spellKillMana)  # spell base rule: a spell that kills refunds mana
	# prototype Echo: back on top of the deck
	if ((not fx.get("spent")) and (J.g(fx.get("fuse"), "spends") != "fuse")) and (not c.get("vanish")):
		if Num.N.spellEcho:
			s.deck.append(c)
		elif Imbue.again(s, c):
			s.hand.append(c)
		else:
			s.discard.append(c)
	s.spellsCast += 1.0
	s.recent.append(c.name)
	if s.recent.size() > 12.0:
		s.recent.pop_front()


# ---------------- new spell words ----------------
## What one lasting spell does; the effects of different ones add up.
## What casting a spell sets off: a Long Echo that waits for an aimed one, Full Circle, and Bell Ropes.
static func _rung(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float, aim) -> void:
	if fx.get("echoNext"): s.echoNext = fx.echoNext
	elif s.get("echoNext", 0.0) and spell_aim(c.name) == "area":
		var at = aim if aim != null else auto_aim(s, aim_radius(s, c.name))
		if at != null:
			for k in int(s.echoNext): J.dflt(s, "later", []).append({ "t": s.t + 5.0 * (k + 1.0), "name": c.name, "pow": pow_, "at": { "x": at.x, "y": at.y } })
			s.echoNext = 0.0
	var mend := last_sum(s, "spellRepair")
	if mend: repair(s, mend)
	for t in s.slots:
		if t != null and equip_has(s, t.equips, "ring"): t.cd = 0.0
	for f in forts(s):
		if trap_on(f[0]) and equip_has(s, J.nn(f[0].get("gear"), []), "ring"):
			f[0].armed = true
			s.trapsArmed = true
	if equip_has(s, J.nn(s.hero.get("gear"), []), "ring"): s.hero.swing = maxf(s.hero.swing, 5.0)


static func equip_has(s: Dictionary, equips: Array, key: String) -> bool:
	return equips.any(func(q): return J.t(J.g(fx_of(s, q.name), key)))


## Spells that Long Echo repeats land when their time comes.
static func _echoes(s: Dictionary) -> void:
	if not s.get("later"): return
	for it in s.later.filter(func(x): return x.t <= s.t):
		s.later.erase(it)
		var fx: Dictionary = fx_of(s, it.name)
		mini_(s, it.name, it.pow / card_pow(s, it.name), -0.8, fx.has("match") or fx.has("line"), it.at)


## Standing Order: is the fortress being damaged now, or was it in the last 5 s?
static func _alarm(s: Dictionary) -> void:
	var now: float = s.fort.hp + s.fort.shield
	if now < s.get("fortWas", now) - 0.01: s.alarmUntil = s.t + 5.0
	s.fortWas = now


static func last_fx(s: Dictionary, l: Dictionary):
	return fx_of(s, l.name)


## One number of the lasting spells at work, added up over all of them (a yes or no counts 1 for each yes).
static func last_sum(s: Dictionary, k: String) -> float:
	var n: float = 0.0
	for l in s.lasting:
		n += J.num(J.nn(J.g(J.g(last_fx(s, l), "field"), k), 0.0))
	return n


## Casts a spell that lasts several waves, or starts its waves over if it is still active.
static func set_lasting(s: Dictionary, name: String, from: float, until: float, uid: float, pow_: float) -> void:
	var l = J.find(s.lasting, func(x): return (x.name == name))
	if l != null:
		l.until = maxf(l.until, until)
		l["pow"] = maxf(l["pow"], pow_)
	else:
		s.lasting.append({ "name": name, "from": from, "until": until, "uid": uid, "pow": pow_ })


## The waves a lasting spell still works, counting the wave on the field (or the next one, between waves).
static func waves_left(s: Dictionary, l: Dictionary) -> float:
	return maxf(1.0, ((l.until - maxf(l.from, own_wave(s))) + 1.0))


## Would this card only start a spell's waves over?
static func is_lasting(s: Dictionary, name: String) -> bool:
	return s.lasting.any(func(l): return (l.name == name))


## Every Trap on the board with its pad, a fused Trap's second one included.
static func forts(s: Dictionary) -> Array:
	var out: Array = []
	var arr6_ = s.back
	for i in arr6_.size():
		var f = arr6_[i]
		if f != null:
			out.append([f, i])
			if f.get("also") != null:
				out.append([f.get("also"), i])
	return out


# ---------------- powerhouses (2026-12-25) ----------------
## Every Trap and Monument, and what each Linchpin copies: another active Trap at its pad, at part of its strength, with a
## timer of its own.
static func at_work(s: Dictionary) -> Array:
	var all := forts(s)
	if one_pace: return all
	var out := all.duplicate()
	for p in all:
		var pin: Dictionary = p[0]
		var fx: Dictionary = fx_of(s, pin.card.name)
		if not fx.get("mimic") or not trap_on(pin): continue
		var had: Array = pin.get("mimics", [])
		pin.mimics = []
		for q in all:
			var f: Dictionary = q[0]
			var own: Dictionary = fx_of(s, f.card.name)
			if not trap_on(f) or own.get("monument") or own.get("mimic"): continue
			var m = J.find(had, func(x): return x.of == f.uid)
			if m == null: m = { "of": f.uid, "uid": -1000000.0 - pin.uid * 1000.0 - f.uid, "t": 0.0, "armed": true, "on": true, "w": s.wave }
			if m.w != s.wave: m.merge({ "w": s.wave, "t": 0.0, "armed": true }, true)
			m.card = { "uid": m.uid, "name": f.card.name, "pow": J.nn(f.card.get("pow"), 1.0) * fx.mimic * f_mult(s, pin) }
			m.lvl = f.lvl
			m.left = f.left
			m.copies = []
			m.grow = J.nn(f.get("grow"), 0.0)
			m.gear = J.arr(f.get("gear")) + J.arr(pin.get("gear"))
			m.wide = J.nn(fx.get("evoReach"), 0.0) * Num.N.rangeUnit
			pin.mimics.append(m)
			out.append([m, p[1]])
		pin.t = -J.reduce(pin.mimics, 0.0, func(a: float, m): return a + J.nn(m.get("shots"), 0.0))  # field.gd shows a Trap at work each time its time goes down
	return out


## The Affinity between Swells under your best Moonwheel, or 0.
static func _moon(s: Dictionary) -> float:
	if s.affEl != "Water": return 0.0
	var best := 0.0
	for p in forts(s):
		var moon = J.g(fx_of(s, p[0].card.name), "moon")
		if moon and trap_on(p[0]):
			var every := maxf(5.0, moon - (p[0].lvl - 1.0))
			best = minf(best, every) if best else every
	return best


## How many different cards you have played in this siege.
static func mustered(s: Dictionary) -> float:
	return s.led.keys().filter(func(k): return k.begins_with("pc:")).size()


## The levels of all turrets but the one on this pad.
static func _levels(s: Dictionary, but: int) -> float:
	var n := 0.0
	for i in s.slots.size(): if s.slots[i] != null and i != but: n += s.slots[i].lvl
	return n


## The Warwolf is played on this pad: every other turret is taken down, and one it does not level up counts too.
static func _devour(s: Dictionary, target: float, name: String, fx: Dictionary) -> Dictionary:
	var onto := int(target) if Evo.same(s.slots[target], name) else -1
	var meal := { "lvl": _levels(s, onto), "equips": [] }
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or i == onto: continue
		if fx.get("devourEquips"):
			meal.equips.append_array(t.equips.filter(func(q): return not q.get("built")))
			t.equips = t.equips.filter(func(q): return q.get("built"))
		clear_tower(s, i)
		for e in s.enemies: if e.get("tgt") == i: e.tgt = null
	return meal


static func _fed(s: Dictionary, t: Dictionary, meal: Dictionary) -> void:
	t.lvl += meal.lvl
	for q in meal.equips: attach(s, t, q, 0.0)
	rehp(s, t)
	t.hp = t["max"]


## A turret that is only looked at, with what playing it would do: The Warwolf's levels.
static func _as_played(s: Dictionary, t: Dictionary, pad: int) -> Dictionary:
	if J.g(fx_of(s, t.card.name), "devour"):
		t.lvl += _levels(s, pad if pad >= 0 and Evo.same(s.slots[pad], t.card.name) else -1)
		rehp(s, t)
	return t


## The Old Barrow spends growth instead of one of its waves, if it has enough.
static func _feasts(s: Dictionary, f: Dictionary) -> bool:
	var feast = J.g(fx_of(s, f.card.name), "feast")
	if not feast or J.nn(f.get("grow"), 0.0) < feast: return false
	f.grow -= feast
	return true


## Mother Oak: what the turret that grew most gained since the last wave goes to all. What the Oak gives doesn't count next time.
static func _oaks(s: Dictionary) -> void:
	var most := 0.0
	for t in s.slots: if t != null: most = maxf(most, J.nn(t.get("grow"), 0.0) - J.nn(t.get("oak"), 0.0))
	var give := 0.0
	for p in forts(s):
		var oak = J.g(fx_of(s, p[0].card.name), "oak")
		if not oak or not trap_on(p[0]): continue
		give += J.rnd(oak * maxf(2.0, most) * f_mult(s, p[0]))
		p[0].t -= 1.0  # seen at work
	for t in s.slots:
		if t == null or t.get("sowAt") != null: continue
		grow_tower(s, t, give)
		t.oak = J.nn(t.get("grow"), 0.0)


## What a Crown Gear among a turret's equips brings: a part of every equip on the other turrets (rank 2: and on Traps).
static func _crowned(s: Dictionary, pad: int, own: Array) -> Array:
	var got := []
	for c in own:
		var fx = fx_of(s, c.name)
		if not J.g(fx, "crown"): continue
		var share: float = fx.crown
		var from := []
		for j in s.slots.size(): if j != pad and s.slots[j] != null: from.append_array(s.slots[j].equips)
		if fx.get("crownTraps"): for p in forts(s): from.append_array(J.arr(p[0].get("gear")))
		for q in from:
			if not J.g(fx_of(s, q.name), "crown"): got.append(J.mix([q, { "part": share, "pow": J.nn(q.get("pow"), 1.0) * share }]))
	return got


## Abyssal Harpoon: an attack that hits a Dragged enemy makes the card stronger, once for each attack.
static func _bite(s: Dictionary, equips: Array, hit: Array) -> bool:
	if not equip_has(s, equips, "bite") or not hit.any(func(e): return stacks(s, e, "drag") > 0.0): return false
	for q in equips:
		var bite = J.g(fx_of(s, q.name), "bite")
		if bite: q.bite = J.nn(q.get("bite"), 0.0) + bite * J.nn(q.get("pow"), 1.0)
	return true


## The Calderas at work, and what Linchpins copy of them.
static func _calderas(s: Dictionary) -> Array:
	var out := []
	if one_pace: return out
	for p in forts(s):
		if not trap_on(p[0]): continue
		for f in [p[0]] + p[0].get("mimics", []): if J.g(fx_of(s, f.card.name), "caldera"): out.append(f)
	return out


static func _collect(s: Dictionary, n: float) -> void:
	if n > 0.0: for f in _calderas(s): f.heap = J.nn(f.get("heap"), 0.0) + n


## An enemy died: its Burn goes to the Calderas, and an Old Barrow near it grows.
static func _mourn(s: Dictionary, e: Dictionary) -> void:
	_collect(s, stacks(s, e, "burn"))
	for p in forts(s):
		var feed = J.g(fx_of(s, p[0].card.name), "feed")
		if feed and trap_on(p[0]) and RealmMap.gap(ep(s, e), pad_at(s, p[1]), Num.N.laneWidth) <= trap_reach_of(s, p[0]):
			p[0].grow = J.nn(p[0].get("grow"), 0.0) + feed
			p[0].t -= 1.0  # seen at work


static func once_used(s: Dictionary, name: String) -> bool:
	return s.onceW.get(name) == s.wave


## Can this spell do anything now? (Once a wave cards already used, a search that would find nothing, nothing to fuse.)
static func castable(s: Dictionary, c: Dictionary, fx = null, pick = null) -> bool:
	if fx == null: fx = fx_of(s, c.name)
	if pick == null: pick = {}
	if fx.get("once") and once_used(s, c.name):
		return false
	if fx.get("fuse") != null:
		return (valid_parts(s, c, fx, pick.get("parts")) if pick.get("parts") != null else auto_parts(s, c, fx)) != null
	if (fx.get("seek") != null) and fx.get("once"):
		return seek_ix(s, fx.get("seek"), c.name) >= 0.0
	if fx.get("recall") and fx.get("once"):
		return recall_ix(s, fx.get("recall"), c.name) >= 0.0
	if fx.get("rot"):
		return s.back.any(func(f): return (((f != null) and trap_on(f)) and (not f.get("under"))) and (not is_monument(s, f.card.name)))
	if fx.get("spare") != null:
		return s.hand.any(func(h): return ((not is_same(h, c)) and is_part(s, h)))
	if fx.get("revive") != null:
		return false  # only as a Reflex
	if fx.get("armSooner"):
		return forts(s).size() > 0.0
	if fx.get("vent"):
		return s.slots.any(func(t): return (t != null) and (t.get("sowAt") == null))
	if (fx.get("choose") != null) and (pick.get("mode") != null):
		var m = J.at(fx.get("choose"), pick.get("mode"))
		return (not (not (m != null))) and (not ((m.get("seek") != null) and (once_used(s, c.name) or (seek_ix(s, m.get("seek"), c.name) < 0.0))))
	return (not (fx.get("choose") != null)) or (pick_mode(s, c, fx) >= 0.0)


static func is_part(s: Dictionary, c: Dictionary) -> bool:
	var k = J.g(fx_of(s, c.name), "k")
	return (k == "turret") or (k == "equip")


static func cost_n(s: Dictionary, name: String) -> float:
	var n = Cards.ranked_cost(name, rank_in(s, name))
	return n if J.is_type(n, "number") else 3.0


## The best card in the deck for a Seek: the dearest you could play with full mana (never the card that is seeking).
static func seek_ix(s: Dictionary, q: Dictionary, self_: String) -> float:
	var best: float = -1.0
	var v: float = -1.0
	var arr7_ = s.deck
	for i in arr7_.size():
		var d = arr7_[i]
		var fx = fx_of(s, d.name)
		if (not (fx != null)) or (d.name == self_):
			continue
		if (q.k == "fort") and is_monument(s, d.name):
			continue  # "Take a Trap"
		var seed_: bool = (fx.k == "turret") and (not (not (fx.get("sow") != null)))
		if (not seed_) if (q.k == "seed") else (fx.k != q.k):
			continue
		if q.get("el") and (not Cards.has_el(d.name, q.get("el"))):
			continue
		var c: float = cost_of(s, d)
		var w: float = (c if (c <= s.manaMax) else 0.0) + (0.5 if (fx.k == "spell") and Cards.deals_damage(fx) else 0.0)
		if w > v:
			v = w
			best = i
	return best


## What a Recall takes from the discard pile: your last other Water spell; the dearest Fire spell; the dearest turret or Trap you lost. Never another Recall card.
static func recall_ix(s: Dictionary, what: String, self_: String) -> float:
	var ok: Callable = func(d):
		var fx = fx_of(s, d.name)
		return (d.name != self_) and (not ((J.g(fx, "k") == "spell") and fx.get("recall")))
	
	if what == "lastWater":
		for k in range(int((s.recent.size() - 1.0)), int(ceilf(0.0)) - 1, -1):
			var n: String = s.recent[k]
			if not Cards.has_el(n, "Water"):
				continue
			var i: float = J.find_ix(s.discard, func(d): return ((d.name == n) and ok.call(d)))
			if i >= 0.0:
				return i
		return -1.0
	var best: float = -1.0
	var v: float = -1.0
	var arr8_ = s.discard
	for i in arr8_.size():
		var d = arr8_[i]
		var fx = fx_of(s, d.name)
		if (not ok.call(d)) or (((J.g(fx, "k") != "spell") or (not Cards.has_el(d.name, "Fire"))) if (what == "fire") else (not d.get("lost"))):
			continue
		var c: float = cost_n(s, d.name)
		if c > v:
			v = c
			best = i
	return best


## Take a card to the hand (Seek, Recall, Pearl Diver); with a full hand it stays where it was.
static func take(s: Dictionary, from: Array, i: float):
	if (i < 0.0) or (s.hand.size() >= s.handMax):
		return null
	var t9_ = J.splice(from, i, 1.0, [])
	var c = J.at(t9_, 0)
	c.disc = 0.0
	s.hand.append(c)
	return c


## The effect of a Choose one card that does the most now (the bot's pick, and the default): hit when many are marked, else the
##  search for what you lack.
static func pick_mode(s: Dictionary, c: Dictionary, fx: Dictionary) -> float:
	var best: float = -1.0
	var v: float = 0.0
	var turrets_up: float = J.truthy(s.slots).size()
	var free: bool = free_pad(s) >= 0.0
	var arr10_ = fx.get("choose")
	for i in arr10_.size():
		var m = arr10_[i]
		var w: float = 0.0
		if m.get("dmg"):
			var n: float = live(s).filter(func(e): return ((stacks(s, e, "soak") if m.get("soakedOnly") else stacks(s, e, "burn")) > 0.0)).size()
			w = 6.0 if (n >= 5.0) else (n * 0.5)
		elif m.get("seek") != null:
			var at: float = -1.0 if once_used(s, c.name) else seek_ix(s, m.get("seek"), c.name)
			if at >= 0.0:
				w = (4.0 if free and (turrets_up < 4.0) else 2.0) if (m.get("seek").k == "turret") else ((3.0 if free else 1.5) if (m.get("seek").k == "fort") else 2.5)
		elif m.get("stoke"):
			w = 5.0 if (not s.stoke) and s.hand.any(func(h): return ((((not is_same(h, c)) and (J.g(fx_of(s, h.name), "k") == "spell")) and ((2.0 * cost_of(s, h)) <= (s.mana - cost_of(s, c)))) and Cards.deals_damage(fx_of(s, h.name)))) else 0.1
		elif m.get("hedge") != null:
			w = 5.0 if (not (s.ownHedge != null)) and (live(s).filter(func(e): return (e.y < 50.0)).size() >= 4.0) else 0.0
		if w > v:
			v = w
			best = i
	return best


## A spell's Chosen effect laid over the card.
static func chosen(s: Dictionary, c: Dictionary, fx: Dictionary) -> Dictionary:
	if not (fx.get("choose") != null):
		return fx
	var i: float = cur_pick.get("mode") if cur_pick.get("mode") != null else pick_mode(s, c, fx)
	return J.mix([fx, (J.at(fx.get("choose"), i) if J.at(fx.get("choose"), i) != null else {}), { "choose": null }])


## Where a spell that waits on the road goes when nobody aimed it: the stretch most of your turrets cover.
static func road_spot(s: Dictionary) -> Dictionary:
	var best: Dictionary = { "x": 0.5, "y": 50.0 }
	var v: float = -1.0
	var path = RealmMap.map_of(s.realm).paths[0.0]
	for l in range(int(70.0), int(ceilf(20.0)) - 1, -5):
		var p: Dictionary = RealmMap.point_at(path, l, 0.0, Num.N.laneWidth)
		var n: float = J.filteri(s.slots, func(t, i): return (t != null) and (RealmMap.gap(pad_at(s, i), p, Num.N.laneWidth) <= reach_t(s, t))).size()
		if n > v:
			v = n
			best = p
	return best


## Cast a card's spell as a side effect (a fused turret, Trap or equip, Clockwork Relay): its own Chain, no Affinity, draws and mana
##  rounded down. Without `util` only its damage, statuses and repairs.
static func mini_(s: Dictionary, name: String, mul: float, uid: float, util = null, aim = null, paid = null) -> void:
	if util == null: util = true
	var f0 = fx_of(s, name)
	if J.g(f0, "k") != "spell":
		return
	var c: Dictionary = { "uid": uid, "name": name, "disc": 0.0, "vanish": true, "x": paid }
	var pick: Dictionary = cur_pick
	cur_pick = {}
	var fx: Dictionary = chosen(s, c, f0)
	var half: Callable = func(n = null): return (J.orr(floorf((n * minf(1.0, mul))), null) if n else null)
	fx = J.mix([fx, { "fuse": null, "fallow": null, "rot": null, "spare": null, "once": null, "discardAfter": null, "draw": half.call(fx.get("draw")), "mana": half.call(fx.get("mana")), "drawIfHits": null, "spendAff": null }])
	if not util:
		fx = { "k": "spell", "front": fx.get("front"), "all": fx.get("all"), "nearest": fx.get("nearest"), "toughest": fx.get("toughest"), "nearWalls": fx.get("nearWalls"), "everyone": fx.get("everyone"), "twoToughest": fx.get("twoToughest"), "dmg": fx.get("dmg"), "on": fx.get("on"), "vsSoaked": fx.get("vsSoaked"), "perStack": fx.get("perStack"), "perAff": fx.get("perAff"), "rain": fx.get("rain"), "burningOnly": fx.get("burningOnly"), "soakedOnly": fx.get("soakedOnly"), "vsBurning": fx.get("vsBurning"), "repair": fx.get("repair"), "perCast": fx.get("perCast"), "perGrow": fx.get("perGrow") }
	var keep: Dictionary = { "chain": s.chain, "src": s.src, "card": s.srcCard, "aim": cur_aim, "uid": src_uid }
	s.chain = 0.0
	s.src = "spell:" + name
	s.srcCard = name
	cur_aim = aim if aim != null else null
	src_uid = 0.0
	cast_spell(s, c, fx, (paid if paid != null else cost_n(s, name)), (card_pow(s, name) * mul))
	s.chain = keep.chain
	s.src = keep.src
	s.srcCard = keep.card
	cur_aim = keep.aim
	src_uid = keep.uid
	cur_pick = pick


## Fused turrets and Traps cast their spell once a wave, when there is a crowd or a boss to hit (or the last of the wave).
static func fused_casts(s: Dictionary) -> void:
	var l_: Array = live(s)
	if (not l_.size()) or (not (((l_.size() >= 4.0) or (not s.queue.size())) or l_.any(func(e): return J.t(e.get("boss"))))):
		return
	var go: Callable = func(on):
		var cast = J.g(fx_of(s, on.card.name), "cast")
		if (not (cast != null)) or (on.get("castW") == s.wave):
			return
		on.castW = s.wave
		mini_(s, cast.name, ((cast["pow"] * extra(s, on.card)) * lvl_mult(s, on.lvl)), on.uid)
	
	for t in s.slots:
		if (t != null) and (t.get("sowAt") == null):
			go.call(t)
	for it11_ in forts(s):
		var f = J.at(it11_, 0)
		if trap_on(f):
			go.call(f)


## The power a card was played with beyond its own (Stoke, Blaze, Ripen, Smelt): its built-in parts get it too.
static func extra(s: Dictionary, c: Dictionary) -> float:
	return (c.get("pow") if c.get("pow") != null else 1.0) / float(card_pow(s, c.name))


## A fused card's other half as a card of its own on the board (it leaves with the fused card).
static func half2(s: Dictionary, c: Dictionary, name: String, mul = null) -> Dictionary:
	if mul == null: mul = 1.0
	return { "uid": J.post(s, "uid", 1.0), "name": name, "disc": 0.0, "vanish": true, "built": true, "pow": ((card_pow(s, name) * extra(s, c)) * mul) }


## Reflex: a card in hand answers its trigger, free. Each card does so once a wave (in the web game: one card a wave).
static func reflex(s: Dictionary, on: String, pad = null) -> bool:
	if pad == null: pad = -1.0
	if one_pace and s.reflexW == s.wave:
		return false
	var i: float = J.find_ix(s.hand, func(h):
		var f = fx_of(s, h.name)
		return (J.g(f, "k") == "spell") and (f.get("reflex") == on) and (one_pace or s.onceW.get("reflex:" + h.name) != s.wave)
	)
	if i < 0.0:
		return false
	var c = J.splice(s.hand, i, 1.0, [])[0.0]
	var fx: Dictionary = fx_of(s, c.name)
	s.reflexW = s.wave
	if not one_pace: s.onceW["reflex:" + c.name] = s.wave
	s.plays += 1.0
	Ledger.note(s.led, "reflex")
	noteplay(s, c.name, "spell", 0.0)
	var was: Dictionary = { "src": s.src, "card": s.srcCard, "uid": src_uid }
	src_uid = 0.0
	cur_pad = pad
	s.fx.append({ "e": "say", "title": c.name, "text": "Cast for free" })
	c["pow"] = card_pow(s, c.name)
	c.disc = 0.0
	resolve_spell(s, c, fx, 0.0, c.get("pow"), null)
	affinity_for(s, c.name)
	cur_pad = -1.0
	s.src = was.src
	s.srcCard = was.card
	src_uid = was.uid
	return true


# ---------------- fusion ----------------
# type PartAt = { at: Part; name: string; card: CardInst; /** share of it still worth something (a hurt turret, an old Trap) */ left: number; grow: number; lvl: number };

## Every card that can be fused now: hand and board, but never an X-cost card, a Fuse spell, a fused card or a Leviathan copy.
static func part_list(s: Dictionary, self_: Dictionary) -> Array:
	var ok: Callable = func(c):
		var f = fx_of(s, c.name)
		return (((((not (not (f != null))) and (not is_same(c, self_))) and (not c.get("vanish"))) and (not Fusion.is_fused(c.name))) and (not J.eq(J.g(Cards.CARD.get(c.name), "cost"), "X"))) and (not ((f.k == "spell") and ((f.get("fuse") != null) or (f.get("revive") != null))))
	
	var out: Array = []
	var arr12_ = s.hand
	for i in arr12_.size():
		var c = arr12_[i]
		if ok.call(c):
			out.append({ "at": { "hand": i }, "name": c.name, "card": c, "left": 1.0, "grow": (c.get("grow0") if c.get("grow0") != null else 0.0), "lvl": (c.get("lv0") if c.get("lv0") != null else 1.0) })
	var arr13_ = s.slots
	for i in arr13_.size():
		var t = arr13_[i]
		if (t != null) and ok.call(t.card):
			out.append({ "at": { "pad": i }, "name": t.card.name, "card": t.card, "left": (t.hp / float(t["max"])), "grow": (t.get("grow") if t.get("grow") != null else 0.0), "lvl": t.lvl })
	var arr14_ = s.back
	for i in arr14_.size():
		var f = arr14_[i]
		if ((f != null) and (not f.get("under"))) and ok.call(f.card):
			out.append({ "at": { "pad": i }, "name": f.card.name, "card": f.card, "left": (minf(1.0, (f.left / float(fort_dur(s, f.card.name)))) if trap_on(f) else 1.0), "grow": (f.get("grow") if f.get("grow") != null else 0.0), "lvl": f.lvl })
	return out


static func pair_ok(el: String, a: String, b: String) -> bool:
	return (Cards.element_of(a) != Cards.element_of(b)) if (el == "mixed") else (Cards.has_el(a, el) and Cards.has_el(b, el))


static func valid_parts(s: Dictionary, c: Dictionary, fx: Dictionary, p3_):
	var p = J.at(p3_, 0)
	var q = J.at(p3_, 1)
	var l_: Array = part_list(s, c)
	var find: Callable = func(x): return J.find(l_, func(y): return ((y.at.get("hand") == x.get("hand")) if (x.get("hand") != null) else (y.at.get("pad") == x.get("pad"))))
	var a = find.call(p)
	var b = find.call(q)
	return [a, b] if (((a != null) and (b != null)) and (not is_same(a, b))) and pair_ok(fx.get("fuse").el, a.name, b.name) else null


## The two cards worth fusing most: the mana saved (you pay for the dearer half only), less what a healthy card on the board would have
##  gone on giving, plus a little for pairs that keep working (a spell or equip built into a turret or Trap).
static func auto_parts(s: Dictionary, c: Dictionary, fx: Dictionary):
	var l_: Array = part_list(s, c)
	var best = null
	var v: float = -INF
	for i in l_.size():
		for j in range(int(i + 1.0), l_.size()):
			var a = l_[i]
			var b = l_[j]
			if not pair_ok(fx.get("fuse").el, a.name, b.name):
				continue
			var w: float = fuse_worth(s, a, b)
			if w > v:
				v = w
				best = [a, b]
	return best


## The cards a Fuse spell can take now: with none tapped, every card that has a partner; with one tapped, the partners it has.
static func fuse_options(s: Dictionary, c: Dictionary, first = null) -> Array:
	var fx: Dictionary = fx_of(s, c.name)
	var l_: Array = part_list(s, c)
	var ok: Callable = func(a, b): return ((not is_same(a, b)) and pair_ok(fx.get("fuse").el, a.name, b.name))
	var one = J.find(l_, func(x): return ((x.at.get("hand") == first.get("hand")) and (x.at.get("pad") == first.get("pad")))) if first != null else null
	return l_.filter(func(a): return (((not (not (one != null))) and ok.call(a, one)) if first != null else l_.any(func(b): return ok.call(a, b)))).map(func(a): return a.at)


## Play a card on a copy of the siege, to show what a pick would do: the cards it brings to the hand (with what they'd cost), how
##  many enemies it hits and for how much each. Null when it can't be played that way.
static func try_pick(s: Dictionary, uid: float, pick: Dictionary):
	var t = load_siege(save_siege(s))
	if not (t != null):
		return null
	var had: Dictionary = J.set_of(t.hand.map(func(h): return h.uid))
	if not play(t, J.find_ix(t.hand, func(h): return (h.uid == uid)), -1.0, null, pick):
		return null
	var hit: Array = t.fx.filter(func(e): return (e.e == "hit"))
	var sum: Dictionary = {}
	for e in hit:
		if e.get("id") != null:
			J.put(sum, float(e.get("id")), ((J.nn(sum.get(float(e.get("id"))), 0.0)) + e.dmg))
	return { "got": t.hand.filter(func(h): return (not had.has(float(h.uid)))).map(func(h): return { "name": h.name, "cost": cost_of(t, h) }), "hits": sum.size(), "dmg": J.maxa(J.cat([[0.0], sum.values()])) }


static func fuse_worth(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	var k: Array = [a, b].map(func(p): return fx_of(s, p.name))
	var ks: Array = k.map(func(f): return f.k)
	var has: Callable = func(x: String): return ks.has(x)
	var spell = J.find(k, func(f): return (f.k == "spell"))
	var hits: bool = (not (not (spell != null))) and (Cards.deals_damage(spell) or (not (not (spell.get("on") != null))))
	var w: float = minf(cost_n(s, a.name), cost_n(s, b.name))
	for p in [a, b]:
		if p.at.get("pad") != null:
			w -= (cost_n(s, p.name) * p.left) * p.lvl
	if (has.call("turret") or has.call("fort")) and (spell != null):
		w += 2.0 if hits else -1.0
	elif has.call("equip") and (spell != null):
		w += 0.5 if hits else -3.0
	elif has.call("turret") and has.call("equip"):
		w += 1.0
	elif J.at(ks, 0.0) == J.at(ks, 1.0):
		w += 0.5
	return w


## A card on its way to the discard pile, with nothing left of how it was last played.
static func fresh(c: Dictionary) -> Dictionary:
	return J.mix([{ "uid": c.uid, "name": c.name, "disc": 0.0 }, ({ "pdisc": c.get("pdisc") } if c.get("pdisc") else {}), ({ "grown": true } if c.get("grown") else {}), ({ "fpow": c.get("fpow") } if c.get("fpow") else {}), ({ "deep": c.get("deep") } if c.get("deep") else {}), ({ "imb": c.get("imb") } if c.get("imb") else {})])


## Two cards become one (in hand). One of three things is spent for the siege, by the Fuse spell: the fused card, its
##  two parts, or the spell itself. The rest goes to the discard pile, with a board part's equips and merged copies.
static func fuse(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var pair = valid_parts(s, c, fx, cur_pick.get("parts")) if cur_pick.get("parts") != null else auto_parts(s, c, fx)
	var f_ = fx.get("fuse")
	if not (pair != null):
		return
	var a = J.at(pair, 0)
	var b = J.at(pair, 1)
	var name: String = learn_fusion(s, Fusion.fusion_name(a.name, b.name, c.name))
	var to_discard: Callable = func(cs): s.discard.append_array(home(cs).filter(func(x): return ((f_.spends != "parts") or ((x.uid != a.card.uid) and (x.uid != b.card.uid)))).map(fresh))
	for p in pair:
		if p.at.get("pad") != null:
			var i: float = p.at.get("pad")
			var t = J.at(s.slots, i)
			var f = J.at(s.back, i)
			if t != null:
				to_discard.call(J.cat([[t.card], t.copies, t.equips]))
				s.slots[i] = null
				for e in s.enemies:
					if e.get("tgt") == i:
						e.tgt = null
			elif f != null:
				un_fort(s, f)
				to_discard.call(J.cat([[f.card], f.copies, (f.get("gear") if f.get("gear") != null else [])]))
				s.back[i] = null
				forts_changed(s)
	var used: Array = s.hand.filter(func(h): return ((is_same(h, a.card)) or (is_same(h, b.card))))
	s.hand = s.hand.filter(func(h): return (not J.has(used, h)))
	var out: Dictionary = inst(s, name)
	if f_.spends == "card":
		out.vanish = true
	out.lv0 = maxf(a.lvl, b.lvl)
	if f_.get("disc"):
		out.pdisc = f_.get("disc")
	if f_.get("pow"):
		out.fpow = f_.get("pow")
	if f_.get("deep"): out.deep = f_.deep.duplicate()
	# Graftwork
	if f_.get("grown") != null:
		out.grows0 = true
		out.grow0 = (a.grow + b.grow) + f_.get("grown")
		out.ripen = true
		out.rip = (a.card.get("rip") if a.card.get("rip") != null else 0.0) + (b.card.get("rip") if b.card.get("rip") != null else 0.0)
	to_discard.call(used)
	s.hand.append(out)
	Ledger.note(s.led, "fuse")
	s.fx.append({ "e": "say", "title": c.name, "text": (a.name + " and " + b.name + " are fused into this card.") })
	for k in int(ceilf((f_.get("draw") if f_.get("draw") != null else 0.0))):
		draw_one(s)


## A card with growth or levels of its own is built with them (Compost, fusion); a fused turret's equip is built in.
static func fit_tower(s: Dictionary, t: Dictionary, c: Dictionary) -> void:
	var fx = fx_of(s, t.card.name)
	if J.t(J.g(fx, "sow")):
		return  # a Seed keeps them for the turret it becomes
	if J.g(fx, "built"):
		t.equips.append(half2(s, t.card, fx.get("built"), 2.0))
	if c.get("lv0"):
		t.lvl = maxf(t.lvl, c.get("lv0"))
	if c.get("grows0"):
		t.grows = true
	if c.get("grow0"):
		t.grow = (t.get("grow") if t.get("grow") != null else 0.0) + c.get("grow0")
	c.erase("lv0")
	if not Fusion.is_fused(c.name):
		c.erase("grows0")
	c.erase("grow0")
	c.erase("lost")


## A fused turret's Trap: works under it from now on, for as long as it stands.
static func fit_trap(s: Dictionary, i: float) -> void:
	var t = s.slots[i]
	var under_2 = J.g(fx_of(s, t.card.name), "under")
	if (not under_2) or (J.at(s.back, i) != null):
		return
	var f: Dictionary = new_fort(s, half2(s, t.card, under_2))
	f.under = true
	s.back[i] = f
	activate(s, f, i, "armed")


## Playing a card of another element switches the primary element: its Affinity starts again from 0 (Twin Crowns keeps both).
static func set_element(s: Dictionary, el: String) -> void:
	if s.affEl == el:
		return
	if not s.affEl:
		s.affEl = el
		return
	if s.sk.get("Twin Crowns"):
		var keep: float = s.aff
		s.aff = s.affOther
		s.affOther = keep
		var spent: float = s.get("spent", 0.0)
		s.spent = s.get("spentOther", 0.0)
		s.spentOther = spent
	elif one_pace:
		s.aff = 0.0
	else:
		s.aff = floorf(s.aff * Frost.kept(s))
		s.spent = 0.0
	s.affEl = el


## Back-row cards that change the board's numbers (Ember Vault: max mana).
static func forts_changed(s: Dictionary) -> void:
	var add: float = 0.0
	for it15_ in forts(s):
		var f = J.at(it15_, 0)
		var fx = fx_of(s, f.card.name) if f != null else null
		if (((f != null) and trap_on(f)) and (J.g(fx, "k") == "fort")) and fx.get("vault"):
			add += fx.get("vault") * f.lvl
	s.manaMax = (s.manaBase + add) * Omens.purse(s)


## A merged level's strength: Lv 1 = 1, each level +merge (50%).
static func lvl_mult(s: Dictionary, lvl: float) -> float:
	return 1.0 + ((s.rules.get("merge") if s.rules.get("merge") != null else 0.0) * (lvl - 1.0))


## A fortification's strength: its level, times the Stoke/Blaze it was played with.
static func f_mult(s: Dictionary, f: Dictionary) -> float:
	var flat = J.g(fx_of(s, f.card.name), "perGrowth")  # The Old Barrow: each wave of growth counts the same
	return (lvl_mult(s, f.lvl) * (f.card.get("pow") if f.card.get("pow") != null else 1.0)) * (1.0 + flat * J.nn(f.get("grow"), 0.0) if flat else gm(f.get("grow")))


## Direct fort effects (damage, burns, shields, wall health) are ×N.fortPow: forts crumble after a few waves, so they hit harder per wave.
static func f_pow(s: Dictionary, f: Dictionary) -> float:
	return f_mult(s, f) * Num.N.fortPow


## What a fort does at its level and power, the one owner of these numbers (the sim applies them, badges show them):
##  the statuses it puts on an enemy in reach (zone and rubble per tick, traps per trigger), zone or rubble damage per
##  second, trap damage per trigger and a Banner's damage share per kind of turret.
static func fort_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h: Dictionary = bare_hits(s, f)
	var g: Dictionary = gear_of(s, f)
	if is_same(g, NO_GEAR):
		return h
	var on: Dictionary = J.mix([h.on])
	if ((not h.dps) and (not h.dmg)) and on.get("burn"):
		on.burn = J.rnd((on.get("burn") * g.dmg))  # a Trap that only Burns: +damage is +Burn
	if not fx_of(s, f.card.name).get("spikes"):
		for k in J.keys(g.on):
			on[k] = ((on.get(k) if on.get(k) != null else 0.0) + g.on.get(k))  # spikes put them on with their own
	return J.mix([h, { "on": on, "dps": (h.dps * g.dmg), "dmg": (h.dmg * g.dmg) }])


## A Trap or Monument without its equips, in the form it took.
static func bare_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := card_hits(s, f)
	var fx = fx_of(s, f.card.name)
	h.dps *= J.nn(J.g(fx, "evoDps"), 1.0)
	for more in [J.g(fx, "rubbleOn"), J.g(fx, "evoOn")]:
		if not more: continue
		h.on = h.on.duplicate()
		for k in more: h.on[k] = J.nn(h.on.get(k), 0.0) + more[k]
	return h


static func card_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var fx = fx_of(s, f.card.name)
	var pow_: float = f.card.get("pow") if f.card.get("pow") != null else 1.0
	var fp: float = f_pow(s, f)
	if not is_same(J.g(fx, "k"), "fort"):
		return { "on": {}, "dps": 0.0, "dmg": 0.0, "banner": 0.0 }
	if J.t(fx.get("moat")):
		return { "on": { "drag": J.rnd(((Num.N.moatDrag + f.lvl) * pow_)), "soak": J.rnd(((Num.N.moatSoak + f.lvl) * pow_)) }, "dps": (Num.N.moatDps * fp), "dmg": 0.0, "banner": 0.0 }
	if fx.get("zone"): return { "on": pow_on(fx.zone.on, pow_), "dps": J.nn(fx.zone.get("dps"), 0.0) * fp, "dmg": J.nn(fx.get("powder"), J.nn(fx.get("shaft"), 0.0)) * fp, "banner": 0.0 }
	if J.t(fx.get("bank")):
		# Bramble Bank
		return { "on": { "drag": J.rnd(2.0 * pow_), "thorns": maxf(1.0, J.rnd((gm(f.get("grow")) * pow_))), "seeded": 1.0 }, "dps": (28.0 * fp), "dmg": 0.0, "banner": 0.0 }
	if WALLS.has(f.card.name):
		return { "on": (J.mix([{ "drag": J.rnd(2.0 * pow_) }, pow_on(fx.get("wallOn"), (gm(f.get("grow")) * pow_)), ({ "seeded": 1.0 } if J.t(fx.get("seedCross")) else {})]) if J.t(fx.get("wallOn")) else { "drag": J.rnd((((Num.N.rubbleDrag + f.lvl) - 1.0) * pow_)) }), "dps": ((Num.N.wallThorns * J.nn(fx.get("thornX"), 1.0) * fp) * (1.2 if J.t(fx.get("wallOn")) else 1.0)), "dmg": 0.0, "banner": 0.0 }
	if J.t(fx.get("trench")):
		return { "on": J.mix([{ "burn": J.rnd(fp) + J.nn(fx.get("moreBurn"), 0.0) }, fx.get("plusOn")]), "dps": 0.0, "dmg": 0.0, "banner": 0.0 }
	if J.t(fx.get("floodgate")):
		return { "on": { "undertow": 1.0 }, "dps": 0.0, "dmg": (Num.N.floodDmg * fp), "banner": 0.0 }
	if J.t(fx.get("cinderTrap")):
		return { "on": J.mix([pow_on({ "burn": fx.trapBurn } if fx.get("trapBurn") else { "burn": 2.0, "scorch": 1.0 }, fp), fx.get("plusOn")]), "dps": 0.0, "dmg": 0.0, "banner": 0.0 }
	if J.t(fx.get("spikes")):
		return { "on": {}, "dps": 0.0, "dmg": (fx.get("spikes") * fp), "banner": 0.0 }
	if fx.get("caldera"): return { "on": {}, "dps": 0.0, "dmg": fx.caldera * fp, "banner": 0.0 }
	if fx.get("barrow"): return { "on": {}, "dps": fx.barrow * fp, "dmg": 0.0, "banner": 0.0 }
	return { "on": {}, "dps": 0.0, "dmg": 0.0, "banner": ((fx.get("banner") if fx.get("banner") != null else 0.0) * f_mult(s, f)) }


# ---------------- pads: towers and forts with health ----------------
## Health scale: the fortress's level growth, Heritage, Masonry and bloodlines (s.fortMult).
static func hp_scale(s: Dictionary) -> float:
	return J.pw(Num.N.fortPerLevel, s.level) * s.fortMult


## A tower's health: (cost + 1) × towerHp0 (an All-in tower counts as cost 3), ×1.5 per merged level, +25% per equip, with
##  this heir's scaling and heirlooms; without a siege, the gallery's level 0.
static func tower_hp(s, name: String, lvl = null, equips = null) -> float:
	if lvl == null: lvl = 1.0
	if equips == null: equips = 0.0
	var cost = J.g(Cards.CARD.get(name), "cost")
	var hp_mult: float = J.nn(J.g(Cards.ranked_fx(name, rank_in(s, name)), "hpMult"), 1.0)
	var base: float = (Num.N.towerHp0 * hp_mult) * ((J.nn((3.0 if (J.eq(cost, "X")) else cost), 2.0)) + 1.0)
	return J.rnd((((((base * hp_scale(s)) * lvl_mult(s, lvl)) * (1.0 + (Num.N.equipHp * equips))) * s.eff.towerHp * (Omens.FRAIL if Omens.on(s, "twins") else 1.0)) if s != null else base))


## Forts can't be attacked: they keep a nominal health of 1 so pads stay one shape.
static func fort_hp(_s: Dictionary, _f: Dictionary) -> float:
	return 1.0


static func wall_add(s: Dictionary, f: Dictionary) -> float:
	var fx = fx_of(s, f.card.name)
	return J.rnd((((Num.fort_max(s.level) * s.fortMult) * fx.get("wall")) * f_pow(s, f))) if (J.g(fx, "k") == "fort") and fx.get("wall") else 0.0


## Stone Wall adds fortress health while it stands.
static func wall_up(s: Dictionary, f: Dictionary) -> void:
	var add: float = wall_add(s, f)
	s.fort["max"] += add
	s.fort.hp += add


static func un_fort(s: Dictionary, f: Dictionary) -> void:
	if f.get("also") != null:
		un_fort(s, f.get("also"))
	if not trap_on(f):
		return
	var add: float = wall_add(s, f)
	if add:
		s.fort["max"] -= add
		s.fort.hp = minf(s.fort.hp, s.fort["max"])


static func rehp(s: Dictionary, t: Dictionary) -> void:
	var add: float = J.reduce(t.equips, 0.0, func(a: float, q): return (a + (J.nn(J.g(fx_of(s, q.name), "hpAdd"), 0.0))))  # Bark Plating
	t["max"] = J.rnd(((tower_hp(s, t.card.name, t.lvl, t.equips.size()) * gm(t.get("grow"))) * (1.0 + add) * (1.0 + 0.15 * t.get("butt", 0.0))))
	t.hp = minf(t.hp, t["max"])


## Towers' health changed (Barnacle Plate): every tower's health grows by the same share.
static func retower(s: Dictionary, by: float) -> void:
	for t in s.slots:
		if t != null:
			rehp(s, t)
			t.hp = minf(t["max"], (t.hp * by))


static func mk_tower(s: Dictionary, c: Dictionary, paid: float) -> Dictionary:
	var t: Dictionary = { "uid": c.uid, "card": c, "equips": [], "cd": 0.3, "shots": 0.0, "builtAt": s.t, "builtW": s.wave, "lvl": 1.0, "copies": [], "paid": paid, "hp": 0.0, "max": 0.0 }
	Omens.stamp(s, t)
	t.lvl += Imbue.levels(c)
	fit_tower(s, t, c)
	rehp(s, t)
	t.hp = t["max"]
	return t


## A Trap's waves once face-up: the one owner of Trap duration (card, rank, heirlooms and perks; a merge rebuilds it longer).
##  With no siege (the card gallery) it is the card's own duration at rank 1.
static func fort_dur(s, name: String, merged = null) -> float:
	if merged == null: merged = false
	var fx = Cards.ranked_fx(name, rank_in(s, name))
	if J.g(fx, "k") != "fort":
		return 0.0
	return maxf(1.0, J.rnd((((fx.get("last") if fx.get("last") != null else Num.N.trapLast) * (J.nn(J.g(J.g(s, "eff"), "fortDur"), 1.0))) * ((1.0 + s.eff.fortMergeDur) if merged else 1.0))))


## Waves a Trap waits face-down before it arms: its card's delay, 1 sooner at rank 3, never under 1.
static func arm_of(s, name: String) -> float:
	var fx = Cards.ranked_fx(name, rank_in(s, name))
	if (J.g(fx, "k") != "fort") or fx.get("monument"):
		return 0.0
	return maxf(1.0, ((fx.get("arm") if fx.get("arm") != null else 1.0) - (1.0 if ((rank_in(s, name)) >= 3.0) else 0.0)))


## The wave a Trap set now counts as its own (it never works in it): the wave on the field, or the next one between waves.
static func own_wave(s: Dictionary) -> float:
	return (s.wave + 1.0) if field_clear(s) else s.wave


## A fort as built (no board effects yet: mkFort adds a wall's fortress health).
## A fort as built (no board effects yet: mkFort adds a wall's fortress health). A Trap lies face-down (on false) until wave armAt.
static func new_fort(s: Dictionary, c: Dictionary, active = null) -> Dictionary:
	if active == null: active = false
	var f: Dictionary = J.mix([{ "uid": c.uid, "card": c, "t": 0.0, "lvl": 1.0, "copies": [], "hp": 0.0, "max": 0.0, "armed": true, "left": fort_dur(s, c.name), "on": active, "armAt": (own_wave(s) + arm_of(s, c.name)) }, ({ "grow": c.get("grow0") } if c.get("grow0") else {}), ({ "grows": true } if c.get("grows0") else {})])
	if c.get("lv0"):
		f.lvl = c.get("lv0")
	if c.get("imb"): f.left = Imbue.FOREVER
	var also = J.g(fx_of(s, c.name), "also")
	if also:
		f.also = new_fort(s, half2(s, c, also), active)
	f.hp = fort_hp(s, f)
	f["max"] = f.hp
	return f


## Waves until a face-down Trap arms (0 once it works).
static func arms_in(s: Dictionary, f: Dictionary) -> float:
	return 0.0 if trap_on(f) else maxf(1.0, ((f.get("armAt") if f.get("armAt") != null else (s.wave + 1.0)) - Imbue.sooner(s, f) - s.wave))


## Waves still to pass before a face-down Trap activates, as the player counts them: the card's own number when it is set, one
##  less as each wave ends, 0 when the next wave called activates it.
static func waves_to_go(s: Dictionary, f: Dictionary) -> float:
	return 0.0 if trap_on(f) else maxf(0.0, ((f.get("armAt") if f.get("armAt") != null else (s.wave + 1.0)) - Imbue.sooner(s, f) - own_wave(s)))


static func mk_fort(s: Dictionary, c: Dictionary, active = null) -> Dictionary:
	if active == null: active = false
	var f: Dictionary = new_fort(s, c, active)
	if trap_on(f):
		wall_up(s, f)
		if f.get("also") != null:
			wall_up(s, f.get("also"))
	c.erase("lv0")
	c.erase("grow0")
	if not Fusion.is_fused(c.name):
		c.erase("grows0")
	c.erase("lost")
	return f


## A Trap is working (face-up; old saves always are).
static func trap_on(f) -> bool:
	return (not (not (f != null))) and (f.get("on") != false)


## A Trap's bonus sign: it is stronger against enemies with that wave sign (the preview lights it up).
static func sign_of(s, name: String):
	return J.g(Cards.ranked_fx(name, rank_in(s, name)), "sign")


## A face-down Trap turns up: its timer, effects and wall health start now.
static func activate(s: Dictionary, f: Dictionary, i: float, why: String) -> void:
	if trap_on(f):
		return
	f.on = true
	f.t = 0.0
	f.armed = true
	s.trapsArmed = true
	wall_up(s, f)
	forts_changed(s)
	Ledger.note(s.led, "trap:on")
	s.fx.append({ "e": "trap", "pad": i, "name": f.card.name, "why": why })
	var fx = fx_of(s, f.card.name)
	if J.g(fx, "floodgate"):
		s.nextTurretDisc += (fx.get("floodDisc") if fx.get("floodDisc") != null else 1.0)  # Floodgate: Discount 1 on your next turret, when it activates
	var sv = J.g(fx, "seedVault")
	if sv:
		vault_sow(s, sv, f.lvl)  # Seed Vault: a Seed of the last turret lost
	if f.get("also") != null:
		activate(s, f.get("also"), i, why)


## Turn the Trap on pad i face-up now (tests, dev tools).
static func activate_pad(s: Dictionary, i: float) -> void:
	var f = J.at(s.back, i)
	if f != null:
		activate(s, f, i, "turned up by hand")


## Does an enemy carry this sign?
static func has_sign(e: Dictionary, sign_: String) -> bool:
	return e.swift if (sign_ == "swift") else (e.armoured if (sign_ == "armour") else (J.t(e.get("ranged")) if (sign_ == "ranged") else ((e.get("elite") or e.get("boss")) if (sign_ == "elite") else false)))


## Mantlet (Trap): towers within its reach take less damage while it works.
static func guard_at(s: Dictionary, i, ranged = null) -> float:
	if ranged == null: ranged = false
	if i == null:
		return 1.0
	var g: float = 1.0
	for it16_ in forts(s):
		var f = J.at(it16_, 0)
		var j = J.at(it16_, 1)
		if not trap_on(f):
			continue
		var m = J.g(fx_of(s, f.card.name), "mantlet")
		if m and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= Num.N.monReach):
			g = minf(g, (1.0 - ((m * (Num.N.mantletRanged if ranged else 1.0)) * minf(1.6, f_mult(s, f)))))
	if not one_pace: g *= Heroes.shelter(s, int(i)) * Landless.mortar(s, int(i))
	return maxf(0.2, g)


## A Monument placed (or leveled up) between waves gets every wave its card says (2026-12-22: "Lasts 7 waves" gave 6).
static func start_fresh(s: Dictionary, f: Dictionary) -> void:
	if is_monument(s, f.card.name) and field_clear(s):
		f.fresh = true


## Each wave call: face-up Traps spend a wave (at 0 they crumble into the discard pile), then face-down Traps whose wave has
##  come flip face-up and work from this wave on.
static func traps_age(s: Dictionary) -> void:
	var arr17_ = s.back
	for i in arr17_.size():
		var f = arr17_[i]
		if J.g(f, "fresh"):
			f.erase("fresh")
			continue
		if f != null and trap_on(f) and not f.get("under") and not s.eff.fortsForever and _feasts(s, f): continue
		if ((((f != null) and trap_on(f)) and (not f.get("under"))) and (not s.eff.fortsForever)) and (not Landless.founded(s, i)) and ((J.pre(f, "left", -1.0)) <= 0.0):
			f.card.lost = true
			s.fx.append({ "e": "say", "title": ("Monument" if is_monument(s, f.card.name) else "Trap"), "text": (f.card.name + " ran out and is now in your discard pile.") })
			gear_back(s, f, i)
			clear_fort(s, i)
			if not is_monument(s, f.card.name): Heroes.leftovers(s, i)
	var arr18_ = s.back
	for i in arr18_.size():
		var f = arr18_[i]
		if ((f != null) and (not trap_on(f))) and (s.wave >= (f.get("armAt") if f.get("armAt") != null else 0.0) - Imbue.sooner(s, f)):
			activate(s, f, i, "armed")


# ---------------- earth (Thornmarch, 2026-12-21): Grows, Ripen, Seeds, thorn patches, Burrowing ----------------
## Growth's strength: +N.growPer for each wave grown.
## Growth's multiplier: +N.growPer a wave at first, tapering (no cap) so a turret that stands for 80 waves doesn't outrun every
##  enemy: 1 + growPer × T × ln(1 + g / T) with T = N.growTaper (0 = no taper).
static func gm(g = null) -> float:
	if g == null: g = 0.0
	return 1.0 + (((Num.N.growPer * Num.N.growTaper) * log((1.0 + (g / float(Num.N.growTaper))))) if Num.N.growTaper else (Num.N.growPer * g))


## Does a card Ripen in hand: its own text, or Ripen given by Patience, Fallow Field or the Almanac (a card that boosts a keyword gives it).
static func ripens(s: Dictionary, c: Dictionary) -> bool:
	return (not (not c.get("ripen"))) or (not (not J.g(fx_of(s, c.name), "ripen")))


## Does a turret Grow each wave: its card, a card that gave it Grows, or an equip that gives it (a card that boosts
##  a keyword gives that keyword to a card that lacks it). A Seed doesn't; Elder Hedge grows by hits instead.
static func grows_t(s: Dictionary, t: Dictionary) -> bool:
	var fx = fx_of(s, t.card.name)
	if (t.get("sowAt") != null) or J.g(fx, "hitGrow"):
		return false
	return ((J.g(fx, "grows") or t.get("grows")) or last_sum(s, "growMore")) or t.equips.any(func(q): return J.t(J.g(fx_of(s, q.name), "giveGrow")))


static func grows_f(s: Dictionary, f: Dictionary) -> bool:
	return (f.get("grows") or gear_fx(s, f).any(func(q): return J.t(q.get("giveGrow")))) or J.g(fx_of(s, f.card.name), "grows")


## A turret grows n: it hits harder, and the health it gains is added to what it has.
static func grow_tower(s: Dictionary, t: Dictionary, n: float) -> void:
	if n <= 0.0:
		return
	var was: float = t["max"]
	t.grow = (t.get("grow") if t.get("grow") != null else 0.0) + n
	rehp(s, t)
	t.hp = minf(t["max"], ((t.hp + t["max"]) - was))


## Root Anchor: boss skills can't move this turret or strip its growth.
static func anchored(s: Dictionary, t: Dictionary) -> bool:
	return t.equips.any(func(q): return J.t(J.g(fx_of(s, q.name), "anchor")))


## Cards going back to the deck, hand or discard pile: a sprouted turret turns back into its Seed; Seed Vault's own Seeds leave.
static func home(cs: Array) -> Array:
	return cs.filter(func(c): return (not c.get("vanish"))).map(func(c): return (J.mix([c, { "name": c.get("sprout"), "sprout": null }]) if c.get("sprout") else c))


## A Seed just built: it sprouts after its card's waves (Sow 0: at once).
static func plant(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if not (t != null):
		return
	var sow = J.g(fx_of(s, t.card.name), "sow")
	if not (sow != null):
		fit_trap(s, i)
		return
	t.sowAt = s.wave + sow.n
	if sow.n <= 0.0:
		sprout(s, i)


## A Seed sprouts into its turret (a token that turns back into the Seed card when it leaves the board).
static func sprout(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if not (t != null):
		return
	var sow = J.g(fx_of(s, t.card.name), "sow")
	t.erase("sowAt")
	t.builtW = s.wave
	t.builtAt = s.t
	var seed_card = null
	if sow != null:
		var seed_: Dictionary = t.card
		seed_card = seed_
		t.card = { "uid": seed_.uid, "name": sow.into, "disc": 0.0, "pow": ((seed_.get("pow") if seed_.get("pow") != null else 1.0) * (sow.get("pow") if sow.get("pow") != null else 1.0)), "sprout": seed_.name, "vanish": seed_.get("vanish") }
		if sow.get("lvl"):
			t.lvl = maxf(t.lvl, sow.get("lvl"))
		s.fx.append({ "e": "say", "title": "Grown", "text": (seed_.name + " grew into a " + sow.into + ".") })
	if seed_card != null:
		fit_tower(s, t, seed_card)  # what the Seed was planted with (Compost, Graftwork)
	rehp(s, t)
	t.hp = t["max"]
	if J.g(sow, "grown"):
		grow_tower(s, t, sow.get("grown"))
	fit_trap(s, i)


## Seed Vault: plant a Seed of the last turret lost on a free pad (it sprouts in n waves; it leaves the siege when it falls).
static func vault_sow(s: Dictionary, n: float, lvl: float) -> void:
	var name = s.get("lastLost")
	var pad: float = free_pad(s)
	if (not name) or (pad < 0.0):
		return
	var c: Dictionary = inst(s, name)
	c.vanish = true
	var t: Dictionary = mk_tower(s, c, 0.0)
	t.erase("toy")  # the Vault built this one, not you
	t.sowAt = s.wave + n
	if not one_pace and lvl > t.lvl:
		t.lvl = lvl
		rehp(s, t)
		t.hp = t["max"]
	s.slots[pad] = t
	s.fx.append({ "e": "say", "title": "Seed Vault", "text": ("Seed Vault planted a Seed of " + name + ".") })


## A thorn patch where a Seeded enemy fell or a Rootwork shell landed (the oldest goes when there are N.patchMax).
static func add_patch(s: Dictionary, p: Dictionary, waves: float) -> void:
	if s.patches.size() >= Num.N.patchMax:
		s.patches.pop_front()
	s.patches.append({ "x": p.x, "y": p.y, "left": waves, "grow": 0.0, "uid": ((-100.0) - J.post(s, "uid", 1.0)) })


## Burrowing: under the road (nothing can hit it or put a status on it) on its stretch, or while a boss digs.
static func under(s: Dictionary, e: Dictionary) -> bool:
	if Omens.away(s, e): return true
	return e.get("down") != null or (not last_sum(s, "noBurrow")) and (((e.get("digUntil") if e.get("digUntil") != null else 0.0) > s.t) or ((((not e.get("up")) and (e.get("burrowAt") != null)) and (e.y <= e.get("burrowAt"))) and (e.y > (e.get("burrowTo") if e.get("burrowTo") != null else 0.0))))


## Bring a Burrowing enemy up for good.
static func surface(s: Dictionary, e: Dictionary) -> void:
	if not under(s, e) or Omens.away(s, e):
		return
	e.up = true
	e.digUntil = 0.0
	Ledger.note(s.led, "surface")


## Cards of yours that Grow (Tithe Barn).
static func growing(s: Dictionary) -> float:
	return (s.slots.filter(func(t): return (t != null) and grows_t(s, t)).size() + forts(s).filter(func(p0_):
		var f = J.at(p0_, 0)
		return grows_f(s, f)
	).size())


## Thorns: an enemy striking a turret, the hero or the walls takes N.thornDps a second per stack; one striking a turret also gets
##  the turret's own strike statuses (Thornback, Elder Hedge, Bark Plating), and Elder Hedge grows every hitGrow seconds of hits.
static func strike(s: Dictionary, e: Dictionary, dt: float, on = null) -> void:
	var th: float = stacks(s, e, "thorns")
	if th:
		var was: String = s.src
		s.src = "status"
		damage(s, e, ((Num.N.thornDps * th) * dt))
		s.src = was
	if not (on != null):
		return
	var fx = fx_of(s, on.card.name)
	if J.g(fx, "strikeOn") != null:
		apply_on(s, e, fx.get("strikeOn"), on.uid)
	for q in on.equips:
		var qf = fx_of(s, q.name)
		if J.g(qf, "strikeOn") != null:
			apply_on(s, e, qf.get("strikeOn"), q.uid)
	if J.g(fx, "hitGrow"):
		on.hitT = (on.get("hitT") if on.get("hitT") != null else 0.0) + dt
		while on.get("hitT") >= fx.get("hitGrow"):
			on.hitT -= fx.get("hitGrow")
			grow_tower(s, on, 1.0)


## What some evolved buildings give each wave.
static func evo_wave(s: Dictionary, on: Dictionary) -> void:
	var fx = fx_of(s, on.card.name)
	if fx.get("evoMana"): gain_mana(s, fx.evoMana)
	if fx.get("evoAff"): gain_affinity(s, fx.evoAff)
	for i in int(J.nn(fx.get("evoDraw"), 0.0)): draw_one(s)


## Each wave call: turrets and Traps that Grow grow (Scythe Wheel twice after a crowd, Bark Plating twice above half health,
##  Gearwork Loader 1 more every 3 waves), Seeds sprout, Windmill Battery draws, Elder Hedge mends, patches age and grow.
static func earth_wave(s: Dictionary) -> void:
	# Long Rain
	var more: float = last_sum(s, "growMore")
	var sooner: float = last_sum(s, "seedSooner")
	var lush: float = 0.0
	for p in forts(s):
		if trap_on(p[0]): lush += J.nn(J.g(fx_of(s, p[0].card.name), "evoGrow"), 0.0)
	var arr19_ = s.slots
	for i in arr19_.size():
		var t = arr19_[i]
		if not (t != null):
			continue
		if t.get("sowAt") != null:
			if s.wave >= (t.get("sowAt") - sooner):
				sprout(s, i)
			continue
		if (not t.get("grows")) and equips_of(s, i).any(func(q): return J.t(J.g(fx_of(s, q.name), "giveGrow"))):
			t.grows = true  # a fused Trap's equip gives it too
		var fx = fx_of(s, t.card.name)
		var age: float = s.wave - (t.get("builtW") if t.get("builtW") != null else 0.0)
		if grows_t(s, t):
			var eq: Callable = func(k: String): return equips_of(s, i).any(func(q): return J.t(J.t(J.g(fx_of(s, q.name), k))))
			grow_tower(s, t, ((((1.0 + (1.0 if t.get("crowdW") and J.g(fx, "growCrowd") else 0.0)) + (1.0 if eq.call("growFast") and (t.hp > (t["max"] / 2.0)) else 0.0)) + (1.0 if (eq.call("growEvery3") and (age > 0.0)) and ((fmod(age, 3.0)) == 0.0) else 0.0)) + more + lush))
			if more:
				t.grows = true
		t.crowdW = false
		if J.g(fx, "repairPerGrow") and t.get("grow"):
			t.hp = minf(t["max"], (t.hp + ((t["max"] * fx.get("repairPerGrow")) * t.get("grow"))))
		if (J.g(fx, "drawEvery") and (age > 0.0)) and ((fmod(age, fx.get("drawEvery"))) == 0.0):
			draw_one(s)
	for it20_ in forts(s):
		var f = J.at(it20_, 0)
		if grows_f(s, f):
			var g: Callable = func(k: String): return gear_fx(s, f).any(func(q): return J.t(J.t(q.get(k))))
			var age: float = s.wave - (f.get("armAt") if f.get("armAt") != null else s.wave)
			f.grow = (((f.get("grow") if f.get("grow") != null else 0.0) + 1.0) + (1.0 if g.call("growFast") and (f.left > (fort_dur(s, f.card.name) / 2.0)) else 0.0)) + (1.0 if (g.call("growEvery3") and (age > 0.0)) and ((fmod(age, 3.0)) == 0.0) else 0.0)
	if not one_pace: _oaks(s)
	s.patches = s.patches.filter(func(p): return ((J.pre(p, "left", -1.0)) > 0.0))
	for p in s.patches:
		p.grow += 1.0


# ---------------- wave signs and the preview ----------------
## Roll wave w's signs: from wave N.signsFrom most waves carry one sign, some two; boss waves carry Elite (and the boss's own traits).
static func roll_plan(s: Dictionary, w: float, ahead = null) -> Dictionary:
	if ahead == null: ahead = []
	var signs: Array = []
	if (fmod(w, 10.0)) == 0.0:
		var b: Dictionary = boss_at(s.realm, w)
		signs.append("elite")
		if b.get("swift"):
			signs.append("swift")
		if b.get("armoured"):
			signs.append("armour")
		return { "w": w, "signs": signs }
	# Spoils from hard waves: every N.spoilEvery waves fought bring an elite that carries a bonus pick;
	# once Spoils are open, elites come only then (so picks keep their pace)
	var carry: bool = elite_due(s, w) and (not ahead.any(func(p): return ((((p.w < w) and ((fmod(p.w, 10.0)) != 0.0)) and p.signs.has("elite")) and elite_due(s, p.w))))
	if carry:
		signs.append("elite")
	if w < Num.N.signsFrom:
		return { "w": w, "signs": signs }
	# Ranged counts twice: ranged shooters come only on Ranged waves now, and they should stay common (more ranged)
	var pool: Array = J.cat([["swift", "armour", "ranged", "ranged", "crowd"], ([] if s.sp.cfg != null else ["elite"])])
	var roll: float = s.r.next()
	var k: float = (0.0 if (roll < 0.5) else 1.0) if carry else (0.0 if (roll < 0.15) else (1.0 if (roll < 0.8) else 2.0))
	for j in int(ceilf(k)):
		var g: String = pool[s.r.pick(pool.size())]
		signs.append(g)
		pool = pool.filter(func(x: String): return (x != g))
	return { "w": w, "signs": signs }


## Wave w's elite carries a bonus pick: Spoils are open and w is (or is past) the next N.spoilEvery-th wave fought. Never a boss wave.
static func elite_due(s: Dictionary, w: float) -> bool:
	return (((not (not (s.sp.cfg != null))) and (Num.N.spoilEvery > 0.0)) and ((fmod(w, 10.0)) != 0.0)) and (((w - s.start) + 1.0) >= s.sp.eliteDue)


## The next N.previewWaves waves' plans, rolled ahead (Traps arm in waves, so you plan them a few waves out).
##  Keeps the ones still to come and rolls the rest; s.plan is the next wave's.
static func refill_plans(s: Dictionary) -> Array:
	var keep: Array = J.sort((s.get("plans") if s.get("plans") != null else ([s.get("plan")] if s.get("plan") != null else [])).filter(func(p): return (p.w > s.wave)), func(a, b): return (a.w - b.w))
	var out: Array = []
	for k in range(int(1.0), int(floorf(Num.N.previewWaves)) + 1):
		var w: float = s.wave + k
		var old = J.find(keep, func(p): return (p.w == w))
		out.append((old if old != null else Omens.signs(s, roll_plan(s, w, out))))
	s.plans = out
	s.plan = J.at(out, 0.0)
	return out


# type Preview = { w: number; mobs: number; swift: number; armour: number; ranged: number; elite: number; crowd: boolean; boss: string };

## What the next wave brings, by sign (the numbers the preview shows); k waves further on with k > 0.
static func preview_wave(s: Dictionary, k = null) -> Dictionary:
	if k == null: k = 0.0
	var w: float = (s.wave + 1.0) + k
	var plan: Dictionary = J.nnf(J.find(J.arr(s.get("plans")), func(p): return (p.w == w)), func(): return (s.get("plan") if (s.get("plan") != null) and (s.get("plan").w == w) else { "w": w, "signs": [] }))
	return preview_for(s, plan)


## Does a previewed wave carry this sign?
static func has_preview(p: Dictionary, sign_: String) -> bool:
	return p.crowd if (sign_ == "crowd") else (((p.elite > 0.0) or (not (not p.boss))) if (sign_ == "elite") else (p.get(sign_) > 0.0))


static func preview_for(s: Dictionary, plan: Dictionary) -> Dictionary:
	var w: float = plan.w
	var has: Callable = func(x: String): return plan.signs.has(x)
	var n: float = Omens.many(s, w, mobs_for(w, has.call("crowd")))
	var swift: float = 0.0
	var armour: float = 0.0
	var ranged: float = 0.0
	for i in int(ceilf(n)):
		var t: Dictionary = mob_traits(w, i, plan.signs)
		if t.swift:
			swift += 1.0
		if t.armoured:
			armour += 1.0
		if t.ranged:
			ranged += 1.0
	var b = boss_at(s.realm, w) if ((fmod(w, 10.0)) == 0.0) else null
	var out := { "w": w, "mobs": n, "swift": (swift + ((b.get("n") if b.get("n") != null else 1.0) if J.g(b, "swift") else 0.0)), "armour": (armour + ((b.get("n") if b.get("n") != null else 1.0) if J.g(b, "armoured") else 0.0)), "ranged": ranged, "elite": (1.0 if has.call("elite") and (not (b != null)) else 0.0), "crowd": has.call("crowd"), "boss": J.nn(J.g(b, "name"), "") }
	if Omens.on(s, "giants") and Omens.giants(w): out.giants = true
	if Omens.strolls(s, w): out.stroll = boss_at(s.realm, w + Omens.EARLY).name
	return out


## Mobs in wave w (a Crowd wave brings ×N.crowdMobs, each weaker).
static func mobs_for(w: float, crowd: bool) -> float:
	return J.rnd((Num.mobs_in(w) * (Num.N.crowdMobs if crowd else 1.0)))


## The traits of mob i in wave w: Swift waves make every 3rd mob Swift, Armour waves every 4th Armoured, Ranged waves 3 mobs in 4
##  ranged (other waves bring none, so the Ranged sign means something).
static func mob_traits(w: float, i: float, signs: Array) -> Dictionary:
	return { "swift": (signs.has("swift") and ((fmod(i, 3.0)) == 0.0)), "armoured": (signs.has("armour") and ((fmod(i, 4.0)) == 1.0)), "ranged": ((signs.has("ranged") and (w >= Num.N.rangedFrom)) and ((fmod(i, 4.0)) != 3.0)) }


# What a play does to the pad it lands on, shared by play() and the drop preview, so the preview is the pad after the drop.
## The same card merged on: one level up, the stronger power kept, full health; a fort is rebuilt to its merged duration.
static func level_up(s: Dictionary, on: Dictionary, c: Dictionary, paid: float) -> void:
	var pow_: float = maxf(J.nn(on.card.get("pow"), 1.0), J.nn(c.get("pow"), 1.0) * J.nn(fx_of(s, on.card.name).get("evoPow"), 1.0))
	if on.has("equips"):
		on.lvl = maxf(on.lvl, J.nn(c.get("lv0"), 0.0)) + 1.0 + Imbue.levels(c)
		c.erase("lv0")
		Omens.stamp(s, on)
		on.copies.append(c)
		on.paid += paid
		on.card["pow"] = pow_
		if c.get("x"):
			on.card.x = maxf((on.card.get("x") if on.card.get("x") != null else 0.0), c.get("x"))
		rehp(s, on)
		on.hp = on["max"]
		return
	on.lvl += 1.0
	on.copies.append(c)
	on.card["pow"] = pow_
	on["max"] = fort_hp(s, on)
	on.hp = on["max"]
	on.left = Imbue.FOREVER if Imbue.on(on) != null else fort_dur(s, on.card.name, true)
	start_fresh(s, on)


## The equips that work on the turret on pad i: its own, and those a fused Trap beside it gives.
static func equips_of(s: Dictionary, i: float) -> Array:
	var own: Array = J.nn(J.g(J.at(s.slots, i), "equips"), [])
	if not placed(s, i):
		return own
	var got: Array = J.flat(forts(s).map(func(p0_):
		var f = J.at(p0_, 0)
		var j = J.at(p0_, 1)
		var g = J.g(fx_of(s, f.card.name), "gives") if trap_on(f) else null
		return [{ "uid": f.uid, "name": g, "disc": 0.0, "pow": (card_pow(s, g) * extra(s, f.card)) }] if g and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= Num.N.nbReach) else []
	))
	if not own.is_empty() and not one_pace: got.append_array(_crowned(s, int(i), own))
	return J.cat([own, got]) if got.size() else own


## An equip attached: each one +25% tower health, the new health added to what it has.
static func attach(s: Dictionary, tw: Dictionary, c: Dictionary, paid: float) -> void:
	tw.equips.append(c)
	var also = J.g(fx_of(s, c.name), "also")
	if also:
		tw.equips.append(J.mix([half2(s, c, also), { "built": false }]))
	tw.paid += paid
	var was: float = tw["max"]
	rehp(s, tw)
	tw.hp += tw["max"] - was
	preheat(s, tw)


## An equip on a Trap. Bark Plating's extra health is extra waves; Heat Sink rank 3 starts it at full Heat.
static func attach_trap(s: Dictionary, f: Dictionary, c: Dictionary) -> void:
	var q = fx_of(s, c.name)
	var add: Array = J.cat([[c], ([J.mix([half2(s, c, q.get("also")), { "built": false }])] if J.g(q, "also") else [])])
	(J.dflt(f, "gear", [])).append_array(add)
	for x in add:
		var e: Dictionary = fx_of(s, x.name)
		if e.get("hpAdd"):
			f.left += J.rnd((e.get("hpAdd") * Num.N.gearWaves))
		if e.get("wake"): activate(s, f, s.back.find(f), "armed")  # Tripwire
		if e.get("heatStart"):
			f.heat = 1.0


## A Trap crumbles: its equips come back to your hand (the discard pile takes what doesn't fit); a Graft instead goes to the nearest
##  turret or Trap with the growth (rank 2: and the other equips).
static func gear_back(s: Dictionary, f: Dictionary, i: float) -> void:
	var gear: Array = f.get("gear") if f.get("gear") != null else []
	f.gear = []
	if not gear.size():
		return
	Frost.lost(s, gear)
	var gi: float = J.find_ix(gear, func(q): return J.t(fx_of(s, q.name).get("graft")))
	if gi >= 0.0:
		var nb: float = -1.0
		var bd: float = 1000000000.0
		var arr21_ = s.slots
		for j in arr21_.size():
			var t = arr21_[j]
			if (j == i) or (not ((t.get("sowAt") == null) if t != null else ((J.at(s.back, j) != null) and equip_fits(s, gear[gi].name, j)))):
				continue
			var d: float = RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth)
			if d < bd:
				bd = d
				nb = j
		if nb >= 0.0:
			var moving: Array = J.splice(gear, 0.0, gear.size(), []) if fx_of(s, gear[gi].name).get("graftEquips") else J.splice(gear, gi, 1.0, [])
			var t = J.at(s.slots, nb)
			var g = s.back[nb]
			for q in moving:
				if (t != null) or equip_fits(s, q.name, nb):
					if t != null:
						attach(s, t, q, 0.0)
					else:
						attach_trap(s, g, q)
				else:
					gear.append(q)
			if t != null:
				grow_tower(s, t, (f.get("grow") if f.get("grow") != null else 0.0))
			else:
				g.grow = (g.get("grow") if g.get("grow") != null else 0.0) + (f.get("grow") if f.get("grow") != null else 0.0)
	for c in home(gear):
		c.disc = 0.0
		c["pow"] = 1.0
		c.erase("stoke")
		if s.hand.size() < s.handMax:
			s.hand.append(c)
		else:
			s.discard.append(c)


static func gear_fx(s: Dictionary, f: Dictionary) -> Array:
	return (f.get("gear") if f.get("gear") != null else []).map(func(c): return fx_of(s, c.name))


# What a Trap's equips add: "shots" are its hits. Damage share (its Burn, on a Trap with no damage of its own), statuses, faster Bursts,
#  range (Pierce), Crits every nth Burst, Undertow on the first enemies hit, bonuses against statuses, Heat.
# type Gear = { dmg: number; on: On; rate: number; reach: number; critEvery: number; critMult: number; under: number; vsDrag: number; vsSoak: number; vsThorn: number; vsBurn: number; heat: boolean; noOverheat: boolean; heatFast: number; heatTop: number };

static func gear_of(s: Dictionary, f: Dictionary) -> Dictionary:
	if not J.size(f.get("gear")):
		return NO_GEAR
	var g: Dictionary = J.mix([NO_GEAR, { "on": {} }])
	for c in f.get("gear"):
		var q: Dictionary = fx_of(s, c.name)
		var a: Dictionary = equip_adds(q, (c.get("pow") if c.get("pow") != null else 1.0), c.get("stoke"))
		g.dmg += a.dmg + J.nn(c.get("bite"), 0.0)
		g.rate += a.rate + Frost.valve(s, q)
		for k in J.keys(a.on):
			g.on[k] = (g.on.get(k) if g.on.get(k) != null else 0.0) + a.on.get(k)
		if q.get("pierce"):
			g.reach = maxf(g.reach, (2.0 if (q.get("pierce") >= 4.0) else 1.0))
		if q.get("reach"): g.reach = maxf(g.reach, q.reach)
		if q.get("crit4"):
			g.critEvery = minf(g.critEvery, (q.get("critEvery") if q.get("critEvery") != null else 4.0)) if g.critEvery else (q.get("critEvery") if q.get("critEvery") != null else 4.0)
			g.critMult = maxf(g.critMult, (q.get("critMult") if q.get("critMult") != null else 2.0))
		if q.get("undertowFirst"):
			g.under = maxf(g.under, (1.0 if (J.eq(q.get("undertowFirst"), true)) else q.get("undertowFirst")))
		g.vsDrag += q.get("vsDragged") if q.get("vsDragged") != null else 0.0
		g.vsSoak += q.get("vsSoaked") if q.get("vsSoaked") != null else 0.0
		g.vsThorn += q.get("vsThorned") if q.get("vsThorned") != null else 0.0
		g.vsBurn += q.get("vsBurn") if q.get("vsBurn") != null else 0.0
		if q.get("noOverheat"):
			g.noOverheat = true
			g.heat = g.noOverheat
		if q.get("heatFast"):
			g.heat = true
			g.heatFast *= q.get("heatFast")
		if q.get("heatTop"):
			g.heatTop = maxf(g.heatTop, q.get("heatTop"))
	return g


## A hit's bonus against the statuses on an enemy.
static func gear_vs(s: Dictionary, e: Dictionary, g: Dictionary) -> float:
	return ((((1.0 + g.vsDrag) if g.vsDrag and (stacks(s, e, "drag") > 0.0) else 1.0) * ((1.0 + g.vsSoak) if g.vsSoak and (stacks(s, e, "soak") > 0.0) else 1.0)) * ((1.0 + g.vsThorn) if g.vsThorn and (stacks(s, e, "thorns") > 0.0) else 1.0)) * burn_x(s, e, g.vsBurn)


## How far a Trap's hits reach, its Pierce equips included.
static func trap_reach_of(s: Dictionary, f: Dictionary) -> float:
	var fx = fx_of(s, f.card.name)
	return ((reach_of(s, f.card.name) if (J.g(fx, "moat") or J.g(fx, "bank")) or J.g(fx, "trench") else (Num.N.rubbleReach if WALLS.has(f.card.name) else (fx.cairnR * Num.N.rangeUnit if J.g(fx, "cairnR") else Num.N.trapReach))) + J.nn(f.get("wide"), 0.0) + (gear_of(s, f).reach * Num.N.rangeUnit)) * (Imbue.WIDE if Imbue.on_has(s, f, "broad") else 1.0)


## An equipped Zone or Rubble's Undertow: its first enemy every N.trapEvery seconds.
static func zone_under(s: Dictionary, f: Dictionary, e: Dictionary, g: Dictionary) -> void:
	if g.under and (s.t >= (f.get("undT") if f.get("undT") != null else 0.0)):
		f.undT = s.t + (Num.N.trapEvery / float(g.under))
		apply(s, e, "undertow", 1.0, f.uid)


## Heat (a turret's, or an equipped Trap's): its rate multiplier now, or 0 while it Overheats.
static func heat_rate(s: Dictionary, h: Dictionary, dt: float, gain: float, over: float, q: Dictionary, spare: Callable) -> float:
	if (h.get("hot") if h.get("hot") != null else 0.0) > 0.0:
		h.hot -= dt
		return 0.0
	if live(s).size():
		# Bellows Pipe: full Heat sooner, but no sooner an Overheat (2026-12-21: Overheating twice as often made its turret slower than with no equip)
		h.heat = minf(1.0, ((h.get("heat") if h.get("heat") != null else 0.0) + ((dt * gain) * q.heatFast)))
		h.warm = ((h.get("warm") if h.get("warm") != null else 0.0) + (dt * gain)) if (q.heatFast > 1.0) else h.get("heat")
		if ((h.get("warm") >= 1.0) and (not q.noOverheat)) and (not spare.call()):
			h.hot = over
			h.warm = 0.0
			h.heat = h.warm
	else:
		h.heat = maxf(0.0, ((h.get("heat") if h.get("heat") != null else 0.0) - (dt / float(Num.N.heatS))))
		h.warm = maxf(0.0, ((h.get("warm") if h.get("warm") != null else 0.0) - (dt / float(Num.N.heatS))))
	return (1.0 + ((h.get("heat") if h.get("heat") != null else 0.0) * q.heatTop))  # Bellows Pipe rank 3: ×3 at full Heat


## Heat Sink rank 3: its turret starts at full Heat, when it is equipped and at each wave.
static func preheat(s: Dictionary, t: Dictionary) -> void:
	if (t.get("sowAt") == null) and t.equips.any(func(q): return J.t(J.g(fx_of(s, q.name), "heatStart"))):
		t.heat = 1.0


## Reinforced Mount rank 3: a replaced tower's equips move to the new turret.
static func kept_equips(s: Dictionary, old) -> Array:
	return old.equips.filter(func(_u0): return old.equips.any(func(q): return J.t(fx_of(s, q.name).get("keepEquips")))) if old != null else []


## The first empty pad (pads are listed best first).
static func free_pad(s: Dictionary) -> float:
	return J.find_ixi(s.slots, func(t, i: float): return ((not (t != null)) and (not (J.at(s.back, i) != null))))


static func pad_at(s: Dictionary, i: float) -> Dictionary:
	return J.nn(J.g(J.at(RealmMap.map_of(s.realm).sites, (J.at(s.padIds, i) if J.at(s.padIds, i) != null else -1.0)), "pt"), { "x": 0.5, "y": 50.0 })


## Is pad i on the path (towers or forts) or beside it (towers only, out of melee reach)?
static func on_path(s: Dictionary, i: float) -> bool:
	return J.nn(J.g(J.at(RealmMap.map_of(s.realm).sites, (J.at(s.padIds, i) if J.at(s.padIds, i) != null else -1.0)), "on"), true)


## Sites the player may open now (none while there is no pad unlock to spend: locked sites stay hidden).
static func candidates(s: Dictionary) -> Array:
	return J.mapi(RealmMap.map_of(s.realm).sites, func(_u, k: float): return k).filter(func(k: float): return (not J.has(s.padIds, k))) if (s.padPicks > 0.0) else []


## Open a site as a new, empty pad (spends a pad unlock). Returns the new pad's index, or -1.
static func open_pad(s: Dictionary, site: float) -> float:
	if ((s.padPicks <= 0.0) or J.has(s.padIds, site)) or (not (J.at(RealmMap.map_of(s.realm).sites, site) != null)):
		return -1.0
	s.padPicks -= 1.0
	s.padIds.append(site)
	s.slots.append(null)
	s.back.append(null)
	Ledger.note(s.led, "site")
	Ledger.top(s.led, "mx:sites", s.slots.size())
	return s.slots.size() - 1.0


static func clear_fort(s: Dictionary, i: float) -> void:
	var f = J.at(s.back, i)
	if not (f != null):
		return
	s.back[i] = null
	un_fort(s, f)
	s.discard.append_array(home(J.cat([[f.card], f.copies, (f.get("gear") if f.get("gear") != null else [])])).map(func(c):
		c.erase("stoke")
		return c
	))
	forts_changed(s)


static func clear_tower(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if not (t != null):
		return
	s.slots[i] = null
	s.discard.append_array(home(J.cat([[t.card], t.copies, t.equips])))
	if J.g(J.at(s.back, i), "under"):
		clear_fort(s, i)


## A tower or fort at 0 health falls: it goes to the discard pile with its copies and equips.
## An enemy hits a turret. The Ledger keeps the wear in mana (at the target level turrets should fall a
##  little faster than 2 mana and 1 card a wave can replace them): the share of its health lost × the mana it cost.
static func hurt_turret(s: Dictionary, p: Dictionary, dmg: float) -> void:
	var hit: float = minf(maxf(0.0, p.hp), dmg)
	p.hp -= dmg
	Ledger.note(s.led, "twear", ((hit / float(maxf(1.0, p["max"]))) * (J.orr((p.paid if p.paid else J.num(J.g(Cards.CARD.get(p.card.name), "cost"))), 2.0))))


static func fall_pad(s: Dictionary, i: float) -> void:
	# Root and Branch (Reflex): the turret doesn't fall
	if ((J.at(s.slots, i) != null) and (s.slots[i].get("sowAt") == null)) and reflex(s, "fall", i):
		return
	if Landless.falls(s, int(i)): return
	var name: String = J.nn(J.nnf(J.g(J.g(J.at(s.slots, i), "card"), "name"), func(): return J.g(J.g(J.at(s.back, i), "card"), "name")), "")
	for c in J.cat([[J.g(J.at(s.slots, i), "card")], J.nn(J.g(J.at(s.slots, i), "copies"), []), J.nn(J.g(J.at(s.slots, i), "equips"), []), [J.g(J.at(s.back, i), "card")], J.nn(J.g(J.at(s.back, i), "copies"), [])]):
		if c != null:
			c.disc = 0.0
			c["pow"] = 1.0
			c.erase("stoke")
	var lost = J.at(s.slots, i)
	if lost != null:
		lost.card.lost = true
		Ledger.note(s.led, "tfall")
		Frost.lost(s, lost.equips)
		s.lastLost = lost.card.get("sprout") if lost.card.get("sprout") != null else lost.card.name
		# Graft: the growth (rank 2: and the other equips) passes to the nearest turret, and the Graft goes with it
		var gi: float = J.find_ix(lost.equips, func(q): return J.t(J.g(fx_of(s, q.name), "graft")))
		if gi >= 0.0:
			var nb: float = -1.0
			var bd: float = 1000000000.0
			var arr22_ = s.slots
			for j in arr22_.size():
				var t = arr22_[j]
				if ((t != null) and (j != i)) and (t.get("sowAt") == null):
					var d: float = RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth)
					if d < bd:
						bd = d
						nb = j
			var to = J.at(s.slots, nb)
			if to != null:
				var moving: Array = J.splice(lost.equips, 0.0, lost.equips.size(), []) if fx_of(s, lost.equips[gi].name).get("graftEquips") else J.splice(lost.equips, gi, 1.0, [])
				for q in moving:
					attach(s, to, q, 0.0)
				grow_tower(s, to, (lost.get("grow") if lost.get("grow") != null else 0.0))
		var fp = J.g(fx_of(s, lost.card.name), "fallPatch")
		if fp:
			add_patch(s, pad_at(s, i), fp)  # Thornback rank 3
		Frost.comes_back(s, lost)
		Imbue.fallen(s, lost)
	clear_tower(s, i)
	clear_fort(s, i)
	if lost != null:
		var v = J.find(forts(s).map(func(p0_):
			var f = J.at(p0_, 0)
			return f
		), func(f): return trap_on(f) and J.g(fx_of(s, f.card.name), "seedVault"))
		if v != null:
			vault_sow(s, fx_of(s, v.card.name).seedVault, v.lvl)
	for e in s.enemies:
		if e.get("tgt") == i:
			e.tgt = null
	s.fx.append({ "e": "lost", "pad": i, "name": name })


## How much a pad draws enemies: towers 10, low-profile siege towers 4; forts and empty pads 0 (forts can't be attacked).
static func threat_of(s: Dictionary, i: float) -> float:
	var t = J.at(s.slots, i)
	if (not (t != null)) or (t.get("sowAt") != null):
		return 0.0  # enemies ignore a Seed
	return Num.N.threatTaunt if J.g(fx_of(s, t.card.name), "taunt") else tower_threat(t.card.name)


static func tower_threat(name: String) -> float:
	return Num.N.threatLow if LOW.has(name) else Num.N.threatTower


## A tower's own range in map units (whole units × 10), else the default for its hit type: read only through reachOf.
static func tower_range(fx: Dictionary) -> float:
	return (fx.get("range") * Num.N.rangeUnit) if fx.get("range") else (Num.N["range"].get(fx.hit) if Num.N["range"].get(fx.hit) != null else 30.0)


## How far a card reaches from its pad, in map units: the one owner of reach. A turret's range at its rank plus Spyglass
##  (s.eff.rangeAdd); a Moat's or Fire Trench's zone (Moat rank 2: ×1.3); 0 for the rest. The sim fires, pulses, finds
##  Neighbours and places with it; the ◎ badge, card detail and drag ring show it. No siege (the gallery): rank 1, no heirlooms.
static func reach_of(s, name: String) -> float:
	var fx = Cards.ranked_fx(name, rank_in(s, name))
	if J.g(fx, "k") == "turret":
		return tower_range(fx) + (((J.nn(J.g(J.g(s, "eff"), "rangeAdd"), 0.0)) + (last_sum(s, "waterReach") if (s != null) and Cards.has_el(name, "Water") else 0.0)) * Num.N.rangeUnit)
	if (J.g(fx, "k") == "fort") and fx.get("moat"):
		return Num.N.moatReach * (1.3 if fx.get("moatAt") else 1.0) + J.nn(fx.get("evoReach"), 0.0) * Num.N.rangeUnit
	if (J.g(fx, "k") == "fort") and fx.get("bank"):
		return Num.N.moatReach * (1.3 if ((fx.get("rp") if fx.get("rp") != null else 1.0) > 1.0) else 1.0)
	if (J.g(fx, "k") == "fort") and fx.get("trench"):
		return Num.N.auraReach
	return 0.0


## How far a turret on the map reaches by itself: its card's range, and what the card was imbued with.
static func reach_t(s: Dictionary, t: Dictionary) -> float:
	return reach_of(s, t.card.name) + Imbue.far(s, t)


## How far the turret on this pad reaches, its equips included (Miner's Lamp).
static func reach_at(s: Dictionary, i: float) -> float:
	var t: Dictionary = s.slots[i]
	return reach_t(s, t) + J.reduce(t.equips, 0.0, func(a: float, q): return maxf(a, J.nn(J.g(fx_of(s, q.name), "reach"), 0.0))) * Num.N.rangeUnit


## The circle drawn around a tapped turret or Trap, in map units: a turret's range, or how far a Trap finds enemies or
##  Neighbours; 0 for a Trap that works everywhere (Mana Well).
static func circle_of(s: Dictionary, name: String) -> float:
	var own: float = reach_of(s, name)
	if own and Imbue.has(Imbue.now(name), "far"): own += Imbue.FAR * Num.N.rangeUnit
	if Imbue.has(Imbue.now(name), "broad"): own *= Imbue.WIDE
	var fx = fx_of(s, name)
	if own or (J.g(fx, "k") != "fort"):
		return own
	if fx.get("cairnR"): return (fx.cairnR + J.nn(fx.get("evoReach"), 0.0)) * Num.N.rangeUnit
	if fx.get("barrow") or fx.get("mimic") or fx.get("zone"): return Num.N.trapReach + J.nn(fx.get("evoReach"), 0.0) * Num.N.rangeUnit
	return Num.N.rubbleReach if WALLS.has(name) else (Num.N.trapReach if bursts(fx) else (look_reach(fx) if fx.get("lookout") else ((fx.get("watchReach") if fx.get("watchReach") != null else Num.N.monReach) if fx.get("watchFire") or fx.get("mantlet") else 0.0)))


## A tower's or fort's board numbers as one line: range and health (low-profile towers say so) (the gallery uses level 0; the battle
##  passes the siege for this heir's real health, heirlooms included).
static func board_line(name: String, s = null) -> String:
	var fx = Cards.ranked_fx(name, rank_in(s, name))
	if (not (fx != null)) or ((fx.k != "turret") and (fx.k != "fort")):
		return ""
	var fmt_n: Callable = func(n: float): return J.loc(J.rnd(n))
	var u: Callable = func(n: float): return J.rnd((n / float(Num.N.rangeUnit)))
	if fx.k == "turret":
		# Threat only when unusual
		return "Range " + J.s(u.call(reach_of(s, name))) + " · Health " + fmt_n.call(tower_hp(s, name)) + (" · Enemies attack this turret last" if LOW.has(name) else "")
	var reach: String = (" · Zone range " + J.s(u.call(reach_of(s, name)))) if fx.get("moat") or fx.get("trench") else ((" · Rubble range " + J.s(u.call(Num.N.rubbleReach))) if WALLS.has(name) else ((" · Trap range " + J.s(u.call(Num.N.trapReach))) if (fx.get("floodgate") or fx.get("spikes")) or fx.get("cinderTrap") else ((" · Range " + J.s(u.call((fx.get("watchReach") if fx.get("watchReach") != null else Num.N.monReach)))) if fx.get("watchFire") else ((" · Range " + J.s(u.call(Num.N.monReach))) if fx.get("mantlet") else ((" · Range " + J.s(u.call(look_reach(fx)))) if fx.get("lookout") else "")))))
	return ("Goes beside the path and works at once" if fx.get("monument") else "Goes on the path. Enemies can't break Traps") + reach


## Where an enemy is on the map (its path, how far it still has to walk, a small sideways offset).
static func ep(s: Dictionary, e: Dictionary) -> Dictionary:
	var m: Dictionary = RealmMap.map_of(s.realm)
	return RealmMap.point_at(J.nnf(J.at(m.paths, (e.get("path") if e.get("path") != null else 0.0)), func(): return m.paths[0.0]), e.y, ((e.x - 0.5) * (RealmMap.PATH_WIDTH - 2.0)), Num.N.laneWidth)


## Gain mana; anything past max turns into Affinity, 1 to 1.
static func gain_mana(s: Dictionary, n: float) -> void:
	var room: float = maxf(0.0, (s.manaMax - s.mana))
	var add: float = minf(room, n)
	s.mana += add
	if n > add:
		s.overflowAff += n - add
		gain_affinity(s, (n - add))
		if s.sk.get("Overflow"):
			overflow_volley(s, (n - add))


## Overflow (skill): mana past max also fires a volley across the front: 40 damage per point at the front 5.
static func overflow_volley(s: Dictionary, n: float) -> void:
	var was: String = s.src
	s.src = "skill"
	for e in front(s, 5.0):
		damage(s, e, (40.0 * n))
	s.src = was


static func discount_max(s: Dictionary, skip = null) -> void:
	if skip == null: skip = 0.0
	var list: Array = J.sort(s.hand.filter(func(h): return (not is_x(h))), func(a, b): return (cost_of(s, b) - cost_of(s, a)))
	var best = J.at(list, skip)
	if best != null:
		best.disc += 1.0


## A random card in hand that the Discount can still lower (cost 2 or more; card rebalance 2026-12-16: with the floor at 1 a Discount on a 1-cost card was lost).
static func discount_rand(s: Dictionary) -> void:
	var pick: Array = s.hand.filter(func(h): return ((not is_x(h)) and (cost_of(s, h) > 1.0)))
	if pick.size():
		pick[s.r.pick(pick.size())].disc += 1.0


## Affinity between the element's perks: 10, or 8 for Fire's Blaze with Twin Flames.
static func perk_every(s: Dictionary) -> float:
	var moon := _moon(s)
	if moon: return moon
	return 8.0 if (s.affEl == "Fire") and s.sk.get("Twin Flames") else Num.N.swellEvery


## The element's perk fires every perkEvery Affinity: Water's Swell, Fire's Blaze.
static func gain_affinity(s: Dictionary, n: float) -> void:
	var fire: bool = s.affEl == "Fire"
	var every: float = perk_every(s)
	var before: float = floorf((Frost.earned(s) / float(every)))
	s.aff += n
	if _moon(s): s.tide = s.get("tide", 0.0) + n
	s.affMax = maxf(s.affMax, s.aff)
	var after: float = floorf((Frost.earned(s) / float(every)))
	for i in range(int(before), int(ceilf(after))):
		for k in int(ceilf(s.eff.affDraw)):
			if s.hand.size() < s.handMax:
				draw_one(s)  # Stormglass (heirloom), never past the hand limit
	for i in range(int(before), int(ceilf(after))):
		if fire:
			s.blazes += 1.0
			s.blaze = minf((s.blaze + 1.0), 3.0)
			s.fx.append({ "e": "blaze", "n": s.blazes })
			cistern_pay(s)
		elif s.affEl == "Earth":
			harvest(s)
		else:
			swell(s)


static func harvest(s: Dictionary) -> void:
	s.fx.append({ "e": "harvest" })
	Ledger.note(s.led, "harvest")
	if harvesting:
		return
	harvesting = true
	gain_mana(s, Num.N.harvestMana)
	draw_one(s)
	cistern_pay(s)
	harvesting = false


## Cistern (fix 2026-12-21: it paid only on Water's Swell): when your element's bonus triggers (Swell, Blaze or Early Harvest), +2 mana.
static func cistern_pay(s: Dictionary) -> void:
	if swelling:
		return
	swelling = true
	for it23_ in forts(s):
		var f = J.at(it23_, 0)
		var fx = fx_of(s, f.card.name)
		if (trap_on(f) and (J.g(fx, "k") == "fort")) and fx.get("cistern"):
			# card rebalance: +1 a level, not ×level (a level 4 Cistern paid 16 a Swell: a loop)
			gain_mana(s, (((fx.get("cisternMana") if fx.get("cisternMana") != null else 1.0) + f.lvl) - 1.0))
			if fx.get("cisternDraw"):
				draw_one(s)
	swelling = false


static func swell(s: Dictionary) -> void:
	s.swells += 1.0
	s.fx.append({ "e": "swell", "n": s.swells })
	for h in s.hand:
		h.disc += 1.0
	# under a Moonwheel a Cistern still pays once every 10 Affinity: the same mana as before, so cards never pay for themselves
	if not _moon(s): cistern_pay(s)
	elif s.get("tide", 0.0) >= Num.N.swellEvery:
		s.tide -= Num.N.swellEvery
		cistern_pay(s)
	for f in forts(s):
		var wash = J.g(fx_of(s, f[0].card.name), "swellOn")
		if wash and trap_on(f[0]): for e in live(s): apply_on(s, e, wash, f[0].uid)
		if J.g(fx_of(s, f[0].card.name), "moon"): f[0].t -= 1.0  # seen at work
	for tu in s.slots:
		var fx = fx_of(s, tu.card.name) if tu != null else null
		if ((tu != null) and (J.g(fx, "k") == "turret")) and fx.get("fountain"):
			for e in live(s):
				damage(s, e, (Num.N.fountainDmg * s.aff))
				if fx.get("fountainOn") != null:
					apply_on(s, e, fx.get("fountainOn"), tu.uid)


## Spell damage from the chain (1 = as written on the card).
static func spell_power(s: Dictionary) -> float:
	return 1.0 + (Num.N.chain * s.chain)


## The chain a spell plays into: the running chain if it is related (same element, or either is Neutral), else 0 (it breaks).
static func chain_for(s: Dictionary, name: String) -> float:
	var el: String = Cards.element_of(name)
	return s.chain if ((el == "Neutral") or (s.chainEl == "Neutral")) or Cards.has_el(name, s.chainEl) else 0.0


static var _blows := 0.0


## What is shown must land before it hurts. The rules settle a shot, a Burst, a spell or a hero's blow at once, but the map needs
## time to show it: so everything that came of one (since `from` in s.fx) carries its number as "by", and field.gd holds it back
## until the shot, the spikes or the blade is there. New things that hurt from afar must tell so BEFORE they hurt, and be in BLOWS.
const BLOWS := ["shot", "falcon", "shard", "burst", "cast"]
static func lands(s: Dictionary, from: int) -> void:
	if one_pace: return
	var by := 0.0
	var lead := 0.0  # the blow that shards fly off from
	for i in range(from, s.fx.size()):
		var ev: Dictionary = s.fx[i]
		var blow: bool = ev.e in BLOWS or ev.e == "hero" and ev.what == "sweep"
		if ev.has("n"):  # a spell cast in between has its own already
			by = 0.0
			continue
		if ev.has("by"): continue
		if ev.e in ["lob", "shatter"] or ev.e == "hero" and not blow: by = 0.0
		if ev.e == "shard": ev.by = lead
		elif by and not blow: ev.by = by
		if blow:
			_blows += 1.0
			ev.n = _blows
			by = ev.n
			if ev.e != "shard": lead = by


static func cast_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_ = null) -> void:
	var from: int = s.fx.size()
	_cast_spell(s, c, fx, paid, pow_)
	lands(s, from)


static func _cast_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_ = null) -> void:
	if pow_ == null: pow_ = 1.0
	var src: float = c.uid
	# fused: spell + spell
	if fx.get("both") != null:
		for name in fx.get("both"):
			s.src = "spell:" + name
			cast_spell(s, J.mix([c, { "name": name }]), Frost.delved(s, fx_of(s, name), cur_aim) if fx_of(s, name).get("delve") else fx_of(s, name), paid, ((pow_ / float(card_pow(s, c.name))) * card_pow(s, name)))
		return
	if fx.get("choose") != null:
		fx = chosen(s, c, fx)
	if fx.get("perCast"):
		fx = J.mix([fx, { "dmg": ((fx.get("dmg") if fx.get("dmg") != null else 0.0) + (fx.get("perCast") * s.spellsCast)) }])  # Ember Count
	if fx.get("perGrow"):
		fx = J.mix([fx, { "dmg": (fx.get("perGrow") * J.reduce(s.slots, 0.0, func(a: float, t): return (a + (J.nn(J.g(t, "grow"), 0.0))))) }])  # Harvest Moon
	if fx.get("muster"): fx = J.mix([fx, { "dmg": fx.muster * mustered(s) }])  # Grand Muster
	# Counterweight
	if fx.get("elOn"):
		var st = { "Water": "soak", "Fire": "burn", "Earth": "thorns" }.get(s.affEl)
		if st:
			fx = J.mix([fx, { "on": J.mix([fx.get("on"), { st: fx.get("elOn") }]) }])
	var n: float = area_n(fx)
	var r: float = (Num.N.aimR0 + (Num.N.aimPer * n)) * (Imbue.WIDE if Imbue.has(c, "wide") else 1.0)
	var at = J.nnf((cur_aim if cur_aim != null else auto_aim(s, r)), func(): return (road_spot(s) if (fx.get("match") != null) or (fx.get("line") != null) else null)) if n else null
	var one = (enemy_at(s, cur_aim) if cur_aim != null else J.at(J.sort(live(s), func(a, b): return (b.hp - a.hp)), 0.0)) if fx.get("toughest") else null
	# Flare Rocket, Landslide rank 3: Burrowing enemies in the circle (or everywhere) come up first
	if fx.get("unburrow"):
		for e in alive(s):
			if under(s, e) and (fx.get("all") or ((at != null) and (RealmMap.gap(ep(s, e), at, Num.N.laneWidth) <= r))):
				surface(s, e)
	var targets: Array = live(s) if fx.get("all") else ((in_area(s, at, r) if at != null else []) if n and (not (fx.get("rain") != null)) else ([one] if one != null else (live(s).filter(func(e): return (e.y < Num.N.nearWalls)) if fx.get("nearWalls") else [])))
	if (at != null) and (not (fx.get("rain") != null)):
		s.fx.append({ "e": "aim", "x": at.x, "y": at.y, "r": r, "name": c.name })
	var in_circle: float = targets.size()  # Focus counts the circle only
	if fx.get("everyone"):
		targets = J.cat([targets, live(s).filter(func(e): return (not J.has(targets, e)))])  # Flame Wave, Glass Volley rank 3
	if fx.get("twoToughest") and (one != null):
		# Firebolt rank 3
		targets.append_array(J.slice(J.sort(live(s).filter(func(e): return (not is_same(e, one))), func(a, b): return (b.hp - a.hp)), 0.0, 1.0))
	Ledger.top(s.led, "mx:aoe", targets.size())
	if fx.get("burningOnly"):
		targets = targets.filter(func(e): return (stacks(s, e, "burn") > 0.0))
	if fx.get("soakedOnly"):
		targets = targets.filter(func(e): return (stacks(s, e, "soak") > 0.0))
	var xm: float = (c.get("x") if c.get("x") != null else paid)  # All-in: the mana it was played with
	var sp: float = (spell_power(s) * pow_) * s.eff.spellDmg
	var oath: float = (1.5 if s.sk.get("Tidecaller's Oath") else 1.0)  # spells last 50% longer
	# Focus: a "front N" spell that finds fewer than N enemies puts the missing hits on the front one
	var focus: float = maxf(1.0, ((fx.get("front") - in_circle) + 1.0)) if fx.get("front") and in_circle else 1.0
	# Ripe Reckoning: damage for every Ripen stack on the cards in hand, which then lose it (rank 3: keep half)
	var rips: float = J.reduce(s.hand, 0.0, func(a: float, h): return (a + (h.get("rip") if h.get("rip") != null else 0.0))) if fx.get("perRip") else 0.0
	if fx.get("perRip"):
		for h in s.hand:
			h.rip = floorf(((h.get("rip") if h.get("rip") != null else 0.0) * fx.get("keepRip"))) if fx.get("keepRip") else 0.0
	if not one_pace and targets: s.fx.append({ "e": "cast", "name": c.name, "ids": targets.map(func(e): return e.id) })
	for e in targets:
		if fx.get("dmg"):
			var d: float = fx.get("dmg") * J.nn(fx.get("dmgX"), 1.0) + J.nn(fx.get("perOther"), 0.0) * (in_circle - 1.0) + ((fx.get("perHeld") if fx.get("perHeld") != null else 0.0) * (c.get("held") if c.get("held") != null else 0.0))
			if fx.get("perStack") != null:
				d += fx.get("perStack").dmg * stacks(s, e, fx.get("perStack").st)
			if fx.get("vsSoaked") and (stacks(s, e, "soak") > 0.0):
				d *= fx.get("vsSoaked")
			if (fx.get("chainFinisher") != null) and (s.chain >= fx.get("chainFinisher").at):
				d *= fx.get("chainFinisher").mult
			damage(s, e, ((d * sp) * (focus if (is_same(e, J.at(targets, 0.0))) else 1.0)))
		if fx.get("allIn"):
			damage(s, e, (((fx.get("allIn") * xm) * sp) * (focus if (is_same(e, J.at(targets, 0.0))) else 1.0)))
		if fx.get("vsBurning") and (stacks(s, e, "burn") > 0.0):
			damage(s, e, (fx.get("vsBurning") * sp))
		if fx.get("perAff"):
			damage(s, e, (((fx.get("perAff") * s.aff) * sp) * (focus if (is_same(e, J.at(targets, 0.0))) else 1.0)))
		if fx.get("perRip") and rips:
			damage(s, e, (((fx.get("perRip") * rips) * sp) * (focus if (is_same(e, J.at(targets, 0.0))) else 1.0)))
		if (fx.get("shardKill") and e.get("shard")) and (not e.dead):
			e.hp = 0.0
			kill(s, e)
		if fx.get("on") != null:
			apply_on(s, e, pow_on(fx.get("on"), pow_), src, (Num.N.spellStatusS * oath))  # spells' statuses last longer than turrets'
	Frost.cast(s, c, fx, targets)
	if fx.get("stoke"):
		s.stoke = 1.0
		Fire.stoke(s)
	words(s, c, fx, pow_, sp, at, r)
	if fx.get("towerRepair"):
		for t in s.slots:
			if t != null:
				t.hp = minf(t["max"], (t.hp + ((t["max"] * fx.get("towerRepair")) * pow_)))  # Mend the Hedge
	# Mend the Hedge (turrets), Overgrowth (turrets and Traps): grow at once, and those without Grows gain it
	if fx.get("growAll"):
		for t in s.slots:
			if (t != null) and (t.get("sowAt") == null):
				t.grows = true
				grow_tower(s, t, fx.get("growAll"))
		if not fx.get("towerRepair"):
			for f in s.back:
				if (f != null) and (not is_monument(s, f.card.name)):
					f.grows = true
					f.grow = (f.get("grow") if f.get("grow") != null else 0.0) + fx.get("growAll")
	if fx.get("ripenHand"):
		# Patience
		for h in s.hand:
			h.ripen = true
			h.rip = (h.get("rip") if h.get("rip") != null else 0.0) + fx.get("ripenHand")
	# Fallow Field
	if fx.get("fallow"):
		var n_2: float = s.hand.size()
		s.discard.append_array(home(s.hand).map(func(h): return J.mix([h, { "rip": 0.0, "disc": 0.0 }])))
		s.hand = []
		s.fallow = n_2 + fx.get("fallow")
	if fx.get("mana"):
		# Kindling: past max, up to N.manaOver (free and not Spent at rank 3, it banked 200+ mana)
		s.mana = maxf(s.mana, minf((s.manaMax + Num.N.manaOver), (s.mana + J.rnd((fx.get("mana") * pow_)))))
	if fx.get("fuelPyre"):
		s.fuel += fx.get("fuelN") if fx.get("fuelN") != null else 1.0
	if fx.get("arrive") != null:
		# Scorching Sun rank 3
		s.walk.append({ "from": 0.0, "to": 1000000000.0, "until": (s.t + fx.get("arrive").s), "on": pow_on(fx.get("arrive").on, pow_), "uid": c.uid })
	if fx.get("tinker"):
		tinker(s)
	if fx.get("spendAff"):
		Frost.spend(s, s.aff - J.nn(fx.get("leaveAff"), 0.0))
	if fx.get("drawIfHits") and (targets.size() >= fx.get("drawIfHits")):
		draw_one(s)
	if fx.get("discountRand"):
		for k in int(ceilf((fx.get("discountN") if fx.get("discountN") != null else 1.0))):
			discount_rand(s)
	if fx.get("nextDisc"):
		s.nextDisc += fx.get("nextDisc")
		if fx.get("nextDiscCards"):
			s.nextDiscLeft = maxf(s.nextDiscLeft, fx.get("nextDiscCards"))
	if fx.get("toll"):  # Paid in Full: never the last of the fortress
		s.fort.hp = maxf(1.0, s.fort.hp - s.fort.max * fx.toll)
		s.onceW[c.name] = s.wave
	if fx.get("heroHeal") and s.hero.on:
		Heroes.heal(s)
		if s.hero.out > 0.0:
			s.hero.out = 0.0
			s.hero.homeUntil = -1.0
			s.fx.append({ "e": "hero", "what": "back" })
	if fx.get("swellOnPlay"):
		swell(s)
	if fx.get("repair"):
		var dragged: float = live(s).filter(func(e): return (stacks(s, e, "drag") > 0.0)).size()
		repair(s, ((fx.get("repair") + ((fx.get("repairPerDrag") if fx.get("repairPerDrag") != null else 0.0) * dragged)) * pow_), J.t(fx.get("repairShield")))
	if fx.get("draw"):
		for i in int(ceilf(fx.get("draw"))):
			var d = draw_one(s)
			if ((d != null) and fx.get("waterDrawDisc")) and Cards.is_water(d.name):
				d.disc += 1.0
			if (d != null) and fx.get("blazeDraw"):
				d.blaze = true
			if ((d != null) and (i == 0.0)) and fx.get("ripFirst"):
				d.ripen = true
				d.rip = (d.get("rip") if d.get("rip") != null else 0.0) + 1.0
		var i: float = 0.0
		while (i < (fx.get("discardAfter") if fx.get("discardAfter") != null else 0.0)) and s.hand.size():
			var lo: float = 0.0
			var arr24_ = s.hand
			for j in arr24_.size():
				var h = arr24_[j]
				if cost_of(s, h) < cost_of(s, s.hand[lo]):
					lo = j
			s.discard.append_array(home(J.splice(s.hand, lo, 1.0, [])))
			i += 1.0
	if fx.get("copy"):
		var pool: Array = s.hand.filter(func(h): return ((not h.get("vanish")) and ((fx.get("copy") == "any") or Cards.is_water(h.name))))
		var best = null
		for h in pool:
			if (not (best != null)) or ((9.0 if (J.eq(J.g(Cards.CARD.get(h.name), "cost"), "X")) else cost_of(s, h)) > cost_of(s, best)):
				best = h
		if best != null:
			for k in int(ceilf((fx.get("copyN") if fx.get("copyN") != null else 1.0))):
				var cp: Dictionary = inst(s, best.name)
				if fx.get("copyDisc"):
					cp.pdisc = fx.get("copyDisc")
				J.splice(s.deck, s.r.pick((s.deck.size() + 1.0)), 0.0, [cp])
	if fx.get("horn"):
		s.hornUntil = s.t + (fx.get("horn") * oath)
		s.hornRate = fx.get("hornRate") if fx.get("hornRate") != null else 1.5
	if fx.get("surge"):
		s.surge = (s.surge if (s.surgeWave == s.wave) else 0.0) + (fx.get("surge") * spell_power(s))
		s.surgeWave = s.wave
	if fx.get("heroBoost") != null:
		s.heroBoost = fx.get("heroBoost")[0.0] * spell_power(s)
		s.heroBoostUntil = s.t + fx.get("heroBoost")[1.0]
	if fx.get("gainAff"):
		gain_affinity(s, fx.get("gainAff"))
	if fx.get("chainStart"):
		s.chain = maxf(s.chain, (fx.get("chainStart") - 1.0))  # the +1 after casting makes it link chainStart
	if fx.get("search"):
		var i: float = J.find_ix(s.deck, func(d):
			var f = fx_of(s, d.name)
			return (((J.g(f, "k") == "spell") and Cards.deals_damage(f)) and Cards.is_water(d.name)) and (not f.get("search"))
		)
		if i >= 0.0:
			s.hand.append_array(J.splice(s.deck, i, 1.0, []))
	if fx.get("lookKeep"):
		var top: Array = J.splice(s.deck, maxf(0.0, (s.deck.size() - fx.get("lookKeep"))), s.deck.size(), [])
		if top.size():
			var score: Callable = func(x):
				var f = fx_of(s, x.name)
				return 2.0 if (J.g(f, "k") == "spell") and (f.get("dmg") or (f.get("rain") != null)) else (1.0 if (J.g(f, "k") == "turret") else 0.0)
			
			J.sort(top, func(a, b): return (score.call(b) - score.call(a)))
			s.hand.append(top.pop_front())
			J.unshift(s.deck, J.copy(top))
	# Lingering (spell base rule, spells need longer extensions): an aimed damage spell keeps hitting its circle for
	# N.lingerS seconds at N.linger of its hit a second (0 = off)
	if ((Num.N.linger and fx.get("dmg")) and (at != null)) and (not (fx.get("rain") != null)):
		s.rains.append({ "name": c.name, "pow": sp, "until": (s.t + (Num.N.lingerS * oath)), "dps": (fx.get("dmg") * Num.N.linger), "front": n, "at": at, "r": r })
	if fx.get("rain") != null:
		var ra = (at if at != null else { "x": 0.5, "y": 30.0 }) if fx.get("rain").get("front") else null
		s.rains.append({ "name": c.name, "pow": sp, "until": (s.t + ((fx.get("rain").s * oath) * (paid if fx.get("rain").get("perMana") else 1.0))), "dps": fx.get("rain").dps, "front": fx.get("rain").get("front"), "soak": fx.get("rain").get("soak"), "at": ra, "r": (r if ra != null else null) })


## The new words' effects (spell review, 2026-12-21), for castSpell.
static func words(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float, sp: float, at, r: float) -> void:
	if fx.get("field") != null:
		set_lasting(s, c.name, own_wave(s), ((own_wave(s) + (fx.get("fieldW") if fx.get("fieldW") != null else Num.N.fieldWaves)) - 1.0), c.uid, pow_)
		Ledger.note(s.led, "field")
	if fx.get("next") != null:
		set_lasting(s, c.name, (s.wave + 1.0), (s.wave + fx.get("next").waves), c.uid, pow_)
	if (fx.get("match") != null) and (at != null):
		s.matches.append({ "x": at.x, "y": at.y, "r": r, "w": s.wave, "dmg": fx.get("match").dmg, "per": fx.get("match").per, "at": fx.get("match").at, "pow": sp, "name": c.name })
	if (fx.get("line") != null) and (at != null):
		s.fires.append({ "y": at.y, "w": own_wave(s), "on": pow_on(fx.get("line"), pow_), "uid": c.uid })
	if fx.get("shield"):
		s.fort.shield = maxf(s.fort.shield, ((s.fort["max"] * fx.get("shield")) * pow_))
	if (fx.get("seek") != null) and (not once_used(s, c.name)):
		var d = take(s, s.deck, seek_ix(s, fx.get("seek"), c.name))
		if d != null:
			if fx.get("seekDisc"):
				d.disc += fx.get("seekDisc")
			if fx.get("seekRip"):
				d.ripen = true
				d.rip = (d.get("rip") if d.get("rip") != null else 0.0) + fx.get("seekRip")
			s.onceW[c.name] = s.wave
			shuffle(s, s.deck)
	if fx.get("recall") and (not once_used(s, c.name)):
		var d = take(s, s.discard, recall_ix(s, fx.get("recall"), c.name))
		if d != null:
			s.onceW[c.name] = s.wave
			if fx.get("recallDisc"):
				d.disc += fx.get("recallDisc")
			if fx.get("recallPow"):
				d.boost = fx.get("recallPow")
			if fx.get("recallGrow"):
				d.grow0 = (d.get("grow0") if d.get("grow0") != null else 0.0) + fx.get("recallGrow")
				d.grows0 = true
	if fx.get("dig"):
		var top: Array = J.splice(s.deck, maxf(0.0, (s.deck.size() - fx.get("dig"))), s.deck.size(), [])
		if top.size():
			var b: float = 0.0
			var arr25_ = top
			for i in arr25_.size():
				var d = arr25_[i]
				var w: Callable = func(x): return (cost_n(s, x.name) if (cost_of(s, x) <= s.manaMax) else 0.0)
				if w.call(d) > w.call(top[b]):
					b = i
			var t26_ = J.splice(top, b, 1.0, [])
			var d_2 = J.at(t26_, 0)
			J.unshift(s.deck, J.copy(top))
			s.deck.append(d_2)
			var got = take(s, s.deck, (s.deck.size() - 1.0))
			if (got != null) and fx.get("digDisc"):
				got.disc += fx.get("digDisc")
	if fx.get("armSooner"):
		for it27_ in forts(s):
			var f = J.at(it27_, 0)
			var i = J.at(it27_, 1)
			if not trap_on(f):
				f.armAt = (f.get("armAt") if f.get("armAt") != null else (s.wave + 1.0)) - fx.get("armSooner")
				if (s.wave >= f.get("armAt")) and (is_same(J.at(s.back, i), f)):
					activate(s, f, i, "the sluice opened")
	if fx.get("lastMore"):  # False Floor
		s.onceW[c.name] = s.wave
		for f in forts(s):
			if trap_on(f[0]) and not is_monument(s, f[0].card.name): f[0].left += fx.lastMore
	# Sluice Order: Burst Traps go off again at once
	if fx.get("reburst"):
		s.trapsArmed = true
		for it28_ in forts(s):
			var f = J.at(it28_, 0)
			if trap_on(f):
				f.armed = true
	if fx.get("vent"):
		var i: float = cur_pad
		if (i < 0.0) and (cur_aim != null):
			var bd: float = 1000000000.0
			var arr29_ = s.slots
			for j in arr29_.size():
				var t = arr29_[j]
				if t != null:
					var d: float = RealmMap.gap(pad_at(s, j), cur_aim, Num.N.laneWidth)
					if d < bd:
						bd = d
						i = j
		if i < 0.0:
			var v: float = -1.0
			var arr30_ = s.slots
			for j in arr30_.size():
				var t = arr30_[j]
				if (t != null) and (t.get("sowAt") == null):
					var d: float = tower_dps(s, j) * (1.0 - ((t.get("heat") if t.get("heat") != null else 0.0) / 2.0))
					if d > v:
						v = d
						i = j
		var t_2 = J.at(s.slots, i)
		if t_2 != null:
			t_2.heats = true
			t_2.heat = 1.0
			t_2.hot = 0.0
			t_2.coolW = s.wave
			for e in live(s):
				if RealmMap.gap(ep(s, e), pad_at(s, i), Num.N.laneWidth) <= reach_t(s, t_2):
					apply(s, e, "burn", J.rnd((fx.get("vent") * pow_)), c.uid, Num.N.spellStatusS)
	if fx.get("hedge") != null:
		var hp: float = ((((Num.N.towerHp0 * Num.N.hedgeOwn) * hp_scale(s)) * s.eff.towerHp) * fx.get("hedge").hp) * pow_
		s.ownHedge = { "y": Num.N.hedgeY, "hp": hp, "max": hp, "thorns": J.rnd((fx.get("hedge").thorns * pow_)), "uid": c.uid }
	if fx.get("rot") and (not once_used(s, c.name)):
		var b: float = -1.0
		var v: float = -1.0
		var arr31_ = s.back
		for i in arr31_.size():
			var f = arr31_[i]
			if (((not (f != null)) or (not trap_on(f))) or f.get("under")) or is_monument(s, f.card.name):
				continue
			var w: float = minf(f.left, fx.get("rot")) - (f.left / 100.0)
			if w > v:
				v = w
				b = i
		var f_2 = J.at(s.back, b)
		if f_2 != null:
			s.onceW[c.name] = s.wave
			var m: float = minf(J.rnd(f_2.left), fx.get("rot"))
			f_2.card.lost = true
			clear_fort(s, b)
			gain_mana(s, m)
	# Root and Branch
	if fx.get("revive") != null:
		var t = J.at(s.slots, cur_pad)
		if t != null:
			if fx.get("revive").grow:
				t.grows = true
				grow_tower(s, t, fx.get("revive").grow)
			t.hp = t["max"] * minf(1.0, (fx.get("revive").hp * pow_))
	if (fx.get("spare") != null) and (not once_used(s, c.name)):
		var b: float = -1.0
		var v: float = 1000000000.0
		var arr32_ = s.hand
		for i in arr32_.size():
			var h = arr32_[i]
			if not is_part(s, h):
				continue
			var w: float = cost_n(s, h.name) - (2.0 if (s.hand.filter(func(x): return (x.name == h.name)).size() > 1.0) else 0.0)
			if w < v:
				v = w
				b = i
		if b >= 0.0:
			s.onceW[c.name] = s.wave
			var t33_ = J.splice(s.hand, b, 1.0, [])
			var d = J.at(t33_, 0)
			d.disc = 0.0
			d.rip = 0.0
			s.discard.append_array(home([d]))
			if fx.get("spare").get("mana"):
				gain_mana(s, fx.get("spare").get("mana"))
			for k in int(ceilf(fx.get("spare").draw)):
				draw_one(s)
	if fx.get("gauge"):
		s.gauge = { "w": s.wave, "left": fx.get("gauge") }
		s.onceW[c.name] = s.wave
	if (fx.get("fuse") != null) and (not once_used(s, c.name)):
		s.onceW[c.name] = s.wave
		fuse(s, c, fx)


## Stoke and Blaze multiply status stacks too (Cinder is a mark: it stays 1).
static func pow_on(on: Dictionary, pow_: float) -> Dictionary:
	return (on if (pow_ == 1.0) else J.from_entries(J.entries(on).map(func(p0_):
		var k = J.at(p0_, 0)
		var n = J.at(p0_, 1)
		return [k, (n if (k == "cinder") else J.rnd(n * pow_))]
	)))


## Tinker's Bench: move an equip from the weakest equipped turret to the strongest turret.
static func tinker(s: Dictionary) -> void:
	var ts: Array = J.mapi(s.slots, func(t, i: float): return [t, i]).filter(func(p0_):
		var t = J.at(p0_, 0)
		return t != null
	)
	if ts.size() < 2.0:
		return
	var str_: Callable = func(t):
		var f = fx_of(s, t.card.name)
		return ((((f.dmg * f.sps) + ((f.get("allIn") if f.get("allIn") != null else 0.0) * (t.card.get("x") if t.card.get("x") != null else 0.0))) * lvl_mult(s, t.lvl)) * (t.card.get("pow") if t.card.get("pow") != null else 1.0)) if (J.g(f, "k") == "turret") else 0.0
	
	J.sort(ts, func(a, b): return (str_.call(b[0.0]) - str_.call(a[0.0])))
	var from = J.find(J.reversed_in_place(J.copy(ts)), func(p0_):
		var t = J.at(p0_, 0)
		return (not is_same(t, ts[0.0][0.0])) and t.equips.any(func(q): return (not q.get("built")))
	)
	if from != null:
		ts[0.0][0.0].equips.append(J.splice(from[0.0].equips, from[0.0].equips.map(func(q): return (not q.get("built"))).rfind(true), 1.0, [])[0.0])


static func repair(s: Dictionary, frac: float, shield = null) -> void:
	if shield == null: shield = false
	var hp: float = s.fort.hp + (s.fort["max"] * frac)
	if shield and (hp > s.fort["max"]):
		s.fort.shield += hp - s.fort["max"]
	s.fort.hp = minf(s.fort["max"], hp)
	# repairs heal towers and forts by the same share (towers never heal on their own)
	for p in J.cat([s.slots, s.back]):
		if p != null:
			p.hp = minf(p["max"], (p.hp + (p["max"] * frac)))


# ---------------- enemies and statuses ----------------
## Enemies on the field that can be seen, hit and targeted (a Burrowing enemy under the road is not one).
static func live(s: Dictionary) -> Array:
	return s.enemies.filter(func(e): return (((not e.dead) and (e.spawnAt <= s.t)) and (not under(s, e))))


## Every living enemy on the field, Burrowing ones included (they still walk).
static func alive(s: Dictionary) -> Array:
	return s.enemies.filter(func(e): return ((not e.dead) and (e.spawnAt <= s.t)))


## Bottled Storm (flask): stun every enemy.
static func freeze_all(s: Dictionary, secs: float) -> void:
	for e in live(s):
		apply(s, e, "stun", J.rnd(secs / 0.5), -30.0)


static func repair_fort(s: Dictionary, frac: float) -> void:
	repair(s, frac)


## The n enemies nearest the walls.
static func front(s: Dictionary, n: float) -> Array:
	return J.slice(J.sort(live(s), func(a, b): return (a.y - b.y)), 0.0, n)


static func stacks(s: Dictionary, e: Dictionary, st: String) -> float:
	var list: Array = e.st.get(st) if e.st.get(st) != null else []
	var n: float = 0.0
	for x in list:
		if x.until > s.t:
			n += x.n
	return n  # no cap: every stack adds the same flat amount


## Drag slows linearly in strength but never stops an enemy: speed ÷ (1 + 0.25 per stack).
static func drag_slow(n: float) -> float:
	return 1.0 / float((1.0 + (Num.N.dragPer * n)))


## A source can't push a status past its own number; different sources add up.
static func apply(s: Dictionary, e: Dictionary, st: String, n: float, src: float, dur = null) -> void:
	if dur == null: dur = Num.N.statusS
	if e.dead or under(s, e):
		return  # nothing lands on the dead (or counts in the Ledger), or on a Burrowing enemy
	if e.get("rope") and not Coldharrow.sharing: return Coldharrow.share(s, e, func(x): apply(s, x, st, n, src, dur))
	if (st == "soak") and (dur == Num.N.statusS):
		dur += s.eff.soakSecs  # Deep Drench (deed perk): tower and fort Soak lasts longer
	if st == "undertow" and Frost.frozen(s, e): return Frost.heave(s, e, Num.N.undertowPer * n)
	if st == "undertow":
		e.y = minf(Num.N.lane, (e.y + (Num.N.undertowPer * n)))
		e.blocked = false
		e.tgt = null
		return
	if st == "stun":
		dur = 0.5 * n
	elif s.sk.get("Long Burn"):
		dur *= 1.5  # Long Burn (skill): statuses last 50% longer
	var list: Array = J.setx(e.st, st, (J.dflt(e.st, st, [])).filter(func(x): return (x.until > s.t)))
	var mine = J.find(list, func(x): return (x.src == src))
	# Deep Wounds (skill): a card can push its statuses 1 (rank 2: 2) stacks past its own number
	var dw: float = s.sk.get("Deep Wounds") if s.sk.get("Deep Wounds") != null else 0.0
	var was: float = J.nn(J.g(mine, "n"), 0.0)
	if mine != null:
		mine.n = minf((n + dw), maxf((mine.n + 1.0), n)) if dw else maxf(mine.n, n)
		mine.until = maxf(mine.until, (s.t + dur))
	else:
		list.append({ "src": src, "n": n, "until": (s.t + dur) })
	var grew: float = (J.nn(J.g(mine, "n"), n)) - was
	if grew > 0.0:
		Ledger.note(s.led, ("st:" + st), grew)
		Ledger.top(s.led, "mx:stack", stacks(s, e, st))
	if st == "burn" and Frost.frozen(s, e): Frost.melt(s, e)
	elif st == "chill" or (st == "soak" and e.st.get("chill")): Frost.check(s, e)
	if (st == "soak") and (not e.soaked):
		e.soaked = true
		s.hero.soaks += 1.0
		Heroes.did(s, "tallow")
		Ledger.note(s.led, "soaked")


static func apply_on(s: Dictionary, e: Dictionary, on: Dictionary, src: float, dur = null) -> void:
	if dur == null: dur = Num.N.statusS
	for k in J.keys(on):
		apply(s, e, k, on.get(k), src, dur)


static func damage(s: Dictionary, e: Dictionary, base: float, extra_2 = null, crit = null) -> float:
	if extra_2 == null: extra_2 = 1.0
	if crit == null: crit = false
	if e.get("rope") and not Coldharrow.sharing: return Coldharrow.split(s, e, base, extra_2, crit)
	if (e.dead or (base <= 0.0)) or under(s, e):
		return 0.0
	# Vitrex's Mirror Shield: every 20 s it swallows the first spell that hits it
	if ((e.get("boss") == "Vitrex") and s.src.begins_with("spell:")) and (s.t >= (e.get("skillT") if e.get("skillT") != null else 0.0)):
		e.skillT = s.t + 20.0
		Ledger.note(s.led, "f:mirror")
		Ledger.top(s.led, "mx:mirror", s.led.get("f:mirror"))
		return 0.0
	if e.get("foe") and s.eff.dmgVsFoe.get(e.get("foe")):
		extra_2 *= s.eff.dmgVsFoe.get(e.get("foe"))  # Foe-sense (Chronicle)
	if e.swift and (s.eff.vsSwift != 1.0):
		extra_2 *= s.eff.vsSwift  # Gull Feather (heirloom)
	if s.eff.dmgAll != 1.0:
		extra_2 *= s.eff.dmgAll  # Crown of Thorns (heirloom)
	# realms resist an element (Vulkrave: water), mainly on bosses
	if ((e.get("boss") and J.at(RESIST, s.realm)) and s.srcCard) and (Cards.element_of(s.srcCard) == J.at(RESIST, s.realm)):
		extra_2 *= Num.N.realmResist
	if s.src == "turret" and Heroes.spotted(s, e): extra_2 *= Heroes.SPOT
	if Heroes.grudge(s, e): extra_2 *= 1.5
	if s.src == "turret" and Landless.marked(s, e): extra_2 *= Landless.PREY
	var d: float = ((((base * s.mult) * (1.0 + ((0.0 if Num.N.affSpellsOnly and (not s.src.begins_with("spell:")) else Num.N.affDmg) * s.aff))) * extra_2) * (1.0 + ((Num.N.soakPer * alchemy(s)) * stacks(s, e, "soak")))) * (2.0 if crit else 1.0)
	if (not is_finite(d)) or (d <= 0.0):
		return 0.0  # a bad number never reaches an enemy's health (a NaN would make it unkillable)
	if Frost.frozen(s, e): e.iceHeld = J.nn(e.get("iceHeld"), 0.0) + minf(d, e.hp)
	if d > e["max"]:
		Ledger.top(s.led, "mx:hitx", floorf((d / float(e["max"]))))
	e.hp -= d
	var real: float = minf(d, (d + e.hp))
	s.dmgBy[s.src] = (s.dmgBy.get(s.src) if s.dmgBy.get(s.src) != null else 0.0) + real
	if src_uid and (s.src == "turret"):
		s.dmgBy[("t" + J.s(src_uid))] = ((J.nn(s.dmgBy.get(("t" + J.s(src_uid))), 0.0)) + real)
	if s.src.begins_with("spell:"):
		s.dmgBy.spell = (s.dmgBy.get("spell") if s.dmgBy.get("spell") != null else 0.0) + real
	if d >= 1.0:
		var p: Dictionary = ep(s, e)
		s.fx.append({ "e": "hit", "x": p.x, "y": p.y, "dmg": J.rnd(d), "all": d, "crit": crit, "id": e.id })
	# the Hayward's second phase: turrets that hit it are pricked (3% of the hit)
	if ((((e.get("boss") == "The Hayward") and (e.hp < (e["max"] * 0.66))) and (e.hp > (e["max"] * 0.33))) and (s.src == "turret")) and src_uid:
		var t = J.find(s.slots, func(x): return (J.g(x, "uid") == src_uid))
		if t != null:
			hurt_turret(s, t, (d * 0.03))
	if e.get("stroll") and Omens.bruised(e): return d
	if e.hp <= 0.0:
		kill(s, e)
	return d


## Alchemy (research): statuses +5% per level.
static func alchemy(s: Dictionary) -> float:
	return s.eff.statusPow


## XP and Sparks scale with the realm (×2 per step); bloodlines and research add on.
static func xp_factor(s: Dictionary) -> float:
	return (J.pw(Num.N.realmReward, s.realm) * s.xpMult) * s.eff.xp


static func ember_factor(s: Dictionary) -> float:
	return J.pw(Num.N.realmEmbers, s.realm) * s.eff.embers


static func kill_xp(s: Dictionary, w: float, boss: bool) -> float:
	return ((Num.N.xp0 * J.pw(Num.N.xpGrowth, (w - 1.0))) * (Num.N.bossXp if boss else 1.0)) * xp_factor(s)


static func kill_embers(s: Dictionary, w: float, boss: bool) -> float:
	return ((Num.N.ember0 * J.pw(Num.N.emberGrowth, (w - 1.0))) * ((Num.N.bossEmbers * (2.0 if has_line(s, "Stormborn") else 1.0)) if boss else 1.0)) * ember_factor(s)


## Smart wave skip ("so we don't slough through waves too weak for us"). Judged on each call from the
##  batch before it: cleared fast (within N.skipFast s of its start) with no enemy reaching the walls → the next call brings
##  twice as many waves (up to the next boss wave); an enemy at the walls, or a slow clear, drops it back to 1. Calling
##  early (field not clear) keeps it as it is. Mana and cards stay per call. Skips only reach waves the dynasty has already
##  beaten (s.skipTo), so a heir sprints back to its frontier and the frontier itself is always played wave by wave.
static func skip_after(s: Dictionary) -> float:
	if s.wave == 0.0:
		return 1.0
	if s.skipHurt:
		return 1.0
	if not field_clear(s):
		return s.skip
	var took: float = (s.t - s.clearT) - s.batch.start
	if (took <= Num.N.skipFast) and (not s.batch.boss):
		return minf(Num.N.skipMax, (s.skip * 2.0))
	return 1.0 if (took > Num.N.skipSlow) else s.skip


## How many waves the next call brings. Skips stay inside waves already beaten (s.skipTo), so a boss in that range is one
##  this dynasty has already defeated and is skipped too; a call never lands on a boss wave, so the
##  boss you would meet at the end of a skip is jumped over by the next call instead of fought.
static func next_call_size(s: Dictionary) -> float:
	if s.eff.noSkip:
		return 1.0  # Sunken Crown (heirloom)
	var n: float = maxf(1.0, minf(skip_after(s), (s.skipTo - s.wave)))
	if (n > 1.0) and ((fmod((s.wave + n), 10.0)) == 0.0):
		n -= 1.0
	return n


static func judge_skip(s: Dictionary) -> void:
	s.skip = skip_after(s)


static func kill(s: Dictionary, e: Dictionary) -> void:
	if e.get("boss") == "The Day Shift" and Coldharrow.goes_down(s, e): return
	if Omens.gets_up(s, e): return
	e.dead = true
	s.kills += 1.0
	if not one_pace:
		_mourn(s, e)
		Frost.died(s, e)
	if e.get("boss"): Heroes.did(s, "brask")
	s.batch.killed += 1.0
	var f: String = e.get("foe") if e.get("foe") != null else Ledger.foe_id(s.realm, e)
	Ledger.note(s.led, "k")
	Ledger.note(s.led, ("k:" + f))
	if e.get("ranged"):
		Ledger.note(s.led, "kr")
	if ((e.get("boss") and (s.sp.spoilWave != e.wave)) and (not s.enemies.any(func(x): return ((not x.dead) and x.get("boss")) and (not is_same(x, e))))) and (not s.queue.any(func(x): return J.t(x.get("boss")))):
		s.sp.spoilWave = e.wave
		if not one_pace: J.dflt(s.sp, "won", []).append(["boss", e.wave, e.get("boss")])
		elif (Spoils.offer_spoils(s, "boss", e.wave, e.get("boss")) != null) and (J.g(s.get("wg"), J.k(e.wave)) != null):
			s.get("wg").get(J.k(e.wave)).spoil = true
	if e.get("boss"):
		Ledger.note(s.led, "b")
		Ledger.note(s.led, ("b:" + e.get("boss")))
		if REALM_BOSS.has(e.get("boss")) and (not s.led.get("f:ko")):
			Ledger.note(s.led, ("flaw:" + e.get("boss")))
	var w: float = e.wave
	var shard: float = (0.3 if e.get("shard") else 1.0) * e.get("pay", 1.0)
	var xp: float = kill_xp(s, w, J.t(e.get("boss"))) * shard * Omens.worth(s)
	var sp: float = kill_embers(s, w, J.t(e.get("boss"))) * shard
	s.xp += xp
	s.embers += sp
	var g = J.g(s.get("wg"), J.k(w))
	if g != null:
		g.xp += xp
		g.sparks += sp
	# the elite's bonus and the boss's are won now and open when the whole wave is dead (in the web game: at once)
	if e.get("carry"):
		e.carry = false
		if not one_pace: J.dflt(s.sp, "won", []).append(["wave", w, ""])
		elif Spoils.offer_spoils(s, "wave", w) != null:
			var g_2 = J.g(s.get("wg"), J.k(w))
			if g_2 != null:
				g_2.spoil = true
	if e.get("boss"):
		s.bossKills.append(e.get("boss"))
	# High Water: the first Soaked enemies to die each wave give mana
	var hw: float = last_sum(s, "soakMana")
	if hw and (stacks(s, e, "soak") > 0.0):
		if s.soakPaid.w != s.wave:
			s.soakPaid = { "w": s.wave, "n": 0.0 }
		if s.soakPaid.n < hw:
			s.soakPaid.n += 1.0
			gain_mana(s, 1.0)
	if stacks(s, e, "seeded") > 0.0:
		add_patch(s, ep(s, e), Num.N.patchWaves)
		Ledger.note(s.led, "patch")
	if e.get("boss") == "The Yoke":
		for x in alive(s):
			if ((not is_same(x, e)) and (x.get("boss") == "The Yoke")) and (not x.swift):
				x.swift = true
				s.fx.append({ "e": "say", "title": "The Yoke", "text": "One ox is dead, so the other turns Swift." })
	if e.get("boss") == "The Hayward":
		s.hedge = null
	if s.realm == 3.0 and e.get("boss"): Coldharrow.beaten(s, e)
	var p: Dictionary = ep(s, e)
	s.fx.append({ "e": "kill", "id": e.id, "x": p.x, "y": p.y, "boss": J.t(e.get("boss")) })
	# Cinder: its Burn spreads to enemies nearby; Conflagration (skill): Burn jumps to the nearest enemy
	var burn: float = stacks(s, e, "burn")
	if (burn > 0.0) and ((stacks(s, e, "cinder") > 0.0) or s.sk.get("Conflagration")):
		var others: Array = J.sort(live(s).filter(func(x): return (not is_same(x, e))), func(a, b): return (dist(s, a, e) - dist(s, b, e)))
		var to: Array = J.slice(others.filter(func(x): return (dist(s, x, e) < 15.0)), 0.0, 4.0) if (stacks(s, e, "cinder") > 0.0) else []
		if (s.sk.get("Conflagration") and (J.at(others, 0.0) != null)) and (not J.has(to, J.at(others, 0.0))):
			to.append(J.at(others, 0.0))
		for x in to:
			apply(s, x, "burn", burn, ((-10.0) - e.id))
	# Ember Locket (heirloom): Burn passes to the nearest enemy
	if (burn > 0.0) and s.eff.burnPass:
		var near_2 = J.at(J.sort(live(s).filter(func(x): return (not is_same(x, e))), func(a, b): return (dist(s, a, e) - dist(s, b, e))), 0.0)
		if near_2 != null:
			apply(s, near_2, "burn", s.eff.burnPass, -11.0)
	# Shattering: splits into Shardlings (30% health)
	if e.get("shatter"):
		for k in int(ceilf(e.get("shatter"))):
			var m: Dictionary = mob(s, w, s.t)
			m["max"] = e["max"] * (0.15 if e.get("boss") else Num.N.shardlingHp)
			m.hp = m["max"]
			m.atk = e.atk * 0.5
			m.shard = true
			if e.get("pay"): m.pay = e.pay
			if e.get("size"): m.size = e.size
			m.x = maxf(0.05, minf(0.95, (e.x + ((k - ((e.get("shatter") - 1.0) / 2.0)) * 0.08))))
			m.y = e.y + 1.0
			m.path = e.get("path")
			s.queue.append(m)


## Distance between two enemies on the map.
static func dist(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	return RealmMap.gap(ep(s, a), ep(s, b), Num.N.laneWidth)


# ---------------- waves ----------------
# type BossDef = { name: string; hp: number; swift?: boolean; armoured?: boolean; n?: number; shatter?: number };

static func boss_at(realm: float, w: float) -> Dictionary:
	var set_: Dictionary = J.at(BOSSES, realm) if J.at(BOSSES, realm) != null else BOSSES[0.0]
	var r: float = fmod(w, REALM_LEN)
	return set_.get(J.k(0.0)) if (r == 0.0) else set_.get(J.k((((fmod(((r / 10.0) - 1.0), 4.0)) + 1.0) * 10.0)))


static func spawn_batch(s: Dictionary, size: float) -> void:
	# never run past a boss wave inside a batch (skipped waves are paid in callWave, not spawned)
	var to_boss: float = 10.0 - (fmod(s.wave, 10.0))
	size = maxf(1.0, minf(size, to_boss))
	var t0: float = s.t
	var count: float = 0.0
	var boss: bool = false
	for k in int(ceilf(size)):
		var w: float = J.pre(s, "wave", 1.0)
		# the wave's signs (preview): Swift, Armour, Ranged, Crowd (more, weaker mobs), Elite (one mob ×N.eliteHp)
		var signs: Array = J.nn(J.g((s.get("plan") if (s.get("plan") != null) and (s.get("plan").w == w) else J.find(J.arr(s.get("plans")), func(p): return (p.w == w))), "signs"), [])
		var crowd: bool = signs.has("crowd")
		var n: float = Omens.many(s, w, mobs_for(w, crowd))
		var rope := {}
		for i in int(ceilf(n)):
			var m: Dictionary = mob(s, w, (t0 + ((((k * n) + i) / float(maxf(1.0, (size * n)))) * Num.N.spawnWindow)))
			# ranged enemies: from wave N.rangedFrom, Ranged waves bring shooters (3 mobs in 4)
			var tr: Dictionary = mob_traits(w, i, signs)
			if tr.ranged:
				m.ranged = true
				m["max"] = m["max"] * Num.N.rangedHp
				m.hp = m["max"]
			if tr.swift:
				m.swift = true
			if tr.armoured:
				m.armoured = true
			if Omens.on(s, "giants"):
				if i > 0 or not signs.has("elite") or fmod(w, 10.0) == 0.0: Omens.grown(m, w, n)
			elif crowd:
				m["max"] = m["max"] * Num.N.crowdHp
				m.hp = m["max"]
			if ((i == 0.0) and signs.has("elite")) and ((fmod(w, 10.0)) != 0.0):
				m.elite = true
				m["max"] = m["max"] * Num.N.eliteHp
				m.hp = m["max"]
				m.atk *= 2.0
				if elite_due(s, w):
					m.carry = true
					while s.sp.eliteDue <= ((w - s.start) + 1.0):
						s.sp.eliteDue += Num.N.spoilEvery
			# Vulkrave: about a quarter of the glass mobs are Shattering
			if (s.realm == 1.0) and (s.r.next() < Num.N.shatterChance):
				m.shatter = 2.0
			# Thornmarch: about a quarter of the mobs are Burrowing: they dig under a stretch of the road and come up further down
			if ((s.realm == 2.0) and (not m.get("ranged"))) and (s.r.next() < Num.N.burrowChance):
				m.burrowAt = Num.N.burrowFrom - (s.r.next() * 10.0)
				m.burrowTo = m.get("burrowAt") - Num.N.burrowLen
			# Coldharrow: some miners walk Roped, in threes
			if s.realm == 3.0: rope = Coldharrow.rope_up(s, m, rope)
			s.queue.append(m)
			count += 1.0
		(J.dflt(s, "wg", {}))[J.k(w)] = { "xp": 0.0, "sparks": 0.0, "boss": (boss_at(s.realm, w).name if ((fmod(w, 10.0)) == 0.0) else ""), "spoil": false }
		if (fmod(w, 10.0)) == 0.0:
			var b: Dictionary = boss_at(s.realm, w)
			boss = true
			while (s.sp.cfg != null) and (s.sp.eliteDue <= ((w - s.start) + 1.0)):
				s.sp.eliteDue += Num.N.spoilEvery  # a boss pays its own pick: its wave's elite turn passes
			for i in int(ceilf((b.get("n") if b.get("n") != null else 1.0))):
				var m := _big(s, w, i, b)
				m.boss = b.name
				m.hp *= 1.0 - Omens.hurt_before(s, w, i)
				if b.get("shatter"):
					m.shatter = b.get("shatter")
				m.skillT = m.spawnAt + 12.0
				s.queue.append(m)
				count += 1.0
			s.fx.append({ "e": "boss", "name": b.name })
			if REALM_BOSS.has(b.name):
				s.led["f:ko"] = 0.0
		if Omens.strolls(s, w):
			var b := boss_at(s.realm, w + Omens.EARLY)
			for i in int(J.nn(b.get("n"), 1.0)):
				var m := _big(s, w + Omens.EARLY, i, b)
				m.merge({ "wave": w, "atk": 0.0, "stroll": b.name, "ox": float(i) }, true)
				s.queue.append(m)
				count += 1.0
	s.batch = { "start": t0, "size": size, "spawned": 0.0, "total": count, "killed": 0.0, "half": null, "boss": boss }
	s.fx.append({ "e": "wave", "wave": s.wave, "batch": size })
	s.best = maxf(s.best, s.wave)


## The boss of wave w, the i-th of them, halfway through the wave that comes now.
static func _big(s: Dictionary, w: float, i: int, b: Dictionary) -> Dictionary:
	var m: Dictionary = mob(s, w, ((s.t + (Num.N.spawnWindow * 0.5)) + (i * 0.8)))
	m["max"] = (m["max"] * b.hp) * (1.2 if has_line(s, "Stormborn") else 1.0) * (Omens.GRAND if Omens.on(s, "sneak") else 1.0)
	m.hp = m["max"]
	m.atk = m.atk * Num.N.bossAtk
	m.swift = J.t(b.get("swift"))
	m.armoured = J.t(b.get("armoured"))
	return m


static func mob(s: Dictionary, w: float, at: float) -> Dictionary:
	# realms: ×4 health and ×2 wall damage per step; Long Memory (bloodline): waves 1-10 half health, later +10%
	var lm: float = (0.5 if (w <= 10.0) else 1.1) if has_line(s, "Long Memory") else 1.0
	var hp: float = (Num.mob_hp(w) * J.pw(Num.N.realmHp, s.realm)) * lm
	var atk: float = Num.mob_atk(w) * J.pw(Num.N.realmAtk, s.realm)
	var paths: float = RealmMap.map_of(s.realm).paths.size()
	var e := {
		"y": Num.N.lane,
		"x": (0.1 + (s.r.next() * 0.8)),
		"path": (s.r.pick(paths) if (paths > 1.0) else 0.0),
		"hp": hp,
		"max": hp,
		"atk": atk,
		"wave": w,
		"swift": false,
		"armoured": false,
		"spawnAt": at,
		"dead": false,
		"st": { "soak": [], "drag": [], "undertow": [], "stun": [], "burn": [], "scorch": [], "cinder": [], "thorns": [], "seeded": [] },
		"moated": false,
		"blocked": false,
		"soaked": false,
	}
	if s.get("omen"): Omens.harden(s, e)
	return e


## How fast each kind of enemy walks, beside being Swift or slowed. The web game had one pace for all; its recordings are
## replayed with `one_pace` on.
const GAIT := { "vae:mob": 0.96, "vae:swift": 1.06, "vae:arm": 0.88, "vae:ranged": 1.02, "vul:mob": 1.0, "vul:swift": 1.08, "vul:arm": 0.86, "vul:ranged": 0.95, "vul:shatter": 1.06, "vul:shard": 1.15,
	"thm:mob": 0.95, "thm:swift": 1.1, "thm:arm": 0.86, "thm:ranged": 0.98, "thm:burrow": 1.05,
	"cld:mob": 0.94, "cld:swift": 1.08, "cld:arm": 0.84, "cld:ranged": 0.96, "cld:roped": 0.98 }
static var one_pace := false


## An enemy's own pace: its kind's, and up to 6% more or less for each of them. Bosses keep theirs.
static func gait(e: Dictionary) -> float:
	var hurry: float = e.get("hurry", 1.0)
	if one_pace or e.get("boss"): return hurry
	if e.get("rope"): return hurry * GAIT["cld:roped"]  # those on one rope keep pace
	return hurry * GAIT.get(e.get("foe"), 1.0) * (0.9 if e.get("elite") else 1.0) * (0.94 + 0.12 * fmod(e.id * 0.618034, 1.0))


## Where an enemy will be after `dt` seconds if it goes on as it went a moment ago.
static func ahead(e: Dictionary, dt: float) -> Dictionary:
	return e if one_pace else J.mix([e, { "y": maxf(0.0, e.y - e.get("v", 0.0) * dt) }])


## Whether a ranged enemy with a turret in reach stands and shoots. It walks on for a while when nothing has hit it for
## N.rangedUnhit seconds or it has stood for N.rangedStand, so no wave can stand still forever.
static func stands(s: Dictionary, e: Dictionary) -> bool:
	if s.t < e.get("goOn", 0.0): return false
	if s.t - e.get("stoodAt", -9.0) > 0.5: e.stand = { "from": s.t, "hit": s.t, "hp": e.hp }
	e.stoodAt = s.t
	var st: Dictionary = e.stand
	if e.hp < st.hp: st.hit = s.t
	st.hp = e.hp
	if s.t - st.hit < Num.N.rangedUnhit and s.t - st.from < Num.N.rangedStand: return true
	e.goOn = s.t + Num.N.rangedGoOn
	return false


## Enemies walk around each other: one that comes up behind a slower or standing one moves to the freer side of the road.
## Nothing ever stops for the enemy in front; without room it passes through.
static func _walk_around(s: Dictionary, dt: float) -> void:
	for e in s.enemies:
		if e.dead or e.spawnAt > s.t or e.get("boss") or e.get("v", 0.0) <= 0.0: continue
		var push := 0.0
		for o in s.enemies:
			if o.dead or o.spawnAt > s.t or is_same(o, e) or J.nn(o.get("path"), 0.0) != J.nn(e.get("path"), 0.0): continue
			var up: float = e.y - o.y
			if up < -1.0 or up > 6.0 or o.get("v", 0.0) >= e.v: continue
			var side: float = e.x - (0.5 if o.get("boss") else o.x)
			if absf(side) >= 0.4: continue
			push += (1.0 if side > 0.0 or (side == 0.0 and int(e.id) % 2 == 0) else -1.0) * (0.4 - absf(side))
		if push == 0.0: continue
		if (push < 0.0 and e.x < 0.05) or (push > 0.0 and e.x > 0.95): push = -push  # at the edge: the other way round
		e.x = clampf(e.x + signf(push) * dt * 0.5, 0.0, 1.0)


static func _watch_walk(s: Dictionary, dt: float) -> void:
	if one_pace: return
	_walk_around(s, dt)
	for e in s.enemies:
		if e.dead or e.spawnAt > s.t: continue
		e.v = clampf((e.get("wasY", e.y) - e.y) / dt, -Num.N.enemySpeed * 3.0 if Omens.cold(s) else 0.0, Num.N.enemySpeed * 3.0)
		e.wasY = e.y


static func field_clear(s: Dictionary) -> bool:
	return (not s.queue.size()) and (not s.enemies.any(func(e): return (not e.dead)))


## What is still to be fought of the waves on the road: 1 for each enemy at full health, 5 for a boss. An enemy that splits
## counts what comes out of it too.
static func road_left(s: Dictionary) -> float:
	var left := 0.0
	for list in [s.enemies, s.queue]:
		for e in list:
			if e.dead or e.get("stroll"): continue
			var size := 5.0 if e.get("boss") else (0.3 if e.get("shard") else 1.0)
			left += size * Omens.left(s, e)
			if e.get("shatter"): left += 0.3 * ceilf(e.shatter)
	return left


## How much of the waves on the road is done, 0 to 1.
static func road_done(s: Dictionary) -> float:
	if field_clear(s): return 1.0 if s.wave > 0.0 else 0.0
	var all := 0.0
	for k in J.nn(s.get("road"), {}): all += s.road[k]
	return clampf(1.0 - road_left(s) / all, 0.0, 0.99) if all > 0.0 else 0.0


## The boss an enemy is, or will be when it comes back to fight (Sneak Preview): "" for all others.
static func big(e: Dictionary) -> String:
	return J.orr(e.get("boss"), e.get("stroll", ""))


## The highest wave whose enemies are all gone.
static func cleared_wave(s: Dictionary) -> float:
	var lo: float = s.wave + 1.0
	for e in s.enemies:
		if (not e.dead) and (e.wave < lo):
			lo = e.wave
	for e in s.queue:
		if e.wave < lo:
			lo = e.wave
	return lo - 1.0


static func boss_alive(s: Dictionary) -> bool:
	return s.enemies.any(func(e): return e.get("boss") and (not e.dead)) or s.queue.any(func(e): return J.t(e.get("boss")))


## Cards the next call draws (Bell Rope included).
static func call_draws(s: Dictionary) -> float:
	return (Num.N.drawPerWave + s.eff.drawPerWave) + (1.0 if s.eff.drawEvery and ((fmod((s.sp.calls + 1.0), s.eff.drawEvery)) == 0.0) else 0.0)


## Hand limit: how many cards must be discarded (salvaged, for the usual mana) before the next wave can be called.
static func over_hand(s: Dictionary) -> float:
	return maxf(0.0, ((s.hand.size() + call_draws(s)) - s.handMax))


## The bot's discard: salvage the longest-held cards until the next call fits.
static func trim_hand(s: Dictionary) -> void:
	# at most one pass over the hand: a Swell's draw (Stormglass) can refill it as fast as it is trimmed
	var guard: float = s.hand.size() + 4.0
	while ((over_hand(s) > 0.0) and s.hand.size()) and (guard > 0.0):
		var o: float = 0.0
		var arr34_ = s.hand
		for i in arr34_.size():
			var c = arr34_[i]
			if (c.get("held") if c.get("held") != null else 0.0) > (s.hand[o].get("held") if s.hand[o].get("held") != null else 0.0):
				o = i
		if not salvage(s, o):
			break
		guard -= 1.0


## Call the next wave: it spawns now, and you get mana and cards. Calls can stack, but never past a living boss.
static func call_wave(s: Dictionary) -> bool:
	if Imbue.waiting(s) and not s.over: Imbue.auto(s)
	if (s.over or boss_alive(s)) or (over_hand(s) > 0.0):
		return false
	var size: float = next_call_size(s)
	judge_skip(s)
	var early: bool = (not field_clear(s)) and (s.wave > 0.0)
	if (s.fort.hp < (s.fort["max"] * 0.1)) and (s.wave > 0.0):
		Ledger.note(s.led, "low")
	Ledger.note(s.led, "w")
	if size > 1.0:
		Ledger.note(s.led, "wk", (size - 1.0))
	Ledger.top(s.led, "mx:aff", s.aff)
	if s.has("ahead"):  # what is left over of a head start's mana counts as Affinity, like all mana over the limit
		s.ahead.draws = 0.0
		var over: float = maxf(0.0, s.mana - s.manaMax)
		s.mana -= over
		gain_mana(s, over)
	if size > 1.0:
		var from: float = s.wave + 1.0
		var to: float = (s.wave + size) - 1.0
		for w in range(int(from), int(floorf(to)) + 1):
			var n: float = Num.mobs_in(w)
			s.xp += n * kill_xp(s, w, false)
			s.embers += n * kill_embers(s, w, false)
			s.kills += n
			# a skipped boss's Spoils wait in the queue
			if (fmod(w, 10.0)) == 0.0:
				var b: float = J.nn(boss_at(s.realm, w).get("n"), 1.0)
				s.xp += b * kill_xp(s, w, true)
				s.embers += b * kill_embers(s, w, true)
				s.kills += b
				Spoils.offer_spoils(s, "boss", w, boss_at(s.realm, w).name)
		s.skipped += size - 1.0
		s.wave = to
		Ledger.top(s.led, "mx:wave", to)
		s.fx.append({ "e": "skip", "from": from, "to": (to + 1.0) })
	s.skipHurt = false
	var dare: bool = s.sp.dareOn and ((fmod((s.wave + 1.0), 10.0)) != 0.0)
	s.sp.dareOn = false
	if not one_pace:  # the recordings of the web game know no such count
		if early:  # waves that are done leave the count when the next one comes
			s.road = J.dflt(s, "road", {})
			for k in s.road.keys(): if not J.nn(s.get("wg"), {}).has(k): s.road.erase(k)
		else: s.road = {}
	var before := road_left(s)
	spawn_batch(s, 1.0)
	Ledger.top(s.led, "mx:wave", s.wave)
	if dare:
		dare_wave(s)
	if not one_pace: s.road[J.k(s.wave)] = road_left(s) - before
	s.sp.calls += 1.0
	s.chain = 0.0
	s.ownHedge = null
	s.gauge = null
	if s.get("omen"): Omens.called(s)
	s.lasting = s.lasting.filter(func(l): return (l.until >= s.wave))
	s.fires = s.fires.filter(func(f): return (f.w >= s.wave))
	s.walk = s.walk.filter(func(w): return ((w.to >= s.wave) and (not (w.get("until") and (w.get("until") < s.t)))))
	# Ripen: +1 a wave in hand
	for h in s.hand:
		h.held = (h.get("held") if h.get("held") != null else 0.0) + 1.0
		if ripens(s, h):
			h.rip = (h.get("rip") if h.get("rip") != null else 0.0) + 1.0
	for tu in s.slots:
		if tu != null:
			s.turretManaWaves += tu.paid
	# Wellspring (skill): +1 mana per call; Hoarder (skill): +1 card per call but 1 less mana
	gain_mana(s, Omens.wage(s, Num.N.manaPerWave + s.eff.manaPerWave))
	for i in int(ceilf(Num.N.drawPerWave + s.eff.drawPerWave)):
		draw_one(s)
	if s.eff.drawEvery and ((fmod(s.sp.calls, s.eff.drawEvery)) == 0.0):
		draw_one(s)  # Old Bell Rope (heirloom)
	if early and s.eff.earlyMana:
		gain_mana(s, s.eff.earlyMana)  # War Drum (heirloom)
	# Fallow Field
	if s.fallow:
		var n: float = s.fallow
		s.fallow = 0.0
		for i in int(ceilf(n)):
			var d = draw_one(s)
			if d != null:
				d.ripen = true
				d.rip = (d.get("rip") if d.get("rip") != null else 0.0) + 2.0
	Imbue.called(s)
	if s.eff.randFree and s.hand.size():
		s.hand[s.r.pick(s.hand.size())].disc += 99.0  # Bone Dice (heirloom)
	if s.eff.freeEvery and ((fmod(s.wave, s.eff.freeEvery)) == 0.0):
		for h in s.hand:
			h.disc += 99.0  # Sunken Crown (heirloom)
	s.clearT = 0.0
	Landless.called(s, early)
	hero_wave(s)
	earth_wave(s)
	on_each_wave(s)
	refill_plans(s)
	traps_age(s)
	return true


## Before the first wave: go straight to wave `to`. The castle gets mana at once and a new card for each one it plays, to build
## with, and the spoils of the skipped waves. Their XP and Sparks come with the waves it clears (pay_ahead), so starting
## castles over and over pays nothing.
static func skip_ahead(s: Dictionary, to: float) -> bool:
	if s.over or s.wave > 0.0 or to < 2.0: return false
	if fmod(to, 10.0) == 0.0: to -= 1.0  # never straight into a boss
	s.ahead = { "to": to, "paid": 0.0, "draws": ahead_draws(to) }
	s.mana += ahead_mana(to)
	s.wave = to - 1.0
	s.best = s.wave
	s.sp.eliteDue += Num.N.spoilEvery * ahead_spoils(s, to).size()
	Imbue.begin(s, to)
	s.fx.append({ "e": "skip", "from": 1.0, "to": to })
	return true


## The spoils of the waves that a start at wave `to` skips: [what gave it, wave, boss].
static func ahead_spoils(s: Dictionary, to: float) -> Array:
	var out := []
	var due: float = s.sp.eliteDue
	if fmod(to, 10.0) == 0.0: to -= 1.0
	for w in range(1, int(to)):
		var boss: bool = fmod(w, 10.0) == 0.0
		if not boss and (s.sp.cfg == null or Num.N.spoilEvery <= 0.0 or w - s.start + 1.0 < due): continue
		due += Num.N.spoilEvery
		out.append(["boss", w, boss_at(s.realm, w).name] if boss else ["wave", w, ""])
	return out


## A castle that skipped waves is still building: its Traps are ready at once.
static func building_ahead(s: Dictionary) -> bool:
	return s.has("ahead") and s.sp.calls == 0.0


## While it builds, each card played brings the next one from the deck that is not a spell: there is nothing to cast at yet.
static func _draw_to_build(s: Dictionary) -> void:
	if s.sp.get("imbued") and s.hand.size() + call_draws(s) >= s.handMax: return  # the imbued card takes a place
	for i in range(s.deck.size() - 1, -1, -1):
		if J.g(Cards.CARD.get(s.deck[i].name), "type") == "Spell" or s.hand.size() >= s.handMax: continue
		s.hand.append(s.deck.pop_at(i))
		s.ahead.draws -= 1.0
		return


static func ahead_mana(to: float) -> float:
	return minf(to * Num.N.manaPerWave, Num.N.aheadMana)


static func ahead_draws(to: float) -> float:
	return minf(to, Num.N.aheadDraws)


## A cleared wave also pays for the next waves that were skipped. Gives what it paid.
static func pay_ahead(s: Dictionary) -> Dictionary:
	var out := { "xp": 0.0, "sparks": 0.0 }
	if not s.has("ahead"): return out
	for i in int(Num.N.aheadPays):
		var w: float = s.ahead.paid + 1.0
		if w >= s.ahead.to: break
		s.ahead.paid = w
		var foes: float = Num.mobs_in(w)
		out.xp += foes * kill_xp(s, w, false)
		out.sparks += foes * kill_embers(s, w, false)
		if fmod(w, 10.0) == 0.0:
			var many: float = J.nn(boss_at(s.realm, w).get("n"), 1.0)
			out.xp += many * kill_xp(s, w, true)
			out.sparks += many * kill_embers(s, w, true)
	s.xp += out.xp
	s.embers += out.sparks
	return out


## The Dare (Spoils): this wave is elite, mobs +100% health and one trait; clearing it offers a pick.
static func dare_wave(s: Dictionary) -> void:
	var trait_: float = s.r.pick(3.0)
	for m in s.queue:
		if (m.wave == s.wave) and (not m.get("boss")) and not m.get("stroll"):
			m["max"] = m["max"] * 2.0
			m.hp = m["max"]
			if trait_ == 0.0:
				m.swift = true
			elif trait_ == 1.0:
				m.armoured = true
			else:
				m.ranged = true
	s.sp.dareWave = s.wave
	s.sp.dareNext = s.wave + 5.0
	s.fx.append({ "e": "say", "title": "The Dare", "text": "This wave is elite: enemies have double health and one trait. Clear the wave to choose a spoil." })


## A knocked-out hero sits out the wave it fell in and comes back at full health when the next wave is called.
static func hero_wave(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	Heroes.wave(s)
	if (not h.on) or (h.out <= 0.0):
		return
	if (J.pre(h, "out", -1.0)) <= 0.0:
		h.homeUntil = -1.0
		h.hp = h["max"]
		s.fx.append({ "e": "hero", "what": "back" })


## "Each wave" effects fire once per called wave.
static func on_each_wave(s: Dictionary) -> void:
	var aff: float = s.aff
	var kept: float = s.fort.shield
	for t in s.slots:
		if t != null:
			preheat(s, t)
	for it35_ in forts(s):
		var f = J.at(it35_, 0)
		if gear_fx(s, f).any(func(q): return J.t(q.get("heatStart"))):
			f.heat = 1.0
	if not one_pace: Frost.on_wave(s)
	for t in s.slots:
		if t != null and t.get("sowAt") == null: evo_wave(s, t)
	for it36_ in forts(s):
		var f = J.at(it36_, 0)
		if not trap_on(f):
			continue
		var fx = fx_of(s, f.card.name)
		if J.g(fx, "k") != "fort":
			continue
		if fx.get("bastion"):
			s.fort.shield = maxf(s.fort.shield, (((s.fort["max"] * (fx.get("bastionPct") if fx.get("bastionPct") != null else 0.04)) * aff) * f_pow(s, f)))
		if fx.get("moatUndertow"):
			f.t = 0.0  # arms the moat's Undertow for this wave
		if fx.get("quarry"):
			# Quarry Wall (rank 3: unbroken Shield adds to it)
			s.fort.shield = maxf(s.fort.shield, (((s.fort["max"] * fx.get("quarry")) * f_pow(s, f)) + minf(kept, (s.fort["max"] * (fx.get("shieldKeep") if fx.get("shieldKeep") != null else 0.0)))))
		evo_wave(s, f)
		if fx.get("tithe"):
			gain_affinity(s, J.rnd(fx.get("tithe") * growing(s) * (1.0 if one_pace else lvl_mult(s, f.lvl))))  # Tithe Barn: +Affinity for every card of yours that Grows
	s.trapsArmed = true
	for it37_ in forts(s):
		var f = J.at(it37_, 0)
		f.armed = true


## Distance from the hero, in lane units (x is scaled to the lane's width).
static func near(s: Dictionary, e: Dictionary, r: float) -> bool:
	return RealmMap.gap(ep(s, e), s.hero, Num.N.laneWidth) <= r


# ---------------- the tick ----------------
static func step(s: Dictionary, dt = null) -> void:
	if dt == null: dt = Num.N.tick
	if s.over:
		return
	s.t += dt
	# waves are only ever called by the player: nothing here calls one
	if field_clear(s):
		s.clearT += dt
	else:
		s.clearT = 0.0
	if s.sp.get("owed") and s.sp.picks.is_empty():  # from saves of when a skip gave its spoils one after another
		var won: Array = s.sp.owed.pop_front()
		var p = Spoils.offer_spoils(s, won[0], won[1], won[2])
		if p != null: p.early = true
	if s.get("wg") != null:
		for k in J.keys(s.get("wg")):
			var w: float = J.num(k)
			if (not s.enemies.any(func(e): return ((not e.dead) and (e.wave == w)))) and (not s.queue.any(func(e): return (e.wave == w))):
				var g = s.get("wg").get(J.k(w))
				s.get("wg").erase(J.k(w))
				for won in s.sp.get("won", []):
					if won[1] == w and Spoils.offer_spoils(s, won[0], w, won[2]) != null: g.spoil = true
				if s.sp.get("won"): s.sp.won = s.sp.won.filter(func(x): return x[1] != w)
				var more := pay_ahead(s)
				g.xp += more.xp
				g.sparks += more.sparks
				s.fx.append(J.mix([{ "e": "cleared", "wave": w }, g]))
	# spawn
	if s.queue.size():
		var due: Array = s.queue.filter(func(q): return (q.spawnAt <= s.t))
		if due.size():
			s.queue = s.queue.filter(func(q): return (q.spawnAt > s.t))
			for q in due:
				var e: Dictionary = J.mix([q, { "id": J.post(s, "eid", 1.0), "foe": Ledger.foe_id(s.realm, q) }])
				if not one_pace: e.x = 0.1 + 0.8 * fmod(e.id * 0.618034, 1.0)  # those who follow each other walk in different lanes, so a group fills the road
				s.enemies.append(e)
				if e.get("boss"):
					for k in J.keys(s.eff.bossEnter):
						apply(s, e, k, s.eff.bossEnter.get(k), -20.0)
				walk_in(s, e)
	var l_: Array = alive(s)
	# forts that work around their pad, every copy of each: Watch Fires (Swift enemies near one slow down), Moats and Fire
	# Trenches (zones: an enemy passing close gets Dragged and Soaked, or Burned), walls (rubble)
	# type FortFx = { watchFire?: true; watchReach?: number; moat?: true; moatAt?: number; moatUndertow?: true; trench?: true };
	var around: Array = J.flat(at_work(s).map(func(p0_):
		var f = J.at(p0_, 0)
		var i = J.at(p0_, 1)
		return [{ "f": f, "fx": fx_of(s, f.card.name), "p": pad_at(s, i), "g": gear_of(s, f) }] if trap_on(f) else []
	))
	var watches: Array = around.filter(func(a): return J.t(a.fx.get("watchFire")))
	var moats: Array = around.filter(func(a): return a.fx.get("moat") or a.fx.get("bank") or a.fx.get("barrow") or a.fx.get("zone") or a.fx.get("cairn"))
	var trenches: Array = around.filter(func(a): return J.t(a.fx.get("trench")))
	var pulls: Array = forts(s).filter(func(p): return trap_on(p[0]) and Imbue.on_has(s, p[0], "drag")).map(func(p): return [p[0], pad_at(s, p[1])])
	var walls: Array = around.filter(func(a): return WALLS.has(a.f.card.name)).map(func(a): return J.mix([a, { "crowd": ((sign_of(s, a.f.card.name) == "crowd") and (l_.filter(func(e): return (RealmMap.gap(ep(s, e), a.p, Num.N.laneWidth) <= Num.N.rubbleReach)).size() >= Num.N.crowdAt)) }]))
	var pads: Array = J.mapi(s.slots, func(_u, i: float): return pad_at(s, i))
	var brask: bool = s.heroId == "brask"
	var hero_up: bool = (s.hero.on and (s.hero.homeUntil < s.t)) and (not brask if one_pace else Heroes.HOLDS.has(s.heroId))
	var hold: float = Num.N.heroBlock if one_pace else Heroes.holds(s)
	Omens.tick(s, dt)
	var cold := Omens.cold(s)
	boss_skills(s)
	status_ticks(s, dt)
	if not one_pace: Frost.tick(s, dt)
	var ice: Array = [] if one_pace else Frost.walls(s)
	road_spells(s, dt)
	# Lookout Post: Burrowing enemies within its range come up
	for a in around:
		if a.fx.get("lookout"):
			for e in l_:
				if under(s, e) and (RealmMap.gap(ep(s, e), a.p, Num.N.laneWidth) <= look_reach(a.fx)):
					surface(s, e)
	# Coulter the Ploughman's furrow: enemies just behind him walk faster
	var coulter = J.find(l_, func(e): return (e.get("boss") == "Coulter the Ploughman"))
	# move
	var held: float = 0.0
	for e in J.sort(l_, func(a, b): return (a.y - b.y)):
		if e.dead:
			continue  # Burn or a boss skill killed it this tick
		var pe: Dictionary = ep(s, e)
		# Burrowing: under the road it only walks (nothing on the road touches it)
		if Omens.down(s, e): continue
		if e.get("gone"):
			e.y -= Num.N.enemySpeed * Omens.RUNS * dt
			if e.y <= 0.0: Omens.walked_past(s, e)
			continue
		if under(s, e):
			if cold:
				Omens.back_off(s, e, dt)
				continue
			e.blocked = false
			e.tgt = null
			if e.get("down") != null: continue
			e.y = maxf(0.0, (e.y - ((Num.N.enemySpeed * drag_slow(stacks(s, e, "drag")) * gait(e)) * dt)))
			continue
		# thorn patches: Drag 1, Thorns and damage while an enemy walks through (they grow each wave); the Gleaners eat them, and Seeds
		if e.get("boss") == "The Gleaners":
			var n: float = s.patches.size()
			s.patches = s.patches.filter(func(p): return (RealmMap.gap(pe, p, Num.N.laneWidth) > Num.N.patchR))
			if s.patches.size() < n:
				Ledger.note(s.led, "f:glean")
			var arr38_ = s.slots
			for i in arr38_.size():
				var t = arr38_[i]
				if ((t != null) and (t.get("sowAt") != null)) and (RealmMap.gap(pe, pads[i], Num.N.laneWidth) <= (Num.N.bossContact * 2.0)):
					Ledger.note(s.led, "f:glean")
					fall_pad(s, i)
		for p in s.patches:
			if RealmMap.gap(pe, p, Num.N.laneWidth) <= Num.N.patchR:
				apply_on(s, e, { "drag": 1.0, "thorns": maxf(1.0, J.rnd(gm(p.grow))) }, p.uid, 1.0)
				var was: String = s.src
				s.src = "fort"
				damage(s, e, ((Num.N.patchDps * gm(p.grow)) * dt))
				s.src = was
		if e.dead:
			continue
		for it39_ in moats:
			var moat = it39_.get("f")
			var moat_fx = it39_.get("fx")
			var moat_p = it39_.get("p")
			var g = it39_.get("g")
			if RealmMap.gap(pe, moat_p, Num.N.laneWidth) <= trap_reach_of(s, moat):
				var h: Dictionary = fort_hits(s, moat)
				zone_under(s, moat, e, g)
				# Swift: Drag ×2 (Trap bonus)
				apply_on(s, e, (J.mix([h.on, { "drag": (h.on.get("drag") * Num.N.trapBonus) }]) if e.swift and h.on.get("drag") else h.on), moat.uid, 1.5)
				if ((not e.moated) and moat_fx.get("moatUndertow")) and (moat.t == 0.0):
					moat.t = 1.0
					apply(s, e, "undertow", 1.0, moat.uid)
				# the moat drowns a little
				var was: String = s.src
				s.src = "fort"
				damage(s, e, (h.dps * dt), gear_vs(s, e, g))
				s.src = was
				e.moated = true
		for it in pulls:
			if RealmMap.gap(pe, it[1], Num.N.laneWidth) <= trap_reach_of(s, it[0]): apply(s, e, "drag", 1.0, it[0].uid + 0.5, 1.5)
		# walls are rubble across the road: enemies climbing over are Dragged and take damage, but always get through
		for it40_ in walls:
			var wl = it40_.get("f")
			var wall_p = it40_.get("p")
			var crowd = it40_.get("crowd")
			var g = it40_.get("g")
			if RealmMap.gap(pe, wall_p, Num.N.laneWidth) <= trap_reach_of(s, wl):
				var h: Dictionary = fort_hits(s, wl)
				zone_under(s, wl, e, g)
				# Sinking Sand: Drag ×2 in a crowd
				apply_on(s, e, (J.mix([h.on, { "drag": (h.on.get("drag") * Num.N.trapBonus) }]) if crowd and h.on.get("drag") else h.on), wl.uid, 1.0)
				var was: String = s.src
				s.src = "fort"
				damage(s, e, (h.dps * dt), gear_vs(s, e, g))
				s.src = was
		for it41_ in trenches:
			var trench = it41_.get("f")
			var trench_p = it41_.get("p")
			var g = it41_.get("g")
			if RealmMap.gap(pe, trench_p, Num.N.laneWidth) <= trap_reach_of(s, trench):
				var h: Dictionary = fort_hits(s, trench).on
				var burn: float = h.get("burn") * (Num.N.trapBonus if e.swift else 1.0)
				if stacks(s, e, "burn") < burn:
					apply(s, e, "burn", burn, trench.uid)
				for k in J.keys(h):
					if k != "burn":
						apply(s, e, k, h.get(k), trench.uid)
				zone_under(s, trench, e, g)
		if e.dead:
			continue  # the moat or the rubble killed it: it neither walks nor strikes
		if Frost.frozen(s, e):
			strike(s, e, dt)  # Thorns go on hurting
			continue
		if cold:
			Omens.back_off(s, e, dt)
			continue
		if hero_up and held < hold and not e.get("stroll") and near(s, e, Num.N.heroHold) and e.y > 0.0:
			e.blocked = true
			held += 1.0
		elif not e.get("stroll") and Omens.held(s, e): e.blocked = true
		else:
			e.blocked = false
		if e.blocked:
			s.hero.hp -= Frost.might(s, e) * dt
			strike(s, e, dt)
			continue
		if stacks(s, e, "stun") > 0.0:
			continue
		# your own hedge (Hedge Laying): nothing on foot passes it until it breaks
		if not e.get("stroll") and ((s.ownHedge != null) and (e.y <= (s.ownHedge.y + 1.0))) and (e.y >= (s.ownHedge.y - 3.0)):
			var h: Dictionary = s.ownHedge
			e.tgt = null
			h.hp -= (Frost.might(s, e) * Num.N.towerAtk) * dt
			strike(s, e, dt)
			if h.thorns:
				apply(s, e, "thorns", h.thorns, h.uid)
			if h.hp <= 0.0:
				s.ownHedge = null
			continue
		if not one_pace and not e.get("stroll") and Heroes.hedged(s, e, dt): continue
		# ranged enemies stop to shoot the highest-Threat tower within N.rangedReach (on or off the path),
		# and stop N.rangedWallY from the walls to shoot them
		if e.get("ranged") and Omens.shot_at(s, e, dt): continue
		if e.get("ranged") and (not e.get("boss")):
			var best: float = -1.0
			var bt: float = 0.0
			var bd: float = 1000000000.0
			# lock-on: a ranged enemy keeps shooting the tower it started on until one of them falls
			var locked: float = e.get("lock") if (Num.N.rangedLock and (e.get("lock") != null)) and (J.g(J.at(s.slots, e.get("lock")), "uid") == e.get("lockUid")) else -1.0
			if locked >= 0.0:
				best = locked
			else:
				for i in pads.size():
					var th: float = threat_of(s, i)
					if not th:
						continue
					var d: float = RealmMap.gap(pe, pads[i], Num.N.laneWidth)
					if d > Num.N.rangedReach:
						continue
					if (th > bt) or ((th == bt) and (d < bd)):
						best = i
						bt = th
						bd = d
			var shoot: Callable = func(x: float, y: float):
				if s.t >= (e.get("shotT") if e.get("shotT") != null else 0.0):
					e.shotT = s.t + 1.0
					s.fx.append({ "e": "eshot", "id": e.id, "x": pe.x, "y": pe.y, "x2": x, "y2": y })
			
			# in the web game they walk on slowly while they shoot (one_pace)
			if best >= 0.0 and (Omens.star(s) or not one_pace and not stands(s, e)): best = -1.0
			if best >= 0.0:
				var p = s.slots[best]
				e.lock = best
				e.lockUid = p.uid
				hurt_turret(s, p, ((((Frost.might(s, e) * Num.N.towerAtk) * Num.N.rangedAtk) * dt) * guard_at(s, best, true)))
				strike(s, e, dt, p)
				shoot.call(pads[best].x, pads[best].y)
				if p.hp <= 0.0:
					fall_pad(s, best)
				if one_pace and stacks(s, e, "stun") == 0.0:
					e.y = maxf(Num.N.rangedWallY, (e.y - (((Num.N.enemySpeed * Num.N.rangedWalk) * drag_slow(stacks(s, e, "drag")) * gait(e)) * dt)))
				continue
			if e.y <= Num.N.rangedWallY:
				s.skipHurt = true
				var hit: float = ((Frost.might(s, e) * Num.N.rangedAtk) * dt) * s.eff.fortTaken
				if s.fort.shield > 0.0:
					var a: float = minf(s.fort.shield, hit)
					s.fort.shield -= a
					hit -= a
				s.fort.hp -= hit
				if (hit > 0.0) and (not s.led.get("f:dmg")):
					s.led["f:dmg"] = s.wave
				strike(s, e, dt)
				shoot.call(pe.x, 0.0)
				continue
		# aggro: an enemy stops to attack the highest-Threat tower it is up against (nearest on a tie). Swift enemies run past towers.
		# Forts are never attacked and never block: they only slow and hurt.
		if ((not e.swift) or e.get("boss")) and s.t >= e.get("goOn", 0.0) and not e.get("stroll") and not Omens.star(s):
			var best: float = -1.0
			var bt: float = 0.0
			var bd: float = 1000000000.0
			# enemies attack a tower only once they walk up against it
			var reach: float = Num.N.bossContact if e.get("boss") else Num.N.contact
			for i in pads.size():
				var th: float = threat_of(s, i)
				if not th:
					continue
				var d: float = RealmMap.gap(pe, pads[i], Num.N.laneWidth)
				if d > reach:
					continue
				if (th > bt) or ((th == bt) and (d < bd)):
					best = i
					bt = th
					bd = d
			e.tgt = best if (best >= 0.0) else null
		else:
			e.tgt = null
		if e.get("tgt") != null:
			var p = J.at(s.slots, e.get("tgt"))
			if not (p != null):
				e.tgt = null
				continue
			var pad_: float = e.tgt  # its own blow may knock it down, and then it has no target
			hurt_turret(s, p, (((Frost.might(s, e) * Num.N.towerAtk) * dt) * guard_at(s, pad_)))
			strike(s, e, dt, p)
			if p.hp <= 0.0:
				fall_pad(s, pad_)
			continue
		var swift: bool = (e.swift and (not watches.any(func(w): return (RealmMap.gap(ep(s, e), w.p, Num.N.laneWidth) < ((w.fx.get("watchReach") if w.fx.get("watchReach") != null else Num.N.monReach) + 5.0))))) and (not (((e.get("boss") == "Drownmother") or (e.get("boss") == "Solmara")) and (e.hp < (e["max"] * 0.66))))
		var furrow: float = 1.3 if (((coulter != null) and (not is_same(coulter, e))) and (e.y > coulter.y)) and ((e.y - coulter.y) < 20.0) else 1.0
		var sp: float = ((Num.N.enemySpeed * (Num.N.swiftMult if swift else 1.0)) * drag_slow(stacks(s, e, "drag"))) * furrow * gait(e)
		var was_2: float = e.y
		var to: float = maxf(0.0, (e.y - (sp * dt)))
		e.y = Frost.held_at(s, e, to, ice) if ice else to
		if e.y <= 0.0 and e.get("stroll"):
			Omens.walked_past(s, e)
			continue
		if e.y <= 0.0:
			s.skipHurt = true
			var hit: float = (Frost.might(s, e) * dt) * s.eff.fortTaken
			if s.fort.shield > 0.0:
				var a: float = minf(s.fort.shield, hit)
				s.fort.shield -= a
				hit -= a
				if s.fort.shield <= 0.0:
					var bastion = J.find(forts(s).map(func(p0_):
						var f = J.at(p0_, 0)
						return f
					), func(f): return trap_on(f) and fx_of(s, f.card.name).get("bastion"))
					if bastion != null:
						for x in front(s, 6.0):
							apply(s, x, "undertow", 1.0, bastion.uid)
			s.fort.hp -= hit
			if (hit > 0.0) and (not s.led.get("f:dmg")):
				s.led["f:dmg"] = s.wave
			strike(s, e, dt)
	# hero
	s.src = "hero"
	if s.hero.on and not one_pace:
		var from: int = s.fx.size()
		Heroes.tick(s, dt)
		lands(s, from)
	elif s.hero.on and brask:
		brask_tick(s, dt)
	elif s.hero.on:
		var h: Dictionary = s.hero
		# Tallis wades toward the enemy nearest the walls (inside his patrol zone), else back to his post
		if (h.homeUntil < s.t) and (h.hp > 0.0):
			# Tallis wades to the enemy nearest the walls in his zone, or to one attacking a tower
			var foes: Array = J.sort(live(s).filter(func(e): return ((e.y <= Num.N.heroZone) or (e.get("tgt") != null))), func(a, b): return (a.y - b.y))
			var goal: Dictionary = ep(s, J.at(foes, 0.0)) if J.at(foes, 0.0) != null else { "x": 0.5, "y": Num.N.heroAt }
			var dx: float = (goal.x - h.x) * Num.N.laneWidth
			var dy: float = goal.y - h.y
			var dist_2: float = J.hypot(dx, dy)
			var holding: bool = live(s).any(func(e): return e.blocked)
			if (dist_2 > 1.0) and (not holding):
				var k: float = minf(1.0, ((Num.N.heroSpeed * dt) / float(dist_2)))
				h.x += (dx * k) / float(Num.N.laneWidth)
				h.y += dy * k
		elif h.homeUntil >= s.t:
			h.x = 0.5
			h.y = Num.N.heroAt
		if (h.homeUntil < s.t) and (h.hp <= 0.0):
			note_ko(s)
			h.homeUntil = 1000000000000.0
			h.out = Num.N.heroOutWaves + (1.0 if has_line(s, "Iron Will") else 0.0)
			s.fx.append({ "e": "hero", "what": "home" })
		else:
			h.swing += dt
			if h.swing >= Num.N.heroSwing:
				h.swing = 0.0
				var any: bool = false
				var hero_drag: float = 0.45 if s.slots.any(func(tu): return J.t(J.arr(J.g(tu, "equips")).any(func(q): return J.t(fx_of(s, q.name).get("heroVsDrag"))))) else 0.0
				for e in live(s):
					if near(s, e, Num.N.heroReach):
						any = true
						damage(s, e, (((Num.N.heroDmg * s.eff.heroDmg) * (s.heroBoost if (s.heroBoostUntil > s.t) else 1.0)) * ((1.0 + hero_drag) if (stacks(s, e, "drag") > 0.0) else 1.0)))
						apply(s, e, "soak", (2.0 + s.eff.heroSoak), -1.0)
				if any:
					h.sweeps += 1.0
					s.fx.append({ "e": "hero", "what": "sweep" })
				# Lantern Wake: every 20 enemies Soaked give +1 Affinity
				while h.soaks >= 20.0:
					h.soaks -= 20.0
					gain_affinity(s, 1.0)
	s.src = "fort"
	# traps fire once per wave, when enemies come close to their pad
	if s.trapsArmed:
		for it42_ in at_work(s):
			var f = J.at(it42_, 0)
			var i = J.at(it42_, 1)
			if (not f.get("armed")) or (not trap_on(f)):
				continue
			var fx = fx_of(s, f.card.name)
			if (J.g(fx, "k") != "fort") or (not bursts(fx)):
				continue
			if fx.get("caldera") and not f.get("heap"): continue  # nothing collected yet
			var bx: float = fx.get("burrowX") if fx.get("burrowX") != null else 0.0
			var pp: Dictionary = pad_at(s, i)
			var at_walls: Array = J.sort((alive(s) if bx else live(s)).filter(func(e): return not Omens.away(s, e) and (RealmMap.gap(ep(s, e), pp, Num.N.laneWidth) <= trap_reach_of(s, f))), func(a, b): return (a.y - b.y))
			if (not at_walls.size()) or ((f.get("hot") if f.get("hot") != null else 0.0) > 0.0):
				continue
			var dug: Array = at_walls.filter(func(e): return under(s, e))
			for e in dug:
				surface(s, e)
			f.armed = false
			f.t = 0.0
			var from: int = s.fx.size()
			if not one_pace: s.fx.append({ "e": "burst", "pad": i, "ids": at_walls.map(func(e): return e.id) })
			var h: Dictionary = fort_hits(s, f)
			var sg = sign_of(s, f.card.name)
			var g: Dictionary = gear_of(s, f)
			f.shots = (f.get("shots") if f.get("shots") != null else 0.0) + 1.0
			# Iron Sights: every 4th Burst (damage() doubles a Crit)
			var crit: bool = (not (not g.critEvery)) and ((fmod(f.get("shots"), g.critEvery)) == 0.0)
			var times := 3.0 if f.get("triple") else 1.0  # Last Fuse
			f.erase("triple")
			var x: Callable = func(e): return (gear_vs(s, e, g) * ((g.critMult / 2.0) if crit else 1.0)) * times
			# Trap bonuses: Crowd Traps ×2 with N.crowdAt+ enemies within range; the rest ×2 on enemies with their sign
			var crowd_x: float = Num.N.trapBonus if (sg == "crowd") and (at_walls.size() >= Num.N.crowdAt) else 1.0
			var vs: Callable = func(e): return (Num.N.trapBonus if (sg and (sg != "crowd")) and has_sign(e, sg) else 1.0)
			if fx.get("floodgate"):
				for e in at_walls:
					damage(s, e, (h.dmg * crowd_x), x.call(e), crit)
					apply_on(s, e, h.on, f.uid)
			if not one_pace: _bite(s, J.arr(f.get("gear")), at_walls)
			if fx.get("caldera"):
				for e in at_walls:
					damage(s, e, h.dmg * f.heap, x.call(e), crit)
					apply_on(s, e, pow_on(J.nn(fx.get("burstOn"), {}), f_mult(s, f)), f.uid)
					apply_on(s, e, h.on, f.uid)
				f.heap = floorf(f.heap * J.nn(fx.get("heapKeep"), 0.0))
			if fx.get("cinderTrap"):
				for e in at_walls:
					apply_on(s, e, (pow_on(h.on, crowd_x) if (crowd_x > 1.0) else h.on), f.uid)
			# Harpoon Pit / Kiln Pit: one Burst on the toughest enemy near it
			var hit: Array = J.slice(J.sort(J.copy(at_walls), func(a, b): return (b.hp - a.hp)), 0.0, 1.0) if fx.get("single") else at_walls
			if fx.get("spikes"):
				for e in hit:
					damage(s, e, (((h.dmg * (1.0 + J.nn(fx.get("perOther"), 0.0) * (hit.size() - 1.0)) * vs.call(e)) * ((fx.get("spikesBoss") if fx.get("spikesBoss") != null else 1.0) if e.get("boss") else 1.0)) * (bx if J.has(dug, e) else 1.0)), x.call(e), crit)
					if fx.get("burstOn") != null:
						apply_on(s, e, pow_on(fx.crowdOn if fx.get("crowdOn") and hit.size() >= Num.N.crowdAt else fx.get("burstOn"), f_mult(s, f)), f.uid)
					apply_on(s, e, J.nn(fx.get("evoOn"), {}), f.uid)
					apply_on(s, e, g.on, f.uid)
				if fx.get("pump"):  # Twin Pump: once more at once, for its price
					f.armed = not f.get("again") and Frost.delve(s, fx.pump)
					f.again = f.armed
			if J.size(f.get("gear")):
				for q in f.gear:
					var nth = J.g(fx_of(s, q.name), "nth")
					if nth and fmod(f.shots, nth.every) == 0.0: for e in hit: apply_on(s, e, nth.on, f.uid)
				var lens = Frost.lens(s, f.gear)
				if lens: Frost.through(s, lens, J.copy(hit), f.shots, func(e): damage(s, e, h.dmg, x.call(e), crit))
			for e in J.slice((hit if fx.get("single") else at_walls), 0.0, g.under):
				apply(s, e, "undertow", 1.0, f.uid)  # Harpoon Rig
			lands(s, from)
	# forts with timers
	var heat: Dictionary = heat_of(s)
	for it43_ in at_work(s):
		var f = J.at(it43_, 0)
		if not trap_on(f):
			continue
		var fx = fx_of(s, f.card.name)
		if J.g(fx, "k") != "fort":
			continue
		# traps re-arm every few seconds (and when a wave is called)
		var gr = gear_of(s, f) if J.size(f.get("gear")) and bursts(fx) else null
		var hr: float = heat_rate(s, f, dt, heat.heatGain, heat.overheat, gr, func(): return false) if J.g(gr, "heat") else 1.0
		if bursts(fx) and (not f.get("armed")):
			f.t += (dt * (J.nn(J.g(gr, "rate"), 1.0))) * hr
			if f.t >= J.nn(fx.get("burstEvery"), Num.N.trapEvery) and (not fx.get("caldera") or f.get("heap")):
				f.armed = true
				f.t = 0.0
				s.trapsArmed = true
		if f.has("of"): continue  # a Linchpin copies only what a Trap does to enemies
		# a waiting discount doesn't stack (card rebalance)
		if fx.get("manaWell"):
			f.t += dt
			var every: float = (fx.get("wellEvery") if fx.get("wellEvery") != null else 20.0) / float(f_mult(s, f))
			if f.t >= every:
				f.t -= every
				if s.nextDisc < 1.0:
					s.nextDisc = 1.0
		if fx.get("regen"):
			repair(s, (fx.get("regen") * dt))
		# Signal Pyre: every 20 s your next card gets Blaze; Ember Hearth: every 20 s +1 mana, even past max (ranks: sooner, more)
		if (fx.get("signalPyre") or fx.get("hearth")) or fx.get("sunAltar"):
			f.t += dt * f_mult(s, f)
			var every: float = fx.get("every") if fx.get("every") != null else 20.0
			if f.t >= every:
				f.t -= every
				if fx.get("signalPyre"):
					s.blaze = maxf(s.blaze, 1.0)
				if fx.get("sunAltar"):
					s.stoke = maxf(s.stoke, 1.0)
					Fire.stoke(s)
				if fx.get("hearth"):
					s.mana = maxf(s.mana, minf((s.manaMax + 5.0), (s.mana + (fx.get("hearthMana") if fx.get("hearthMana") != null else 1.0))))
	# turrets
	s.src = "turret"
	_watch_walk(s, dt)
	turrets(s, dt)
	land_lobs(s)
	s.srcCard = ""
	src_uid = 0.0
	# Monsoon rain
	s.rains = s.rains.filter(func(r): return (r.until > s.t))
	for r in s.rains:
		var ts: Array = (in_area(s, r.get("at"), (r.get("r") if r.get("r") != null else 20.0)) if r.get("at") != null else front(s, r.get("front"))) if r.get("front") else live(s)
		var focus: float = maxf(1.0, ((r.get("front") - ts.size()) + 1.0)) if r.get("front") and ts.size() else 1.0
		for e in ts:
			s.src = "spell:" + r.name
			damage(s, e, (((r.dps * dt) * r["pow"]) * (focus if (is_same(e, J.at(ts, 0.0))) else 1.0)))
			if r.get("soak"):
				apply(s, e, "soak", 1.0, -2.0)
	s.src = "other"
	if not one_pace:
		_echoes(s)
		_alarm(s)
	fused_casts(s)
	triggers(s)
	# autoplay: the oldest affordable card, slowly
	if s.autoplay:
		s.autoT += dt
		if s.autoT >= (Num.N.autoplayEvery / float(s.eff.autoRate)):
			s.autoT = 0.0
			auto_play(s)
	for e in s.enemies:
		if (not e.dead) and (not (e.hp > 0.0)):
			kill(s, e)  # anything at 0 (or not a number) falls
	var arr44_ = s.slots
	for i in arr44_.size():
		var t = arr44_[i]
		if (t != null) and (t.hp <= 0.0):
			fall_pad(s, i)
	s.enemies = s.enemies.filter(func(e): return (not e.dead))
	Spoils.spoils_tick(s)
	if s.get("cantFall"): s.fort.hp = maxf(1.0, s.fort.hp)  # testers only
	if (s.fort.hp <= 0.0) and (not rise(s)) and (not Heroes.last_tide(s)):
		fall(s)


## Phoenix Rite rank 3: once a siege, when the fortress would fall, it casts itself from the deck or discard pile.
static func rise(s: Dictionary) -> bool:
	if s.get("risen"):
		return false
	for pile in [s.deck, s.discard]:
		var i: float = J.find_ix(pile, func(c): return J.t(J.g(fx_of(s, c.name), "phoenix")))
		if i < 0.0:
			continue
		var c_2 = J.splice(pile, i, 1.0, [])[0.0]
		var pow_: float = card_pow(s, c_2.name)
		var src: String = s.src
		s.risen = true
		s.fort.hp = 0.0
		c_2.disc = 0.0
		c_2["pow"] = pow_
		s.fx.append({ "e": "say", "title": c_2.name, "text": "The fortress rises again!" })
		noteplay(s, c_2.name, "spell", 0.0)
		resolve_spell(s, c_2, fx_of(s, c_2.name), 0.0, pow_, null)
		s.src = src
		return s.fort.hp > 0.0
	return false


## What new enemies walk in with: the statuses of Squall, Scarecrow and Spring Tide, and Scorching Sun's.
static func walk_in(s: Dictionary, e: Dictionary) -> void:
	var dur: float = Num.N.spellStatusS * (1.5 if s.sk.get("Tidecaller's Oath") else 1.0)
	for l in s.lasting:
		var fx = last_fx(s, l)
		var on = J.nnf(J.g(J.g(fx, "field"), "walkOn"), func(): return J.g(J.g(fx, "next"), "on"))
		if (on != null) and (e.wave >= l.from):
			apply_on(s, e, pow_on(on, l["pow"]), l.uid, dur)
	for w in s.walk:
		if ((e.wave >= w.from) and (e.wave <= w.to)) and (not (w.get("until") and (w.get("until") < s.t))):
			apply_on(s, e, w.on, w.uid, dur)


## Spells that wait on the road: Slow Match, Burn Line; and Drought, under which no Burn runs out.
static func road_spells(s: Dictionary, _dt: float) -> void:
	if last_sum(s, "burnStays"):
		for e in s.enemies:
			for b in e.st.burn:
				if b.until > s.t:
					b.until = maxf(b.until, (s.t + 0.5))
	if (not s.matches.size()) and (not s.fires.size()):
		return
	var was: Dictionary = { "src": s.src, "card": s.srcCard }
	s.matches = s.matches.filter(func(m):
		var hit: Array = in_area(s, m, m.r)
		if (hit.size() < m.at) and (not hit.any(func(e): return J.t(e.get("boss")))):
			return true
		s.src = "spell:" + m.name
		s.srcCard = m.name
		s.fx.append({ "e": "aim", "x": m.x, "y": m.y, "r": m.r })
		for e in hit:
			damage(s, e, ((m.dmg + (m.per * (s.wave - m.w))) * m["pow"]))
		return false
	)
	for f in s.fires:
		for e in live(s):
			if absf((ep(s, e).y - f.y)) <= Num.N.lineWide:
				apply_on(s, e, f.on, f.uid, Num.N.spellStatusS)
	s.src = was.src
	s.srcCard = was.card


## Reflex triggers looked for once a tick: an enemy at the walls; a boss or Elite on the road, or N.reflexCrowd enemies.
static func triggers(s: Dictionary) -> void:
	if (one_pace and s.reflexW == s.wave) or (not s.hand.size()):
		return
	var l_: Array = live(s)
	if not l_.size():
		return
	if l_.any(func(e): return (e.y <= (Num.N.rangedWallY if e.get("ranged") else 0.0))) and reflex(s, "walls"):
		return
	if (l_.size() >= Num.N.reflexCrowd) or l_.any(func(e): return e.get("boss") or e.get("elite")):
		reflex(s, "big")


## The fall: the one owner of "this siege is over". The fortress breaks, the siege-end Sparks are paid and the 'fall'
##  event goes out, once. The fortress reaching 0, the menu's Rewind and the playtest Fall all end a siege here
##  (endSiege calls it), so Rewind "works the same" as a fall (SPEC §3.2).
static func fall(s: Dictionary) -> void:
	if s.over:
		return
	s.fort.hp = 0.0
	s.over = true
	s.embers += (Num.N.ember0 * J.pw(Num.N.emberGrowth, (s.wave - 1.0))) * Num.N.siegeEndEmbers
	s.fx.append({ "e": "fall" })


## Burn hurts every second per stack (Scorch: +10% per stack), harder the longer it burns (Fire); Burn + Soak on one enemy bursts into Steam.
static func status_ticks(s: Dictionary, dt: float) -> void:
	var was: String = s.src
	s.src = "status"
	# Burn grows with Fire Affinity, as spells do
	var pact: float = 2.0 if s.sk.get("Pyromancer's Pact") else 1.0
	var al: float = alchemy(s)
	var fire: float = (1.0 + (Num.N.affDmg * s.aff)) if (s.affEl == "Fire") else 1.0
	if s.eff.dragDps:
		# Undertow Chain (heirloom)
		for e in live(s):
			var dg: float = stacks(s, e, "drag")
			if dg:
				damage(s, e, ((s.eff.dragDps * dg) * dt))
	# earth reactions: Mire (Thorns + Soak) holds an enemy fast; Briarfire (Thorns + Burn) sends its Burn to every Thorned enemy
	for e in live(s):
		if not stacks(s, e, "thorns"):
			continue
		if stacks(s, e, "soak") and (s.t >= (e.get("mireAt") if e.get("mireAt") != null else 0.0)):
			e.mireAt = s.t + Num.N.mireEvery
			apply(s, e, "stun", Num.N.mireStun, -13.0)
			Ledger.note(s.led, "rx:mire")
		var b: float = stacks(s, e, "burn")
		if b and (s.t >= (e.get("briarAt") if e.get("briarAt") != null else 0.0)):
			e.briarAt = s.t + Num.N.briarEvery
			Ledger.note(s.led, "rx:briar")
			for x in live(s):
				if ((not is_same(x, e)) and stacks(s, x, "thorns")) and (stacks(s, x, "burn") < b):
					x.briarAt = maxf((x.get("briarAt") if x.get("briarAt") != null else 0.0), (s.t + Num.N.briarEvery))
					apply(s, x, "burn", b, -12.0)
	if _calderas(s):
		for e in alive(s):
			for x in e.st.burn: if x.until <= s.t and x.until > s.t - dt: _collect(s, x.n)
	for e in live(s):
		var burn: float = stacks(s, e, "burn")
		if not burn:
			continue
		Fire.burns(s, e, dt)
		damage(s, e, Fire.heat(s, e) * ((((((Num.N.burnDps * burn) * (1.0 + (Num.N.scorchPer * stacks(s, e, "scorch")))) * pact) * al) * fire) * dt))
		var soak: float = stacks(s, e, "soak")
		if (soak and (s.t >= (e.get("steamAt") if e.get("steamAt") != null else 0.0))) and (not e.dead):
			e.steamAt = s.t + Num.N.steamEvery
			var p: Dictionary = ep(s, e)
			s.fx.append({ "e": "steam", "x": p.x, "y": p.y })
			var burst: float = (Num.N.steamPer * (burn + soak)) * al
			Ledger.note(s.led, "rx:steam")
			for x in live(s):
				if dist(s, x, e) < (10.0 * (1.0 + s.eff.steamSpread)):
					damage(s, x, burst)
			if not e.dead: _collect(s, stacks(s, e, "burn"))
			e.st.burn = []
			if not s.sk.get("Steamworks"):
				e.st.soak = []
	s.src = was


## Boss skills: Dune Dash (Sirocco and his pack), Solmara's phases and Heat Wave.
static func boss_skills(s: Dictionary) -> void:
	if (s.hedge != null) and (not alive(s).any(func(e): return (e.get("boss") == "The Hayward"))):
		s.hedge = null
	if s.realm == 3.0: Coldharrow.skills(s)
	for e in alive(s):
		if not e.get("boss"):
			continue
		if ((e.get("boss") == "Sirocco") or (e.get("boss") == "Sirocco's Pack")) and (s.t >= (e.get("skillT") if e.get("skillT") != null else 0.0)):
			e.skillT = s.t + 12.0
			if (not e.blocked) and (stacks(s, e, "stun") == 0.0):
				e.y = maxf(0.0, (e.y - (Num.N.lane / 5.0)))
		# the Tattered Man's crows: every 20 s strip 3 growth from your most-grown turret (Root Anchor: not that one)
		if (e.get("boss") == "The Tattered Man") and (s.t >= (e.get("skillT") if e.get("skillT") != null else 0.0)):
			e.skillT = s.t + 20.0
			var best = null
			for t in s.slots:
				if (((t != null) and ((t.get("grow") if t.get("grow") != null else 0.0) > 0.0)) and (not anchored(s, t))) and ((not (best != null)) or (t.get("grow") > best.get("grow"))):
					best = t
			if best != null:
				best.grow = maxf(0.0, (best.get("grow") - 3.0))
				rehp(s, best)
				Ledger.note(s.led, "f:crows")
				s.fx.append({ "e": "say", "title": "The Tattered Man", "text": ("Crows take 3 waves of growth from " + best.card.name + ".") })
		# Coulter digs under every 15 s for 4 s; the Hayward digs while above two thirds, and lays a hedge across the road every 20 s
		if (((e.get("boss") == "Coulter the Ploughman") or ((e.get("boss") == "The Hayward") and (e.hp > (e["max"] * 0.66)))) and (s.t >= (e.get("skill2") if e.get("skill2") != null else (e.spawnAt + 6.0)))) and (not e.blocked):
			e.skill2 = s.t + 15.0
			e.digUntil = s.t + 4.0
		if (e.get("boss") == "The Hayward") and (s.t >= (e.get("skillT") if e.get("skillT") != null else 0.0)):
			e.skillT = s.t + 20.0
			s.hedge = { "y": maxf(5.0, (e.y - 12.0)), "hp": (e["max"] * Num.N.hedgeHp) }
			s.fx.append({ "e": "say", "title": "The Hayward", "text": "A hedge blocks the road and takes your turrets' shots. Destroy the hedge." })
		if e.get("boss") == "Solmara":
			e.armoured = ((e.hp < (e["max"] * 0.66)) and (e.hp > (e["max"] * 0.33)))  # swift, then armoured, then just huge
			if s.t >= (e.get("skillT") if e.get("skillT") != null else 0.0):
				e.skillT = s.t + 20.0
				heat_wave(s)


## Heat Wave: your strongest turret goes back to your hand, with its copies and equips (Root Anchor: never that one).
static func heat_wave(s: Dictionary) -> void:
	var best: float = -1.0
	var val: float = -1.0
	var arr45_ = s.slots
	for i in arr45_.size():
		var t = arr45_[i]
		if ((t != null) and (not anchored(s, t))) and ((t.paid * t.lvl) > val):
			val = t.paid * t.lvl
			best = i
	var t_2 = J.at(s.slots, best)
	if not (t_2 != null):
		return
	s.slots[best] = null
	if J.g(J.at(s.back, best), "under"):
		clear_fort(s, best)
	for c in J.cat([home(J.cat([[t_2.card], t_2.copies, t_2.equips])), ([(J.mix([t_2.card, { "name": t_2.card.get("sprout"), "sprout": null }]) if t_2.card.get("sprout") else t_2.card)] if Fusion.is_fused(t_2.card.name) and not t_2.card.get("twin") else [])]):
		c.disc = 0.0
		c["pow"] = 1.0
		c.erase("stoke")
		s.hand.append(c)
	s.fx.append({ "e": "say", "title": "Heat Wave", "text": (t_2.card.name + " and its equips are back in your hand.") })


## Brask, Mad Glassblower: stays by the walls and lobs molten glass at the enemy with the most health (Burn 1).
##  Searing Focus: +10% per hit in a row on one target, up to +100%. Tempered Shot: every 5th lob ×3.
static func brask_tick(s: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	if h.homeUntil >= s.t:
		h.x = 0.5
		h.y = Num.N.braskAt
		return
	if h.hp <= 0.0:
		note_ko(s)
		h.homeUntil = 1000000000000.0
		h.out = Num.N.braskOutWaves + (1.0 if has_line(s, "Iron Will") else 0.0)
		s.fx.append({ "e": "hero", "what": "home" })
		return
	# enemies that reach him hurt him (he steps back to the walls)
	for e in live(s):
		if near(s, e, 5.0):
			h.hp -= e.atk * dt
	h.swing += dt
	if h.swing < Num.N.braskSwing:
		return
	var foes: Array = live(s).filter(func(e): return (e.y < Num.N.braskRange))
	if not foes.size():
		return
	h.swing = 0.0
	var target = J.sort(foes, func(a, b): return (b.hp - a.hp))[0.0]
	var f: Dictionary = s.heroFocus
	if f.id == target.id:
		f.n = minf(10.0, (f.n + 1.0))
	else:
		f.id = target.id
		f.n = 0.0
	f.lobs += 1.0
	var tempered: float = 3.0 if ((fmod(f.lobs, 5.0)) == 0.0) else 1.0
	var hero_drag: float = 1.45 if s.slots.any(func(tu): return J.t(J.arr(J.g(tu, "equips")).any(func(q): return J.t(fx_of(s, q.name).get("heroVsDrag"))))) and (stacks(s, target, "drag") > 0.0) else 1.0
	damage(s, target, (((((Num.N.braskDmg * (1.0 + (0.1 * f.n))) * tempered) * s.eff.heroDmg) * (s.heroBoost if (s.heroBoostUntil > s.t) else 1.0)) * hero_drag), 1.0, (tempered > 1.0))
	apply(s, target, "burn", 1.0, -4.0)
	if s.eff.heroSoak:
		apply(s, target, "soak", s.eff.heroSoak, -5.0)  # Keeper's Lamp (heirloom)
	h.sweeps += 1.0
	var p: Dictionary = ep(s, target)
	s.fx.append({ "e": "shot", "slot": -1.0, "x": p.x, "y": p.y, "big": true })


## Ember Coil rank 3: ×(1 + its bonus per Burn stack on the target, up to 5 stacks).
static func burn_x(s: Dictionary, e: Dictionary, per = null) -> float:
	if per == null: per = 0.0
	return (1.0 + (per * minf(5.0, stacks(s, e, "burn")))) if per else 1.0


## Area shots that land now: the enemy nearest the spot takes the full hit, the rest in the splash take N.splashRatio.
static func land_lobs(s: Dictionary) -> void:
	if not s.lobs.size():
		return
	var due: Array = s.lobs.filter(func(l): return (l.at <= s.t))
	if not due.size():
		return
	s.lobs = s.lobs.filter(func(l): return (l.at > s.t))
	var dry: float = last_sum(s, "vsBurning")  # Drought
	for l in due:
		s.srcCard = l.card
		src_uid = l.uid
		var at: Dictionary = { "x": l.x, "y": l.y }
		var hit: Array = J.sort(live(s).map(func(e): return [e, RealmMap.gap(ep(s, e), at, Num.N.laneWidth)]).filter(func(p0_):
			var d = J.at(p0_, 1)
			return d < l.r
		), func(a, b): return (a[1.0] - b[1.0]))
		if not one_pace: _bite(s, J.arr(J.g(J.find(s.slots, func(t): return J.g(t, "uid") == l.uid), "equips")), hit.map(func(h): return h[0]))
		var own = fx_of(s, l.card)
		var from = J.find(s.slots, func(t): return J.g(t, "uid") == l.uid)
		var lens = Frost.lens(s, from.equips) if from != null else null
		if lens: Frost.through(s, lens, (hit as Array).map(func(h): return h[0]), l.get("shots", 0.0), func(e): hit.append([e, l.r]))
		var crowd: float = 1.0 + J.nn(J.g(own, "perHit"), 0.0) * hit.size()  # Blast Crew
		var firsts: float = 0.0
		var arr47_ = hit
		for k in arr47_.size():
			var it46_ = arr47_[k]
			var e = J.at(it46_, 0)
			var m: float = (((((l.mul * ((1.0 + l.vsDrag) if (stacks(s, e, "drag") > 0.0) else 1.0)) * ((1.0 + l.vsSoak) if (stacks(s, e, "soak") > 0.0) else 1.0)) * ((1.0 + l.get("vsThorn")) if l.get("vsThorn") and (stacks(s, e, "thorns") > 0.0) else 1.0)) * burn_x(s, e, l.get("vsBurn"))) * ((1.0 + dry) if dry and (stacks(s, e, "burn") > 0.0) else 1.0)) * ((l.critMult / 2.0) if l.crit else 1.0) * crowd * (Frost.vs(s, e, own) if own else 1.0)
			damage(s, e, ((l.dmg + (l.perBurn * stacks(s, e, "burn"))) * (1.0 if (k == 0.0) else Num.N.splashRatio)), m, l.crit)
			apply_on(s, e, l.on, l.uid)
			if firsts < l.undertow:
				firsts += 1.0
				apply(s, e, "undertow", 1.0, l.uid)
		if l.get("patch"):
			add_patch(s, at, l.get("patch"))


## Lookout Post's range (rank 3: +2).
static func look_reach(fx) -> float:
	return Num.N.monReach + ((fx.get("lookR") if fx.get("lookR") != null else 0.0) * Num.N.rangeUnit)


## How fast Heat builds and how long an Overheat lasts (skills, research).
static func heat_of(s: Dictionary) -> Dictionary:
	return { "heatGain": ((Meta.research_mult(s.rs, "Forge Bellows") * (2.0 if s.sk.get("Bellows Doctrine") else 1.0)) / float(Num.N.heatS)), "overheat": ((Num.N.overheatS * ((1.0 / 3.0) if s.sk.get("Quick Fuse") else 1.0)) * (2.0 if s.sk.get("Bellows Doctrine") else 1.0)) }


# Shared numbers for every tower this tick: Banners, Watch Fires, horns and skills.
# type TowerCtx = { banner: number; watchAt: (i: number) => number; horn: number; skillRate: number; skillDmg: number; heatGain: number; overheat: number; bells: ({ bell?: true; bellBonus?: number; bellAll?: true } | null)[] };

static func tower_ctx(s: Dictionary) -> Dictionary:
	var names: Dictionary = J.set_of(J.truthy(s.slots).map(func(t): return Evo.base(t.card.name)))
	var equip_names: Dictionary = J.set_of(J.flat(s.slots.map(func(t): return (t.equips.map(func(q): return q.name) if t != null else []))))
	var banner: float = J.reduce(forts(s), 0.0, func(a: float, p1_):
		var f = J.at(p1_, 0)
		if not trap_on(f):
			return a
		var fx: Dictionary = fx_of(s, f.card.name)
		return a + (fort_hits(s, f).banner * (names.size() + (equip_names.size() if fx.get("bannerEquips") else 0.0)))
	)
	# Mother Oak: more damage for each wave of growth
	var rich: float = J.reduce(forts(s), 0.0, func(a: float, p): return a + (J.nn(fx_of(s, p[0].card.name).get("rich"), 0.0) * f_mult(s, p[0]) if trap_on(p[0]) else 0.0))
	# Watch Fire: its Neighbours (towers within its range) deal more; rank 3 has a longer range
	var watch_at: Callable = func(i: float):
		return (0.0 if not placed(s, i) else J.reduce(forts(s), 0.0, func(a: float, p1_):
			var f = J.at(p1_, 0)
			var j = J.at(p1_, 1)
			if not trap_on(f):
				return a
			var q: Dictionary = fx_of(s, f.card.name)
			var lk = q.get("lookout")
			if lk and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= look_reach(q)):
				a += (lk * f_mult(s, f))  # Lookout Post
			return (a + ((q.get("watchPct") if q.get("watchPct") != null else Num.N.watchPct) * f_mult(s, f))) if q.get("watchFire") and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= (q.get("watchReach") if q.get("watchReach") != null else Num.N.monReach)) else a
		))
	
	var alarm: float = 1.0 + (last_sum(s, "alarm") if s.get("alarmUntil", -1.0) > s.t else 0.0)
	var horn: float = Landless.beat(s) * alarm * ((s.get("hornRate") if s.get("hornRate") != null else 1.5) if (s.hornUntil > s.t) else 1.0)
	# skills: Iron Discipline and Deep Current (faster turrets), Tidecaller's Oath (weaker turrets); research: Siege Engines
	var skill_rate: float = (s.eff.towerRate * (1.5 if s.sk.get("Deep Current") and (s.aff >= 20.0) else 1.0)) * (1.5 if has_line(s, "Last Stand") and (s.fort.hp < (s.fort["max"] * 0.25)) else 1.0)
	var t48_ = heat_of(s)
	var heat_gain = t48_.get("heatGain")
	var overheat = t48_.get("overheat")
	var skill_dmg: float = s.eff.towerDmg
	var bells: Array = s.slots.map(func(t): return (fx_of(s, t.card.name) if t != null else null))
	return { "banner": banner, "rich": rich, "watchAt": watch_at, "horn": horn, "skillRate": skill_rate, "skillDmg": skill_dmg, "heatGain": heat_gain, "overheat": overheat, "bells": bells, "moored": Heroes.moored(s), "strong": Frost.strong(s) }


# type EquipFx = Extract<Fx, { k: 'equip' }>;

## What one equip adds to its tower at the power it was played with: damage share, fire-rate share and statuses (the one
##  owner: the tower's numbers sum these, the equip card's chips show them).
static func equip_adds(q: Dictionary, qp: float, stoke = null) -> Dictionary:
	if stoke == null: stoke = 1.0
	var on: Dictionary = {}
	if q.get("on") != null:
		for k in J.keys(q.get("on")):
			on[k] = J.rnd((q.get("on").get(k) * qp))
	# Sun Crystal Stoked: its Stoked bonus in place of the Stoke's ×3, times the rest of its power (rank, Temper, Blaze)
	return { "dmg": (((((q.get("stokedMult") - 1.0) * qp) / float(stoke)) if (stoke > 1.0) and q.get("stokedMult") else ((q.get("mult") - 1.0) * qp)) if q.get("mult") else 0.0), "rate": (((q.get("rate") - 1.0) * qp) if q.get("rate") else 0.0), "on": on }


## A built tower's final numbers before the enemy it hits: shot damage, fire rate, statuses, equips and Neighbours.
static func tower_calc(s: Dictionary, i: float, c = null):
	if c == null: c = tower_ctx(s)
	var tu = J.at(s.slots, i)
	if not (tu != null):
		return null
	var fx = fx_of(s, tu.card.name)
	if J.g(fx, "k") != "turret":
		return null
	var horn = c.get("horn")
	var skill_rate = c.get("skillRate")
	var skill_dmg = c.get("skillDmg")
	var bells = c.get("bells")
	var rate: float = (fx.sps * horn) * skill_rate
	var pierce: float = (fx.get("pierce") if fx.get("pierce") != null else 1.0) if (fx.hit == "pierce") else 0.0
	var vs_drag: float = 0.0
	var vs_soak: float = 0.0
	var crit_every: float = 0.0
	var crit_mult: float = 2.0
	var undertow_first: float = 0.0
	var extra_dmg: float = 1.0
	var eq_mult: float = 1.0 if tu.equips.size() else s.eff.bareTowerDmg
	var eq_add: float = 0.0
	var rate_add: float = 0.0
	var no_overheat: bool = false
	var heat_fast: float = 1.0
	var heat_top: float = 1.0
	var vs_burn: float = 0.0
	var vs_thorn: float = fx.get("vsThorned") if fx.get("vsThorned") != null else 0.0
	var on: Dictionary = pow_on(J.mix([(fx.get("on") if fx.get("on") != null else {})]), (tu.card.get("pow") if tu.card.get("pow") != null else 1.0))
	for eq in equips_of(s, i):
		var q = fx_of(s, eq.name)
		if J.g(q, "k") != "equip":
			continue
		var x2: float = 2.0 if eq.get("built") else J.nn(eq.get("part"), 1.0)  # built into a fused turret: double strength; a part of one, through a Crown Gear
		var part: float = minf(1.0, x2)
		var a: Dictionary = equip_adds(q, (eq.get("pow") if eq.get("pow") != null else 1.0), eq.get("stoke"))  # equips add up
		eq_add += a.dmg + J.nn(eq.get("bite"), 0.0) * x2  # Abyssal Harpoon: what it has gained so far
		if q.get("noOverheat"):
			no_overheat = true
		if q.get("heatFast"):
			heat_fast *= 1.0 + (q.get("heatFast") - 1.0) * part
		if q.get("heatTop"):
			heat_top = maxf(heat_top, 1.0 + (q.get("heatTop") - 1.0) * part)
		if q.get("vsBurn"):
			vs_burn += q.get("vsBurn") * x2
		rate_add += a.rate + Frost.valve(s, q) * x2
		if q.get("pierce"):
			pierce = maxf(pierce, ceilf(q.get("pierce") * x2))
		if q.get("vsDragged"):
			vs_drag += q.get("vsDragged") * x2
		if q.get("vsSoaked"):
			vs_soak += q.get("vsSoaked") * x2
		if q.get("vsThorned"):
			vs_thorn += q.get("vsThorned") * x2
		if q.get("crit4"):
			var nth: float = ceilf(J.nn(q.get("critEvery"), 4.0) / part)
			crit_every = minf(crit_every, nth) if crit_every else nth
			crit_mult = maxf(crit_mult, (q.get("critMult") if q.get("critMult") != null else 2.0))
		if q.get("undertowFirst"):
			undertow_first = maxf(undertow_first, (1.0 if (J.eq(q.get("undertowFirst"), true)) else q.get("undertowFirst")))
		for k in J.keys(a.on):
			on[k] = ((on.get(k) if on.get(k) != null else 0.0) + a.on.get(k))  # statuses add up, no cap
	eq_mult *= 1.0 + eq_add
	rate *= 1.0 + rate_add
	if Cards.has_el(tu.card.name, "Water"):
		# High Water
		for l in s.lasting:
			var wet = J.g(J.g(last_fx(s, l), "field"), "waterOn")
			if wet != null:
				for k in J.keys(wet):
					on[k] = (on.get(k) if on.get(k) != null else 0.0) + wet.get(k)
	# Neighbours: the towers within a card's own range. Tide Bell gives +25% vs Dragged to towers in its
	# range (rank 3: every turret); Undercurrent gives its bonus to towers in its host's range
	if placed(s, i):
		var arr49_ = s.slots
		for j in arr49_.size():
			var nb = arr49_[j]
			if (not (nb != null)) or (j == i):
				continue
			var b = J.at(bells, j)
			var nfx = fx_of(s, nb.card.name)
			var d: float = RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth)
			var adj: bool = (J.g(nfx, "k") == "turret") and (d <= reach_t(s, nb))
			if adj and Imbue.on_has(s, nb, "rally"): rate *= 1.0 + Imbue.RALLY
			if J.g(b, "bell") and (adj or b.get("bellAll")):
				vs_drag += b.get("bellBonus") if b.get("bellBonus") != null else 0.25
			if adj:
				for eq in nb.equips:
					var q = fx_of(s, eq.name)
					if (J.g(q, "k") == "equip") and q.get("vsDragged"):
						vs_drag += q.get("vsDragged")
	if placed(s, i):
		# Undercurrent on a Trap
		var arr50_ = s.back
		for j in arr50_.size():
			var f = arr50_[j]
			if (J.size(J.g(f, "gear")) and trap_on(f)) and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= trap_reach_of(s, f)):
				vs_drag += gear_of(s, f).vsDrag
	# Reef Turret rank 3: keeps half its bonus after Affinity is spent
	var aff: float = maxf(s.aff, (s.affMax / 2.0)) if fx.get("keepHalf") else s.aff
	# +N DPS per Affinity; All-in: DPS per mana paid
	var base: float = (fx.dmg + (((fx.get("perAff") if fx.get("perAff") != null else 0.0) * aff) / float(fx.sps))) + (((fx.get("allIn") if fx.get("allIn") != null else 0.0) * (tu.card.get("x") if tu.card.get("x") != null else 0.0)) / float(fx.sps))
	# Leviathan Tooth (heirloom): the highest-cost tower fires twice as fast, the others deal less; Rally Wine (flask)
	if (s.eff.topTowerRate != 1.0) or (s.eff.otherTowers != 1.0):
		if top_tower(s) == i:
			rate *= s.eff.topTowerRate
		else:
			extra_dmg *= s.eff.otherTowers
	if s.sp.rallyUntil > s.t:
		extra_dmg *= 1.5
	if s.get("omen"): extra_dmg *= Omens.strength(s, int(i), tu)
	if c.get("moored", -1) == i: rate *= Heroes.MOORED
	if not one_pace and s.lasting:
		rate *= 1.0 + last_sum(s, "turretRate") + (last_sum(s, "topRate") if Landless.best_turret(s) == int(i) else 0.0)
	if tu.get("snowed", -1.0) > s.t: rate *= Coldharrow.SNOWED
	if c.get("strong"): extra_dmg *= 1.0 + c.strong
	if fx.get("lode"): extra_dmg *= 1.0 + fx.lode * J.nn(tu.get("lode"), 0.0)
	if c.get("rich"): extra_dmg *= 1.0 + c.rich * J.nn(tu.get("grow"), 0.0)
	# merged levels; Grows
	var power: float = ((((((extra_dmg * Num.N.turretMult) * skill_dmg) * eq_mult) * (tu.card.get("pow") if tu.card.get("pow") != null else 1.0)) * (1.0 + (s.surge if (s.surgeWave == s.wave) else 0.0))) * (1.0 + ((s.rules.get("merge") if s.rules.get("merge") != null else 0.0) * (tu.lvl - 1.0)))) * gm(tu.get("grow"))
	var shot_dmg: float = power * base
	# Pyre Engine: +DPS per Burn stack on its target
	var per_burn: float = (((((((extra_dmg * fx.get("perBurn")) * Num.N.turretMult) * skill_dmg) * eq_mult) * (tu.card.get("pow") if tu.card.get("pow") != null else 1.0)) * lvl_mult(s, tu.lvl)) / float(fx.sps)) if fx.get("perBurn") else 0.0
	return { "tu": tu, "fx": fx, "rate": rate, "pierce": pierce, "vsDrag": vs_drag, "vsSoak": vs_soak, "vsThorn": vs_thorn, "critEvery": crit_every, "critMult": crit_mult, "undertowFirst": undertow_first, "noOverheat": no_overheat, "heatFast": heat_fast, "heatTop": heat_top, "vsBurn": vs_burn, "on": on, "power": power, "shotDmg": shot_dmg, "perBurn": per_burn, "mul": ((1.0 + c.banner) * (1.0 + c.watchAt.call(i))) }


## The tower with the highest printed cost (Leviathan Tooth).
static func top_tower(s: Dictionary) -> float:
	var best: float = -1.0
	var bc: float = -1.0
	var arr51_ = s.slots
	for i in arr51_.size():
		var t = arr51_[i]
		if not (t != null):
			continue
		var c: float = 6.0 if (J.eq(J.g(Cards.CARD.get(t.card.name), "cost"), "X")) else J.g(Cards.CARD.get(t.card.name), "cost")
		if c > bc:
			bc = c
			best = i
	return best


## What a tower deals per second to a plain enemy (no statuses, no armour), with everything that scales it.
## Expected DPS against a plain enemy: a crit every Nth shot is averaged in; status bonuses stay on their own chips.
static func crit_avg(k: Dictionary) -> float:
	return (1.0 + ((k.critMult - 1.0) / float(k.critEvery))) if k.critEvery else 1.0


static func dps_of(s: Dictionary, k) -> float:
	return ((((k.shotDmg * k.rate) * k.mul) * crit_avg(k)) * turret_mult(s)) if k != null else 0.0


static func tower_dps(s: Dictionary, i: float) -> float:
	return dps_of(s, tower_calc(s, i))


# ---------------- card and pad numbers (one model: every badge, pad face, popover, detail line and drop preview) ----------------
# A pad's numbers as the battle uses them. A tower: ⚔ DPS, reach, pierce, the statuses it inflicts, health, Threat.
#  A fort: its full duration (merged forts are rebuilt longer), seconds left and what it does (fortHits).
# type PadNums = { k: 'turret' | 'fort'; dps: number; reach: number; pierce: number; on: On; hp: number; threat: number; dur: number; left: number; dmg: number; banner: number };

static func pad_numbers(s: Dictionary, pad: float):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	if t != null:
		var k = tower_calc(s, pad)
		if not (k != null):
			return null
		return { "k": "turret", "dps": dps_of(s, k), "reach": reach_at(s, pad), "pierce": k.pierce, "on": k.on, "hp": t["max"], "threat": threat_of(s, pad), "dur": 0.0, "left": 0.0, "dmg": 0.0, "banner": 0.0 }
	if f != null:
		var h: Dictionary = fort_hits(s, f)
		return { "k": "fort", "dps": 0.0, "reach": reach_of(s, f.card.name), "pierce": 0.0, "on": h.on, "hp": 0.0, "threat": 0.0, "dur": Imbue.FOREVER if Imbue.lasts(f) else fort_dur(s, f.card.name, (f.lvl > 1.0)), "left": f.left, "dmg": h.dmg, "banner": h.banner }
	return null


## The card as it would be played now: its own power (cardPow), an All-in card with the mana it would spend, no Stoke
##  or Blaze (they show as their own markers).
static func probe(s: Dictionary, name: String) -> Dictionary:
	var c: Dictionary = { "uid": -1.0, "name": name, "disc": 0.0, "pow": card_pow(s, name) }
	c.x = x_paid(s) if is_x(c) else 0.0
	var own := Imbue.now(name)
	if own:
		c.imb = own.imb
		c["pow"] *= own.fpow
		if own.get("lv0"): c.lv0 = own.lv0
	return c


## What an imbued card's strength adds to the numbers it shows.
static func shown_x(name: String) -> float:
	return J.nn(Imbue.now(name).get("fpow"), 1.0)


## Is pad i on the map (a supposed pad off the board has no Neighbours and no Watch Fire)?
static func placed(s: Dictionary, i: float) -> bool:
	return (i >= 0.0) and (i < s.padIds.size())


## Reads a board with pad `pad` holding something else (a pad index past the last is an extra pad off the map), then
##  puts the board back: the one gateway for numbers of a pad that does not exist yet.
static func suppose(s: Dictionary, pad: float, slot, back, read: Callable):
	var extra_2: bool = pad >= s.slots.size()
	if extra_2:
		s.slots.append(null)
		s.back.append(null)
	var t = s.slots[pad]
	var f = s.back[pad]
	s.slots[pad] = slot
	s.back[pad] = back
	var out = read.call()
	s.slots[pad] = t
	s.back[pad] = f
	if extra_2:
		s.slots.pop_back()
		s.back.pop_back()
	return out


## A tower or fort card in hand, the deck or the Spoils: the numbers of the pad it makes when built now on a free pad (no
##  Neighbours or Watch Fire yet; Banners, flasks, heirlooms, Temper and rank all count). Equips and spells: null.
static func card_numbers(s: Dictionary, name: String):
	var fx = fx_of(s, name)
	var c: Dictionary = probe(s, name)
	if J.g(fx, "k") == "turret":
		return suppose(s, s.slots.size(), _as_played(s, mk_tower(s, c, 0.0), -1), null, func(): return pad_numbers(s, (s.slots.size() - 1.0)))
	if J.g(fx, "k") == "fort":
		return suppose(s, s.slots.size(), null, new_fort(s, c), func(): return pad_numbers(s, (s.slots.size() - 1.0)))
	return null


# Dragging a card onto a built pad: the pad's number now and after the drop, each in its own unit (⚔ DPS for a tower,
#  seconds left for a fort). "After" is the pad as play() would leave it (the same merge, equip and replace steps).
# type PreviewUnit = 'dps' | 'secs';

static func drop_preview(s: Dictionary, pad: float, name: String):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	var fx = fx_of(s, name)
	if (not (fx != null)) or ((not (t != null)) and (not (f != null))) or (fx.k == "equip" and Omens.on(s, "smith")):
		return null
	if (((fx.k != "turret") and (fx.k != "fort")) and (not ((t != null) and (fx.k == "equip")))) or (not fits(s, name, pad)):
		return null  # as play() refuses
	var c: Dictionary = probe(s, name)
	var on = t if t != null else f
	var same: bool = (Evo.same(on, name) and (not (not s.rules.get("merge")))) and (fx.k != "equip")
	var slot = null
	var back = null
	if fx.k == "equip":
		slot = J.mix([t, { "card": J.mix([t.card]), "equips": J.copy(t.equips) }])
		attach(s, slot, c, 0.0)
	elif same and (t != null):
		slot = J.mix([t, { "card": J.mix([t.card]), "copies": J.copy(t.copies) }])
		level_up(s, slot, c, 0.0)
		_as_played(s, slot, int(pad))
	elif same and (f != null):
		back = J.mix([f, { "card": J.mix([f.card]), "copies": J.copy(f.copies) }])
		level_up(s, back, c, 0.0)
	elif fx.k == "turret":
		slot = _as_played(s, mk_tower(s, c, 0.0), int(pad))
		slot.equips = kept_equips(s, t)
	else:
		back = new_fort(s, c)
	var head: Callable = func(n): return ([n.dps, "dps"] if (n.k == "turret") else [ceilf(n.left), "secs"])
	var t52_ = head.call(pad_numbers(s, pad))
	var now = J.at(t52_, 0)
	var now_in = J.at(t52_, 1)
	var t53_ = head.call(suppose(s, pad, slot, back, func(): return pad_numbers(s, pad)))
	var after = J.at(t53_, 0)
	var after_in = J.at(t53_, 1)
	return { "now": now, "nowIn": now_in, "after": after, "afterIn": after_in, "replace": ((not same) and (fx.k != "equip")) }


## A spell's damage per enemy hit, as it would land now (its own power, spell power, research, level, Affinity).
static func spell_hit(s: Dictionary, name: String, base: float) -> float:
	return ((((base * card_pow(s, name) * shown_x(name)) * (1.0 + (Num.N.chain * chain_for(s, name)))) * s.eff.spellDmg) * s.mult) * (1.0 + (Num.N.affDmg * s.aff))


## What a damage number written on a card is worth now (card texts show it, ui/cardtext.ts): a spell's as spellHit, a turret's
##  damage a second with its level, skills and equips (the turret on pad `pad`, else one built now).
static func text_scale(s: Dictionary, name: String, pad = null) -> float:
	if pad == null: pad = -1.0
	var fx = fx_of(s, name)
	if J.g(fx, "k") == "spell":
		return spell_hit(s, name, 1.0)
	if J.g(fx, "k") != "turret":
		return 1.0
	var read: Callable = func(i: float):
		var k = tower_calc(s, i)
		return ((((k.power * k.rate) / float(k.fx.sps)) * k.mul) * turret_mult(s)) if k != null else 1.0
	
	return read.call(pad) if (pad >= 0.0) and (J.g(J.g(J.at(s.slots, pad), "card"), "name") == name) else suppose(s, s.slots.size(), _as_played(s, mk_tower(s, probe(s, name), 0.0), -1), null, func(): return read.call((s.slots.size() - 1.0)))


## The damage a Trap's text names, as it lands now: each Burst's, or a second's on a Zone or Rubble (the Trap built on pad `pad`,
##  its growth and equips included, else one set now).
static func trap_damage(s: Dictionary, name: String, pad = null) -> float:
	if pad == null: pad = -1.0
	var built = J.at(s.back, pad) if (pad >= 0.0) else null
	var h: Dictionary = fort_hits(s, (built if (J.g(J.g(built, "card"), "name") == name) else new_fort(s, probe(s, name))))
	return (h.dmg if h.dmg else h.dps) * s.mult


## Every turret's own share of the damage formula: level, and Affinity where it counts for turrets.
static func turret_mult(s: Dictionary) -> float:
	return s.mult * (1.0 + ((0.0 if Num.N.affSpellsOnly else Num.N.affDmg) * s.aff))


## The statuses a spell puts on each enemy it hits, at its own power.
static func spell_on(s: Dictionary, name: String) -> Dictionary:
	var fx = fx_of(s, name)
	return pow_on(fx.get("on"), card_pow(s, name) * shown_x(name)) if (J.g(fx, "k") == "spell") and (fx.get("on") != null) else {}


static func turrets(s: Dictionary, dt: float) -> void:
	var c: Dictionary = tower_ctx(s)
	var heat_gain = c.get("heatGain")
	var overheat = c.get("overheat")
	var banner = c.get("banner")
	var arr54_ = s.slots
	var from: int = s.fx.size()
	for i in arr54_.size():
		lands(s, from)  # what the turret before this one did
		from = s.fx.size()
		var _u = arr54_[i]
		var k = tower_calc(s, i, c)
		if not (k != null):
			continue
		var tu = k.get("tu")
		var fx = k.get("fx")
		var pierce = k.get("pierce")
		var vs_drag = k.get("vsDrag")
		var vs_soak = k.get("vsSoak")
		var vs_thorn = k.get("vsThorn")
		var crit_every = k.get("critEvery")
		var crit_mult = k.get("critMult")
		var undertow_first = k.get("undertowFirst")
		var no_overheat = k.get("noOverheat")
		var heat_fast = k.get("heatFast")
		var vs_burn = k.get("vsBurn")
		var on = k.get("on")
		var shot_dmg = k.get("shotDmg")
		var per_burn = k.get("perBurn")
		var rate = k.get("rate")
		# Tide Bell's own pulse
		if fx.get("bell"):
			var every: float = fx.get("bellEvery") if fx.get("bellEvery") != null else 4.0
			var k_2: float = floorf(((s.t - tu.builtAt) / float(every)))
			var k_prev: float = floorf((((s.t - dt) - tu.builtAt) / float(every)))
			if k_2 > k_prev:
				for e in live(s):
					if RealmMap.gap(ep(s, e), pad_at(s, i), Num.N.laneWidth) <= reach_t(s, tu):
						apply(s, e, "drag", 2.0, tu.uid)
						if fx.get("bellOn") != null:
							apply_on(s, e, fx.get("bellOn"), tu.uid)
		if (shot_dmg <= 0.0) and (not fx.get("perBurn")):
			continue
		if tu.get("restUntil", 0.0) > s.t: continue  # Musical Chairs
		# Heat: fires up to twice as fast over 8 s of firing, then Overheats for 3 s (Heat Sink: never)
		# Heat: its own, or given by Bellows Pipe or Heat Sink (fix 2026-12-21: a card that boosts a keyword gives it)
		if (((fx.get("heat") or no_overheat) or (heat_fast > 1.0)) or tu.get("heats")) or last_sum(s, "heat"):
			var x: float = heat_rate(s, tu, dt, heat_gain, overheat, k, func(): return ((tu.get("coolW") == s.wave) or reflex(s, "heat", i)))
			if not x:
				continue
			rate *= x
		tu.cd -= dt
		if tu.cd > 0.0:
			continue
		tu.cd += 1.0 / float(rate)
		s.srcCard = tu.card.name
		src_uid = tu.uid
		# towers shoot what is in range, the enemy nearest the walls first
		var me: Dictionary = pad_at(s, i)
		var reach: float = reach_at(s, i)
		if fx.get("unburrow"):
			for e in alive(s):
				if under(s, e) and (RealmMap.gap(ep(s, e), me, Num.N.laneWidth) <= reach):
					surface(s, e)  # Harrow Engine rank 3
		var l_: Array = live(s).filter(func(e): return (RealmMap.gap(ep(s, e), me, Num.N.laneWidth) <= reach))
		if not l_.size():
			tu.cd = maxf(tu.cd, 0.0)
			continue
		if l_.size() >= 3.0:
			tu.crowdW = true  # Scythe Wheel grows twice as fast after a wave with a crowd in range
		J.sort(l_, func(a, b): return (a.y - b.y))
		if Omens.on(s, "sneak"): l_ = l_.filter(func(e): return not e.get("stroll")) + l_.filter(func(e): return e.get("stroll"))  # who harms nobody can wait
		var target = l_[0.0]
		if crit_every:
			var sw = J.find(l_, func(e): return e.swift)
			if sw != null:
				target = sw
		if equip_has(s, tu.equips, "crowdAim"): target = Frost.crowded(s, l_)
		tu.shots += 1.0
		if fx.get("nth") and fmod(tu.shots, fx.nth.every) == 0.0: on = J.mix([on, fx.nth.on])
		for q in tu.equips:
			var nth = J.g(fx_of(s, q.name), "nth")
			if nth and fmod(tu.shots, nth.every) == 0.0: on = J.mix([on, Fusion.add_on(on, nth.on)])
		var lens = Frost.lens(s, tu.equips)
		# Glasshouse
		var glass = J.find(s.lasting, func(l): return J.g(J.g(last_fx(s, l), "field"), "hotOn") != null) if ((tu.get("heat") if tu.get("heat") != null else 0.0) >= Num.N.hotAt) else null
		var hot_on = pow_on(last_fx(s, glass).get("field").get("hotOn"), glass["pow"]) if glass != null else null
		var gone: bool = false
		for q in tu.equips:
			var sc = J.g(fx_of(s, q.name), "shotCast")  # a fused equip
			if (sc != null) and ((fmod(tu.shots, sc.every)) == 0.0):
				var first: bool = tu.get("shotW") != s.wave
				tu.shotW = s.wave
				var sp0 = fx_of(s, sc.name)
				mini_(s, sc.name, (sc["pow"] * extra(s, q)), q.uid, (first and (not ((J.g(sp0, "k") == "spell") and ((sp0.get("dmg") or (sp0.get("on") != null)) or (sp0.get("rain") != null))))), ep(s, target))
				s.src = "turret"
				s.srcCard = tu.card.name
				src_uid = tu.uid
				if target.dead:
					gone = true
					break
		if gone:
			continue
		var crit: bool = (not (not crit_every)) and ((fmod(tu.shots, crit_every)) == 0.0)
		# a timed pulse (rank 3 tricks): this shot Splashes or hits several targets, with extra statuses
		var pulse = fx.get("pulse") if (fx.get("pulse") != null) and (floorf(((s.t - tu.builtAt) / float(fx.get("pulse").every))) > (tu.get("pulses") if tu.get("pulses") != null else 0.0)) else null
		if pulse != null:
			tu.pulses = (tu.get("pulses") if tu.get("pulses") != null else 0.0) + 1.0
		var wf: float = c.watchAt.call(i)
		var dry: float = last_sum(s, "vsBurning")
		var mods: Callable = func(e): return ((((((((1.0 + banner) * (1.0 + wf)) * ((1.0 + vs_drag) if (stacks(s, e, "drag") > 0.0) else 1.0)) * ((1.0 + vs_soak) if (stacks(s, e, "soak") > 0.0) else 1.0)) * ((1.0 + vs_thorn) if vs_thorn and (stacks(s, e, "thorns") > 0.0) else 1.0)) * burn_x(s, e, vs_burn)) * ((1.0 + dry) if dry and (stacks(s, e, "burn") > 0.0) else 1.0)) * ((crit_mult / 2.0) if crit else 1.0))
		var firsts: Dictionary = { "n": 0.0, "bit": one_pace }
		var hit_one: Callable = func(e, ratio: float):
			if not firsts.bit: firsts.bit = _bite(s, tu.equips, [e])
			damage(s, e, ((shot_dmg + (per_burn * stacks(s, e, "burn"))) * ratio), mods.call(e) * Frost.vs(s, e, fx), crit)
			apply_on(s, e, on, tu.uid)
			if hot_on != null:
				apply_on(s, e, hot_on, -30.0)
			if J.g(pulse, "on") != null:
				apply_on(s, e, pulse.get("on"), tu.uid)
			if firsts.n < undertow_first:
				firsts.n += 1.0
				apply(s, e, "undertow", 1.0, tu.uid)
		
		var area: String = "splash" if J.g(pulse, "splash") and (fx.hit == "single") else fx.hit
		# the Hayward's hedge: straight shots at enemies behind it hit the hedge (lobs arc over it)
		if (((s.hedge != null) and (target.y > s.hedge.y)) and (area != "splash")) and (area != "bigsplash"):
			s.hedge.hp -= ((shot_dmg * (1.0 + banner)) * (1.0 + wf)) * s.mult
			if s.hedge.hp <= 0.0:
				s.hedge = null
			s.fx.append({ "e": "shot", "slot": i, "x": target.x, "y": J.nn(J.g(s.hedge, "y"), target.y), "big": false })
			continue
		if (area != "splash") and (area != "bigsplash"):
			var tp: Dictionary = ep(s, target)
			s.fx.append({ "e": "shot", "slot": i, "x": tp.x, "y": tp.y, "id": target.id, "way": "many" if J.g(pulse, "multi") or fx.get("multi") else "line" if pierce > 0.0 else "one", "big": (((fx.hit != "single") or (shot_dmg >= 40.0)) or (not (not (pulse != null)))) })
		if J.g(pulse, "multi") or fx.get("multi"):
			var many: Array = J.slice(l_, 0.0, maxf(J.nn(J.g(pulse, "multi"), 0.0), (fx.get("multi") if fx.get("multi") != null else 0.0)))
			for e in many:
				hit_one.call(e, 1.0)
			if lens: Frost.through(s, lens, many, tu.shots, func(e): hit_one.call(e, 1.0))
		elif pierce > 0.0:
			# the bolt carries on down the path
			var line: Array = J.slice(l_.filter(func(e): return ((e.y >= target.y) and ((e.y - target.y) < 24.0))), 0.0, pierce)
			for e in line:
				hit_one.call(e, 1.0)
				if (e.armoured and (not fx.get("pierceArmour"))) and (not Fire.melts(s, e)):
					break
			if lens: Frost.through(s, lens, line, tu.shots, func(e): hit_one.call(e, 1.0))
		else:
			# Twin Quivers (heirloom)
			if (area == "splash") or (area == "bigsplash"):
				# area shots arc to the spot the target is on now and splash whatever is there when they land
				var tp: Dictionary = ep(s, target)
				var flight: float = minf(1.2, (0.35 + (RealmMap.gap(me, tp, Num.N.laneWidth) / 60.0)))
				var there := ahead(target, flight)  # the shot goes where the target will be
				tp = ep(s, there)
				var wide: float = ((16.0 if one_pace else Num.N.bigSplash) if area == "bigsplash" else (10.0 if one_pace else Num.N.splash)) * J.nn(fx.get("splashX"), 1.0)
				s.lobs.append({
					"at": (s.t + flight),
					"x": tp.x,
					"y": tp.y,
					"r": wide,
					"dmg": shot_dmg,
					"perBurn": per_burn,
					"mul": ((1.0 + banner) * (1.0 + wf)),
					"vsDrag": vs_drag,
					"vsSoak": vs_soak,
					"vsThorn": vs_thorn,
					"vsBurn": vs_burn,
					"crit": crit,
					"critMult": crit_mult,
					"on": J.mix([on, ({ "burn": ((on.get("burn") if on.get("burn") != null else 0.0) + hot_on.get("burn")) } if hot_on != null else {}), J.nn(J.g(pulse, "on"), {})]),
					"uid": tu.uid,
					"card": tu.card.name,
					"undertow": undertow_first,
					"patch": fx.get("patch"),
				})
				if not one_pace: s.lobs[-1].shots = tu.shots
				s.fx.append({ "e": "lob", "slot": i, "x": tp.x, "y": tp.y, "flight": flight, "r": wide, "path": J.nn(target.get("path"), 0.0), "left": there.y, "side": target.x, "at": s.t + flight, "big": ((area == "bigsplash") or (shot_dmg >= 40.0)) })
			else:
				hit_one.call(target, 1.0)
				if (s.eff.volleyEvery and (fx.hit == "single")) and ((fmod(tu.shots, s.eff.volleyEvery)) == 0.0):
					hit_one.call(target, 1.0)
				if lens: Frost.through(s, lens, [target], tu.shots, func(e): hit_one.call(e, 1.0))
	lands(s, from)


# ---------------- autoplay ----------------
static func auto_play(s: Dictionary) -> bool:
	for pad in Evo.waiting(s): Evo.evolve(s, pad, Evo.bot_choice(s, pad))
	# with chaining on, try spells first so they play in a row
	var order: Array = J.mapi(s.hand, func(_u, i: float): return i)
	# spells first (setups, then payoffs), so they chain
	var rank: Callable = func(i: float):
		var f = fx_of(s, s.hand[i].name)
		return 0.0 if (J.g(f, "k") != "spell") else (1.0 if f.get("vsSoaked") or (f.get("perStack") != null) else 2.0)
	
	if Num.N.chain:
		J.sort(order, func(a: float, b: float): return (rank.call(b) - rank.call(a)))
	for i in order:
		var c = s.hand[i]
		if (not can_afford(s, c)) or (is_x(c) and (s.mana < (s.manaMax - 1.0))):
			continue
		var tk: String = target_kind(c.name)
		# damage spells wait for a crowd (5+ enemies on the field) or a boss, as the spec's autoplay does
		var fx = fx_of(s, c.name)
		var dmg_spell: bool = (J.g(fx, "k") == "spell") and (not (not ((((((((fx.get("dmg") or (fx.get("rain") != null)) or fx.get("perAff")) or fx.get("horn")) or fx.get("allIn")) or fx.get("vsBurning")) or J.g(fx.get("on"), "burn")) or J.g(fx.get("on"), "thorns")) or J.g(fx.get("on"), "seeded"))))
		if (J.g(fx, "k") == "spell") and (not bot_wants(s, c, fx)):
			continue
		# earth: growth and repair want turrets; Ripe Reckoning wants a ripe hand; Fallow Field a thin hand; Patience a full one
		if ((J.g(fx, "k") == "spell") and fx.get("growAll")) and (s.slots.filter(func(t): return (t != null) and (t.get("sowAt") == null)).size() < 2.0):
			continue
		if ((J.g(fx, "k") == "spell") and fx.get("towerRepair")) and (not s.slots.any(func(t): return (t != null) and (t.hp < (t["max"] * 0.7)))):
			continue
		if (((J.g(fx, "k") == "spell") and fx.get("perRip")) and (J.reduce(s.hand, 0.0, func(a: float, h): return (a + (h.get("rip") if h.get("rip") != null else 0.0))) < 6.0)) and (not live(s).any(func(e): return J.t(e.get("boss")))):
			continue
		if ((J.g(fx, "k") == "spell") and fx.get("fallow")) and (s.hand.size() > 3.0):
			continue
		if ((J.g(fx, "k") == "spell") and fx.get("ripenHand")) and (s.hand.size() < 4.0):
			continue
		if (dmg_spell and (live(s).size() < 5.0)) and (not live(s).any(func(e): return J.t(e.get("boss")))):
			continue
		# fire: Stoke right before something worth tripling; Wildfire needs Burning enemies; Tinker needs two turrets; Phoenix Rite when it hurts
		if ((J.g(fx, "k") == "spell") and fx.get("stoke")) and ((s.stoke or ((s.mana - cost_of(s, c)) < 3.0)) or (s.hand.size() < 2.0)):
			continue
		if ((J.g(fx, "k") == "spell") and fx.get("burningOnly")) and (live(s).filter(func(e): return (stacks(s, e, "burn") > 0.0)).size() < 3.0):
			continue
		if ((J.g(fx, "k") == "spell") and fx.get("tinker")) and (J.truthy(s.slots).size() < 2.0):
			continue
		if (((J.g(fx, "k") == "spell") and fx.get("nearWalls")) and (s.fort.hp > (s.fort["max"] * 0.7))) and (live(s).filter(func(e): return (e.y < Num.N.nearWalls)).size() < 3.0):
			continue
		# payoffs wait until the front enemy carries their status (a setup card plays first), unless a boss is up
		if (J.g(fx, "k") == "spell") and (fx.get("vsSoaked") or (fx.get("perStack") != null)):
			var f = J.at(front(s, 1.0), 0.0)
			if (not (f != null)) or ((stacks(s, f, ("soak" if fx.get("vsSoaked") else fx.get("perStack").st)) == 0.0) and (not f.get("boss"))):
				continue
		# Standing Orders (skill): autoplay holds damage spells until Affinity reaches 10, unless a boss is up
		if ((s.sk.get("Standing Orders") and Cards.deals_damage(fx)) and (s.aff < 10.0)) and (not live(s).any(func(e): return J.t(e.get("boss")))):
			continue
		if (((J.g(fx, "k") == "spell") and fx.get("spendAff")) and (s.aff < 20.0)) and (not live(s).any(func(e): return J.t(e.get("boss")))):
			continue
		if (J.g(fx, "k") == "fort") and (not trap_wanted(s, c.name)):
			continue
		if fx.get("devour") and _levels(s, -1) < 4.0: continue  # The Warwolf waits for turrets worth taking down
		if fx.get("mimic") and forts(s).filter(func(p): return not is_monument(s, p[0].card.name)).size() < 2: continue
		if fx.get("crown") and s.slots.filter(func(t): return t != null and not t.equips.is_empty()).size() < 2: continue
		var target: float = -1.0
		if (((tk == "slot") or (tk == "back")) and (s.padPicks > 0.0)) and (best_pad(s, c.name) < 0.0):
			open_best_site(s, c.name)
		if tk == "slot":
			target = best_pad(s, c.name)
			if s.rules.get("merge"):
				var same: float = J.find_ixi(s.slots, func(_x, j): return levels_up(s, c.name, j))
				if same >= 0.0 and (target < 0.0 or s.slots[same].lvl < Num.N.mergeMaxLvl):  # past this level it fills the empty pads first
					target = same
			if target < 0.0:
				target = weak_pad(s, c)
			if target < 0.0:
				continue
		if tk == "turret":
			target = J.find_ixi(s.back, func(f, j): return (((f != null) and trap_on(f)) and (f.left > 2.0)) and equip_fits(s, c.name, j)) if Num.N.botTrapGear else -1.0
			if target < 0.0:
				target = J.find_ix(s.slots, func(x): return (x != null))
			if target < 0.0:
				target = J.find_ixi(s.back, func(f, j): return (f != null) and equip_fits(s, c.name, j))
			if target < 0.0:
				continue
		if tk == "back":
			target = best_pad(s, c.name)
			if s.rules.get("merge"):
				var same: float = J.find_ixi(s.back, func(_x, j): return levels_up(s, c.name, j))
				if same >= 0.0 and (target < 0.0 or s.back[same].lvl < Num.N.mergeMaxLvl):  # past this level it fills the empty pads first
					target = same
			if target < 0.0:
				target = weak_pad(s, c)
			if target < 0.0:
				continue
		if play(s, i, target):
			return true
	return false


## Is now a good time for one of the new spells (spell review, 2026-12-21)? Spells that last several waves go down before a wave walks in, answers stay in hand
##  for their trigger, searches fill a thin hand, a Fuse spell waits for a pair that gains something.
static func bot_wants(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if not castable(s, c, fx):
		return false
	var l_: Array = live(s)
	var early: bool = (not l_.size()) or (s.queue.size() > (s.batch.total / 2.0))
	var ts: float = s.slots.filter(func(t): return (t != null) and (t.get("sowAt") == null)).size()
	var big: bool = l_.any(func(e): return J.t(e.get("boss")))
	if (fx.get("next") != null) and s.lasting.any(func(l): return ((l.name == c.name) and (l.until > s.wave))):
		return false
	if fx.get("field") != null:
		var f: Dictionary = fx.get("field")
		if (not early) or s.lasting.any(func(l): return ((l.name == c.name) and (l.until > own_wave(s)))):
			return false
		if f.get("growMore") or f.get("heat"):
			return ts >= 2.0
		if f.get("waterReach"):
			return s.slots.any(func(t): return (t != null) and Cards.has_el(t.card.name, "Water"))
		if f.get("burnStays"):
			return s.slots.any(func(t): return (t != null) and Cards.has_el(t.card.name, "Fire")) or (s.affEl == "Fire")
		if f.get("relay"):
			return J.cat([s.hand, s.deck]).filter(func(h): return (J.g(fx_of(s, h.name), "k") == "spell")).size() >= 6.0
		return true
	if fx.get("fuse") != null:
		var p = auto_parts(s, c, fx)
		return (((not (not (p != null))) and (s.hand.size() < s.handMax)) and (fuse_worth(s, p[0.0], p[1.0]) >= 1.5)) and (s.mana >= (maxf(cost_n(s, p[0.0].name), cost_n(s, p[1.0].name)) - (fx.get("fuse").get("disc") if fx.get("fuse").get("disc") != null else 0.0)))
	if fx.get("mark") or fx.get("delve"): return Frost.bot_wants(s, fx)
	if fx.get("reflex"):
		return ((l_.filter(func(e): return (e.y < Num.N.nearWalls)).size() >= 3.0) if fx.get("nearWalls") else ((l_.size() >= 3.0) if fx.get("vent") else ((l_.size() >= 5.0) or big))) if (s.reflexW == s.wave) or (s.hand.size() >= (s.handMax - 1.0)) else false
	if (fx.get("match") != null) or (fx.get("line") != null):
		return (early or (l_.size() >= 4.0)) or big
	if fx.get("rot"):
		return s.back.any(func(f): return (((((f != null) and trap_on(f)) and (not f.get("under"))) and (not is_monument(s, f.card.name))) and (f.left >= 2.0)) and (f.left <= (fx.get("rot") + 1.0)))
	if fx.get("armSooner"):
		return (s.back.any(func(f): return ((f != null) and (not trap_on(f))) and (arms_in(s, f) > 1.0)) or ((l_.size() >= 4.0) and s.back.any(func(f):
			var q = fx_of(s, f.card.name) if (f != null) and trap_on(f) else null
			return ((not (not (q != null))) and (not f.get("armed"))) and (not (not ((q.get("spikes") or q.get("floodgate")) or q.get("cinderTrap"))))
		)))
	if fx.get("spare") != null:
		return (s.hand.size() <= 6.0) and ((free_pad(s) < 0.0) or (s.hand.filter(func(h): return is_part(s, h)).size() >= 2.0))
	if fx.get("gauge"):
		return s.hand.filter(func(h): return (((not is_same(h, c)) and (J.g(fx_of(s, h.name), "k") == "spell")) and (cost_of(s, h) <= maxf(1.0, (s.mana - 1.0))))).size() >= 2.0
	if fx.get("choose") != null:
		var m = J.at(fx.get("choose"), pick_mode(s, c, fx))
		return ((not (not (m != null))) and ((not m.get("stoke")) or (pick_mode(s, c, fx) >= 0.0))) and ((not (m.get("seek") != null)) or (s.hand.size() <= 6.0))
	if ((fx.get("seek") != null) or fx.get("dig")) or (fx.get("recall") and fx.get("once")):
		return s.hand.size() <= 6.0
	if fx.get("muster"): return mustered(s) >= 8.0 and (big or l_.size() >= 8.0)
	if fx.get("perGrow"):
		return J.reduce(s.slots, 0.0, func(a: float, t): return (a + (J.nn(J.g(t, "grow"), 0.0)))) >= 8.0
	return true


## Would a Trap set now meet its sign: in a previewed wave from the one it arms in? Traps with no sign always can.
static func trap_meets(s: Dictionary, name: String) -> bool:
	var sign_ = sign_of(s, name)
	if not sign_:
		return true
	var from: float = own_wave(s) + arm_of(s, name)
	return (s.get("plans") if s.get("plans") != null else []).any(func(p): return ((p.w >= from) and has_preview(preview_for(s, p), sign_)))


## Should the bot set this Trap now? Since Traps arm in waves (2026-12-20) one is never wasted, so yes; a Trap whose sign is
##  coming goes first (the bot's play order prefers it, see botThink).
static func trap_wanted(_s: Dictionary, _name: String) -> bool:
	return true


static func pad_cover(s: Dictionary, i: float, r: float) -> Dictionary:
	var key: String = J.s(s.realm) + ":" + J.s(J.at(s.padIds, i)) + ":" + J.s(r)
	var c = cover_memo.get(key)
	if c != null:
		return c
	var m: Dictionary = RealmMap.map_of(s.realm)
	var p: Dictionary = pad_at(s, i)
	var cover: float = 0.0
	var first: float = 0.0
	for path in m.paths:
		for l in range(int(0.0), int(floorf(100.0)) + 1, 2):
			if RealmMap.gap(RealmMap.point_at(path, l, 0.0, Num.N.laneWidth), p, Num.N.laneWidth) <= r:
				cover += 2.0
				first = maxf(first, l)
	c = { "cover": cover, "first": first }
	J.put(cover_memo, key, c)
	return c


## Where autoplay builds: towers where most path is in range; walls where enemies arrive first; zones and traps where
##  most path passes close; forts that only give mana, cards or shields at the back, out of harm's way.
static func pad_score(s: Dictionary, i: float, name: String) -> float:
	var sow = J.g(fx_of(s, name), "sow")
	if sow != null:
		name = sow.into  # a Seed goes where its turret will want to be
	var fx = fx_of(s, name)
	if not fits(s, name, i):
		return -1000000000.0
	var v: float = 0.0
	if J.g(fx, "k") == "turret":
		v = pad_cover(s, i, reach_of(s, name)).cover
	elif J.g(fx, "k") == "fort":
		# walls, zones and traps go where your towers can shoot (then where most path passes)
		var guns: float = J.reducei(s.slots, 0.0, func(a: float, t, j: float):
			var q = fx_of(s, t.card.name) if t != null else null
			return a + (1.0 if (J.g(q, "k") == "turret") and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= reach_t(s, t)) else 0.0)
		)
		if WALLS.has(name):
			v = (guns * 100.0) + pad_cover(s, i, Num.N.rubbleReach).cover
		elif (((fx.get("moat") or fx.get("trench")) or fx.get("floodgate")) or fx.get("spikes")) or fx.get("cinderTrap") or fx.get("caldera") or fx.get("barrow") or fx.get("mimic") or fx.get("zone") or fx.get("cairn"):
			v = (guns * 100.0) + pad_cover(s, i, (Num.N.moatReach if fx.get("moat") else Num.N.trapReach)).cover
		elif (fx.get("watchFire") or fx.get("mantlet")) or fx.get("lookout"):
			v = J.reducei(s.slots, 0.0, func(a: float, t, j: float): return (a + (1.0 if (t != null) and (RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= (fx.get("watchReach") if fx.get("watchReach") != null else Num.N.monReach)) else 0.0)))
		else:
			v = -pad_cover(s, i, Num.N.sight).cover
	return v


static func best_pad(s: Dictionary, name: String) -> float:
	var best: float = -1.0
	var score: float = -1000000000.0
	for i in s.slots.size():
		if (J.at(s.slots, i) != null) or (J.at(s.back, i) != null):
			continue
		var v: float = pad_score(s, i, name)
		if v <= (-1000000000.0):
			continue
		if v > score:
			score = v
			best = i
	return best


## The bot (and autoplay) spends a pad unlock on the site that scores best for this card.
static func open_best_site(s: Dictionary, name: String) -> void:
	var best: float = -1.0
	var sc: float = -1000000000.0
	for k in candidates(s):
		s.padIds.append(k)
		s.slots.append(null)
		s.back.append(null)
		var i: float = best_pad(s, name)
		var v: float = pad_score(s, i, name) if (i == (s.slots.size() - 1.0)) else -1000000000.0
		s.padIds.pop_back()
		s.slots.pop_back()
		s.back.pop_back()
		if v > sc:
			sc = v
			best = k
	if best >= 0.0:
		open_pad(s, best)


## With every pad taken, the bot rebuilds the pad worth least (mana in it) when the new card costs more.
static func weak_pad(s: Dictionary, c: Dictionary) -> float:
	var cost: float = J.nn((s.mana if (J.eq(J.g(Cards.CARD.get(c.name), "cost"), "X")) else J.g(Cards.CARD.get(c.name), "cost")), 0.0)
	var best: float = -1.0
	var val: float = 1000000000.0
	var arr55_ = s.slots
	for i in arr55_.size():
		var t = arr55_[i]
		var f = J.at(s.back, i)
		if is_monument(s, c.name) and (not fits(s, c.name, i)):
			continue
		# forts never wear down, so the bot keeps them unless it has much better
		var v: float = (t.paid * (t.hp / float(t["max"]))) if t != null else ((((J.nn(J.g(Cards.CARD.get(f.card.name), "cost"), 1.0)) + 2.0) * f.lvl) if f != null else 0.0)
		if v < val:
			val = v
			best = i
	# a Trap never pushes a road turret out for want of a worse pad on the road
	return best if ((best >= 0.0) and fits(s, c.name, best)) and (cost >= (val + 1.0)) else -1.0


## One think of the bot: play what it can, up to BOT_PLAYS cards. Returns how many it played.
static func bot_think(s: Dictionary) -> float:
	var n: float = 0.0
	while (n < BOT_PLAYS) and auto_play(s):
		n += 1.0
	return n


## Run headless until the fortress falls or maxT seconds pass. The bot thinks every `think` seconds
##  and calls the next wave when the field is clear (or keeps `stack` waves going).
static func run_bot(s: Dictionary, max_t = null, think = null, stack = null) -> Dictionary:
	if max_t == null: max_t = 3600.0
	if think == null: think = 1.5
	if stack == null: stack = 0.0
	var next_think: float = 0.0
	while (not s.over) and (s.t < max_t):
		step(s)
		if s.t >= next_think:
			next_think = s.t + think
			bot_think(s)
			var on_field: float = s.enemies.filter(func(e): return (not e.dead)).size() + s.queue.size()
			if (on_field == 0.0) or ((stack > 0.0) and (on_field < stack)):
				trim_hand(s)
				call_wave(s)
		J.resize(s.fx, 0.0)
	return s


## A first-hour lesson adds cards mid-siege: they are shuffled into the deck.
static func shuffle_in(s: Dictionary, names: Array) -> void:
	for n in names:
		J.splice(s.deck, s.r.pick((s.deck.size() + 1.0)), 0.0, [inst(s, n)])


## The next few cards of the deck, top first (Second Sight).
static func peek(s: Dictionary, n: float) -> Array:
	return J.reversed_in_place(J.slice(s.deck, -n))


# ---------------- the Ledger (Chronicle): it only watches ----------------
static func noteplay(s: Dictionary, name: String, k: String, paid: float) -> void:
	var l_: Dictionary = s.led
	Ledger.note(l_, "p")
	Ledger.note(l_, ("p:" + ("t" if (k == "turret") else ("e" if (k == "equip") else ("s" if (k == "spell") else "f")))))
	Ledger.note(l_, ("p:" + (J.orr(Cards.element_of(name), "Neutral")).to_lower()))
	if not Fusion.is_fused(name):
		Ledger.note(l_, ("pc:" + name))  # the Chronicle counts printed cards
	if J.eq(J.g(Cards.CARD.get(name), "cost"), "X"):
		Ledger.top(l_, "mx:allin", paid)


static func note_merge(s: Dictionary, lvl: float, tower: bool) -> void:
	Ledger.note(s.led, "merge")
	if tower and (lvl >= 4.0):
		Ledger.note(s.led, "lv4")
		Ledger.top(s.led, "mx:lv4now", s.slots.filter(func(t): return (t != null) and (t.lvl >= 4.0)).size())


## Full House: every open site built (once per siege).
static func note_full(s: Dictionary) -> void:
	if (not s.led.get("f:full")) and J.alli(s.slots, func(t, i): return (t != null) or (J.at(s.back, i) != null)):
		s.led["f:full"] = 1.0
		Ledger.note(s.led, "full")


## The hero was knocked out (during a realm-boss fight that spoils "Flawless").
static func note_ko(s: Dictionary) -> void:
	s.led["f:ko"] = 1.0


