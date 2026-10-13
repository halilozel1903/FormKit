import Testing
@testable import FormKit

@Suite("Password strength")
struct PasswordStrengthTests {
    @Test("scores length, mixed case, digits and symbols")
    func scores() {
        #expect(PasswordStrength.score(of: "") == 0)
        #expect(PasswordStrength.score(of: "abc") == 0)
        #expect(PasswordStrength.score(of: "abcdefgh") == 1)
        #expect(PasswordStrength.score(of: "abcdefghijkl") == 2)
        #expect(PasswordStrength.score(of: "Password1") == 3)
        #expect(PasswordStrength.score(of: "Password1!") == 4)
        #expect(PasswordStrength.score(of: "Correct-Horse-9") == 5)
    }

    @Test("maps scores to levels")
    func levels() {
        #expect(PasswordStrength(evaluating: "") == .empty)
        #expect(PasswordStrength(evaluating: "abc") == .weak)
        #expect(PasswordStrength(evaluating: "abcdefghijkl") == .weak)
        #expect(PasswordStrength(evaluating: "Password1") == .fair)
        #expect(PasswordStrength(evaluating: "Password1!") == .good)
        #expect(PasswordStrength(evaluating: "Sunset-2026!") == .strong)
    }

    @Test("levels are ordered and fill the meter")
    func ordering() {
        #expect(PasswordStrength.weak < .fair)
        #expect(PasswordStrength.good < .strong)
        #expect(PasswordStrength.strong >= .good)
        #expect(PasswordStrength.empty.filledBars == 0)
        #expect(PasswordStrength.strong.filledBars == 4)
        #expect(PasswordStrength.fair.description == "Fair")
    }
}

@Suite("Input formats")
struct InputFormatTests {
    @Test("card numbers are grouped by four")
    func cardNumber() {
        #expect(InputFormat.cardNumber("4242424242424242") == "4242 4242 4242 4242")
        #expect(InputFormat.cardNumber("4242 42") == "4242 42")
        #expect(InputFormat.cardNumber("42a4-2") == "4242")
        #expect(InputFormat.cardNumber("") == "")
        #expect(InputFormat.cardNumber("12345678901234567890123") == "1234 5678 9012 3456 789")
    }

    @Test("expiry dates get a slash after the month")
    func cardExpiry() {
        #expect(InputFormat.cardExpiry("1") == "1")
        #expect(InputFormat.cardExpiry("12") == "12")
        #expect(InputFormat.cardExpiry("122") == "12/2")
        #expect(InputFormat.cardExpiry("1228") == "12/28")
        #expect(InputFormat.cardExpiry("12/28") == "12/28")
        #expect(InputFormat.cardExpiry("12/289") == "12/28")
    }

    @Test("digits, usernames and uppercase")
    func others() {
        let cvc = InputFormat.digits(maxLength: 3)
        #expect(cvc("12a34") == "123")
        #expect(InputFormat.username("Halil Ozel") == "halilozel")
        #expect(InputFormat.uppercased("save10") == "SAVE10")
    }
}
