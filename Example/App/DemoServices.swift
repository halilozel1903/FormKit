import Foundation

/// A pretend account service: a few usernames are taken, and every answer takes a moment, like
/// a real server would.
struct AccountService: Sendable {
    /// How long each answer takes.
    var latency: Duration = .milliseconds(700)

    static let takenUsernames: Set<String> = ["admin", "root", "support", "halil", "swift", "apple"]

    func isAvailable(_ username: String) async throws -> Bool {
        try await Task.sleep(for: latency)
        return !Self.takenUsernames.contains(username)
    }

    func createAccount(username: String, email: String) async throws {
        try await Task.sleep(for: .milliseconds(900))
    }
}

/// A pretend checkout service with promo codes and a payment that can be declined.
struct CheckoutService: Sendable {
    var latency: Duration = .milliseconds(600)

    /// Promo codes and their discount, in percent.
    static let promoCodes: [String: Int] = ["SAVE10": 10, "WELCOME15": 15]

    func discount(forPromoCode code: String) async throws -> Int? {
        try await Task.sleep(for: latency)
        return Self.promoCodes[code]
    }

    func pay(amount: Double, cardNumber: String) async throws {
        try await Task.sleep(for: .milliseconds(1200))
        // The test card 4000 0000 0000 0002 is always declined, as with real payment providers.
        if cardNumber.filter(\.isNumber) == "4000000000000002" {
            throw PaymentError.declined
        }
    }
}

enum PaymentError: LocalizedError {
    case declined

    var errorDescription: String? {
        switch self {
        case .declined: "Your card was declined. Try another card."
        }
    }
}

/// A line of the order shown on the checkout screen.
struct OrderItem: Identifiable, Sendable {
    let id: Int
    let name: String
    let detail: String
    let price: Double
    let symbol: String

    static let sample: [OrderItem] = [
        OrderItem(id: 1, name: "Wireless Keyboard", detail: "Space Gray", price: 99, symbol: "keyboard"),
        OrderItem(id: 2, name: "USB-C Cable", detail: "2 m, braided", price: 19, symbol: "cable.connector"),
        OrderItem(id: 3, name: "Laptop Sleeve", detail: "14-inch, sand", price: 30, symbol: "laptopcomputer"),
    ]
}
