class_name FieldPart
extends RefCounted
## One kind of thing the battlefield draws. `f` is the whole field, with the other parts.

var f: Field
var s: Dictionary  ## the siege; the field keeps it up to date


func _init(field: Field) -> void:
	f = field


## A new siege begins.
func start() -> void:
	pass
