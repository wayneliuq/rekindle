// The one purchase of the game, and Apple's question for a review. play/store.gd leaves what it wants in store-ask, and this file
// answers in store-in: whether the full game is owned, its price in the player's own money, and how the last wish ended.
// Apple's list of purchases on the phone decides. Nothing is sent anywhere else.
import StoreKit
import UIKit

private let full = "io.github.wayneliuq.rekindle.full"

@MainActor private var says: [String: Any] = ["full": false, "can": true, "price": "", "amount": 0, "currency": "", "answer": 0, "end": ""]
@MainActor private var product: Product?
@MainActor private var busy = false
@MainActor private var timer: Timer?
@MainActor private var updates: Task<Void, Never>?

private func file(_ name: String) -> URL {
	FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("rekindle-store-\(name).json")
}

private func read(_ name: String) -> [String: Any]? {
	guard let data = try? Data(contentsOf: file(name)) else { return nil }
	return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
}

@_cdecl("rekindle_store_begin")
public func begin() {
	Task { @MainActor in
		says["full"] = read("in")?["full"] as? Bool ?? false
		try? FileManager.default.removeItem(at: file("ask"))  // a wish from before the game was closed: nobody waits for it any more
		// what is bought elsewhere: on another device, by the family, or approved later by a parent
		updates = Task {
			for await result in Transaction.updates {
				if case .verified(let x) = result { await x.finish() }
				await look()
			}
		}
		timer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in Task { @MainActor in listen() } }
		NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
			Task { @MainActor in await look() }
		}
		await look()
		NSLog("Rekindle: store started")
	}
}

@MainActor private func write() {
	guard let data = try? JSONSerialization.data(withJSONObject: says) else { return }
	try? data.write(to: file("in"), options: .atomic)
}

/// Asks Apple for the price and for what is owned. A phone without a connection keeps what it knew, so nobody is locked out.
@MainActor private func look() async {
	var online = false
	if let list = try? await Product.products(for: [full]), let found = list.first {
		product = found
		online = true
		says["price"] = found.displayPrice
		says["amount"] = NSDecimalNumber(decimal: found.price).doubleValue
		says["currency"] = found.priceFormatStyle.currencyCode
	}
	says["can"] = AppStore.canMakePayments
	var owned = false
	for await result in Transaction.currentEntitlements {
		if case .verified(let x) = result, x.productID == full, x.revocationDate == nil { owned = true }
	}
	if owned || online { says["full"] = owned }
	write()
}

@MainActor private func listen() {
	guard !busy, let ask = read("ask") else { return }
	try? FileManager.default.removeItem(at: file("ask"))
	busy = true
	Task { @MainActor in
		var end = ""
		switch ask["do"] as? String {
		case "buy": end = await buy()
		case "restore": end = await restore()
		case "review": if let on = scene() { AppStore.requestReview(in: on) }
		case "look": await look()  // the price is missing
		default: break
		}
		says["answer"] = ask["n"] ?? 0
		says["end"] = end
		write()
		busy = false
	}
}

@MainActor private func buy() async -> String {
	if product == nil { await look() }
	guard let product else { return "offline" }
	do {
		let result: Product.PurchaseResult
		if #available(iOS 17.0, *), let on = scene() { result = try await product.purchase(confirmIn: on) } else { result = try await product.purchase() }
		switch result {
		case .success(.verified(let x)):
			await x.finish()
			says["full"] = true
			return "bought"
		case .success(.unverified): return "failed"
		case .pending: return "waiting"  // a parent has to say yes, or the bank
		case .userCancelled: return ""
		@unknown default: return "failed"
		}
	} catch StoreKitError.userCancelled {
		return ""
	} catch StoreKitError.networkError {
		return "offline"
	} catch {
		return "failed"
	}
}

@MainActor private func restore() async -> String {
	do {
		try await AppStore.sync()
	} catch StoreKitError.userCancelled {
		return ""
	} catch {
		return "offline"
	}
	await look()
	return says["full"] as? Bool == true ? "restored" : "none"
}

@MainActor private func scene() -> UIWindowScene? {
	let all = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
	return all.first { $0.activationState == .foregroundActive } ?? all.first
}
