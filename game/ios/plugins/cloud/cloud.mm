// Keeps the save in the player's own iCloud, so a new phone carries on where the old one stopped.
// It knows nothing about the game: play/cloud.gd writes cloud-out, this file sends it, and what iCloud holds is put in cloud-in.
// Built by build.sh into libcloud.a, which the exported Xcode project links in.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

static NSString *const KEY = @"castle";
static const NSUInteger MOST = 1000000;  // iCloud takes 1 MB for each app
static dispatch_source_t timer;
static NSDate *sent;

static NSString *path(NSString *name) {
	NSString *folder = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
	return [folder stringByAppendingPathComponent:name];
}

static void take(void) {
	NSString *text = [NSUbiquitousKeyValueStore.defaultStore stringForKey:KEY];
	if (text) [text writeToFile:path(@"rekindle-cloud-in.json") atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static void give(void) {
	NSString *from = path(@"rekindle-cloud-out.json");
	NSDate *made = [NSFileManager.defaultManager attributesOfItemAtPath:from error:nil].fileModificationDate;
	if (!made || [made isEqualToDate:sent]) return;
	NSString *text = [NSString stringWithContentsOfFile:from encoding:NSUTF8StringEncoding error:nil];
	if (!text) return;  // it is being replaced right now: the next look finds it
	sent = made;
	if ([text lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > MOST) return;
	NSUbiquitousKeyValueStore *store = NSUbiquitousKeyValueStore.defaultStore;
	if ([text isEqualToString:[store stringForKey:KEY]]) return;
	[store setString:text forKey:KEY];
	[store synchronize];
}

void rekindle_cloud_start(void) {
	NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
	[center addObserverForName:NSUbiquitousKeyValueStoreDidChangeExternallyNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
		take();
	}];
	[center addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
		[NSUbiquitousKeyValueStore.defaultStore synchronize];
		take();
	}];
	// The game writes its save as it goes to the background. This asks for the moment needed to send it on.
	[center addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
		__block UIBackgroundTaskIdentifier task = [UIApplication.sharedApplication beginBackgroundTaskWithExpirationHandler:^{
			[UIApplication.sharedApplication endBackgroundTask:task];
			task = UIBackgroundTaskInvalid;
		}];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
			give();
			if (task != UIBackgroundTaskInvalid) [UIApplication.sharedApplication endBackgroundTask:task];
			task = UIBackgroundTaskInvalid;
		});
	}];
	[NSUbiquitousKeyValueStore.defaultStore synchronize];
	take();
	timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
	dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), 5 * NSEC_PER_SEC, NSEC_PER_SEC);
	dispatch_source_set_event_handler(timer, ^{ give(); });
	dispatch_resume(timer);
	NSLog(@"Rekindle: iCloud saves started");
}

void rekindle_cloud_stop(void) {
	if (timer) dispatch_source_cancel(timer);
	timer = nil;
}
