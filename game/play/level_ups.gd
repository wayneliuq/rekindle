class_name LevelUps
## What one more level does to a building, for the pages and hints that tell the player. Every building gains something with each level.


## Lines of [what, now, with one more level], only of what changes.
static func next(s: Dictionary, pad: int) -> Array:
	var on: Dictionary = J.nn(s.slots[pad], s.back[pad])
	var now := _gives(s, on, pad)
	var had: float = on.lvl
	on.lvl += 1.0
	var then := _gives(s, on, pad)
	on.lvl = had
	var out := []
	for what in then: if now.get(what) != then[what]: out.append([what, now.get(what, "0"), then[what]])
	return out


static func _gives(s: Dictionary, on: Dictionary, pad: int) -> Dictionary:
	if on.has("equips"):
		return { "damage a second": _big(Turrets.tower_dps(s, pad)), "health": _big(Board.tower_hp(s, on.card.name, on.lvl, on.equips.size())) }
	return _monument(s, on) if Fx.is_monument(s, on.card.name) else _trap(s, on)


static func _trap(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := Reach.fort_hits(s, f)
	var fx := Fx.of(s, f.card.name)
	var out := {}
	if fx.get("wall"): out["lives"] = "+" + J.s(Board.wall_add(s, f))
	if h.dmg: out["damage"] = _big(h.dmg * Hurt.all_x(s))
	if h.dps: out["damage a second"] = _big(h.dps * Hurt.all_x(s))
	for k in h.on: out[k.capitalize()] = J.s(h.on[k])
	if fx.get("bastionPct"): out["Shield"] = _share(Fx.f_pow(s, f))
	elif fx.get("quarry"): out["Shield"] = _share(Fx.f_pow(s, f))
	elif fx.get("mimic"): out["strength of the copies"] = _share(fx.mimic * Fx.f_mult(s, f))
	return out


static func _monument(s: Dictionary, f: Dictionary) -> Dictionary:
	var fx := Fx.of(s, f.card.name)
	var x := Fx.f_mult(s, f)
	var out := {}
	if fx.get("cistern"): out["◆ each Surge"] = J.s(fx.cisternMana + f.lvl - 1.0)
	if fx.get("manaWell"):
		out["seconds between discounts"] = _secs(fx.wellEvery / x)
		out["discounts that can wait"] = J.s(f.lvl)
	if fx.get("moonEvery"): out["seconds between Water Surges"] = _secs(fx.moonEvery / x)
	if fx.get("watchFire"): out["damage"] = "+" + _share(fx.get("watchPct", Num.N.watchPct) * x)
	if fx.get("banner"): out["damage for each different turret"] = "+" + _share(fx.banner * x)
	if fx.get("vault"):
		out["maximum ◆"] = "+" + J.s(fx.vault * f.lvl)
		out["crystal speed"] = "+" + _share(Flow.fills(s, f))
	if fx.get("sunAltar"): out["Stoke"] = ("%.2f" % Piles.altar_x(s, f)).trim_suffix("0").trim_suffix(".0") + "×"
	if fx.get("tithe"): out["Affinity for each that Grows"] = _tenth(fx.tithe * Fx.lvl_mult(s, f.lvl))
	if fx.get("seedVault"): out["level of the Seeds"] = J.s(f.lvl)
	if fx.get("rich"): out["damage for each Growth"] = "+" + _tenth(fx.rich * x * 100.0) + "%"
	if fx.get("otherAff"): out["Affinity for each"] = "+" + J.s(fx.otherAff + f.lvl - 1.0)
	if fx.get("strong"): out["damage for each Affinity"] = "+" + _tenth(fx.strong * x * 100.0) + "%"
	if fx.get("store"): out["Affinity every 20s"] = "+" + J.s(f.lvl - 1.0)
	if fx.get("allRate"): out["attack speed"] = "+" + _share(fx.allRate * x)
	if fx.get("allDmg"): out["damage"] = "+" + _share(fx.allDmg * x)
	return out


static func _share(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)


static func _tenth(x: float) -> String:
	return ("%.1f" % x).trim_suffix(".0")


static func _secs(x: float) -> String:
	return _tenth(x) + "s"


static func _big(x: float) -> String:
	return J.s(roundf(x)) if x < 100000.0 else Look.short(x)
