class_name Rng
extends RefCounted
## Small seeded random numbers (mulberry32), so a siege can be replayed exactly. Same sequence as the web game's.

var seed: float
var _a: int


## `state` picks up a saved generator where it left off.
func _init(seed_: float, state_ = null) -> void:
	seed = seed_
	_a = int(state_ if state_ != null else seed_) & 0xffffffff


func state() -> float:
	return float(_a)


func next() -> float:
	_a = (_a + 0x6d2b79f5) & 0xffffffff
	var t := _a
	t = ((t ^ (t >> 15)) * (t | 1)) & 0xffffffff
	t = (t ^ (t + (((t ^ (t >> 7)) * (t | 61)) & 0xffffffff))) & 0xffffffff
	return float(t ^ (t >> 14)) / 4294967296.0


## A whole number from 0 up to, not including, n.
func pick(n: float) -> float:
	return floorf(next() * n)
