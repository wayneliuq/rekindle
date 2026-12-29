extends "res://tests/kit.gd"
## Checks the daily and weekly missions: how they come, count, wait, get swapped and pay.

const HOUR := 3600000.0


## Monday, 5 January 2026, noon where the player is.
func monday() -> float:
	return (Time.get_unix_time_from_datetime_string("2026-01-05T12:00:00") - Time.get_time_zone_from_system().bias * 60.0) * 1000.0


func player() -> Dictionary:
	var d := Dynasty.new_dynasty()
	Dynasty.skip_lessons(d)
	d.sieges = 2.0
	return d


func complete(d: Dictionary, list: String, i: int, now: float) -> void:
	d.missions[list][i].have = Missions.MISSION[d.missions[list][i].id].n
	Missions.check(d, null, now)


func go() -> void:
	var now := monday()
	ok("weeks start on Monday", Missions.week(now) == Missions.week(now + 6 * 24 * HOUR) and Missions.week(now - 13 * HOUR) == Missions.week(now) - 1.0)
	ok("half a day to midnight", Missions.to_midnight(now) == 12 * HOUR)

	var d := player()
	d.sieges = 1.0
	Missions.refresh(d, null, now)
	ok("none before the second siege is over", d.missions.daily == [null, null, null])
	d.sieges = 2.0
	Missions.refresh(d, null, now)
	ok("three and three", not d.missions.daily.has(null) and not d.missions.weekly.has(null))

	# counting starts when the mission comes, goes on over sieges, and never goes back
	d.led.life = { "min": 90.0 }
	d.missions.daily[0] = Missions._new("d-waves", 90.0)
	var s: Dictionary = Siege.new_siege({ "seed": 1.0, "level": 1.0, "deck": J.copy(Cards.STARTER_DECK), "hero": true, "realm": 0.0 })
	s.led = { "min": 4.0 }
	ok("what came before does not count", Missions.have(d, d.missions.daily[0], null) == 0.0)
	Missions.check(d, s, now)
	ok("a running siege counts", d.missions.daily[0].have == 4.0)
	Dynasty.end_siege(d, s, 1.0)
	ok("a siege counts once", d.missions.daily[0].have == 4.0)
	d.led.life.min = 60.0
	Missions.check(d, null, now)
	d.led.life.min = 62.0
	Missions.check(d, null, now)
	ok("a counter that went back takes nothing away", d.missions.daily[0].have == 6.0)
	d.led.life.min = 90.0
	d.missions.weekly[0].have = 0.0
	var done := Missions.check(d, null, now)
	ok("done at its goal, and the weekly one counts that",
		done.size() == 1 and d.missions.daily[0].done == Missions.day(now) and d.missions.weekly[0].have == 1.0)

	# nothing is lost by staying away
	Missions.refresh(d, null, now + 9 * 24 * HOUR)
	ok("an unclaimed mission waits", d.missions.daily[0].id == "d-waves" and Missions.waiting(d) == [["daily", 0]])
	var kept: String = d.missions.daily[1].id
	var had := [d.embers, d.meta.shards]
	var paid = Missions.claim(d, "daily", 0)
	ok("a daily mission pays 100 Sparks", paid.sparks == 100.0 and d.embers - had[0] == 100.0 and d.meta.shards == had[1])
	ok("and pays once", Missions.claim(d, "daily", 0) == null and d.embers - had[0] == 100.0)
	Missions.refresh(d, null, now + 1 * HOUR)
	ok("no new one the same day", d.missions.daily[0].paid)
	Missions.refresh(d, null, now + 13 * HOUR)
	ok("a new one the next day, a different one", not d.missions.daily[0].paid and d.missions.daily[0].id != "d-waves")
	ok("one that is not finished stays", d.missions.daily[1].id == kept)
	complete(d, "weekly", 0, now)
	had = [d.embers, d.meta.shards]
	Missions.claim(d, "weekly", 0)
	ok("a weekly mission pays 500 Sparks and 10 Shards", d.embers - had[0] == 500.0 and d.meta.shards - had[1] == 10.0)
	Missions.refresh(d, null, now + 6 * 24 * HOUR)
	ok("the week's mission stays done until Monday", d.missions.weekly[0].paid)
	Missions.refresh(d, null, now + 7 * 24 * HOUR)
	ok("a new one on Monday", not d.missions.weekly[0].paid and d.missions.weekly[0].have == 0.0)

	# swapping
	var was: String = d.missions.daily[2].id
	ok("a swap brings another", Missions.swap(d, "daily", 2, null, now) and d.missions.daily[2].id != was)
	ok("one swap a day", not Missions.swap(d, "weekly", 1, null, now) and Missions.can_swap(d, "weekly", 1, now + 13 * HOUR))
	ok("no swap where there is nothing else", not Missions.can_swap(d, "weekly", 0, now + 24 * HOUR))

	# missions done in one siege
	d.missions.weekly[2] = Missions._new("w-noturret", 0.0)
	s = Siege.new_siege({ "seed": 1.0, "level": 1.0, "deck": J.copy(Cards.STARTER_DECK), "hero": true, "realm": 0.0 })
	s.led = { "min": 3.0 }
	Missions.check(d, s, now)
	s.led = { "min": 9.0, "tb": 1.0 }
	Missions.check(d, s, now)
	ok("a siege with a turret keeps the best without", d.missions.weekly[2].have == 3.0)
	s.led = { "min": 4.0 }
	Missions.check(d, s, now)
	ok("4 minutes without a turret", d.missions.weekly[2].done >= 0.0)

	# every mission can be offered; that its count rises is checked in tests/play.gd
	ok("every mission says how many", Missions.ALL.all(func(x): return x.text.contains("{n}")))
	var fire := player()
	ok("no Fire mission for a deck without Fire", not Missions.fits(fire, Missions.MISSION["d-fire"]) and Missions.fits(fire, Missions.MISSION["d-spells"]))
	var seen := {}
	for n in 200:
		for i in 3: d.missions.daily[i] = J.mix([d.missions.daily[i], { "done": 0.0, "paid": true }])
		Missions.refresh(d, null, now + n * 24 * HOUR)
		for m in d.missions.daily: seen[m.id] = true
	var can := Missions.ALL.filter(func(x): return Missions.DAILY.has(x.kind) and Missions.fits(d, x))
	ok("over time every daily mission comes (%d of %d)" % [seen.size(), can.size()], seen.size() == can.size() and can.size() >= 9)
	ok("a save brings them back", J.json(Missions.restore(J.parse(J.json(d.missions)))) == J.json(d.missions))
