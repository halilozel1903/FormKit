/// Formatters for ``FormField/format``: each takes what was typed and returns what the field
/// should hold.
///
/// ```swift
/// let card = FormField("card", initialValue: "", rules: [.cardNumber()], format: InputFormat.cardNumber)
/// card.value = "4242424242424242"   // "4242 4242 4242 4242"
/// ```
public enum InputFormat: Sendable {
    /// Keeps the digits only, at most `maxLength` of them.
    public static func digits(maxLength: Int) -> @Sendable (String) -> String {
        { value in String(value.filter(\.isASCIIDigit).prefix(maxLength)) }
    }

    /// Groups up to 19 digits in blocks of four: `4242 4242 4242 4242`.
    public static func cardNumber(_ value: String) -> String {
        let digits = value.filter(\.isASCIIDigit).prefix(19)
        var result = ""
        for (index, digit) in digits.enumerated() {
            if index > 0 && index % 4 == 0 { result.append(" ") }
            result.append(digit)
        }
        return result
    }

    /// An expiry date as `MM/YY`; the slash is added after the second digit.
    public static func cardExpiry(_ value: String) -> String {
        let digits = String(value.filter(\.isASCIIDigit).prefix(4))
        guard digits.count > 2 else { return digits }
        return String(digits.prefix(2)) + "/" + String(digits.dropFirst(2))
    }

    /// Lowercased, without spaces, for usernames and handles.
    public static func username(_ value: String) -> String {
        value.lowercased().filter { !$0.isWhitespace }
    }

    /// Uppercased, for codes such as promo codes or postal codes with letters.
    public static func uppercased(_ value: String) -> String {
        value.uppercased()
    }
}
