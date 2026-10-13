/// A simple estimate of how strong a password is, from its length and the kinds of characters
/// it uses.
///
/// One point each for 8 or more characters, 12 or more characters, both uppercase and lowercase
/// letters, a digit, and a symbol: up to 2 points is ``weak``, 3 is ``fair``, 4 is ``good`` and 5
/// is ``strong``. This is a hint for the person typing, not a security guarantee.
public enum PasswordStrength: Int, Sendable, CaseIterable, Comparable, CustomStringConvertible {
    case empty
    case weak
    case fair
    case good
    case strong

    public init(evaluating password: String) {
        guard !password.isEmpty else {
            self = .empty
            return
        }
        let score = PasswordStrength.score(of: password)
        switch score {
        case ...2: self = .weak
        case 3: self = .fair
        case 4: self = .good
        default: self = .strong
        }
    }

    /// The number of points `password` earns, from 0 to 5.
    public static func score(of password: String) -> Int {
        var score = 0
        if password.count >= 8 { score += 1 }
        if password.count >= 12 { score += 1 }
        if password.contains(where: \.isUppercase) && password.contains(where: \.isLowercase) { score += 1 }
        if password.contains(where: \.isASCIIDigit) { score += 1 }
        if password.contains(where: { !$0.isLetter && !$0.isNumber && !$0.isWhitespace }) { score += 1 }
        return score
    }

    /// How many of the four bars of a strength meter are filled.
    public var filledBars: Int {
        rawValue
    }

    public var description: String {
        switch self {
        case .empty: "Empty"
        case .weak: "Weak"
        case .fair: "Fair"
        case .good: "Good"
        case .strong: "Strong"
        }
    }

    public static func < (lhs: PasswordStrength, rhs: PasswordStrength) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
