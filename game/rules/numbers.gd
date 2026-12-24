class_name Num

# The game's tunable numbers. They come from the web game Heirfall, so balance notes below may use its name.
static var N: Dictionary

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	N = {
		"tick": 0.05,
		"lane": 100.0,
		"enemySpeed": 7.0,
		"swiftMult": 1.7,
		# statuses
		"bulletTime": 0.25,
		"statusS": 4.0,
		"spellStatusS": 12.0,
		"soakPer": 0.25,
		"dragPer": 0.25,
		"undertowPer": 15.0,
		"nearWalls": 25.0,
		"moatAt": 30.0,
		"splashRatio": 0.6,
		"splash": 7.0,  # the circle a Splash shot hits, in map units; the picture is drawn this big
		"bigSplash": 12.0,
		# waves are turns: the player calls each wave; a call gives mana and cards
		"spawnWindow": 16.0,
		"manaPerWave": 2.0,
		"drawPerWave": 1.0,
		"mobsBase": 8.0,
		"mobsPer4": 1.0,
		"mobsMax": 18.0,
		"hp0": 80.0,
		"hpGrowth": 1.05,
		"atk0": 2.5,
		"atkGrowth": 1.048,
		"bossAtk": 3.0,
		# player
		"fountainDmg": 20.0,
		"gearWaves": 6.0,
		"botTrapGear": 0.0,
		"manaOver": 10.0,
		"startMana": 3.0,
		"manaMax": 5.0,
		"openHand": 5.0,
		"handMax": 8.0,
		"mergeBonus": 0.5,
		"mergeMaxLvl": 4.0,
		"maxCopies": 3.0,
		# towers: towers and forts stand on the map's build pads, have health, and enemies attack the highest Threat in sight
		"pads": 6.0,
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
		"moatDrag": 1.0,
		"moatReach": 20.0,
		"rubbleReach": 20.0,
		"rubbleDrag": 3.0,
		"wallThorns": 100.0,
		"moatDps": 12.0,
		"floodDmg": 500.0,
		"moatSoak": 1.0,
		"watchPct": 2.0,
		"floodExtra": 3.0,
		"spikesExtra": 1.0,
		"auraReach": 20.0,
		"nbReach": 30.0,
		"monReach": 40.0,
		"fortPow": 2.5,
		"skipFast": 14.0,
		"skipSlow": 24.0,
		"skipMax": 8.0,
		"aimR0": 8.0,
		"aimPer": 1.5,
		"rangedFrom": 6.0,
		"rangedHp": 0.7,
		"rangedReach": 30.0,
		"rangedWallY": 10.0,
		"rangedAtk": 0.6,
		"rangedWalk": 0.5,
		"rangedStand": 12.0,
		"rangedUnhit": 5.0,
		"rangedGoOn": 3.0,
		# ranges are whole numbers of range units on cards (1 unit = 10 map units; the field is 100 tall, 60 wide, so 8 covers about all of it)
		"rangeUnit": 10.0,
		"range": { "single": 30.0, "splash": 30.0, "multi": 30.0, "pierce": 40.0, "bigsplash": 50.0 },
		# levels ("levelling should have good numbers so people feel like they are making progress"): 3 levels now do
		# what 1 level did (×1.6 damage, ×1.3 health per 3 levels), so a realm has about three times as many level-ups at the same pace
		"fort0": 400.0,
		"fortPerLevel": 1.0914,
		"dmgPerLevel": 1.1696,
		"levelsPerPoint": 3.0,
		"swellEvery": 10.0,
		"affDmg": 0.03,
		"affSpellsOnly": 1.0,
		"turretMult": 0.9,
		"chain": 1.0,
		# hero Tallis
		"heroHp0": 260.0,
		"heroDmg": 22.0,
		"heroSwing": 1.5,
		"heroReach": 10.0,
		"heroBlock": 3.0,
		"heroOutWaves": 1.0,
		# hero Brask: fragile ranged boss hunter by the walls
		"braskHp": 0.6,
		"braskAt": 6.0,
		"braskOutWaves": 2.0,
		"braskSwing": 1.2,
		"braskDmg": 40.0,
		"braskRange": 85.0,
		"heroAt": 10.0,
		"heroSpeed": 5.0,
		"heroZone": 45.0,
		"heroHold": 4.0,
		"laneWidth": 60.0,
		# rewards
		"xp0": 1.0,
		"xpGrowth": 1.03,
		"bossXp": 10.0,
		"ember0": 0.25,
		"emberGrowth": 1.004,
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
		"realmReward": 2.0,
		"realmResist": 0.75,
		# fire
		"burnDps": 8.0,
		"scorchPer": 0.1,
		"steamPer": 10.0,
		"steamEvery": 4.0,
		"heatS": 8.0,
		"overheatS": 3.0,
		"shatterChance": 0.25,
		"shardlingHp": 0.3,
		"trenchAt": 50.0,
		# passive income per minute (proposal; ~20% of active play at the same wave)
		"passiveXp": 0.45,
		"passiveEmbers": 0.7,
		"passiveRealmMult": 2.0,
		"passiveCapH": 12.0,
		# autoplay: one card every 120 s at first
		"autoplayEvery": 120.0,
		# rebalance v1 (sim design/targets.ts): draw 1 a wave, 16 s spawn spread (waves 15 s+), forts ×0.7,
		# tower health 40, every 2nd mob ranged from wave 6, mob health ×1.05 a wave (was ×1.095), no late level surcharge,
		# level cost ×1.175, Sparks ×1.004 a wave and no ×2 per realm, Heritage = 13 levels (was 30), passive XP 0.45 a minute.
		# rebalance (balance doc "Heirfall balance baseline and feel metrics"): a rewind lasts about 30 min,
		# waves 15 s or more, picks from hard waves, a start wave set by the power gained since the last heir (Muster)
		# Traps (like Yu-Gi-Oh): set face-down, never working in the wave they are set; they arm after their card's
		# waves, then last their card's waves (N.trapLast if it names none). A Trap with a sign is ×trapBonus against it (Crowd: with
		# N.crowdAt+ enemies within range); Mantlet ×mantletRanged against ranged. The preview shows N.previewWaves. Signs from wave N.signsFrom;
		# a Crowd wave brings ×crowdMobs mobs at ×crowdHp health; an Elite is one mob at ×eliteHp
		"crowdAt": 6.0,
		"trapBonus": 2.0,
		"mantletRanged": 1.5,
		"previewWaves": 3.0,
		"trapLast": 9.0,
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
		"musterBuffer": 100.0,
		"musterMargin": 5.0,
		"spoilEvery": 5.0,
		"burnShare": (1.0 / 6.0),
		"rangedLock": 1.0,
		"realmEmbers": 1.0,
		# earth (Thornmarch, 2026-12-21): Grows +growPer a wave standing, Ripen +ripePer a wave held; Thorns hurt thornDps a second per stack
		# while an enemy strikes; Seeded leaves a thorn patch (radius patchR, at most patchMax, patchWaves waves); Mire (Thorns + Soak) stuns
		# mireStun stacks of Stun at most every mireEvery s; Briarfire (Thorns + Burn) at most every briarEvery s; Burrowing: burrowChance of
		# Thornmarch mobs dig under burrowLen of road from burrowFrom; taunting turrets draw threatTaunt
		"growPer": 0.1,
		"growTaper": 5.0,
		# new spells (spell review, 2026-12-21): a spell like Squall lasts fieldWaves; a hedge you raise stands at hedgeY with the health of hedgeOwn × towerHp0;
		# Burn Line burns lineWide map units either side; a turret counts as hot from hotAt Heat; reflexCrowd enemies set off Counterweight
		"fieldWaves": 3.0,
		"hedgeY": 14.0,
		"hedgeOwn": 12.0,
		"lineWide": 4.0,
		"hotAt": 0.5,
		"reflexCrowd": 6.0,
		# tuning (off at 0): least a turret costs, and least a Seed costs
		"turretMin": 0.0,
		"seedMin": 0.0,
		"linger": 0.3,
		"lingerS": 6.0,
		"spellKillMana": 1.0,
		"spellEcho": 0.0,
		"chainDraw": 1.0,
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


static func mob_hp(w: float) -> float:
	return N.hp0 * J.pw(N.hpGrowth, (w - 1.0))


static func mob_atk(w: float) -> float:
	return N.atk0 * J.pw(N.atkGrowth, (w - 1.0))


static func mobs_in(w: float) -> float:
	return minf(N.mobsMax, (N.mobsBase + (floorf(w / 4.0) * N.mobsPer4)))


## Level n costs lvlCost0 × lvlGrowth^n, and past level N.lateFrom each level costs another ×N.lateGrowth more (
##  levels come fast early, but the first reincarnation should take multiple days).
static func level_cost(lvl: float) -> float:
	return J.rnd(((N.lvlCost0 * J.pw(N.lvlGrowth, lvl)) * J.pw(N.lateGrowth, maxf(0.0, (lvl - N.lateFrom)))))


static func dmg_mult(lvl: float) -> float:
	return J.pw(N.dmgPerLevel, lvl)


## Heritage per reincarnation: the power of N.heritageLevels levels.
static func heritage_dmg() -> float:
	return J.pw(N.dmgPerLevel, N.heritageLevels)


static func heritage_hp() -> float:
	return J.pw(N.fortPerLevel, N.heritageLevels)


static func fort_max(lvl: float) -> float:
	return J.rnd((N.fort0 * J.pw(N.fortPerLevel, lvl)))


