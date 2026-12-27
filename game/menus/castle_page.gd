class_name CastlePage
extends RefCounted
## One tab of the castle. castle.gd calls these; a page fills in the ones it needs.

var part := ""  ## which part of the page is open


## The page is about to open.
func enter(_c: Castle) -> void: pass


## Fills the page. `c.bar` stays above what scrolls and `c.foot` below.
func build(_c: Castle, _box: VBoxContainer) -> void: pass


## Shows what changed without building the whole page again; false when it has to be built.
func update(_c: Castle) -> bool: return false


## A line of its own at the top instead of the name and the purse; false for none.
func head(_c: Castle, _box: HBoxContainer) -> bool: return false


## Four times a second while no finger is down.
func tick(_c: Castle) -> void: pass


## The castle closes or another page opens.
func leave() -> void: pass
