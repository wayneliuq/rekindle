// Asks Apple for the player's age range, where the law makes every app ask: Texas since 2026, California since 2027, and others
// to come. Apple knows where that is, so there is no list here. The game is the same for everyone, so the answer is dropped at
// once: nothing is kept, shown or sent. Everywhere else nobody is asked.
// A phone without these rules (before iOS 26.2) has nothing to ask.
import DeclaredAgeRange
import UIKit

@MainActor private var done = false  // once each time the game starts
@MainActor private var asking = false

@_cdecl("rekindle_age_ask")
public func ask() {
	guard #available(iOS 26.2, *) else { return }
	Task { @MainActor in
		if done || asking { return }
		asking = true
		defer { asking = false }
		NSLog("Rekindle: asking Apple if the age range is needed")
		do {
			if try await required() {
				guard let page = await front() else { return NSLog("Rekindle: no page to ask for the age range on") }  // the next return to the game asks again
				_ = try await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: page)
				NSLog("Rekindle: age range asked for")
			} else {
				NSLog("Rekindle: no age range needed here")
			}
			done = true
		} catch {
			NSLog("Rekindle: age range not available")  // the next return to the game asks again
		}
	}
}

@available(iOS 26.2, *)
private func required() async throws -> Bool {
	if #available(iOS 26.4, *) { return try await AgeRangeService.shared.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired) }
	return try await AgeRangeService.shared.isEligibleForAgeFeatures
}

/// The page Apple's question opens over. The game may still be loading, so this waits up to 10 seconds for one.
@MainActor private func front() async -> UIViewController? {
	for _ in 0..<20 {
		let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
		if let page = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController, page.viewIfLoaded?.window != nil { return page }
		try? await Task.sleep(nanoseconds: 500_000_000)
	}
	return nil
}
