class_name DeckHistory
## The decks as they were before each change. They belong to one castle's save: with another one there is nothing to undo.

const MOST := 60

var _of := {}  ## the save
var _past := []


## Makes a change that can be undone.
func change(d: Dictionary, act: Callable) -> void:
	if not is_same(_of, d): clear()
	_of = d
	_past.append(keep(d))
	if _past.size() > MOST: _past.pop_front()
	act.call()
	Decks.touch(d)


func can_undo(d: Dictionary) -> bool:
	return is_same(_of, d) and not _past.is_empty()


func undo(d: Dictionary) -> bool:
	if not can_undo(d): return false
	put_back(d, _past.pop_back())
	return true


func clear() -> void:
	_past = []


## All decks as they are now, for put_back().
static func keep(d: Dictionary) -> Array:
	return [Decks.all(d).duplicate(true), d.meta.deckAt, d.meta.deckGo]


static func put_back(d: Dictionary, was: Array) -> void:
	d.meta.decks = was[0]
	d.meta.deckAt = was[1]
	d.meta.deckGo = was[2]
	Decks.touch(d)
