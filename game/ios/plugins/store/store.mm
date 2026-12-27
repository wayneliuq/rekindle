// Starts store.swift. Godot looks for these two names.
extern "C" void rekindle_store_begin(void);

void rekindle_store_start(void) {
	rekindle_store_begin();
}

void rekindle_store_stop(void) {}
