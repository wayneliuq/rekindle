class_name Num

# The game's tunable numbers.
static var N: Dictionary

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	N = {
		"tick": 0.05,
		"lane": 100.0,
		"enemySpeed": 6.0,
		"swiftMult": 1.7,
		# statuses
		"statusS": 4.0,
		"spellStatusS": 12.0,
		"soakPer": 0.25,
		"dragPer": 0.25,
		"undertowPer": 15.0,
		"calmS": 40.0,  # seconds on the road until an enemy pushes on: ×2 after restlessS more, ×3 after twice that
		"restlessS": 20.0,
		"resistS": 3.0,  # seconds an enemy resists ice, pulls and slows after the first of them (Lane.hold); as many more after each next one
		"nearWalls": 25.0,
		"splashRatio": 0.6,
		"splash": 7.0,  # the circle a Splash shot hits, in map units; the picture is drawn this big
		"bigSplash": 12.0,
		# the clocks (Flow): seconds from one crystal to the next, from one card to the next, and of a round, by which the board and
		# the cards count; seconds until there is room for one more crystal, and the most of them
		"crystalS": 5.0,
		"cardS": 10.0,
		"roundS": 20.0,
		"roomS": 160.0,
		"manaCap": 10.0,
		# enemies come in bands (Waves.run): seconds between two, seconds in which one walks in, and how many must be on the road before the
		# next comes at once ("few" and 1 more every 5 Danger, at most "fewMost"). Every surgeEvery-th is a surge
		"bandS": 20.0,
		"bandLeast": 6.0,
		"spawnWindow": 20.0,
		"few": 4.0,
		"warnS": 30.0,  # the seconds a boss is announced ahead
		"bigS": 30.0,  # seconds from the end of an elite or a boss to the next one
		"riseS": [12.0, 12.0, 12.0, 12.0],  # seconds until enemies are a Danger stronger, in each realm
		# the siege's clock speeds up (Flow._hurry) when no enemy came past calmMid for calmMidS seconds and past calmNear for calmNearS
		"calmFrom": 300.0,  # never in the first seconds of a siege: an ordinary one is calm there too
		"calmMid": 50.0,
		"calmMidS": 90.0,
		"calmNear": 75.0,
		"calmNearS": 45.0,
		"hasteUp": 0.02,  # so much more each second
		"hasteMost": 6.0,
		"fewMost": 12.0,
		"pullS": 0.5,
		"surgeEvery": 3.0,
		"surgeX": 2.2,
		"lullX": 0.6,
		# strength, by Danger; what differs by realm is a list. "ease" times the health at the start, growing to all of it in easeS seconds
		"mobsBase": 16.0,
		"mobsPer4": 1.0,
		"mobsMax": 32.0,
		"lateMobs": 12.0,  # from Danger crowdFrom on one more for every latePer, and hits grow by atkLate instead of atkGrowth
		"crowdFrom": 50.0,
		"latePer": 5.0,
		"atkLate": 1.01,
		"hp0": [500.0, 1050.0, 3000.0, 4000.0],
		"hpGrowth": [1.105, 1.105, 1.105, 1.105],
		"ease": [0.2, 0.35, 0.25, 0.35],
		"easeS": 300.0,
		"atk0": 2.5,
		"atkGrowth": 1.06,
		# the lives of the castle, and how many of them who gets through the gate takes
		"lives": 20.0,
		"leak": 1.0,
		"leakElite": 2.0,
		"leakBoss": 5.0,
		"leakRealmBoss": 10.0,
		"wallMost": 10.0,  # lives one wall adds, whatever its level
		"wallLives": 0.1,  # what a wall of worth 1 adds, as a part of the lives
		"shieldMost": 3.0,  # the most Shield a turret holds, in times its health
		"passing": 0.6,
		"bossHp": 2.0,
		"wildBoss": 2.0,  # how many times as fast a boss walks above the turrets' part of a longer road, where it does nothing but walk
		"turnS": 10.0,  # a turn: the time from one card to the next. Bosses act once a turn, and Lane.BOSSES counts their walk in them
		"bossAtk": 3.0,
		# player
		"fountainDmg": 20.0,
		"manaOver": 10.0,
		"startMana": 3.0,
		"manaMax": 5.0,
		"openHand": 5.0,
		"handMax": 8.0,
		"mergeBonus": 0.3,
		"altarLevel": 0.25,  # a level of a Sun Altar adds this to its Stoke, and one of an Ember Vault this to the speed of the crystals
		"vaultLevel": 0.05,
		"wellLevel": 0.05,  # a level makes a Mana Well this much faster, and a Cistern give this much more mana
		"cisternLevel": 0.25,
		"storeS": 40.0,  # a Company Store gives Affinity for its levels this often
		"mergeMaxLvl": 4.0,
		"maxCopies": 3.0,
		# towers: towers and forts stand on the map's build pads, have health, and enemies attack the highest Threat in sight
		"towerHp0": 40.0,
		"equipHp": 0.25,
		"towerAtk": 0.5,
		"sight": 20.0,
		"contact": 6.0,
		"bossContact": 8.0,
		"threatTower": 10.0,
		"threatLow": 4.0,
		"trapReach": 20.0,
		"trapEvery": 4.0,
		"moatDrag": 2.0,
		"moatReach": 20.0,
		"rubbleReach": 20.0,
		"rubbleDrag": 3.0,
		"wallThorns": 100.0,
		"moatDps": 12.0,
		"floodDmg": 500.0,
		"moatSoak": 1.0,
		"watchPct": 2.0,
		"auraReach": 20.0,
		"monReach": 40.0,
		"fortPow": 2.5,
		"trapDmg": 0.5,  # Traps stay for good, so their damage is this part of what it was when they broke after a few waves
		"aimR0": 8.0,
		"aimPer": 1.5,
		"rangedFrom": 6.0,
		"rangedHp": 0.7,
		"rangedReach": 30.0,
		"gateNear": 10.0,
		"rangedAtk": 0.6,
		"rangedStand": 12.0,
		"rangedUnhit": 5.0,
		"rangedGoOn": 3.0,
		# ranges are whole numbers of range units on cards (1 unit = 10 map units; the field is 100 tall, 60 wide, so 8 covers about all of it)
		"rangeUnit": 10.0,
		"range": { "single": 30.0, "splash": 30.0, "multi": 30.0, "pierce": 40.0, "bigsplash": 50.0 },
		# levels: ×1.6 damage and ×1.3 health per 3 levels
		"fortPerLevel": 1.0914,
		"dmgPerLevel": 1.1696,
		"levelsPerPoint": 3.0,
		"swellEvery": 10.0,
		"affDmg": 0.03,
		"turretMult": 0.9,
		"latelyS": 10.0,  # for so many seconds a card counts as played just before
		# hero Tallis
		"heroHp0": 260.0,
		"heroDmg": 22.0,
		"heroSwing": 1.5,
		"heroReach": 10.0,
		"heroOutWaves": 1.0,
		# hero Brask: fragile ranged boss hunter by the walls
		"braskHp": 0.6,
		"braskAt": 6.0,
		"braskOutWaves": 2.0,
		"braskSwing": 1.2,
		"braskDmg": 40.0,
		"heroAt": 10.0,
		"heroHold": 4.0,
		"laneWidth": 60.0,
		# rewards
		"xp0": 1.0,
		"xpGrowth": 1.03,
		"bossXp": 10.0,
		"ember0": 0.178,
		"emberGrowth": 1.017,
		"bossEmbers": 20.0,
		"siegeEndEmbers": 10.0,
		"lvlCost0": 62.0,
		"lvlGrowth": 1.175,
		"lateFrom": 40.0,
		"lateGrowth": 1.0,
		"levelCap": 60.0,
		"capPerRebirth": 30.0,
		# reincarnation (Heritage): each one keeps about level 30's power for good (damage ≈ ×110, health ≈ ×14); XP ×(1 + 0.5 R + 0.1 B)
		"heritageLevels": 13.0,
		# realms: each step up multiplies enemy health ×4, wall damage ×2, XP and Sparks ×2
		"realmHp": 4.0,
		"realmAtk": 2.0,
		"realmReward": 2.6,
		# fire
		"burnDps": 8.0,
		"scorchPer": 0.1,
		"steamPer": 10.0,
		"steamEvery": 4.0,
		"heatS": 8.0,
		"overheatS": 3.0,
		"shatterChance": 0.25,
		"shardlingHp": 0.3,
		# passive income per minute: about 20% of active play at the same wave
		"passiveXp": 0.45,
		"passiveEmbers": 0.5,
		"passiveRealmMult": 2.0,
		"passiveCapH": 12.0,
		# autoplay: one card every 120 s at first
		"autoplayEvery": 120.0,
		# Traps: set face-down, they arm after their card's seconds and stay. A Trap with a sign is ×trapBonus against it (Crowd: with
		# N.crowdAt+ enemies within range). The preview shows N.previewWaves. Signs from wave N.signsFrom;
		# a Crowd wave brings ×crowdMobs mobs at ×crowdHp health; an Elite is one mob at ×eliteHp
		"crowdAt": 6.0,
		"trapBonus": 2.0,
		"previewWaves": 3.0,
		"signsFrom": 5.0,
		"crowdMobs": 1.5,
		"crowdHp": 0.75,
		"eliteHp": 6.0,
		# the skip a new castle may start with
		"aheadShare": 0.55,
		"aheadFrom": 5.0,
		"aheadMana": 45.0,
		"aheadDraws": 18.0,
		"aheadLevel": 1.0,
		"aheadPays": 3.0,
		"aheadS": 12.0,  # a skipped Danger counts as so many seconds for the room for crystals
		"musterBuffer": 100.0,
		"musterMargin": 5.0,
		"burnShare": (1.0 / 6.0),
		"realmEmbers": 1.0,
		# earth: Grows +growPer a wave standing, Ripen +ripePer a wave held; Thorns hurt thornDps a second per stack
		# while an enemy strikes; Seeded leaves a thorn patch (radius patchR, at most patchMax, patchWaves waves); Mire (Thorns + Soak) stuns
		# mireStun stacks of Stun at most every mireEvery s; Briarfire (Thorns + Burn) at most every briarEvery s; Burrowing: burrowChance of
		# Thornmarch mobs dig under burrowLen of road from burrowFrom; taunting turrets draw threatTaunt
		"growPer": 0.1,
		"growTaper": 5.0,
		# spells: a spell like Spring Tide lasts fieldWaves; a hedge you raise stands at hedgeY with the health of hedgeOwn × towerHp0;
		# Burn Line burns lineWide map units either side; a turret counts as hot from hotAt Heat; reflexCrowd enemies set off Counterweight
		"forever": 1e6,  # the round until which a spell for the rest of the siege lasts
		"fieldWaves": 3.0,
		"hedgeY": 14.0,
		"hedgeOwn": 12.0,
		"lineWide": 4.0,
		"hotAt": 0.5,
		"reflexCrowd": 6.0,
		# tuning (off at 0): least a turret costs, and least a Seed costs
		"linger": 0.3,
		"lingerS": 6.0,
		"spellKillMana": 1.0,
		"firstSpellDraw": 1.0,
		"ripePer": 0.15,
		"thornDps": 8.0,
		"patchR": 8.0,
		"patchMax": 16.0,
		"patchWaves": 2.0,
		"patchDps": 15.0,
		"mireStun": 4.0,
		"mireEvery": 6.0,
		"briarEvery": 6.0,
		"burrowChance": 0.25,
		"burrowFrom": 72.0,
		"burrowLen": 28.0,
		"threatTaunt": 30.0,
		"harvestMana": 2.0,
		"hedgeHp": 0.05,
	}


