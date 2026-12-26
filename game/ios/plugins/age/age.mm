// Starts age.swift each time the player comes to the game. Godot looks for these two names.
#import <UIKit/UIKit.h>

extern "C" void rekindle_age_ask(void);
static id watch;

void rekindle_age_start(void) {
	watch = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
		rekindle_age_ask();
	}];
}

void rekindle_age_stop(void) {
	if (watch) [NSNotificationCenter.defaultCenter removeObserver:watch];
	watch = nil;
}
