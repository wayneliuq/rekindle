class_name PackHaul
## What opened packs gave, sorted for the eye: new cards, more copies of owned ones, and what turned into Shards.

const ORDER := ["Rare", "Uncommon", "Common"]

var fresh := []  ## the cards you didn't have: { name, rarity, n = copies kept, pack = the first it came from }, the finest first
var copies := []  ## more copies of cards you had, the same way
var melted := []  ## the names of cards you have every copy of already, the finest first
var shards := 0.0  ## what those turned into


func _init(drawn: Array) -> void:
	var kept := {}
	for i in drawn.size():
		var x: Dictionary = drawn[i]
		if not x.result is String:
			shards += x.result
			if not melted.has(x.name): melted.append(x.name)
			continue
		if not kept.has(x.name):
			kept[x.name] = { "name": x.name, "rarity": Cards.CARD[x.name].rarity, "n": 0, "pack": int(i / Meta.PACK_SIZE) }
			(fresh if x.result == "new" else copies).append(kept[x.name])
		kept[x.name].n += 1
	for list in [fresh, copies]: list.sort_custom(func(a, b): return _place(a.name) < _place(b.name))
	melted.sort_custom(func(a, b): return _place(a) < _place(b))


static func _place(name: String) -> Array:
	return [0 if Epic.is_epic(name) else 1, ORDER.find(Cards.CARD[name].rarity), -Foil.tier(name), name]


## Only a new epic card waits for a tap and gets a moment of its own.
static func has_moment(card: Dictionary, new: bool) -> bool:
	return new and Epic.is_epic(card.name)