## A number that each realm has its own of.
static func of_realm(name: String, realm: float) -> float:
	return N[name][mini(int(realm), N[name].size() - 1)]


static func mob_hp(w: float, realm := 0.0) -> float:
	return of_realm("hp0", realm) * J.pw(of_realm("hpGrowth", realm), w - 1.0)


static func mob_atk(w: float) -> float:
	return N.atk0 * J.pw(N.atkGrowth, minf(w, N.crowdFrom) - 1.0) * J.pw(N.atkLate, maxf(0.0, w - N.crowdFrom))


static func mobs_in(w: float) -> float:
	return minf(N.mobsMax, N.mobsBase + floorf(w / 4.0) * N.mobsPer4) + clampf(floorf((w - N.crowdFrom) / N.latePer), 0.0, N.lateMobs)


## Level n costs lvlCost0 × lvlGrowth^n, and past level N.lateFrom each level costs another ×N.lateGrowth more (
## levels come fast early, but the first reincarnation takes days).
static func level_cost(lvl: float) -> float:
	return J.rnd(((N.lvlCost0 * J.pw(N.lvlGrowth, lvl)) * J.pw(N.lateGrowth, maxf(0.0, (lvl - N.lateFrom)))))


static func dmg_mult(lvl: float) -> float:
	return J.pw(N.dmgPerLevel, lvl)


## Heritage per reincarnation: the power of N.heritageLevels levels.
static func heritage_dmg() -> float:
	return J.pw(N.dmgPerLevel, N.heritageLevels)


static func heritage_hp() -> float:
	return J.pw(N.fortPerLevel, N.heritageLevels)
