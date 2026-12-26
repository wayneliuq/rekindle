// Starts age.swift at the start and each time the player comes back to the game. Godot looks for these two names.
#import <UIKit/UIKit.h>

extern "C" void rekindle_age_ask(void);
static id watch;

void rekindle_age_start(void) {
	watch = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
		rekindle_age_ask();
	}];
	rekindle_age_ask();  // the engine starts its plugins seconds after the game came to the front, so the first of those notices is gone
}

void rekindle_age_stop(void) {
	if (watch) [NSNotificationCenter.defaultCenter removeObserver:watch];
	watch = nil;
}
