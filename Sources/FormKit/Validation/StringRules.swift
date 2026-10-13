import Foundation

extension ValidationRule where Value == String {
    /// Fails when the value is empty or only whitespace.
    public static func required(_ message: String = "This field is required.") -> ValidationRule {
        ValidationRule(message: message) { !$0.trimmed.isEmpty }
    }

    /// Fails unless the value looks like an email address (`name@example.com`). Surrounding
    /// whitespace is ignored.
    public static func email(_ message: String = "Enter a valid email address.") -> ValidationRule {
        ValidationRule(message: message) { value in
            let value = value.trimmed
            return value.isEmpty || TextPatterns.isEmail(value)
        }
    }

    /// Fails when the value has fewer than `length` characters.
    public static func minLength(_ length: Int, message: String? = nil) -> ValidationRule {
        let message = message ?? "Use at least \(length) characters."
        return ValidationRule(message: message) { $0.isEmpty || $0.count >= length }
    }

    /// Fails when the value has more than `length` characters.
    public static func maxLength(_ length: Int, message: String? = nil) -> ValidationRule {
        let message = message ?? "Use at most \(length) characters."
        return ValidationRule(message: message) { $0.count <= length }
    }

    /// Fails unless the whole value matches the regular expression `pattern` (ICU syntax, as used
    /// by `NSRegularExpression`). Write patterns as raw strings: `#"^\d{5}$"#`.
    public static func regex(_ pattern: String, message: String) -> ValidationRule {
        ValidationRule(message: message) { $0.isEmpty || TextPatterns.matchesWhole($0, pattern: pattern) }
    }

    /// Fails unless the value only has the digits 0 to 9.
    public static func digits(_ message: String = "Use digits only.") -> ValidationRule {
        ValidationRule(message: message) { $0.allSatisfy(\.isASCIIDigit) }
    }

    /// Fails unless the value has at least one digit.
    public static func containsDigit(_ message: String = "Add at least one number.") -> ValidationRule {
        ValidationRule(message: message) { $0.isEmpty || $0.contains(where: \.isASCIIDigit) }
    }

    /// Fails unless the value has an uppercase and a lowercase letter.
    public static func mixedCase(_ message: String = "Mix uppercase and lowercase letters.") -> ValidationRule {
        ValidationRule(message: message) { value in
            value.isEmpty || (value.contains(where: \.isUppercase) && value.contains(where: \.isLowercase))
        }
    }

    /// Fails unless the value is an `http` or `https` URL with a host.
    public static func url(_ message: String = "Enter a valid web address.") -> ValidationRule {
        ValidationRule(message: message) { value in
            let value = value.trimmed
            guard !value.isEmpty else { return true }
            guard let url = URL(string: value), let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = url.host(), host.contains(".") else {
                return false
            }
            return true
        }
    }

    /// Fails unless the value is a payment card number that passes the Luhn check (12 to 19
    /// digits; spaces and dashes are ignored).
    public static func cardNumber(_ message: String = "Enter a valid card number.") -> ValidationRule {
        ValidationRule(message: message) { $0.isEmpty || TextPatterns.isValidCardNumber($0) }
    }

    /// Fails unless the value is an expiry date written `MM/YY` that is not in the past.
    /// `now` is the current date; pass a fixed date in tests.
    public static func cardExpiry(
        _ message: String = "Enter a valid expiry date.",
        now: @escaping @Sendable () -> Date = { Date() }
    ) -> ValidationRule {
        ValidationRule(message: message) { value in
            value.isEmpty || TextPatterns.isValidExpiry(value, now: now())
        }
    }

    /// Fails when the password is weaker than `minimum`. See ``PasswordStrength``.
    public static func passwordStrength(
        atLeast minimum: PasswordStrength,
        message: String = "Choose a stronger password."
    ) -> ValidationRule {
        ValidationRule(message: message) { $0.isEmpty || PasswordStrength(evaluating: $0) >= minimum }
    }
}

/// The pattern checks behind the string rules.
enum TextPatterns {
    static let emailPattern = #"^[A-Z0-9a-z._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$"#

    static func isEmail(_ value: String) -> Bool {
        guard !value.contains(".."), !value.hasPrefix("."), !value.contains(".@") else { return false }
        return matchesWhole(value, pattern: emailPattern)
    }

    static func matchesWhole(_ value: String, pattern: String) -> Bool {
        let anchored = "^(?:" + pattern + ")$"
        return value.range(of: anchored, options: .regularExpression) != nil
    }

    static func isValidCardNumber(_ value: String) -> Bool {
        let characters = value.filter { $0 != " " && $0 != "-" }
        guard (12...19).contains(characters.count), characters.allSatisfy(\.isASCIIDigit) else { return false }
        var sum = 0
        for (offset, character) in characters.reversed().enumerated() {
            var digit = character.wholeNumberValue ?? 0
            if offset % 2 == 1 {
                digit *= 2
                if digit > 9 { digit -= 9 }
            }
            sum += digit
        }
        return sum % 10 == 0
    }

    static func isValidExpiry(_ value: String, now: Date) -> Bool {
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              parts[0].count == 2, parts[1].count == 2,
              parts[0].allSatisfy(\.isASCIIDigit), parts[1].allSatisfy(\.isASCIIDigit),
              let month = Int(parts[0]), let shortYear = Int(parts[1]),
              (1...12).contains(month) else {
            return false
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let today = calendar.dateComponents([.year, .month], from: now)
        guard let currentYear = today.year, let currentMonth = today.month else { return false }
        let year = 2000 + shortYear
        return (year, month) >= (currentYear, currentMonth)
    }
}

extension Character {
    /// Whether the character is one of the digits 0 to 9 (and not another script's digit).
    var isASCIIDigit: Bool {
        isASCII && isNumber
    }
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
