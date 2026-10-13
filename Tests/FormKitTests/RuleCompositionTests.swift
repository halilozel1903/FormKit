import Testing
@testable import FormKit

@Suite("Rule composition and generic rules")
struct RuleCompositionTests {
    @Test("the first failing rule gives the error")
    func firstError() {
        let rules: [ValidationRule<String>] = [.required("Required"), .minLength(8, message: "Short"), .containsDigit("Digit")]
        #expect(rules.firstError(for: "") == "Required")
        #expect(rules.firstError(for: "abc") == "Short")
        #expect(rules.firstError(for: "abcdefgh") == "Digit")
        #expect(rules.firstError(for: "abcdefg1") == nil)
        let none: [ValidationRule<String>] = []
        #expect(none.firstError(for: "") == nil)
    }

    @Test("matches compares with another field from the context")
    func matches() {
        let rule = ValidationRule<String>.matches("password", message: "Passwords don't match.")
        let context = ValidationContext(values: ["password": "Sunset-2026!"])
        #expect(rule.validate("Sunset-2026!", in: context) == nil)
        #expect(rule.validate("Sunset-2025!", in: context) == "Passwords don't match.")
        // A missing field never matches.
        #expect(rule.validate("Sunset-2026!") == "Passwords don't match.")
        // Nor does a field of another type.
        let wrongType = ValidationContext(values: ["password": 42])
        #expect(rule.validate("42", in: wrongType) == "Passwords don't match.")
    }

    @Test("context reads typed values")
    func contextValues() {
        let context = ValidationContext(values: ["age": 30, "name": "Halil"])
        let age: Int? = context.value(of: "age")
        #expect(age == 30)
        #expect(context.value(of: "name", as: String.self) == "Halil")
        #expect(context.value(of: "name", as: Int.self) == nil)
        #expect(context.value(of: "missing", as: String.self) == nil)
    }

    @Test("range, atLeast and atMost on comparable values")
    func comparable() {
        let age = ValidationRule<Int>.range(18...120, message: "Age")
        #expect(age.validate(17) == "Age")
        #expect(age.validate(18) == nil)
        #expect(age.validate(120) == nil)
        #expect(age.validate(121) == "Age")

        let quantity = ValidationRule<Int>.atLeast(1, message: "At least one")
        #expect(quantity.validate(0) == "At least one")
        #expect(quantity.validate(1) == nil)

        let price = ValidationRule<Double>.atMost(99.5, message: "Too much")
        #expect(price.validate(99.5) == nil)
        #expect(price.validate(100.0) == "Too much")
    }

    @Test("accepted needs true")
    func accepted() {
        let rule = ValidationRule<Bool>.accepted("Accept the terms.")
        #expect(rule.validate(false) == "Accept the terms.")
        #expect(rule.validate(true) == nil)
    }

    @Test("selected needs a non-nil value")
    func selected() {
        let rule: ValidationRule<String?> = .selected("Pick a country.")
        #expect(rule.validate(nil) == "Pick a country.")
        #expect(rule.validate("TR") == nil)
    }

    @Test("notOneOf rejects listed values")
    func notOneOf() {
        let rule = ValidationRule<String>.notOneOf(["admin", "root"], message: "Reserved")
        #expect(rule.validate("admin") == "Reserved")
        #expect(rule.validate("halil") == nil)
    }

    @Test("custom rules and the context initializer")
    func custom() {
        let even = ValidationRule<Int>.custom("Even numbers only") { $0.isMultiple(of: 2) }
        #expect(even.validate(3) == "Even numbers only")
        #expect(even.validate(4) == nil)

        let afterStart = ValidationRule<Int> { end, context in
            guard let start = context.value(of: "start", as: Int.self) else { return nil }
            return end > start ? nil : "End must be after start."
        }
        #expect(afterStart.validate(5, in: ValidationContext(values: ["start": 3])) == nil)
        #expect(afterStart.validate(2, in: ValidationContext(values: ["start": 3])) == "End must be after start.")
    }

    @Test("when only checks while the condition holds")
    func when() {
        let vat = ValidationRule<String>.required("VAT number required")
            .when { _, context in context.value(of: "isBusiness", as: Bool.self) == true }
        #expect(vat.validate("", in: ValidationContext(values: ["isBusiness": false])) == nil)
        #expect(vat.validate("", in: ValidationContext(values: ["isBusiness": true])) == "VAT number required")
        #expect(vat.validate("DE123", in: ValidationContext(values: ["isBusiness": true])) == nil)
    }

    @Test("message replaces the error text")
    func message() {
        let rule = ValidationRule<String>.email().message("That doesn't look like an email.")
        #expect(rule.validate("nope") == "That doesn't look like an email.")
        #expect(rule.validate("a@b.co") == nil)
    }

    @Test("field ids from literals and strings are equal")
    func fieldIDs() {
        let literal: FieldID = "email"
        #expect(literal == FieldID("email"))
        #expect(literal == FieldID(rawValue: "email"))
        #expect(literal.description == "email")
    }
}
