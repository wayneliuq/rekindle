extends "res://tests/kit.gd"
## A test of the kit: breaks in the way named after --, so run.sh -b can check that each of them fails.

func go() -> void:
	var how := OS.get_cmdline_user_args()[0]
	if how != "empty": ok("a check that holds", true)
	match how:
		"wrong": ok("a check that does not", false)
		"error": push_error("an error of the engine")
		"script": call("_no_such_function")
		"stops":
			quit()
			await process_frame
			await process_frame
		"hangs":
			limit = Time.get_ticks_msec() / 1000.0 + 1.0
			while true: await process_frame
