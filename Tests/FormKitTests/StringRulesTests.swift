import Foundation
import Testing
@testable import FormKit

@Suite("String rules")
struct StringRulesTests {
    @Test("required fails on empty and whitespace-only values")
    func required() {
        let rule = ValidationRule<String>.required("Needed.")
        #expect(rule.validate("") == "Needed.")
        #expect(rule.validate("   \n") == "Needed.")
        #expect(rule.validate("a") == nil)
        #expect(ValidationRule<String>.required().validate("") == "This field is required.")
    }

    @Test("email accepts common addresses", arguments: [
        "halil@example.com",
        "first.last+tag@mail.example.co.uk",
        "  padded@example.org  ",
        "x_y-z@sub-domain.io",
    ])
    func emailAccepts(_ address: String) {
        #expect(ValidationRule<String>.email().validate(address) == nil)
    }

    @Test("email rejects malformed addresses", arguments: [
        "halil",
        "halil@",
        "halil@example",
        "@example.com",
        "halil@@example.com",
        "hal il@example.com",
        "halil..ozel@example.com",
        ".halil@example.com",
        "halil.@example.com",
        "halil@example.c",
    ])
    func emailRejects(_ address: String) {
        #expect(ValidationRule<String>.email("Bad email").validate(address) == "Bad email")
    }

    @Test("format rules accept an empty value")
    func formatRulesAcceptEmpty() {
        let rules: [ValidationRule<String>] = [
            .email(), .minLength(3), .regex(#"\d+"#, message: "Digits"), .url(), .cardNumber(),
            .cardExpiry(), .containsDigit(), .mixedCase(), .passwordStrength(atLeast: .good),
        ]
        for rule in rules {
            #expect(rule.validate("") == nil)
        }
    }

    @Test("minLength and maxLength count characters")
    func lengths() {
        let min = ValidationRule<String>.minLength(3)
        #expect(min.validate("ab") == "Use at least 3 characters.")
        #expect(min.validate("abc") == nil)
        #expect(min.validate("çöü") == nil)

        let max = ValidationRule<String>.maxLength(4, message: "Too long")
        #expect(max.validate("abcd") == nil)
        #expect(max.validate("abcde") == "Too long")
    }

    @Test("regex matches the whole value")
    func regex() {
        let zip = ValidationRule<String>.regex(#"\d{5}"#, message: "Enter a 5-digit ZIP code.")
        #expect(zip.validate("94105") == nil)
        #expect(zip.validate("9410") == "Enter a 5-digit ZIP code.")
        #expect(zip.validate("941055") == "Enter a 5-digit ZIP code.")
        #expect(zip.validate("a94105") == "Enter a 5-digit ZIP code.")

        let anchored = ValidationRule<String>.regex(#"^[a-z]+$"#, message: "Lowercase")
        #expect(anchored.validate("abc") == nil)
        #expect(anchored.validate("aBc") == "Lowercase")
    }

    @Test("digits, containsDigit and mixedCase")
    func characterClasses() {
        #expect(ValidationRule<String>.digits().validate("0123") == nil)
        #expect(ValidationRule<String>.digits().validate("12a") == "Use digits only.")
        #expect(ValidationRule<String>.digits().validate("١٢٣") == "Use digits only.")
        #expect(ValidationRule<String>.containsDigit().validate("abc") == "Add at least one number.")
        #expect(ValidationRule<String>.containsDigit().validate("abc1") == nil)
        #expect(ValidationRule<String>.mixedCase().validate("abc") != nil)
        #expect(ValidationRule<String>.mixedCase().validate("aBc") == nil)
    }

    @Test("url needs http or https and a host with a dot")
    func url() {
        let rule = ValidationRule<String>.url()
        #expect(rule.validate("https://github.com/halilozel1903") == nil)
        #expect(rule.validate("http://example.org") == nil)
        #expect(rule.validate("ftp://example.org") != nil)
        #expect(rule.validate("github.com") != nil)
        #expect(rule.validate("https://localhost") != nil)
    }

    @Test("cardNumber runs the Luhn check")
    func cardNumber() {
        let rule = ValidationRule<String>.cardNumber()
        #expect(rule.validate("4242 4242 4242 4242") == nil)
        #expect(rule.validate("4111-1111-1111-1111") == nil)
        #expect(rule.validate("5555555555554444") == nil)
        #expect(rule.validate("4242 4242 4242 4241") == "Enter a valid card number.")
        #expect(rule.validate("4242") != nil)
        #expect(rule.validate("4242 4242 4242 424x") != nil)
    }

    @Test("cardExpiry needs MM/YY not in the past")
    func cardExpiry() {
        // 15 March 2026, UTC.
        let now = Date(timeIntervalSince1970: 1_773_532_800)
        let rule = ValidationRule<String>.cardExpiry("Expired", now: { now })
        #expect(rule.validate("03/26") == nil)
        #expect(rule.validate("12/28") == nil)
        #expect(rule.validate("02/26") == "Expired")
        #expect(rule.validate("12/25") == "Expired")
        #expect(rule.validate("13/27") == "Expired")
        #expect(rule.validate("00/27") == "Expired")
        #expect(rule.validate("1/27") == "Expired")
        #expect(rule.validate("0127") == "Expired")
    }

    @Test("passwordStrength compares with the minimum")
    func passwordStrengthRule() {
        let rule = ValidationRule<String>.passwordStrength(atLeast: .fair, message: "Weak")
        #expect(rule.validate("abc") == "Weak")
        #expect(rule.validate("Password1") == nil)
    }
}
