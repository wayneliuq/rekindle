extends "res://tests/kit.gd"
## For tests that play the whole app: starts it, and touches the screen as a finger would.

const SCREEN := Vector2(1179, 2556)

var play: Control
var castle: Castle
var d: Dictionary:  ## the player's castle
	get: return play.d


## The app gets its tables ready itself. A test may set here what must be so before it starts.
func boot() -> void: pass


## Starts the app, or starts it again on the save as it is.
func start() -> void:
	change_scene_to_file("res://play/play.tscn")
	await wait(6)
	play = current_scene
	castle = play.castle


## Starts it for a player who has done the tutorial, with less motion.
func start_calm() -> void:
	await start()
	Prefs.v.calm = true
	play.skip_lessons()


func wait(frames := 4) -> void:
	for i in frames: await process_frame


func seconds(n: float) -> void: await create_timer(n).timeout


## A photo of the screen, for tests that are given a folder for them. Needs a window.
func photo(path: String) -> void:
	root.propagate_call("queue_redraw")  # a screen that stands still draws nothing by itself
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


# ---------- the finger ----------

func finger(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func glide(from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = to
	e.global_position = to
	e.relative = to - from
	root.push_input(e, true)


## Taps a place, or the middle of something.
func tap(where: Variant, settle := 4) -> void:
	if where is Control:
		await wait()  # a page that has just opened gets its places first
		where = middle(where)
	finger(where, true)
	await process_frame
	finger(where, false)
	await wait(settle)


func drag(from: Vector2, to: Vector2, moves := 8) -> void:
	finger(from, true)
	await process_frame
	for i in moves:
		glide(from.lerp(to, float(i) / moves), from.lerp(to, float(i + 1) / moves))
		await process_frame
	finger(to, false)
	await wait()


func middle(n: Control) -> Vector2: return n.get_global_transform() * (n.size * 0.5)


# ---------- what is on the screen ----------

func seen(n: Node) -> bool: return not n.is_queued_for_deletion() and n.is_visible_in_tree()


## Everything of this class that can be seen, what lies on top first.
func all_seen(kind: String, inside: Node = play) -> Array:
	var out := inside.find_children("*", kind, true, false).filter(seen)
	out.reverse()
	return out


func text_of(n: Control) -> String: return n.get_parsed_text() if n is RichTextLabel else n.text


## Every button with exactly these words on it, on top first.
func buttons(words: String, inside: Node = play) -> Array:
	return all_seen("Button", inside).filter(func(b): return b.text == words or all_seen("Label", b).any(func(l): return l.text == words))


func button(words: String, inside: Node = play) -> Button:
	var all := buttons(words, inside)
	return all[0] if all else null


## Presses the button with these words. Without such a button the test fails here.
func press(words: String, inside: Node = play) -> void:
	await wait()  # a page that has just opened gets its places
	var b := button(words, inside)
	if ok("there is a button %s" % words, b != null): await reach(b)


## Scrolls to something and taps it.
func reach(n: Control) -> void:
	var at: Node = n.get_parent()
	while at:
		if at is ScrollContainer: at.ensure_control_visible(n)
		at = at.get_parent()
	await tap(n)


func says(words: String, inside: Node = play) -> bool:
	return (all_seen("Label", inside) + all_seen("RichTextLabel", inside)).any(func(l): return words in text_of(l))
